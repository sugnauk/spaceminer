extends RefCounted
## The Storm ray's body: wings and back are one skin bent as it flies
## (art/bent.gd), with a jaw, eyes, two curling scoops and a long tail strung
## to it, all turned live (art/limbs.gd). giants/storm_ray.gd says how it holds
## itself; this only puts it there. Models: art/voxel/pipeline/giant_ray.py.
##
## Places on it are (forward, out to its right, up) in voxels from the middle
## of its body; positions in the world are (x, y, height).

const Limbs := preload("res://src/art/limbs.gd")
const Bent := preload("res://src/art/bent.gd")
const Energy := preload("res://src/art/energy.gd")
const N := "vx_gb_ray_"
const VOX := 1.5
const SPAN := 160.0
const CELL := 0.62                # the skin's own voxels (its "fine")
const MID := 12.5
const FORE := -6.0                # the skin model's middle lies this far ahead of the body's
const OUT := 24                   # steps from its middle to a wing tip
const TAIL := 26
const GAP := 6.8
const SCOOP := 16                 # steps along a scoop
const SCOOP_L := 64.0             # and how long it is
const SCOOP_MID := 16.0            # its middle line's height in its model
const TAIL_AT := Vector3(-78, 0, 0)
const EYE := Vector3(50, 32.0, 6.5)
const JAW := Vector3(24, 0, -4.5)
const HORN := Vector3(52, 34, -1)
const IN_BUST := Vector3(-33.6, 0, MID)      # from places on it to places in the bust
const VEINS := [[0.12, 0.30, 0.97], [0.32, 0.56, 0.93], [0.55, 0.82, 0.86]]
const LIGHT := Color(0.42, 0.86, 1.0)

## A wing: lift (how steeply it leaves the body, radians), curl (how much more
## by the tip), sweep (how far the tip is drawn back, voxels), twist (nose up),
## amp and beat: the stroke it is in, which reaches the tip late.
static func wing(o := {}) -> Dictionary:
	var w := {"lift": 0.0, "curl": 0.25, "sweep": 0.0, "twist": 0.0, "amp": 0.0, "beat": 0.0}
	w.merge(o, true)
	return w

static func way(yaw: float, pitch: float, roll: float) -> Basis:
	return Basis(Vector3(0, 0, 1), yaw) * Basis(Vector3(0, 1, 0), -pitch) * Basis(Vector3(1, 0, 0), roll)

## A side of the skin from the middle out: [along, across, up, twist, sweep] in
## voxels. floor_: Callable(across, up) -> least height, for a wing lying down.
static func side(w: Dictionary, low := Callable()) -> Array:
	var out: Array = [[0.0, 0.0, 0.0, 0.0, 0.0]]
	var y := 0.0
	var z := 0.0
	var l := (SPAN + 5.0) / OUT
	for i in range(OUT):
		var s := (i + 0.5) * l
		var u := s / SPAN
		var free := smoothstep(14.0, 44.0, s)
		var a: float = free * (float(w.lift) + float(w.curl) * u * u + float(w.amp) * sin(float(w.beat) - u * 1.7) * (0.45 + 0.75 * u))
		a = clampf(a, -1.36, 1.36)
		y += cos(a) * l
		z += sin(a) * l
		if low.is_valid():
			var g: float = low.call(y)
			if z < g:
				z = lerpf(z, g, 1.0)
		var e := (i + 1) * l
		var ue := e / SPAN
		out.append([e, y, z, float(w.twist) * free * ue + float(w.amp) * cos(float(w.beat) - ue * 1.7) * 0.20 * free, float(w.sweep) * ue * ue])
	return out

## The pose, worked out once a frame: o gets w (its axes) and sides.
static func settle(o: Dictionary):
	o.w = way(o.yaw, o.pitch, o.roll)
	var u := VOX * float(o.get("scale", 1.0))
	var at: Vector3 = o.p
	o.sides = []
	for s in range(2):
		var low := Callable()
		if o.has("lie"):                                   # down: the wings lie over the ground
			var sg := -1.0 if s == 0 else 1.0
			var b: Basis = o.w
			var g: Callable = o.lie
			low = func(y):
				var q := at + b * Vector3(-10.0, sg * y, 0) * u
				return (float(g.call(Vector2(q.x, q.y))) - q.z) / (u * maxf(0.3, b.z.z)) + 5.0
		o.sides.append(side(o.wings[s], low))

