extends RefCounted
## Motherships and war bases: the giants of the faction wars you can dock at.
## Reached as g.mothers. One of each per war faction, never for sale.
##
##  * A mothership is a capital ship twice a titan's length. It waits by the
##    station planet of its faction's most threatened system and jumps when the
##    front moves (strategy(), called from galaxy_sim).
##  * A war base is an asteroid fortress on a border system. It never moves, and
##    holds out there even when the system falls.
##  * Both have a harbour: ports() gives exchange_dock.gd a dock, so the lane,
##    the approach, the hangar and the launch are the station's own, in the
##    faction's style. A faction hostile to you refuses, and its guns fire if
##    you stay close (_guns()).
##
## Save (stores "motherships"): {ship: {fleet: {si, at}}, base: {fleet: si},
## n: systems in the galaxy they were placed in}.
## Models: art/voxel/pipeline/motherships.py and warbases.py, eight pieces each,
## with a json that says where the harbour, engines, lights and solid parts are.

const FStyle := preload("res://src/factions/faction_style.gd")

const FLEETS := ["concord", "vharr", "rust"]
## Working names.
const NAMES := {"ship:concord": "Steadfast Accord", "ship:vharr": "Broodcrown", "ship:rust": "Old Thunder",
	"base:concord": "Aurel Bastion", "base:vharr": "The Hollow Brood", "base:rust": "Chainrock"}
const SUBS := {"ship:concord": "Concord siege carrier", "ship:vharr": "Vharr war beast", "ship:rust": "Rustbanner hulk",
	"base:concord": "Concord war base", "base:vharr": "Vharr war base", "base:rust": "Rustbanner war base"}
const HAILS := {"concord": "You are cleared for our harbour, pilot. Keep to the lane.",
	"vharr": "Outsider. The maw is open to you. Touch nothing.",
	"rust": "Well, look at this. Dock's on the side, mind the cranes!"}
const WARNS := {"concord": "You are not welcome here. Turn away or we open fire.",
	"vharr": "Prey. Leave, or be eaten.",
	"rust": "Wrong neighbourhood, friend. Shove off before the guns warm up."}

const OFF := 1350.0            # its middle, past the belt's outer edge
const REACH := 1700.0          # nothing of it is further from its middle
const SIDE := 720.0            # and this far off its flanks is open space
const HAIL_R := 3400.0         # they call you from here
const GUN_R := 2300.0          # a hostile one fires on you inside this
const GRACE := 7.0             # seconds from the warning to the first shell
const SHELL_GAP := 1.9
const SHELL_V := 330.0
const SHELL_BLAST := 40.0
const SHELL_HIT := 0.09        # of your hull and shields
const STAY := 1500.0           # s a mothership stays put before it follows the front
const MOVE_EDGE := 12.0        # how much worse off the next system must be
const ORDER := -1.2e6          # under every ship, over the stations' floors

var store_key := "motherships"
var g
var maps := {}                 # model -> its layout file
var spots := {}                # "wi|kind" -> position
var spots_for: Array = []      # the galaxy they were worked out for
var near: Array = []           # here()'s last answer (asked many times a frame), for:
var near_wi := -1
var near_st := {}
var hailed := {}               # id -> you are in range and have been hailed
var warm := 0.0                # seconds you have been too close to a hostile one
var shell_t := 0.0
var shots: Array = []          # {a, b, t, dur, fac}
var rng := RandomNumberGenerator.new()

func _init(game):
	g = game
	rng.seed = 5119

func store_default() -> Dictionary:
	return {"ship": {}, "base": {}, "n": 0}

func clear():
	rng.seed = 5119
	near_wi = -1
	hailed.clear()
	shots.clear()
	warm = 0.0

func st() -> Dictionary:
	var s: Dictionary = g.stores.section(self)
	# not placed yet, or saved for a galaxy of another size (dev galaxies)
	if int(s.n) != g.db.systems.size():
		s.n = g.db.systems.size()
		s.base = {}
		s.ship = {}
		near_wi = -1
		_place(s)
	return s

