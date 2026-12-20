extends RefCounted
## Galaxy events (v0.80): the galaxy sim's battles as timed events you can
## join, like a Vharr incursion or a Clan blockade.
##
## When the sim (galaxy_sim.gd) starts a battle for a system you know within
## MAX_JUMPS of you, it becomes an event: an alert, a banner and an entry in
## the Contracts app with a timer. While an event runs, the battle is slowed
## to PACE, so it lasts minutes instead of seconds and can still be swung.
## When the galaxy goes quiet for QUIET seconds, a faction launches an
## incursion of its own on a system near you (still a sim battle, so it can
## really change hands).
##
## Joining: fly to the event's planet. Both sides fight at the battle line
## beyond the ring, reinforced in waves while their side's strength lasts.
## You fight the Vharr when they're in it, otherwise the side you stand worse
## with. Every enemy you finish off pays EVENT_MULT times a normal combat
## bond and takes strength off their side of the sim battle. If your side
## holds when the event ends, you get a victory bonus and standing with the
## side you helped.
## State: S.gevents (store).

const Tiers := preload("res://src/careers/tiers.gd")

var g
var store_key := "gevents"
var rng := RandomNumberGenerator.new()
var tick := 0.0

const MAX_JUMPS := 4
const MAX_LIVE := 2
const EVENT_TIME := 540.0         # seconds an event runs at most
const PACE := 0.1                 # battle speed while an event runs
const QUIET := 720.0              # seconds without an event before an incursion
const INCURSION_EDGE := 1.15      # incursion strength over the defenders
const EVENT_MULT := 1.75          # combat bonds in an event
const WAVE_EVERY := 25.0
const LINE := 1800.0              # battle line beyond the ring
## Ships on each side at the line, by tier
const FOES := [3, 4, 5, 6, 7]
const ALLIES := [2, 3, 4, 4, 5]
const FOE_CLS := [["fighter", "fighter", "gunship"], ["fighter", "interceptor", "gunship", "corvette"],
	["interceptor", "gunship", "corvette", "frigate"], ["gunship", "corvette", "frigate", "destroyer"],
	["corvette", "frigate", "destroyer", "cruiser"]]
## Sim strength a kill takes off its side, by size
const KILL_STR := {"small": 1.5, "light": 2.5, "medium": 4.0, "heavy": 7.0, "capital": 12.0}
const KIND := {"vharr": "Vharr incursion", "rust": "Clan blockade", "concord": "Concord offensive"}
const COL := Color("#ffb35a")

func _init(game):
	g = game
	rng.seed = 4242

func connect_bus():
	g.bus.ship_destroyed.connect(_on_destroyed)

# ------------------------------------------------------------------ store

func store_default() -> Dictionary:
	return {"list": [], "next_id": 1, "quiet": QUIET * 0.5, "seen": {}, "joined": 0, "kills": 0, "bonds": 0.0, "wins": 0, "bonus": 0.0}

func store_migrate(_s: Dictionary, _from_version: int):
	pass

func st() -> Dictionary:
	return g.stores.section(self)

func now() -> float:
	return float(g.S.get("play_time", 0.0))

func gs() -> Dictionary:
	return g.galaxy.state()

func live() -> Array:
	return (st().list as Array).filter(func(e): return not e.get("done", false))

func get_event(id: int) -> Dictionary:
	for e in st().list:
		if int(e.id) == id:
			return e
	return {}

func event_at(wi: int) -> Dictionary:
	for e in live():
		if int(e.wi) == wi:
			return e
	return {}

func name_of(e: Dictionary) -> String:
	return "%s at %s" % [str(KIND.get(str(e.att), "Battle")), str(g.db.systems[int(e.si)].name)]

func fac_short(f: String) -> String:
	return str(g.factions.def(f).get("short", f))

func left(e: Dictionary) -> float:
	return maxf(0.0, float(e.until) - now())

func clock(e: Dictionary) -> String:
	var s := int(left(e))
	return "%d:%02d" % [s / 60, s % 60]

# --------------------------------------------------------------- detection

func player_si() -> int:
	return g.db.system_of(int(g.S.current))

func near(si: int) -> bool:
	var here := player_si()
	if si == here:
		return true
	var r = g.galaxy.route(here, si, false)
	return typeof(r) == TYPE_ARRAY and r.size() > 1 and r.size() - 1 <= MAX_JUMPS

