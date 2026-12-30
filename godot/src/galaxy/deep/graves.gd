extends "res://src/galaxy/deep/hollow.gd"
## The wreck field where the Ship eater hangs (galaxy/deep/deep.gd): dark cold
## gas with what it has left of other ships adrift in it. No picture: the gas is
## live (shaders/graves.gdshader), lit by whatever glows in it. On the way in the
## field goes by and its lights are far ahead (`far` under 1). `stones` are the
## wrecks level with you, which stop you and your shots; ship_eater.gd has the
## ones it holds and throws.

const EaterBody := preload("res://src/galaxy/deep/eater_body.gd")
const Limbs := preload("res://src/art/limbs.gd")
const TOP := -330.0
const SIDE := 940.0
const LOW := 640.0
## What it picks up: model, size, half as wide as it is.
const KINDS := [["vx_ww_war_bow", 1.4, 104.0], ["vx_ww_haul_mid", 1.45, 98.0], ["vx_ww_war_stern_p0", 1.3, 104.0], ["vx_ww_war_mid_p0", 1.4, 100.0]]
## The dead ships far under you: model, place, height, size.
const BIG := [["vx_warhulk_0", Vector2(-880, -330), -420.0, 1.3], ["vx_ww_old_p1", Vector2(1010, 300), -430.0, 1.7], ["vx_ww_haul_bow_p0", Vector2(-620, 420), -250.0, 1.2], ["vx_ww_haul_stern_p0", Vector2(-960, 700), -300.0, 1.2],
	["vx_ww_war_bow", Vector2(560, -420), -260.0, 1.2], ["vx_ww_war_stern_p1", Vector2(860, -560), -300.0, 1.2], ["vx_ww_old_p0", Vector2(330, 700), -330.0, 1.25], ["vx_ww_old_p2", Vector2(640, 860), -360.0, 1.25],
	["vx_ww_war_mid_p1", Vector2(-240, 60), -400.0, 1.2], ["vx_ww_fast_tail_p0", Vector2(130, -640), -240.0, 1.2], ["vx_ww_barge_tug", Vector2(-430, -720), -220.0, 1.3], ["vx_ww_post_p0", Vector2(-1240, 180), -340.0, 1.2]]

var far := 1.0
var red := 0.0                    # how much of its light is in the gas
var red_at := Vector2(0, -300)
var suck := 0.0                   # it draws the gas in, 0..1
var stones: Array = []            # {p, v, r, m, s, turn, roll, spin}
var big: Array = []
var belt: Array = []
var r2 := RandomNumberGenerator.new()

func _init(_name: String, o: Vector2):
	at = o
	d = {"tilt": 38.0}
	view = Rect2(-1500, -1130, 3000, 2330)
	rect = view
	night = Color(0.008, 0.014, 0.026)
	shine = {"room_lights": true, "sun_power": 1.0, "sun_col": Color(0.62, 0.76, 1.0), "rim_col": Color(0.40, 0.55, 0.95), "amb_col": Color(0.17, 0.20, 0.30), "fill_col": Color(0.42, 0.46, 0.58)}
	way = PackedVector2Array([Vector2(0, 430)])
	r2.seed = 77
	for i in range(64):
		belt.append({"p": Vector2(r2.randf_range(-1500, 1500), r2.randf_range(-1000, 1100)), "v": Vector2(r2.randf_range(-10, 10), r2.randf_range(4, 18)), "z": r2.randf_range(-200.0, -40.0), "k": r2.randi() % 2, "s": r2.randf_range(0.7, 2.0), "turn": r2.randf() * TAU})
	for b in BIG:
		big.append({"m": b[0], "p": b[1], "z": float(b[2]), "s": float(b[3]), "turn": r2.randf() * TAU, "roll": r2.randf() * TAU, "v": r2.randf_range(-0.02, 0.02)})

func wreck(p: Vector2, v := Vector2.ZERO, k := -1) -> Dictionary:
	var q: Array = KINDS[k if k >= 0 else r2.randi() % KINDS.size()]
	return {"p": p, "v": v, "m": q[0], "s": q[1], "r": q[2], "turn": r2.randf() * TAU, "roll": r2.randf() * TAU, "spin": r2.randf_range(-0.35, 0.35)}

func along(p: Vector2) -> Array:
	return [0.0, p.distance_to(way[0])]

func nodes(_name: String) -> Dictionary:
	made = [_sheet(preload("res://shaders/graves.gdshader"), func(q): q.draw_rect(Rect2(-2300, -1900, 4600, 3800), Color.WHITE))]
	made[0].material.set_shader_parameter("puff", preload("res://assets/deep/cloud_puff.webp"))
	return {"low": [made[0]], "mid": [], "top": []}

func rock(p: Vector2) -> float:
	var k := -500.0
	for s in stones:
		k = maxf(k, float(s.r) * 0.86 - (s.p as Vector2).distance_to(p))
	return k

func clear(p: Vector2, _r := EDGE) -> Array:
	var q := p.clamp(Vector2(-SIDE, TOP), Vector2(SIDE, LOW if far >= 1.0 else 1000.0))
	for s in stones:
		var o: Vector2 = q - (s.p as Vector2)
		var deep := float(s.r) * 0.86 + 20.0 - o.length()
		if deep > 0.0 and o.length() > 0.1:
			return [q + o.normalized() * deep, o.normalized()]
	return [q, Vector2.ZERO]

func go(dt: float):
	var run := 1.0 if far >= 1.0 else 11.0
	for s in stones:
		s.p = (s.p as Vector2) + (s.v as Vector2) * dt
		s.turn = float(s.turn) + float(s.spin) * dt
		s.roll = float(s.roll) + float(s.spin) * 0.7 * dt
	for b in belt:
		var to := (red_at - (b.p as Vector2))
		b.p = (b.p as Vector2) + ((b.v as Vector2) * run + to.normalized() * 420.0 * suck) * dt
		b.turn = float(b.turn) + dt * (0.3 + suck)
		if b.p.y > 1150.0 or suck > 0.1 and to.length() < 60.0:
			b.p = Vector2(r2.randf_range(-1400, 1400), -1000.0 if suck <= 0.1 else 1100.0)
	for b in big:
		b.turn = float(b.turn) + dt * float(b.v)
		b.roll = float(b.roll) + dt * 0.02
		if far < 1.0:                             # you fly over them on the way in
			b.p = (b.p as Vector2) + Vector2(0, 46.0 * dt)
			if b.p.y > 1250.0:
				b.p.y -= 2500.0

func draw_motes(v):
	for b in big:
		EaterBody.hulk(v, b, Vector3(b.p.x + at.x, b.p.y + at.y, float(b.z)), 0.0, -2.0e6 + float(b.z))
	for b in belt:
		var a := float(b.turn)
		v.put_limb("vx_wreck_chunk_%d" % int(b.k), Vector3(b.p.x + at.x, b.p.y + at.y, float(b.z)), Limbs.aim(Vector3(cos(a), sin(a), 0.4), Vector3(0.5 * sin(a * 1.3), 0.3, 1.0).normalized()), Vector3(0, 0, 3), float(b.s), 0.0, -1.0e6 + float(b.z))

func light():
	super()
	var m: ShaderMaterial = made[0].material
	m.set_shader_parameter("red", Vector4(red_at.x, red_at.y, 1150.0, red))
	m.set_shader_parameter("suck", suck)
	m.set_shader_parameter("run", 1.0 if far < 1.0 else 0.0)
