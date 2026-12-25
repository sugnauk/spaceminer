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
	# a ditch, then flat ground inside; the wall itself stands on it (shale_town)
	area(_star(1.02), 0.15, flat(m, 1))
	area(_star(0.92), 0.15, lv(m, 2))
	oval(Vector2(68, 23), Vector2(11, 6.5), 0.4, lv(m, 3))        # the gun's own bank
	store(m, "suits", Vector2i(52, 32), 2, 0.5)
	store(m, "arms", Vector2i(37, 58), 2, 0.5)
	pad(m, Vector2i(72, 60), 2)

static func shale_town(m: Dictionary):
	road(m, [73, 62, 69, 57, 60, 54, 48, 54, 40, 56], 1.8)
	road(m, [69, 57, 78, 54, 88, 54], 1.8)
	road(m, [69, 57, 68, 66, 67, 76, 68, 86, 68, 90], 1.8)
	Bridges.bridge(m, "timber", [68, 88, 68, 94, 68, 100, 68, 106], 2)
	road(m, [8, 105, 30, 107, 68, 106, 100, 107, 128, 104], 1.8)
	road(m, [87, 54, 88, 44, 87, 34, 80, 28, 72, 25], 1.5)            # up to the gun
	counters(m, [73, 56.6, 63, 57.5, 89.5, 64])
	mark(m, "vx_om_fortgun", 68, 21.5, Vector2(124, 74), 2.1, {"light": "#ffb35c", "r": 170.0, "high": 40.0, "e": 0.9})
	# the wall, a tower on each point, and the gate in the south
	var pts := _star(0.85)
	var gate: Vector2 = pts[5]
	Bridges.wall(m, "vx_ob_fortwall", pts, 1.3, "vx_ob_fortower", [0, 2, 4, 6, 8], [gate, 2.7])
	mark(m, "vx_ob_fortgate", gate.x, gate.y, Vector2.ZERO, 1.3, {"light": "#ffb35c", "r": 170.0, "high": 40.0, "e": 1.1})
	for x in [-1.0, 1.0]:
		m.solids.append(Rect2(gate * T + Vector2(x * 53.0, 0), Vector2.ZERO).grow_individual(17, 18, 17, 18))
	m.bare.append(Rect2i(gate - Vector2(4, 2), Vector2(9, 5)))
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
	m.place["terrace"] = ["vx_ob_drywall", Vector2(62, 25), 2, 5]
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

# ------------------------------------- Redmarch Waypoint: strips of red grain

## Middle, turn, rows and pieces a row of each field.
const _FIELDS := [[22, 34, -0.16, 7, 13], [46, 23, 0.10, 5, 11], [98, 22, -0.12, 6, 14], [124, 36, 0.2, 7, 6], [20, 92, 0.12, 6, 13], [44, 92, -0.2, 6, 8], [88, 95, 0.08, 6, 12], [120, 92, -0.14, 7, 11]]

static func redmarch_land(m: Dictionary):
	ground(m, 1)
	area(P([-5, -5, 142, -5, 142, 40, 118, 45, 92, 42, 68, 50, 44, 44, 20, 47, -5, 44]), 2.0, lv(m, 2))
	oval(Vector2(69, 31), Vector2(18, 13), 1.4, lv(m, 3))
	oval(Vector2(69, 29), Vector2(11, 8), 1.0, lv(m, 4))
	for f in _FIELDS:                       # each lies level
		_field(f, 1.2, func(i): m.lv[i] = 2 if f[1] < 50 else 1)
	store(m, "food", Vector2i(9, 53), 1, 0.5)
	store(m, "yard", Vector2i(90, 50), 1, 0.5)
	pad(m, Vector2i(60, 66), 1)
	ridge(m)

static func _field(f: Array, more: float, call: Callable):
	var c := Vector2(f[0], f[1])
	var u := Vector2.from_angle(f[2])
	var w: Vector2 = u * (f[4] + more)
	var h: Vector2 = u.orthogonal() * (f[3] * 0.85 + more)
	area([c - w - h, c + w - h, c + w + h, c - w + h], 0.0, call)

