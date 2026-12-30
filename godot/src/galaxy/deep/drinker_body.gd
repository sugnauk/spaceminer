extends RefCounted
## The Moon drinker's body: a clear dome, full to where it has drunk, in a crown
## of black plates that open and shut; six arms down into the moon and ten thin
## ones that hang from the crown, all bent models (art/bent.gd).
## deep/moon_drinker.gd says where it is and what it does; this only draws it.
## Models: art/voxel/pipeline/giant_moondrinker.py.
##
## Places are (x, y, height) in the world. Its own are (along its axis from the
## dome's foot to its top, to its side, towards the camera), in voxels, as in
## eater_body.gd, whose drawing of a bent line this uses.

const Limbs := preload("res://src/art/limbs.gd")
const Bent := preload("res://src/art/bent.gd")
const Eater := preload("res://src/galaxy/deep/eater_body.gd")
const N := "vx_dp_drinker_"
const VOX := 1.5
const R := 122.0                  # half as wide as its dome is, in voxels
const TALL := 118.0
const KNOTS := 13
const FULL := 2 * KNOTS - 1       # points of a drinking arm's line
const LONG := {"arm": 124.0, "tent": 210.0}
const ARMS := 6
const TENTS := 10
const PLATES := 16
## Where round it each drinking arm hangs (0 its right, PI / 2 towards you): two by two, the ones in front first.
## o.roots has them for now: the two of the stage come round to the front.
const ROOTS := [2.10, 1.04, 3.02, 0.12, 4.05, -0.90]
const CURLS := [-2.75, -2.2, -1.57, -0.94, -0.39]
const DOWN := 66.0                # how far under the dome's foot its arms come together

## Its axis: standing, a little back from you; lean to the right, nod towards you, in radians.
static func axis(lean: float, nod: float) -> Vector3:
	var e := 0.46 - nod
	return Vector3(sin(lean), -sin(e) * cos(lean), cos(e) * cos(lean)).normalized()

static func u(o: Dictionary) -> float:
	return VOX * float(o.get("scale", 1.0))

static func pull(o: Dictionary) -> Vector2:
	var sq: float = o.get("sq", 0.0)
	return Vector2(1.0 + 0.09 * sq, 1.0 - 0.06 * sq)

static func spot(o: Dictionary, x: float, side: float, out: float) -> Vector3:
	var b: Basis = o.way
	var k := pull(o)
	return (o.p as Vector3) + (b.x * x * k.x + (b.y * side + b.z * out) * k.y) * u(o)

static func rim(o: Dictionary, a: float, r: float, x := 0.0) -> Vector3:
	return spot(o, x, cos(a) * r, sin(a) * r)

## How high it stands in the dome, in voxels from its foot, for how full it is.
static func level(fill: float) -> float:
	return lerpf(9.0, 106.0, clampf(fill, 0.0, 1.0))

## The line of drinking arm i from under the dome to where it goes into the ground.
static func arm(o: Dictionary, i: int, foot: Vector3, bow := 1.0) -> Array:
	var a: float = o.get("roots", ROOTS)[i]
	var from := rim(o, a, 34.0, -DOWN)
	var b: Basis = o.way
	var out := b.y * cos(a) + b.z * sin(a)
	out = Vector3(out.x, out.y, out.z * 0.4).normalized()
	var L := from.distance_to(foot)
	var s := -1.0 if i % 2 == 0 else 1.0
	var c := from - b.x * L * 0.34 + out * L * 0.62 * bow + Vector3(s * 24.0, 0, 0) * u(o)
	var e := foot + Vector3(0, 0, L * 0.42) + out * L * (0.10 - 0.30 * bow) - Vector3(s * 34.0, 0, 0) * u(o)
	return Eater._line(from, c, e, foot, FULL, float(o.t), 9.0 * u(o) * bow, i * 1.7)

