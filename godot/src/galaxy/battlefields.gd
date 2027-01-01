extends RefCounted
## Where fleet battles are fought: away from the station, in a place with a
## face of its own. Reached as g.bfields.
##
##  * spot(wi, n) is the n-th battlefield of a planet's space: past the belt or
##    in the wide gap inside it, clear of everything else there. Every battle
##    fought in a system moves the next one on (galaxy_events close()).
##  * A battlefield is one or two of LANDS. "rocks": big asteroids, real ones
##    (rocks.gd, marked "bf"), that stop shots from either side, and that ships
##    fly round. "graves": dead ships adrift over dark gas; over one of the
##    great hulls (titans.hulks) you have cover. "storm": a violet cloud whose
##    lightning hits whoever is near, yours or theirs, and where locks are short
##    and don't hold.
##  * It stays there after the battle until you fly off (drop()).
##
## The event keeps its place and lands (e.spot, e.land). What is here is by
## `cur` and is not saved, except that the rocks sit in the world's belt; any
## left behind by an old save are swept out (_sweep).

const Voxel := preload("res://src/art/voxel.gd")
const Eater := preload("res://src/galaxy/deep/eater_body.gd")
const Energy := preload("res://src/art/energy.gd")
const Limbs := preload("res://src/art/limbs.gd")
const Haze := preload("res://src/galaxy/deep/haze.gd")

const LANDS := [["rocks"], ["graves"], ["storm"], ["graves", "rocks"], ["storm", "graves"], ["storm", "rocks"]]
const NAMES := {"rocks": "an asteroid field", "graves": "a ship graveyard", "storm": "a storm cloud",
	"graves rocks": "a ship graveyard among asteroids", "storm graves": "a ship graveyard in a storm cloud", "storm rocks": "an asteroid field in a storm cloud"}
const OUTSIDE := 1750.0        # past the belt's outer edge
const INSIDE := 0.58           # or this share of the way out to its inner edge
const BESIDE := 1350.0         # from the landmark, when a siege is fought there
const ANGLES := 40
const HOME_OFF := 5500.0       # from the station at least
const ROOM := 3000.0           # and from anything else
const NEAR := 6200.0           # its gas shows from here
const HALF := Vector2(1420.0, 940.0)   # rocks and wrecks lie within this
const SIZES := [150.0, 135.0, 120.0, 100.0, 85.0, 70.0, 55.0, 45.0]
const ROCKS := 26
const GAP := 170.0             # between rocks: a big ship goes through
const LANE := 330.0            # clear out along the middle, where the safe line is
const CELL := 320.0
const BERTH := 60.0            # room a ship leaves a rock
const HULKS := 26
const CHUNKS := 90
const BOLT_T := Vector2(1.5, 3.4)      # seconds between strikes
const BUILD := 1.1             # the cloud glows this long first
const FLASH := 0.35
const BOLT_R := 42.0
const BOLT_HP := 0.16          # of a small ship's hull and shield; big ones shrug it off
const BOLT_YOU := 0.13         # of yours
const BIG_K := 0.25
const SIGHT := 0.55            # of the usual range for a lock, in a storm
const LOSE := 0.3              # chance a second that a missile loses you or yours loses them
const STRAY := 1.7             # a gunner's error in a storm

var g
var rng := RandomNumberGenerator.new()
var cur: Dictionary = {}       # {id, wi, p, land, set}
var grid: Dictionary = {}      # cell -> rocks that reach into it
var grid_ver := Vector2i(-1, -1)
var strikes: Array = []        # {a, b, t, hit, sd}
var bolt_t := 2.0
var nodes: Array = []
var sheet: Node2D
var under
var things: Array = []
var chunks: Array = []
var spots := {}
var spots_for = null
var hits := 0                  # lightning strikes on ships (tests)

func _init(game):
	g = game
	rng.seed = 7117

func clear():
	drop()
	spots = {}
	bolt_t = 2.0
	hits = 0

