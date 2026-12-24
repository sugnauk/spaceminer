extends "res://src/planets/wildsites/kit.gd"
## Raider camps.

# ------------------------------------------- the crossing: they hold the bridge

static func ford_land(m: Dictionary):
	country(m, [9, 15, 22, 100], 8.0)
	for i in range(Gen.W * Gen.H):
		m.lv[i] = maxi(2, m.lv[i])
	band([72, 4, 66, 20, 75, 36, 66, 52, 74, 68, 64, 82, 68, 98], 5.0, wet(m, 1), 2.4)
	disc(98, 44, 22, 17, 2.0, flat(m, 2))
	disc(103, 36, 12, 7, 1.4, flat(m, 3))
	down(m, 28, 68, 2)
	ridge(m)

static func ford_town(m: Dictionary, _site: Dictionary):
	way(m, [36, 62, 46, 54, 58, 48], 1.5)
	span(m, "rope", [56, 49, 64, 47, 74, 46, 82, 46], 2)
	way(m, [82, 46, 90, 46, 97, 44, 102, 40, 104, 36], 1.6)
	way(m, [92, 46, 95, 53, 104, 56], 1.2)
	under(m, "vx_wd_scrapgate", 85.5, 46.6, 54.0)
	rampart(m, "vx_ter_scrapwall", [80, 27, 82, 33, 81, 39, 82, 44], 34.0, 0.1)
	rampart(m, "vx_ter_scrapwall", [81, 50, 79, 56, 83, 62, 90, 64], 34.0, 0.1)
	worn(m, [96, 47, 6.5, 104, 40, 5, 103, 53, 6, 90, 55, 4])
	set_at(m, "vx_wd_tower", 84, 40.5, Vector2(40, 34))
	set_at(m, "vx_wd_tower", 84, 54, Vector2(40, 34))
	set_at(m, "vx_rust_outpost", 104, 33.5, Vector2(100, 60))
	some(m, ["vx_wd_tent", "vx_wd_tent_v2"], [94, 38, 114, 43, 110, 50, 98, 59, 90, 60, 106, 59], Vector2(56, 34))
	some(m, ["vx_ter_scrap_crate", "vx_int_crates", "vx_int_clut_barrels"], [88, 43, 100, 49, 96, 50, 106, 45, 87, 51, 112, 56], CRATE, 1.0, true)
	some(m, ["vx_dw_tent_p"], [100, 40.5, 116, 48, 89, 35], Vector2(70, 34))
	set_at(m, "vx_cv_pir_haul", 101, 64, Vector2(150, 60))
	some(m, ["vx_dw_sled", "vx_st_barricade_0", "vx_ter_tanks"], [92, 49.5, 99, 53, 110, 38], Vector2(56, 24), 1.0, true)
	fires(m, [101, 50, 91, 54.5])
	m.camp = room(m, 99, 46, 34, 26)
	people(m, [103, 41], [90, 42, 97, 47, 108, 47, 93, 56, 86, 48, 52, 50])
	loot(m, [109, 37, 114, 50, 87, 57])
	m.place["focus"] = at(97, 46) * T

# ------------------------------------------------- the hill: a road winds up it

static func knoll_land(m: Dictionary):
	country(m, [9, 14, 19, 90], 6.0)
	for i in range(Gen.W * Gen.H):
		m.lv[i] = clampi(m.lv[i], 1, 5)
	disc(70, 47, 54, 38, 3.0, flat(m, 1))
	disc(70, 45, 40, 27, 2.4, flat(m, 2))
	disc(71, 43, 29, 19, 2.0, flat(m, 3))
	disc(72, 41, 19, 12, 1.4, flat(m, 4))
	down(m, 26, 76, 1)
	ridge(m)