## The skin at `along` voxels out on side s: [across, up, twist, sweep, steepness].
static func _out(o: Dictionary, s: int, along: float) -> Array:
	var l: Array = o.sides[s]
	var k := clampf(along / (SPAN + 5.0) * OUT, 0.0, OUT - 0.001)
	var i := int(k)
	var a: Array = l[i]
	var b: Array = l[i + 1]
	var f := k - i
	return [lerpf(a[1], b[1], f), lerpf(a[2], b[2], f), lerpf(a[3], b[3], f), lerpf(a[4], b[4], f), (float(b[0]) - float(a[0])) / maxf(1.0, float(b[1]) - float(a[1]))]

## Where a place on it is in the world now.
static func at(o: Dictionary, q: Vector3) -> Vector3:
	var s := 0 if q.y < 0.0 else 1
	var r := _out(o, s, absf(q.y))
	var v := Vector3(q.x + float(r[3]), float(r[0]) * (-1.0 if s == 0 else 1.0), float(r[1]) + float(r[2]) * (q.x - FORE) + q.z * float(r[4]))
	return (o.p as Vector3) + (o.w as Basis) * v * VOX * float(o.get("scale", 1.0))

## The leading and the trailing edge, y voxels out (giant_ray.py edges()).
const LEAD := [52.0, 51.0, 45.5, 36.0, 24.0, 9.5, -7.5, -27.0, -52.0]
const TRAIL := [-74.0, -61.0, -47.5, -38.5, -34.0, -33.0, -35.5, -41.5, -54.0]

static func edges(y: float) -> Vector2:
	var t := clampf(y / SPAN, 0.0, 1.0)
	var a := flow(LEAD, t)
	return Vector2(a, minf(flow(TRAIL, t), a - 2.0))

static func flow(q: Array, t: float) -> float:
	var i := mini(int(t * 8.0), 7)
	return cubic_interpolate(q[i], q[i + 1], q[1 if i == 0 else i - 1], 2.0 * q[8] - q[7] if i == 7 else q[i + 2], t * 8.0 - i)

## A place on vein v of side s (0 left, 1 right), k of the way out along it.
static func vein(o: Dictionary, s: int, v: int, k: float) -> Vector3:
	var d: Array = VEINS[v]
	var y := lerpf(13.0, SPAN * float(d[2]), k)
	var e := edges(y)
	return at(o, Vector3(lerpf(e.x, e.y, lerpf(d[0], d[1], pow(k, 1.4))), y * (-1.0 if s == 0 else 1.0), 6.0 * (1.0 - k) + 3.0))

# --------------------------------------------------------------- its tail

static func thick(u: float) -> float:
	return lerpf(0.98, 0.34, pow(clampf(u, 0.0, 1.0), 0.8))

## From its body to the blade: [[place, way, up, size, how far along], ...].
## tail: {turn: radians it bends round by in all, late: more of it by the tip,
## lift: how far it climbs, wave, t, to: where it is cut, 0..1}
static func tail(o: Dictionary) -> Array:
	var q: Dictionary = o.tail
	var w: Basis = o.w
	var k := VOX * float(o.get("scale", 1.0))
	var p := at(o, TAIL_AT)
	var out: Array = []
	var to := int(roundf(float(q.get("to", 1.0)) * TAIL))
	for i in range(TAIL + 1):
		var u := float(i) / TAIL
		var a: float = float(q.turn) * (u + float(q.get("late", 0.0)) * u * u) + float(q.get("wave", 0.3)) * sin(float(q.t) * 1.7 - u * 4.6) * (0.2 + u)
		var b: float = float(q.lift) * u + 0.10 * float(q.get("wave", 0.3)) * sin(float(q.t) * 1.2 - u * 4.0)
		var d := w * (Basis(Vector3(0, 0, 1), a) * Basis(Vector3(0, 1, 0), b) * Vector3(-1, 0, 0))
		if o.has("ground"):
			var g: float = float(o.ground.call(Vector2(p.x, p.y))) + 9.0 * VOX * thick(u)
			if p.z < g:
				p.z = g
				d = Vector3(d.x, d.y, maxf(d.z, 0.0)).normalized()
		if i > to:
			break
		out.append([p, d, w.z, thick(u), u])
		p += d * GAP * k * thick(u)
	return out