static func redmarch_town(m: Dictionary):
	m.land.tree = 0.08
	stair(m, 0, 70, 43, 2)
	road(m, [4, 50, 24, 49, 46, 49, 58, 56, 66, 67], 1.7, -1, PLAZA)
	road(m, [68, 67, 74, 56, 86, 47, 104, 46, 132, 47], 1.7, -1, PLAZA)
	road(m, [26, 74, 44, 76, 61, 74], 1.8, -1, PLAZA)
	road(m, [74, 76, 84, 79, 108, 78], 1.8, -1, PLAZA)
	road(m, [66, 80, 66, 90, 64, 103], 1.7, -1, PLAZA)
	road(m, [67, 58, 68, 50, 60, 42, 62, 36, 69, 33], 1.6, -1, PLAZA)
	road(m, [68, 50, 76, 40, 82, 28, 80, 14], 1.4, -1, PLAZA)
	counters(m, [62, 63, 71, 63, 78, 71])
	mark(m, "vx_om_windmill", 69, 28, Vector2(51, 45), 3.3, {"top": 34, "n": 3, "fps": 6.0, "light": "#ffc27a", "r": 230.0, "high": 40.0, "e": 1.1})
	smith(m, 53, 84)
	ore(m, 106, 84, Vector2(4, 3))
	for f in _FIELDS:
		var u := Vector2.from_angle(f[2])
		var v := u.orthogonal()
		for r in range(f[3]):
			for k in range(f[4]):
				var q: Vector2 = Vector2(f[0], f[1]) + u * (k * 2.0 - f[4] + 1.0) + v * ((r - f[3] * 0.5 + 0.5) * 1.7)
				var t := Gen.tile_of(q * T)
				if t.x < 3 or t.y < 9 or t.x > Gen.W - 4 or t.y > Gen.H - 4 or m.surf[Gen.idx(t.x, t.y)] != G or m.ramp[Gen.idx(t.x, t.y)] != 0:
					continue
				var cut: bool = f[0] in [46, 44, 88] and k < 4         # part of it is in already
				m.marks.append({"model": "vx_ob_%s_%d" % ["stubble" if cut else "grain", (r + k * 2) % 3], "p": q * T, "a": float(f[2]), "sc": 1.03, "order": -40.0 if cut else 0.0})
				m.bare.append(Rect2i(t - Vector2i(4, 4), Vector2i(9, 9)))
				m.place["over"] = m.place.get("over", []) + [Rect2(q * T - Vector2(24, 18), Vector2(48, 36))]
	homes(m, [36, 45, 50, 43, 54, 52, 84, 44, 94, 38, 110, 40, 6, 46, 34, 79, 48, 80, 80, 84, 74, 90, 58, 96, 70, 98, 130, 80, 88, 34, 52, 62, 82, 62, 8, 80], ["vx_int_clut_sacks", "vx_st_well", "vx_int_crates", "vx_st_line", "vx_st_beds"], 2)

# --------------------------------------- Bellows Rest: lungs for the whole marsh

const _POOLS := [[14, 26, 8, 5], [34, 20, 6, 4], [46, 34, 6, 4.5], [84, 24, 8, 5], [106, 30, 9, 6], [70, 18, 5, 3], [12, 80, 8, 6], [30, 90, 9, 5], [46, 76, 4, 3], [82, 82, 7, 5], [100, 92, 9, 5], [114, 78, 7, 6], [50, 95, 6, 3.5], [22, 40, 4, 3], [80, 42, 3.5, 2.6], [118, 14, 5, 3]]
const _FLARES := [[25, 31], [97, 37], [36, 82], [79.5, 77], [62, 22]]

static func bellows_land(m: Dictionary):
	ground(m, 1)
	area(P([-5, -5, 130, -5, 130, 13, 90, 16, 40, 12, -5, 17]), 2.4, lv(m, 2))
	oval(Vector2(62, 45), Vector2(15, 9), 0.8, lv(m, 2))
	store(m, "arms", Vector2i(10, 49), 1, 0.52)
	store(m, "food", Vector2i(83, 48), 1, 0.52)
	pad(m, Vector2i(55, 67), 1)
	for p in _POOLS:
		oval(Vector2(p[0], p[1]), Vector2(p[2], p[3]) + Vector2(1.6, 1.6), 0.9, func(i): if m.lv[i] == 1: m.lv[i] = 1)
		oval(Vector2(p[0], p[1]), Vector2(p[2], p[3]), 0.9, wet(m, 0))
	ridge(m)

