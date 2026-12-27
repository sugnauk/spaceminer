extends "res://src/galaxy/deep/graves.gd"
## The old whaling ground the Old Ram keeps (galaxy/deep/deep.gd): the gas of the
## wreck field (shaders/graves.gdshader) in teal, with rocks adrift in it, the
## whalers it has broken far under you, and their buoys, still lit. `stones` are
## wrecks level with you: they stop you, your rounds, and it (old_ram.gd).

const Ram := preload("res://src/galaxy/deep/ram_body.gd")
const AMBER := Color(1.0, 0.66, 0.26)
const LOOK := {"deep_a": Vector3(0.008, 0.026, 0.034), "deep_b": Vector3(0.018, 0.078, 0.092), "gas_a": Vector3(0.020, 0.060, 0.070), "gas_b": Vector3(0.050, 0.150, 0.160), "gas_c": Vector3(0.150, 0.330, 0.320),
	"glow": Vector3(0.10, 0.80, 0.66), "clear_r": 0.0}
const ACROSS := Vector2(1180, 0)
const UPPER := -640.0
const LOWER := 700.0
const WHALERS := [["vx_warhulk_0", Vector2(-900, -420), -430.0, 1.3], ["vx_ww_haul_bow_p0", Vector2(-1130, 380), -270.0, 1.35], ["vx_ww_old_p1", Vector2(1080, 250), -460.0, 1.8], ["vx_ww_haul_stern_p0", Vector2(830, -640), -300.0, 1.4],
	["vx_ww_war_mid_p1", Vector2(-330, 760), -350.0, 1.3], ["vx_ww_barge_tug", Vector2(420, 720), -240.0, 1.4], ["vx_ww_old_p3", Vector2(120, -760), -400.0, 1.5], ["vx_ww_fast_tail_p0", Vector2(-420, -120), -480.0, 1.3], ["vx_ww_haul_bow_p1", Vector2(1420, 760), -330.0, 1.35]]
## Its buoys: place, height, how fast each bobs.
const BUOYS := [[Vector2(-1080, -40), -110.0, 0.7], [Vector2(-560, -600), -150.0, 0.9], [Vector2(470, -520), -130.0, 0.8], [Vector2(1160, -210), -120.0, 0.6], [Vector2(900, 560), -140.0, 1.0], [Vector2(-690, 560), -120.0, 0.75]]
const ROCKS := [Ram.N + "rock_0", Ram.N + "rock_1", Ram.N + "rock_2"]

var wide_of_you := 60.0           # half as wide as your ship: old_ram.gd says
var buoys: Array = []

func _init(name_: String, o: Vector2):
	super(name_, o)
	view = Rect2(-1650, -1180, 3300, 2400)
	rect = view
	night = Color(0.006, 0.020, 0.026)
	shine = {"room_lights": true, "sun_power": 1.0, "sun_col": Color(0.70, 0.92, 0.94), "rim_col": Color(0.34, 0.86, 0.80), "amb_col": Color(0.15, 0.23, 0.27), "fill_col": Color(0.40, 0.52, 0.56)}
	big = []
	for b in WHALERS:
		big.append({"m": b[0], "p": b[1], "z": float(b[2]), "s": float(b[3]), "turn": r2.randf() * TAU, "roll": r2.randf() * TAU, "v": r2.randf_range(-0.015, 0.015)})
	for b in BUOYS:
		buoys.append({"p": b[0], "z": b[1], "w": b[2]})
	for b in belt:
		b.k = r2.randi() % 6
		b.s = r2.randf_range(0.35, 1.25)

func nodes(name_: String) -> Dictionary:
	var out := super(name_)
	var m: ShaderMaterial = made[0].material
	for k in LOOK:
		m.set_shader_parameter(k, LOOK[k])
	return out

func clear(p: Vector2, _r := EDGE) -> Array:
	var q := p.clamp(Vector2(-ACROSS.x, UPPER), Vector2(ACROSS.x, LOWER if far >= 1.0 else 1000.0))
	for s in stones:
		var o: Vector2 = q - (s.p as Vector2)
		var deep := float(s.r) * 0.80 + wide_of_you - o.length()
		if deep > 0.0 and o.length() > 0.1:
			return [q + o.normalized() * deep, o.normalized()]
	return [q, Vector2.ZERO]

func go(dt: float):
	super(dt)
	if far < 1.0:
		for b in buoys:                           # you fly past them on the way in
			b.p = (b.p as Vector2) + Vector2(0, 150.0 * dt)
			if b.p.y > 1300.0:
				b.p.y -= 2500.0

func draw_motes(v):
	for b in big:
		EaterBody.hulk(v, b, Vector3(b.p.x + at.x, b.p.y + at.y, float(b.z)), 0.0, -2.0e6 + float(b.z))
	for b in belt:
		var a := float(b.turn)
		var k := int(b.k)
		v.put_limb(ROCKS[k % 3] if k < 5 else "vx_wreck_chunk_1", Vector3(b.p.x + at.x, b.p.y + at.y, float(b.z)), Limbs.aim(Vector3(cos(a), sin(a), 0.4), Vector3(0.5 * sin(a * 1.3), 0.3, 1.0).normalized()), Vector3(0, 0, 20 if k < 5 else 3), float(b.s) * (1.0 if k < 5 else 1.7), 0.0, -1.0e6 + float(b.z))
	for b in buoys:
		var x := t * float(b.w) + float(b.p.x)
		var o := Vector3(b.p.x + at.x, b.p.y + at.y, float(b.z) + 12.0 * sin(x))
		v.put_limb(Ram.N + "float", o, Limbs.aim(Vector3(0.35 * sin(x * 0.7), 0.25 * cos(x * 0.6), 1.0)), Vector3(0, 0, 14), 1.05, 0.0, -1.5e6)
		v.add_light(Vector2(o.x, o.y), o.z + 60.0, 190.0, AMBER, 0.9)

func light():
	for b in buoys:
		lamp(Vector3(b.p.x, b.p.y, float(b.z)), 300.0, AMBER, 0.55 + 0.2 * sin(t * 1.7 + float(b.p.y)))
	super()