# -------------------------------------------------------------- drawing it

## o, besides what settle() made: p, wings [left, right], open (jaw 0..1),
## grip (scoops: 0 wide, 1 curled in), shut (eyes), veins [[3], [3]] 0..1 each,
## beat, charge 0..1, lost {tail, horns}, flash, ground (Callable), order, t.
static func draw(v, o: Dictionary):
	var eye := Vector3(0, v.view_tan, 1).normalized()
	var w: Basis = o.w
	var k: float = o.get("scale", 1.0)
	var low: Callable = o.ground
	var fl: float = o.get("flash", 0.0)
	var n := [0]
	var put := func(what: String, p: Vector3, b: Basis, pivot: Vector3, s := 1.0, bent := []):
		n[0] += 1
		v.put_limb(N + what, p, b, pivot, s * k, fl, float(o.order) + n[0] * 0.02, low.call(Vector2(p.x, p.y)) - 3.0, INF, 0.0, bent)
	var above := w.z.dot(eye) > 0.0
	var facing := w.x.dot(eye) > 0.0
	var tail_ := func():
		var l: Array = o.get("line", tail(o))
		for i in range(l.size()):
			var q: Array = l[i if not facing else l.size() - 1 - i]
			var cut: bool = (o.get("lost", {}) as Dictionary).has("tail")
			var b := Limbs.aim(q[1], q[2])
			var j := int(roundf(float(q[4]) * TAIL))
			if j == TAIL:
				put.call("blade", q[0], b, Vector3(-36, 0, 11), 0.52)
			elif cut and j == l.size() - 1:
				put.call("tail_x", q[0], b, Vector3(0, 0, 14), q[3])
			else:
				put.call("tail_b" if j % 4 == 3 else "tail_a", q[0], b, Vector3(0, 0, 14), q[3])
	var skin := func():
		var f := 1.0 / CELL
		var sides: Array = (o.sides as Array).map(func(l): return l.map(func(q): return [q[0] * f, q[1] * f, q[2] * f, q[3], q[4] * f]))
		var m = v.sprite(N + "skin")
		if m == null:
			return
		var bent := Bent.bend(Vector3(float(m.w), float(m.h), float(m.depth)), MID * f, sides, {"veins": o.veins, "beat": o.get("beat", 0.0), "charge": o.get("charge", 0.0)})
		put.call("skin", o.p, w, Vector3(-FORE, 0, MID), 1.0, bent)
	if facing:
		tail_.call()
	if above:
		_jaw(put, o)
	if not facing:
		_horns(put, v, o, eye)
	skin.call()
	if not above:
		_jaw(put, o)
	if facing:
		_horns(put, v, o, eye)
	if above:
		_eyes(put, o, eye)
	if not facing:
		tail_.call()
	_glow(v, o)

## Its head and shoulders on a wall, looking at you.
static func bust(v, p: Vector3, k: float, order: float, flash := 0.0):
	var w := Limbs.aim(Vector3(0.16, 0.86, 0.30).normalized(), Vector3(0, -0.4, 0.9))
	var put := func(n: int, what: String, q: Vector3, b: Basis, pivot: Vector3, s := 1.0, bent := []):
		v.put_limb(N + what, p + w * q * VOX * k, b, pivot, s * k, flash, order + n * 0.001, -INF, INF, 0.0, bent)
	put.call(1, "jaw", JAW + IN_BUST, w * Basis(Vector3(0, 1, 0), 0.34), Vector3(-22, 0, 10), 0.92)
	put.call(2, "bust", Vector3.ZERO, w, Vector3.ZERO)
	for s in [-1.0, 1.0]:
		var h := bend_scoop(v, scoop(0.55, s))
		if not h.is_empty():
			put.call(4 if s > 0.0 else 3, "horn", HORN * Vector3(1, s, 1) + IN_BUST + h[0], w * h[1], Vector3(0, 0, SCOOP_MID), 1.0, h[2])
		put.call(6, "eye", EYE * Vector3(1, s, 1) + IN_BUST, Limbs.aim(w * Vector3(0.95, -0.25 * s, -0.12), w.z), Vector3(0, 0, 5), 0.86)

