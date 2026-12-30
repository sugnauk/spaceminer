extends "res://src/stations/site_art.gd"
## The deserted stations, drawn by hand (docs/SYSTEMS.md, dead_plans). Each was
## a place with a trade before the lights went out: a farm, a shipyard, a
## street of homes, a tram stop, an observatory, a power plant. The job's seed
## picks one; an easy job gets the smaller part that is still standing.

const PLACES := ["farm", "yard", "homes", "tram", "scope", "core"]
const NAMES := {"farm": "the farm", "yard": "the shipyard", "homes": "the broken street", "tram": "the tram stop",
	"scope": "the observatory", "core": "the power plant"}

var easy: Array = []       # [what an easy job keeps, its goal room, where it tore]

static var only := ""       # tests and screenshots ask for one place

static func pick(rng: RandomNumberGenerator) -> String:
	var n := str(PLACES[rng.randi() % PLACES.size()])
	return n if only == "" else only

static func make(n: String, tier: int) -> Dictionary:
	var s = load("res://src/stations/dead_plans.gd").new()
	s.call(n)
	if tier <= 2:
		if s.easy[2] != Vector2.INF:
			s.breaches.append(s.easy[2])
			s.open.append(Rect2(s.easy[2] - Vector2(2, 4), Vector2(4, 8)))
		s.crop(s.easy[0], s.easy[1])
	var b: Dictionary = s.plan("derelict", tier)
	b.place = n
	return b

func _place(w: int, h: int, from: int, to: int):
	size = Vector2i(w, h)
	start = from
	goal = to

# ---------------------------------------------------------- the farm