## A new galaxy: each war base on its faction's most exposed system that is
## not its capital, each mothership at the capital.
func _place(s: Dictionary):
	for f in FLEETS:
		var best := -1
		var most := -1
		var cap := -1
		for si in range(g.db.systems.size()):
			var sy: Dictionary = g.db.systems[si]
			if str(sy.get("faction", "")) != f or g.db.is_home(si):
				continue
			if bool(sy.get("capital", false)):
				cap = si
				continue
			var open := 0
			for j in sy.lanes:
				if str(g.db.systems[int(j)].get("faction", "")) != f:
					open += 1
			if open > most:
				most = open
				best = si
		if best < 0:
			best = cap
		if best < 0:
			continue              # a seeded dev galaxy without this faction
		s.base[f] = best
		s.ship[f] = {"si": cap if cap >= 0 else best, "at": 0.0}

# ---------------------------------------------------------------- where

## Everything there is: [{id, kind: "ship"|"base", fac, si, wi, name, sub}].
func all() -> Array:
	var s := st()
	var out: Array = []
	for f in FLEETS:
		if s.ship.has(f):
			out.append(_one("ship", f, int(s.ship[f].si)))
		if s.base.has(f):
			out.append(_one("base", f, int(s.base[f])))
	return out

func _one(kind: String, f: String, si: int) -> Dictionary:
	var id := kind + ":" + f
	return {"id": id, "kind": kind, "fac": f, "si": si, "wi": int(g.universe.station_planet(si)),
		"name": str(NAMES[id]), "sub": str(SUBS[id]), "model": ("vx_mother_" if kind == "ship" else "vx_warbase_") + f}

func in_system(si: int) -> Array:
	return all().filter(func(m): return int(m.si) == si)

## The ones in a planet's space, with their position (p).
func here(wi: int) -> Array:
	var s := st()
	if wi == near_wi and is_same(s, near_st):
		return near
	near_wi = wi
	near_st = s
	near = _here(wi)
	return near

func _here(wi: int) -> Array:
	if wi < 0 or wi != int(g.universe.station_planet(g.db.system_of(wi))):
		return []
	var out := in_system(g.db.system_of(wi))
	for m in out:
		m["p"] = pos(wi, str(m.kind))
	return out

func by_id(id: String) -> Dictionary:
	for m in all():
		if str(m.id) == id:
			return m
	return {}

func layout(model: String) -> Dictionary:
	if not maps.has(model):
		maps[model] = JSON.parse_string(FileAccess.get_file_as_string("res://assets/voxel/%s.json" % model))
	return maps[model]

## Past the belt, over the planet (motherships) or under it (war bases), at the
## place with the most room round it. Its bow points along +x.
func pos(wi: int, kind: String) -> Vector2:
	var key := "%d|%s" % [wi, kind]
	if not is_same(spots_for, g.db.systems):
		spots = {}
		spots_for = g.db.systems
	if spots.has(key):
		return spots[key]
	var si: int = g.db.system_of(wi)
	var rg: Dictionary = g.rocks.ring(wi)
	var c: Vector2 = rg.c
	var taken: Array = []
	for s in g.universe.sites(wi):
		taken.append(s.p)
	for gt in g.gates.of_system(si):
		if gt.has("p"):
			taken.append(gt.p)
	var lm: Dictionary = g.landmarks.of_system(si)
	if not lm.is_empty() and int(lm.wi) == wi:
		taken.append(lm.p)
	if wi == int(g.universe.outlaw_wi()):
		taken.append(g.universe.outlaw_pos(wi))
	var best := c
	var bd := -1.0
	for i in range(25):
		var a := (-1.0 if kind == "ship" else 1.0) * (PI * 0.5 + (i - 12) * 0.055)
		var p := c + Vector2.from_angle(a) * (float(rg.out) + OFF)
		var d := INF
		for q in taken:
			# it is five times as long as it is wide, and its lane runs on from the bow
			var r: Vector2 = q - p
			d = minf(d, Vector2(maxf(0.0, absf(r.x - 300.0) - 1700.0), maxf(0.0, absf(r.y) - 450.0)).length())
		d = minf(d, 1500.0) - absf(i - 12) * 4.0
		if d > bd:
			bd = d
			best = p
	spots[key] = best.round()
	return spots[key]