static func bellows_town(m: Dictionary):
	road(m, [62, 68, 62, 60, 62, 52], 1.9, -1, PLAZA)
	road(m, [62, 60, 50, 64, 38, 68, 24, 68], 1.7, -1, PLAZA)
	road(m, [62, 60, 74, 63, 84, 69, 100, 69], 1.7, -1, PLAZA)
	Bridges.bridge(m, "timber", [56, 78, 48, 83, 38, 87, 28, 90, 14, 93], 1)
	Bridges.bridge(m, "timber", [69, 78, 78, 82, 88, 84, 98, 90, 112, 95], 1)
	Bridges.bridge(m, "timber", [24, 48, 22, 40, 16, 30, 12, 18], 1)
	Bridges.bridge(m, "timber", [84, 47, 80, 40, 82, 28, 88, 17], 1)
	counters(m, [57.4, 63.6, 66.6, 63.6, 73, 71])
	mark(m, "vx_om_bellows", 62, 44, Vector2(147, 51), 2.9, {"top": 22, "n": 4, "fps": 2.6, "light": "#ff9a4a", "r": 280.0, "high": 40.0, "e": 1.4})
	# marsh gas goes out from the bellows on trestles, and burns at the ends
	for i in range(_FLARES.size()):
		var f: Array = _FLARES[i]
		var a := Vector2(62 + signf(f[0] - 62.0) * 9.5, 43 if f[1] < 50 else 47)
		var b := Vector2(f[0], f[1])
		var c := Vector2(76, 60) if i == 3 else a.lerp(b, 0.5) + (b - a).orthogonal().normalized() * (3.0 if i % 2 else -3.0)
		Bridges.track(m, "vx_ob_gaspipe", [a.x, a.y, c.x, c.y, b.x, b.y], {"from": 2.7, "to": 2.0})
		mark(m, "vx_om_flare", f[0], f[1], Vector2(27, 21), 2.3, {"n": 3, "fps": 8.0, "light": "#ffb04a", "r": 210.0, "high": 60.0, "e": 1.3})
	ore(m, 104, 18, Vector2(6, 3))
	homes(m, [46, 58, 48, 50, 76, 54, 78, 74, 44, 70, 20, 74, 34, 76, 104, 76, 90, 78, 64, 88, 72, 92, 40, 94, 14, 92, 114, 95, 24, 20, 56, 26, 96, 22, 74, 30, 10, 38, 116, 40, 118, 62], ["vx_int_clut_barrels", "vx_st_logs", "vx_ter_tanks", "vx_st_line", "vx_int_clut_pipes"], 2)

# ------------------------------------ Coldwake Outpost: a harbour that froze shut

static func coldwake_land(m: Dictionary):
	ground(m, 3)
	area(P([-5, 34, 18, 32, 36, 24, 64, 20, 92, 25, 110, 36, 130, 40, 130, 110, -5, 110]), 2.4, lv(m, 2))
	area(P([-5, 48, 22, 46, 40, 40, 62, 36, 86, 41, 102, 54, 112, 72, 130, 76, 130, 110, -5, 110]), 1.8, lv(m, 1))
	store(m, "food", Vector2i(44, 20), 2, 0.5)
	pad(m, Vector2i(9, 52), 1)
	area(P([32, 110, 36, 90, 30, 70, 36, 56, 52, 49, 70, 48, 86, 55, 95, 70, 92, 88, 98, 110]), 2.2, wet(m, 0))
	ridge(m)

static func coldwake_town(m: Dictionary):
	road(m, [23, 56, 30, 50, 44, 44, 62, 42, 78, 45, 92, 54, 101, 68, 102, 82, 106, 96], 1.8, -1, PLAZA)
	road(m, [60, 42, 60, 40], 2.0, -1, PLAZA)
	road(m, [8, 72, 20, 74, 26, 84, 24, 96], 1.6, -1, PLAZA)
	road(m, [28, 50, 26, 40, 16, 34, 8, 34], 1.5, -1, PLAZA)
	stair(m, 1, 92, 48, 1)
	road(m, [92, 54, 94, 48, 98, 44, 110, 40, 118, 42], 1.5, -1, PLAZA)
	# the long pier, and planks over the boats the ice caught
	Bridges.bridge(m, "pier", [62, 44, 61, 54, 58, 64, 58, 71], 1)
	Bridges.bridge(m, "boats", [24, 66, 36, 70, 48, 71, 58, 73, 72, 74, 86, 76, 99, 78], 1)
	counters(m, [27.4, 53, 36, 43.5, 20, 71])
	mark(m, "vx_om_trawler", 76, 63.5, Vector2(150, 36), 3.4, {"top": 23, "light": "#ffd98a", "r": 250.0, "high": 60.0, "e": 1.3})
	smith(m, 15, 81)
	ore(m, 112, 88, Vector2(6, 6))
	homes(m, [12, 40, 24, 34, 34, 38, 90, 36, 100, 40, 92, 48, 108, 52, 116, 50, 110, 66, 118, 70, 108, 78, 12, 80, 18, 90, 10, 96, 30, 28, 110, 32, 20, 26, 86, 20, 100, 24, 116, 98], ["vx_st_line", "vx_int_clut_barrels", "vx_int_crates", "vx_st_logs", "vx_int_clut_sacks"], 2)
	for q in [[44, 58], [48, 82], [70, 86], [90, 82], [42, 92], [82, 94]]:      # huts on the ice, a hole beside each
		mark(m, "vx_om_icehut", q[0], q[1], Vector2(60, 39), 1.5, {"light": "#ffc27a", "r": 90.0, "high": 14.0, "e": 0.9})

