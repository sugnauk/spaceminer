extends RefCounted
## Sketch: hand drawn deserted stations. Tile units. Furnished with models the game has.
const V := preload("res://src/art/vx_vary.gd")
const L := preload("res://src/art/interior_light.gd")
const T := 24.0
var b := {}
var tiles := {}
var fl := {}          # tile -> floor model
var pcs: Array = []   # [model, x, y, angle, scale, lift, order add]
var out: Array = []   # pieces adrift outside
var pools: Array = [] # [x, y, colour, strength, radius]
var hall := "vx_int_floor_walk"
var back := "vx_int_hull_ew"
var tint := Color("#5a4a40")
var lamp: Array = [L.WARM, L.COLD]

static func on() -> String:
	return OS.get_environment("DPLAN")

static func make(n: String):
	var s = load("res://src/stations/sk_dead.gd").new()
	s.b = {"rooms": [], "doors": [], "links": [], "breaches": [], "pockets": []}
	s.call(n)
	return s

func plan(w: int, h: int, start: int, goal: int) -> void:
	b.w = w; b.h = h; b.start = start; b.goal = goal; b.theme = "derelict"; b.tiles = tiles
	var d := []
	for i in range(b.rooms.size()): d.append(1 if i != start else 0)
	d[goal] = 3
	b.dist = d; b.grid = Vector2i(4, 3)

func set_t(x: int, y: int, f: String):
	tiles[Vector2i(x, y)] = 1
	fl[Vector2i(x, y)] = f

func room(x: int, y: int, w: int, h: int, kind: String, f: String, cut := 0) -> int:
	for j in range(h):
		for i in range(w):
			var c := mini(i, w - 1 - i) + mini(j, h - 1 - j)
			if c >= cut: set_t(x + i, y + j, f)
	b.rooms.append({"r": Rect2i(x, y, w, h), "kind": kind, "big": w * h > 200, "shape": "open", "cut": Rect2i(), "cols": []})
	return b.rooms.size() - 1

func disc(cx: float, cy: float, r: float, kind: String, f: String, r0 := 0.0) -> int:
	for y in range(int(cy - r) - 1, int(cy + r) + 2):
		for x in range(int(cx - r) - 1, int(cx + r) + 2):
			var d := Vector2(x + 0.5 - cx, y + 0.5 - cy).length()
			if d < r and d >= r0: set_t(x, y, f)
	if kind == "": return -1
	var q := int(r * 0.7)
	b.rooms.append({"r": Rect2i(int(cx) - q, int(cy) - q, q * 2, q * 2), "kind": kind, "big": r > 7, "shape": "open", "cut": Rect2i(), "cols": []})
	return b.rooms.size() - 1

func way(pts: Array, wide: int, f := "", keep := true):
	if f == "": f = hall
	for k in range(pts.size() - 1):
		var a: Vector2 = pts[k]
		var c: Vector2 = pts[k + 1]
		var n := int(ceil(a.distance_to(c) * 3.0)) + 1
		for s in range(n + 1):
			var o := Vector2i((a.lerp(c, float(s) / n) - Vector2(wide, wide) * 0.5 + Vector2(0.5, 0.5)).floor())
			for y in range(wide):
				for x in range(wide):
					var q := o + Vector2i(x, y)
					if keep and tiles.has(q): continue
					set_t(q.x, q.y, f)

func p(n: String, x: float, y: float, a := 0.0, sc := 1.0, lift := 0.0, o := 0.0):
	pcs.append(["vx_" + n, x, y, deg_to_rad(a), sc, lift, o])

## a row of the same thing, on purpose
func row(n: String, x: float, y: float, dx: float, dy: float, k: int, a := 0.0):
	for i in range(k): p(n, x + dx * i, y + dy * i, a)

func light(x: float, y: float, c: Color, k := 0.9, r := 4.5):
	pools.append([x, y, c, k, r])

