extends RefCounted
## Law (rework milestone 3): a wanted level from 0 to 5 in each system's
## jurisdiction, fines for small offences, police who come for you, bounty
## hunters, and the prisons: the Concord's Gravelock, the Clans' Deadweight.
##
## Not touchy on purpose: a stray hit is a fine, not a manhunt.
##  * Crimes arrive on the event bus (bus.crime) from combat, scans, mining
##    and cargo; this module decides if anyone saw it and what it costs.
##  * Witnesses: police ships close by always report. Otherwise a comms relay
##    at the planet reports everything; without one, the local police
##    coverage is the chance (task 6.2, authority.gd coverage_at(): Clan and
##    Swarm patrols watch their own law too). Where nobody patrols, nobody sees.
##  * Minor offences are fines, paid automatically when you next dock in that
##    system. A fine left unpaid for 30 minutes turns into wanted level 1.
##  * Wanted 1: police scan you and fine you. Wanted 2+: police attack on
##    sight in that system, more of them at higher levels. Wanted 3+: a bounty
##    is posted on you and freelance hunters come looking, even out of law.
##  * Dying with wanted 3+ sends you to Gravelock prison instead of the med
##    bay, unless you died where there is no law. The prison is served on foot
##    (stations/prison.gd): its work earns merits that cut the sentence, and
##    there is one way out for those who would rather run.
##  * Wanted 1 clears after 15 clean minutes; higher levels stay until you
##    serve time, die, or wipe your record at a comms relay (stay close for
##    20 seconds: one level off, but the relay logs the hack as trespass).
##
## v0.26 (tickets #102, #106):
##  * Fines and warrants below prison level (wanted 1-2) are paid off at a
##    station's Security office on the concourse (or the Reputation panel
##    while docked at a lawful station): fines plus SETTLE fee per level, and
##    the record is clean. Unpaid fines grow: after FINE_GRACE they add a
##    wanted level (up to 2) and keep growing until paid.
##  * Wanted 3+ is prison level: docking at a lawful station in that
##    jurisdiction gets you arrested; you can also surrender for a shorter
##    sentence.
##  * Bounty hunters scale with your crime stat: none at 1, an occasional
##    lone fighter at 2, pairs at 3, licensed hunter packs at 4 and a wing
##    with a gunship at 5. Hunters alive when you jump follow you after
##    PURSUIT_DELAY, for up to PURSUIT_HOPS jumps. Freelance
##    hunters can be shot freely; killing a Concord-licensed hunter in lawful
##    space is a crime.
##  * Prison: SENTENCE by wanted level. Sleep in your bunk (time runs
##    REST_SPEED times faster, no merits) or work (MERIT_SECONDS a merit).
##    The break: on foot out of the prison (prison.gd), through the shafts
##    (prison_shafts.gd), over the ice to your ship (planets/prison_run.gd),
##    then the flight leg (foot_escape()): guards launch and you must reach
##    the marked exit within BREAK_TIME. Caught anywhere on the way and the
##    sentence grows by RECAPTURE_MULT (recapture()).
##  * Whoever breaks out stays on file: `escaped` holds the law you ran from,
##    and wanted() reads PRISON_LEVEL in all its space. No fee or relay hack
##    touches that; serving a sentence does, and so does deleting the file
##    (careers/records_job.gd, wipe_file()).
##  * Three laws have a prison (HOUSES): the Concord's holds everybody but the
##    Clans' own prisoners, who go to Deadweight (stations/mine_prison.gd), and the Swarm's. Each
##    takes you in for its own warrants only (wanted_by()) and wipes only those.
##    Deadweight's way out is mine_drift.gd, mine_ride.gd, foot_escape().
##  * The Swarm keeps its own too (stations/larder.gd): no sentence (`held`),
##    only a way out, and after RANSOM_AFTER tries a buyer.
##  * Every crime the law sees costs reputation (reputation.gd).
##
## Galaxy 6.1: what is a crime, and what it costs, depends on who rules the
## system (careers/authority.gd). CRIMES below is the Concord's code and the
## fallback; on_crime asks g.authority first and a legal act is never
## recorded (cindrite in Clan space, unlicensed mining in a colony).
##
## Galaxy 6.4, records and response:
##  * Who saw it (witness()): a police ship close by, the station's sensors
##    or a gate's cameras up close, a working comms relay nearby, the
##    satellite ring round a safe area (attacks only), a passing pilot. A crime
##    deep in a remote asteroid field goes unseen; an attack by a station never does. Every
##    record says who reported it.
##  * Local and faction-wide records: a warrant of 2+ under an authority
##    that belongs to a faction (Concord, Clans, Swarm) reaches every other
##    system under that law after SPREAD_TIME, one level lower (slower when
##    the system's relays are down; hacking one holds the report back).
##    Settling the warrant where it was issued clears the copies too.
##  * Response: at wanted 2+ the local force is dispatched with an arrival
##    time from coverage and your distance from its station and gates
##    (response_eta()); you are told when they set off and again just
##    before they arrive. Clan enforcers and Swarm wardens answer their own
##    law; free ports and colonies send port security.
##
## State: S.law (store).

var g
var store_key := "law"

const LawKit := preload("res://src/ui/law_kit.gd")

const MAX_WANTED := 5
const FINE_GRACE := 1800.0         # unpaid fines become wanted 1 after this
const DECAY_1 := 900.0             # wanted 1 clears after this long clean
const HACK_TIME := 20.0
const SENTENCE := [0.0, 240.0, 360.0, 480.0, 840.0, 1320.0]   # seconds of prison by wanted level
const LONG_STRETCH := 600.0         # over this, somebody inside offers you the way out (prison.gd)
const MERIT_SECONDS := 3.0         # sentence cut by a merit earned at work in prison
const CAUGHT_TIME := 60.0          # added when a guard takes you back to your cell
const YARD_RADIUS := 650.0
const PRISON_SYSTEM := 2           # Glacier Drift: a Concord-governed home system
const BOUNTY_PER_LEVEL := 1500.0
const PRISON_LEVEL := 3            # wanted level that means prison, not a fine
const MAX_FINE_WANTED := 2         # unpaid fines push the warrant up to this
## Bounty hunter packs by crime stat (0..5): [class, faction, licensed].
## The unlicensed are freelancers with Clan ship stats (crew "hunter").
const HUNTER_PARTY := [[], [], [["fighter", "rust", false]],
	[["interceptor", "rust", false], ["fighter", "rust", false]],
	[["corvette", "concord", true], ["interceptor", "concord", true], ["interceptor", "rust", false]],
	[["gunship", "concord", true], ["corvette", "concord", true], ["interceptor", "concord", true], ["interceptor", "concord", true]]]
## Seconds between hunter checks and the chance a pack shows up then.
const HUNTER_EVERY := [Vector2.ZERO, Vector2.ZERO, Vector2(360, 540), Vector2(240, 360), Vector2(180, 300), Vector2(120, 210)]
const HUNTER_CHANCE := [0.0, 0.0, 0.5, 0.85, 1.0, 1.0]
const PURSUIT_DELAY := 45.0        # hunters arrive this long after you jump
const PURSUIT_HOPS := 3            # jumps they follow before losing the trail
const SURRENDER_CUT := 0.75        # sentence when you give yourself up
const REST_SPEED := 2.0            # sentence runs this much faster resting
const SOLES_MERITS := 12           # merits traded for soft soles
const BREAK_TIME := 90.0           # seconds to reach the exit
const BREAK_DIST := 1600.0         # exit beyond the yard edge
const BREAK_GUARDS := 3
const RECAPTURE_MULT := 1.5
const PRISON_MODE := "prison"      # the on-foot prison scene (stations/prison.gd)
const PRISON_SCENE := "res://src/stations/prison.gd"
const SHAFT_MODE := "prison_shafts"
const SHAFT_SCENE := "res://src/stations/prison_shafts.gd"
const MINE_MODE := "mine_prison"
const DRIFT_MODE := "mine_drift"
const RIDE_MODE := "mine_ride"
const LARDER_MODE := "larder"
const GULLET_MODE := "larder_gullet"
const SPLIT_MODE := "larder_split"
const RANSOM_AFTER := 3            # times caught in the Larder before somebody will buy you out
const RANSOM := 8000.0             # what it costs, or whatever you have if that is less
## The prisons, by the law that runs them (authority.gd keys): where it is, who
## guards it, and the words that differ. `held`: no sentence there, only a way out.
const HOUSES := {
	"concord": {"name": "Gravelock", "title": "Gravelock prison", "custody": "Concord custody", "si": PRISON_SYSTEM, "fac": "concord", "mode": PRISON_MODE, "plate": "GR",
		"takes": "Station security arrested you on the pad.", "work": "Mopping, laundry and serving meals cut your sentence",
		"free": "You are wanted in all Concord space until your file is gone. A way in to the records office is under Contracts on your Wristlink."},
	"clans": {"name": "Deadweight", "title": "Deadweight mine", "custody": "Clan custody", "si": 11, "fac": "rust", "mode": MINE_MODE, "plate": "DW",
		"takes": "Clan enforcers took you off the pad.", "work": "You owe the Clans ore. Mine it, cart it and weigh it, and every load cuts your sentence",
		"free": "You are wanted in all Clan space until your page is gone from the debt book. A way in to the counting house is under Contracts on your Wristlink."},
	"swarm": {"name": "the Larder", "title": "The Larder", "custody": "Taken by the Swarm", "si": 17, "fac": "vharr", "mode": LARDER_MODE, "plate": "VH", "held": true,
		"takes": "The Swarm took you off the pad.", "work": "Nobody serves time here. They keep you until they need you",
		"free": "The Swarm knows your scent, and every nest will hunt you until it is gone. The nest that keeps it is under Contracts on your Wristlink."}}

