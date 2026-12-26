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
const ARMS := 13
const KNOTS := 13                 # points of an arm's line, an even number of lengths (a long one is two such)
const LONG := {"arm": 116.0, "long": 88.0}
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

## Where an ordinary arm wants to be, from its root to its point; nautilus.gd
## lets the arm itself trail after that (`_limp`). It is laid out as an angle
## that changes along its length, so it bends and never stretches.
## pose: flare 0 ahead .. 1 spread like a hand, claw 0..1 (its points hooked in),
## gather 0..1 (all of them drawn into one point ahead), live (how much they stir).
static func arm_line(o: Dictionary, i: int, t: float) -> Array:
	var u := i * 2.39996
	var ring := sqrt((i + 0.6) / ARMS)
	var s: float = VOX * float(o.get("scale", 1.0))
	var flare: float = o.get("flare", 0.0)
	var claw: float = o.get("claw", 0.0)
	var gather: float = o.get("gather", 0.0)
	var live: float = o.get("live", 1.0)
	var tuck: float = o.get("tuck", 0.0)
	var own := fposmod(i * 0.618, 1.0)
	var l := (108.0 + 84.0 * own) * (1.0 - 0.95 * tuck)
	var root := (0.14 + 0.62 * ring + 0.75 * flare * (0.55 + 0.45 * ring)) * (1.0 - 0.9 * gather)
	var curl := ((-0.70 if i % 3 != 0 else 0.55) * (0.5 + own) * (1.0 - 0.6 * flare) - 1.5 * claw) * (1.0 - 0.85 * gather)
	var w: Basis = o.way
	var p := mouth(o) + w * Vector3(24.0, cos(u) * 27.0 * ring - 5.0, sin(u) * 23.0 * ring - 4.0) * s
	var out: Array = [p]
	var step_ := l / (KNOTS - 1) * s
	for k in range(1, KNOTS):
		var f := (k - 0.5) / (KNOTS - 1)
		# a slow wave runs out along each, no two in step
		var b := root * (1.0 - 0.35 * f) + curl * f * f + live * (0.08 + 0.40 * f) * sin(t * (1.05 + 0.5 * own) + i * 1.71 - 4.2 * f)
		var turn := u + 0.75 * live * f * sin(t * 0.63 + i * 2.33 - 2.0 * f)
		p += w * Vector3(cos(b), sin(b) * cos(turn), sin(b) * sin(turn) * 0.8) * step_
		out.append(p)
	return out

static func _bow(a: Vector3, b: Vector3, c: Vector3, d: Vector3, f: float) -> Vector3:
	var e := 1.0 - f
	return a * (e * e * e) + b * (3.0 * e * e * f) + c * (3.0 * e * f * f) + d * (f * f * f)

