extends RefCounted
## The Moon worm's body: a curve strung with loose collars of hide over the
## light it carries, a round maw with hooks that fold over it, a crown of bone.
## deep/moon_worm.gd says where the curve runs; this only draws it. Models:
## art/voxel/pipeline/giant_moonworm.py. Positions are (x, y, height), world
## units; the height is above the plane you fly on.

const Limbs := preload("res://src/art/limbs.gd")
const Worm := preload("res://src/planets/giants/worm_body.gd")
const N := "vx_dp_worm_"
const VOX := 1.5
const STEP := 24.5                # voxels between two lengths
const FIRST := 24.0
const AXIS := 46.0                # the middle line above a part's foot
const SIZE := 1.2                 # drawn this much bigger than its model
const R := 37.0 * VOX * SIZE      # how thick it is
const LONG := 50                  # lengths, the tail with them
const FANGS := 7
const HORNS := 11
const PINK := Color(1.0, 0.30, 0.52)
const GAP := STEP * VOX * SIZE    # the same step in world units

static func girth(i: int) -> float:
	return 0.90 + 0.14 * smoothstep(0.0, 5.0, float(i)) + 0.035 * sin(i * 0.9) + 0.03 * (Worm.lot(i, 7) - 0.5) - 0.36 * smoothstep(LONG * 0.55, float(LONG), float(i))

static func shell(i: int) -> String:
	return "ring_" + "abcd"[(i * 3 + int(Worm.lot(i, 9) * 1.99) * 2) % 4]

## Where length i is along the body, world units from the head's root.
static func along(i: int) -> float:
	return FIRST * VOX * SIZE + GAP * i

## Draws it. line: from the head back, evenly. o: open (0..1), crown (0 laid
## back .. 1 spread), look (the way the head points), sore {length: true},
## broken {length: true}, lit (0..1, all its light), flash, hot {length: 0..1
## hit just now}, from / to (only this part of its lengths), mouth, tail,
## swell and twist and shift as in worm_body, clear (Callable of a Vector3:
## false where rock hides it), back (which way its back faces), flood (0..1
## how much light it throws).
static func draw(v, line: PackedVector3Array, o: Dictionary):
	var flash: float = o.get("flash", 0.0)
	var broken: Dictionary = o.get("broken", {})
	var sore: Dictionary = o.get("sore", {})
	var hot: Dictionary = o.get("hot", {})
	var clear: Callable = o.get("clear", Callable())
	var swell: Callable = o.get("swell", Callable())
	var twist: Callable = o.get("twist", Callable())
	var n := mini(int(o.get("n", LONG)), LONG)
	var spots := _strung(line, n, o.get("shift", Callable()))
	var lit: float = o.get("lit", 1.0)
	var gild: Dictionary = o.get("gild", {})      # {length: how strongly it glows gold}
	if bool(o.get("mouth", true)) and not spots.is_empty() and (not clear.is_valid() or clear.call(line[0])):
		_head(v, line[0], o.get("look", (line[0] - line[mini(2, line.size() - 1)]).normalized()), spots[0][2], o, flash)
	for i in range(int(o.get("from", 0)), mini(spots.size(), int(o.get("to", LONG)))):
		var p: Vector3 = spots[i][0]
		if clear.is_valid() and not clear.call(p):
			continue
		var s := SIZE * girth(i)
		var w := Limbs.aim(spots[i][1], spots[i][2])
		if twist.is_valid():
			w = Basis(w.x, float(twist.call(i))) * w
		if swell.is_valid():
			s *= float(swell.call(i))
		var fl := maxf(flash, float(hot.get(i, 0.0)))
		v.gild = float(gild.get(i, 0.0))
		if i == n - 1 and bool(o.get("tail", true)):
			_part(v, "tail", p, w, Vector3(22, 0, AXIS), s * 0.98, fl)
			continue
		_part(v, "ring_x" if broken.has(i) or lit < 0.05 else "ring_" + ("o" if i % 2 else "p") if sore.has(i) else shell(i), p, w, Vector3(0, 0, AXIS), s, fl)
		if Worm.lot(i, 4) > 0.30 and i < n - 3:
			var b := Basis(w.x, (Worm.lot(i, 1) - 0.5) * 0.7) * w
			b = Basis(b.y, -(Worm.lot(i, 2) - 0.35) * 0.4) * b
			_stand(v, "fin_%d" % int(Worm.lot(i, 5) * 2.99), p + b.z * 33.0 * VOX * s, b, Vector3(20, 0, 4), s * lerpf(0.45, 1.15, Worm.lot(i, 3)) * (1.0 - 0.5 * smoothstep(20.0, float(LONG), float(i))), fl, 14.0, -18.0)
	v.gild = 0.0

