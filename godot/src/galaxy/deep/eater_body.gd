extends RefCounted
## The Ship eater's body: a bell of clear skin in two halves with all it has
## swallowed between them, threads round its rim, six frilled mouth arms and six
## long ones that are bent models (art/bent.gd). deep/ship_eater.gd says where it
## is and what its arms do; this only draws it. Models:
## art/voxel/pipeline/giant_shipeater.py.
##
## Places are (x, y, height) in the world. Its own are (along its axis from the
## rim to the top, to its side, towards the camera), in voxels: a bell is the same
## all the way round, so it is always drawn with its clear half to you.

const Limbs := preload("res://src/art/limbs.gd")
const Bent := preload("res://src/art/bent.gd")
const N := "vx_dp_eater_"
const VOX := 1.5
const R := 130.0                  # half as wide as its bell is, in voxels
const TALL := 146.0
const KNOTS := 13
const FULL := 2 * KNOTS - 1       # points of a long arm's line
const LONG := {"long": 150.0, "mouth": 190.0, "thin": 170.0}
const ARMS := 6
const MOUTHS := 6
const THINS := 6
## Where round the rim each long arm is rooted (0 its right, PI / 2 towards you): two by two, left and right.
const ROOTS := [2.35, 0.79, 2.85, 0.29, 3.75, -0.61]
const KNOT := 14                  # where on an arm's line its light is
const HAIRS := 18
const SLACK := 330.0               # as long as a long arm likes to be, in voxels of it
const INSIDE := "vx_ship_halberd"

## How much height shifts a thing up the picture: as the camera last drew it (core/cameras.gd DEEP).
static var tilt := 0.7813

## Its axis for a lean to the right and a nod (over 0: its mouth comes round to you), in radians.
static func axis(lean: float, nod: float) -> Vector3:
	var up := Vector3(sin(lean), -0.788 * cos(lean), 0.616 * cos(lean))
	return (up * cos(nod) - Vector3(0, 0.616, 0.788) * sin(nod)).normalized()

static func frame(ax: Vector3) -> Basis:
	var c := Vector3(0, 0.616, 0.788)
	var f := c - ax * c.dot(ax)
	f = f.normalized() if f.length() > 0.02 else Vector3(0, -0.788, 0.616)
	return Basis(ax, f.cross(ax).normalized(), f)

static func u(o: Dictionary) -> float:
	return VOX * float(o.get("scale", 1.0))

## How it is drawn out (along) and in (across) by a stroke, sq -1..1.
static func pull(o: Dictionary) -> Vector2:
	var sq: float = o.get("sq", 0.0)
	return Vector2(1.0 + 0.13 * sq, 1.0 - 0.15 * sq) * float(o.get("full", 1.0))

static func spot(o: Dictionary, x: float, side: float, out: float) -> Vector3:
	var b: Basis = o.way
	var k := pull(o)
	return (o.p as Vector3) + (b.x * x * k.x + (b.y * side + b.z * out) * k.y) * u(o)

static func rim(o: Dictionary, a: float, x := 0.0) -> Vector3:
	return spot(o, x, cos(a) * R * 0.94, sin(a) * R * 0.94)

## Its stomach's two sides.
static func lobe(o: Dictionary, i: int) -> Vector3:
	return spot(o, 74.0, -46.0 if i == 0 else 46.0, 0.0)

static func mouth(o: Dictionary) -> Vector3:
	return spot(o, -34.0, 0.0, 0.0)

static func flat(p: Vector3) -> Vector2:
	return Vector2(p.x, p.y - p.z * tilt)

static func bow(a: Vector3, b: Vector3, c: Vector3, d: Vector3, f: float) -> Vector3:
	var e := 1.0 - f
	return a * (e * e * e) + b * (3.0 * e * e * f) + c * (3.0 * e * f * f) + d * (f * f * f)

