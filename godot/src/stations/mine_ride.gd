extends "res://src/stations/mine_site.gd"
## The last leg out of Deadweight on foot: a cart down the ore line
## (mine_drift.gd ends at it), three tracks side by side with points between
## them, guards in a cart behind, then a trestle over the gorge to the dock
## where your ship is impounded.

const LINES := [6, 10, 14]          # rows of the three tracks
const OUT := 74                     # the tunnel ends here
const DOCK := 108
const ME := Vector2(31.5, 10.5) * 24.0
const POINTS := [[12, 6, 10], [34, 10, 14], [41, 14, 10], [62, 6, 10], [66, 14, 10]]     # from column, row, to row

func generate():
	dress_up()
	mw = 134
	mh = 24
	gr = Grid.new(mw, mh)
	for x in range(0, OUT):
		for y in range(3, 18):
			var top := 4.0 + 0.9 * wob(x * 0.5, 2.0)
			var low := 16.4 + 0.9 * wob(x * 0.5, 9.0)
			if y >= top and y <= low and not (x > 24 and x < 40 and y > 7 and y < 9) and not (x > 48 and x < 60 and y > 11 and y < 13):
				gr.put(x, y, 0.0, "rock", "The ore line")
	for x in range(OUT, DOCK):
		for y in range(9, 12):
			gr.put(x, y, 0.0, "trestle", "The gorge")
	room(DOCK, 4, 20, 14, "plank", "The dock")
	for x in range(OUT, mw + MARGIN):
		for y in range(-MARGIN, mh + MARGIN):
			if gr.at(x, y) == Grid.VOID:
				hole[Vector2i(x, y)] = true
	for i in range(3):
		rails([[0, LINES[i]], [OUT - 1, LINES[i]]])
	rails([[OUT, 10], [DOCK + 3, 10]])
	finish(["The ore line", "The gorge", "The dock"], at_tile(118, 11))
	lay_rock()
	_gorge()
	for l in POINTS:
		lay("vx_dw_switch_" + ("dn" if l[2] > l[1] else "up"), at_tile(l[0] + 3.0, (l[1] + l[2]) * 0.5 + 0.5), 0.8, -8900.0)
	for l in [[20.0, 4.6], [30.0, 4.6], [41.0, 4.6], [51.0, 4.6], [60.0, 4.6], [70.0, 4.6], [9.0, 4.6]]:
		prop(l[0], l[1])
	for l in [[28.0, 6.5], [37.0, 14.5], [54.0, 10.5]]:
		thing("vx_dw_low", l[0], l[1], 30.0)
	thing("vx_dw_fall", 56.0, 7.0, 2.0)
	thing("vx_dw_fall", 47.0, 15.6, 2.0)
	for l in [[22.0, 5.0, 2], [45.6, 5.0, 1], [66.0, 5.0, 3], [15.0, 16.6, 3], [58.0, 16.8, 2]]:
		ore(l[0], l[1], l[2], false)
	for x in range(2, OUT, 6):
		pools.append([at_tile(x, 10), 5.2, OIL, 0.75])
	for e in gr.edges():
		var q := Vector2i(e[0], e[1])
		if q.x < DOCK or (e[2] == Grid.W and q.y in [9, 10, 11]):
			continue
		var p := at_tile(q.x + 0.5, q.y + 0.5)
		match int(e[2]):
			Grid.N:
				rise("vx_rn_rail_n", p + Vector2(0, -T * 0.5 + 1.0), -2.0)
			Grid.S:
				rise("vx_rn_rail_s", p + Vector2(0, T * 0.5 - 1.0), 1.0)
			_:
				rise("vx_rn_rail_w", p + Vector2((1.0 if e[2] == Grid.E else -1.0) * (T * 0.5 - 1.0), 0), 0.0)
	for l in [[116.0, 5.4], [119.0, 5.2], [122.0, 16.4]]:
		thing("vx_int_crates", l[0], l[1])
	thing("vx_dw_stove", 125.6, 12.6)
	thing("vx_dw_cart_full", 114.0, 5.2)
	thing("vx_int_crates", 110.0, 5.6)
	thing("vx_dw_cart_full", 111.6, 15.6)
	thing("vx_int_clut_barrels", 126.0, 5.6)
	thing("vx_rn_hopper", 111.0, 13.0, 14.0)
	for l in [[109.4, 8.4], [126.6, 15.4], [114.0, 16.6]]:
		prop(l[0], l[1])
	for x in range(DOCK, DOCK + 20, 5):
		pools.append([at_tile(x + 2, 10), 5.6, Color(1.0, 0.8, 0.55), 1.0])
	for x in range(OUT, DOCK, 7):
		thing("vx_dw_lantern", x, 8.9)
		pools.append([at_tile(x, 10), 3.4, OIL, 0.9])
	guard_at(113.0, 8.6, PI)
	guard_at(112.0, 12.2, PI)
	player.p = at_tile(3, 12.6)

