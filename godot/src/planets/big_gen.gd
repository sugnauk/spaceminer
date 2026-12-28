extends RefCounted
## Ground for the two big planet contracts (mission overhaul stage 7), the way
## field_gen.gd lays out settlements and gorges: landing sites that only exist
## while the contract is on. field_gen.gd hands these kinds on to here.
##
##   "fortress"   a walled base on a plateau under a cliff (base_assault.gd).
##                Facts in m.fort:
##                  c, rx, ry    middle and half sizes of the wall (world units)
##                  gate, jam    the main gate, the Rect2 of the crawler burnt in it
##                  cliff        [points] up the cliff path; breach: where it comes in
##                  road, track, haul    from your ship to each of the three
##                  mouth, dig   the old mine's mouth; its rubble, from the outside in
##                  mine         [points] down the middle of the cutting
##                  shield, guns, radio, command, cells, desk, drag    where you work
##                  nests, towers, posts
##   "fallen"     a capital ship in two halves (crashed_ship.gd). Facts in m.fallen:
##                  front, back  Rect2 of each half; ry(x) the front's half depth
##                  gap          the middle of the break
##                  pirates, clan   the two camps
##                  scar         [points] along the furrow it ploughed
##                  hatch, vent  the side ways into the back half
##                  reactor, valves, recorder, cabin
##                  parts        what can be cut free

const Gen := preload("res://src/planets/surface_gen.gd")
const T := 24.0
const KINDS := ["fortress", "fallen"]
const SEG := 48.0
const GATE := 66.0               # half the width of the main gate
const BREACH := 40.0
const TUNNEL := 2.5              # half the width of the mine cutting, in tiles
const PLATE := 48.0
const ROOF := 66.0               # length of a slice of the stern's back

static func _fg():
	return load("res://src/planets/field_gen.gd")

static func plan(m: Dictionary, _site: Dictionary, rng: RandomNumberGenerator):
	var cx := Gen.W / 2
	if str(m.kind) == "fortress":
		m.fort = {"c": Vector2(cx + 10 + rng.randi_range(-2, 2), 33.0) * T, "rx": 29.0 * T, "ry": 15.0 * T, "warp": rng.randf() * TAU}
		Gen._landing_patch(m, Rect2i(cx - 44, 69, 24, 21), 1)
		_ways(m, rng)
	else:
		m.fallen = {"front": Rect2(43.0 * T, 38.0 * T, 30.0 * T, 14.0 * T), "back": Rect2(80.5 * T, 40.0 * T, 11.0 * ROOF, 12.0 * T)}
		Gen._landing_patch(m, Rect2i(9, 17, 24, 21), 2)

## Where the base is open, and the tracks that lead there.
static func _ways(m: Dictionary, rng: RandomNumberGenerator):
	var f: Dictionary = m.fort
	f.ways = {"gate": PI * 0.5 + rng.randf_range(0.02, 0.26), "breach": PI + rng.randf_range(-0.12, 0.12), "mine": rng.randf_range(0.72, 0.84)}
	f.gate = rim(m, f.ways.gate)
	f.breach = rim(m, f.ways.breach)
	var into := rim(m, f.ways.mine)
	f.mouth = Vector2(into.x + 40.0, 61.5 * T)
	var pad: Vector2 = m.pads[0].c
	var b: Vector2 = f.breach
	f.cliff = [Vector2(15.0 * T, 49.0 * T), Vector2(17.0 * T, 38.0 * T), Vector2(b.x - 13.0 * T, b.y - 4.5 * T), b + Vector2(-3.4 * T, 0)]
	f.road = [pad + Vector2(170, -60), Vector2(lerpf(pad.x, f.gate.x, 0.55), pad.y - 130.0), f.gate + Vector2(-60, 190), f.gate]
	f.track = [pad + Vector2(-90, -170), Vector2(14.0, 58.0) * T, f.cliff[0], Vector2(15.0, 43.0) * T]
	f.haul = [f.road[1], Vector2(f.mouth.x - 60.0, 74.0 * T), f.mouth + Vector2(0, 60)]

## A slope up where a track crosses the edge of a terrace.
static func _slope(m: Dictionary, row: PackedFloat32Array, pts: Array):
	for i in range(pts.size() - 1):
		for k in range(41):
			var p: Vector2 = (pts[i] as Vector2).lerp(pts[i + 1], k / 40.0) / T
			var x := int(p.x)
			if absf(p.y - row[x]) > 0.8:
				continue
			var y := roundi(row[x])
			for d in range(-3, 4):
				row[x + d] = y
				if absi(d) < 3:
					m.ramp[Gen.idx(x + d, y)] = 1
			return

# ---------------------------------------------------------------- terraces

