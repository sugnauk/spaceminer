extends RefCounted
## The Sun moth's body: four wings, each one skin that bends as it beats
## (art/bent.gd), a furred chest, a belly in rings, a head that looks at you,
## feelers and legs. deep/sun_moth.gd says how it holds itself; this only draws
## it. Models: art/voxel/pipeline/giant_moth.py.
##
## Places on it are (forward, out to its right, up) in voxels from the middle
## of its chest; places in the world are (x, y, height). A wing's own are
## (forward, out) from its root.

const Limbs := preload("res://src/art/limbs.gd")
const Bent := preload("res://src/art/bent.gd")
const N := "vx_dp_moth_"
const VOX := 1.5
const MID := 5.0
## root on the chest; the middle of its model from there; how long it is.
const WINGS := {
	"fore": {"root": Vector3(20, 8, 6), "mid": Vector2(48, 104), "long": 220.0, "eye": Vector2(15.84, 93.24), "corner": 0.72},
	"hind": {"root": Vector3(-10, 7, 0), "mid": Vector2(-94, 80), "long": 176.0, "eye": Vector2(-47.57, 79.8), "corner": -0.19},
}
const EYES := [["fore", -1], ["fore", 1], ["hind", -1], ["hind", 1]]      # the first four of its six; the others are in its head
const LAMP := Vector3(11, 14, 4)
const HEAD := Vector3(43, 0, 3)
const RINGS := 8
const KNOTS := 13

## A wing: lift (how steeply it leaves the body), curl (more by the tip), fan
## (swept forward, radians), amp and beat (the stroke it is in).
static func wing(o := {}) -> Dictionary:
	var w := {"lift": 0.10, "curl": -0.12, "fan": 0.0, "amp": 0.0, "beat": 0.0}
	w.merge(o, true)
	return w

static func u(o: Dictionary) -> float:
	return VOX * float(o.get("scale", 1.0))

static func spot(o: Dictionary, q: Vector3) -> Vector3:
	return (o.p as Vector3) + (o.way as Basis) * q * u(o)

## How a wing lies now: {root, out, fwd, up, pts: [[how far out, how high], ...], a: [how steep it is there]}, in voxels but for the root.
static func lie(o: Dictionary, kind: String, s: int) -> Dictionary:
	var k: Dictionary = WINGS[kind]
	var w: Dictionary = o.wings[kind][0 if s < 0 else 1]
	var b: Basis = o.way
	var side := b.y * s
	var f := float(w.fan)
	var r: Vector3 = k.root
	var out := {"root": spot(o, Vector3(r.x, r.y * s, r.z)), "out": side * cos(f) + b.x * sin(f), "fwd": b.x * cos(f) - side * sin(f), "up": b.z, "pts": [], "a": [], "l": float(k.long) / (KNOTS - 1)}
	var long: float = k.long
	var y := (float(k.mid.y) - long * 0.5) * cos(float(w.lift))
	var z := (float(k.mid.y) - long * 0.5) * sin(float(w.lift))
	for i in range(KNOTS):
		var e := float(i) / (KNOTS - 1)
		var a: float = float(w.lift) + float(w.curl) * e * e + float(w.amp) * sin(float(w.beat) - e * 1.6) * (0.55 + 0.6 * e)
		out.pts.append(Vector2(y, z))
		out.a.append(a)
		y += cos(a) * float(out.l)
		z += sin(a) * float(out.l)
	return out

## A place on a wing in the world, and which way it faces there: [place, basis].
static func on_wing(o: Dictionary, kind: String, s: int, q: Vector2, high := 0.0) -> Array:
	var w := lie(o, kind, s)
	var k: Dictionary = WINGS[kind]
	var i := clampf((q.y - float(k.mid.y) + float(k.long) * 0.5) / float(w.l), 0.0, KNOTS - 1.001)
	var j := int(i)
	var p: Vector2 = (w.pts[j] as Vector2).lerp(w.pts[j + 1], i - j)
	var a: float = lerpf(w.a[j], w.a[j + 1], i - j)
	var out: Vector3 = w.out * cos(a) + w.up * sin(a)
	var up: Vector3 = w.up * cos(a) - w.out * sin(a)
	return [(w.root as Vector3) + ((w.out as Vector3) * p.x + (w.up as Vector3) * p.y + (w.fwd as Vector3) * q.x + up * high) * u(o), Basis(w.fwd, -out, up)]

## Where eye i of the six is, and the way it faces.
static func eye(o: Dictionary, i: int) -> Array:
	if i < 4:
		return on_wing(o, EYES[i][0], EYES[i][1], WINGS[EYES[i][0]].eye, 1.6)
	var h: Basis = o.look
	var s := -1.0 if i == 4 else 1.0
	return [spot(o, HEAD) + h * Vector3(LAMP.x, LAMP.y * s, LAMP.z) * u(o), h]

