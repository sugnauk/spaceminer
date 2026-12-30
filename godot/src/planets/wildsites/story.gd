extends "res://src/planets/wildsites/wrecks.gd"
## The hand-placed sites, most of them out of a story: one plan each, named after
## its site (wild_plans.gd OWN) and never used for another. What a story leaves
## behind changes some of them: m.after, from wild_plans.gd as_left().

static func ship(m: Dictionary, model: String, x: float, y: float, ang: float, solid: Vector2, sc := 2.2):
	m.marks.append({"model": model, "p": at(x, y) * T, "a": ang, "sc": sc, "z": 5.0})
	var u := Vector2.from_angle(ang)
	for i in range(3):
		m.solids.append(Rect2(at(x, y) * T + u * (i - 1) * solid.x / 3.0, Vector2.ZERO).grow(solid.y * 0.5))
	m.bare.append(Rect2i(Vector2i(at(x, y)) - Vector2i(8, 7), Vector2i(17, 14)))

static func boulders(m: Dictionary, a: Array, sc := 1.7):
	var st: String = {"sand": "_sand", "ash": "_ash", "snow": "_snow"}.get(str(m.get("style", "")), "")
	some(m, ["vx_ter_boulder_0" + st, "vx_ter_boulder_1" + st], a, Vector2(34, 22), sc, true)

static func homes_at(m: Dictionary, a: Array):
	for i in range(a.size() / 3):
		set_at(m, "vx_st_home_%s" % str(a[i * 3 + 2]), a[i * 3], a[i * 3 + 1], Vector2(98, 56), 1.15)
		lamps(m, [a[i * 3], a[i * 3 + 1] + 2.2])

static func turbines(m: Dictionary, a: Array):
	for i in range(a.size() / 2):
		mark(m, "vx_st_turbine", fx(a[i * 2]), a[i * 2 + 1], Vector2(26, 22), 1.2, {"n": 6, "fps": 7.0, "ph": i * 2})

## A stock fence: posts and three wires; `down` is where it lies flat (from, to; tiles along it).
static func fence(m: Dictionary, a: Array, down := []):
	var cut := Bridges._cut(curve(P(F(a))), 48.0)
	for i in range(cut.size()):
		var flat_ := false
		for d in down:
			flat_ = flat_ or (i >= d[0] and i <= d[1])
		m.props.append(["vx_hv_fence_x" if flat_ else "vx_hv_fence", cut[i], i * 1.7 if flat_ else 0.0, 1.0, 0, Vector2.ZERO])
		m.bare.append(Rect2i(Gen.tile_of(cut[i]) - Vector2i.ONE, Vector2i(3, 3)))

# ---------------------------- Redcut Camp: benches cut into the red terraces, a road up them

static func redcut_land(m: Dictionary):
	country(m, [11, 25, 40, 56, 73], 4.0, 0.10)
	for e in [[84, 65, 16, 5, 1], [46, 49, 17, 5.5, 2], [84, 33, 17, 5.5, 3], [60, 19, 16, 5, 4]]:
		disc(e[0], e[1], e[2], e[3], 1.4, flat(m, e[4]))
	down(m, 20, 80, 0)
	ridge(m)

static func redcut_town(m: Dictionary, _site: Dictionary):
	way(m, [29, 80, 46, 81, 62, 80, 74, 77, 80, 70, 84, 65, 94, 63, 74, 62, 60, 61, 50, 57, 46, 50, 34, 49, 58, 48, 70, 46, 80, 41, 84, 34, 97, 33, 72, 32, 62, 29, 58, 21, 48, 20, 72, 20], 1.4)
	worn(m, [84, 65, 7, 46, 50, 7, 86, 34, 7, 60, 20, 7])
	mouth(m, 92, 59.6, 0.85)
	mouth(m, 40, 44.0, 0.85)
	mouth(m, 78, 28.4, 0.85)
	set_at(m, "vx_rust_outpost", 60, 16.5, Vector2(100, 60))
	rampart(m, "vx_ter_scrapwall", [70, 69.5, 78, 70.5, 88, 70, 98, 68], 34.0, 0.1)
	rampart(m, "vx_ter_scrapwall", [32, 54, 42, 55, 52, 54.5, 62, 53], 34.0, 0.1)
	rampart(m, "vx_ter_scrapwall", [70, 38, 80, 39, 90, 38.5, 100, 37], 34.0, 0.1)
	under(m, "vx_wd_scrapgate", 80, 70.6, 54.0)
	for e in [[70, 66], [98, 65], [60, 50.5], [32, 47.5], [70, 35], [98, 31], [48, 17], [72, 17.5]]:
		set_at(m, "vx_hs_turret", e[0], e[1], Vector2(40, 34), 1.2, 0.0, true)
	tents(m, [77, 64, 98, 61.5, 38, 52, 54, 52, 92, 36, 76, 36, 52, 22])
	some(m, ["vx_dw_tent_p"], [86, 61.5, 48, 46.5, 88, 30.5], Vector2(70, 34))
	towers(m, [104, 63, 27, 51, 104, 32])
	set_at(m, "vx_cv_pir_haul", 54, 76, Vector2(150, 60))
	stuff(m, [88, 67, 80, 62, 43, 53, 56, 47, 82, 36, 95, 36, 66, 21, 55, 17, 65, 65, 36, 46])
	some(m, ["vx_dw_sled", "vx_ter_tanks", "vx_st_barricade_0"], [74, 67, 50, 53, 79, 34, 42, 47], Vector2(56, 24), 1.0, true)
	fires(m, [88, 64, 44, 51, 84, 36.5, 55, 20.5])
	m.camp = room(m, 62, 48, 60, 40)
	people(m, [60, 21], [82, 66, 92, 65, 50, 50, 38, 49, 80, 33, 92, 33, 68, 20])
	loot(m, [66, 17, 94, 61, 35, 52, 98, 35])
	m.place["focus"] = at(66, 42) * T

# --------------------- Hollow Fall: her bow on the hill she struck, the rest down in the hollow

static func hollow_fall_land(m: Dictionary):
	country(m, [9, 14, 20, 100], 8.0)
	least(m, 2)
	disc(48, 36, 27, 17, 2.4, flat(m, 3))
	disc(46, 34, 17, 10, 1.6, flat(m, 4))
	disc(110, 66, 15, 9, 2.0, flat(m, 3))
	disc(84, 48, 26, 15, 2.6, flat(m, 1))
	band([112, 24, 100, 32, 90, 42, 88, 54, 78, 64, 76, 78, 82, 98], 2.4, wet(m, 1), 1.0)
	band([76, 62, 74, 78, 80, 98], 5.0, func(i): if m.nat_pre[i] != WET: m.lv[i] = 1, 1.0)
	down(m, 28, 78, 2)
	ridge(m)

