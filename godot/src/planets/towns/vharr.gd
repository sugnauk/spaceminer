extends "res://src/planets/towns/kit.gd"
## Outposts of the Vharr.

const Bridges := preload("res://src/planets/towns/bridges.gd")

# ------------------------------------------------ Cradle Outpost: wound like a shell

const MID := Vector2(62, 47)

## A point of the shell's line: `t` turns from its heart, `off` turns further out.
static func _coil(t: float, off := 0.0) -> Vector2:
	var r := 13.0 + (t + off) * 19.0
	return MID + Vector2(cos(t * TAU + 0.6) * r * 1.24, sin(t * TAU + 0.6) * r * 0.8)

static func _coils(a: float, b: float, off: float) -> Array:
	var out := []
	for i in range(29):
		var q := _coil(lerpf(a, b, i / 28.0), off)
		out.append(q.clamp(Vector2(1, 9), Vector2(Gen.W - 2, Gen.H - 2)))
	return out

static func cradle_land(m: Dictionary):
	ground(m, 2)
	area(P([0, 0, 120, 0, 120, 13, 80, 15, 30, 12, 0, 15]), 3.0, lv(m, 3))
	oval(MID + Vector2(0, 2), Vector2(56, 41), 1.6, lv(m, 1))
	line(_coils(0.0, 1.5, 0.0), 1.5, nat(m, ROCK), 0.7)
	store(m, "arms", Vector2i(17, 42), 1, 0.52)
	pad(m, Vector2i(68, 60), 1)
	oval(MID, Vector2(12, 9.5), 0.8, flat(m, 1))
	ridge(m)

static func cradle_town(m: Dictionary):
	# the street winds out from the cradle; two short ways cut across the ridge
	var cut := func(a: Array):
		line(P(a), 2.4, func(i): if m.nat_pre[i] == ROCK: m.nat_pre[i] = 0)
		road(m, a, 1.6)
	line(_coils(0.12, 1.3, 0.5), 1.5, surf(m, PATH))
	cut.call([75, 62, 72, 56, 66, 52])
	cut.call([69, 68, 56, 66, 46, 64, 30, 62])
	cut.call([62, 54, 50, 56, 42, 58])
	cut.call([75, 74, 76, 84, 86, 92])
	counters(m, [70, 57.4, 80, 57.6, 65.6, 73])
	mark(m, "vx_om_broodcradle", MID.x, MID.y, Vector2(104, 72), 2.7, {"n": 4, "fps": 2.4, "light": "#ff4a4a", "r": 300.0, "high": 50.0, "e": 1.5})
	ore(m, 100, 88, Vector2(6, 4))
	var at: Array = []
	for i in range(26):
		var q := _coil(0.16 + i * 0.045, 0.5 + (0.24 if i % 2 else -0.22))
		if Rect2(6, 14, Gen.W - 12, Gen.H - 22).has_point(q):
			at.append_array([q.x, q.y])
	homes(m, at, ["vx_vn_clutch", "vx_vn_bones", "vx_vn_husk", "vx_vn_polyp", "vx_vn_heap"], 1)
	for i in range(21):                     # spines on the ridge, lamps grown beside the street
		var q := _coil(0.05 + i * 0.07)
		var t := Vector2i(q)
		if t.x > 5 and t.y > 13 and t.x < Gen.W - 6 and t.y < Gen.H - 6 and m.nat_pre[Gen.idx(t.x, t.y)] == ROCK:
			put(m, ["vx_vn_spine", "vx_vn_spine_v2", "vx_vn_spine_v3"][i % 3], q.x, q.y, Vector2.ZERO, 1.5)

# ------------------------------------ Carapace Depot: between the plates of a shell

const _PLATES := [17.0, 29.0, 61.0, 87.0]

static func _plate(y0: float, x: float) -> float:
	return y0 + pow((x - 64.0) / 58.0, 2.0) * 14.0

static func _rim(y0: float) -> Array:
	var out := []
	for i in range(-2, 24):
		out.append(Vector2(i * 6.0, _plate(y0, i * 6.0)))
	return out

