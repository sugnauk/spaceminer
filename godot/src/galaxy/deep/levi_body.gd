extends RefCounted
## The Nebula leviathan's body: lengths of scaled hide strung along a curve, a
## veil down its back, two great fins, and a head with a jaw, antlers and
## feelers. deep/leviathan.gd says where the curve runs; this only draws it.
## Models: art/voxel/pipeline/giant_leviathan.py. Positions are (x, y,
## height), world units, the height above the plane you fly on.
##
## It lives half in cloud: draw() is asked twice a frame, once for what is
## under the cloud's face (o.under) and once for what stands out of it.

const Limbs := preload("res://src/art/limbs.gd")
const Worm := preload("res://src/planets/giants/worm_body.gd")
const N := "vx_dp_levi_"
const VOX := 1.5
const STEP := 24.5                # voxels between two lengths
const FIRST := 20.0
const AXIS := 46.0                # the middle line above a part's foot
const SIZE := 1.2                 # drawn this much bigger than its model
const R := 36.0 * VOX * SIZE      # how thick it is
const LONG := 54                  # lengths, the tail with them
const GAP := STEP * VOX * SIZE    # the same step in world units
const SK := 30.0                  # the head's own unit, in its voxels ...
const SX := -29.0
const BIG := 1.17                 # ... and how much bigger it is drawn
const FIN := 4                    # the length its fins grow from
const FEEL := 11
const GOLD := Color(1.0, 0.69, 0.22)

static func girth(i: int) -> float:
	return 0.88 + 0.16 * smoothstep(0.0, 9.0, float(i)) + 0.02 * sin(i * 0.8) - 0.60 * smoothstep(LONG * 0.42, float(LONG), float(i))

static func shell(i: int) -> String:
	return "ring_" + "abcd"[(i * 3 + int(Worm.lot(i, 9) * 1.99) * 2) % 4]

## Where length i is along the body, world units from the head's root.
static func along(i: int) -> float:
	return FIRST * VOX * SIZE + GAP * i

## Its head's own axes: x the way it looks, z the top of its skull.
static func head_way(look: Vector3, up: Vector3) -> Basis:
	var d := look.normalized()
	var z := up - d * up.dot(d)
	return Limbs.aim(d, z.normalized() if z.length() > 0.05 else Vector3(0, -1, 0))

## Where a place on its skull is: x, y, z in the head's own units.
static func on_skull(at: Vector3, w: Basis, open: float, q: Vector3) -> Vector3:
	var u := VOX * SIZE * BIG * SK
	var h := Vector3(0.3, 0, 0.1)
	return at + w * h * u + _tilt(w, open * 0.42) * (q - h) * u

static func _tilt(w: Basis, a: float) -> Basis:
	return Basis(w.y, -a) * w

