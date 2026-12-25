extends "res://src/planets/towns/works.gd"
## More outposts that live by a trade: stone, steam, charcoal, chain, freight,
## radio and wine. Models: outpost_sixth.py.

## Lengths of something in a row along the points a (tiles), turned with it, wherever the
## ground is level and free: vines, ricks, ropes. `pick` gives the model of the nth.
static func rows(m: Dictionary, a: Array, pick: Callable, step: float, solid: Vector2, sc := 1.0, n := 0) -> int:
	var at: PackedVector2Array = Bridges._cut(curve(P(a)), step * sc)
	for i in range(at.size() - 1):
		var p := (at[i] + at[i + 1]) * 0.5
		var l := int(m.lv[Gen.idx(Gen.tile_of(p).x, Gen.tile_of(p).y)])
		var free := true
		for q in range(5):
			var e := at[i].lerp(at[i + 1], q / 4.0)
			free = free and int(m.lv[Gen.idx(Gen.tile_of(e).x, Gen.tile_of(e).y)]) == l and fits(m, e, Vector2(6, solid.y * sc - 8.0))
		n += 1
		if not free:
			continue
		m.marks.append({"model": str(pick.call(n)), "p": p, "a": wrapf((at[i + 1] - at[i]).angle(), -PI * 0.5, PI * 0.5), "sc": sc * at[i].distance_to(at[i + 1]) / (step * sc)})
		m.bare.append(Rect2i(Gen.tile_of(p) - Vector2i(2, 1), Vector2i(5, 3)))
		for q in range(4):
			m.place["late"] = m.place.get("late", []) + [Rect2(at[i].lerp(at[i + 1], (q + 0.5) / 4.0), Vector2.ZERO).grow(solid.y * sc * 0.5)]
	return n

## The solids of rows() go down once all of them stand, so that neighbours don't shut each other out.
static func laid(m: Dictionary):
	m.solids.append_array(m.place.get("late", []))
	m.place.late = []

static func smoke(m: Dictionary, x: float, y: float, high: float, thick := 1.4):
	m["steam"] = m.get("steam", []) + [[Vector2(x, y) * T, high * Gen.VOX, thick]]

# ------------------------------------------------- Scoria Outpost: a stone quarry

static func scoria_land(m: Dictionary):
	ground(m, 1)
	area(P([64, -5, 140, -5, 140, 13, 104, 14, 84, 12, 64, 14]), 1.2, lv(m, 2))
	# sawn back into the hill a bench at a time, every corner square
	area(P([-5, -5, 64, -5, 64, 22, 58, 22, 58, 30, 50, 30, 50, 39, 30, 39, 30, 36, 14, 36, 14, 44, -5, 44]), 0.0, lv(m, 2))
	area(P([-5, -5, 60, -5, 60, 16, 46, 16, 46, 26, 38, 26, 38, 29, 20, 29, 20, 26, 8, 26, 8, 34, -5, 34]), 0.0, lv(m, 3))
	area(P([-5, -5, 50, -5, 50, 13, 30, 13, 30, 19, 12, 19, 12, 16, -5, 16]), 0.0, lv(m, 4))
	store(m, "suits", Vector2i(86, 19), 1, 0.4)
	store(m, "yard", Vector2i(84, 58), 1, 0.4)
	pad(m, Vector2i(62, 43), 1)
	ridge(m)