## Its light on what is round it: [[place (Vector3), strength], ...] for the
## cave's picture and the ship, the nearest to `near` first.
static func lamps(line: PackedVector3Array, o: Dictionary, most: int) -> Array:
	var out: Array = []
	var each := maxi(2, int(ceilf(line.size() * 1.0 / most)))
	var broken: Dictionary = o.get("broken", {})
	for i in range(0, line.size(), each):
		var k := int(line_len(line, i) / GAP)
		out.append([line[i], (0.35 if broken.has(k) else 1.0) * float(o.get("lit", 1.0))])
	return out

static func line_len(line: PackedVector3Array, i: int) -> float:
	return line[0].distance_to(line[mini(1, line.size() - 1)]) * i

static func _strung(line: PackedVector3Array, n: int, shift: Callable) -> Array:
	var out := Worm.places(line, FIRST * SIZE, STEP * SIZE, n, shift)
	# its back is up, and a little towards you where it climbs or dives
	for i in range(out.size()):
		var d: Vector3 = out[i][1]
		var z := Vector3(0, -0.12, 1)
		z = z - d * z.dot(d)
		out[i].append(z.normalized() if z.length() > 0.05 else Vector3(0, -1, 0))
	return out

static func _order(v, p: Vector3) -> float:
	return p.y + p.z / maxf(v.view_tan, 0.05)

static func _part(v, what: String, p: Vector3, w: Basis, pivot: Vector3, s: float, flash: float):
	v.put_limb(N + what, p, w, pivot, s, flash, _order(v, p))

static func _stand(v, what: String, p: Vector3, w: Basis, pivot: Vector3, s: float, flash: float, tall := 0.0, ahead := 0.0):
	v.put_limb(N + what, p, w, pivot, s, flash, _order(v, p + (w.z * tall + w.x * ahead) * VOX * s))

static func _head(v, at: Vector3, d: Vector3, up: Vector3, o: Dictionary, flash: float):
	var k: float = SIZE * float(o.get("head", 1.0))
	var z := up - d * up.dot(d)
	var w := Limbs.aim(d, z.normalized() if z.length() > 0.05 else Vector3(0, -1, 0))
	var roll: float = o.get("roll", 0.0)
	_part(v, "head", at, Basis(w.x, roll) * w, Vector3(-30, 0, AXIS), k, flash)
	var open: float = clampf(float(o.get("open", 0.0)), 0.0, 1.1)
	var sway: Callable = o.get("jaw", Callable())
	for i in range(FANGS):
		var a := TAU * (i + 0.5) / FANGS + roll + (Worm.lot(i, 21) - 0.5) * 0.18
		var out := (w.z * cos(a) + w.y * sin(a)).normalized()
		var swing := lerpf(-0.62, 0.62, open) + (float(sway.call(i)) if sway.is_valid() else 0.0)
		var x := (w.x * cos(swing) + out * sin(swing)).normalized()
		var zz := (out * cos(swing) - w.x * sin(swing)).normalized()
		_stand(v, "fang_%d" % (1 if i == 2 or i == 5 else 0), at + (w.x * 43.0 + out * 36.0) * VOX * k, Basis(x, zz.cross(x), zz), Vector3(-26, 0, 8), k * [1.0, 0.84, 1.1, 0.92, 1.12, 0.9, 1.04][i], flash, 0.0, 30.0)
	var spread: float = clampf(float(o.get("crown", open)), 0.0, 1.15)
	var beat: Callable = o.get("sway", Callable())
	for i in range(HORNS):
		var a := TAU * (i + 0.2) / HORNS + (Worm.lot(i, 5) - 0.5) * 0.24
		var out := (w.z * cos(a) + w.y * sin(a)).normalized()
		var swing := lerpf(0.14, 1.30, spread) + (Worm.lot(i, 6) - 0.5) * lerpf(0.12, 0.40, spread) + (float(beat.call(i)) if beat.is_valid() else 0.0)
		var x := (out * sin(swing) - w.x * cos(swing)).normalized()
		var zz := (out * cos(swing) + w.x * sin(swing)).normalized()
		_stand(v, "horn_%d" % ((i * 2) % 3), at + (w.x * 15.0 + out * 38.0) * VOX * k, Basis(x, zz.cross(x), zz), Vector3(-40, 0, 7), k * [0.86, 1.05, 0.7, 1.12, 0.92, 0.66, 1.08, 0.82, 0.98, 0.72, 1.1][i], flash, 0.0, 30.0)