## Draws it. line: from the head back, evenly. o: look, open (0..1), sore
## {length: true}, broken {length: true}, antlers [left, right: false when
## broken off], lit (0..1), flash, hot {length: 0..1}, spread (its fins, 0
## folded .. 1 wide), flap (a phase), t, bank (Callable of a length: how far it
## rolls), sea (the height of the cloud's face), under, n, tail, head, skip (its
## first so many lengths are not in the line: only its tail).
static func draw(v, line: PackedVector3Array, o: Dictionary):
	var flash: float = o.get("flash", 0.0)
	var broken: Dictionary = o.get("broken", {})
	var sore: Dictionary = o.get("sore", {})
	var hot: Dictionary = o.get("hot", {})
	var sea: float = o.get("sea", -INF)
	var under: bool = o.get("under", false)
	var t: float = o.get("t", 0.0)
	var lit: float = o.get("lit", 1.0)
	var spots := strung(line, mini(int(o.get("n", LONG)), LONG), o.get("bank", Callable()), t)
	if spots.is_empty():
		return
	var last: bool = o.get("tail", true)
	var skip: int = o.get("skip", 0)
	for j in range(spots.size()):
		var p: Vector3 = spots[j][0]
		var i := j + skip
		if i >= LONG:
			break
		var s := SIZE * girth(i)
		var tall := R * girth(i)
		if out_of(p.z, tall * 1.9, tall, sea, under):
			continue
		var w: Basis = spots[j][1]
		var g := -INF if under else sea
		var fl := maxf(flash, float(hot.get(i, 0.0)))
		v.gild = float((o.get("gild", {}) as Dictionary).get(i, 0.0))      # {length: how strongly it glows gold}
		var end: bool = last and i == LONG - 1
		if end:
			_part(v, "tail", p, w, Vector3(34, 0, 36), s * 1.24, fl, g)
			_part(v, "fluke", p - w.x * 88.0 * VOX * s, Basis(w.x, 0.5 * sin(t * 1.7)) * w, Vector3(44, 0, 6), s * 1.55, fl, g)
			continue
		var dead: bool = broken.has(i) or lit < 0.05
		_part(v, "ring_x" if dead else "ring_o" if sore.has(i) else shell(i), p, w, Vector3(0, 0, AXIS), s, fl, g)
		if i >= 1:
			var high := s * lerpf(0.55, 1.22, smoothstep(0.0, 8.0, float(i))) * lerpf(1.0, 0.75, smoothstep(20.0, float(LONG), float(i)))
			var lean := 0.16 * sin(t * 1.9 - i * 0.42)
			var b := Basis(w.x, lean) * w
			_stand(v, "sail_t" if dead else "sail_%d" % ((i * 2 + i / 5) % 3), p + b.z * 33.0 * VOX * s, b, Vector3(0, 0, 3), Vector3(s, s, high), fl, 16.0, g)
		if i == FIN and not dead:
			_fins(v, p, w, s, o, fl, g)
	v.gild = 0.0
	if bool(o.get("head", true)):
		_head(v, line[0], head_way(o.get("look", (line[0] - line[mini(2, line.size() - 1)]).normalized()), spots[0][1].z), o, flash, t)

## Whether something hi over and lo under a middle at height z has nothing to
## show on this side of the cloud's face.
static func out_of(z: float, hi: float, lo: float, sea: float, under: bool) -> bool:
	return (z - lo > sea or z < sea - 250.0) if under else z + hi < sea

## [[place, axes], ...] of its lengths. Its back is up; where it climbs or
## dives it keeps the back it had, so it never spins about itself.
static func strung(line: PackedVector3Array, n: int, bank := Callable(), t := 0.0) -> Array:
	var out := Worm.places(line, FIRST * SIZE, STEP * SIZE, n, Callable())
	var z := Vector3(0, -0.1, 1)
	for i in range(out.size() - 1, -1, -1):
		var d: Vector3 = out[i][1]
		var up := Vector3(0, -0.10, 1)
		up -= d * up.dot(d)
		z -= d * z.dot(d)
		z = z.normalized() if z.length() > 0.02 else Vector3(0, -1, 0)
		var k := smoothstep(0.12, 0.75, up.length())
		z = (z * (1.0 - k) + up.normalized() * k * (1.0 if z.dot(up) > -0.2 or k > 0.7 else -1.0)) if up.length() > 0.02 else z
		z = z.normalized() if z.length() > 0.02 else Vector3(0, -1, 0)
		var w := Limbs.aim(d, z)
		if bank.is_valid():
			w = Basis(w.x, float(bank.call(i))) * w
		out[i] = [out[i][0], w]
	return out

static func _order(v, p: Vector3) -> float:
	return p.y + p.z / maxf(v.view_tan, 0.05)

static func _part(v, what: String, p: Vector3, w: Basis, pivot: Vector3, s: float, flash: float, ground: float):
	v.put_limb(N + what, p, w, pivot, s, flash, _order(v, p), ground)

static func _stand(v, what: String, p: Vector3, w: Basis, pivot: Vector3, s: Vector3, flash: float, tall: float, ground: float):
	v.put_limb(N + what, p, w, pivot, s.z, flash, _order(v, p + w.z * tall * VOX * s.z), ground)