static func scoria_town(m: Dictionary):
	stair(m, 0, 40, 39, 1)
	rect(12, 56, 56, 61, surf(m, PLAZA), 0.0)                                      # where the slabs are loaded
	road(m, [42.5, 37, 42.5, 44, 48, 49, 63, 50], 1.9, -1, PLAZA)
	road(m, [54, 58, 60, 59, 66, 57], 2.0, -1, PLAZA)
	road(m, [70, 44, 70, 36, 76, 30, 80, 24, 80, 17], 1.7, -1, PLAZA)
	road(m, [76, 49, 88, 45, 102, 42, 124, 44], 1.8, -1, PLAZA)
	road(m, [70, 57, 72, 70, 78, 84, 78, 86, 100, 86.4, 124, 85], 1.8, -1, PLAZA)
	road(m, [71, 68, 58, 76, 40, 77, 22, 74, 6, 76], 1.7, -1, PLAZA)
	road(m, [77, 84, 66, 92, 46, 94, 26, 91, 6, 93], 1.6, -1, PLAZA)
	counters(m, [66, 39.6, 74, 39.6, 79.4, 53])
	mark(m, "vx_om_sawhall", 33, 51, Vector2(172, 64), 1.7, {"top": 28, "light": "#ffd9a0", "r": 320.0, "high": 30.0, "e": 1.2})
	for q in [[24, 33.4, 1.5], [53, 25.6, 1.5], [12, 22, 1.4]]:
		mark(m, "vx_ob_derrick", q[0], q[1], Vector2(40, 24), q[2], {"top": 38})
		m.bare.append(Rect2i(int(q[0]) - 4, int(q[1]) - 3, 11, 5))
	for q in [[33, 33, 0], [45, 34, 1], [10, 40, 1], [17, 40.6, 0], [22, 40.6, 2], [26, 23.6, 0], [36, 22.4, 1], [42, 20.6, 0], [16, 22.6, 0], [55, 19.6, 1], [52, 35, 0], [56, 34.6, 1], [56, 40, 2], [10, 47, 1], [10, 51.6, 0], [18, 63.6, 0], [24, 63.6, 1], [30, 63.6, 2], [38, 63.6, 1], [44, 63.6, 0], [52, 64, 1], [22, 15.4, 0], [38, 15.6, 1]]:
		piece(m, "vx_ob_stoneblock_%d" % q[2], q[0], q[1], Vector2(66, 30), 1.35)
	smith(m, 58, 66)
	ore(m, 40, 32.6, Vector2(5, 2.6))
	homes(m, [70, 20, 76, 13.6, 90, 13, 104, 15, 118, 15, 74, 36, 84, 41, 96, 48, 108, 50, 120, 50, 116, 39, 100, 40, 48, 71, 36, 71, 22, 69, 10, 69, 12, 82, 26, 83, 40, 85, 54, 84, 66, 80, 90, 92, 104, 92, 118, 92, 34, 99, 50, 100, 66, 99, 82, 98, 14, 99, 98, 99],
		["vx_ob_stoneblock_0", "vx_int_clut_barrels", "vx_st_line", "vx_int_crates", "vx_ob_stoneblock_2"], 2)

# ------------------------------------------------- Emberlode Outpost: hot ground

const _WELLS := [[14, 20], [27, 16.6], [41, 19], [56, 17], [71, 20], [9, 33], [84, 16.4]]

static func emberlode_land(m: Dictionary):
	ground(m, 1)
	area(P([-5, -5, 140, -5, 140, 34, 120, 33, 106, 27, 92, 26, 78, 28, 60, 26, 44, 28, 24, 27, 14, 38, -5, 40]), 1.2, lv(m, 2))
	area(P([-5, -5, 140, -5, 140, 12, 112, 14, 84, 11, 50, 12, 20, 11, -5, 13]), 1.8, lv(m, 3))
	store(m, "suits", Vector2i(88, 34), 1, 0.4)
	store(m, "food", Vector2i(82, 66), 1, 0.4)
	pad(m, Vector2i(59, 55), 1)
	ridge(m)

