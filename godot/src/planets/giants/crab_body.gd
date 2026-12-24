extends RefCounted
## The Volcano crab's body: a broad shell on eight walking legs, two claws that
## don't match, eyes on stalks, and a small volcano on its back whose five
## slabs hinge open like a flower over the molten back beneath. Every part is
## turned live (art/limbs.gd). giants/volcano_crab.gd says where its feet
## stand and what its claws do; this only puts the parts there. Models:
## art/voxel/pipeline/giant_crab.py.
##
## The body's own space is in the models' voxels from the middle of its shell,
## at the height of the shell's rim: x its front, y its right, z up. World
## positions are (x, y, height), world units.

const Limbs := preload("res://src/art/limbs.gd")
const N := "vx_gb_crab_"
const VOX := 1.26                 # world units to a voxel of it
const BIG := VOX / 1.5            # which is this much of what a model is drawn at
const TH := 84.0                  # joint to joint: thigh, shin, toe
const SH := 74.0
const TO := 62.0
const STAND := 50.0               # how high the rim of its shell stands
const LEGS := 8
## Where each leg hangs from: front right, front left, and so on to the rear.
const HIPS := [Vector3(14, 58, -5), Vector3(14, -58, -5), Vector3(-7, 60, -5), Vector3(-7, -60, -5), Vector3(-27, 53, -5), Vector3(-27, -53, -5), Vector3(-44, 38, -5), Vector3(-44, -38, -5)]
## How each leg grew.
const GROW := [1.0, 0.97, 1.08, 1.05, 1.03, 1.08, 0.90, 0.93]
## Where each foot belongs, from under its middle.
const HOME := [Vector2(66, 176), Vector2(58, -182), Vector2(8, 200), Vector2(0, -194), Vector2(-56, 186), Vector2(-62, -192), Vector2(-112, 132), Vector2(-106, -140)]
const SHOULDER := Vector3(36, 50, -3)
const ARM := 74.0
const WRIST := 30.0
const PALM := 62.0
const CLAW := [1.12, 1.0]         # its right, the crusher; its left, the cutter
const FINGER := [Vector2(54, 19), Vector2(56, 13)]       # the hinge of the finger that moves
const REACH := [116.0, 132.0]     # from the wrist to a claw's points
## The rim of the shell: half its breadth at places from rear to front.
const RIM_X := [-66.0, -58.0, -40.0, -18.0, 4.0, 22.0, 36.0, 47.0, 55.0, 59.0]
const RIM_Y := [20.0, 40.0, 62.0, 82.0, 95.0, 98.0, 90.0, 72.0, 44.0, 6.0]
## The volcano: where it stands, its size, each slab's way and how its foot lies.
const CONE := Vector3(-8, 0, 12)
const CONE_K := 0.98
const PET := [0.15, 1.50, 2.76, 4.02, 5.22]
const RAD := 60.0
const EYE := Vector3(52, 17, 9)

## The body's axes: yaw in the ground, nose up by pitch, over to its right by roll.
static func axes(yaw: float, pitch := 0.0, roll := 0.0) -> Basis:
	var x := Vector3(cos(yaw) * cos(pitch), sin(yaw) * cos(pitch), sin(pitch))
	var y := Vector3(-sin(yaw), cos(yaw), 0)
	var z := x.cross(y)
	return Basis(x, y * cos(roll) - z * sin(roll), z * cos(roll) + y * sin(roll))

## A point of its body in the world.
static func point(o: Dictionary, q: Vector3) -> Vector3:
	return (o.at as Vector3) + (o.way as Basis) * q * VOX

## Where a foot belongs under a body at p that faces yaw.
static func home(p: Vector2, yaw: float, i: int, wide := 1.0) -> Vector2:
	return p + (HOME[i] as Vector2).rotated(yaw) * VOX * wide

## Half the shell's breadth at x along it.
static func rim(x: float) -> float:
	if x <= RIM_X[0] or x >= RIM_X[9]:
		return 0.0
	for i in range(1, 10):
		if x < RIM_X[i]:
			return lerpf(RIM_Y[i - 1], RIM_Y[i], (x - RIM_X[i - 1]) / (RIM_X[i] - RIM_X[i - 1]))
	return 0.0

