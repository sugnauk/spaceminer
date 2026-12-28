extends RefCounted
## The Squatter's body: a hermit crab with a gutted warship on its back. The ship
## in four lengths, the holes burned through its deck with its soft back in them, its
## old guns; the crab's shield, eyes, feelers, four walking legs and two claws that
## don't match; and its bare back, once it has lost the ship. deep/squatter.gd says
## where all of that is; this only draws it. Models: art/voxel/pipeline/giant_squatter.py.
##
## Positions are (x, y, height), world units. On the ship and the crab places are in
## cells: s back from the ship's mouth (or forward from the crab's own joint), y to a
## model's left, which is the far side of a limb's w.y, z up.

const Limbs := preload("res://src/art/limbs.gd")
const Crab := preload("res://src/planets/giants/crab_body.gd")
const N := "vx_dp_squat_"
const U := 1.5                    # world units a cell: as big as a ship's
const RED := Color(1.0, 0.52, 0.24)
const ARC := Color(0.45, 0.82, 1.0)

# the ship
const CUT := 100.0                # a length of it
const CUTS := 4
const HULL := CUT * CUTS * U
const MID := 29.0                 # its middle over its keel
const WIDE := 72.0 * U            # half as wide as it is
## Its holes: s, y, the deck there (giant_squatter.py HOLES), and which model lies in each.
const HOLES := [[92.0, 38.0, 58.0], [172.0, -36.0, 60.0], [248.0, 38.0, 60.0], [322.0, -34.0, 56.0]]
const GUNS := [[70.0, 68.0, 42.0], [160.0, 68.0, 42.0], [258.0, 68.0, 42.0], [56.0, -68.0, 42.0], [228.0, -68.0, 42.0], [320.0, -68.0, 42.0]]

# the crab
const NECK := 32.0                # from the ship's mouth to its joint, when it is out
const HEAD := 124.0               # from its joint to its beak
const THIGH := 122.0 * U
const SHIN := 106.0 * U
const TOE := 118.0 * U
const HIPS := [Vector3(46, -46, -18), Vector3(10, -46, -18), Vector3(46, 46, -18), Vector3(10, 46, -18)]     # its w.y side first, front and rear
## Where each foot belongs, from its joint: ahead, and out along w.y. Its legs go out sideways and back, behind its
## claws, which have all the room in front (tests_hollow.gd test_squat_limbs).
const HOME := [Vector2(88, 350), Vector2(-150, 318), Vector2(88, -350), Vector2(-150, -318)]
const IN := -112.0                # ... and when it is in: only its eyes show
const SHOULDER := Vector3(100, 27, -12)
const BIG := 0                    # which claw is which: the big one is on its w.y side
const ARM := [84.0 * U, 72.0 * U]
const WRIST := [64.0 * U, 52.0 * U]
const HAND := [172.0 * 0.96 * U, 172.0 * 0.60 * U]     # from its wrist to the points
const HINGE := [Vector2(82, 27) * 0.96 * U, Vector2(82, 27) * 0.60 * U]
const EYE := Vector3(104, 17, 27)
const BACK := [66.0, 62.0, 56.0, 50.0]

static var _joint := {}

## Where the joint of a part is, in its own box: put_limb()'s pivot.
static func pivot(v, part: String) -> Vector3:
	if not _joint.has(part):
		var s = v.sprite(N + part)
		if s == null or not s.has("joint"):
			var f := FileAccess.get_file_as_string("res://assets/voxel/%s.json" % (N + part))
			s = JSON.parse_string(f) if f != "" else {}
		var j: Array = s.get("joint", [0, 0, 0])
		_joint[part] = Vector3(j[0], j[1], j[2])
	return _joint[part]

## A place on the ship. hull: [the middle of its mouth, its axes (x out of the mouth)].
static func on_hull(hull: Array, s: float, y: float, z: float) -> Vector3:
	var w: Basis = hull[1]
	return (hull[0] as Vector3) + (-w.x * s - w.y * y + w.z * (z - MID)) * U

## A place on the crab: x forward of its joint.
static func on_crab(at: Vector3, w: Basis, q: Vector3) -> Vector3:
	return at + (w.x * q.x - w.y * q.y + w.z * q.z) * U

static func hole(hull: Array, i: int) -> Vector3:
	return on_hull(hull, HOLES[i][0], HOLES[i][1], float(HOLES[i][2]) + 6.0)