static func levels(m: Dictionary):
	var nz = _fg()._noise(m, 0.035)
	var rows: Array = []
	for k in range(Gen.MAX_LV):
		var row := PackedFloat32Array()
		row.resize(Gen.W)
		for x in range(Gen.W):
			row[x] = _edge(m, k, x, nz.get_noise_2d(float(x), 50.0 * k))
		rows.append(row)
	for row in rows:
		for x in range(1, Gen.W):
			row[x] = clampf(row[x], row[x - 1] - 2.0, row[x - 1] + 2.0)
		for x in range(Gen.W - 2, -1, -1):
			row[x] = clampf(row[x], row[x + 1] - 2.0, row[x + 1] + 2.0)
	for k in range(1, Gen.MAX_LV):
		for x in range(Gen.W):
			rows[k][x] = maxf(rows[k][x], rows[k - 1][x] + 3.0)
	if m.has("fort"):
		for pts in [m.fort.road, m.fort.track, m.fort.haul]:
			for k in range(1, 4):
				_slope(m, rows[k], pts)
	for y in range(Gen.H):
		for x in range(Gen.W):
			var l := 0
			for row in rows:
				if y + 0.5 < row[x]:
					l += 1
			m.lv[y * Gen.W + x] = l
	if m.has("fort"):
		# down off the cliff to the breach, rising west
		var b := Gen.tile_of(m.fort.breach)
		var edge := 0
		for y in range(b.y - 2, b.y + 3):
			while m.lv[y * Gen.W + edge] >= 4 or edge < 20:
				edge += 1
		for y in range(b.y - 2, b.y + 3):
			for x in range(20, edge):
				m.lv[y * Gen.W + x] = 4
			m.ramp[y * Gen.W + edge] = 3
		m.fort.down = Vector2(edge, b.y + 0.5) * T
	for st in m.stamps:
		var r: Rect2i = st.r
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				m.lv[Gen.idx(x, y)] = int(st.lv)

## Row where the ground steps down from level 5 - k to 4 - k.
static func _edge(m: Dictionary, k: int, x: int, n: float) -> float:
	if str(m.kind) == "fortress":
		match k:
			0:
				return 9.0
			1:                       # the cliff west of the base, one step over it
				return 45.0 + n * 3.0 if x < 29 else 14.0 + n * 1.5
			2:                       # the plateau, with a tongue out to the old mine
				return 56.0 + n * 2.0 if x < Gen.W / 2 + 22 else 66.0 + n * 3.0
			3:
				return 65.0 + n * 2.0 if x < Gen.W / 2 else 78.0 + n * 4.0
		return Gen.H + 10.0
	match k:
		0:
			return 8.0
		1:
			return 11.5 + n * 1.5
		2:
			return 15.0 + n * 1.5
		3:
			return 80.0 + n * 8.0
	return Gen.H + 10.0

# ---------------------------------------------------------------- content

static func content(m: Dictionary, _site: Dictionary, rng: RandomNumberGenerator):
	if str(m.kind) == "fortress":
		_fort(m, rng)
	else:
		_fallen(m, rng)
	for i in range(m.nat_pre.size()):          # the slopes go round what is rock
		if m.nat_pre[i] >= Gen.NAT_ROCK:
			m.block[i] = 1

## The base wall's line at an angle.
static func rim(m: Dictionary, a: float, k := 1.0) -> Vector2:
	var f: Dictionary = m.fort
	var s := float(f.warp)
	var r := 1.0 + 0.05 * sin(2.0 * a + s) + 0.045 * sin(3.0 * a + s * 1.7) + 0.02 * sin(5.0 * a + s * 2.3)
	return f.c + Vector2(cos(a) * float(f.rx), sin(a) * float(f.ry)) * r * k

## Is a point inside the wall?
static func within(m: Dictionary, p: Vector2, k := 1.0) -> bool:
	var f: Dictionary = m.fort
	var d: Vector2 = (p - (f.c as Vector2)) / Vector2(float(f.rx), float(f.ry))
	var a := d.angle()
	return d.length() < ((rim(m, a, k) - (f.c as Vector2)) / Vector2(float(f.rx), float(f.ry))).length()