## The middle joint of two lengths between a and c, bowed toward `bow`.
## Returns [joint, end]: the end comes along when it is out of reach.
static func two(a: Vector3, c: Vector3, l1: float, l2: float, bow: Vector3) -> Array:
	var d := c - a
	var top := (l1 + l2) * 0.995
	if d.length() > top:
		d = d.normalized() * top
		c = a + d
	var l := maxf(d.length(), absf(l1 - l2) * 1.02 + 0.1)
	var x := d.normalized()
	var u := (l1 * l1 - l2 * l2 + l * l) / (2.0 * l)
	var b := bow - x * bow.dot(x)
	b /= maxf(b.length(), 0.3)
	return [a + x * u + b * sqrt(maxf(l1 * l1 - u * u, 0.0)), c]

## A leg from hip to point: [hip, knee, ankle, point].
static func bones(o: Dictionary, i: int) -> Array:
	var a := point(o, HIPS[i])
	var f: Vector3 = o.feet[i]
	var way: Basis = o.way
	var side := way.y * (1.0 if i % 2 == 0 else -1.0)
	var out := Vector3(f.x - a.x, f.y - a.y, 0)
	out = out.normalized() if out.length() > 12.0 else Vector3(side.x, side.y, 0).normalized()
	var g: float = GROW[i] * VOX
	var lean: Vector3 = o.lean[i] if o.has("lean") else Vector3.ZERO
	var up := (Vector3(0, 0, 1) - out * 0.42) if lean == Vector3.ZERO else lean
	var c := f + up.normalized() * TO * g
	var q := two(a, c, TH * g, SH * g, Vector3(0, 0, 1) + out * 0.35 + side * 0.15)
	if o.has("knees"):                                     # where knee_step() has its thigh by now
		var e: Vector3 = q[1]
		var x := (e - a).normalized()
		var u: float = (q[0] - a).dot(x)
		var r: float = (q[0] - a - x * u).length()
		var s: Vector3 = o.knees[i]
		var b := s - x * s.dot(x)
		if b.length() > 0.02:
			q[0] = a + x * u + b.normalized() * r
	return [a, q[0], q[1], f + (q[1] as Vector3) - c]

## Turns every thigh toward where it should be, no faster than `most` radians:
## when hip and foot swap sides, the knee goes round instead of jumping.
static func knee_step(o: Dictionary, was: Array, most: float) -> Array:
	var out: Array = []
	o.erase("knees")
	for i in range(LEGS):
		var b := bones(o, i)
		var to: Vector3 = ((b[1] as Vector3) - (b[0] as Vector3)).normalized()
		if i < was.size():
			var from: Vector3 = was[i]
			var ang := from.angle_to(to)
			if ang > most:
				var ax := from.cross(to)
				if ax.length() < 0.05:                       # straight across: over the top
					ax = from.cross(Vector3(0, 0, 1) + from * 0.1)
				to = from.rotated(ax.normalized(), most) if ax.length() > 0.001 else to
		out.append(to)
	return out

## A claw from shoulder to palm: [shoulder, elbow, wrist, axes of the hand].
## o.claw[i]: [where its wrist is, in the body's space; the way the hand
## points, in the body's space; how far it is turned over; how open 0..1]
static func claw_bones(o: Dictionary, i: int) -> Array:
	var s := 1.0 if i == 0 else -1.0
	var c: Array = o.claw[i]
	var way: Basis = o.way
	var a := point(o, Vector3(SHOULDER.x, SHOULDER.y * s, SHOULDER.z))
	var h := point(o, c[0])
	var k: float = CLAW[i] * VOX
	var q := two(a, h, ARM * k, WRIST * k, way * Vector3(0.12, 0.9 * s, 0.75))
	var d: Vector3 = way * (c[1] as Vector3).normalized()
	var b := Limbs.aim(d, way.z) * Basis(Vector3(1, 0, 0), float(c[2]) * s)
	return [a, q[0], q[1], b]