# ---------------------------------------------------------------- 1 the farm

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
	var h1 := room(20, 31, 14, 8, "mess", "vx_rf_plank" if false else "vx_int_floor_shop", 1)
	var h2 := room(38, 31, 10, 17, "store", "vx_pr_rock_floor", 1)
	var h3 := room(52, 31, 11, 9, "hab", "vx_int_floor_plaza_v2_gilt", 1)
	var dome := disc(79, 26, 10.5, "hub", "vx_pr_rock_floor")
	var vault := room(74, 3, 11, 8, "engine", "vx_int_bay_floor", 2)
	for d in [[18, 22, 24], [32.5, 22, 24], [47, 22, 24], [60.5, 22, 24]]:
		way([Vector2(d[0], d[1] - 0.5), Vector2(d[0], d[2] + 0.5)], 3)
	for d in [27, 43, 57.5]:
		way([Vector2(d, 28), Vector2(d, 31.5)], 3)
	way([Vector2(79.5, 10), Vector2(79.5, 17)], 3)
	for q in [[17.5, 6, 23], [32, 10, 23], [46.5, 4, 23], [60, 11, 23], [42.5, 30, 46]]:
		for yy in range(int(q[1]), int(q[2])):
			for xx in [int(q[0]), int(q[0]) + 1]: fl[Vector2i(xx, yy)] = "vx_rn_walk"
	# wheat gone wild
	for r in range(4):
		for c in range(2):
			p("ob_grain", 15.6 + c * 4.8, 7.5 + r * 3.6)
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
		p("fl_dead", 58.3, 12.2 + r * 3.4); p("fl_c_frost", 60.6, 13 + r * 3); p("ob_stubble", 62.4, 12 + r * 3.5)
	b.breaches.append(Vector2(60.5, 10.5))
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
	p("at_rug", 57.5, 36.6); p("decor_sofa", 55, 38.4); p("decor_table_coffee", 57.4, 36.6); p("at_plant", 61.4, 38.6); p("sf_cat_a", 57.6, 38)
	# the dome: a pond and the one old tree
	p("wo_moon_base", 79, 25.0) if false else p("fl_pond", 76.2, 28.8)
	p("fl_jungle", 79.4, 23.4, 0, 1.5); p("fl_palm", 73, 23); p("fl_palm", 85, 27.6); p("fl_bamboo", 72.4, 27); p("fl_fern", 82.6, 21.2)
	p("fl_reeds", 74.0, 30.4); p("fl_fern", 84.4, 23.2); p("decor_bench", 80.4, 31.4); p("fl_bloom", 82.6, 32); p("fl_tallgrass", 75.4, 20); p("fl_tallgrass", 81, 28.8)
	for q in [[73.4, 20.4], [77, 18.4], [84.6, 20.6], [87, 24.6], [71.4, 25], [72, 30.6], [77.6, 33.2], [84.6, 31], [86.6, 28.6], [76, 24.6], [82, 26.2]]:
		var n := int(q[0] * 10 + q[1]) % 5
		p(["fl_fern", "fl_tallgrass", "fl_broad", "fl_bloom", "fl_bamboo"][n], q[0], q[1])
	for q in [[75, 22], [78.4, 21], [81.6, 24.4], [77.6, 26.6], [83.4, 29.4], [79.6, 30], [74, 27.6], [85.6, 26]]: p("fl_c_clover" if int(q[0]) % 2 else "fl_c_moss", q[0], q[1])
	light(79, 25, L.SOFT, 1.0, 8.0); light(74, 22, L.SOFT, 0.6, 4.5); light(85, 29, L.SOFT, 0.6, 4.5)
	# seed store
	for k in range(4): p("sj_none" if false else "int_rack", 76 + k * 2.2, 4.4)
	p("int_clut_sacks", 76, 8.6); p("int_clut_sacks", 83, 8.8); p("int_crate_2x2", 82.6, 6.6); p("int_crate_1x2", 76.2, 6.6)
	# landing: crates of the last harvest
	p("int_fuel_cart", 7.4, 36.4); p("int_crate_2x2", 13.6, 36.4); p("int_crate_2x2", 13.6, 38); p("int_clut_sacks", 7.2, 40)
	# grass creeping down the spine
	for q in [[16, 26.6], [23, 25], [31, 27], [45, 25.2], [46.6, 26.8], [49, 25.4], [64, 26.8], [68, 25.2]]:
		p("fl_c_moss" if int(q[0]) % 2 else "fl_c_tuft", q[0], q[1])
	p("wd_belt" if false else "ob_belt", 38, 25.0); p("int_loader_bot", 53.4, 25.2)
	plan(92, 50, dk, vault)

