extends RefCounted
## The Stiltwalker's body: an old trunk that walks like a spider. It hangs from
## eight legs of wound roots, no two the same length; behind, it turns up and
## is a tree, whose boughs carry loose sprays of leaves over it; in front are
## two eyes and two fangs. Boughs grow on its knees as well, so that the crown
## runs on over its legs, and closes again when it stands as a tree. Every part is turned live (art/limbs.gd).
## giants/stiltwalker.gd says where its feet stand and what its head does; this
## only puts the parts there. Models: art/voxel/pipeline/giant_stilt.py.
##
## The body's own space is in the models' voxels from the middle of its waist:
## x its front, y its right, z up. World positions are (x, y, height), world
## units.

const Limbs := preload("res://src/art/limbs.gd")
const N := "vx_gb_stilt_"
const VOX := 1.26                 # world units to a voxel of it
const BIG := VOX / 1.5            # which is this much of what a model is drawn at
const TH := 112.0                  # joint to joint: thigh, shank, foot, and a front foot
const SH := 148.0
const FT := 70.0
const SP := 80.0
const STAND := 100.0              # how high its waist hangs when it stands
## Where each leg hangs from: front right, front left, and so on to the rear.
const HIPS := [Vector3(33, 15, 2), Vector3(33, -15, 2), Vector3(13, 19, 2), Vector3(13, -19, 2), Vector3(-8, 20, 2), Vector3(-8, -20, 2), Vector3(-27, 17, 2), Vector3(-27, -17, 2)]
const LEGS := 8
const STRIKE := 4                 # the front four strike, and have the long pale points; the rest only walk
## How each leg grew: size of its thigh, shank and foot.
const GROW := [[1.06, 1.04, 1.0], [1.02, 1.08, 1.0], [1.0, 1.0, 1.0], [1.04, 0.97, 1.0], [0.96, 1.0, 0.98], [1.0, 0.97, 1.0], [1.02, 1.0, 1.0], [0.98, 1.03, 0.98]]
## Where each foot belongs, from under its waist.
const HOME := [Vector2(156, 96), Vector2(150, -102), Vector2(66, 168), Vector2(58, -172), Vector2(-54, 172), Vector2(-48, -168), Vector2(-150, 106), Vector2(-144, -110)]
const SEGS := 3
const GAP := 33.0                 # from one length of its rear to the next
## Its boughs, from where its rear ends: [which way, model, size, roll].
const BOUGHS := [[Vector3(-64, 100, 34), 0, 1.0, 0.3], [Vector3(-18, -108, 46), 1, 0.98, -0.4], [Vector3(-110, -32, 20), 2, 0.96, 1.0], [Vector3(64, 62, 76), 1, 0.92, 2.6], [Vector3(96, -62, 52), 0, 1.02, 3.6], [Vector3(-42, 16, 96), 2, 0.86, 5.0]]
const BOUGH := 118.0
## Sprays that grow on its back: [where, spray, size, turn].
const SPRIGS := [[Vector3(20, -13, 24), 1, 0.34, 0.8], [Vector3(-14, 12, 29), 3, 0.42, 2.4]]
## The boughs on its knees: [model, size, how far it leans out, turn]. Those
## in front are smaller: they must not hide what strikes.
const KNEES := [[1, 0.40, 0.35, 0.5], [2, 0.44, 0.45, 2.1], [0, 0.50, 0.55, 3.9], [1, 0.46, 0.40, 5.0], [2, 0.58, 0.50, 1.2], [0, 0.62, 0.60, 2.9], [1, 0.60, 0.40, 4.4], [2, 0.56, 0.55, 0.1]]
## Where a spray of leaves sits on each bough: along it, to its left, up, size,
## turn (TWIGS in giant_stilt.py).
const TWIGS := [[[116, 0, 4, 1.15, 0.3], [92, 34, 12, 0.95, 1.9], [70, -31, 17, 1.0, 4.0], [47, 23, 24, 0.75, 5.2]],
	[[117, 2, 2, 1.0, 2.2], [98, -29, 15, 1.1, 0.7], [76, 36, 8, 1.05, 3.3], [52, -14, 29, 0.7, 5.9]],
	[[114, -2, 6, 1.2, 4.4], [84, 28, 24, 0.85, 2.7], [88, -36, 5, 0.95, 1.2], [44, -26, 15, 0.72, 0.2]]]
