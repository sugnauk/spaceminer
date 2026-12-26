extends "res://src/stations/mine_site.gd"
## Deadweight, the Clans' mine prison: the ring of cells round the open shaft,
## and the workings the cage goes down to. One map, the workings south of the
## ring. Nobody serves years here: you owe a weight, and the scale says when
## you are done.

const RING := Vector2(28, 30)
const DOWN := Vector2(44, 88)              # the landing at the foot of the shaft
const CELL_AT := [[14, 16], [18, 12], [22, 10], [26, 9], [30, 10], [34, 12], [38, 16]]
const TUNNELS := [
	[[[38, 88], [30, 86], [22, 88], [16, 94], [12, 102]], 1.9, "The iron face"],
	[[[44, 92], [45, 100], [39, 107], [34, 112]], 1.9, "The copper face"],
	[[[50, 88], [60, 85], [70, 88], [74, 96], [72, 104]], 1.9, "The titanium face"],
	[[[45, 101], [54, 104], [64, 107], [72, 105]], 1.7, "The copper face"],
	[[[60, 85], [62, 78], [63, 74]], 1.5, "The pump room"],
	[[[70, 88], [77, 85], [83, 83]], 1.6, "The old drift"]]
const TRACKS := [[[42, 88], [24, 88], [24, 90], [17, 90], [17, 95], [13, 95], [13, 103]], [[45, 90], [45, 101], [43, 101], [43, 104], [39, 104], [39, 107], [35, 107], [35, 112]],
	[[47, 88], [58, 88], [58, 85], [69, 85], [69, 88], [73, 88], [73, 95], [74, 95], [74, 104]]]

func in_hole(x: float, y: float, r: float) -> bool:
	return Vector2(x + 0.5, y + 0.5).distance_to(RING) <= r + 0.35 * wob(x, y)

func generate():
	dress_up()
	mw = 90
	mh = 122
	gr = Grid.new(mw, mh)
	_ring()
	_workings()
	finish(["The ring", "Cells", "Mess", "The weigh house", "The landing", "The iron face", "The titanium face", "The copper face", "The pump room", "The powder store", "The old drift"], at_tile(28.0, 44.0))
	lay_rock()
	_galleries()
	_dress_ring()
	_dress_workings()
	player.p = at_tile(28, 17.6)

# --------------------------------------------------------------- the ring

func _ring():
	for y in range(14, 47):
		for x in range(11, 46):
			if in_hole(x, y, 10.6):
				hole[Vector2i(x, y)] = true
			elif in_hole(x, y, 15.4):
				gr.put(x, y, 0.0, "plank" if in_hole(x, y, 13.4) else "rock", "The ring")
	for l in CELL_AT:
		room(l[0], l[1], 3, 3, "rock", "Cells")
		for y in range(l[1] + 3, l[1] + 7):
			for u in range(3):
				if gr.at(l[0] + u, y) == Grid.VOID and not hole.has(Vector2i(l[0] + u, y)):
					gr.put(l[0] + u, y, 0.0, "rock", "The ring")
	room(2, 25, 11, 9, "plank", "Mess")
	room(43, 25, 12, 9, "plank", "The weigh house")
	room(26, 42, 4, 7, "rock", "The ring")
	for y in range(18, 27):                    # the gantry to the cage
		for x in range(27, 29):
			if hole.has(Vector2i(x, y)):
				gr.put(x, y, 0.0, "boards", "The ring")
	room_over(26, 26, 4, 4, "boards", "The ring")

func room_over(x0: int, y0: int, w: int, h: int, model: String, place: String):
	for y in range(y0, y0 + h):
		for x in range(x0, x0 + w):
			gr.put(x, y, 0.0, model, place)

## What you see down the shaft: two galleries, the light of the workings.
func _galleries():
	for q: Vector2i in tiles:
		if hole.has(q + Vector2i(0, 1)) and gr.model(q.x, q.y) != "boards":
			face(q, 0.0, -20000.0 + q.y * T, 6)
	for i in range(2):
		var z := -117.0 * (i + 1)
		var o := -40000.0 - 20000.0 * i
		var r: float = [7.6, 0.0][i]
		for q: Vector2i in hole:
			if i == 0 and in_hole(q.x, q.y, r):
				continue
			rock(q, z, o + q.y * T)
			if i == 0 and in_hole(q.x, q.y + 1, r):
				face(q, z, o - 8000.0 + q.y * T, 6)
	for d in [["vx_dw_cart_full", 21, 23.4], ["vx_dw_cart", 35.4, 24], ["vx_dw_prop", 19.4, 26], ["vx_dw_prop", 36.6, 28], ["vx_ter_ore_0", 24, 21.4], ["vx_ter_ore_1", 32, 21.6], ["vx_ter_ore_1", 37, 25]]:
		lay(d[0], at_tile(d[1], d[2]), -117.0, -37000.0 + d[2] * T, 1 + int(d[1]) % 4 if str(d[0]).begins_with("vx_ter") else RUST_SLOT)
	for d in [["vx_ter_ore_1", 26, 27], ["vx_ter_ore_0", 30.5, 28], ["vx_ter_ore_1", 28, 25.8]]:
		lay(d[0], at_tile(d[1], d[2]), -234.0, -58000.0 + d[2] * T, 3)
	for a in range(9):
		pools.append([RING * T + Vector2.from_angle(a * TAU / 9.0 + 0.2) * T * 9.0, 3.4, Color(1.0, 0.55, 0.2), 1.1])

