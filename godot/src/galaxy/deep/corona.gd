extends "res://src/galaxy/deep/hollow.gd"
## The light of a star, where the Sun moth lives (galaxy/deep/deep.gd). No
## picture: the star, its fire and its light are live (shaders/sun_corona.gdshader),
## and so is the shade behind whatever stands in that light. The star is at the
## top. On the way in it is small and far (`far` under 1). `stones` are loose
## rocks you can hit and hide behind; sun_moth.gd says what else throws a shade.

const TOP := -262.0               # nearer to the star than this you can't go
const SIDE := 960.0
const LOW := 660.0
const ROCK_R := [62.0, 42.0, 27.0, 16.0]      # vx_dp_worm_rock_<n>, half as wide as it is

var far := 1.0
var sun := Vector2(0, -1850)
var sun_r := 1400.0
var flare := 0.0                  # 0..1 it gathers, over 1 it bursts
var dusk := 0.0                   # 1: something has put itself before the star
var stones: Array = []            # {p, v, r, k, turn, spin}
var casters: Array = []           # [place, half its width, how far its shade reaches], new each step
var motes: Array = []             # hot dust going by: {p, v, k, a}
## What drifted too near to it, long ago: model, place, height, size. All of it well under you.
const BIG := [["vx_dp_naut_world_0", Vector2(-1060, -190), -440.0, 1.7], ["vx_dp_naut_world_1", Vector2(-960, 400), -330.0, 0.9], ["vx_dp_naut_world_2", Vector2(-560, 260), -290.0, 0.75],
	["vx_ww_war_bow", Vector2(760, 40), -230.0, 1.0], ["vx_ww_war_mid_p0", Vector2(985, 215), -260.0, 0.95], ["vx_ww_war_stern_p0", Vector2(1180, -120), -280.0, 1.0],
	["vx_ww_haul_mid", Vector2(-330, 660), -240.0, 0.9], ["vx_dp_naut_world_2", Vector2(620, 640), -380.0, 1.3], ["vx_dp_naut_world_1", Vector2(1000, 760), -340.0, 0.8]]
var big: Array = []
var belt: Array = []              # small rocks on their way out: {p, v, z, k, s, turn}
var r2 := RandomNumberGenerator.new()

func _init(_name: String, o: Vector2):
	at = o
	d = {"tilt": 38.0}
	view = Rect2(-1500, -1130, 3000, 2330)
	rect = view
	night = Color(0.02, 0.01, 0.015)
	shine = {"room_lights": true, "sun_power": 1.0, "sun_col": Color(1.0, 0.66, 0.38), "rim_col": Color(1.0, 0.42, 0.14), "amb_col": Color(0.21, 0.12, 0.17), "fill_col": Color(0.46, 0.32, 0.36)}
	way = PackedVector2Array([Vector2(0, 430)])
	r2.seed = 77
	for i in range(70):
		motes.append({"p": Vector2(r2.randf_range(-1300, 1300), r2.randf_range(-900, 1000)), "v": Vector2(r2.randf_range(-16, 16), r2.randf_range(40, 130)), "k": r2.randi() % 2, "a": r2.randf() * TAU, "s": r2.randf_range(0.5, 1.0), "z": r2.randf_range(-70, 60)})
	for i in range(46):
		belt.append({"p": Vector2(r2.randf_range(-1500, 1500), r2.randf_range(-700, 1100)), "v": r2.randf_range(14, 46), "z": r2.randf_range(-190.0, -60.0), "k": r2.randi() % 4, "s": r2.randf_range(0.35, 1.0), "turn": r2.randf() * TAU})
	for b in BIG:
		big.append({"m": b[0], "p": b[1], "z": float(b[2]), "s": float(b[3]), "a": r2.randf() * TAU, "roll": r2.randf() * TAU, "v": r2.randf_range(-0.03, 0.03)})
	place(0.0)

## So far (0..1) on the way in: the star a disc far ahead, then a wall.
func place(k: float):
	far = lerpf(0.13, 1.0, k * k)
	sun_r = 1400.0 * far
	sun = Vector2(0, lerpf(-560.0, -1850.0, k * k))

func along(p: Vector2) -> Array:
	return [0.0, p.distance_to(way[0])]

func nodes(_name: String) -> Dictionary:
	made = [_sheet(preload("res://shaders/sun_corona.gdshader"), func(q): q.draw_rect(Rect2(-2300, -1900, 4600, 3800), Color.WHITE))]
	made[0].material.set_shader_parameter("puff", preload("res://assets/deep/cloud_puff.webp"))
	return {"low": [made[0]], "mid": [], "top": []}

## Only the loose stones are in your way.
func rock(p: Vector2) -> float:
	var k := -500.0
	for s in stones:
		k = maxf(k, float(s.r) * 0.92 - (s.p as Vector2).distance_to(p))
	return k

