extends "res://src/planets/towns/kit.gd"
## Outposts of the frontier systems.

# ---------------------------------- Fort Vulcan: ledges above a river of lava

static func vulcan_land(m: Dictionary):
	var base := [15.0, 38.0, 60.0, 80.0, 102.0]
	var lean := [0.10, -0.12, 0.16, -0.10, 0.12]
	for y in range(Gen.H):
		for x in range(Gen.W):
			var l := 0
			for k in range(5):
				if y + 0.5 < base[k] + (x - Gen.W * 0.5) * lean[k] + nz.get_noise_2d(x * 0.55, k * 90.0) * 11.0:
					l += 1
			m.lv[y * Gen.W + x] = l
	store(m, "arms", Vector2i(16, 42), 3)
	pad(m, Vector2i(26, 84), 1)
	line(P([90, 6, 88, 18, 95, 32, 84, 46, 88, 60, 76, 72, 82, 86, 70, 97, 74, 112, 72, 116]), 3.4, nat(m, WET), 2.2)
	line(P([88, 60, 98, 68, 104, 80, 112, 84]), 2.0, nat(m, WET), 1.4)
	oval(Vector2(76, 58), Vector2(10, 7), 1.2, lv(m, 2))
	ridge(m)

static func vulcan_town(m: Dictionary):
	road(m, [42, 88, 56, 82, 62, 74, 54, 68, 34, 66, 31, 62], 1.7)
	road(m, [46, 62, 56, 60, 62, 50, 58, 36, 40, 32, 24, 34, 14, 26, 28, 20], 1.5)
	road(m, [56, 61, 66, 63, 76, 61], 1.5)
	road(m, [62, 74, 74, 78, 88, 82, 100, 92], 1.5, 2)
	counters(m, [47, 80, 50, 66, 24, 88])
	# the wheel stands in the lava, its smithy on the bank
	mark(m, "vx_om_lavawheel", 86, 57, Vector2(74, 34), 2.3, {"n": 3, "fps": 6.0, "light": "#ff6a1e", "r": 230.0, "high": 40.0, "e": 1.5, "z": 6.0})
	put(m, "vx_om_smithy", 75.5, 56, Vector2(70, 44), 2.0)
	m.vents.append(Vector2(79, 57) * T)
	ore(m, 92, 96, Vector2(9, 6))
	homes(m, [22, 24, 36, 22, 50, 24, 66, 28, 72, 44, 10, 70, 22, 72, 40, 74, 54, 90, 12, 92, 96, 88, 28, 28], ["vx_int_clut_barrels", "vx_ter_tanks", "vx_int_crates", "vx_st_line", "vx_int_clut_pipes"])
	put(m, "vx_ter_mast", 12, 30, Vector2(20, 20))

# --------------------------------------------- Amethyst Outpost: a split geode

static func amethyst_land(m: Dictionary):
	ground(m, 1)
	area(P([0, 0, 116, 0, 116, 14, 70, 12, 0, 16]), 3.0, lv(m, 3))
	# half of a split stone: rings open to the south
	for e in [[1.0, 2], [0.88, 3], [0.77, 4], [0.66, 2], [0.56, 1]]:
		oval(Vector2(58, 48), Vector2(52, 40) * float(e[0]), 1.6, lv(m, int(e[1])))
	area(P([42, 66, 74, 66, 88, 104, 30, 104]), 2.0, lv(m, 1))
	store(m, "suits", Vector2i(42, 30), 1)
	pad(m, Vector2i(52, 82), 1)
	ridge(m)

