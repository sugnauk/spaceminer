extends RefCounted
## The Chain's body: one long stem that curls round into a ring and in on itself
## at its tail, a small bell on the outside and stinging threads on the inside of
## every length of it, tufts of tiny bells along the tail, and one great bell with
## a mouth at the front. deep/chain.gd (the fight) and flight/drifter.gd (open
## space) say how it lies; this only shapes and draws it. Models:
## art/voxel/pipeline/giant_chain.py.
##
## Places are (x, y, height) in the world. `line` is its body, POINTS of them
## from the great bell to the tip of its tail. Inwards is always the same side.

const Eater := preload("res://src/galaxy/deep/eater_body.gd")
const Limbs := preload("res://src/art/limbs.gd")
const N := "vx_dp_chain_"
const VOX := 1.5
const SEGS := 13                  # bent lengths of stem
const KN := Eater.KNOTS - 1
const POINTS := SEGS * KN + 1
const RING := 0.72                # so much of it is the ring, the rest curls in
const BELLS := 40
const TUFTS := 9                  # seven tiny bells on each: a hundred and three with the others and the great one
const FIRST := 0.075              # where the first small bell is, and the last
const LAST := 0.84
const STEM := 200.0
const FINGER := 150.0
const FINGERS := 8
const TALL := 150.0               # the great bell, in voxels
const R := 130.0
const GREAT := 1.22                # the great bell against the rest of it
const STING := 112.0
const PINK := Color(1.0, 0.42, 0.78)
const VIOLET := Color(0.68, 0.48, 1.0)

static func bell_u(i: int) -> float:
	return lerpf(FIRST, LAST, i / float(BELLS - 1))

## How thick it is at u, 1 at the front.
static func girth(u: float) -> float:
	return lerpf(1.0, 0.36, smoothstep(0.35, 1.0, u))

## How it wants to lie. o: c (Vector2, the middle), rx, ry, a0 (where the front of the ring is), way (1 or -1, which way
## round it goes), gap (radians left open), curl (how long its tail is), fold and fold_a (0..1, pressed flat across that
## direction), t, high (how far it rises and falls). Then the front is led to the great bell by lead().
static func lie(o: Dictionary) -> Array:
	var c: Vector2 = o.c
	var way: float = o.get("way", 1.0)
	var t: float = o.t
	var turn := TAU - float(o.get("gap", 1.0))
	var high: float = o.get("high", 24.0)
	var out: Array = []
	var last := int(RING * (POINTS - 1))
	for i in range(last + 1):
		var f := i / float(last)
		var a := float(o.a0) + way * turn * f
		var k := 1.0 + 0.035 * sin(a * 3.0 + t * 0.5) + 0.02 * sin(a * 5.0 - t * 0.7)
		out.append(Vector3(cos(a) * float(o.rx) * k, sin(a) * float(o.ry) * k, high * sin(a * 2.0 + t * 0.6)))
	# its tail doubles back into the ring and hangs there in a bunch
	var p: Vector3 = out[-1]
	var d := Vector2(p.x - out[-2].x, p.y - out[-2].y).normalized()
	var n := POINTS - 1 - last
	var ds := float(o.get("curl", 880.0)) / n
	for i in range(n):
		var f := (i + 1) / float(n)
		var bend := 2.75 * (smoothstep(0.0, 0.52, f) - smoothstep(0.0, 0.52, f - 1.0 / n)) - 0.75 * (smoothstep(0.55, 1.0, f) - smoothstep(0.55, 1.0, f - 1.0 / n))
		d = d.rotated(way * bend * (1.0 + 0.05 * sin(t * 0.7)))
		p += Vector3(d.x, d.y, 0) * ds
		p.z = lerpf(p.z, 30.0 * sin(f * 5.0 + t * 0.6), 0.2)
		out.append(p)
	var fold: float = o.get("fold", 0.0)
	var ax := Vector2.from_angle(float(o.get("fold_a", 0.0)))
	for i in range(out.size()):
		var q := Vector2(out[i].x, out[i].y)
		q = ax * q.dot(ax) * (1.0 + 0.28 * fold) + ax.orthogonal() * q.dot(ax.orthogonal()) * (1.0 - 0.80 * fold)
		out[i] = Vector3(c.x + q.x, c.y + q.y, out[i].z)
	return out

