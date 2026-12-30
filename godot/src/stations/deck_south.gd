extends "res://src/stations/site_art.gd"
## What lies south of a hangar's walkway (hangar.gd `room.south`): an open area
## of its own for each station style, on the same deck. Concord has an arrivals
## hall round a garden, the Clans a breakers' yard and a forge, the Swarm grown
## chambers, Free Port a bazaar with an auction floor, the colonies a garage
## with freight and a canteen, the Syndicate alleys between containers with a
## den at the end. You can walk all of it; nothing is for sale there.
##
## Drawn in deck tiles for a deck DRAWN wide (wider ones keep it in the
## middle), y down from the walkway's south edge, one function a style.
## Not at your base or on an outside mooring.

const Spots := preload("res://src/arcade/spots.gd")
const Race := preload("res://src/arcade/race_spot.gd")
const DRAWN := 94
const NAMES := {"white": "Arrivals hall", "clan": "Breakers' yard", "hive": "Brood chambers", "gilt": "Bazaar", "yard": "Garage and canteen", "dark": "Container alleys"}

var deck                    # the hangar
var style := ""
var deep := 0               # rows it adds to the deck
var plates: Array = []     # the floor: [model, where]
var outer: Array = []       # the solids round it, where there is no floor
var blocks: Array = []      # solid ground without a piece: rects in tiles

var races := false          # drones race here (arcade/race_spot.gd): the freight stands further back

func mm(n: String) -> String:
	return "vx_hg_%s_%s" % [style, n]

static func fits(r) -> bool:
	return not (r.external or r.home or r.aboard) and NAMES.has(str(r.kit.style))

func _init(r = null):
	if r == null:
		return
	deck = r
	style = str(r.kit.style)
	hall = mm("walk")
	races = style == "yard" and r.g != null and r.g.get("db") != null and Race.Courses.WHERE.has("hangar:" + str(r.g.db.systems[r.g.db.system_of(int(r.opts.get("wi", 0)))].key))
	call(style)
	# what a round room reaches over the walkway is not floor of ours
	var by := Vector2i((int(r.W) - DRAWN) / 2, 0)
	var t2 := {}
	var f2 := {}
	for q: Vector2i in tiles:
		if q.y >= 0:
			t2[q + by] = 1
			f2[q + by] = fl[q]
			deep = maxi(deep, q.y + 1)
	tiles = t2
	fl = f2
	for l in pcs + pools:
		l[1 if l[0] is String else 0] += by.x
	blocks = blocks.map(func(q): return Rect2(q.position + Vector2(by), q.size))

## Is the deck open to the south at column x (or `near` columns either side)?
func at(x: int, near := 0) -> bool:
	for k in range(x - near, x + near + 1):
		if tiles.has(Vector2i(k, 0)):
			return true
	return false

## A spot somewhere in it, in the hangar's units.
func spot(rng: RandomNumberGenerator) -> Vector2:
	var q: Vector2i = tiles.keys()[rng.randi() % tiles.size()]
	return (Vector2(q) + Vector2(0.5, deck.H + 0.5)) * T

func _deck(x: int, y: int, w: int, h: int, f: String, cut := 0):
	room(x, y, w, h, "", f, cut)

func ps(list: Array):
	for q in list:
		callv("p", q)

# ------------------------------------------------------------- the styles