static func knoll_town(m: Dictionary, _site: Dictionary):
	way(m, [33, 76, 48, 76, 64, 74, 82, 73, 98, 66, 104, 54, 100, 42, 95, 36, 90, 32, 80, 27.5, 66, 27, 54, 32, 48, 42, 52, 52, 62, 57, 72, 56, 76, 51, 74, 45], 1.4)
	rampart(m, "vx_ter_scrapwall", ring(72, 41.6, 18, 11, -0.2, PI + 0.2), 34.0)
	rampart(m, "vx_ter_scrapwall", ring(71, 44, 27.5, 17.6, 0.15, PI * 0.95), 34.0, 0.16)
	under(m, "vx_wd_scrapgate", 75.5, 52.4, 54.0)
	worn(m, [72, 41, 7, 80, 43, 5, 62, 43, 4, 57, 48, 4, 92, 50, 4, 101, 51, 4])
	set_at(m, "vx_rust_outpost", 72, 36.5, Vector2(100, 60))
	set_at(m, "vx_wd_tower", 59, 40, Vector2(40, 34))
	set_at(m, "vx_wd_tower", 86, 39, Vector2(40, 34))
	set_at(m, "vx_wd_tower", 97, 60, Vector2(40, 34))
	some(m, ["vx_wd_tent", "vx_wd_tent_v2"], [64, 46, 82, 45, 92, 47, 56, 40, 87, 54], Vector2(56, 34))
	some(m, ["vx_ter_scrap_crate", "vx_int_clut_barrels"], [68, 43, 80, 38, 60, 54, 94, 42, 52, 46, 100, 58], CRATE, 1.0, true)
	some(m, ["vx_dw_tent_p"], [63, 38, 81, 34.5, 50, 38.5, 98, 47], Vector2(70, 34))
	set_at(m, "vx_cv_pir_haul", 60, 69, Vector2(150, 60))
	some(m, ["vx_dw_sled", "vx_ter_tanks"], [80, 48, 85, 41, 66, 58.5], Vector2(56, 24), 1.0, true)
	fires(m, [77, 42, 57, 49, 102, 50])
	m.camp = room(m, 72, 44, 40, 26)
	people(m, [70, 45], [66, 41, 80, 42, 54, 44, 66, 54, 92, 52, 100, 46, 78, 70])
	loot(m, [66, 34.5, 89, 44, 51, 36])
	m.place["focus"] = at(72, 44) * T

# --------------------------------------- the ribs: tents under an old ship's bones

static func ribs_land(m: Dictionary):
	country(m, [9, 14, 20, 100], 8.0)
	least(m, 2)
	disc(68, 50, 52, 30, 3.0, flat(m, 2))
	disc(70, 47, 34, 17, 2.4, flat(m, 1))
	down(m, 24, 76, 2)
	ridge(m)

static func ribs_town(m: Dictionary, _site: Dictionary):
	way(m, [32, 72, 39, 65, 42, 57, 48, 52, 56, 55, 70, 56.5, 84, 55, 92, 48], 1.4)
	way(m, [84, 55, 90, 62, 98, 68, 90, 76, 70, 78], 1.2)
	way(m, [60, 55, 57, 46, 60, 38, 70, 37.5, 82, 38, 92, 47], 1.2)
	big(m, "vx_ww_old", 73, 46.5, 0.0, 1.45)
	for i in range(12):                      # each rib down to where you can duck under it; a way through amidships
		var x := (-90.0 + i * 16.6) * 1.5 * 1.45
		var r := 40.0 * sin(PI * (i + 1.2) / 13.6) + 16.0
		if i in [4, 8]:
			continue
		m.solids.append(Rect2(at(73, 46.5) * T + Vector2(-x if flip else x, 0) - Vector2(7, r), Vector2(14, r * 2.0)))
	worn(m, [62, 55, 5, 80, 56, 5, 88, 44, 5, 56, 42, 4, 70, 37.5, 5])
	set_at(m, "vx_rust_outpost", 70, 34, Vector2(100, 60))
	tents(m, [58, 35, 82, 34.5, 52, 45, 95, 42, 64, 60, 88, 59])
	some(m, ["vx_dw_tent_p"], [77, 60, 48, 58], Vector2(70, 34))
	towers(m, [46, 47, 100, 49])
	set_at(m, "vx_cv_pir_haul", 84, 70, Vector2(150, 60))
	stuff(m, [55, 52, 72, 59, 92, 53, 86, 38, 61, 41, 78, 35, 47, 61, 95, 62])
	some(m, ["vx_dw_sled", "vx_st_barricade_0"], [66, 58.5, 44, 53, 96, 50.5], Vector2(56, 24), 1.0, true)
	fires(m, [58, 58, 82, 58.5, 88, 41])
	m.camp = room(m, 72, 47, 46, 26)
	people(m, [70, 38.5], [54, 48, 66, 54, 80, 54, 90, 45, 62, 38, 84, 39, 90, 65])
	loot(m, [76, 33.5, 50, 41, 98, 53])
	m.place["focus"] = at(72, 50) * T

