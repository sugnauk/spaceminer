extends "res://src/planets/towns/makers.gd"
## The last of the outposts to get a plan of their own: washed waste, a night market,
## ice roads, rope, resin and mushrooms. Models: outpost_seventh.py.

# ------------------------------------------------ Camp Tailings: washing old waste

static func tailings_land(m: Dictionary):
	ground(m, 1)
	area(P([-5, -5, 60, -5, 58, 14, 54, 26, 40, 27, 26, 25, 16, 34, 6, 46, -5, 48]), 1.4, lv(m, 2))      # the old heap, half of it gone
	area(P([-5, -5, 44, -5, 38, 10, 26, 14, 12, 16, 4, 28, -5, 30]), 1.4, lv(m, 3))
	area(P([60, -5, 140, -5, 140, 12, 110, 13, 84, 11, 62, 13]), 1.6, lv(m, 2))
	store(m, "arms", Vector2i(16, 66), 1, 0.4)
	store(m, "suits", Vector2i(86, 58), 1, 0.4)
	pad(m, Vector2i(55, 54), 1)
	ridge(m)

static func tailings_town(m: Dictionary):
	stair(m, 1, 44, 26, 1)
	rect(20, 47, 54, 50, surf(m, PLAZA), 0.6)
	road(m, [52, 48, 58, 50, 62, 56], 1.9, -1, PLAZA)
	road(m, [50, 47, 48, 38, 46.5, 32, 46.5, 24, 44, 18], 1.6, -1, PLAZA)
	road(m, [66, 55, 68, 46, 72, 38, 78, 28, 80, 19], 1.7, -1, PLAZA)
	road(m, [70, 48, 84, 52, 104, 54, 124, 52], 1.7, -1, PLAZA)
	road(m, [70, 63, 78, 70, 84, 80, 104, 80.4, 124, 79], 1.8, -1, PLAZA)
	road(m, [56, 63, 50, 66, 46, 74, 48, 88, 30, 88, 8, 86], 1.8, -1, PLAZA)
	road(m, [62, 68, 64, 80, 72, 92, 92, 95, 124, 93], 1.6, -1, PLAZA)
	counters(m, [58.4, 50.4, 67.4, 50.4, 72.4, 58])
	mark(m, "vx_om_washplant", 34, 41.6, Vector2(172, 68), 1.7, {"top": 33, "light": "#ffd9a0", "r": 330.0, "high": 24.0, "e": 1.2})
	# clean water comes back round through six ponds, each a little less grey than the last
	for q in [[90, 20, 0], [102, 20, 0], [114, 20.6, 2], [86, 31, 1], [98, 31.4, 0], [110, 32, 1], [92, 42, 2], [104, 42.6, 1]]:
		piece(m, "vx_ob_settler_%d" % q[2], q[0], q[1], Vector2(130, 80), 1.6)
	for q in [[14, 20, 1], [24, 19, 0], [35, 17.4, 1], [10, 34, 0], [20, 30, 1], [32, 22.6, 0], [10, 54, 1], [9, 60, 0], [56, 40, 0]]:
		piece(m, "vx_ob_tailheap_%d" % q[2], q[0], q[1], Vector2(92, 48), 1.6)
	for q in [[52, 20], [57, 31], [16, 54.6]]:
		piece(m, "vx_ob_trommel", q[0], q[1], Vector2(92, 36), 1.5)
	for q in [[60, 24], [64, 32], [24, 56], [38, 54], [31, 57], [74, 24], [44, 56], [78, 38]]:             # anybody may work a corner of it by hand
		piece(m, "vx_ob_rockerbox", q[0], q[1], Vector2(44, 24), 1.4)
	ore(m, 60, 17.6, Vector2(5, 3))
	homes(m, [70, 15, 88, 11.6, 104, 11, 120, 13, 122, 28, 122, 40, 64, 40, 52, 58, 50, 81, 36, 82, 22, 82, 10, 80, 12, 94, 26, 95, 40, 95, 54, 94, 60, 87, 76, 75, 90, 87, 104, 87, 118, 86, 72, 100, 86, 101, 102, 101, 118, 100, 124, 60, 124, 68, 8, 70, 20, 101, 46, 101],
		["vx_ob_rockerbox", "vx_int_clut_barrels", "vx_st_line", "vx_int_crates", "vx_ter_tanks"], 2)