## The first lengths of `line`, from the top of the great bell at p, which looks along face, back to where it lies.
## neck: keep one and give it every time, with dt: how far down it takes then changes softly.
static func lead(line: Array, p: Vector3, face: Vector3, s: float, neck := {}, dt := 0.0):
	var from := p - face * (TALL + 26.0) * VOX * s * GREAT
	# as far down it as it takes to come round without a kink. x is a place between two points: whole ones would make the
	# neck jump along as it turns
	var need := 560.0 * maxf(s, 0.85)
	var x := 44.0
	for i in range(24, 44):
		var b := from.distance_to(line[i + 1])
		if b >= need:
			var a := from.distance_to(line[i])
			x = i + (clampf((need - a) / maxf(b - a, 0.01), 0.0, 1.0) if a < need else 0.0)
			break
	if neck.has("x"):
		x = lerpf(neck.x, x, 1.0 - exp(-dt * 4.0))
	neck.x = x
	var to := _spot(line, x)
	var on := (_spot(line, x + 1.0) - _spot(line, x - 1.0)).normalized()
	var far := from.distance_to(to)
	var curve := Curve3D.new()                       # (even steps, or its lengths bunch up in the bend)
	curve.bake_interval = 12.0
	curve.add_point(from, Vector3.ZERO, -face * minf(far * 0.75, 420.0 * maxf(s, 0.85)))
	curve.add_point(to, -on * far * 0.42, Vector3.ZERO)
	var long := curve.get_baked_length()
	for i in range(ceili(x)):
		line[i] = curve.sample_baked(long * i / x, true)

static func _spot(line: Array, x: float) -> Vector3:
	var i := clampi(int(x), 0, line.size() - 2)
	return (line[i] as Vector3).lerp(line[i + 1], x - i)

# --------------------------------------------------------------- moving softly

## Brings box[key] towards `to` without a jerk at either end: about 1 / quick s to get most of the way. vel keeps how fast each goes.
static func glide(box: Dictionary, vel: Dictionary, key, to, quick: float, dt: float):
	var w := 2.1 * quick
	var v = vel.get(key, to * 0.0)
	v += ((to - box[key]) * w * w - v * 2.0 * w) * dt
	vel[key] = v
	box[key] += v * dt

## What is lit, on its way to `want`: up in a tenth of a second, not at once.
static func kindle(lit: Dictionary, want: Dictionary, dt: float):
	for b in want:
		lit[b] = lerpf(float(lit.get(b, 0.0)), float(want[b]), 1.0 - exp(-dt * 14.0))
	for b in lit.keys():
		if not want.has(b):
			lit[b] = float(lit[b]) * exp(-dt * 8.0)
			if float(lit[b]) < 0.01:
				lit.erase(b)

## Where its body was a moment ago (`soft` follows `line`): its threads and bells hang back by that much, as in water.
static func trail(soft: Array, line: Array, dt: float):
	if soft.size() != line.size():
		soft.assign(line)
		return
	var k := 1.0 - exp(-dt * 3.0)
	for i in range(line.size()):
		soft[i] = (soft[i] as Vector3).lerp(line[i], k)

static func _drag(soft: Array, line: Array, u: float, s: float) -> Vector3:
	return Vector3.ZERO if soft.is_empty() else ((at(soft, u) - at(line, u)) / (130.0 * s)).limit_length(1.0) * 0.8

static func at(line: Array, u: float) -> Vector3:
	var x := clampf(u, 0.0, 1.0) * (line.size() - 1)
	var i := mini(int(x), line.size() - 2)
	return (line[i] as Vector3).lerp(line[i + 1], x - i)

static func along(line: Array, u: float) -> Vector3:
	return (at(line, u + 0.008) - at(line, u - 0.008)).normalized()

## Which way is inwards at u.
static func inward(line: Array, u: float, way: float) -> Vector3:
	var d := along(line, u)
	return Vector3(-d.y, d.x, 0.0).normalized() * way

## The middle of small bell i, where its light is.
static func bell(line: Array, i: int, way: float, s: float) -> Vector3:
	var u := bell_u(i)
	return at(line, u) - _axis_in(line, u, way) * (40.0 * VOX * s * size(i))

static func size(i: int) -> float:
	return (1.34 + 0.16 * sin(i * 2.3)) * lerpf(1.0, 0.44, smoothstep(0.45, 1.0, i / float(BELLS - 1)))

static func _axis_in(line: Array, u: float, way: float) -> Vector3:
	return (inward(line, u, way) * 0.86 + along(line, u) * -0.42 - Vector3(0, 0, 0.30)).normalized()