# ------------------------------------------------------------------- where

func fought(si: int) -> int:
	return int((g.gevents.st().get("fought", {}) as Dictionary).get(str(si), 0))

func moved_on(si: int):
	var s: Dictionary = g.gevents.st()
	if not s.get("fought") is Dictionary:
		s.fought = {}
	s.fought[str(si)] = fought(si) + 1

## The n-th battlefield at planet wi. A story's battles are always at the first.
func spot(wi: int, n := 0) -> Vector2:
	if not is_same(spots_for, g.db.systems):
		spots = {}
		spots_for = g.db.systems
	var key := wi if not g.fermata.here(wi) else -1 - wi        # your home ship takes some of the room
	if not spots.has(key):
		spots[key] = _spots(wi)
	var all: Array = spots[key]
	return all[n % all.size()]

func _spots(wi: int) -> Array:
	var si: int = g.db.system_of(wi)
	var rg: Dictionary = g.rocks.ring(wi)
	var taken: Array = [g.mothers.pos(wi, "ship"), g.mothers.pos(wi, "base")]
	for s in g.universe.sites(wi):
		taken.append(s.p)
	for gt in g.gates.of_system(si):
		if gt.has("p"):
			taken.append(gt.p)
	taken.append_array(g.exchange.spots(wi))
	if wi == int(g.universe.outlaw_wi()):
		taken.append(g.universe.outlaw_pos(wi))
	var lm: Dictionary = g.landmarks.of_system(si)
	if not lm.is_empty() and int(lm.wi) == wi:
		taken.append(lm.p)
	var out: Array = []
	var best: Vector2 = rg.c
	var bd := -INF
	for i in range(ANGLES):
		for r in [float(rg.out) + OUTSIDE, float(rg["in"]) * INSIDE]:
			var p: Vector2 = ((rg.c as Vector2) + Vector2.from_angle(TAU * i / ANGLES) * r).round()
			var d := (p.length() - HOME_OFF) + ROOM
			for q in taken:
				d = minf(d, p.distance_to(q))
			if g.mothers.clear_spot(wi, p) != p:
				d -= ROOM
			if d >= ROOM:
				out.append(p)
			if d > bd:
				bd = d
				best = p
	if out.is_empty():
		return [best]
	# the next one is never beside the last
	var r2 := RandomNumberGenerator.new()
	r2.seed = 90210 + wi * 77
	var list: Array = [out.pop_at(r2.randi() % out.size())]
	while not out.is_empty() and list.size() < 8:
		var far := 0
		var fd := -1.0
		for i in range(out.size()):
			var d := INF
			for q in list:
				d = minf(d, (out[i] as Vector2).distance_to(q))
			if d > fd:
				fd = d
				far = i
		list.append(out.pop_at(far))
	return list

## What kind of place the n-th battle at planet wi is fought in.
func land(wi: int, n := 0) -> Array:
	return (LANDS[(posmod(wi * 5, LANDS.size()) + n) % LANDS.size()] as Array).duplicate()

func title(e: Dictionary) -> String:
	return str(NAMES.get(" ".join(PackedStringArray(e.get("land", []))), "open space"))

## The same before there is an event: the next battle at planet wi, or a story's.
func title_at(wi: int, story := false) -> String:
	return title({"land": _story(land(wi)) if story else land(wi, fought(g.db.system_of(wi)))})

func has(e: Dictionary, k: String) -> bool:
	return k in e.get("land", [])

## A new event gets its place (galaxy_events open, open_arc).
func give(e: Dictionary):
	var n := 0 if e.has("arc") else fought(int(e.si))
	e.spot = spot(int(e.wi), n)
	e.land = land(int(e.wi), n)
	if e.has("arc"):
		e.land = _story(e.land)
		return
	# now and then a full siege is fought in sight of the system's landmark
	var lm: Dictionary = g.landmarks.of_system(int(e.si))
	if g.titans.big(e) and n % 3 == 2 and not lm.is_empty() and int(lm.wi) == int(e.wi):
		var c: Vector2 = g.rocks.ring(int(e.wi)).c
		e.spot = ((lm.p as Vector2) + Vector2(0.0, BESIDE if c.y > float(lm.p.y) else -BESIDE)).round()
		e.land = ["graves"]