## Which side of the ship hole i is on: 1 its w.y side.
static func hole_side(i: int) -> float:
	return -signf(HOLES[i][1])

static func gun(hull: Array, i: int) -> Vector3:
	return on_hull(hull, GUNS[i][0], GUNS[i][1], GUNS[i][2])

## Where a foot belongs under a crab at p that faces yaw.
static func home(p: Vector2, yaw: float, i: int, wide := 1.0) -> Vector2:
	var q: Vector2 = HOME[i]
	return p + Vector2(q.x, q.y * wide).rotated(yaw)

## A leg from its hip to its point: [hip, knee, ankle, point].
static func leg(at: Vector3, w: Basis, i: int, f: Vector3) -> Array:
	var a := on_crab(at, w, HIPS[i])
	var out := Vector3(f.x - a.x, f.y - a.y, 0)
	var side := w.y * (1.0 if i < 2 else -1.0)
	out = out.normalized() if out.length() > 14.0 else side
	var c := f + (Vector3(0, 0, 1) - out * 0.10).normalized() * TOE
	var q := Crab.two(a, c, THIGH, SHIN, Vector3(0, 0, 1) + out * 0.35 + side * 0.15 + w.x * (0.0 if i % 2 == 0 else -0.85))
	return [a, q[0], q[1], f + (q[1] as Vector3) - c]

## An arm from its shoulder to its hand: [shoulder, elbow, wrist].
static func arm(at: Vector3, w: Basis, i: int, hand: Vector3, shut := false) -> Array:
	var sd := 1.0 if i == BIG else -1.0
	var a := on_crab(at, w, Vector3(SHOULDER.x, -SHOULDER.y * sd, SHOULDER.z))
	var q := Crab.two(a, hand, ARM[i], WRIST[i], w.y * sd * 0.9 + w.z * 0.5 if shut else w.z * 0.9 + w.x * 0.35 + w.y * sd * 0.25)
	return [a, q[0], q[1]]

## How far a hand can be from its shoulder.
static func reach(i: int) -> float:
	return (float(ARM[i]) + float(WRIST[i])) * 0.99

## Its bare back: [[joint, axes], ...] from under its shield, curled aside by `curl`
## and lifted by `lift` (radians a length).
static func tail(at: Vector3, w: Basis, curl: float, lift: float) -> Array:
	var out: Array = []
	var p := at
	var b := w
	for i in range(4):
		b = Basis(w.z, curl * (1.0 + 0.25 * i)) * Basis(b.y, lift) * b
		out.append([p, b])
		p -= b.x * float(BACK[i]) * U
	return out

## The middle of length i of it, a little up.
static func tail_mid(t: Array, i: int) -> Vector3:
	var b: Basis = t[i][1]
	return (t[i][0] as Vector3) - b.x * float(BACK[i]) * U * 0.5 + b.z * 26.0

static func _order(v, p: Vector3) -> float:
	return p.y + p.z / maxf(v.view_tan, 0.05)

