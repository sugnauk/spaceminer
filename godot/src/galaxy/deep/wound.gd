extends "res://src/galaxy/deep/hollow.gd"
## The cracked moon the Moon drinker sits on (galaxy/deep/deep.gd): ground
## GROUND under you, the hole in the middle of it, and the sky over its edge.
## The ground is a picture; how far it has split (`open`), the melt in it and
## what lies burning on it are live (shaders/cracked_moon.gdshader). On the way
## in you come down to it out of the sky (`near` under 1).
##
## moon_drinker.gd tears it: rift() runs a crack along a line, burn() leaves a
## pool. Neither hurts by itself: what comes up out of them does.

const Limbs := preload("res://src/art/limbs.gd")
const GROUND := -130.0
const HOLE := Vector2(0, -60)
const SIDE := 940.0
const TOP := -330.0
const LOW := 640.0
const TILT := 48.0                # the camera its ground is painted for (art/voxel/pipeline/wound_moon.py)
const TAN := 1.1106               # its tangent
const SEEN := Vector2(0, -60 - GROUND * TAN)      # the hole as you see it
const HALF := 74.0                # of a rift's ribbon
const N := "vx_dp_drinker_"

var near := 1.0
var open := 0.2                   # how far the ground has split ...
var open_to := 0.2                # ... and will
var heat := 1.0
var drink := 0.0
var shade := Vector4(60, -20, 400, 0.0)
var pools: Array = []             # {p, r, k, t, of}
var rifts: Array = []             # {pts, x (how far along it has run), len, gape, hot, left, t, of}
var belt: Array = []              # what drifts round it
var ribbon: Node2D
var r2 := RandomNumberGenerator.new()

func _init(_name: String, o: Vector2):
	at = o
	d = {"tilt": TILT, "tall": 400.0, "z0": 260.0}
	view = Rect2(-1500, -1130, 3000, 2330)
	rect = Rect2(-1500, -1130, 3000, 2530)
	night = Color(0.010, 0.012, 0.026)
	shine = {"room_lights": true, "sun_power": 1.0, "sun_col": Color(0.80, 0.88, 1.0), "rim_col": Color(0.45, 0.58, 0.95), "amb_col": Color(0.17, 0.19, 0.28), "fill_col": Color(0.40, 0.42, 0.54)}
	way = PackedVector2Array([Vector2(0, 430)])
	r2.seed = 41
	for i in range(34):
		var a := r2.randf() * TAU
		belt.append({"a": a, "r": r2.randf_range(620, 1500), "z": r2.randf_range(80.0, 420.0), "v": r2.randf_range(0.006, 0.022), "k": r2.randi() % 3, "s": r2.randf_range(0.25, 1.1) * (1.0 if i % 6 else 1.9), "turn": r2.randf() * TAU, "spin": r2.randf_range(-0.3, 0.3)})

func along(p: Vector2) -> Array:
	return [0.0, p.distance_to(way[0])]

func nodes(_name: String) -> Dictionary:
	var ground := _picture("wound", false)
	ground.material.shader = preload("res://shaders/cracked_moon.gdshader")
	ribbon = _sheet(preload("res://shaders/rift.gdshader"), _ribbons)
	for n in [ground, ribbon]:
		n.material.set_shader_parameter("puff", preload("res://assets/deep/cloud_puff.webp"))
	ground.material.set_shader_parameter("hole", SEEN)
	made = [ground, ribbon]
	return {"low": made, "mid": [], "top": []}

func rock(_p: Vector2) -> float:
	return -500.0

func clear(p: Vector2, _r := EDGE) -> Array:
	return [p.clamp(Vector2(-SIDE, TOP), Vector2(SIDE, LOW if near >= 1.0 else 1000.0)), Vector2.ZERO]

## The ground's place at the ships' height p, as it is seen.
static func seen(p: Vector2) -> Vector2:
	return p - Vector2(0, GROUND * TAN)

## A crack from a to b, open for so long. Gives it, for whoever runs along it.
func rift(a: Vector2, b: Vector2, of := 7.0) -> Dictionary:
	var L := a.distance_to(b)
	var dir := (b - a) / maxf(L, 1.0)
	var pts: Array = [a]
	var n := maxi(3, int(L / 46.0))
	for i in range(1, n + 1):
		var f := i / float(n)
		pts.append(a.lerp(b, f) + dir.orthogonal() * r2.randf_range(-15.0, 15.0) * (1.0 if i < n else 0.4))
	var q := {"pts": pts, "x": 0.0, "len": L, "gape": 0.35, "hot": 0.7, "left": 1.0, "t": 0.0, "of": of}
	if rifts.size() > 12:
		rifts.remove_at(0)
	rifts.append(q)
	return q

