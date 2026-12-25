extends "res://src/planets/towns/kit.gd"
## More outposts of the frontier systems (frontier.gd has the first ones).

const Bridges := preload("res://src/planets/towns/bridges.gd")

# ------------------------------------- Camp Tempest: streets where lightning ran

## Each way the strike went, corner by corner, and how far the ground sank along it.
const _BOLT := [[[64, 25, 53, 36, 69, 46, 60, 57, 64, 67], 5.6], [[58, 72, 49, 65, 44, 75, 31, 70, 7, 77], 5.0], [[71, 74, 78, 80, 92, 74, 104, 81, 123, 76], 5.0], [[63, 80, 55, 90, 69, 96, 62, 105], 4.6],
	[[53, 36, 39, 31, 31, 39, 10, 33], 3.6], [[69, 46, 80, 37, 95, 34, 104, 26, 121, 30], 3.6], [[44, 75, 40, 88, 28, 91, 22, 100], 3.4], [[92, 74, 97, 90, 110, 95], 3.4]]

static func _strike(a: Array, half: float, f: Callable):
	var p := P(a)
	for i in range(p.size() - 1):
		line([p[i], p[i + 1]], half, f)

static func tempest_land(m: Dictionary):
	ground(m, 2)
	area(P([-5, -5, 134, -5, 134, 12, 96, 15, 60, 11, 30, 15, -5, 12]), 2.4, lv(m, 3))
	for b in _BOLT:
		_strike(b[0], b[1], lv(m, 1))
	oval(Vector2(64, 21), Vector2(13, 8.5), 1.0, lv(m, 1))
	store(m, "arms", Vector2i(11, 50), 1, 0.5)
	store(m, "yard", Vector2i(82, 45), 1, 0.5)
	pad(m, Vector2i(57, 66), 1)
	ridge(m)

static func tempest_town(m: Dictionary):
	for b in _BOLT:
		_strike(b[0], 2.2 if b[1] > 4.0 else 1.6, surf(m, PLAZA))
	counters(m, [59, 62.6, 69, 63, 74, 71])
	mark(m, "vx_om_stormcoil", 64, 20.5, Vector2(76, 60), 3.0, {"top": 45, "n": 4, "fps": 9.0, "light": "#9adcff", "r": 420.0, "high": 120.0, "e": 1.9})
	ore(m, 116, 95, Vector2(6, 4))
	for q in [[45, 26], [80, 26], [44, 42], [78, 42], [50, 52], [72, 56], [20, 42], [22, 30], [92, 40], [112, 36], [50, 82], [76, 88], [36, 82], [16, 86], [106, 88], [118, 68], [4.5, 62], [86, 86], [46, 98], [80, 100]]:
		var p := Vector2(q[0], q[1]) * T
		if fits(m, p, Vector2(20, 16)):
			put(m, "vx_ob_stormrod", q[0], q[1], Vector2(20, 16), 1.7)
			glow(m, q[0], q[1], "#9adcff", 80.0, 90.0, 0.7)
	homes(m, [36, 22, 24, 22, 12, 24, 92, 24, 108, 20, 118, 22, 40, 48, 48, 44, 78, 52, 76, 32, 90, 40, 110, 38, 20, 44, 8, 42, 50, 58, 24, 82, 12, 86, 32, 80, 50, 80, 48, 90, 34, 98, 76, 90, 84, 82, 86, 94, 80, 100, 104, 90, 118, 84, 52, 100, 10, 98, 76, 64], ["vx_ter_solar", "vx_int_clut_cables", "vx_ter_tanks", "vx_int_crates", "vx_hs_lifesup"], 1)

# -------------------------------------- Camp Paradox: everything is there twice

const _EYE := Vector2(66, 55)              # turn the whole town half round it and it's the same town
const _WIDE := Vector2(58, 42)

static func _seam() -> Array:
	var out := [Vector2(66, 4), Vector2(66, 9)]
	for i in range(1, 12):                  # round the ring to the east, round the pad to the west
		var a := -PI * 0.5 + i * PI / 12.0
		out.append(_EYE + Vector2(cos(a) * 0.5, sin(a) * 0.5 - 0.5) * _WIDE)
	out.append(_EYE)
	for i in range(1, 12):
		var a := -PI * 0.5 - i * PI / 12.0
		out.append(_EYE + Vector2(cos(a) * 0.5, sin(a) * 0.5 + 0.5) * _WIDE)
	return out + [Vector2(66, 101), Vector2(66, 108)]

