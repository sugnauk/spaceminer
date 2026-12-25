extends "res://src/planets/towns/kit.gd"
## Outposts that live by a trade you can see: the works stand on the north side,
## the town between them and the pad. Models: outpost_fifth.py.

const Bridges := preload("res://src/planets/towns/bridges.gd")

# ------------------------------------------------------------------- tools

## Straight rows and pits with hardly a wobble: somebody dug or built them.
static func rect(x0: float, y0: float, x1: float, y1: float, f: Callable, k := 0.12):
	area(P([x0, y0, x1, y0, x1, y1, x0, y1]), k, f)

## A piece of the trade at (x, y), if it has level ground to itself. `glows`: [colour, radius, how high, strength].
static func piece(m: Dictionary, model: String, x: float, y: float, solid: Vector2, sc := 1.0, glows := [], on := G) -> bool:
	if not fits(m, Vector2(x, y) * T, solid * sc, on):
		return false
	put(m, model, x, y, solid, sc)
	if not glows.is_empty():
		glow(m, x, y, glows[0], glows[1], glows[2], glows[3])
	return true

## Post and rail round the corners in a (tiles), with an open gate at `gate`.
static func fence(m: Dictionary, a: Array, gate: Vector2, sc := 1.0):
	var c := PackedVector2Array(P(a))
	for i in range(c.size()):
		var at: PackedVector2Array = Bridges._cut(PackedVector2Array([c[i], c[(i + 1) % c.size()]]), 48.0 * sc)
		for k in range(at.size() - 1):
			var p := (at[k] + at[k + 1]) * 0.5
			var turn := wrapf((at[k + 1] - at[k]).angle(), -PI * 0.5, PI * 0.5)
			m.bare.append(Rect2i(Gen.tile_of(p) - Vector2i(1, 1), Vector2i(3, 3)))
			if p.distance_to(gate * T) < 30.0 * sc:
				m.marks.append({"model": "vx_ob_fence_1", "p": p + Vector2(-20, 14) * sc, "a": 1.15, "sc": sc})
				continue
			m.marks.append({"model": "vx_ob_fence_0", "p": p, "a": turn, "sc": sc * at[k].distance_to(at[k + 1]) / (48.0 * sc) * 1.02})
			for q in range(4):
				m.solids.append(Rect2(at[k].lerp(at[k + 1], (q + 0.5) / 4.0), Vector2.ZERO).grow(7.0))

# ------------------------------------------------- Clinker Outpost: a cement works

static func clinker_land(m: Dictionary):
	ground(m, 2)
	area(P([-5, -5, 82, -5, 84, 20, 82, 36, 62, 37, 30, 36, 12, 37, -5, 36]), 0.8, lv(m, 3))
	area(P([90, 9, 140, 9, 140, 52, 112, 53, 104, 46, 92, 44, 88, 30]), 0.8, lv(m, 1))          # the quarry, a bench at a time
	area(P([98, 13, 140, 13, 140, 42, 116, 43, 108, 37, 98, 35]), 0.6, lv(m, 0))
	rect(84, 34, 91, 46, lv(m, 2), 0.0)                                            # squared off where the lorries go down
	rect(91, 34, 99, 46, lv(m, 1), 0.0)
	store(m, "yard", Vector2i(12, 43), 2, 0.4)
	store(m, "arms", Vector2i(84, 62), 2, 0.4)
	pad(m, Vector2i(60, 50), 2)
	ridge(m)