static func carapace_land(m: Dictionary):
	ground(m, 4)
	for i in range(4):                      # each plate lies over the one south of it
		area(_rim(_PLATES[i]) + [Vector2(140, 120), Vector2(-14, 120)], 0.4, lv(m, 3 - i))
	store(m, "arms", Vector2i(12, 44), 2, 0.44)
	store(m, "food", Vector2i(86, 43), 2, 0.44)
	pad(m, Vector2i(57, 67), 1)
	for y0 in _PLATES:
		line(_rim(y0), 1.5, nat(m, ROCK), 0.7)

static func carapace_town(m: Dictionary):
	var cut := func(a: Array, half := 1.7):
		line(P(a), half + 1.0, func(i): if m.nat_pre[i] == ROCK: m.nat_pre[i] = 0)
		road(m, a, half, -1, PLAZA)
	cut.call([64, 68, 64, 60, 64, 56])                                # the seam down its back
	cut.call([64, 56, 56, 52, 51.5, 46, 53, 38, 64, 33, 64, 24, 64, 14])
	cut.call([64, 80, 64, 90, 64, 104])
	cut.call([64, 57, 52, 59, 44, 62.6, 26, 63.4], 1.6)
	cut.call([64, 57, 76, 58, 86, 63.4, 104, 64.6], 1.6)
	cut.call([58, 76, 44, 82, 26, 84, 10, 86], 1.5)
	cut.call([72, 76, 86, 82, 104, 85, 118, 88], 1.5)
	cut.call([64, 23, 44, 25, 24, 30, 10, 36], 1.4)
	cut.call([64, 23, 84, 25, 104, 30, 118, 36], 1.4)
	counters(m, [59.5, 64.6, 69.5, 64.6, 76, 71])
	mark(m, "vx_om_greatshell", 64, 45, Vector2(144, 48), 3.3, {"top": 23, "light": "#ff5a3a", "r": 300.0, "high": 40.0, "e": 1.5})
	ore(m, 98, 99, Vector2(6, 4))
	homes(m, [20, 27, 34, 23, 48, 20, 80, 20, 94, 23, 108, 27, 16, 78, 30, 77, 44, 75, 84, 75, 98, 78, 112, 80, 20, 92, 34, 89, 48, 87, 80, 87, 94, 89, 52, 98, 76, 98, 32, 101, 78, 34, 48, 34, 114, 100], ["vx_vn_clutch", "vx_vn_bones", "vx_vn_husk", "vx_vn_polyp", "vx_vn_heap"], 1)
	var n := 0
	for y0 in _PLATES:                      # the lip of each plate, broken where a road goes through
		var at: PackedVector2Array = Bridges._cut(PackedVector2Array(_rim(y0)), 48.0)
		for i in range(at.size() - 1):
			var p := (at[i] + at[i + 1]) * 0.5
			var ok := true
			for q in [at[i], p, at[i + 1]]:
				var t := Gen.tile_of(q)
				ok = ok and t.x > 0 and t.x < Gen.W and t.y > 0 and t.y < Gen.H and m.nat_pre[Gen.idx(t.x, t.y)] == ROCK
			if ok:
				m.marks.append({"model": "vx_ob_platelip_%d" % (n % 3), "p": p, "a": (at[i + 1] - at[i]).angle(), "sc": 1.45})
				n += 1
	for y0 in _PLATES:                      # spines along each rim
		for i in range(5, 124, 11):
			var q := Vector2(i, _plate(y0, i))
			var t := Vector2i(q)
			if q.y < Gen.H - 6 and m.nat_pre[Gen.idx(t.x, t.y)] == ROCK:
				put(m, ["vx_vn_spine", "vx_vn_spine_v2", "vx_vn_spine_v3"][i % 3], q.x, q.y, Vector2.ZERO, 1.4)

# ------------------------------------------- Camp Chorus: a hand laid in the mire

## The way along each finger, how wide it is, and the size of its tip.
const _FINGERS := [[[58, 76, 44, 72, 32, 64, 22, 55], 6.0, 19, 12.5], [[58, 72, 48, 58, 38, 42, 30, 26], 4.2, 12, 8], [[62, 72, 62, 56, 62, 38, 62, 20], 4.2, 13, 7], [[66, 72, 76, 58, 86, 42, 94, 26], 4.2, 12, 8], [[66, 76, 80, 73, 94, 67, 104, 56], 6.0, 21, 13.5]]

