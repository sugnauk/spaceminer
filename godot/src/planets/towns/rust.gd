extends "res://src/planets/towns/kit.gd"
## Outposts of the Rustbanner Clans.

# ------------------------------------------------------ Ashfall Rest: an oasis

static func ashfall_land(m: Dictionary):
	ground(m, 3)
	area(P([0, 0, 128, 0, 128, 14, 90, 19, 40, 13, 0, 18]), 3.0, lv(m, 4))
	oval(Vector2(62, 54), Vector2(58, 38), 3.0, lv(m, 2))
	oval(Vector2(64, 52), Vector2(40, 27), 2.6, lv(m, 1))
	store(m, "food", Vector2i(44, 62), 1)
	pad(m, Vector2i(98, 60), 2)
	oval(Vector2(62, 42), Vector2(21, 11), 2.6, nat(m, WET))
	oval(Vector2(76, 48), Vector2(9, 7), 2.0, nat(m, WET))
	oval(Vector2(56, 41), Vector2(5, 3), 0.6, nat(m, 0))
	ridge(m)

static func ashfall_town(m: Dictionary):
	m.land.tree = 0.05
	road(m, [4, 56, 14, 56, 28, 60, 40, 60, 56, 58, 80, 60, 98, 66], 2.0)
	road(m, [28, 60, 32, 44, 36, 32, 54, 27, 76, 28, 90, 38, 92, 52, 84, 60], 1.5)
	counters(m, [94, 62, 40, 55, 96, 78])
	mark(m, "vx_om_windpump", 85, 36.5, Vector2(94, 38), 2.0, {"n": 3, "fps": 8.0, "light": "#ffb35c", "r": 130.0, "high": 20.0, "e": 0.8})
	smith(m, 88, 57)
	ore(m, 20, 34, Vector2(8, 5))
	homes(m, [24, 44, 34, 26, 46, 22, 62, 21, 80, 24, 98, 36, 102, 48, 30, 72, 24, 80, 16, 66], ["vx_wd_tent", "vx_int_clut_sacks", "vx_cd_stall", "vx_st_well", "vx_st_line"])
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
	area(P([-5, 74, 40, 72, 80, 64, 118, 72, 170, 76, 170, 90, -5, 90]), 2.4, lv(m, 4))
	var way := P([-4, 46, 18, 48, 40, 53, 62, 48, 84, 42, 106, 46, 128, 54, 148, 50, 168, 46])
	line(way, 17.0, lv(m, 3), 5.0)
	line(way, 12.0, lv(m, 1), 4.0)
	line(P([72, 46, 70, 30, 76, 15]), 5.5, lv(m, 1), 2.0)
	# rock standing along both lips
	line(P([4, 65, 18, 67, 40, 72, 62, 67, 84, 61, 106, 65, 128, 73, 148, 69, 160, 65]), 1.8, nat(m, ROCK), 2.4)
	line(P([4, 26, 18, 28, 30, 27]), 1.4, nat(m, ROCK), 2.0)
	line(P([128, 32, 146, 30, 160, 27]), 1.4, nat(m, ROCK), 2.0)
	store(m, "arms", Vector2i(32, 30), 1)
	store(m, "suits", Vector2i(90, 24), 1)
	pad(m, Vector2i(130, 44), 1)

static func oathstone_town(m: Dictionary):
	road(m, [4, 46, 18, 48, 40, 52, 62, 51, 84, 49, 106, 48, 128, 54, 148, 62, 159, 50], 2.0)
	road(m, [68, 50, 69, 36, 75, 22], 1.6)
	counters(m, [127, 58, 82, 45, 132, 42])
	mark(m, "vx_om_oathstone", 77, 39.5, Vector2(104, 56), 2.3, {"light": "#ffb04a", "r": 240.0, "high": 40.0, "e": 1.3})
	ore(m, 75, 17, Vector2(5, 4))
	homes(m, [12, 40, 22, 40, 66, 28, 80, 28, 78, 56, 90, 56, 62, 57, 14, 55, 26, 60, 150, 38, 152, 58, 112, 56], ["vx_cd_stack", "vx_int_clut_barrels", "vx_wd_tent", "vx_int_crates", "vx_ter_solar"])
	for q in [[8, 34], [60, 24], [84, 18], [128, 26]]:
		near(m, "vx_ter_solar", Vector2(q[0], q[1]), 6.0)
