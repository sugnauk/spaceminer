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
const Heft := preload("res://src/onfoot/heft.gd")

const KICK_T := 0.5              # s, all of it
const KICK_HIT := 0.14           # of it
const KICK_STEP := 0.66          # of it: the boot is on the floor
const JOLT_T := 0.32             # s
const SLAP_T := 0.2              # s

## The right boot, flat, waist high: knee to the chest, then hips and leg thrown
## out while the chest goes back, and all of you comes down after it into a long
## step, so you are already going in. The gun swings clear of the leg,
## as your shoulders go against your hips, and is back on the doorway by then.
const KICK := [
	[0.0, {"hip": Vector3(0, -0.6, 13.4), "clean": 0.1, "cturn": -0.2, "fr": Vector3(-2, 3, 3), "pr": 0.4}],
	[0.07, {"hip": Vector3(-0.5, -2.0, 13.4), "turn": -0.15, "lean": -0.3, "clean": -0.1, "cturn": -0.6, "look": 0.5, "nod": 0.05, "fl": Vector3(-1, -3, 0), "fr": Vector3(7.5, 4.5, 11.5), "pr": -0.6, "kr": 0.35}],
	[0.14, {"hip": Vector3(5.5, -1.8, 12.0), "turn": -0.45, "lean": -0.8, "clean": -0.72, "cturn": -1.15, "look": 0.85, "nod": 0.35, "fl": Vector3(-1.5, -3, 0), "pl": 0.3, "fr": Vector3(23.0, 4.5, 12.0), "pr": -1.5, "kr": 0.1}],
	[0.4, {"hip": Vector3(6.5, -1.6, 11.6), "turn": -0.4, "lean": -0.66, "clean": -0.5, "cturn": -1.05, "look": 0.8, "nod": 0.25, "fl": Vector3(-1.5, -3, 0), "pl": 0.5, "fr": Vector3(23.5, 4.5, 10.0), "pr": -1.35, "kr": 0.1}],
	[0.66, {"hip": Vector3(7.5, 0.2, 10.4), "turn": -0.1, "lean": 0.25, "clean": 0.5, "cturn": -0.2, "look": 0.1, "nod": -0.2, "fl": Vector3(-4, -3, 1.5), "pl": 0.9, "fr": Vector3(13.0, 3.4, 0), "pr": -0.1}],
	[1.0, {"hip": Vector3(1.5, 0, 13.0), "clean": 0.14, "fl": Vector3(-2, -3.4, 0), "fr": Vector3(3.5, 3.4, 0)}]]

## h: how heavy you are (heft.gd). Light kicks high and springs in after it, heavy
## kicks low and comes down like a stamp, wide and nodding past it. When the
## boot lands is the same for all.
static func kick(u: float, h: Dictionary = Heft.MEDIUM) -> Dictionary:
	var q := _kick(u)
	var out := smoothstep(0.05, KICK_HIT, u) * (1.0 - smoothstep(0.4, KICK_STEP, u))      # the leg is out
	var down := smoothstep(0.4, KICK_STEP, u) * (1.0 - smoothstep(KICK_STEP, 1.0, u))      # it comes down
	var more := {"high": float(h.lift) - 1.0, "swing": float(h.swing) - 1.0, "over": float(h.over) - float(Heft.MEDIUM.over), "pound": float(h.pound) - float(Heft.MEDIUM.pound)}
	q = add(q, {"fr": Vector3(0, 0, 14.0 * more.high), "cturn": -0.6 * more.swing, "clean": -0.7 * more.high}, out)
	return add(q, {"hip": Vector3(0, 0, float(h.high) - 1.2 * more.pound), "clean": 1.8 * more.over, "nod": 0.6 * more.over, "fr": Vector3(0, float(h.wide), 0),
		"fl": Vector3(0, -0.7 * float(h.wide), 3.0 * maxf(0.0, more.high) * 5.0), "kr": float(h.knees), "kl": float(h.knees)}, down)

static func _kick(u: float) -> Dictionary:
	for i in range(KICK.size() - 1):
		if u <= float(KICK[i + 1][0]):
			var k := (u - float(KICK[i][0])) / (float(KICK[i + 1][0]) - float(KICK[i][0]))
			k = clampf(k, 0.0, 1.0)
			return Rig.mix(KICK[i][1], KICK[i + 1][1], pow(k, 1.1) if i == 1 else smoothstep(0.0, 1.0, k))       # straight at it: no slowing down before it lands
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

## Your legs met somebody, age s ago: hips checked, shoulder thrown on through, the straight
## leg driven up through them. k: 1, or more in heavy armour. h: how heavy you are
## (heft.gd): light is thrown up off them and settles at once, heavy stays low,
## goes through shoulder first and takes longer to come to rest.
static func jolt(q: Dictionary, age: float, k := 1.0, h: Dictionary = Heft.MEDIUM) -> Dictionary:
	var swing := float(h.swing) - 1.0
	return add(q, {"hip": Vector3(-2.8, 0, 3.0 + 0.9 * (float(h.air) - float(Heft.MEDIUM.air))), "clean": 1.0 + 0.4 * swing, "cturn": 0.72 + 0.4 * swing, "nod": -0.5, "look": -0.4,
		"fl": Vector3(3.5, 0, 8.0 * float(h.lift)), "pl": -0.6, "kr": float(h.knees)}, knock(age, jolt_t(h)) * k)

static func jolt_t(h: Dictionary) -> float:
	return JOLT_T * lerpf(1.0, float(h.settle), 0.5)

## Reloading, u of the way through: the gun stays on them and tips over to show
## its side, dips as the empty one is pulled, is shoved up as the full one goes
## home, and comes level with the bolt. slap: s since a quick one, or under 0.
static func load_up(q: Dictionary, u: float, slap := -1.0) -> Dictionary:
	var over := smoothstep(0.0, 0.12, u) * (1.0 - smoothstep(0.84, 1.0, u))
	var out := add(q, {"ctip": 0.2, "cturn": -0.1, "clean": 0.05, "nod": 0.1, "look": -0.12}, over)
	out = add(out, {"clean": 0.1, "ctip": 0.06}, sin(clampf((u - 0.08) / 0.14, 0.0, 1.0) * PI))
	out = add(out, {"clean": -0.1, "ctip": -0.08}, sin(clampf((u - 0.52) / 0.12, 0.0, 1.0) * PI))
	return add(out, {"clean": -0.2, "ctip": -0.22, "cturn": 0.12}, knock(slap, SLAP_T)) if slap >= 0.0 else out
