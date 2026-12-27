extends RefCounted
## The Old Ram's body: a whale's trunk in eight lengths strung along a line, a
## head that is one piece with the slab of bone on its brow, a jaw, two flippers,
## a tail and the stock that joins it on, the six clusters of great stars on its back, and what whalers left stuck in it.
## deep/old_ram.gd says where the line runs; this only draws it. Models:
## art/voxel/pipeline/giant_oldram.py. Positions are (x, y, height), world units.
##
## (A model's own left is the far side of its w.y, so what is made for one side is
## put on turned over.) On it, places are (s, y, z) in cells: s back from its snout, y to its left
## or right, z over its middle line.

const Limbs := preload("res://src/art/limbs.gd")
const N := "vx_dp_ram_"
const SIZE := 1.1                 # drawn this much bigger than its model
const U := 1.5 * SIZE             # world units a cell
const HEAD := 100.0               # where its head ends
const SEG := 66.0
const TUCK := 12.0
const SEGS := 8
const MIDS := [70, 70, 68, 63, 55, 46, 37, 29]       # each length's middle line over its foot
const END := HEAD + SEG * SEGS    # where its tail is hinged
const SNOUT := -44.0              # the front of the bone
const LONG := (END + 100.0) * U
const WIDE := 85.0 * U            # half as wide as it is
## Its star clusters, three a side from the front: which length each is in, and where its model stands (s, y, foot).
const VEINS := [[0, Vector3(133, 59, 31)], [2, Vector3(265, 52, 31)], [4, Vector3(397, 36, 22)]]
const VEIN_UP := 14.0             # the middle of a cluster over its model's foot
const TEAL := Color(0.13, 0.95, 0.80)
const STARS := Color(0.66, 0.80, 1.0)
## Harpoons in it: s, the angle from its spine, how far each leans back. The first LINES still have their line.
const SPEARS := [[196.0, -0.55, 0.5], [318.0, 0.50, 0.7], [452.0, -0.25, 0.9], [150.0, 0.28, 0.4], [372.0, -0.62, 0.6], [250.0, -0.16, 0.8], [500.0, 0.4, 0.7]]
const LINES := 3
## ... and pieces of ships: model, size, s, angle, how it is turned.
const STUCK := [["vx_ww_fast_tail_p0", 0.62, 336.0, -0.30, 0.7], ["vx_wreck_chunk_1", 1.5, 214.0, 0.42, 2.1]]

const KEYS := [0.0, 30.0, 70.0, 120.0, 200.0, 290.0, 380.0, 460.0, 540.0, 610.0, 650.0]
const W := [58.0, 72.0, 81.0, 85.0, 83.0, 73.0, 58.0, 43.0, 28.0, 17.0, 13.0]
const T := [48.0, 60.0, 68.0, 73.0, 72.0, 64.0, 52.0, 40.0, 29.0, 21.0, 16.0]

## Half as wide and half as tall as it is, s cells back.
static func girth(s: float) -> Vector2:
	for i in range(1, KEYS.size()):
		if s <= KEYS[i]:
			var f: float = clampf((s - KEYS[i - 1]) / (KEYS[i] - KEYS[i - 1]), 0.0, 1.0)
			return Vector2(lerpf(W[i - 1], W[i], f), lerpf(T[i - 1], T[i], f))
	return Vector2(W[-1], T[-1])

## The place u world units down a line, its points `step` apart.
static func on_line(line: PackedVector3Array, step: float, u: float) -> Vector3:
	var f := clampf(u / step, 0.0, line.size() - 1.001)
	var i := int(f)
	return line[i].lerp(line[i + 1], f - i)

## [[middle, axes], ...]: its head (from the snout to where the trunk begins), then each length.
## bank: how far it leans over to its right, at its head and at its tail.
static func frames(line: PackedVector3Array, step: float, bank := Vector2.ZERO) -> Array:
	var out: Array = []
	for i in range(-1, SEGS):
		var s0 := 0.0 if i < 0 else HEAD + SEG * i - TUCK
		var s1 := HEAD if i < 0 else HEAD + SEG * (i + 1)
		var a := on_line(line, step, s0 * U)
		var b := on_line(line, step, s1 * U)
		var x := (a - b).normalized()
		var up := Vector3(0, 0, 1)
		up = (up - x * up.dot(x))
		up = up.normalized() if up.length() > 0.05 else Vector3(0, -1, 0)
		var w := Limbs.aim(x, up)
		out.append([(a + b) * 0.5, Basis(w.x, lerpf(bank.x, bank.y, (i + 1.0) / SEGS)) * w])
	return out

