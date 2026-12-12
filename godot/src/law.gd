extends RefCounted
## Law (rework milestone 3): a wanted level from 0 to 5 in each system's
## jurisdiction, fines for small offences, police who come for you, bounty
## hunters, and Gravelock prison.
##
## Not touchy on purpose: a stray hit is a fine, not a manhunt.
##  * Crimes arrive on the event bus (bus.crime) from combat, scans, mining
##    and cargo; this module decides if anyone saw it and what it costs.
##  * Witnesses: police ships close by always report. Otherwise a comms relay
##    at the planet reports everything; without one, core space reports most
##    crimes and frontier space about half. The Outer Rim has no law.
##  * Minor offences are fines, paid automatically when you next dock in that
##    system. A fine left unpaid for 30 minutes turns into wanted level 1.
##  * Wanted 1: police scan you and fine you. Wanted 2+: police attack on
##    sight in that system, more of them at higher levels. Wanted 3+: a bounty
##    is posted on you and Rustbanner hunters come looking, even out of law.
##  * Dying with wanted 3+ sends you to Gravelock prison instead of the med
##    bay. Mining in the prison yard earns merits that cut the sentence; a
##    rare escape kit lets you try to break out (wanted 3 if you make it).
##  * Wanted 1 clears after 15 clean minutes; higher levels stay until you
##    serve time, die, or wipe your record at a comms relay (stay close for
##    20 seconds: one level off, but the relay logs the hack as trespass).
##
## State: S.law (store).

var g
var store_key := "law"

const MAX_WANTED := 5
const FINE_GRACE := 1800.0         # unpaid fines become wanted 1 after this
const DECAY_1 := 900.0             # wanted 1 clears after this long clean
const HACK_TIME := 20.0
const SENTENCE_PER_LEVEL := 240.0  # seconds of prison per wanted level
const MERIT_SECONDS := 3.0         # sentence cut per ore unit mined in prison
const ESCAPE_FIND := 0.015         # chance per ore unit to find an escape kit
const ESCAPE_ODDS := 0.6
const YARD_RADIUS := 650.0
const PRISON_SYSTEM := 2           # Glacier Drift: the Concord's core system
const BOUNTY_PER_LEVEL := 1500.0

## kind -> [wanted levels added, fine in credits]
const CRIMES := {
	"assault": [1, 0.0], "murder": [2, 0.0], "police_assault": [2, 0.0], "police_kill": [3, 0.0],
	"piracy": [2, 0.0], "contraband": [1, 0.0], "contraband_heavy": [2, 0.0], "evade_scan": [1, 0.0],
	"prison_escape": [3, 0.0], "restricted_ore": [1, 0.0],
	"trespass": [0, 500.0], "illegal_mining": [0, 300.0], "reckless": [0, 150.0],
}
const CRIME_NAMES := {"assault": "Assault", "murder": "Murder", "police_assault": "Assaulting an officer",
	"police_kill": "Killing an officer", "piracy": "Piracy", "contraband": "Possession of contraband",
	"contraband_heavy": "Trafficking contraband", "evade_scan": "Evading a scan", "prison_escape": "Prison escape",
	"restricted_ore": "Mining restricted ore", "trespass": "Trespass", "illegal_mining": "Unlicensed mining", "reckless": "Reckless flying"}

var rng := RandomNumberGenerator.new()
var tick := 0.0
var police_t := 20.0
var hunter_t := 180.0
var hack_t := 0.0

func _init(game):
	g = game
	rng.seed = 90210

func connect_bus():
	g.bus.crime.connect(on_crime)

# ------------------------------------------------------------------ store

func store_default() -> Dictionary:
	return {"wanted": {}, "fines": {}, "clean": {}, "prison": {}, "record": [], "served": 0, "escapes": 0, "merits": 0}

func store_migrate(_s: Dictionary, _from_version: int):
	pass

func st() -> Dictionary:
	return g.stores.section(self)

# ---------------------------------------------------------- jurisdictions

func here() -> int:
	return g.db.system_of(int(g.S.current))