## Galaxy 6.4: who sees a crime (witness()).
const POLICE_EYE := 1400.0         # a police ship this close always reports
const STATION_EYE := 3000.0        # station sensors
const GATE_EYE := 2500.0           # gate cameras
const RELAY_EYE := 8000.0          # a working comms relay watches this far
const TRAFFIC_EYE := 1500.0        # a passing pilot this close calls it in
const ATTACKS := ["assault", "murder", "police_assault", "police_kill", "piracy", "hunter_kill"]
## Faction-wide records: a warrant this high spreads to the authority's
## other systems, SPREAD_DROP levels lower, after SPREAD_TIME (x SPREAD_SLOW
## with no working relay in the system; a relay hack adds SPREAD_TIME).
const SPREAD_MIN := 2
const SPREAD_DROP := 1
const SPREAD_TIME := 120.0
const SPREAD_SLOW := 2.5
## Response time (response_eta()): base, plus per point of coverage under
## 100, plus the flight from the nearest station or gate, plus a hop from the
## station planet; 10% faster per wanted level over 2.
const RESP_BASE := 20.0
const RESP_PER_COV := 0.5
const RESP_SPEED := 400.0
const RESP_OFF_PLANET := 45.0
const RESP_MIN := 15.0
const RESP_MAX := 240.0
const RESP_WARN := 10.0
const RESPONDERS := {"concord": "Concord police", "rust": "Clan enforcers", "vharr": "Swarm wardens", "": "Port security"}

## kind -> [wanted levels added, fine in credits]: the Concord's code. Other
## authorities' laws are in content.json AUTHORITIES (tools/content_law.py).
const CRIMES := {
	"assault": [1, 0.0], "murder": [2, 0.0], "police_assault": [2, 0.0], "police_kill": [3, 0.0],
	"piracy": [2, 0.0], "contraband": [1, 0.0], "contraband_heavy": [2, 0.0], "evade_scan": [1, 0.0], "bribery": [1, 0.0],
	"prison_escape": [3, 0.0], "restricted_ore": [1, 0.0], "hunter_kill": [1, 0.0],
	"trespass": [0, 500.0], "illegal_mining": [0, 300.0], "reckless": [0, 150.0], "salvage": [0, 0.0], "sat_theft": [1, 0.0], "high": [0, 250.0],
}
const CRIME_NAMES := {"assault": "Assault", "murder": "Murder", "police_assault": "Assaulting an officer",
	"police_kill": "Killing an officer", "piracy": "Piracy", "contraband": "Possession of contraband",
	"contraband_heavy": "Trafficking contraband", "evade_scan": "Evading a scan", "bribery": "Bribing an official", "prison_escape": "Prison escape",
	"restricted_ore": "Mining restricted ore", "hunter_kill": "Killing a licensed bounty hunter", "trespass": "Trespass", "illegal_mining": "Unlicensed mining", "reckless": "Reckless flying",
	"salvage": "Unlicensed salvage", "sat_theft": "Stealing a satellite", "high": "High in public"}

var rng := RandomNumberGenerator.new()
var tick := 0.0
var hunter_t := 180.0
var hack_t := 0.0
var dock_noted := false            # reminded about fines this docking
var warned_arrest := false
var resp := {}                     # 6.4: a dispatched response {wi, t, eta, warned, fac}

func _init(game):
	g = game
	rng.seed = 90210

func connect_bus():
	g.bus.crime.connect(on_crime)
	g.bus.location_entered.connect(_on_enter)
	g.bus.ship_destroyed.connect(_on_destroyed)

# ------------------------------------------------------------------ store

func store_default() -> Dictionary:
	return {"wanted": {}, "fines": {}, "clean": {}, "prison": {}, "record": [], "served": 0, "escapes": 0, "merits": 0,
		"pursuit": {}, "wide": {}, "spread": {}, "hunters_killed": 0, "hunter_packs": 0, "paid": 0.0, "surrenders": 0, "arrests": 0, "recaptured": 0, "escaped": {}, "wiped": 0, "been": {}}

func store_migrate(_s: Dictionary, _from_version: int):
	pass

func st() -> Dictionary:
	return g.stores.section(self)

# ---------------------------------------------------------- jurisdictions

func here() -> int:
	return g.db.system_of(int(g.S.current))

## Your wanted level in system si: its own record, or the faction-wide
## record of the law that runs there, whichever is higher.
func wanted(si := -1) -> int:
	if si < 0:
		si = here()
	var w := local_wanted(si)
	var wide: Dictionary = st().get("wide", {})
	if not wide.is_empty() and g.get("authority") != null:
		var k: String = g.authority.key_of(si)
		if wide.has(k):
			w = maxi(w, int(wide[k].lvl))
	return maxi(w, PRISON_LEVEL) if on_the_run(si) else w

## Broken out of this system's law's prison, and still on its files?
func on_the_run(si: int) -> bool:
	var ran: Dictionary = st().get("escaped", {})
	return not ran.is_empty() and g.get("authority") != null and ran.has(g.authority.key_of(si))

## Your file is gone: every record this law kept on you goes with it.
func wipe_file(k := "concord"):
	var s := st()
	s.escaped.erase(k)
	for si in wide_systems(k):
		s.wanted.erase(str(si))
		s.fines.erase(str(si))
		s.clean.erase(str(si))
	s.wide.erase(k)
	s.spread.erase(k)
	s.wiped = int(s.get("wiped", 0)) + 1
	clear_hunters()
	g.authority.refresh()
	tell({"id": "clear", "icon": "chip", "col": Color("#7fe3b4"), "cap": "%s records" % law_title(k), "title": {"clans": "Page burned", "swarm": "Scent forgotten"}.get(k, "File deleted"),
		"body": "As far as the %s, you were never in %s." % [{"clans": "Clans know", "swarm": "Swarm knows"}.get(k, "Concord knows"), str(house(k).name)]})

## The record kept in system si itself.
func local_wanted(si: int) -> int:
	return int(st().wanted.get(str(si), 0))

func max_wanted() -> int:
	var m := 0
	for k in st().wanted:
		m = maxi(m, int(st().wanted[k]))
	for k in st().get("wide", {}):
		m = maxi(m, int(st().wide[k].lvl))
	return m if st().get("escaped", {}).is_empty() else maxi(m, PRISON_LEVEL)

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
	return BOUNTY_PER_LEVEL * float(m) if m >= 2 else 0.0

# ----------------------------------------------------------------- crimes

## Put a law notice on screen (ui/law_card.gd has the fields).
func tell(d: Dictionary):
	if d.get("alarm", false):
		g.S.stats["alerts"] = int(g.S.stats.get("alerts", 0)) + 1
	if g.get("law_card") != null:
		g.law_card.push(d)

func sys_name(si: int) -> String:
	return str(g.galaxy.sys(si).name)