static func hollow_fall_town(m: Dictionary, _site: Dictionary):
	band([114, 58, 104, 55, 94, 50, 84, 45, 72, 41, 60, 37, 48, 34], 3.6, surf(m, Gen.SURF_SCORCH), 1.6)
	big(m, "vx_ww_haul_bow", 47, 33, 0.26, 1.45)
	big(m, "vx_ww_haul_mid", 74, 42, 0.5, 1.45)
	big(m, "vx_ww_haul_stern", 98, 50, 0.2, 1.45)
	way(m, [36, 74, 44, 68, 52, 60, 62, 55, 72, 52, 80, 53], 1.3)
	span(m, "timber", [80, 53, 86, 54, 93, 56, 98, 58], 1)
	way(m, [98, 58, 106, 62, 112, 66], 1.2)
	way(m, [52, 60, 36, 52, 26, 42, 30, 32, 40, 29, 50, 28], 1.2)
	some(m, ["vx_wd_frame", "vx_wd_frame_v2"], [61, 35, 86, 40], Vector2(76, 20))
	set_at(m, "vx_wd_fin", 90, 45, Vector2(50, 20))
	for e in [[58, 43], [66, 34], [66, 48], [82, 37], [106, 46], [108, 60], [38, 40]]:      # the trees she took with her
		set_at(m, "vx_wd_log", e[0], e[1], Vector2(84, 22), 1.0, 0.3, true)
	debris(m, [56, 32, 64, 41, 68, 46, 80, 47, 86, 46, 92, 42, 104, 52, 90, 57, 58, 38, 38, 35, 76, 36])
	big(m, "vx_ww_box_0", 82, 57, 0.4, 1.1)
	big(m, "vx_ww_box_1", 66, 52, -0.3, 1.1)
	set_at(m, "vx_wd_tent", 64, 59, Vector2(56, 34))
	fires(m, [69, 57.5])
	parts(m, [40, 38.5, 54, 37.5, 69, 46.5, 92, 54, 104, 47])
	crew(m, [66, 57, 72, 59, 60, 58])
	m.smoke = [at(48, 31) * T, at(76, 40) * T, at(99, 47) * T]
	m.wreck = {"p": at(74, 47) * T, "a": 0.0}
	m.crash = room(m, 74, 46, 50, 26)
	people(m, [77, 50], [58, 47, 48, 39, 84, 50, 102, 58, 34, 44])
	loot(m, [50, 28.5, 110, 64])
	m.place["focus"] = at(72, 46) * T

# ------------------------------ Glassfield: three craters run together, crystal in their floors

static func glassfield_land(m: Dictionary):
	country(m, [8, 12, 100], 5.0)
	least(m, 2, 3)
	disc(66, 50, 62, 40, 3.0, flat(m, 2))
	for e in [[94, 64, 19, 13, 3], [94, 64, 14.5, 9.5, 1], [98, 34, 21, 14.5, 3], [98, 34, 16.5, 11, 1], [55, 42, 33, 22.5, 3], [55, 42, 28, 18.5, 1]]:
		disc(e[0], e[1], e[2], e[3], 1.3, flat(m, e[4]))
	band([72, 42, 88, 38], 4.0, flat(m, 1), 0.8)          # where the walls between them fell
	band([68, 52, 86, 60], 4.0, flat(m, 1), 0.8)
	disc(54, 41, 9, 5.6, 1.4, flat(m, 2))
	disc(53, 40, 4.6, 2.8, 1.0, flat(m, 3))
	for e in [[55, 42, 27, 17.5], [98, 34, 16, 10.5], [94, 64, 14, 9]]:
		disc(e[0], e[1], e[2], e[3], 1.3, func(i): if m.lv[i] == 1: surf(m, Gen.SURF_FIELD).call(i))
	down(m, 24, 80, 2)
	ridge(m)

static func glassfield_town(m: Dictionary, site: Dictionary):
	way(m, [32, 77, 40, 73, 46, 66, 48, 58, 50, 52, 62, 51, 72, 53, 84, 59, 94, 63], 1.3)
	way(m, [62, 51, 72, 45, 82, 40, 94, 36], 1.3)
	for i in range(10):                      # shards thrown out along the rays of the blow
		var q := Vector2.from_angle(i * TAU / 10.0 + 0.2)
		var r := Vector2(13.0 + i % 3 * 4.0, 8.4 + i % 3 * 2.4)
		set_at(m, "vx_wd_spire_glass" + ("_v2" if i % 2 else ""), 55 + q.x * r.x, 42 + q.y * r.y, Vector2(34, 24), 1.0 + i % 3 * 0.25, 0.0, true)
	some(m, ["vx_wd_spire_glass", "vx_wd_spire_glass_v2"], [54, 39.4, 98, 28, 107, 35, 90, 31, 100, 61, 86, 66, 97, 69], Vector2(34, 24), 1.45, true)
	arches(m, [79, 41.4], 1.3)
	set_at(m, "vx_struct_beacon", 36, 66, Vector2(26, 26))
	lamps(m, [36, 66, 74, 62, 54, 42])
	big(m, "vx_wm_crawler_1", 74, 66, -0.2, 1.1)          # the claim jumpers', parked on the rim
	set_at(m, "vx_dw_tent_p", 66, 68, Vector2(70, 34))
	set_at(m, "vx_wd_tent_v2", 72, 72, Vector2(56, 34))
	some(m, ["vx_wd_rig"], [66, 44, 100, 38.5], Vector2(56, 46))
	some(m, ["vx_wd_heap"], [70, 48.5, 92, 40], Vector2(52, 34))
	stuff(m, [68, 71, 80, 63, 58, 53, 88, 57, 88, 41, 42, 52, 104, 41])
	boulders(m, [30, 46, 60, 26, 82, 30, 114, 48, 110, 62, 44, 62])
	seams(m, site, [40, 36, 46, 32, 56, 29.5, 66, 33, 74, 38, 70, 50, 62, 56, 50, 56, 40, 50, 34, 43, 62, 38, 46, 46, 88, 35, 94, 28, 104, 29, 109, 38, 98, 42, 92, 60, 101, 65, 90, 68, 98, 57])
	m.field = room(m, 72, 46, 80, 40)
	people(m, [64, 47], [76, 62, 70, 69.5, 94, 38, 90, 63, 48, 38])
	loot(m, [106, 31, 80, 68, 37, 40])
	m.place["focus"] = at(66, 46) * T

# ------------------------------- Choir Fall: twenty years in the jungle, trees up through her

static func choir_fall_land(m: Dictionary):
	country(m, [9, 14, 20, 100], 7.0)
	least(m, 2)
	disc(56, 44, 45, 26, 3.0, flat(m, 1))
	disc(28, 66, 15, 9, 2.0, flat(m, 3))
	band([4, 24, 18, 30, 30, 38, 44, 48, 58, 52, 68, 62, 66, 78, 70, 98], 2.8, wet(m, 1), 1.4)
	disc(54, 49, 14, 6.4, 1.8, wet(m, 1))
	disc(68, 72, 9, 14, 1.8, func(i): if m.nat_pre[i] != WET: m.lv[i] = mini(m.lv[i], 1))
	down(m, 108, 78, 2)
	ridge(m)

static func choir_fall_town(m: Dictionary, _site: Dictionary):
	big(m, "vx_wy_choir_0", 40, 38, -0.2, 1.4)
	big(m, "vx_wy_choir_1", 69, 37, 0.24, 1.4)
	way(m, [95, 75, 88, 70, 86, 61, 82, 54, 74, 50, 66, 47], 1.2)
	way(m, [82, 54, 92, 46, 90, 36, 82, 29, 70, 26, 56, 28, 44, 28], 1.0)
	span(m, "rope", [76, 66, 71, 66, 65, 65, 59, 64], 1)
	way(m, [86, 63, 80, 66, 76, 66], 1.0)
	way(m, [59, 64, 48, 62, 38, 56, 32, 48], 1.0)
	some(m, ["vx_fl_jungle", "vx_fl_bamboo"], [54, 36, 56, 41, 52, 32, 30, 32, 86, 42, 81, 33, 60, 30, 48, 44], Vector2(20, 14), 1.25)
	some(m, ["vx_wd_log"], [52, 57, 34, 52, 92, 56, 62, 26], Vector2(84, 22), 1.0, true)
	set_at(m, "vx_wd_fin", 55, 48.5, Vector2(50, 20), 1.2)
	set_at(m, "vx_wd_frame", 57, 45, Vector2(76, 20))
	debris(m, [50, 46, 62, 44, 26, 42, 84, 47, 46, 32, 78, 28, 36, 46])
	set_at(m, "vx_dw_tent_c", 90, 52, Vector2(70, 34))      # Dagny Brack's crew
	some(m, ["vx_wd_tent"], [97, 49], Vector2(56, 34))
	some(m, ["vx_dw_sled", "vx_int_crates", "vx_ter_scrap_crate"], [84, 50, 95, 54, 88, 48], Vector2(40, 24), 1.0, true)
	fires(m, [93, 51.6])
	parts(m, [36, 43.5, 47, 42, 62, 43.5, 76, 43.5, 57, 36])
	crew(m, [90, 55, 94, 54, 87, 53.5])
	m.wreck = {"p": at(56, 40) * T, "a": 0.0}
	m.crash = room(m, 58, 42, 56, 26)
	people(m, [60, 46], [44, 45, 74, 47, 58, 32, 40, 54, 80, 58])
	loot(m, [44, 26.5, 30, 45])
	m.place["focus"] = at(64, 45) * T