## A line of points drawn as one bent model.
static func _arm(v, what: String, kind: String, line: Array, thick: float, zc: float, order: float, flash := 0.0):
	bent(v, N + what, float(LONG[kind]), line, thick, zc, order, flash)

## The same for any model of KNOTS points (drinker_body.gd too); long: its length in voxels.
static func bent(v, what: String, long: float, line: Array, thick: float, zc: float, order: float, flash := 0.0):
	tilt = v.view_tan
	var m = v.sprite(what)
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
	var k_ := f / (VOX * thick)
	var along: float = long / (KNOTS - 1) * f
	var sides: Array = [[], []]
	for k in range(2):
		var was := -0.3
		for i in range(half + 1):
			var q: Vector3 = (line[half + (i if k == 1 else -i)] as Vector3) - mid
			was = maxf(was + 0.3, q.dot(way.y) * k_ * (1.0 if k == 1 else -1.0))
			sides[k].append([i * along, was, q.dot(way.z) * k_, 0.0, q.dot(way.x) * k_])
	var none := [0.0, 0.0, 0.0]
	v.put_limb(what, mid, way, Vector3(0, 0, zc), thick, flash, order, -INF, INF, 0.0, Bent.bend(Vector3(float(m.w), float(m.h), float(m.depth)), zc * f, sides, {"veins": [none, none]}))

## A wreck: a model, its middle, size, how it has turned; k: how strongly it is lit up as it is hit.
static func hulk(v, w: Dictionary, p: Vector3, flash := 0.0, order = null):
	var a := float(w.turn)
	var b := float(w.get("roll", 0.0))
	v.put_limb(str(w.m), p, Limbs.aim(Vector3(cos(a), sin(a), 0.22 * sin(b)), Vector3(0.0, 0.42 * sin(b), 1.0)), Vector3(0, 0, 15), float(w.s), flash, order)

## Draws it. o: p (the middle of its rim), way (frame()), scale, sq, full (how blown up it is), t, lag (how its threads trail),
## arms ([{line, dead, hulk, gild, hot}]), mouths, thins (lines), lobes ([{on, gild, hot}]), ship (0..1 how far out it has come, under 0
## gone), flash.
static func draw(v, o: Dictionary):
	var p: Vector3 = o.p
	var w: Basis = o.way
	var s: float = o.get("scale", 1.0)
	var t: float = o.t
	var fl: float = o.get("flash", 0.0)
	var k := pull(o)
	var way := Basis(w.x * k.x, w.y * k.y, w.z * k.y)
	var base := p.y + p.z / maxf(v.view_tan, 0.05)
	var lag: Vector3 = o.get("lag", Vector3.ZERO)
	var arms: Array = o.get("arms", [])
	for i in range(arms.size()):                                 # those rooted at its back
		if sin(ROOTS[i]) < 0.0:
			_limb(v, o, arms[i], base - 40.0 + i, s)
	_hair(v, o, t, lag, s, base - 34.0, false)
	v.glass = true
	v.put_limb(N + "bell_b", p, way, Vector3(-65, 0, R + 4.0), s, fl, base - 32.0)
	v.glass = false
	var lobes: Array = o.get("lobes", [])
	for i in range(lobes.size()):
		var L: Dictionary = lobes[i]
		var g := 1.0 + 0.05 * sin(t * 2.6 + i * 1.7) + 0.10 * float(o.get("fat", 0.0))
		v.gild = float(L.get("gild", 0.0)) if bool(L.on) else 0.0
		v.put_limb(N + ("lobe_%d" % i if bool(L.on) else "lobe_x"), lobe(o, i), way, Vector3(0, 0, 27), s * g * 1.22, maxf(fl, float(L.get("hot", 0.0))), base - 30.0 + i)
	v.gild = 0.0
	var out: float = o.get("ship", 0.0)
	if out >= 0.0:                                               # the last one it ate
		var a := 0.42 + 0.16 * sin(t * 0.37)
		var nose := (w.y * cos(a) + w.x * sin(a)).normalized()
		var at := spot(o, 66.0 + 5.0 * sin(t * 0.8) - 330.0 * out, 6.0 * sin(t * 0.5) + 60.0 * out, 56.0)
		v.put_limb(INSIDE, at, Limbs.aim(nose, (w.z + w.x * 0.25 * sin(t * 0.6)).normalized()), Vector3(0, 0, 16), s * (0.92 + 0.10 * out), 0.0, base + (-26.0 if out < 0.25 else 30.0))
	v.put_limb(N + "hub", spot(o, -4.0, 0, 0), way, Vector3(0, 0, 36), s, fl, base - 25.0)
	v.glass = true
	v.put_limb(N + "bell_f", p, way, Vector3(-65, 0, 0), s, fl, base - 20.0)
	v.glass = false
	_hair(v, o, t, lag, s, base - 18.0, true)
	var L2: Array = o.get("mouths", [])
	for i in range(L2.size()):
		_arm(v, "mouth_%d" % (i % 2), "mouth", L2[i], s * (1.14 - 0.10 * (i % 3)), 19.0, base - 10.0 + i, fl)
	var L3: Array = o.get("thins", [])
	for i in range(L3.size()):
		_arm(v, "thin", "thin", L3[i], s * 1.3, 4.9, base - 14.0 + i)
	for i in range(arms.size()):
		if sin(ROOTS[i]) >= 0.0:
			_limb(v, o, arms[i], base - 6.0 + i, s)