static func _fort(m: Dictionary, rng: RandomNumberGenerator):
	var fg = _fg()
	var f: Dictionary = m.fort
	var c: Vector2 = f.c
	var ways: Dictionary = f.ways
	var into := rim(m, ways.mine)
	_cut(m, into, rng)
	# rock from the cliff's foot to the wall, either side of the breach: the only
	# way to it is down off the cliff
	for y in range(Gen.tile_of(f.breach).y - 14, Gen.tile_of(f.breach).y + 15):
		var dy := absf(y + 0.5 - (f.breach as Vector2).y / T)
		if dy < 5.2 + sin(y * 2.1) * 0.5:
			continue
		for x in range(10, Gen.tile_of(f.gate).x - 9):
			var i := y * Gen.W + x
			if m.lv[i] == 3 and m.ramp[i] == 0 and not within(m, Vector2(x + 0.5, y + 0.5) * T, 1.04) and dy < 11.0 + sin(x * 0.8) * 1.3 + 0.12 * (x - 30):
				m.nat_pre[i] = Gen.NAT_CRAG if dy > 6.6 else Gen.NAT_ROCK
	_wall(m, ways, rng)
	# what stands inside, each a little off its mark
	var off := func() -> Vector2: return Vector2(rng.randf_range(-16, 16), rng.randf_range(-10, 10))
	f.command = c + Vector2(20, -200) + off.call()
	f.door = f.command + Vector2(-9, 62)
	f.shield = c + Vector2(400, -84) + off.call()
	f.guns = c + Vector2(262, 132) + off.call()
	f.radio = c + Vector2(-420, -66) + off.call()
	f.cells = c + Vector2(-318, 128) + off.call()
	f.solid = {"command": Vector2(142, 78), "shield": Vector2(84, 58), "guns": Vector2(96, 52), "radio": Vector2(58, 42), "cells": Vector2(86, 34)}
	for k in f.solid:                          # base_assault.gd draws them: they change
		m.solids.append(Rect2((f[k] as Vector2) - (f.solid[k] as Vector2) * 0.5, f.solid[k]))
	f.work = {"shield": f.shield + Vector2(0, 46), "guns": f.guns + Vector2(-12, 42), "radio": f.radio + Vector2(14, 34), "cells": f.cells + Vector2(0, 34)}
	f.drag = f.work.guns + Vector2(4, 14)
	f.desk = f.door + Vector2(74, 20)
	Gen._prop(m, "vx_fo_desk", f.desk, 0.0, 1.0, Vector2(40, 16))
	Gen._prop(m, "vx_fo_barracks", c + Vector2(-206, -140) + off.call(), 0.0, 1.0, Vector2(108, 44))
	Gen._prop(m, "vx_fo_barracks", c + Vector2(-104, 48) + off.call(), 0.0, 1.0, Vector2(108, 44))
	Gen._prop(m, "vx_fo_stores", c + Vector2(218, -176) + off.call(), 0.0, 1.0, Vector2(86, 44))
	f.tanks = c + Vector2(126, 18) + off.call()
	Gen._prop(m, "vx_fo_tanks", f.tanks, 0.0, 1.0, Vector2(70, 32))
	# roads: from your ship to the gate, then what boots have worn inside
	fg._road(m, f.road, 1.6)
	fg._road(m, f.track, 0.9)
	fg._road(m, f.haul, 0.9)
	fg._road(m, [f.gate, f.gate + Vector2(10, -90), f.door + Vector2(30, 40), f.door], 1.7)
	for k in f.work:
		var w: Vector2 = f.work[k]
		fg._road(m, [f.door + Vector2(30, 60), w.lerp(f.door, 0.45) + Vector2(rng.randf_range(-20, 20), 24), w + Vector2(0, 8)], 1.1)
	fg._road(m, [f.mine[-1], f.mine[-1].lerp(c, 0.4)], 1.0)
	for q in [Vector2(-60, 60), Vector2(60, 84), Vector2(10, 110)]:
		fg._disc(m, (f.door + q) / T, rng.randf_range(2.4, 3.6), Gen.SURF_PATH)
	_cliff(m, rng)
	# gun nests that look down the road, one over the door; towers
	f.nests = [f.gate + Vector2(-104, -74), f.gate + Vector2(104, -66), f.door + Vector2(-70, 40)]
	f.towers = [f.gate + Vector2(176, -92), f.cliff[1] + Vector2(54, 34), f.cliff[2] + Vector2(66, 10)]
	for i in range(3):
		Gen._prop(m, "vx_fo_tower", f.towers[i], 0.0, 1.0, Vector2(38, 34))
		m.lamps.append((f.towers[i] as Vector2) + Vector2(0, 70))
	for p in [f.door + Vector2(118, -6), c + Vector2(-210, -96), c + Vector2(224, -132)]:
		m.crates.append({"p": p, "rare": p.distance_to(f.door) < 140.0})
	# who walks where (surface.gd rooms: patrols keep to theirs)
	var ct := Gen.tile_of(c)
	m.rooms = [Rect2i(ct + Vector2i(-11, -3), Vector2i(20, 8)), Rect2i(ct + Vector2i(10, -5), Vector2i(12, 8)), Rect2i(ct + Vector2i(-23, -5), Vector2i(11, 8)),
		Rect2i(Gen.tile_of(f.gate) + Vector2i(-5, -6), Vector2i(11, 10)), Rect2i(Gen.tile_of(f.cliff[1]) - Vector2i(3, 2), Vector2i(8, 6)), Rect2i(Gen.tile_of(f.mouth) + Vector2i(-5, 1), Vector2i(10, 6))]
	m.boss_p = f.door + Vector2(0, 26)
	Gen.ground_rows().early(m)               # walled yards inside, while there is room
	# cover in the yard, thicker towards the middle
	var put := [["vx_int_crates", Vector2(24, 16), 7], ["vx_int_clut_barrels", Vector2(22, 14), 5], ["vx_int_clut_sacks", Vector2(22, 14), 6], ["vx_st_barricade_0", Vector2(48, 13), 7], ["vx_fo_cart", Vector2(36, 18), 2],
		["vx_ter_scrap_crate", Vector2(22, 18), 5]]
	for e in put:
		for i in range(int(e[2])):
			for k in range(50):
				var p := rim(m, rng.randf() * TAU, sqrt(rng.randf_range(0.03, 0.74)))
				if p.distance_to(f.gate) < 150.0 or p.distance_to(f.breach) < 90.0 or p.distance_to(f.mine[-1]) < 90.0:
					continue
				if fg._room(m, p, e[1], 15.0) and not m.keep_off.any(func(q): return (q as Rect2).has_point(p)) and not f.nests.any(func(q): return (q as Vector2).distance_to(p) < 54.0):
					Gen._prop(m, str(e[0]), p, 0.0, 1.0, e[1], 0, true)
					break
	# ... and on the way up to the gate
	for i in range(9):
		var p: Vector2 = f.gate + Vector2(rng.randf_range(-250, 250), rng.randf_range(100, 380))
		if fg._room(m, p, Vector2(40, 22), 12.0):
			Gen._prop(m, "vx_st_rock_%d" % (i % 3), p, rng.randf_range(-0.5, 0.5), 1.0, Vector2(38, 20), 0, true)
	# the crawler that burnt in the gate leaves one side of it open to people,
	# not to a mech; crates fill what is left of the gap
	var gx: float = floorf((f.gate.x + 52.0) / T - 0.5) * T + T * 0.5
	f.gap = Vector2(gx, f.gate.y)
	var x0: float = f.gate.x - GATE + 2.0
	f.jam = Rect2(x0, f.gate.y - 64.0, gx - 12.5 - x0, 128.0)
	var x1: float = f.gate.x + GATE
	if x1 - gx > 14.0:
		m.covers.append(Rect2(gx + 12.5, f.gate.y - 9.0, x1 - gx - 12.5, 18.0))
		m.props.append(["vx_int_crates", Vector2((gx + 12.5 + x1) * 0.5, f.gate.y), 0.0, minf(1.0, (x1 - gx - 12.5) / 22.0), 0, Vector2.ZERO])
	for k in ["shield", "guns", "radio", "cells"]:
		m.lamps.append((f[k] as Vector2) + Vector2(0, 60))
	for q in [f.door + Vector2(0, 30), c + Vector2(-160, 110), c + Vector2(60, 90), f.gate + Vector2(0, -40), f.gate + Vector2(0, 60), f.mouth + Vector2(30, 40)]:
		m.lamps.append(q)
	m.bare = [Rect2i(Gen.tile_of(c - Vector2(f.rx, f.ry)) - Vector2i(3, 3), Vector2i(66, 38)), Rect2i(Gen.tile_of(f.gate) - Vector2i(6, 0), Vector2i(12, 10))]

