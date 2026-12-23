extends RefCounted
## The Stiltwalker's body: a waist that hangs from six legs as long as trees, a
## back of seven plates behind it, and a mask of bone with two great jaws in
## front, every part turned live (art/limbs.gd). giants/stiltwalker.gd says
## where its feet stand and what its head does; this only puts the parts
## there. Models: art/voxel/pipeline/giant_stilt.py.
##
## The body's own space is in the models' voxels from the middle of its waist:
## x its front, y its right, z up. World positions are (x, y, height), world
## units.

const Limbs := preload("res://src/art/limbs.gd")
const N := "vx_gb_stilt_"
const VOX := 1.5
const TH := 72.0                  # joint to joint: thigh, shank, foot, and a front foot
const SH := 113.0
const FT := 70.0
const SP := 80.0
const STAND := 122.0              # how high its waist hangs when it stands
## Where each leg hangs from: front right, front left, middle, rear.
const HIPS := [Vector3(30, 18, 2), Vector3(30, -18, 2), Vector3(4, 22, 2), Vector3(4, -22, 2), Vector3(-22, 19, 2), Vector3(-22, -19, 2)]
## Where each foot belongs, from under its waist.
const HOME := [Vector2(116, 78), Vector2(116, -78), Vector2(8, 138), Vector2(8, -138), Vector2(-112, 92), Vector2(-112, -92)]
const SEGS := 7
const GAP := 18.5                 # from one plate of its back to the next
const NECK := Vector3(38, 0, 1)
const HEAD_X := 18.0              # from the joint of the head to its middle
const JAW := Vector3(33, 21, -11)  # the hinge of its right jaw, from the head's joint
const HORN := Vector3(9, 15, 12)
## The crown it wears asleep: [x, y, up, size, turn].
const CROWN := [[0, 0, 62, 1.5, 0.3], [44, 20, 46, 1.35, 1.2], [38, -34, 44, 1.3, 2.4], [-6, 52, 42, 1.35, 4.0], [-10, -56, 44, 1.3, 5.2], [-50, 26, 44, 1.35, 0.9], [-46, -30, 48, 1.4, 3.3],
	[70, -4, 26, 1.05, 2.0], [52, 52, 24, 1.1, 5.6], [48, -60, 24, 1.05, 0.2], [2, 82, 22, 1.1, 1.8], [-2, -86, 22, 1.1, 3.0], [-54, 62, 22, 1.1, 4.4], [-56, -62, 24, 1.05, 0.7], [-82, 2, 24, 1.15, 2.7], [22, 8, 78, 1.1, 5.0], [-24, -8, 76, 1.15, 1.5]]

## The body's axes: yaw in the ground, nose up by pitch, over to its right by roll.
static func axes(yaw: float, pitch := 0.0, roll := 0.0) -> Basis:
	var x := Vector3(cos(yaw) * cos(pitch), sin(yaw) * cos(pitch), sin(pitch))
	var y := Vector3(-sin(yaw), cos(yaw), 0)
	var z := x.cross(y)
	return Basis(x, y * cos(roll) - z * sin(roll), z * cos(roll) + y * sin(roll))

## A point of its body in the world.
static func point(o: Dictionary, q: Vector3) -> Vector3:
	return (o.at as Vector3) + (o.way as Basis) * q * VOX

## How long the last length of a leg is.
static func foot_len(i: int) -> float:
	return (SP if i < 2 else FT) * VOX