static func emberlode_town(m: Dictionary):
	stair(m, 0, 64, 27, 1)
	rect(10, 48, 54, 51.4, surf(m, PLAZA), 0.0)
	road(m, [66.5, 57, 66.5, 46, 66.5, 32, 66.5, 23], 1.9, -1, PLAZA)
	road(m, [52, 50, 58, 52, 62, 56], 1.9, -1, PLAZA)
	road(m, [73, 58, 80, 56, 92, 56, 108, 56, 124, 57], 1.8, -1, PLAZA)
	road(m, [68, 69, 70, 78, 80, 88, 98, 88.4, 124, 87], 1.8, -1, PLAZA)
	road(m, [61, 66, 56, 74, 55, 86, 58, 98], 1.7, -1, PLAZA)
	road(m, [66.5, 23, 50, 23, 34, 22.4, 20, 25, 7, 26], 1.4, -1, PLAZA)
	road(m, [66.5, 23, 78, 23, 96, 20, 124, 21], 1.4, -1, PLAZA)
	counters(m, [62.4, 51.4, 71.4, 51.4, 76.4, 63])
	mark(m, "vx_om_turbine", 33, 43, Vector2(172, 60), 1.7, {"top": 27, "light": "#ffcf8a", "r": 340.0, "high": 30.0, "e": 1.4})
	for q in [[8, 45], [57.4, 38.4], [77, 40.6]]:                                    # three towers, each with its cloud
		mark(m, "vx_ob_cooler", q[0], q[1], Vector2(66, 54), 1.7)
		smoke(m, q[0], q[1], 52.0 * 1.7, 3.4)
	for i in range(_WELLS.size()):
		var w: Array = _WELLS[i]
		if piece(m, "vx_ob_wellhead", w[0], w[1], Vector2(36, 26), 1.5):
			smoke(m, w[0], w[1], 30.0 * 1.5, 1.2)
	for r in [[14, 21.6, 16, 28, 22, 33, 28, 38.6], [41, 20.6, 41, 30, 37, 39], [84, 18, 83, 30, 79, 38.6], [71, 21.4, 72, 30, 76, 38.6], [9, 34.6, 9, 40]]:
		Bridges.track(m, "vx_ob_gaspipe", r)
	var n := 0                                                                     # what waste heat is good for
	for y in [59.0, 65.4, 71.8, 78.2, 84.6, 91.0]:
		for k in range(6):
			var x := 9.4 + k * 7.6 + (1.6 if int(y) % 2 else 0.0)
			if (k * 5 + int(y)) % 11 != 4:
				piece(m, "vx_ob_hothouse_%d" % int((n / 3) % 2), x, y, Vector2(90, 42), 1.5, ["#ffcf8a", 90.0, 14.0, 0.5])
			n += 1
	smith(m, 78, 49)
	ore(m, 110, 17, Vector2(7, 3.6))
	homes(m, [24, 13, 38, 14, 60, 13.6, 76, 15, 96, 14.6, 116, 27, 98, 25, 86, 30, 84, 36, 80, 62, 78, 72, 72, 50, 90, 60, 104, 61, 118, 61, 66, 76, 64, 84, 66, 93, 78, 94, 92, 94, 106, 94, 120, 94, 72, 101, 88, 101, 104, 101, 118, 101, 48, 98, 34, 98, 20, 98, 122, 72, 122, 80],
		["vx_ter_tanks", "vx_int_clut_barrels", "vx_st_line", "vx_int_crates", "vx_int_clut_sacks"], 2)

# --------------------------------------------------- Camp Soot: charcoal burners

static func soot_land(m: Dictionary):
	ground(m, 2)
	area(P([-5, 74, 20, 76, 42, 74, 62, 76, 84, 82, 104, 84, 130, 82, 130, 112, -5, 112]), 1.0, lv(m, 1))
	area(P([-5, -5, 130, -5, 130, 14, 96, 15, 70, 12, 40, 14, 18, 12, -5, 14]), 1.6, lv(m, 3))
	store(m, "suits", Vector2i(80, 52), 2, 0.4)
	pad(m, Vector2i(54, 47), 2)
	ridge(m)