# ------------------------------------- Brimstone Outpost: hot water, step by step

## Middle, size and level of each pool; every one runs over into the next.
const _SPRINGS := [[60, 30.5, 13, 5, 4], [43, 43, 10, 5, 3], [75, 44, 12, 5.5, 3], [25, 45, 6, 3.6, 3], [28, 57, 11, 5.5, 2], [57, 57, 10, 5, 2], [90, 57, 11, 5.5, 2], [109, 53, 7, 4.5, 2], [16, 72, 9, 5.5, 1], [38, 72, 8, 4.5, 1]]

static func brimstone_land(m: Dictionary):
	m.land.bed = [53, 90, 135, 0.09]              # clear and hot, not the forest's murk
	m.land.glint = Color(0.5, 1.0, 0.95, 0.4)
	ground(m, 4)
	area(P([-5, 28, 20, 31, 46, 36, 74, 36, 100, 31, 128, 27, 128, 110, -5, 110]), 1.2, lv(m, 3))
	area(P([-5, 46, 24, 49, 44, 49, 74, 50, 96, 46, 128, 44, 128, 110, -5, 110]), 1.2, lv(m, 2))
	area(P([-5, 60, 28, 63, 58, 62, 90, 63, 110, 58, 128, 57, 128, 110, -5, 110]), 1.2, lv(m, 1))
	area(P([-5, 92, 30, 94, 60, 99, 128, 98, 128, 110, -5, 110]), 1.6, lv(m, 0))
	store(m, "arms", Vector2i(80, 70), 1, 0.5)
	pad(m, Vector2i(53, 70), 1)
	for p in _SPRINGS:
		oval(Vector2(p[0], p[1] - 0.5), Vector2(p[2] + 1.2, p[3] + 0.6), 0.5, flat(m, p[4]))
	for p in _SPRINGS:
		oval(Vector2(p[0], p[1]), Vector2(p[2], p[3]), 0.5, wet(m, p[4]))
	ridge(m)

static func brimstone_town(m: Dictionary):
	# up between the pools to the bath house
	road(m, [61, 71, 68, 66, 73, 60, 73, 53, 66, 51, 59, 48, 57, 41, 50, 37, 43, 34, 41, 28, 46, 25], 1.6, -1, PLAZA)
	road(m, [54, 78, 44, 81, 28, 82, 10, 84], 1.7, -1, PLAZA)
	road(m, [67, 78, 74, 84, 84, 90, 100, 90, 116, 88], 1.7, -1, PLAZA)
	road(m, [61, 84, 60, 92, 62, 102], 1.7, -1, PLAZA)
	road(m, [73, 55, 80, 51, 98, 50, 114, 46], 1.4, -1, PLAZA)
	road(m, [66, 51, 50, 51, 38, 50, 14, 52], 1.4, -1, PLAZA)
	counters(m, [57, 67.4, 71, 72, 71, 78])
	mark(m, "vx_om_bathhouse", 60, 22.5, Vector2(150, 54), 3.0, {"top": 29, "light": "#ffc27a", "r": 330.0, "high": 40.0, "e": 1.5})
	for p in _SPRINGS:
		m.vents.append(Vector2(p[0] + 2.0, p[1]) * T)
		glow(m, p[0], p[1], "#5ff0e0", 60.0 + p[2] * 12.0, 8.0, 0.7)
		var lo: float = float(p[4])
		m.place["edges"] = m.place.get("edges", []) + [["vx_ob_poollip", Vector2(p[0], p[1]), func(i): return m.nat_pre[i] == WET and m.lv[i] == p[4], lo - 0.72, 1.35, 42.0]]
	m.vents.append(Vector2(60, 17) * T)
	ore(m, 112, 72, Vector2(4, 5))
	homes(m, [34, 24, 82, 23, 96, 24, 26, 34, 92, 37, 106, 36, 12, 36, 12, 60, 104, 64, 44, 64, 30, 77, 46, 86, 34, 87, 18, 88, 74, 94, 50, 90, 90, 95, 106, 95, 114, 80, 110, 24, 16, 24], ["vx_st_well", "vx_st_line", "vx_int_clut_barrels", "vx_fl_shroom", "vx_st_logs"], 2)

