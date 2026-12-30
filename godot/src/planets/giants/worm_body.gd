extends RefCounted
## The Great worm's body: a curve strung with lengths of shell, a head and
## four jaws, every part turned live (art/limbs.gd). giants/great_worm.gd says
## where the curve runs and what the mouth does; this only draws it. Models:
## art/voxel/pipeline/giant_worm.py. Positions are (x, y, height), world units.

const Limbs := preload("res://src/art/limbs.gd")
const N := "vx_gb_worm_"
const VOX := 1.5
const STEP := 15.0                # voxels between two lengths: only shell shows
const FIRST := 13.0               # ... from its head to the first
const AXIS := 40.0                # the body's middle line, above a part's foot
const HEAD_Z := 47.0              # ... and the head's
const JAW_Z := 5.0
const HINGE := 30.0               # a jaw's hinge out from the middle line
const R := 36.0 * VOX
const CROWN := 9                  # blades of its crown, all round but under its chin
const FINS := [3, 0, 1, 2, 4, 3, 0, 2, 2, 1, 4]                # which fin stands on each length, and again
const GONE := [1, 5, 9, 10, 13, 17, 19, 23, 27, 28, 32, 37, 39, 44, 48]   # lengths with none
const IRON := {3: 0.55, 4: -0.95, 10: 0.4, 15: -0.6, 24: 0.7, 33: -0.45, 41: 0.5}       # lengths with an old harpoon in them, and how far round

## A smooth curve through points, as evenly spaced as they are, `each` steps
## between two of them.
static func curve(pts: Array, each := 10) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in range(pts.size() - 1):
		var a: Vector3 = pts[maxi(i - 1, 0)]
		var b: Vector3 = pts[i]
		var c: Vector3 = pts[i + 1]
		var d: Vector3 = pts[mini(i + 2, pts.size() - 1)]
		for k in range(each):
			out.append(b.cubic_interpolate(c, a, d, float(k) / each))
	out.append(pts[-1])
	return out

## The same line with a point every `step`, as long as `reach` (it runs on
## straight if the line is shorter).
static func even(line: PackedVector3Array, step: float, reach: float) -> PackedVector3Array:
	var out := PackedVector3Array([line[0]])
	var n := int(reach / step)
	var left := step
	for i in range(1, line.size()):
		var a := line[i - 1]
		var l := a.distance_to(line[i])
		var u := left
		while u <= l and out.size() <= n:
			out.append(a.lerp(line[i], u / l))
			u += step
		left = u - l
		if out.size() > n:
			return out
	var d := (line[-1] - line[-2]).normalized() if line.size() > 1 else Vector3(0, 0, -1)
	while out.size() <= n:
		out.append(out[-1] + d * step)
	return out

## An even line with its corners taken off: each point the middle of the
## `wide` on either side of it. Its two ends stay where they are.
static func soft(line: PackedVector3Array, wide: int) -> PackedVector3Array:
	var n := line.size()
	var sum := PackedVector3Array([Vector3.ZERO])
	for q in line:
		sum.append(sum[-1] + q)
	var out := PackedVector3Array()
	for i in range(n):
		var k := mini(wide, mini(i, n - 1 - i))
		out.append((sum[i + k + 1] - sum[i - k]) / (k * 2 + 1))
	return out

## The lengths along a curve that runs from the head back: [[position, way it
## points (towards the head)], ...], `gap` voxels apart, each moved along by
## shift.call(its number), voxels.
static func places(line: PackedVector3Array, first: float, gap: float, n: int, shift := Callable()) -> Array:
	var out: Array = []
	var m := line.size() - 1
	if m < 1:
		return out
	var gone := PackedFloat32Array([0.0])
	for i in range(1, m + 1):
		gone.append(gone[-1] + line[i].distance_to(line[i - 1]))
	for k in range(n):
		var want: float = (first + gap * k + (float(shift.call(k)) if shift.is_valid() else 0.0)) * VOX
		if want > gone[-1]:
			break
		var i := clampi(gone.bsearch(want), 1, m)
		var u := (want - gone[i - 1]) / maxf(gone[i] - gone[i - 1], 0.001)
		# the way it points turns evenly from one point of the line to the next
		var a := (line[maxi(i - 2, 0)] - line[i]).normalized()
		var b := (line[i - 1] - line[mini(i + 1, m)]).normalized()
		out.append([line[i - 1].lerp(line[i], u), a.lerp(b, u).normalized()])
	return out

