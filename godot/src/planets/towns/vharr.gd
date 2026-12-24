extends "res://src/planets/towns/kit.gd"
## Outposts of the Vharr.

const Bridges := preload("res://src/planets/towns/bridges.gd")

# ------------------------------------------------ Cradle Outpost: wound like a shell

const MID := Vector2(62, 47)

## A point of the shell's line: `t` turns from its heart, `off` turns further out.
static func _coil(t: float, off := 0.0) -> Vector2:
	var r := 13.0 + (t + off) * 19.0
	return MID + Vector2(cos(t * TAU + 0.6) * r * 1.24, sin(t * TAU + 0.6) * r * 0.8)

static func _coils(a: float, b: float, off: float) -> Array:
	var out := []
	for i in range(29):
		var q := _coil(lerpf(a, b, i / 28.0), off)
		out.append(q.clamp(Vector2(1, 9), Vector2(Gen.W - 2, Gen.H - 2)))
	return out

static func cradle_land(m: Dictionary):
	ground(m, 2)
	area(P([0, 0, 120, 0, 120, 13, 80, 15, 30, 12, 0, 15]), 3.0, lv(m, 3))
	oval(MID + Vector2(0, 2), Vector2(56, 41), 1.6, lv(m, 1))
	line(_coils(0.0, 1.5, 0.0), 1.5, nat(m, ROCK), 0.7)
	store(m, "arms", Vector2i(17, 42), 1, 0.52)
	pad(m, Vector2i(68, 60), 1)
	oval(MID, Vector2(12, 9.5), 0.8, flat(m, 1))
	ridge(m)

static func cradle_town(m: Dictionary):
	# the street winds out from the cradle; two short ways cut across the ridge
	var cut := func(a: Array):
		line(P(a), 2.4, func(i): if m.nat_pre[i] == ROCK: m.nat_pre[i] = 0)
		road(m, a, 1.6)
	line(_coils(0.12, 1.3, 0.5), 1.5, surf(m, PATH))
	cut.call([75, 62, 72, 56, 66, 52])
	cut.call([69, 68, 56, 66, 46, 64, 30, 62])
	cut.call([62, 54, 50, 56, 42, 58])
	cut.call([75, 74, 76, 84, 86, 92])
	counters(m, [70, 57.4, 80, 57.6, 65.6, 73])
	mark(m, "vx_om_broodcradle", MID.x, MID.y, Vector2(104, 72), 2.7, {"n": 4, "fps": 2.4, "light": "#ff4a4a", "r": 300.0, "high": 50.0, "e": 1.5})
	ore(m, 100, 88, Vector2(6, 4))
	var at: Array = []
	for i in range(26):
		var q := _coil(0.16 + i * 0.045, 0.5 + (0.24 if i % 2 else -0.22))
		if Rect2(6, 14, Gen.W - 12, Gen.H - 22).has_point(q):
			at.append_array([q.x, q.y])
	homes(m, at, ["vx_vn_clutch", "vx_vn_bones", "vx_vn_husk", "vx_vn_polyp", "vx_vn_heap"], 1)
	for i in range(21):                     # spines on the ridge, lamps grown beside the street
		var q := _coil(0.05 + i * 0.07)
		var t := Vector2i(q)
		if t.x > 5 and t.y > 13 and t.x < Gen.W - 6 and t.y < Gen.H - 6 and m.nat_pre[Gen.idx(t.x, t.y)] == ROCK:
			put(m, ["vx_vn_spine", "vx_vn_spine_v2", "vx_vn_spine_v3"][i % 3], q.x, q.y, Vector2.ZERO, 1.5)

# ------------------------------------ Carapace Depot: between the plates of a shell

const _PLATES := [17.0, 29.0, 61.0, 87.0]

static func _plate(y0: float, x: float) -> float:
	return y0 + pow((x - 64.0) / 58.0, 2.0) * 14.0