func guard_at(x: float, y: float, facing: float):
	var e := spawn_enemy(at_tile(x, y), 0, "")
	e.p = at_tile(x, y)
	e.face = facing
	e.beat = [[e.p, 99.0, facing]]
	e.i = 0
	e.stay = 99.0
	e.notice = 0.0

func lay_rock():
	super()
	statics = statics.filter(func(s): return not (str(s[0]) == "vx_rn_walk"))
	for x in range(OUT, DOCK, 2):
		lay("vx_dw_trestle", at_tile(x + 1, 10.5), -91.0, -9500.0 + x)
		for k in range(2):
			lay("vx_dw_leg", at_tile(x + 1, 10.5), -181.0 - 90.0 * k, -9600.0 + x)

## A long way down, and the far wall.
func _gorge():
	for x in range(OUT - 2, mw + MARGIN):         # the near half stays black: that is how deep it is
		for y in range(-34, 13):
			rock(Vector2i(x, y), -234.0, -60000.0 + y * T)
	for q: Vector2i in tiles:
		if hole.has(q + Vector2i(0, 1)) and gr.model(q.x, q.y) == "plank":
			face(q, -8.0, -20000.0 + q.y * T, 9)
	for y in range(-MARGIN, mh + MARGIN):
		face(Vector2i(OUT - 1, y), 0.0, -30000.0 + y * T, 8)

func step_site(_dt: float):
	pass

func step_text() -> Array:
	return []

func objective_text() -> String:
	return ""

func update_near():
	near = null
	prompt = ""

## A cart with somebody standing in it.
func _tub(v, p: Vector2, inside: Callable):
	var red := tint(RUST_SLOT)
	v.put("vx_dw_tub", p + Vector2(0, 3), 0.0, 1.0, red, 1.0, p.y - 2.0)
	inside.call(p)
	v.put("vx_dw_tub_front", p + Vector2(0, 3), 0.0, 1.0, red, 1.0, p.y + 7.0)
	v.add_light(p + Vector2(74, 0), 14.0, 130.0, Color(1.0, 0.92, 0.75), 1.1)

func draw_site(v):
	draw_people(v)
	var z0 := Color(0, 0, 0, 1)
	if visible_at(ME, 60.0):
		var you := Folk3.make("overalls", 5, 3)
		_tub(v, ME, func(p): Folk3.draw(v, you, p, 0.2, 9.0, p.y + 1.0, 0.0, false, "", "", 0.0))
	for p in [at_tile(24.4, 6.5), at_tile(22.0, 10.5)]:
		if visible_at(p, 60.0):
			_tub(v, p, func(q): v.put("vx_foe_rust_b_rifle", q, 0.1, 1.0, z0, 9.0, q.y + 1.0))
	var sp := at_tile(119, 10.6)
	if visible_at(sp, 200.0):
		v.put("vx_ship_prospector", sp, 0.0, 1.0, z0, 4.0, sp.y + 20.0)