## The same with where each one's back is: [position, way, back]. It is handed
## on from the tail (deep in its hole, and still) length by length, so none is
## ever turned over against the next. flat: it lies along the ground, back up.
static func strung(line: PackedVector3Array, first: float, gap: float, n: int, shift: Callable, face: Vector2, flat := false) -> Array:
	var out := places(line, first, gap, n, shift)
	var z := Vector3(0, 0, 1)
	for i in range(out.size() - 1, -1, -1):
		var d: Vector3 = out[i][1]
		if flat:
			z = Vector3(0, 0, 1)
		elif i == out.size() - 1:
			z = back(d, face)
		z = z - d * z.dot(d)
		z = z.normalized() if z.length() > 0.01 else Vector3(-face.x, -face.y, 0)
		out[i].append(z)
	return out

## Which way a part's back faces: up, and away from the way it is heading
## when the body stands on end.
static func back(d: Vector3, head: Vector2) -> Vector3:
	var f := Vector3(head.x, head.y, 0)
	return Vector3(0, 0, 1) * d.dot(f) - f * d.z

## Draws it. line: from the head back. o: head (Vector2, which way it faces),
## open (0 shut .. 1 wide), roll (the jaws' turn), stretch (1 tight .. 1.6
## pulled apart, or a Callable of the length's number), n (lengths), tail,
## broken {number: true}, jaws [false x 4], flash, ground (Callable of a
## Vector2: the height it is buried to), scale, flat (see strung). Callables of a length's number
## shut: the last length is domed, so its end is never an open cut.
## crown: how far its crown is spread, 0 laid back .. 1 a sun (else as open).
## gild: how strongly each glows gold, 0..1 (voxel.gd gild).
## (-1 the head) that make it alive: swell (its size, 1 as it is), shift (moved
## along the body, voxels), twist (turned about its middle line, radians).
static func draw(v, line: PackedVector3Array, o: Dictionary):
	var k: float = o.get("scale", 1.0)
	floor_z = o.get("floor", 0.0)
	var face: Vector2 = o.get("head", Vector2.RIGHT)
	var ground: Callable = o.get("ground", Callable())
	var flash: float = o.get("flash", 0.0)
	var broken: Dictionary = o.get("broken", {})
	var n: int = o.get("n", 20)
	var at: Vector3 = line[0]
	var gap: float = STEP * k * float(o.get("stretch", 1.0))
	var shift: Callable = o.get("shift", Callable())
	var swell: Callable = o.get("swell", Callable())
	var twist: Callable = o.get("twist", Callable())
	var first := float(o.get("first", FIRST)) * k
	var spots := strung(line, first, gap, n, shift, face, bool(o.get("flat", false)))
	var gild: Callable = o.get("gild", Callable())
	if bool(o.get("mouth", true)):
		var d: Vector3 = o.get("look", (line[0] - line[mini(3, line.size() - 1)]).normalized())
		head(v, at, d, back(d, face) if spots.is_empty() else spots[0][2], o, k, ground, flash, INF if spots.is_empty() else (spots[0][0].y + (spots[0][0].z - floor_z) / maxf(v.view_tan, 0.05)))
	var eye := Vector3(0, v.view_tan, 1).normalized()
	for i in range(spots.size()):
		var p: Vector3 = spots[i][0]
		v.gild = float(gild.call(i)) if gild.is_valid() else 0.0
		var last := i == spots.size() - 1 and bool(o.get("tail", false))
		var s := k * girth(i) * (1.0 - 0.34 * smoothstep(0.45, 1.0, float(i) / maxf(1.0, n - 1)) if bool(o.get("tail", false)) else 1.0)
		var w := Limbs.aim(spots[i][1], spots[i][2])
		if twist.is_valid():
			w = Basis(w.x, float(twist.call(i))) * w
		if swell.is_valid():
			s *= float(swell.call(i))
		var room := gap                                  # to the length in front of it
		if i > 0:
			room = maxf(gap * 0.5, p.distance_to(spots[i - 1][0]) / VOX)
		var low: float = ground.call(Vector2(p.x, p.y)) if ground.is_valid() else -INF
		if last:
			tail(v, p, w, s, flash, low, 0.5 + 0.5 * float(o.get("fan", 0.0)))
		else:
			# at a sharp bend you would see into a length: that one has domed ends
			# (not when it is stretched: the skin between is where it can be hurt)
			var bend: bool = float(o.get("stretch", 1.0)) < 1.25 and (i > 0 and (spots[i][1] as Vector3).angle_to(spots[i - 1][1]) > 0.3 or i < spots.size() - 1 and (spots[i][1] as Vector3).angle_to(spots[i + 1][1]) > 0.3)
			# and where the next one is down in the sand, nothing would close it
			if i < spots.size() - 1 and ground.is_valid():
				var q: Vector3 = spots[i + 1][0]
				bend = bend or q.z + R * 0.75 < float(ground.call(Vector2(q.x, q.y))) and absf((spots[i][1] as Vector3).z) < 0.8
			bend = bend or i == spots.size() - 1 and bool(o.get("shut", false))
			bend = bend or i == 0 and bool(o.get("mouth", true))      # its neck: seen past the head when it looks round
			_part(v, "ring_x" if broken.has(i) else "ring_k" if bend else shell(i), p, w, Vector3(0, 0, AXIS), s, flash, low,
				# seen from behind, a length must not cover the lip that laps over its front
				INF if i == 0 or ((spots[i - 1][0] as Vector3) - p).dot(eye) > 0.0 else room / s - 19.0)
			if not broken.has(i):
				dress(v, i, p, w, s, flash, low, bool(o.get("swim", false)))
	v.gild = 0.0