static func soot_town(m: Dictionary):
	stair(m, 1, 58, 76, 1)
	rect(46, 32, 84, 35, surf(m, PLAZA), 0.6)
	road(m, [60, 49, 59, 41, 60, 34], 1.9, -1, PLAZA)
	# a loop out round the clamps, so that somebody can always get to a bad one
	road(m, [55, 52, 48, 46, 40, 38, 26, 35, 12, 39, 7, 50, 11, 63, 24, 68, 40, 67, 50, 61, 56, 58], 1.5, -1, PLAZA)
	road(m, [68, 52, 78, 46, 92, 45, 108, 47, 122, 45], 1.7, -1, PLAZA)
	road(m, [60.5, 61, 60.5, 70, 60.5, 82, 64, 90, 76, 95, 94, 95, 122, 93], 1.8, -1, PLAZA)
	road(m, [61, 84, 50, 90, 34, 90, 20, 86, 6, 88], 1.6, -1, PLAZA)
	road(m, [64, 66, 74, 73, 84, 74, 104, 74, 122, 72], 1.7, -1, PLAZA)
	road(m, [82, 33, 92, 28, 104, 29, 122, 26], 1.4, -1, PLAZA)
	counters(m, [57, 43.4, 65, 43.4, 72.4, 57])
	mark(m, "vx_om_retorts", 65, 26.6, Vector2(172, 60), 1.7, {"top": 27, "light": "#ff9a4a", "r": 320.0, "high": 20.0, "e": 1.4})
	for x in [-33.5, 0.5]:
		smoke(m, 65.0 + x * 1.5 * 1.7 / T, 26.0, 52.0 * 1.7, 1.8)
	for q in [[15, 45, 1], [24, 42, 1], [33, 44.6, 0], [42, 47.6, 2], [14, 54, 2], [23.4, 51, 1], [32.6, 54, 1], [41.6, 57, 1], [19, 62, 1], [29, 62.4, 0]]:
		if piece(m, "vx_ob_clamp_%d" % q[2], q[0], q[1], Vector2(56, 44), 1.7) and q[2] == 1:
			smoke(m, q[0], q[1], 17.0 * 1.7, 1.5)
			glow(m, q[0], q[1], "#ff7a2c", 80.0, 26.0, 0.8)
	for q in [[37.4, 50.6], [27, 57], [46, 53.4]]:
		piece(m, "vx_ob_coalsacks", q[0], q[1], Vector2(52, 24), 1.2)
	var n := 0                                                                     # the wood yard
	for y in [19.0, 22.6, 33.0, 36.6, 40.2]:
		for k in range(5):
			piece(m, "vx_ob_cordwood_%d" % (1 if (n * 3) % 7 == 2 else 0), 91.0 + k * 6.6 + (n % 2) * 0.6, y, Vector2(84, 24), 1.35)
			n += 1
	smith(m, 74, 41)
	ore(m, 30, 20, Vector2(7, 3.6))
	homes(m, [12, 17, 18, 27, 34, 28, 44, 21, 44, 29, 86, 18, 104, 16, 10, 80, 24, 80, 38, 82, 50, 82, 70, 84, 82, 88, 96, 89, 112, 88, 118, 78, 100, 79, 88, 79, 14, 94, 28, 96, 42, 96, 54, 97, 68, 97, 84, 101, 100, 101, 116, 100, 46, 72, 32, 73, 72, 67, 118, 52, 118, 62],
		["vx_ob_cordwood_1", "vx_int_clut_barrels", "vx_st_line", "vx_ob_coalsacks", "vx_int_crates"], 2)

# ------------------------------------------------ Weld Outpost: chain and anchors

static func weld_land(m: Dictionary):
	ground(m, 1)
	area(P([-5, -5, 140, -5, 140, 46, 118, 45, 96, 42, 74, 41, 40, 41, 20, 44, -5, 43]), 0.9, lv(m, 2))
	area(P([-5, -5, 140, -5, 140, 13, 104, 14, 66, 11, 30, 13, -5, 12]), 1.6, lv(m, 3))
	store(m, "food", Vector2i(12, 50), 1, 0.4)
	store(m, "arms", Vector2i(86, 54), 1, 0.4)
	pad(m, Vector2i(57, 53), 1)
	ridge(m)