## Draws it. o:
##   at, way     the crab's joint and axes
##   hull        [mouth, axes] of the ship, or [] once it has lost it
##   guns        where each of the ship's guns points: [Vector3 x 6]
##   tail        tail() of its bare back, or []
##   feet        [Vector3 x 4]; claws [[hand, way it points, its back, how open 0..1] x 2]
##   spots       [0 as it is, 1 open, 2 burst] x 6: four holes, two lengths of its back
##   swell       how far its back bulges in the holes, 0..1; hot [x 6]
##   in          it is inside its ship: what is past the mouth isn't seen
##   eyes        how its eyes turn; shut 0..1; feel [[Vector3, ...] x 2]; chew; flash
static func draw(v, o: Dictionary):
	var at: Vector3 = o.at
	var w: Basis = o.way
	var fl: float = o.get("flash", 0.0)
	var hull: Array = o.get("hull", [])
	if not hull.is_empty():
		ship(v, hull, o, fl)
	var bare: Array = o.get("tail", [])
	var mid := _order(v, on_crab(at, w, Vector3(50, 0, 0)))
	var deep: bool = o.get("in", false) and not hull.is_empty()
	if deep:
		mid = minf(_order(v, on_hull(hull, CUT * 0.5, 0, MID)), _order(v, on_hull(hull, CUT * 1.5, 0, MID))) - 0.9
	var put := func(part: String, p: Vector3, b: Basis, order: float, hot := 0.0):
		v.put_limb(N + part, p, b, pivot(v, part), 1.0, maxf(fl, hot), order)
	if bare.is_empty():
		var hw: Basis = hull[1] if not hull.is_empty() else w
		var x := (w.x + hw.x * 0.8).normalized()
		if not deep:
			put.call("collar", on_crab(at, w, Vector3(4, 0, 0)), Limbs.aim(x, w.z), minf(mid, _order(v, at)) - 0.3)
	else:
		for i in range(3, -1, -1):
			var b: Basis = bare[i][1]
			var s := int(o.spots[4 + i]) if i < 2 else 0
			put.call("ab_%d%s" % [i, ["", "_g", "_x"][s]], bare[i][0], b, _order(v, (bare[i][0] as Vector3) - b.x * float(BACK[i]) * 0.75) - 0.2 * i, float(o.hot[4 + i]) if i < 2 else 0.0)
	for i in range(4):
		if deep:                                     # folded: only the points stick out
			var tip: Vector3 = o.feet[i]
			var x: Vector3 = tip - on_crab(at, w, Vector3(26, (-34.0 if i < 2 else 34.0), -8))
			put.call("toe", tip - x.normalized() * TOE, Limbs.aim(x, w.z), mid + 0.05 * i)
		else:
			_leg(put, v, at, w, i, o.feet[i], mid)
	put.call("shield", at, w, mid)
	for i in range(2):
		_claw(put, v, at, w, i, o.claws[i], mid, deep)
	_face(put, v, at, w, o, mid if not deep else _order(v, on_hull(hull, CUT * 0.5, 0, MID)) + 0.5)

## The ship. o: spots, swell, hot, guns (draw()); empty: nothing in it but what has burst; under: it lies far below, drawn from there on.
static func ship(v, hull: Array, o: Dictionary, fl := 0.0):
	var w: Basis = hull[1]
	var low: float = o.get("under", 0.0)
	var swell: float = o.get("swell", 0.0)
	var orders: Array = []
	for i in range(CUTS):
		var k := _order(v, on_hull(hull, CUT * (i + 0.5), 0, MID)) + low
		orders.append(k)
		v.put_limb(N + "hull_%d" % i, on_hull(hull, 0, 0, 0), w, pivot(v, "hull_%d" % i), 1.0, fl * 0.6, k)
	for i in range(HOLES.size()):
		var q: Array = HOLES[i]
		var k: float = float(orders[int(float(q[0]) / CUT)]) + 0.2
		var s := int(o.spots[i]) if o.has("spots") else 0
		var part := "flesh_%d%s" % [i % 2, ["", "_g", "_x"][s]]
		var up := lerpf(-10.0, 1.0, swell) if s < 2 else -4.0
		var big := lerpf(0.86, 1.0, swell)
		var b := Basis(w.z, 0.5 * i) * w
		if s == 2 or not bool(o.get("empty", false)):
			v.put_limb(N + part, on_hull(hull, q[0], q[1], float(q[2]) + up), w if i != 1 else Basis(-w.x, -w.y, w.z), pivot(v, part), big, maxf(fl, float(o.hot[i])), k)
		v.put_limb(N + "rim", on_hull(hull, q[0], q[1], float(q[2])), b, pivot(v, "rim"), 1.0, fl * 0.5, k + 0.1)
	var aims: Array = o.get("guns", [])
	for i in range(GUNS.size()):
		var q: Array = GUNS[i]
		var p := gun(hull, i)
		var a: Vector3 = aims[i] if i < aims.size() else w.y * -signf(q[1])
		a = (a - w.z * a.dot(w.z)).normalized()
		v.put_limb(N + "turret", p, Limbs.aim(a, w.z), pivot(v, "turret"), 1.0, 0.0, float(orders[int(float(q[0]) / CUT)]) + (0.4 if (w.y * -signf(q[1])).y > -0.2 else 0.05))

static func _leg(put: Callable, v, at: Vector3, w: Basis, i: int, f: Vector3, mid: float):
	var q := leg(at, w, i, f)
	var side := w.y * (1.0 if i < 2 else -1.0)
	var up := Vector3(0, 0, 1) + side * 0.35
	var k: float = -1.0 if i < 2 else 1.0
	for j in range(3):
		var b := Limbs.aim((q[j + 1] as Vector3) - (q[j] as Vector3), up)
		var o := minf(_order(v, ((q[j] as Vector3) + (q[j + 1] as Vector3)) * 0.5), mid - 0.4) if j == 0 else _order(v, Vector3(q[j].x, ((q[j] as Vector3).y + (q[j + 1] as Vector3).y) * 0.5, q[j].z * 0.35))
		put.call(["thigh", "shin", "toe"][j], q[j], Basis(b.x, b.y * k, b.z), o - 0.02 * j)

