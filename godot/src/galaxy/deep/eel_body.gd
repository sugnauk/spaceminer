extends RefCounted
## The Ring eel's body: bands of muscle strung along a curve, crusted in ice or
## bare, a ribbon fin above and below, gill plates that open like air brakes, two
## swept vanes, and a ram of bone over a jaw of needles. deep/ring_eel.gd says
## where the curve runs; this only draws it. Models:
## art/voxel/pipeline/giant_ringeel.py. Positions are (x, y, height), world
## units, the height above the plane you fly on.

const Limbs := preload("res://src/art/limbs.gd")
const N := "vx_dp_eel_"
const VOX := 1.5
const STEP := 24.5                # voxels between two lengths
const FIRST := 20.0
const AXIS := 46.0                # the middle line above a part's foot
const SIZE := 1.2                 # drawn this much bigger than its model
const R := 33.0 * VOX * SIZE      # how thick it is
const LONG := 46                  # lengths, the tail with them
const GAP := STEP * VOX * SIZE    # the same step in world units, where it is thickest
const SK := 30.0                  # the head's own unit, in its voxels ...
const SX := -33.0
const BIG := 1.10                 # ... and how much bigger it is drawn
const VANE := 2                   # the length its vanes grow from
const RED := Color(1.0, 0.30, 0.16)
const LEAN := Vector3(0, -0.52, 1)     # its back leans away from you, so its flank shows

static func girth(i: int) -> float:
	return 0.94 + 0.10 * smoothstep(0.0, 7.0, float(i)) - 0.62 * smoothstep(LONG * 0.36, float(LONG), float(i))

static var _at := PackedFloat32Array()

## Where length i is along the body, world units from the head's root: they
## stand closer where it is thinner, or there would be gaps.
static func along(i: int) -> float:
	if _at.is_empty():
		var x := FIRST * VOX * SIZE
		for k in range(LONG + 1):
			_at.append(x)
			x += GAP * (girth(k) + girth(k + 1)) * 0.5
	return _at[clampi(i, 0, LONG)]

static func long() -> float:
	return along(LONG) + 60.0

static func head_way(look: Vector3, up: Vector3) -> Basis:
	var d := look.normalized()
	var z := up - d * up.dot(d)
	return Limbs.aim(d, z.normalized() if z.length() > 0.05 else Vector3(0, -1, 0))

## Where a place on its skull is: x, y, z in the head's own units.
static func on_skull(at: Vector3, w: Basis, open: float, q: Vector3) -> Vector3:
	var u := VOX * SIZE * BIG * SK
	var h := Vector3(0.3, 0, 0.0)
	return at + w * h * u + _tilt(w, open * 0.34) * (q - h) * u

static func _tilt(w: Basis, a: float) -> Basis:
	return Basis(w.y, -a) * w