# ------------------------------------------- the isle: one way over on boats

static func isle_land(m: Dictionary):
	country(m, [9, 13, 18, 100], 7.0)
	least(m, 2)
	disc(72, 48, 46, 31, 3.0, flat(m, 2))
	disc(72, 48, 41, 27, 3.0, flat(m, 1))
	disc(72, 47, 36, 23, 2.6, nat(m, WET))
	disc(73, 46, 20, 13, 2.2, nat(m, 0))
	disc(75, 42, 12, 7, 1.4, flat(m, 2))
	disc(102, 60, 5, 2.4, 1.0, nat(m, 0))
	disc(46, 34, 5, 2.2, 1.0, nat(m, 0))
	down(m, 21, 76, 2)
	ridge(m)

static func isle_town(m: Dictionary, _site: Dictionary):
	way(m, [28, 72, 32, 65, 32, 57, 34, 51], 1.4)
	span(m, "boats", [32, 51, 38, 49, 46, 51, 55, 48], 1)
	way(m, [55, 48, 62, 50, 70, 53, 76, 52, 78, 47, 78, 43], 1.5)
	way(m, [76, 52, 84, 54, 88, 48], 1.2)
	span(m, "rope", [80, 56, 82, 62, 80, 70, 82, 77], 1)
	way(m, [82, 77, 72, 81, 54, 80, 38, 77, 31, 75], 1.2)
	rampart(m, "vx_ter_scrapwall", ring(73, 46, 18, 11.4, 0.05, TAU - 0.05, 40), 34.0, 0.3)
	under(m, "vx_wd_scrapgate", 57, 49.6, 54.0)
	worn(m, [64, 47, 5, 84, 49, 5, 74, 41, 6])
	set_at(m, "vx_rust_outpost", 75, 38, Vector2(100, 60))
	towers(m, [59, 42, 88, 42, 77, 57])
	tents(m, [66, 42, 85, 45, 64, 53, 90, 51])
	some(m, ["vx_dw_tent_p"], [70, 47.5], Vector2(70, 34))
	set_at(m, "vx_cd_barge", 58, 56, Vector2(90, 34))
	stuff(m, [61, 46, 80, 44, 74, 49, 83, 51.5, 70, 39, 67, 56, 36, 54, 82, 40])
	some(m, ["vx_dw_sled", "vx_ter_tanks"], [72, 56, 87, 55], Vector2(56, 24), 1.0, true)
	fires(m, [68, 50.5, 83, 47])
	m.camp = room(m, 73, 46, 40, 26)
	people(m, [75, 41.5], [62, 48, 70, 44, 80, 50, 86, 48, 74, 54.5, 36, 52, 76, 79])
	loot(m, [81, 38, 65, 57, 102, 60])
	m.place["focus"] = at(73, 47) * T

# ------------------------------------- the ring: land haulers drawn up in a circle

