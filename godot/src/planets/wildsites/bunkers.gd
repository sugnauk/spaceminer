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
	down(m, 107, 78, 1)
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

static func block(m: Dictionary, a: Array):
	some(m, ["vx_fo_barracks"], a, Vector2(108, 44))

static func guns(m: Dictionary, a: Array):
	some(m, ["vx_dec_pdturret_base"], a, Vector2(30, 24))

static func bags(m: Dictionary, a: Array):
	some(m, ["vx_wd_bags"], a, Vector2(48, 16), 1.0, true)

# ------------------------------------------- the depot: a walled yard, two gates

static func depot_land(m: Dictionary):
	country(m, [9, 14, 100], 7.0)
	least(m, 2, 4)
	area(P(F([38, 26, 66, 23, 104, 26, 107, 48, 103, 64, 70, 67, 38, 63, 35, 44])), 1.0, flat(m, 3))
	disc(112, 74, 14, 8, 2.0, flat(m, 1))
	down(m, 32, 82, 2)
	ridge(m)

static func depot_town(m: Dictionary, _site: Dictionary):
	area(P(F([42, 30, 68, 27, 100, 30, 103, 47, 99, 60, 70, 63, 42, 59, 39, 44])), 0.8, surf(m, PLAZA))
	way(m, [31, 80, 48, 78, 64, 76, 70, 70, 70, 60], 1.7)
	way(m, [64, 76, 86, 78, 104, 74, 114, 62, 114, 48, 106, 45, 98, 45], 1.4)
	rampart(m, "vx_wd_wall", [40, 28.6, 54, 26.4, 68, 25.4, 86, 26.6, 102.4, 28.6, 105, 38, 105.2, 48, 101.6, 62, 86, 64.4, 70, 65.2, 54, 63.8, 40, 61.4, 37.2, 45, 40, 28.6], 34.0)
	under(m, "vx_wd_bgate", 70, 65.4, 63.0)
	towers(m, [41, 30.5, 101.5, 30.5, 100.5, 60.5, 41, 60, 62, 62.5, 78, 62.5], "vx_fo_tower")
	set_at(m, "vx_fo_command", 71, 34, Vector2(142, 78), 1.2)
	block(m, [51, 34, 91, 34, 51, 41])
	some(m, ["vx_fo_stores"], [91, 42, 51, 53.5, 90, 55], Vector2(86, 44))
	set_at(m, "vx_fo_guns", 60, 47, Vector2(96, 52))
	big(m, "vx_wm_crawler_1", 82, 49, 0.0)
	some(m, ["vx_fo_tanks"], [60, 56.5, 80, 56.5], Vector2(70, 32))
	guns(m, [63, 41, 80, 40])
	bags(m, [66, 55, 75, 55, 70, 44, 97, 49, 97, 41, 66, 71, 75, 71])
	stuff(m, [45, 47, 56, 48.5, 73, 50, 86, 44, 58, 38, 83, 36, 46, 56, 95, 51], ["vx_int_crates", "vx_ter_scrap_crate"])
	lamps(m, [41, 32, 101, 32, 100, 62, 41, 62, 66, 67, 75, 67, 71, 40])
	m.bunker = room(m, 71, 45, 60, 34)
	people(m, [71, 42], [58, 52, 78, 53, 46, 45, 94, 47, 64, 59, 76, 60, 86, 39, 70, 72])
	loot(m, [62, 32, 95, 57, 45, 38])
	m.place["focus"] = at(71, 46) * T

# ------------------------------------- the silos: three launch shafts, sunk in the land

static func silos_land(m: Dictionary):
	country(m, [9, 14, 100], 6.0)
	least(m, 3, 4)
	for e in [[48, 52], [73, 36], [98, 52]]:
		disc(e[0], e[1], 13, 9.5, 1.0, flat(m, 2))
	disc(73, 58, 17, 8, 1.4, flat(m, 2))
	band([48, 52, 58, 56, 73, 58, 88, 56, 98, 52], 3.4, flat(m, 2), 0.6)
	band([73, 40, 73, 56], 3.2, flat(m, 2), 0.5)
	down(m, 20, 80, 3)
	ridge(m)