# ------------------------ Jackdaw Landing: a black shelf between two rivers of lava, ships on it

static func jackdaw_landing_land(m: Dictionary):
	country(m, [9, 14, 20, 100], 6.0)
	least(m, 2)
	disc(66, 46, 54, 30, 3.0, flat(m, 2))
	var top := [2, 40, 16, 34, 32, 26, 50, 24, 68, 21, 86, 24, 102, 32, 114, 44, 126, 50]
	var low := [30, 28, 28, 40, 34, 52, 46, 62, 62, 66, 80, 66, 98, 62, 110, 52, 114, 44]
	for r in [top, low]:
		band(r, 5.4, flat(m, 1), 1.0)
		band(r, 3.0, wet(m, 1), 1.0)
	disc(70, 44, 31, 13.5, 1.6, func(i): if m.nat_pre[i] != WET: flat(m, 2).call(i))
	disc(88, 38, 12, 6.4, 1.2, func(i): if m.nat_pre[i] != WET: flat(m, 3).call(i))
	down(m, 24, 80, 2)
	ridge(m)

static func jackdaw_landing_town(m: Dictionary, _site: Dictionary):
	way(m, [33, 77, 44, 76, 54, 74, 60, 73], 1.3)
	span(m, "iron", [58, 73, 60, 70, 62, 65, 63, 58], 2)
	way(m, [63, 58, 64, 52, 74, 50, 84, 48, 88, 42, 90, 38], 1.5)
	way(m, [64, 52, 54, 48, 46, 42], 1.4)
	span(m, "iron", [92, 53, 96, 58, 100, 65, 103, 71], 2)
	way(m, [84, 48, 92, 52], 1.2)
	way(m, [103, 71, 96, 77, 80, 80, 62, 77, 44, 78], 1.1)
	disc(53, 41, 10, 6.4, 1.2, surf(m, Gen.SURF_SCORCH))    # burnt by every ship that sat here
	disc(75, 43, 9, 6.0, 1.2, surf(m, Gen.SURF_SCORCH))
	ship(m, "vx_pirate_flenser", 53, 40.5, 0.32, Vector2(250, 84))
	ship(m, "vx_pirate_gaff", 75, 42.5, PI - 0.36, Vector2(240, 84))
	for e in [[44, 46.5], [62, 46.5], [62, 36], [84, 45], [66, 48.5], [45, 35.5]]:
		set_at(m, "vx_ter_lamp", e[0], e[1], Vector2(6, 6))
		lamps(m, [e[0], e[1]])
	set_at(m, "vx_rust_outpost", 90, 35, Vector2(100, 60))
	towers(m, [58, 55, 98, 41, 98, 50])
	tents(m, [80, 36, 96, 37])
	some(m, ["vx_dw_tent_p"], [70, 54, 82, 53], Vector2(70, 34))
	some(m, ["vx_int_crates", "vx_ter_scrap_crate", "vx_int_cargo_box", "vx_int_clut_barrels"], [63, 42.5, 65, 40.5, 65.5, 43, 63.5, 39, 60, 50, 76, 53, 87, 51, 52, 50, 80, 40, 94, 47], CRATE, 1.0, true)
	some(m, ["vx_int_fuel_cart", "vx_dw_sled", "vx_ter_tanks"], [56, 48, 70, 49, 86, 45], Vector2(44, 22), 1.0, true)
	some(m, ["vx_wd_fumarole"], [38, 30, 106, 45, 74, 70, 40, 60, 90, 20], Vector2(40, 30), 1.3)
	fires(m, [75, 56, 92, 41])
	m.camp = room(m, 72, 45, 54, 24)
	people(m, [88, 40.5], [60, 53, 66, 45, 58, 46.5, 80, 49, 92, 49, 72, 36, 94, 43])
	loot(m, [94, 34, 67, 38, 45, 38])
	m.place["focus"] = at(72, 46) * T

# -------------------- Quittance: other people's farmhouses, stood in rows under Shaw's own mesa

static func quittance_land(m: Dictionary):
	country(m, [10, 100], 5.0)
	least(m, 1, 1)
	disc(60, 12, 80, 9, 3.0, flat(m, 2))
	for e in [[86, 30, 27, 13, 2], [88, 28, 22, 10, 3], [30, 34, 17, 10, 2], [28, 32, 11, 6.4, 3], [114, 66, 12, 8, 2], [115, 65, 7, 4.6, 3]]:
		disc(e[0], e[1], e[2], e[3], 1.4, flat(m, e[4]))
	down(m, 22, 78, 1)
	ridge(m)

static func quittance_town(m: Dictionary, _site: Dictionary):
	way(m, [31, 76, 42, 72, 52, 66, 60, 58, 70, 54, 84, 52, 98, 50, 108, 44, 109, 35, 102, 30, 92, 29], 1.6)
	way(m, [60, 58, 56, 48, 58, 38, 60, 30], 1.4)
	way(m, [70, 54, 76, 62, 88, 65, 98, 62, 98, 50], 1.4)
	set_at(m, "vx_st_hall_c", 88, 25, Vector2(196, 78))       # Shaw's, with the best of it round him
	for s in [-1.0, 1.0]:
		set_at(m, "vx_st_hall_w" if s < 0.0 else "vx_st_hall_e", 88, 25, Vector2.ZERO)
		m.props[-1][1].x += s * 73.0
	homes_at(m, [66, 47, 0, 76, 47, 2, 86, 46, 1, 52, 42, 1, 50, 53, 2, 80, 58, 0, 90, 58.5, 1, 66, 63, "1_burnt"])
	set_at(m, "vx_hs_garage", 66, 38, Vector2(220, 60))
	some(m, ["vx_hs_silo"], [77, 38.5, 81, 38.5, 98, 25], Vector2(50, 44), 1.3)
	some(m, ["vx_dec_greenhouse"], [44, 46, 44, 51], Vector2(60, 46), 1.2)
	some(m, ["vx_st_beds"], [66, 70, 74, 70, 82, 71, 70, 75, 79, 76], Vector2(74, 40))
	set_at(m, "vx_st_tank", 104, 55, Vector2(56, 34))
	set_at(m, "vx_st_well", 71, 58.5, Vector2(34, 26))
	set_at(m, "vx_st_line", 58, 50.5, Vector2(66, 10))
	some(m, ["vx_st_cart"], [94, 54, 60, 42], Vector2(70, 34), 1.0, true)
	turbines(m, [104, 27, 72, 27, 28, 31])
	rampart(m, "vx_ter_scrapwall", [44, 60, 50, 62, 58, 65, 60, 72, 66, 79, 78, 80, 90, 76, 100, 69, 106, 60, 108, 52], 34.0, 0.12)
	under(m, "vx_wd_scrapgate", 55, 63.2, 54.0)
	towers(m, [49, 58, 106, 48, 70, 32])
	set_at(m, "vx_cv_pir_haul", 90, 70, Vector2(150, 60))     # the next farm, not unloaded yet
	stuff(m, [62, 53, 82, 50, 92, 49, 56, 57, 74, 65, 95, 65, 84, 32, 96, 31, 78, 29])
	fires(m, [75, 58, 91, 32.5])
	m.camp = room(m, 76, 46, 56, 40)
	people(m, [88, 31], [62, 56, 74, 52, 90, 53, 84, 63, 58, 44, 80, 31, 97, 28, 104, 40])
	loot(m, [101, 27, 47, 49, 86, 73, 28, 34])
	m.place["focus"] = at(76, 46) * T

