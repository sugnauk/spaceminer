extends RefCounted
## The Hillback's body: a barrel on four long legs, a hill of shell in six
## lengths over it, a neck, a horned skull and a tail, every part turned live
## (art/limbs.gd). giants/hillback.gd says where its feet stand and what its
## head does; this only puts the parts there. Models:
## art/voxel/pipeline/giant_hill.py.
##
## The body's own space is in the models' voxels: x its front, y its right,
## z up from under its belly. World positions are (x, y, height), world units.

const Limbs := preload("res://src/art/limbs.gd")
const Line := preload("res://src/planets/giants/worm_body.gd")
const N := "vx_gb_hill_"
const VOX := 1.5
const LX := 90.0                  # the shell's half length, half width, rim and height over it
const WY := 63.0
const RIM := 36.0
const TOP := 54.0
const STAND := 46.0               # how high its belly is when it stands
const LIE := -37.0                # ... and asleep, the rim of the shell in the grass
const SECT := {"r": -59.0, "m": 0.0, "f": 59.0}
const MID := 45.0                 # its middle, up from the belly
const HINGE := Vector3(0, 50, RIM)
const TH := 38.0
const SH := 38.0
const ANKLE := 9.0
const LEGS := [Vector2(48, 1), Vector2(48, -1), Vector2(-42, 1), Vector2(-42, -1)]       # front right, front left, rear right, rear left
const HIP := [35.0, 31.0]         # out from the middle line, front and rear, well inside the shell's rim
const HIP_Z := 36.0               # ... and up from the belly
const REACH := [39.0, 34.0]       # how far out its feet stand: under the rim, like pillars
const TRAIL := [23.0, 17.0]       # how far a foot may be from under its hip before it lifts, along the body
const NECK := Vector3(74, 0, 46)
const TAIL := Vector3(-84, 0, 42)
## Blades down the spine: [x, side].
const FINS := [[70, 1, 1], [-74, -1, 1]]
## The great scutes down its spine, to be broken from up there: how far forward,
## and the length of shell each one holds together.
const PLATES := [48.0, 0.0, -46.0]
const HOLDS := ["shell_f", "shell_m", "shell_r"]
## Stones it carries, and trees: [x, side, angle off the spine, size, turn].
const STONES := [[34, 1, 0.62, 1.0, 0.4], [-6, -1, 0.66, 0.95, 2.0], [-38, 1, 0.68, 0.85, 1.1], [16, -1, 0.72, 0.8, 3.3], [-60, -1, 0.7, 0.75, 0.2]]
const TREES := [[10, 1, 0.36, 1.15, 0.5], [-24, -1, 0.34, 1.3, 1.9], [46, -1, 0.42, 0.95, 3.1], [-54, 1, 0.36, 1.0, 4.4], [18, -1, 0.10, 0.8, 5.2]]
## What else grows there: [model, x, side, angle, size, turn].
const SCRUB := [["bush", 36, 1, 0.24, 1.0, 0.3], ["bush", -8, 1, 0.62, 0.9, 2.2], ["bush_v2", -40, -1, 0.62, 1.0, 1.0], ["bush", 60, 1, 0.5, 0.8, 4.0], ["bush_v2", -66, -1, 0.3, 0.9, 5.0], ["bush_v2", 30, -1, 0.70, 0.9, 3.0]]

## How high the shell stands at x, `b` round from the spine (0) to the rim
## (1.57): [out from the middle, up from the belly].
static func shell_at(x: float, b: float) -> Vector2:
	var high := TOP * (1.0 - 0.30 * pow(clampf((24.0 - x) / 114.0, 0.0, 1.0), 1.5) - 0.16 * pow(clampf((x - 24.0) / 66.0, 0.0, 1.0), 2.0))
	var wide := WY * (1.0 - 0.14 * pow(clampf((10.0 - x) / 100.0, 0.0, 1.0), 1.6))
	var left := 1.0 - pow(absf(x) / LX, 2.7)
	if left <= 0.0:
		return Vector2(0, RIM)
	var y := sin(b) * WY
	var z := cos(b) * TOP
	var k := pow(left / (pow(absf(y) / wide, 2.25) + pow(z / high, 2.15)), 1.0 / 2.2)
	return Vector2(y * k, RIM + z * k)

