extends "res://src/planets/wildsites/kit.gd"
## Old fortified posts.

# --------------------------------------------- the round fort: a ditch and a bridge

static func redoubt_land(m: Dictionary):
	country(m, [9, 14, 19, 100], 6.0)
	for i in range(Gen.W * Gen.H):
		m.lv[i] = maxi(2, m.lv[i])
	disc(68, 43, 45, 31, 2.0, flat(m, 2))
	disc(68, 42, 36, 24, 1.0, flat(m, 0))
	disc(68, 42, 36, 24, 1.0, lv(m, 1))
	disc(68, 41, 29, 18.5, 0.6, flat(m, 3))
	disc(68, 39, 14, 8.5, 0.5, flat(m, 4))
	disc(68, 73, 11, 7, 1.2, flat(m, 3))
	down(m, 28, 78, 2)
	ridge(m)

static func redoubt_town(m: Dictionary, _site: Dictionary):
	disc(68, 41, 25, 15, 0.8, surf(m, PLAZA))
	way(m, [35, 78, 46, 80, 58, 79, 66, 75, 68, 71], 1.6)
	span(m, "timber", [68, 71, 68, 66, 68, 60, 68, 57], 3)
	way(m, [68, 58, 68, 52, 68, 47], 1.6)
	rampart(m, "vx_wd_wall", ring(68, 41, 28, 17.6, PI * 0.5 + 0.13, PI * 2.5 - 0.13, 40), 34.0)
	under(m, "vx_wd_bgate", 68, 58, 63.0)
	set_at(m, "vx_fo_command", 68, 37, Vector2(142, 78), 1.25)
	some(m, ["vx_fo_barracks"], [54.5, 34.5, 82, 34], Vector2(108, 44))
	set_at(m, "vx_fo_stores", 83, 43, Vector2(86, 44))
	set_at(m, "vx_fo_guns", 52, 45, Vector2(96, 52))
	some(m, ["vx_fo_tower"], [46, 34, 90, 34, 49, 50, 87, 50], Vector2(38, 34))
	lamps(m, [46, 36, 90, 36, 49, 52, 87, 52, 68, 60, 68, 43])
	some(m, ["vx_dec_pdturret_base"], [60, 44.5, 75, 44], Vector2(30, 24))
	some(m, ["vx_wd_bags"], [60, 53, 76, 53, 55, 47, 82, 46, 68, 49.5, 62, 70, 75, 71], Vector2(48, 16), 1.0, true)
	set_at(m, "vx_fo_tanks", 76, 48, Vector2(70, 32))
	some(m, ["vx_int_crates", "vx_ter_scrap_crate"], [59, 48, 82, 47.5, 60, 40, 77, 39], CRATE, 1.0, true)
	m.bunker = room(m, 68, 42, 44, 26)
	people(m, [68, 45], [58, 47, 78, 45, 62, 51, 75, 51, 87, 46, 52, 38, 68, 63])
	loot(m, [75, 41, 55, 50, 88, 42])
	m.place["focus"] = at(68, 43) * T

# ------------------------------------------ the hillside: gun lines one over another

static func lines_land(m: Dictionary):
	var base := [18.0, 32.0, 46.0, 62.0]
	for y in range(Gen.H):
		for x in range(Gen.W):
			var l := 1
			for k in range(4):
				var bay := 5.0 * sin((fx(x) + k * 19.0) * 0.075)
				if y + 0.5 < base[k] + bay + nz.get_noise_2d(x * 0.5, k * 90.0) * 5.0:
					l += 1
			m.lv[y * Gen.W + x] = l
	disc(64, 21, 20, 8, 1.0, flat(m, 4))
	down(m, 100, 78, 1)
	ridge(m)

static func lines_town(m: Dictionary, _site: Dictionary):
	way(m, [93, 74, 80, 72, 64, 73, 44, 70, 32, 62, 28, 54, 40, 52, 58, 53, 78, 54, 94, 50, 98, 42, 88, 37, 70, 38, 50, 40, 36, 37, 34, 29, 44, 25, 56, 25], 1.5)
	for k in range(3):
		var pts := []
		for i in range(20):
			var x := 14.0 + i * 5.3
			var y := 9.0
			while y < 88.0 and m.lv[Gen.idx(int(fx(x)), int(y))] > 3 - k:
				y += 0.5
			pts.append_array([x, y - 1.3])
		rampart(m, ["vx_wd_wall", "vx_wd_wall", "vx_wd_bags"][k], pts, [34.0, 34.0, 48.0][k], [0.08, 0.2, 0.26][k])
	disc(64, 21, 16, 5.5, 0.6, surf(m, PLAZA))
	set_at(m, "vx_fo_command", 66, 18.5, Vector2(142, 78), 1.2)
	some(m, ["vx_fo_barracks", "vx_fo_stores"], [53, 19, 79, 18, 46, 34, 82, 33, 64, 50, 100, 35], Vector2(108, 44))
	set_at(m, "vx_fo_guns", 88, 47, Vector2(96, 52))
	set_at(m, "vx_fo_guns", 48, 48, Vector2(96, 52))
	some(m, ["vx_wd_guard"], [88, 22, 45, 21, 30, 45, 104, 45, 76, 49, 58, 33.5], Vector2(46, 38))
	lamps(m, [88, 24, 45, 23, 30, 47, 104, 47, 76, 51, 52, 35.5, 64, 24])
	some(m, ["vx_dec_pdturret_base"], [60, 45, 74, 33, 92, 31, 38, 32], Vector2(30, 24))
	some(m, ["vx_bd_tanks"], [90, 24, 22, 38], Vector2(58, 30))
	set_at(m, "vx_fo_radio", 40, 19, Vector2(58, 42), 1.4)
	some(m, ["vx_int_crates", "vx_ter_scrap_crate"], [56, 47, 80, 49, 68, 34, 40, 35, 72, 24, 58, 27, 60, 59, 40, 58, 82, 60], CRATE, 1.0, true)
	m.bunker = room(m, 64, 36, 70, 34)
	people(m, [62, 25], [54, 48, 82, 50, 92, 46, 66, 36, 46, 38, 76, 24, 50, 62, 78, 64])
	loot(m, [76, 20.5, 24, 34, 100, 36])
	m.place["focus"] = at(64, 40) * T