static func _jaw(put: Callable, o: Dictionary):
	var w: Basis = o.w
	put.call("jaw", at(o, JAW), w * Basis(Vector3(0, 1, 0), 0.05 + 0.50 * float(o.get("open", 0.0))), Vector3(-22, 0, 10), 0.92)

static func _eyes(put: Callable, o: Dictionary, eye: Vector3):
	var w: Basis = o.w
	for s in [-1.0, 1.0]:
		var up := (w * Vector3(0.20, 0.62 * s, 0.76)).normalized()
		if up.dot(eye) < -0.15:
			continue
		put.call("eye_x" if float(o.get("shut", 0.0)) > 0.5 else "eye", at(o, EYE * Vector3(1, s, 1)), Limbs.aim((w * Vector3(0.95, -0.25 * s, -0.12)).normalized(), up), Vector3(0, 0, 5), 0.86)

## A scoop at grip g on side s (-1 left, 1 right), root at 0, in voxels of the
## body's own axes: SCOOP + 1 places from its root to its point. Then the way
## its middle runs: how far that is turned out from straight ahead.
static func scoop(g: float, s: float, t := 0.0) -> Array:
	var p := Vector3.ZERO
	var out: Array = [p]
	var turn := func(u: float) -> float:
		var c := minf(1.0, u * 1.25)
		return lerpf(0.20, 0.10, g) - c * c * lerpf(0.55, 1.65, g)          # ahead, and then round to its mouth
	for i in range(SCOOP):
		var u := (i + 0.5) / SCOOP
		var b := lerpf(0.02, 0.50, g) * (0.4 + u) + 0.06 * sin(t * 2.1 + s + u * 2.0)
		p += Basis(Vector3(0, 0, 1), turn.call(u) * s) * Basis(Vector3(0, 1, 0), b) * Vector3(1, 0, 0) * SCOOP_L / SCOOP
		out.append(p)
	return [out, (turn.call(0.0) + turn.call(1.0)) * 0.5 * s]

## It as one bent piece: [its middle and its axes, both in the body's, the bend].
static func bend_scoop(v, line: Array) -> Array:
	var m = v.sprite(N + "horn")
	if m == null:
		return []
	var l: Array = line[0]
	var ahead := Basis(Vector3(0, 0, 1), float(line[1])) * Vector3(1, 0, 0)
	var b := Basis(ahead.cross(Vector3(0, 0, 1)), ahead, Vector3(0, 0, 1))
	var half := SCOOP / 2
	var mid: Vector3 = l[half]
	var f := 1.0 / float(m.get("fine", 1.0))
	var sides: Array = [[], []]
	for k in range(2):
		for i in range(half + 1):
			var q: Vector3 = (l[half + (i if k == 1 else -i)] as Vector3) - mid
			sides[k].append([i * SCOOP_L / SCOOP * f, absf(q.dot(b.y)) * f, q.z * f, 0.0, q.dot(b.x) * f])
	var none := [0.0, 0.0, 0.0]
	return [mid, b, Bent.bend(Vector3(float(m.w), float(m.h), float(m.depth)), SCOOP_MID * f, sides, {"veins": [none, none]})]

## Where it is in the world: [[place], ...] from its root to its point.
static func horn_line(o: Dictionary, s: float) -> Array:
	var p := at(o, HORN * Vector3(1, s, 1))
	var k := VOX * float(o.get("scale", 1.0))
	return (scoop(o.get("grip", 0.3), s, o.get("t", 0.0))[0] as Array).map(func(q): return [p + (o.w as Basis) * q * k])