## Where (s, y, z) on it is.
static func spot(f: Array, s: float, y: float, z: float) -> Vector3:
	var i := clampi(int((s - HEAD) / SEG), 0, SEGS - 1) if s >= HEAD else -1
	var mid := HEAD * 0.5 if i < 0 else HEAD + SEG * i + (SEG - TUCK) * 0.5
	var w: Basis = f[i + 1][1]
	return (f[i + 1][0] as Vector3) + (w.x * (mid - s) + w.y * y + w.z * z) * U

static func way(f: Array, s: float) -> Basis:
	return f[(clampi(int((s - HEAD) / SEG), 0, SEGS - 1) if s >= HEAD else -1) + 1][1]

## Cluster i (0 to 2 on one side, 3 to 5 on the other, from the front): its middle.
static func vein(f: Array, i: int) -> Vector3:
	var q: Vector3 = VEINS[i % 3][1]
	return spot(f, q.x, q.y * (1.0 if i < 3 else -1.0), q.z + VEIN_UP)

## Which way cluster i looks.
static func vein_out(f: Array, i: int) -> Vector3:
	var w: Basis = f[int(VEINS[i % 3][0]) + 1][1]
	return (w.y * (0.72 if i < 3 else -0.72) + w.z * 0.69).normalized()

## A place on its hide at an angle from its spine, `out` cells off it, and which way out is there.
static func hide(f: Array, s: float, a: float, out := 0.0) -> Array:
	var q := girth(s)
	var w := way(f, s)
	var o := (w.y * sin(a) + w.z * cos(a)).normalized()
	return [spot(f, s, (q.x + out) * sin(a), (q.y + out) * cos(a)), o]

## Where the line of harpoon i is made fast.
static func ring(f: Array, i: int) -> Vector3:
	var q: Array = SPEARS[i]
	var h := hide(f, float(q[0]), float(q[1]))
	return (h[0] as Vector3) + _lean(f, q, h[1]) * 58.0 * U * 0.8

static func _lean(f: Array, q: Array, out: Vector3) -> Vector3:
	return (out - way(f, float(q[0])).x * float(q[2])).normalized()

static func _order(v, p: Vector3) -> float:
	return p.y + p.z / maxf(v.view_tan, 0.05)

## How much a face that looks along n is turned to the camera.
static func _facing(v, n: Vector3) -> float:
	var t := atan(v.view_tan)
	return n.y * sin(t) + n.z * cos(t)

## Draws it. f: frames(). o: jaw (0 shut .. 1), ram (0 whole, 1 cracked, 2 broken), veins ([{on, gild, hot}] x 6),
## flash, tail (how far its flukes are lifted), curl (... and turned aside), fins ([left, right], how far each is raised), sweep (how far folded back), lines ([points], one a harpoon with a line).
static func draw(v, f: Array, o: Dictionary):
	var fl: float = o.get("flash", 0.0)
	var veins: Array = o.get("veins", [])
	v.starry = true
	for i in range(SEGS):
		var p: Vector3 = f[i + 1][0]
		var w: Basis = f[i + 1][1]
		v.put_limb(N + "seg_%d" % i, p, w, Vector3(0, 0, MIDS[i]), SIZE, fl, _order(v, p), -INF, INF, 0.0, [], _round(v, "seg_%d" % i, HEAD + SEG * i + (SEG - TUCK) * 0.5, MIDS[i]))
	v.starry = false
	for i in range(veins.size()):
		var g: Dictionary = veins[i]
		var k := i % 3
		var sd := 1.0 if i < 3 else -1.0
		var n: int = VEINS[k][0]
		var q: Vector3 = VEINS[k][1]
		var w: Basis = f[n + 1][1]
		v.put_limb(N + "vein_%d" % k + ("_x" if not bool(g.on) else "_g" if float(g.get("gild", 0.0)) > 0.0 else ""), spot(f, q.x, q.y * sd, q.z), Basis(w.x, w.y * -sd, w.z), Vector3.ZERO, SIZE, maxf(fl, float(g.get("hot", 0.0))),
			_order(v, f[n + 1][0]) + (0.5 if _facing(v, vein_out(f, i)) > 0.05 else -0.5))
	_head(v, f, o, fl)
	v.starry = true
	_fins(v, f, o, fl)
	var w8: Basis = f[SEGS][1]
	var lift: float = o.get("tail", 0.0)
	var b := Basis(w8.z, float(o.get("curl", 0.0))) * Basis(w8.y, lift) * w8
	var at := spot(f, END - 6.0, 0, 0)
	var last := _order(v, at - b.x * 30.0 * U)
	v.put_limb(N + "fluke", at, b, Vector3(53, 0, 14), SIZE, fl, last - 0.2)
	v.put_limb(N + "stock", at, b, Vector3(25, 0, 23), SIZE, fl, last, -INF, INF, 0.0, [], _round(v, "stock", END - 6.0 + 25.0, 23))
	v.starry = false
	_left(v, f, o)