static func _rim(y0: float) -> Array:
	var out := []
	for i in range(-2, 24):
		out.append(Vector2(i * 6.0, _plate(y0, i * 6.0)))
	return out

static func carapace_land(m: Dictionary):
	ground(m, 4)
	for i in range(4):                      # each plate lies over the one south of it
		area(_rim(_PLATES[i]) + [Vector2(140, 120), Vector2(-14, 120)], 0.4, lv(m, 3 - i))
	store(m, "arms", Vector2i(12, 44), 2, 0.44)
	store(m, "food", Vector2i(86, 43), 2, 0.44)
	pad(m, Vector2i(57, 67), 1)
	for y0 in _PLATES:
		line(_rim(y0), 1.5, nat(m, ROCK), 0.7)

static func carapace_town(m: Dictionary):
	var cut := func(a: Array, half := 1.7):
		line(P(a), half + 1.0, func(i): if m.nat_pre[i] == ROCK: m.nat_pre[i] = 0)
		road(m, a, half, -1, PLAZA)
	cut.call([64, 68, 64, 60, 64, 56])                                # the seam down its back
	cut.call([64, 56, 56, 52, 51.5, 46, 53, 38, 64, 33, 64, 24, 64, 14])
	cut.call([64, 80, 64, 90, 64, 104])
	cut.call([64, 57, 52, 59, 44, 62.6, 26, 63.4], 1.6)
	cut.call([64, 57, 76, 58, 86, 63.4, 104, 64.6], 1.6)
	cut.call([58, 76, 44, 82, 26, 84, 10, 86], 1.5)
	cut.call([72, 76, 86, 82, 104, 85, 118, 88], 1.5)
	cut.call([64, 23, 44, 25, 24, 30, 10, 36], 1.4)
	cut.call([64, 23, 84, 25, 104, 30, 118, 36], 1.4)
	counters(m, [59.5, 64.6, 69.5, 64.6, 76, 71])
	mark(m, "vx_om_greatshell", 64, 45, Vector2(144, 48), 3.3, {"top": 23, "light": "#ff5a3a", "r": 300.0, "high": 40.0, "e": 1.5})
	ore(m, 98, 99, Vector2(6, 4))
	homes(m, [20, 27, 34, 23, 48, 20, 80, 20, 94, 23, 108, 27, 16, 78, 30, 77, 44, 75, 84, 75, 98, 78, 112, 80, 20, 92, 34, 89, 48, 87, 80, 87, 94, 89, 52, 98, 76, 98, 32, 101, 78, 34, 48, 34, 114, 100], ["vx_vn_clutch", "vx_vn_bones", "vx_vn_husk", "vx_vn_polyp", "vx_vn_heap"], 1)
	var n := 0
	for y0 in _PLATES:                      # the lip of each plate, broken where a road goes through
		var at: PackedVector2Array = Bridges._cut(PackedVector2Array(_rim(y0)), 48.0)
		for i in range(at.size() - 1):
			var p := (at[i] + at[i + 1]) * 0.5
			var ok := true
			for q in [at[i], p, at[i + 1]]:
				var t := Gen.tile_of(q)
				ok = ok and t.x > 0 and t.x < Gen.W and t.y > 0 and t.y < Gen.H and m.nat_pre[Gen.idx(t.x, t.y)] == ROCK
			if ok:
				m.marks.append({"model": "vx_ob_platelip_%d" % (n % 3), "p": p, "a": (at[i + 1] - at[i]).angle(), "sc": 1.45})
				n += 1
	for y0 in _PLATES:                      # spines along each rim
		for i in range(5, 124, 11):
			var q := Vector2(i, _plate(y0, i))
			var t := Vector2i(q)
			if q.y < Gen.H - 6 and m.nat_pre[Gen.idx(t.x, t.y)] == ROCK:
				put(m, ["vx_vn_spine", "vx_vn_spine_v2", "vx_vn_spine_v3"][i % 3], q.x, q.y, Vector2.ZERO, 1.4)