static func amethyst_town(m: Dictionary):
	# the way in splits round the heart of the stone
	road(m, [59, 82, 58, 74, 50, 68, 48, 60, 55, 54], 1.6, 1, PLAZA)
	road(m, [59, 76, 68, 68, 69, 60, 61, 54], 1.6, 1, PLAZA)
	mark(m, "vx_om_heartstone", 58.5, 62.8, Vector2(104, 66), 1.75, {"light": "#a36bff", "r": 260.0, "high": 46.0, "e": 1.4})
	road(m, [52, 72, 40, 66, 28, 54, 27, 40, 34, 28, 46, 22, 60, 20, 76, 22, 86, 32, 90, 46, 84, 60, 72, 68, 64, 72], 1.5, -1, PLAZA)
	counters(m, [70, 79, 46, 79, 72, 90])
	smith(m, 84, 90)
	ore(m, 20, 92)
	homes(m, [18, 80, 32, 88, 86, 84, 100, 78, 22, 70, 96, 92, 36, 58, 80, 56, 40, 78, 80, 76, 33, 40, 84, 42], ["vx_st_beds", "vx_int_crates", "vx_ter_solar", "vx_st_line", "vx_int_clut_barrels"])
	for i in range(34):
		var a := -PI * 1.22 + i * PI * 1.44 / 33.0
		put(m, ["vx_fl_crystal", "vx_fl_crystal_v2"][i % 2], 58 + cos(a) * 32.5, 47 + sin(a) * 25.0, Vector2(20, 16), 2.0 + 0.9 * absf(sin(i * 2.3)))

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
	store(m, "arms", Vector2i(10, 68), 4)
	pad(m, Vector2i(44, 80), 4)
	ridge(m)

static func helios_town(m: Dictionary):
	road(m, [51, 80, 52, 66, 40, 60, 30, 54], 1.8)
	road(m, [52, 66, 40, 64, 24, 66], 1.7)
	road(m, [24, 92, 30, 90, 44, 88], 1.7)
	# the haul road winds down the benches
	road(m, [54, 66, 64, 72, 78, 86, 98, 95, 124, 88, 140, 68, 138, 42, 120, 26, 98, 24, 78, 34, 73, 54, 80, 72, 96, 82, 116, 80, 128, 64, 122, 44, 104, 38, 90, 48, 92, 62, 100, 68], 1.7)
	counters(m, [60, 75, 42, 75, 62, 86])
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
	area(P([0, 90, 50, 86, 90, 96, 140, 88, 140, 104, 0, 104]), 3.0, lv(m, 1))
	store(m, "food", Vector2i(12, 30), 2)
	store(m, "arms", Vector2i(98, 34), 2)
	pad(m, Vector2i(62, 70), 2)
	line(P([140, 74, 120, 70, 104, 78, 96, 92, 84, 104]), 2.2, nat(m, WET), 1.4)
	ridge(m)

static func oblivion_town(m: Dictionary):
	m.land.tree = 0.42
	for e in [[29, 40, 24, 15], [112, 44, 20, 14], [69, 77, 15, 13], [72, 38, 15, 11], [30, 78, 13, 8], [116, 86, 13, 8]]:
		oval(Vector2(e[0], e[1]), Vector2(e[2], e[3]) * 0.62, 2.0, surf(m, PATH))
		m.bare.append(Rect2i(Vector2i(e[0] - e[2] * 0.8, e[1] - e[3] * 0.8), Vector2i(e[2] * 1.6, e[3] * 1.6)))
	# paths between them
	road(m, [69, 70, 60, 62, 64, 50, 70, 45, 60, 38, 50, 44, 48, 52, 30, 52], 1.2, 2, PLAZA)
	road(m, [72, 44, 84, 42, 90, 50, 100, 54, 112, 53], 1.2, 2, PLAZA)
	road(m, [62, 78, 50, 74, 42, 80, 30, 78, 22, 66, 26, 54], 1.2, 2, PLAZA)
	road(m, [112, 54, 124, 62, 120, 74, 116, 86], 1.3, 2, PLAZA)
	counters(m, [80, 74, 66, 47, 58, 82])
	mark(m, "vx_om_treehouse", 73, 34, Vector2(50, 36), 2.5, {"light": "#ffc27a", "r": 220.0, "high": 40.0, "e": 1.2})
	ore(m, 92, 66, Vector2(7, 5))
	homes(m, [24, 74, 36, 74, 30, 84, 20, 80, 110, 82, 122, 84, 116, 92, 126, 90, 62, 34, 84, 36, 80, 80, 58, 70], ["vx_st_beds", "vx_st_logs", "vx_int_clut_sacks", "vx_st_line", "vx_st_well"])
