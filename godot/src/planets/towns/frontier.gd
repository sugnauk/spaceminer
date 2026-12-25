extends "res://src/planets/towns/kit.gd"
## Outposts of the frontier systems.

const Bridges := preload("res://src/planets/towns/bridges.gd")

# ---------------------------------- Fort Vulcan: ledges above a river of lava

static func vulcan_land(m: Dictionary):
	var base := [13.0, 30.0, 52.0, 68.0, 86.0]
	var lean := [0.10, -0.10, 0.12, -0.08, 0.10]
	for y in range(Gen.H):
		for x in range(Gen.W):
			var l := 0
			for k in range(5):
				if y + 0.5 < base[k] + (x - Gen.W * 0.5) * lean[k] + nz.get_noise_2d(x * 0.55, k * 90.0) * 8.0:
					l += 1
			m.lv[y * Gen.W + x] = l
	store(m, "arms", Vector2i(16, 32), 3)
	pad(m, Vector2i(30, 62), 2)
	line(P([90, 6, 88, 16, 95, 27, 84, 38, 88, 50, 76, 60, 82, 71, 70, 80, 74, 92, 72, 98]), 3.4, nat(m, WET), 2.0)
	line(P([88, 50, 98, 57, 104, 66, 112, 70]), 2.0, nat(m, WET), 1.4)
	oval(Vector2(76, 47), Vector2(10, 6), 1.2, lv(m, 2))
	oval(Vector2(98, 79), Vector2(11, 10), 1.2, lv(m, 2))        # the far bank, where the bridge lands
	ridge(m)

static func vulcan_town(m: Dictionary):
	road(m, [46, 68, 50, 62, 48, 55, 42, 50, 31, 50], 1.8)
	stair(m, 0, 55, 28, 3)
	road(m, [50, 58, 58, 54, 62, 44, 58, 32, 57, 27, 50, 25, 40, 26, 24, 28, 14, 22, 28, 17], 1.5)
	road(m, [54, 57, 66, 54, 76, 51], 1.5)
	Bridges.bridge(m, "iron", [48, 66, 60, 64, 72, 65, 84, 67, 92, 73], 2)
	road(m, [92, 73, 98, 78, 101, 84], 1.5)
	counters(m, [48, 64, 52, 57, 47, 75])
	# the wheel stands in the lava, its smithy on the bank
	mark(m, "vx_om_lavawheel", 86, 46, Vector2(74, 34), 2.3, {"n": 3, "fps": 6.0, "light": "#ff6a1e", "r": 230.0, "high": 40.0, "e": 1.5, "z": 6.0})
	put(m, "vx_om_smithy", 75.5, 46, Vector2(70, 44), 2.0)
	m.vents.append(Vector2(79, 47) * T)
	ore(m, 96, 82, Vector2(8, 5))
	homes(m, [22, 21, 36, 20, 50, 21, 66, 24, 72, 36, 10, 58, 20, 66, 62, 74, 56, 78, 14, 76, 98, 74, 28, 25], ["vx_int_clut_barrels", "vx_ter_tanks", "vx_int_crates", "vx_st_line", "vx_int_clut_pipes"])
	put(m, "vx_ter_mast", 12, 25, Vector2(20, 20))

# --------------------------------------------- Amethyst Outpost: a split geode

static func amethyst_land(m: Dictionary):
	ground(m, 1)
	area(P([0, 0, 116, 0, 116, 14, 70, 12, 0, 16]), 3.0, lv(m, 3))
	# half of a split stone: rings open to the south
	for e in [[1.0, 2], [0.88, 3], [0.77, 4], [0.66, 2], [0.56, 1]]:
		oval(Vector2(58, 48), Vector2(52, 40) * float(e[0]), 1.6, lv(m, int(e[1])))
	area(P([42, 66, 74, 66, 88, 104, 30, 104]), 2.0, lv(m, 1))
	store(m, "suits", Vector2i(42, 30), 1)
	pad(m, Vector2i(52, 74), 1)
	ridge(m)

