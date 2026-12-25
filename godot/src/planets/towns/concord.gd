extends "res://src/planets/towns/kit.gd"
## Outposts of the Concord's systems.

const Bridges := preload("res://src/planets/towns/bridges.gd")

# --------------------------------------------- Camp Hoarfrost: split by the ice

static func hoarfrost_land(m: Dictionary):
	ground(m, 3)
	area(P([0, 0, 112, 0, 112, 15, 84, 18, 52, 14, 0, 19]), 3.0, lv(m, 4))
	# the crack: steps down either side, blue ice in the bottom
	var c := P([98, -4, 90, 14, 76, 26, 70, 40, 57, 50, 51, 64, 40, 78, 32, 104])
	line(c, 9.5, lv(m, 2), 3.0)
	line(c, 6.6, lv(m, 1), 2.4)
	line(c, 3.8, lv(m, 0), 1.6)
	line(c, 2.6, nat(m, WET), 1.4)
	store(m, "suits", Vector2i(72, 48), 3)
	store(m, "food", Vector2i(10, 24), 3)
	pad(m, Vector2i(18, 54), 3)
	ridge(m)

static func hoarfrost_town(m: Dictionary):
	road(m, [30, 60, 38, 55, 42, 49, 36, 45, 24, 45], 1.7)
	# a steel arch over the crack, from the pad to the armour hall
	Bridges.bridge(m, "truss", [32, 63, 42, 64, 54, 65, 66, 67, 78, 69], 3)
	road(m, [66, 67, 78, 69, 90, 69, 102, 72], 1.7)
	road(m, [60, 24, 54, 34, 44, 44, 41, 50], 1.4)
	road(m, [68, 66, 68, 56, 72, 45, 84, 41, 98, 40], 1.4, 3)
	counters(m, [39, 59, 34, 72, 40, 52])
	mark(m, "vx_om_gantry", 73, 33, Vector2.ZERO, 2.2)
	mark(m, "vx_om_icesaw", 73, 33, Vector2.ZERO, 2.2, {"n": 3, "fps": 10.0, "order": 1.0, "light": "#9fd8ff", "r": 190.0, "high": 40.0, "e": 1.0})
	for x in [-1.0, 1.0]:                # its two feet; you walk under the beam
		m.solids.append(Rect2(Vector2(73 + x * 4.0, 33) * T - Vector2(33, 30), Vector2(66, 60)))
	m.bare.append(Rect2i(66, 29, 14, 8))
	smith(m, 20, 76)
	ore(m, 98, 86, Vector2(8, 5))
	homes(m, [48, 28, 58, 20, 46, 38, 98, 34, 104, 46, 88, 42, 68, 80, 82, 82, 24, 80, 14, 78, 98, 24, 62, 76], ["vx_int_crates", "vx_ter_tanks", "vx_st_logs", "vx_int_clut_canisters", "vx_st_tank"])
	for q in [[8, 50], [9, 56], [8, 76], [44, 21]]:
		put(m, "vx_fo_wall_0", q[0], q[1], Vector2(48, 16), 1.5)

# ------------------------------------------ Rime Depot: in the bend of a river

static func rime_land(m: Dictionary):
	ground(m, 2)
	area(P([0, 0, 132, 0, 132, 14, 90, 17, 50, 13, 0, 18]), 3.0, lv(m, 3))
	area(P([-4, 10, 9, 14, 8, 40, 11, 60, 6, 74, -4, 78]), 2.0, lv(m, 3))
	var river := P([32, -3, 26, 12, 15, 32, 17, 58, 38, 79, 70, 85, 100, 77, 117, 56, 114, 30, 100, 10, 104, -3])
	line(river, 5.6, lv(m, 1), 2.2)
	line(river, 3.8, nat(m, WET), 1.6)
	store(m, "yard", Vector2i(28, 21), 2, 0.55)
	store(m, "arms", Vector2i(74, 26), 2, 0.6)
	pad(m, Vector2i(62, 55), 2)
	ridge(m)
	line(river, 3.4, wet(m, 1), 1.0)