static func _limb(v, o: Dictionary, A: Dictionary, order: float, s: float):
	var line: Array = A.line
	if line.size() < FULL:
		return
	var thick := s * 1.35
	_arm(v, "long_a", "long", line.slice(0, KNOTS), thick, 11.0, order)
	var at: Vector3 = line[KNOT]
	var y := ((line[KNOT + 1] as Vector3) - (line[KNOT - 1] as Vector3)).normalized()
	var x := y.cross(Vector3(0, 0.3, 1)).normalized()
	var way := Basis(x, y, x.cross(y))
	var near: float = maxf(order, v.near(at))
	if bool(A.get("dead", false)):
		v.put_limb(N + "knot_x", line[KNOTS - 1], way, Vector3(0, 0, 17), s * 1.1, 0.0, order + 0.3)
		return
	_arm(v, "long_b", "long", line.slice(KNOTS - 1, FULL), thick, 11.0, near)
	v.gild = float(A.get("gild", 0.0))
	v.put_limb(N + "knot", at, way, Vector3(0, 0, 17), s * (1.16 + 0.05 * sin(float(o.t) * 5.0 + order)) * (1.0 if v.gild > 0.0 else 0.88), float(A.get("hot", 0.0)), near + 0.3)
	v.gild = 0.0
	var h: Dictionary = A.get("hulk", {})
	if not h.is_empty():
		var tip: Vector3 = line[-1]
		var a := float(h.turn)
		var round_ := Limbs.aim(Vector3(cos(a), sin(a), 0.0), Vector3(0.0, 0.42 * sin(float(h.get("roll", 0.0))), 1.0))
		round_.z *= 0.62                              # (a wreck is flatter than it is wide)
		hulk(v, h, tip, 0.0, v.near(tip) + 1.0)
		v.put_limb(N + "grip", tip, round_, Vector3(0, 0, 2), float(h.r) / 78.0, 0.0, v.near(tip) + 2.0)