static func clinker_town(m: Dictionary):
	stair(m, 0, 65, 36, 2)
	rect(14, 29.6, 80, 33.4, surf(m, PLAZA), 0.6)                                 # the works' yard
	road(m, [68, 52, 67, 44, 67, 32], 2.0, -1, PLAZA)
	road(m, [61, 60, 54, 66, 48, 71, 30, 71, 6, 71], 1.8, -1, PLAZA)
	road(m, [74, 60, 80, 70, 82, 80.4, 98, 81, 112, 81, 124, 78], 1.8, -1, PLAZA)
	road(m, [73, 54, 82, 53, 96, 57, 112, 58, 124, 58], 1.6, -1, PLAZA)
	road(m, [82, 53, 83, 46, 86, 40.5, 92, 40, 97, 40, 103, 40], 1.7, -1, PLAZA)              # the lorries' way down to the face
	road(m, [67, 64, 66, 74, 60, 84, 46, 87, 28, 86, 12, 90, 6, 90], 1.7, -1, PLAZA)
	road(m, [60, 84, 68, 92, 84, 94, 104, 94, 124, 92], 1.6, -1, PLAZA)
	counters(m, [63, 46.6, 71.4, 46.6, 77.4, 56])
	mark(m, "vx_om_cementworks_0", 63, 24.4, Vector2(44, 42), 1.7)                 # its tower and its mill, cut from one model
	mark(m, "vx_om_cementworks_1", 63 + 50 * Gen.VOX * 1.7 / T, 24.4, Vector2(94, 50), 1.7, {"light": "#ffd9a0", "r": 330.0, "high": 40.0, "e": 1.2})
	mark(m, "vx_ob_rotary", 52.4, 24.6, Vector2(172, 34), 1.75, {"n": 4, "fps": 5.0})
	glow(m, 45.4, 26.4, "#ff7a2c", 170.0, 22.0, 1.3)
	m["steam"] = m.get("steam", []) + [[Vector2(63, 24) * T, 88.0 * Gen.VOX * 1.7, 2.2]]
	Bridges.track(m, "vx_ob_belt", [106, 22, 98, 21.6, 88, 21.4, 79.4, 21.4], {"sc": 1.15, "from": 0.8, "to": 4.7, "n": 3, "fps": 6.0})
	for q in [[26, 24], [21.6, 25.4], [17, 23.6]]:
		piece(m, "vx_ob_cementsilo", q[0], q[1], Vector2(30, 28), 1.5)
	for q in [[41, 27, 0], [35, 30.6, 1], [34, 25, 0], [104, 31, 1], [114, 20, 0], [120, 34, 1], [110, 27, 0], [96, 48.6, 1]]:
		piece(m, "vx_ob_clinkerheap_%d" % q[2], q[0], q[1], Vector2(56, 34), 1.3)
	ore(m, 119, 26, Vector2(6, 5))
	homes(m, [12, 17, 28, 16, 42, 16, 54, 16, 74, 15, 14, 39.6, 28, 39.6, 42, 39.6, 54, 44, 54, 54, 80, 48, 48, 76, 36, 76, 22, 76, 9, 77, 52, 81, 34, 81, 18, 82, 92, 53, 106, 62, 118, 63, 118, 70, 74, 73, 74, 84, 116, 86, 100, 87, 86, 88, 50, 93, 36, 93, 22, 93, 60, 95, 76, 99, 92, 99, 108, 99, 12, 98],
		["vx_ob_clinkerheap_1", "vx_int_clut_barrels", "vx_st_line", "vx_int_crates", "vx_ter_tanks"], 2)

# --------------------------------------- Coldlamp Outpost: a bush pilots' airfield

static func coldlamp_land(m: Dictionary):
	m.land.bed = [82, 83, 37, 0.08]                  # frozen
	ground(m, 2)
	area(P([-5, -5, 140, -5, 140, 20, 112, 19, 90, 21, 60, 20, 30, 21, -5, 20]), 1.4, lv(m, 3))
	area(P([72, 110, 74, 92, 90, 84, 112, 80, 140, 80, 140, 112]), 1.4, lv(m, 1))
	area(P([80, 110, 84, 98, 98, 90, 116, 86, 140, 88, 140, 112]), 1.6, wet(m, 1))
	store(m, "yard", Vector2i(16, 52), 2, 0.4)
	pad(m, Vector2i(71, 55), 2)
	ridge(m)

