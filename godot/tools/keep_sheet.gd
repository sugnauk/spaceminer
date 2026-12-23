extends SceneTree
## Dev tool: the station keepsakes (keepsakes.gd), named with their station,
## parts and all.
##   xvfb-run -a godot --path godot -s res://tools/keep_sheet.gd -- out.png kepler,anvil|. [zoom] [columns] [seconds in]
const Voxel = preload("res://src/art/voxel.gd")
const K = preload("res://src/stations/keepsakes.gd")
var vp: SubViewport
var out := ""
var f := 0
func _initialize():
	var a := OS.get_cmdline_user_args()
	out = a[0]
	var keys: Array = K.ITEMS.keys() if a[1] == "." else Array(a[1].split(","))
	var z := float(a[2]) if a.size() > 2 else 12.0; var cols := int(a[3]) if a.size() > 3 else 5; var t := float(a[4]) if a.size() > 4 else 1.0
	var cw := 30.0 * z; var ch := 50.0 * z
	var rowsn := int(ceil(keys.size() / float(cols)))
	vp = SubViewport.new(); vp.disable_3d = true; vp.size = Vector2i(cw * cols, ch * rowsn)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var b := ColorRect.new(); b.color = Color(0.17, 0.175, 0.2); b.size = Vector2(vp.size); vp.add_child(b)
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://content.json"))
	var place := {}
	for s in data.ATLAS.systems:
		place[str(s.key)] = str(s.name)
	for i in keys.size():      # a layer a piece: each has its own light
		var layer = Voxel.new(null)
		layer.material = layer.material.duplicate(); layer.material.set_shader_parameter("tints", layer.tints_tex)
		layer.view_tan = tan(deg_to_rad(42.0)); layer.show_behind_parent = false
		var sc := Vector2(z, z * cos(deg_to_rad(42.0)))
		layer.scale = sc
		layer.material.set_shader_parameter("amb_col", Color(0.46, 0.45, 0.47))
		var inf: Dictionary = K.ITEMS[keys[i]]
		var p := Vector2(cw * (i % cols + 0.5), ch * (i / cols) + ch * 0.68) / sc
		layer.draw_fn = func(v):
			v.put("vx_keep_" + keys[i], p, 0.0, 1.0, Color(0, 0, 0, 1), 0.0, p.y)
			if inf.has("part"):
				var m = K.moved(inf, 0.0, t)
				v.put("vx_keep_" + keys[i] + "_m", p + m.off, m.ang, 1.0, Color(0, 0, 0, 1), m.z, p.y + 0.2)
			v.add_light(p + Vector2(-16, 26), 34.0, 90.0, Color(1.0, 0.95, 0.88), 0.9)
			v.add_light(p + Vector2(0, 8), 22.0, 60.0, inf.glow, 0.5)
		vp.add_child(layer)
		var l := Label.new(); l.text = str(inf.name); l.size = Vector2(cw, 10); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.position = Vector2(cw * (i % cols), ch * (i / cols) + ch * 0.86); l.add_theme_font_size_override("font_size", int(z * 2.0)); vp.add_child(l)
		var q := Label.new(); q.text = str(place[keys[i]]); q.size = l.size; q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		q.position = l.position + Vector2(0, z * 2.9); q.add_theme_font_size_override("font_size", int(z * 1.7)); q.add_theme_color_override("font_color", Color("#a8dcff")); vp.add_child(q)
func _process(_d):
	f += 1
	if f < 8: return false
	vp.get_texture().get_image().save_png(out)
	return true