static func weld_town(m: Dictionary):
	stair(m, 0, 62, 41, 1)
	rect(34, 31.6, 80, 35, surf(m, PLAZA), 0.4)
	road(m, [64.5, 55, 64.5, 46, 64.5, 33], 2.0, -1, PLAZA)
	road(m, [58, 64, 52, 71, 40, 72, 20, 72, 6, 71], 1.8, -1, PLAZA)
	road(m, [71, 64, 78, 72, 92, 74, 112, 74, 124, 72], 1.8, -1, PLAZA)
	road(m, [64.5, 67, 64.5, 76, 64.5, 96], 1.8, -1, PLAZA)
	road(m, [6, 84, 40, 84, 64, 84, 94, 84, 124, 84], 1.5, -1, PLAZA)                # two streets the company built, straight as a rule
	road(m, [6, 95.4, 40, 95.4, 64, 95.4, 94, 95.4, 124, 95.4], 1.5, -1, PLAZA)
	road(m, [80, 33, 92, 34, 104, 30, 124, 31], 1.6, -1, PLAZA)
	road(m, [35, 33, 24, 32, 14, 27, 6, 28], 1.5, -1, PLAZA)
	counters(m, [60, 49.4, 69.4, 49.4, 74.4, 58])
	mark(m, "vx_om_chainforge", 57, 24.6, Vector2(172, 64), 1.7, {"top": 30, "light": "#ff8a3c", "r": 340.0, "high": 18.0, "e": 1.7})
	smoke(m, 57.0 + 45.0 * 1.5 * 1.7 / T, 24.0, 54.0 * 1.7, 2.0)
	Bridges.track(m, "vx_ob_chainbed", [14, 38.6, 30, 38.6, 58, 38.6], {"sc": 1.2})     # pulled tight, end to end
	for q in [[55, 45.4], [74, 45.4]]:
		mark(m, "vx_ob_anchor_0", q[0], q[1], Vector2(40, 16), 1.8)
	var n := 0
	for y in [18.6, 24.0, 36.4, 40.4]:                                              # finished work, waiting for a ship
		for k in range(5):
			var md: String = ["vx_ob_anchor_1", "vx_ob_chainheap_0", "vx_ob_anchor_1", "vx_ob_chainheap_1"][n % 4]
			piece(m, md, 86.0 + k * 7.4 + (n % 2) * 0.8, y, Vector2(84, 38), 1.3)
			n += 1
	for q in [[34, 28.4, 1], [30, 24, 0], [80, 28, 1]]:
		piece(m, "vx_ob_chainheap_%d" % q[2], q[0], q[1], Vector2(80, 36), 1.3)
	ore(m, 18, 20, Vector2(6, 3.4))
	var row: Array = []
	for y in [79.6, 91.0]:
		for x in [10.0, 18.0, 26.0, 34.0, 42.0, 50.0, 57.0, 72.0, 80.0, 88.0, 96.0, 104.0, 112.0, 120.0]:
			row.append_array([x, y])
	homes(m, row, ["vx_int_clut_barrels", "vx_st_line", "vx_int_crates", "vx_int_clut_sacks"], 1)
	homes(m, [32, 16, 46, 15, 74, 16, 82, 14, 98, 14, 114, 15, 8, 34, 48, 58, 50, 64, 80, 52, 80, 58, 120, 56, 120, 64, 14, 101, 34, 101, 52, 101, 76, 101, 94, 101, 112, 101],
		["vx_ob_chainheap_1", "vx_int_clut_barrels", "vx_st_logs", "vx_int_crates"], 2)

# ----------------------------------------------- Hullmark Outpost: a freight yard

static func hullmark_land(m: Dictionary):
	ground(m, 2)
	area(P([-5, 80, 24, 81, 50, 79, 80, 81, 108, 82, 140, 82, 140, 112, -5, 112]), 0.8, lv(m, 1))
	area(P([-5, -5, 140, -5, 140, 11, 100, 12, 60, 10, 30, 12, -5, 11]), 1.4, lv(m, 3))
	store(m, "suits", Vector2i(12, 54), 2, 0.4)
	store(m, "food", Vector2i(86, 56), 2, 0.4)
	pad(m, Vector2i(58, 54), 2)
	ridge(m)

