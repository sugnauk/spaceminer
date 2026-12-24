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

# --------------------------------------- Lamplight Waypoint: one road over the water

const _WAY := [-3, 88, 14, 90, 30, 84, 44, 78, 58, 72, 68, 62, 78, 48, 92, 38, 108, 36, 122, 28, 139, 26]

static func lamplight_land(m: Dictionary):
	m.land.bed = Gen.biomes().WATER
	m.land.glint = Color(1.0, 0.9, 0.7, 0.3)
	ground(m, 1)
	area(P([-5, 13, 142, 13, 142, 110, -5, 110]), 0.0, wet(m, 0))
	line(P(_WAY), 6.6, flat(m, 1), 2.0)
	for e in _ISLETS:
		oval(Vector2(e[0], e[1]), Vector2(e[2], e[3]), 1.0, flat(m, 1))
	store(m, "arms", Vector2i(26, 51), 1, 0.57)
	store(m, "suits", Vector2i(82, 52), 1, 0.57)
	pad(m, Vector2i(57, 60), 1)
	ridge(m)

const _ISLETS := [[18, 32, 13, 8], [46, 29, 12, 7], [71, 25, 10, 6.5], [15, 66, 9, 7], [90, 91, 14, 7.5], [118, 85, 13, 9], [58, 95, 13, 6], [126, 52, 8, 9]]

static func lamplight_town(m: Dictionary):
	m.land.tree = 0.04
	road(m, _WAY, 2.0, 1, PLAZA, false)
	road(m, [38, 80, 39, 74, 40, 70], 1.8, 1, PLAZA, false)
	road(m, [72, 72, 84, 74, 98, 73, 112, 72], 1.8, 1, PLAZA, false)
	Bridges.bridge(m, "pier", [30, 52, 24, 44, 20, 36], 1)
	Bridges.bridge(m, "pier", [20, 33, 32, 30, 46, 30, 58, 27, 70, 26, 80, 34, 88, 40], 1)
	Bridges.bridge(m, "pier", [112, 72, 118, 78, 118, 86], 1)
	Bridges.bridge(m, "pier", [118, 87, 104, 91, 90, 92, 74, 95, 58, 95, 50, 88, 46, 78], 1)
	Bridges.bridge(m, "pier", [112, 70, 120, 62, 126, 53, 122, 40, 116, 32], 1)
	counters(m, [55, 70.6, 73.6, 58, 74, 68])
	# lamps on both sides, all the way over
	var c := curve(P(_WAY))
	for i in range(8, c.size() - 6, 8):
		var q := c[i] + (c[i + 1] - c[i - 1]).orthogonal().normalized() * (3.1 if i % 16 else -3.1)
		if q.distance_to(Vector2(86, 42)) > 7.0 and fits(m, q * T, Vector2(8, 8)):
			put(m, "vx_ob_lamppost", q.x, q.y, Vector2(8, 8), 1.35)
			glow(m, q.x + 0.3, q.y, "#ffc46a", 130.0, 36.0, 1.0)
	mark(m, "vx_om_lantern", 86, 42.4, Vector2.ZERO, 2.5, {"top": 40, "light": "#ffc46a", "r": 420.0, "high": 90.0, "e": 1.7})
	for x in [80.6, 91.4]:                  # its two posts
		m.solids.append(Rect2(Vector2(x - 0.9, 41.8) * T, Vector2(1.8, 1.3) * T))
	ore(m, 121, 87, Vector2(7, 5))
	homes(m, [10, 84, 18, 94, 28, 89, 50, 81, 100, 42, 111, 41, 118, 34, 128, 32, 98, 32, 12, 30, 22, 36, 14, 36, 42, 26, 51, 33, 72, 22, 66, 29, 14, 64, 14, 70, 82, 88, 96, 95, 98, 88, 111, 82, 122, 79, 50, 98, 64, 99, 54, 91, 128, 47, 128, 57], ["vx_fl_basket", "vx_int_clut_sacks", "vx_cd_stall", "vx_st_line", "vx_int_crates"], 1)
	for i in range(170):
		var q := Vector2(6 + fmod(i * 37.7, Gen.W - 12.0), 18 + fmod(i * 23.3, Gen.H - 24.0))
		var t := Vector2i(q)
		if m.nat_pre[Gen.idx(t.x, t.y)] == WET and not m.span.has(Gen.idx(t.x, t.y)) and [Vector2i(3, 0), Vector2i(-3, 0), Vector2i(0, 3), Vector2i(0, -3)].any(func(d): return m.nat_pre[Gen.idx(t.x + d.x, t.y + d.y)] == 0):
			put(m, ["vx_fl_reeds", "vx_fl_c_pads"][i % 2], q.x, q.y)