static func coldlamp_town(m: Dictionary):
	rect(6, 41, 128, 48, surf(m, PLAZA), 0.0)                                     # the runway, steel mats on snow
	rect(26, 34, 108, 38, surf(m, PLAZA), 0.0)                                    # the apron
	m.bare.append(Rect2i(4, 32, 126, 18))                                         # nothing grows beside a runway
	for x in [30.0, 78.0, 104.0]:
		rect(x - 1.6, 38, x + 1.6, 41, surf(m, PLAZA), 0.0)
	road(m, [78, 56, 78, 52, 78, 47], 2.0, -1, PLAZA)
	road(m, [72, 63, 64, 70, 58, 79.6, 38, 80.6, 18, 80.4, 6, 83], 1.8, -1, PLAZA)
	road(m, [85, 61, 96, 62, 106, 57, 118, 57, 128, 60], 1.7, -1, PLAZA)
	road(m, [79, 69, 76, 76, 66, 86, 50, 91, 34, 90, 20, 95, 6, 94], 1.6, -1, PLAZA)
	road(m, [85, 66, 98, 72, 112, 71, 128, 73], 1.6, -1, PLAZA)
	road(m, [78, 35, 78, 32], 2.0, -1, PLAZA, false)
	counters(m, [74, 51.4, 82.6, 51.4, 88, 58])
	mark(m, "vx_om_airtower", 78, 29.6, Vector2(162, 40), 1.8, {"top": 34, "light": "#ffc46a", "r": 340.0, "high": 90.0, "e": 1.5})
	for q in [[31, 29.4, 0], [43, 29.4, 1], [55, 29.4, 0], [101, 29.4, 1]]:
		piece(m, "vx_ob_planehangar_%d" % q[2], q[0], q[1], Vector2(108, 66), 1.7, ["#ffc46a", 160.0, 24.0, 1.1])
	for q in [[64, 35.8, 0], [91, 35.8, 1], [101, 35.8, 0], [37, 35.8, 1]]:
		piece(m, "vx_ob_bushplane_%d" % q[2], q[0], q[1], Vector2(70, 40), 1.5, [], PLAZA)
	for i in range(17):
		m.marks.append({"model": "vx_ob_runmark_0", "p": Vector2(15.0 + i * 6.5, 44.5) * T, "sc": 1.2, "order": -62.0})
	for x in [8.6, 125.4]:
		m.marks.append({"model": "vx_ob_runmark_1", "p": Vector2(x, 44.5) * T, "sc": 2.2, "order": -62.0})
	for i in range(25):
		for y in [40.3, 48.9]:
			var x := 7.0 + i * 5.0
			if m.surf[Gen.idx(int(x), int(y))] == G:
				put(m, "vx_ob_runlamp", x, y, Vector2(9, 7), 1.3)
				glow(m, x, y, "#ffb84a", 62.0, 12.0, 1.0)
	for q in [[18, 37], [116, 37]]:
		mark(m, "vx_ob_windsock", q[0], q[1], Vector2(14, 10), 1.5, {"n": 4, "fps": 4.0})
	smith(m, 64, 56)
	ore(m, 66, 97, Vector2(6, 3.6))
	homes(m, [12, 16, 24, 15, 36, 16, 48, 15, 66, 15, 90, 15, 106, 16, 118, 15, 12, 28, 120, 28, 96, 54, 110, 52.6, 122, 52.6, 98, 67, 112, 64, 124, 66, 92, 73, 106, 77, 120, 77, 60, 63, 12, 87, 26, 85.6, 40, 85.4, 54, 85, 70, 91, 44, 97, 30, 97, 14, 100, 54, 98, 88, 78],
		["vx_st_logs", "vx_int_clut_barrels", "vx_int_crates", "vx_st_line", "vx_ter_tanks"], 2)
	for q in [[96, 97, 0], [112, 94, 1], [122, 99, 0]]:                             # the lake takes the ones on skis
		mark(m, "vx_ob_bushplane_%d" % q[2], q[0], q[1], Vector2(70, 40), 1.5)

# ------------------------------------------------ Scaffold Outpost: peat cutters

## Where turf is cut: the ends of the first slot, how far it falls on its way, how many there are.
const _BOGS := [[6, 73, 51, 4.0, 4], [73, 77, 118, -4.0, 4], [6, 47, 40, 3.0, 3], [88, 47, 118, 2.6, 3]]

static func scaffold_land(m: Dictionary):
	m.land.bed = [127, 142, 135, 0.05]               # peat water, brown and still
	m.land.glint = Color(0.8, 0.7, 0.5, 0.25)
	ground(m, 2)
	area(P([-5, 68, 24, 69, 52, 70, 80, 69, 104, 70, 130, 69, 130, 110, -5, 110]), 0.8, lv(m, 1))
	store(m, "food", Vector2i(80, 19), 2, 0.4)
	pad(m, Vector2i(58, 47), 2)
	for b in _BOGS:                                   # cut in long straight slots, a baulk left between two
		for n in range(b[4]):
			var y: float = b[1] + n * 6.4
			line(P([b[0] + (n % 3) * 1.6, y, b[2] - ((n + 1) % 3) * 2.2, y + b[3]]), 1.25, wet(m, 1 if b[1] < 60 else 0))
	ridge(m)