## The old mine: a cutting through solid rock from the south east, timbered over.
static func _cut(m: Dictionary, into: Vector2, rng: RandomNumberGenerator):
	var f: Dictionary = m.fort
	var run: Array = []
	var a := into + ((f.c as Vector2) - into).normalized() * 46.0
	var bend := rng.randf_range(20.0, 44.0)
	for i in range(13):
		var k := i / 12.0
		run.append(Vector2(lerpf(a.x, into.x + 40.0, k) + sin(k * PI) * bend, a.y + k * (61.5 * T - a.y)))
	f.mine = run.duplicate()
	f.mine.reverse()
	for y in range(39, 62):
		for x in range(Gen.tile_of(into).x - 8, Gen.tile_of(into).x + 13):
			var p := Vector2(x + 0.5, y + 0.5) * T
			if within(m, p, 1.05) or y > 58 and absf(p.x - f.mouth.x) > (62 - y) * T * 2.6:
				continue
			var d := INF
			for i in range(run.size() - 1):
				d = minf(d, Geometry2D.get_closest_point_to_segment(p, run[i], run[i + 1]).distance_to(p))
			if d > TUNNEL * T:
				m.nat_pre[Gen.idx(x, y)] = Gen.NAT_CRAG if d > (TUNNEL + 0.8) * T else Gen.NAT_ROCK
	f.dig = [run[8], run[4]]
	m.props.append(["vx_fo_mouth", f.mouth + Vector2(0, -8), 0.0, 1.0, 0, Vector2.ZERO])
	for i in [10, 6, 2]:
		m.props.append(["vx_fo_frame", run[i], 0.0, 1.0, 0, Vector2.ZERO])
	m.props.append(["vx_fo_cart", (run[9] as Vector2) + Vector2(-34, 0), 0.0, 1.0, 0, Vector2(30, 14)])
	m.covers.append(Rect2((run[9] as Vector2) + Vector2(-50, -8), Vector2(32, 14)))
	for i in [11, 7, 3]:
		m.lamps.append(run[i])

static func _rock(m: Dictionary, c: Vector2, r: Vector2):
	var fg = _fg()
	fg._rough(m, c, r + Vector2(1.0, 0.9), Gen.NAT_SHELF)
	fg._rough(m, c, r, Gen.NAT_ROCK)
	fg._rough(m, c, r * 0.72, Gen.NAT_CRAG)

