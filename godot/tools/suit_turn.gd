extends SceneTree
## A few armour sets big enough to judge, each from the front, the side and behind.
##   godot --path godot -s res://tools/suit_turn.gd -- out.png shade,mirage [columns of sets] [zoom] [pose] [gun]

const Voxel = preload("res://src/art/voxel.gd")
const Personal = preload("res://src/onfoot/personal.gd")
const TURNS := [62.0, 0.0, 242.0]
const CW := 27.0
const CH := 47.0

func _initialize():
	var a := OS.get_cmdline_user_args()
	var sets := a[1].split(",")
	var cols := int(a[2]) if a.size() > 2 else 2
	var zoom := float(a[3]) if a.size() > 3 else 10.0
	var pose := a[4] if a.size() > 4 else "idle"
	var per = Personal.new(null)
	await process_frame                  # after the project's own window size
	root.size = Vector2i(int(cols * 3 * CW * zoom), int(ceili(float(sets.size()) / cols) * CH * zoom))
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var bg := ColorRect.new()
	bg.color = Color(0.34, 0.38, 0.45)
	bg.size = Vector2(8000, 8000)
	root.add_child(bg)
	var l = Voxel.new(null)
	l.view_tan = 2.4
	var sq := cos(atan(2.4))
	l.scale = Vector2(zoom, zoom * sq)
	for t in [[57, "#e8e8e8"], [58, "#e0b48e"], [59, "#6a4220"], [60, "#c8303a"], [61, "#c8303a"]]:
		l.set_tint(t[0], Color(t[1]), Color(0, 0, 0, 0))
	l.draw_fn = func(v):
		v.material.set_shader_parameter("sun_dir", Vector3(-0.45, 0.6, 0.65))
		for i in range(sets.size()):
			for k in range(3):
				var p := Vector2(((i % cols) * 3 + k + 0.5) * CW, ((i / cols + 1) * CH - 5.0) / sq)
				per.draw(v, p, deg_to_rad(TURNS[k]), 0.0, float(i * 3 + k), pose, {"torso": sets[i], "legs": sets[i], "helmet": sets[i], "pack": "", "head": "round", "hair": "crop"})
	root.add_child(l)
	for i in range(3):
		await process_frame
	l.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(a[0])
	quit()