static func silos_town(m: Dictionary, _site: Dictionary):
	for e in [[48, 52], [73, 36], [98, 52]]:
		disc(e[0], e[1], 11.4, 8.2, 0.7, surf(m, PLAZA))
	disc(73, 58, 15, 6.6, 1.0, surf(m, PLAZA))
	way(m, [33, 78, 46, 75, 60, 73, 70, 69, 73, 63, 73, 48, 73, 43], 1.6)
	way(m, [58, 56, 48, 58], 1.4)
	way(m, [88, 56, 98, 58], 1.4)
	way(m, [60, 57, 88, 57], 1.4)
	way(m, [48, 58, 38, 54, 32, 44, 40, 34, 54, 28, 62, 35], 1.2)
	bigs(m, ["vx_wm_silo"], [48, 51, 0.0, 73, 34.5, 0.0, 98, 51, 0.0], 1.35)
	set_at(m, "vx_fo_command", 73, 55, Vector2(142, 78), 1.0)
	rampart(m, "vx_wd_wall", ring(48, 51, 14, 10.4, -0.2, PI * 0.8), 34.0, 0.12)
	rampart(m, "vx_wd_wall", ring(98, 51, 14, 10.4, PI * 0.2, PI + 0.2), 34.0, 0.12)
	rampart(m, "vx_wd_wall", ring(73, 35, 14, 10.4, PI * 0.95, TAU + 0.15), 34.0, 0.12)
	block(m, [58, 64, 90, 66])
	set_at(m, "vx_fo_stores", 40, 66, Vector2(86, 44))
	set_at(m, "vx_fo_radio", 88, 30, Vector2(58, 42), 1.4)
	towers(m, [62, 46, 84, 46, 36, 40, 110, 42], "vx_fo_tower")
	guns(m, [56, 38, 90, 40, 66, 66, 80, 66])
	some(m, ["vx_fo_tanks"], [104, 66, 48, 40], Vector2(70, 32))
	bags(m, [68, 45, 78, 45, 57, 58.5, 89, 59, 66, 71, 76, 71, 42, 57])
	stuff(m, [62, 60, 84, 60, 56, 48, 90, 48, 66, 40, 80, 40, 52, 66, 96, 64], ["vx_int_crates", "vx_ter_scrap_crate"])
	lamps(m, [62, 48, 84, 48, 73, 61, 48, 58, 98, 58, 66, 42])
	m.bunker = room(m, 73, 50, 62, 34)
	people(m, [73, 60.5], [52, 58, 94, 58, 70, 45, 62, 62, 84, 62, 36, 46, 70, 69])
	loot(m, [66, 31, 107, 54, 39, 48])
	m.place["focus"] = at(73, 52) * T

# --------------------------------------------- the pass: a wall from cliff to cliff

static func pass_land(m: Dictionary):
	country(m, [9, 100], 5.0)
	least(m, 1, 5)
	for y in range(Gen.H):
		for x in range(Gen.W):
			var from := absf(fx(x + 0.5) - 70.0 - 5.0 * sin(y * 0.07)) + nz.get_noise_2d(x * 0.5, y * 0.7) * 5.0
			var narrow := 19.0 + absf(y - 50.0) * 0.55
			var l := 1 + (1 if from > narrow else 0) + (1 if from > narrow + 3.0 else 0) + (1 if from > narrow + 6.0 else 0)
			m.lv[y * Gen.W + x] = l
	disc(70, 30, 25, 13, 1.4, flat(m, 2))
	down(m, 20, 82, 1)
	ridge(m)