static func chorus_land(m: Dictionary):
	m.land.bed = [66, 87, 127, 0.12]                                      # black mire, not the bright acid of the wilds
	ground(m, 1)
	area(P([-5, -5, 132, -5, 132, 11, 90, 13, 40, 11, -5, 13]), 2.0, lv(m, 2))
	area(P([-5, 14, 30, 13, 64, 11, 100, 13, 132, 15, 132, 78, 104, 82, 84, 92, 62, 94, 42, 92, 22, 82, -5, 80]), 1.8, wet(m, 0))
	oval(Vector2(62, 78), Vector2(24, 14), 1.4, flat(m, 1))            # the palm
	area(P([50, 86, 74, 86, 84, 110, 40, 110]), 1.6, flat(m, 1))
	for f in _FINGERS:
		var p := P(f[0])
		line(p, f[1], flat(m, 1), 1.6)
		oval(p[-1], Vector2(f[2], f[3]), 1.4, flat(m, 1))
	oval(Vector2(62, 46), Vector2(18, 11), 1.2, flat(m, 1))
	store(m, "arms", Vector2i(8, 45), 1, 0.5)
	store(m, "suits", Vector2i(88, 45), 1, 0.5)
	pad(m, Vector2i(54, 69), 1)

static func chorus_town(m: Dictionary):
	road(m, [54, 74, 44, 71, 33, 67, 22, 63.6, 10, 64], 1.7, -1, PLAZA)
	road(m, [69, 74, 80, 72, 92, 68, 104, 66, 118, 66], 1.7, -1, PLAZA)
	road(m, [57, 70, 49, 59, 39, 42, 31, 28], 1.5, -1, PLAZA)
	road(m, [66, 70, 75, 59, 85, 42, 93, 28], 1.5, -1, PLAZA)
	road(m, [61.5, 70, 61.5, 62, 61.5, 54], 2.0, -1, PLAZA)
	road(m, [61.5, 55, 50, 52, 47, 45, 52, 38, 61, 34, 62, 22], 1.4, -1, PLAZA)
	road(m, [61.5, 84, 62, 92, 62, 104], 1.8, -1, PLAZA)
	road(m, [8, 92, 26, 92, 44, 97, 62, 98, 82, 97, 100, 92, 118, 92], 1.6, -1, PLAZA)
	# from fingertip to fingertip
	Bridges.bridge(m, "rope", [32, 25, 40, 20, 50, 18, 60, 20], 1)
	Bridges.bridge(m, "rope", [64, 20, 74, 18, 84, 20, 92, 25], 1)
	Bridges.bridge(m, "rope", [28, 30, 20, 34, 18, 40, 20, 44.4], 1)
	Bridges.bridge(m, "rope", [96, 30, 103, 34, 106, 40, 105, 44.4], 1)
	counters(m, [57, 66.4, 66.6, 66.4, 72, 79])
	mark(m, "vx_om_boneorgan", 62, 45.5, Vector2(140, 50), 3.2, {"top": 37, "light": "#ff4a3a", "r": 340.0, "high": 50.0, "e": 1.6})
	ore(m, 106, 98, Vector2(7, 4))
	homes(m, [26, 24, 36, 28, 24, 30, 56, 17, 68, 17, 56, 26, 68, 26, 88, 24, 98, 24, 100, 30, 42, 78, 80, 80, 46, 86, 78, 86, 10, 86, 22, 88, 34, 92, 48, 100, 76, 100, 90, 98, 28, 99, 14, 98, 104, 87, 116, 86, 118, 98, 36, 54, 88, 54, 42, 48, 82, 48], ["vx_vn_clutch", "vx_vn_bones", "vx_vn_husk", "vx_vn_polyp", "vx_vn_heap"], 1)
	for f in _FINGERS:                      # little pipes along the water, all leaning with the wind
		var c := curve(P(f[0]))
		for i in range(12, c.size() - 14, 9):
			var side := (c[i + 1] - c[i - 1]).orthogonal().normalized() * (float(f[1]) - 0.6) * (1.0 if i % 2 else -1.0)
			var q := c[i] + side
			if fits(m, q * T, Vector2(10, 10)):
				put(m, ["vx_vn_spine", "vx_vn_spine_v2", "vx_vn_spine_v3"][i % 3], q.x, q.y, Vector2(8, 8), 1.4)