## A hanging arm. o.turn: how far round the crown has gone; o.whirl 0..1: how far it has flung them out; o.reach: how far that is.
static func tent(o: Dictionary, i: int) -> Array:
	var a: float = (i + 0.5) / TENTS * TAU + float(o.get("turn", 0.0))
	var w: float = o.get("whirl", 0.0)
	var t: float = o.t
	var L: float = [330.0, 270.0, 360.0, 300.0, 250.0][i % 5] * u(o) / 2.0
	var from := rim(o, a, R + 52.0, -34.0)
	var out := Vector3(cos(a), sin(a), 0.0)
	var side := Vector3(-out.y, out.x, 0.0)
	var lag: Vector3 = o.get("lag", Vector3.ZERO)
	var sway := out * 0.10 * sin(t * 0.9 + i * 2.1) + side * 0.13 * sin(t * 0.7 + i * 1.3)
	var hang := Vector3(0, 0, -1.0) + sway + lag
	var rest := from + hang * L
	var far := (o.p as Vector3) + Vector3(0, 0, -(o.p as Vector3).z + 8.0)
	var flung := far + out.rotated(Vector3(0, 0, 1), -0.45) * float(o.get("reach", 600.0))
	var tip := rest.lerp(flung, w)
	var mid1 := (from + hang * L * 0.33 + out * L * 0.16).lerp(from + out * L * 0.35 + Vector3(0, 0, -L * 0.25), w)
	var mid2 := (from + hang * L * 0.70 + out * L * 0.10 + side * L * 0.14 * sin(t * 0.8 + i)).lerp(tip.lerp(from, 0.30) + side * 70.0 - Vector3(0, 0, L * 0.12), w)
	return Eater._line(from, mid1, mid2, tip, KNOTS, t, 9.0 * u(o) * (1.0 - 0.6 * w), i * 1.3)

static func _bent(v, what: String, kind: String, line: Array, thick: float, zc: float, order: float, flash := 0.0):
	Eater.bent(v, N + what, float(LONG[kind]), line, thick, zc, order, flash)

## Draws it. o: p (the middle of its dome's foot), way (Eater.frame()), scale, sq, t, fill, flash, turn, whirl, reach, lag,
## crown ([how wide each plate stands: -1 shut over the dome, 0 at rest, 1 flung open; or null, gone]),
## arms ([{line, dead, gild, hot, gulps: [0 down .. 1 up]}]), glow (how hot it burns), empty (it has none left).
static func draw(v, o: Dictionary):
	var p: Vector3 = o.p
	var w: Basis = o.way
	var s: float = o.get("scale", 1.0)
	var t: float = o.t
	var fl: float = o.get("flash", 0.0)
	var k := pull(o)
	var way := Basis(w.x * k.x, w.y * k.y, w.z * k.y)
	var base := p.y + p.z / maxf(v.view_tan, 0.05)
	var turn: float = o.get("turn", 0.0)
	for i in range(CURLS.size()):                                # the short ones round its back
		var a: float = CURLS[i] + turn
		var out := w.y * cos(a) + w.z * sin(a)
		var up := (w.x - out * (0.30 + 0.10 * sin(t * 0.9 + i * 1.9)) + out.cross(w.x) * 0.12 * sin(t * 0.7 + i * 2.7)).normalized()
		if o.get("whirl", 0.0) < 0.3:
			v.put_limb(N + "curl_%d" % (i % 2), rim(o, a, R + 50.0, -26.0), Basis(up, out.cross(up).normalized(), up.cross(out.cross(up).normalized())), Vector3(56, 0, 15), s * 1.15, 0.0, base - 80.0 + i)
	var arms: Array = o.get("arms", [])
	for i in range(arms.size()):
		_drinks(v, o, i, arms[i], s, base)
	_crown(v, o, base - 60.0, s, fl, false)
	v.put_limb(N + "hub", spot(o, -36.0, 0, 0), way, Vector3(0, 0, 105), s, fl, base - 46.0)
	v.glass = true
	v.put_limb(N + "dome_b", p, way, Vector3(-60, 0, R + 4.0), s, fl, base - 40.0)
	v.glass = false
	if not bool(o.get("empty", false)):
		var a := t * 0.10
		var swirl := Basis(way.x * (1.0 + 0.02 * sin(t * 2.1)), way.y * cos(a) + way.z * sin(a), way.z * cos(a) - way.y * sin(a))
		v.put_limb(N + "melt", spot(o, 1.0, 0, 0), swirl, Vector3(-54.8, 0, R * 0.9), s * 0.99, maxf(fl, 0.55 * float(o.get("glow", 0.0))), base - 34.0, -INF, level(float(o.get("fill", 0.0))) - 54.8)
	v.glass = true
	v.put_limb(N + "dome_f", p, way, Vector3(-60, 0, 0), s, fl, base - 28.0)
	v.glass = false
	_crown(v, o, base - 20.0, s, fl, true)
	for i in range(TENTS):
		var line := tent(o, i)
		_bent(v, "tent", "tent", line, s * 1.25, 10.0, base - 52.0 + i * 0.1 if float(o.get("whirl", 0.0)) < 0.3 else v.near(line[KNOTS / 2]) - 30.0)      # (at rest behind the arms you shoot at)