## What a claw must hold (o.claw) for its points to be at `tip`, in the world,
## and the hand to lie along d.
static func reach_to(at: Vector3, way: Basis, i: int, tip: Vector3, d: Vector3, roll: float, open: float) -> Array:
	var inv := way.inverse()
	var x := d.normalized()
	return [inv * (tip - x * REACH[i] * CLAW[i] * VOX * 0.93 - at) / VOX, inv * x, roll, open]

## Its face between its claws, for the wall.
static func bust(v, p: Vector3, k: float, order: float, flash := 0.0):
	var w := Limbs.aim(Vector3(0.14, 0.9, 0.12).normalized(), Vector3(0, -0.2, 1))
	var put := func(n: int, what: String, q: Vector3, b: Basis, pivot: Vector3, s := 1.0):
		v.put_limb(N + what, p + w * q * VOX * k, b, pivot, s * BIG * k, flash, order + n * 0.001)
	put.call(1, "face", Vector3(0, 0, 0), w, Vector3(0, 0, 24), 1.25)
	for s: float in [1.0, -1.0]:
		var i := 0 if s > 0.0 else 1
		var b := w * Basis(Vector3(1, 0, 0), -s * 0.35)
		put.call(3, "plate", Vector3(23, 13.0 * s, 5), Basis(b.x, b.y * -s, b.z), Vector3(-8, 0, 36), 1.2)
		var e := Limbs.aim(w * Vector3(0.8, 0.3 * s, 0.45), w.z)
		put.call(4, "stalk", Vector3(5, 19.0 * s, 20), Basis(e.x, e.y * -s, e.z), Vector3(-17, 0, 13), 1.4)
		var h := Limbs.aim(w * Vector3(0.55, -0.50 * s, 0.66), Vector3(0, -0.2, 1)) * Basis(Vector3(1, 0, 0), 0.6 * s)
		var hb := Basis(h.x, h.y * -s, h.z)
		var fa: Vector3 = Vector3(16, 66.0 * s, -26) + w.inverse() * (h.x * FINGER[i].x + h.y * -s * FINGER[i].y) * 0.52
		put.call(5, "finger_%d" % i, fa, hb * Basis(Vector3(0, 0, 1), -0.3), Vector3([-40, -46][i], 0, [22, 18][i]), 0.52)
		put.call(6, "hand_%d" % i, Vector3(16, 66.0 * s, -26), hb, Vector3([-62, -68][i], 0, [30, 25][i]), 0.52)

## Where the points of a claw are.
static func claw_tip(o: Dictionary, i: int) -> Vector3:
	var b := claw_bones(o, i)
	return (b[2] as Vector3) + (b[3] as Basis).x * REACH[i] * CLAW[i] * VOX * 0.93

## The middle of its open back.
static func core_at(o: Dictionary) -> Vector3:
	return point(o, CONE + Vector3(0, 0, 26))

static func crater(o: Dictionary) -> Vector3:
	return point(o, CONE + Vector3(0, 0, 64.0 * CONE_K))

## Draws it. o:
##   at       Vector3: the middle of its shell at the rim; way: axes()
##   feet     [Vector3 x 8]: the point of each leg; lean: see bones()
##   claw     [2]: see claw_bones()
##   petal    [float x 5]: how far each slab of the volcano is open, radians
##   core     0..1: how bright its back is
##   mouth    0..1: its mouth plates apart; eyes: [Vector2 x 2] yaw and pitch of each; shut
##   lost     {"c0": claw cracked, "p0".."p4": slab gone}
##   tuck     it lies in the lava: no legs, no claws
##   flash, heat {"c0": 0..1}; ground (Callable); order
static func draw(v, o: Dictionary):
	var eye := Vector3(0, v.view_tan, 1).normalized()
	var way: Basis = o.way
	var lost: Dictionary = o.get("lost", {})
	var heat: Dictionary = o.get("heat", {})
	var fl: float = o.get("flash", 0.0)
	var low: Callable = o.ground
	var mid := float(o.order)
	var put := func(what: String, p: Vector3, b: Basis, pivot: Vector3, ord: float, s := 1.0, hot := 0.0, upto := INF):
		v.put_limb(N + what, p, b, pivot, s * BIG, maxf(fl, hot), ord, low.call(Vector2(p.x, p.y)), upto)
	if not o.get("tuck", false):                           # all of that is under the lava
		put.call("belly", point(o, Vector3(-2, 0, -12)), way, Vector3(0, 0, 22), mid - 0.6)
		for i in range(LEGS):
			_leg(put, v, o, i, mid)
		for i in range(2):
			_claw(put, v, o, i, mid, lost.has("c%d" % i), heat.get("c%d" % i, 0.0))
	if not (o.get("tuck", false) and o.get("shut", false)):
		_face(put, o, eye, mid)
	put.call("shell", point(o, Vector3.ZERO), way, Vector3(0, 0, 24), mid)
	_volcano(put, v, o, lost, heat, mid)