static func scaffold_town(m: Dictionary):
	stair(m, 1, 60, 69, 1)
	rect(16, 33.6, 47, 37, surf(m, PLAZA), 0.0)
	road(m, [59, 50, 54, 42, 47, 36, 36, 35], 1.9, -1, PLAZA)
	road(m, [66, 48, 69, 41.6, 78, 40, 96, 40, 118, 39.6], 1.8, -1, PLAZA)
	road(m, [72, 40, 74, 30, 73, 20, 74, 14], 1.5, -1, PLAZA)
	road(m, [59, 57, 48, 62, 34, 64, 18, 63.6, 6, 64.4], 1.6, -1, PLAZA)
	road(m, [72, 56, 84, 62, 98, 63.6, 118, 63], 1.6, -1, PLAZA)
	road(m, [64, 61, 62, 66, 62, 74, 63, 84, 60, 92, 62, 99], 2.0, -1, PLAZA)              # the causeway between the two bogs
	road(m, [18, 35, 11, 34, 9, 27, 9, 18], 1.4, -1, PLAZA)
	counters(m, [57, 44.4, 73.6, 45.4, 75, 53])
	mark(m, "vx_om_peatmill", 32, 27.4, Vector2(166, 66), 1.7, {"top": 32, "light": "#ffb35c", "r": 320.0, "high": 30.0, "e": 1.3})
	m["steam"] = m.get("steam", []) + [[Vector2(37.9, 26.4) * T, 64.0 * Gen.VOX * 1.7, 1.8]]
	for b in _BOGS:                                   # what came out of each slot stands beside it
		for n in range(b[4]):
			for k in range(int((b[2] - b[0]) / 4.6)):
				var x: float = b[0] + 3.0 + k * 4.6
				var i: int = n * 3 + k
				if (i * 5) % 7 != 3:
					piece(m, "vx_ob_peatstack_%d" % [0, 1, 0, 2, 0, 1][i % 6], x, b[1] + n * 6.4 + 3.2 + (k * 4.6 + 3.0) / (b[2] - b[0]) * b[3], Vector2(62, 22), 1.05)
	for q in [[20, 39], [42, 39.4], [56, 71], [68, 73], [50, 32.6]]:
		piece(m, "vx_ob_peatcart", q[0], q[1], Vector2(44, 24), 1.15)
	smith(m, 80, 48)
	ore(m, 60, 17, Vector2(6, 3.4))
	homes(m, [16, 17, 30, 16, 44, 17, 50, 24, 61, 25, 62, 33, 14, 42, 28, 43, 48, 46, 47, 55, 80, 57, 94, 45, 108, 45, 98, 68, 110, 67, 40, 67.6, 26, 67.6, 12, 67.6, 55, 78, 70, 80, 55, 86, 69, 92, 54, 98, 72, 98, 84, 15, 104, 15, 118, 34, 82, 67, 52, 67],
		["vx_ob_peatstack_1", "vx_int_clut_barrels", "vx_st_line", "vx_ob_peatstack_0", "vx_int_crates"], 2)

# ------------------------------------------------- Hollowsong Rest: Vharr dyers

const _DYES := ["#8a4cff", "#ff3a4c", "#38c8e8", "#ffb43a", "#ff6ad8", "#b8f03a"]

static func hollowsong_land(m: Dictionary):
	ground(m, 1)
	oval(Vector2(64, 43), Vector2(25, 24.4), 0.5, lv(m, 2))                      # the dyers' hill: vats all the way down its south side
	oval(Vector2(64, 31), Vector2(20, 14), 0.5, lv(m, 3))
	area(P([-5, -5, 140, -5, 140, 14, 104, 15, 64, 13, 24, 16, -5, 14]), 1.6, lv(m, 3))
	store(m, "food", Vector2i(9, 54), 1, 0.3)
	store(m, "yard", Vector2i(88, 48), 1, 0.3)
	pad(m, Vector2i(56, 76), 1)
	ridge(m)

