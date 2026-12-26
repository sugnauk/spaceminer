extends SceneTree
## Dev tool: the old machines and the pool table side by side (vx_ar_*), lit
## like a station's lounge, with a person beside them for size.
##   xvfb-run -a godot --path godot -s res://tools/arcade_sheet.gd -- out.png

const Voxel := preload("res://src/art/voxel.gd")
const Folk := preload("res://src/onfoot/folk.gd")
const SIZE := Vector2i(1600, 900)
const ROW := [["swarm", 38, 62], ["rock", 78, 62], ["hull", 118, 62], ["haul", 164, 62], ["pool", 72, 122], ["cues", 22, 104], ["pool_set", 146, 122]]

var frame := 0
var layer

func _initialize():
	root.size = SIZE
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	layer = Voxel.new(null)
	layer.view_tan = 0.9
	layer.material.set_shader_parameter("amb_col", Color(0.42, 0.38, 0.4))
	var sq := cos(atan(0.9))
	layer.scale = Vector2(7.6, 7.6 * sq)
	var who := Folk.make("dockhand", 12)
	layer.draw_fn = func(v):
		v.material.set_shader_parameter("sun_dir", Vector3(-0.35, 0.5, 0.8))
		for x in range(10):
			for y in range(8):
				v.put("vx_sd_floor_timber", Vector2(x + 0.5, y + 0.5) * 24.0, 0.0, 1.0, Color(0, 0, 0, 1), 0.0, -1000.0)
		for q in ROW:
			v.put("vx_ar_" + str(q[0]), Vector2(q[1], q[2]), 0.0, 1.0, Color(0, 0, 0, 1), 0.0, q[2])
		Folk.draw(v, who, Vector2(196, 60), PI * 0.5, 0.0, 60.0)
	root.add_child(layer)

func _process(_dt: float) -> bool:
	frame += 1
	layer.queue_redraw()
	if frame < 10:
		return false
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	OS.kill(OS.get_process_id())
	return true
