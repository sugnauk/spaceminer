extends "res://src/planets/towns/kit.gd"
## Outposts of the free traders.

const Bridges := preload("res://src/planets/towns/bridges.gd")

# --------------------------------------------------- Tradewind Rest: islands

static func tradewind_land(m: Dictionary):
	for i in range(Gen.W * Gen.H):
		m.lv[i] = 1
		m.nat_pre[i] = WET
	area(P([0, 0, 144, 0, 144, 13, 100, 15, 60, 11, 0, 14]), 2.0, func(i):
		m.lv[i] = 3
		m.nat_pre[i] = 0)
	for e in [[70, 26, 12, 8], [120, 24, 13, 8], [134, 44, 8, 7], [86, 92, 13, 7], [18, 84, 13, 9], [58, 52, 7, 5], [134, 92, 8, 6]]:
		oval(Vector2(e[0], e[1]), Vector2(e[2], e[3]), 2.2, nat(m, 0))
	store(m, "food", Vector2i(12, 26), 1)
	store(m, "yard", Vector2i(84, 44), 1)
	pad(m, Vector2i(42, 70), 1)
	ridge(m)

static func tradewind_town(m: Dictionary):
	# piers round the harbour, planks over moored boats to the outer islands
	for e in [[27, 46, 28, 56, 44, 62, 50, 72], [46, 40, 56, 44, 60, 52, 54, 62, 50, 72], [58, 50, 72, 54, 88, 60], [57, 78, 70, 86, 84, 92], [86, 92, 98, 84, 103, 70]]:
		Bridges.bridge(m, "pier", e, 1)
	for e in [[46, 34, 58, 30, 68, 28], [72, 28, 88, 32, 102, 46], [72, 26, 96, 22, 116, 24], [122, 26, 132, 34, 134, 44, 120, 52], [44, 78, 30, 82, 18, 86], [92, 92, 114, 94, 132, 92]]:
		Bridges.bridge(m, "boats", e, 1)
	counters(m, [60, 74, 60, 80, 40, 74])
	mark(m, "vx_om_lighthouse", 14, 80, Vector2(80, 46), 1.9, {"light": "#ffe6a8", "r": 210.0, "high": 60.0, "e": 1.5, "sweep": 170.0})
	smith(m, 23, 85)
	ore(m, 134, 93, Vector2(5, 4))
	homes(m, [66, 22, 78, 25, 116, 20, 128, 23, 134, 42, 82, 89, 92, 91, 134, 46], ["vx_st_line", "vx_int_clut_sacks", "vx_cd_stall", "vx_int_crates"], 2)
	for q in [[74, 74], [30, 66], [112, 36], [70, 40]]:
		put(m, "vx_cd_barge", q[0], q[1], Vector2(150, 40))