## A leg from hip to point: [hip, knee, ankle, point]. lean: which way the
## ankle is from the point, or zero for the way a standing leg has it.
static func bones(o: Dictionary, i: int) -> Array:
	var a := point(o, HIPS[i])
	var f: Vector3 = o.feet[i]
	var way: Basis = o.way
	var out := Vector3(f.x - a.x, f.y - a.y, 0)
	var side := way.y * (1.0 if i % 2 == 0 else -1.0)
	out = out.normalized() if out.length() > 12.0 else Vector3(side.x, side.y, 0).normalized()
	var lean: Vector3 = o.lean[i] if o.has("lean") else Vector3.ZERO
	var up := (Vector3(0, 0, 1) - out * 0.20) if lean == Vector3.ZERO else lean
	var c := f + up.normalized() * foot_len(i)
	var d := c - a
	var top := (TH + SH) * VOX * 0.995
	if d.length() > top:                                   # out of its reach: the whole leg comes along
		var back := d - d.normalized() * top
		c -= back
		f -= back
		d = c - a
	var l := maxf(d.length(), (SH - TH) * VOX * 1.02)
	var x := d.normalized()
	var u := (pow(TH * VOX, 2.0) - pow(SH * VOX, 2.0) + l * l) / (2.0 * l)
	var bow := Vector3(0, 0, 1) + out * 0.35 + side * 0.25       # its knees are above its back
	bow = (bow - x * bow.dot(x)).normalized()
	var k := a + x * u + bow * sqrt(maxf(pow(TH * VOX, 2.0) - u * u, 0.0))
	var tuck: float = o.get("tuck", 0.0)                    # drawn together, its thighs stand straight up
	if tuck > 0.0:
		k = a + (k - a).slerp(Vector3(0, 0, TH * VOX) + out * 9.0, tuck).normalized() * TH * VOX
	return [a, k, c, f]

## The curve of its back: [[where, axes], ...], its front end first.
static func back(o: Dictionary) -> Array:
	var out: Array = []
	var way: Basis = o.way
	var up: float = o.get("back_up", 0.30)
	var curl: float = o.get("back_curl", 0.13)
	var side: float = o.get("back_side", 0.0)
	var br: float = o.get("breath", 0.0)
	var p := point(o, Vector3(-20, 0, 5))
	var w := way * Basis(Vector3(0, 1, 0), up)              # its tail end rises, and then hangs
	for k in range(SEGS):
		out.append([p, w])
		w = w * Basis(Vector3(0, 1, 0), -curl) * Basis(Vector3(0, 0, 1), side)
		p -= w.x * (GAP + br * 1.1) * VOX * (0.82 if k == SEGS - 2 else 1.0)
	return out

## The head's axes: along look, over to its right by roll.
static func head_way(o: Dictionary) -> Basis:
	var look: Vector3 = (o.look as Vector3).normalized()
	return Limbs.aim(look, Vector3(0, 0, 1) - Vector3(look.x, look.y, 0) * 0.2) * Basis(Vector3(1, 0, 0), float(o.get("roll", 0.0)))

## A point of the head in the world: x 0 at its joint, 54 the front of the mask.
static func head_at(o: Dictionary, q: Vector3) -> Vector3:
	return (o.head as Vector3) + head_way(o) * q * VOX

## Where the hooks of its jaws meet.
static func bite_at(o: Dictionary) -> Vector3:
	return head_at(o, Vector3(104, 0, -24))