## What starry.gdshader has to know for one sky to run on from part to part: how far
## back its middle is (s), how high its middle line stands in it, how wide it is at its ends.
static func _round(v, part: String, s: float, mid: float) -> Array:
	var q = v.sprite(N + part)
	var half := float(q.w) * 0.5 if q != null else 0.0
	return [Vector3(-s - half, mid, 0), 1.0, Vector3(girth(s + half).x, girth(maxf(s - half, 0.0)).x, 0)]

static func _head(v, f: Array, o: Dictionary, fl: float):
	var w: Basis = f[0][1]
	var p: Vector3 = f[0][0]
	var base := _order(v, p)
	v.starry = true
	v.put_limb(N + "head", p, w, Vector3(0, 0, 68), SIZE, fl, base, -INF, INF, 0.0, [], _round(v, "head", HEAD * 0.5, 68))
	v.starry = false
	var open: float = o.get("jaw", 0.0)
	var low := Basis(w.y, open * 0.55) * w
	var hinge := spot(f, 88.0, 0, -30.0)
	v.put_limb(N + "jaw", hinge, low, Vector3(-48, 0, 30), SIZE, fl, base - 1.0)
	var r := spot(f, -5.0, 0, 0)
	v.put_limb(N + "ram_%d" % int(o.get("ram", 0)), r, w, Vector3(0, 0, 58), SIZE, maxf(fl, float(o.get("brow", 0.0))), base + (1.0 if _facing(v, w.x) > -0.35 else -2.0))

static func _fins(v, f: Array, o: Dictionary, fl: float):
	var up: Array = o.get("fins", [0.0, 0.0])
	var back: float = o.get("sweep", 0.0)
	var w := way(f, 170.0)
	for i in range(2):
		var sd := 1.0 if i == 0 else -1.0
		var at := spot(f, 160.0, 74.0 * sd, -22.0)
		var b := Basis(w.x, float(up[i]) * sd) * Basis(w.z, -back * sd) * w
		v.put_limb(N + "fin", at, Basis(b.x, b.y * -sd, b.z), Vector3(29, 106, 18), SIZE, fl, _order(v, f[1][0]) + (-1.0 if w.y.y * sd < 0.25 else 1.0))

## What is stuck in it, and the lines that still trail from it.
static func _left(v, f: Array, o: Dictionary):
	for q in STUCK:
		var h := hide(f, float(q[2]), float(q[3]), 4.0)
		var w := way(f, float(q[2]))
		var n: Vector3 = h[1]
		var x := (w.x * cos(float(q[4])) + n.cross(w.x) * sin(float(q[4])) + n * 0.35).normalized()
		var y := n.cross(x).normalized()
		v.put_limb(str(q[0]), h[0], Basis(x, y, x.cross(y)), Vector3(0, 0, 8), float(q[1]) * SIZE, 0.0, _order(v, f[clampi(int((float(q[2]) - HEAD) / SEG), 0, SEGS - 1) + 1][0]) + (0.7 if _facing(v, n) > 0.1 else -0.7))
	for i in range(SPEARS.size()):
		var q: Array = SPEARS[i]
		var h := hide(f, float(q[0]), float(q[1]))
		var d := _lean(f, q, h[1])
		var w := way(f, float(q[0]))
		v.put_limb(N + "spear", h[0], Limbs.aim(-d, w.x), Vector3(12, 0, 9), SIZE * 0.8, 0.0, _order(v, f[clampi(int((float(q[0]) - HEAD) / SEG), 0, SEGS - 1) + 1][0]) + (0.8 if _facing(v, h[1]) > 0.0 else -0.8))
	for line: PackedVector3Array in o.get("lines", []):
		for i in range(line.size() - 1):
			var a := line[i]
			var x := line[i + 1] - a
			v.put_limb(N + "cord", a + x * 0.5, Limbs.aim(x), Vector3(0, 0, 2.5), x.length() / (18.0 * 1.5), 0.0)
		var e := line[-1]
		var x := (e - line[-2]).normalized()
		v.put_limb(N + "float", e, Limbs.aim(Vector3(x.x, x.y, x.z * 0.4)), Vector3(-14, 0, 14), SIZE, 0.0)