## One of the two long ones, 2 * KNOTS - 1 points. At rest they hang ahead of it
## in a slow S; back 0..1: coiled back over its shell, to strike; to, k: thrown out
## at a place, k 0..1 of the way there. A throw runs out along the arm: its root
## goes first and its club last, over the top.
static func long_line(o: Dictionary, s: float, t: float, to = null, k := 0.0, back := 0.0, bow := 0.0) -> Array:
	var w: Basis = o.way
	var u := VOX * float(o.get("scale", 1.0))
	var m := mouth(o)
	var tuck: float = o.get("tuck", 0.0)
	var gather: float = o.get("gather", 0.0)
	var a := m + w * Vector3(24.0, -4.0 + 14.0 * s, 8.0) * u
	var long := 1.0 - 0.9 * tuck
	var sway := sin(t * 0.8 + s * 1.3)
	var rest := [m + w * Vector3(24.0 + 62.0 * long, -4.0 + (62.0 * (1.0 - gather) + 10.0 * sway) * s, 16.0) * u,
		m + w * Vector3(24.0 + 118.0 * long, -4.0 + (74.0 * (1.0 - gather) - 26.0 * sway) * s, 26.0 + 12.0 * sway) * u,
		m + w * Vector3(24.0 + (150.0 + 34.0 * gather) * long, -4.0 + (12.0 + 34.0 * sway * (1.0 - gather)) * s, 6.0 + 14.0 * sin(t * 1.1 + s)) * u]
	# drawn back like a scorpion's tail, the club held high: one out beside its
	# head, the other over its own rooms
	var tremble := 5.0 * sin(t * 9.0) * back
	var cock := [m + w * Vector3(78.0, 96.0, 30.0) * u, m + w * Vector3(4.0, 214.0, 84.0) * u, m + w * Vector3(-52.0, 92.0 + tremble, 74.0) * u] if s > 0.0 else [
		m + w * Vector3(66.0, -96.0, 24.0) * u, m + w * Vector3(-60.0, -168.0, 60.0) * u, m + w * Vector3(-112.0, -66.0 + tremble, 70.0) * u]
	var c: Array = [0, 1, 2].map(func(i): return (rest[i] as Vector3).lerp(cock[i], back))
	var out: Array = []
	var n := 2 * KNOTS - 1
	var d := Vector3.ZERO
	var side := Vector3.ZERO
	if to != null:
		d = (to as Vector3) - a
		side = Vector3(-d.y, d.x, 0.0).normalized()
	for i in range(n):
		var f := float(i) / (n - 1)
		var p := _bow(a, c[0], c[1], c[2], f)
		p += w * Vector3(0.0, sin(t * 2.3 - f * 7.0 + s * 2.0), 0.0) * 5.0 * u * f * (1.0 - back)
		if to != null:
			var e := smoothstep(0.0, 1.0, clampf(k * 1.75 - 0.75 * f, 0.0, 1.0))
			var there := a + d * f + side * (bow * sin(f * PI) + 16.0 * (1.0 - k) * sin(f * 9.0 - k * 8.0)) + Vector3(0, 0, 18.0 * sin(f * PI))
			p = p.lerp(there, e)
			p.z += 104.0 * float(o.get("scale", 1.0)) * sin(e * PI) * f                    # its club comes over the top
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

## Draws it. o: p, way, scale, tuck (0 out .. 1 drawn in), cocked (which long one lies over its shell), lit (a room each: under 0
## broken, 0 shut .. 1 open), shut (its eye), gild {room: 0..1}, heart (0..1), flash, hot {room: 0..1}, arms (a line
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
	var what := str(o.get("only", ""))                          # "shell" or "limbs": the one may be down in the gas, the other out of it
	if what != "shell":
		_limbs(v, o, base, face, order, flash)
	if what != "limbs":
		_shell(v, o, base, flash)

static func _limbs(v, o: Dictionary, base: float, face: float, order: Callable, flash: float):
	var p: Vector3 = o.p
	var w: Basis = o.way
	var s: float = o.get("scale", 1.0)
	var arms: Array = o.get("arms", [])
	for i in range(arms.size() if float(o.get("tuck", 0.0)) < 0.85 else 0):
		_arm(v, "arm_%d" % (i % 3), "arm", arms[i], s * (1.15 + 0.40 * fposmod(i * 0.41, 1.0)), 7.0, order.call(i), flash)
	var longs: Array = o.get("longs", [])
	for i in range(longs.size() if float(o.get("tuck", 0.0)) < 0.85 else 0):
		var L: Array = longs[i]
		for h in range(2):
			var part := L.slice(h * (KNOTS - 1), (h + 1) * (KNOTS - 1) + 1)
			_arm(v, "long_a" if h == 0 else "long_b", "long", part, s * 1.45, 12.0, base + 90.0 + h if bool((o.get("cocked", [false, false]) as Array)[i]) else order.call(24 + i * 2 + h), flash)
	v.put_limb(N + ("head_shut" if o.get("shut", false) else "head"), mouth(o), w, Vector3(-30, 0, 54), s, flash, face)

static func _shell(v, o: Dictionary, base: float, flash: float):
	var p: Vector3 = o.p
	var w: Basis = o.way
	var s: float = o.get("scale", 1.0)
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