## The ground on its back, `y` out from the middle line: how far out that is (1
## at the edge) and how high. The same sums as lie() in giant_hill.py.
static func lie(x: float, y: float) -> Vector2:
	var out := pow(pow(absf(x) / 82.0, 2.6) + pow(absf(y) / 50.0, 2.6), 1.0 / 2.6)
	var high := TOP * (1.0 - 0.30 * pow(clampf((24.0 - x) / 114.0, 0.0, 1.0), 1.5) - 0.16 * pow(clampf((x - 24.0) / 66.0, 0.0, 1.0), 2.0))
	var hills := 3.6 * sin(x * 0.062 + 0.6) * cos(y * 0.07) + 2.6 * sin(x * 0.11 - absf(y) * 0.09 + 2.0)
	return Vector2(out, RIM + high * (1.17 - 0.17 * out * out) + hills)

## The body's axes: yaw in the ground, nose up by pitch, over to its right by roll.
static func axes(yaw: float, pitch := 0.0, roll := 0.0) -> Basis:
	var x := Vector3(cos(yaw) * cos(pitch), sin(yaw) * cos(pitch), sin(pitch))
	var y := Vector3(-sin(yaw), cos(yaw), 0)
	var z := x.cross(y)
	return Basis(x, y * cos(roll) - z * sin(roll), z * cos(roll) + y * sin(roll))

## A point of its body in the world. o: at (Vector3, under its middle), way (axes()), lift.
static func point(o: Dictionary, q: Vector3) -> Vector3:
	return (o.at as Vector3) + (o.way as Basis) * (q + Vector3(0, 0, float(o.lift))) * VOX

## Where a leg bends, between hip and ankle: outward and up.
static func knee(a: Vector3, b: Vector3, out: Vector3) -> Vector3:
	var d := b - a
	var l := clampf(d.length(), 8.0, (TH + SH) * VOX * 0.995)
	var x := d.normalized()
	var t := TH * VOX
	var s := SH * VOX
	var u := (t * t - s * s + l * l) / (2.0 * l)
	var up := (out - x * out.dot(x)).normalized()
	return a + x * u + up * sqrt(maxf(t * t - u * u, 0.0))

## Draws it. o, besides at, way and lift:
##   feet     [Vector3 x 4]: where each stands (the ground under the ankle)
##   turn     [float x 4]: which way each foot points
##   head     Vector3: the skull's joint; look: which way it faces; roll
##   open     the mouth 0..1; shut: eyes shut
##   split    how far the two halves of the shell have parted, 0..1
##   lost     {piece: true}: "brow", "horns", "knees", "shell", and a length of it alone (HOLDS)
##   gild     {"brow", "spine", "throat", "plate0..2": how strongly it glows gold}
##   stones, trees  [bool]: still on it; sway
##   built    [[model, x, side, angle, size, turn]]: houses on it, in place of the scrub
##   tail     [Vector3]: the tail's curve from its root, or left out
##   flash, ground (Callable), order (where it sorts among what stands on the ground)
##   legs, neck  false: left out (asleep, under the turf)
static func draw(v, o: Dictionary):
	var eye := Vector3(0, v.view_tan, 1).normalized()
	var way: Basis = o.way
	var lost: Dictionary = o.get("lost", {})
	var fl: float = o.get("flash", 0.0)
	var low: Callable = o.ground
	var n := [0]
	var gild: Dictionary = o.get("gild", {})
	var put := func(what: String, p: Vector3, b: Basis, pivot: Vector3, s := 1.0, full := false):
		n[0] += 1
		v.gild = float(gild.get({"mask": "brow", "mask_x": "brow", "core": "spine", "jaw": "throat"}.get(what, ""), 0.0)) if not gild.is_empty() else 0.0
		v.put_limb(what if full else N + what, p, b, pivot, s, fl, float(o.order) + n[0] * 0.02, low.call(Vector2(p.x, p.y)))
		v.gild = 0.0
	var right := 1.0 if way.y.dot(eye) > 0.0 else -1.0             # the side nearer the camera
	var ahead: bool = way.x.dot(eye) > 0.22
	var behind: bool = -way.x.dot(eye) > 0.22
	if way.z.dot(eye) < 0.0:                               # on its back: what is under it is on top
		_over(put, o, eye, right)
		return
	if not behind:
		_tail(put, o)
	if not ahead:
		_front(put, o, eye)
	if bool(o.get("legs", true)):
		for i in range(4):
			if float(LEGS[i].y) != right:
				_leg(put, o, i, lost.has("knees"))
	put.call("rump", point(o, Vector3(-41, 0, 0)), way, Vector3(0, 0, 0))
	put.call("chest", point(o, Vector3(41, 0, 0)), way, Vector3(0, 0, 0))
	if bool(o.get("legs", true)):
		for i in range(4):
			if float(LEGS[i].y) == right:
				_leg(put, o, i, lost.has("knees"))
	var split: float = o.get("split", 0.0)
	_half(put, o, -right, split, lost, way.x.dot(eye) < 0.0)
	if split > 0.03:
		for x in [-50.0, 0.0, 50.0]:
			var top := shell_at(x, 0.0).y
			put.call("core", point(o, Vector3(x, 0, top - 34.0 + 3.0 * split)), way, Vector3(0, 0, 0), 1.0 if x == 0.0 else 0.9)
		var gl := point(o, Vector3(0, 0, 90))
		v.add_light(Vector2(gl.x, gl.y - gl.z * v.view_tan), 20.0, 190.0, Color(0.8, 1.0, 0.35), 0.8 * split)
	_half(put, o, right, split, lost, way.x.dot(eye) < 0.0)
	if split < 0.25:
		for i in range(PLATES.size()):
			var k := i if way.x.dot(eye) < 0.0 else PLATES.size() - 1 - i
			n[0] += 1
			v.gild = float(gild.get("plate%d" % k, 0.0))
			v.put_limb(N + ("plate_x" if lost.has(HOLDS[k]) or lost.has("shell") else "plate"), plate_at(o, k), way, Vector3(0, 0, 5), 1.0, fl, float(o.order) + n[0] * 0.02, low.call(Vector2(o.at.x, o.at.y)))
			v.gild = 0.0
	_grown(put, o, v)
	if ahead:
		_front(put, o, eye)
	if behind:
		_tail(put, o)