static func pass_town(m: Dictionary, _site: Dictionary):
	disc(70, 31, 22, 11, 1.0, surf(m, PLAZA))
	way(m, [30, 86, 46, 82, 62, 77, 70, 68, 70, 58, 70, 48, 70, 40], 1.8)
	way(m, [58, 44, 82, 44], 1.3)
	way(m, [82, 44, 90, 42, 98, 44, 102, 52, 98, 60], 1.3)
	way(m, [58, 44, 50, 42, 42, 43, 38, 50, 42, 59], 1.3)
	rampart(m, "vx_wd_wall", [46, 54, 54, 53, 62, 52.4, 78, 52.4, 86, 53, 94, 54], 34.0)
	under(m, "vx_wd_bgate", 70, 52.4, 63.0, 1.15)
	towers(m, [63, 50, 77, 50, 41, 56, 99, 57], "vx_fo_tower")
	set_at(m, "vx_fo_command", 70, 26.5, Vector2(142, 78), 1.3)
	block(m, [54, 28, 86, 28])
	set_at(m, "vx_fo_stores", 86, 35.5, Vector2(86, 44))
	set_at(m, "vx_fo_guns", 55, 36, Vector2(96, 52))
	some(m, ["vx_wd_guard"], [38, 46, 102, 47], Vector2(46, 38))
	guns(m, [46, 45, 94, 46, 62, 60, 79, 60])
	some(m, ["vx_fo_tanks"], [80, 40, 60, 40], Vector2(70, 32))
	bags(m, [64, 57, 76, 57, 58, 64, 82, 64, 66, 46, 75, 46, 70, 35, 44, 53, 97, 55])
	stuff(m, [60, 48, 80, 48, 63, 34, 78, 33, 54, 60, 86, 61, 90, 39, 50, 38], ["vx_int_crates", "vx_ter_scrap_crate"])
	lamps(m, [63, 52, 77, 52, 41, 58, 99, 59, 58, 30, 84, 30, 70, 40])
	m.bunker = room(m, 70, 38, 48, 30)
	people(m, [70, 32.5], [62, 45, 78, 45, 60, 57, 80, 58, 40, 53, 100, 54, 84, 40])
	loot(m, [91, 32, 48, 33, 103, 43])
	m.place["focus"] = at(70, 44) * T

# ------------------------------------------- the battery: great guns on an island

static func battery_land(m: Dictionary):
	country(m, [9, 13, 18, 100], 6.0)
	least(m, 2, 4)
	disc(74, 46, 49, 32, 2.6, flat(m, 2))
	disc(74, 45, 44, 27, 2.4, flat(m, 1))
	disc(74, 45, 41, 24.5, 2.2, nat(m, WET))
	disc(76, 44, 27, 14.5, 1.4, nat(m, 0))
	disc(76, 44, 25, 13, 1.0, flat(m, 2))
	disc(78, 40, 13, 7, 0.8, flat(m, 3))
	down(m, 22, 80, 2)
	ridge(m)

static func battery_town(m: Dictionary, _site: Dictionary):
	disc(76, 44, 22, 11, 0.8, surf(m, PLAZA))
	way(m, [31, 77, 38, 72, 40, 66, 39, 60], 1.6)
	span(m, "truss", [39, 62, 44, 58, 50, 53, 58, 49], 2)
	way(m, [58, 49, 66, 50, 78, 51, 90, 49, 96, 45], 1.5)
	way(m, [78, 51, 78, 44], 1.4)
	span(m, "timber", [84, 53, 88, 60, 86, 68, 90, 78], 2)
	way(m, [90, 78, 74, 83, 54, 82, 40, 78], 1.3)
	rampart(m, "vx_wd_wall", ring(76, 44, 24.6, 12.8, 0.0, TAU, 40), 34.0, 0.1)
	big(m, "vx_wm_battery", 61, 41, 0.12, 1.2)
	big(m, "vx_wm_battery", 94, 40, PI - 0.12, 1.2)
	set_at(m, "vx_fo_command", 78, 37.5, Vector2(142, 78), 1.15)
	block(m, [86, 45.5])
	set_at(m, "vx_fo_stores", 68, 46, Vector2(86, 44))
	towers(m, [56, 46, 98, 49, 72, 54, 84, 55.5], "vx_fo_tower")
	bags(m, [70, 48.7, 82, 48.5, 92, 52, 63, 52.5, 42, 60, 36, 61])
	some(m, ["vx_fo_tanks"], [48, 70, 74, 33], Vector2(70, 32))
	stuff(m, [73, 47, 90, 53, 66, 53, 88, 41, 70, 42, 44, 68, 80, 80, 34, 66], ["vx_int_crates", "vx_ter_scrap_crate"])
	lamps(m, [56, 48, 98, 51, 72, 56, 84, 57, 78, 43, 42, 62])
	m.bunker = room(m, 77, 45, 46, 24)
	people(m, [78, 46.5], [64, 48, 74, 51, 88, 50, 94, 47, 40, 64, 84, 43, 82, 80])
	loot(m, [86, 36.5, 58, 51.5, 71, 38])
	m.place["focus"] = at(77, 46) * T