static func amethyst_town(m: Dictionary):
	# the way in splits round the heart of the stone
	road(m, [58, 76, 52, 71, 48, 64, 50, 57, 55, 53], 1.6, 1, PLAZA)
	road(m, [60, 76, 66, 71, 69, 64, 67, 57, 61, 53], 1.6, 1, PLAZA)
	mark(m, "vx_om_heartstone", 58.5, 62.0, Vector2(104, 66), 1.75, {"light": "#a36bff", "r": 260.0, "high": 46.0, "e": 1.4})
	for x in [28, 85]:                      # up onto the ring in two flights
		stair(m, 0, x, 36, 2)
		stair(m, 0, x, 31, 3)
	road(m, [52, 72, 40, 66, 28, 54, 27, 42, 30, 36, 30, 30, 35, 26, 46, 22, 60, 20, 76, 22, 84, 26, 87, 30, 87, 36, 90, 46, 84, 60, 72, 68, 64, 72], 1.5, -1, PLAZA)
	counters(m, [70, 74, 48, 73, 71, 84])
	smith(m, 82, 80)
	ore(m, 20, 84)
	homes(m, [18, 74, 32, 82, 92, 82, 100, 72, 22, 66, 98, 86, 36, 58, 80, 56, 42, 80, 82, 70, 33, 40, 84, 42], ["vx_st_beds", "vx_int_crates", "vx_ter_solar", "vx_st_line", "vx_int_clut_barrels"])
	for i in range(34):
		var a := -PI * 1.22 + i * PI * 1.44 / 33.0
		var q := Vector2(58 + cos(a) * 32.5, 47 + sin(a) * 25.0)
		if absf(q.y - 33.0) > 7.0 or minf(absf(q.x - 30.0), absf(q.x - 87.0)) > 5.0:      # not on the steps
			put(m, ["vx_fl_crystal", "vx_fl_crystal_v2"][i % 2], q.x, q.y, Vector2(20, 16), 2.0 + 0.9 * absf(sin(i * 2.3)))

# ------------------------------------------------ Nyx Rest: a yard in a crater

static func nyx_land(m: Dictionary):
	ground(m, 2)
	var c := Vector2(66, 54)
	oval(c, Vector2(62, 45), 2.0, lv(m, 3))
	oval(c, Vector2(59, 42), 1.6, nat(m, ROCK))
	oval(c, Vector2(56, 39.5), 1.6, nat(m, 0))
	oval(c, Vector2(56, 39.5), 1.6, lv(m, 2))
	oval(c, Vector2(47, 32), 1.2, lv(m, 1))
	oval(c, Vector2(43, 28.5), 1.2, lv(m, 0))
	# the pass, where the rim fell in
	line(P([100, 72, 114, 86, 128, 98]), 6.0, func(i):
		m.nat_pre[i] = 0
		m.lv[i] = mini(2, int(m.lv[i])), 1.5)
	store(m, "yard", Vector2i(30, 39), 0)
	pad(m, Vector2i(80, 46), 0)

static func nyx_town(m: Dictionary):
	road(m, [88, 52, 80, 66, 60, 68, 48, 66], 1.8, 0, PLAZA)
	road(m, [88, 58, 94, 64, 99, 68], 1.7, 0, PLAZA)
	road(m, [106, 77, 114, 86, 126, 97], 1.7, 2, PLAZA)
	# the ring road keeps to the middle of its terrace, bend for bend
	var ring := {}
	oval(Vector2(66, 54), Vector2(46.2, 31.3), 1.2, func(i): ring[i] = true)
	oval(Vector2(66, 54), Vector2(44.0, 29.4), 1.2, func(i): ring.erase(i))
	for i in ring:
		if m.lv[i] == 1:
			surf(m, PLAZA).call(i)
	counters(m, [98, 52, 84, 42, 98, 60])
	mark(m, "vx_om_dish", 66, 20, Vector2(96, 56), 2.4, {"light": "#ff5a4a", "r": 90.0, "high": 90.0, "e": 0.8})
	smith(m, 72, 60)
	ore(m, 116, 91, Vector2(8, 6))
	homes(m, [17, 50, 23, 36, 36, 26, 48, 24, 84, 24, 94, 27, 106, 34, 114, 46, 22, 68, 32, 76, 44, 81, 56, 85, 70, 86, 84, 83, 78, 36, 88, 38], ["vx_ter_solar", "vx_ter_tanks", "vx_int_crates", "vx_int_clut_canisters", "vx_hs_lifesup"])