## Which side you fight: the Vharr if they're in it, else the side you
## stand worse with (the attacker on a tie).
func foe_side(att: String, def: String) -> String:
	if att == "vharr" or def == "vharr":
		return "vharr"
	return def if g.factions.standing(def) < g.factions.standing(att) else att

## The planet the battle is fought over: the system's station planet.
func battle_planet(si: int) -> int:
	var wi: int = g.universe.station_planet(si)
	if wi < 0:
		var ps: Array = g.galaxy.planets_of(si)
		wi = int(ps[0]) if not ps.is_empty() else -1
	return wi if wi < g.S.worlds.size() else -1

## Turn a sim battle into an event.
func open(si: int) -> Dictionary:
	var c: Dictionary = gs().contested.get(str(si), {})
	if c.is_empty():
		return {}
	var wi := battle_planet(si)
	if wi < 0:
		return {}
	if g.S.worlds[wi].get("stub", false):
		g.rocks.ensure(wi)
	var att := str(c.att)
	var def := str(c.def)
	var foe := foe_side(att, def)
	var rg: Dictionary = g.rocks.ring(wi)
	var p: Vector2 = (rg.c + Vector2.from_angle(rng.randf() * TAU) * (float(rg.out) + LINE)).round()
	var id := int(st().next_id)
	st().next_id = id + 1
	var tier: int = g.universe.fit_tier(clampi(Tiers.for_rank(g.pay.flying_rank()) + 1, 1, Tiers.COUNT - 1), si)
	var e := {"id": id, "si": si, "wi": wi, "p": p, "att": att, "def": def, "foe": foe, "ally": def if foe == att else att,
		"tier": tier, "until": now() + EVENT_TIME, "start": now(), "kills": 0, "bonds": 0.0, "joined": false, "wave_t": 0.0}
	c.pace = PACE
	c.ev = id
	st().list.append(e)
	st().quiet = QUIET
	alert(e)
	return e

func alert(e: Dictionary):
	var t := "%s: %s vs %s. Combat bonds pay %sx" % [name_of(e), fac_short(str(e.att)), fac_short(str(e.def)), str(EVENT_MULT)]
	g.notify("⚠ Galaxy event: " + t, COL)
	if g.get("progress") != null and not g.smoke:
		g.progress.show_banner(name_of(e).to_upper(), "Galaxy event · %s left" % clock(e), COL, 5)

## Pick up new sim battles near you.
func scan():
	var s := st()
	if live().size() >= MAX_LIVE:
		return
	for k in gs().contested.keys():
		var c: Dictionary = gs().contested[k]
		if c.has("ev") or s.seen.has(k + ":" + str(c.get("from", -1)) + ":" + str(c.att)):
			continue
		var si := int(k)
		if g.galaxy.known(si) < 1 or not near(si):
			continue
		s.seen[k + ":" + str(c.get("from", -1)) + ":" + str(c.att)] = true
		if not open(si).is_empty() and live().size() >= MAX_LIVE:
			return

## The galaxy has been quiet: a faction launches an incursion near you.
## It's a real sim battle (galaxy_sim.battles resolves it).
func incursion() -> Dictionary:
	var s := gs()
	var here := player_si()
	var picks: Array = []
	for k in s.owner:
		var si := int(k)
		var o := str(s.owner[k])
		if o == "" or o == "player" or s.contested.has(k) or g.db.is_home(si):
			continue
		if g.galaxy.known(si) < 1 or not near(si):
			continue
		# the Vharr raid anyone; the Clans blockade the Concord
		var att := "vharr" if o != "vharr" else "concord"
		if o == "concord" and rng.randf() < 0.4:
			att = "rust"
		# 9.3: only sides at war (or rivals) attack each other
		if not (g.gsim.at_war(att, o) or g.gsim.rivals(att, o)):
			continue
		picks.append([si, att, o, absi(si - here)])
	if picks.is_empty():
		return {}
	var pk: Array = picks[rng.randi() % picks.size()]
	var si: int = pk[0]
	var def_s := maxf(10.0, float(s.strength.get(str(si), 0.0)))
	s.strength[str(si)] = def_s
	s.contested[str(si)] = {"att": str(pk[1]), "def": str(pk[2]), "s": def_s * INCURSION_EDGE, "from": si, "t": 0.0}
	return open(si)

# ------------------------------------------------------------------ joining

func join(id: int) -> bool:
	var e := get_event(id)
	if e.is_empty() or e.get("done", false) or e.joined:
		return false
	e.joined = true
	st().joined = int(st().joined) + 1
	if g.get("marks") != null:
		g.marks.track("event:%d" % id)
	g.notify("Joined: %s. Fly to %s and fight the %s" % [name_of(e), str(g.db.planets[int(e.wi)].name), fac_short(str(e.foe))], COL)
	return true