# Concord: an arrivals hall, a half round of glass with a garden in the middle
func white():
	disc(47, 1, 17.5, "", mm("tile"))
	disc(47, 6.4, 7.0, "", mm("walk"))
	disc(47, 6.4, 5.2, "", "vx_sm_lawn")
	for a in [0.31, 0.5, 0.69]: p("cd_planter", 47 + cos(PI * a) * 14.6, 0.6 + sin(PI * a) * 14.6)
	p("cd_seats", 47, 13.0)
	ps([["at_tree", 47, 6.2, 0, 1.5], ["fl_birch", 44.4, 5.0], ["fl_birch", 49.8, 5.2], ["fl_fern", 45, 8.4], ["fl_bloom", 48.8, 8.6],
		["fl_fern", 50.3, 7.2], ["fl_bloom", 43.6, 7]])
	for s in [-1, 1]:
		ps([["ch_desk", 47 + s * 9.5, 2.4], ["cd_seats", 47 + s * 9.4, 6.6], ["cd_seats", 47 + s * 9.4, 8.4], ["int_banner", 47 + s * 7.2, 0.6],
			["int_banner", 47 + s * 11.8, 0.6], ["ld_luggage_0", 47 + s * 12.8, 4.2], ["fs_planter", 47 + s * 14.4, 6.2], ["at_plant", 47 + s * 14.8, 1.4]])
		# a quiet lounge either side
		disc(47 + s * 28, 0.0, 9.0, "", "vx_rf_parquet")
		ps([["at_sofa_n", 47 + s * 28, 5.6], ["at_coffee", 47 + s * 28, 3.8], ["at_plant", 47 + s * 24.6, 5.0], ["at_plant", 47 + s * 31.6, 5.0],
			["int_vending", 47 + s * 33.6, 1.2], ["int_vending", 47 + s * 32.4, 1.2], ["at_sofa_w", 47 + s * 25, 2.8]])
		light(47 + s * 28, 3, L.WARM, 1.0, 6.0)
	light(47, 6, L.SOFT, 1.0, 9.0); light(37, 6, L.SOFT, 0.9, 6.0); light(57, 6, L.SOFT, 0.9, 6.0); light(47, 14, L.WARM, 0.8, 6.0)

# Clans: the breakers' yard, a hulk being cut up, and the forge beside it
func clan():
	_deck(5, 0, 46, 15, mm("tile"), 0)
	_deck(22, 14, 22, 6, mm("tile"), 0)
	way([Vector2(51, 5.5), Vector2(57, 5.5)], 4, mm("tile"))
	_deck(57, 0, 24, 11, "vx_rn_floor", 0)
	_deck(62, 10, 14, 5, "vx_rn_floor", 1)
	for x in range(10, 46):
		fl[Vector2i(x, 2)] = mm("haz"); fl[Vector2i(x, 12)] = mm("haz")
	# the hulk: bow whole, middle to the ribs, engine out
	p("dw_engine", 12.6, 7.4, 90)
	for k in range(5): p("dw_rib", 18 + k * 2.5, 7.2)
	p("dw_roof_1", 21.6, 5.8, 90, 1, 0, -20)
	p("dw_bow", 36.5, 7.2, 90)
	p("fs_gantry", 24.6, 7.4, 0, 1.6, 34, 60)
	ps([["sm_scaffold_l", 32, 11.2], ["sm_scaffold_r", 34, 11.2], ["sm_scaffold_l", 36, 11.2], ["fs_welder", 29, 11.0], ["dw_heap_0", 46.6, 12.6],
		["dw_heap_1", 47.4, 9.4], ["dw_hull_0", 25, 17.0], ["dw_hull_1", 28.4, 17.2], ["dw_hull_2", 31.8, 17], ["dw_heap_1", 38.6, 17.4],
		["sm_hoist", 42, 16.6], ["dw_sled", 8, 12.9], ["bd_rack", 7.4, 4], ["bd_tanks", 47, 4], ["int_loader_bot", 15.6, 13.6], ["junk_container", 35.2, 17.4]])
	# forge
	ps([["fs_forge", 61.6, 3.2], ["fs_forge", 76.4, 3.2], ["rn_crucible_0a", 69, 4.6], ["fs_anvil", 62, 6.6], ["fs_anvil", 76, 6.6],
		["fs_press", 65.2, 12.0], ["fs_lathe", 72, 12.6], ["rn_ingots", 58.8, 8.8], ["rn_ingots", 79.2, 8.8], ["fs_barrels", 69, 9.4],
		["at_tool_cart", 65, 8.4], ["bd_rack", 73.4, 8.8]])
	light(69, 5, L.HAZARD, 1.2, 7.0); light(61.6, 4, L.HAZARD, 1.0, 5.0); light(76.4, 4, L.HAZARD, 1.0, 5.0); light(69, 12, L.WARM, 0.9, 5.0)
	for x in [12, 24, 36, 47]: light(x, 9, L.WARM, 1.0, 7.0)
	light(33, 17, L.WARM, 0.8, 5.0)