# ------------------------------------------- Helios Waypoint: a town and its pit

static func helios_land(m: Dictionary):
	ground(m, 4)
	for k in range(4):
		oval(Vector2(104 + k * 1.5, 58 + k), Vector2(43 - k * 8.5, 41 - k * 8.0), 1.8, lv(m, 3 - k))
	store(m, "yard", Vector2i(10, 22), 4)
	store(m, "arms", Vector2i(10, 66), 4)
	pad(m, Vector2i(42, 56), 4)
	ridge(m)

static func helios_town(m: Dictionary):
	road(m, [48, 57, 42, 53, 32, 52, 24, 52], 1.8)
	road(m, [24, 86, 34, 85, 44, 80, 49, 71], 1.8)
	road(m, [57, 66, 62, 68, 64, 72], 1.7)
	# the haul road winds down the benches
	road(m, [54, 66, 64, 72, 78, 86, 98, 95, 124, 88, 140, 68, 138, 42, 120, 26, 98, 24, 78, 34, 73, 54, 80, 72, 96, 82, 116, 80, 128, 64, 122, 44, 104, 38, 90, 48, 92, 62, 100, 68], 1.7)
	counters(m, [47, 53, 39, 72, 59, 58])
	ore(m, 107, 63, Vector2(12, 11))
	mark(m, "vx_om_digger", 112, 55, Vector2(130, 46), 2.5, {"n": 3, "fps": 7.0, "light": "#ffd27a", "r": 200.0, "high": 50.0, "e": 0.9})
	m.vents.append(Vector2(114, 54) * T)
	for q in [["vx_wd_belt", 82, 60], ["vx_hs_silo", 97, 32], ["vx_wd_rig", 131, 50], ["vx_cd_stack", 118, 86], ["vx_wd_belt", 86, 84], ["vx_hs_drill", 118, 34], ["vx_hs_drill", 134, 62], ["vx_wd_tower", 100, 88], ["vx_int_crates", 92, 40]]:
		near(m, q[0], Vector2(q[1], q[2]), 7.0)
	homes(m, [58, 22, 72, 18, 58, 34, 56, 46, 74, 100, 90, 104, 106, 104, 122, 100, 20, 56, 34, 58, 24, 98, 14, 102, 40, 102], ["vx_cd_stack", "vx_int_clut_barrels", "vx_int_crates", "vx_st_line", "vx_ter_tanks"])
	near(m, "vx_hs_refinery", Vector2(132, 18), 8.0)

# --------------------------------------- Fort Oblivion: clearings in a forest

static func oblivion_land(m: Dictionary):
	ground(m, 2)
	area(P([0, 0, 140, 0, 140, 16, 104, 24, 60, 14, 0, 22]), 3.0, lv(m, 3))
	area(P([0, 90, 50, 86, 90, 97, 122, 98, 140, 93, 140, 104, 0, 104]), 3.0, lv(m, 1))
	store(m, "food", Vector2i(20, 30), 2)
	store(m, "arms", Vector2i(90, 36), 2)
	pad(m, Vector2i(62, 58), 2)
	line(P([140, 76, 122, 70, 106, 74, 90, 86, 80, 96, 76, 106]), 3.4, nat(m, WET), 1.4)
	ridge(m)