static func rime_town(m: Dictionary):
	m.land.tree = 0.24
	road(m, [70, 57, 69, 51, 60, 50, 46, 50, 34, 50], 1.8)
	road(m, [69, 51, 78, 48, 88, 46, 98, 46], 1.8)
	road(m, [63, 64, 54, 66, 46, 66, 34, 64], 1.7)
	Bridges.bridge(m, "timber", [76, 62, 88, 66, 100, 73, 110, 82, 116, 88], 2)
	Bridges.bridge(m, "timber", [69, 69, 68, 76, 64, 86, 62, 94], 2)
	counters(m, [66, 53, 80, 58, 59.5, 69])
	mark(m, "vx_om_sawmill", 44, 60, Vector2(142, 52), 2.1, {"n": 3, "fps": 9.0, "light": "#ffc27a", "r": 230.0, "high": 40.0, "e": 1.2})
	m.bare.append(Rect2i(35, 60, 19, 9))
	m.vents.append(Vector2(48.5, 58.5) * T)
	# logs come down off the hill, over the river, into the end of the mill
	Bridges.track(m, "vx_ob_slide", [3, 40, 12, 46, 24, 54, 36, 59.6], {"sc": 1.2, "from": 3.9, "to": 2.35, "n": 3, "fps": 5.0})
	ore(m, 122, 90, Vector2(6, 5))
	homes(m, [106, 88, 96, 90, 120, 72, 122, 58, 80, 92, 50, 90, 38, 88, 24, 78, 88, 58, 98, 58, 122, 40, 14, 88], ["vx_st_logs", "vx_fl_stump", "vx_int_crates", "vx_st_line", "vx_st_logs"], 2)
	for q in [[50, 67], [39, 68], [31, 67], [54, 55], [5, 47], [6, 34], [30, 56]]:
		near(m, "vx_st_logs", Vector2(q[0], q[1]), 4.0)

# --------------------------------------- Glasswater Outpost: gardens of water

static func glasswater_land(m: Dictionary):
	m.land.bed = Gen.biomes().WATER         # spring water, not the marsh's own
	m.land.glint = Color(0.75, 0.95, 1.0, 0.3)
	# pools in a loose honeycomb, each on one of three steps; banks between them
	var pools: Array = []
	for r in range(-1, 9):
		for c in range(-1, 9):
			var q := Vector2(c * 15.0 + (7.5 if r % 2 else 0.0), r * 13.0)
			q += Vector2(nz.get_noise_2d(q.x * 9.0, q.y * 9.0), nz.get_noise_2d(q.y * 9.0, q.x * 9.0 + 50.0)) * 6.0
			pools.append([q, 3 if q.y < 25.0 else (2 if q.y < 62.0 else 1), posmod(r * 5 + c * 3, 7) in [0, 3]])
	for y in range(Gen.H):
		for x in range(Gen.W):
			var p := warp(x, y, 0.8)
			var a := INF
			var b := INF
			var at := 0
			for k in range(pools.size()):
				var d: float = p.distance_to(pools[k][0])
				if d < a:
					b = a
					a = d
					at = k
				elif d < b:
					b = d
			m.lv[y * Gen.W + x] = pools[at][1]
			if b - a > 2.9 and not pools[at][2] and y > 14:
				m.nat_pre[y * Gen.W + x] = WET
	store(m, "arms", Vector2i(9, 32), 2, 0.54)
	store(m, "food", Vector2i(76, 31), 2, 0.54)
	oval(Vector2(58, 43), Vector2(13, 10), 0.8, flat(m, 2))
	oval(Vector2(80, 91), Vector2(8, 5.5), 0.8, flat(m, 1))
	m.place["dry"] = pools.filter(func(p): return p[2] and p[0].distance_to(Vector2(58, 43)) > 17.0 and p[0].distance_to(Vector2(58, 74)) > 19.0 and p[0].x > 6 and p[0].x < Gen.W - 6 and p[0].y > 18 and p[0].y < Gen.H - 8).map(func(p): return p[0])
	pad(m, Vector2i(51, 64), 1)
	ridge(m)