# the Swarm: grown chambers, budded off the deck
func hive():
	for c in [[20, 4.6, 8.0], [40, 9.5, 9.0], [62, 6.0, 7.0], [77, 5.5, 5.6]]: disc(c[0], c[1], c[2], "", "nest")
	way([Vector2(27, 8), Vector2(33, 10)], 4, "nest"); way([Vector2(47, 10), Vector2(57, 7)], 4, "nest"); way([Vector2(68, 6.6), Vector2(72, 6)], 3, "nest")
	way([Vector2(40, -1), Vector2(40, 3)], 7, "nest")
	for a in range(9):
		for k in range(1 if a == 0 else 8):
			if a % 2 == 0: p("vn_pool", 40 + cos((k + a * 0.25) * TAU / 8) * a * 0.33, 10.4 + sin((k + a * 0.25) * TAU / 8) * a * 0.25, 0, 1, 0.3, -9000)
	for k in range(16):
		var an := k * TAU / 16
		p("vn_lip" if k % 3 else "vn_lip_v2", 40 + cos(an) * 3.3, 10.4 + sin(an) * 2.6, rad_to_deg(an) + 90, 1, 0, -8000)
	ps([["vn_vat", 35.2, 6.6], ["vn_vat", 45.2, 6.6], ["vn_stalk", 33.4, 10.4], ["vn_stalk", 46.4, 11.4], ["vn_polyp", 36.4, 15.4], ["vn_gland", 43.8, 15.2]])
	blocks = [Rect2(37.4, 8.6, 5.2, 3.8)]      # the pool
	# where the young are kept, the sleepers, the stores
	ps([["vn_clutch", 15.4, 7.0], ["vn_clutch_v2", 18.2, 9.2], ["vn_clutch", 21.4, 9.6], ["vn_clutch_v3", 24.4, 7.6], ["vn_nest", 20, 4.6, 0, 0.8],
		["vn_stalk_amber", 14, 3.0], ["vn_stalk_amber", 26, 3.4]])
	ps([["vn_roost", 58.4, 7.4], ["vn_roost", 61.8, 10.2], ["vn_roost", 65.6, 7.6], ["vn_cocoon", 59.2, 3.4], ["vn_cocoon", 64.8, 3.4], ["vn_stalk_violet", 62, 4.2]])
	ps([["vn_crate", 75, 7.4], ["vn_crate", 77, 8.2], ["vn_crate", 79, 7.6], ["vn_heap", 80, 4.4], ["vn_stalk_amber", 74.2, 3.6]])
	light(40, 10, Color(0.65, 1.0, 0.35), 1.1, 8.0); light(20, 5, L.WARM, 1.1, 8.0); light(62, 6, Color(0.8, 0.5, 1.0), 1.1, 7.0)
	light(77, 6, L.WARM, 1.0, 6.0)

# Free Port: a bazaar street off the deck and the auction floor at its end
func gilt():
	_deck(40, 0, 8, 9, "vx_int_floor_plaza_gilt")
	_deck(14, 4, 60, 6, "vx_int_floor_plaza_gilt")
	_deck(8, 2, 8, 10, "vx_int_floor_plaza_v2_gilt", 2)
	_deck(35, 9, 18, 10, "vx_rf_carpet", 2)
	_deck(72, 1, 14, 13, "vx_rf_parquet", 3)
	for k in range(4):
		p(["cd_stall", "fest_or_stall", "cd_stall", "fest_th_stall"][k], 18 + k * 5.6, 5.6)
		p(["fest_th_stall", "cd_stall", "fest_or_stall", "cd_stall"][k], 52 + k * 5.4, 5.6)
	for k in range(6): p("cd_festoon", 17.5 + k * 11.0, 8.2, 0, 1.3, 40, 30)
	ps([["fs_produce", 20, 9.0], ["fs_casks", 27, 8.9], ["fs_produce", 57, 9.0], ["cd_trolley", 64, 8.6], ["we_rack", 31.6, 9], ["cd_steamer", 68, 9]])
	# auction floor: lots on the block, chairs before it
	ps([["ch_holo_base", 44, 12.4], ["ch_holo_ship", 44, 12.4, 0, 1, 14, 10], ["int_crate_2x2", 40, 11.6], ["int_crate_2x2", 48, 11.6],
		["cd_seats", 41, 15.0], ["cd_seats", 47, 15.0], ["cd_seats", 41, 16.8], ["cd_seats", 47, 16.8], ["cd_rope", 44, 13.8], ["int_banner", 37.4, 11],
		["int_banner", 50.6, 11]])
	# the captains' bar
	ps([["int_bar", 79, 3.4], ["ch_table", 76.6, 7.6], ["ch_table", 81.6, 7.6], ["ch_table", 79, 11], ["at_plant", 74, 5.4], ["at_plant", 84, 5.4]])
	ps([["ld_cutler_table", 12, 7], ["at_rug", 12, 7], ["rf_safe", 12, 4.4], ["at_plant", 9.4, 5.4]])
	for x in range(18, 72, 7): light(x, 7, L.WARM, 1.0, 5.0)
	light(44, 13, L.SOFT, 1.1, 7.0); light(79, 7, L.WARM, 1.1, 7.0); light(12, 6, L.WARM, 0.9, 5.0)