static func _wing(v, o: Dictionary, kind: String, s: int, torn: bool, order: float, flash: float):
	var name := N + kind + ("_x" if torn else "")
	var m = v.sprite(name)
	if m == null:
		return
	var k: Dictionary = WINGS[kind]
	var w := lie(o, kind, s)
	var first: Vector2 = w.pts[0]
	var last: Vector2 = w.pts[KNOTS - 1]
	var d := (last - first).normalized()
	var way := Basis(w.fwd, -((w.out as Vector3) * d.x + (w.up as Vector3) * d.y), (w.up as Vector3) * d.x - (w.out as Vector3) * d.y)
	var half := KNOTS / 2
	var mid: Vector2 = w.pts[half]
	var f := 1.0 / float(m.get("fine", 1.0))
	var sides: Array = [[], []]
	for e in range(2):                                       # out to the tip, then in to the root
		var was := -0.2
		for i in range(half + 1):
			var j := half + i if e == 0 else half - i
			var q: Vector2 = (w.pts[j] as Vector2) - mid
			was = maxf(was + 0.2, q.dot(d) * (1.0 if e == 0 else -1.0) * f)
			sides[e].append([i * float(w.l) * f, was, (q.y * d.x - q.x * d.y) * f, 0.0, 0.0])
	var none := [0.0, 0.0, 0.0]
	var at: Vector3 = (w.root as Vector3) + ((w.out as Vector3) * mid.x + (w.up as Vector3) * mid.y) * u(o)
	v.put_limb(name, at, way, Vector3(-float(k.mid.x), 0, MID), float(o.get("scale", 1.0)), flash, order, -INF, INF, 0.0, Bent.bend(Vector3(float(m.w), float(m.h), float(m.depth)), MID * f, sides, {"veins": [none, none]}))

## A feeler: a line from its head, out and round.
static func _horn(v, o: Dictionary, s: float, order: float):
	var m = v.sprite(N + "horn")
	if m == null:
		return
	var h: Basis = o.look
	var t: float = o.t
	var k := u(o)
	var a := spot(o, HEAD) + h * Vector3(8, 7 * s, 15) * k
	var stir := 0.16 * sin(t * 1.7 + s) + 0.05 * sin(t * 7.0 + s * 2.0) + float(o.get("alert", 0.0)) * 0.30
	var b := a + h * Vector3(78.0 + 40.0 * stir, (92.0 - 46.0 * stir) * s, 34.0 + 30.0 * stir) * k
	var y := (a - b).normalized()
	var z := (h.z - y * y.dot(h.z)).normalized()
	var way := Basis(z.cross(-y).normalized() * -s, y, z)
	var f := 1.0 / float(m.get("fine", 1.0))
	var long := a.distance_to(b) / k * f
	var sides: Array = [[], []]
	for e in range(2):
		for i in range(5):
			var g := i / 4.0
			var up := 10.0 * (1.0 - g * g) * f + 3.0 * sin(t * 3.0 - g * 2.0) * g * f
			sides[e].append([g * 69.0 * f, g * long * 0.5, up, 0.0, (1.0 - g * g) * 13.0 * f * -1.0])
	var none := [0.0, 0.0, 0.0]
	v.put_limb(N + "horn", (a + b) * 0.5, way, Vector3(0, 0, 4), float(o.get("scale", 1.0)), 0.0, order, -INF, INF, 0.0, Bent.bend(Vector3(float(m.w), float(m.h), float(m.depth)), 4.0 * f, sides, {"veins": [none, none]}))

static func _leg(v, o: Dictionary, i: int, s: float, order: float):
	var t: float = o.t
	var g: float = o.get("grab", 0.0)
	var a := Vector3([24.0, 8.0, -10.0][i], 12.0 * s, -14)
	var stir := 5.0 * sin(t * 1.3 + i * 2.1 + s)
	var knee := a + Vector3([26.0, 8.0, -20.0][i] + 12.0 * g, (38.0 + 6.0 * i + stir) * s, -10.0 + 14.0 * g)
	var foot := knee + Vector3([34.0, 16.0, -22.0][i] + 20.0 * g, (8.0 - 26.0 * g + stir) * s, -46.0 + 20.0 * g)
	var k: float = o.get("scale", 1.0)
	for q in [["claw", knee, foot, 13.0], ["leg", a, knee, 9.0]]:
		var d: Vector3 = (o.way as Basis) * ((q[2] as Vector3) - (q[1] as Vector3))
		v.put_limb(N + q[0], spot(o, ((q[1] as Vector3) + (q[2] as Vector3)) * 0.5), Limbs.aim(d.normalized(), (o.way as Basis).z), Vector3(0, 0, q[3]), k * d.length() / 60.0, 0.0, order)