static func oblivion_town(m: Dictionary):
	m.land.tree = 0.42
	for e in [[37, 40, 24, 15], [104, 46, 20, 14], [69, 65, 15, 13], [72, 38, 15, 11], [30, 78, 13, 8], [116, 88, 13, 8]]:
		oval(Vector2(e[0], e[1]), Vector2(e[2], e[3]) * 0.62, 2.0, surf(m, PATH))
		m.bare.append(Rect2i(Vector2i(e[0] - e[2] * 0.8, e[1] - e[3] * 0.8), Vector2i(e[2] * 1.6, e[3] * 1.6)))
	# paths between them
	road(m, [68, 60, 66, 52, 70, 45], 1.4, 2, PLAZA)
	road(m, [66, 53, 56, 51, 46, 53, 38, 52], 1.4, 2, PLAZA)
	road(m, [68, 54, 80, 55, 92, 56, 104, 56], 1.4, 2, PLAZA)
	road(m, [62, 68, 50, 72, 42, 80, 30, 78, 28, 66, 34, 54], 1.2, 2, PLAZA)
	Bridges.bridge(m, "timber", [76, 68, 86, 72, 96, 79, 106, 85, 116, 88], 2)
	counters(m, [75, 55, 60, 54, 80, 66])
	mark(m, "vx_om_treehouse", 73, 34, Vector2(50, 36), 2.5, {"light": "#ffc27a", "r": 220.0, "high": 40.0, "e": 1.2})
	ore(m, 98, 67, Vector2(6, 4))
	homes(m, [24, 74, 36, 74, 30, 84, 20, 80, 112, 86, 122, 84, 116, 92, 126, 90, 60, 34, 84, 34, 66, 80, 56, 62], ["vx_st_beds", "vx_st_logs", "vx_int_clut_sacks", "vx_st_line", "vx_st_well"])

# --------------------------------------------- Cryos Depot: along the railway

static func cryos_land(m: Dictionary):
	ground(m, 2)
	area(P([0, 0, 124, 0, 124, 20, 96, 16, 50, 17, 0, 19]), 2.4, lv(m, 3))
	area(P([0, 90, 40, 93, 80, 90, 124, 84, 124, 98, 0, 98]), 2.4, lv(m, 1))
	store(m, "suits", Vector2i(10, 23), 2)
	store(m, "food", Vector2i(60, 21), 2)
	pad(m, Vector2i(50, 62), 2)
	ridge(m)

static func cryos_town(m: Dictionary):
	# the main line and its siding, on a bed of their own
	var main := [1, 51.4, 24, 51.4, 60, 51.4, 90, 51.4, 106, 47, 122, 37]
	var siding := [8, 51.4, 19, 56, 40, 56.6, 78, 56.6, 92, 54, 103, 48]
	for r in [main, siding]:
		line(P(r), 1.3, surf(m, PATH))
		Bridges.track(m, "vx_ob_rail", r, {"sc": 1.2})
	# platform, level crossing, streets as straight as the rails
	road(m, [16, 46, 40, 46, 70, 46, 94, 46], 1.7, 2, PLAZA)
	road(m, [57, 47, 57, 54, 57, 61], 2.0, 2, PLAZA)
	road(m, [8, 72, 30, 72, 49, 72], 1.6)
	road(m, [66, 72, 90, 72, 102, 74], 1.6)
	road(m, [57, 78, 57, 85, 57, 88], 1.6)
	road(m, [10, 85, 57, 85, 100, 85], 1.6)
	counters(m, [53, 59.6, 61.5, 59.6, 68, 66])
	mark(m, "vx_om_plough", 66.5, 51.4, Vector2(158, 40), 1.8, {"n": 3, "fps": 9.0, "light": "#cfe8ff", "r": 190.0, "high": 40.0, "e": 1.1})
	glow(m, 59.6, 52.4, "#ffd98a", 150.0, 20.0, 1.2)
	m.vents.append(Vector2(72, 49.4) * T)
	for q in [["a", 77, 51.4], ["b", 84.8, 51.4], ["b", 28.4, 56.6], ["a", 36.2, 56.6], ["a", 44, 56.6]]:
		mark(m, "vx_om_tanker_" + q[0], q[1], q[2], Vector2(96, 36), 1.75)
	smith(m, 51, 38)
	ore(m, 110, 74, Vector2(7, 5))
	homes(m, [12, 66, 21, 66, 30, 66, 40, 66, 12, 78, 21, 78, 30, 78, 40, 78, 76, 66, 85, 66, 94, 66, 76, 79, 85, 79, 94, 79, 16, 90, 30, 90, 72, 90, 86, 90], ["vx_int_crates", "vx_int_clut_barrels", "vx_ter_tanks", "vx_st_line", "vx_int_clut_canisters"], 1)
	near(m, "vx_st_tank", Vector2(47, 30), 3.0)
	put(m, "vx_ter_mast", 98, 42, Vector2(20, 20))
	near(m, "vx_hs_silo", Vector2(104, 58), 5.0)
	near(m, "vx_hs_silo", Vector2(110, 56), 5.0)