static func glasswater_town(m: Dictionary):
	m.land.tree = 0.03
	var clear := func(a: Array, half: float):
		line(P(a), half + 0.5, func(i): if m.nat_pre[i] == WET: m.nat_pre[i] = 0)
		road(m, a, half, -1, PLAZA)
	clear.call([58, 65, 58, 58, 58, 52, 58, 50], 1.7)
	clear.call([24, 51, 38, 52, 58, 51, 78, 52, 94, 52], 1.7)
	clear.call([52, 72, 40, 74, 28, 70, 26, 60, 26, 52], 1.4)
	clear.call([66, 72, 80, 76, 94, 72, 96, 62, 94, 53], 1.4)
	clear.call([44, 51, 42, 40, 44, 28, 58, 24, 72, 28, 74, 40, 72, 51], 1.4)
	clear.call([58, 78, 60, 86, 72, 92], 1.4)
	counters(m, [54, 60, 62.5, 60, 70, 69])
	mark(m, "vx_om_glasshouse", 58, 41, Vector2(114, 74), 2.3, {"light": "#ffe9a8", "r": 300.0, "high": 40.0, "e": 1.5})
	ore(m, 80, 92, Vector2(6, 4))
	var at: Array = []
	for q in m.place.dry:
		at.append_array([q.x, q.y])
	homes(m, at, ["vx_st_well", "vx_int_clut_sacks", "vx_st_beds", "vx_st_line", "vx_fl_basket"], 3)
	for i in range(150):                    # reeds along the banks
		var q := Vector2(6 + fmod(i * 37.7, Gen.W - 12.0), 18 + fmod(i * 23.3, Gen.H - 24.0))
		var t := Vector2i(q)
		if m.nat_pre[Gen.idx(t.x, t.y)] == WET and [Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2)].any(func(d): return m.nat_pre[Gen.idx(t.x + d.x, t.y + d.y)] == 0):
			put(m, ["vx_fl_reeds", "vx_fl_c_pads"][i % 2], q.x, q.y)

# -------------------------------------------- Fort Tribune: under the dam

static func tribune_land(m: Dictionary):
	ground(m, 1)
	area(P([0, 0, 120, 0, 120, 41, 104, 43, 86, 41, 70, 45, 50, 45, 34, 41, 18, 43, 0, 40]), 1.6, lv(m, 2))
	area(P([0, 0, 120, 0, 120, 38, 100, 40, 86, 38, 69, 44, 51, 44, 34, 38, 18, 39, 0, 37]), 1.4, lv(m, 3))
	area(P([0, 0, 120, 0, 120, 34, 100, 36, 84, 35, 68.5, 43, 51.5, 43, 36, 35, 18, 35, 0, 33]), 1.2, lv(m, 4))
	area(P([38, 12, 82, 12, 92, 17, 90, 25, 79, 31, 66, 35, 66, 42, 54, 42, 54, 35, 41, 31, 30, 25, 28, 17]), 1.0, wet(m, 3))
	line(P([60, 45, 60, 56, 57, 68, 62, 84, 59, 106]), 5.4, lv(m, 0), 1.2)
	line(P([60, 45, 60, 56, 57, 68, 62, 84, 59, 106]), 4.4, wet(m, 0), 1.0)
	store(m, "arms", Vector2i(12, 52), 1, 0.55)
	store(m, "suits", Vector2i(74, 51), 1, 0.52)
	pad(m, Vector2i(32, 76), 1)
	ridge(m)
	line(P([60, 45, 60, 56, 57, 68, 62, 84, 59, 106]), 4.2, wet(m, 0), 0.8)