## The way up the cliff and along its edge, past the lookouts, over the breach.
static func _cliff(m: Dictionary, rng: RandomNumberGenerator):
	var f: Dictionary = m.fort
	_fg()._road(m, [f.track[-1], f.cliff[1], f.cliff[2], f.down], 1.0)
	# rocks to go behind on the way
	for i in range(9):
		var p: Vector2 = (f.cliff[1] as Vector2).lerp(f.cliff[2], i / 8.0) + Vector2(rng.randf_range(-60, 60), rng.randf_range(-70, 80))
		if _fg()._room(m, p, Vector2(40, 22), 10.0) and m.lv[Gen.idx(int(p.x / T), int(p.y / T))] == 4:
			Gen._prop(m, "vx_st_rock_%d" % (i % 3), p, rng.randf_range(-0.5, 0.5), 1.0, Vector2(38, 20), 0, true)

static func _wall(m: Dictionary, ways: Dictionary, rng: RandomNumberGenerator):
	var f: Dictionary = m.fort
	var n := 900
	var a := float(ways.gate) + 0.01
	var p := rim(m, a)
	var i := 0
	while i < n:
		var q := p
		while q.distance_to(p) < SEG and i < n:
			i += 1
			a += TAU / n
			q = rim(m, a)
		if i >= n:
			break
		var mid := (p + q) * 0.5
		var open := false
		for k in ways:
			var g: Vector2 = rim(m, ways[k])
			open = open or g.distance_to(mid) < ({"gate": GATE, "breach": BREACH, "mine": TUNNEL * T}[k] as float) + SEG * 0.4
		if not open:
			var ang := (q - p).angle()
			if absf(ang) > PI * 0.5:
				ang += PI
			m.props.append(["vx_fo_wall_%d" % (rng.randi() % 3), mid, ang, 1.0, 0, Vector2.ZERO])
			for s in range(4):                 # it stops rounds and eyes as well as feet
				var w := p.lerp(q, (s + 0.5) / 4.0)
				m.solids.append(Rect2(w - Vector2(9, 8), Vector2(18, 16)))
			for s in range(13):
				var t := Gen.tile_of(p.lerp(q, s / 12.0))
				m.block[Gen.idx(t.x, t.y)] = 1
		p = q
	for s in [-1.0, 1.0]:
		Gen._prop(m, "vx_fo_end", f.gate + Vector2(s * (GATE + 14.0), 0), 0.0, 1.0, Vector2(30, 28))
		Gen._prop(m, "vx_fo_breach", f.breach + Vector2(0, s * 46.0), PI * 0.5 + rng.randf_range(-0.3, 0.3), 1.0, Vector2(24, 34))
		Gen._prop(m, "vx_fo_end", rim(m, ways.mine) + Vector2(s * (TUNNEL * T + 26.0), -s * 8.0), 0.0, 0.8, Vector2(22, 20))
		m.lamps.append(f.gate + Vector2(s * GATE, 40))

# ----------------------------------------------------------------- the ship

## Half the depth of the front half at x (world units): it narrows to the bow.
static func ry(m: Dictionary, x: float) -> float:
	var r: Rect2 = m.fallen.front
	var k := clampf((x - r.position.x) / (r.size.x * 0.42), 0.0, 1.0)
	return r.size.y * 0.5 * lerpf(0.6, 1.0, sqrt(k))

static func in_front(m: Dictionary, p: Vector2) -> bool:
	var r: Rect2 = m.fallen.front
	return p.x > r.position.x and p.x < r.end.x and absf(p.y - r.get_center().y) < ry(m, p.x)

## How far the deck stands off the ground: the front half lies on its near
## side, so its deck climbs away from you; the back half is nearly level.
static func rise(m: Dictionary, p: Vector2) -> float:
	if not m.has("fallen"):
		return 0.0
	var b: Rect2 = m.fallen.back
	if b.has_point(p):
		return 5.0
	if not in_front(m, p):
		return 0.0
	var r: Rect2 = m.fallen.front
	var h := ry(m, p.x)
	var k := clampf(1.0 - (p.y - (r.get_center().y - h)) / (2.0 * h), 0.0, 1.0)
	return 5.0 + 34.0 * k * smoothstep(0.0, 110.0, r.end.x - p.x)

