extends "res://src/planets/towns/kit.gd"
## Outposts of the Rustbanner Clans.

const Bridges := preload("res://src/planets/towns/bridges.gd")

# ------------------------------------------------------ Ashfall Rest: an oasis

static func ashfall_land(m: Dictionary):
	ground(m, 3)
	area(P([0, 0, 116, 0, 116, 14, 90, 19, 40, 13, 0, 18]), 3.0, lv(m, 4))
	oval(Vector2(62, 54), Vector2(58, 38), 3.0, lv(m, 2))
	oval(Vector2(64, 52), Vector2(40, 27), 2.6, lv(m, 1))
	store(m, "food", Vector2i(44, 62), 1)
	pad(m, Vector2i(84, 58), 1)
	oval(Vector2(62, 42), Vector2(21, 11), 2.6, nat(m, WET))
	oval(Vector2(76, 48), Vector2(9, 7), 2.0, nat(m, WET))
	oval(Vector2(56, 41), Vector2(5, 3), 0.6, nat(m, 0))
	ridge(m)

static func ashfall_town(m: Dictionary):
	m.land.tree = 0.05
	road(m, [4, 56, 14, 56, 28, 60, 40, 60, 56, 59, 74, 59, 85, 64], 2.0)
	road(m, [28, 60, 32, 44, 36, 32, 54, 27, 76, 28, 90, 38, 92, 50, 90, 59], 1.5)
	counters(m, [81, 60, 78, 74, 102, 62])
	mark(m, "vx_om_windpump", 85, 36.5, Vector2(94, 38), 2.0, {"n": 3, "fps": 8.0, "light": "#ffb35c", "r": 130.0, "high": 20.0, "e": 0.8})
	smith(m, 94, 52)
	ore(m, 20, 34, Vector2(8, 5))
	homes(m, [24, 44, 34, 26, 46, 22, 62, 21, 80, 24, 98, 34, 102, 46, 30, 72, 24, 80, 16, 66], ["vx_wd_tent", "vx_int_clut_sacks", "vx_cd_stall", "vx_st_well", "vx_st_line"])
	for q in [[34, 52], [40, 30], [70, 25], [36, 66], [16, 52], [20, 62]]:
		near(m, "vx_wd_tent", Vector2(q[0], q[1]), 4.0)
	for i in range(46):
		var a := i * TAU / 46.0
		var q := Vector2(65, 44) + Vector2(cos(a) * (25 + sin(i * 3.1) * 3), sin(a) * (14.5 + cos(i * 2.3) * 2))
		if fits(m, q * T, Vector2(8, 8)):
			put(m, ["vx_fl_palm", "vx_fl_palm_v2"][i % 2], q.x, q.y, Vector2(8, 8))
	for i in range(4):
		put(m, "vx_fl_palm", 54 + i * 1.6, 40 + (i % 2) * 1.8, Vector2(8, 8))

# ------------------------------------------- Oathstone Rest: along a canyon road

static func oathstone_land(m: Dictionary):
	ground(m, 5)
	area(P([-5, 74, 40, 74, 62, 72, 100, 70, 142, 76, 142, 90, -5, 90]), 2.4, lv(m, 4))
	var way := P([-4, 46, 18, 48, 40, 51, 62, 50, 84, 46, 106, 47, 124, 52, 142, 48])
	line(way, 17.0, lv(m, 3), 5.0)
	line(way, 12.0, lv(m, 1), 4.0)
	line(P([66, 46, 64, 30, 70, 15]), 5.5, lv(m, 1), 2.0)
	# rock standing along both lips
	line(P([4, 65, 18, 67, 40, 71, 62, 70, 84, 65, 106, 66, 124, 71, 134, 66]), 1.8, nat(m, ROCK), 2.4)
	line(P([4, 26, 16, 28]), 1.4, nat(m, ROCK), 2.0)
	line(P([116, 30, 126, 31, 136, 27]), 1.4, nat(m, ROCK), 2.0)
	store(m, "arms", Vector2i(24, 29), 1)
	store(m, "suits", Vector2i(82, 25), 1)
	pad(m, Vector2i(57, 48), 1)
	ridge(m)

