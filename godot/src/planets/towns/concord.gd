extends "res://src/planets/towns/kit.gd"
## Outposts of the Concord's systems.

const Bridges := preload("res://src/planets/towns/bridges.gd")

# --------------------------------------------- Camp Hoarfrost: split by the ice

static func hoarfrost_land(m: Dictionary):
	ground(m, 3)
	area(P([0, 0, 112, 0, 112, 15, 84, 18, 52, 14, 0, 19]), 3.0, lv(m, 4))
	# the crack: steps down either side, blue ice in the bottom
	var c := P([98, -4, 90, 14, 76, 26, 70, 40, 57, 50, 51, 64, 40, 78, 32, 104])
	line(c, 9.5, lv(m, 2), 3.0)
	line(c, 6.6, lv(m, 1), 2.4)
	line(c, 3.8, lv(m, 0), 1.6)
	line(c, 2.6, nat(m, WET), 1.4)
	store(m, "suits", Vector2i(72, 48), 3)
	store(m, "food", Vector2i(10, 24), 3)
	pad(m, Vector2i(18, 54), 3)
	ridge(m)

static func hoarfrost_town(m: Dictionary):
	road(m, [30, 60, 38, 55, 42, 49, 36, 45, 24, 45], 1.7)
	# a steel arch over the crack, from the pad to the armour hall
	Bridges.bridge(m, "truss", [32, 63, 42, 64, 54, 65, 66, 67, 78, 69], 3)
	road(m, [66, 67, 78, 69, 90, 69, 102, 72], 1.7)
	road(m, [60, 24, 54, 34, 44, 44, 41, 50], 1.4)
	road(m, [68, 66, 68, 56, 72, 45, 84, 41, 98, 40], 1.4)
	counters(m, [39, 59, 34, 72, 40, 52])
	mark(m, "vx_om_gantry", 73, 33, Vector2.ZERO, 2.2)
	mark(m, "vx_om_icesaw", 73, 33, Vector2.ZERO, 2.2, {"n": 3, "fps": 10.0, "order": 1.0, "light": "#9fd8ff", "r": 190.0, "high": 40.0, "e": 1.0})
	for x in [-1.0, 1.0]:                # its two feet; you walk under the beam
		m.solids.append(Rect2(Vector2(73 + x * 4.0, 33) * T - Vector2(33, 30), Vector2(66, 60)))
	m.bare.append(Rect2i(66, 29, 14, 8))
	smith(m, 20, 76)
	ore(m, 98, 86, Vector2(8, 5))
	homes(m, [48, 28, 58, 20, 46, 38, 98, 34, 104, 46, 88, 42, 68, 80, 82, 82, 24, 80, 14, 78, 98, 24, 62, 76], ["vx_int_crates", "vx_ter_tanks", "vx_st_logs", "vx_int_clut_canisters", "vx_st_tank"])
	for q in [[8, 50], [9, 56], [8, 76], [44, 21]]:
		put(m, "vx_fo_wall_0", q[0], q[1], Vector2(48, 16), 1.5)