func wanted(si := -1) -> int:
	if si < 0:
		si = here()
	return int(st().wanted.get(str(si), 0))

func max_wanted() -> int:
	var m := 0
	for k in st().wanted:
		m = maxi(m, int(st().wanted[k]))
	return m

func fines(si := -1) -> float:
	if si < 0:
		si = here()
	var f: Dictionary = st().fines.get(str(si), {})
	return float(f.get("amount", 0.0))

func set_wanted(si: int, lvl: int):
	lvl = clampi(lvl, 0, MAX_WANTED)
	if lvl <= 0:
		st().wanted.erase(str(si))
	else:
		st().wanted[str(si)] = lvl
	st().clean[str(si)] = 0.0

func bounty_on_you() -> float:
	var m := max_wanted()
	return BOUNTY_PER_LEVEL * float(m) if m >= 3 else 0.0

# ----------------------------------------------------------------- crimes

## Would anyone report a crime at planet wi, position p?
func witnessed(wi: int, p: Vector2) -> bool:
	var si: int = g.db.system_of(wi)
	if not g.universe.lawful(si):
		return false
	for o in g.S.worlds[wi].get("warships", []):
		if o.get("police", false) and o.p.distance_to(p) < 1400.0:
			return true
	for s in g.universe.sites(wi):
		if str(s.kind) == "relay" and not relay_down(str(s.id)):
			return true
	var chance := 0.85 if g.universe.security(si) == "core" else 0.5
	return rng.randf() < chance

func relay_down(id: String) -> bool:
	var ss: Dictionary = g.universe.site_state(id)
	return float(g.S.play_time) < float(ss.get("down_until", -1.0))

## Bus handler: {kind, wi, p, victim, amount, witnessed (optional)}.
func on_crime(info: Dictionary):
	var kind := str(info.get("kind", ""))
	if not CRIMES.has(kind) or in_prison():
		return
	var wi := int(info.get("wi", g.S.current))
	var p: Vector2 = info.get("p", g.S.player)
	var seen: bool = info.get("witnessed", witnessed(wi, p))
	if not seen:
		return
	var si: int = g.db.system_of(wi)
	var c: Array = CRIMES[kind]
	var rec: Array = st().record
	rec.append({"kind": kind, "si": si, "t": float(g.S.play_time)})
	if rec.size() > 30:
		rec.pop_front()
	if int(c[0]) > 0:
		var before := wanted(si)
		# repeat assaults while already wanted don't stack: it takes a worse crime
		var add := int(c[0])
		if kind == "assault" and before >= 1:
			add = 0
		set_wanted(si, before + add)
		if wanted(si) > before:
			g.combat.alert("%s reported: wanted level %d in %s" % [CRIME_NAMES[kind], wanted(si), g.galaxy.sys(si).name], Color("#ff5a4a"))
	else:
		var amt := float(c[1]) + float(info.get("amount", 0.0))
		var f: Dictionary = st().fines.get(str(si), {"amount": 0.0, "since": float(g.S.play_time)})
		f.amount = float(f.amount) + amt
		st().fines[str(si)] = f
		g.notify("%s: fined %s CR (paid when you next dock here)" % [CRIME_NAMES[kind], g.fmt(amt)], Color("#ffb347"))

func report(kind: String, wi := -1, p := Vector2.INF, extra := {}):
	if wi < 0:
		wi = int(g.S.current)
	if p == Vector2.INF:
		p = g.S.player
	var info := {"kind": kind, "wi": wi, "p": p}
	info.merge(extra, true)
	g.bus.emit_event("crime", info)

# ------------------------------------------------------- docking / fines

## At a station: fines are paid, and wanted level 1 can be settled.
func on_dock():
	var si := here()
	var f := fines(si)
	if f > 0.0:
		g.S.credits = float(g.S.credits) - f
		st().fines.erase(str(si))
		g.notify("Fines paid: -%s CR" % g.fmt(f), Color("#ffd27a"))
	if wanted(si) == 1:
		var fee := settle_fee()
		if float(g.S.credits) >= fee:
			g.S.credits = float(g.S.credits) - fee
			set_wanted(si, 0)
			g.notify("Wanted level settled with security: -%s CR" % g.fmt(fee), Color("#ffd27a"))