## How far in the threads at u reach, world units.
static func sting(i: int, s: float, reach: float) -> float:
	return STING * 1.15 * VOX * s * lerpf(1.0, 0.5, smoothstep(0.5, 1.0, i / float(BELLS - 1))) * reach

static func _off(off: Array, u: float) -> Vector3:
	return Vector3.ZERO if off.is_empty() else off[mini(int(u * SEGS), SEGS - 1)]

## Draws it. o: line, way, scale, t, reach (how far its threads are out, 1 at rest), head {p, face, open (0..1), sq, gild, hot, dead},
## glow ({bell: 0..1} lit up), gild ({bell: k}), hot ({bell: k}), dead ({bell: true}), bright ({bell: true} the pale ones), flash,
## far ({bell: how far out its threads are, if not `reach`}), off (a Vector3 a length of stem, once it has come apart),
## soft (trail(): where it was a moment ago), see (a Callable that says whether a place is on the screen, or none).
static func draw(v, o: Dictionary):
	var line: Array = o.line
	var s: float = o.get("scale", 1.0)
	var t: float = o.t
	var way: float = o.get("way", 1.0)
	var fl: float = o.get("flash", 0.0)
	var see: Callable = o.get("see", Callable())
	var dead: Dictionary = o.get("dead", {})
	var glow: Dictionary = o.get("glow", {})
	var gild: Dictionary = o.get("gild", {})
	var hot: Dictionary = o.get("hot", {})
	var bright: Dictionary = o.get("bright", {})
	var off: Array = o.get("off", [])
	var soft: Array = o.get("soft", [])
	var fling: Dictionary = o.get("far", {})
	for k in range(SEGS):
		var part := line.slice(k * KN, (k + 1) * KN + 1)
		if not off.is_empty():
			part = part.map(func(q): return (q as Vector3) + off[k])
		if see.is_valid() and not (see.call(part[0]) or see.call(part[KN / 2]) or see.call(part[KN])):
			continue
		Eater.bent(v, N + "stem", STEM, part, s * 1.05 * girth((k + 0.5) / SEGS), 16.0, v.near(part[KN / 2]) - 8.0, fl)
	for i in range(BELLS):
		var u := bell_u(i)
		var p := at(line, u) + _off(off, u)
		if see.is_valid() and not see.call(p):
			continue
		var k := size(i) * s
		var gone: bool = dead.has(i)
		var inn := inward(line, u, way)
		var on := along(line, u)
		var order: float = v.near(p)
		# threads: they sway, a little behind one another
		var sway := 0.20 * sin(t * 1.3 - i * 0.55) + 0.10 * sin(t * 2.1 + i)
		var drag := _drag(soft, line, u, s)
		var to := (inn + on * sway + drag + Vector3(0, 0, -0.10 + 0.10 * sin(t * 0.9 + i * 0.8))).normalized()
		var side := Vector3(0, 0, 1).cross(to).normalized()
		var far: float = float(fling.get(i, o.get("reach", 1.0))) * (0.45 if gone else 1.0) * (0.90 + 0.18 * sin(i * 1.9))
		var L := s * lerpf(1.0, 0.5, smoothstep(0.5, 1.0, i / float(BELLS - 1)))
		v.put_limb(N + ("sting_x" if gone else "sting_%d" % (i % 2)), p + inn * 6.0 * s, Basis(to * maxf(far, 0.12), side, to.cross(side)), Vector3(-STING * 0.5, 0, 14), L * 1.15, 0.55 * float(glow.get(i, 0.0)), order - 4.0)
		# the bell, blown back
		var beat := sin(t * 2.0 - i * 0.42)
		var w := Eater.frame((drag * 0.35 - _axis_in(line, u, way)).normalized())
		w = Basis(w.x * (1.0 + 0.07 * beat), w.y * (1.0 - 0.08 * beat), w.z * (1.0 - 0.08 * beat))
		var foot := p + w.x * 8.0 * k
		var au: bool = not gone and float(gild.get(i, 0.0)) > 0.0
		v.put_limb(N + ("gut_x" if gone else "gut_au" if au else "gut_hot" if bright.has(i) else "gut"), foot + w.x * 21.0 * VOX * k, w, Vector3(0, 0, 18), k * (1.0 + 0.10 * float(glow.get(i, 0.0))) * (1.40 + 0.10 * sin(t * 6.0) if au else 1.0), maxf(float(hot.get(i, 0.0)), 0.5 * float(glow.get(i, 0.0))), order + 1.0)
		if not gone:
			v.glass = true
			v.put_limb(N + "bell", foot, w, Vector3(-22.5, 0, 0), k, maxf(fl, 0.35 * float(glow.get(i, 0.0))), order + 2.0)
			v.glass = false
	for i in range(TUFTS):
		var u := lerpf(LAST + 0.02, 0.995, i / float(TUFTS - 1))
		var p := at(line, u) + _off(off, u)
		if see.is_valid() and not see.call(p):
			continue
		var on := along(line, u)
		var x := on.cross(Vector3(0, 0, 1)).normalized()
		v.put_limb(N + "tuft_%d" % (i % 2), p, Basis(x, on, x.cross(on)), Vector3(0, 0, 26), s * lerpf(1.60, 1.05, i / float(TUFTS - 1)), fl, v.near(p) + 1.0)
		var to := (inward(line, u, -way) + on * (0.35 + 0.18 * sin(t * 1.2 - i * 0.6)) + _drag(soft, line, u, s)).normalized()
		v.put_limb(N + "sting_%d" % (i % 2), p, Basis(to, Vector3(0, 0, 1).cross(to), Vector3(0, 0, 1)), Vector3(-STING * 0.5, 0, 14), s * 0.72, 0.0, v.near(p) - 2.0)
	if not bool(o.get("head_off", false)):
		head(v, o.head, s, t, fl)

