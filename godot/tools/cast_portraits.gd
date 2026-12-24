extends SceneTree
## Pictures of the stories' people for the radio, decision cards and People
## (cast.gd portrait()): head and shoulders of their own model, nearly level,
## clear behind. Run under xvfb-run after cast.py, then import.
##   godot --path godot -s res://tools/cast_portraits.gd -- [key,key...] [sheet.png]
## Writes res://assets/cast/<key>.png; with a sheet, all of them on one page too.
## BIG=4 OUT=/some/dir draws them that much larger, elsewhere (tools/graffiti.py).

const Voxel = preload("res://src/art/voxel.gd")
const Cast = preload("res://src/onfoot/cast.gd")
var big := maxi(1, int(OS.get_environment("BIG")))
var PX := 192 * big
const TILT := 66.0               # from straight down: near eye level
var ZOOM := 9.4 * big
const FACE := 1.2                # turned a little to one side

func _initialize():
	var a := OS.get_cmdline_user_args()
	var keys: Array = Array(a[0].split(",")) if a.size() > 0 and a[0] != "all" else Cast.WHO.keys()
	_run.call_deferred(keys, a[1] if a.size() > 1 else "")

func _run(keys: Array, sheet: String):
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/cast"))
	var vps := []
	for key in keys:
		var vp := SubViewport.new()
		vp.size = Vector2i(PX, PX)
		vp.transparent_bg = true
		vp.disable_3d = true
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(vp)
		var l = Voxel.new(null)
		l.view_tan = tan(deg_to_rad(TILT))
		var small := float(Cast.WHO[key].get("size", 1.0))
		var z := ZOOM / small / float(Cast.WHO[key].get("wide", 1.0))
		var up := float(Cast.WHO[key].get("head", 24.0)) * small * sin(deg_to_rad(TILT)) * z      # the face is this far above the feet
		l.draw_fn = func(v):
			var p := Vector2(PX * 0.5 / z, 0)
			v.add_light(p + Vector2(10, 30), 44.0, 150.0, Color(1.0, 0.95, 0.88), 2.0 if Cast.WHO[key].has("model") else 1.15)      # black shell needs more
			v.add_light(p + Vector2(-26, 26), 30.0, 130.0, Color(0.75, 0.85, 1.0), 0.9)
			Cast.draw(v, key, p, FACE, 0.0, 1.0, "talk0" if Cast.WHO[key].has("talk") else "idle")
		l.show_behind_parent = false
		l.scale = Vector2(z, z * cos(deg_to_rad(TILT)))
		l.position = Vector2(0, PX * 0.5 + up)
		vp.add_child(l)
		l.on_miss = Callable()
		for f in Array(DirAccess.get_files_at("res://assets/voxel")):
			if f.ends_with(".png") and f.contains("_" + str(key)):
				l.adopt(f.trim_suffix(".png"), ImageTexture.create_from_image(Image.load_from_file(ProjectSettings.globalize_path("res://assets/voxel/" + f))))
		vps.append(vp)
	for i in range(3):
		await process_frame
	await RenderingServer.frame_post_draw
	var page := Image.create(PX * 7, PX * ceili(keys.size() / 7.0), false, Image.FORMAT_RGBA8)
	page.fill(Color(0.1, 0.13, 0.18))
	for i in range(keys.size()):
		var im: Image = vps[i].get_texture().get_image()
		im.convert(Image.FORMAT_RGBA8)
		im.save_png("%s/%s.png" % [OS.get_environment("OUT") if OS.has_environment("OUT") else "res://assets/cast", keys[i]])
		page.blend_rect(im, Rect2i(0, 0, PX, PX), Vector2i(i % 7, i / 7) * PX)
	if sheet != "":
		page.save_png(sheet)
	quit()
