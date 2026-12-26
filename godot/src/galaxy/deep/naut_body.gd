extends RefCounted
## The Black hole nautilus's body: a coiled shell lying flat, a pane of light in
## each of its rooms, a head that draws back into its mouth, and arms that are one
## bent model each (art/bent.gd). deep/nautilus.gd says where it is and what its
## arms do; this only draws it. Models: art/voxel/pipeline/giant_nautilus.py.
## Positions are (x, y, height), world units; the shell's own are the model's
## voxels, from the middle of its coil, looking along x, its mouth on the -y side (a
## model's own +y is the game's -y).

const Limbs := preload("res://src/art/limbs.gd")
const Bent := preload("res://src/art/bent.gd")
const N := "vx_dp_naut_"
const VOX := 1.5
const ROOMS := 9
const R := 137.0 * VOX            # as far as it reaches, on its mouth's side
const MOUTH := -91.66              # the middle of its mouth, along y
const TALL := 50.0
const CX := [-128.0, -31.0, 67.0]
const CY := [91.0, -24.0, -140.0]
## Where each room's pane goes (giant_nautilus.py prints them, y the other way); the last is the heart.
const PANES := [Vector3(-69.52, -30.03, 21.53), Vector3(-66.22, 21.95, 18.6), Vector3(-39.55, 50.0, 16.15), Vector3(4.45, 53.85, 13.94), Vector3(34.43, 39.0, 12.04),
	Vector3(42.68, 6.55, 10.36), Vector3(34.98, -21.78, 8.87), Vector3(13.25, -32.5, 7.62), Vector3(-12.32, -30.3, 6.17), Vector3(-6.82, -1.15, 0.0)]
const ARMS := 18
const KNOTS := 13                 # points of an arm's line, an even number of lengths
const LONG := {"arm": 116.0, "long": 176.0}
const BLUE := Color(0.32, 0.86, 1.0)

## How far its shell reaches at an angle from its own nose, in voxels: the outer
## turn of the coil, widest at its mouth.
static func reach(a: float) -> float:
	return 137.0 * exp(-0.161 * fposmod(-a - PI * 0.5, TAU))

## A place on it, given in its own voxels, in the world.
static func spot(o: Dictionary, q: Vector3) -> Vector3:
	return (o.p as Vector3) + (o.way as Basis) * q * VOX * float(o.get("scale", 1.0))

## Its mouth, moved in or out as its head is.
static func mouth(o: Dictionary, x := 0.0) -> Vector3:
	return spot(o, Vector3(x - 74.0 * float(o.get("tuck", 0.0)), MOUTH, 0.0))

## The line of an ordinary arm, from its root to its point.
## pose: flare 0 streaming ahead .. 1 spread like a hand, drag (Vector2: how the
## way it moves pulls them, in its own directions), live (how much they stir).
static func arm_line(o: Dictionary, i: int, t: float) -> Array:
	var u := i * 2.39996
	var ring := sqrt((i + 0.6) / ARMS)
	var y0 := cos(u) * 27.0 * ring - 5.0
	var z0 := sin(u) * 23.0 * ring - 4.0
	var flare: float = o.get("flare", 0.0)
	var drag: Vector2 = o.get("drag", Vector2.ZERO)
	var live: float = o.get("live", 1.0)
	var tuck: float = o.get("tuck", 0.0)
	var l := (88.0 + 46.0 * fposmod(i * 0.618, 1.0)) * (1.0 - 0.95 * tuck)
	var side := Vector2(cos(u), sin(u))
	var out: Array = []
	for k in range(KNOTS):
		var f := float(k) / (KNOTS - 1)
		var x := 24.0 + l * f * (1.0 - 0.42 * flare * f) - drag.x * 46.0 * f * f
		var y := y0 * (1.0 + 0.9 * f) + side.x * (18.0 + 74.0 * flare) * f * f - drag.y * 60.0 * f * f
		var z := z0 * (1.0 + 0.5 * f) + side.y * (10.0 + 40.0 * flare) * f * f
		y += 17.0 * live * f * sin(t * 1.5 + i * 1.71 - 3.4 * f) + 7.0 * f * f * sin(t * 2.9 + i * 2.3 - 5.0 * f)
		z += 9.0 * live * f * sin(t * 1.9 + i * 2.33 - 2.8 * f)
		out.append(mouth(o) + (o.way as Basis) * Vector3(x, y, z) * VOX * float(o.get("scale", 1.0)))
	return out

## One of the two long ones: to a place in the world, with a bow in it, or
## (to = null) held out ahead. back: 0..1, drawn back over its shell to strike.
static func long_line(o: Dictionary, s: float, t: float, to = null, bow := 0.0, back := 0.0) -> Array:
	var w: Basis = o.way
	var k := VOX * float(o.get("scale", 1.0))
	var a := mouth(o) + w * Vector3(24.0, -4.0 + 14.0 * s, 8.0) * k
	var tuck: float = o.get("tuck", 0.0)
	var drag: Vector2 = o.get("drag", Vector2.ZERO)
	var rest := mouth(o) + w * Vector3(24.0 + 168.0 * (1.0 - 0.85 * tuck) - drag.x * 60.0, -4.0 + 58.0 * s + 20.0 * sin(t * 0.9 + s) - drag.y * 90.0, 10.0 + 12.0 * sin(t * 1.3 + s * 2.0)) * k
	var cock := mouth(o) + w * Vector3(-46.0, -4.0 + (40.0 if s > 0.0 else -118.0), 96.0) * k
	var b: Vector3 = rest.lerp(cock, back) if to == null else to
	var d := b - a
	var side := Vector3(-d.y, d.x, 0.0).normalized()
	var out: Array = []
	for i in range(KNOTS):
		var f := float(i) / (KNOTS - 1)
		var e := sin(f * PI)
		var p := a + d * f + side * (bow * e + 0.10 * d.length() * s * e * (1.0 if to == null else 0.0) + 9.0 * sin(t * 4.0 - f * 7.0 + s) * e)
		p.z += (0.34 * back * d.length() + 14.0) * e
		out.append(p)
	return out