static func hullmark_town(m: Dictionary):
	stair(m, 1, 63, 79, 1)
	rect(8, 16, 100, 47, surf(m, PLAZA), 0.0)                                       # the yard
	road(m, [65.5, 56, 65.5, 45], 2.2, -1, PLAZA)
	road(m, [98, 41, 108, 41, 116, 45, 124, 46], 2.0, -1, PLAZA)
	road(m, [98, 24, 110, 24, 124, 21], 1.8, -1, PLAZA)
	road(m, [59, 66, 52, 74, 40, 75, 20, 75, 6, 73], 1.8, -1, PLAZA)
	road(m, [72, 66, 80, 75, 94, 77, 112, 77, 124, 74], 1.8, -1, PLAZA)
	road(m, [65.5, 68, 65.5, 78, 65.5, 88], 1.9, -1, PLAZA)
	road(m, [65.5, 87, 50, 90, 30, 88, 6, 90], 1.7, -1, PLAZA)
	road(m, [65.5, 87, 80, 91, 100, 88, 124, 90], 1.7, -1, PLAZA)
	counters(m, [61.4, 50, 70, 50, 75.4, 59])
	# the crane: two legs on rails, five lengths of bridge between them, a box half way across
	var c := Vector2(43, 31)
	var sc := 1.7
	for s in [-1.0, 1.0]:
		var x: float = c.x + s * 21.4
		mark(m, "vx_ob_freightcrane_%d" % int(s > 0.0), x, c.y, Vector2.ZERO, sc)
		for y in [-1.0, 1.0]:
			m.solids.append(Rect2(Vector2(x, c.y) * T + Vector2(0, y * 20.0 * 1.5 * sc), Vector2.ZERO).grow_individual(20, 9, 20, 9))
		for y in [18.4, 22.2, 26.0, 29.8, 33.6, 37.4, 41.2]:
			m.marks.append({"model": "vx_ob_rail", "p": Vector2(x, y) * T, "a": PI * 0.5, "sc": 1.95, "order": -62.0})
	for k in range(5):
		m.marks.append({"model": "vx_ob_freightcrane_2", "p": (c + Vector2((k - 2) * 8.5, 0)) * T, "sc": sc, "z": 72.0 * Gen.VOX * sc, "order": 30.0})
	m.marks.append({"model": "vx_ob_freightcrane_3", "p": (c + Vector2(6, 0)) * T, "sc": sc, "z": 18.0 * Gen.VOX * sc, "order": 1.0})
	glow(m, c.x, c.y + 4, "#fff0d0", 330.0, 90.0, 0.9)
	# stacks in blocks, lanes between them wide enough for a truck
	var n := 0
	for y in [18.2, 21.4, 24.6, 34.6, 37.8]:
		for x in [28.0, 34.4, 47.2, 53.6]:
			if n % 7 != 5:
				piece(m, "vx_ob_boxstack_%d" % [1, 3, 0, 2, 1, 2, 0, 3][(n * 5 + int(y)) % 8], x, y, Vector2(82, 30), 1.7, [], PLAZA)
			n += 1
	for q in [[13, 19, 1], [13, 22.4, 0], [13, 28, 2], [13, 40, 1], [75, 19, 2], [82, 19, 1], [89, 19, 0], [75, 26.6, 1], [82, 26.6, 3], [89, 26.6, 2], [75, 30, 0], [82, 30, 1], [95.4, 26.6, 1]]:
		piece(m, "vx_ob_boxstack_%d" % q[2], q[0], q[1], Vector2(82, 30), 1.7, [], PLAZA)
	for q in [[41, 43.4, 0], [83, 36.6, 0], [90, 43.6, 1], [14, 34, 1]]:
		piece(m, "vx_ob_roadtruck_%d" % q[2], q[0], q[1], Vector2(116, 30) if q[2] == 0 else Vector2(40, 28), 1.6, [], PLAZA)
	mark(m, "vx_ob_scalehouse", 107, 34.6, Vector2.ZERO, 1.6)
	m.solids.append(Rect2(Vector2(107, 34.6) * T + Vector2(62, -20), Vector2(36, 44)))
	m.bare.append(Rect2i(102, 32, 11, 6))
	for q in [[10, 15], [38, 15], [70, 15], [98, 15], [10, 48.6], [38, 48.6], [98, 48.6]]:
		put(m, "vx_ob_yardlight", q[0], q[1], Vector2(10, 9), 1.5)
		glow(m, q[0], q[1] + 2.0, "#e8f0ff", 260.0, 80.0, 1.1)
	smith(m, 80, 51)
	ore(m, 112, 28.4, Vector2(6.4, 3))
	homes(m, [112, 16, 120, 28, 114, 51, 122, 52, 48, 57, 50, 63, 50, 69, 80, 62, 80, 69, 10, 85, 24, 84.6, 38, 84, 52, 85, 76, 85, 90, 84, 104, 83, 118, 84, 12, 96, 26, 95, 40, 95, 54, 95, 68, 95, 82, 97, 96, 95, 112, 96, 20, 101, 46, 101, 74, 102, 104, 101],
		["vx_ob_boxstack_0", "vx_int_clut_barrels", "vx_int_crates", "vx_st_line", "vx_ter_tanks"], 2)

# ------------------------------------------------- Echo Outpost: a relay station

const _KNOLLS := [[24.0, 27.0, 13.0, 9.0], [105.0, 30.0, 14.0, 10.0], [30.0, 88.0, 13.0, 8.0]]