# ------------------------------------- the crest: a listening post along a high ridge

static func crest_land(m: Dictionary):
	country(m, [8, 11, 100], 4.0)
	least(m, 1, 2)
	disc(66, 52, 64, 42, 3.0, flat(m, 1))
	var run := [22, 34, 36, 40, 52, 38, 68, 44, 84, 42, 98, 34, 110, 36]
	band(run, 17.0, flat(m, 2), 3.0)
	band(run, 12.0, flat(m, 3), 2.0)
	band(run, 7.4, flat(m, 4), 1.2)
	disc(68, 43, 14, 8.5, 1.0, flat(m, 4))
	disc(100, 34, 12, 8, 1.0, flat(m, 4))
	down(m, 48, 80, 1)
	ridge(m)

static func crest_town(m: Dictionary, _site: Dictionary):
	way(m, [35, 76, 50, 74, 62, 68, 68, 60, 68, 50, 68, 45], 1.6)
	disc(68, 43, 11, 6.4, 0.7, surf(m, PLAZA))
	disc(101, 35, 9.4, 6, 0.7, surf(m, PLAZA))
	way(m, [28, 37, 38, 41, 52, 40, 64, 46, 76, 46, 86, 43, 95, 37, 101, 37], 1.4)
	way(m, [38, 41, 34, 52, 30, 62, 36, 72], 1.2)
	way(m, [95, 37, 104, 46, 106, 58, 96, 68, 80, 72, 62, 68], 1.2)
	big(m, "vx_wm_dish", 101, 32.5, 0.0, 1.5)
	set_at(m, "vx_fo_command", 68, 39, Vector2(142, 78), 1.15)
	block(m, [82, 38.5])
	set_at(m, "vx_fo_stores", 54, 35.5, Vector2(86, 44))
	set_at(m, "vx_fo_radio", 40, 36.5, Vector2(58, 42), 1.4)
	some(m, ["vx_wd_guard"], [27, 34, 46, 43.5, 78, 49.5, 90, 38.5, 109, 39, 60, 52, 34, 56, 100, 60], Vector2(46, 38))
	set_at(m, "vx_fo_guns", 78, 61, Vector2(96, 52))
	rampart(m, "vx_wd_wall", [50, 45, 58, 48.6, 66, 51.2, 76, 51.6, 86, 49, 94, 43.6], 34.0, 0.14)
	guns(m, [62, 57, 76, 57, 42, 48, 94, 50])
	bags(m, [64, 63, 73, 63, 40, 58, 28, 58, 100, 54, 110, 52, 58, 42, 86, 46])
	some(m, ["vx_fo_tanks"], [54, 64, 90, 64], Vector2(70, 32))
	stuff(m, [62, 47, 74, 43, 48, 38, 34, 38, 92, 34, 106, 40, 56, 60, 84, 66, 40, 66], ["vx_int_crates", "vx_ter_scrap_crate"])
	lamps(m, [27, 36, 46, 46, 78, 52, 90, 41, 109, 42, 60, 54, 68, 48])
	m.bunker = room(m, 70, 43, 80, 22)
	people(m, [69, 45], [52, 41, 82, 44, 98, 39, 36, 41, 66, 56, 76, 59, 34, 60, 104, 50])
	loot(m, [107, 36, 24, 37, 62, 36])
	m.place["focus"] = at(69, 47) * T