static func paradox_land(m: Dictionary):
	ground(m, 3)
	for y in range(Gen.H):
		for x in range(Gen.W):
			var q := (warp(x, y, 0.4) - _EYE) / _WIDE
			if q.length_squared() < 1.0:
				var up := (q - Vector2(0, -0.5)).length() < 0.5
				var down := (q - Vector2(0, 0.5)).length() < 0.5
				m.lv[y * Gen.W + x] = 2 if up or (q.x < 0.0 and not down) else 1
	store(m, "arms", Vector2i(13, 46), 2, 0.4)
	store(m, "yard", Vector2i(84, 51), 1, 0.4)
	pad(m, Vector2i(59, 69), 1)
	oval(Vector2(64.5, 49), Vector2(6, 4.5), 0.3, lv(m, 1))                 # where the bridges land
	oval(Vector2(34.5, 70.5), Vector2(4.5, 3.4), 0.3, lv(m, 1))
	line(_seam(), 1.9, wet(m, 1))
	ridge(m)

static func paradox_town(m: Dictionary):
	for a in [[1.72, 4.46], [-1.42, 1.32]]:                            # a road round each half
		var pts: Array = []
		for i in range(25):
			var q := _EYE + Vector2.from_angle(lerpf(a[0], a[1], i / 24.0)) * _WIDE * 0.89
			pts.append_array([q.x, q.y])
		road(m, pts, 1.6, -1, PLAZA)
	Bridges.bridge(m, "brass", [66, 70, 66, 62, 65.4, 55, 64.6, 48], 1)
	Bridges.bridge(m, "brass", [60, 74, 52, 72.5, 43, 71, 34, 70.4], 1)
	road(m, [64.6, 49, 62, 43, 58, 40], 1.6, -1, PLAZA)
	road(m, [64, 44, 52, 47, 46, 58, 44, 66, 30, 66, 14, 66], 1.6, -1, PLAZA)
	road(m, [35, 70.4, 29, 69, 22, 66], 1.5, -1, PLAZA)
	road(m, [73, 74, 80, 77, 100, 77, 114, 75], 1.8, -1, PLAZA)
	road(m, [54, 47, 47, 41, 45, 32, 52, 24, 62, 22], 1.4, -1, PLAZA)
	road(m, [78, 77, 87, 82, 80, 90, 70, 91], 1.4, -1, PLAZA)
	counters(m, [61, 66, 71, 66, 76, 73])
	mark(m, "vx_om_twistring", 66, 34, Vector2(74, 46), 3.2, {"top": 43, "light": "#8fd8ff", "r": 360.0, "high": 90.0, "e": 1.7})
	ore(m, 118, 101, Vector2(6, 3.5))
	var at: Array = []
	for q in [[56, 26], [78, 28], [79, 40], [54, 38], [34, 34], [24, 40], [40, 26], [12, 70], [36, 86], [44, 98], [58, 95], [28, 94], [14, 90], [8, 30], [22, 22], [38, 40]]:
		at.append([Vector2(q[0], q[1]), 0])
		at.append([_EYE * 2.0 - Vector2(q[0], q[1]), 1])                   # and its other self
	for h in at:
		near(m, "vx_oh_paradox_%d" % h[1], h[0], 6.0, 0)
	homes(m, [30, 30, 102, 80, 50, 20, 82, 90, 14, 40, 118, 70, 44, 84, 88, 26], ["vx_st_beds", "vx_fl_lumen", "vx_int_clut_sacks", "vx_st_line", "vx_fl_shroom"], 0)

# --------------------------------------------------- Pithead Depot: three wells

const _WELLS := [[62, 40, 27, 14.5], [22, 82, 16, 11], [102, 86, 17, 11]]

static func pithead_land(m: Dictionary):
	ground(m, 3)
	area(P([-5, -5, 132, -5, 132, 13, 90, 15, 50, 12, -5, 15]), 2.4, lv(m, 4))
	for w in _WELLS:
		var c := Vector2(w[0], w[1])
		var r := Vector2(w[2], w[3])
		oval(c, r, 0.8, lv(m, 2))
		oval(c + Vector2(0, 0.6), r - Vector2(4.4, 3.2), 0.6, lv(m, 1))
		oval(c + Vector2(0, 1.0), r - Vector2(7.4, 5.4), 0.5, wet(m, 0))
	oval(Vector2(62, 26), Vector2(17, 9), 0.8, flat(m, 3))               # rock left standing under the headframe
	store(m, "food", Vector2i(90, 43), 3, 0.45)
	pad(m, Vector2i(55, 66), 3)
	ridge(m)

