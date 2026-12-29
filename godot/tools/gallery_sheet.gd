extends SceneTree
## Dev tool: the shooting galleries' models (vx_sg_*), with a person beside them for size.
##   xvfb-run -a godot --path godot -s res://tools/gallery_sheet.gd -- out.png [cans]

const Voxel := preload("res://src/art/voxel.gd")
const Folk := preload("res://src/onfoot/folk.gd")
const Spot := preload("res://src/arcade/gallery_spot.gd")

var frame := 0
var layer

func _initialize():
	root.size = Vector2i(1600, 900)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	layer = Voxel.new(null)
	layer.view_tan = 0.9
	layer.material.set_shader_parameter("amb_col", Color(0.42, 0.38, 0.4))
	layer.scale = Vector2(5.6, 5.6 * cos(atan(0.9)))
	var cans := OS.get_cmdline_user_args().has("cans")
	var r := RandomNumberGenerator.new()
	r.seed = 3
	var l: Array = [Spot.make("cans", Vector2(75, 110), "outpost_redmarch", r), Spot.make("cans", Vector2(208, 110), "outpost_ashfall", r)] if cans else \
		[Spot.make("stall", Vector2(75, 110), "city_terra", r), Spot.make("stall", Vector2(208, 110), "city_lumen", r)]
	layer.draw_fn = func(v):
		v.material.set_shader_parameter("sun_dir", Vector3(-0.35, 0.5, 0.8))
		for x in range(13):
			for y in range(10):
				v.put("vx_sd_floor_timber", Vector2(x + 0.5, y + 0.5) * 24.0, 0.0, 1.0, Color(0, 0, 0, 1), 0.0, -1000.0)
		for a in l:
			Spot.draw(v, a, 0.0, 3.0)
	root.add_child(layer)

func _process(_dt: float) -> bool:
	frame += 1
	layer.queue_redraw()
	if frame < 12:
		return false
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	OS.kill(OS.get_process_id())
	return true