static func _claw(put: Callable, v, at: Vector3, w: Basis, i: int, c: Array, mid: float, shut := false):
	var pre := "" if i == BIG else "s"
	var k := 1.0 if i == BIG else -1.0
	var q := arm(at, w, i, c[0], shut)
	var up := w.z + w.y * k * 0.3
	for j in range(2):
		var b := Limbs.aim((q[j + 1] as Vector3) - (q[j] as Vector3), up)
		var o := _order(v, ((q[j] as Vector3) + (q[j + 1] as Vector3)) * 0.5)
		put.call(pre + ["arm", "wrist"][j], q[j], Basis(b.x, b.y * k, b.z), minf(o, mid - 0.15) if j == 0 else o)
	var b := Limbs.aim(c[1], c[2])
	b.y *= k
	var hand: Vector3 = q[2]
	var o := _order(v, hand + b.x * float(HAND[i]) * 0.35)
	var a := float(c[3]) * 0.62
	var hinge := hand + b.x * (HINGE[i] as Vector2).x - b.y * (HINGE[i] as Vector2).y
	put.call(pre + "finger", hinge, Basis(b.x * cos(a) - b.y * sin(a), b.y * cos(a) + b.x * sin(a), b.z), o - 0.1)
	put.call(pre + "hand", hand, b, o)

static func _face(put: Callable, v, at: Vector3, w: Basis, o: Dictionary, mid: float):
	var look: Vector2 = o.get("eyes", Vector2.ZERO)
	var shut: float = o.get("shut", 0.0)
	var chew: float = o.get("chew", 0.0)
	var facing := w.x.y > -0.25
	for g in [-1.0, 1.0]:
		var foot := on_crab(at, w, Vector3(EYE.x, EYE.y * g, EYE.z - 14.0 * shut))
		var up: Vector3 = (w.z + w.x * (0.35 + 0.9 * shut) - w.y * g * (0.30 - 0.2 * shut)).normalized()
		var f: Vector3 = Basis(w.z, look.x) * w.x
		put.call("stalk", foot, _upright(f, up), mid + 0.3)
		for j in range(2):
			var r := on_crab(at, w, Vector3(98.0 - 5.0 * j, g * (6.0 + 9.0 * j), -10.0))
			var a := 0.35 * sin(chew + j * 1.7 + g)
			put.call("palp", r, Basis(w.y, a) * w, mid + (0.2 if facing else -0.2))
	for L in o.get("feel", []):
		for i in range(L.size() - 1):
			var x: Vector3 = L[i + 1] - L[i]
			v.put_limb(N + "cord", (L[i] as Vector3) + x * 0.5, Limbs.aim(x) * Basis.from_scale(Vector3.ONE), pivot(v, "cord"), clampf(x.length() / (16.0 * U), 0.5, 1.7), 0.0, _order(v, (L[i] as Vector3) + x * 0.5))

## Axes that stand along `up` and look along f as near as that leaves.
static func _upright(f: Vector3, up: Vector3) -> Basis:
	var x := (f - up * f.dot(up)).normalized()
	return Basis(x, up.cross(x), up)

## Where a feeler runs: from its root forward and out, then back over it. side: 1 its w.y side.
static func feeler(at: Vector3, w: Basis, side: float, sway: float, back := 0.0) -> PackedVector3Array:
	var a := on_crab(at, w, Vector3(98, -24.0 * side, 10))
	var y := w.y * side
	var b := a + w.x * (110.0 - 90.0 * back) + y * (90.0 + 20.0 * sway) + w.z * 70.0
	var c := a + w.x * (60.0 - 180.0 * back + 60.0 * sway) + y * (300.0 - 110.0 * back) + w.z * (70.0 + 50.0 * sway)
	var e := a - w.x * (110.0 + 120.0 * back - 70.0 * sway) + y * (390.0 - 200.0 * back) + w.z * (10.0 + 40.0 * sway)
	var out := PackedVector3Array()
	for i in range(13):
		out.append(a.bezier_interpolate(b, c, e, i / 12.0))
	return out
