extends RefCounted
## What your joints do when you kick a door in, slide into somebody or reload:
## poses for rig.gd (fine voxels and radians, x ahead, y to your right, z up).
## kick() is a whole pose; jolt() and load_up() go on top of whatever pose you
## are in, so your legs carry on with what they were doing.
##
## Each answers on the frame it is asked: the knee is up in 0.03 s, the boot
## lands at KICK_HIT (site_doors.gd KICK_T), and the weight is in what follows,
## where any new move may cut in.

const Rig := preload("res://src/onfoot/rig.gd")

const KICK_T := 0.44             # s, all of it
const KICK_HIT := 0.16           # of it
const JOLT_T := 0.24             # s
const SLAP_T := 0.2              # s

## The right boot, flat, waist high: knee up, hips through, then down into a
## step forward, so you are already going in.
const KICK := [
	[0.0, {"hip": Vector3(0, -0.6, 13.4), "clean": 0.12, "fr": Vector3(-1, 3, 3), "pr": 0.3}],
	[0.07, {"hip": Vector3(-0.8, -1.4, 13.2), "turn": -0.12, "lean": -0.12, "clean": 0.1, "nod": 0.05, "fl": Vector3(-1, -3, 0), "fr": Vector3(5.5, 2.5, 8.5), "pr": -0.5, "kr": 0.3}],
	[0.16, {"hip": Vector3(3.0, -1.4, 13.2), "turn": -0.4, "lean": -0.5, "clean": -0.36, "cturn": 0.14, "nod": 0.12, "fl": Vector3(-1.5, -3, 0), "pl": 0.25, "fr": Vector3(19.0, 1.5, 11.5), "pr": -1.4, "kr": 0.1}],
	[0.3, {"hip": Vector3(4.0, -1.2, 12.6), "turn": -0.34, "lean": -0.36, "clean": -0.2, "cturn": 0.1, "nod": 0.12, "fl": Vector3(-2, -3, 0), "pl": 0.4, "fr": Vector3(19.0, 1.6, 9.5), "pr": -1.2, "kr": 0.1}],
	[0.58, {"hip": Vector3(4.6, 0.2, 11.4), "turn": -0.12, "lean": 0.16, "clean": 0.34, "cturn": 0.05, "nod": 0.0, "fl": Vector3(-5, -3, 1), "pl": 0.8, "fr": Vector3(10.0, 3, 0), "pr": -0.1}],
	[1.0, {"hip": Vector3(1.0, 0, 13.2), "clean": 0.14, "fl": Vector3(-2, -3.4, 0), "fr": Vector3(3, 3.4, 0)}]]

static func kick(u: float) -> Dictionary:
	for i in range(KICK.size() - 1):
		if u <= float(KICK[i + 1][0]):
			var k := (u - float(KICK[i][0])) / (float(KICK[i + 1][0]) - float(KICK[i][0]))
			k = clampf(k, 0.0, 1.0)
			return Rig.mix(KICK[i][1], KICK[i + 1][1], k * k if i == 1 else smoothstep(0.0, 1.0, k))       # the boot is fastest as it lands
	return Rig.mix(KICK[-1][1], {}, 1.0)

## Up at once, over by one small bounce, then still.
static func knock(age: float, whole: float) -> float:
	if age < 0.0 or age >= whole:
		return 0.0
	var u := age / whole
	return minf(1.0, u * 8.0) * (1.0 - u) * (1.0 - u) * cos(u * PI * 1.5)

static func add(q: Dictionary, more: Dictionary, k: float) -> Dictionary:
	var out := q.duplicate()
	for n in more:
		out[n] = out.get(n, Rig.REST[n]) + more[n] * k
	return out

## Your legs met somebody, age s ago: hips checked, chest thrown on, the straight
## leg driven up through them. k: 1, or more in heavy armour.
static func jolt(q: Dictionary, age: float, k := 1.0) -> Dictionary:
	return add(q, {"hip": Vector3(-1.6, 0, 0.8), "clean": 0.34, "cturn": 0.16, "nod": -0.12, "fl": Vector3(1.6, 0, 3.4), "pl": -0.25}, knock(age, JOLT_T) * k)

## Reloading, u of the way through: the gun stays on them and tips over to show
## its side, dips as the empty one is pulled, is shoved up as the full one goes
## home, and comes level with the bolt. slap: s since a quick one, or under 0.
static func load_up(q: Dictionary, u: float, slap := -1.0) -> Dictionary:
	var over := smoothstep(0.0, 0.12, u) * (1.0 - smoothstep(0.84, 1.0, u))
	var out := add(q, {"ctip": 0.2, "cturn": -0.1, "clean": 0.05, "nod": 0.1, "look": -0.12}, over)
	out = add(out, {"clean": 0.1, "ctip": 0.06}, sin(clampf((u - 0.08) / 0.14, 0.0, 1.0) * PI))
	out = add(out, {"clean": -0.1, "ctip": -0.08}, sin(clampf((u - 0.52) / 0.12, 0.0, 1.0) * PI))
	return add(out, {"clean": -0.2, "ctip": -0.22, "cturn": 0.12}, knock(slap, SLAP_T)) if slap >= 0.0 else out