static func oathstone_town(m: Dictionary):
	road(m, [4, 46, 18, 50, 40, 51, 60, 46, 78, 46, 98, 47, 116, 51, 131, 49], 2.0)
	road(m, [62, 46, 62, 34, 68, 21], 1.6)
	counters(m, [75, 50, 54, 50, 76, 60])
	mark(m, "vx_om_oathstone", 70, 38.0, Vector2(104, 56), 2.3, {"light": "#ffb04a", "r": 240.0, "high": 40.0, "e": 1.3})
	ore(m, 69, 17, Vector2(5, 4))
	homes(m, [12, 40, 18, 56, 34, 60, 46, 62, 84, 56, 94, 54, 106, 40, 118, 42, 116, 60, 126, 42, 104, 58, 10, 54], ["vx_cd_stack", "vx_int_clut_barrels", "vx_wd_tent", "vx_int_crates", "vx_ter_solar"])
	for q in [[8, 34], [54, 24], [78, 18], [114, 26]]:
		near(m, "vx_ter_solar", Vector2(q[0], q[1]), 6.0)

# ------------------------------------------------------ Fort Shale: a star fort

## A star of five bastions, `k` times its full size.
static func _star(k: float) -> Array:
	var out := []
	for i in range(10):
		var a := -PI * 0.5 + i * PI / 5.0
		out.append(Vector2(68, 57) + Vector2(cos(a) * 63.0, sin(a) * 54.0) * k * (1.0 if i % 2 == 0 else 0.74))
	return out

static func shale_land(m: Dictionary):
	ground(m, 2)
	area(P([0, 0, 136, 0, 136, 13, 90, 15, 40, 12, 0, 15]), 3.0, lv(m, 3))
	# ditch, wall in two steps, yard: ruled lines, not a hand's
	area(_star(1.0), 0.15, flat(m, 1))
	area(_star(0.9), 0.15, lv(m, 3))
	area(_star(0.84), 0.15, lv(m, 4))
	area(_star(0.73), 0.15, lv(m, 3))
	area(_star(0.68), 0.15, lv(m, 2))
	store(m, "suits", Vector2i(52, 32), 2, 0.5)
	store(m, "arms", Vector2i(37, 58), 2, 0.5)
	pad(m, Vector2i(72, 60), 2)
	line(P([68, 80, 68, 91]), 2.6, lv(m, 2))         # the gate

static func shale_town(m: Dictionary):
	area(_star(0.83), 0.15, func(i): if m.lv[i] == 4: surf(m, PLAZA).call(i))       # the walk on top of the wall
	road(m, [73, 62, 69, 57, 60, 54, 48, 54, 40, 56], 1.8)
	road(m, [69, 57, 78, 54, 88, 54], 1.8)
	road(m, [69, 57, 68, 66, 67, 76, 68, 86, 68, 90], 1.8)
	Bridges.bridge(m, "timber", [68, 88, 68, 94, 68, 100, 68, 106], 2)
	road(m, [8, 105, 30, 107, 68, 106, 100, 107, 128, 104], 1.8)
	road(m, [87, 54, 88, 44, 87, 34, 80, 28, 72, 25], 1.5)            # up to the gun
	counters(m, [73, 56.6, 63, 57.5, 89.5, 64])
	mark(m, "vx_om_fortgun", 68, 21.5, Vector2(124, 74), 2.1, {"light": "#ffb35c", "r": 170.0, "high": 40.0, "e": 0.9})
	for x in [-1.0, 1.0]:
		mark(m, "vx_fo_tower", 68 + x * 4.4, 88.5, Vector2(30, 24), 1.6, {"light": "#ffb35c", "r": 130.0, "high": 60.0, "e": 1.0})
	# braziers at the points of the star, guns between them
	for i in range(5):
		var a := -PI * 0.5 + i * TAU / 5.0
		if i > 0:
			var c := Vector2(68, 57) + Vector2(cos(a) * 63.0, sin(a) * 54.0) * 0.72
			put(m, "vx_wd_tower", c.x, c.y, Vector2(40, 30), 1.3)
			glow(m, c.x, c.y, "#ffb35c", 150.0, 60.0)
	ore(m, 122, 92, Vector2(6, 5))
	homes(m, [42, 79, 52, 80, 82, 79, 92, 72, 93, 60, 95, 50, 40, 48, 42, 40, 10, 96, 20, 100, 32, 101, 48, 101, 86, 101, 100, 100, 112, 100, 10, 70, 126, 70, 24, 26, 112, 26], ["vx_int_crates", "vx_st_well", "vx_wd_tent", "vx_st_line", "vx_int_clut_barrels"], 2)

# ------------------------------------- Wakefall Depot: where a ship came down