# ------------------------------------------------ Camp Cutpurse: the night market

static func cutpurse_land(m: Dictionary):
	ground(m, 1)
	area(P([-5, -5, 140, -5, 140, 15, 112, 16, 96, 13, 70, 11, 40, 12, 24, 15, -5, 16]), 1.4, lv(m, 2))
	area(P([-5, 90, 30, 91, 56, 89, 84, 92, 110, 90, 140, 91, 140, 116, -5, 116]), 0.8, lv(m, 0))
	store(m, "arms", Vector2i(16, 58), 1, 0.4)
	store(m, "yard", Vector2i(84, 56), 1, 0.4)
	pad(m, Vector2i(56, 60), 1)
	ridge(m)

static func cutpurse_town(m: Dictionary):
	stair(m, 0, 61, 90, 0)
	rect(36, 28, 92, 33, surf(m, PLAZA), 0.4)
	road(m, [63.5, 62, 63.5, 48, 63.5, 32], 2.6, -1, PLAZA)                           # Long Row, stalls down both sides
	road(m, [38, 31, 28, 35, 20, 44, 22, 52, 40, 54, 54, 52, 63, 50], 1.9, -1, PLAZA)    # Short Row, which isn't
	road(m, [90, 31, 100, 35, 106, 42, 102, 50, 88, 51, 74, 51, 64, 50], 1.9, -1, PLAZA)
	road(m, [20, 44, 6, 42], 1.4, -1, PLAZA)
	road(m, [106, 42, 124, 40], 1.4, -1, PLAZA)
	road(m, [57, 70, 50, 79, 36, 81, 6, 80], 1.7, -1, PLAZA)
	road(m, [70, 70, 78, 81, 84, 85, 104, 85.4, 124, 84], 1.8, -1, PLAZA)
	road(m, [63.5, 74, 63.5, 88, 63.5, 98], 1.8, -1, PLAZA)
	road(m, [63.5, 97, 44, 99, 24, 98, 6, 100], 1.5, -1, PLAZA)
	road(m, [63.5, 97, 84, 100, 104, 98, 124, 99], 1.5, -1, PLAZA)
	counters(m, [59.4, 56.4, 68, 56.4, 73.4, 65])
	mark(m, "vx_om_arcade", 64, 23, Vector2(172, 66), 1.7, {"top": 28, "light": "#ffcf8a", "r": 420.0, "high": 30.0, "e": 1.7})
	var n := 0
	for y in [36.4, 40.6, 44.8]:
		for x in [58.6, 54.6, 68.6, 72.6]:
			if n % 8 != 6:
				_stall(m, n, x, y)
			n += 1
	for q in [[32, 28.6], [27, 31], [33, 38], [29, 41], [26, 47.6], [31, 49.6], [36, 50.4], [41, 50.4], [46, 49.6], [51, 48.4], [96, 28.6], [101, 31.6], [96, 38.6], [99.6, 42.4], [97, 46.6], [92, 47], [87, 47.4], [82, 47.4], [77, 47.4], [111, 37.4]]:
		_stall(m, n, q[0], q[1])
		n += 1
	for q in [[63.5, 34.2], [63.5, 38.6], [63.5, 43], [63.5, 47], [44, 34.6], [52, 34.6], [76, 34.6], [84, 34.6]]:            # lanterns over the street
		m.marks.append({"model": "vx_ob_lampstring", "p": Vector2(q[0], q[1]) * T, "sc": 1.5, "order": 2.0})
		glow(m, q[0], q[1] - 0.6, "#ffb35a", 150.0, 36.0, 1.0)
	for q in [[40, 38, 0], [48, 39, 1], [46, 43.6, 0], [80, 38, 0], [88, 39.4, 1], [84, 43, 0], [36, 43, 1], [92, 35.6, 0], [50, 56, 1], [77, 57, 0]]:
		piece(m, "vx_ob_barrow_%d" % q[2], q[0], q[1], Vector2(50, 22), 1.35)
	ore(m, 116, 26, Vector2(6, 3.4))
	homes(m, [16, 22, 28, 20, 40, 16.6, 88, 17, 102, 20, 114, 18, 10, 32, 14, 37, 40, 41, 86, 41, 112, 47, 122, 46, 8, 50, 50, 63, 50, 69, 79, 61, 79, 68, 12, 86, 24, 86, 38, 87, 52, 86, 74, 88, 82, 77, 124, 66, 124, 74, 10, 74, 14, 94, 30, 104, 46, 104, 78, 95, 92, 94, 106, 93, 120, 93, 80, 105, 98, 105, 116, 105, 34, 93],
		["vx_ob_barrow_0", "vx_int_crates", "vx_st_line", "vx_int_clut_barrels", "vx_ob_barrow_1"], 2)

