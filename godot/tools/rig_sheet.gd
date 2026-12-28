extends SceneTree
## glide: the gun walk, forwards then sideways. Your joints (onfoot/rig.gd) moment by moment on a plain floor: a row a
## direction, a column a moment.
##   godot --path godot -s res://tools/rig_sheet.gd -- out.png run|slide|kick|tackle|glide|load|loadp|stand [armour set] [zoom] [pack] [one row] [light|medium|heavy]

const Voxel = preload("res://src/art/voxel.gd")
const Personal = preload("res://src/onfoot/personal.gd")
const Hits = preload("res://src/onfoot/hit_moves.gd")
const Glide = preload("res://src/onfoot/glide.gd")
const Moves = preload("res://src/onfoot/moves.gd")
const WAYS := [[0.0, "idle"], [90.0, "low"], [180.0, "aim"], [-90.0, "idle"], [35.0, "aim"], [60.0, "aim"], [-55.0, "aim"], [0.0, "aim"], [20.0, "aim"], [75.0, "aim"]]
const H := 46.0
const W := 42.0

func _initialize():
	var a := OS.get_cmdline_user_args()
	var what := str(a[1])
	var key := str(a[2]) if a.size() > 2 else "marine"
	var zoom := float(a[3]) if a.size() > 3 else 4.0
	var pack := str(a[4]) if a.size() > 4 else ""
	var at := [0.0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875]
	if what == "slide":
		at = [0.0, 0.1, 0.16, 0.22, 0.45, 0.7, 0.8, 0.9, 1.0]
	elif what == "kick":
		at = [0.0, 0.07, 0.1, 0.14, 0.3, 0.5, 0.66, 0.8, 1.0]
	elif what == "tackle":
		at = [0.0, 0.015, 0.03, 0.06, 0.09, 0.13, 0.18, 0.24]
	elif what.begins_with("load"):
		at = [0.0, 0.14, 0.2, 0.3, 0.5, 0.58, 0.75, 0.9]
	elif what == "stand":
		at = [0.0, 1.0]
	var per = Personal.new(null)
	var heft: Dictionary = Moves.Heft.KINDS[str(a[6])] if a.size() > 6 else Moves.Heft.MEDIUM
	await process_frame
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var bg := ColorRect.new()
	bg.color = Color(0.3, 0.33, 0.38)
	bg.size = Vector2(9000, 9000)
	root.add_child(bg)
	var look := {"torso": key, "legs": key, "helmet": key, "pack": pack, "head": "round", "hair": "crop", "guns": [{"key": "rifle"}, {"key": "pistol"}], "gun": 0}
	root.size = Vector2i(int(at.size() * W * zoom), int(H * zoom))
	var l = Voxel.new(null)
	l.view_tan = 1.0
	var sq := cos(atan(l.view_tan))
	l.scale = Vector2(zoom, zoom * sq)
	root.add_child(l)
	var ways: Array = WAYS if a.size() < 6 else [WAYS[int(a[5])]]
	var sheet := Image.create(root.size.x, root.size.y * ways.size(), false, Image.FORMAT_RGBA8)
	for i in range(ways.size()):                  # a row at a time: the table of joints has room for only so many people
		var w: Array = ways[i]
		l.draw_fn = func(v):
			v.material.set_shader_parameter("sun_dir", Vector3(-0.45, 0.6, 0.65))
			for k in range(at.size()):
				var u: float = at[k]
				var p := Vector2((k + 0.5) * W, (H - 12.0) / sq)
				per.cloth = {}
				var q := {}
				if what == "run":
					q = Moves.run(u, w[1] != "idle", heft)
				elif what == "slide":
					q = Moves.slide(u, heft)
				elif what == "kick":
					q = Hits.kick(u, heft)
				elif what == "tackle":
					q = Hits.jolt(Moves.slide(0.42 + u, heft), u, 1.3 if a.size() > 6 and a[6] == "heavy" else 1.0, heft)
				elif what == "glide":                  # a straight line, then across it
					var g := Glide.new()
					g.heft = heft
					var face := deg_to_rad(float(w[0]))
					var way := Vector2.from_angle(face + (0.0 if k < 4 else PI * 0.4))
					for n in range(60 + (k % 4) * 3):
						g.step(way * n * 1.6, face, 1.0 / 60.0)
						g.carry(1.0 / 60.0, true, 1.0)
					q = g.hold(g.pose(way * (59 + (k % 4) * 3) * 1.6, face), true)
				elif what.begins_with("load"):         # walking on all the while; the sixth is a quick one going home
					q = Hits.load_up(Moves.walk(u * 30.0, true), u, 0.02 if k == 5 else -1.0)
				elif k == 1:
					q = {"hip": Vector3(0, 0, 14)}
				if what in ["run", "slide"] and w[1] != "idle":
					var g := Glide.new()
					g.worn = 1.0
					q = g.hold(q, true)
				per.draw(v, p, deg_to_rad(float(w[0])), 0.0, p.y + 0.1, "act:%s:idle:gun" % what if what.begins_with("load") and k in [1, 2, 3, 4, 6] else str(w[1]), look, 0.0, 0.0, q)
		l.queue_redraw()
		for n in range(3):
			await process_frame
		await RenderingServer.frame_post_draw
		var im := root.get_texture().get_image()
		im.convert(Image.FORMAT_RGBA8)
		sheet.blit_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i(0, i * im.get_height()))
	sheet.save_png(a[0])
	quit()