# colonies: a garage, the freight rails, a canteen with its garden
func yard():
	_deck(6, 0, 26, 12, mm("tile"), 0)
	for x in range(6, 32):
		fl[Vector2i(x, 0)] = mm("haz")
	_deck(35, 0, 24, 7, mm("tile"), 0)
	var by := 7.0 if races else 0.0
	if races:
		_deck(35, 7, 24, 7, mm("tile"), 0)
	way([Vector2(31, 3.5), Vector2(36, 3.5)], 3, mm("tile"))
	_deck(63, 0, 14, 10, "vx_sd_floor_timber", 0)
	_deck(77, 2, 11, 8, "vx_ph_deck", 0)
	_deck(66, 10, 9, 5, "vx_sd_floor_timber", 1)
	ps([["city_fueltruck", 10.6, 5.6, 0, 1.3], ["veh_mech", 19.6, 6.4], ["city_crawler", 27.4, 6.4, 0, 1.3], ["sm_hoist", 14.6, 4.4],
		["at_tool_cart", 16, 9.2], ["bd_rack", 8, 10.4], ["at_workbench", 13, 10.7], ["fs_lathe", 18, 10.8], ["int_clut_barrels", 23.4, 10.6],
		["sm_hoist", 23.6, 4.4], ["bd_tanks", 29.6, 10.4]])
	for c in range(3):
		for r in range(2): p(["fr_box_dry", "fr_box_ore", "fr_box_cold", "fr_box_tank"][(c * 2 + r) % 4], 38.4 + c * 2.7, 2.6 + by + r * 1.5)
	for c in range(2): p(["fr_box_cold", "fr_box_dry"][c], 39.8 + c * 2.7, 2.6 + by, 0, 1, 25, 20)
	ps([["fr_box_ore", 52.4, 2.6 + by], ["fr_box_dry", 55.2, 2.6 + by], ["fr_box_frame", 52.4, 4.4 + by], ["int_loader_bot", 49, 4 + by], ["dw_sled", 55.4, 5 + by]])
	ps([["fs_hearth", 66, 2.6], ["fs_larder", 72, 1.8], ["at_dining", 66, 6.6], ["at_dining", 70.4, 6.6], ["at_dining", 74.6, 6.6], ["at_sofa_n", 70.4, 13],
		["at_coffee", 70.4, 11.6], ["at_plant", 67.4, 12.6], ["ar_rock", 73.6, 11.2]])
	for r in range(3): ps([["wo_plot_lights", 80, 3.8 + r * 2.2], ["at_planter", 80, 4 + r * 2.2], ["at_planter", 82.4, 4 + r * 2.2], ["at_planter", 85.6, 4 + r * 2.2]])
	for x in [11, 20, 28]: light(x, 6, L.WHITE, 1.0, 6.0)
	light(41, 3 + by, L.WARM, 1.0, 7.0); light(48, 5, L.WARM, 0.8, 6.0); light(54, 3, L.WARM, 0.9, 5.0); light(66, 4, L.WARM, 1.1, 6.0)
	light(73, 6, L.WARM, 1.0, 5.0); light(82, 6, Color(1.0, 0.5, 0.85), 1.0, 6.0); light(70.4, 12, L.WARM, 0.9, 4.5)