# --------------------------- Cold Shaft: a mine head on the ice, left with everything standing

static func cold_shaft_land(m: Dictionary):
	country(m, [10, 17, 26, 100], 7.0)
	least(m, 2, 4)
	disc(70, 50, 52, 28, 3.0, flat(m, 2))
	disc(56, 40, 17, 10, 1.6, flat(m, 3))
	for e in [[96, 34, 7, 4.6], [106, 42, 6, 4], [102, 26, 5.4, 3.6], [88, 26, 5, 3.2]]:       # where they blasted
		disc(e[0], e[1], e[2] + 2.0, e[3] + 1.6, 1.4, flat(m, 2))
		disc(e[0], e[1], e[2], e[3], 1.0, flat(m, 1))
	band([2, 64, 20, 58, 34, 62, 44, 70, 42, 84, 46, 98], 2.8, wet(m, 1), 1.0)
	band([2, 64, 20, 58, 34, 62, 44, 70, 42, 84, 46, 98], 4.4, func(i): if m.nat_pre[i] != WET: m.lv[i] = 1, 1.0)
	down(m, 102, 78, 2)
	ridge(m)

static func cold_shaft_town(m: Dictionary, _site: Dictionary):
	disc(56, 40, 13, 7, 1.4, surf(m, PLAZA))
	way(m, [93, 76, 86, 72, 80, 66, 76, 58, 68, 54, 60, 50, 57, 45], 1.7)
	way(m, [76, 58, 88, 54, 96, 48, 98, 41], 1.3)
	way(m, [60, 50, 46, 53, 34, 52, 24, 48], 1.3)
	big(m, "vx_wm_headframe", 56, 38.5, 0.0, 1.35)
	Bridges.track(m, "vx_ob_belt", F([62, 41, 68, 44, 74, 46, 80, 46]), {"from": 1.6, "to": 2.6, "sc": 1.0, "n": 1, "fps": 0.0})
	some(m, ["vx_wd_heap"], [84, 47, 88, 44.5, 84, 42.5], Vector2(52, 34), 1.5)
	some(m, ["vx_ter_hab"], [66, 58.5, 56, 56, 46, 57.5, 36, 56.5], Vector2(110, 44), 1.05)      # the crew's row
	set_at(m, "vx_hs_garage", 72, 50, Vector2(220, 60))
	set_at(m, "vx_hs_geo", 44, 40, Vector2(50, 40), 1.2)
	set_at(m, "vx_bd_tanks", 46, 46, Vector2(58, 30))
	big(m, "vx_wm_crawler_0", 86, 60, 0.34, 1.1)
	some(m, ["vx_wd_rig"], [96, 40, 102, 31], Vector2(56, 46))
	disc(96, 34, 5, 3, 1.0, surf(m, Gen.SURF_SCORCH))
	disc(106, 42, 4, 2.6, 1.0, surf(m, Gen.SURF_SCORCH))
	disc(102, 26, 3.6, 2.4, 1.0, surf(m, Gen.SURF_SCORCH))
	disc(88, 26, 3.4, 2.2, 1.0, surf(m, Gen.SURF_SCORCH))
	some(m, ["vx_ter_debris_1", "vx_ter_debris_0"], [94, 30, 108, 38, 98, 28, 90, 30, 104, 46], Vector2(38, 20), 1.0, true)
	some(m, ["vx_ter_lamp"], [63, 47, 72, 56, 82, 66, 52, 52, 40, 52, 92, 50], Vector2(6, 6))
	lamps(m, [56, 44, 72, 56])
	some(m, ["vx_wd_tent", "vx_wd_tent_v2"], [28, 45, 22, 52], Vector2(56, 34))
	stuff(m, [64, 44, 50, 44, 62, 53, 78, 52, 80, 62, 41, 53, 30, 51, 92, 44, 70, 62], ["vx_int_crates", "vx_int_clut_barrels", "vx_int_clut_pipes"])
	spires(m, [26, 36, 112, 54, 76, 30, 36, 72])
	m.camp = room(m, 62, 47, 60, 26)
	people(m, [62, 47], [48, 52, 74, 60, 84, 51, 30, 48, 97, 42.5, 58, 47])
	loot(m, [50, 38, 25, 53, 105, 34])
	m.place["focus"] = at(64, 47) * T

# ----------------------------- Stormbreak: turned over like a plate, the pines down round her

static func stormbreak_land(m: Dictionary):
	country(m, [9, 15, 23, 100], 8.0)
	least(m, 2)
	disc(62, 46, 40, 22, 3.0, flat(m, 2))
	disc(62, 45, 29, 14.5, 2.0, flat(m, 1))
	disc(100, 40, 15, 9, 1.8, flat(m, 3))
	disc(102, 38, 8, 4.8, 1.2, flat(m, 4))
	disc(24, 44, 15, 10, 2.0, flat(m, 3))
	down(m, 28, 80, 2)
	ridge(m)

static func stormbreak_town(m: Dictionary, _site: Dictionary):
	big(m, "vx_wy_hunter", 60, 42.5, 0.16, 1.9)
	band([88, 56, 78, 51, 70, 46], 2.6, surf(m, PATH), 1.8)      # it dragged her this far first
	for i in range(13):                          # every tree lies away from where it stood
		var q := Vector2.from_angle(i * TAU / 13.0 + 0.1)
		var r := Vector2(20.0 + i % 3 * 4.0, 12.5 + i % 2 * 3.0)
		if i in [3, 4]:                          # the way in
			continue
		set_at(m, "vx_wd_log", 61 + q.x * r.x, 45 + q.y * r.y, Vector2(60, 40), 1.1, wrapf(q.angle(), -PI * 0.5, PI * 0.5), true)
	way(m, [36, 76, 44, 70, 50, 62, 56, 56, 62, 53], 1.1)
	way(m, [74, 52, 84, 49, 92, 45, 98, 40, 102, 37], 1.0)
	set_at(m, "vx_struct_beacon", 102, 36.4, Vector2(26, 26), 1.2)
	lamps(m, [102, 36.4])
	m.marks.append({"p": at(102, 36.4) * T, "light": "#ff5a3c", "r": 190.0, "high": 70.0, "e": 1.2})
	set_at(m, "vx_wd_tent", 73, 47.5, Vector2(56, 34))
	some(m, ["vx_int_crates", "vx_dw_sled"], [69, 50, 77, 50], Vector2(40, 24), 1.0, true)
	fires(m, [72, 51])
	debris(m, [44, 43, 50, 49, 78, 40, 68, 36, 48, 36, 84, 53, 56, 51])
	big(m, "vx_ww_box_1", 52, 52.5, 0.3, 1.1)
	some(m, ["vx_an_woolback_d", "vx_wd_ribs"], [32, 42, 24, 40], Vector2(50, 26))      # the bait they put out
	set_at(m, "vx_gb_bait_meat", 28, 44, Vector2(40, 30))
	parts(m, [48, 46, 58, 49.5, 66, 49, 72, 42.5, 80, 43])
	crew(m, [70, 53.5, 75, 53, 66, 52.5])
	boulders(m, [38, 34, 84, 34, 40, 56, 88, 62, 108, 56])
	m.smoke = [at(50, 41) * T]
	m.wreck = {"p": at(62, 51) * T, "a": 0.0}
	m.crash = room(m, 62, 46, 44, 22)
	people(m, [64, 55], [46, 51, 80, 47, 54, 33, 96, 42, 43, 46])
	loot(m, [105, 39, 52, 34])
	m.place["focus"] = at(63, 47) * T