## Stories stage their own things in the middle: no rocks there.
func _story(l: Array) -> Array:
	l.erase("rocks")
	return l if not l.is_empty() else ["graves"]

# -------------------------------------------------------------- coming and going

## Every step in space (galaxy_events.step).
func step(e: Dictionary, dt: float):
	var wi := int(g.S.current)
	var me: Vector2 = g.S.player
	if not cur.is_empty() and not is_same(cur.of, g.S):
		drop()            # another game was loaded: its battle may have the same number
	if not e.is_empty() and e.has("land") and (cur.is_empty() or int(cur.id) != int(e.id)):
		var p: Vector2 = g.msiege.field(e)
		if me.distance_to(p) < NEAR:
			drop()
			cur = {"id": int(e.id), "wi": wi, "p": p, "land": e.land, "set": false, "of": g.S}
			_dress()
	if cur.is_empty():
		if grid_ver.x < 0:
			_sweep(wi)
			grid_ver.x = 0
		return
	if int(cur.wi) != wi or me.distance_to(cur.p) > NEAR + 400.0:
		drop()
		return
	var on: bool = g.battle.live(e) and int(e.id) == int(cur.id)
	if on and not cur.set:
		cur.set = true
		cur.p = e.p
		if has(e, "rocks") and g.msiege.giants(e).is_empty():
			_stones(e)
	if storm():
		_storm(e if on else {}, dt)

## The battlefield goes: you flew off, or it is another game.
func drop():
	for n in nodes:
		if is_instance_valid(n):
			n.queue_free()
	nodes = []
	sheet = null
	under = null
	things = []
	chunks = []
	strikes = []
	if not cur.is_empty() and int(cur.wi) < g.S.get("worlds", []).size():
		_sweep(int(cur.wi))
	cur = {}
	grid = {}
	grid_ver = Vector2i(-1, -1)

func _sweep(wi: int):
	var w: Dictionary = g.S.worlds[wi]
	var rocks: Array = w.get("rocks", [])
	if not rocks.any(func(r): return r.has("bf")):
		return
	w.rocks = rocks.filter(func(r): return not r.has("bf"))
	g.rocks.rebuild(wi)

func storm() -> bool:
	return not cur.is_empty() and "storm" in cur.land

# ------------------------------------------------------------------- the rocks

func _stones(e: Dictionary):
	var wi := int(e.wi)
	_sweep(wi)
	var w: Dictionary = g.S.worlds[wi]
	var r := RandomNumberGenerator.new()
	r.seed = 5200 + int(e.id) * 17
	var kinds: Array = g.db.planets[wi].resources
	var want := ROCKS if (e.land as Array).size() == 1 else ROCKS * 2 / 3
	var put: Array = []
	for i in range(500):
		if put.size() >= want:
			break
		var size: float = float(SIZES[mini(put.size() * SIZES.size() / want, SIZES.size() - 1)]) * r.randf_range(0.92, 1.08)
		var q := Vector2(r.randf_range(-HALF.x, HALF.x), r.randf_range(-HALF.y, HALF.y))
		if (absf(q.y) < LANE + size and absf(q.x) > 520.0) or q.length() < size + 170.0 or _titan_near(e, q, size):
			continue
		if put.any(func(o): return (o[0] as Vector2).distance_to(q) < size + float(o[1]) + GAP) or (g.S.player as Vector2).distance_to(e.p + q) < size + 120.0:
			continue
		put.append([q, size])
		var k: Dictionary = g.rocks.add_rock(w, e.p + q, size, int(kinds[r.randi() % kinds.size()]), -1, 5, wi, r, false)
		k.speed = 0.0              # it stays where it is
		k.bf = 1
	g.rocks.rebuild(wi)