static func _fallen(m: Dictionary, rng: RandomNumberGenerator):
	var fg = _fg()
	var f: Dictionary = m.fallen
	var a: Rect2 = f.front
	var b: Rect2 = f.back
	var ac := a.get_center()
	f.gap = Vector2((a.end.x + b.position.x) * 0.5, ac.y + 10.0)
	# scorched earth under and round both halves
	for y in range(33, 58):
		for x in range(39, 115):
			var p := Vector2(x + 0.5, y + 0.5) * T
			var d := minf(_off(a, p), _off(b, p))
			if d < 46.0 + 26.0 * sin(y * 0.62 + x * 0.27) + 18.0 * sin(x * 0.71 - y * 1.13 + 2.0):
				m.surf[Gen.idx(x, y)] = Gen.SURF_SCORCH
	# the furrow it ploughed, from the south west in under the bow and along its side
	f.scar = []
	for i in range(23):
		var k := i / 22.0
		f.scar.append(Vector2(lerpf(11.0, 71.0, k), 84.0 - 27.0 * minf(1.0, k * 1.75) + sin(k * 9.0) * 1.1 + 1.6 * maxf(0.0, k - 0.6)) * T)
	for i in range(f.scar.size() - 1):
		var p: Vector2 = f.scar[i]
		var q: Vector2 = f.scar[i + 1]
		for k in range(9):
			var c := p.lerp(q, k / 8.0) / T
			fg._rough(m, c, Vector2(2.1, 1.7), Gen.NAT_GULLY)
			fg._disc(m, c, 3.0 + 0.6 * sin(i * 1.3), Gen.SURF_SCORCH)
	_front(m, rng)
	_stern(m, rng)
	# the two camps
	f.pirates = Vector2(27.0, 53.0) * T + Vector2(rng.randf_range(-20, 20), rng.randf_range(-14, 14))
	f.clan = Vector2(80.0, 68.0) * T + Vector2(rng.randf_range(-40, 40), rng.randf_range(-12, 12))
	for e in [["p", f.pirates], ["c", f.clan]]:
		var c: Vector2 = e[1]
		for i in range(3):
			var p := c + Vector2(-104.0 + 104.0 * i, -46.0 + 26.0 * (i % 2)) + Vector2(rng.randf_range(-10, 10), 0)
			Gen._prop(m, "vx_dw_tent_" + e[0], p, 0.0, 1.0, Vector2(70, 34))
		Gen._prop(m, "vx_dw_sled", c + Vector2(-58, 44), 0.0, 1.0, Vector2(66, 26), 0, true)
		for i in range(4):
			var p: Vector2 = fg._find(m, rng, c + Vector2(0, 20), Vector2(26, 18), 10.0, 130.0)
			Gen._prop(m, "vx_int_crates" if i % 2 else "vx_int_clut_barrels", p, 0.0, 1.0, Vector2(24, 15), 0, true)
		m.lamps.append(c + Vector2(0, 14))
		m.lamps.append(c + Vector2(-100, 10))
		m.crates.append({"p": c + Vector2(66, 34), "rare": e[0] == "p"})
	# what was torn off it, all round
	Gen._prop(m, "vx_dw_gun", Vector2(58.0, 64.5) * T, -0.35, 1.0, Vector2(64, 34))
	Gen._prop(m, "vx_dw_gun", Vector2(75.0, 27.5) * T, 2.6, 1.0, Vector2(64, 34))
	f.beam = f.gap + Vector2(0, 34)
	m.props.append(["vx_dw_pipe", f.beam, 0.08, 1.0, 0, Vector2.ZERO])
	for i in range(34):
		var q := Vector2(rng.randf_range(34.0, 118.0), rng.randf_range(24.0, 74.0)) * T
		var size: Vector2 = [Vector2(44, 24), Vector2(34, 22), Vector2(52, 20)][i % 3]
		if _off(a.grow(20.0), q) <= 0.0 or _off(b.grow(26.0), q) <= 0.0 or not fg._room(m, q, size, 16.0) or fg._padded(m, Gen.tile_of(q)):
			continue
		Gen._prop(m, "vx_dw_chunk_%d" % (i % 3), q, rng.randf_range(-0.7, 0.7), rng.randf_range(0.8, 1.2), size, 0, true)
	# what can be cut free: some in the open, some on the deck, some in the dark
	f.parts = []
	for e in [[Vector2(58.0, 66.8) * T, "Turret drive"], [Vector2(75.0, 29.6) * T, "Barrel lining"], [a.position + Vector2(150, 214), "Targeting array"], [a.position + Vector2(430, 120), "Shield coil"],
			[a.position + Vector2(610, 238), "Power trunk"], [b.position + Vector2(120, 70), "Coolant pump"], [b.position + Vector2(620, 214), "Drive governor"], [Vector2(b.end.x + 30.0, b.get_center().y + 92.0), "Engine injector"]]:
		f.parts.append({"p": e[0], "kind": "part", "label": e[1]})
	m.salvage = f.parts.duplicate(true)
	m.rooms = [Rect2i(Gen.tile_of(a.position) + Vector2i(4, 4), Vector2i(20, 7)), Rect2i(Gen.tile_of(f.clan) - Vector2i(6, 2), Vector2i(12, 5)), Rect2i(Gen.tile_of(b.position) + Vector2i(2, 2), Vector2i(26, 8))]
	m.boss_p = ac
	m.wreck = {"p": f.gap, "a": 0.0}
	var pad: Vector2 = m.pads[0].c
	f.way = [pad + Vector2(150, 30), Vector2(50.0, 30.0) * T, Vector2(88.0, 31.0) * T]
	m.bare = [Rect2i(38, 33, 78, 25), Rect2i(Gen.tile_of(f.pirates) - Vector2i(8, 5), Vector2i(16, 11)), Rect2i(Gen.tile_of(f.clan) - Vector2i(8, 5), Vector2i(16, 11)), Rect2i(34, 27, 78, 7)]
	for q in f.scar:
		m.bare.append(Rect2i(Gen.tile_of(q) - Vector2i(4, 3), Vector2i(8, 7)))