# ------------------------------------------ Rivet Rest: round decks on the sand

## Middle and size of each deck. They stand two levels over the desert.
const _DECKS := [[27, 51, 23, 16.5], [106, 50, 25.5, 19.5], [66.5, 72, 14, 13], [66, 32, 19, 12], [28, 21, 14, 8], [106, 19, 14, 7.5], [25, 86, 15, 9], [109, 85, 15, 9], [62, 100, 13, 7]]

static func rivet_land(m: Dictionary):
	ground(m, 1)
	area(P([-5, -5, 140, -5, 140, 12, 100, 10, 60, 13, 20, 10, -5, 12]), 2.0, lv(m, 2))
	for d in _DECKS:
		oval(Vector2(d[0], d[1]), Vector2(d[2], d[3]), 0.12, flat(m, 3))
	store(m, "suits", Vector2i(13, 41), 3, 0.2)
	store(m, "yard", Vector2i(87, 36), 3, 0.2)
	var r := Rect2i(59, 65, Gen.PAD, Gen.PAD)
	Gen._stamp(m, r, 3, Gen.SURF_PAD)
	m.pads.append({"r": r, "c": Vector2(r.get_center()) * T + Vector2(12, 12), "size": Gen.PAD, "n": 1, "big": false})
	oval(Vector2(80, 101), Vector2(6, 4.5), 0.6, lv(m, 2))           # sand banked up against the last one: the way down

static func rivet_town(m: Dictionary):
	for d in _DECKS:                        # plate round the edge, sand in the middle
		var on := {}
		oval(Vector2(d[0], d[1]), Vector2(d[2] + 0.4, d[3] + 0.4), 0.12, func(i): on[i] = true)
		oval(Vector2(d[0], d[1]), Vector2(d[2] - 2.6, d[3] - 2.4), 0.12, func(i): on.erase(i))
		for i in on:
			if m.lv[i] == 3:
				surf(m, PLAZA).call(i)
	for b in [[66, 63, 66, 54, 66, 42], [55, 68, 48, 65, 41, 62], [78, 68, 84, 65, 90, 63], [57, 79, 47, 82, 37, 85], [76, 79, 86, 83, 97, 84], [65, 82, 63, 90, 62, 96], [28, 37, 27, 31, 28, 25], [106, 33, 105, 28, 106, 23], [50, 32, 44, 35, 38, 39], [82, 32, 87, 34, 92, 37]]:
		Bridges.bridge(m, "truss", b, 3)
	road(m, [70, 100, 76, 100, 82, 101, 90, 102, 96, 102], 1.5, -1, PLAZA, false)
	counters(m, [62, 62.4, 71, 62.6, 56.6, 72])
	mark(m, "vx_om_rivetpress", 66, 31, Vector2(129, 54), 2.7, {"top": 41, "n": 3, "fps": 2.2, "light": "#ff8a3c", "r": 300.0, "high": 50.0, "e": 1.5})
	m.vents.append(Vector2(58, 26) * T)
	smith(m, 25, 86)
	ore(m, 101, 101.5, Vector2(8, 4.5))
	homes(m, [22, 21, 34, 21, 100, 19, 112, 19, 14, 85, 36, 84, 103, 82, 115, 83, 109, 89, 57, 99, 67, 100, 28, 17, 106, 15], ["vx_int_clut_barrels", "vx_ter_tanks", "vx_int_crates", "vx_int_clut_pipes", "vx_st_line"], 1)
	homes(m, [48, 20, 86, 20, 8, 70, 46, 92, 84, 92, 126, 74, 46, 52, 82, 50, 10, 100, 124, 100], ["vx_wd_tent", "vx_ter_debris_1", "vx_int_clut_junk", "vx_ter_solar", "vx_ter_scrapwall"], 0)
	for d in _DECKS:
		var c := Vector2(d[0], d[1])
		var sz := Vector2(d[2] + 1.5, d[3] + 1.5)
		m.place["edges"] = m.place.get("edges", []) + [["vx_ob_deckskirt", c, func(i): return m.lv[i] == 3 and ((Vector2(i % Gen.W + 0.5, i / Gen.W + 0.5) - c) / sz).length_squared() < 1.0, 1.0, 1.0, 48.0]]