func clear(p: Vector2, _r := EDGE) -> Array:
	var q := p.clamp(Vector2(-SIDE, TOP), Vector2(SIDE, LOW if far >= 1.0 else 1000.0))
	for s in stones:
		var o: Vector2 = q - (s.p as Vector2)
		var deep := float(s.r) * 0.92 + 20.0 - o.length()
		if deep > 0.0 and o.length() > 0.1:
			return [q + o.normalized() * deep, o.normalized()]
	return [q, Vector2.ZERO]

func shades(p: Vector2, wide: float, reach_ := 0.0):
	if casters.size() < 16:
		casters.append([p, wide, reach_ if reach_ > 0.0 else 160.0 + wide * 6.0])

## How dark it is at p, 0..1 (sun_corona.gdshader shade() is the same).
func shade_at(p: Vector2) -> float:
	var k := dusk
	var o := p - sun
	var r := o.length()
	for q in casters:
		var c: Vector2 = (q[0] as Vector2) - sun
		var rc := c.length()
		var past := r - rc
		if past < -30.0:
			continue
		var n := c / rc
		var side := absf(o.dot(Vector2(-n.y, n.x))) * rc / maxf(r, 1.0)
		var w: float = float(q[1]) * (1.0 - 0.55 * clampf(past / float(q[2]), 0.0, 1.0))
		var soft := 8.0 + past * 0.045
		past -= minf(side * side / w, w) * 0.6
		k = maxf(k, (1.0 - smoothstep(w - soft, w + soft, side)) * (1.0 - smoothstep(0.62, 1.0, past / float(q[2]))) * smoothstep(-30.0, 40.0, past))
	return k

func go(dt: float):
	for s in stones:
		s.p = (s.p as Vector2) + (s.v as Vector2) * dt
		s.turn = float(s.turn) + float(s.spin) * dt
	for b in belt:
		b.p = (b.p as Vector2) + Vector2((b.p as Vector2).x * 0.006, float(b.v) * (1.0 + 1.6 * flare) * (1.0 if far >= 1.0 else 3.2)) * dt
		b.turn = float(b.turn) + dt * 0.4
		if b.p.y > 1150.0:
			b.p = Vector2(r2.randf_range(-1400, 1400), -760.0)
	for b in big:
		b.a = float(b.a) + dt * float(b.v)
		b.roll = float(b.roll) + dt * 0.03
	for m in motes:
		m.p = (m.p as Vector2) + (m.v as Vector2) * dt * (1.0 + 2.2 * flare)
		m.a = float(m.a) + dt
		if m.p.y > 1000.0:
			m.p = Vector2(r2.randf_range(-1300, 1300), -900.0)

const Limbs := preload("res://src/art/limbs.gd")
static func lump(v, k: int, p: Vector3, r: float, turn: float):
	if r > 1.0:
		v.put_limb("vx_dp_worm_rock_%d" % k, p, Limbs.aim(Vector3(cos(turn), sin(turn), 0.35 * sin(turn * 0.7))), Vector3(0, 0, [22.0, 14.0, 9.0, 5.0][k]), r / ROCK_R[k])

## All that drifts under you: wrecks and burnt worlds, small on the way in and nearer as you come.
func draw_motes(v):
	if not made.is_empty():
		made[0].material.set_shader_parameter("sy", cos(atan(v.view_tan)))
	var k := lerpf(0.45, 1.0, far)
	for b in big:
		var way_ := Limbs.aim(Vector3(cos(float(b.a)), sin(float(b.a)), 0.25), Vector3(0.0, 0.3 + 0.35 * sin(float(b.roll)), 1.0))
		v.put_limb(str(b.m), Vector3(b.p.x * k + at.x, b.p.y * k + at.y - 200.0 * (1.0 - k), float(b.z)), way_, Vector3(0, 0, 30), float(b.s) * k, 0.0, -2.0e6 + float(b.z))
	for b in belt:
		v.put_limb("vx_dp_worm_rock_%d" % int(b.k), Vector3(b.p.x + at.x, b.p.y + at.y, float(b.z)), Limbs.aim(Vector3(cos(float(b.turn)), sin(float(b.turn)), 0.4)), Vector3(0, 0, [22.0, 14.0, 9.0, 5.0][int(b.k)]), 0.62 * float(b.s), 0.0, -1.0e6 + float(b.z))
	for m in motes:
		var a := float(m.a)
		v.put_limb("vx_dp_moth_scale_%d" % int(m.k), Vector3(m.p.x + at.x, m.p.y + at.y, float(m.z)), Limbs.aim(Vector3(cos(a), sin(a), sin(a * 1.7))), Vector3(0, 0, 1.6), 0.55 * float(m.s))

func light():
	super()
	var m: ShaderMaterial = made[0].material
	m.set_shader_parameter("sun", sun)
	m.set_shader_parameter("sun_r", sun_r)
	m.set_shader_parameter("flare", flare)
	m.set_shader_parameter("dusk", dusk)
	var w := PackedVector4Array()
	for q in casters.slice(0, 16):
		w.append(Vector4(q[0].x, q[0].y, float(q[1]), float(q[2])))
	m.set_shader_parameter("casters", w.size())
	w.resize(16)
	m.set_shader_parameter("caster", w)