## A siege's titans need their flank to themselves.
func _titan_near(e: Dictionary, q: Vector2, size: float) -> bool:
	if not g.titans.big(e):
		return false
	return absf(absf(q.y) - g.titans.ASIDE) < 330.0 + size

## Battlefield rocks by cell, kept up as they are mined away.
func _grid() -> Dictionary:
	var w: Dictionary = g.S.worlds[int(cur.wi)]
	var now := Vector2i(w.rocks.size(), g.rocks.rock_ver)
	if now == grid_ver:
		return grid
	grid_ver = now
	grid = {}
	for r in w.rocks:
		if not r.has("bf"):
			continue
		var reach := float(r.size) + 180.0
		var a := (((r.p as Vector2) - Vector2(reach, reach)) / CELL).floor()
		var b := (((r.p as Vector2) + Vector2(reach, reach)) / CELL).floor()
		for x in range(int(a.x), int(b.x) + 1):
			for y in range(int(a.y), int(b.y) + 1):
				var c := Vector2i(x, y)
				if not grid.has(c):
					grid[c] = []
				grid[c].append(r)
	return grid

func rocky() -> bool:
	return not cur.is_empty() and bool(cur.set) and "rocks" in cur.land

## Every rock of the field as [place, radius] (cover.gd near()).
func solids() -> Array:
	if not rocky():
		return []
	return (g.S.worlds[int(cur.wi)].rocks as Array).filter(func(r): return r.has("bf")).map(func(r): return [r.p, float(r.size) * float(g.ship.ROCK_SOLID)])

func _at(p: Vector2) -> Array:
	return _grid().get(Vector2i(floori(p.x / CELL), floori(p.y / CELL)), [])

## Does a rock stop a shot from a to b? Where, or INF.
func stop(a: Vector2, b: Vector2) -> Vector2:
	if not rocky():
		return Vector2.INF
	var d := a.distance_to(b)
	var n := maxi(1, ceili(d / CELL))
	var best := Vector2.INF
	var bd := INF
	for i in range(n + 1):
		for r in _at(a.lerp(b, float(i) / n)):
			var rr := float(r.size) * float(g.ship.ROCK_SOLID)
			var c := Geometry2D.get_closest_point_to_segment(r.p, a, b)
			var off := c.distance_squared_to(r.p)
			if off < rr * rr:
				var at := c - (b - a).normalized() * sqrt(rr * rr - off)
				var l := a.distance_squared_to(at)
				if l < bd:
					bd = l
					best = at
		if best != Vector2.INF:
			return best
	return best

## Where to steer for `to` with a hull of radius r, round any rock in the way.
func round_rocks(p: Vector2, to: Vector2, r: float) -> Vector2:
	if not rocky():
		return to
	var d := to - p
	var far := minf(d.length(), 260.0 + r)
	if far < 1.0:
		return to
	d = d.normalized()
	for q in [p, p + d * far * 0.5, p + d * far]:
		for k in _at(q):
			var o: Vector2 = (k.p as Vector2) - p
			var rr := float(k.size) * float(g.ship.ROCK_SOLID) + r + BERTH
			var on := o.dot(d)
			if on < 0.0 or on > far + rr or absf(o.dot(d.orthogonal())) > rr:
				continue
			# past the side it is already nearer to
			var side := d.orthogonal() * (-1.0 if o.dot(d.orthogonal()) > 0.0 else 1.0)
			return (k.p as Vector2) + side * (rr + 30.0)
	return to

## A hull of radius r at p, kept out of the rocks.
func keep_out(p: Vector2, r: float) -> Vector2:
	if not rocky():
		return p
	for k in _at(p):
		var o: Vector2 = p - (k.p as Vector2)
		var rr := float(k.size) * float(g.ship.ROCK_SOLID) + r
		if o.length_squared() < rr * rr:
			p = (k.p as Vector2) + (o.normalized() if o != Vector2.ZERO else Vector2.UP) * rr
	return p

