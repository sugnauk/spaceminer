extends RefCounted
## What the sand does round the Great worm (great_worm.gd): the collar it
## pushes up where its body comes out and drags down where it goes in, the bed
## it presses where it lies, the ridge over it as it swims with its back
## breaking through, the ground swelling and sinking before it bursts out, and
## the sand that runs off it. It only looks at where the body is; the sand
## itself is sand_bed.gd.

const Body := preload("res://src/planets/giants/worm_body.gd")
const R := Body.R
const RIDGE := [23.0, 31.0, 30.0, 29.0, 28.0, 26.5, 25.0, 23.0, 21.0, 19.0, 16.5, 14.0, 11.0, 8.0, 5.0, 3.0]
const TAIL_AT := 124              # steps of its track that are kept

const LONG := 24                  # lengths that show as it swims

var w                             # great_worm.gd
var h
var bed
var marks: Array = []             # where it touches the sand now: {k, p, a, half, up, down, t, seed}
var track: Array = []             # the way it has swum, newest first
var gone := 0.0                   # how far, in all
var cut := 0.0                    # ... and at the last furrow
var pulse := 0.0
var swum := Vector2.INF

func _init(worm):
	w = worm
	h = worm.h
	bed = h.bed

func step(dt: float):
	if bed == null:
		return
	var here: Array = []
	if not w.line.is_empty():
		_contacts(w.line, w.flow, 1.0, here, dt)
	if not w.tail.is_empty() and not w.tail_curve.is_empty():
		_contacts(w.tail_curve, w.tail_flow, 0.8, here, dt)
	# what was there and isn't any more settles by itself
	for m in marks:
		if not here.any(func(x): return x.k == m.k and (x.p as Vector2).distance_to(m.p) < 46.0):
			if w.st == "coil":                            # closing in, it wipes out its own marks
				bed.leave(m.k, m.p, m.half, m.up * 0.5, m.down * 0.4, 2.2, m.a)
				continue
			bed.leave(m.k, m.p, m.half, m.up * 0.9, maxf(m.down, 20.0 if m.k == bed.HOLE else m.down), 9.0 if m.k == bed.HOLE else 7.0, m.a, 1.12)
			if m.k == bed.HOLE and w.st != "dead":
				for i in range(4):
					bed.puff(true, m.p + Vector2.from_angle(bed.rng.randf() * TAU) * 20.0, 4.0, 40.0, Vector2.ZERO, 20.0, 1.2)
	marks = here
	for m in marks:
		var k := smoothstep(0.0, 0.16, float(m.t))
		bed.live(m.k, m.p, m.half, m.up * k, m.down * k, m.a, m.seed)
		if (m.trod[0] as Vector2).distance_to(m.p) > 30.0 or h.sc.t - float(m.trod[1]) > 3.0:      # what grew there goes down with it
			m.trod = [m.p, h.sc.t]
			h.trod(m.k, m.p, m.half, m.a, m.up, 1.0)
	_swell(dt)
	_swim(dt)

func _mark(here: Array, k: int, p: Vector2, a: float, half: Vector2, up: float, down: float, dt: float):
	var was: Dictionary = {}
	for m in marks:
		if m.k == k and (m.p as Vector2).distance_to(p) < 46.0:
			was = m
			break
	var u: float = was.get("up", up)                  # sand is slow to follow
	var d: float = was.get("down", down)
	here.append({"k": k, "p": p, "a": a, "half": half, "up": lerpf(u, up, minf(1.0, dt * 7.0)), "down": lerpf(d, down, minf(1.0, dt * 5.0)), "t": float(was.get("t", 0.0)) + dt, "seed": was.get("seed", bed.rng.randf()), "trod": was.get("trod", [Vector2.INF, -9.0])})