## Draws it. o:
##   at       Vector3: the middle of its waist; way: axes()
##   feet     [Vector3 x 6]: the point of each leg; lean [Vector3 x 6]: see bones()
##   turn     [float x 6]: how its toes lie; toes [bool x 6]: spread on the ground
##   sunk     [float x 6]: how deep each point is in it, voxels
##   head     Vector3: the skull's joint; look, roll; open: the jaws 0..1; shut: eyes shut
##   back_up, back_curl, back_side, breath: its back
##   tuck     0..1: legs drawn together, thighs straight up
##   crown    0..1 of the leaves it sleeps under; hang [Vector2]: how what hangs off it swings
##   lost     {"l0".."l5", "jaws", "antlers", "mask": true}
##   flash, heat {"l0": 0..1}: joints that flash alone; ground (Callable)
##   order    where the body sorts among what stands on the ground
static func draw(v, o: Dictionary):
	var eye := Vector3(0, v.view_tan, 1).normalized()
	var way: Basis = o.way
	var lost: Dictionary = o.get("lost", {})
	var fl: float = o.get("flash", 0.0)
	var low: Callable = o.ground
	var mid := float(o.order)
	var put := func(what: String, p: Vector3, b: Basis, pivot: Vector3, ord: float, s := 1.0, hot := 0.0, deep := 0.0, upto := INF):
		v.put_limb(N + what, p, b, pivot, s, maxf(fl, hot), ord, low.call(Vector2(p.x, p.y)) - deep, upto)
	# its back, the end first: each plate lies over the one behind it
	var bk := back(o)
	for k in range(SEGS):
		# seen from behind the last is on top, cut off where the one before laps over it
		var away: bool = (bk[k][1] as Basis).x.dot(eye) < -0.05
		put.call("seg_%d" % k, bk[k][0], bk[k][1], Vector3(0, 0, 20), mid + (0.1 + 0.05 * k if away else -0.1 - 0.05 * k), 1.0, 0.0, 0.0, 1.0 if away and k > 0 else INF)
	put.call("waist", point(o, Vector3.ZERO), way, Vector3(0, 0, 19), mid)
	for i in range(6):
		_leg(put, v, o, i, lost.has("l%d" % i), mid)
	_front(put, v, o, eye, mid)
	var cr: float = o.get("crown", 0.0)
	if cr > 0.0:
		for i in range(CROWN.size()):
			var q: Array = CROWN[i]
			var s := 1.18 * float(q[3]) * clampf(cr * 1.6 - 0.6 * (i % 5) / 5.0, 0.0, 1.0)
			if s > 0.05:
				var p := (o.at as Vector3) + Vector3(q[0], q[1], q[2] + 46) * VOX
				put.call("leaf_%d" % (i % 3), p, Basis(Vector3(0, 0, 1), q[4]) * Basis(Vector3(1, 0, 0), 0.05 * sin(float(o.get("sway", 0.0)) + i)), Vector3(0, 0, 20), mid + 60.0 + v.near(p) * 0.01, s)

static func _leg(put: Callable, v, o: Dictionary, i: int, gone: bool, mid: float):
	var q := bones(o, i)
	var way: Basis = o.way
	var side: float = 1.0 if i % 2 == 0 else -1.0
	var near: float = (q[0] as Vector3).y - (o.at as Vector3).y      # this side of its body, or the far one
	var hi := mid + signf(near) * (0.6 + 0.01 * absf(near))
	var gy: float = (q[3] as Vector3).y                    # what is low sorts by where it stands
	var t: Vector3 = q[1] - q[0]
	var s: Vector3 = q[2] - q[1]
	var f: Vector3 = q[3] - q[2]
	var out := Vector3(t.x, t.y, 0).normalized()
	var tw := Limbs.aim(t, Vector3(0, 0, 1) - out * 0.3)
	put.call("thigh", q[0], Basis(tw.x, tw.y * side, tw.z), Vector3(-36, 0, 17), hi)
	var cw := (Vector3(0, 0, 1) + out * 0.45).normalized()       # the knee looks up and out
	var cx := (-out - cw * (-out).dot(cw)).normalized()
	var over := maxf(hi, gy) + 0.06
	if gone:
		put.call("stump", q[1], Limbs.aim(s, out), Vector3(-24, 0, 15), hi + 0.02)
		put.call("cap", q[1], Basis(cx, cw.cross(cx), cw), Vector3(0, 0, 20), hi + 0.04)
	else:
		var sw := Limbs.aim(s, out)
		var fw := Limbs.aim(f, out + Vector3(0, 0, 0.2))
		var kn := "l%d" % i
		var hot: float = (o.get("heat", {}) as Dictionary).get(kn, 0.0)
		var deep: float = float(o.sunk[i]) * VOX if o.has("sunk") else 0.0
		var ends: float = low_z(o, q[3])
		put.call("shank", q[1], Basis(sw.x, sw.y * side, sw.z), Vector3(-56.5, 0, 15), gy)
		put.call("spear" if i < 2 else "foot", q[2], fw, Vector3(-40, 0, 13), gy + 0.02)
		put.call("knot", q[2], fw, Vector3(0, 0, 18), gy + 0.04, 1.0 + 0.10 * hot, hot)
		if i > 1:
			if bool(o.toes[i]) if o.has("toes") else (q[3] as Vector3).z - ends < 9.0:
				put.call("toes", Vector3(q[3].x, q[3].y, ends - deep * 0.5), Basis(Vector3(0, 0, 1), float(o.turn[i]) + i * 1.7), Vector3.ZERO, gy + 0.03)
			else:
				put.call("toes_f", q[3], fw, Vector3(0, 0, 13), gy + 0.03)
		put.call("cap", q[1], Basis(cx, cw.cross(cx), cw), Vector3(0, 0, 20), over)
	# what hangs from its thigh, always straight down but for the swing of it
	if i > 1 or bool(o.get("vines", true)):
		var sg: Vector2 = o.hang[i] if o.has("hang") else Vector2.ZERO
		var p: Vector3 = (q[0] as Vector3).lerp(q[1], 0.45 + 0.09 * (i % 3)) - Vector3(0, 0, 8.0 * VOX)
		put.call("vine_%d" % (i % 2), p, Limbs.aim(Vector3(sg.x, sg.y, -1.0), out), Vector3(-30, 0, 6), hi - 0.02)