## Rolls the pose over sideways, k of the way onto its back (`side` 1: over its
## right). It rolls on the ground, not through it, its legs coming up over it;
## `kick` [float x 4] is how far each is stretched. Call it before the head and
## tail are placed.
static func turn_over(o: Dictionary, k: float, side: float, kick: Array):
	if k <= 0.0:
		return
	var a := PI * k
	var way: Basis = o.way
	o.way = Basis(way.x.normalized(), a * side) * way
	var high := lerpf(MID + float(o.lift), Vector2(WY * sin(a), MID * cos(a)).length(), smoothstep(0.0, 0.3, k))
	o.at += Vector3(0, 0, high * VOX)
	o.lift = -MID
	var up := smoothstep(0.08, 0.5, k)
	var feet: Array = []
	for i in range(4):
		var c := point(o, Vector3(LEGS[i].x * 1.08, LEGS[i].y * 34.0, -14.0 - 22.0 * float(kick[i])))
		feet.append((o.feet[i] as Vector3).lerp(c - Vector3(0, 0, ANKLE * VOX), up))
	o.feet = feet

## Where somebody stands on its back, x forward and y out to its right.
static func stand_at(o: Dictionary, x: float, y: float) -> Vector3:
	var side := 1.0 if y >= 0.0 else -1.0
	var up := lie(x, y).y
	return point(o, Vector3(0, HINGE.y * side, HINGE.z)) + _half_way(o.way, side, float(o.get("split", 0.0))) * Vector3(x, y - HINGE.y * side, up - HINGE.z) * VOX

## Where a scute on its spine sits.
static func plate_at(o: Dictionary, i: int) -> Vector3:
	return point(o, Vector3(PLATES[i], 0, lie(PLATES[i], 0.0).y - 1.0))

## On its back: the shell first, then the belly, and the legs over that.
static func _over(put: Callable, o: Dictionary, eye: Vector3, right: float):
	var way: Basis = o.way
	var lost: Dictionary = o.get("lost", {})
	for s in [-right, right]:
		_half(put, o, s, float(o.get("split", 0.0)), lost, way.x.dot(eye) < 0.0)
	_tail(put, o)
	for x in ([-41, 41] if way.x.dot(eye) < 0.0 else [41, -41]):
		put.call("rump" if x < 0 else "chest", point(o, Vector3(x, 0, 0)), way, Vector3.ZERO)
	for s in [-right, right]:
		for i in range(4):
			if float(LEGS[i].y) == s:
				_leg(put, o, i, lost.has("knees"))
	_front(put, o, eye)