## Where the curve goes through the ground, and where it lies on it. flow: how
## fast the body runs along it, towards the head.
func _contacts(line: PackedVector3Array, flow: float, k: float, here: Array, dt: float):
	var was := 0.0
	var laid := -99.0
	var gone_l := 0.0
	if line == w.line and w.st != "dead" and line[0].z < h.ground(Vector2(line[0].x, line[0].y)) and w.look.z > 0.25:
		var c := line[0]                                # only its head is out
		var u: float = (h.ground(Vector2(c.x, c.y)) - c.z) / w.look.z
		var p := Vector2(c.x, c.y) + Vector2(w.look.x, w.look.y) * u
		if u < 135.0 and h.rock(p).is_empty():
			_through(p, w.look, flow, k, here, dt, line, 1, true)
	for i in range(line.size()):
		var c := line[i]
		var q := Vector2(c.x, c.y)
		var z: float = c.z - h.ground(q)
		if i > 0:
			gone_l += c.distance_to(line[i - 1])
			if (z > 0.0) != (was > 0.0):
				var b := line[i - 1]
				var at := b.lerp(c, clampf(was / (was - z), 0.0, 1.0))
				var p := Vector2(at.x, at.y)
				if h.rock(p).is_empty():
					var d := (b - c).normalized()            # towards the head
					_through(p, d, flow, k, here, dt, line, i, was > 0.0)
			elif z > -R * 0.2 and z < R * 1.35 and absf(z - was) < 12.0 and gone_l - laid > 60.0 and w.st != "coil" and h.rock(q, 6.0).is_empty():
				laid = gone_l
				var d := Vector2(line[i - 1].x - c.x, line[i - 1].y - c.y)
				_mark(here, bed.TROUGH, q, d.angle(), Vector2(64.0, R * 1.72) * k, 10.0, 7.0, dt)
				if absf(flow) > 60.0:
					_drag(q, d.normalized(), flow, k)
		was = z

func _through(p: Vector2, d: Vector3, flow: float, k: float, here: Array, dt: float, line: PackedVector3Array, i: int, head_up: bool):
	var vz := d.z * flow
	var flat := Vector2(d.x, d.y)
	var lying := smoothstep(0.55, 0.95, flat.length())        # it lies half out of a shallow scoop
	var half := Vector2(R * 2.05, R * 2.05) * k * (1.0 - 0.12 * lying)
	var at := p + flat * R * 1.5 * lying * (1.0 if head_up else -1.0)
	_mark(here, bed.HOLE, at, 0.0, half, (13.5 + clampf(vz * 0.024, -5.0, 17.0)) * k, (12.0 + clampf(-vz * 0.058, 0.0, 34.0)) * k * (1.0 - 0.6 * lying), dt)
	if not h.sc.visible_at(p, 340.0):
		return
	var g = bed.rng
	var hard := clampf(absf(flow) / 420.0, 0.0, 1.6)
	var n := int(hard * 9.0 * dt * 60.0 + g.randf())
	for j in range(n):                                # out over the rim
		var o := Vector2.from_angle(g.randf() * TAU)
		bed.grain(o.y > 0.0, p + o * R * k * g.randf_range(1.0, 1.35), 6.0, o * g.randf_range(12.0, 74.0) * (0.5 + hard), g.randf_range(30.0, 150.0) * (0.35 + 0.65 * hard))
	if g.randf() < hard * 0.42 * dt * 60.0:
		var o := Vector2.from_angle(g.randf() * TAU)
		bed.puff(o.y > 0.0, p + o * R * k * 1.2, 5.0, g.randf_range(44.0, 80.0) * k, o * g.randf_range(20.0, 95.0), g.randf_range(6.0, 46.0) * hard, 1.4)
	if vz > 40.0 and head_up:
		_run_off(line, i, vz, k, int(hard * 24.0 * dt * 60.0 + g.randf()))

## Sand streams off what has just come up: most of it low down, less and less
## towards the head.
func _run_off(line: PackedVector3Array, i: int, vz: float, k: float, n: int):
	var g = bed.rng
	var seg := maxf(1.0, line[i].distance_to(line[maxi(i - 1, 0)]))
	for j in range(n):
		var up: int = i - 1 - int(pow(g.randf(), 1.6) * 440.0 / seg)
		if up < 1:
			continue
		var c := line[up]
		var d := (line[up - 1] - c).normalized()
		var b := Body.Limbs.aim(d)
		var a: float = g.randf() * TAU
		var o: Vector3 = (b.y * cos(a) + b.z * sin(a)) * R * k
		if o.z > R * 0.5:                              # nothing falls through it
			o.z *= 0.8
		var q := Vector2(c.x + o.x, c.y + o.y)
		var z: float = c.z + o.z - h.ground(q)
		if z > 2.0:
			bed.grain(o.y - o.z * 0.3 > 0.0, q, z, Vector2(o.x, o.y) * g.randf_range(0.25, 1.0) + Vector2(d.x, d.y) * vz * 0.2, vz * g.randf_range(-0.1, 0.22), 1.5)
			if g.randf() < 0.035:
				bed.puff(o.y > 0.0, q, z, g.randf_range(26.0, 44.0), Vector2(o.x, o.y) * 0.7, -10.0, 1.0)