static func wakefall_land(m: Dictionary):
	ground(m, 2)
	var way := P([-4, 24, 18, 33, 44, 43, 76, 52, 98, 56])
	line(way, 24.0, lv(m, 3), 3.0)
	line(way, 21.5, nat(m, ROCK), 3.0)
	line(way, 18.5, flat(m, 2), 2.0)
	line(way, 15.5, lv(m, 1), 2.0)
	line(P([74, 60, 76, 74, 84, 92]), 3.2, flat(m, 2), 0.8)      # the ways out over the bank
	line(P([86, 44, 92, 28, 90, 14]), 3.2, flat(m, 2), 0.8)
	store(m, "yard", Vector2i(20, 29), 1, 0.52)
	pad(m, Vector2i(64, 44), 1)
	ridge(m)

static func wakefall_town(m: Dictionary):
	ore(m, 10, 33, Vector2(6, 5))
	line(P([4, 29, 18, 34, 44, 57, 62, 60, 84, 56, 94, 57]), 5.0, surf(m, Gen.SURF_SCORCH), 3.0)
	road(m, [66, 58, 56, 58, 42, 57, 30, 57], 1.7, -1, PLAZA)
	road(m, [66, 46, 62, 42, 60, 38], 1.6, -1, PLAZA)
	road(m, [77, 52, 84, 52, 88, 44, 92, 28, 90, 16], 1.6, -1, PLAZA)
	road(m, [73, 58, 75, 66, 77, 76, 82, 84, 96, 86], 1.6, -1, PLAZA)
	counters(m, [69, 41.4, 77.5, 42.4, 62, 57])
	mark(m, "vx_om_wreckbow", 101, 57.5, Vector2(154, 66), 3.1, {"light": "#bfe2ff", "r": 180.0, "high": 40.0, "e": 1.1})
	mark(m, "vx_om_cutcrane", 99.5, 48, Vector2.ZERO, 2.6, {"light": "#ffd27a", "r": 170.0, "high": 90.0, "e": 0.9})
	m.solids.append(Rect2(Vector2(99.5, 48) * T + Vector2(24, -21) * 2.6, Vector2(32, 40) * 2.6))
	m.vents.append(Vector2(95, 54) * T)
	smith(m, 83, 63)
	for q in [["vx_dw_rib", 50, 60], ["vx_dw_chunk_0", 88, 58], ["vx_wreck_chunk_0", 16, 42], ["vx_wreck_chunk_1", 66, 66], ["vx_dw_heap_0", 84, 46], ["vx_wreck_chunk_2", 22, 26], ["vx_dw_heap_2", 58, 62], ["vx_ter_debris_0", 80, 60]]:
		near(m, q[0], Vector2(q[1], q[2]), 5.0)
	homes(m, [70, 80, 60, 78, 50, 74, 90, 80, 102, 82, 112, 78, 38, 70, 24, 66, 80, 16, 100, 18, 104, 26, 112, 22, 66, 20, 54, 16, 12, 62, 118, 60], ["vx_int_crates", "vx_ter_tanks", "vx_ter_solar", "vx_int_clut_pipes", "vx_int_clut_barrels"], 2)

# ----------------------------------------- Pyre Waypoint: a hill with a fire on it

static func pyre_land(m: Dictionary):
	ground(m, 1)
	for e in [[54, 41, 2], [41, 31.5, 3], [28, 22, 4], [14.5, 11.5, 5]]:
		oval(Vector2(62, 25), Vector2(e[0], e[1]), 1.8, lv(m, e[2]))
	area(P([0, 98, 40, 101, 80, 97, 124, 100, 124, 108, 0, 108]), 2.0, lv(m, 0))
	store(m, "food", Vector2i(9, 62), 1, 0.52)
	store(m, "yard", Vector2i(77, 61), 1, 0.5)
	pad(m, Vector2i(52, 72), 1)
	ridge(m)