func settle_fee() -> float:
	return 1500.0

# ------------------------------------------------------------------ prison

func in_prison() -> bool:
	return st().prison.get("on", false)

func prison_wi() -> int:
	return g.universe.station_planet(PRISON_SYSTEM)

func yard() -> Vector2:
	var rg: Dictionary = g.rocks.ring(prison_wi())
	return rg.c + Vector2(0, float(rg.r))

func sentence() -> float:
	return float(st().prison.get("left", 0.0))

## Called by pilot.die: true if you go to prison instead of the med bay.
func on_player_death(_by: String) -> bool:
	if max_wanted() < 3:
		return false
	imprison()
	return true

func imprison():
	var lvl := max_wanted()
	var s := st()
	s.prison = {"on": true, "left": SENTENCE_PER_LEVEL * float(lvl), "full": SENTENCE_PER_LEVEL * float(lvl), "kit": false, "merits": 0}
	s.wanted = {}
	s.fines = {}
	g.S.relaunch = 0.0
	var pw := prison_wi()
	if int(g.S.current) != pw:
		g.travel(pw)
	g.S.player = yard()
	g.S.velocity = Vector2.ZERO
	g.combat.alert("Sentenced to %d minutes in Gravelock prison. Mine the yard to earn merits" % int(ceil(sentence() / 60.0)), Color("#ff6b4a"))

func release(escaped: bool):
	var s := st()
	s.prison = {}
	if escaped:
		s.escapes = int(s.escapes) + 1
		g.S.player = yard() + Vector2(0, YARD_RADIUS + 200.0)
		set_wanted(here(), 0)
		report("prison_escape", -1, Vector2.INF, {"witnessed": true})
	else:
		s.served = int(s.served) + 1
		g.S.player = Vector2(0, 60)
		g.notify("Sentence served: you are free, with a clean record", Color("#8fe07a"))
	g.S.velocity = Vector2.ZERO

func try_escape() -> bool:
	var pr: Dictionary = st().prison
	if not in_prison() or not pr.get("kit", false):
		return false
	pr.kit = false
	if rng.randf() < ESCAPE_ODDS:
		release(true)
		g.combat.alert("You broke out of Gravelock! Every guard in the system is looking for you", Color("#ffb347"))
		return true
	pr.left = float(pr.left) * 1.5
	g.combat.alert("Escape failed: the guards caught you. Sentence extended", Color("#ff6b4a"))
	return false

func step_prison(dt: float):
	var pr: Dictionary = st().prison
	pr.left = float(pr.left) - dt
	# ore you mine goes to the warden as merits
	var n: int = g.total(g.S.cargo)
	if n > 0:
		for i in range(g.S.cargo.size()):
			g.S.cargo[i] = 0
		pr.merits = int(pr.get("merits", 0)) + n
		st().merits = int(st().get("merits", 0)) + n
		pr.left = float(pr.left) - MERIT_SECONDS * n
		if not pr.get("kit", false):
			for i in range(n):
				if rng.randf() < ESCAPE_FIND:
					pr.kit = true
					g.notify("You found a cutting charge in the ore: an escape is possible", Color("#ffd27a"))
					break
	if float(pr.left) <= 0.0:
		release(false)

## The prison yard is the flight border while you serve.
func border_override() -> Array:
	if not in_prison():
		return []
	return [yard(), YARD_RADIUS]

# ----------------------------------------------------------------- police

func police_here(w: Dictionary) -> int:
	var n := 0
	for o in w.get("warships", []):
		if o.get("police", false):
			n += 1
	return n

func spawn_police(wi: int, n: int):
	var lvl := wanted(g.db.system_of(wi))
	var kinds: Array = ["interceptor", "interceptor", "frigate", "cruiser"]
	for i in range(n):
		var a := rng.randf() * TAU
		var o: Dictionary = g.combat.spawn(wi, "concord", kinds[mini(lvl - 2 + i, kinds.size() - 1)], (g.S.player as Vector2) + Vector2.from_angle(a) * 700.0)
		o.police = true
		o.aggro = true
		o.home = o.p
	g.combat.alert("Police on intercept: wanted level %d" % lvl, Color("#7fd3ff"))