static func echo_land(m: Dictionary):
	ground(m, 1)
	area(P([-5, -5, 140, -5, 140, 12, 110, 14, 70, 12, 36, 14, -5, 12]), 1.6, lv(m, 2))
	for k in _KNOLLS:
		oval(Vector2(k[0], k[1]), Vector2(k[2], k[3]), 0.8, lv(m, 2))
		oval(Vector2(k[0], k[1] - 1.6), Vector2(k[2] * 0.6, k[3] * 0.56), 0.6, lv(m, 3))
	store(m, "suits", Vector2i(10, 45), 1, 0.35)
	store(m, "yard", Vector2i(85, 52), 1, 0.35)
	pad(m, Vector2i(57, 57), 1)
	ridge(m)

static func echo_town(m: Dictionary):
	stair(m, 0, 103, 40, 1)
	rect(44, 40, 85, 43, surf(m, PLAZA), 0.0)
	road(m, [64.5, 59, 64.5, 50, 64.5, 42], 2.0, -1, PLAZA)
	road(m, [46, 41, 40, 34, 40, 24, 46, 17], 1.5, -1, PLAZA)
	road(m, [83, 41, 92, 45, 105.5, 45, 118, 44, 125, 46], 1.7, -1, PLAZA)
	road(m, [105.5, 45, 105.5, 40, 105.5, 37.6], 1.8, -1, PLAZA, false)
	road(m, [58, 65, 48, 67, 26, 67, 6, 66], 1.8, -1, PLAZA)
	road(m, [71, 68, 78, 78, 90, 81, 108, 81, 125, 79], 1.8, -1, PLAZA)
	road(m, [63, 71, 60, 82, 50, 94, 48, 100], 1.7, -1, PLAZA)
	road(m, [62, 78, 74, 90, 92, 94, 125, 92], 1.6, -1, PLAZA)
	road(m, [44, 67, 46, 76, 50, 84, 58, 86], 1.5, -1, PLAZA)
	counters(m, [60.6, 53.4, 68.6, 53.4, 74.6, 62])
	mark(m, "vx_om_relayhall", 64.5, 34.6, Vector2(172, 58), 1.7, {"top": 25, "light": "#bfe4ff", "r": 340.0, "high": 40.0, "e": 1.2})
	mark(m, "vx_ob_masttall", _KNOLLS[0][0], _KNOLLS[0][1] - 1.0, Vector2(44, 40), 1.5, {"top": 69})
	mark(m, "vx_ob_masttall", _KNOLLS[1][0], _KNOLLS[1][1] - 1.0, Vector2(44, 40), 1.6, {"top": 69})
	mark(m, "vx_ob_mastlow", _KNOLLS[2][0], _KNOLLS[2][1] - 1.0, Vector2(44, 40), 1.5, {"top": 50})
	for k in _KNOLLS:
		glow(m, k[0], k[1], "#ff4a3a", 180.0, 150.0, 0.9)
	for q in [[52, 24, 0], [64, 21.6, 1], [76, 24, 0], [84, 32, 1], [47, 30, 1], [83, 19, 1]]:      # dishes in a wide arc behind the hall
		piece(m, "vx_ob_dish_%d" % q[2], q[0], q[1], Vector2(44, 34), 1.8)
	smith(m, 52, 57)
	ore(m, 12, 98, Vector2(6, 3.2))
	homes(m, [10, 17, 34, 17, 10, 36, 40, 42, 36, 36, 122, 17, 90, 21, 88, 38, 120, 38, 50, 49, 78, 48, 79, 56, 80, 64, 52, 72, 38, 73, 26, 72, 12, 73, 10, 82, 70, 80, 72, 97, 60, 94, 86, 87, 100, 87, 114, 87, 84, 100, 98, 100, 112, 100, 122, 86, 40, 100, 26, 100, 56, 101],
		["vx_ter_solar", "vx_int_clut_cables", "vx_int_crates", "vx_ter_tanks", "vx_int_clut_barrels"], 2)

# ---------------------------------------------------- Shard Outpost: a vineyard