## Draws it. o: p, way (its axes), look (its head's), scale, wings {fore: [left,
## right], hind: ...}, eyes (six: under 0 torn out, 0 narrowed .. 1 wide open),
## see (a place in the world its eyes follow), gild {eye: 0..1}, hot {eye: 0..1},
## bend (how its belly trails), alert, grab, flash, t, dark (only its eyes show).
static func draw(v, o: Dictionary):
	var b: Basis = o.way
	var p: Vector3 = o.p
	var k: float = o.get("scale", 1.0)
	var fl: float = o.get("flash", 0.0)
	var eyes: Array = o.eyes
	var base := p.y + p.z / maxf(v.view_tan, 0.05) - 40.0
	var dark: bool = o.get("dark", false)
	var up: bool = float(o.wings.fore[0].lift) > 0.75
	if not dark:
		for i in range(3):
			for s in [-1.0, 1.0]:
				_leg(v, o, i, s, base - 8.0 + i * 0.1)
		_belly(v, o, base + (0.0 if b.x.y > 0.0 else 3.0), fl)
	for kind in ["hind", "fore"]:
		for s in [-1, 1]:
			var i := (0 if kind == "fore" else 2) + (0 if s < 0 else 1)
			var at := base + (2.0 if kind == "hind" else 4.0) + (6.0 if up else 0.0) + (0.4 if s > 0 else 0.0)
			if not dark:
				_wing(v, o, kind, s, float(eyes[i]) < 0.0, at, fl)
			if float(eyes[i]) >= 0.0:
				_eye(v, o, i, at + 0.2)
	if not dark:
		v.put_limb(N + "chest", spot(o, Vector3(2, 0, 2)), b, Vector3(0, 0, 34), k, fl, base + 6.0)
		for s in [-1.0, 1.0]:
			_horn(v, o, s, base + 6.4)
		v.put_limb(N + "head", spot(o, HEAD), o.look, Vector3(0, 0, 38), k, fl, base + 7.0)
	for i in [4, 5]:
		if float(eyes[i]) >= 0.0:
			_eye(v, o, i, base + 7.4)

static func _eye(v, o: Dictionary, i: int, order: float):
	var e := eye(o, i)
	var k: float = o.get("scale", 1.0)
	var open: float = o.eyes[i]
	var hot := maxf(float(o.get("flash", 0.0)), float((o.get("hot", {}) as Dictionary).get(i, 0.0)))
	var way: Basis = e[1]
	var at: Vector3 = e[0]
	v.gild = float((o.get("gild", {}) as Dictionary).get(i, 0.0))
	if i >= 4:
		v.put_limb(N + "lamp", at, way, Vector3(0, 0, 11), k * (0.62 + 0.24 * open), hot, order)
	else:
		v.put_limb(N + ("eye_" if open > 0.35 else "dim_") + ("f" if i < 2 else "h"), at, way, Vector3.ZERO, k, hot, order)
	v.gild = 0.0
	if open <= 0.35 or i >= 4:
		return
	# its pupil, on you
	var see: Vector3 = o.get("see", at + Vector3(0, 100, 0)) - at
	var size: float = 21.0 if i < 2 else 18.0
	var c: float = WINGS.fore.corner if i < 2 else WINGS.hind.corner
	var fwd := way.x
	var out := -way.y
	var x := fwd * sin(c) + out * cos(c)
	var y := fwd * cos(c) - out * sin(c)
	var off := see - way.z * see.dot(way.z)
	off = off.limit_length(120.0) / 120.0
	at += (x * off.dot(x) * 0.42 + y * off.dot(y) * 0.12) * size * u(o) + way.z * 4.4 * u(o)
	v.put_limb(N + "slit", at, Basis(x, y, way.z), Vector3.ZERO, k * size / 21.0 * (1.35 - 0.35 * open), hot, order + 0.05)

static func _belly(v, o: Dictionary, order: float, fl: float):
	var t: float = o.t
	var bend: Vector2 = o.get("bend", Vector2.ZERO)
	var q := Vector3(-24, 0, 1)
	var a := 0.0
	var c := -0.04
	var list: Array = []
	for i in range(RINGS + 1):
		var e := float(i) / RINGS
		a += bend.x * 0.16 + 0.035 * sin(t * 1.4 - e * 3.0)
		c += bend.y * 0.12 - 0.012 + 0.03 * sin(t * 1.1 - e * 2.6)
		var d := Vector3(-cos(a) * cos(c), sin(a) * cos(c), sin(c))
		var s := pow(1.0 - pow(e * 0.90, 2.2), 0.6)
		q += d * 13.5 * lerpf(1.0, 0.72, e)
		list.append([q, -d, s, i])
	for n in range(list.size()):
		var e: Array = list[n if (o.way as Basis).x.y < 0.0 else list.size() - 1 - n]
		var way := Limbs.aim(((o.way as Basis) * (e[1] as Vector3)).normalized(), (o.way as Basis).z)
		var tail: bool = int(e[3]) == RINGS
		v.put_limb(N + ("tuft" if tail else "ring"), spot(o, e[0]), way, Vector3(12, 0, 19) if tail else Vector3(0, 0, 28), float(o.get("scale", 1.0)) * (0.95 if tail else float(e[2])), fl, order + n * 0.05)