## One half of the shell. The model is its left; the right is its mirror.
static func _half(put: Callable, o: Dictionary, side: float, split: float, lost: Dictionary, away: bool):
	var b := _half_way(o.way, side, split)
	var p := point(o, Vector3(0, HINGE.y * side, HINGE.z))
	var over: bool = (o.way as Basis).z.z < 0.0
	if over:                                             # the ground is under the shell now
		for s in SECT:
			put.call("ground_" + s + ("_x" if lost.has("shell") or lost.has("shell_" + s) else ""), p, Basis(b.x, b.y * -side, b.z), Vector3(-float(SECT[s]), 27.0 - HINGE.y, RIM - 68.0))
	for s in SECT:
		put.call("shell_" + s + ("_x" if lost.has("shell") or lost.has("shell_" + s) else ""), p, Basis(b.x, b.y * -side, b.z), Vector3(-float(SECT[s]), 33.0 - HINGE.y, RIM - 31.0))
	for s in ([] if over else ["f", "m", "r"] if away else ["r", "m", "f"]):          # the ground on it, the far end first
		put.call("ground_" + s + ("_x" if lost.has("shell") or lost.has("shell_" + s) else ""), p, Basis(b.x, b.y * -side, b.z), Vector3(-float(SECT[s]), 27.0 - HINGE.y, RIM - 68.0))

## The axes of a half: swung out about its rim as it splits.
static func _half_way(way: Basis, side: float, split: float) -> Basis:
	return Basis(way.x.normalized(), -side * split * 0.30) * way

## A point on the shell, wherever its half has swung to.
static func on_shell(o: Dictionary, x: float, side: float, b: float, up := 0.0) -> Vector3:
	var q := shell_at(x, b)
	var g := lie(x, q.x)
	if g.x < 0.97:                                         # standing on the ground there
		q.y = maxf(q.y, g.y)
	var h := Vector3(x, (q.x - HINGE.y) * side, q.y - HINGE.z + up)
	return point(o, Vector3(0, HINGE.y * side, HINGE.z)) + _half_way(o.way, side, float(o.get("split", 0.0))) * h * VOX

static func _grown(put: Callable, o: Dictionary, v):
	var all: Array = []
	var way: Basis = o.way
	var sway: float = o.get("sway", 0.0)
	for f in (FINS if bool(o.get("fins", true)) else []):
		all.append([N + "fin_%d" % int(f[2]), on_shell(o, f[0], f[1], 0.07, -5.0), way, Vector3.ZERO, 1.0])
	for q in o.get("built", []):                            # what people have put up there
		all.append([str(q[0]), on_shell(o, q[1], q[2], q[3], -1.5), way * Basis(Vector3(0, 0, 1), q[5]), Vector3.ZERO, q[4]])
	for q in ([] if o.has("built") else SCRUB):
		all.append([N + str(q[0]), on_shell(o, q[1], q[2], q[3], -1.5), _lean(way, q[2], 0.1, q[5]), Vector3.ZERO, q[4]])
	var st: Array = o.get("stones", [])
	for i in range(mini(st.size(), STONES.size())):
		if st[i]:
			var q: Array = STONES[i]
			all.append([N + "boulder_%d" % (i % 2), on_shell(o, q[0], q[1], q[2], -8.0), _lean(way, q[1], 0.5, q[4]), Vector3.ZERO, q[3]])
	var tr: Array = o.get("trees", [])
	for i in range(mini(tr.size(), TREES.size())):
		if tr[i]:
			var q: Array = TREES[i]
			var w := _lean(way, q[1], 0.16 + sway * 0.12, q[4])
			w = Basis(way.y, sway * 0.14 * (1.0 + 0.3 * sin(i * 2.0)) + 0.06) * w
			all.append([N + "tree", on_shell(o, q[0], q[1], q[2], -3.0), w, Vector3.ZERO, q[3]])
	all.sort_custom(func(a, b): return v.near(a[1]) < v.near(b[1]))
	for a in all:
		put.call(a[0], a[1], a[2], a[3], a[4], true)

static func _lean(way: Basis, side: float, k: float, turn: float) -> Basis:
	return Basis(way.x, -side * k) * way * Basis(Vector3(0, 0, 1), turn)

static func hip(o: Dictionary, i: int) -> Vector3:
	return point(o, Vector3(LEGS[i].x, LEGS[i].y * float(HIP[i / 2]), HIP_Z))