static func haulers_land(m: Dictionary):
	country(m, [9, 14, 20, 84], 8.0)
	least(m, 1)
	disc(70, 48, 50, 30, 3.0, flat(m, 2))
	disc(112, 30, 13, 8, 2.0, flat(m, 3))
	disc(28, 36, 12, 7, 2.0, flat(m, 3))
	down(m, 24, 78, 2)
	ridge(m)

static func haulers_town(m: Dictionary, _site: Dictionary):
	for e in [[33, 78, 44, 72, 50, 62, 54, 54, 60, 49, 70, 48], [70, 48, 80, 46, 88, 42, 98, 36, 110, 32], [40, 82, 60, 80, 84, 78, 104, 66, 96, 52, 84, 47]]:
		way(m, e, 1.3)
	worn(m, [70, 48, 10, 62, 45, 5, 80, 50, 6, 70, 41, 5])
	bigs(m, ["vx_wm_crawler_0", "vx_wm_crawler_1"], [57, 38.5, -0.42, 70, 34.5, 0.0, 83, 37.5, 0.36, 90, 54, -0.62, 78, 60, -0.12, 62, 60.5, 0.2, 49, 47, -1.25], 1.12)
	rampart(m, "vx_ter_scrapwall", [92, 46, 93, 50], 34.0)
	some(m, ["vx_dw_tent_p"], [60, 44, 80, 42.5, 72, 54.5], Vector2(70, 34))
	tents(m, [66, 41, 58, 54, 85, 49, 102, 62, 106, 60])
	fires(m, [70, 47, 98, 63])
	set_at(m, "vx_int_clut_barrels", 67, 50, CRATE, 1.0, 0.0, true)
	stuff(m, [63, 49, 76, 45, 66, 55, 82, 53, 55, 45, 75, 40, 90, 40, 48, 66])
	some(m, ["vx_dw_sled", "vx_st_barricade_0"], [74, 50.5, 57, 49.5, 88, 47], Vector2(56, 24), 1.0, true)
	towers(m, [108, 28, 30, 34])
	m.camp = room(m, 70, 47, 44, 28)
	people(m, [71, 43.5], [62, 47, 78, 48, 68, 53, 56, 52, 86, 44, 50, 62, 98, 60])
	loot(m, [76, 38, 60, 56.5, 111, 30])
	m.place["focus"] = at(70, 48) * T

# ------------------------------- the gulch: a dead-end canyon, watched from its rim

static func gulch_land(m: Dictionary):
	country(m, [10, 100], 5.0)
	least(m, 4, 4)
	disc(82, 41, 31, 20, 2.0, flat(m, 3))
	disc(82, 42, 26, 15.5, 1.8, flat(m, 2))
	var run := [12, 80, 26, 77, 40, 70, 50, 62, 62, 54, 74, 46]
	band(run, 9.5, flat(m, 3), 1.6)
	band(run, 7.0, flat(m, 2), 1.4)
	band(run, 5.0, flat(m, 1), 1.0)
	disc(82, 43, 21, 11.5, 1.6, flat(m, 1))
	disc(20, 78, 15, 11, 1.6, flat(m, 1))
	down(m, 20, 78, 1)
	ridge(m)