func _dress_ring():
	for e in gr.edges():
		var q := Vector2i(e[0], e[1])
		var d: int = e[2]
		if not hole.has(q + Grid.DIRS[d]) or q.y > 60:
			continue
		var p := at_tile(q.x + 0.5, q.y + 0.5)
		match d:
			Grid.N:
				rise("vx_rn_rail_n", p + Vector2(0, -T * 0.5 + 1.0), -2.0)
			Grid.S:
				rise("vx_rn_rail_s", p + Vector2(0, T * 0.5 - 1.0), 1.0)
			_:
				rise("vx_rn_rail_w", p + Vector2((1.0 if d == Grid.E else -1.0) * (T * 0.5 - 1.0), 0), 0.0)
	_headframe(28.0, 28.4)
	for l in CELL_AT:
		thing("vx_dw_bunk", l[0] + 0.75, l[1] + 1.4, 14.0)
		thing("vx_int_clut_sacks", l[0] + 2.3, l[1] + 0.8)
		thing("vx_dw_gate", l[0] + 1.5, l[1] + 3.0, 1.0)
		pools.append([at_tile(l[0] + 1.6, l[1] + 1.6), 2.6, OIL, 0.95])
	thing("vx_dw_table", 5.2, 28.6, 12.0)
	thing("vx_dw_table", 5.2, 31.6, 12.0)
	thing("vx_dw_table", 9.6, 31.6, 12.0)
	thing("vx_dw_stove", 10.6, 26.4)
	thing("vx_dw_table", 6.6, 25.9, 12.0)
	thing("vx_dw_scale", 49.2, 28.8, 14.0)
	thing("vx_dw_cart_full", 47.6, 28.7, 15.0)
	thing("vx_dw_tally", 48.6, 25.5, 2.0)
	thing("vx_ph_desk", 53.0, 31.6)
	thing("vx_dw_cart_full", 45.0, 32.4)
	for y in range(26, 34):
		track[Vector2i(44, y)] = ""
	for d in [["vx_dw_cart", 16.0, 36.2], ["vx_int_crates", 38.6, 38.6], ["vx_int_clut_barrels", 40.2, 37.4], ["vx_int_bench", 17.6, 38.2], ["vx_dw_stove", 28.0, 43.0], ["vx_int_bench", 25.6, 43.4], ["vx_int_bench", 30.4, 43.4]]:
		thing(d[0], d[1], d[2])
	for l in [[14.2, 24.2], [41.8, 24.2], [19.0, 41.4], [37.0, 41.4], [13.6, 34.4], [42.4, 34.4], [21.4, 15.6], [34.6, 15.6]]:
		prop(l[0], l[1])
	for l in [[24.6, 17.8, 1.4, "lean"], [30.6, 17.0, 2.4, "talk"], [29.4, 17.1, 0.3, "talk"], [17.0, 34.2, 1.2, "watch"], [15.2, 28.2, 0.6, "watch"], [28.8, 25.4, 1.5, "wait"], [39.8, 21.4, 2.0, "watch"], [27.0, 44.4, -1.5, "watch"], [29.4, 44.6, -1.8, "talk"], [46.6, 30.8, -1.4, "work"], [8.4, 29.6, -1.6, "queue"]]:
		who("dockhand", l[0], l[1], l[2], l[3])
	who("dockhand", 4.2, 27.5, 1.5, "sit", "sit")
	who("dockhand", 6.2, 30.5, 1.5, "sit", "sit")
	who("dockhand", 9.0, 30.5, 1.5, "sit", "sit")
	who("chef", 6.4, 25.2, 1.5, "serve")
	who("clerk", 53.0, 30.9, 1.5, "serve")
	for a in range(16):
		pools.append([RING * T + Vector2.from_angle(a * TAU / 16.0) * T * 13.2, 3.6, OIL if a % 4 else Color(0.75, 0.85, 1.0), 0.95])
	pools.append([at_tile(28, 28), 4.6, Color(1.0, 0.75, 0.45), 1.0])
	for p in [at_tile(7, 29), at_tile(49, 29), at_tile(28, 45)]:
		pools.append([p, 5.4, Color(1.0, 0.76, 0.46), 1.0])
	guard_at(25.6, 18.8, 1.2)
	guard_at(40.6, 31.0, PI)
	guard_at(46.0, 27.0, 0.6)