static func pyre_town(m: Dictionary):
	road(m, [44, 82, 48, 86, 60, 89, 76, 90, 92, 89], 1.7)
	road(m, [26, 83, 40, 82, 53, 78], 1.7)
	road(m, [66, 78, 74, 74, 75, 66, 82, 58], 1.5)
	# the climb: along each step and up to the next
	road(m, [59, 74, 59, 66, 62, 60, 74, 58, 90, 51, 98, 42, 94, 36, 86, 38, 80, 46, 66, 51, 50, 51, 36, 45, 30, 36, 36, 31, 44, 36, 54, 42, 66, 42, 74, 37, 72, 32, 66, 31], 1.5)
	counters(m, [55, 69, 65, 69.5, 49, 77])
	mark(m, "vx_om_beacon", 62, 25, Vector2(92, 76), 2.8, {"n": 3, "fps": 7.0, "light": "#ff9a3c", "r": 420.0, "high": 110.0, "e": 1.9})
	kerb(m, 2, 5)
	for q in [[56, 65], [64, 57], [92, 53], [96, 35], [77, 44], [48, 54], [28, 41], [46, 34], [70, 45]]:
		if fits(m, Vector2(q[0], q[1]) * T, Vector2(20, 14)):
			put(m, "vx_wd_fire", q[0], q[1], Vector2(20, 14))
			glow(m, q[0], q[1], "#ff9a3c", 120.0, 16.0)
	smith(m, 46, 92)
	ore(m, 14, 92, Vector2(6, 4))
	homes(m, [22, 50, 32, 53, 16, 40, 40, 57, 74, 64, 84, 47, 106, 44, 108, 32, 24, 28, 28, 46, 88, 30, 98, 26, 42, 28, 40, 40, 58, 47, 84, 42, 30, 94, 70, 96, 84, 95, 104, 94, 114, 92, 14, 56], ["vx_st_logs", "vx_int_clut_sacks", "vx_int_crates", "vx_st_line", "vx_st_well"], 2)

# ------------------------------------------- Slagheap Outpost: hills it made itself

static func slagheap_land(m: Dictionary):
	ground(m, 1)
	area(P([0, 0, 124, 0, 124, 12, 84, 14, 40, 11, 0, 13]), 2.0, lv(m, 2))
	for e in _HEAPS:
		for k in range(1, int(e[4]) + 1):
			var f := 1.0 - (k - 1) / (float(e[4]) + 0.35)
			oval(Vector2(e[0], e[1]), Vector2(e[2], e[3]) * f, 0.7, lv(m, 1 + k))
	store(m, "arms", Vector2i(16, 42), 1, 0.52)
	store(m, "suits", Vector2i(76, 42), 1, 0.5)
	pad(m, Vector2i(52, 58), 1)
	ridge(m)

const _HEAPS := [[20, 24, 17, 13, 4], [102, 24, 19, 14, 4], [14, 82, 13, 11, 3], [106, 82, 15, 12, 4], [62, 17, 11, 8, 2]]

static func slagheap_town(m: Dictionary):
	for e in _HEAPS:
		oval(Vector2(e[0], e[1]), Vector2(e[2], e[3]) * 1.12, 1.2, surf(m, Gen.SURF_SCORCH))
	road(m, [28, 61, 40, 63, 52, 65], 1.8)
	road(m, [66, 65, 76, 64, 92, 63], 1.8)
	road(m, [60, 59, 60, 53, 52, 50, 46, 50], 1.7)
	road(m, [60, 53, 68, 51, 74, 50], 1.7)
	road(m, [60, 72, 60, 82, 74, 88, 88, 86], 1.7)
	road(m, [60, 82, 44, 84, 32, 80], 1.7)
	counters(m, [55.5, 55.6, 64.5, 55.6, 69.5, 60])
	mark(m, "vx_om_smelter", 60, 42, Vector2(132, 58), 2.8, {"n": 3, "fps": 5.0, "light": "#ff8a3c", "r": 330.0, "high": 50.0, "e": 1.7})
	m.vents.append(Vector2(60, 38) * T)
	m.vents.append(Vector2(52.5, 39) * T)
	Bridges.track(m, "vx_ob_belt", [69, 39, 79, 35, 90, 29, 100, 23], {"sc": 1.25, "from": 2.2, "to": 5.9, "n": 3, "fps": 6.0})
	Bridges.track(m, "vx_ob_belt", [50, 38, 41, 34, 32, 28, 22, 22.5], {"sc": 1.25, "from": 2.2, "to": 5.9, "n": 3, "fps": 6.0})
	for q in [[100, 23], [22, 22.5]]:
		glow(m, q[0], q[1], "#ff7a2c", 150.0, 20.0, 1.2)
	for e in _HEAPS:                        # they smoke for years
		near(m, "vx_wd_fumarole", Vector2(e[0], e[1]), 5.0)
		put(m, "vx_wd_heap", e[0] + e[2] * 0.5, e[1] + e[3] * 0.55, Vector2(40, 24))
	ore(m, 115, 55, Vector2(5, 5))
	homes(m, [34, 70, 44, 72, 24, 68, 40, 78, 50, 78, 72, 74, 82, 72, 92, 70, 80, 80, 70, 82, 48, 90, 62, 91, 36, 90, 76, 93, 10, 62, 92, 92, 44, 24, 82, 22, 8, 50], ["vx_int_clut_barrels", "vx_int_crates", "vx_cd_stack", "vx_st_line", "vx_int_clut_pipes"], 2)