func _drag(q: Vector2, d: Vector2, flow: float, k: float):
	var g = bed.rng
	var side := d.orthogonal() * (1.0 if g.randf() < 0.5 else -1.0)
	bed.grain(side.y > 0.0, q + side * R * k, 2.0, side * g.randf_range(20.0, 90.0) + d * flow * 0.2, g.randf_range(20.0, 120.0))
	if g.randf() < 0.1:
		bed.puff(side.y > 0.0, q + side * R * k * 1.1, 4.0, 42.0, side * 50.0, 12.0, 1.2)

## The moment it breaks the ground.
func burst(p: Vector2, k: float, body := true):
	if bed == null:
		return
	if not body:
		bed.leave(bed.HOLE, p, Vector2(108, 108) * sqrt(k), 17.0 * k, 32.0 * k, 9.0, 0.0, 1.1)
	bed.leave(bed.WAVE, p, Vector2(84, 84), 12.0 * k, 4.0 * k, 0.75, 0.0, 3.2)
	bed.crown(p, R * 0.95 * sqrt(k), k)

## Before that the ground rises over it, shivers, and drops away.
func _swell(dt: float):
	pulse -= dt
	for q in w.swells():
		_heap(q[0], q[1], q[2], q[3], dt)

func _heap(p: Vector2, k: float, left: float, wide: float, dt: float):
	k = clampf(k, 0.0, 1.0)
	var g = bed.rng
	var sink := smoothstep(0.24, 0.05, left)
	var shiver: float = sin(h.sc.t * 47.0) * 0.07 * k
	bed.live(bed.HEAP, p, Vector2(1.0, 0.94) * lerpf(60.0, 126.0, k) * wide, 52.0 * wide * k * sqrt(k) * (1.0 + shiver) * (1.0 - sink))
	bed.live(bed.HOLE, p, Vector2(126, 120) * wide, 12.0 * k * sink, 40.0 * sink, 0.0, 0.71)
	if pulse <= 0.0:
		pulse = lerpf(0.5, 0.24, k)
		bed.leave(bed.WAVE, p, Vector2(80, 80), 1.5 + 2.0 * k, 0.8, 0.6, 0.0, 2.4)
	for i in range(int(6.0 * k * dt * 60.0 + g.randf())):            # it hops, and runs down the heap
		var o: Vector2 = Vector2.from_angle(g.randf() * TAU) * sqrt(g.randf()) * 102.0 * wide
		bed.grain(true, p + o, 36.0 * k * k * maxf(0.0, 1.0 - o.length() / 110.0), o * g.randf_range(0.3, 1.1), g.randf_range(15.0, 95.0) * k, 0.8)
	if g.randf() < 0.16 * dt * 60.0:
		var o := Vector2.from_angle(g.randf() * TAU) * 84.0
		bed.puff(true, p + o, 4.0, 54.0, o * 0.8, 6.0, 1.1)

# ---------------------------------------------------------------- swimming

func swims() -> bool:
	return w.show_wake > 0.02 and w.st in ["come", "hunt", "pit", "run", "heave", "plough"]