func guard_at(x: float, y: float, facing: float):
	var e := spawn_enemy(at_tile(x, y), 0, "")
	e.p = at_tile(x, y)
	e.face = facing
	e.beat = [[e.p, 99.0, facing]]
	e.i = 0
	e.stay = 99.0
	e.notice = 0.0

func _headframe(x: float, y: float):
	rise("vx_dw_cage", at_tile(x, y - 0.3), 20.0)
	rise("vx_dw_head", at_tile(x, y), 26.0)
	rise("vx_dw_head_up", at_tile(x, y), 26.5, RUST_SLOT, 60.0)
	rise("vx_dw_wheel", at_tile(x, y), 28.0, RUST_SLOT, 116.0)

# ----------------------------------------------------------- the workings

func _workings():
	chamber(DOWN.x, DOWN.y, 8.0, 5.4, "rock", "The landing")
	for l in TUNNELS:
		dig(l[0], l[1], "rock", l[2])
	chamber(12, 105, 5.4, 4.2, "rock", "The iron face")
	chamber(33, 114, 5.0, 3.8, "rock", "The copper face")
	chamber(74, 106, 5.6, 4.6, "rock", "The titanium face")
	room(59, 69, 9, 6, "plank", "The pump room")
	room(26, 78, 8, 5, "plank", "The powder store")
	dig([[30, 82], [31, 87]], 1.2, "rock", "The powder store")
	for l in TRACKS:
		rails(l)

func _dress_workings():
	_headframe(DOWN.x, DOWN.y - 1.4)
	for l in [[41.4, 86.4], [47.0, 91.4], [38.4, 90.6]]:
		thing("vx_dw_cart_full" if l[0] > 40.0 else "vx_dw_cart", l[0], l[1])
	thing("vx_dw_powder", 30.0, 79.4, 14.0)
	thing("vx_dw_keg", 27.0, 81.6)
	thing("vx_rn_pump", 63.2, 71.4, 16.0)
	thing("vx_dw_boards", 79.2, 85.4, 4.0)
	thing("vx_dw_fall", 82.4, 84.0, 4.0)
	for l in [[27.0, 87.0], [19.6, 91.0], [14.2, 98.6], [44.8, 97.0], [41.0, 105.4], [55.0, 86.6], [65.6, 86.4], [73.6, 93.4], [50.6, 103.0], [59.2, 105.4]]:
		timber(l[0], l[1], 4)
	for l in [[9.0, 102.4], [15.4, 102.6], [30.6, 111.4], [36.0, 111.8], [70.6, 102.8], [77.2, 103.0], [38.0, 84.8], [50.0, 84.8], [61.0, 70.0], [27.4, 78.8], [33.0, 78.8], [76.0, 83.8]]:
		prop(l[0], l[1])
	for l in [[8.0, 104.4, 1], [9.6, 107.4, 1], [12.4, 108.4, 1], [15.8, 106.6, 1], [16.8, 104.0, 1], [71.0, 109.2, 3], [74.6, 110.0, 3], [78.6, 107.6, 3], [79.2, 104.2, 3], [29.4, 113.6, 2], [32.6, 116.6, 2], [36.8, 114.8, 2]]:
		ore(l[0], l[1], l[2], int(l[0]) % 3 != 0)
	thing("vx_dw_cart_full", 13.4, 101.0)
	thing("vx_dw_cart", 74.4, 101.4)
	thing("vx_dw_cart", 35.4, 110.4)
	for l in [[9.2, 105.6, 2.6, "work"], [12.6, 107.2, 1.5, "work"], [15.2, 105.2, 0.3, "work"], [72.0, 107.8, 1.6, "work"], [77.6, 106.4, 0.2, "work"], [33.0, 115.2, 1.6, "work"], [31.0, 113.0, 2.8, "work"], [42.6, 91.4, -0.8, "watch"], [47.6, 87.0, 2.6, "talk"], [46.4, 87.2, 0.1, "talk"]]:
		who("dockhand", l[0], l[1], l[2], l[3])
	guard_at(35.4, 88.6, 0.2)
	guard_at(31.0, 83.4, 1.4)
	guard_at(68.0, 87.4, PI)
	for l in [[44, 88, 6.4, 1.0], [30, 81, 4.0, 1.0], [63, 72, 4.4, 1.0], [12, 105, 5.4, 0.85], [74, 106, 5.6, 0.85], [33, 114, 5.0, 0.85], [81, 84, 3.2, 0.7]]:
		pools.append([at_tile(l[0], l[1]), l[2], Color(1.0, 0.72, 0.42), l[3]])

# ------------------------------------------------------------------ drawing

func step_site(_dt: float):
	pass

func step_text() -> Array:
	return []

func objective_text() -> String:
	return ""

func update_near():
	near = null
	prompt = ""

func draw_site(v):
	draw_people(v)
