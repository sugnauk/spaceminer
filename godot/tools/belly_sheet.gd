extends SceneTree
## Dev tool: the undersides of ships, as they show halfway through a roll. Read
## straight from the model files, so no import is needed. Run under xvfb-run:
##   godot --path godot -s res://tools/belly_sheet.gd -- out.png hull,hull,... [columns] [roll] [heading] [dir]
## roll: degrees turned over (180: right over). heading: the nose, degrees (0
## right). dir: read the hulls from this folder instead, for a before picture.

const Voxel := preload("res://src/art/voxel.gd")
const SQUASH := 0.88             # the game's camera in flight
const DIR := "res://assets/voxel/"

var out := ""
var frame := 0

func _tex(p: String) -> ImageTexture:
	return ImageTexture.create_from_image(Image.load_from_file(ProjectSettings.globalize_path(p) if p.begins_with("res:") else p))

func _initialize():
	var a := OS.get_cmdline_user_args()
	out = a[0]
	var names := a[1].split(",")
	var cols := int(a[2]) if a.size() > 2 else 2
	var roll := deg_to_rad(float(a[3]) if a.size() > 3 else 180.0)
	var yaw := deg_to_rad(float(a[4]) if a.size() > 4 else 0.0)
	var from := a[5] + "/" if a.size() > 5 and a[5] != "-" else DIR
	var size := Vector2(1440, 810)     # the window opens at the project's own size
	root.size = Vector2i(size)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_factor = 1.0
	RenderingServer.set_default_clear_color(Color(0.16, 0.17, 0.2))
	var rows := ceilf(float(names.size()) / cols)
	var cell := Vector2(size.x / cols, size.y / rows)
	var world := Node2D.new()
	world.scale = Vector2(1.0, SQUASH)
	root.add_child(world)
	var layer := Voxel.new(null)
	layer.view_tan = tan(acos(SQUASH))
	layer.show_behind_parent = false
	world.add_child(layer)
	layer.on_miss = Callable()
	layer.material.set_shader_parameter("palette", _tex(DIR + "palette.png"))
	layer.material.set_shader_parameter("amb_col", Color(0.4, 0.39, 0.4))
	for n in names:
		layer.adopt("vx_ship_" + n, _tex(from + "vx_ship_%s.png" % n))
	layer.draw_fn = func(v):
		for i in range(names.size()):
			var m := "vx_ship_" + names[i]
			var s = v.sprite(m)
			var sz: Vector2 = v.size_of(m)
			var wide := absf(cos(yaw)) * sz.x + absf(sin(yaw)) * sz.y
			var high := absf(sin(yaw)) * sz.x + absf(cos(yaw)) * sz.y
			var k := minf(cell.x * 0.95 / wide, cell.y * 0.9 / (high * SQUASH + 24.0))
			var c := Vector2(cell.x * (i % cols + 0.5), cell.y * (i / cols + 0.5)) / world.scale
			var f := float(s.get("fine", 1.0))
			var way := Basis(Vector3(cos(yaw), sin(yaw), 0.0), roll) * Basis(Vector3(0, 0, 1), yaw)
			v.put_limb(m, Vector3(c.x, c.y, 0.0), way, Vector3(0, 0, float(s.depth) * f * 0.5), k)

func _process(_dt: float) -> bool:
	frame += 1
	if frame < 6:
		return false
	root.get_texture().get_image().save_png(out)
	return true
