extends "res://src/galaxy/deep/hollow.gd"
## The sea of cloud the Nebula leviathan lives in (galaxy/deep/deep.gd): the
## bones of an older one that lead to it (reef_*.webp), and the cloud itself,
## which is live (shaders/cloud_sea.gdshader). Its face lies at SEA, under the
## ships. All that stands in it asks for spray, all that comes up pushes it:
## foam() and swell(), once a frame, as with lamp(). Old rock and lost ships
## drift in it (`loose`), in the game's own blocks: nothing you can hit.

const Limbs := preload("res://src/art/limbs.gd")

const SEA := -80.0
const FOAMS := 56
const SWELLS := 12

var foams: Array = []            # Vector4(x, y, radius, strength)
var swells: Array = []           # Vector4(x, y, radius, height)
var whirl := Vector4.ZERO        # x, y, radius, 0..1
var wild := 0.0                  # how rough it is
var cloud: Array = []
## What the cloud took, half sunk in it: model, place, height, size.
const LOST := [["vx_ww_haul_bow_p0", Vector2(-600, -300), -95.0, 0.95], ["vx_ww_haul_mid", Vector2(-400, -400), -112.0, 0.95], ["vx_ww_war_stern_p0", Vector2(610, 250), -108.0, 1.0],
	["vx_dp_worm_rock_1", Vector2(470, -330), -110.0, 2.2], ["vx_dp_worm_rock_0", Vector2(-660, 330), -120.0, 1.7], ["vx_ww_barge_head", Vector2(230, 430), -98.0, 1.0],
	["vx_dp_worm_rock_1", Vector2(-1750, -330), -112.0, 2.2], ["vx_ww_old_p1", Vector2(-2350, 560), -100.0, 1.0]]
const ROCK_LIFT := [22.0, 14.0, 9.0, 5.0]     # half as high as vx_dp_worm_rock_<n> is
var loose: Array = []            # {m, p, z, s, turn, roll, v, lift, r (of the foam round it, 0: it floats free)}
var r2 := RandomNumberGenerator.new()

func _init(name: String, o: Vector2):
	super(name, o)
	night = Color(0.02, 0.03, 0.08)
	view = Rect2(-3900, -1250, 5500, 2550)
	shine = {"room_lights": true, "sun_power": 1.0, "sun_col": Color(0.74, 0.72, 0.98), "rim_col": Color(0.55, 0.45, 0.85), "amb_col": Color(0.19, 0.18, 0.36), "fill_col": Color(0.42, 0.40, 0.62)}
	r2.seed = 63
	_strew(LOST, Rect2(-2700, -760, 3900, 1560), 96, Vector2(-74, -22))

## Lays the big ones where they are and n small rocks over `on`, at heights between.
func _strew(lost: Array, on: Rect2, n: int, high: Vector2):
	loose = []
	for q in lost:
		loose.append({"m": q[0], "p": q[1], "z": float(q[2]), "s": float(q[3]), "turn": r2.randf() * TAU, "roll": r2.randf() * TAU, "v": r2.randf_range(-0.02, 0.02), "lift": 30.0, "r": 95.0})
	for i in range(n):
		var k := [0, 1, 1, 2, 2, 3, 3, 3][r2.randi() % 8] as int
		loose.append({"m": "vx_dp_worm_rock_%d" % k, "p": on.position + on.size * Vector2(r2.randf(), r2.randf()), "z": r2.randf_range(high.x, high.y), "s": r2.randf_range(0.5, 1.25), "turn": r2.randf() * TAU, "roll": r2.randf() * TAU,
			"v": r2.randf_range(-0.3, 0.3), "lift": ROCK_LIFT[k], "r": 0.0})

## Where one of them is now: they bob, and it all lies well under the ships.
func adrift(q: Dictionary) -> Vector3:
	var p: Vector2 = q.p + Vector2(sin(t * 0.05 + float(q.roll)), cos(t * 0.04 + float(q.turn))) * (26.0 if float(q.r) <= 0.0 else 8.0)
	return Vector3(p.x, p.y, float(q.z) + 5.0 * sin(t * 0.5 + float(q.roll)))

func draw_motes(v):
	for q in loose:
		var p := adrift(q)
		var a := float(q.turn) + t * float(q.v)
		v.put_limb(str(q.m), p + Vector3(at.x, at.y, 0), Limbs.aim(Vector3(cos(a), sin(a), 0.3 * sin(float(q.roll))), Vector3(0.3 * sin(float(q.roll) * 1.7), 0.3, 1.0).normalized()), Vector3(0, 0, float(q.lift)), float(q.s), 0.0, (-2.0e6 if float(q.r) > 0.0 else -1.0e6) + p.z)

func nodes(name: String) -> Dictionary:
	var s: Dictionary = d.sdf
	var img := Image.create_from_data(mw, mh, false, Image.FORMAT_L8, Marshalls.base64_to_raw(d.bank))
	var bank := ImageTexture.create_from_image(img)
	var puff: Texture2D = load(DIR + "cloud_puff.webp")
	var all := Rect2(-4700, -1900, 7000, 4000)
	cloud = []
	for k in range(3):
		var n := _sheet(preload("res://shaders/cloud_sea.gdshader"), func(q): q.draw_rect(all, Color.WHITE))
		n.material.set_shader_parameter("puff", puff)
		n.material.set_shader_parameter("bank", bank)
		n.material.set_shader_parameter("bank_rect", Vector4(float(s.x), float(s.y), mw * float(s.step), mh * float(s.step)))
		n.material.set_shader_parameter("sea", SEA)
		n.material.set_shader_parameter("mode", k)
		cloud.append(n)
	var o := {"sea": SEA}
	if not ResourceLoader.exists(DIR + name + "_lit.webp"):      # cloud and nothing in it (eye.gd)
		made = cloud
		return {"low": [cloud[0]], "mid": [cloud[1]], "top": [cloud[2]]}
	var bones := [_picture(name, false, o), _picture(name, true, o)]
	made = cloud + bones
	return {"low": [cloud[0]], "mid": [cloud[1], bones[0]], "top": [cloud[2], bones[1]]}

func foam(p: Vector2, r: float, k := 1.0):
	if k > 0.02 and foams.size() < FOAMS:
		foams.append(Vector4(p.x, p.y, r, k))

func swell(p: Vector2, r: float, high: float):
	if absf(high) > 1.0 and swells.size() < SWELLS:
		swells.append(Vector4(p.x, p.y, r, high))

func light():
	super()
	for q in loose:
		if float(q.r) > 0.0:
			var p := adrift(q)
			foam(Vector2(p.x, p.y), float(q.r), 0.45)
	for n in cloud:
		var m: ShaderMaterial = n.material
		m.set_shader_parameter("swell", _full(swells, SWELLS))
		m.set_shader_parameter("swells", swells.size())
		m.set_shader_parameter("foam", _full(foams, FOAMS))
		m.set_shader_parameter("foams", foams.size())
		m.set_shader_parameter("whirl", whirl)
		m.set_shader_parameter("wild", wild)
	foams.clear()
	swells.clear()

static func _full(L: Array, n: int) -> PackedVector4Array:
	var a := PackedVector4Array(L)
	a.resize(n)
	return a
