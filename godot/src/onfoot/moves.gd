extends RefCounted
## What your joints do in a run and in a slide: a pose for rig.gd at every
## moment. Numbers are fine voxels and radians (rig.gd). The rules they follow
## are in docs/SYSTEMS.md, `moves`.

const Rig := preload("res://src/onfoot/rig.gd")

const RUN_STRIDE := 44.0         # world units a full cycle of the run covers (two steps)

## Somewhere along keys [[u, value], ...], eased at every one (a loop goes round).
static func keyed(keys: Array, u: float):
	for i in range(keys.size() - 1):
		if u <= float(keys[i + 1][0]):
			var k := (u - float(keys[i][0])) / maxf(float(keys[i + 1][0]) - float(keys[i][0]), 1e-4)
			return lerp(keys[i][1], keys[i + 1][1], smoothstep(0.0, 1.0, k))
	return keys[-1][1]

## One foot through a run: 0 it lands, under you, pushed off behind, heel up to
## the seat, knee through high, and out to land again. [where, toes down].
const STEP := [[0.0, Vector3(8.5, 0, 0)], [0.16, Vector3(0.5, 0, 0)], [0.36, Vector3(-11.0, 0, 2.0)], [0.5, Vector3(-11.5, 0, 9.0)], [0.66, Vector3(-1.5, 0, 9.5)], [0.82, Vector3(9.0, 0, 6.5)], [1.0, Vector3(8.5, 0, 0)]]
const TOES := [[0.0, -0.3], [0.1, 0.0], [0.24, 0.1], [0.36, 0.9], [0.5, 1.3], [0.66, 0.6], [0.84, -0.35], [1.0, -0.3]]

## Running, w through the cycle (0..1: the left foot lands at 0, the right at
## a half). gun: hands full, so the arms don't pump.
static func run(w: float, gun := false) -> Dictionary:
	var a := fposmod(w, 1.0)
	var b := fposmod(w + 0.5, 1.0)
	var l: Vector3 = keyed(STEP, a)
	var r: Vector3 = keyed(STEP, b)
	var beat := cos(w * TAU * 2.0 - 0.9)                  # lowest just after a foot lands
	var sway := cos(w * TAU)                              # 1 as the left foot lands
	var q := {"hip": Vector3(0.0, -0.4 * sin(w * TAU), 13.2 - 1.6 * beat), "lean": 0.2, "turn": -0.22 * sway, "tip": 0.05 * sin(w * TAU),
		"clean": 0.44 + 0.04 * beat, "cturn": (0.12 if gun else 0.3) * cos(w * TAU - 0.25), "nod": 0.1,
		"fl": l + Vector3(0, -2.6, 0), "fr": r + Vector3(0, 2.6, 0), "pl": keyed(TOES, a), "pr": keyed(TOES, b)}
	if not gun:
		var s := cos(w * TAU - 0.3)
		q.hl = Vector3(3.5 - 7.5 * s, -7.0 + 1.5 * maxf(-s, 0.0), 17.5 + 3.5 * absf(s) * (1.0 if s < 0.0 else 0.3))
		q.hr = Vector3(3.5 + 7.5 * s, 7.0 - 1.5 * maxf(s, 0.0), 17.5 + 3.5 * absf(s) * (1.0 if s > 0.0 else 0.3))
	return q

## The slide, moment by moment. The straight leg is the left one, its heel along
## the floor; the right is folded under it, knee out, and is what you get up on.
const SLIDE := [
	[0.0, {"hip": Vector3(0, 0, 12), "lean": 0.2, "clean": 0.3, "nod": 0.1, "fl": Vector3(5, -3, 3), "fr": Vector3(-6, 3, 1), "pr": 0.7}],
	[0.1, {"hip": Vector3(-1.5, 0.3, 8), "turn": 0.15, "lean": -0.35, "clean": -0.25, "cturn": -0.1, "nod": 0.05, "fl": Vector3(11.5, -3, 2.5), "fr": Vector3(1.0, 2.5, 0.5), "pl": -0.5, "kr": 0.8,
		"hl": Vector3(5, -9, 21), "hr": Vector3(-5, 10, 16)}],
	[0.22, {"hip": Vector3(-3.5, 0.6, 3.6), "turn": 0.28, "lean": -0.8, "tip": 0.12, "clean": -0.78, "cturn": -0.18, "ctip": 0.12, "nod": 0.0, "fl": Vector3(11.0, -2.5, 1.4), "fr": Vector3(2.5, 0.5, 0.2), "pl": -0.75, "pr": 0.5, "kl": 0.1, "kr": 1.6,
		"hl": Vector3(8, -9, 25), "hr": Vector3(-7, 11, 13)}],
	[0.42, {"hip": Vector3(-3.0, 0.6, 3.8), "turn": 0.24, "lean": -0.66, "tip": 0.1, "clean": -0.58, "cturn": -0.12, "ctip": 0.1, "nod": 0.05, "fl": Vector3(11.0, -2.5, 1.2), "fr": Vector3(2.5, 0.5, 0.2), "pl": -0.6, "pr": 0.5, "kl": 0.1, "kr": 1.6,
		"hl": Vector3(9, -8, 23), "hr": Vector3(-6, 11, 12)}],
	[0.7, {"hip": Vector3(-2.4, 0.5, 4.2), "turn": 0.2, "lean": -0.5, "tip": 0.08, "clean": -0.42, "cturn": -0.08, "ctip": 0.06, "nod": 0.08, "fl": Vector3(10.0, -2.5, 0.8), "fr": Vector3(1.5, 0.8, 0.2), "pl": -0.4, "pr": 0.4, "kl": 0.1, "kr": 1.4,
		"hl": Vector3(8, -8, 20), "hr": Vector3(-5, 11, 11)}],
	[0.86, {"hip": Vector3(1.5, 0.2, 8.5), "turn": 0.08, "lean": 0.35, "clean": 0.45, "nod": -0.05, "fl": Vector3(6, -3, 0), "fr": Vector3(-4.5, 2.8, 0.6), "pr": 0.6, "kr": 0.3,
		"hl": Vector3(5, -8, 17), "hr": Vector3(-6, 9, 15)}],
	[1.0, {"hip": Vector3(1.0, 0, 12.6), "lean": 0.2, "clean": 0.34, "nod": 0.08, "fl": Vector3(-5, -3, 1), "pl": 0.6, "fr": Vector3(4.5, 3, 5)}]]

static func slide(u: float) -> Dictionary:
	for i in range(SLIDE.size() - 1):
		if u <= float(SLIDE[i + 1][0]):
			var k := (u - float(SLIDE[i][0])) / (float(SLIDE[i + 1][0]) - float(SLIDE[i][0]))
			return Rig.mix(SLIDE[i][1], SLIDE[i + 1][1], smoothstep(0.0, 1.0, clampf(k, 0.0, 1.0)))
	return SLIDE[-1][1]