# ------------------------------------------------------------ 2 the shipyard

func yard():
	tint = Color("#7a6034"); lamp = [L.HAZARD, L.WHITE]
	hall = "vx_rn_walk"; back = "vx_rn_wall" if false else "vx_int_hull_ew"
	var dk := room(4, 40, 12, 8, "airlock", "vx_int_bay_floor", 2)
	var dock := room(20, 13, 58, 21, "hub", "vx_int_hangar_deck", 0)
	way([Vector2(10, 40), Vector2(10, 7), Vector2(66, 7)], 3)
	way([Vector2(10, 37), Vector2(74, 37)], 3)
	way([Vector2(11, 23.5), Vector2(20, 23.5)], 5, "vx_int_bay_floor")
	for x in [30, 60]: way([Vector2(x, 8), Vector2(x, 13.5)], 3)
	for x in [26, 48, 70]: way([Vector2(x, 33.5), Vector2(x, 36)], 3)
	var pl := room(14, 1, 0, 0, "", "") if false else -1
	var plate := room(3, 14, 5, 14, "store", "vx_int_bay_floor", 1)
	way([Vector2(8, 21), Vector2(9.5, 21)], 3)
	var paint := room(33, 40, 13, 9, "engine", "vx_int_bay_floor", 1)
	var crew := room(52, 40, 14, 8, "mess", "vx_int_floor_shop", 1)
	way([Vector2(39.5, 38), Vector2(39.5, 40.5)], 3); way([Vector2(59, 38), Vector2(59, 40.5)], 3)
	var office := room(68, 2, 15, 8, "office", "vx_int_floor_plaza", 2)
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
	p("sm_scaffold", 42, 17.6); p("sm_scaffold", 50, 17.6); p("dw_engine", 27, 23.4, 90); p("dw_rib", 62, 23.4); p("dw_rib", 64.4, 23.4); p("dw_rib", 66.8, 23.4)
	p("fs_welder" , 53, 18.4); p("bd_rack", 23, 14.6); p("bd_tanks", 33.6, 15); p("bd_tanks", 72, 32)
	p("dw_hull_0", 44, 31.8); p("dw_hull_1", 47, 32); p("dw_hull_2", 50.2, 31.6); p("int_ship_engine", 40, 31.6, 0, 1.4)
	p("int_loader_bot", 56.6, 31.6); p("sm_hoist", 36, 31.4); p("dw_sled", 62.4, 15); p("int_crate_2x2", 65.6, 14.6); p("int_crate_2x2", 67.2, 14.6)
	for y in range(17, 30, 2): p("int_bay_edge", 77.2, y, 90)
	for y in [14, 32]: b.breaches.append(Vector2(77.5, y))
	light(77, 23, L.COLD, 1.0, 6.0)
	# plate store
	for k in range(4): p("rn_rack" if false else "dw_hull_%d" % (k % 3), 5.4, 16 + k * 2.9)
	# paint shop
	p("at_paint_arm_w", 36, 43.4); p("at_paint_arm_e", 43, 43.4); p("ship_skiff_bare", 39.6, 44.8, 0, 1.0); p("at_paint_rack", 36, 41.2); p("at_paint_rack", 43.4, 41.2); p("int_clut_barrels", 34.8, 47); p("int_clut_barrels", 44, 47)
	light(39.6, 44, L.CYAN, 0.8, 4.5)
	# canteen
	p("int_galley", 55, 41.4); p("int_vending", 57.6, 41.2); p("sc_opt_table", 55, 44.4); p("sc_opt_table", 60.4, 44.4); p("sc_opt_table", 57.6, 46.4); p("sc_opt_locker", 63.4, 41.4); p("sc_opt_locker", 64.6, 41.4)
	# design office: the ship as she was meant to be
	p("at_holo_table", 75.5, 6.4); p("wo_printer_ship", 75.5, 6.2, 0, 0.9, 14.0, 20.0); p("rf_drawing", 71, 4.2); p("rf_drawing", 80, 4.2); p("sc_atl_console", 71, 7.6); p("decor_shelf", 75.6, 3.2)
	light(75.5, 6, L.CYAN, 0.9, 4.0)
	# landing
	p("int_locker", 6.4, 41.2); p("int_locker", 7.8, 41.2); p("int_crate_2x2", 13.8, 45); p("int_fuel_cart", 6.6, 45.4)
	p("int_clut_cables", 28, 36.4); p("int_clut_pipes", 44, 36.2); p("int_clut_junk", 20, 7); p("int_clut_crates", 45, 6.6); p("int_clut_barrels", 10, 30)
	open = [Rect2(77.6, 12, 14, 24)]
	plan(86, 51, dk, office)
	out = [["vx_dw_hull_1", 81.4, 20, 0.5], ["vx_dw_chunk_0", 82.4, 28, 1.2]]