func farm():
	tint = Color("#5c6a50"); lamp = [L.WARM, L.SOFT]
	hall = "vx_rf_pave"; back = "vx_int_wall_back_white"
	var dk := room(5, 34, 11, 9, "airlock", "vx_int_bay_floor", 2)
	way([Vector2(10.5, 34), Vector2(10.5, 27)], 3)
	way([Vector2(6, 26), Vector2(72, 26)], 4)
	var soil := "vx_ph_deck"
	var g1 := room(13, 5, 10, 17, "store", "vx_pr_rock_floor", 1)
	var g2 := room(27, 9, 11, 13, "store", "vx_pr_rock_floor", 1)
	var g3 := room(42, 3, 10, 19, "store", "vx_pr_rock_floor", 1)
	var g4 := room(56, 10, 9, 12, "store", "vx_pr_rock_floor", 1)
	var h1 := room(20, 31, 14, 8, "mess", "vx_int_floor_shop", 1)
	var h2 := room(38, 31, 10, 17, "store", "vx_pr_rock_floor", 1)
	var h3 := room(52, 31, 11, 9, "hab", "vx_int_floor_plaza_v2_gilt", 1)
	var dome := disc(79, 26, 10.5, "hub", "vx_pr_rock_floor")
	var vault := room(74, 3, 11, 8, "engine", "vx_int_bay_floor", 2)
	for d in [[18, 22, 24], [32.5, 22, 24], [47, 22, 24], [60.5, 22, 24]]:
		way([Vector2(d[0], d[1] - 0.5), Vector2(d[0], d[2] + 0.5)], 3)
	for d in [27, 43, 57.5]:
		way([Vector2(d, 28), Vector2(d, 31.5)], 3)
	way([Vector2(79.5, 10), Vector2(79.5, 17)], 3)
	# a second way into each: round behind whoever holds the first
	way([Vector2(22.5, 15), Vector2(27.5, 15)], 3)
	way([Vector2(37.5, 14), Vector2(42.5, 14)], 3)
	way([Vector2(51.5, 15), Vector2(56.5, 15)], 3)
	way([Vector2(33.5, 34.5), Vector2(38.5, 34.5)], 3)
	way([Vector2(47.5, 35), Vector2(52.5, 35)], 3)
	for q in [[17.5, 6, 23], [32, 10, 23], [46.5, 4, 23], [60, 11, 23], [42.5, 30, 46]]:
		for yy in range(int(q[1]), int(q[2])):
			for xx in [int(q[0]), int(q[0]) + 1]: fl[Vector2i(xx, yy)] = "vx_rn_walk"
	# wheat gone wild
	for r in range(4):
		for c in range(2):
			p("ob_grain_%d" % ((r + c) % 3), 15.6 + c * 4.8, 7.5 + r * 3.6)
	p("wo_plot_lights", 18, 6.6); p("wo_plot_spray", 18, 14.4)
	# mushroom racks
	for r in range(3):
		for c in range(2):
			p("fl_shroom" if (r + c) % 2 else "fl_lumen", 29.6 + c * 6, 11.2 + r * 3.6)
			p("decor_hydro", 31.6 + c * 3.2, 11 + r * 3.6)
	light(32.5, 15, L.TEAL, 0.8, 5.0)
	# the long orchard
	for r in range(5):
		p("fl_broad" if r % 2 else "fl_willow", 44.3, 5.4 + r * 3.6)
		p("fl_birch" if r % 2 else "fl_broad", 49.6, 6.6 + r * 3.5)
		p("fl_c_petals", 47 + (r % 2), 6 + r * 3.4)
		p("fl_c_clover", 45.5 + (r % 3), 7.6 + r * 3.2)
	# the bay whose glass went: frost and dead stalks
	for r in range(3):
		p("fl_dead", 58.3, 12.2 + r * 3.4); p("fl_c_frost", 60.6, 13 + r * 3); p("ob_stubble_2", 62.4, 12 + r * 3.5)
	breaches.append(Vector2(60.5, 10.5))
	light(60.5, 14, L.COLD, 1.0, 5.0)
	# the canteen: long tables, a stove
	p("int_galley", 23, 32.6); p("int_fridge_0", 26, 32.4); p("decor_shelf", 31.5, 32.3)
	p("decor_table_long", 23.6, 35.6); p("decor_table_long", 23.6, 37.4); p("decor_table_long", 29.8, 35.6); p("decor_table_long", 29.8, 37.4)
	for k in range(4): p("decor_stool", 22.6 + k * 0.9 + (4.4 if k > 1 else 0.0), 36.5)
	p("decor_flowers", 32.5, 34)
	# tomatoes and vines, the water butts
	for r in range(5):
		p("at_planter", 40.2, 33 + r * 3.0); p("decor_vines", 41.8, 33 + r * 3.0); p("at_planter", 46, 33.6 + r * 3.0)
	p("rf_tank", 43, 46.4)
	light(43, 36, Color(1.0, 0.45, 0.8), 0.8, 4.0); light(43, 43, Color(1.0, 0.45, 0.8), 0.8, 4.0)
	# the growers' quarters
	p("sc_tid_bunk", 53.5, 33); p("sc_tid_bunk", 56, 33); p("sc_tid_bunk", 60, 33); p("sc_tid_locker", 58, 32.2)
	p("at_rug", 57.5, 36.6); p("decor_sofa", 55, 38.4); p("decor_table_coffee", 57.4, 36.6); p("at_plant", 61.4, 38.6); p("sf_cat_a_3", 57.6, 38)
	# the dome: a pond and the one old tree
	p("fl_pond", 76.2, 28.8)
	p("fl_jungle", 79.4, 23.4, 0, 1.5); p("fl_palm", 73, 23); p("fl_palm", 85, 27.6); p("fl_bamboo", 72.4, 27); p("fl_fern", 82.6, 21.2)
	p("fl_reeds", 74.0, 30.4); p("fl_fern", 84.4, 23.2); p("decor_bench", 80.4, 31.4); p("fl_bloom", 82.6, 32); p("fl_tallgrass", 75.4, 20); p("fl_tallgrass", 81, 28.8)
	for q in [[73.4, 20.4], [77, 18.4], [84.6, 20.6], [87, 24.6], [71.4, 25], [72, 30.6], [77.6, 33.2], [84.6, 31], [86.6, 28.6], [76, 24.6], [82, 26.2]]:
		var n := int(q[0] * 10 + q[1]) % 5
		p(["fl_fern", "fl_tallgrass", "fl_broad", "fl_bloom", "fl_bamboo"][n], q[0], q[1])
	for q in [[75, 22], [78.4, 21], [81.6, 24.4], [77.6, 26.6], [83.4, 29.4], [79.6, 30], [74, 27.6], [85.6, 26]]: p("fl_c_clover" if int(q[0]) % 2 else "fl_c_moss", q[0], q[1])
	light(79, 25, L.SOFT, 1.0, 8.0); light(74, 22, L.SOFT, 0.6, 4.5); light(85, 29, L.SOFT, 0.6, 4.5)
	# seed store
	for k in range(4): p("int_rack", 76 + k * 2.2, 4.4)
	p("int_clut_sacks", 76, 8.6); p("int_clut_sacks", 83, 8.8); p("int_crate_2x2", 82.6, 6.6); p("int_crate_1x2", 76.2, 6.6)
	# landing: crates of the last harvest
	p("int_fuel_cart", 7.4, 36.4); p("int_crate_2x2", 13.6, 36.4); p("int_crate_2x2", 13.6, 38); p("int_clut_sacks", 7.2, 40)
	# grass creeping down the spine
	for q in [[16, 26.6], [23, 25], [31, 27], [45, 25.2], [46.6, 26.8], [49, 25.4], [64, 26.8], [68, 25.2]]:
		p("fl_c_moss" if int(q[0]) % 2 else "fl_c_tuft", q[0], q[1])
	p("ob_belt_1", 38, 25.0); p("int_loader_bot", 53.4, 25.2)
	_place(92, 50, dk, vault)
	easy = [Rect2i(0, 0, 67, 50), 4, Vector2(65, 26)]

# ------------------------------------------------------ the shipyard