static func _off(r: Rect2, p: Vector2) -> float:
	return p.distance_to(p.clamp(r.position, r.end))

## Deck props carry their lift (surface.gd draw_room pr[7]) over the bare ground.
static func _on_deck(m: Dictionary, model: String, p: Vector2, ang: float, solid: Vector2, cover := false, order := INF):
	m.props.append([model, p, ang, 1.0, 0, solid, p.y if order == INF else order])
	if solid != Vector2.ZERO:
		(m.covers if cover else m.solids).append(Rect2(p - solid * 0.5, solid))

static func _front(m: Dictionary, rng: RandomNumberGenerator):
	var f: Dictionary = m.fallen
	var r: Rect2 = f.front
	var cy := r.get_center().y
	f.plates = []                              # crashed_ship.gd draws them: a floor is not in anyone's way
	var nx := int(r.size.x / PLATE)
	for i in range(nx):
		var x := r.position.x + (i + 0.5) * PLATE
		var h := ry(m, x)
		var ny := int(ceilf(2.0 * h / PLATE))
		for j in range(ny):
			var y := cy - h + (j + 0.5) * 2.0 * h / ny
			if i >= nx - 1 and rng.randf() < 0.4:
				continue                       # the torn end
			f.plates.append([Vector2(x, y), [0, 1, 4, 0, 3, 2, 0, 1][rng.randi() % 8]])
		# the far side stands, the near side is stubs with two ways in
		m.props.append(["vx_dw_hull_%d" % (rng.randi() % 3), Vector2(x, cy - h - 2.0), 0.0, 1.0, 0, Vector2.ZERO])
		m.solids.append(Rect2(x - PLATE * 0.5, cy - h - 14.0, PLATE, 18.0))
		if not i in [3, 4, 9, 10]:
			m.props.append(["vx_dw_low_%d" % (rng.randi() % 3), Vector2(x, cy + h + 4.0), 0.0, 1.0, 0, Vector2.ZERO])
			m.covers.append(Rect2(x - PLATE * 0.5, cy + h - 6.0, PLATE, 16.0))
		if i % 4 == 2:
			m.props.append(["vx_dw_rib", Vector2(x + PLATE * 0.5, cy - h + 40.0), 0.0, 1.0, 0, Vector2.ZERO])
	var bow := Vector2(r.position.x - 34.0, cy)
	m.props.append(["vx_dw_bow", bow, 0.0, 1.0, 0, Vector2.ZERO, cy + 84.0])
	m.solids.append(Rect2(bow - Vector2(52, 88), Vector2(94, 170)))
	# a bulkhead across it, and what they fight from behind
	var bx := r.position.x + r.size.x * 0.47
	for s in [-1.0, 1.0]:
		_bulk(m, Vector2(bx, cy + s * 92.0))
	for e in [["vx_dw_console", Vector2(0.2, -0.25), Vector2(44, 20)], ["vx_dw_console", Vector2(0.62, -0.42), Vector2(44, 20)], ["vx_dw_chunk_0", Vector2(0.32, 0.3), Vector2(44, 22)], ["vx_int_crates", Vector2(0.4, -0.06), Vector2(24, 16)],
			["vx_dw_chunk_1", Vector2(0.72, 0.18), Vector2(36, 20)], ["vx_int_crates", Vector2(0.82, -0.3), Vector2(24, 16)], ["vx_dw_chunk_2", Vector2(0.56, 0.5), Vector2(52, 18)], ["vx_int_clut_barrels", Vector2(0.88, 0.42), Vector2(22, 14)]]:
		var p := Vector2(r.position.x + (e[1] as Vector2).x * r.size.x, cy + (e[1] as Vector2).y * r.size.y * 0.8) + Vector2(rng.randf_range(-12, 12), rng.randf_range(-8, 8))
		_on_deck(m, str(e[0]), p, 0.0, e[2], true)

## A bulkhead's two legs; you go through between them.
static func _bulk(m: Dictionary, p: Vector2):
	m.props.append(["vx_dw_bulk", p, 0.0, 1.0, 0, Vector2.ZERO, p.y + 8.0])
	for s in [-1.0, 1.0]:
		m.solids.append(Rect2(p + Vector2(-5, s * 32.0 - 15.0), Vector2(10, 30)))