func burn(p: Vector2, r: float, of := 5.0):
	if pools.size() >= 14:
		pools.remove_at(0)
	pools.append({"p": p, "r": r, "k": 1.0, "t": 0.0, "of": of})

## Where a rift is, x along it.
static func on(q: Dictionary, x: float) -> Vector2:
	var pts: Array = q.pts
	var f := clampf(x / maxf(1.0, float(q.len)), 0.0, 1.0) * (pts.size() - 1)
	var i := mini(int(f), pts.size() - 2)
	return (pts[i] as Vector2).lerp(pts[i + 1], f - i)

func go(dt: float):
	open = move_toward(open, open_to, dt * 0.16)
	for i in range(rifts.size() - 1, -1, -1):
		var q: Dictionary = rifts[i]
		q.t = float(q.t) + dt
		var u := float(q.t) / float(q.of)
		if u > 0.35:
			q.hot = minf(float(q.hot), 1.0 - smoothstep(0.35, 0.8, u))
			q.left = 1.0 - smoothstep(0.75, 1.0, u)
		if u >= 1.0:
			rifts.remove_at(i)
	for i in range(pools.size() - 1, -1, -1):
		var b: Dictionary = pools[i]
		b.t = float(b.t) + dt
		b.k = minf(1.0, float(b.t) * 8.0) * (1.0 - smoothstep(0.4, 1.0, float(b.t) / float(b.of)))
		if float(b.t) >= float(b.of):
			pools.remove_at(i)
	for b in belt:
		b.a = float(b.a) + dt * float(b.v)
		b.turn = float(b.turn) + dt * float(b.spin)

func _ribbons(n: Node2D):
	var up := Vector2(0, -GROUND * TAN)
	for q in rifts:
		var pts: Array = q.pts
		var L := PackedVector2Array()
		var R := PackedVector2Array()
		var run := PackedFloat32Array()
		var far := float(q.x) / maxf(1.0, float(q.len)) * (pts.size() - 1)
		for i in range(pts.size()):
			if i > ceilf(far):
				break
			var p: Vector2 = pts[i]
			if i > far:
				p = (pts[i - 1] as Vector2).lerp(p, far - (i - 1))
			var dir := ((pts[mini(i + 1, pts.size() - 1)] as Vector2) - (pts[maxi(i - 1, 0)] as Vector2)).normalized()
			var side := dir.orthogonal() * HALF * Vector2(1.0, 0.9)
			L.append(p + up - side)
			R.append(p + up + side)
			run.append(i * float(q.len) / (pts.size() - 1))
		for i in range(L.size() - 1):
			var a := _tint(q, i, far)
			var b := _tint(q, i + 1, far)
			n.draw_primitive(PackedVector2Array([L[i], R[i], R[i + 1], L[i + 1]]), PackedColorArray([a, a, b, b]), PackedVector2Array([Vector2(-1, run[i]), Vector2(1, run[i]), Vector2(1, run[i + 1]), Vector2(-1, run[i + 1])]))

## It is widest in its middle and runs out to nothing.
func _tint(q: Dictionary, i: int, far: float) -> Color:
	var k := clampf((far - i) / 1.6, 0.0, 1.0) * minf(1.0, 0.45 + i * 0.4)
	return Color(float(q.gape) * k, float(q.hot), float(q.left) * minf(1.0, k * 3.0), 1.0)

func draw_motes(v):
	for b in belt:
		var a := float(b.a)
		var p := HOLE + Vector2(cos(a) * float(b.r) * 1.15, sin(a) * float(b.r) * 0.9 - 330.0) * lerpf(0.55, 1.0, near)
		if p.y > -300.0:                             # (only those over its edge, not in front of you)
			continue
		var x := float(b.turn)
		v.put_limb(N + "slab_%d" % int(b.k), Vector3(p.x + at.x, p.y + at.y, 60.0), Limbs.aim(Vector3(cos(x), sin(x), 0.5), Vector3(0.5 * sin(x * 1.3), 0.3, 1.0).normalized()), Vector3(0, 0, 18), float(b.s) * near, 0.0, -1.0e6 + float(b.z))

func light():
	super()
	var m: ShaderMaterial = made[0].material
	m.set_shader_parameter("near", near)
	m.set_shader_parameter("open", open)
	m.set_shader_parameter("heat", heat)
	m.set_shader_parameter("drink", drink)
	m.set_shader_parameter("shade", shade)
	var a := PackedVector4Array()
	for b in pools:
		a.append(Vector4(b.p.x, b.p.y, float(b.r), float(b.k)))
	while a.size() < 14:
		a.append(Vector4.ZERO)
	m.set_shader_parameter("burn", a)
	m.set_shader_parameter("burns", pools.size())
