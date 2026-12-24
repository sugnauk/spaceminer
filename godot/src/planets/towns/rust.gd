extends "res://src/planets/towns/kit.gd"
## Outposts of the Rustbanner Clans.

# ------------------------------------------------------ Ashfall Rest: an oasis

static func ashfall_land(m: Dictionary):
	ground(m, 3)
	area(P([0, 0, 116, 0, 116, 14, 90, 19, 40, 13, 0, 18]), 3.0, lv(m, 4))
	oval(Vector2(62, 54), Vector2(58, 38), 3.0, lv(m, 2))
	oval(Vector2(64, 52), Vector2(40, 27), 2.6, lv(m, 1))
	store(m, "food", Vector2i(44, 62), 1)
	pad(m, Vector2i(84, 58), 1)
	oval(Vector2(62, 42), Vector2(21, 11), 2.6, nat(m, WET))
	oval(Vector2(76, 48), Vector2(9, 7), 2.0, nat(m, WET))
	oval(Vector2(56, 41), Vector2(5, 3), 0.6, nat(m, 0))
	ridge(m)

static func ashfall_town(m: Dictionary):
	m.land.tree = 0.05
	road(m, [4, 56, 14, 56, 28, 60, 40, 60, 56, 59, 74, 59, 85, 64], 2.0)
	road(m, [28, 60, 32, 44, 36, 32, 54, 27, 76, 28, 90, 38, 92, 50, 90, 59], 1.5)
	counters(m, [81, 60, 78, 74, 102, 62])
	mark(m, "vx_om_windpump", 85, 36.5, Vector2(94, 38), 2.0, {"n": 3, "fps": 8.0, "light": "#ffb35c", "r": 130.0, "high": 20.0, "e": 0.8})
	smith(m, 94, 52)
	ore(m, 20, 34, Vector2(8, 5))
	homes(m, [24, 44, 34, 26, 46, 22, 62, 21, 80, 24, 98, 34, 102, 46, 30, 72, 24, 80, 16, 66], ["vx_wd_tent", "vx_int_clut_sacks", "vx_cd_stall", "vx_st_well", "vx_st_line"])
	for q in [[34, 52], [40, 30], [70, 25], [36, 66], [16, 52], [20, 62]]:
		near(m, "vx_wd_tent", Vector2(q[0], q[1]), 4.0)
	for i in range(46):
		var a := i * TAU / 46.0
		var q := Vector2(65, 44) + Vector2(cos(a) * (25 + sin(i * 3.1) * 3), sin(a) * (14.5 + cos(i * 2.3) * 2))
		if fits(m, q * T, Vector2(8, 8)):
			put(m, ["vx_fl_palm", "vx_fl_palm_v2"][i % 2], q.x, q.y, Vector2(8, 8))
	for i in range(4):
		put(m, "vx_fl_palm", 54 + i * 1.6, 40 + (i % 2) * 1.8, Vector2(8, 8))

# ------------------------------------------- Oathstone Rest: along a canyon road

static func oathstone_land(m: Dictionary):
	ground(m, 5)
	area(P([-5, 74, 40, 74, 62, 72, 100, 70, 142, 76, 142, 90, -5, 90]), 2.4, lv(m, 4))
	var way := P([-4, 46, 18, 48, 40, 51, 62, 50, 84, 46, 106, 47, 124, 52, 142, 48])
	line(way, 17.0, lv(m, 3), 5.0)
	line(way, 12.0, lv(m, 1), 4.0)
	line(P([66, 46, 64, 30, 70, 15]), 5.5, lv(m, 1), 2.0)
	# rock standing along both lips
	line(P([4, 65, 18, 67, 40, 71, 62, 70, 84, 65, 106, 66, 124, 71, 134, 66]), 1.8, nat(m, ROCK), 2.4)
	line(P([4, 26, 16, 28]), 1.4, nat(m, ROCK), 2.0)
	line(P([116, 30, 126, 31, 136, 27]), 1.4, nat(m, ROCK), 2.0)
	store(m, "arms", Vector2i(24, 29), 1)
	store(m, "suits", Vector2i(82, 25), 1)
	pad(m, Vector2i(57, 48), 1)
	ridge(m)

static func oathstone_town(m: Dictionary):
	road(m, [4, 46, 18, 50, 40, 51, 60, 46, 78, 46, 98, 47, 116, 51, 131, 49], 2.0)
	road(m, [62, 46, 62, 34, 68, 21], 1.6)
	counters(m, [75, 50, 54, 50, 76, 60])
	mark(m, "vx_om_oathstone", 70, 38.0, Vector2(104, 56), 2.3, {"light": "#ffb04a", "r": 240.0, "high": 40.0, "e": 1.3})
	ore(m, 69, 17, Vector2(5, 4))
	homes(m, [12, 40, 18, 56, 34, 60, 46, 62, 84, 56, 94, 54, 106, 40, 118, 42, 116, 60, 126, 42, 104, 58, 10, 54], ["vx_cd_stack", "vx_int_clut_barrels", "vx_wd_tent", "vx_int_crates", "vx_ter_solar"])
	for q in [[8, 34], [54, 24], [78, 18], [114, 26]]:
		near(m, "vx_ter_solar", Vector2(q[0], q[1]), 6.0)