func yard():
	tint = Color("#7a6034"); lamp = [L.HAZARD, L.WHITE]
	hall = "vx_rn_walk"; back = "vx_int_hull_ew"
	var dk := room(4, 40, 12, 8, "airlock", "vx_int_bay_floor", 2)
	var dock := room(20, 13, 58, 21, "hub", "vx_int_hangar_deck", 0)
	way([Vector2(10, 40), Vector2(10, 7), Vector2(66, 7)], 3)
	way([Vector2(10, 37), Vector2(74, 37)], 3)
	way([Vector2(11, 23.5), Vector2(20, 23.5)], 5, "vx_int_bay_floor")
	for x in [30, 60]: way([Vector2(x, 8), Vector2(x, 13.5)], 3)
	for x in [26, 48, 70]: way([Vector2(x, 33.5), Vector2(x, 36)], 3)
	var plate := room(3, 14, 5, 14, "store", "vx_int_bay_floor", 1)
	way([Vector2(8, 21), Vector2(9.5, 21)], 3)
	var paint := room(33, 40, 13, 9, "engine", "vx_int_bay_floor", 1)
	var crew := room(52, 40, 14, 8, "mess", "vx_int_floor_shop", 1)
	way([Vector2(39.5, 38), Vector2(39.5, 40.5)], 3); way([Vector2(59, 38), Vector2(59, 40.5)], 3)
	var office := room(68, 2, 15, 8, "office", "vx_int_floor_plaza", 2)
	# a second way into each: round behind whoever holds the first
	way([Vector2(7.5, 26), Vector2(9.5, 26)], 3)
	way([Vector2(45.5, 45), Vector2(52.5, 45)], 3)
	way([Vector2(75, 9.5), Vector2(75, 13.5)], 3)
	# slip floor markings
	for x in range(20, 78):
		for y in [16, 30]: fl[Vector2i(x, y)] = "vx_int_floor_hazard"
	for x in range(24, 74):
		for y in range(20, 27): fl[Vector2i(x, y)] = "vx_rn_floor"
	# the ship: engines, plated stern, bare ribs, the bow waiting
	p("ship_clydesdale_bare", 46, 23.4, 0, 2.2)
	# gantries over it
	p("xs_concord_gantry_xl", 33.4, 23.2, 0, 1.45, 30.0, 90.0); p("xs_concord_gantry_xl", 58.4, 23.2, 0, 1.45, 30.0, 90.0)
	light(39, 28, L.HAZARD, 1.0, 5.0); light(50, 23, L.WHITE, 1.0, 6.0); light(66, 29, L.HAZARD, 0.9, 5.0); light(28, 18, L.WHITE, 0.8, 5.0); light(58, 17, L.WHITE, 0.8, 5.0)
	# tools round the slip
	p("sm_scaffold_l", 41, 17.6); p("sm_scaffold_r", 43, 17.6); p("sm_scaffold_l", 49, 17.6); p("sm_scaffold_r", 51, 17.6); p("dw_engine", 27, 23.4, 90); p("dw_rib", 62, 23.4); p("dw_rib", 64.4, 23.4); p("dw_rib", 66.8, 23.4)
	p("fs_welder" , 53, 18.4); p("bd_rack", 23, 14.6); p("bd_tanks", 33.6, 15); p("bd_tanks", 72, 32)
	p("dw_hull_0", 44, 31.8); p("dw_hull_1", 47, 32); p("dw_hull_2", 50.2, 31.6); p("int_ship_engine", 40, 31.6, 0, 1.4)
	p("int_loader_bot", 56.6, 31.6); p("sm_hoist", 36, 31.4); p("dw_sled", 62.4, 15); p("int_crate_2x2", 65.6, 14.6); p("int_crate_2x2", 67.2, 14.6)
	for y in range(17, 30, 2): p("int_bay_edge", 77.2, y, 90)
	for y in [14, 32]: breaches.append(Vector2(77.5, y))
	light(77, 23, L.COLD, 1.0, 6.0)
	# plate store
	for k in range(4): p("dw_hull_%d" % (k % 3), 5.4, 16 + k * 2.9)
	# paint shop
	p("at_paint_arm_w", 36, 43.4); p("at_paint_arm_e", 43, 43.4); p("ship_skiff_bare", 39.6, 44.8, 0, 1.0); p("at_paint_rack", 36, 41.2); p("at_paint_rack", 43.4, 41.2); p("int_clut_barrels", 34.8, 47); p("int_clut_barrels", 44, 47)
	light(39.6, 44, L.CYAN, 0.8, 4.5)
	# canteen
	p("int_galley", 55, 41.4); p("int_vending", 57.6, 41.2); p("sc_opt_table", 55, 44.4); p("sc_opt_table", 60.4, 44.4); p("sc_opt_table", 57.6, 46.4); p("sc_opt_locker", 63.4, 41.4); p("sc_opt_locker", 64.6, 41.4)
	# design office: the ship as she was meant to be
	p("at_holo_table", 75.5, 6.4); p("wo_printer_ship_1", 75.5, 6.2, 0, 0.9, 14.0, 20.0); p("rf_drawing", 71, 4.2); p("rf_drawing", 80, 4.2); p("sc_atl_console", 71, 7.6); p("decor_shelf", 75.6, 3.2)
	light(75.5, 6, L.CYAN, 0.9, 4.0)
	# landing
	p("int_locker", 6.4, 41.2); p("int_locker", 7.8, 41.2); p("int_crate_2x2", 13.8, 45); p("int_fuel_cart", 6.6, 45.4)
	p("int_clut_cables", 28, 36.4); p("int_clut_pipes", 44, 36.2); p("int_clut_junk", 20, 7); p("int_clut_crates", 45, 6.6); p("int_clut_barrels", 10, 30)
	open = [Rect2(77.6, 12, 14, 24)]
	_place(86, 51, dk, office)
	easy = [Rect2i(0, 10, 86, 41), 3, Vector2.INF]
	out = [["vx_dw_hull_1", 81.4, 20, 0.5], ["vx_dw_chunk_0", 82.4, 28, 1.2]]