static func _stern(m: Dictionary, rng: RandomNumberGenerator):
	var f: Dictionary = m.fallen
	var r: Rect2 = f.back
	var ix: Array = []                         # its insides, only drawn while you are in there
	f.inside = ix
	f.floor = []
	var nx := int(r.size.x / PLATE)
	var step := r.size.x / nx
	f.hatch = Vector2(r.position.x + r.size.x * 0.40, r.position.y - 8.0)
	f.vent = Vector2(r.position.x + r.size.x * 0.56, r.end.y + 6.0)
	for i in range(nx):
		var x := r.position.x + (i + 0.5) * step
		for j in range(6):
			f.floor.append([Vector2(x, r.position.y + (j + 0.5) * PLATE), [0, 1, 0, 3, 4, 0, 2][rng.randi() % 7]])
		if absf(x - f.hatch.x) > 34.0:
			ix.append(["vx_dw_hull_%d" % (rng.randi() % 3), Vector2(x, r.position.y - 4.0), 0.0])
			m.solids.append(Rect2(x - step * 0.5, r.position.y - 14.0, step, 16.0))
		if absf(x - f.vent.x) > 34.0:
			ix.append(["vx_dw_low_%d" % (rng.randi() % 3), Vector2(x, r.end.y + 4.0), 0.0])
			m.solids.append(Rect2(x - step * 0.5, r.end.y - 4.0, step, 14.0))
	# the ways in are only as wide as they are
	for e in [[f.hatch, -6.0], [f.vent, 4.0]]:
		for s in [-1.0, 1.0]:
			m.solids.append(Rect2((e[0] as Vector2) + Vector2(s * 44.0 - 14.0, -8.0), Vector2(28, 16)))
	# the stern's end: engines, and the plate they hang on
	m.solids.append(Rect2(r.end.x - 10.0, r.position.y - 10.0, 16.0, r.size.y + 20.0))
	for i in range(3):
		var p := Vector2(r.end.x + 38.0, r.position.y + 46.0 + 96.0 * i)
		m.props.append(["vx_dw_engine", p, 0.0, 1.0, 0, Vector2.ZERO])
		m.solids.append(Rect2(p - Vector2(38, 26), Vector2(74, 56)))
	# torn at the break: the way in is through the middle
	for s in [-1.0, 1.0]:
		var p := Vector2(r.position.x + 2.0, r.get_center().y + s * 104.0)
		m.solids.append(Rect2(p - Vector2(8, 42), Vector2(16, 84)))
		m.props.append(["vx_dw_heap_1", p + Vector2(-8, 20), 0.0, 1.0, 0, Vector2.ZERO])
	for k in [0.33, 0.74]:
		for s in [-1.0, 1.0]:
			var p := Vector2(r.position.x + r.size.x * k, r.get_center().y + s * 97.0)
			ix.append(["vx_dw_bulk", p, 0.0, p.y + 8.0])
			for q in [-1.0, 1.0]:
				m.solids.append(Rect2(p + Vector2(-5, q * 32.0 - 15.0), Vector2(10, 30)))
		var mid := Vector2(r.position.x + r.size.x * k, r.get_center().y)
		ix.append(["vx_dw_chunk_2", mid, 0.0])
		ix.append(["vx_dw_chunk_0", mid + Vector2(4, 24), PI * 0.5])
		m.solids.append(Rect2(mid - Vector2(14, 50), Vector2(28, 100)))
	f.reactor = Vector2(r.position.x + r.size.x * 0.545, r.end.y - 96.0)
	m.solids.append(Rect2((f.reactor as Vector2) - Vector2(36, 26), Vector2(72, 52)))
	f.valves = [f.reactor + Vector2(-78, 26), f.reactor + Vector2(80, 34), f.reactor + Vector2(6, -74)]
	f.recorder = Vector2(r.end.x - 60.0, r.position.y + 52.0)
	f.cabin = Vector2(r.end.x - 120.0, r.end.y - 74.0)
	f.nest = Vector2(r.position.x + r.size.x * 0.16, r.position.y + 60.0)
	for v: Vector2 in f.valves:
		m.covers.append(Rect2(v - Vector2(12, 7), Vector2(24, 12)))
	m.covers.append(Rect2((f.recorder as Vector2) - Vector2(17, 9), Vector2(34, 16)))
	for e in [["vx_dw_bunks", f.cabin + Vector2(-10, 44), Vector2(56, 22)], ["vx_dw_bunks", f.cabin + Vector2(62, 44), Vector2(56, 22)], ["vx_dw_console", r.position + Vector2(r.size.x * 0.86, 36), Vector2(44, 18)],
			["vx_dw_console", r.position + Vector2(r.size.x * 0.1, 256), Vector2(44, 18)], ["vx_int_low_derelict_0", r.position + Vector2(r.size.x * 0.12, 190), Vector2(36, 15)], ["vx_dw_chunk_1", r.position + Vector2(r.size.x * 0.24, 120), Vector2(36, 20)],
			["vx_int_low_derelict_1", r.position + Vector2(r.size.x * 0.44, 190), Vector2(26, 19)], ["vx_dw_chunk_0", r.position + Vector2(r.size.x * 0.66, 60), Vector2(44, 22)], ["vx_int_low_derelict_0", r.position + Vector2(r.size.x * 0.8, 150), Vector2(36, 15)]]:
		ix.append([e[0], e[1], 0.0])
		m.covers.append(Rect2((e[1] as Vector2) - (e[2] as Vector2) * 0.5, e[2]))
	f.roof = []
	for i in range(11):
		f.roof.append([[0, 2, 1, 0, 3, 0, 2, 0, 1, 2, 0][i], Vector2(r.position.x + (i + 0.5) * ROOF, r.get_center().y)])