static func pithead_town(m: Dictionary):
	road(m, [62, 67, 62, 60, 74, 57, 86, 60, 92, 64, 106, 64, 122, 64], 1.7, -1, PLAZA)
	road(m, [62, 60, 48, 57, 34, 58, 6, 58], 1.7, -1, PLAZA)
	road(m, [34, 58, 31, 46, 32, 34, 42, 27, 48, 28], 1.5, -1, PLAZA)
	road(m, [88, 60, 91, 40, 88, 30, 80, 27, 76, 28], 1.5, -1, PLAZA)
	road(m, [62, 80, 62, 90, 60, 102], 1.7, -1, PLAZA)
	road(m, [62, 88, 48, 92, 42, 97, 20, 98, 6, 96], 1.5, -1, PLAZA)
	road(m, [6, 42, 30, 42], 1.5, -1, PLAZA)
	# down the steps of the big one, to the water
	road(m, [62, 60, 60, 55, 56, 51.6, 50, 50.6], 1.4, -1, PLAZA)
	counters(m, [57, 63, 67.4, 63.4, 72.6, 72])
	mark(m, "vx_om_headframe", 62, 25.5, Vector2(132, 46), 3.1, {"top": 44, "n": 3, "fps": 5.0, "light": "#ffc27a", "r": 330.0, "high": 90.0, "e": 1.5})
	smith(m, 44, 72)
	for r in [[76, 27, 88, 24, 100, 22, 116, 24], [47, 25, 34, 22, 20, 24, 8, 32]]:
		Bridges.track(m, "vx_ob_rail", r, {"sc": 1.0})
	ore(m, 113, 32, Vector2(7, 5))
	for q in [[104, 27], [96, 28], [14, 22], [120, 18]]:
		near(m, "vx_wd_heap", Vector2(q[0], q[1]), 4.0)
	# pitmen's rows: straight, close and all alike
	var n := 0
	for r in [[10, 38], [10, 46], [10, 54], [8, 62.6]]:
		for k in range(3 if r[1] < 60 else 4):
			near(m, "vx_oh_pithead_%d" % (n % 2 if r[1] > 60 else 0), Vector2(r[0] + k * 7.6, r[1]), 1.6)
			n += 1
	homes(m, [80, 74, 82, 84, 80, 95, 48, 86, 70, 96, 50, 98, 30, 102, 12, 102, 96, 70, 112, 70, 118, 40, 86, 52, 40, 64, 6, 72, 120, 100], ["vx_int_clut_barrels", "vx_st_line", "vx_int_clut_sacks", "vx_cd_stall", "vx_st_well"], 1)
	for w in _WELLS:                        # palms look over the edge of each
		for i in range(30):
			var a := i * TAU / 30.0
			var q := Vector2(w[0], w[1]) + Vector2(cos(a) * (w[2] + 1.8 + sin(i * 3.1)), sin(a) * (w[3] + 1.6 + cos(i * 2.3)))
			if fits(m, q * T, Vector2(8, 8)):
				put(m, ["vx_fl_palm", "vx_fl_palm_v2"][i % 2], q.x, q.y, Vector2(8, 8))

# ------------------------------------------ Severance Outpost: two sides of a wall

const _GATE := Vector2(66, 46)

static func _along(x: float) -> float:       # where the wall runs
	return _GATE.y + (_GATE.x - x) * 0.05

static func severance_land(m: Dictionary):
	ground(m, 1)
	area(P([-5, 93, 20, 91, 40, 93, 50, 99, 44, 110, -5, 110]), 2.4, lv(m, 2))
	area(P([140, 70, 116, 72, 98, 84, 92, 110, 140, 110]), 2.4, lv(m, 2))
	area(P([-5, 100, 16, 99, 28, 104, 26, 110, -5, 110]), 2.0, lv(m, 3))
	store(m, "arms", Vector2i(75, 19), 1, 0.45)
	pad(m, Vector2i(59, 60), 1)
	ridge(m)