func _swim(dt: float):
	if swum == Vector2.INF or swum.distance_to(w.p) > 60.0:
		track = []
		swum = w.p
	var d: Vector2 = w.p - swum
	var l := d.length()
	if not swims():
		track = []
		swum = w.p
		return
	if l > 5.0 or track.is_empty():
		gone += l
		swum = w.p
		var f := d / l if l > 0.5 else Vector2.from_angle(w.wake_a)
		track.push_front(w.p + f.orthogonal() * sin(gone * 0.034) * 16.0)      # it winds as it goes
		if track.size() > TAIL_AT:
			track.resize(TAIL_AT)
	if track.size() < 4 or not h.sc.visible_at(w.p, 640.0):
		return
	var g = bed.rng
	var way: Vector2 = (track[0] - track[3]).normalized()
	var fast: float = l / maxf(dt, 0.001)
	var k: float = w.show_wake * (0.55 if w.st == "pit" else 1.0)
	var j := 0
	for i in range(0, track.size() - 1, 7):
		if j >= RIDGE.size():
			break
		var q: Vector2 = track[i]
		if h.rock(q, 12.0).is_empty():
			var a: float = (track[i] - track[i + 1]).angle()
			bed.live(bed.HEAP, q, Vector2(60.0, 56.0 - j), RIDGE[j] * k * (1.0 + 0.28 * sin(h.sc.t * 8.0 - j * 1.25)), 0.0, a, 0.13 + 0.05 * j)
		j += 1
	if gone - cut > 40.0:                             # and it falls in behind
		cut = gone
		h.flatten(track[0], track[mini(8, track.size() - 1)], 50.0, 0.9)      # its ridge pushes over what grows there
		var e := TAIL_AT - 6
		if track.size() > e + 1 and w.st != "pit" and h.rock(track[e], 10.0).is_empty():
			bed.leave(bed.TROUGH, track[e], Vector2(42, 53), 7.5 * k, 9.5 * k, 7.5, (track[e] - track[e + 1]).angle())
	if h.rock(track[0], 12.0).is_empty():
		for i in range(int(5.0 * k * dt * 60.0 + g.randf())):          # a bow wave of sand
			var s := 1.0 if g.randf() < 0.5 else -1.0
			var o: Vector2 = way.orthogonal() * s
			bed.grain(o.y > 0.0, track[0] + o * g.randf_range(10.0, 42.0) + way * g.randf_range(-20.0, 26.0), 9.0, o * g.randf_range(25.0, 95.0) + way * g.randf_range(10.0, 90.0), g.randf_range(25.0, 125.0), 1.0)
		if g.randf() < 0.22 * k * dt * 60.0:
			var s := 1.0 if g.randf() < 0.5 else -1.0
			bed.puff(true, track[mini(track.size() - 1, g.randi() % 12)] + way.orthogonal() * s * 36.0, 6.0, g.randf_range(44.0, 76.0), way.orthogonal() * s * 34.0 - way * 10.0, 10.0, 1.3)

## Its back, breaking through the ridge: lengths of shell and their spines.
func draw(v):
	if bed == null or not swims() or track.size() < 32 or not h.sc.visible_at(w.p, 640.0):
		return
	var line := PackedVector3Array()
	for i in range(track.size()):
		var q: Vector2 = track[i]
		var u := float(i) / (TAIL_AT - 1)
		var hump: float = sin(h.sc.t * 5.2 - i * 0.24) * 12.0
		line.append(Vector3(q.x, q.y, h.top(q) - R * 0.84 + (3.0 + hump) * sin(PI * clampf(u * 1.05, 0.0, 1.0)) * w.show_wake - 36.0 * (1.0 - w.show_wake) - 24.0 * smoothstep(0.75, 1.0, u)))
	# hard on a turn only the front of it shows: it can't bend that short
	var n := LONG
	for i in range(12, line.size() - 6, 4):
		if absf(angle_difference(Vector2(line[i - 12].x - line[i - 6].x, line[i - 12].y - line[i - 6].y).angle(), Vector2(line[i - 6].x - line[i].x, line[i - 6].y - line[i].y).angle())) > 0.85:
			n = clampi(int(i * 5.0 / (Body.STEP * Body.VOX)) - 1, 5, LONG)
			break
	var out: bool = w.st == "plough"                   # charging, its head is out in front
	if out:
		if n < 6:                                        # just turned: nothing behind its head is up yet
			n = 0
		var end := mini(line.size() - 1, int(n * Body.STEP * Body.VOX / 5.0))
		for i in range(line.size()):
			line[i].z += 26.0 * clampf(w.show_wake - 0.6, 0.0, 1.0) * smoothstep(70.0, 0.0, i)
			line[i].z -= 46.0 * smoothstep(34.0, 0.0, end - i) * smoothstep(2.0, 16.0, i)      # however short, its end is down in the sand
	var way: Vector2 = Vector2.from_angle(w.wake_a)
	var hurt := {}
	for i in range(LONG):
		if w.broken(w._piece(i + 3)):
			hurt[i] = true
	Body.draw(v, line, {"mouth": out, "look": Vector3(way.x, way.y, 0.10).normalized(), "open": w.gape, "crown": w.crown, "flat": true, "head": (track[0] - track[-1]).normalized(), "first": 16.0, "n": n, "swim": true, "shut": out, "broken": hurt, "floor": h.floor_z,
		"ground": func(q: Vector2) -> float: return h.top(q) - 1.5 if h.rock(q, 6.0).is_empty() else 1e5})