## Notice facts for wanted level n in system si: what happens to you now.
func level_facts(n: int, si: int) -> Array:
	var who := responder_name(si)
	if n >= PRISON_LEVEL:
		return [["badge", "%s attack on sight%s" % [who, ". Docking here means arrest" if jailer(si) != "" else ""]], ["cell", "Caught: about %d minutes in %s" % [int(round(float(SENTENCE[mini(n, 5)]) / 60.0)), str(house(keeper(si)).name)] if not house(keeper(si)).has("held") else "Caught: they keep you in the Larder, and nobody serves time there"],
			["combat", "Hunters want the ₢%s on your head" % g.fmt(bounty_on_you())]]
	if n == 2:
		return [["badge", "%s attack on sight in this system" % who], ["coin", "Pay ₢%s at a Security office to clear it" % g.fmt(record_cost(si))]]
	return [["scan", "%s will scan you when they can" % who], ["coin", "Pay ₢%s at a Security office, or stay clean for %d minutes" % [g.fmt(record_cost(si)), int(DECAY_1 / 60.0)]]]

## A new wanted level: the badges light up from the old one.
func tell_wanted(si: int, before: int, icon: String, body: String):
	var n := wanted(si)
	tell({"id": "wanted", "icon": icon, "col": Color("#ff5468") if n >= 2 else Color("#ffe14d"), "cap": sys_name(si),
		"title": "Warrant for arrest" if n >= PRISON_LEVEL else "Wanted level %d" % n, "body": body, "from": before, "to": n,
		"facts": level_facts(n, si), "secs": 7.0, "alarm": true})

## Would anyone report a crime at planet wi, position p?
func witnessed(wi: int, p: Vector2, kind := "assault") -> bool:
	return witness(wi, p, kind) != ""

## Who reports a crime at planet wi, position p ("" when nobody does).
## Every eye is a real thing near you; nobody watches where nobody patrols.
## Sensors, cameras and the satellite ring (flight/watch.gd) only know an
## attack when they see one: anything quieter takes a patrol, a relay or a
## passing pilot.
func witness(wi: int, p: Vector2, kind := "assault") -> String:
	var si: int = g.db.system_of(wi)
	var cov: float = g.authority.coverage_at(wi, p)
	if cov <= 0.0:
		return ""
	for o in g.S.worlds[wi].get("warships", []):
		if o.get("police", false) and o.p.distance_to(p) < POLICE_EYE:
			return "a patrol"
	var attack := kind in ATTACKS
	var sp: Array = g.exchange.spots(wi) if g.get("exchange") != null else []
	if attack and not sp.is_empty() and g.universe.has_station(wi) and p.distance_to(Vector2(sp[0])) < STATION_EYE:
		return "station sensors"
	if attack and wi == g.universe.station_planet(si) and g.get("gates") != null:
		for gt in g.gates.of_system(si):
			if p.distance_to(Vector2(gt.p)) < GATE_EYE:
				return "gate cameras"
	for s in g.universe.sites(wi):
		if str(s.kind) == "relay" and not relay_down(str(s.id)) and p.distance_to(Vector2(s.p)) < RELAY_EYE:
			return "a comms relay"
	if attack and g.watch.inside(wi, p):
		return "the satellite ring"
	if g.get("traffic") != null:
		for a in g.traffic.agents_in(wi):
			if str(a.get("role", "")) == "bandit":
				continue
			var at = g.traffic.where(a)[0]
			if at != null and (at as Vector2).distance_to(p) < TRAFFIC_EYE:
				return "a passing pilot"
	return ""

func relay_down(id: String) -> bool:
	var ss: Dictionary = g.universe.site_state(id)
	return float(g.S.play_time) < float(ss.get("down_until", -1.0))

## Bus handler: {kind, wi, p, victim, amount, witnessed (optional)}.
func on_crime(info: Dictionary):
	var kind := str(info.get("kind", ""))
	if not CRIMES.has(kind) or in_prison():
		return
	var wi := int(info.get("wi", g.S.current))
	var si: int = g.db.system_of(wi)
	var c := penalty(kind, si)
	if c.is_empty():
		return      # legal under this system's authority
	var p: Vector2 = info.get("p", g.S.player)
	var by := ""
	if info.has("witnessed"):
		by = str(info.get("by", "the authorities")) if bool(info.witnessed) else ""
	else:
		by = witness(wi, p, kind)
	if by == "":
		return
	var rec: Array = st().record
	rec.append({"kind": kind, "si": si, "t": float(g.S.play_time), "by": by, "auth": g.authority.key_of(si) if g.get("authority") != null else ""})
	if rec.size() > 30:
		rec.pop_front()
	if int(c[0]) > 0:
		var before := wanted(si)
		# repeat assaults while already wanted don't stack: it takes a worse crime
		var add := int(c[0])
		if kind == "assault" and before >= 1:
			add = 0
		set_wanted(si, maxi(local_wanted(si), before + add))
		if g.get("reputation") != null:
			g.reputation.on_crime(kind, si, str(info.get("victim", "")), wanted(si) - before)
		if wanted(si) > before:
			tell_wanted(si, before, LawKit.crime_icon(kind), "%s, reported by %s." % [CRIME_NAMES[kind], by])
		queue_spread(si)
	else:
		if g.get("reputation") != null:
			g.reputation.on_crime(kind, si, str(info.get("victim", "")), 0)
		var amt: float = (float(c[1]) + float(info.get("amount", 0.0))) * g.runs.fine_mult() * g.bonds.deeds.fine_k()
		var f: Dictionary = st().fines.get(str(si), {"amount": 0.0, "since": float(g.S.play_time)})
		f.amount = float(f.amount) + amt
		st().fines[str(si)] = f
		tell({"id": "fine", "icon": LawKit.crime_icon(kind), "col": Color("#f6e3a6"), "cap": sys_name(si), "title": "Fined ₢%s" % g.fmt(amt),
			"body": "%s, reported by %s." % [CRIME_NAMES[kind], by], "facts": [["coin", "You owe ₢%s here. Pay at a station's Security office" % g.fmt(float(f.amount))],
			["alert", "Unpaid, it becomes a warrant in %d minutes" % maxi(1, int(ceil((float(f.since) + FINE_GRACE - float(g.S.play_time)) / 60.0)))]]})

## [wanted, fine] for an act in system si under its authority; [] if legal.
func penalty(kind: String, si: int) -> Array:
	if g.get("authority") != null and not g.db.data.get("AUTHORITIES", {}).is_empty():
		return g.authority.penalty(kind, si)
	var c: Array = CRIMES.get(kind, [])
	return [] if c.is_empty() or (int(c[0]) <= 0 and float(c[1]) <= 0.0) else c

func report(kind: String, wi := -1, p := Vector2.INF, extra := {}):
	if wi < 0:
		wi = int(g.S.current)
	if p == Vector2.INF:
		p = g.S.player
	var info := {"kind": kind, "wi": wi, "p": p}
	info.merge(extra, true)
	g.bus.emit_event("crime", info)

# ------------------------------------------------------- docking / fines

## Docked at a station: a reminder about what you owe, and arrest when the
## local law wants you at prison level.
func on_dock():
	var si := here()
	if wanted(si) >= PRISON_LEVEL and jailer(si) != "" and g.universe.has_station(int(g.S.current)) \
			and str(g.fuel.pump().get("key", "")) in ["station", "hub"] and not (g.get("scenes") != null and g.scenes.in_mode()):
		arrest()
		return
	if not dock_noted and record_total() > 0.0:
		dock_noted = true
		tell({"id": "owe", "icon": "coin", "col": Color("#f6e3a6"), "cap": "Security office", "title": "You owe ₢%s" % g.fmt(record_total()),
			"body": "Pay at the Security office on the concourse." if desk_here() else "Pay at any lawful station's Security office."})

## Settling a wanted level at a security desk, per level (wanted 1-2).
func settle_fee() -> float:
	return 1500.0

## What clearing one jurisdiction's record costs (ones at prison level
## can't be paid off: that is a warrant for arrest), the faction-wide record
## of its law included.
func record_cost(si: int) -> float:
	var c := local_cost(si)
	if g.get("authority") != null:
		c += wide_fee(g.authority.key_of(si), {si: local_cost(si) > 0.0 or local_wanted(si) == 0})
	return c

