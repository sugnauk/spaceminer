extends SceneTree
## The slide (onfoot/tumble.gd) moment by moment on a plain floor: a row
## a direction, a column a moment, left to right.
##   godot --path godot -s res://tools/tumble_sheet.gd -- out.png [armour set] [zoom] [pack] [apart] [turn]
## apart: world units between moments.
## turn: degrees added to the directions.

const Voxel = preload("res://src/art/voxel.gd")
const Personal = preload("res://src/onfoot/personal.gd")
const Tumble = preload("res://src/onfoot/tumble.gd")
const AT := [-1.0, 0.05, 0.2, 0.34, 0.48, 0.62, 0.76, 0.92, 2.0]       # of the roll; under 0 before, over 1 after
const WAYS := [[0.0, ""], [90.0, ""], [180.0, "rifle"], [-90.0, "low"], [35.0, "rifle"]]      # degrees, and what your hands do
const H := 50.0

func _initialize():
	var a := OS.get_cmdline_user_args()
	var key := str(a[1]) if a.size() > 1 else "marine"
	var zoom := float(a[2]) if a.size() > 2 else 4.0
	var pack := str(a[3]) if a.size() > 3 else ""
	var w := float(a[4]) if a.size() > 4 else 38.0
	var turn := float(a[5]) if a.size() > 5 else 0.0
	var per = Personal.new(null)
	await process_frame
	root.size = Vector2i(int(AT.size() * w * zoom), int(WAYS.size() * H * zoom))
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var bg := ColorRect.new()
	bg.color = Color(0.16, 0.18, 0.22)
	bg.size = Vector2(9000, 9000)
	root.add_child(bg)
	var l = Voxel.new(null)
	l.view_tan = 1.6
	var sq := cos(atan(l.view_tan))
	l.scale = Vector2(zoom, zoom * sq)
	var look := {"torso": key, "legs": key, "helmet": key, "pack": pack, "head": "round", "hair": "crop", "guns": [{"key": "rifle"}, {"key": "pistol"}], "gun": 0}
	l.draw_fn = func(v):
		v.material.set_shader_parameter("sun_dir", Vector3(-0.45, 0.6, 0.65))
		for i in range(WAYS.size()):
			for k in range(AT.size()):
				var u: float = AT[k]
				var p := Vector2((k + 0.5) * w, ((i + 1) * H - 14.0) / sq)
				var on := u >= 0.0 and u <= 1.0
				per.cloth = {}          # each their own cape
				per.draw(v, p, deg_to_rad(float(WAYS[i][0]) + turn), Tumble.lift(u) if on else 0.0, p.y + 0.1, Tumble.pose(u, str(WAYS[i][1])) if on else "aim", look, 0.0, Tumble.angle(u) if on else 0.0)
	root.add_child(l)
	for i in range(3):
		await process_frame
	l.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(a[0])
	quit()