static func _stall(m: Dictionary, n: int, x: float, y: float):
	piece(m, "vx_ob_stall_%d" % [0, 1, 4, 2, 3, 0, 2, 1, 3, 4][n % 10], x, y, Vector2(54, 28), 1.45, ["#ffc070", 110.0, 14.0, 0.9])

# ----------------------------------------- Whitewake Waypoint: over the ice by road

static func whitewake_land(m: Dictionary):
	ground(m, 1)
	area(P([-5, -5, 140, -5, 140, 13, 100, 12, 66, 14, 30, 11, -5, 13]), 1.6, lv(m, 2))
	area(P([-5, 84, 26, 85, 52, 82, 80, 84, 112, 82, 140, 84, 140, 116, -5, 116]), 0.8, lv(m, 0))
	store(m, "suits", Vector2i(12, 58), 1, 0.4)
	store(m, "yard", Vector2i(86, 54), 1, 0.4)
	pad(m, Vector2i(57, 58), 1)
	ridge(m)

static func whitewake_town(m: Dictionary):
	stair(m, 1, 62, 83, 0)
	rect(0, 40, Gen.W, 45, surf(m, PLAZA), 0.0)                                      # the road: straight, wide, and scraped twice a day
	rect(12, 31, 62, 40, surf(m, PLAZA), 0.0)
	rect(74, 18, 118, 40, surf(m, PLAZA), 0.0)                                       # where the trains are made up
	road(m, [64.5, 60, 64.5, 50, 64.5, 44], 2.2, -1, PLAZA)
	road(m, [58, 69, 52, 78, 34, 79.6, 6, 78], 1.7, -1, PLAZA)
	road(m, [71, 70, 76, 78, 88, 81.4, 82, 81], 1.6, -1, PLAZA)
	road(m, [64.5, 72, 64.5, 82, 64.5, 92], 1.9, -1, PLAZA)
	road(m, [64.5, 91, 46, 94, 26, 92, 6, 94], 1.6, -1, PLAZA)
	road(m, [64.5, 91, 84, 94, 104, 92, 124, 94], 1.6, -1, PLAZA)
	counters(m, [60.4, 54.4, 69.4, 54.4, 74.4, 63])
	mark(m, "vx_om_haulshed", 34, 25.4, Vector2(172, 66), 1.7, {"top": 25, "light": "#ffd9a0", "r": 340.0, "high": 24.0, "e": 1.3})
	# three trains: one just in, one loading, one waiting for its driver
	for q in [[82, 21, 0], [89.4, 21, 1], [96.8, 21, 1], [104.2, 21, 2], [82, 26.6, 0], [89.4, 26.6, 3], [96.8, 26.6, 2], [104.2, 26.6, 3], [111.6, 26.6, 1], [89, 32.4, 1], [97, 32.4, 3], [111, 33, 0], [20, 35.4, 0], [44, 36, 3], [54, 35, 1]]:
		piece(m, "vx_ob_icetrain_%d" % q[2], q[0], q[1], Vector2(100, 34), 1.35, [], PLAZA)
	mark(m, "vx_ob_pumps", 78.6, 36, Vector2.ZERO, 1.5)
	for r in [Rect2(-46, -14, 12, 14), Rect2(14, -14, 12, 14), Rect2(44, -30, 32, 60), Rect2(-24, -8, 16, 14), Rect2(0, -8, 16, 14)]:
		m.solids.append(Rect2(Vector2(78.6, 36) * T + r.position, r.size))
	m.bare.append(Rect2i(74, 33, 10, 6))
	glow(m, 78, 37, "#fff0d0", 220.0, 40.0, 1.2)
	for x in range(5, 128, 7):
		for y in [38.6, 47.4]:
			if y > 40 and absf(x - 64.5) < 4 or y < 40 and x > 11 and x < 119:
				continue
			put(m, "vx_ob_icepole", x, y, Vector2(8, 7), 1.5)
			glow(m, x, y, "#ffb84a", 80.0, 40.0, 0.7)
	for q in [[70, 17], [70, 31], [118.6, 19], [118.6, 32]]:
		put(m, "vx_ob_yardlight", q[0], q[1], Vector2(10, 9), 1.5)
		glow(m, q[0], q[1] + 2.0, "#e8f0ff", 260.0, 80.0, 1.1)
	smith(m, 78, 52)
	ore(m, 66, 24, Vector2(3.6, 5))
	homes(m, [12, 17, 26, 15.6, 46, 16, 60, 18, 12, 52, 24, 52, 36, 52, 50, 52, 50, 64, 50, 72, 80, 60, 80, 68, 92, 50, 106, 50, 120, 50, 10, 86.6, 24, 87, 38, 87, 52, 87, 76, 88, 90, 87, 106, 87, 120, 87, 14, 100, 30, 100, 46, 101, 60, 101, 78, 101, 94, 101, 110, 100, 122, 101, 124, 74],
		["vx_ter_tanks", "vx_int_clut_barrels", "vx_int_crates", "vx_st_logs", "vx_int_clut_sacks"], 2)