## A line drawn as one bent model.
static func _arm(v, what: String, kind: String, line: Array, thick: float, zc: float, order: float, flash := 0.0):
	var m = v.sprite(N + what)
	if m == null:
		return
	var a: Vector3 = line[0]
	var b: Vector3 = line[-1]
	var y := b - a
	if y.length() < 8.0:
		return
	y = y.normalized()
	var x := y.cross(Vector3(0, 0, 1))
	x = x.normalized() if x.length() > 0.05 else Vector3(1, 0, 0)
	var way := Basis(x, y, x.cross(y))
	var half := KNOTS / 2
	var mid: Vector3 = line[half]
	var f := 1.0 / float(m.get("fine", 1.0))
	var u := f / (VOX * thick)
	var along: float = LONG[kind] / (KNOTS - 1) * f
	var sides: Array = [[], []]
	for k in range(2):
		var was := -0.3
		for i in range(half + 1):
			var q: Vector3 = (line[half + (i if k == 1 else -i)] as Vector3) - mid
			was = maxf(was + 0.3, q.dot(way.y) * u * (1.0 if k == 1 else -1.0))      # it never doubles back
			sides[k].append([i * along, was, q.dot(way.z) * u, 0.0, q.dot(way.x) * u])
	var none := [0.0, 0.0, 0.0]
	v.put_limb(N + what, mid, way, Vector3(0, 0, zc), thick, flash, order, -INF, INF, 0.0, Bent.bend(Vector3(float(m.w), float(m.h), float(m.depth)), zc * f, sides, {"veins": [none, none]}))

## Draws it. o: p, way, scale, tuck (0 out .. 1 drawn in), lit (a room each: under 0
## broken, 0 shut .. 1 open), gild {room: 0..1}, heart (0..1), flash, hot {room: 0..1}, arms (a line
## each), longs (two lines), t.
static func draw(v, o: Dictionary):
	var p: Vector3 = o.p
	var w: Basis = o.way
	var s: float = o.get("scale", 1.0)
	var flash: float = o.get("flash", 0.0)
	var base := p.y + p.z / maxf(v.view_tan, 0.05)
	var ahead := w.x.y > 0.12                                    # it looks towards you: its head is in front of its shell
	var face := base + (60.0 if ahead else -60.0)
	var order := func(i: int): return face + (4.0 + i * 0.1) * (1.0 if ahead else -1.0)
	var arms: Array = o.get("arms", [])
	for i in range(arms.size() if float(o.get("tuck", 0.0)) < 0.85 else 0):
		_arm(v, "arm_%d" % (i % 3), "arm", arms[i], s * (0.95 + 0.25 * fposmod(i * 0.41, 1.0)), 7.0, order.call(i), flash)
	var longs: Array = o.get("longs", [])
	for i in range(longs.size() if float(o.get("tuck", 0.0)) < 0.85 else 0):
		_arm(v, "long", "long", longs[i], s, 12.0, order.call(24 + i), maxf(flash, float((o.get("hot", {}) as Dictionary).get(20 + i, 0.0))))
	v.put_limb(N + "head", mouth(o), w, Vector3(-30, 0, 54), s, flash, face)
	for i in range(8):
		var a := i % 2
		var b := (i % 4) / 2
		var low := i >= 4
		var c := Vector3((float(CX[a]) + float(CX[a + 1])) * 0.5, (float(CY[b]) + float(CY[b + 1])) * 0.5, 0.0)
		var by: float = base - 20.0 if low else base
		v.put_limb(N + "shell_%d" % i, p, w, Vector3(-c.x, -c.y, TALL if low else 0.0), s, flash, by + (w * c).y * 0.01)
	var lit: Array = o.get("lit", [])
	var gild: Dictionary = o.get("gild", {})
	for i in range(lit.size()):
		var k := float(lit[i])
		if k < 0.0:
			continue
		var q: Vector3 = PANES[i]
		v.gild = float(gild.get(i, 0.0))
		v.put_limb(N + ("room_%d" if k > 0.45 else "dim_%d") % i, p, w, Vector3(-q.x, -q.y, -q.z), s, maxf(flash, float((o.get("hot", {}) as Dictionary).get(i, 0.0))), base + 6.0 + i * 0.1)
	v.gild = 0.0
	if float(o.get("heart", 1.0)) > 0.3:
		var q: Vector3 = PANES[ROOMS]
		v.put_limb(N + "heart", p, w, Vector3(-q.x, -q.y, -q.z), s, flash, base + 7.0)