# ------------------------------------------------------- 3 the broken street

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
	b.breaches = [Vector2(38, 19), Vector2(50, 24)]
	# east half, knocked eight tiles down the hill and still going up
	way([Vector2(50, 26), Vector2(78, 13)], 5, "vx_int_floor_plaza")
	var f4 := room(48, 31, 11, 8, "hab", wood, 0)
	var f5 := room(52, 8, 10, 9, "hab", wood, 0)
	var f6 := room(66, 24, 13, 9, "hab", "vx_rf_carpet", 0)
	var plant := room(76, 2, 11, 9, "engine", "vx_int_bay_floor", 2)
	way([Vector2(53, 27), Vector2(53, 32)], 3); way([Vector2(58, 16), Vector2(61, 21)], 3); way([Vector2(69, 18), Vector2(72, 25)], 3); way([Vector2(79, 14), Vector2(81, 10)], 3)
	# flat 1: a family. two beds, toys
	p("decor_bed", 4, 27.4); p("decor_bed", 6, 27.4); p("decor_table_round", 9.4, 28); p("sf_fort", 4.4, 31.4); p("decor_rug", 8, 31); p("sf_knit", 10, 31.6); p("decor_shelf", 10, 26)
	# flat 2: books, a piano
	p("ld_piano", 17.6, 17.6); p("at_bookshelf", 21, 15.8); p("at_bookshelf", 23.4, 15.8); p("at_chair_e", 22.6, 19); p("at_side", 24, 18.4); p("at_lamp", 24, 20.4); p("sf_books", 17.2, 21)
	# flat 3: a cook
	p("at_kitchen", 24, 38.4); p("at_dining", 28.6, 41.6); p("decor_plant" if false else "at_plant", 31, 38.6); p("decor_sofa", 23.4, 43.4); p("at_media", 23.4, 41.2)
	# corner shop
	p("int_counter", 37, 31.4); p("fs_larder", 39.6, 30.4); p("fs_produce", 36, 35.4); p("int_vending", 34.4, 30.4); p("fs_trolley", 40, 34.6); p("ld_luggage", 38.4, 36.6)
	light(37.5, 33, L.TEAL, 0.6, 3.6)
	# flat 4: plants everywhere
	p("decor_bed", 57.4, 33.4); p("at_tree", 50, 33.6); p("decor_palm", 52.4, 37.6); p("decor_fern", 55.4, 37.6); p("decor_vines", 50, 37); p("decor_cactus", 57.4, 37.4); p("decor_table_coffee", 53.4, 35.4)
	# flat 5: a workshop at home
	p("at_workbench", 54.6, 9.6); p("at_tool_cart", 57.6, 9.8); p("sf_bike", 59.6, 12.4); p("decor_bed", 53.4, 14); p("int_clut_junk", 57, 14.4); p("decor_ship_model", 60.6, 9.6)
	# flat 6: the nursery school
	p("at_beanbag", 68.4, 28); p("at_beanbag", 70.4, 30.4); p("at_beanbag", 76.4, 28.4); p("sf_mouse", 73, 30); p("at_rug", 72.6, 28.8); p("sf_books", 69, 25.4); p("at_bookshelf", 72, 25); p("at_bookshelf", 75, 25); p("decor_table_round", 77, 31); p("decor_stool", 75.6, 31.4)
	# plant room
	p("rf_tank", 79, 3.8); p("rf_tank", 83, 3.8); p("rn_valve" if false else "bd_tanks", 78.6, 7); p("int_clut_pipes", 84, 8.8)
	# the street: lamps, planters, washing
	for q in [[13, 36.4], [20, 31.4], [28, 25.8], [56, 23.2], [66, 18.6], [74, 14.8]]:
		p("ob_lamppost" , q[0], q[1] - 1.2); light(q[0], q[1] - 0.6, L.WARM, 1.0, 5.0)
	p("rf_washing", 24.4, 26.6); p("rf_washing", 63, 18); p("at_planter", 16, 36.8); p("at_planter", 60, 24); p("decor_bench", 31.4, 24.6); p("ld_luggage", 34.4, 22.8); p("int_clut_junk", 12, 40.6); p("rf_garden", 71, 18.4)
	for f in [[7, 29], [20, 19], [26.5, 41], [53, 35], [57, 12], [72, 28]]: light(f[0], f[1], L.SOFT, 0.75, 4.5)
	p("int_locker", 5, 44.4); p("int_bench", 8, 44.4); p("int_crate_2x2", 12, 48)
	out = [["vx_dw_chunk_0", 44, 13, 0.4], ["vx_dw_chunk_1", 42, 26.6, 2.0], ["vx_decor_sofa", 45.6, 16.6, 0.8], ["vx_dw_hull_0", 46.6, 30, 0.7], ["vx_decor_bed", 42.6, 9.6, 2.2], ["vx_dw_chunk_2", 47.4, 9, 0.2], ["vx_at_plant", 41, 31, 0.0], ["vx_dw_rib", 44.6, 35.6, 1.0], ["vx_at_bookshelf", 44.4, 21.4 - 4.2, -0.5]]
	open = [Rect2(38.6, 14, 11.4, 13)]
	plan(90, 53, dk, plant)