## Fines and the settlement of system si's own warrant.
func local_cost(si: int) -> float:
	var c := fines(si)
	var w := local_wanted(si)
	if w > 0 and w < PRISON_LEVEL:
		c += settle_fee() * float(w)
	return c

## Settling a faction-wide record (law key k): free when its home record is
## being settled too (cleared: {si: true}), nothing when it is prison level.
func wide_fee(k: String, cleared := {}) -> float:
	var w: Dictionary = st().get("wide", {}).get(k, {})
	if w.is_empty() or int(w.lvl) >= PRISON_LEVEL or cleared.has(int(w.from)):
		return 0.0
	return settle_fee() * float(w.lvl)

## Every jurisdiction you owe something in: [si, ...].
func owed_systems() -> Array:
	var out := {}
	for k in st().fines:
		out[int(k)] = true
	for k in st().wanted:
		if int(st().wanted[k]) < PRISON_LEVEL:
			out[int(k)] = true
	var arr: Array = out.keys()
	arr.sort()
	return arr

func record_total() -> float:
	var t := 0.0
	var cleared := {}
	for si in owed_systems():
		t += local_cost(int(si))
		if local_wanted(int(si)) < PRISON_LEVEL:
			cleared[int(si)] = true
	for k in st().get("wide", {}):
		t += wide_fee(str(k), cleared)
	return t

## A Security office here: lawful stations only (Outer Rim freeports keep
## no records).
func desk_here() -> bool:
	return g.universe.lawful(here())

## Why you can't pay off a record now ("" when you can).
func pay_lock(si := -1) -> String:
	if in_prison():
		return "You are in prison"
	if not desk_here():
		return "No Security office in lawless space"
	if on_the_run(here() if si < 0 else si):
		return "You broke out of prison: no fee settles that"
	var c := record_total() if si < 0 else record_cost(si)
	if c <= 0.0:
		return "Nothing to pay"
	if float(g.S.credits) < c:
		return "Need ₢%s" % g.fmt(c)
	return ""

## Pay fines and settle warrants below prison level: one system, or every
## system when si < 0. Clears those records.
func pay_record(si := -1) -> bool:
	if pay_lock(si) != "":
		return false
	var list: Array = owed_systems() if si < 0 else [si]
	var total := 0.0
	var cleared := {}
	for s2 in list:
		var k := int(s2)
		total += local_cost(k)
		st().fines.erase(str(k))
		if local_wanted(k) < PRISON_LEVEL:
			set_wanted(k, 0)
			cleared[k] = true
	# faction-wide records: settled with their home record, or paid here
	var wide: Dictionary = st().get("wide", {})
	var keys: Array = wide.keys() if si < 0 else ([g.authority.key_of(si)] if g.get("authority") != null else [])
	for wk in keys:
		if not wide.has(wk) or int(wide[wk].lvl) >= PRISON_LEVEL:
			continue
		total += wide_fee(str(wk), cleared)
		wide.erase(wk)
	var sp: Dictionary = st().get("spread", {})
	for sk in sp.keys():
		if cleared.has(int(sp[sk].from)):
			sp.erase(sk)
	g.S.credits = float(g.S.credits) - total
	st().paid = float(st().get("paid", 0.0)) + total
	if g.get("orgs") != null and total > 0.0:
		g.orgs.on_fines(list)
	tell({"id": "clear", "icon": "law", "col": Color("#7fe3b4"), "cap": "Security office", "title": "Record cleared" if record_total() <= 0.0 and max_wanted() == 0 else "Case closed",
		"body": "Paid ₢%s in fines and settlements." % g.fmt(total), "secs": 4.0})
	return true

## Station security takes you in (wanted 3+ docking in their jurisdiction).
func arrest():
	st().arrests = int(st().get("arrests", 0)) + 1
	var k := jailer(here())
	imprison(1.0, str(house(k).takes), k)

func surrender_lock() -> String:
	if in_prison():
		return "You are already in prison"
	if max_wanted() < PRISON_LEVEL:
		return "Nothing to surrender for: pay fines at a Security office" if max_wanted() > 0 else "You are not wanted"
	return ""

## Give yourself up: a shorter sentence than being caught.
func surrender() -> bool:
	if surrender_lock() != "":
		return false
	st().surrenders = int(st().get("surrenders", 0)) + 1
	imprison(SURRENDER_CUT)
	return true

# ------------------------------------------------------------------ prison

func in_prison() -> bool:
	return st().prison.get("on", false)

## The prison that holds you, or the one law `k` runs.
func house(k := "") -> Dictionary:
	return HOUSES.get(k if k != "" else str(st().prison.get("by", "concord")), HOUSES.concord)

## Whose warrant one from system si is: the Clans', the Swarm's, or the
## Concord's, who hold everybody else's prisoners for them.
func keeper(si: int) -> String:
	return keeper_of(g.authority.key_of(si)) if g.get("authority") != null else "concord"

## The same for a law's key (authority.gd).
static func keeper_of(k: String) -> String:
	return k if HOUSES.has(k) else "concord"

## Who would arrest you in system si ("" where nobody does).
func jailer(si: int) -> String:
	if keeper(si) != "concord":
		return keeper(si) if g.authority.coverage(si) > 0.0 else ""
	return "concord" if g.universe.lawful(si) else ""

## The highest warrant that law `k` holds you for.
func wanted_by(k: String) -> int:
	var m := 0
	for si in st().wanted:
		if keeper(int(si)) == k:
			m = maxi(m, int(st().wanted[si]))
	for w in st().get("wide", {}):
		if keeper_of(str(w)) == k:
			m = maxi(m, int(st().wide[w].lvl))
	for w in st().get("escaped", {}):
		if keeper_of(str(w)) == k:
			m = maxi(m, PRISON_LEVEL)
	return m

## Go down here and this law locks you up ("" when none would).
func arrests_here() -> String:
	var k := jailer(here())
	return k if k != "" and wanted_by(k) >= PRISON_LEVEL else ""

func prison_wi() -> int:
	return g.universe.station_planet(int(house().si))

func yard() -> Vector2:
	var rg: Dictionary = g.rocks.ring(prison_wi())
	return rg.c + Vector2(0, float(rg.r))

## A sentence of more than ten minutes, as it was at its longest.
func long_stretch() -> bool:
	return maxf(float(st().prison.get("full", 0.0)), sentence()) > LONG_STRETCH

## In a prison with no sentence to serve: you are there until you get out.
func held() -> bool:
	return in_prison() and house().has("held")

func sentence() -> float:
	return float(st().prison.get("left", 0.0))

## Called by pilot.die: true if you go to prison instead of the med bay.
func on_player_death(_by: String) -> bool:
	if in_prison():
		# shot down in the yard or during a break: the guards drag you back
		g.S.relaunch = 0.0
		if breaking():
			finish_break(false, "shot down")
		else:
			g.S.player = yard()
			g.S.velocity = Vector2.ZERO
		return true
	var k := arrests_here()
	if k == "":
		return false                  # nobody out there to arrest you
	imprison(1.0, "", k)
	return true

## by: the law that takes you in (a key of HOUSES), else whoever wants you most.
func imprison(mult := 1.0, how := "", by := ""):
	if by == "":
		by = arrests_here()
	if by == "":
		by = "concord"
		for k in HOUSES:
			if wanted_by(k) > wanted_by(by):
				by = k
	if g.get("law_card") != null:
		g.law_card.clear()      # what they were chasing you for is settled now
	if g.get("records") != null:
		g.records.lapse(by)
	var lvl := maxi(1, wanted_by(by))
	var s := st()
	var crimes: Array = LawKit.charges(g, -1, 6)
	var secs := float(SENTENCE[mini(lvl, SENTENCE.size() - 1)]) * mult if not house(by).has("held") else 0.0
	s.prison = {"on": true, "left": secs, "full": secs, "merits": 0, "rest": false, "by": by}
	for d in [s.wanted, s.fines]:           # settled: what this law had on you, not the other's
		for si in d.keys():
			if keeper(int(si)) == by:
				d.erase(si)
	for d in [s.wide, s.spread]:
		for k in d.keys():
			if keeper_of(str(k)) == by:
				d.erase(k)
	s.pursuit = {}
	s.been[by] = true
	resp = {}
	clear_hunters()
	g.S.relaunch = 0.0
	var ore: int = g.total(g.S.cargo)
	var taken := {}
	impound_hold(taken)
	var pw := prison_wi()
	if int(g.S.current) != pw:
		g.progress.open_system(int(house().si))      # they take you there whether you knew the way or not
		g.travel(pw)
	g.S.player = yard()
	g.S.velocity = Vector2.ZERO
	if how == "":
		how = ("You turned yourself in: a quarter off the sentence." if not held() else "You turned yourself in.") if mult < 1.0 else "You were caught."
	var facts: Array = [["cell", "%s. Sleep and time runs %d times faster" % [str(house().work), int(REST_SPEED)]]]
	if held():
		facts = [["cell", str(house().work)], ["badge", "The others in the comb know the place. Talk to them"]]
	else:
		facts.append(["badge", "Somebody in there may know another way out" if long_stretch() else "Talk to the other inmates. They know the place"])
	if ore > 0:
		facts.push_front(["crate", "%d ore impounded" % ore])
	tell({"id": "booked", "icon": "cuffs", "photo": true, "plate": "%s %04d" % [str(house().plate), 1000 + rng_plate()], "col": Color("#ff5468"), "cap": "%s  ·  booked" % str(house().title), "title": "%d minutes" % int(ceil(sentence() / 60.0)) if not held() else "No sentence",
		"body": how, "crimes": crimes, "goods": taken, "goods_cap": "Seized", "facts": facts, "from": lvl, "to": lvl, "secs": 12.0, "hold": true, "alarm": true})