static func _fins(v, p: Vector3, w: Basis, s: float, o: Dictionary, flash: float, ground: float):
	var wide: float = clampf(float(o.get("spread", 0.6)), 0.0, 1.2)
	var beat: float = o.get("flap", 0.0)
	for k: float in [1.0, -1.0]:
		# out of its flank, and back; a beat lifts and drops it
		var up := lerpf(-0.35, 0.32, wide) + 0.42 * sin(beat) * wide
		var back := lerpf(1.15, 0.10, wide) + 0.12 * cos(beat) * wide
		var b := Basis(w.x, up * k) * w
		b = Basis(b.z, -back * k) * b
		b = Basis(b.y, 0.18 * cos(beat) * wide) * b
		var at := p + w.y * k * 30.0 * VOX * s - w.z * 4.0 * VOX * s
		v.put_limb(N + ("fin_r" if k > 0.0 else "fin_l"), at, b, Vector3(44, -62.0 * k, 8), s * 1.45, flash, _order(v, at + b.y * k * 60.0 * VOX - b.x * 40.0 * VOX), ground)

static func _head(v, at: Vector3, w: Basis, o: Dictionary, flash: float, t: float):
	var sea: float = o.get("sea", -INF)
	var under: bool = o.get("under", false)
	if out_of(at.z, 150.0, 90.0, sea, under):
		return
	var g := -INF if under else sea
	var k := SIZE * BIG
	var u := VOX * k * SK
	var open: float = clampf(float(o.get("open", 0.0)), 0.0, 1.15)
	var top := _tilt(w, open * 0.42)
	var low := _tilt(w, -open * 0.62)
	var hu := at + (w.x * 0.3 + w.z * 0.1) * u
	var hd := at + (w.x * 0.22 - w.z * 0.26) * u
	_part(v, "jaw", hd, low, Vector3(SX + 0.2 * SK, 0, 17), k, flash, g)
	v.put_limb(N + "skull", hu, top, Vector3(SX + 0.3 * SK, 0, 21 + 0.1 * SK), k, flash, _order(v, hu + top.z * 14.0), g)
	var horns: Array = o.get("antlers", [true, true])
	for i in range(2):
		var sd := 1.0 if i == 0 else -1.0
		var foot := hu + (top.x * -0.42 + top.y * sd * 0.46 + top.z * 0.70) * u
		var b := Basis(top.x, 0.10 * sd) * top
		v.put_limb(N + ("antler_r" if i == 0 else "antler_l") + ("" if horns[i] else "_x"), foot, b, Vector3(38, -14.0 * sd, 5), k * 1.2, maxf(flash, float(o.get("charge", 0.0))), _order(v, foot + b.z * 40.0 - b.x * 40.0), g)
		_feeler(v, hd + (low.x * 0.95 + low.y * sd * 0.5 - low.z * 0.16) * u, low, sd, o, flash, t, g)

## A feeler off its jaw: it trails, and never lies still.
static func _feeler(v, at: Vector3, w: Basis, sd: float, o: Dictionary, flash: float, t: float, ground: float):
	var step := 17.0 * VOX * SIZE
	var p := at
	var sway: float = o.get("sway", 0.0)
	for i in range(FEEL):
		var f := float(i) / FEEL
		var a := sd * (0.95 + 1.55 * f) + 0.30 * sin(t * 1.5 - i * 0.5 + sd) * (0.3 + f) + sway * f
		var b := -0.35 + 0.55 * f + 0.22 * sin(t * 1.1 - i * 0.6 + sd * 2.0)
		var d := (w.x * cos(a) + w.y * sin(a)) * cos(b) + w.z * sin(b)
		var s := SIZE * lerpf(1.05, 0.42, f)
		v.put_limb(N + "feel", p + d * step * 0.5, Limbs.aim(d), Vector3(0, 0, 4.5), s, flash, null, ground)
		p += d * step * lerpf(1.0, 0.8, f)
	v.put_limb(N + "bead", p, Basis.IDENTITY, Vector3(0, 0, 7), SIZE * 0.8, 0.0, null, ground)

## A small eel along pts, its head first.
static func eel(v, pts: PackedVector3Array, flash := 0.0, ground := -INF, s := 1.0):
	for i in range(pts.size() - 1):
		var d := (pts[i] - pts[i + 1]).normalized()
		var what := "eel_h" if i == 0 else "eel_t" if i == pts.size() - 2 else "eel_b"
		v.put_limb(N + what, (pts[i] + pts[i + 1]) * 0.5, Limbs.aim(d), Vector3(0, 0, 7), s, flash, null, ground)