# ------------------------- The High Den: snowfields in steps, and the cave under the glacier

static func high_den_land(m: Dictionary):
	country(m, [13, 100], 3.0)
	least(m, 1, 5)
	for i in range(Gen.W * Gen.H):
		m.lv[i] = 5 if m.lv[i] == 5 else 1
	disc(64, 10, 80, 25, 3.0, func(i): if m.lv[i] < 5: m.lv[i] = 2)
	disc(66, 26, 48, 22, 2.6, func(i): if m.lv[i] < 5: m.lv[i] = 3)
	disc(68, 25, 30, 12.5, 1.6, func(i): m.lv[i] = 3)
	disc(68, 35, 15, 5.4, 1.4, nat(m, WET))                # melt from the glacier, frozen again
	disc(34, 66, 10, 5, 1.6, nat(m, WET))
	down(m, 96, 80, 1)
	ridge(m)

static func high_den_town(m: Dictionary, site: Dictionary):
	mouth(m, 68, 14.6, 1.9)
	for e in [[44, 1.2], [92, 1.2], [30, 1.0], [106, 1.0]]:      # ice hangs down the glacier's face
		var y := 9.0
		while int(m.lv[Gen.idx(int(fx(e[0])), int(y))]) > 3 and y < 24.0:
			y += 0.5
		m.marks.append({"model": "vx_wm_falls_ice", "p": at(e[0], y + 0.4) * T, "sc": e[1], "n": 3, "fps": 0.0})
	arches(m, [46, 40], 1.6)
	some(m, ["vx_wd_ribs"], [56, 25, 82, 24, 88, 34, 50, 32], Vector2(70, 40), 1.2, true)
	some(m, ["vx_an_woolback_d", "vx_an_woolback_d2"], [62, 28, 76, 21, 84, 30], Vector2(46, 24))
	boulders(m, [48, 21, 88, 20, 42, 28, 94, 27, 58, 42, 80, 44, 30, 48, 104, 46, 60, 60, 74, 66, 46, 74], 1.9)
	spires(m, [36, 34, 100, 36, 24, 58, 112, 58, 52, 52, 86, 54], 1.35)
	mites(m, [54, 18.5, 82, 18.5, 47, 25, 90, 24])
	seams(m, site, [51, 22, 86, 22, 60, 20, 78, 18.5, 40, 38, 98, 32, 34, 54, 110, 50])
	set_at(m, "vx_wd_tent", 82, 74, Vector2(56, 34))          # as near as anyone cared to sleep
	set_at(m, "vx_int_crates", 87, 72, CRATE, 1.0, 0.0, true)
	fires(m, [82, 70])
	m.cave = room(m, 68, 26, 44, 18)
	people(m, [68, 23], [60, 32, 78, 30, 54, 28, 84, 27, 62, 48, 74, 40])
	loot(m, [73, 19.5, 41, 25, 32, 62])
	m.place["focus"] = at(68, 32) * T

# --------------------- The Stillwater: a frozen lake and the old den; the crew's camp stands empty

static func stillwater_land(m: Dictionary):
	country(m, [9, 14, 20, 100], 7.0)
	least(m, 2)
	disc(66, 44, 53, 29, 3.0, flat(m, 2))
	disc(66, 44, 48, 25, 3.0, flat(m, 1))
	disc(66, 43, 43, 20.5, 3.4, nat(m, WET))
	for e in [[60, 56, 8, 3.2], [42, 40, 6.4, 3], [56, 31, 6, 2.6], [96, 42, 7, 3], [80, 34, 6, 2.6], [76, 50, 5, 2.4]]:
		disc(e[0], e[1], e[2], e[3], 1.2, nat(m, 0))          # old thick floes
	down(m, 98, 80, 2)
	ridge(m)

static func stillwater_town(m: Dictionary, _site: Dictionary):
	m.marks.append({"model": "vx_lk_den", "p": at(31, 27) * T, "a": -PI * 0.5, "sc": 1.45, "z": -2.0, "order": 8.0})
	for s in [-1.0, 1.0]:
		m.solids.append(Rect2(at(31, 27) * T + Vector2(s * 84.0 - 34.0, -46.0), Vector2(68, 70)))
	m.solids.append(Rect2(at(31, 27) * T + Vector2(-60, -46), Vector2(120, 26)))
	m.bare.append(Rect2i(Vector2i(at(31, 27)) - Vector2i(7, 5), Vector2i(15, 11)))
	some(m, ["vx_wd_ribs"], [39, 31, 26, 33], Vector2(70, 40), 1.0, true)
	way(m, [90, 77, 82, 74, 74, 71, 64, 71, 58, 68], 1.4)
	some(m, ["vx_ter_hab"], [66, 75.5, 54, 74.5], Vector2(110, 44), 1.05)         # Halvorsen's, before they ran
	some(m, ["vx_wd_tent", "vx_wd_tent_v2"], [46, 71, 76, 76], Vector2(56, 34))
	set_at(m, "vx_bd_tanks", 78, 68, Vector2(58, 30))
	some(m, ["vx_wd_rig"], [60, 55.6], Vector2(56, 46))
	some(m, ["vx_dw_sled", "vx_int_crates", "vx_int_clut_barrels", "vx_int_clut_cables"], [70, 68, 62, 66.6, 52, 69, 57, 57, 64, 57.4, 72, 73], Vector2(40, 22), 1.0, true)
	lamps(m, [60, 66, 72, 70])
	spires(m, [18, 40, 112, 34, 104, 60, 26, 62, 92, 20, 60, 18])
	boulders(m, [43, 39.4, 97, 41, 80, 33.4, 56, 30.4, 22, 52, 112, 50, 44, 22, 74, 20])
	m.camp = room(m, 64, 62, 44, 22)
	people(m, [60, 63], [50, 66, 72, 64, 42, 43, 78, 44, 36, 34, 66, 48])
	loot(m, [36, 27.5, 50, 73.5, 98, 44])
	m.place["focus"] = at(62, 54) * T

# ------------------------------ Outside Gravelock: the prison's yard, and the lake it stands on

const Run := preload("res://src/planets/prison_run.gd")

static func gravelock_ice_land(m: Dictionary):
	country(m, [9, 13, 18, 100], 6.0)
	least(m, 2)
	disc(18, 42, 27, 22, 1.6, flat(m, 1))
	disc(80, 48, 47, 29, 3.0, flat(m, 1))
	disc(80, 48, 44, 24.5, 2.6, nat(m, WET))
	for e in [[54, 40, 7, 3.2], [62, 56, 6.4, 3], [74, 44, 8, 3.4], [68, 66, 6, 2.6], [50, 52, 4, 2]]:
		disc(e[0], e[1], e[2], e[3], 1.2, nat(m, 0))          # old thick floes
	disc(104, 42, 12, 10, 1.4, flat(m, 1))
	var c := at(104, 42)
	var r := Rect2i(Vector2i(c) - Vector2i(7, 7), Vector2i(Gen.PAD, Gen.PAD))
	Gen._stamp(m, r, 1, Gen.SURF_GROUND)
	m.pads.append({"r": r, "c": Vector2(r.get_center()) * T, "size": Gen.PAD, "n": 1, "big": false, "bare": true})
	m.bare.append(Rect2i(3, 22, 30, 32))
	ridge(m)

