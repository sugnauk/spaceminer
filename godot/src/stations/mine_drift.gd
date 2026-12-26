extends "res://src/stations/mine_site.gd"
## The old drift under Deadweight: the second leg of the way out
## (mine_prison.gd, the roof fall you blew open). The blast let the water in
## and it climbs after you: along the bottom gallery, up, back along the
## middle one, up, and out along the top to the ore line and an empty cart
## (mine_ride.gd). Flood doors you wind shut behind you hold it for a while.

const WAY := [[[6, 40], [18, 41], [30, 39], [44, 40], [56, 38], [60, 32], [55, 26]], [[55, 26], [42, 25], [30, 27], [18, 25], [10, 22], [9, 15], [15, 11]], [[15, 11], [28, 12], [42, 10], [54, 12], [66, 11]]]
const ENDS := [[[30, 39], [32, 45], [38, 46]], [[30, 27], [32, 20], [39, 18]], [[42, 10], [44, 5], [50, 4]], [[18, 25], [20, 32]]]

func generate():
	dress_up()
	mw = 76
	mh = 52
	gr = Grid.new(mw, mh)
	for l in WAY:
		dig(l, 1.9, "rock", "The old drift")
	for l in ENDS:
		dig(l, 1.4, "rock", "The old drift")
	chamber(66, 11, 5.0, 3.8, "rock", "The ore line")
	rails([[62, 11], [75, 11]])
	for q in tiles_of():
		if q.y > 36 or (q.y > 33 and q.x > 50):
			wet[q] = true
	finish(["The old drift", "The ore line"], at_tile(70, 11))
	lay_rock()
	thing("vx_dw_fall", 5.0, 37.4, 4.0)
	thing("vx_dw_fall", 39.0, 45.4, 4.0)
	thing("vx_dw_fall", 40.0, 17.4, 4.0)
	thing("vx_dw_fall", 50.6, 3.4, 4.0)
	for l in [[12.0, 40.6], [24.0, 40.0], [37.0, 39.2], [50.0, 39.0], [48.0, 25.4], [36.0, 26.0], [24.0, 25.8], [21.0, 11.6], [35.0, 11.0], [48.0, 11.0]]:
		timber(l[0], l[1], 4)
	for l in [[64.0, 7.8], [69.0, 8.0], [18.6, 30.6]]:
		prop(l[0], l[1])
	for l in [[57.6, 29.0], [9.4, 18.8]]:
		thing("vx_dw_sluice", l[0], l[1], 1.0)
		pools.append([at_tile(l[0], l[1] + 0.8), 3.6, OIL, 1.0])
	thing("vx_dw_cart", 43.0, 23.8)
	thing("vx_dw_tub", 68.0, 11.6, 6.0)
	thing("vx_dw_cart", 64.4, 13.4)
	for l in [[33.4, 25.6, 2], [21.0, 23.8, 1], [45.0, 8.6, 3]]:
		ore(l[0], l[1], l[2], false)
	pools.append([at_tile(67, 11), 5.0, OIL, 1.0])
	player.p = at_tile(50.0, 25.6)

func tiles_of() -> Array:
	var out: Array = []
	for y in range(mh):
		for x in range(mw):
			if gr.at(x, y) != Grid.VOID:
				out.append(Vector2i(x, y))
	return out

func light_mood() -> String:
	return "mine_deep"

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
