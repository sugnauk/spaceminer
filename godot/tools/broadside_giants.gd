extends SceneTree
## Dev tool: draws the ships too big to be one model (the titans, the
## motherships, the Fermata) for their Broadside cards, side by side into
## assets/ui/broadside_giants.png. Run it again when one of them changes.
##   xvfb-run -a godot --path godot -s res://tools/broadside_giants.gd -- godot/assets/ui/broadside_giants.png
const Voxel := preload("res://src/art/voxel.gd")
const ShipView := preload("res://src/broadside/ship_view.gd")
const SS := 2
var vp: SubViewport
var f := 0

func _initialize():
	var cell: Vector2i = ShipView.GIANT_CELL
	var ids: Array = ShipView.GIANTS
	vp = SubViewport.new()
	vp.disable_3d = true
	vp.transparent_bg = true
	vp.size = Vector2i(cell.x * ids.size(), cell.y) * SS
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	for i in range(ids.size()):
		var nm: String = "vx_" + str(ids[i]).replace(".", "_")
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/voxel/%s.json" % nm))
		var parts: Array = []        # [model, along]
		if d.has("hull"):
			for k in ["low", "hull", "high"]:
				for q in d.get(k, []):
					parts.append([str(q[0]), float(q[1]), float(q[2])])
		else:
			for k in range(int(d.pieces)):
				parts.append(["%s_%d" % [nm, k], (k - (int(d.pieces) - 1) * 0.5) * float(d.piece), 0.0])
		var a := -0.36
		var lay = Voxel.new(null)
		lay.material = lay.material.duplicate()
		lay.material.set_shader_parameter("tints", lay.tints_tex)
		lay.material.set_shader_parameter("amb_col", Color(0.66, 0.66, 0.72))
		lay.view_tan = 0.55
		var lo := 1e9
		var hi := -1e9
		for q in parts:
			lo = minf(lo, q[1])
			hi = maxf(hi, q[1])
		var len_ := hi - lo + 300.0
		var z := cell.x * SS * 0.92 / len_
		lay.scale = Vector2(z, z)
		lay.position = Vector2(cell.x * (i + 0.5), cell.y * 0.47) * SS - Vector2.from_angle(a) * (lo + hi) * 0.5 * z
		lay.draw_fn = func(v):
			v.lights.clear()
			for q in parts:
				var p := Vector2(q[1], q[2]).rotated(a)
				v.put(q[0], p, a, 1.0, Color(0, 0, 0, 1), 0.0, -1.0e5 + p.y)
			v.add_light(Vector2(-400, -700), 500.0, 3000.0, Color(1.0, 0.95, 0.88), 0.7)
		vp.add_child(lay)

func _process(_dt: float) -> bool:
	f += 1
	if f < 10:
		return false
	var im := vp.get_texture().get_image()
	im.resize(im.get_width() / SS, im.get_height() / SS, Image.INTERPOLATE_LANCZOS)
	im.save_png(OS.get_cmdline_user_args()[0])
	return true
