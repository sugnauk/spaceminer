extends "res://src/planets/towns/kit.gd"
## Outposts of the Vharr.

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
