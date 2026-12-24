extends SceneTree
## Dev tool: ships in the paint shop's schemes, a row a ship, every hull
## drawn to the same length.
##   xvfb-run -a godot --path godot -s res://tools/paint_sheet.gd -- out.png hull,hull,... scheme,scheme,... [cell w] [cell h]
## scheme: a key of refit.gd PAINTS, "" (or "factory") = as it left the yard,
## and "old:<key>" = only the safety paint, as before the whole hull took it.

const Voxel := preload("res://src/art/voxel.gd")
const Refit := preload("res://src/core/refit.gd")
const Parts := preload("res://src/art/ship_parts.gd")
const Db := preload("res://src/core/db.gd")
const SQUASH := 0.743

var out := ""
var frame := 0
var page: SubViewport

func _initialize():
	var args := OS.get_cmdline_user_args()
	out = args[0]
	var hulls: Array = Db.new().data.HULLS
	var ships := args[1].split(",")
	var schemes := args[2].split(",")
	var cell := Vector2(float(args[3]) if args.size() > 3 else 480.0, float(args[4]) if args.size() > 4 else 300.0)
	var view := cell * Vector2(schemes.size(), ships.size())
	page = SubViewport.new()             # any size, where a window stops at the screen's
	page.size = Vector2i(view)
	page.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(page)
	var bg := ColorRect.new()
	bg.color = Color(0.17, 0.18, 0.2)
	bg.size = view
	page.add_child(bg)
	for y in range(ships.size()):
		var hi := hulls.find_custom(func(h): return str(h.key) == ships[y])
		for x in range(schemes.size()):
			var world := Node2D.new()
			var layer := Voxel.new(null)
			var m := "vx_ship_" + ships[y]
			var len: float = layer.size_of(m).x
			var zoom := cell.x * 0.94 / (len * 0.9 + layer.size_of(m).y * 0.38)
			zoom = minf(zoom, cell.y * 0.94 / ((len * 0.42 + layer.size_of(m).y * 0.9) * SQUASH))
			world.scale = Vector2(zoom, zoom * SQUASH)
			world.position = cell * Vector2(x + 0.5, y + 0.55)
			page.add_child(world)
			layer.view_tan = tan(acos(SQUASH))
			layer.show_behind_parent = false
			layer.material.set_shader_parameter("amb_col", Color(0.4, 0.39, 0.4))
			layer.material.set_shader_parameter("bands", 14.0)
			var key := schemes[x].trim_prefix("old:")
			var p := Refit.paint_def(key)
			var tint := Color(0, 0, 0, 1)
			if not p.is_empty():
				tint.r8 = Refit.PAINT_SLOT
				if schemes[x].begins_with("old:"):
					layer.set_tint(Refit.PAINT_SLOT, Color(str(p.col)), Refit.accent_of(p))
				else:
					Refit.coat(layer, Refit.PAINT_SLOT, p, hi)
			layer.draw_fn = func(v): Parts.put_hull(v, m, Vector2.ZERO, -0.42, 1.0, tint)
			world.add_child(layer)
			var l := Label.new()
			l.text = "%s   %s" % [ships[y].to_upper(), "Factory" if p.is_empty() else str(p.name) + (" (before)" if schemes[x].begins_with("old:") else "")]
			l.position = cell * Vector2(x, y) + Vector2(10, 6)
			page.add_child(l)

func _process(_dt: float) -> bool:
	frame += 1
	if frame < 6:
		return false
	page.get_texture().get_image().save_png(out)
	return true