# --------------------------------------------------------- 4 the tram stop

func tram():
	tint = Color("#4a5f74"); lamp = [L.WHITE, L.WARM]
	hall = "vx_int_floor_plaza"; back = "vx_int_wall_back"
	# two platforms with the track bed between them, torn off at both ends
	var up := room(4, 8, 80, 7, "hub", "vx_int_floor_plaza", 0)
	for x in range(1, 87):
		for y in range(15, 21): set_t(x, y, "vx_int_floor_dark")
	var low := room(8, 21, 74, 6, "hub", "vx_int_floor_plaza", 0)
	for x in range(4, 84): fl[Vector2i(x, 14)] = "vx_int_floor_line"
	for x in range(8, 82): fl[Vector2i(x, 21)] = "vx_int_floor_line"
	b.breaches = [Vector2(2, 18), Vector2(86, 18)]
	for k in range(76):
		p("sm_rail", 2.0 + k * 1.1, 17.9, 0, 1, 0, -90)
	# trams: one at the stop, one off its rail through the platform edge, one split
	p("sm_tram", 20, 17.6); p("sm_tram", 30.4, 17.6)
	p("sm_tram_white", 54, 20.2, 22); p("sm_tram_white", 72, 17.6)
	# the ticket hall: a half round under the lower platform
	for y in range(27, 42):
		for x in range(28, 58):
			if Vector2((x + 0.5 - 43) / 14.5, (y + 0.5 - 27) / 14.0).length() < 1.0: set_t(x, y, "vx_rf_marble")
	b.rooms.append({"r": Rect2i(34, 28, 18, 9), "kind": "lobby", "big": true, "shape": "open", "cut": Rect2i(), "cols": []})
	var th := 2
	p("ld_booth", 36, 32); p("ld_booth", 50, 32); p("int_kiosk_brand", 43, 33.4); p("ld_board", 43, 29.4, 0, 1.3)
	for q in [[38, 36], [48, 36], [43, 38.4]]: p("decor_bench", q[0], q[1])
	p("ld_luggage", 40, 35.6); p("ld_luggage", 46.6, 37.4); p("ld_lost" if false else "ld_cage", 33, 30)
	light(43, 33, L.WARM, 0.6, 7.0)
	var dk := room(38, 45, 11, 7, "airlock", "vx_int_bay_floor", 2)
	way([Vector2(43.5, 40), Vector2(43.5, 45)], 4)
	# shops along the lower platform, shutters half down
	var s1 := room(9, 30, 14, 8, "mess", "vx_int_floor_shop", 0)
	var s2 := room(63, 30, 15, 8, "store", "vx_int_floor_shop", 0)
	way([Vector2(16, 26.5), Vector2(16, 30.5)], 6, "vx_int_floor_shop"); way([Vector2(70.5, 26.5), Vector2(70.5, 30.5)], 6, "vx_int_floor_shop")
	p("int_noodlebar", 13, 32.4, 0, 1.3); p("decor_table_bar", 13, 35.4); p("decor_table_bar", 18, 35.4); p("decor_stool", 11.8, 35.8); p("decor_stool", 19.4, 35.6); p("fs_spit", 20.4, 32); p("decor_neon_noodle", 19, 31.2)
	light(16, 33, L.RED, 0.7, 4.0)
	for k in range(3): p("fs_wall_plain", 65.4 + k * 5 * 0.8, 31.0)
	p("ld_stand", 66, 34); p("ld_sorted", 70.6, 34); p("int_counter", 75.4, 33.6); p("ld_luggage", 66.4, 36.4); p("int_clut_junk", 72, 36.4)
	light(70.5, 33.6, L.TEAL, 0.7, 4.0)
	# above: the works shed with a car over the pit, and the signal box
	var shed := room(10, 0, 0, 0, "", "") if false else -1
	var sg := room(58, 1, 15, 5, "office", "vx_int_floor_walk", 0)
	way([Vector2(70, 5), Vector2(70, 8.5)], 3)
	p("rn_console", 63, 2.4, 0, 0.9); p("ph_screens", 68, 1.6); p("sc_atl_seat", 63, 4.4); p("int_terminal", 71.4, 2.2)
	light(64, 3.5, L.CYAN, 0.8, 4.0)
	# pillars, benches, people's things along both platforms
	for k in range(7): p("ld_pillar", 11 + k * 11.2, 11.2); light(11 + k * 11.2, 11.6, L.WHITE if k % 3 else L.WARM, 0.8, 4.5)
	for k in range(6): light(14 + k * 12, 23.6, L.WARM if k % 3 else L.WHITE, 0.75, 4.2)
	for q in [[15, 10.6], [27, 10.6], [37.6, 10.6], [49, 10.6], [77, 10.6], [24, 24.6], [30, 24.6], [61, 24.6], [78, 24.6]]: p("decor_bench", q[0], q[1])
	for q in [[19, 12.4], [40, 12], [52, 12.8], [28, 23.6], [66, 24.4]]: p("ld_luggage", q[0], q[1])
	p("int_vending", 32.4, 9.2); p("int_vending", 33.7, 9.2); p("int_vending", 58, 9.2); p("int_planter_big", 45, 11); p("st_cart" if false else "fs_trolley", 73, 12); p("sg_grav_grill", 16, 28.6 , 0, 1.0, 30, 20); p("sg_lost_property", 70.5, 28.6, 0, 1.0, 30, 20)
	p("int_clut_junk", 59, 22.6); p("dw_heap_0", 53, 23.4)
	p("int_locker", 40, 46.2); p("int_locker", 41.4, 46.2); p("int_crate_2x2", 47, 49)
	out = [["vx_sm_tram", 92.4, 17, 0.7]]
	open = [Rect2(-3, 13, 6, 10), Rect2(85, 13, 8, 10)]
	plan(88, 53, dk, b.rooms.size() - 1)