## The inmate number on the booking photo: the same for the same record.
func rng_plate() -> int:
	return (int(st().arrests) * 37 + int(st().served) * 113 + int(st().escapes) * 271) % 9000

## Intake: the ore already in your hold is impounded (only ore mined in the
## yard earns merits; a full hold used to buy your way out at once), and
## goods banned under Concord law in the open hold are confiscated. A
## smuggler's hidden compartment goes unsearched. Returns a note, or "";
## found takes what was confiscated.
func impound_hold(found := {}) -> String:
	var ore: int = g.total(g.S.cargo)
	for i in range(g.S.cargo.size()):
		g.S.cargo[i] = 0
	if g.get("contraband") != null:
		g.contraband._take_illegal(g.contraband.st().hold, found, int(house().si))
	var n := 0
	for k in found:
		n += int(found[k])
	if n > 0:
		g.contraband.st().confiscated = int(g.contraband.st().get("confiscated", 0)) + n
	var bits: Array = []
	if ore > 0:
		bits.append("%d ore impounded" % ore)
	if n > 0:
		bits.append("%d units of contraband confiscated" % n)
	return ("Intake search: " + ", ".join(bits)) if not bits.is_empty() else ""

func release(escaped: bool):
	var s := st()
	var pos: Vector2 = g.S.player
	var by := str(s.prison.get("by", "concord"))
	var out := yard()
	remove_guards()
	s.prison = {}
	if in_cells() and not g.scenes.busy():
		g.scenes.exit({"exit_label": "RELEASED", "exit_sub": "%s gate" % str(house(by).name)})
	if escaped:
		s.escapes = int(s.escapes) + 1
		s.escaped[by] = float(g.S.play_time)
		g.news.report("crime", "Breakout from %s: the guards are one prisoner short" % str(house(by).name), [here()], {"hist": true})
		g.S.player = pos if pos.distance_to(out) > YARD_RADIUS else out + Vector2(0, YARD_RADIUS + 200.0)
		set_wanted(here(), 0)
		report("prison_escape", -1, Vector2.INF, {"witnessed": true, "victim": "police"})
	else:
		s.served = int(s.served) + 1
		s.escaped.erase(by)
		g.S.player = Vector2(0, 60)
		if house(by).has("held"):
			tell({"id": "clear", "icon": "cell", "col": Color("#7fe3b4"), "cap": str(house(by).title), "title": "Bought out", "body": "They have been paid, so they have forgotten you. Your ship is on the pad."})
		else:
			tell({"id": "clear", "icon": "cell", "col": Color("#7fe3b4"), "cap": str(house(by).title), "title": "Sentence served", "body": "Your ship is out of the impound and your record is clean."})
		if g.get("reputation") != null and not house(by).has("held"):
			g.reputation.change(g.reputation.law_faction(int(house(by).si)), 2.0, "served your sentence")
	g.S.velocity = Vector2.ZERO
	g.waypoint = null

# ------------------------------------------------------------ prison break

func breaking() -> bool:
	return in_prison() and st().prison.has("brk")

## Soft-soled shoes over the prison shop's counter: guards take twice as long
## to notice you. The merits stop counting toward your release.
func soles_lock() -> String:
	var pr: Dictionary = st().prison
	if not in_prison():
		return "Not in prison"
	if pr.get("soles", false):
		return "You have a pair"
	if int(pr.get("merits", 0)) < SOLES_MERITS:
		return "Needs %d merits (you have %d)" % [SOLES_MERITS, int(pr.get("merits", 0))]
	return ""

func buy_soles() -> bool:
	if soles_lock() != "":
		g.notify(soles_lock(), Color("#ffb347"))
		return false
	var pr: Dictionary = st().prison
	pr.merits = int(pr.merits) - SOLES_MERITS
	pr.left = float(pr.left) + SOLES_MERITS * MERIT_SECONDS
	pr.soles = true
	g.notify("Soft soles, for %d merits" % SOLES_MERITS, Color("#ffd27a"))
	return true

## A guard walked you back to your cell.
func caught_out():
	var pr: Dictionary = st().prison
	if held():
		caught_again()
		g.notify("They put you back in your cell", Color("#ff6b4a"))
		return
	pr.left = float(pr.left) + CAUGHT_TIME
	pr.full = maxf(float(pr.get("full", 0.0)), float(pr.left))
	g.notify("Back in your cell, with %d s added" % int(CAUGHT_TIME), Color("#ff6b4a"))

## Down the vent: from here the clock stands still until you are out or caught.
func breakout_started():
	st().prison.loose = true
	st().prison.rest = false

func loose() -> bool:
	return in_prison() and bool(st().prison.get("loose", false))

## Out of the shafts onto the ice (planets/prison_run.gd).
func run_outside() -> bool:
	if not loose() or g.get("scenes") == null:
		return false
	var run = load("res://src/planets/prison_run.gd")
	g.sites.ensure_mode()
	return g.scenes.switch("surface", {"label": "OUTSIDE", "sub": "Gravelock", "site": run.SITE, "run": run.contract(), "site_key": str(run.SITE.key)})

## Aboard your ship, out on the ice: the flight leg. It takes off over the yard.
func foot_escape() -> bool:
	if not in_prison() or breaking():
		return false
	g.S.player = yard()
	g.S.velocity = Vector2.ZERO
	return start_break()

func start_break() -> bool:
	var pr: Dictionary = st().prison
	pr.rest = false
	var dir := Vector2.from_angle(rng.randf() * TAU)
	var to: Vector2 = (yard() + dir * (YARD_RADIUS + BREAK_DIST)).round()
	pr.brk = {"t": BREAK_TIME, "to": to}
	var wi := int(g.S.current)
	for i in range(BREAK_GUARDS):
		var o: Dictionary = g.combat.spawn(wi, str(house().fac), "interceptor" if i > 0 else "frigate", yard() + Vector2.from_angle(TAU * i / float(BREAK_GUARDS)) * YARD_RADIUS * 0.6)
		o.police = true
		o.aggro = true
		o.prison_guard = true
		o.home = o.p
	g.set_waypoint(to)
	tell({"id": "break", "icon": "cell", "col": Color("#ffe14d"), "cap": str(house().title), "title": "Breakout", "body": "Reach the marked exit in %d seconds, before the guards bring you down." % int(BREAK_TIME), "alarm": true})
	return true

func remove_guards():
	var wi := prison_wi()
	if wi < 0 or wi >= g.S.worlds.size():
		return
	var w: Dictionary = g.S.worlds[wi]
	for o in w.get("warships", []).duplicate():
		if o.get("prison_guard", false):
			w.warships.erase(o)

## End a break: free (made it out) or recaptured (sentence grows).
func finish_break(ok: bool, why := ""):
	if not breaking():
		return
	if ok:
		var h := house()
		release(true)
		tell({"id": "free", "icon": "cell", "col": Color("#ffe14d"), "cap": str(h.title), "title": "You broke out", "body": str(h.free)})
		return
	recapture(why)