# ------------------------------------------------- Mandible Outpost: rope by the mile

static func mandible_land(m: Dictionary):
	ground(m, 1)
	area(P([-5, -5, 140, -5, 140, 14, 108, 16, 80, 13, 50, 15, 22, 13, -5, 15]), 1.6, lv(m, 2))
	area(P([-5, 74, 16, 75, 34, 72, 50, 74, 57, 82, 56, 96, 60, 116, -5, 116]), 1.0, lv(m, 0))         # the low field, where the water collects
	store(m, "suits", Vector2i(12, 46), 1, 0.4)
	store(m, "yard", Vector2i(84, 46), 1, 0.4)
	pad(m, Vector2i(56, 50), 1)
	ridge(m)

static func mandible_town(m: Dictionary):
	stair(m, 2, 38, 73, 0)
	rect(8, 32, 122, 35, surf(m, PLAZA), 0.6)
	road(m, [63.5, 52, 63.5, 42, 63.5, 34], 1.9, -1, PLAZA)
	road(m, [63.5, 34, 64, 26, 66, 19], 1.6, -1, PLAZA)
	road(m, [57, 60, 52, 68, 40.5, 70, 20, 69.4, 6, 68], 1.8, -1, PLAZA)
	road(m, [40.5, 70, 40.5, 78, 38, 86, 28, 90, 8, 91], 1.6, -1, PLAZA)
	road(m, [70, 60, 76, 70, 84, 76, 104, 76.4, 124, 75], 1.8, -1, PLAZA)
	road(m, [64, 64, 66, 76, 72, 88, 92, 93, 124, 91], 1.7, -1, PLAZA)
	counters(m, [59.4, 46.4, 67.6, 46.4, 72.4, 55])
	mark(m, "vx_om_tarhouse", 22, 27, Vector2(172, 62), 1.7, {"top": 28, "light": "#ff9a4a", "r": 320.0, "high": 20.0, "e": 1.4})
	smoke(m, 22.0 + 24.0 * 1.5 * 1.7 / T, 26.0, 50.0 * 1.7, 2.0)
	var x := 37.6                                                                  # the walk, in two halves with the road between
	var n := 0
	while x < 120.0:
		if absf(x - 64.6) > 4.6:
			var last := x > 114.0 or absf(x - 57.9) < 2.2
			put(m, "vx_ob_ropewalk_%d" % (2 if last else (1 if n % 5 == 2 else 0)), x, 27.4, Vector2(74, 34), 1.4)
			m.bare.append(Rect2i(int(x) - 3, 25, 6, 5))
			if n % 5 == 2:
				glow(m, x, 28.4, "#ffc070", 110.0, 14.0, 0.9)
			n += 1
		x += 4.2
	for y in [79.0, 82.6, 86.2, 94.6, 98.2, 101.8]:                                     # the fields, one strip always being cut
		for k in range(8):
			var at := 9.0 + k * 6.3
			var kind := 0 if y < 86.0 or y > 98.0 else (2 if k > 3 else 1)
			if absf(at - 40.5) > 3.0 or y > 88.0:
				piece(m, "vx_ob_fibrerow_%d" % kind, at, y, Vector2(82, 22), 1.6)
	for q in [[14, 38.4, 0], [21, 38.4, 0], [28, 38.4, 1], [35, 38.4, 0], [42, 38.4, 1], [49, 38.4, 0], [78, 38.4, 0], [85, 38.4, 1], [92, 38.4, 0], [99, 38.4, 0], [106, 38.4, 1], [113, 38.4, 0], [14, 42, 0], [21, 42, 1], [28, 42, 0], [92, 42, 1], [99, 42, 0], [106, 42, 0]]:
		piece(m, "vx_ob_hankrack_%d" % q[2], q[0], q[1], Vector2(84, 26), 1.4)
	for q in [[38, 31, 0], [71, 38, 1], [71, 42, 0], [56, 39, 1], [55, 43, 0], [120, 38, 1]]:
		piece(m, "vx_ob_ropecoil_%d" % q[2], q[0], q[1], Vector2(58, 30), 1.35)
	smith(m, 78, 66)
	ore(m, 112, 20, Vector2(6, 3))
	homes(m, [10, 19, 24, 18, 40, 20, 54, 18, 78, 20, 92, 20, 50, 49, 50, 56, 78, 50, 78, 57, 124, 52, 124, 62, 8, 74, 60, 72, 72, 80, 90, 83, 106, 83, 120, 82, 64, 88, 66, 97, 80, 99, 94, 100, 108, 99, 122, 98, 74, 106, 100, 106, 118, 106],
		["vx_ob_ropecoil_0", "vx_st_line", "vx_int_clut_barrels", "vx_ob_hankrack_0", "vx_int_crates"], 2)