## A place for something else in a planet's space (a wreck, a target, a
## signal), moved off the two berths where a mothership or a war base may
## stand. A mothership can come to any station planet outside the home cluster.
func clear_spot(wi: int, p: Vector2) -> Vector2:
	var si: int = g.db.system_of(wi)
	if g.db.is_home(si) or wi != int(g.universe.station_planet(si)):
		return p
	for kind in ["ship", "base"]:
		var c := pos(wi, kind)
		var r := p - c
		if absf(r.x - 250.0) < 1800.0 and absf(r.y) < SIDE:
			return Vector2(p.x, c.y + (SIDE if r.y > 0.0 else -SIDE))
	return p

# ---------------------------------------------------------------- docking

## Why it won't take you ("" when it will).
func refusal(m: Dictionary) -> String:
	if g.reputation.hostile(str(m.fac)):
		return "%s won't let you aboard (Hostile)" % g.reputation.name_of(str(m.fac))
	return ""

## Its harbour as a dock of exchange_dock.gd.
func port(m: Dictionary) -> Dictionary:
	var h: Dictionary = layout(str(m.model)).harbour
	var door: Vector2 = m.p + Vector2(h.mouth[0], h.mouth[1])
	var bay: Vector2 = m.p + Vector2(h.berth[0], h.berth[1])
	return {"k": 1.0, "kind": "mother", "mother": str(m.id), "c": m.p, "door": door, "entry": door + Vector2(g.exchange.LANE, 0.0), "face": PI,
		"dir": Vector2.RIGHT, "hw": float(h.half) * 0.8, "bay": bay, "piece": bay, "a": 0.0, "cls": ["S", "M", "L", "XL", "X"], "model": "mother", "i": -2}

func ports(wi: int) -> Array:
	return here(wi).map(func(m): return port(m))

## The interior's options: its name and its faction's own hangar and halls.
func dock_opts(id: String) -> Dictionary:
	var m := by_id(id)
	var rk: String = FStyle.STATION_OWNER[str(m.fac)]
	var o := {"mother": id, "label": str(m.name).to_upper(), "sub": str(m.sub), "region": rk}
	if rk == "concord":
		o["style"] = "white"
	return o

func bodies(wi: int) -> Array:
	var out: Array = []
	for m in here(wi):
		for q in layout(str(m.model)).solid:
			out.append([(m.p as Vector2) + Vector2(q[0], q[1]), float(q[2])])
	return out

# ---------------------------------------------------------------- the front

## How much a faction wants its mothership at a system.
func need(f: String, si: int) -> float:
	var s: Dictionary = g.gsim.gs()
	var n: float = g.gsim.threat(si)
	if s.contested.has(str(si)):
		n += 60.0
	return n + g.galaxy.value(si) * 0.01

## One strategic step (galaxy_sim.gd): follow the front.
func strategy(offline := false):
	var s := st()
	var now: float = g.news.now()
	for f in FLEETS:
		if not s.ship.has(f):
			continue
		var cur := int(s.ship[f].si)
		var mine: Array = g.gsim.systems_of(f)
		if mine.is_empty():
			continue
		var lost: bool = not mine.has(cur)
		if not lost and now - float(s.ship[f].at) < STAY:
			continue
		# never out from under you: not while you share its sky or walk its decks
		if int(g.S.current) == int(g.universe.station_planet(cur)):
			continue
		var best := -1
		var bn := -INF
		for si in mine:
			var n := need(f, si)
			if n > bn:
				bn = n
				best = si
		if best == cur or (not lost and bn < need(f, cur) + MOVE_EDGE):
			continue
		move(f, best, offline)