## Caught: on foot (knocked out in the prison) or in the flight leg. Back to
## the cells with the sentence RECAPTURE_MULT longer.
func recapture(why := ""):
	if not in_prison():
		return
	var pr: Dictionary = st().prison
	pr.erase("brk")
	pr.erase("loose")
	pr.erase("code")               # they change it
	pr.erase("charge")
	pr.erase("set")
	pr.erase("blown")
	pr.rest = false
	pr.left = float(pr.left) * RECAPTURE_MULT
	pr.full = maxf(float(pr.get("full", 0.0)), float(pr.left))
	st().recaptured = int(st().get("recaptured", 0)) + 1
	remove_guards()
	g.S.player = yard()
	g.S.velocity = Vector2.ZERO
	g.waypoint = null
	var line := (why.left(1).to_upper() + why.substr(1) + ". ") if why != "" else ""
	if held():
		tell({"id": "caught", "icon": "cuffs", "col": Color("#ff5468"), "cap": str(house().title), "title": "Back in the comb", "body": line + "They want you alive, and your wall has grown shut again.", "alarm": true})
		caught_again()
		return
	tell({"id": "caught", "icon": "cuffs", "col": Color("#ff5468"), "cap": str(house().title), "title": "Recaptured", "body": "%sYour sentence is now %d minutes." % [line, int(ceil(sentence() / 60.0))], "alarm": true})

## The Larder: after RANSOM_AFTER times somebody makes them an offer for you.
func caught_again():
	var pr: Dictionary = st().prison
	pr.tries = int(pr.get("tries", 0)) + 1
	pr.erase("torn")
	if int(pr.tries) == RANSOM_AFTER:
		tell({"id": "ransom", "icon": "coin", "col": Color("#f6e3a6"), "cap": "Vharr Gate", "title": "Somebody will buy you out", "secs": 12.0,
			"body": "A trader at Vharr Gate has asked the Swarm what you would cost.", "facts": [["coin", "₢%s, and they let you go with a clean record" % g.fmt(ransom())], ["cell", "Say yes at the feeder in the comb, or keep trying"]]})

func ransom_open() -> bool:
	return held() and not breaking() and int(st().prison.get("tries", 0)) >= RANSOM_AFTER

func ransom() -> float:
	return minf(RANSOM, maxf(0.0, floorf(float(g.S.credits))))

func pay_ransom() -> bool:
	if not ransom_open():
		return false
	g.S.credits = float(g.S.credits) - ransom()
	release(false)
	return true

func set_rest(on: bool):
	if not in_prison() or breaking():
		return
	st().prison.rest = on
	g.S.velocity = Vector2.ZERO

func step_prison(dt: float):
	var pr: Dictionary = st().prison
	if breaking():
		var b: Dictionary = pr.brk
		b.t = float(b.t) - dt
		if (g.S.player as Vector2).distance_to(b.to) < 160.0:
			finish_break(true)
			return
		if float(b.t) <= 0.0:
			finish_break(false, "out of time")
		return
	var sc = g.get("scenes")
	if loose():
		# in the shafts or on the ice (a save made there starts in the cell again)
		if sc != null and not sc.in_mode() and not sc.busy():
			pr.erase("loose")
		return
	var resting: bool = pr.get("rest", false)
	if not held():
		pr.left = float(pr.left) - dt * (REST_SPEED if resting else 1.0)
	g.S.velocity = Vector2.ZERO
	if float(pr.left) <= 0.0 and not held():
		release(false)
		return
	# you serve on foot: back into the cells whenever nothing else is on screen
	if sc != null and not sc.in_mode() and not sc.busy():
		enter_cells()

## The on-foot prison scene (registered on first use: scenes is made later).
func ensure_mode():
	var sc = g.get("scenes")
	if sc != null and not sc.modes.has(PRISON_MODE):
		sc.register_mode(PRISON_MODE, {"scene": PRISON_SCENE, "sequence": "fade", "exit_sequence": "fade", "keep_sim": true, "far": true})
		for m in [[SHAFT_MODE, SHAFT_SCENE], [MINE_MODE, "res://src/stations/mine_prison.gd"], [DRIFT_MODE, "res://src/stations/mine_drift.gd"], [RIDE_MODE, "res://src/stations/mine_ride.gd"],
				[LARDER_MODE, "res://src/stations/larder.gd"], [GULLET_MODE, "res://src/stations/larder_gullet.gd"], [SPLIT_MODE, "res://src/stations/larder_split.gd"]]:
			sc.register_mode(m[0], {"scene": m[1], "sequence": "fade", "exit_sequence": "fade", "keep_sim": true, "far": true})

func enter_cells() -> bool:
	if not in_prison() or breaking():
		return false
	ensure_mode()
	return g.scenes.enter(str(house().mode), {"label": str(house().name).to_upper(), "sub": str(house().custody)})

func in_cells() -> bool:
	return g.get("scenes") != null and g.scenes.mode in [PRISON_MODE, MINE_MODE, LARDER_MODE]

## Work done in prison (prison.gd): merits off the sentence.
func add_merits(n: int):
	var pr: Dictionary = st().prison
	if not in_prison() or n <= 0:
		return
	pr.merits = int(pr.get("merits", 0)) + n
	st().merits = int(st().get("merits", 0)) + n
	pr.left = float(pr.left) - MERIT_SECONDS * n

## The prison yard is the flight border while you serve.
func border_override() -> Array:
	if not in_prison():
		return []
	if breaking():
		return [yard(), YARD_RADIUS + BREAK_DIST + 400.0]
	return [yard(), YARD_RADIUS]

# ------------------------------------------------ records that spread (6.4)

## The authority behind system si's law, if it keeps records across its
## space (it belongs to a faction): its law key, else "".
func wide_key(si: int) -> String:
	if g.get("authority") == null:
		return ""
	if str(g.authority.of(si).get("faction", "")) == "":
		return ""
	return g.authority.key_of(si)

## The systems a faction-wide record under law key k reaches.
func wide_systems(k: String) -> Array:
	var out: Array = []
	for si in range(g.db.systems.size()):
		if g.authority.key_of(si) == k:
			out.append(si)
	return out

func law_title(k: String) -> String:
	var fac := str(g.authority.get_auth(k).get("faction", ""))
	return {"concord": "Concord", "rust": "Clan", "vharr": "Swarm"}.get(fac, str(g.authority.get_auth(k).get("name", k)))

## How long a report from system si takes to reach the rest of its law's
## space: slower with no working comms relay to send it.
func spread_delay(si: int) -> float:
	for wi in g.galaxy.planets_of(si):
		for s in g.universe.sites(int(wi)):
			if str(s.kind) == "relay" and not relay_down(str(s.id)):
				return SPREAD_TIME
	return SPREAD_TIME * SPREAD_SLOW

## A warrant of SPREAD_MIN+ in system si: its law's other systems hear of it
## after a delay, one level lower.
func queue_spread(si: int):
	var lw := local_wanted(si)
	var k := wide_key(si)
	if lw < SPREAD_MIN or k == "" or wide_systems(k).size() < 2:
		return
	var lvl := lw - SPREAD_DROP
	var wide: Dictionary = st().wide
	if int(wide.get(k, {}).get("lvl", 0)) >= lvl:
		return
	var sp: Dictionary = st().spread
	if sp.has(k):
		sp[k].lvl = maxi(int(sp[k].lvl), lvl)
		return
	var d := spread_delay(si)
	sp[k] = {"lvl": lvl, "from": si, "at": float(g.S.play_time) + d}
	tell({"id": "spread", "icon": "news", "col": Color("#ffe14d"), "cap": "%s space" % law_title(k), "title": "Word is spreading",
		"body": "All %s space will know in about %d minutes unless you settle it here first." % [law_title(k), maxi(1, int(round(d / 60.0)))]})

func spread_left(si := -1) -> float:
	var k := wide_key(here() if si < 0 else si)
	var sp: Dictionary = st().get("spread", {})
	if k == "" or not sp.has(k):
		return -1.0
	return maxf(0.0, float(sp[k].at) - float(g.S.play_time))