# -------------------------------------------------- Fort Halo: rings of mirrors

const SUN := Vector2(66, 47)

static func halo_land(m: Dictionary):
	ground(m, 3)
	oval(SUN, Vector2(61, 45), 0.5, lv(m, 2))
	oval(SUN, Vector2(56, 41), 0.5, lv(m, 1))
	oval(SUN, Vector2(12, 8.5), 0.3, lv(m, 2))              # the tower's own mound
	store(m, "food", Vector2i(11, 50), 1, 0.5)
	store(m, "suits", Vector2i(88, 50), 1, 0.5)
	pad(m, Vector2i(58, 66), 1)
	area(P([60, 86, 72, 86, 74, 108, 58, 108]), 0.8, lv(m, 1))      # the way in from the south

static func halo_town(m: Dictionary):
	# round the tower, round the whole field, and spokes between
	var ring := func(k: float, half: float):
		var a: Array = []
		for i in range(33):
			var q: Vector2 = SUN + Vector2(cos(i * TAU / 32.0) * 1.34, sin(i * TAU / 32.0)) * k
			a.append_array([q.x, q.y])
		road(m, a, half, -1, PLAZA, false)
	ring.call(12.0, 1.5)
	ring.call(38.2, 1.4)
	road(m, [66, 59, 66, 67], 2.0, -1, PLAZA)
	road(m, [66, 80, 66, 90, 66, 104], 1.8, -1, PLAZA)
	road(m, [74, 72, 82, 72, 98, 71, 106, 71], 1.7, -1, PLAZA)
	road(m, [58, 72, 48, 72, 36, 71, 27, 71], 1.7, -1, PLAZA)
	for a in [-0.42, -1.05, -2.09, -2.72]:
		var d := Vector2(cos(a) * 1.34, sin(a))
		var p := SUN + d * 12.0
		var q := SUN + d * 38.0
		road(m, [p.x, p.y, q.x, q.y], 1.2, -1, PLAZA)
	counters(m, [61, 62.6, 71, 62.6, 77, 76])
	mark(m, "vx_om_suntower", SUN.x, SUN.y - 1.0, Vector2(66, 51), 3.1, {"top": 46, "light": "#fff0b8", "r": 460.0, "high": 150.0, "e": 1.9})
	m.bare.append(Rect2i(Vector2i(SUN) + Vector2i(-7, 0), Vector2i(14, 12)))      # nothing in its doorway
	smith(m, 44, 83)
	ore(m, 106, 95, Vector2(7, 5))
	homes(m, [16, 34, 116, 34, 24, 83, 110, 82, 34, 90, 92, 92, 14, 76, 119, 76, 48, 94, 82, 95, 12, 96, 120, 98], ["vx_ter_solar", "vx_ter_tanks", "vx_int_crates", "vx_hs_lifesup", "vx_int_clut_canisters"], 2)
	for k in [18.0, 25.0, 32.0]:      # mirrors, each turned to the tower
		var n := int(k * 1.05)
		for i in range(n):
			var a: float = (i + 0.5 * (int(k) % 2)) * TAU / n
			var q: Vector2 = SUN + Vector2(cos(a) * 1.34, sin(a)) * k
			if fits(m, q * T, Vector2(50, 24)):
				put(m, "vx_ob_mirror_%d" % posmod(roundi((a + PI) / (TAU / 8.0)), 8), q.x, q.y, Vector2(39, 18), 1.9)
				m.bare.append(Rect2i(Gen.tile_of(q * T) - Vector2i(4, 4), Vector2i(9, 9)))