static func _hair(v, o: Dictionary, t: float, lag: Vector3, s: float, order: float, front: bool):
	var w: Basis = o.way
	for i in range(HAIRS):
		var a := (i + 0.5) / HAIRS * TAU
		if (sin(a) > 0.0) != front:
			continue
		var out := w.y * cos(a) + w.z * sin(a)
		var sq: float = o.get("sq", 0.0)
		var up := (w.x + out * (-0.16 + 0.22 * sq + 0.10 * sin(t * 1.3 + i * 1.9)) + out.cross(w.x) * 0.10 * sin(t * 1.1 + i * 2.7) + lag * (0.8 + 0.2 * sin(i * 3.1))).normalized()
		var side := out.cross(up).normalized()
		var L: float = [74.0, 96.0, 60.0][i % 3]
		v.put_limb(N + "hair_%d" % (i % 3), rim(o, a, -6.0), Basis(up, side, up.cross(side)), Vector3(L * 0.5, 0, 8), s * 1.15, 0.0, order + i * 0.05)

## The line of long arm i from its root to a tip, sagging and swaying; `lift` raises its middle.
static func arm(o: Dictionary, i: int, tip: Vector3, lift := 0.0, sway := 0.0) -> Array:
	var from := rim(o, ROOTS[i], -4.0)
	var ax: Vector3 = (o.way as Basis).x
	var out := (from - spot(o, 0.0, 0.0, 0.0)).normalized()
	var L := from.distance_to(tip)
	var spare := sqrt(maxf(0.0, pow(SLACK * u(o), 2.0) - L * L)) * 0.36     # (it doesn't get shorter: it bows out)
	out += Vector3(0, 0.5 * maxf(0.0, 1.0 - L / (SLACK * u(o))), 0)
	var a := from + (out * 0.42 - ax * 0.30) * L + out * spare + Vector3(0, 0, lift * 0.6)
	var b := tip + (out * 0.30 - ax * 0.10).lerp((from - tip).normalized(), 0.35) * L * 0.45 + out * spare + Vector3(0, 0, lift)
	return _line(from, a, b, tip, FULL, float(o.t), 13.0 * u(o) * (1.0 + sway), i * 1.7)

## A mouth arm or a thin one: down out of its middle, trailing after `lag`.
static func trail(o: Dictionary, a: float, r: float, length: float, lag: Vector3, seed_: float, thick := 1.0) -> Array:
	var from := spot(o, -6.0, cos(a) * R * r, sin(a) * R * r)
	var w: Basis = o.way
	var out := w.y * cos(a) + w.z * sin(a)
	var L := length * u(o) * thick
	var sq: float = o.get("sq", 0.0)
	var to := from - w.x * L * 0.92 + out * L * (0.16 - 0.12 * sq) + lag * L * 0.75
	return _line(from, from - w.x * L * 0.33 + out * L * 0.10, from - w.x * L * 0.66 + out * L * 0.02 + lag * L * 0.25, to, KNOTS, float(o.t), 15.0 * u(o), seed_)

## All its mouth arms and thin ones, none as long as the next.
static func hang(o: Dictionary, lag: Vector3):
	o.mouths = range(MOUTHS).map(func(i): return trail(o, i * TAU / MOUTHS + 0.3, 0.24, [200.0, 168.0, 226.0, 182.0, 214.0, 160.0][i], lag, i * 2.1))
	o.thins = range(THINS).map(func(i): return trail(o, [0.1, 3.04, 0.8, 2.3, 1.3, 1.8][i], 0.9, [250.0, 235.0, 300.0, 285.0, 220.0, 262.0][i], lag * 1.3, i * 1.3))

static func _line(a: Vector3, b: Vector3, c: Vector3, e: Vector3, n: int, t: float, wave: float, seed_: float) -> Array:
	var out: Array = []
	for i in range(n):
		var f := i / float(n - 1)
		var p := bow(a, b, c, e, f)
		var k := wave * sin(f * PI) * (0.5 + f)
		out.append(p + Vector3(sin(f * 7.0 - t * 1.5 + seed_), 0.5 * sin(f * 5.0 - t * 1.1 + seed_ * 2.0), 0.7 * cos(f * 6.0 - t * 1.3 + seed_)) * k)
	return out