# ------------------------------------------------- the broken street

func homes():
	tint = Color("#7a6654"); lamp = [L.WARM, L.SOFT]
	hall = "vx_int_floor_plaza"; back = "vx_at_wall_wood"
	var wood := "vx_rf_parquet"
	var dk := room(3, 43, 11, 8, "airlock", "vx_int_bay_floor", 2)
	# west half: a street climbing to the break
	way([Vector2(9, 43), Vector2(9, 39), Vector2(36, 20)], 5, "vx_int_floor_plaza")
	var f1 := room(2, 25, 10, 9, "hab", wood, 0)
	var f2 := room(15, 15, 10, 9, "hab", wood, 0)
	var f3 := room(21, 37, 11, 8, "hab", wood, 0)
	var shop := room(33, 29, 9, 9, "mess", "vx_int_floor_shop", 0)
	way([Vector2(8, 33), Vector2(11, 37.5)], 3); way([Vector2(20.5, 23), Vector2(23.5, 28)], 3); way([Vector2(23, 31), Vector2(26, 38)], 3); way([Vector2(32, 25), Vector2(36, 30)], 3)
	# the break, a plank bridge over it
	way([Vector2(37, 19.5), Vector2(51, 24)], 2, "vx_rf_metal")
	breaches = [Vector2(38, 19), Vector2(50, 24)]
	# east half, knocked eight tiles down the hill and still going up
	way([Vector2(50, 26), Vector2(78, 13)], 5, "vx_int_floor_plaza")
	var f4 := room(48, 31, 11, 8, "hab", wood, 0)
	var f5 := room(52, 8, 10, 9, "hab", wood, 0)
	var f6 := room(66, 24, 13, 9, "hab", "vx_rf_carpet", 0)
	var plant := room(76, 2, 11, 9, "engine", "vx_int_bay_floor", 2)
	way([Vector2(53, 27), Vector2(53, 32)], 3); way([Vector2(58, 16), Vector2(61, 21)], 3); way([Vector2(69, 18), Vector2(72, 25)], 3); way([Vector2(79, 14), Vector2(81, 10)], 3)
	# a second way into each: round behind whoever holds the first
	way([Vector2(35, 37), Vector2(35, 41), Vector2(31.5, 41)], 3)
	way([Vector2(58.5, 32.5), Vector2(62, 32.5), Vector2(62, 29.5), Vector2(66.5, 29.5)], 3)
	way([Vector2(61.5, 9.5), Vector2(70, 9.5), Vector2(70, 6.5), Vector2(76.5, 6.5)], 3)
	# flat 1: a family. two beds, toys
	p("decor_bed", 4, 27.4); p("decor_bed", 6, 27.4); p("decor_table_round", 9.4, 28); p("sf_fort_2", 4.4, 31.4); p("decor_rug", 8, 31); p("sf_knit_3", 10, 31.6); p("decor_shelf", 10, 26)
	# flat 2: books, a piano
	p("ld_piano", 17.6, 17.6); p("at_bookshelf", 21, 15.8); p("at_bookshelf", 23.4, 15.8); p("at_chair_e", 22.6, 19); p("at_side", 24, 18.4); p("at_lamp", 24, 20.4); p("sf_books_0", 17.2, 21)
	# flat 3: a cook
	p("at_kitchen", 24, 38.4); p("at_dining", 28.6, 41.6); p("at_plant", 31, 38.6); p("decor_sofa", 23.4, 43.4); p("at_media", 23.4, 41.2)
	# corner shop
	p("int_counter", 37, 31.4); p("fs_larder", 39.6, 30.4); p("fs_produce", 36, 35.4); p("int_vending", 34.4, 30.4); p("fs_trolley", 40, 34.6); p("ld_luggage_1", 38.4, 36.6)
	light(37.5, 33, L.TEAL, 0.6, 3.6)
	# flat 4: plants everywhere
	p("decor_bed", 57.4, 33.4); p("at_tree", 50, 33.6); p("decor_palm", 52.4, 37.6); p("decor_fern", 55.4, 37.6); p("decor_vines", 50, 37); p("decor_cactus", 57.4, 37.4); p("decor_table_coffee", 53.4, 35.4)
	# flat 5: a workshop at home
	p("at_workbench", 54.6, 9.6); p("at_tool_cart", 57.6, 9.8); p("sf_bike_2", 59.6, 12.4); p("decor_bed", 53.4, 14); p("int_clut_junk", 57, 14.4); p("decor_ship_model", 60.6, 9.6)
	# flat 6: the nursery school
	p("at_beanbag", 68.4, 28); p("at_beanbag", 70.4, 30.4); p("at_beanbag", 76.4, 28.4); p("sf_mouse_3", 73, 30); p("at_rug", 72.6, 28.8); p("sf_books_0", 69, 25.4); p("at_bookshelf", 72, 25); p("at_bookshelf", 75, 25); p("decor_table_round", 77, 31); p("decor_stool", 75.6, 31.4)
	# plant room
	p("rf_tank", 79, 3.8); p("rf_tank", 83, 3.8); p("bd_tanks", 78.6, 7); p("int_clut_pipes", 84, 8.8)
	# the street: lamps, planters, washing
	for q in [[13, 36.4], [20, 31.4], [28, 25.8], [56, 23.2], [66, 18.6], [74, 14.8]]:
		p("ob_lamppost" , q[0], q[1] - 1.2); light(q[0], q[1] - 0.6, L.WARM, 1.0, 5.0)
	p("rf_washing", 24.4, 26.6); p("rf_washing", 63, 18); p("at_planter", 16, 36.8); p("at_planter", 60, 24); p("decor_bench", 31.4, 24.6); p("ld_luggage_1", 34.4, 22.8); p("int_clut_junk", 12, 40.6); p("rf_garden", 71, 18.4)
	for f in [[7, 29], [20, 19], [26.5, 41], [53, 35], [57, 12], [72, 28]]: light(f[0], f[1], L.SOFT, 0.75, 4.5)
	p("int_locker", 5, 44.4); p("int_bench", 8, 44.4); p("int_crate_2x2", 12, 48)
	out = [["vx_dw_chunk_0", 44, 13, 0.4], ["vx_dw_chunk_1", 42, 26.6, 2.0], ["vx_decor_sofa", 45.6, 16.6, 0.8], ["vx_dw_hull_0", 46.6, 30, 0.7], ["vx_decor_bed", 42.6, 9.6, 2.2], ["vx_dw_chunk_2", 47.4, 9, 0.2], ["vx_at_plant", 41, 31, 0.0], ["vx_dw_rib", 44.6, 35.6, 1.0], ["vx_at_bookshelf", 44.4, 21.4 - 4.2, -0.5]]
	open = [Rect2(38.6, 14, 11.4, 13)]
	_place(90, 53, dk, plant)
	easy = [Rect2i(0, 10, 48, 43), 4, Vector2.INF]

