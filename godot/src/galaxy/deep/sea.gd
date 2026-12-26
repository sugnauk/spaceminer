extends "res://src/galaxy/deep/hollow.gd"
## The sea of cloud the Nebula leviathan lives in (galaxy/deep/deep.gd): the
## bones of an older one that lead to it (reef_*.webp), and the cloud itself,
## which is live (shaders/cloud_sea.gdshader). Its face lies at SEA, under the
## ships. All that stands in it asks for spray, all that comes up pushes it:
## foam() and swell(), once a frame, as with lamp().

const SEA := -80.0
const FOAMS := 56
const SWELLS := 12

var foams: Array = []            # Vector4(x, y, radius, strength)
var swells: Array = []           # Vector4(x, y, radius, height)
var whirl := Vector4.ZERO        # x, y, radius, 0..1
var wild := 0.0                  # how rough it is
var cloud: Array = []

func _init(name: String, o: Vector2):
	super(name, o)
	night = Color(0.02, 0.03, 0.08)
	view = Rect2(-3900, -1250, 5500, 2550)
	shine = {"room_lights": true, "sun_power": 1.0, "sun_col": Color(0.74, 0.72, 0.98), "rim_col": Color(0.55, 0.45, 0.85), "amb_col": Color(0.19, 0.18, 0.36), "fill_col": Color(0.42, 0.40, 0.62)}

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