func move(f: String, to: int, offline := false):
	var s := st()
	var from := int(s.ship[f].si)
	s.ship[f] = {"si": to, "at": g.news.now()}
	near_wi = -1
	hailed.erase("ship:" + f)
	var line := "The %s mothership %s has jumped from %s to %s" % [g.factions.def(f).short, NAMES["ship:" + f], g.db.systems[from].name, g.db.systems[to].name]
	g.news.report("territory", line, [to, from], {"fac": f})
	if not offline and to == g.db.system_of(int(g.S.current)):
		g.notify("%s has jumped into this system" % NAMES["ship:" + f], g.factions.color(f))

# ---------------------------------------------------------------- live

## Every sim step in space (universe.step).
func step(dt: float):
	_step_shots(dt)
	var wi := int(g.S.current)
	var pl: Vector2 = g.S.player
	var close := false
	for m in here(wi):
		var id := str(m.id)
		var d := pl.distance_to(m.p)
		if d > HAIL_R * 1.25:
			hailed.erase(id)
			continue
		var foe := refusal(m) != ""
		if d < HAIL_R and not hailed.has(id):
			hailed[id] = true
			g.comms.say(str(m.name), str(m.sub).to_upper(), str((WARNS if foe else HAILS)[m.fac]), g.factions.color(str(m.fac)), foe)
		if foe and d < GUN_R:
			close = true
			warm += dt
			if warm > GRACE:
				_guns(m, dt)
	if not close:
		warm = maxf(0.0, warm - dt)

## A hostile one shells you: slow rounds at where you are heading, so a ship
## that keeps turning lives.
func _guns(m: Dictionary, dt: float):
	shell_t -= dt
	if shell_t > 0.0 or g.combat.flag_down() or (g.get("abilities") != null and g.abilities.cloaked()):
		return
	shell_t = SHELL_GAP
	var me: Vector2 = g.S.player
	var bl: Array = layout(str(m.model)).blink
	var q: Array = bl[rng.randi() % bl.size()]
	var a: Vector2 = m.p + Vector2(q[0], q[1])
	var b: Vector2 = me + (g.S.velocity as Vector2) * minf(a.distance_to(me) / SHELL_V, 2.0) * 0.75
	shots.append({"a": a, "b": b, "t": 0.0, "dur": maxf(0.9, a.distance_to(b) / SHELL_V), "fac": str(m.fac)})
	if not g.smoke:
		g.audio.play("sw_cannon", a, -3.0)

func _step_shots(dt: float):
	var keep: Array = []
	for m in shots:
		m.t = float(m.t) + dt
		if float(m.t) < float(m.dur):
			keep.append(m)
			continue
		if not g.smoke:
			g.blasts.add(m.b, SHELL_BLAST, 0.0, 6.0)
			g.audio.play("explode", m.b, -8.0)
		if not g.combat.flag_down() and (g.S.player as Vector2).distance_to(m.b) < SHELL_BLAST + 12.0:
			g.pilot.take_hit((g.combat.flag_max() + g.pilot.shield_max()) * SHELL_HIT, m.a, str(m.fac))
	shots = keep

# ---------------------------------------------------------------- drawing

## Models to have ready before the ship gets near (core/loader.gd).
func sprite_names(wi: int) -> Array:
	var out: Array = []
	for m in here(wi):
		for k in range(int(layout(str(m.model)).pieces)):
			out.append("%s_%d" % [m.model, k])
	return out

func draw_voxel(v, wi: int):
	for m in here(wi):
		if g.drawer.visible(m.p, REACH):
			_draw(v, m)
	for s in shots:
		var f := float(s.t) / float(s.dur)
		var p: Vector2 = (s.a as Vector2).lerp(s.b, f)
		if g.drawer.visible(p, 60.0):
			var up := sin(f * PI) * 60.0 + 8.0
			v.put("vx_tpart_shell_" + str(s.fac), p, ((s.b as Vector2) - (s.a as Vector2)).angle(), 1.4, Color(0, 0, 0, 1), up, p.y + 200.0)
			g.vworld._defer_fx("halo", [p - Vector2(0, up * v.view_tan), 44.0, g.combat_view.glow(str(s.fac)), 0.45])