# ----------------------------------------------------- the tram stop

func tram():
	tint = Color("#4a5f74"); lamp = [L.WHITE, L.WARM]
	hall = "vx_int_floor_plaza"; back = "vx_int_wall_back"
	# two platforms with the track bed between them, torn off at both ends
	var up := room(4, 8, 80, 7, "hub", "vx_int_floor_plaza", 0)
	for x in range(1, 87):
		for y in range(15, 21): floor_to(x, y, "vx_int_floor_dark")
	var low := room(8, 21, 74, 6, "hub", "vx_int_floor_plaza", 0)
	for x in range(4, 84): fl[Vector2i(x, 14)] = "vx_int_floor_line"
	for x in range(8, 82): fl[Vector2i(x, 21)] = "vx_int_floor_line"
	breaches = [Vector2(2, 18), Vector2(86, 18)]
	for k in range(76):
		p("sm_rail", 2.0 + k * 1.1, 17.9, 0, 1, 0, -90)
	# trams: one at the stop, one off its rail through the platform edge, one split
	p("sm_tram_l", 17.59, 17.60); p("sm_tram_r", 22.41, 17.60); p("sm_tram_l", 27.99, 17.60); p("sm_tram_r", 32.81, 17.60)
	p("sm_tram_l_white", 51.77, 19.30, 22); p("sm_tram_r_white", 56.23, 21.10, 22); p("sm_tram_l_white", 69.59, 17.60); p("sm_tram_r_white", 74.41, 17.60)
	# the ticket hall: a half round under the lower platform
	oval(43, 27, 14.5, 14.0, "lobby", "vx_rf_marble", 27)
	p("ld_booth", 36, 32); p("ld_booth", 50, 32); p("int_kiosk_brand", 43, 33.4); p("ld_board", 43, 29.4, 0, 1.3)
	for q in [[38, 36], [48, 36], [43, 38.4]]: p("decor_bench", q[0], q[1])
	p("ld_luggage_0", 40, 35.6); p("ld_luggage_1", 46.6, 37.4); p("ld_cage", 33, 30)
	light(43, 33, L.WARM, 0.6, 7.0)
	var dk := room(38, 45, 11, 7, "airlock", "vx_int_bay_floor", 2)
	way([Vector2(43.5, 40), Vector2(43.5, 45)], 4)
	# shops along the lower platform, shutters half down
	var s1 := room(9, 30, 14, 8, "mess", "vx_int_floor_shop", 0)
	var s2 := room(63, 30, 15, 8, "store", "vx_int_floor_shop", 0)
	way([Vector2(16, 26.5), Vector2(16, 30.5)], 6, "vx_int_floor_shop"); way([Vector2(70.5, 26.5), Vector2(70.5, 30.5)], 6, "vx_int_floor_shop")
	p("int_noodlebar", 13, 32.4, 0, 1.3); p("decor_table_bar", 13, 35.4); p("decor_table_bar", 18, 35.4); p("decor_stool", 11.8, 35.8); p("decor_stool", 19.4, 35.6); p("fs_spit", 20.4, 32); p("decor_neon_noodle", 19, 31.2)
	light(16, 33, L.RED, 0.7, 4.0)
	p("fs_wall_plain", 65.3, 31.0); p("fs_wall_plain", 75.8, 31.0)
	p("ld_stand_0", 66, 34); p("ld_sorted", 70.6, 34); p("int_counter", 75.4, 33.6); p("ld_luggage_1", 66.4, 36.4); p("int_clut_junk", 72, 36.4)
	light(70.5, 33.6, L.TEAL, 0.7, 4.0)
	# above: the works shed with a car over the pit, and the signal box
	var sg := room(58, 1, 15, 5, "office", "vx_int_floor_walk", 0)
	way([Vector2(70, 5), Vector2(70, 8.5)], 3)
	# a second way into each: round behind whoever holds the first
	way([Vector2(61, 5), Vector2(61, 8.5)], 3)
	way([Vector2(22.5, 34), Vector2(30, 34)], 3)
	way([Vector2(56, 34), Vector2(63.5, 34)], 3)
	p("rn_console", 63, 2.4, 0, 0.9); p("ph_screens", 68, 1.6); p("sc_atl_seat", 63, 4.4); p("int_terminal", 71.4, 2.2)
	light(64, 3.5, L.CYAN, 0.8, 4.0)
	# pillars, benches, people's things along both platforms
	for k in range(7): p("ld_pillar", 11 + k * 11.2, 11.2); light(11 + k * 11.2, 11.6, L.WHITE if k % 3 else L.WARM, 0.8, 4.5)
	for k in range(6): light(14 + k * 12, 23.6, L.WARM if k % 3 else L.WHITE, 0.75, 4.2)
	for q in [[15, 10.6], [27, 10.6], [37.6, 10.6], [49, 10.6], [77, 10.6], [24, 24.6], [30, 24.6], [61, 24.6], [78, 24.6]]: p("decor_bench", q[0], q[1])
	for q in [[19, 12.4], [40, 12], [52, 12.8], [28, 23.6], [66, 24.4]]: p("ld_luggage_0", q[0], q[1])
	p("int_vending", 32.4, 9.2); p("int_vending", 33.7, 9.2); p("int_vending", 58, 9.2); p("int_planter_big", 45, 11); p("fs_trolley", 73, 12); p("sg_grav_grill", 16, 28.6 , 0, 1.0, 30, 20); p("sg_lost_property", 70.5, 28.6, 0, 1.0, 30, 20)
	p("int_clut_junk", 59, 22.6); p("dw_heap_0", 53, 23.4)
	p("int_locker", 40, 46.2); p("int_locker", 41.4, 46.2); p("int_crate_2x2", 47, 49)
	out = [["vx_sm_tram_l", 90.56, 15.45, 0.7], ["vx_sm_tram_r", 94.24, 18.55, 0.7]]
	open = [Rect2(-3, 13, 6, 10), Rect2(85, 13, 8, 10)]
	_place(88, 53, dk, rooms.size() - 1)
	easy = [Rect2i(24, 0, 64, 53), 6, Vector2(26, 18)]