## Neither a pipe nor a cone: slim behind the head, thick through the middle.
static func girth(i: int) -> float:
	return 0.93 + 0.13 * smoothstep(0.0, 6.0, float(i)) - 0.06 * smoothstep(22.0, 50.0, float(i))

## How tall the blade on its back stands at length i.
static func crest(i: int) -> float:
	return lerpf(0.55, 1.05, smoothstep(0.0, 5.0, float(i))) * (1.0 - 0.62 * smoothstep(16.0, 50.0, float(i)))

## A number 0..1 that is always the same for length (or blade) i: what makes
## no two of its spikes alike. `of`: which thing about it.
static func lot(i: int, of := 0) -> float:
	return fposmod(sin(i * 12.9898 + of * 78.233) * 43758.5453, 1.0)

## Which shell length i wears.
static func shell(i: int) -> String:
	return "ring_" + "abcd"[int(lot(i, 9) * 3.99) if i % 2 == 0 else (i / 2) % 4]

## What stands on a length: the fins of its sail, and what hunters left. The
## fins are old: some tall, some snapped, leaning this way and that, and here
## and there one is gone.
static func dress(v, i: int, p: Vector3, w: Basis, s: float, flash: float, low: float, swim := false):
	if GONE.find(i) < 0:
		var tilt := (lot(i, 1) - 0.5) * 0.6
		var rake := (lot(i, 2) - 0.45) * 0.55
		var b := Basis(w.x, tilt) * w
		b = Basis(b.y, -rake) * b
		var size := crest(i) * (lerpf(0.72, 1.22, lot(i, 3)) if i % 2 == 0 else lerpf(0.34, 0.62, lot(i, 3)))
		_stand(v, "blade_%d" % FINS[i % FINS.size()], p + (w.z * 32.0 + w.x * (lot(i, 4) - 0.5) * 9.0) * VOX * s, b, Vector3(0, 0, 3), s * size, flash, low, 20.0)
	if IRON.has(i) and not swim:
		var out := (w.z * cos(float(IRON[i])) + w.y * sin(float(IRON[i]))).normalized()
		_stand(v, "harpoon", p + out * 33.0 * VOX * s, Basis(w.x, out.cross(w.x), out), Vector3(8, 0, 0), s * 0.9, flash, low, 16.0)

## The last length and the scythes at its end. fan: how wide they stand.
static func tail(v, p: Vector3, w: Basis, s: float, flash: float, low: float, fan := 0.5):
	_part(v, "tail", p, w, Vector3(36, 0, AXIS), s, flash, low)
	var end := p - w.x * 62.0 * VOX * s
	for q in [[0.12, 1.06, 0.0], [0.98, 0.74, 0.12], [-0.72, 0.93, -0.1], [1.75, 0.66, -0.06], [-2.05, 0.52, 0.16]]:
		var out := (w.z * cos(q[0]) + w.y * sin(q[0])).normalized()
		var a := lerpf(-0.45, 0.35, fan) + float(q[2])
		var x := (w.x * cos(a) + out * sin(-a)).normalized()
		var z := (out * cos(a) + w.x * sin(a)).normalized()
		_stand(v, "scythe_x" if float(q[1]) == 0.93 else "scythe", end, Basis(x, z.cross(x), z), Vector3(31, 0, 7), s * float(q[1]), flash, low, 20.0, -24.0)

## A part that grows out of another: sorted by a place `tall` up its own z and
## `along` its x, not by its root.
static func _stand(v, what: String, p: Vector3, w: Basis, pivot: Vector3, s: float, flash: float, low: float, tall := 0.0, along := 0.0):
	var c := p + (w.z * tall + w.x * along) * VOX * s
	v.put_limb(N + what, p, w, pivot, s, flash, c.y + (c.z - floor_z) / maxf(v.view_tan, 0.05), low)

## floor: the height all parts are sorted from, whatever sand is heaped up.
static var floor_z := 0.0
static func _part(v, what: String, p: Vector3, w: Basis, pivot: Vector3, s: float, flash: float, low: float, upto := INF):
	v.put_limb(N + what, p, w, pivot, s, flash, p.y + (p.z - floor_z) / maxf(v.view_tan, 0.05), low, upto)