const NECK := Vector3(38, 0, 1)
const HEAD_X := 18.0              # from the joint of the head to its middle
const JAW := Vector3(37, 15, -17)   # the hinge of its right fang, from the head's joint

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
	return (SP if i < STRIKE else FT) * VOX * float(GROW[i][2])

## A leg from hip to point: [hip, knee, ankle, point]. lean: which way the
## ankle is from the point, or zero for the way a standing leg has it.
static func bones(o: Dictionary, i: int) -> Array:
	var a := point(o, HIPS[i])
	var f: Vector3 = o.feet[i]
	var way: Basis = o.way
	var out := Vector3(f.x - a.x, f.y - a.y, 0)
	var tk: float = o.get("tuck", 0.0)
	if tk > 0.0:                                           # standing on its head, its hips cross over: go by where the foot is
		out = out.lerp(Vector3(f.x - o.at.x, f.y - o.at.y, 0), smoothstep(0.0, 0.35, tk))
	var side := way.y * (1.0 if i % 2 == 0 else -1.0)
	out = out.normalized() if out.length() > 12.0 else Vector3(side.x, side.y, 0).normalized()
	var lean: Vector3 = o.lean[i] if o.has("lean") else Vector3.ZERO
	var up := (Vector3(0, 0, 1) - out * 0.20) if lean == Vector3.ZERO else lean
	var c := f + up.normalized() * foot_len(i)
	var d := c - a
	var th := TH * VOX * float(GROW[i][0])
	var sh := SH * VOX * float(GROW[i][1])
	var top := (th + sh) * 0.995
	if d.length() > top:                                   # out of its reach: the whole leg comes along
		var back := d - d.normalized() * top
		c -= back
		f -= back
		d = c - a
	var l := maxf(d.length(), (sh - th) * 1.02)
	var x := d.normalized()
	var u := (th * th - sh * sh + l * l) / (2.0 * l)
	var hug := smoothstep(0.0, 0.4, tk)
	var bow := Vector3(0, 0, 1.0 - 0.9 * hug) + out * (0.30 + 0.7 * hug) + side * 0.16       # its knees are high above its back
	bow = bow.normalized()
	bow -= x * bow.dot(x)
	bow /= maxf(bow.length(), 0.5)                         # a knee that has to change sides goes through, it doesn't jump
	var k := a + x * u + bow * sqrt(maxf(th * th - u * u, 0.0))
	if tk > 0.0:                                           # drawn together, its thighs stand straight up
		k = a + (k - a).slerp(Vector3(0, 0, th) + out * 9.0, tk).normalized() * th
		if (k - c).length() > sh:
			k = c + (k - c).normalized() * sh
	if o.has("knees"):                                     # where knee_step() has its thigh by now; the rest of the leg hangs on that
		k = a + (o.knees[i] as Vector3) * th
		var late := k + (c - k).normalized() * sh - c
		if tk > 0.0 and (c - k).length() < sh:             # drawn together, it lies shorter than it is
			late = Vector3.ZERO
		c += late
		f += late
	return [a, k, c, f]

## Turns every thigh toward where it should be, no faster than a thigh can:
## when hip and foot swap sides, the knee goes round instead of jumping.
static func knee_step(o: Dictionary, was: Array, speed: Array) -> Array:
	var out: Array = []
	for i in range(LEGS):
		var b := bones(o, i)
		var to: Vector3 = ((b[1] as Vector3) - (b[0] as Vector3)).normalized()
		var most: float = speed[i]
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