static func severance_town(m: Dictionary):
	# the company's side, drawn with a ruler
	for y in [17.0, 24.6, 32.8]:
		road(m, [4, y, 30, y, 66, y], 1.5, -1, PLAZA, false)
	road(m, [66, 38.6, 90, 38.6, 110, 38.6, 129, 38.6], 1.6, -1, PLAZA)
	road(m, [4, 41, 30, 41, 66, 41], 1.5, -1, PLAZA)
	for x in [4.0, 109.0, 129.0]:
		road(m, [x, 17, x, 28, x, 38.6], 1.5, -1, PLAZA, false)
	road(m, [66, 16, 66, 40, 66, 61], 2.1, -1, PLAZA)
	# and everybody else's
	road(m, [66, 53, 52, 55, 40, 62, 26, 60, 8, 64], 1.5, -1, PATH)
	road(m, [66, 53, 80, 56, 90, 64, 106, 60, 126, 64], 1.5, -1, PATH)
	road(m, [66, 74, 64, 86, 72, 94, 68, 102], 1.6, -1, PATH)
	road(m, [65, 84, 52, 82, 40, 88, 30, 84, 14, 82], 1.4, -1, PATH)
	road(m, [68, 88, 82, 82, 96, 90, 112, 84, 126, 88], 1.4, -1, PATH)
	counters(m, [61, 57, 71.4, 57, 76, 66])
	mark(m, "vx_om_clockgate", _GATE.x, _GATE.y, Vector2.ZERO, 2.7, {"top": 44, "light": "#ffd98a", "r": 330.0, "high": 60.0, "e": 1.5})
	for s in [-1.0, 1.0]:
		m.solids.append(Rect2(_GATE * T + Vector2(s * 115.0, 4.0), Vector2.ZERO).grow_individual(60, 46, 60, 48))
	m.bare.append(Rect2i(_GATE - Vector2(8, 3), Vector2(16, 7)))
	var n := 0
	for s in [-1.0, 1.0]:                    # the wall, from the gate to both edges of the map
		var from := Vector2(_GATE.x + s * 7.2, _along(_GATE.x + s * 7.2))
		var to := Vector2(66 + s * 66.0, _along(66 + s * 66.0))
		var at: PackedVector2Array = Bridges._cut(PackedVector2Array([from, to]), 48.0 * 1.5)
		for i in range(at.size() - 1):
			var p := (at[i] + at[i + 1]) * 0.5
			m.marks.append({"model": "vx_ob_cowall_%d" % [0, 2, 0, 1, 0][n % 5], "p": p, "a": wrapf((at[i + 1] - at[i]).angle(), -PI * 0.5, PI * 0.5), "sc": 1.53})
			m.solids.append(Rect2(at[i], Vector2.ZERO).expand(at[i + 1]).grow(8.0))
			m.bare.append(Rect2i(Gen.tile_of(p) - Vector2i(2, 2), Vector2i(5, 5)))
			if n % 5 == 1:
				m.marks.append({"p": p + Vector2(0, 14), "light": "#dfefff", "r": 150.0, "high": 40.0, "e": 0.9})
			n += 1
	for y in [20.8, 28.7, 36.9]:              # thirty blocks, one number apart
		for x in [10.0, 18.6, 27.2, 35.8, 44.4, 53.0]:
			near(m, "vx_oh_severance_0", Vector2(x + 1.0, y), 1.4)
		near(m, "vx_oh_severance_0", Vector2(119, y - 1.0), 1.4)
	near(m, "vx_ter_mast", Vector2(60, 20), 3.0)
	ore(m, 118, 98, Vector2(7, 4))
	n = 0
	for q in [[50, 60], [44, 54], [32, 55], [20, 55], [10, 58], [34, 66], [22, 67], [10, 70], [46, 68], [50, 76], [38, 78], [24, 78], [10, 78], [44, 92], [54, 90], [34, 92], [22, 90], [56, 98], [82, 62], [84, 52], [98, 55], [112, 54], [124, 57], [98, 67], [112, 67], [124, 70], [84, 74], [96, 80], [108, 78], [122, 80], [80, 88], [88, 94], [104, 92], [80, 99], [12, 97]]:
		near(m, "vx_oh_severance_1" if n % 5 != 4 else "vx_wd_tent", Vector2(q[0], q[1]), 6.0, n)
		if n % 4 == 0:
			near(m, "vx_wd_fire", Vector2(q[0], q[1] + 4), 5.0, n)
		n += 1
	homes(m, [40, 72, 90, 70, 28, 72, 104, 72, 60, 92, 76, 92, 16, 62, 116, 62, 46, 86], ["vx_st_line", "vx_int_clut_barrels", "vx_cd_stall", "vx_int_clut_junk", "vx_st_beds"], 0)

# ----------------------------------------- Fort Driftbone: a pottery town

const _KILNS := [[51.2, 29.4, 1], [69, 27.6, 0], [74.4, 31.6, 0], [43.6, 32, 2], [90, 26, 1], [32, 25, 0], [28, 41, 2], [108, 37, 2], [44, 86, 2], [84, 98, 2]]
const _PITS := [[110, 91, 17, 11, 11, 6.5], [20, 95, 13, 8.5, 7.5, 4.5]]