static func gulch_town(m: Dictionary, _site: Dictionary):
	way(m, [28, 76, 40, 70, 50, 62, 62, 54, 72, 47, 82, 45, 94, 44, 102, 45, 108, 50, 106, 58, 96, 62, 82, 64, 70, 68, 60, 74], 1.4)
	way(m, [82, 45, 82, 36, 80, 28], 1.3)
	span(m, "rope", [39, 59, 44, 66, 50, 74, 56, 77], 4)
	way(m, [60, 74, 56, 77], 1.2)
	under(m, "vx_wd_scrapgate", 61, 55.6, 54.0)
	worn(m, [76, 45, 6, 90, 42, 6, 84, 49, 5, 80, 28, 5])
	set_at(m, "vx_rust_outpost", 90, 36.5, Vector2(100, 60))
	tents(m, [70, 40, 76, 38, 96, 49, 88, 50, 98, 38])
	some(m, ["vx_dw_tent_p"], [78, 50.5, 72, 51.5], Vector2(70, 34))
	towers(m, [57, 66, 76, 28, 98, 60])
	big(m, "vx_wm_crawler_1", 36, 74.6, -0.35)
	stuff(m, [66, 50, 80, 41, 86, 41, 92, 47, 74, 43, 98, 42, 46, 67, 84, 28])
	some(m, ["vx_st_barricade_0", "vx_dw_sled"], [58, 58.5, 68, 46, 88, 46.5], Vector2(56, 24), 1.0, true)
	fires(m, [80, 47, 94, 40.5])
	m.camp = room(m, 82, 43, 40, 24)
	people(m, [87, 40], [70, 45, 78, 42, 94, 45, 82, 51, 56, 58, 80, 30, 92, 61])
	loot(m, [101, 41, 74, 26.5, 66, 42.5])
	m.place["focus"] = at(82, 44) * T

# ------------------------------------------ the stilts: huts and walks over the wet

static func stilts_land(m: Dictionary):
	country(m, [9, 13, 18, 100], 7.0)
	least(m, 2)
	disc(74, 46, 52, 32, 3.4, flat(m, 2))
	disc(74, 46, 46, 27, 3.4, flat(m, 1))
	disc(75, 46, 42, 23, 3.0, nat(m, WET))
	for e in [[72, 45, 8, 4], [94, 34, 6, 3], [54, 56, 6, 3], [100, 56, 6, 3], [52, 36, 5, 2.4], [80, 62, 5, 2.4]]:
		disc(e[0], e[1], e[2], e[3], 1.2, nat(m, 0))
	down(m, 22, 78, 2)
	ridge(m)

static func stilts_town(m: Dictionary, _site: Dictionary):
	way(m, [30, 74, 36, 68, 38, 62, 38, 56], 1.4)
	span(m, "pier", [36, 56, 46, 55, 54, 55, 62, 49, 70, 45.5], 1)
	span(m, "pier", [74, 45.5, 82, 42, 90, 36, 95, 34], 1)
	span(m, "pier", [76, 47, 86, 50, 94, 55, 100, 56, 110, 58, 118, 62], 1)
	span(m, "pier", [72, 48, 76, 54, 80, 62, 80, 70, 82, 76], 1)
	way(m, [82, 74, 70, 79, 52, 80, 34, 78], 1.2)
	bigs(m, ["vx_wm_stilt_0", "vx_wm_stilt_1"], [48, 50, 0.0, 61, 43, 0.0, 85, 36, 0.0, 88, 45, 0.0, 70, 55.5, 0.0, 88, 58, 0.0, 104, 51, 0.0], 1.25)
	set_at(m, "vx_rust_outpost", 72, 41.5, Vector2(100, 60))
	towers(m, [94, 31.5, 54, 58.5])
	tents(m, [101, 58.5, 80, 64.5])
	stuff(m, [68, 47, 77, 44, 52, 54, 96, 36, 98, 54, 82, 61, 40, 64, 52, 35])
	some(m, ["vx_dw_sled", "vx_st_barricade_0"], [76, 48.5, 66, 43.5], Vector2(56, 24), 1.0, true)
	fires(m, [67, 45, 103, 57])
	lamps(m, [46, 55, 62, 49, 86, 39, 90, 53, 78, 58])
	m.camp = room(m, 76, 47, 54, 28)
	people(m, [73, 46.5], [54, 56, 64, 48, 84, 41, 92, 35, 90, 53, 100, 57, 78, 60])
	loot(m, [98, 33, 51, 37, 77, 63])
	m.place["focus"] = at(74, 47) * T