## The head at `at` (where the body ends), looking along d. up: its neck's back.
## neck: how near the first length is drawn.
static func head(v, at: Vector3, d: Vector3, up: Vector3, o: Dictionary, k: float, ground: Callable, flash: float, neck := INF):
	var w := Limbs.aim(d, up)
	if o.has("twist"):
		w = Basis(w.x, float(o.twist.call(-1))) * w
	var low: float = ground.call(Vector2(at.x, at.y)) if ground.is_valid() else -INF
	# seen from behind, its neck goes over the back of its head
	var order: float = at.y + (at.z - floor_z) / maxf(v.view_tan, 0.05)
	if w.x.dot(Vector3(0, v.view_tan, 1)) < 0.0:
		order = minf(order, neck - 0.5)
	v.put_limb(N + "head", at, w, Vector3(-32, 0, HEAD_Z), k, flash, order, low)
	var open: float = clampf(float(o.get("open", 0.0)), 0.0, 1.0)
	var bad: Array = o.get("jaws", [false, false, false, false])
	var hot: float = o.get("glow", open)
	if hot > 0.02:
		var m := at + w.x * 58.0 * VOX * k
		v.add_light(Vector2(m.x, m.y - m.z * v.view_tan), 20.0, 215.0 * k, Color(1.0, 0.55, 0.2), 0.9 * hot)
	var sway: Callable = o.get("jaw", Callable())
	var gild: Callable = o.get("gild", Callable())
	v.gild = float(gild.call(-1)) if gild.is_valid() else 0.0
	for i in range(4):
		var a := PI * 0.25 + i * PI * 0.5 + float(o.get("roll", 0.0))
		var out := (w.z * cos(a) + w.y * sin(a)).normalized()
		var swing := open * 1.12 + (float(sway.call(i)) if sway.is_valid() else 0.0)
		var jx := (w.x * cos(swing) + out * sin(swing)).normalized()
		var jz := (out * cos(swing) - w.x * sin(swing)).normalized()
		var p := at + (w.x * 39.5 + out * HINGE) * VOX * k
		var lw: float = ground.call(Vector2(p.x, p.y)) if ground.is_valid() else -INF
		var tip := p + jx * 38.0 * VOX * k
		var b := Basis(jx, jz.cross(jx), jz)
		v.put_limb(N + ("jaw_x" if bool(bad[i]) else "jaw_b" if i % 2 else "jaw"), p, b, Vector3(-50, 0, HINGE + JAW_Z), k, flash,
			tip.y + (tip.z - floor_z) / maxf(v.view_tan, 0.05), lw)
	for i in range(4):                                # tusks, between the jaws
		var a := i * PI * 0.5 + float(o.get("roll", 0.0))
		var out := (w.z * cos(a) + w.y * sin(a)).normalized()
		_stand(v, "tusk_x" if i == 1 else "tusk", at + (w.x * 27.0 + out * 33.0) * VOX * k, Basis(w.x, out.cross(w.x), out), Vector3(-28, 0, 8), k * [1.05, 1.0, 0.7, 0.88][i], flash, low, 6.0, 28.0)
	v.gild = float(gild.call(1)) if gild.is_valid() else 0.0
	# its crown: laid back it is one more collar, spread it is a sun behind its head
	var spread: float = clampf(float(o.get("crown", open)), 0.0, 1.15)
	var torn: bool = (o.get("broken", {}) as Dictionary).has(1)
	var beat: Callable = o.get("sway", Callable())
	for i in range(CROWN):
		var a := (i - (CROWN - 1) * 0.5) * 0.56 + (lot(i, 5) - 0.5) * 0.26
		var out := (w.z * cos(a) + w.y * sin(a)).normalized()
		var swing := lerpf(0.16, 1.42, spread) + (lot(i, 6) - 0.5) * lerpf(0.10, 0.42, spread) + (float(beat.call(i)) if beat.is_valid() else 0.0)
		var jx := (out * sin(swing) - w.x * cos(swing)).normalized()
		var jz := (out * cos(swing) + w.x * sin(swing)).normalized()
		_stand(v, "frill_x" if torn and i % 3 != 1 else ["frill", "frill_c", "frill_b", "frill", "frill_c", "frill", "frill_b", "frill_c", "frill"][i], at + (w.x * 7.0 + out * 37.0) * VOX * k, Basis(jx, jz.cross(jx), jz), Vector3(-37, 0, 8), k * [0.8, 1.02, 0.94, 1.22, 1.04, 0.88, 1.2, 0.86, 1.0][i], flash, low, 0.0, 34.0)
	v.gild = 0.0