## [hip, knee, ankle] of a leg.
static func bones(o: Dictionary, i: int) -> Array:
	var a := hip(o, i)
	var f: Vector3 = o.feet[i]
	var c := f + Vector3(0, 0, ANKLE * VOX)
	var ahead := Vector3(o.way.x.x, o.way.x.y, 0).normalized()
	var off := (c - a).dot(ahead)
	var over := absf(off) - float(TRAIL[i / 2]) * VOX
	if over > 0.0:                                         # never left sticking out behind: it peels off the ground
		c -= ahead * signf(off) * over - Vector3(0, 0, minf(over * 0.35, 14.0 * VOX))
	if a.distance_to(c) > (TH + SH) * VOX * 0.99:          # at the end of its stride the foot leaves the ground
		c = a + (c - a).normalized() * (TH + SH) * VOX * 0.99
	var way: Basis = o.way
	var out: Vector3 = way.y * LEGS[i].y * 0.3 + way.x * (-0.9 if i < 2 else 0.9)     # elbows back, knees forward
	var k := knee(a, c, out.normalized())
	return [a, k, c]

static func _leg(put: Callable, o: Dictionary, i: int, gone: bool):
	var q := bones(o, i)
	var way: Basis = o.way
	var side: float = LEGS[i].y
	var out := (way.y * side + way.x * 0.55).normalized()
	var t: Vector3 = q[1] - q[0]
	var s: Vector3 = q[2] - q[1]
	put.call("thigh", q[0], Limbs.aim(t, out), Vector3(-18, 0, 29))
	put.call("foot", (q[2] as Vector3) - Vector3(0, 0, ANKLE * VOX) * (1.0 if way.z.z >= 0.0 else -1.0), Basis(Vector3(0, 0, 1), float(o.turn[i])) if way.z.z >= 0.0 else way, Vector3.ZERO, 1.0)
	put.call("shin" if i > 1 else ("shin_x" if gone else "shin_f"), q[1], Limbs.aim(s, out), Vector3(-16, 0, 22))

## Neck and head, as they lie from the camera.
static func _front(put: Callable, o: Dictionary, eye: Vector3):
	if not bool(o.get("neck", true)):
		return
	var way: Basis = o.way
	var hd: Vector3 = o.head
	var look: Vector3 = (o.look as Vector3).normalized()
	var a := point(o, NECK)
	var l := a.distance_to(hd)
	var line := Line.curve([hd, hd - look * l * 0.34, a + way.x * l * 0.30, a, a - way.x * 30.0], 8)
	var toward := look.dot(eye) > 0.1
	if not toward:
		_skull(put, o, eye)
	var gap := maxf(12.0, l / VOX / 4.6)
	var spots := Line.places(line, 5.0, gap, 5)
	# each length laps over the one behind it: the nearest the head on top when it faces you
	for k in range(spots.size()):
		var i := spots.size() - 1 - k if toward or look.dot(eye) > -0.5 else k
		put.call("neck", spots[i][0], Limbs.aim(spots[i][1], Vector3(0, 0, 1) + way.z * 0.6 if way.z.z >= 0.0 else way.z), Vector3(0, 0, 27), 1.14 + 0.05 * i)
	if toward:
		_skull(put, o, eye)

## The axes of its skull.
static func skull_way(o: Dictionary) -> Basis:
	var look: Vector3 = (o.look as Vector3).normalized()
	return Limbs.aim(look, Vector3(0, 0, 1) - Vector3(look.x, look.y, 0) * 0.25) * Basis(Vector3(1, 0, 0), float(o.get("roll", 0.0)))

## A point of the skull in the world: x 0 at the neck, 70 at the beak's tip.
static func skull_at(o: Dictionary, q: Vector3) -> Vector3:
	return (o.head as Vector3) + skull_way(o) * q * VOX * float(o.get("skull", 1.0))

static func _skull(put: Callable, o: Dictionary, eye: Vector3):
	skull(put, o.head, skull_way(o), {"open": o.get("open", 0.0), "shut": o.get("shut", false), "lost": o.get("lost", {})}, eye, float(o.get("skull", 1.0)))

static func skull(put: Callable, hd: Vector3, w: Basis, q: Dictionary, eye: Vector3, k := 1.0):
	var lost: Dictionary = q.get("lost", {})
	var u := VOX * k
	var open: float = q.get("open", 0.0)
	var jw := w * Basis(Vector3(0, 1, 0), 0.05 + open * 0.75)
	var jaw := func(): put.call("jaw", hd + w * Vector3(8, 0, -7) * u, jw, Vector3(-28, 0, 12), k)
	var under: bool = w.z.dot(eye) < -0.1
	var far := -1.0 if w.y.dot(eye) > 0.0 else 1.0
	var horn := func(s: float):
		var h := w * Basis(Vector3(1, 0, 0), s * -0.16)
		put.call("horn_x" if lost.has("horns") else "horn", hd + w * Vector3(9, 21.0 * s, 8) * u, Basis(h.x, h.y * -s, h.z), Vector3(-22, 22, 13), k)
	if not under:
		jaw.call()
	horn.call(far)
	put.call("head_s" if bool(q.get("shut", false)) else "head", hd, w, Vector3(-34, 0, 22), k)
	if under:
		jaw.call()
	put.call("mask_x" if lost.has("brow") else "mask", hd, w, Vector3(0, 0, -4), k)
	horn.call(-far)