## The middle of what glows in the great bell.
static func heart(h: Dictionary, s: float) -> Vector3:
	return (h.p as Vector3) - (h.face as Vector3) * 52.0 * VOX * s * GREAT

static func head(v, h: Dictionary, s: float, t: float, fl := 0.0):
	var core := heart(h, s)
	s *= GREAT
	var face: Vector3 = h.face
	var w := Eater.frame(-face)
	var sq: float = h.get("sq", 0.0)
	var k := Vector2(1.0 + 0.10 * sq, 1.0 - 0.12 * sq)
	w = Basis(w.x * k.x, w.y * k.y, w.z * k.y)
	var p: Vector3 = h.p
	var dead: bool = h.get("dead", false)
	var base: float = v.near(p - face * 70.0 * s)
	var open: float = h.get("open", 0.4)
	v.put_limb(N + "collar", p - face * (TALL + 6.0) * VOX * s, w, Vector3(0, 0, 29), s, fl, base - 34.0)
	v.glass = true
	v.put_limb(N + "head_b", p, w, Vector3(-66, 0, R + 4.0), s, fl, base - 32.0)
	v.glass = false
	var drag: Vector3 = h.get("drag", Vector3.ZERO)          # (its arms trail behind it)
	var arms: Array = []
	for i in range(FINGERS):
		var a := (i + 0.5) / FINGERS * TAU
		var out := (w.y * cos(a) + w.z * sin(a)).normalized()
		var from := p + out * 58.0 * VOX * s - face * 34.0 * VOX * s
		var L: float = [205.0, 160.0, 190.0, 150.0][i % 4] * VOX * s
		var tip := p + face * L * (0.86 - 0.18 * open) + out * (20.0 + 78.0 * open) * VOX * s + Vector3(0, 0, 12.0 * sin(t * 1.7 + i)) + drag
		var bow := out * (40.0 + 60.0 * open) * VOX * s
		arms.append([sin(a), Eater._line(from, from + face * L * 0.30 + bow * 0.6, tip - face * L * 0.36 + bow * 0.7 - drag * 0.45, tip, Eater.KNOTS, t * 1.6, 8.0 * s, i * 1.9), i])
	for q in arms:
		if q[0] < 0.0:
			Eater.bent(v, N + "finger", FINGER, q[1], s * 1.15, 14.0, base - 31.0 + int(q[2]), fl)
	var au: bool = not dead and float(h.get("gild", 0.0)) > 0.0
	v.put_limb(N + ("heart_x" if dead else "heart_au" if au else "heart"), core, w, Vector3(0, 0, 45), s * (1.10 + 0.05 * sin(t * 3.0)), maxf(fl, float(h.get("hot", 0.0))), base - 20.0)
	v.glass = true
	v.put_limb(N + "head_f", p, w, Vector3(-66, 0, 0), s, fl, base - 16.0)
	v.glass = false
	for q in arms:
		if q[0] >= 0.0:
			Eater.bent(v, N + "finger", FINGER, q[1], s * 1.15, 14.0, base - 12.0 + int(q[2]), fl)
