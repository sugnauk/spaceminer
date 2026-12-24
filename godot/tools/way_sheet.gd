extends SceneTree
## Dev tool: every maker's stern door and ramp or stairs (a row each), or its
## inner door, from shut to open, on a plain floor.
##   xvfb-run -a godot --path godot -s res://tools/way_sheet.gd -- out.png [makers, comma separated, or -] [ks, comma separated, or -] [in]

const Way := preload("res://src/art/gangway.gd")
const Voxel := preload("res://src/art/voxel.gd")
const SQUASH := 0.72
var frame := 0
var out := "/tmp/ways.png"
var want := Vector2i.ZERO

func _initialize():
	var a := OS.get_cmdline_user_args()
	out = a[0]
	var makers: Array = Way.Parts.KITS.keys() if a.size() < 2 or a[1] == "-" else Array(a[1].split(","))
	var ks: Array = [0.0, 0.2, 0.4, 0.55, 0.7, 0.85, 1.0] if a.size() < 3 or a[2] == "-" else Array(a[2].split(",")).map(func(s): return float(s))
	var inner := a.size() > 3
	var cell := Vector2(44, 56) if inner else Vector2(100, 92)
	var zoom := 6.0 if inner else 2.6
	want = Vector2i(cell * Vector2(ks.size(), makers.size() * SQUASH) * zoom)
	root.size = want
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_factor = 1.0
	var bg := ColorRect.new()
	bg.color = Color(0.24, 0.25, 0.27)
	bg.size = want
	root.add_child(bg)
	var world := Node2D.new()
	world.scale = Vector2(zoom, zoom * SQUASH)
	root.add_child(world)
	var layer := Voxel.new(null)
	layer.view_tan = tan(acos(SQUASH))
	layer.show_behind_parent = false
	layer.material.set_shader_parameter("amb_col", Color(0.5, 0.49, 0.5))
	layer.draw_fn = func(v):
		for j in range(makers.size()):
			for i in range(ks.size()):
				var at := Vector2((i + 0.5) * cell.x, (j + (0.8 if inner else 0.42)) * cell.y)
				if inner:
					v.put("vx_sc_%s_hatch" % makers[j], at, 0.0)
					Way.put(v, Way.Parts.IN[makers[j]], makers[j], at, ks[i])
				else:
					Way.put(v, Way.Parts.KITS[makers[j]].parts, makers[j], at, ks[i])
	world.add_child(layer)

func _process(_dt: float) -> bool:
	frame += 1
	if frame == 1:
		root.size = want             # (the project's own size comes back after _initialize)
	if frame == 6:
		root.get_texture().get_image().save_png(out)
		return true
	return false
