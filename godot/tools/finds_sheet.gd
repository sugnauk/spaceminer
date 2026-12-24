extends SceneTree
## Dev tool: the small finds (art/small_finds.gd), a row a kind, a column a
## stage, two kinds side by side. Seconds.
##   xvfb-run -a godot --path godot -s res://tools/finds_sheet.gd -- out.png

const Voxel := preload("res://src/art/voxel.gd")
const ROWS := ["pot_a", "pot_b", "pot_c", "cat_a", "cat_b", "cat_c", "nest", "mend", "boat", "shrooms", "books", "knit", "bowl", "paint", "tea", "bike", "dog", "mouse", "egg", "fort"]
const SIZE := Vector2i(1600, 1700)
const ZOOM := 2.4

var frame := 0
var layer

func _initialize():
	root.size = SIZE
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var bg := ColorRect.new()
	bg.color = Color(0.3, 0.32, 0.38)
	bg.size = SIZE
	root.add_child(bg)
	layer = Voxel.new(null)
	layer.view_tan = 0.9
	layer.material.set_shader_parameter("amb_col", Color(0.42, 0.4, 0.46))
	layer.draw_fn = func(v):
		v.material.set_shader_parameter("sun_dir", Vector3(-0.45, 0.6, 0.65))
		for i in range(ROWS.size()):
			for s in range(4):
				v.put("vx_sf_%s_%d" % [ROWS[i], s], Vector2(42 + s * 80 + (i % 2) * 334, 74 + (i / 2) * 95.0), 0.0)
	root.add_child(layer)
	layer.scale = Vector2(ZOOM, ZOOM * cos(atan(0.9)))

func _process(_dt: float) -> bool:
	frame += 1
	if frame == 1:
		root.size = SIZE
	layer.queue_redraw()
	if frame < 8:
		return false
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	OS.kill(OS.get_process_id())
	return true