static func gravelock_ice_town(m: Dictionary, _site: Dictionary):
	m.solids.append(Rect2(Run.BLOCK.position * T, Run.BLOCK.size * T))
	for p in Run.TOWERS:
		m.solids.append(Rect2(p * T - Vector2(22, 16), Vector2(44, 32)))
	set_at(m, "vx_ter_tanks", 13.4, 33.6, Vector2(58, 30))
	some(m, ["vx_ob_yardlight"], [22, 33.4, 6, 42, 24, 52], Vector2(10, 8))
	some(m, ["vx_int_crate_2x2", "vx_int_cargo_box", "vx_int_crates"], [18.4, 38.2, 24, 38.4, 21, 43.4, 14.6, 42.6, 27.6, 46, 9, 47, 33.6, 53.4, 22.6, 48.6], Vector2(42, 26))
	m.own_rows = true                     # ground_rows.gd: nothing else in the way of somebody running
	# cast blocks and laundry bins to slide in behind while the lights go over (prison_run.gd)
	some(m, ["vx_int_low_prison_0"], [16.4, 36.2, 21, 40.6, 25.6, 36.4, 17.8, 45.6, 24.4, 46, 28.4, 49.4, 31, 53.6, 35.4, 57.4, 28.4, 38.6], Vector2(36, 15), 1.0, true)
	some(m, ["vx_int_low_prison_1"], [12, 38.6, 24.4, 42.4, 20.6, 51.4, 36.6, 51.6], Vector2(26, 19), 1.0, true)
	some(m, ["vx_ter_boulder_0_snow", "vx_ter_boulder_1_snow"], [31.6, 42, 32.4, 49.4, 17, 49], Vector2(50, 30), 1.15)
	for x in range(4, 27):
		if x % 2 == 0:
			set_at(m, "vx_ob_fence_%d" % (x / 2 % 2), x + 0.5, 55.6, Vector2(48, 8))
	# where the ice has pushed up: two ridges, each with one way round
	for i in range(24):
		var u := i / 23.0
		some(m, ["vx_ter_boulder_%d_snow" % (i % 2)], [58.0 + 1.3 * sin(i * 1.7), lerpf(40.0, 74.0, u)], Vector2(36, 26), 1.35 + 0.25 * sin(i * 2.9))
		some(m, ["vx_ter_boulder_%d_snow" % ((i + 1) % 2)], [80.0 + 1.3 * sin(i * 2.3), lerpf(21.0, 58.0, u)], Vector2(36, 26), 1.35 + 0.25 * sin(i * 1.9))
	spires(m, [58, 43, 58, 55, 58, 65, 80.4, 30, 80, 45, 80.4, 56, 70, 34, 92, 58, 50.6, 51.6])
	boulders(m, [66, 57, 71.6, 45, 67, 67, 91, 36, 48, 42], 1.1)
	some(m, ["vx_wd_ribs"], [58, 31], Vector2(70, 40), 1.0, true)
	set_at(m, "vx_ter_mast", 113, 36, Vector2(20, 16))
	lamps(m, [22, 34.4, 6, 43, 24, 53, 17.5, 31.6, 41, 59])
	m.camp = room(m, 18, 42, 26, 20)
	people(m, [18, 40], [])
	m.place["focus"] = at(17.5, 33) * T

# ------------------------------ Peg Nine: no hill, only the bed it lay in and which way it went

static func peg_nine_land(m: Dictionary):
	country(m, [8, 12, 100], 5.0)
	least(m, 2, 4)
	for i in range(Gen.W * Gen.H):
		m.lv[i] = 2 if m.lv[i] < 4 else 4
	disc(42, 40, 24, 14, 2.0, flat(m, 1))                    # its bed
	disc(42, 40, 15, 8, 2.0, surf(m, PATH))
	for i in range(PRINTS.size() / 2):
		disc(PRINTS[i * 2], PRINTS[i * 2 + 1], 5.0, 3.6, 0.5, flat(m, 1))
		disc(PRINTS[i * 2], PRINTS[i * 2 + 1], 4.0, 2.8, 0.5, surf(m, PATH))
	band([0, 72, 14, 66, 30, 64, 46, 68, 58, 78, 60, 98], 2.4, wet(m, 1), 0.8)
	down(m, 98, 80, 2)
	ridge(m)

## Left foot, right foot, eastwards out of its bed.
const PRINTS := [71, 32, 74, 48, 86, 30, 90, 46, 101, 29, 105, 45, 115, 28]

static func peg_nine_town(m: Dictionary, _site: Dictionary):
	fence(m, [66, 18, 68, 26, 70, 36, 71, 44, 69, 54, 70, 62], [[3, 14]])
	fence(m, [95, 18, 96, 26, 97, 38, 96, 50, 98, 60], [[3, 16]])
	fence(m, [70, 62, 80, 64, 90, 62, 98, 60])
	some(m, ["vx_hv_peg"], [42, 24.5, 20, 34, 24, 52, 64, 54, 110, 20], Vector2(8, 8))
	way(m, [90, 76, 84, 71, 76, 66, 66, 60, 58, 54, 52, 48, 44, 43], 1.2)
	boulders(m, [24, 33, 60, 32, 31, 51, 54, 29], 1.6)       # they lay under it
	some(m, ["vx_wd_log"], [48, 34, 36, 47], Vector2(84, 22), 1.0, true)
	some(m, ["vx_wd_tent", "vx_wd_tent_v2"], [56, 60, 48, 61, 62, 64], Vector2(56, 34))
	set_at(m, "vx_dw_tent_p", 50, 55.5, Vector2(70, 34))
	big(m, "vx_wm_crawler_1", 66, 69, 0.12, 1.05)
	stuff(m, [53, 57.5, 60, 57, 44, 58.5, 58, 64, 38, 44, 46, 37, 78, 40, 92, 38], ["vx_int_crates", "vx_ter_scrap_crate", "vx_int_clut_barrels"])
	set_at(m, "vx_st_cart", 72, 66.5, Vector2(70, 34), 1.0, 0.0, true)
	fires(m, [54, 62.6])
	turbines(m, [82, 60])
	m.camp = room(m, 52, 50, 40, 26)
	people(m, [52, 52], [46, 57, 60, 60, 40, 38, 50, 42, 76, 40, 64, 48, 82, 50])
	loot(m, [44, 34, 48, 64, 110, 34])
	m.place["focus"] = at(56, 46) * T

# ------------------------------- Barrow Hill: a village round a green hill that isn't one

static func barrow_hill_land(m: Dictionary):
	country(m, [8, 12, 100], 5.0)
	least(m, 1, 3)
	for i in range(Gen.W * Gen.H):
		m.lv[i] = 1 if m.lv[i] < 4 and i / Gen.W > 11 else 3
	if str(m.get("after", "")) == "hill_walks":                # it lies out past the fence now
		disc(58, 38, 24, 14, 2.0, flat(m, 0))
		disc(58, 38, 16, 8.6, 2.0, surf(m, PATH))
		for e in [[106, 32, 16, 11, 2], [106, 31, 12, 7.6, 3], [105, 30, 7.4, 4.6, 4]]:
			disc(e[0], e[1], e[2], e[3], 1.4, flat(m, e[4]))
	else:
		for e in [[58, 38, 24, 15, 2], [57, 36.6, 18.6, 11, 3], [56, 35, 12, 7, 4]]:
			disc(e[0], e[1], e[2], e[3], 1.4, flat(m, e[4]))
	band([128, 62, 112, 60, 100, 64, 92, 72, 94, 84, 90, 98], 2.4, wet(m, 1), 0.8)
	down(m, 24, 80, 1)
	ridge(m)

