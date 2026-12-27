extends RefCounted
## What your joints do in a run and in a slide: a pose for rig.gd at every
## moment. Numbers are fine voxels and radians (rig.gd). The rules they follow
## are in docs/SYSTEMS.md, `moves`.

const Rig := preload("res://src/onfoot/rig.gd")

const RUN_STRIDE := 54.0         # world units a full cycle of the run covers (two steps)

## Somewhere along keys [[u, value], ...], eased at every one (a loop goes round).
static func keyed(keys: Array, u: float):
	for i in range(keys.size() - 1):
		if u <= float(keys[i + 1][0]):
			var k := (u - float(keys[i][0])) / maxf(float(keys[i + 1][0]) - float(keys[i][0]), 1e-4)
			return lerp(keys[i][1], keys[i + 1][1], smoothstep(0.0, 1.0, k))
	return keys[-1][1]

## One foot through a run: 0 it lands, under you, pushed off behind, heel up to
## the seat, knee through high, and out to land again. [where, toes down].
const STEP := [[0.0, Vector3(11.0, 0, 0)], [0.14, Vector3(1.0, 0, 0)], [0.32, Vector3(-13.0, 0, 2.5)], [0.46, Vector3(-16.5, 0, 11.0)], [0.6, Vector3(-6.0, 0, 13.0)], [0.76, Vector3(9.5, 0, 11.0)], [0.88, Vector3(14.5, 0, 5.0)], [1.0, Vector3(11.0, 0, 0)]]
const TOES := [[0.0, -0.45], [0.08, 0.0], [0.2, 0.1], [0.32, 1.0], [0.46, 1.6], [0.6, 0.9], [0.76, 0.1], [0.88, -0.55], [1.0, -0.45]]

## Running, w through the cycle (0..1: the left foot lands at 0, the right at
## a half). gun: hands full, so the arms don't pump.
static func run(w: float, gun := false) -> Dictionary:
	var a := fposmod(w, 1.0)
	var b := fposmod(w + 0.5, 1.0)
	var l: Vector3 = keyed(STEP, a)
	var r: Vector3 = keyed(STEP, b)
	var beat := cos(w * TAU * 2.0 - 0.9)                  # lowest just after a foot lands
	var sway := cos(w * TAU)                              # 1 as the left foot lands
	# (the hips and the shoulders wind up against each other, the head stays on
	# where you are going, and the higher you fly the more of the legs shows)
	var swing := cos(w * TAU - 0.25)
	var q := {"hip": Vector3(0.0, -0.8 * sin(w * TAU), 13.4 - 1.8 * beat), "lean": 0.3, "turn": -0.42 * sway, "air": 4.6 * maxf(0.0, -beat), "tip": 0.12 * sin(w * TAU),
		"clean": 0.58 + 0.08 * beat, "cturn": (0.4 if gun else 0.62) * swing, "ctip": -0.13 * swing, "nod": 0.02,
		"fl": l + Vector3(0, -2.8, 0), "fr": r + Vector3(0, 2.8, 0), "pl": keyed(TOES, a), "pr": keyed(TOES, b), "kl": 0.12, "kr": 0.12}
	if not gun:
		var s := cos(w * TAU - 0.3)
		q.hl = Vector3(3.0 - 10.5 * s, -8.0 + 2.5 * maxf(-s, 0.0), 17.0 + 5.5 * absf(s) * (1.0 if s < 0.0 else 0.35))
		q.hr = Vector3(3.0 + 10.5 * s, 8.0 - 2.5 * maxf(s, 0.0), 17.0 + 5.5 * absf(s) * (1.0 if s > 0.0 else 0.35))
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
	return along(SLIDE, u)

## A pose from a list of [moment, pose], eased from each to the next.
static func along(keys: Array, u: float) -> Dictionary:
	for i in range(keys.size() - 1):
		if u <= float(keys[i + 1][0]):
			var k := (u - float(keys[i][0])) / (float(keys[i + 1][0]) - float(keys[i][0]))
			return Rig.mix(keys[i][1], keys[i + 1][1], smoothstep(0.0, 1.0, clampf(k, 0.0, 1.0)))
	return keys[-1][1]

## Into a wall: a boot goes up against it, the knee takes it and your weight
## rolls on over it, hands out; then you push off and stand.
const WALL := [
	[0.0, {"hip": Vector3(0, 0, 8), "lean": -0.3, "clean": -0.2, "fl": Vector3(7.5, -3, 4), "pl": -1.0, "fr": Vector3(-1, 3, 0), "hl": Vector3(8, -8, 21), "hr": Vector3(6, 9, 20)}],
	[0.24, {"hip": Vector3(2.0, 0, 8), "lean": 0.25, "clean": 0.5, "nod": 0.25, "fl": Vector3(7.5, -3, 4), "pl": -0.9, "fr": Vector3(-4, 3, 0.5), "pr": 0.5, "hl": Vector3(10, -6, 23), "hr": Vector3(10, 6, 23)}],
	[0.6, {"hip": Vector3(-1.5, 0, 12.5), "lean": -0.05, "clean": -0.1, "nod": 0.05, "fl": Vector3(3, -3, 0.5), "fr": Vector3(-4, 3.2, 0), "hl": Vector3(5, -8, 15), "hr": Vector3(5, 8, 15)}],
	[1.0, {}]]

static func wall(u: float) -> Dictionary:
	return along(WALL, u)

## The ordinary walk (figure.py's legs and arms), for the way between it and
## these. dist: as gait.gd pose().
static func walk(dist: float, moving: bool) -> Dictionary:
	if not moving:
		return {}
	var f := cos(dist / 18.0 * TAU)
	return {"hip": Vector3(0, 0, 14.0 + 0.6 * (1.0 - absf(f))), "fl": Vector3(4.0 * f, -3.5, maxf(-f, 0.0)), "fr": Vector3(-4.0 * f, 3.5, maxf(f, 0.0)),
		"hl": Vector3(1.0 - 3.7 * f, -7.5, 11.5), "hr": Vector3(1.0 + 3.7 * f, 7.5, 11.5)}

## The same with left for right.
static func mirror(q: Dictionary) -> Dictionary:
	var out := {}
	for n: String in q:
		var x = q[n]
		if x is Vector3:
			x = Vector3(x.x, -x.y, x.z)
		elif n in ["turn", "tip", "cturn", "ctip", "look", "tl", "tr"]:
			x = -x
		var to := n
		if n.length() == 2:
			to = n[0] + ("r" if n[1] == "l" else "l")
		out[to] = x
	return out

## All but your chest, head and arms turned by a: you go one way and aim another.
## You still lean the way you did.
static func turned(q: Dictionary, a: float) -> Dictionary:
	var out := q.duplicate()
	for n in ["hip", "fl", "fr"]:
		out[n] = (q.get(n, Rig.REST[n]) as Vector3).rotated(Vector3(0, 0, 1), a)
	out["turn"] = float(q.get("turn", 0.0)) + a
	for n in ["tl", "tr"]:
		out[n] = float(q.get(n, 0.0)) + a * 0.4          # rig.gd gives them the rest
	var lean := Vector2(float(q.get("clean", 0.0)), float(q.get("ctip", 0.0))).rotated(a)
	out["clean"] = lean.x
	out["ctip"] = lean.y
	return out