func leave(id: int):
	var e := get_event(id)
	if not e.is_empty():
		e.joined = false

## Keep both sides at the battle line while you're there.
func reinforce(e: Dictionary, dt: float):
	var wi := int(e.wi)
	e.wave_t = float(e.wave_t) - dt
	if float(e.wave_t) > 0.0:
		return
	e.wave_t = WAVE_EVERY
	var c: Dictionary = gs().contested.get(str(e.si), {})
	var foe_n := 0
	var ally_n := 0
	for s in g.S.worlds[wi].get("warships", []):
		if int(s.get("ev", -1)) != int(e.id):
			continue
		if str(s.ev_side) == str(e.foe):
			foe_n += 1
		else:
			ally_n += 1
	var t := int(e.tier)
	var cls: Array = FOE_CLS[t]
	var foe_str := float(c.get("s", 0.0)) if str(e.foe) == str(e.att) else float(gs().strength.get(str(e.si), 0.0))
	var ally_str := float(gs().strength.get(str(e.si), 0.0)) if str(e.foe) == str(e.att) else float(c.get("s", 0.0))
	var p: Vector2 = e.p
	var away: Vector2 = (p - g.rocks.ring(wi).c).normalized()
	var side := away.orthogonal()
	if foe_str > 1.0:
		for i in range(int(FOES[t]) - foe_n):
			var s: Dictionary = g.combat.spawn(wi, str(e.foe), str(cls[rng.randi() % cls.size()]), p + away * 260.0 + side * rng.randf_range(-220.0, 220.0))
			s.ev = int(e.id)
			s.ev_side = str(e.foe)
			s.aggro = true
			s.home = p
	if ally_str > 1.0:
		for i in range(int(ALLIES[t]) - ally_n):
			var s: Dictionary = g.combat.spawn(wi, str(e.ally), str(cls[rng.randi() % cls.size()]), p - away * 260.0 + side * rng.randf_range(-220.0, 220.0))
			s.ev = int(e.id)
			s.ev_side = str(e.ally)
			s.home = p

func clear_ships(e: Dictionary):
	var wi := int(e.wi)
	if wi >= g.S.worlds.size():
		return
	for s in g.S.worlds[wi].get("warships", []).duplicate():
		if int(s.get("ev", -1)) == int(e.id):
			g.S.worlds[wi].warships.erase(s)

## The event ends: the battle resolved, or time ran out.
func close(e: Dictionary):
	e.done = true
	var k := str(e.si)
	var c: Dictionary = gs().contested.get(k, {})
	if not c.is_empty() and int(c.get("ev", -1)) == int(e.id):
		c.erase("pace")
		c.erase("ev")
	clear_ships(e)
	var owner := str(gs().owner.get(k, ""))
	var held: bool
	if str(e.foe) == str(e.att):
		held = owner != str(e.att) and (c.is_empty() or float(c.get("s", 0.0)) < float(gs().strength.get(k, 0.0)))
	else:
		held = owner == str(e.ally) or (not c.is_empty() and float(c.get("s", 0.0)) > float(gs().strength.get(k, 0.0)))
	e.won = held
	if int(e.kills) <= 0:
		if e.joined:
			g.notify("%s is over" % name_of(e), COL)
		return
	if held:
		var bonus: float = roundf(g.merc.tier_pay(int(e.tier), minf(8.0, 3.0 + 0.5 * float(e.kills))))
		g.earn(bonus)
		st().wins = int(st().wins) + 1
		st().bonus = float(st().bonus) + bonus
		e.bonus = bonus
		g.factions.change(str(e.ally), 4.0, "helped in " + name_of(e))
		g.notify("%s: your side held. Victory bonus +%s CR" % [name_of(e), g.fmt(bonus)], Color("#8fe07a"))
	else:
		g.notify("%s: your side lost. You keep your combat bonds" % name_of(e), Color("#ff8a4a"))

# ------------------------------------------------------------- bus hooks

