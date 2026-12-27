extends SceneTree
## Your gun coming up (onfoot/glide.gd hold()) on a plain floor: low, at the hip,
## and up to the sights, or being reloaded, a column a moment, a row a way you face.
##   xvfb-run -a godot --path godot -s res://tools/sights_sheet.gd -- out.png [armour set] [gun] [zoom] [weight 0..1] [load|rounds]

const Voxel = preload("res://src/art/voxel.gd")
const Personal = preload("res://src/onfoot/personal.gd")
const Glide = preload("res://src/onfoot/glide.gd")
const Rig = preload("res://src/onfoot/rig.gd")
const WAYS := [0.0, 45.0, 90.0, 180.0, -60.0]
const AT := [[0.0, 0.0], [0.5, 0.0], [1.0, 0.0], [1.0, 0.25], [1.0, 0.5], [1.0, 0.75], [1.0, 1.0]]      # out of low, to the sights
const LOADS := [0.0, 0.1, 0.14, 0.2, 0.3, 0.42, 0.48, 0.6, 0.75, 0.8, 0.95]
const H := 48.0
const W := 58.0

func _initialize():
	var a := OS.get_cmdline_user_args()
	var key := str(a[1]) if a.size() > 1 else "marine"
	var gun := str(a[2]) if a.size() > 2 else "rifle"
	var zoom := float(a[3]) if a.size() > 3 else 4.0
	var weight := float(a[4]) if a.size() > 4 else 0.5
	var how := str(a[5]) if a.size() > 5 else ""
	var n_at := LOADS.size() if how != "" else AT.size()
	var per = Personal.new(null)
	await process_frame
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var bg := ColorRect.new()
	bg.color = Color(0.3, 0.33, 0.38)
	bg.size = Vector2(9000, 9000)
	root.add_child(bg)
	var look := {"torso": key, "legs": key, "helmet": key, "pack": "", "head": "round", "hair": "crop", "guns": [{"key": gun}], "gun": 0}
	root.size = Vector2i(int(n_at * W * zoom), int(H * zoom))
	var l = Voxel.new(null)
	l.view_tan = 1.0
	var sq := cos(atan(l.view_tan))
	l.scale = Vector2(zoom, zoom * sq)
	root.add_child(l)
	var long: bool = str(Personal.WEAPONS[gun].get("hold", "pistol")) == "rifle"
	var sheet := Image.create(root.size.x, root.size.y * WAYS.size(), false, Image.FORMAT_RGBA8)
	for i in range(WAYS.size()):
		var face := deg_to_rad(WAYS[i])
		l.draw_fn = func(v):
			v.material.set_shader_parameter("sun_dir", Vector3(-0.45, 0.6, 0.65))
			for k in range(n_at):
				var p := Vector2((k + 0.5) * W, (H - 12.0) / sq)
				var walk := Glide.new()
				walk.sink = Glide.SINK
				walk.reset(p, face)
				walk.up = AT[k][0] if how == "" else 1.0
				walk.eye = AT[k][1] if how == "" else 0.0
				walk.rise = 1.0
				if how != "":
					walk.kit = Glide.refill(LOADS[k], -1.0, how == "rounds")
				per.cloth = {}
				var q: Dictionary = walk.hold(walk.pose(p, face), long, weight)
				per.draw(v, p, face, 0.0, p.y + 0.1, "aim", look, 0.0, 0.0, q)
				var mag := "vx_gfx_%s_mag" % gun
				if how != "" and Glide.holding(LOADS[k], how == "rounds") and v.has_sprite(mag):
					var hand: Vector3 = Rig.left_hand(q, face)
					v.put(mag, p + Vector2(hand.x, hand.y), face, 1.0, Color(0, 0, 0, 1), hand.z - float(v.sprite(mag).depth) * 0.1875, p.y + (0.3 if hand.y > -3.0 else -0.1))
		l.queue_redraw()
		for n in range(3):
			await process_frame
		await RenderingServer.frame_post_draw
		var im := root.get_texture().get_image()
		im.convert(Image.FORMAT_RGBA8)
		sheet.blit_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i(0, i * im.get_height()))
	sheet.save_png(a[0])
	quit()