static func driftbone_land(m: Dictionary):
	m.land.bed = [153, 152, 141, 0.1]        # wet red clay
	ground(m, 2)
	area(P([-5, -5, 140, -5, 140, 17, 108, 20, 100, 33, 82, 39, 60, 41, 38, 39, 22, 34, 14, 20, -5, 17]), 1.8, lv(m, 3))
	for c in _PITS:                          # dug in two steps, wet at the bottom
		oval(Vector2(c[0], c[1]), Vector2(c[2], c[3]), 1.2, lv(m, 1))
		oval(Vector2(c[0], c[1] + 0.8), Vector2(c[4], c[5]), 1.0, wet(m, 0))
	store(m, "arms", Vector2i(12, 48), 2, 0.45)
	store(m, "food", Vector2i(91, 46), 2, 0.45)
	pad(m, Vector2i(62, 57), 2)
	ridge(m)

static func driftbone_town(m: Dictionary):
	flight(m, 52, 55, 41, 2)                 # up to the works
	for f in [[105, 109, 81, 1], [105, 109, 85, 0], [28, 32, 89, 1], [22, 26, 92, 0]]:
		flight(m, f[0], f[1], f[2], f[3])    # down into the clay pits
	oval(Vector2(60, 30.5), Vector2(18, 4.6), 1.2, func(i): if m.lv[i] == 3: surf(m, PLAZA).call(i))          # the works' yard
	road(m, [66, 58, 63, 50, 55, 44, 54, 34], 2.0, -1, PLAZA)
	road(m, [63, 65, 54, 64, 46, 67, 26, 68, 6, 67], 1.8, -1, PLAZA)
	road(m, [76, 64, 84, 65, 92, 67, 108, 67, 128, 65], 1.8, -1, PLAZA)
	road(m, [73, 58, 80, 50, 86, 41, 104, 40, 128, 42], 1.5, -1, PLAZA)
	road(m, [55, 45, 44, 44, 30, 45, 8, 42], 1.5, -1, PLAZA)
	road(m, [68, 71, 67, 80, 60, 87, 46, 90, 36, 87, 30.5, 87, 29.5, 90, 24, 90.4], 1.6, -1, PLAZA)
	road(m, [74, 71, 80, 78, 91, 80, 101, 78, 107, 79, 107.5, 84], 1.6, -1, PLAZA)
	road(m, [62, 87, 72, 96, 90, 103, 108, 106], 1.5, -1, PLAZA)
	counters(m, [59, 61.6, 80, 60.6, 80, 69])
	mark(m, "vx_om_potbank", 60, 24, Vector2(172, 40), 1.7, {"top": 28, "light": "#ffc27a", "r": 330.0, "high": 30.0, "e": 1.4})
	for k in _KILNS:
		var n: int = k[2]
		var sc: float = [1.7, 1.7, 1.5][n]
		var wide: float = [48.0, 57.0, 38.0][n]
		mark(m, "vx_ob_kiln_%d" % n, k[0], k[1], Vector2(wide, wide * 0.86), sc, {"light": "#ff8a3c", "r": 170.0, "high": 14.0, "e": 1.2}.merged({"top": [32, 26][n]} if n < 2 else {}))
		m["steam"] = m.get("steam", []) + [[Vector2(k[0], k[1]) * T, [62.0, 50.0, 40.0][n] * Gen.VOX * sc, 1.8]]
	for q in [[64.6, 32, 0], [50.4, 34.4, 0], [67.6, 34.4, 1], [90, 31.4, 1], [35, 31, 0]]:
		if fits(m, Vector2(q[0], q[1]) * T, Vector2(62, 20), m.surf[Gen.idx(int(q[0]), int(q[1]))]):
			put(m, "vx_ob_potrack_%d" % q[2], q[0], q[1], Vector2(60, 18))
	for q in [[96, 81.4], [90, 80.6], [30, 88.6]]:
		if fits(m, Vector2(q[0], q[1]) * T, Vector2(40, 20)):
			put(m, "vx_ob_claycart", q[0], q[1], Vector2(38, 20), 1.1)
	ore(m, 122, 76, Vector2(5, 3.5))
	homes(m, [12, 26, 22, 28, 102, 24, 114, 26, 124, 30, 96, 32, 40, 48, 48, 52, 14, 38, 38, 38, 116, 38, 98, 36, 86, 54, 48, 60, 46, 73, 34, 74, 20, 74, 8, 74, 56, 74, 38, 82, 26, 82, 10, 82, 54, 82, 88, 74, 102, 74, 84, 90, 74, 88, 56, 97, 44, 100, 68, 104, 122, 104, 34, 104, 98, 107],
		["vx_ob_potrack_1", "vx_st_line", "vx_ob_potrack_0", "vx_int_crates", "vx_ob_claycart", "vx_int_clut_barrels"], 2)
