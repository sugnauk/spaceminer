extends SceneTree
## Dev tool: ships standing on their landing legs, side by side on a plain
## floor, clamps shut, every hull drawn to the same length.
##   xvfb-run -a godot --path godot -s res://tools/gear_sheet.gd -- out.png hull,hull,... [columns] [unfold 0..1] [height over the ground]
## A leg design's name (opt, war, ...) in place of a hull shows that leg alone, close up.

const Voxel := preload("res://src/art/voxel.gd")
const Gear := preload("res://src/art/landing_gear.gd")
const Db := preload("res://src/core/db.gd")
const SQUASH := 0.743
const VIEW := Vector2(1440, 810)     # the window opens at the project's own size

var out := ""
var frame := 0

func _initialize():
	var args := OS.get_cmdline_user_args()
	out = args[0]
	Db.new()                     # tells Gear who made what
	var names := args[1].split(",")
	var cols := int(args[2]) if args.size() > 2 else 4
	var k := float(args[3]) if args.size() > 3 else 1.0
	var up := float(args[4]) if args.size() > 4 else 0.0
	root.size = Vector2i(VIEW)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_factor = 1.0
	var bg := ColorRect.new()
	bg.color = Color(0.3, 0.3, 0.31)
	bg.size = VIEW
	root.add_child(bg)
	var cell := Vector2(VIEW.x / cols, VIEW.y / ceilf(float(names.size()) / cols))
	var zoom := minf(cell.x / 190.0, cell.y / 190.0)
	var world := Node2D.new()
	world.scale = Vector2(zoom, zoom * SQUASH)
	root.add_child(world)
	var layer := Voxel.new(null)
	layer.view_tan = tan(acos(SQUASH))
	layer.show_behind_parent = false
	layer.material.set_shader_parameter("amb_col", Color(0.4, 0.39, 0.4))
	layer.draw_fn = func(v):
		for i in range(names.size()):
			var c := Vector2(cell.x * (i % cols + 0.5), cell.y * (i / cols + 0.55)) / world.scale
			if names[i] in Gear.STYLES.values():
				var f := Gear.LOADED if k >= 1.0 and up <= 0.0 else int(round(k * Gear.DOWN))
				v.put("vx_gear_%s_%d" % [names[i], f], c, 0.5, 3.6)
				continue
			var m := "vx_ship_" + names[i]
			var sc: float = 170.0 / v.size_of(m).x
			var o := c.y + 60.0
			Gear.draw(v, m, c, -PI * 0.5, sc, k, up, 0.0, o)
			if up <= 0.0:
				Gear.clamps(v, m, c, -PI * 0.5, sc, 1.0, 0.0, o)
			v.put(m, c, -PI * 0.5, sc, Color(0, 0, 0, 1), 4.0 + up, o)
	world.add_child(layer)
	for i in range(names.size()):
		var l := Label.new()
		l.text = names[i].to_upper()
		l.position = Vector2(cell.x * (i % cols) + 10.0, cell.y * (i / cols) + 6.0)
		root.add_child(l)

func _process(_dt: float) -> bool:
	frame += 1
	if frame < 6:
		return false
	root.get_texture().get_image().save_png(out)
	return true