## Draws it. line: from the head back, evenly. o: look, open (0..1), flare (its
## gills, 0 shut .. 1), skin (a letter a length: c crusted in ice, p bare, o
## vents open, x burnt out), flash, hot {length: 0..1}, t, roll (how far it
## leans over: a Vector3, its back), head, n.
static func draw(v, line: PackedVector3Array, o: Dictionary):
	var flash: float = o.get("flash", 0.0)
	var hot: Dictionary = o.get("hot", {})
	var skin: PackedStringArray = o.get("skin", PackedStringArray())
	var t: float = o.get("t", 0.0)
	var up: Vector3 = o.get("up", LEAN)
	var spots := strung(line, mini(int(o.get("n", LONG)), LONG), up)
	if spots.is_empty():
		return
	for i in range(spots.size()):
		var p: Vector3 = spots[i][0]
		var w: Basis = spots[i][1]
		var s := SIZE * girth(i)
		var fl := maxf(flash, float(hot.get(i, 0.0)))
		v.gild = float((o.get("gild", {}) as Dictionary).get(i, 0.0))      # {length: how strongly it glows gold}
		var k: String = skin[i] if i < skin.size() else "p"
		var warm := "c" if k == "c" else "h"
		if i == LONG - 1:
			_part(v, "tail_" + warm, p, w, Vector3(38, 0, 35), s * 1.5, fl)
			continue
		if i == 0:
			_part(v, "neck", p, w, Vector3(0, 0, AXIS), s, fl)
			_gills(v, p, w, s, float(o.get("flare", 0.0)), fl)
			continue
		_part(v, "ring_x" if k == "x" else "ring_%s%d" % [k, (i * 3 + i / 4) % 2], p, w, Vector3(0, 0, AXIS), s, fl)
		var high := s * lerpf(0.40, 1.15, smoothstep(0.0, 9.0, float(i))) * lerpf(1.0, 1.25, smoothstep(18.0, float(LONG), float(i)))
		var sail := "sail_%s%d" % [warm, (i + i / 3) % 2]
		for sd: float in [1.0, -1.0]:
			var a := 0.20 * sin(t * 3.4 - i * 0.5 + sd)
			var b := Basis(w.x, a) * w
			if sd < 0.0:                                  # the one below: turned over, still swept back
				b = Basis(b.x, -b.y, -b.z)
			var q := p + b.z * 29.0 * VOX * s
			v.put_limb(N + sail, q, b, Vector3(0, 0, 3), high if sd > 0.0 else high * 0.72, fl, _order(v, q + b.z * (14.0 if sd > 0.0 else -34.0) * VOX * s))
		if i == VANE:
			for sd: float in [1.0, -1.0]:
				var b := Basis(w.x, (0.20 + 0.10 * sin(t * 2.2 + sd)) * sd) * w
				b = Basis(b.z, -lerpf(0.42, -0.05, float(o.get("flare", 0.0))) * sd) * b
				var at := p + w.y * sd * 28.0 * VOX * s - w.z * 12.0 * VOX * s
				v.put_limb(N + "vane_%s_%s" % ["r" if sd > 0.0 else "l", warm], at, b, Vector3(44, -34.0 * sd, 7), s * 1.5, fl, _order(v, at + b.y * sd * 50.0))
	v.gild = 0.0
	if bool(o.get("head", true)):
		_head(v, line[0], head_way(o.get("look", (line[0] - line[mini(2, line.size() - 1)]).normalized()), up), o, flash)

## [[place, axes], ...] of its lengths.
static func strung(line: PackedVector3Array, n: int, up := LEAN) -> Array:
	var out: Array = []
	var k := 1
	var l := 0.0
	for i in range(n):
		var far := along(i)
		while k < line.size() and l + line[k - 1].distance_to(line[k]) < far:
			l += line[k - 1].distance_to(line[k])
			k += 1
		if k >= line.size():
			break
		var p := line[k - 1].lerp(line[k], clampf((far - l) / maxf(0.01, line[k - 1].distance_to(line[k])), 0.0, 1.0))
		var d := (line[maxi(k - 2, 0)] - line[mini(k + 1, line.size() - 1)]).normalized()
		var z := up - d * up.dot(d)
		out.append([p, Limbs.aim(d, z.normalized() if z.length() > 0.05 else Vector3(0, -1, 0))])
	return out

static func _order(v, p: Vector3) -> float:
	return p.y + p.z / maxf(v.view_tan, 0.05)

static func _part(v, what: String, p: Vector3, w: Basis, pivot: Vector3, s: float, flash: float):
	v.put_limb(N + what, p, w, pivot, s, flash, _order(v, p))

static func _gills(v, p: Vector3, w: Basis, s: float, flare: float, flash: float):
	var u := VOX * s
	for k in range(4):
		for sd: float in [1.0, -1.0]:
			var b := Basis(w.z, (0.03 + (0.40 + 0.05 * k) * flare) * sd) * w
			var at := p + w.x * (-24.5 + 12.25 * (k + 1)) * u + w.y * sd * 32.0 * u
			v.put_limb(N + ("gill_r" if sd > 0.0 else "gill_l"), at, b, Vector3(12, 7.0 * sd, AXIS), s, flash, _order(v, p + w.y * sd * 20.0) + 1.0 + k)

static func _head(v, at: Vector3, w: Basis, o: Dictionary, flash: float):
	var k := SIZE * BIG
	var u := VOX * k * SK
	var open: float = clampf(float(o.get("open", 0.0)), 0.0, 1.3)
	var top := _tilt(w, open * 0.34)
	var low := _tilt(w, -open * 0.62)
	var hu := at + w.x * 0.3 * u
	var hd := at + (w.x * 0.22 - w.z * 0.24) * u
	_part(v, "jaw", hd, low, Vector3(SX + 0.2 * SK, 0, 24), k, flash)
	v.put_limb(N + "skull", hu, top, Vector3(SX + 0.3 * SK, 0, 24), k, flash, _order(v, hu + top.z * 14.0))
