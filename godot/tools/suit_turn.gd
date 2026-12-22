extends SceneTree
## A few armour sets big enough to judge, each from the front, the side and behind.
##   godot --path godot -s res://tools/suit_turn.gd -- out.png shade,mirage [columns of sets] [zoom] [pose]
##   ... -- out.png shade,mirage carry [degrees]    each set with slung guns, a sidearm and every backpack

const Voxel = preload("res://src/art/voxel.gd")
const Personal = preload("res://src/onfoot/personal.gd")
const TURNS := [62.0, 0.0, 242.0]
const CARRY := [["", 1], ["satchel", 1], ["sling", 1], ["harness", 2], ["fieldpack", 2], ["mule", 2]]
const CW := 27.0
const CH := 47.0

func _initialize():
	var a := OS.get_cmdline_user_args()
	var sets := a[1].split(",")
	var carry := a.size() > 2 and a[2] == "carry"
	var cols := 1 if carry else int(a[2]) if a.size() > 2 else 2
	var zoom := 9.0 if carry else float(a[3]) if a.size() > 3 else 10.0
	var wide := CARRY.size() if carry else 3
	var pose := a[4] if a.size() > 4 else "idle"
	var per = Personal.new(null)
	await process_frame                  # after the project's own window size
	root.size = Vector2i(int(cols * wide * CW * zoom), int(ceili(float(sets.size()) / cols) * CH * zoom))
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
			for k in range(wide):
				var p := Vector2(((i % cols) * wide + k + 0.5) * CW, ((i / cols + 1) * CH - 5.0) / sq)
				var lk := {"torso": sets[i], "legs": sets[i], "helmet": sets[i], "pack": "", "head": "round", "hair": "crop"}
				var turn: float = TURNS[k % 3]
				if carry:
					turn = float(a[3]) if a.size() > 3 else 242.0
					lk.pack = CARRY[k][0]
					lk.guns = [{"key": "rifle"}, {"key": "pistol"}, {"key": "shotgun"}].slice(0, int(CARRY[k][1]) + 1)
				per.draw(v, p, deg_to_rad(turn), 0.0, float(i * wide + k), pose, lk)
	root.add_child(l)
	for i in range(3):
		await process_frame
	l.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(a[0])
	quit()