# Syndicate: alleys between stacked containers, a back room you have to find
func dark():
	_deck(12, 0, 44, 9, mm("tile"), 0)
	_deck(18, 9, 24, 6, mm("tile"), 0)
	_deck(56, 2, 10, 5, mm("tile"), 0)
	_deck(66, 0, 16, 12, "vx_rf_parquet", 1)
	_deck(4, 5, 8, 7, "vx_int_floor_dark_den", 0)
	var kinds := ["fr_box_dry", "fr_box_cold", "fr_box_dry", "fr_box_cold", "fr_box_ore"]
	var n := 0
	for spec in [[14, 1.8, 4], [30, 1.8, 3], [44, 1.8, 4], [17, 5.0, 5], [35.6, 5.0, 3], [47.6, 5.2, 3], [14, 8.0, 3], [27, 8.2, 4], [45, 8.0, 4], [20, 11.6, 3], [31.4, 11.6, 4], [22, 14.2, 7]]:
		for k in range(int(spec[2])):
			var x: float = spec[0] + k * 2.55
			p(kinds[(n * 3 + k) % 5], x, spec[1])
			if (n + k) % 3 != 1: p(kinds[(n + k * 2) % 4], x, spec[1], 0, 1, 25, 6)
			if (n + k) % 5 == 2: p(kinds[(n + k) % 4], x, spec[1], 0, 1, 50, 12)
		n += 1
	# the den
	ps([["ch_table", 74, 6.2], ["int_bar", 74, 2.2], ["ch_guns", 69, 1.8], ["rf_safe", 79.6, 2.2], ["at_sofa_n", 74, 10.2], ["at_plant", 68.4, 9.6],
		["int_black_2x2", 79.4, 9.2], ["int_black_2x2", 79.4, 7.6], ["ar_hull", 68, 5.6]])
	ps([["int_black_2x2", 5.6, 7.4], ["int_black_2x2", 7.4, 7.4], ["ch_servers", 10, 6.8], ["at_workbench", 7, 10.6]])
	light(74, 6, Color(1.0, 0.35, 0.3), 1.1, 7.0); light(74, 2, L.WARM, 0.9, 4.0); light(8, 8, L.TEAL, 1.0, 4.5)
	for x in [15, 27, 39, 52]: light(x, 3.4, L.WARM, 0.9, 4.5)
	light(24, 9.8, L.TEAL, 0.9, 5.0); light(38, 9.8, Color(1.0, 0.35, 0.3), 0.8, 5.0); light(60, 4, L.WARM, 0.8, 4.0)

# -------------------------------------------------------- in the hangar

func _at(q: Vector2i) -> Vector2:
	return Vector2(q.x + 0.5, deck.H + q.y + 0.5) * T

func _wall_piece(m: String, c: Vector2, ang := 0.0, order := 0.0):
	deck.props.append([m, c, ang, deck.SLOT, 0.0, c.y + order])

## Floor, walls, pieces and what stands in your way. After plan_hangar().
func build():
	var r = deck
	for q: Vector2i in tiles:
		var f: String = fl[q]
		if f == "nest":
			f = "vx_vn_floor_%d%d" % [posmod(q.x, 4), 3 - q.y % 4]
		plates.append([f, _at(q)])
		if not tiles.has(q + Vector2i(0, 1)):
			r.depth.layer = -1
			r.depth.skirt(_at(q) + Vector2(0, T * 0.5))
		if style == "hive":
			_grown(q)
		else:
			_built(q)
	for i in pcs:
		var q := Vector2(i[1], r.H + i[2]) * T
		if str(i[0]).begins_with("vx_ar_"):      # an old machine: it can be played (arcade/spots.gd)
			if r.games == null:
				r.games = Spots.new(r.g, "hangar:" + style)
			r.solids.append(r.games.put(str(i[0]).trim_prefix("vx_ar_"), q))
			continue
		r.props.append([i[0], q, i[3], r.SLOT, i[5], q.y + i[6], i[4]])
		if float(i[5]) > 0.0 or float(i[6]) < -1000.0 or _has(i[0], SOFT + ["vn_lip", "fest", "cd_rope"]):
			continue
		var z: Vector2 = r.vox.size_of(i[0]) * float(i[4])
		if _has(i[0], POST):
			z = Vector2(18, 14)
		if absf(sin(float(i[3]))) > 0.7:
			z = Vector2(z.y, z.x)
		r.solids.append(Rect2(q - z * 0.43, z * 0.86))
	if races:
		if r.games == null:
			r.games = Spots.new(r.g, "hangar:" + style)
		r.games.level = r.floor_z
		var rng := RandomNumberGenerator.new()
		rng.seed = 11
		r.solids.append_array(r.games.put_race(Vector2(44.0 + (int(r.W) - DRAWN) / 2, r.H + 2.0) * T, Race.Courses.hangar(r.W, r.bays, r.BAY_D), rng))
	for b: Rect2 in blocks:
		r.solids.append(Rect2((b.position + Vector2(0, r.H)) * T, b.size * T))
	_edge()
	_shut_in()