static func _leg(put: Callable, v, o: Dictionary, i: int, mid: float):
	var q := bones(o, i)
	var side: float = 1.0 if i % 2 == 0 else -1.0
	var t: Vector3 = q[1] - q[0]
	var s: Vector3 = q[2] - q[1]
	var f: Vector3 = q[3] - q[2]
	var out: Vector3 = (o.way as Basis) * Vector3(HIPS[i].x * 0.4, HIPS[i].y, 0).normalized()      # away from the body, wherever its foot is: the hide stays underneath
	var k: float = GROW[i]
	var tw := Limbs.aim(-t, Vector3(0, 0, 1) + out * 0.3)
	var tb := Basis(tw.x, tw.y * side, tw.z)
	var gy: float = (q[3] as Vector3).y
	var near: bool = v.near(q[1]) > v.near(o.at)
	put.call("thigh_%d" % (i / 2 % 2), q[0], tb, Vector3(42, 0, 22), mid - 0.4, k)
	if near:                                               # what has come out from under the rim lies over the shell
		put.call("thigh_%d" % (i / 2 % 2), q[0], tb, Vector3(42, 0, 22), mid + 0.5 + 0.001 * i, k, 0.0, 42.0 - out_at(o, q[0], q[1]) * TH)
	var over := maxf(gy, mid + 0.6) if near else minf(gy, mid - 0.5)
	var back := out + Vector3(0, 0, 0.7)
	var sw := Limbs.aim(s, back)
	var fw := Limbs.aim(f, back)
	put.call("toe_%d" % ((i + 1) / 2 % 2), q[2], Basis(fw.x, fw.y * side, fw.z), Vector3(-34, 0, 22), over, k)
	put.call("shin_%d" % (i / 2 % 2), q[1], Basis(sw.x, sw.y * side, sw.z), Vector3(-40, 0, 22), over + 0.02, k)

## How far along a length from a to b it leaves the shell's shadow, 0..1.
static func out_at(o: Dictionary, a: Vector3, b: Vector3) -> float:
	var inv := (o.way as Basis).inverse()
	for j in range(1, 13):
		var p := inv * (a.lerp(b, j / 12.0) - (o.at as Vector3)) / VOX
		if absf(p.y) > rim(p.x) - 5.0:
			return (j - 0.5) / 12.0
	return 1.0