# ------------------------------------------------------------------- the storm

## How far a lock or an aimed missile reaches here, of the usual.
func sight() -> float:
	return SIGHT if storm() and (g.S.player as Vector2).distance_to(cur.p) < 2200.0 else 1.0

func loses(dt: float) -> bool:
	return sight() < 1.0 and rng.randf() < LOSE * dt

func stray() -> float:
	return STRAY if storm() else 1.0

func _storm(e: Dictionary, dt: float):
	bolt_t -= dt
	if bolt_t <= 0.0:
		bolt_t = rng.randf_range(BOLT_T.x, BOLT_T.y)
		var c: Vector2 = cur.p + Vector2(rng.randf_range(-HALF.x, HALF.x), rng.randf_range(-HALF.y, HALF.y))
		var way := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(260.0, 430.0)
		strikes.append({"a": c - way, "b": c + way, "t": -BUILD, "hit": false, "sd": rng.randi() % 9999})
	for s in strikes:
		s.t = float(s.t) + dt
		if float(s.t) >= 0.0 and not s.hit:
			s.hit = true
			_strike(e, s)
	if not strikes.is_empty() and float(strikes[0].t) > FLASH:
		strikes.pop_front()

func _strike(e: Dictionary, s: Dictionary):
	var a: Vector2 = s.a
	var b: Vector2 = s.b
	if not g.smoke:
		g.audio.play("ray_clap", (a + b) * 0.5, -4.0)
	var me: Vector2 = g.S.player
	if not g.combat.flag_down() and not g.battle.pod_on() and not (not e.is_empty() and g.battle.in_safe(e)) and Geometry2D.get_closest_point_to_segment(me, a, b).distance_to(me) < BOLT_R:
		hits += 1
		g.combat.hit_player((g.combat.flag_max() + g.pilot.shield_max()) * BOLT_YOU / maxf(0.1, g.battle.hit_k()), "", me + (b - a).normalized() * 30.0)
	if e.is_empty():
		return
	for o in g.battle.ships(e):
		if o.has("goal") or o.get("disabled", false) or float(o.hp) <= 0.0:
			continue
		if Geometry2D.get_closest_point_to_segment(o.p, a, b).distance_to(o.p) > BOLT_R:
			continue
		hits += 1
		var k := BOLT_HP * (1.0 if int(o.row) == 0 else BIG_K)
		if g.combat.hit(int(e.wi), o, (g.combat.hp_cap(o) + g.combat.sh_cap(o)) * k):
			g.combat.destroy(int(e.wi), o)

# ------------------------------------------------------------------- on screen

func _dress():
	if g.smoke or g.vworld == null:
		return
	var r := RandomNumberGenerator.new()
	r.seed = 1200 + int(cur.id) * 13
	var graves: bool = "graves" in cur.land
	if graves or storm():
		sheet = Node2D.new()
		sheet.show_behind_parent = true
		sheet.position = cur.p
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/graves.gdshader")
		m.set_shader_parameter("view_tan", tan(deg_to_rad(38.0)))
		m.set_shader_parameter("puff", preload("res://assets/deep/cloud_puff.webp"))
		m.set_shader_parameter("edge", Vector4(2300.0, 1750.0, 3700.0, 2900.0))
		if storm():
			for k in Haze.LOOK:
				if k != "clear_r":
					m.set_shader_parameter(k, Haze.LOOK[k])
		sheet.material = m
		var n := sheet
		n.draw.connect(func(): n.draw_rect(Rect2(-3700, -2900, 7400, 5800), Color.WHITE))
		_add(sheet)
	if graves:
		var names := ["vx_ww_haul_bow_p0", "vx_ww_old_p1", "vx_ww_war_bow", "vx_ww_haul_stern_p0", "vx_ww_war_stern_p1", "vx_ww_old_p0", "vx_ww_haul_mid", "vx_ww_old_p2", "vx_ww_war_mid_p1", "vx_ww_fast_tail_p0"]
		for i in range(HULKS):
			things.append({"m": names[i % names.size()], "p": cur.p + Vector2(-1650 + 550 * (i % 7) + r.randf_range(-190, 190), -900 + 600 * (i / 7) + r.randf_range(-190, 190)),
				"z": r.randf_range(-300, -130), "s": r.randf_range(1.2, 1.7), "turn": r.randf() * TAU, "roll": r.randf() * TAU, "v": r.randf_range(-0.02, 0.02)})
		for i in range(CHUNKS):
			chunks.append([cur.p + Vector2(r.randf_range(-1700, 1700), r.randf_range(-1150, 1150)), r.randf_range(-160, -40), r.randi() % 2, r.randf_range(0.7, 2.0), r.randf() * TAU, r.randf_range(-0.25, 0.25)])
		under = Voxel.new(g)
		under.draw_fn = func(v): _draw_wrecks(v)
		_add(under)