func step_spread(dt1: float):
	var sp: Dictionary = st().spread
	for k in sp.keys():
		var e: Dictionary = sp[k]
		if float(g.S.play_time) < float(e.at):
			continue
		sp.erase(k)
		var wide: Dictionary = st().wide
		if int(wide.get(k, {}).get("lvl", 0)) >= int(e.lvl):
			continue
		wide[k] = {"lvl": int(e.lvl), "from": int(e.from), "since": float(g.S.play_time)}
		tell({"id": "wide", "icon": "galaxy", "col": Color("#ff5468") if int(e.lvl) >= 2 else Color("#ffe14d"), "cap": "%s space" % law_title(k), "title": "Wanted everywhere",
			"body": "Your warrant has reached all %d %s systems." % [wide_systems(k).size(), law_title(k)], "from": int(e.lvl), "to": int(e.lvl), "alarm": true})
	# a faction-wide wanted 1 fades like a local one
	var wide2: Dictionary = st().wide
	for k in wide2.keys():
		wide2[k].since = float(wide2[k].get("since", 0.0))
		if int(wide2[k].lvl) <= 1 and float(g.S.play_time) - float(wide2[k].since) > DECAY_1:
			wide2.erase(k)
			g.notify("Your %s-wide record has lapsed" % law_title(k), Color("#8fe07a"))

## Lines for the record pages: [text, true when it is a warrant to fear].
func wide_lines() -> Array:
	var out: Array = []
	for k in st().get("wide", {}):
		var w: Dictionary = st().wide[k]
		out.append(["Wanted %d across %s space (%d systems, from %s)" % [int(w.lvl), law_title(k), wide_systems(k).size(), g.galaxy.sys(int(w.from)).name], int(w.lvl) >= 2])
	for k in st().get("spread", {}):
		var e: Dictionary = st().spread[k]
		var left := maxf(0.0, float(e.at) - float(g.S.play_time))
		out.append(["Report from %s reaches the rest of %s space in %d:%02d (wanted %d there): settle it first" % [g.galaxy.sys(int(e.from)).name, law_title(k), int(left) / 60, int(left) % 60, int(e.lvl)], false])
	return out

# ----------------------------------------------------------------- police

## Does the local law send forces after a wanted pilot in system si?
## Lawful space does; so do the Clans and the Swarm where they patrol.
func responds(si: int) -> bool:
	if g.universe.lawful(si):
		return true
	if g.get("authority") == null:
		return false
	return str(g.authority.of(si).get("faction", "")) != "" and g.authority.coverage(si) > 0.0

## Whose ships answer: the law's faction, or port security for independents.
func responder_fac(si: int) -> String:
	var f := str(g.authority.of(si).get("faction", "")) if g.get("authority") != null else ""
	return f if f != "" else "concord"

func responder_name(si: int) -> String:
	var f := str(g.authority.of(si).get("faction", "")) if g.get("authority") != null else ""
	return RESPONDERS.get(f, RESPONDERS[""])

## Seconds until the local force reaches you at planet wi, position p:
## quicker where coverage is high, slower the further you are from their
## station and gates, and slower on a planet without the station.
func response_eta(wi: int, p: Vector2, lvl := -1) -> float:
	var si: int = g.db.system_of(wi)
	if lvl < 0:
		lvl = wanted(si)
	var cov: float = g.authority.coverage(si) if g.get("authority") != null else 50.0
	var t := RESP_BASE + maxf(0.0, 100.0 - cov) * RESP_PER_COV
	var d: float = g.authority.lane_dist(wi, p) if g.get("authority") != null else 0.0
	t += minf(d, 60000.0) / RESP_SPEED
	if wi != g.universe.station_planet(si):
		t += RESP_OFF_PLANET
	t *= maxf(0.5, 1.0 - 0.1 * float(maxi(0, lvl - 2)))
	return clampf(t, RESP_MIN, RESP_MAX)

## Send the local force: they arrive after response_eta(), with a warning.
func dispatch(wi: int):
	var si: int = g.db.system_of(wi)
	var eta := response_eta(wi, g.S.player)
	resp = {"wi": wi, "t": eta, "eta": eta, "warned": eta <= RESP_WARN, "fac": responder_fac(si)}
	tell({"id": "police", "icon": "badge", "col": Color("#6fb4ff"), "cap": sys_name(si), "title": "%s on the way" % responder_name(si),
		"body": "They reach you in about %d seconds. Leave the system or get ready to fight." % int(ceil(eta)), "alarm": true, "secs": 5.0})

func response_left() -> float:
	return float(resp.t) if not resp.is_empty() else -1.0

func step_response(dt1: float, wi: int, si: int, w: Dictionary):
	var lvl := wanted(si)
	if lvl < 2 or not responds(si):
		resp = {}
		if lvl < 2:
			# stand down: police leave once you are no longer worth chasing
			for o in w.get("warships", []).duplicate():
				if o.get("police", false) and not o.get("prison_guard", false) and not o.has("react") and not o.has("drop"):      # (react: helping you, flight/reactions.gd)
					w.warships.erase(o)
		return
	if g.pilot.claim_pending():
		return
	if not resp.is_empty() and int(resp.wi) != wi:
		resp = {}
	if resp.is_empty():
		if police_here(w) < lvl:
			dispatch(wi)
		return
	resp.t = float(resp.t) - dt1
	if not resp.warned and float(resp.t) <= RESP_WARN:
		resp.warned = true
		g.notify("%s arriving in %d seconds" % [responder_name(si), maxi(1, int(ceil(float(resp.t))))], Color("#ffe14d"))
	if float(resp.t) <= 0.0:
		var fac := str(resp.fac)
		resp = {}
		spawn_police(wi, 1 + int(lvl >= 4), fac)

func police_here(w: Dictionary) -> int:
	var n := 0
	for o in w.get("warships", []):
		if o.get("police", false) and not o.has("react") and not o.has("drop"):
			n += 1
	return n

func spawn_police(wi: int, n: int, fac := "concord"):
	var si: int = g.db.system_of(wi)
	var lvl := wanted(si)
	var kinds: Array = ["interceptor", "interceptor", "frigate", "cruiser"]
	for i in range(n):
		var a := rng.randf() * TAU
		var o: Dictionary = g.combat.spawn(wi, fac, kinds[clampi(lvl - 2 + i, 0, kinds.size() - 1)], (g.S.player as Vector2) + Vector2.from_angle(a) * 700.0)
		o.police = true
		o.aggro = true
		o.home = o.p
	tell({"id": "police", "icon": "badge", "col": Color("#6fb4ff"), "cap": sys_name(si), "title": "%s are here" % responder_name(si), "body": "They will open fire: wanted level %d." % lvl, "alarm": true, "secs": 4.0})

# ---------------------------------------------------------- bounty hunters

## The hunter pack your crime stat draws: [[class, faction, licensed], ...].
func hunter_party(lvl := -1) -> Array:
	if lvl < 0:
		lvl = max_wanted()
	return HUNTER_PARTY[clampi(lvl, 0, HUNTER_PARTY.size() - 1)]

func hunters_here(w: Dictionary) -> int:
	var n := 0
	for o in w.get("warships", []):
		if o.get("hunter", false):
			n += 1
	return n

## Launch a hunter pack round the player on planet wi. party: [] = by crime
## stat. hops: jumps this pack has already followed you.
func spawn_hunters(wi: int, party: Array = [], hops := 0) -> Array:
	if party.is_empty():
		party = hunter_party()
	var out: Array = []
	if party.is_empty():
		return out
	var base := rng.randf() * TAU
	var licensed := false
	for i in range(party.size()):
		var e: Array = party[i]
		var o: Dictionary = g.combat.spawn(wi, str(e[1]), str(e[0]), (g.S.player as Vector2) + Vector2.from_angle(base + i * 0.5) * (650.0 + 40.0 * i))
		o.aggro = true
		o.hunter = true
		o.licensed = bool(e[2])
		if not o.licensed:
			o.crew = "hunter"        # a freelancer, not a Clan ship
		o.hops = hops
		o.home = o.p
		licensed = licensed or bool(e[2])
		out.append(o)
	st().hunter_packs = int(st().get("hunter_packs", 0)) + 1
	var facts: Array = [["ship", LawKit.party_text(self, party)]]
	if licensed and g.universe.lawful(g.db.system_of(wi)):
		facts.append(["law", "Licensed: killing them here is a crime"])
	tell({"id": "hunters", "icon": "combat", "col": Color("#ff5468"), "cap": "₢%s on your head" % g.fmt(bounty_on_you()), "title": "A bounty hunter" if party.size() == 1 else "Bounty hunters",
		"body": "They followed your jump." if hops > 0 else "They have found you.", "facts": facts, "alarm": true, "secs": 5.0})
	return out

