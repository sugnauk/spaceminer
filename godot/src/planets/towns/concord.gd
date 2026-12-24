extends "res://src/planets/towns/kit.gd"
## Outposts of the Concord's systems.

# --------------------------------------------- Camp Hoarfrost: split by the ice

static func hoarfrost_land(m: Dictionary):
	ground(m, 3)
	area(P([0, 0, 132, 0, 132, 16, 96, 19, 60, 15, 0, 20]), 3.0, lv(m, 4))
	# the crack: steps down either side, blue ice in the bottom
	var c := P([112, -4, 104, 14, 88, 26, 82, 42, 66, 54, 60, 70, 44, 82, 36, 104])
	line(c, 13.0, lv(m, 2), 4.0)
	line(c, 9.0, lv(m, 1), 3.0)
	line(c, 4.0, lv(m, 0), 2.0)
	line(c, 2.6, nat(m, WET), 1.6)
	store(m, "suits", Vector2i(90, 52), 3)
	store(m, "food", Vector2i(12, 24), 3)
	pad(m, Vector2i(16, 58), 3)
	ridge(m)

static func hoarfrost_town(m: Dictionary):
	road(m, [32, 64, 44, 58, 52, 50, 44, 46, 30, 45], 1.7)
	# over the crack on blocks of its own ice
	road(m, [48, 54, 60, 58, 70, 62, 84, 66, 90, 74], 1.9, 3, PLAZA)
	road(m, [90, 74, 100, 78, 118, 76], 1.7)
	road(m, [72, 24, 64, 36, 52, 50], 1.4)
	road(m, [98, 74, 90, 62, 86, 50, 98, 42, 112, 40], 1.4)
	counters(m, [46, 63, 38, 60, 36, 72])
	mark(m, "vx_om_gantry", 85, 34, Vector2.ZERO, 2.2)
	mark(m, "vx_om_icesaw", 85, 34, Vector2.ZERO, 2.2, {"n": 3, "fps": 10.0, "order": 1.0, "light": "#9fd8ff", "r": 190.0, "high": 40.0, "e": 1.0})
	for x in [-1.0, 1.0]:                # its two feet; you walk under the beam
		m.solids.append(Rect2(Vector2(85 + x * 4.0, 34) * T - Vector2(33, 30), Vector2(66, 60)))
	m.bare.append(Rect2i(78, 30, 14, 8))
	smith(m, 60, 44)
	ore(m, 118, 90, Vector2(8, 5))
	homes(m, [58, 28, 70, 20, 54, 40, 112, 34, 122, 44, 104, 44, 84, 84, 98, 88, 34, 84, 20, 84, 116, 24, 76, 80], ["vx_int_crates", "vx_ter_tanks", "vx_st_logs", "vx_int_clut_canisters", "vx_st_tank"])
	for q in [[8, 52], [9, 58], [8, 80], [52, 22]]:
		put(m, "vx_fo_wall_0", q[0], q[1], Vector2(48, 16), 1.5)
