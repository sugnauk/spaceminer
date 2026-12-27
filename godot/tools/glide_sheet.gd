extends SceneTree
## The assault walk (onfoot/glide.gd) step by step on a plain floor: a row a
## way of going, a column a moment. old: the walk as it was before it.
##   xvfb-run -a godot --path godot -s res://tools/glide_sheet.gd -- out.png new|old [armour set] [zoom] [gun] [facing, degrees] [speed] [pose] [light|medium|heavy]

const Voxel = preload("res://src/art/voxel.gd")
const Personal = preload("res://src/onfoot/personal.gd")
const Glide = preload("res://src/onfoot/glide.gd")
const Gait = preload("res://src/onfoot/gait.gd")
const WAYS := [0.0, 90.0, 180.0, -45.0]         # from where you aim: forwards, sideways, back, on the slant
const H := 46.0
const W := 44.0
const N := 8

func _initialize():
	var a := OS.get_cmdline_user_args()
	var old := str(a[1]) == "old"
	var key := str(a[2]) if a.size() > 2 else "marine"
	var zoom := float(a[3]) if a.size() > 3 else 4.0
	var gun := str(a[4]) if a.size() > 4 else "rifle"
	var face := deg_to_rad(float(a[5]) if a.size() > 5 else 0.0)
	var speed := float(a[6]) if a.size() > 6 else 67.0
	var hold := str(a[7]) if a.size() > 7 else "aim"      # or act:load:idle:gun, a reload
	var per = Personal.new(null)
	await process_frame
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var bg := ColorRect.new()
	bg.color = Color(0.3, 0.33, 0.38)
	bg.size = Vector2(9000, 9000)
	root.add_child(bg)
	var look := {"torso": key, "legs": key, "helmet": key, "pack": "", "head": "round", "hair": "crop", "guns": [{"key": gun}], "gun": 0}
	root.size = Vector2i(int(N * W * zoom), int(H * zoom))
	var l = Voxel.new(null)
	l.view_tan = 1.0
	var sq := cos(atan(l.view_tan))
	l.scale = Vector2(zoom, zoom * sq)
	root.add_child(l)
	var sheet := Image.create(root.size.x, root.size.y * WAYS.size(), false, Image.FORMAT_RGBA8)
	for i in range(WAYS.size()):
		var way := Vector2.from_angle(face + deg_to_rad(WAYS[i]))
		var qs: Array = []
		var walk := Glide.new()
		if a.size() > 8:
			walk.heft = load("res://src/onfoot/heft.gd").KINDS[a[8]]
		var at := Vector2.ZERO
		walk.step(at, face, 1.0 / 240.0)
		var next := 0.0
		for n in range(2000):
			at += way * speed / 240.0
			walk.step(at, face, 1.0 / 240.0)
			if n > 300 and walk.phase >= next and walk.phase < next + 0.1 and qs.size() < N:
				qs.append(walk.pose(at, face))
				next += 1.0 / N
		l.draw_fn = func(v):
			v.material.set_shader_parameter("sun_dir", Vector3(-0.45, 0.6, 0.65))
			for k in range(N):
				var p := Vector2((k + 0.5) * W, (H - 12.0) / sq)
				per.cloth = {}
				if old:
					var d := float(k) / N * Gait.STRIDE
					var ps := Gait.pose(d, true)
					per.draw(v, p, face, Gait.bounce(d, true, 0.5), p.y + 0.1, "aim" if ps == "idle" else "aim_" + ps, look)
				elif k < qs.size():
					per.draw(v, p, face, 0.0, p.y + 0.1, hold, look, 0.0, 0.0, qs[k])
		l.queue_redraw()
		for n in range(3):
			await process_frame
		await RenderingServer.frame_post_draw
		var im := root.get_texture().get_image()
		im.convert(Image.FORMAT_RGBA8)
		sheet.blit_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i(0, i * im.get_height()))
	sheet.save_png(a[0])
	quit()