# -------------------------------------- Vesper Waypoint: shelves that face the evening

static func vesper_land(m: Dictionary):
	m.land.bed = Gen.biomes().WATER
	m.land.glint = Color(1.0, 0.8, 0.6, 0.3)
	ground(m, 4)
	area(P([-5, 14, 40, 16, 60, 9, 108, 10, 114, 30, 140, 44, 140, 110, -5, 110]), 1.4, lv(m, 3))
	area(P([-5, 27, 30, 30, 50, 42, 62, 45, 106, 44, 122, 55, 140, 61, 140, 110, -5, 110]), 1.2, lv(m, 2))
	area(P([-5, 46, 22, 48, 44, 60, 56, 78, 90, 84, 112, 93, 140, 97, 140, 110, -5, 110]), 1.4, lv(m, 1))
	store(m, "yard", Vector2i(64, 12), 3, 0.5)
	store(m, "suits", Vector2i(86, 58), 2, 0.5)
	pad(m, Vector2i(60, 50), 2)
	area(P([-5, 68, 14, 70, 30, 84, 50, 92, 72, 110, -5, 110]), 2.0, wet(m, 0))
	ridge(m)

static func vesper_town(m: Dictionary):
	m.land.tree = 0.09
	# one street along each shelf, and stairs across them all
	road(m, [6, 38, 24, 40, 44, 50, 54, 55, 62, 57], 1.7, -1, PLAZA)
	road(m, [73, 58, 84, 54, 104, 53, 118, 60, 128, 68], 1.7, -1, PLAZA)
	road(m, [68, 64, 76, 76, 88, 79.5, 104, 80, 120, 84, 130, 88], 1.7, -1, PLAZA)
	road(m, [7, 57, 22, 58, 36, 68, 48, 82, 66, 89, 86, 92, 106, 100], 1.7, -1, PLAZA)
	road(m, [8, 22, 30, 23, 48, 30, 58, 40, 74, 41, 96, 40.6, 108, 38, 120, 46], 1.7, -1, PLAZA)
	road(m, [66, 41, 67, 52], 1.9, -1, PLAZA)
	road(m, [30, 23, 32, 34, 31, 43, 32, 52, 30, 62], 1.6, -1, PLAZA)
	road(m, [76, 76, 74, 83, 74, 91], 1.6, -1, PLAZA)
	counters(m, [59, 60.4, 78.4, 61, 68, 67.6])
	mark(m, "vx_om_belltower", 44, 70, Vector2(63, 51), 3.1, {"top": 45, "n": 4, "fps": 2.2, "light": "#ffc27a", "r": 330.0, "high": 110.0, "e": 1.7})
	smith(m, 52, 48)
	ore(m, 118, 92, Vector2(7, 3))
	homes(m, [10, 32, 20, 35, 40, 41, 12, 43, 24, 45, 42, 56, 12, 52, 24, 53, 12, 63, 24, 66, 34, 76, 58, 82, 60, 92, 84, 88, 96, 90, 88, 96, 12, 18, 24, 19, 38, 21, 48, 22, 40, 34, 54, 34, 112, 40, 124, 50, 124, 60, 80, 47, 96, 48, 124, 76, 126, 82, 110, 86, 122, 20, 120, 30], ["vx_st_beds", "vx_fl_shroom", "vx_int_clut_sacks", "vx_st_line", "vx_fl_shroom_v2"], 1)