static func _claw(put: Callable, v, o: Dictionary, i: int, mid: float, cracked: bool, hot: float):
	var q := claw_bones(o, i)
	var side: float = 1.0 if i == 0 else -1.0
	var k: float = CLAW[i]
	var t: Vector3 = q[1] - q[0]
	var w: Vector3 = q[2] - q[1]
	var b: Basis = q[3]
	var up: Vector3 = (o.way as Basis).z
	var tw := Limbs.aim(-t, up)
	var tb := Basis(tw.x, tw.y * side, tw.z)
	var near: bool = v.near(q[2]) > v.near(o.at)
	var ord := maxf(mid + 1.0, (q[2] as Vector3).y) if near else minf(mid - 0.45, (q[2] as Vector3).y)
	put.call("arm", q[0], tb, Vector3(40, 0, 23), mid - 0.42, k)
	if near:
		put.call("arm", q[0], tb, Vector3(40, 0, 23), mid + 0.7, k, 0.0, 40.0 - out_at(o, q[0], q[1]) * ARM)
	var ww := Limbs.aim(w, up)
	var hb := Basis(b.x, b.y * -side, b.z)                 # drawn for its left
	var open: float = (o.claw[i] as Array)[3]
	var fb := hb * Basis(Vector3(0, 0, 1), 0.10 - 0.85 * open)
	var fa: Vector3 = (q[2] as Vector3) + (b.x * FINGER[i].x + b.y * -side * FINGER[i].y) * k * VOX
	put.call("finger_%d" % i, fa, fb, Vector3([-40, -46][i], 0, [22, 18][i]), ord, k, hot)
	put.call("hand_%d" % i + ("_x" if cracked else ""), q[2], hb, Vector3([-62, -68][i], 0, [30, 25][i]), ord + 0.02, k, hot)
	put.call("wrist", q[1], Basis(ww.x, ww.y * -side, ww.z), Vector3(-16, 0, 26), ord + 0.04 if (q[1] as Vector3).z > (q[2] as Vector3).z else ord - 0.02, k)

static func _face(put: Callable, o: Dictionary, eye: Vector3, mid: float):
	var way: Basis = o.way
	var toward: bool = way.x.dot(eye) > -0.2
	var ord := mid - 0.3
	var a := point(o, Vector3(48, 0, -9))
	put.call("face", a, way, Vector3(0, 0, 24), ord)
	var m: float = o.get("mouth", 0.0)
	for s: float in [1.0, -1.0]:
		var b := way * Basis(Vector3(1, 0, 0), -s * (0.10 + 0.75 * m)) * Basis(Vector3(0, 1, 0), -0.25 * m)
		put.call("plate", a + way * Vector3(19, 11.0 * s, 4) * VOX, Basis(b.x, b.y * -s, b.z), Vector3(-8, 0, 36), ord + (0.05 if toward else -0.05))
		var e: Vector2 = (o.eyes[0 if s > 0.0 else 1]) if o.has("eyes") else Vector2.ZERO
		var d := way * Vector3(cos(e.x + 0.30 * s) * cos(e.y + 0.5), sin(e.x + 0.30 * s) * cos(e.y + 0.5), sin(e.y + 0.5))
		var w := Limbs.aim(d, way.z)
		put.call("stalk_s" if o.get("shut", false) else "stalk", point(o, Vector3(EYE.x, EYE.y * s, EYE.z)), Basis(w.x, w.y * -s, w.z), Vector3(-17, 0, 13), mid + 0.3 if toward else mid - 0.35, 1.15)

static func _volcano(put: Callable, v, o: Dictionary, lost: Dictionary, heat: Dictionary, mid: float):
	var way: Basis = o.way
	var c := point(o, CONE)
	var pet: Array = o.get("petal", [0, 0, 0, 0, 0])
	var far := 0.0
	var list: Array = []
	for i in range(5):
		var b := way * Basis(Vector3(0, 0, 1), -PET[i])
		var p := c + b.x * RAD * CONE_K * VOX
		list.append([v.near(p) - v.near(c), i, p, b * Basis(Vector3(0, 1, 0), float(pet[i]))])
	list.sort_custom(func(a, b): return a[0] < b[0])
	for q in list:
		var i: int = q[1]
		var ord: float = mid + 0.10 + 0.01 * list.find(q) + (0.1 if q[0] > 0.0 else 0.0)
		put.call("cone_%d" % i + ("_x" if lost.has("p%d" % i) else ""), q[2], q[3], Vector3(RAD - 34.0, 0, 0), ord, CONE_K, heat.get("p%d" % i, 0.0))
	put.call("core" if o.get("core", 0.3) > 0.06 else "core_x", c, way, Vector3(0, 0, 0), mid + 0.17, 0.92 * CONE_K, heat.get("core", 0.0))
	var hot: float = o.get("core", 0.3)
	if hot < 0.05:
		return
	var l := crater(o)
	v.add_light(Vector2(l.x, l.y - l.z * v.view_tan), 14.0, 120.0 + 160.0 * hot, Color(1.0, 0.50, 0.14), 0.35 + 0.6 * hot)
