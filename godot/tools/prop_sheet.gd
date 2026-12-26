extends SceneTree
## Dev tool: a labelled contact sheet of small props the way the on-foot
## camera shows them (angle, room light, a plain floor), to spot the ones
## that read as flat pixel art.
##   xvfb-run -a godot --path godot -s res://tools/prop_sheet.gd -- out.png name,name,... [zoom] [columns] [degrees]

const Voxel := preload("res://src/art/voxel.gd")
const SQUASH := 0.743          # cos of the on-foot camera's 42 degrees

var names: PackedStringArray
var out := "/tmp/props.png"
var zoom := 3.0
var cols := 8
var ang := 0.0
var frame := 0

func _initialize():
	var args := OS.get_cmdline_user_args()
	out = args[0]
	names = args[1].split(",")
	if args.size() > 2:
		zoom = float(args[2])
	if args.size() > 3:
		cols = int(args[3])
	if args.size() > 4:
		ang = deg_to_rad(float(args[4]))
	root.size = Vector2i(1440, 810)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_factor = 1.0
	var bg := ColorRect.new()
	bg.color = Color(0.27, 0.26, 0.25)
	bg.size = Vector2(1440, 810)
	root.add_child(bg)
	var view := Vector2(1440, 810)     # the window opens at the project's own size
	var cell := Vector2(view.x / cols, view.y / ceilf(float(names.size()) / cols))
	var world := Node2D.new()
	world.scale = Vector2(zoom, zoom * SQUASH)
	root.add_child(world)
	var layer := Voxel.new(null)
	layer.view_tan = tan(acos(SQUASH))
	layer.show_behind_parent = false
	layer.material.set_shader_parameter("amb_col", Color(0.34, 0.32, 0.33))
	layer.draw_fn = func(v):
		for i in range(names.size()):
			var c := Vector2(cell.x * (i % cols + 0.5), cell.y * (i / cols + 0.8))
			v.put(names[i], c / world.scale, ang)
	world.add_child(layer)
	for i in range(names.size()):
		var l := Label.new()
		l.text = names[i].trim_prefix("vx_").trim_prefix("int_")
		l.position = Vector2(cell.x * (i % cols) + 6.0, cell.y * (i / cols) + 4.0)
		root.add_child(l)

func _process(_dt: float) -> bool:
	frame += 1
	if frame < 6:
		return false
	root.get_texture().get_image().save_png(out)
	return true