static func barrow_hill_town(m: Dictionary, _site: Dictionary):
	var gone := str(m.get("after", "")) == "hill_walks"
	way(m, [33, 77, 42, 72, 50, 64, 58, 59, 70, 57, 82, 51, 88, 40, 84, 28, 72, 20, 56, 18, 40, 20, 30, 28, 27, 40, 32, 52, 42, 58, 50, 60, 58, 59], 1.5)
	if gone:
		way(m, [70, 57, 68, 48, 60, 40], 1.2)
	else:
		way(m, [64, 58, 62, 50, 70, 45, 72, 38, 66, 32, 57, 33], 1.2)
	var bell := [105, 28.6] if gone else [56, 32.6]
	set_at(m, "vx_st_bell", bell[0], bell[1], Vector2(40, 24))
	lamps(m, bell)
	homes_at(m, [50, 68.5, 0, 62, 64.5, 1, 74, 62.5, 2, 38, 64, 2, 92, 46, 0, 93, 34, 1, 22, 45, 1, 20, 34, 0, 34, 16, 2, 66, 15, 0, 82, 57.5, 1])
	set_at(m, "vx_st_hall_c", 62, 72.5, Vector2(196, 78))
	for s in [-1.0, 1.0]:
		set_at(m, "vx_st_hall_w" if s < 0.0 else "vx_st_hall_e", 62, 72.5, Vector2.ZERO)
		m.props[-1][1].x += s * 73.0
	set_at(m, "vx_st_well", 55, 63, Vector2(34, 26))
	some(m, ["vx_st_beds"], [78, 68, 86, 68, 78, 73, 14, 40, 24, 24], Vector2(74, 40))
	some(m, ["vx_st_line", "vx_st_logs", "vx_st_cart"], [44, 66, 84, 62, 70, 66, 28, 48, 88, 28, 48, 16], Vector2(66, 24), 1.0, true)
	set_at(m, "vx_st_tank", 40, 54, Vector2(56, 34))
	turbines(m, [98, 22, 16, 26, 84, 20])
	some(m, ["vx_hv_horn"], [34, 34, 82, 36, 58, 56.5, 60, 21], Vector2(20, 16))
	fence(m, [100, 14, 101, 22, 90 if gone else 101, 30, 98, 42, 100, 52, 104, 58], [[4, 10]] if gone else [])
	set_at(m, "vx_hv_horn_long", 112, 46, Vector2(90, 24))
	boulders(m, [40, 34, 74, 44] if gone else [44, 30, 70, 34, 52, 42], 1.6)
	stuff(m, [46, 63, 68, 60, 80, 54, 88, 50, 30, 44, 26, 31, 40, 17, 74, 18, 56, 56.5], ["vx_int_crates", "vx_st_barricade_0", "vx_int_clut_sacks"])
	fires(m, [68, 55 if gone else 60.5])
	m.camp = room(m, 60, 48, 64, 40)
	people(m, [70, 56], [46, 60, 80, 51, 87, 38, 30, 36, 50, 19, 78, 24, 36, 55])
	loot(m, [59, 35.6 if gone else 34.4, 96, 36, 38, 19])
	m.place["focus"] = at(60, 46) * T

# ------------------------- The Singing Relay: a mast in the deep sand, three throats round it

static func singing_relay_land(m: Dictionary):
	ground(m, 1)
	for e in [[14, 30, 30, 20, 50, 20, 64, 26], [78, 18, 96, 20, 110, 30, 116, 42], [18, 56, 34, 48, 46, 50], [86, 58, 100, 52, 114, 58], [48, 76, 64, 70, 80, 74]]:      # dunes, horns downwind
		band(e, 6.0, flat(m, 2), 2.4)
		band(e, 3.0, flat(m, 3), 1.6)
	disc(66, 42, 15, 9, 1.4, flat(m, 2))                     # the rock it stands on
	disc(66, 41, 9.6, 5.6, 1.0, flat(m, 3))
	disc(104, 74, 10, 6, 1.6, flat(m, 2))
	country_back(m, 9)
	down(m, 24, 78, 1)
	ridge(m)

static func country_back(m: Dictionary, y0: int):
	for y in range(Gen.H):
		for x in range(Gen.W):
			if y < y0 + nz.get_noise_2d(x * 0.5, 90.0) * 5.0:
				m.lv[y * Gen.W + x] = 4

static func singing_relay_town(m: Dictionary, _site: Dictionary):
	var over := str(m.get("after", "")) in ["worm_led", "worm_slain"]
	var up := (Gen.BASE_H + 3.0 * Gen.LEVEL_H) * Gen.VOX
	var c := at(66, 40) * T
	m.marks.append({"model": "vx_rl_mast_x" if over else "vx_rl_mast", "p": c, "sc": 1.5, "z": -1.0, "order": 6.0})
	if over:
		m.marks.append({"model": "vx_rl_dish_x", "p": at(73, 46) * T, "a": 0.6, "sc": 1.5, "z": -2.0, "order": 4.0})
		m.solids.append(Rect2(at(73, 46) * T, Vector2.ZERO).grow(34.0))
	else:
		m.marks.append({"model": "vx_rl_dish", "p": c, "a": 0.3, "sc": 1.5, "up": 3.0, "z": 105.0, "order": 6.5})
		m.marks.append({"p": c, "light": "#ff4a3c", "r": 170.0, "high": 60.0, "e": 1.0})
	m.solids.append(Rect2(c + Vector2(-46, -40), Vector2(92, 76)))
	set_at(m, "vx_rl_cradle", 71, 42.6, Vector2(44, 30), 1.35)
	for e in [[38, 38, 0.4], [94, 38, 2.6], [70, 60, 4.4]]:
		m.marks.append({"model": "vx_rl_throat_x" if over else "vx_rl_throat", "p": at(e[0], e[1]) * T, "a": e[2], "sc": 1.5, "z": -2.0, "order": 4.0})
		m.solids.append(Rect2(at(e[0], e[1]) * T, Vector2.ZERO).grow(26.0))
		m.bare.append(Rect2i(Vector2i(at(e[0], e[1])) - Vector2i(3, 3), Vector2i(7, 6)))
		if over:
			set_at(m, "vx_rl_horn", e[0] + 3.5, e[1] + 2.0, Vector2(40, 30), 1.5, 0.3)
	way(m, [33, 75, 42, 68, 50, 60, 56, 52, 60, 46], 1.1)      # the miners' old track
	way(m, [56, 52, 72, 52, 84, 48, 100, 46], 1.0)
	way(m, [50, 62, 62, 66, 80, 66, 94, 70, 104, 73], 1.0)
	some(m, ["vx_ter_hab"], [104, 70.5], Vector2(110, 44), 1.05)
	set_at(m, "vx_wd_rig", 97, 74, Vector2(56, 46))
	some(m, ["vx_wd_heap"], [111, 76, 92, 76], Vector2(52, 34), 1.2)
	some(m, ["vx_dw_sled", "vx_int_crates", "vx_int_clut_barrels"], [109, 73, 99, 70.5, 62, 44, 56, 44], Vector2(40, 22), 1.0, true)
	boulders(m, [57, 38, 75, 38, 61, 47, 76, 44, 46, 44, 84, 42, 60, 60, 80, 56, 30, 40, 104, 40], 1.6)
	spires(m, [28, 62, 112, 66, 48, 32, 86, 30, 118, 36], 1.35)
	arches(m, [44, 61], 1.4)
	some(m, ["vx_wd_ribs"], [84, 68, 34, 56], Vector2(70, 40), 1.2, true)
	m.camp = room(m, 66, 44, 60, 32)
	people(m, [66, 46], [58, 43, 74, 41, 42, 42, 90, 42, 68, 55, 78, 50, 54, 56])
	loot(m, [68, 36.4, 107, 73, 118, 44])
	m.place["focus"] = at(66, 46) * T

