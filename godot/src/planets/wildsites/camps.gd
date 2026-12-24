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
