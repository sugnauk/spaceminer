extends Node2D
## A canyon beside the ground you walk on (scene.canyon on surface.gd): the
## Kettle on Steadfast. Its cliffs, ledges, pines, waterfall and river are real
## voxels that art/voxel/pipeline/canyon.py looked at once from this site's
## camera angle; shaders/canyon.gdshader lights them for the hour and moves the
## water and the mist. canyon_gen.gd cuts the same hole into the ground.
## The camera keeps the picture's angle here (`pitch`, core/cameras.gd).

const Gen := preload("res://src/planets/surface_gen.gd")
const SHADER := preload("res://shaders/canyon.gdshader")
const SEE := 10                  # tiles
const WIDE := 0.34
const LEAN := Vector2(130.0, 150.0)
const DIR := "res://assets/canyon/%s"

static var facts := {}           # name -> what canyon.py wrote beside the pictures

var sc
var info: Dictionary
var pitch := 60.0
var pic: Texture2D
var open := Vector2.ZERO          # where most of it lies from you, 0 to 1 long: 1 on a spur with it all round
var open_t := 0.0
var lean := Vector2.ZERO         # ... eased
var up := 0.0                    # how high its rim lies

static func read(n: String) -> Dictionary:
	if not facts.has(n):
		facts[n] = JSON.parse_string(FileAccess.get_file_as_string(DIR % (n + ".json")))
	return facts[n]

func _init(scene):
	sc = scene
	var n := str(sc.map.canyon)
	info = read(n)
	pitch = float(info.pitch)
	pic = load(DIR % (n + ".webp"))
	up = (Gen.BASE_H + float(sc.map.rim) * Gen.LEVEL_H) * Gen.VOX
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("lit", load(DIR % (n + "_lit.png")))
	m.set_shader_parameter("puff", load("res://assets/deep/cloud_puff.webp"))
	material = m

func _draw():
	var c := cos(deg_to_rad(pitch))
	var cell := float(info.cell)
	draw_texture_rect(pic, Rect2(0.0, float(info.top) / c - up * tan(deg_to_rad(pitch)), float(info.size[0]) * cell, float(info.size[1]) * cell / c), false)

## At its edge the camera draws back and looks out over it.
func zoom() -> float:
	return 1.0 - WIDE * smoothstep(0.0, 0.55, lean.length())

func focus(f: Vector2) -> Vector2:
	return f + lean * LEAN

func _look():
	var at := Gen.tile_of(sc.player.p)
	var n := 0
	var sum := Vector2.ZERO
	for y in range(-SEE, SEE + 1):
		for x in range(-SEE, SEE + 1):
			var q := at + Vector2i(x, y)
			if x * x + y * y <= SEE * SEE:
				n += 1
				if q.x >= 0 and q.y >= 0 and q.x < Gen.W and q.y < Gen.H and int(sc.map.lv[Gen.idx(q.x, q.y)]) == 0:
					sum += Vector2(x, y) / float(SEE)
	open = (sum / float(n) * 3.2).limit_length(1.0)

func step(dt: float):
	open_t -= dt
	if open_t <= 0.0:
		open_t = 0.2
		_look()
	lean = lean.lerp(open, 1.0 - exp(-dt * 1.6))
	var m: ShaderMaterial = material
	var v: ShaderMaterial = sc.vox.material
	for k in ["sun_col", "amb_col", "sun_power"]:
		m.set_shader_parameter(k, v.get_shader_parameter(k))
	m.set_shader_parameter("t", sc.t)
	m.set_shader_parameter("mist", 1.0 + float(sc.wx.get("strength", 0.0)))