static func _horns(put: Callable, v, o: Dictionary, eye: Vector3):
	var w: Basis = o.w
	var lost: bool = (o.get("lost", {}) as Dictionary).has("horns")
	var far := -1.0 if w.y.dot(eye) > 0.0 else 1.0
	for s in [far, -far]:
		var h := bend_scoop(v, scoop(o.get("grip", 0.3), s, o.get("t", 0.0)))
		if not h.is_empty():
			put.call("horn_x" if lost else "horn", at(o, HORN * Vector3(1, s, 1)) + w * h[0] * VOX * float(o.get("scale", 1.0)), w * h[1], Vector3(0, 0, SCOOP_MID), 1.0, h[2])

## The light it throws on the ground and on itself.
static func _glow(v, o: Dictionary):
	var hot: float = o.get("glow", 1.0)
	if hot <= 0.02:
		return
	for s in range(2):
		var lv: float = (float(o.veins[s][0]) + float(o.veins[s][1]) + float(o.veins[s][2])) / 3.0
		if lv < 0.05:
			continue
		for k in [0.28, 0.72]:
			var p := vein(o, s, 1, k)
			v.add_light(Vector2(p.x, p.y - p.z * v.view_tan), 22.0, 130.0, LIGHT, 0.55 * hot * lv * (1.0 + float(o.get("charge", 0.0))))

## Its outline over the ground, for the shadow: from tip to tip and back.
static func outline(o: Dictionary, grow := 0.0) -> PackedVector2Array:
	var front: Array = []
	var back: Array = []
	for i in range(-9, 10):
		var y := SPAN * i / 9.0
		var e := edges(absf(y))
		var a := e.x + grow
		var b := e.y - grow
		if absf(y) < 34.0:
			a = 72.0 + grow - absf(y) * 0.2
		var yy := y + signf(y) * grow * absf(i / 9.0)
		var f := at(o, Vector3(a, clampf(yy, -SPAN - 4.0, SPAN + 4.0), 0))
		var r := at(o, Vector3(b, clampf(yy, -SPAN - 4.0, SPAN + 4.0), 0))
		front.append(Vector2(f.x, f.y))
		back.append(Vector2(r.x, r.y))
	back.reverse()
	return PackedVector2Array(front + back)

# --------------------------------------------------------------- lightning

## Lightning between two places anywhere in space: pieces of the energy kit's
## bolt turned to lie along it, struck afresh whenever sd changes.
static func bolt(v, a: Vector3, b: Vector3, sd: int, wide := 1.0, tint := LIGHT, order = null, throw := 1.0):
	var d := a.distance_to(b)
	if d < 4.0:
		return
	var n := clampi(roundi(d / (Energy.BOLT_LEN * wide * 1.1)), 1, 7)
	var f := (b - a) / d
	var side_ := f.cross(Vector3(0.3, 0.9, 0.3)).normalized()
	var up := f.cross(side_)
	var knots: Array = [a]
	for i in range(1, n):
		var r := minf(26.0, d * 0.10) * throw
		knots.append(a.lerp(b, float(i) / n) + side_ * _dice(sd * 31 + i) * r + up * _dice(sd * 17 + i * 5) * r)
	knots.append(b)
	var col: Color = v.energy(tint, 0.15)
	for i in range(n):
		var p: Vector3 = knots[i]
		var q: Vector3 = knots[i + 1]
		var nm := "vx_fx_bolt_%d" % (absi(hash(sd + i * 7)) % Energy.BOLTS)
		var s = v.sprite(nm)
		if s == null:
			return
		var m := (p + q) * 0.5
		v.put_limb(nm, m, Limbs.aim(q - p, Vector3(0, 1, 0.4)), Vector3(0, 0, float(s.depth) * float(s.get("fine", 1.0)) * 0.5), p.distance_to(q) / Energy.BOLT_LEN * 1.04, 0.0, order if order != null else m.y + 6.0, -INF, INF, col.r)

static func _dice(k: int) -> float:
	return float(absi(hash(k)) % 200) / 100.0 - 1.0