static func hollowsong_town(m: Dictionary):
	stair(m, 2, 62, 67, 1)
	stair(m, 2, 62, 45, 2)
	oval(Vector2(64, 34.6), Vector2(16, 4.6), 0.6, surf(m, PLAZA))
	road(m, [64, 78, 64, 70, 64, 56, 64, 46, 64, 36], 1.9, -1, PLAZA)
	# one road right round the foot of the hill
	road(m, [64, 71.6, 48, 70, 41, 62, 35, 48, 36, 32, 42, 20, 54, 14.6], 1.6, -1, PLAZA)
	road(m, [64, 71.6, 80, 70, 85, 62, 92, 45, 92, 32, 86, 20, 76, 14.6], 1.6, -1, PLAZA)
	road(m, [45, 71.6, 40, 74.6, 28, 74.8, 6, 74.6], 1.7, -1, PLAZA)
	road(m, [84, 71, 92, 76.6, 108, 76.6, 124, 76], 1.7, -1, PLAZA)
	road(m, [36, 34, 24, 33, 14, 37, 6, 36], 1.5, -1, PLAZA)
	road(m, [92, 34, 104, 33, 114, 36, 124, 35], 1.5, -1, PLAZA)
	road(m, [57, 84, 46, 88, 32, 86, 18, 90, 6, 88], 1.5, -1, PLAZA)
	road(m, [70, 86, 82, 92, 98, 90, 112, 94, 124, 92], 1.5, -1, PLAZA)
	counters(m, [60, 73, 68.4, 73, 73.4, 82])
	mark(m, "vx_om_dyehouse", 64, 27.4, Vector2(156, 66), 1.75, {"top": 30, "light": "#ffb35c", "r": 320.0, "high": 24.0, "e": 1.3})
	for x in [-20.0, 0.0, 20.0]:
		m["steam"] = m.get("steam", []) + [[Vector2(64, 27.2) * T + Vector2(x * 1.5 * 1.75, 0), 50.0 * Gen.VOX * 1.75, 1.4]]
	# the vats, in curved rows along the hill, a colour to a stretch
	var n := 0
	for r in [[17.0, 5, 0.62], [11.4, 4, 0.55]]:
		for s in [-1.0, 1.0]:
			for k in range(r[1]):
				var a: float = PI * 0.5 + s * (r[2] * 0.36 + k * r[2] * 0.42)
				var q := Vector2(64, 41.6) + Vector2(cos(a) * r[0] * 1.12, sin(a) * r[0])
				var c := (n / 2 + int(s > 0)) % 6
				piece(m, "vx_ob_dyevat_%d" % c, q.x, q.y, Vector2(52, 44), 1.2, [_DYES[c], 70.0, 8.0, 0.55])
				n += 1
	# drying grounds
	n = 0
	for r in [[8, 20, 5], [9, 24.6, 4], [102, 20, 5], [104, 24.6, 4], [10, 80, 6], [8, 84.4, 4], [92, 82, 6], [98, 86.4, 4], [44, 93, 3], [74, 96, 3]]:
		for k in range(r[2]):
			piece(m, "vx_ob_clothline_%d" % (n % 3), r[0] + 1.8 + k * 5.0, r[1], Vector2(80, 14), 1.25)
			n += 1
	smith(m, 30, 44)
	ore(m, 118, 101, Vector2(6, 3.4))
	homes(m, [12, 14, 26, 14, 40, 13, 90, 13, 104, 14, 118, 14, 28, 27, 14, 30, 10, 43, 22, 42, 100, 28, 116, 30, 100, 41, 112, 42, 30, 38, 98, 38, 48, 76, 36, 78, 82, 77, 52, 90, 26, 80, 116, 82, 28, 95, 14, 95, 38, 98, 58, 99, 84, 98, 100, 98, 48, 64, 78, 64, 60, 94],
		["vx_int_clut_barrels", "vx_ob_clothline_1", "vx_int_clut_sacks", "vx_int_crates", "vx_ob_clothline_2"], 2)

# ---------------------------------------------------- Null Outpost: growing tunnels