# --------------------------------------------------- the observatory

func scope():
	tint = Color("#4d5270"); lamp = [L.COLD, L.CYAN]
	hall = "vx_int_floor_walk"; back = "vx_sc_umb_wall"
	var c := Vector2(48, 17)
	# a dome, and a crescent gallery hugging its south side
	var dome := disc(c.x, c.y, 11.5, "office", "vx_rf_marble")
	for a in range(-18, 199):
		var q := c + Vector2.from_angle(deg_to_rad(a)) * 17.0
		disc(q.x, q.y, 2.2, "", hall)
	for a in [35, 145]:
		way([c + Vector2.from_angle(deg_to_rad(a)) * 10.0, c + Vector2.from_angle(deg_to_rad(a)) * 16.0], 3)
	# a second way into each: round behind whoever holds the first
	way([Vector2(48, 27), Vector2(48, 33)], 3)
	# rooms on the tips of the crescent
	var tipw := disc(29, 12.5, 5.6, "mess", "vx_rf_carpet")
	var tipe := disc(67, 12.5, 5.6, "store", "vx_int_floor_shop")
	# the neck down to the dock, cabins left and right by turns
	way([Vector2(48, 33), Vector2(48, 52)], 3)
	var c1 := room(37, 37, 9, 6, "hab", "vx_rf_parquet", 1)
	var c2 := room(51, 41, 9, 6, "hab", "vx_rf_parquet", 1)
	way([Vector2(45, 40), Vector2(47.5, 40)], 2); way([Vector2(49, 44), Vector2(52, 44)], 2)
	var dk := room(43, 50, 11, 8, "airlock", "vx_int_bay_floor", 2)
	# an arm of its own for the dishes, broken off half way
	way([Vector2(34, 27), Vector2(20, 36)], 3, "vx_rn_walk")
	var ds := disc(14, 39, 7.0, "engine", "vx_rn_walk")
	way([Vector2(62, 27), Vector2(74, 34)], 3, "vx_rn_walk")
	breaches = [Vector2(74, 34)]
	# telescope
	p("int_platform_hero", 48, 15.4, 0, 1.9, 0, -60); p("wk_condor_scope", 48.4, 14.0, -60, 1.7, 26.0, 40)
	p("sc_atl_console", 43, 22.4); p("sc_atl_console", 53, 22.4); p("rf_drawing", 41, 14.4, 90); p("rf_drawing", 55.4, 14.4, 90); p("at_bookshelf", 44, 9); p("at_bookshelf", 52, 9); p("at_bookshelf", 47, 7.6); p("at_bookshelf", 49.6, 7.6)
	light(48, 16, L.CYAN, 0.5, 8.0); light(41, 22, L.WARM, 0.7, 3.5); light(55, 22, L.WARM, 0.7, 3.5)
	# west tip: the orrery room, east tip: the plate library
	p("wo_orrery_base", 29, 12.6, 0, 0.62); p("wo_orrery_column", 29, 12.6, 0, 0.95, 6, 4); p("wo_orrery_sun", 29, 12.4, 0, 0.6, 34, 8); p("wo_orrery_p2", 31.4, 13.6, 0, 0.7, 24, 12); p("wo_orrery_p1", 26.6, 11.4, 0, 1, 24, 2)
	light(29, 12.5, L.WARM, 1.0, 5.5)
	for k in range(3): p("fs_wall_plates", 64.2 + k * 2.6, 9.0 if k == 1 else 9.6)
	p("rf_drawing", 67, 12.6); p("ld_easel", 63.8, 13); p("ld_stand_1", 70, 14); p("decor_lamp_floor", 70.6, 11)
	light(67, 12.5, L.WARM, 0.9, 5.0)
	# the gallery: windows to the stars, seats
	for a in [15, 60, 90, 120, 165]:
		var q := c + Vector2.from_angle(deg_to_rad(a)) * 17.2
		p("at_telescope" if a % 60 == 0 else "decor_bench", q.x, q.y); light(q.x, q.y, L.COLD, 0.8, 4.0)
	# cabins
	p("sc_umb_bunk", 38.6, 39.2); p("decor_table_round", 41.4, 40.4); p("at_bookshelf", 42.4, 37.8); p("sf_tea_0", 43.6, 41.6)
	p("sc_umb_bunk", 58.6, 43.2); p("at_music", 55, 41.8); p("at_chair_e", 54, 44.6); p("decor_rug", 55.6, 44.8)
	light(41, 40, L.WARM, 0.9, 3.6); light(55.6, 44, L.WARM, 0.9, 3.6); light(48, 46, L.COLD, 0.8, 4.0)
	# dishes
	p("om_dish", 14, 38, 0, 1.25); p("int_clut_cables", 9.4, 42); p("int_clut_cables", 18.4, 42.4); p("sc_atl_console", 17.6, 35); light(14, 40, L.RED, 0.6, 5.0); light(24, 33, L.COLD, 0.6, 4.0)
	p("int_locker", 45, 51.4); p("int_crate_2x2", 52, 55.2); light(48.5, 54, L.WARM, 0.8, 4.5)
	out = [["vx_om_dish", 82, 40, 0.6], ["vx_dw_chunk_0", 77.6, 36.4, 0.2], ["vx_dw_rib", 78, 32, 1.1]]
	open = [Rect2(71.4, 30, 12, 10)]
	_place(90, 60, dk, dome)
	easy = [Rect2i(22, 0, 56, 60), 0, Vector2(24, 33.5)]