# ------------------------------------------------------- 5 the observatory

func scope():
	tint = Color("#4d5270"); lamp = [L.COLD, L.CYAN]
	hall = "vx_int_floor_walk_v2_gilt" if false else "vx_int_floor_walk"; back = "vx_sc_umb_wall"
	var c := Vector2(48, 17)
	# a dome, and a crescent gallery hugging its south side
	var dome := disc(c.x, c.y, 11.5, "office", "vx_rf_marble")
	for a in range(-18, 199):
		var q := c + Vector2.from_angle(deg_to_rad(a)) * 17.0
		disc(q.x, q.y, 2.2, "", hall)
	for a in [35, 145]:
		way([c + Vector2.from_angle(deg_to_rad(a)) * 10.0, c + Vector2.from_angle(deg_to_rad(a)) * 16.0], 3)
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
	b.breaches = [Vector2(74, 34)]
	# telescope
	p("int_platform_hero", 48, 15.4, 0, 1.9, 0, -60); p("om_observatory", 0, 0) if false else p("wk_condor_scope", 48.4, 14.0, -60, 1.7, 26.0, 40)
	p("wo_orrery_base", 0, 0) if false else p("sc_atl_console", 43, 22.4); p("sc_atl_console", 53, 22.4); p("rf_drawing", 41, 14.4, 90); p("rf_drawing", 55.4, 14.4, 90); p("at_bookshelf", 44, 9); p("at_bookshelf", 52, 9); p("at_bookshelf", 47, 7.6); p("at_bookshelf", 49.6, 7.6)
	light(48, 16, L.CYAN, 0.5, 8.0); light(41, 22, L.WARM, 0.7, 3.5); light(55, 22, L.WARM, 0.7, 3.5)
	# west tip: the orrery room, east tip: the plate library
	p("wo_orrery_base", 29, 12.6, 0, 0.8); p("wo_orrery_column", 29, 12.6, 0, 0.95, 6, 4); p("wo_orrery_sun", 29, 12.4, 0, 0.6, 34, 8); p("wo_orrery_p2", 31.4, 13.6, 0, 0.7, 24, 12); p("wo_orrery_p1", 26.6, 11.4, 0, 1, 24, 2)
	light(29, 12.5, L.WARM, 1.0, 5.5)
	for k in range(3): p("fs_wall_plates", 64.2 + k * 2.6, 9.0 if k == 1 else 9.6)
	p("rf_drawing", 67, 12.6); p("ld_easel", 63.8, 13); p("ld_stand", 70, 14); p("decor_lamp_floor", 70.6, 11)
	light(67, 12.5, L.WARM, 0.9, 5.0)
	# the gallery: windows to the stars, seats
	for a in [15, 60, 90, 120, 165]:
		var q := c + Vector2.from_angle(deg_to_rad(a)) * 17.2
		p("at_telescope" if a % 60 == 0 else "decor_bench", q.x, q.y); light(q.x, q.y, L.COLD, 0.8, 4.0)
	# cabins
	p("sc_umb_bunk", 38.6, 39.2); p("decor_table_round", 41.4, 40.4); p("at_bookshelf", 42.4, 37.8); p("sf_tea", 43.6, 41.6)
	p("sc_umb_bunk", 58.6, 43.2); p("at_music", 55, 41.8); p("at_chair_e", 54, 44.6); p("decor_rug", 55.6, 44.8)
	light(41, 40, L.WARM, 0.9, 3.6); light(55.6, 44, L.WARM, 0.9, 3.6); light(48, 46, L.COLD, 0.8, 4.0)
	# dishes
	p("om_dish", 14, 38, 0, 1.25); p("int_clut_cables", 9.4, 42); p("int_clut_cables", 18.4, 42.4); p("sc_atl_console", 17.6, 35); light(14, 40, L.RED, 0.6, 5.0); light(24, 33, L.COLD, 0.6, 4.0)
	p("int_locker", 45, 51.4); p("int_crate_2x2", 52, 55.2); light(48.5, 54, L.WARM, 0.8, 4.5)
	out = [["vx_om_dish", 82, 40, 0.6], ["vx_dw_chunk_0", 77.6, 36.4, 0.2], ["vx_dw_rib", 78, 32, 1.1]]
	open = [Rect2(71.4, 30, 12, 10)]
	plan(90, 60, dk, dome)