static func null_land(m: Dictionary):
	m.land.rock = 0.0
	ground(m, 1)
	area(P([-5, -5, 140, -5, 140, 13, 100, 12, 64, 13, 30, 12, -5, 13]), 1.6, lv(m, 2))
	store(m, "suits", Vector2i(12, 70), 1, 0.4)
	store(m, "food", Vector2i(82, 64), 1, 0.4)
	pad(m, Vector2i(55, 62), 1)
	ridge(m)

static func null_town(m: Dictionary):
	rect(53, 47.4, 78, 51, surf(m, PLAZA), 0.0)                                    # the plant's forecourt
	road(m, [6, 54, 28, 53.6, 48, 54, 63, 54, 84, 54, 104, 56, 123, 55.6], 1.8, -1, PLAZA)
	road(m, [62.5, 63, 62.5, 58, 62.5, 50], 2.0, -1, PLAZA, false)
	road(m, [55.4, 50, 55.4, 40, 57, 36.6, 64.5, 35.6, 72, 36.6, 74, 40, 74, 50], 1.4, -1, PLAZA)      # right round the plant
	road(m, [64.5, 36, 64.5, 26, 64.5, 17], 1.7, -1, PLAZA)                         # the aisle between the tunnels
	road(m, [62, 76, 60, 86, 52, 92.6, 34, 92.6, 18, 92.6, 6, 94], 1.8, -1, PLAZA)
	road(m, [68, 74, 76, 82, 84, 86.4, 100, 86.4, 123, 87], 1.8, -1, PLAZA)
	road(m, [60, 86, 68, 95, 84, 98, 104, 97, 123, 98], 1.5, -1, PLAZA)
	counters(m, [59, 58.6, 66.6, 58.6, 73, 67])
	mark(m, "vx_om_airplant", 64.5, 43.6, Vector2(168, 60), 1.7, {"top": 30, "light": "#dff0ff", "r": 320.0, "high": 40.0, "e": 1.2})
	# one field of tunnels, close as they will go, and the main that feeds them; the north east is still going up
	for r in [[17, 0, 8], [21.8, 0, 7], [26.6, 0, 8], [31.4, 0, 8], [38, 0, 3], [42.8, 0, 3], [47.6, 0, 2], [38, 5, 7], [42.8, 5, 6], [47.6, 5, 6]]:
		for k in range(r[1], r[2]):
			var i := int(k > 3) if r[0] < 35 else int(k < 3)
			piece(m, "vx_ob_growtunnel_%d" % i, 11.6 + k * 12.6 + (5.2 if k > 3 else 0.0), r[0], Vector2(172, 40), 1.55, ["#ff9ad8" if i else "#e8f6d8", 130.0, 14.0, 0.75])
	Bridges.track(m, "vx_ob_gaspipe", [6, 34.8, 30, 34.8, 52, 34.8])
	Bridges.track(m, "vx_ob_gaspipe", [77, 34.8, 100, 34.8, 122, 34.8])
	smith(m, 48, 60)
	ore(m, 113, 46, Vector2(7, 4))
	homes(m, [10, 60, 22, 61, 34, 60, 10, 66.6, 50, 70, 50, 78, 50, 85, 76, 59, 88, 60, 102, 61, 116, 62, 74, 75, 70, 85, 76, 91, 90, 92, 104, 92, 116, 92, 12, 99, 26, 98, 40, 98, 54, 98, 66, 101, 78, 103, 96, 103, 112, 103, 48, 44],
		["vx_ter_tanks", "vx_int_crates", "vx_ter_solar", "vx_int_clut_barrels", "vx_int_clut_sacks"], 2)

# --------------------------------------------- Payday Depot: a date plantation

static func payday_land(m: Dictionary):
	ground(m, 1)
	area(P([-5, -5, 140, -5, 140, 34, 100, 33, 63, 34, 26, 33, -5, 34]), 0.7, lv(m, 2))
	store(m, "suits", Vector2i(9, 42), 1, 0.35)
	store(m, "food", Vector2i(83, 42), 1, 0.35)
	pad(m, Vector2i(55, 57), 1)
	# one canal along the foot of the terrace, two down through the groves, and a row's worth off each
	line(P([-5, 38, 30, 39.4, 63, 39.2, 96, 39.4, 134, 38]), 1.1, wet(m, 1))
	for x in [47.0, 78.6]:
		line(P([x, 39.4, x, 60, x, 80, x, 100]), 1.1, wet(m, 1))
	for y in [71.0, 79.0, 87.0, 95.0]:
		line(P([5, y, 26, y, 47, y]), 0.6, wet(m, 1))
		line(P([78.6, y, 100, y, 121, y]), 0.6, wet(m, 1))
	ridge(m)