static func tribune_town(m: Dictionary):
	road(m, [40, 77, 40, 73, 34, 71, 24, 71], 1.7, 1, PLAZA)
	Bridges.bridge(m, "rope", [40, 73, 48, 70, 58, 69, 68, 71, 78, 72], 1)
	road(m, [78, 72, 90, 72, 104, 73], 1.7, 1, PLAZA)
	Bridges.bridge(m, "rope", [47, 86, 54, 87, 62, 88, 72, 86, 80, 84], 1)
	road(m, [80, 84, 90, 80, 94, 73], 1.5, 1, PLAZA)
	counters(m, [44, 74.2, 36, 73.6, 49.5, 80])
	mark(m, "vx_om_dam", 60, 45, Vector2(156, 40), 2.55, {"n": 3, "fps": 8.0, "up": 0.0, "light": "#cfeaff", "r": 260.0, "high": 40.0, "e": 0.9})
	for x in [55.5, 60, 64.5]:
		m.vents.append(Vector2(x, 48.6) * T)
	ore(m, 100, 93, Vector2(7, 4))
	homes(m, [14, 78, 22, 84, 12, 92, 26, 94, 84, 90, 76, 94, 108, 80, 112, 90, 46, 56, 70, 80, 10, 46, 112, 46, 16, 28, 104, 28], ["vx_st_line", "vx_int_clut_sacks", "vx_cd_stall", "vx_st_beds", "vx_int_crates"], 2)

# ------------------------------------ Lyceum Depot: a college laid out with a ruler

static func _box(x0: float, y0: float, x1: float, y1: float) -> Array:
	return P([x0, y0, x1, y0, x1, y1, x0, y1])

static func lyceum_land(m: Dictionary):
	m.land.bed = Gen.biomes().WATER
	m.land.glint = Color(0.8, 0.85, 1.0, 0.3)
	ground(m, 1)
	area(_box(5, 12, 123, 72.5), 0.0, lv(m, 2))
	store(m, "food", Vector2i(12, 48), 2, 0.5)
	store(m, "yard", Vector2i(83, 41), 2, 0.5)
	pad(m, Vector2i(57, 76), 1)
	area(_box(5, 72.5, 50, 104), 0.0, lv(m, 1))
	area(_box(78, 72.5, 123, 104), 0.0, lv(m, 1))
	area(_box(34, 9, 94, 38), 0.0, lv(m, 3))
	area(_box(46, 9, 82, 32), 0.0, lv(m, 4))
	for x in [50.0, 71.0]:                  # two long pools beside the avenue
		area(_box(x, 44, x + 7, 66), 0.0, wet(m, 1))
	ridge(m)

static func lyceum_town(m: Dictionary):
	m.land.tree = 0.05
	road(m, [64, 79, 64, 66, 64, 44, 64, 31], 2.4, -1, PLAZA)
	road(m, [8, 69, 46, 69, 82, 69, 121, 69], 1.9, -1, PLAZA)
	road(m, [46, 41, 64, 41, 81, 41], 1.8, -1, PLAZA)
	for x in [48.0, 80.6]:
		road(m, [x, 69, x, 55, x, 41], 1.4, -1, PLAZA)
	for x in [20, 38, 90, 108]:
		road(m, [x, 69, x, 84, x, 100], 1.4, -1, PLAZA)
	for y in [85.0, 99.0]:
		road(m, [8, y, 30, y, 55, y], 1.4, -1, PLAZA)
		road(m, [73, y, 100, y, 120, y], 1.4, -1, PLAZA)
	road(m, [64, 92, 64, 99], 2.0, -1, PLAZA)
	road(m, [50, 99, 64, 99, 78, 99], 1.4, -1, PLAZA)
	counters(m, [59.5, 74.2, 68.5, 74.2, 75, 81])
	mark(m, "vx_om_observatory", 64, 25, Vector2(150, 60), 3.1, {"top": 28, "light": "#bcd0ff", "r": 300.0, "high": 90.0, "e": 1.3})
	m.bare.append(Rect2i(36, 11, 57, 27))
	m.bare.append(Rect2i(48, 40, 33, 32))
	smith(m, 83, 80)
	ore(m, 108, 26, Vector2(7, 5))
	for x in [58.6, 69.4]:
		for y in range(43, 72, 4):
			put(m, "vx_fl_crystal_v2" if y % 8 == 3 else "vx_fl_crystal", x, y, Vector2(16, 12), 1.5)
	homes(m, [13, 79, 29, 79, 45, 79, 13, 92, 29, 92, 46, 92, 99, 79, 116, 79, 82, 92, 99, 92, 116, 92, 40, 22, 88, 22, 40, 33, 88, 33], ["vx_cd_planter", "vx_int_crates", "vx_st_beds", "vx_ter_solar", "vx_cd_planter_v2"], 1)