func spawn_hunters(wi: int):
	var n := 1 + int(max_wanted() >= 5)
	for i in range(n):
		var o: Dictionary = g.combat.spawn(wi, "rust", "corvette" if i == 0 else "interceptor", (g.S.player as Vector2) + Vector2.from_angle(rng.randf() * TAU) * 650.0)
		o.aggro = true
		o.hunter = true
		o.home = o.p
	g.combat.alert("Bounty hunters after the %s CR on your head" % g.fmt(bounty_on_you()), Color("#ff6a5a"))

func step(dt: float, docked: bool):
	var s := st()
	if in_prison():
		step_prison(dt)
		return
	tick += dt
	if tick < 1.0:
		return
	var dt1 := tick
	tick = 0.0
	var wi := int(g.S.current)
	var si := here()
	var w: Dictionary = g.S.worlds[wi]
	if docked:
		on_dock()
	# clean time per jurisdiction; wanted 1 fades
	for k in s.wanted.keys():
		s.clean[k] = float(s.clean.get(k, 0.0)) + dt1
		if int(s.wanted[k]) == 1 and float(s.clean[k]) > DECAY_1:
			s.wanted.erase(k)
			g.notify("Your wanted level in %s has lapsed" % g.galaxy.sys(int(k)).name, Color("#8fe07a"))
	# old fines turn into a warrant
	for k in s.fines.keys():
		if float(g.S.play_time) - float(s.fines[k].since) > FINE_GRACE:
			s.fines.erase(k)
			if wanted(int(k)) < 1:
				set_wanted(int(k), 1)
				g.notify("Unpaid fines: you are now wanted in %s" % g.galaxy.sys(int(k)).name, Color("#ff8a4a"))
	# police respond at wanted 2+, in lawful space
	var lvl := wanted(si)
	if lvl >= 2 and g.universe.lawful(si) and not g.pilot.claim_pending():
		police_t -= dt1
		if police_t <= 0.0 and police_here(w) < lvl:
			police_t = maxf(15.0, 60.0 - 10.0 * lvl)
			spawn_police(wi, 1 + int(lvl >= 4))
	elif lvl < 2:
		# stand down: police leave once you are no longer worth chasing
		for o in w.get("warships", []).duplicate():
			if o.get("police", false):
				w.warships.erase(o)
	# bounty hunters, anywhere
	if bounty_on_you() > 0.0 and not g.pilot.claim_pending():
		hunter_t -= dt1
		if hunter_t <= 0.0:
			hunter_t = rng.randf_range(180.0, 300.0)
			spawn_hunters(wi)
	# wipe a level at a comms relay
	var site: Dictionary = g.universe.site_here()
	if lvl > 0 and not site.is_empty() and str(site.kind) == "relay":
		hack_t += dt1
		if hack_t >= HACK_TIME:
			hack_t = 0.0
			set_wanted(si, lvl - 1)
			g.universe.site_state(str(site.id)).down_until = float(g.S.play_time) + 300.0
			g.notify("Records hacked at %s: wanted level %d. The relay is down for 5 minutes" % [str(site.name), wanted(si)], Color("#ffd27a"))
			report("trespass", wi, g.S.player, {"witnessed": false})
	else:
		hack_t = 0.0

func hud_text() -> String:
	if in_prison():
		var pr: Dictionary = st().prison
		return "GRAVELOCK %d:%02d  MERITS %d%s" % [int(sentence()) / 60, int(sentence()) % 60, int(pr.get("merits", 0)), "  KIT" if pr.get("kit", false) else ""]
	var parts: Array = []
	if wanted() > 0:
		parts.append("WANTED %d" % wanted())
	if fines() > 0.0:
		parts.append("FINES %s" % g.fmt(fines()))
	if bounty_on_you() > 0.0:
		parts.append("BOUNTY %s" % g.fmt(bounty_on_you()))
	return "  ".join(parts)