func clear_hunters():
	for w in g.S.worlds:
		if w.get("stub", false) or not w.has("warships"):
			continue
		for o in w.warships.duplicate():
			if o.get("hunter", false):
				w.warships.erase(o)

## You jumped or went to lightspeed: hunters still alive behind you follow.
func _on_enter(info: Dictionary):
	if not str(info.get("how", "")) in ["lightspeed", "jump"] or in_prison():
		return
	var to := int(info.get("wi", g.S.current))
	var party: Array = []
	var hops := 0
	for wi in range(g.S.worlds.size()):
		if wi == to:
			continue
		var w: Dictionary = g.S.worlds[wi]
		if w.get("stub", false) or not w.has("warships"):
			continue
		for o in w.warships.duplicate():
			if o.get("hunter", false) and not o.get("disabled", false):
				party.append([str(o.cls), str(o.fac), bool(o.get("licensed", false))])
				hops = maxi(hops, int(o.get("hops", 0)))
				w.warships.erase(o)
	if party.is_empty():
		return
	if hops + 1 > PURSUIT_HOPS or max_wanted() < 2:
		st().pursuit = {}
		g.notify("The bounty hunters lost your trail", Color("#8fe07a"))
		return
	st().pursuit = {"party": party, "at": float(g.S.play_time) + PURSUIT_DELAY, "hops": hops + 1}
	tell({"id": "hunters", "icon": "combat", "col": Color("#ffe14d"), "cap": "₢%s on your head" % g.fmt(bounty_on_you()), "title": "They tracked your jump",
		"body": "%d bounty hunter%s will be here in about %d seconds." % [party.size(), "" if party.size() == 1 else "s", int(PURSUIT_DELAY)], "secs": 5.0})

func pursuit_pending() -> bool:
	return not st().get("pursuit", {}).is_empty()

## A hunter went down: killing a licensed one in lawful space is a crime.
func _on_destroyed(info: Dictionary):
	if not bool(info.get("hunter", false)) or str(info.get("by", "")) != "you":
		return
	st().hunters_killed = int(st().get("hunters_killed", 0)) + 1
	var wi := int(info.get("wi", g.S.current))
	var si: int = g.db.system_of(wi)
	if bool(info.get("licensed", false)) and g.universe.lawful(si):
		report("hunter_kill", wi, info.get("p", g.S.player), {"witnessed": true, "victim": "concord"})
	elif bool(info.get("licensed", false)):
		g.notify("Licensed hunter down in lawless space: no one to report it", Color("#ffd27a"))
	else:
		g.notify("Freelance hunter down: nobody will press charges", Color("#ffd27a"))

func step_hunters(dt1: float, wi: int, w: Dictionary):
	var lvl := max_wanted()
	if lvl < 2:
		st().pursuit = {}
		for o in w.get("warships", []).duplicate():
			if o.get("hunter", false):
				w.warships.erase(o)
		return
	if g.pilot.claim_pending():
		return
	var pu: Dictionary = st().get("pursuit", {})
	if not pu.is_empty():
		if float(g.S.play_time) >= float(pu.at):
			st().pursuit = {}
			spawn_hunters(wi, pu.party, int(pu.hops))
			var ev0: Vector2 = HUNTER_EVERY[lvl]
			hunter_t = maxf(hunter_t, ev0.x)
		return
	hunter_t -= dt1
	if hunter_t <= 0.0:
		var ev: Vector2 = HUNTER_EVERY[lvl]
		hunter_t = rng.randf_range(ev.x, ev.y)
		if hunters_here(w) == 0 and rng.randf() < float(HUNTER_CHANCE[lvl]):
			spawn_hunters(wi)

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
		if in_prison():
			return
		g.runs.on_dock()
		g.auctions.on_dock(int(g.S.current))
	else:
		dock_noted = false
		g.runs.nursed = false
	# a warning before you dock somewhere that will arrest you
	if wanted(si) >= PRISON_LEVEL and jailer(si) != "" and g.universe.has_station(wi) and not docked:
		var near: bool = (g.S.player as Vector2).distance_to(g.fuel.pump().p) < 600.0 and str(g.fuel.pump().key) in ["station", "hub"]
		if near and not warned_arrest:
			warned_arrest = true
			tell({"id": "warn", "icon": "cuffs", "col": Color("#ff5468"), "cap": sys_name(si), "title": "Dock and you are arrested", "body": "You are wanted at level %d here. %s waiting." % [wanted(si), "Station security is" if jailer(si) == "concord" else "Clan enforcers are"], "alarm": true})
		elif not near:
			warned_arrest = false
	# clean time per jurisdiction; wanted 1 fades
	for k in s.wanted.keys():
		s.clean[k] = float(s.clean.get(k, 0.0)) + dt1
		if int(s.wanted[k]) == 1 and float(s.clean[k]) > DECAY_1:
			s.wanted.erase(k)
			g.notify("Your wanted level in %s has lapsed" % g.galaxy.sys(int(k)).name, Color("#8fe07a"))
	# old fines grow into a warrant (and keep growing until paid)
	for k in s.fines.keys():
		if float(g.S.play_time) - float(s.fines[k].since) > FINE_GRACE:
			s.fines[k].since = float(g.S.play_time)
			if wanted(int(k)) < MAX_FINE_WANTED:
				var before := wanted(int(k))
				set_wanted(int(k), before + 1)
				tell_wanted(int(k), before, "coin", "Your fines went unpaid for too long.")
	# 6.4: warrants spread through their law's space
	step_spread(dt1)
	# the local force responds at wanted 2+, with a warning before it arrives
	var lvl := wanted(si)
	step_response(dt1, wi, si, w)
	# bounty hunters, anywhere
	step_hunters(dt1, wi, w)
	# wipe a level at a comms relay
	var site: Dictionary = g.universe.site_here()
	if lvl > 0 and not site.is_empty() and str(site.kind) == "relay":
		hack_t += dt1
		if hack_t >= HACK_TIME and on_the_run(si):
			hack_t = 0.0
			g.notify("The relay can't touch a prison file. It has to be deleted at the records office", Color("#ffb347"))
		elif hack_t >= HACK_TIME:
			hack_t = 0.0
			set_wanted(si, maxi(0, local_wanted(si) - 1))
			g.universe.site_state(str(site.id)).down_until = float(g.S.play_time) + 300.0
			# the report to the rest of this law's space waits for the relay
			var sk := wide_key(si)
			if sk != "" and st().spread.has(sk) and int(st().spread[sk].from) == si:
				st().spread[sk].at = float(st().spread[sk].at) + SPREAD_TIME
			g.authority.refresh()
			tell({"id": "hacked", "icon": "chip", "col": Color("#7fd9e6"), "cap": str(site.name), "title": "Records wiped", "body": "One level off your record. The relay is down for 5 minutes.", "from": wanted(si), "to": wanted(si)})
			report("trespass", wi, g.S.player, {"witnessed": false})
	else:
		hack_t = 0.0

func hud_text() -> String:
	if in_prison():
		var pr: Dictionary = st().prison
		if breaking():
			return "BREAKOUT %ds  EXIT %d m" % [int(pr.brk.t), int((g.S.player as Vector2).distance_to(pr.brk.to))]
		return "%s %d:%02d  MERITS %d%s" % [str(house().name).to_upper(), int(sentence()) / 60, int(sentence()) % 60, int(pr.get("merits", 0)), "  RESTING" if pr.get("rest", false) else ""]
	var parts: Array = []
	if wanted() > 0:
		parts.append("WANTED %d" % wanted())
	if fines() > 0.0:
		parts.append("FINES %s" % g.fmt(fines()))
	if bounty_on_you() > 0.0:
		parts.append("BOUNTY %s" % g.fmt(bounty_on_you()))
	if pursuit_pending():
		parts.append("HUNTERS TRACKING")
	if response_left() >= 0.0:
		parts.append("%s %ds" % ["POLICE" if str(resp.get("fac", "")) == "concord" else "ENFORCERS", int(ceil(response_left()))])
	if spread_left() >= 0.0:
		parts.append("REPORT SPREADS %d:%02d" % [int(spread_left()) / 60, int(spread_left()) % 60])
	return "  ".join(parts)