# ------------------------------------------------- Fort Shardveil: tapping resin

static func shardveil_land(m: Dictionary):
	ground(m, 1)
	area(P([-5, -5, 140, -5, 140, 38, 124, 36, 108, 40, 92, 36, 80, 26, 62, 13, 40, 11, 20, 13, -5, 12]), 1.0, lv(m, 2))
	area(P([-5, -5, 140, -5, 140, 20, 118, 19, 100, 21, 86, 14, 70, 6, 30, 5, -5, 6]), 1.4, lv(m, 3))
	area(P([-5, 82, 20, 80, 44, 84, 60, 92, 70, 102, 74, 116, -5, 116]), 1.0, lv(m, 0))
	store(m, "suits", Vector2i(10, 46), 1, 0.4)
	store(m, "food", Vector2i(78, 58), 1, 0.4)
	pad(m, Vector2i(51, 50), 1)
	ridge(m)

static func shardveil_town(m: Dictionary):
	stair(m, 2, 95, 38, 1)
	stair(m, 2, 28, 82, 0)
	rect(20, 32, 58, 35, surf(m, PLAZA), 0.5)
	road(m, [58.5, 52, 58, 42, 54, 34], 1.9, -1, PLAZA)
	road(m, [66, 54, 76, 50, 88, 48, 97.5, 44, 97.5, 36, 100, 29, 124, 28], 1.7, -1, PLAZA)
	road(m, [60, 64, 64, 74, 76, 80, 96, 81, 124, 78], 1.9, -1, PLAZA)
	road(m, [54, 64, 46, 70, 30.5, 71, 6, 69], 1.8, -1, PLAZA)
	road(m, [30.5, 71, 30.5, 80, 30.5, 88, 22, 93, 6, 94], 1.7, -1, PLAZA)
	road(m, [72, 79, 82, 92, 100, 96, 124, 94], 1.6, -1, PLAZA)
	road(m, [22, 33, 12, 34, 6, 38], 1.4, -1, PLAZA)
	counters(m, [54.4, 46.4, 62.6, 46.4, 67.4, 55])
	mark(m, "vx_om_boilhouse", 40, 27, Vector2(172, 64), 1.7, {"top": 30, "light": "#ffb35a", "r": 330.0, "high": 24.0, "e": 1.4})
	smoke(m, 40.0 - 44.0 * 1.5 * 1.7 / T, 26.0, 52.0 * 1.7, 2.0)
	# the tapped wood: planted once, a tree every so many steps, thinned as they give out
	var n := 0
	for r in [[70, 24, 92, 6], [106, 25, 124, 3], [104, 34, 122, 3], [70, 31, 86, 3], [72, 38, 90, 3], [106, 44, 124, 3], [36, 90, 56, 4], [10, 87, 24, 3], [38, 99, 60, 4], [10, 100, 30, 4]]:
		for k in range(r[3]):
			var p := Vector2(lerpf(r[0], r[2], k / maxf(1.0, r[3] - 1.0)), r[1] + (k % 2) * 2.0)
			var kind: int = [0, 1, 0, 0, 2, 1, 0][n % 7]
			if piece(m, "vx_ob_taptree_%d" % kind, p.x, p.y, Vector2(20, 14), 1.5):
				m.bare.append(Rect2i(int(p.x) - 2, int(p.y) - 1, 4, 3))
				if kind < 2:
					glow(m, p.x, p.y + 0.5, "#ffb03a", 60.0, 12.0, 0.7)
			n += 1
	for q in [[60, 31, 1], [64, 35, 0], [18, 28, 1], [16, 38, 0], [66, 41, 2], [84, 34.6, 2], [92, 30, 0], [112, 40, 0], [48, 40, 1], [42, 39.6, 0], [28, 39.6, 1], [80, 45, 0], [20, 90, 2], [48, 94, 0]]:
		piece(m, "vx_ob_resinpails_%d" % q[2], q[0], q[1], Vector2(56, 30), 1.35)
	smith(m, 70, 66)
	ore(m, 14, 20, Vector2(6, 3.4))
	homes(m, [26, 16, 60, 18, 46, 45, 46, 52, 46, 59, 72, 45, 88, 53, 104, 53, 118, 54, 122, 64, 122, 70, 12, 76, 22, 76, 44, 77, 56, 74, 58, 82, 72, 86, 88, 87, 104, 87, 118, 86, 82, 100, 96, 102, 112, 101, 124, 101, 90, 24, 110, 15, 70, 95],
		["vx_ob_resinpails_0", "vx_st_logs", "vx_int_clut_barrels", "vx_st_line", "vx_int_crates"], 2)

