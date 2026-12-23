extends SceneTree
## The named people of the stories (onfoot/cast.gd), read straight from the
## model files (no import needed). Run under xvfb-run.
##   godot --path godot -s res://tools/cast_sheet.gd -- out.png [key,key...] [zoom] [columns] [views]
## Front and back of each; with 3 views, front, side and back.

const Voxel = preload("res://src/art/voxel.gd")
const Cast = preload("res://src/onfoot/cast.gd")
const TILT := 42.0

var keys: Array = []
var cols := 4
var views := 2
var cw := 56.0
var ch := 45.0

func _initialize():
	var a := OS.get_cmdline_user_args()
	keys = Array(a[1].split(",")) if a.size() > 1 and a[1] != "all" else Cast.WHO.keys()
	var zoom := float(a[2]) if a.size() > 2 else 9.0
	cols = int(a[3]) if a.size() > 3 else 4
	if a.size() > 4:
		views = int(a[4])
		cw = 28.0 * views
	var vp := SubViewport.new()
	vp.size = Vector2i(Vector2(cw * cols, ch * ceili(float(keys.size()) / cols)) * zoom)
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var bg := ColorRect.new()
	bg.color = Color(0.13, 0.15, 0.19)
	bg.size = Vector2(vp.size)
	vp.add_child(bg)
	var l = Voxel.new(null)
	l.view_tan = tan(deg_to_rad(TILT))
	l.draw_fn = _sheet
	l.show_behind_parent = false
	l.scale = Vector2(zoom, zoom * cos(deg_to_rad(TILT)))
	vp.add_child(l)
	l.on_miss = Callable()
	for f in Array(DirAccess.get_files_at("res://assets/voxel")):
		if f.ends_with(".png") and keys.any(func(k): return f.contains("_" + str(k))):
			l.adopt(f.trim_suffix(".png"), ImageTexture.create_from_image(Image.load_from_file(ProjectSettings.globalize_path("res://assets/voxel/" + f))))
	_run.call_deferred(vp, a[0])

func _sheet(v):
	var sy := cos(deg_to_rad(TILT))
	for i in range(keys.size()):
		var y := ((i / cols + 0.88) * ch) / sy
		if Cast.WHO[keys[i]].has("model"):       # far bigger than anyone: once, and smaller
			var q := Vector2((i % cols + 0.55) * cw, y)
			v.add_light(q + Vector2(8, 46), 44.0, 110.0, Color(1.0, 0.95, 0.88), 1.0)
			v.put(str(Cast.WHO[keys[i]].model), q, 1.2, 0.5, Color(0, 0, 0, 1), 0.0, float(i))
			continue
		for k in range(views):
			var p := Vector2((i % cols + (k + 0.5) / views) * cw, y)
			v.add_light(p + Vector2(8, 46), 44.0, 110.0, Color(1.0, 0.95, 0.88), 1.0)
			Cast.draw(v, str(keys[i]), p, 1.2 + PI * k / (views - 1), 0.0, float(i) + 0.4 * k, "" if k else "idle")

func _run(vp, out: String):
	for i in range(3):
		await process_frame
	await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png(out)
	quit()