# ----------------------------------------------- Lattice Waypoint: streets of comb

const CELL := Vector2(21.0, 19.6)         # from one column to the next, one cell to the one below
const HIVE := Vector2(66, 50)

static func _cell(a: int, b: int) -> Vector2:
	return HIVE + Vector2(a * CELL.x, (b + 0.5 * (absi(a) % 2)) * CELL.y)

static func _hexed(a: int, b: int, k: float) -> Array:
	var c := _cell(a, b)
	return range(6).map(func(i): return c + Vector2(cos(i * TAU / 6.0) * CELL.x * 2.0 / 3.0, sin(i * TAU / 6.0) * CELL.y / sqrt(3.0)) * k)

## What a cell holds, where it isn't houses.
const _FULL := [[-1, -1], [1, 0], [0, -2], [-2, 2], [2, -2], [-3, 0], [3, 1]]         # nectar
const _HIGH := [[0, -1], [-2, -2], [2, 2], [1, -2], [-1, 1], [-3, 1], [3, -1]]           # stands a step higher

static func lattice_land(m: Dictionary):
	m.land.bed = [96, 90, 135, 0.09]
	m.land.glint = Color(0.8, 0.5, 1.0, 0.4)
	ground(m, 1)
	area(P([-5, -5, 140, -5, 140, 9, 70, 11, -5, 9]), 1.6, lv(m, 2))
	for c in _HIGH:
		area(_hexed(c[0], c[1], 0.80), 0.25, lv(m, 2))
	store(m, "arms", Vector2i(10, 41), 1, 0.45)
	store(m, "yard", Vector2i(90, 36), 1, 0.45)
	for c in _FULL:
		area(_hexed(c[0], c[1], 0.70), 0.3, wet(m, 1))
	var r := Rect2i(59, 62, Gen.PAD, Gen.PAD)
	Gen._stamp(m, r, 1, Gen.SURF_PAD)
	m.pads.append({"r": r, "c": Vector2(r.get_center()) * T + Vector2(12, 12), "size": Gen.PAD, "n": 1, "big": false})
	ridge(m)

static func lattice_town(m: Dictionary):
	for a in range(-3, 4):
		for b in range(-3, 4):
			var h := _hexed(a, b, 1.0)
			if h[0].x < 6 or h[3].x > 126 or _cell(a, b).y < 14 or _cell(a, b).y > 100:
				continue
			for i in range(6):
				if minf(h[i].y, h[(i + 1) % 6].y) < 13.0:
					continue
				line([h[i], h[(i + 1) % 6]], 1.35, surf(m, PLAZA))
				if (a + b + i) % 3 == 0 and Rect2(6, 12, 120, 90).has_point(h[i]):
					m.place["stalks"] = m.place.get("stalks", []) + [h[i] + Vector2(2.1, 0.4)]
	counters(m, [56.4, 63, 76, 63, 76.4, 72])
	mark(m, "vx_om_combtower", 66, 50.5, Vector2(106, 50), 3.0, {"top": 45, "light": "#ffb04a", "r": 340.0, "high": 60.0, "e": 1.6})
	ore(m, 87, 98, Vector2(6, 3.5))
	for q in m.place.get("stalks", []):
		if fits(m, q * T, Vector2(8, 8)):
			put(m, "vx_vn_stalk_violet", q.x, q.y, Vector2(8, 8), 1.2)
			m.lamps.append(q * T)
	var at: Array = []
	for a in range(-3, 4):
		for b in range(-3, 4):
			var c := _cell(a, b)
			if [a, b] in _FULL or c.x < 5 or c.x > 127 or c.y < 12 or c.y > 102:
				continue
			for d in [Vector2(-5, -2.5), Vector2(4.5, 2.6), Vector2(-3, 4), Vector2(4, -4)]:
				at.append_array([c.x + d.x, c.y + d.y])
	homes(m, at, ["vx_vn_clutch", "vx_vn_bones", "vx_vn_husk", "vx_vn_polyp", "vx_vn_heap"], 1)