# ------------------------------------------------ Camp Tidecaul: growing in the dark

static func tidecaul_land(m: Dictionary):
	ground(m, 1)
	area(P([-5, -5, 136, -5, 136, 14, 104, 16, 74, 13, 44, 15, 18, 13, -5, 15]), 1.4, lv(m, 2))
	area(P([-5, 60, 10, 62, 26, 70, 40, 82, 50, 96, 52, 114, -5, 114]), 0.8, lv(m, 0))
	area(P([136, 62, 112, 64, 104, 69.4, 91, 71, 80, 81, 77, 100, 78, 115, 136, 114]), 0.8, lv(m, 0))
	store(m, "suits", Vector2i(50, 60), 1, 0.4)
	pad(m, Vector2i(57, 37), 1)
	ridge(m)

static func tidecaul_town(m: Dictionary):
	stair(m, 2, 14, 65, 0)
	stair(m, 2, 106, 67, 0)
	rect(46, 27, 86, 30.4, surf(m, PLAZA), 0.5)
	road(m, [64.5, 39, 64.5, 34, 64.5, 29], 2.0, -1, PLAZA)
	road(m, [64.5, 50, 65, 56], 2.0, -1, PLAZA)
	road(m, [58, 46, 48, 50, 34, 52, 22, 56, 16.5, 60, 16.5, 72, 14, 86, 16, 98], 1.8, -1, PLAZA)
	road(m, [71, 46, 82, 50, 96, 53, 106, 57, 108.5, 62, 108.5, 74, 112, 88, 110, 98], 1.8, -1, PLAZA)
	road(m, [48, 29, 34, 32, 20, 30, 6, 32], 1.5, -1, PLAZA)
	road(m, [84, 29, 98, 32, 112, 30, 123, 32], 1.5, -1, PLAZA)
	road(m, [65, 80, 66, 90, 65, 100], 1.7, -1, PLAZA)
	counters(m, [60.4, 33.4, 69, 33.4, 74.4, 42])
	mark(m, "vx_om_capsheds", 65, 22.4, Vector2(172, 64), 1.7, {"top": 30, "light": "#ffcf8a", "r": 330.0, "high": 22.0, "e": 1.2})
	# beds in the damp on both low sides, one kind to a row
	for side in [[24.6, 1.0, 74.0], [101.4, -1.0, 76.0]]:
		for r in range(5):
			for k in range(4):
				var at := Vector2(float(side[0]) + (k * 7.4 - 0.4 * r) * float(side[1]) * 1.0, float(side[2]) + r * 6.4)
				piece(m, "vx_ob_shadebed_%d" % [0, 1, 0, 2, 1][r], at.x, at.y, Vector2(90, 56), 1.5)
	for q in [[8, 72, 0], [8, 78, 1], [8, 84, 0], [8, 92, 0], [118, 72, 0], [119, 79, 0], [119, 85, 1], [118, 94, 0], [30, 59, 0], [40, 57, 1], [94, 60, 0], [88, 56, 1], [24, 48, 0], [36, 46, 0], [90, 47, 0], [102, 49, 1]]:
		piece(m, "vx_ob_logstack_%d" % q[2], q[0], q[1], Vector2(76, 32), 1.45)
	for q in [[46, 34, 0], [50, 34, 1], [80, 34.4, 0], [84, 34.4, 0], [46, 40, 1], [83, 41, 0], [44, 23, 0], [87, 23, 1]]:
		piece(m, "vx_ob_dryrack_%d" % q[2], q[0], q[1], Vector2(56, 26), 1.4)
	smith(m, 82, 62)
	ore(m, 110, 22, Vector2(6, 3.6))
	homes(m, [12, 20, 26, 19, 38, 24, 94, 20, 122, 22, 12, 38, 26, 39, 38, 38, 94, 39, 108, 39, 120, 40, 10, 48, 48, 57, 87, 64, 118, 50, 120, 57, 46, 68, 46, 76, 58, 88, 56, 84, 73, 86, 56, 92, 75, 92, 58, 100, 74, 100, 46, 88],
		["vx_ob_dryrack_0", "vx_int_clut_barrels", "vx_ob_logstack_1", "vx_st_line", "vx_int_crates"], 2)