# ------------------------------------------------------- the reactor

func core():
	tint = Color("#6a4038"); lamp = [L.SODIUM, L.WARM]
	hall = "vx_int_floor_walk"; back = "vx_sc_war_wall"
	var ck := room(32, 17, 24, 18, "hub", "vx_int_bay_floor", 4)
	var pm := room(5, 14, 17, 16, "engine", "vx_rn_walk", 1)
	var tb := room(62, 18, 23, 13, "engine", "vx_int_bay_floor", 1)
	var ct := room(35, 3, 18, 8, "office", "vx_int_floor_walk", 1)
	var fu := room(62, 38, 16, 10, "store", "vx_int_bay_floor", 1)
	var su := room(36, 39, 16, 7, "hab", "vx_int_floor_dark", 1)
	var dk := room(38, 50, 12, 7, "airlock", "vx_int_bay_floor", 2)
	way([Vector2(44, 10.5), Vector2(44, 17.5)], 3); way([Vector2(44, 34.5), Vector2(44, 39.5)], 4); way([Vector2(44, 45.5), Vector2(44, 50.5)], 3)
	way([Vector2(21.5, 23), Vector2(32.5, 23)], 4); way([Vector2(55.5, 25), Vector2(62.5, 25)], 4)
	way([Vector2(70, 30.5), Vector2(70, 38.5)], 3)
	# a second way into each: round behind whoever holds the first
	way([Vector2(13, 14.5), Vector2(13, 7), Vector2(35.5, 7)], 3)
	way([Vector2(70, 18.5), Vector2(70, 7), Vector2(52.5, 7)], 3)
	way([Vector2(51.5, 43), Vector2(62.5, 43)], 3)
	# the cooling run round the outside, open to space at its corner
	way([Vector2(13, 29.5), Vector2(13, 42.5), Vector2(36.5, 42.5)], 3, "vx_rn_walk")
	breaches = [Vector2(13, 41.5)]
	light(13, 41, L.COLD, 1.0, 4.5); light(24, 42, L.RED, 0.7, 3.5); light(13, 34, L.SODIUM, 0.7, 3.5)
	# the core, still warm
	for yy in range(21, 31):
		for xx in range(39, 49):
			fl[Vector2i(xx, yy)] = "vx_int_floor_hazard" if yy in [21, 30] or xx in [39, 48] else "vx_rn_grate"
	p("dw_reactor", 44, 25.6, 0, 1.25)
	for x in [36, 52]:
		for y in [21, 31]: p("rn_lamp", x, y)
	p("bd_tanks", 38, 18.6); p("bd_tanks", 49.6, 18.6); p("sc_war_console", 35, 26, 90); p("sc_war_console", 53, 28, -90); p("int_clut_pipes", 36.5, 33.4); p("int_clut_canisters", 50.6, 33.2)
	light(44, 26, Color(0.35, 0.85, 1.0), 1.1, 8.0)
	for q in [[36, 21], [52, 21], [36, 31], [52, 31]]: light(q[0], q[1], L.SODIUM, 0.7, 4.0)
	# pump hall: three in a row and their valves
	for k in range(3): p("rn_pump", 9.6, 17.4 + k * 4.2); p("rn_valve", 15.8, 17.6 + k * 4.2)
	p("rn_tank", 19.6, 16); p("rn_tank", 19.6, 27.8)
	for y in [17, 25]: light(10, y, L.SODIUM, 0.9, 5.0); light(17, y, L.WARM, 0.8, 4.0)
	# turbine hall: two long machines
	for y in [21.6, 27.8]:
		p("ph_engine", 68, y); p("ph_engine", 74.6, y)
	p("rn_rack", 81.6, 20); p("int_clut_barrels", 81.8, 28.4); p("int_terminal", 80.6, 24)
	light(67, 24, L.WARM, 1.0, 6.0); light(76, 24, L.WARM, 1.0, 6.0)
	# control room looks down on the core
	p("ph_screens", 40, 3.9); p("ph_screens", 48, 3.9); p("rn_console", 40.4, 6.4); p("rn_console", 47.6, 6.4)
	for x in [39, 42, 46.4, 49.4]: p("sc_war_seat", x, 8.2)
	light(40, 6.6, L.TACTICAL, 0.6, 4.0); light(48, 6.6, L.WARM, 0.8, 4.0)
	# suits and showers
	for k in range(6): p("sc_war_locker", 37.6 + k * 1.3, 40.2)
	p("sc_war_bench", 39.6, 42.6); p("int_med_station", 49.6, 40.2); p("sc_war_bench", 48.6, 44); light(40, 42, L.WARM, 0.9, 4.5); light(49, 42, L.WARM, 0.8, 4.0)
	# fuel store
	p("rn_fuel", 65.4, 41.6); p("rn_rack", 66, 46.4); p("rn_rack", 72, 46.4); p("cs_hot_1", 75.6, 41); p("cs_hot_2", 75.6, 42.6); light(70, 43, L.HAZARD, 0.9, 5.5)
	p("int_locker", 40, 51.4); p("int_crate_2x2", 47.6, 54.4); light(44, 53, L.WARM, 0.8, 4.0)
	_place(90, 59, dk, ct)
	easy = [Rect2i(0, 0, 61, 59), 3, Vector2(58, 25)]