func _on_destroyed(info: Dictionary):
	var id := int(info.get("ev", -1))
	if id < 0 or str(info.get("by", "")) != "you":
		return
	var e := get_event(id)
	if e.is_empty() or e.get("done", false) or str(info.get("who", "")) != str(e.foe):
		return
	var size := str(g.combat.SIZE.get(str(info.get("cls", "")), "small"))
	var pay: float = roundf(float(g.merc.BOND.get(size, 300.0)) * g.pay.found_mult() * EVENT_MULT)
	g.earn(pay)
	e.kills = int(e.kills) + 1
	e.bonds = float(e.bonds) + pay
	e.joined = true
	st().kills = int(st().kills) + 1
	st().bonds = float(st().bonds) + pay
	g.notify("Event bond: +%s CR" % g.fmt(pay), COL)
	# the kill counts in the sim battle too, and towards who wins it (plan step 5)
	if g.get("influence") != null:
		g.influence.touch(int(e.si), str(e.ally), str(e.foe), "kills in " + name_of(e))
	var k := str(e.si)
	var c: Dictionary = gs().contested.get(k, {})
	var hit := float(KILL_STR.get(size, 1.5))
	if str(e.foe) == str(e.att):
		if not c.is_empty():
			c.s = maxf(0.0, float(c.s) - hit)
	else:
		gs().strength[k] = maxf(0.0, float(gs().strength.get(k, 0.0)) - hit)

# --------------------------------------------------------------------- step

func step(dt: float):
	var wi := int(g.S.current)
	var here := event_at(wi)
	if not here.is_empty():
		reinforce(here, dt)
	tick += dt
	if tick < 1.0:
		return
	var d1 := tick
	tick = 0.0
	var s := st()
	for e in live():
		var c: Dictionary = gs().contested.get(str(e.si), {})
		if c.is_empty() or int(c.get("ev", -1)) != int(e.id) or left(e) <= 0.0:
			close(e)
	# finished events drop off the list after a while
	s.list = (s.list as Array).filter(func(e): return not e.get("done", false) or now() - float(e.until) < 120.0)
	if (s.seen as Dictionary).size() > 64:
		s.seen = {}
	scan()
	if live().is_empty():
		s.quiet = float(s.quiet) - d1
		if float(s.quiet) <= 0.0:
			s.quiet = QUIET
			if g.pay.flying_rank() >= 1:
				incursion()

# ---------------------------------------------------------------------- UI

func hud_text() -> String:
	var here := event_at(int(g.S.current))
	if not here.is_empty():
		return "EVENT %s  %s left  ·  %d kills  ·  %s CR in bonds" % [str(KIND.get(str(here.att), "BATTLE")).to_upper(), clock(here), int(here.kills), g.fmt(float(here.bonds))]
	for e in live():
		if e.joined:
			return "EVENT %s: %s left" % [name_of(e).to_upper(), clock(e)]
	return ""

func entries(app) -> Array:
	var out: Array = []
	for e in live():
		var ee: Dictionary = e
		var id := int(ee.id)
		var en: Dictionary = app._e("event:%d" % id, "combat", name_of(ee), "%sx bonds + victory bonus" % str(EVENT_MULT), "Galaxy event · %s left" % clock(ee), bool(ee.joined))
		en.tier = int(ee.tier)
		en.log = "event"
		en.where = "%s, at the battle line beyond the ring" % g.jobs.place(int(ee.wi))
		en.desc = "The %s are attacking the %s in the %s system. You fight the %s. Every one you finish off pays %sx a combat bond and weakens their side of the battle; hold the system until the event ends for a victory bonus and standing with the %s. %d kills so far." % [
			fac_short(str(ee.att)), fac_short(str(ee.def)), str(g.db.systems[int(ee.si)].name), fac_short(str(ee.foe)), str(EVENT_MULT), fac_short(str(ee.ally)), int(ee.kills)]
		var w := int(ee.wi)
		en.route = func(): app._route(w, ee.p)
		if ee.joined:
			en.abandon = func(): leave(id)
		else:
			en.accept = func(): join(id)
		out.append(en)
	return out

func marks() -> Array:
	var out: Array = []
	for e in live():
		if e.joined:
			out.append(["event:%d" % int(e.id), name_of(e), COL, int(e.wi), e.p, str(KIND.get(str(e.att), "BATTLE")).to_upper()])
	return out

func career_lines() -> Array:
	var s := st()
	var out: Array = ["Galaxy events", "Events joined %d  //  kills %d  //  bonds %s CR  //  held %d (bonuses %s CR)" % [int(s.joined), int(s.kills), g.fmt(float(s.bonds)), int(s.wins), g.fmt(float(s.bonus))]]
	for e in live():
		out.append("%s: %s left%s" % [name_of(e), clock(e), " (joined)" if e.joined else ""])
	return out