static func _crown(v, o: Dictionary, order: float, s: float, fl: float, front: bool):
	var crown: Array = o.get("crown", [])
	var w: Basis = o.way
	for i in range(PLATES):
		var a := (i + 0.5) / PLATES * TAU + float(o.get("turn", 0.0))
		if (sin(a) > 0.0) != front:
			continue
		var c = crown[i] if i < crown.size() else 0.0
		if c == null:
			continue
		var n := (i * 7) % PLATES
		for j in range((o.get("arms", []) as Array).size()):          # they lift off the arms it drinks with
			var off := angle_difference(a, float(o.get("roots", ROOTS)[j]))
			c = float(c) + 0.75 * float(o.arms[j].get("gild", 0.0)) * exp(-off * off / 0.12)
		c = minf(float(c), 1.1)
		var droop := (0.86 + 2.15 * float(c) if float(c) < 0.0 else 0.86 - 0.70 * float(c)) + 0.05 * sin(float(o.t) * 1.1 + n)
		var out := w.y * cos(a) + w.z * sin(a)
		var x := out * cos(droop) - w.x * sin(droop)
		var z := w.x * cos(droop) + out * sin(droop)
		# those nearest you lie over those at the sides
		v.put_limb(N + "plate_%d" % (i % 2), rim(o, a, R * 0.93, 1.0), Basis(x, z.cross(x), z), Vector3(-56, 0, 20), s * (1.02 if i % 2 == 0 else 0.93), fl, order + 14.0 * sin(a) + (0.5 if i % 2 == 0 else 0.0))

static func _drinks(v, o: Dictionary, i: int, A: Dictionary, s: float, base: float):
	var line: Array = A.line
	if line.size() < FULL:
		return
	if bool(A.get("dead", false)):
		var y := ((line[3] as Vector3) - (line[0] as Vector3)).normalized()
		var x := y.cross(Vector3(0, 0.3, 1)).normalized()
		v.put_limb(N + "stump", line[0], Basis(x, y, x.cross(y)), Vector3(0, -36, 20), s, 0.0, v.near(line[2]) - 40.0)
		y = ((line[-4] as Vector3) - (line[-1] as Vector3)).normalized()
		x = y.cross(Vector3(0, 0.3, 1)).normalized()
		v.put_limb(N + "stump", line[-1], Basis(x, y, x.cross(y)), Vector3(0, -36, 20), s * 0.8, 0.0, v.near(line[-2]))
		return
	var hot := float(A.get("hot", 0.0))
	v.gild = float(A.get("gild", 0.0))
	_bent(v, "arm_a", "arm", line.slice(0, KNOTS), s, 20.0, v.near(line[KNOTS / 2]) - 40.0, hot)
	_bent(v, "arm_b", "arm", line.slice(KNOTS - 1, FULL), s, 20.0, maxf(v.near(line[KNOTS + KNOTS / 2]), base + 4.0 + i), hot)
	v.gild *= 0.7
	for g in A.get("gulps", []):                                 # what it swallows, on its way up
		var f := (1.0 - clampf(float(g), 0.0, 1.0)) * (FULL - 1)
		var j := clampi(int(f), 1, FULL - 3)
		var at := (line[j] as Vector3).lerp(line[j + 1], f - j if f >= j and f <= j + 1 else 0.0)
		var y := ((line[j + 1] as Vector3) - (line[j - 1] as Vector3)).normalized()
		var x := y.cross(Vector3(0, 0.3, 1)).normalized()
		var big := sin(clampf(float(g), 0.02, 0.98) * PI)
		v.put_limb(N + "bulge", at, Basis(x * 0.9, y * 1.8, x.cross(y)), Vector3(0, 0, 24), s * (0.32 + 0.22 * big), 0.0, (v.near(line[KNOTS / 2]) - 39.0 if j < KNOTS else maxf(v.near(line[KNOTS + KNOTS / 2]), base + 4.0 + i) + 0.5))
	v.gild = 0.0