# ------------------------------------------------------------ 6 the reactor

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
	# the cooling run round the outside, open to space at its corner
	way([Vector2(13, 29.5), Vector2(13, 42.5), Vector2(36.5, 42.5)], 3, "vx_rn_walk")
	b.breaches = [Vector2(13, 41.5)]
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
	p("rn_fuel", 65.4, 41.6); p("rn_rack", 66, 46.4); p("rn_rack", 72, 46.4); p("cs_hot", 75.6, 41); p("cs_hot", 75.6, 42.6); light(70, 43, L.HAZARD, 0.9, 5.5)
	p("int_locker", 40, 51.4); p("int_crate_2x2", 47.6, 54.4); light(44, 53, L.WARM, 0.8, 4.0)
	plan(90, 59, dk, ct)

# ---------------------------------------------------------------- drawing

func floors(d):
	for key in tiles:
		var q: Vector2 = (Vector2(key) + Vector2(0.5, 0.5)) * T
		d.statics.append([V.tile(fl[key], key.x, key.y), q, 0.0, d.RUST_SLOT, 0.0, -10000.0 + q.y])

func furnish(d):
	d.props = d.props.filter(func(pr): return not is_open((pr[1] as Vector2) / T))
	if back != "vx_int_hull_ew":
		for pr in d.props:
			if str(pr[0]).begins_with("vx_int_hull_ew"):
				var k := Vector2i((pr[1] as Vector2) / T)
				var h := V.cell_hash(k.x, k.y, 3) % 100
				if back.begins_with("vx_int_wall_back"):
					var e := back.trim_prefix("vx_int_wall_back")
					pr[0] = back if h < 55 else "vx_int_wall_back_v%d%s" % [2 + h % 7, e]
				elif back.begins_with("vx_sc_"):
					pr[0] = back if h < 60 else back + "_v%d" % (2 + h % 2)
				else:
					pr[0] = V.tile(back, k.x, k.y)
	for q in pcs + out.map(func(o): return [o[0], o[1], o[2], o[3], 1.0, 0.0, 0.0]):
		var at := Vector2(q[1], q[2]) * T
		if d.vox.sprite(q[0]) == null:
			var o := absi(int(q[1] * 3.0) + int(q[2]))
			for k in [4, 3, 2, 1]:
				if d.vox.sprite("%s_%d" % [q[0], o % k]) != null:
					q[0] = "%s_%d" % [q[0], o % k]
					break
		if d.vox.sprite(q[0]) == null:
			print("MISSING ", q[0]); continue
		big.append([q[0], at, q[3], q[4], q[5], at.y + float(q[6])])
		var z: Vector2 = d.vox.size_of(q[0]) * float(q[4])
		if absf(sin(float(q[3]))) > 0.7: z = Vector2(z.y, z.x)
		if z.x < 200 and float(q[5]) == 0.0: d.solids.append(Rect2(at - z * 0.5, z))
	for l in pools: d.lamps.append(Vector2(l[0], l[1]) * T)

var big: Array = []
var open: Array = []
func is_open(q: Vector2) -> bool:
	return open.any(func(o): return (o as Rect2).has_point(q))


func draw(v, slot):
	for q in big: v.put(q[0], q[1], q[2], q[3], Color((slot) / 255.0, 0, 0, 1) if false else Color(0, 0, 0, 1), q[4], q[5])

func lamp_at(q: Vector2) -> Array:
	for l in pools:
		if q.distance_to(Vector2(l[0], l[1]) * T) < 1.0: return [l[2], l[3], l[4]]
	return [lamp[absi(int(q.x / T) + int(q.y / T)) % 2], 0.7, 4.0]