## The curve of its rear: [[where, axes], ...], the length at its waist first.
## It rises as it goes.
static func back(o: Dictionary) -> Array:
	var out: Array = []
	var way: Basis = o.way
	var st: float = 1.0 - 0.9 * float(o.get("tuck", 0.0))        # as a tree it is straight
	var up: float = 0.36 + 0.45 * (float(o.get("back_up", 0.30)) - 0.30)
	var curl: float = 0.40 - 0.6 * (float(o.get("back_curl", 0.13)) - 0.13)
	var side: float = o.get("back_side", 0.0)
	var br: float = o.get("breath", 0.0)
	var p := point(o, Vector3(-32, 0, 6))
	up *= st
	curl *= st
	var w := way * Basis(Vector3(0, 1, 0), up)
	for k in range(SEGS):
		out.append([p, w])
		p -= w.x * (GAP + br * 0.8) * VOX * [1.0, 0.94, 0.9][k]
		w = w * Basis(Vector3(0, 1, 0), curl) * Basis(Vector3(0, 0, 1), side * 1.6 + [0.10, -0.16, 0.0][k])
	return out

## Its boughs: [[where it starts, axes, size, model], ...]. They swing after
## the rest of it.
static func boughs(o: Dictionary, bk: Array) -> Array:
	var out: Array = []
	var e: Array = bk[SEGS - 1]
	var top: Vector3 = (e[0] as Vector3) - (e[1] as Basis).x * GAP * 0.86 * VOX
	var way: Basis = (o.get("trunk", o.way) as Basis) * Basis(Vector3(0, 1, 0), 0.5 * (float(o.get("back_up", 0.30)) - 0.30)) * Basis(Vector3(0, 0, 1), 2.0 * float(o.get("back_side", 0.0)))
	var sw: Vector2 = o.get("swing", Vector2.ZERO)
	var t: float = o.get("sway", 0.0)
	for i in range(BOUGHS.size()):
		var b: Array = BOUGHS[i]
		var d: Vector3 = way * (b[0] as Vector3).normalized()
		d += Vector3(sw.x, sw.y, 0.0) * (0.22 + 0.03 * (i % 3)) + Vector3(0, 0, 0.022 * sin(t * 0.9 + i * 1.7) + 0.3 * float(o.get("dip", 0.0)))
		var at := top - (d.normalized() * 7.0 + (e[1] as Basis).x * (-4.0 * (i % 3))) * VOX
		out.append([at, Limbs.aim(d, Vector3(0, 0, 1)) * Basis(Vector3(1, 0, 0), 0.35 * sin(float(b[3]))), float(b[2]), int(b[1])])
	return out

## The head's axes: along look, over to its right by roll.
static func head_way(o: Dictionary) -> Basis:
	var look: Vector3 = (o.look as Vector3).normalized()
	return Limbs.aim(look, Vector3(0, 0, 1) - Vector3(look.x, look.y, 0) * 0.2) * Basis(Vector3(1, 0, 0), float(o.get("roll", 0.0)))

## A point of the head in the world: x 0 at its joint, 48 the front of its face.
static func head_at(o: Dictionary, q: Vector3) -> Vector3:
	return (o.head as Vector3) + head_way(o) * q * VOX

## Where the points of its fangs meet.
static func bite_at(o: Dictionary) -> Vector3:
	return head_at(o, Vector3(72, 0, -50))