static func shard_land(m: Dictionary):
	ground(m, 1)
	area(P([-5, -5, 140, -5, 140, 60, 118, 61, 96, 57, 76, 53, 54, 52, 32, 56, 14, 61, -5, 62]), 0.6, lv(m, 2))
	area(P([-5, -5, 140, -5, 140, 46, 120, 46, 98, 41, 76, 37, 54, 36, 32, 40, 12, 46, -5, 46]), 0.6, lv(m, 3))
	area(P([-5, -5, 140, -5, 140, 16, 106, 17, 84, 14, 40, 14, 20, 17, -5, 16]), 1.4, lv(m, 4))
	store(m, "arms", Vector2i(10, 70), 1, 0.4)
	store(m, "food", Vector2i(86, 70), 1, 0.4)
	pad(m, Vector2i(56, 62), 1)
	ridge(m)

static func shard_town(m: Dictionary):
	stair(m, 0, 61, 52, 1)
	stair(m, 0, 61, 36, 2)
	rect(42, 28.6, 86, 32, surf(m, PLAZA), 0.4)
	road(m, [63.5, 64, 63.5, 56, 63.5, 44, 63.5, 30], 1.9, -1, PLAZA)
	road(m, [44, 30, 32, 30, 20, 34, 6, 35], 1.4, -1, PLAZA)
	road(m, [84, 30, 98, 30, 110, 35, 125, 36], 1.4, -1, PLAZA)
	road(m, [57, 74, 50, 86, 40, 89, 20, 89, 6, 87], 1.8, -1, PLAZA)
	road(m, [70, 73, 78, 88, 90, 92, 108, 92, 125, 90], 1.8, -1, PLAZA)
	road(m, [52, 84, 62, 94, 76, 98, 92, 99, 125, 99], 1.5, -1, PLAZA)
	counters(m, [59.4, 58.4, 67.6, 58.4, 73.4, 68])
	mark(m, "vx_om_presshouse", 64, 23, Vector2(172, 64), 1.7, {"top": 28, "light": "#ffd08a", "r": 330.0, "high": 24.0, "e": 1.3})
	var n := 0                                                                     # vines follow the shelf they stand on
	for r in [[[5, 41.4, 14, 40.8, 32, 35.6, 46, 33.4], 0], [[78, 34, 98, 36.4, 118, 41.2, 125, 41.8], 1],
			[[5, 57.4, 14, 56.4, 32, 51.4, 54, 47.8], 0], [[5, 54, 14, 53, 32, 48, 54, 44.4], 0], [[5, 50.6, 14, 49.6, 32, 44.6, 54, 41], 0],
			[[70, 48.2, 96, 52.4, 118, 56.6, 125, 56.4], 1], [[70, 44.8, 96, 49, 118, 53.2, 125, 53], 1], [[70, 41.4, 96, 45.6, 118, 49.8, 125, 49.6], 2]]:
		var kind: int = r[1]
		n = rows(m, r[0], func(i): return "vx_ob_vinerow_%d" % (2 if i % 9 == 4 else kind), 73.0, Vector2(73, 16), 1.25, n)
	for r in [[[6, 64.6, 30, 61, 50, 57.6], 1], [[78, 58.8, 96, 62.4, 118, 66.4, 125, 66.4], 0]]:
		var kind: int = r[1]
		n = rows(m, r[0], func(_i): return "vx_ob_vinerow_%d" % kind, 73.0, Vector2(73, 16), 1.25, n)
	laid(m)
	for q in [[42, 26, 0], [36.6, 26.4, 0], [87, 26, 0], [92, 26.6, 1], [50, 34, 1], [77, 38, 1]]:
		piece(m, "vx_ob_barrels_%d" % q[2], q[0], q[1], Vector2(66, 32), 1.35)
	ore(m, 112, 24, Vector2(6, 3.4))
	homes(m, [10, 21, 22, 22, 32, 21, 12, 28, 26, 27, 98, 20, 122, 22, 104, 27, 120, 30, 48, 68, 46, 66, 76, 80, 80, 66, 80, 74, 64, 82, 66, 88, 12, 95, 26, 95, 40, 96, 52, 97, 56, 103, 72, 104, 90, 105, 106, 105, 120, 105, 16, 102, 34, 103, 122, 78, 122, 84],
		["vx_ob_barrels_0", "vx_st_line", "vx_int_crates", "vx_ob_barrels_1", "vx_int_clut_barrels"], 2)