# -------------------------------------------- Coffer Depot: a vault behind a moat

static func coffer_land(m: Dictionary):
	m.land.bed = Gen.biomes().WATER
	m.land.glint = Color(0.75, 0.95, 1.0, 0.3)
	ground(m, 2)
	store(m, "yard", Vector2i(87, 28), 2, 0.5)
	pad(m, Vector2i(83, 65), 2)
	var ring := func(k: float) -> Array:    # eight-sided, corners cut off
		return P([24 - k, 20 - k, 72 + k, 20 - k, 78 + k, 26 - k, 78 + k, 76 + k, 72 + k, 82 + k, 24 - k, 82 + k, 18 - k, 76 + k, 18 - k, 26 - k])
	area(ring.call(1.4), 0.25, lv(m, 1))
	area(ring.call(0.0), 0.25, wet(m, 0))
	area(ring.call(-7.0), 0.25, flat(m, 2))
	area(P([34, 33, 62, 33, 62, 44, 34, 44]), 0.2, flat(m, 3))        # the vault's own step
	store(m, "suits", Vector2i(34, 50), 2, 0.4)

static func coffer_town(m: Dictionary):
	m.land.tree = 0.05
	Bridges.bridge(m, "brass", [84, 72, 79, 72, 74, 72, 66, 72], 2)
	Bridges.bridge(m, "brass", [48, 72, 48, 80, 48, 90], 2)
	Bridges.bridge(m, "brass", [28, 48, 20, 48, 9, 48], 2)
	stair(m, 0, 46, 44, 2)
	road(m, [68, 72, 48, 72, 30, 72, 28, 60, 28, 48, 48, 47.6, 68, 48, 68, 60, 68, 72], 1.6, -1, PLAZA)
	road(m, [48, 48, 48, 42], 2.2, -1, PLAZA)
	road(m, [92, 66, 93, 60, 104, 57, 122, 57], 1.8, -1, PLAZA)
	road(m, [48, 90, 70, 91, 84, 88, 91, 79], 1.6, -1, PLAZA)
	road(m, [48, 90, 26, 91, 11, 84, 8, 64, 8, 48, 9, 26], 1.6, -1, PLAZA)
	counters(m, [80.9, 69, 86, 62.4, 102, 72])
	mark(m, "vx_om_vault", 48, 37, Vector2(147, 60), 3.1, {"top": 24, "light": "#ffd98a", "r": 260.0, "high": 50.0, "e": 1.3})
	smith(m, 116, 64)
	ore(m, 116, 94, Vector2(7, 5))
	homes(m, [10, 36, 9, 58, 12, 74, 20, 95, 34, 96, 58, 96, 72, 96, 86, 95, 98, 92, 112, 80, 122, 84, 88, 18, 102, 18, 116, 18, 14, 18, 60, 12, 36, 12, 122, 74], ["vx_int_crates", "vx_st_well", "vx_cd_stall", "vx_int_clut_sacks", "vx_cd_planter"], 2)
	for i in range(60):                     # palms along the outer bank
		var a := i * TAU / 60.0
		var q := Vector2(48, 51) + Vector2(signf(cos(a)) * pow(absf(cos(a)), 0.45) * 33.4, signf(sin(a)) * pow(absf(sin(a)), 0.45) * 34.6)
		if q.y > 11 and fits(m, q * T, Vector2(8, 8)):
			put(m, ["vx_fl_palm", "vx_fl_palm_v2"][i % 2], q.x, q.y, Vector2(8, 8))
