extends "res://src/stations/site_art.gd"
## The two places of the tutorial's combat training, drawn by hand (site_art.gd):
## range_() your firing range (training_range.gd) and dock() the old loading dock
## (loading_dock.gd). Tiles; low pieces stand a slide's length apart with a way
## round each, so every one can be vaulted, ducked behind or walked past.

const TARGETS := [["hip", 17.0, 5.0, false], ["hip", 19.5, 7.6, false], ["hip", 16.4, 10.2, false],
	["aim", 31.0, 6.0, true], ["aim", 35.0, 9.0, true], ["cover", 28.0, 15.8, false], ["door", 35.4, 14.8, false], ["door", 37.6, 17.6, false]]
const OUT := Vector2(39.6, 14.6)

var fence: Array = []            # [model, x, y, degrees]: covers whatever their size
var swing: Array = []            # the tiles of each door
var door := Vector2.ZERO         # the way in
var stand := Vector2.ZERO        # and where you start

func low(k: String, x: float, y: float, a := 90.0):
	p("int_low_" + k, x, y, a)

## A wall one tile thick down column x, but for these rows.
func wall(x: int, y0: int, y1: int, gap: Array):
	for y in range(y0, y1):
		if not y in gap:
			for l: Dictionary in [tiles, fl, body]:
				l.erase(Vector2i(x, y))

func range_():
	size = Vector2i(45, 23)
	tint = Color("#8a7462")
	back = "vx_int_wall_back"
	hall = "vx_int_floor_walk"
	room(2, 3, 40, 17, "range", "vx_int_floor_shop")
	for x in range(2, 42):
		for y in [12]:
			fl[Vector2i(x, y)] = "vx_int_floor_dark"
	wall(31, 12, 20, [15, 16, 17])
	swing = [[Vector2i(31, 15), Vector2i(31, 16), Vector2i(31, 17)]]
	door = Vector2(4.2, 4.2)
	stand = Vector2(5.0, 7.4)
	for y in [4.8, 7.5, 10.2]:
		fence.append(["int_cover_barricade", 8.6, y, 90.0])
	for x in range(8, 31):
		fence.append(["int_rail", x + 0.5, 12.0, 0.0])
	for x in range(32, 42):
		fence.append(["int_rail", x + 0.5, 12.0, 0.0])
	low("facility_0", 12.5, 15.8); low("facility_0", 17.0, 15.8)
	p("int_cover_cases", 12.5, 18.4, 90); p("int_cover_cases", 22.6, 14.9, 90); p("int_cover_cases", 22.6, 16.6, 90)
	p("fs_tbench", 6.2, 19.2); p("int_rack", 2.9, 14.0, 90); p("int_terminal", 2.9, 10.4, 90)
	p("int_crates", 40.6, 18.8); p("int_cargo_box", 38.9, 19.0); p("int_fuel_cart", 26.6, 18.8)
	for x in [5.0, 13.0, 21.0, 29.0, 37.0]:
		light(x, 7.0, L.WARM, 0.95, 5.2)
	for x in [6.0, 14.5, 22.5, 28.0, 36.5]:
		light(x, 16.0, L.SOFT, 0.9, 4.6)
	return self

func dock():
	size = Vector2i(50, 23)
	tint = Color("#5f5f66")
	hall = "vx_int_floor_dark"
	back = "vx_int_wall_back"
	room(3, 3, 14, 17, "yard", "vx_int_bay_floor")
	room(18, 3, 13, 17, "floor", "vx_int_bay_floor")
	room(32, 3, 15, 17, "mess", "vx_int_floor_dark")
	goal = 2
	for y in [11, 12, 13]:
		floor_to(17, y, "vx_int_floor_grate")
	for y in [9, 10, 11]:
		floor_to(31, y, "vx_int_floor_grate")
	swing = [[Vector2i(31, 9), Vector2i(31, 10), Vector2i(31, 11)]]
	door = Vector2(5.0, 4.4)
	stand = Vector2(5.4, 6.2)
	for x in range(3, 17):
		fl[Vector2i(x, 19)] = "vx_int_floor_hazard"
	# the yard
	low("outpost_0", 8.0, 11.6); low("outpost_0", 12.0, 14.4); low("outpost_0", 12.0, 8.8)
	p("int_cargo_box", 8.6, 4.2); p("int_cargo_box", 10.1, 4.2); p("int_cargo_box", 9.3, 5.4)
	p("int_clut_barrels", 13.6, 4.2); p("int_cargo_box", 15.8, 4.2)
	p("int_cargo_box", 4.0, 18.0); p("int_crate_2x2", 13.6, 17.8); p("int_crate_2x2", 15.0, 17.8); p("int_clut_pipes", 8.8, 18.6)
	# the loading floor
	p("int_cover_cases", 20.0, 8.6, 90); p("int_cover_cases", 20.0, 15.6, 90)
	low("derelict_0", 23.6, 12.2); low("derelict_0", 27.4, 15.4); low("derelict_0", 27.4, 8.8)
	p("int_clut_sacks", 19.4, 4.0); p("int_crate_2x2", 21.6, 4.6); p("int_loader_bot", 24.6, 5.4, 210); p("int_clut_junk", 25.6, 3.9); p("int_clut_crates", 29.0, 4.0)
	p("int_clut_canisters", 18.9, 18.4); p("int_fuel_cart", 23.4, 18.2, 20); p("int_crate_2x2", 29.6, 18.0)
	# where they live
	p("ld_fire", 35.2, 5.6)
	p("int_bunk", 40.6, 4.8); p("int_bunk", 42.0, 4.8); p("int_clut_barrels", 32.9, 4.2)
	low("derelict_1", 39.4, 15.2); low("derelict_0", 42.4, 12.2); p("int_cover_cases", 42.4, 17.4, 90)
	p("int_clut_cables", 34.0, 18.4, 30); p("int_clut_junk", 46.0, 18.8); p("int_cargo_box", 46.0, 11.2)
	for q in [[7.0, 8.0], [14.0, 11.6], [7.0, 16.6]]:
		light(q[0], q[1], L.WARM, 0.9, 4.6)
	for q in [[20.6, 11.8], [26.0, 6.4], [26.0, 17.0]]:
		light(q[0], q[1], L.HAZARD if int(q[0]) % 2 else L.SOFT, 0.85, 4.4)
	light(39.6, 8.8, L.WARM, 0.8, 4.0); light(43.6, 15.0, L.COLD, 0.85, 4.6)
	return self