func _add(n: Node2D):
	g.add_child(n)
	g.move_child(n, g.vworld.layer.get_index())
	nodes.append(n)

func _draw_wrecks(v):
	var t := float(g.time)
	for b in things:
		if g.drawer.visible(b.p, 420.0):
			var w := {"m": b.m, "s": b.s, "turn": float(b.turn) + t * float(b.v), "roll": float(b.roll) + t * 0.02}
			Eater.hulk(v, w, Vector3(b.p.x, b.p.y, float(b.z)), 0.0, -2.0e6 + float(b.z))
	for b in chunks:
		if g.drawer.visible(b[0], 60.0):
			var a: float = float(b[4]) + t * float(b[5])
			v.put_limb("vx_wreck_chunk_%d" % b[2], Vector3(b[0].x, b[0].y, b[1]), Limbs.aim(Vector3(cos(a), sin(a), 0.4), Vector3(0.5 * sin(a * 1.3), 0.3, 1.0).normalized()), Vector3(0, 0, 3), b[3], 0.0, -1.0e6 + float(b[1]))

## Voxel pass (combat_view): the lightning, and the light it throws in the gas.
func draw_voxel(v):
	if cur.is_empty():
		return
	if under != null:
		under.queue_redraw()
	var lamp := PackedVector4Array()
	var col := PackedVector4Array()
	for s in strikes:
		var u := float(s.t)
		var k := (u + BUILD) / BUILD * (0.5 + 0.5 * absf(sin(u * 23.0))) if u < 0.0 else 3.0 * (1.0 - u / FLASH)
		for f in [0.15, 0.5, 0.85]:
			var q: Vector2 = (s.a as Vector2).lerp(s.b, f) - (cur.p as Vector2)
			lamp.append(Vector4(q.x, q.y, -60.0, 420.0))
			col.append(Vector4(0.75, 0.7, 1.0, 2.0 * k))
		if u >= 0.0 and u < FLASH:
			var sd := int(s.sd) + int(u / 0.09)
			var on := 1.0 - u / FLASH * 0.5
			Energy.bolt(v, s.a, s.b, v.energy(Color("#c9b6ff"), 0.12), sd, 1.9 * on, 10.0)
			var way: Vector2 = (s.b - s.a) * 0.4
			Energy.bolt(v, (s.a as Vector2).lerp(s.b, 0.45), (s.a as Vector2).lerp(s.b, 0.45) + way.rotated(0.8 if int(s.sd) % 2 == 0 else -0.8), v.energy(Color("#c9b6ff"), 0.05), sd + 9, 1.1 * on, 10.0)
	if sheet != null:
		var n := mini(24, lamp.size())
		lamp.resize(24)
		col.resize(24)
		var m: ShaderMaterial = sheet.material
		m.set_shader_parameter("t", float(g.time))
		m.set_shader_parameter("lamp", lamp)
		m.set_shader_parameter("lamp_col", col)
		m.set_shader_parameter("lamps", n)