static func _tail(put: Callable, o: Dictionary):
	if not o.has("tail"):
		return
	var line := Line.curve([point(o, TAIL + Vector3(16, 0, 0)), point(o, TAIL)] + (o.tail as Array), 8)
	var row := Line.places(line, 10.0, 23.0, 8)
	var off: bool = (row[0][1] as Vector3).dot(Vector3(0, 0.75, 0.66)) < 0.0      # its end further from the camera than its root
	for j in range(row.size()):
		var i := row.size() - 1 - j if off else j
		# a tail's own front is towards the body, so it points back along the curve
		var d: Vector3 = row[i][1]
		if i == row.size() - 1:
			put.call("tuft", row[i][0], Limbs.aim(d), Vector3(24, 0, 22), 0.74)
		else:
			if i == 0 and not off:
				put.call("tail", row[0][0], Limbs.aim(d), Vector3(0, 0, 18), 1.0)
			if i == 0:                                     # one more at the root, where it bends most
				put.call("tail", (row[0][0] as Vector3).lerp(row[1][0], 0.5), Limbs.aim(d + row[1][1]), Vector3(0, 0, 18), 0.97)
			if i > 0 or off:
				put.call("tail", row[i][0], Limbs.aim(d), Vector3(0, 0, 18), 1.0 - 0.082 * i)

## A tail that hangs and swings: way round by `side` (-1..1), its end `up` off the ground.
static func hang(o: Dictionary, side: float, up := 26.0) -> Array:
	var way: Basis = o.way
	var out: Array = []
	var base := point(o, TAIL)
	var d := -way.x
	var z := base.z
	for i in range(5):
		d = Basis(Vector3(0, 0, 1), side * 0.34) * d
		z = lerpf(z, up + (o.at as Vector3).z, 0.16 if i == 0 else 0.42)
		base += Vector3(d.x, d.y, 0).normalized() * 25.0 * VOX
		out.append(Vector3(base.x, base.y, z))
	return out

## Where a foot belongs from under its middle, along f its front and r its right.
static func home_at(i: int, f: Vector2, r: Vector2) -> Vector2:
	return (f * (LEGS[i].x + (3.0 if i < 2 else 1.0)) + r * LEGS[i].y * float(REACH[i / 2])) * VOX

## Feet straight under where they belong, for a body that stands still.
static func home(o: Dictionary, i: int, ground: Callable) -> Vector3:
	var way: Basis = o.way
	var f := Vector2(way.x.x, way.x.y).normalized()
	var r := Vector2(-f.y, f.x)
	var p: Vector2 = Vector2(o.at.x, o.at.y) + home_at(i, f, r)
	return Vector3(p.x, p.y, ground.call(p))

## The turf banked round it while it sleeps: [model, place, turn, scale].
static func banks(at: Vector2, yaw: float) -> Array:
	var out: Array = []
	for i in range(14):
		var a := TAU * (i + 0.5) / 14.0
		var c := cos(a)
		var s := sin(a)
		var p := Vector2(signf(c) * pow(absf(c), 0.8) * 93.0, signf(s) * pow(absf(s), 0.8) * 66.0)
		out.append([N + "bank_%d" % (i % 3), at + p.rotated(yaw) * VOX, yaw + Vector2(-p.y / 66.0, p.x / 93.0 * 1.4).angle(), 1.15 + 0.2 * sin(i * 2.4), 0.0])
	for ring in [[15, 0.90, 13.0, 1.7], [13, 0.74, 34.0, 1.75]]:       # and further up its sides
		for i in range(int(ring[0])):
			var a := TAU * (i + 0.2) / float(ring[0])
			var p := Vector2(cos(a) * 88.0, sin(a) * 60.0) * float(ring[1])
			out.append([N + "knoll_%d" % ((i * 2 + 1) % 3), at + p.rotated(yaw) * VOX, yaw + a + PI * 0.5, float(ring[3]) + 0.15 * sin(i * 1.7), float(ring[2])])
	return out