## A straight wall along the north side, low ones where they would hide you.
func _built(q: Vector2i):
	var c := _at(q)
	if q.y > 0 and not tiles.has(q + Vector2i(0, -1)):
		if q.x % 2 == 0 or not tiles.has(q + Vector2i(-1, 0)) or tiles.has(q + Vector2i(-1, -1)):
			var one: bool = not tiles.has(q + Vector2i(1, 0)) or tiles.has(q + Vector2i(1, -1))
			_wall_piece(mm("wall"), c + Vector2(-12 if one else 12, -14))
	if not tiles.has(q + Vector2i(0, 1)):
		_wall_piece("vx_int_wall_low", c + Vector2(0, 14))
	for s in [-1, 1]:
		if not tiles.has(q + Vector2i(s, 0)):
			_wall_piece("vx_int_wall_low_side", c + Vector2(14 * s, 0))

## The Swarm's walls follow the curve.
func _grown(q: Vector2i):
	var n := Vector2.ZERO
	var edge := false
	for dx in range(-2, 3):
		for dy in range(-2, 3):
			var e := q + Vector2i(dx, dy)
			if e.y >= 0 and not tiles.has(e):
				n += Vector2(dx, dy).normalized()
				edge = edge or absi(dx) + absi(dy) == 1
	if not edge or n.length() < 0.1:
		return
	n = n.normalized()
	_wall_piece("vx_vn_wall_%s%s" % ["hi" if n.y < -0.25 else "lo", ["", "_v2", "_v3"][V.cell_hash(q.x, q.y, 4) % 3]],
		_at(q) + n * 0.6 * T, n.angle() - PI * 0.5, 4.0)

## Everything south of the walkway that is no floor stops you, row by row.
func _edge():
	var r = deck
	for y in range(deep + 1):
		var from := -2
		for x in range(-2, r.W + 3):
			if x < r.W + 2 and not tiles.has(Vector2i(x, y)):
				continue
			if x > from:
				outer.append(Rect2(from * T, (r.H + y) * T, (x - from) * T, T))
			from = x + 1
	r.solids.append_array(outer)

## Floor you can't get to behind the furniture is solid too, so no one from
## the crew is ever put there.
func _shut_in():
	var r = deck
	var top: float = r.H * T
	var near: Array = r.solids.filter(func(q): return (q as Rect2).end.y > top and not outer.has(q))
	var free := {}
	for q: Vector2i in tiles:
		var box := Rect2(_at(q) - Vector2(8, 5), Vector2(16, 10))
		if not near.any(func(s): return (s as Rect2).intersects(box)):
			free[q] = true
	var line: Array = free.keys().filter(func(q): return q.y == 0)
	var seen := {}
	for q in line:
		seen[q] = true
	while not line.is_empty():
		var a: Vector2i = line.pop_back()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if free.has(a + d) and not seen.has(a + d):
				seen[a + d] = true
				line.append(a + d)
	for q in free:
		if not seen.has(q):
			shut += 1
			r.solids.append(Rect2(_at(q) - Vector2(T, T) * 0.5, Vector2(T, T)))

var shut := 0               # tiles closed that way (test_hangar_south)

func draw_floor(v):
	for q in plates:
		v.put(q[0], q[1], 0.0, 1.0, deck.tint(deck.SLOT), 0.0, -10000.0 + q[1].y)

func glow(lm):
	for l in pools:
		lm.pool(Vector2(l[0], deck.H + l[1]) * T, float(l[4]) * T, l[2], l[3])