static func payday_town(m: Dictionary):
	stair(m, 0, 60, 34, 1)
	rect(43, 28.6, 83, 32, surf(m, PLAZA), 0.0)
	Bridges.bridge(m, "timber", [62.5, 43, 62.5, 39.2, 62.5, 36.2], 1, 1.8)
	road(m, [62.5, 58, 62.5, 50, 62.5, 42.4], 1.9, -1, PLAZA)
	road(m, [62.5, 36.8, 62.5, 33, 62.5, 30], 1.9, -1, PLAZA, false)
	Bridges.bridge(m, "timber", [51, 64.6, 47, 64.6, 43, 64.6], 1, 1.7)
	Bridges.bridge(m, "timber", [74.4, 64.6, 78.6, 64.6, 82.6, 64.6], 1, 1.7)
	road(m, [56, 64.6, 50, 64.6], 1.7, -1, PLAZA, false)
	road(m, [44, 64.6, 30, 64.6, 6, 64.6], 1.7, -1, PLAZA)
	road(m, [69, 64.6, 75, 64.6], 1.7, -1, PLAZA, false)
	road(m, [82, 64.6, 100, 64.6, 120, 64.6], 1.7, -1, PLAZA)
	road(m, [62.5, 71, 62.5, 84, 62.5, 99], 1.8, -1, PLAZA)
	road(m, [44, 30, 30, 30, 6, 30], 1.5, -1, PLAZA)
	road(m, [82, 30, 100, 30, 120, 30], 1.5, -1, PLAZA)
	counters(m, [58.6, 53.6, 66.4, 53.6, 72, 60])
	mark(m, "vx_om_packhouse", 62.5, 24, Vector2(166, 62), 1.75, {"top": 27, "light": "#ffd08a", "r": 320.0, "high": 24.0, "e": 1.2})
	for y in [71.0, 79.0, 87.0, 95.0]:
		for x in [44.4, 81.4]:
			mark(m, "vx_ob_sluice", x, y, Vector2(30, 12), 1.1)
	# palms in rows between the water, mats and boxes under some of them
	var n := 0
	for y in [68.6, 74.0, 76.8, 82.0, 84.8, 90.0, 92.8, 97.6]:
		for i in range(8):
			for x0 in [8.0, 84.6]:
				var x: float = x0 + i * 4.7
				if (n * 7) % 13 == 5:
					piece(m, "vx_ob_datemat_%d" % (n % 2), x, y, Vector2(60, 32), 1.05)
				elif fits(m, Vector2(x, y) * T, Vector2(10, 10)):
					put(m, "vx_ob_datepalm_%d" % (1 if n % 6 == 2 else 0), x, y, Vector2(9, 9), 1.15)
				n += 1
	for q in [[50, 36.6], [75, 36.6], [40, 26], [85.6, 26]]:
		piece(m, "vx_ob_datemat_0", q[0], q[1], Vector2(60, 32), 1.05)
	smith(m, 72, 77)
	ore(m, 112, 18, Vector2(7, 4))
	homes(m, [12, 17, 24, 18, 36, 17, 88, 17, 100, 18, 12, 26, 24, 25, 34, 25, 94, 26, 106, 26, 116, 26, 53, 45, 72, 45, 53, 53, 53, 76, 53, 83, 53, 90, 53, 97, 71, 84, 71, 91, 71, 98, 50, 16, 76, 16],
		["vx_int_clut_sacks", "vx_st_line", "vx_int_crates", "vx_fl_basket", "vx_int_clut_barrels"], 1)

# ----------------------------------------------------- Camp Tongs: a wool station

const _PENS := [[[9, 21, 26, 18, 36, 24, 33, 36, 14, 37], [33.6, 33.6], 10], [[70, 19, 88, 17, 98, 23, 96, 33, 74, 34], [84, 33.4], 11], [[10, 72, 30, 70, 41, 78, 38, 94, 18, 97, 8, 88], [40, 82], 18], [[94, 82, 116, 79, 124, 88, 118, 99, 98, 98], [95, 87], 12]]