func _draw(v, m: Dictionary):
	var l := layout(str(m.model))
	var h: Dictionary = l.harbour
	var c: Vector2 = m.p
	var t := float(g.time)
	var deck := float(h.deck)          # the harbour floor is level with your ship
	var n := int(l.pieces)
	var glow: Color = g.combat_view.glow(str(m.fac))
	for k in range(n):
		var p := c + Vector2((k - (n - 1) * 0.5) * float(l.piece), 0.0)
		if g.drawer.visible(p, 720.0):
			v.put("%s_%d" % [m.model, k], p, 0.0, 1.0, Color(0, 0, 0, 1), -deck, ORDER + k)
	# lamps along the harbour, and its own ships berthed on one side of it
	var mouth := c + Vector2(h.mouth[0], h.mouth[1])
	var berth := c + Vector2(h.berth[0], h.berth[1])
	var half := float(h.half)
	var fs: Dictionary = FStyle.SHIPS[str(m.fac)]
	if g.drawer.visible(mouth.lerp(berth, 0.5), 600.0):
		var lamp := Color(str(FStyle.station(FStyle.STATION_OWNER[str(m.fac)]).lamp))
		for i in range(3):
			v.add_light(mouth.lerp(berth, i * 0.5) + Vector2(0, -half * 0.7), 60.0, 260.0, lamp, 0.7)
		for i in range(4):
			var q := mouth.lerp(berth, 0.1 + i * 0.27) + Vector2(0, -half * 0.62)
			var nm := str(fs.interceptor if i == 1 else fs.fighter)
			v.put(nm, q, PI if i % 2 == 0 else 0.0, 1.0, Color(0, 0, 0, 1), 4.0, ORDER + 100.0 + i)
	# a patrol goes round and round
	for i in range(4):
		var w := t * 0.045 + (i / 2) * PI + (i % 2) * 0.035
		var q := c + Vector2(cos(w) * 1950.0, sin(w) * (820.0 + (i % 2) * 60.0))
		if g.drawer.visible(q, 80.0):
			var a := Vector2(-sin(w) * 1950.0, cos(w) * 820.0).angle()
			v.put(str(fs.fighter), q, a, 1.0, Color(0, 0, 0, 1), 0.0, q.y)
			g.vworld._defer_fx("plume", [q - Vector2.from_angle(a) * 12.0, -Vector2.from_angle(a), 0.6, glow, 0.7])
	# engines idling (a ship's; a war base's few only glow)
	for q in l.engines:
		var p := c + Vector2(-float(l.length) * 0.5 + 96.0, float(q[0])) + Vector2(0, (deck - float(q[1])) * v.view_tan)
		if str(m.kind) == "ship" and g.drawer.visible(p, 260.0):
			g.vworld._defer_fx("plume", [p, Vector2.LEFT, 0.5 + 0.08 * sin(t * 5.0 + float(q[0])), glow, float(q[2]) * 0.3])
	# warning lights on its highest points
	for i in range(l.blink.size()):
		var f := fmod(t + i * 0.43, 2.4)
		var b: Array = l.blink[i]
		var p := c + Vector2(b[0], b[1]) - Vector2(0, (float(b[2]) - deck) * v.view_tan)
		if f < 0.5 and g.drawer.visible(p, 40.0):
			g.vworld._defer_fx("halo", [p, 22.0, Color(1.0, 0.36, 0.26), 0.85 * sin(f / 0.5 * PI)])

func draw(dr, wi: int):
	for m in here(wi):
		if not dr.visible(m.p, REACH):
			continue
		if g.zoom < 0.55 or (g.S.player as Vector2).distance_to(m.p) < 2600.0:
			var px := 11 if g.zoom >= 0.55 else int(clampf(10.0 / g.zoom, 10, 64))
			dr.label(m.p + Vector2(0, -760), str(m.name).to_upper(), g.factions.color(str(m.fac)), px)