static func low_z(o: Dictionary, p: Vector3) -> float:
	return o.ground.call(Vector2(p.x, p.y))

static func _front(put: Callable, v, o: Dictionary, eye: Vector3, mid: float):
	var hd: Vector3 = o.head
	var a := point(o, NECK)
	var w := head_way(o)
	var toward: bool = w.x.dot(eye) > -0.25 and hd.y > (o.at as Vector3).y - 10.0
	var ord := maxf(mid + 0.8, hd.y) if toward else minf(mid - 0.8, hd.y)
	var d := hd - a
	var n := maxi(1, int(ceilf(d.length() / (15.0 * VOX))))
	for k in range(n):
		var at := a.lerp(hd, (k + 0.35) / n)
		put.call("neck", at, Limbs.aim((d if d.length() > 6.0 else w.x) + w.x * 12.0, Vector3(0, 0, 1)), Vector3(0, 0, 17), ord - 0.3 + k * 0.02, 1.0 - 0.04 * k)
	head(func(what, p, b, pivot, z, s): put.call(what, p, b, pivot, ord + z, s), hd, w, o, eye)
	var gl := head_at(o, Vector3(52, 0, 6))
	if not bool(o.get("shut", false)):
		v.add_light(Vector2(gl.x, gl.y - gl.z * v.view_tan), 14.0, 95.0, Color(1.0, 0.72, 0.25), 0.55)

## The head by itself, for the body and for a wall. put: (model, place, axes,
## pivot, order, size). q: open, shut, lost, gape [right, left] for jaws that
## do not match.
static func head(put: Callable, hd: Vector3, w: Basis, q: Dictionary, eye: Vector3, k := 1.0):
	var lost: Dictionary = q.get("lost", {})
	var u := VOX * k
	var open: float = q.get("open", 0.0)
	var gape: Array = q.get("gape", [0.0, 0.0])
	var under: bool = w.z.dot(eye) < 0.0
	put.call("head" + ("_" if lost.has("mask") or bool(q.get("shut", false)) else "") + ("x" if lost.has("mask") else "") + ("s" if bool(q.get("shut", false)) else ""), hd, w, Vector3(-HEAD_X, 0, 20), 0.2, k)
	for s: float in [1.0, -1.0]:
		var i := 0 if s > 0.0 else 1
		var j := w * Basis(Vector3(0, 0, 1), s * (0.42 * open + 0.42 * float(gape[i]) - 0.10)) * Basis(Vector3(0, 1, 0), 0.10 + 0.12 * open)
		put.call("jaw_x" if lost.has("jaws") else "jaw", hd + w * Vector3(JAW.x, JAW.y * s, JAW.z) * u, Basis(j.x, j.y * -s, j.z), Vector3(-38, 12, 25), 0.3 if under else 0.12, k)
		var side: float = (w.y * s).dot(eye)
		put.call("antler_%d" % i + ("_x" if lost.has("antlers") else ""), hd + w * Vector3(HORN.x, HORN.y * s, HORN.z) * u, Basis(w.x, w.y * -s, w.z), Vector3(9, 24, 6), 0.25 if side > -0.25 else 0.1, k * 1.15)

## Where a foot belongs under a body at p that faces yaw.
static func home(p: Vector2, yaw: float, i: int, wide := 1.0) -> Vector2:
	return p + (HOME[i] as Vector2).rotated(yaw) * VOX * wide