static func tongs_land(m: Dictionary):
	ground(m, 1)
	area(P([-5, -5, 140, -5, 140, 36, 116, 37, 98, 38, 70, 40, 52, 40, 30, 41, -5, 42]), 1.0, lv(m, 2))
	area(P([-5, -5, 140, -5, 140, 13, 110, 14, 70, 11, 30, 14, -5, 13]), 1.8, lv(m, 3))
	store(m, "yard", Vector2i(86, 46), 1, 0.4)
	store(m, "food", Vector2i(46, 76), 1, 0.4)
	pad(m, Vector2i(48, 49), 1)
	ridge(m)

static func tongs_town(m: Dictionary):
	stair(m, 1, 53, 40, 1)
	rect(40, 32, 68, 35.6, surf(m, PLAZA), 0.8)
	road(m, [56, 50, 55, 44, 55, 34], 1.9, -1, PLAZA)
	road(m, [49, 57, 38, 58, 26, 62, 14, 60, 6, 61], 1.6, -1, PLAZA)
	road(m, [62, 58, 72, 62, 82, 71, 94, 74, 110, 74, 126, 71], 1.7, -1, PLAZA)
	road(m, [42, 34, 38, 30, 40, 22, 39, 17], 1.4, -1, PLAZA)
	road(m, [66, 34, 78, 37.4, 100, 36, 106, 28, 114, 24, 126, 25], 1.5, -1, PLAZA)
	road(m, [55, 63, 48, 70, 43, 78, 42, 88, 44, 97, 62, 98.6, 80, 96.6, 90, 90], 1.6, -1, PLAZA)
	road(m, [74, 64, 82, 78, 84, 88, 90, 88, 93, 87], 1.5, -1, PLAZA)
	counters(m, [51.6, 46.4, 60, 46.4, 65.4, 54])
	mark(m, "vx_om_woolshed", 54, 25.6, Vector2(172, 70), 1.75, {"top": 28, "light": "#ffc27a", "r": 320.0, "high": 26.0, "e": 1.3})
	for p in _PENS:
		var pts := P(p[0])
		var c := Vector2.ZERO
		for q in pts:
			c += q / pts.size()
		fence(m, p[0], Vector2(p[1][0], p[1][1]))
		m["pens"] = m.get("pens", []) + [["woolback", c * T, p[2], 150.0]]
		piece(m, "vx_ob_trough", c.x, c.y - 4.6, Vector2(52, 16), 1.0)
		piece(m, "vx_ob_trough", c.x - 3.0, c.y + 5.0, Vector2(52, 16), 1.0)
		area(pts, 0.0, func(i): m.place["pen"] = m.place.get("pen", {}).merged({i: true}))
	for i in m.place.pen:                              # trodden bare, and nothing of the town's inside
		m.bare.append(Rect2i(i % Gen.W, i / Gen.W, 1, 1))
	for q in [[67, 37.4, 1], [42, 37.6, 0], [66.4, 28.6, 0], [64, 43, 1], [44, 43.6, 0]]:
		piece(m, "vx_ob_woolbale_%d" % q[2], q[0], q[1], Vector2(56, 32), 1.15)
	mark(m, "vx_om_windpump", 38, 66, Vector2(94, 38), 1.7, {"n": 3, "fps": 6.0})
	smith(m, 74, 52)
	ore(m, 116, 31, Vector2(6, 3.6))
	homes(m, [12, 15, 26, 13.6, 50, 13, 62, 14, 78, 12, 96, 13.6, 110, 18, 122, 18, 12, 47, 24, 47, 36, 48, 14, 54, 30, 54, 36, 63, 24, 66.4, 12, 65.4, 72, 44, 78, 46, 78, 56, 72, 68, 60, 69, 88, 80, 104, 77.6, 118, 76, 50, 101, 66, 102, 82, 101, 30, 101, 12, 101, 90, 95],
		["vx_st_logs", "vx_int_clut_barrels", "vx_st_line", "vx_ob_woolbale_0", "vx_int_crates"], 2)