## Draws it. o:
##   at       Vector3: the middle of its waist; way: axes()
##   feet     [Vector3 x 8]: the point of each leg; lean [Vector3 x 8]: see bones()
##   turn     [float x 8]: how its toes lie; toes [bool x 8]: spread on the ground
##   sunk     [float x 8]: how deep each point is in it, voxels
##   head     Vector3: the skull's joint; look, roll; open: the jaws 0..1; shut: eyes shut
##   back_up, back_curl, back_side, breath: its back
##   tuck     0..1: a tree: legs drawn together and wound into its trunk, thighs
##            straight up, the joints shut; trunk: axes its boughs keep to
##   bare     0..1 of its leaves gone; swing: how its boughs lag, dip: up or down
##   hang     [Vector2]: how what hangs off its legs swings
##   lost     {"l0".."l7", "jaws", "face": true}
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
		v.put_limb(N + what, p, b, pivot, s * BIG, maxf(fl, hot), ord, low.call(Vector2(p.x, p.y)) - deep, upto)
	var bk := back(o)
	for k in range(SEGS):                                  # what is higher or nearer lies over the rest
		var p: Vector3 = bk[k][0]
		put.call("seg_%d" % k, p, bk[k][1], Vector3(14, 0, 34), mid + clampf((v.near(p - (bk[k][1] as Basis).x * 24.0) - v.near(o.at)) * 0.004, -0.5, 0.5))
	var n := 0
	var bare: float = o.get("bare", 0.0)
	for b in boughs(o, bk):
		var at: Vector3 = b[0]
		var w: Basis = b[1]
		var high: float = mid + 40.0 + (v.near(at + w.x * 90.0) - v.near(o.at)) * 0.02
		put.call("bough_%d" % int(b[3]), at, w, Vector3(-58, 0, 21), high - 0.2, float(b[2]))
		for q in TWIGS[int(b[3])]:
			n += 1
			var gone := clampf((bare - float(n * 7 % 24) / 24.0) * 8.0, 0.0, 1.0)
			if gone >= 0.95:
				continue
			var p := at + w * Vector3(q[0], -float(q[1]), q[2]) * VOX * float(b[2])
			var sw: Vector2 = o.get("swing", Vector2.ZERO)
			p += Vector3(sw.x, sw.y, 0.0) * 9.0 + Vector3(sin(float(o.get("sway", 0.0)) * 1.3 + n), 0, 0) * 1.2
			var tilt := Limbs.aim(Vector3(w.x.x, w.x.y, 0.25 * w.x.z), Vector3(0, 0, 1)) * Basis(Vector3(0, 0, 1), q[4])
			put.call("leaf_%d" % (n % 4), p, tilt, Vector3(0, 0, 9), high + 0.02 * (n % 4), float(q[3]) * (1.0 - gone) * (1.0 + 0.16 * float(o.get("tuck", 0.0))))
	for x in SPRIGS:                                       # a little that grows on its back
		put.call("leaf_%d" % x[1], point(o, x[0]), way * Basis(Vector3(0, 0, 1), x[3]), Vector3(0, 0, 9), mid + 0.55, x[2])
	put.call("waist", point(o, Vector3.ZERO), way, Vector3(0, 0, 32), mid)
	for i in range(LEGS):
		_leg(put, v, o, i, lost.has("l%d" % i), mid)
	_front(put, v, o, eye, mid)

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
	var gr: Array = GROW[i]
	put.call("thigh_%d" % (i * 2 % 3), q[0], Basis(tw.x, tw.y * side, tw.z), Vector3(-56, 0, 23), hi, float(gr[0]))
	var cw := (Vector3(0, 0, 1) + out * 0.45).normalized()       # the knee looks up and out
	var cx := (-out - cw * (-out).dot(cw)).normalized()
	var over := maxf(hi, gy) + 0.06
	if gone:
		put.call("stump", q[1], Limbs.aim(s, out), Vector3(-24, 0, 20), hi + 0.02)
		put.call("cap_%d" % (i / 2 % 2), q[1], Basis(cx, cw.cross(cx), cw), Vector3(0, 0, 20), hi + 0.04)
	else:
		var sw := Limbs.aim(s, out)
		var fw := Limbs.aim(f, out + Vector3(0, 0, 0.2))
		var kn := "l%d" % i
		var hot: float = (o.get("heat", {}) as Dictionary).get(kn, 0.0)
		var deep: float = float(o.sunk[i]) * VOX if o.has("sunk") else 0.0
		var ends: float = low_z(o, q[3])
		put.call("shank_%d" % ((i + i / 3) % 3), q[1], Basis(sw.x, sw.y * side, sw.z), Vector3(-74, 0, 21), gy, float(gr[1]))
		put.call(("spear_%d" % (i % 2)) if i < STRIKE else ("foot_%d" % (i / 2 % 2)), q[2], Basis(fw.x, fw.y * side, fw.z), Vector3(-40, 0, 20), gy + 0.02, float(gr[2]))
		put.call("cap_%d" % (i / 2 % 2), q[1], Basis(cx, cw.cross(cx), cw), Vector3(0, 0, 20), over)
		# its joint: shut and no more than a swelling, until the leg strikes or can't be drawn back
		var tk: float = o.get("tuck", 0.0)
		var lit: float = float(o.lit[i]) if o.has("lit") else 0.0
		if lit > 0.02:
			put.call("knot", q[2], fw, Vector3(0, 0, 20), gy + 0.04, 0.55 + 0.62 * lit + 0.10 * hot, hot)
		if lit < 0.98:
			put.call("knot_s", q[2], fw, Vector3(0, 0, 20), gy + 0.05, lerpf(0.66, 1.05, smoothstep(0.1, 0.8, tk)) * (1.0 - 0.45 * lit) if lit < 0.4 else 0.01)
		if tk > 0.35:                                      # as a tree it stands on spread roots
			put.call("toes", Vector3(q[3].x, q[3].y, ends - deep * 0.5), Basis(Vector3(0, 0, 1), float(o.turn[i]) + i * 1.7), Vector3.ZERO, gy + 0.03, smoothstep(0.35, 0.95, tk))
	# the bough on its knee, that leans in when the legs close to a trunk
	var kb: Array = KNEES[i]
	var tuck: float = o.get("tuck", 0.0)
	var big: float = float(kb[1]) * (0.8 if gone else 1.0) * (1.0 + 0.25 * tuck)
	var sg2: Vector2 = o.get("swing", Vector2.ZERO)
	var bw := Limbs.aim(cw + out * (float(kb[2]) + 0.5 * tuck) + Vector3(sg2.x, sg2.y, 0) * 0.3 + cx.cross(cw) * 0.25 * sin(float(kb[3])), Vector3(0, 0, 1)) * Basis(Vector3(1, 0, 0), float(kb[3]))
	var root: Vector3 = (q[1] as Vector3) + cw * 5.0 * VOX
	put.call("bough_%d" % int(kb[0]), root, bw, Vector3(-58, 0, 21), over + 0.10, big)
	var bare: float = o.get("bare", 0.0)
	for j in range(3):
		var tg: Array = TWIGS[int(kb[0])][j]
		var fell := clampf((bare - float((i * 3 + j) * 7 % 24) / 24.0) * 8.0, 0.0, 1.0)
		if fell < 0.95:
			put.call("leaf_%d" % ((i + j) % 4), root + bw * Vector3(tg[0], -float(tg[1]), tg[2]) * VOX * big, Basis(Vector3(0, 0, 1), float(tg[4]) + i), Vector3(0, 0, 9), over + 0.12 + 0.02 * j, float(tg[3]) * (big + 0.10) * (1.0 - fell))
	# what hangs from its thigh, always straight down but for the swing of it
	if float(o.get("tuck", 0.0)) > 0.5:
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
	var n := maxi(1, int(ceilf(d.length() / (22.0 * VOX))))
	for k in range(n):
		var at := a.lerp(hd, (k + 0.35) / n)
		put.call("neck", at, Limbs.aim((d if d.length() > 6.0 else w.x) + w.x * 12.0, Vector3(0, 0, 1)), Vector3(0, 0, 21), ord - 0.3 + k * 0.02, 1.0 - 0.04 * k)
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
	var hurt: bool = lost.has("face")
	var shut: bool = q.get("shut", false)
	put.call("head" + ("_" if hurt or shut else "") + ("x" if hurt else "") + ("s" if shut else ""), hd, w, Vector3(-HEAD_X, 0, 24), 0.2, k)
	for s: float in [1.0, -1.0]:
		var i := 0 if s > 0.0 else 1
		var j := w * Basis(Vector3(0, 0, 1), s * (0.40 * open + 0.40 * float(gape[i]) - 0.06)) * Basis(Vector3(0, 1, 0), -0.10 - 0.42 * open - 0.05 * i)
		put.call("jaw_x" if lost.has("jaws") else "jaw", hd + w * Vector3(JAW.x, JAW.y * s, JAW.z) * u, Basis(j.x, j.y * -s, j.z), Vector3(-28, 10, 56), 0.3 if not under else 0.12, k * (1.0 if i == 0 else 0.94))

## Where a foot belongs under a body at p that faces yaw.
static func home(p: Vector2, yaw: float, i: int, wide := 1.0) -> Vector2:
	return p + (HOME[i] as Vector2).rotated(yaw) * VOX * wide
