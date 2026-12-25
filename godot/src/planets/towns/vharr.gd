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

# ------------------------------------------- Camp Chorus: a fishing camp on a black lagoon

const _LAGOON := [43, 45, 50, 38, 58, 39.5, 68, 38.5, 77, 39, 83, 46, 81, 55, 74, 62, 66, 60, 57, 62, 48, 60, 42, 54]
## Reed ponds with paths on the banks between them: middle and half size.
const _PONDS := [[22, 80, 11, 4.4], [41, 79, 4.6, 3.6], [12, 100, 7, 4.4], [31, 101, 9, 4], [49, 97, 5, 4],
	[97, 82, 15, 5.4], [78, 103, 7, 2.8], [100, 104, 8, 2.6], [12, 20, 6, 3.6], [15, 34, 9, 4.6], [31, 22, 6.5, 4.6], [112, 37, 6, 3.4]]

static func chorus_land(m: Dictionary):
	m.land.bed = [66, 87, 127, 0.12]                                      # black mire, not the bright acid of the wilds
	ground(m, 1)
	area(P([-5, -5, 132, -5, 132, 11, 90, 13, 40, 11, -5, 13]), 2.0, lv(m, 2))
	area(P(_LAGOON), 1.6, wet(m, 0))
	line(P([80, 45, 85, 34, 96, 26, 110, 25, 132, 19]), 3.0, wet(m, 0), 1.6)          # the creek the boats come in by
	for p in _PONDS:
		oval(Vector2(p[0], p[1]), Vector2(p[2], p[3]), 1.0, wet(m, 0))
	store(m, "arms", Vector2i(8, 45), 1, 0.5)
	store(m, "suits", Vector2i(88, 45), 1, 0.5)
	pad(m, Vector2i(54, 69), 1)

static func chorus_town(m: Dictionary):
	road(m, [55, 74, 46, 69, 36, 66, 22, 63.6, 8, 64], 1.7, -1, PLAZA)
	road(m, [69, 74, 80, 70, 92, 67, 104, 66, 120, 66], 1.7, -1, PLAZA)
	road(m, [40, 67, 38.6, 56, 39, 44, 47, 36.6, 62, 35.6, 74, 35], 1.5, -1, PLAZA, false)
	m.place["lamps"] = m.place.get("lamps", []) + [Vector2(54, 33.4), Vector2(69.4, 33), Vector2(41.4, 43)]
	Bridges.bridge(m, "timber", [73, 35, 80, 33, 88, 36, 94, 39.4], 1)
	road(m, [93, 39, 87, 44, 86, 56, 84, 68], 1.5, -1, PLAZA)
	Bridges.bridge(m, "pier", [61.5, 68, 61, 60, 63, 49, 61.5, 40, 61.5, 36], 1)
	road(m, [61.5, 84, 62, 92, 63, 104], 1.8, -1, PLAZA)
	road(m, [60, 90, 48, 86, 36, 91, 22, 90, 6, 94], 1.4, -1, PLAZA)
	road(m, [64, 94, 78, 96, 94, 93, 108, 96, 122, 94], 1.4, -1, PLAZA)
	road(m, [44, 37, 40, 30, 28, 30, 18, 27, 6, 28], 1.4, -1, PLAZA)
	road(m, [94, 39, 102, 33, 110, 31.6, 122, 32], 1.4, -1, PLAZA)
	counters(m, [56, 66, 67.4, 66, 72, 79])
	mark(m, "vx_om_smokehouse", 61.5, 29.5, Vector2(156, 68), 1.7, {"top": 30, "light": "#ff8a3c", "r": 300.0, "high": 26.0, "e": 1.4})
	for x in [-26, 0, 26]:
		m["steam"] = m.get("steam", []) + [[Vector2(61.5, 29.2) * T + Vector2(x * 2.5, 0), 52.0 * Gen.VOX * 1.7, 1.6]]
	# lift nets, each on a beat of its own
	for q in [[49, 45.5, 0], [48.4, 54.8, 5], [72, 44.5, 8], [73, 54.6, 3]]:
		mark(m, "vx_ob_liftnet", q[0], q[1], Vector2.ZERO, 1.3, {"n": 12, "fps": 1.4, "ph": q[2], "light": "#ffc27a", "r": 110.0, "high": 30.0, "e": 0.8})
	for q in [[56.6, 58.4, -0.5], [67, 57.6, 0.4], [66.6, 42.6, 0.15], [56.4, 42.4, -0.2], [79.4, 49.6, 1.2], [92, 28.4, -0.6], [104, 24.6, 0.1]]:
		mark(m, "vx_ob_punt", q[0], q[1], Vector2.ZERO, 1.1, {"a": q[2]})
	ore(m, 117, 74, Vector2(5, 3.4))
	# reed in rows, some of it cut
	for p in _PONDS:
		for r in range(-3, 4):
			for k in range(-7, 8):
				var q := Vector2(p[0] + k * 1.9 + 0.5 * (r % 2), p[1] + r * 1.5)
				var t := Vector2i(q)
				if (absf(k * 1.9) / p[2]) ** 2 + (absf(r * 1.5) / p[3]) ** 2 > 0.7 or m.nat_pre[Gen.idx(t.x, t.y)] != WET or (k > 1 and int(p[0]) % 2 == 0):
					continue
				m.marks.append({"model": "vx_ob_reedbed_%d" % posmod(r + k * 2, 3), "p": q * T, "sc": 0.95})
	homes(m, [22, 30, 34, 26, 40, 30, 48, 26, 74, 22, 82, 22, 92, 18, 104, 17, 44, 32, 100, 38, 28, 38, 34, 42, 118, 28, 36, 74, 46, 76, 22, 74, 10, 74, 76, 76, 88, 72, 100, 72, 108, 72, 50, 90, 74, 88, 14, 88, 24, 94, 40, 95, 56, 100, 84, 90, 100, 90, 118, 90, 20, 104, 90, 100, 110, 100, 116, 84, 68, 100, 50, 18, 74, 18, 38, 18, 86, 18],
		["vx_ob_fishrack_0", "vx_int_clut_barrels", "vx_ob_fishrack_1", "vx_int_clut_sacks", "vx_int_crates"], 2)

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