# ----------------------------- Cold Frame: greenhouses on a warm shelf, lava round the foot of it

static func cold_frame_land(m: Dictionary):
	country(m, [8, 13, 21, 68, 100], 6.0)
	disc(66, 25, 25, 9, 2.0, flat(m, 3))                     # a spur of the high ground
	disc(68, 37, 22, 13, 1.8, flat(m, 3))
	for e in [[[0, 51, 12, 52, 24, 51, 36, 50, 44, 47], 2], [[128, 48, 118, 47, 108, 45, 100, 43, 94, 44], 2], [[14, 65, 22, 60, 32, 56, 42, 60, 50, 61, 56, 59], 2],
			[[69, 59, 78, 57, 87, 61, 94, 59], 2], [[8, 86, 18, 82, 28, 79, 37, 79], 1], [[84, 79, 94, 77, 106, 80, 118, 79], 1]]:
		band(e[0], 2.6, func(i): if m.lv[i] != 3: flat(m, e[1]).call(i), 0.8)
		band(e[0], 1.6, func(i): if m.lv[i] != 3: wet(m, e[1]).call(i), 0.7)
	for e in [[38, 22, 43, 24, 49, 24.6], [82, 25, 88, 24, 95, 24.6]]:      # and two short ones up on it
		band(e, 2.6, flat(m, 3), 0.8)
		band(e, 1.5, wet(m, 3), 0.6)
	for i in range(63):                                      # a straight step for the track to climb
		m.lv[Gen.idx(58 + i % 9, 63 + i / 9)] = 2 if i < 27 else 1
	down(m, 62, 78, 1)
	ridge(m)

static func cold_frame_town(m: Dictionary, site: Dictionary):
	way(m, [62, 72, 62, 66, 62, 60, 65, 56, 69, 53, 69, 47, 69, 43, 68, 39], 1.4)
	way(m, [69, 43, 74, 40, 78, 36, 77, 34.5], 0.7)
	way(m, [68, 40.5, 61, 38.5, 58, 35.5], 0.7)
	worn(m, [68.5, 39, 3])
	for e in [[63, 42.6], [74.5, 42.6]]:                     # dug over for the beds
		disc(e[0], e[1], 3.4, 1.6, 0.4, surf(m, FIELD))
	set_at(m, str(site.house), 68, 35, Vector2(100, 70))
	some(m, ["vx_ter_scrapwall"], [79.9, 38.1, 70.1, 44.4, 66.5, 44.4, 56, 36.7, 55.4, 33, 63.9, 30.4, 69.8, 30.1, 80.6, 32.9], Vector2(34, 12), 1.0, true)
	some(m, ["vx_ter_scrap_crate"], [77.8, 40.6, 57.5, 40.3], Vector2(22, 18), 1.0, true)
	towers(m, [53, 29, 83, 44])
	tents(m, [61.5, 40, 76.7, 38])
	fires(m, [64.5, 40.6, 72.8, 36])
	under(m, "vx_wd_scrapgate", 69, 47, 54.0)
	Gen._story_props(m, site, at(68, 37) * T)
	lamps(m, [68, 37, 58, 41])
	m.camp = room(m, 68, 37, 36, 22)
	people(m, [68, 39], [74.3, 37.4, 62.2, 36.8, 74.2, 35.4, 79.8, 36.3, 70.7, 37.5])
	loot(m, [72, 40, 80.2, 31, 62.4, 32.8, 56, 30.8])
	m.place["focus"] = at(66, 42) * T

# ------------------- The First Garden: the furrow she ploughed, and her soil spilt beside the hull

static func first_garden_land(m: Dictionary):
	country(m, [8, 14, 25, 64, 86], 6.0)
	for e in [[[0, 27, 10, 27, 20, 26], 2], [[104, 27, 114, 32, 128, 34], 2], [[0, 45, 10, 47, 18, 49, 27, 47, 33, 49, 37, 53, 42, 57], 2], [[82, 42, 92, 48, 103, 52, 114, 49, 128, 45], 2],
			[[62, 68, 68, 66, 76, 69, 86, 71, 94, 71, 104, 69, 110, 65, 118, 66], 1]]:
		band(e[0], 2.6, flat(m, e[1]), 0.8)
		band(e[0], 1.5, wet(m, e[1]), 0.7)
	var run := [68, 45.8, 58, 43.8, 46, 41.6, 36, 39.8, 27, 38]
	band(run, 5.0, flat(m, 3), 1.6)                          # earth thrown up on both sides
	band(run, 2.8, flat(m, 2), 0.6)
	disc(65, 47.5, 13, 6.5, 1.4, flat(m, 2))
	down(m, 44, 78, 1)
	ridge(m)

static func first_garden_town(m: Dictionary, site: Dictionary):
	band([70, 46, 58, 43.8, 46, 41.6, 36, 39.8, 28, 38.2], 2.0, surf(m, Gen.SURF_SCORCH), 1.0)
	disc(64, 45, 6, 3, 1.0, surf(m, Gen.SURF_SCORCH))
	for e in [[56, 52.6, 3.6, 1.9], [65, 54, 3.6, 1.9], [73, 50.5, 2.2, 1.5]]:      # soil out of her trays
		disc(e[0], e[1], e[2], e[3], 0.6, surf(m, FIELD))
	way(m, [44, 72, 44, 66, 44, 60, 47, 56, 52, 54.8, 58, 54.6, 61, 51.5, 63, 49.5], 1.1)
	way(m, [61, 51.5, 67, 51, 72, 52], 0.9)
	var hull := 0.18484732508659
	set_at(m, "vx_wreck_large", 64, 45, Vector2(120, 40), 1.5, hull)
	set_at(m, "vx_wreck_medium", 57.6, 45.1, Vector2(62, 28), 1.3, hull + 0.5)
	for e in [["vx_ter_debris_0", 53.2, 48.6, 3.39], ["vx_ter_debris_2", 46.1, 46.6, 3.61], ["vx_ter_debris_1", 79.4, 48.3, 3.77], ["vx_ter_debris_0", 46, 43.2, 1.42], ["vx_ter_debris_2", 82.4, 50.5, 6.04]]:
		set_at(m, e[0], e[1], e[2], Vector2(30, 20), 1.0, e[3])
	for e in [["vx_wreck_chunk_1", 64.3, 51.2, 4.59], ["vx_wreck_chunk_0", 49.9, 42.3, 3.18], ["vx_wreck_chunk_1", 73.9, 45.5, 1.81]]:
		set_at(m, e[0], e[1], e[2], Vector2(25, 17), 1.2, e[3])
	some(m, ["vx_wd_frame", "vx_wd_frame_v2"], [53.8, 42.7, 49.1, 43.3], Vector2.ZERO)
	set_at(m, "vx_wd_fin", 45.4, 40.1, Vector2(50, 20))
	Gen._story_props(m, site, at(64, 45) * T)
	parts(m, [60.4, 47, 62.6, 46.6, 64.7, 47, 66.7, 47.4, 68, 47.8])
	crew(m, [61.7, 48, 63.4, 48.3, 65, 48.6])
	lamps(m, [65.7, 46.3])
	m.smoke = [at(61.6, 44) * T, at(66.8, 45.8) * T, at(56.9, 44.5) * T]
	m.wreck = {"p": at(64, 45) * T, "a": hull}
	m.crash = room(m, 64, 45, 68, 26).grow_individual(-4, -2, -4, -2)
	people(m, [58, 48], [57.4, 50.4, 55.9, 40.3, 80.2, 40.4])
	m.place["focus"] = at(62, 46) * T
