extends SceneTree
## Dev tool: the vault (onfoot/vault.gd) and the cover poses (onfoot/tuck.gd)
## on a plain floor: a row a direction, a column a moment.
##   xvfb-run godot --path godot -s res://tools/vault_sheet.gd -- out.png vault|cover [armour set] [zoom] [gun: rifle|pistol|none] [pack] [weight: light|medium|heavy]

const Voxel = preload("res://src/art/voxel.gd")
const Personal = preload("res://src/onfoot/personal.gd")
const Vault = preload("res://src/onfoot/vault.gd")
const Tuck = preload("res://src/onfoot/tuck.gd")
const Heft = preload("res://src/onfoot/heft.gd")
const Rig = preload("res://src/onfoot/rig.gd")
const AT := [0.02, 0.16, 0.3, 0.42, 0.54, 0.66, 0.8, 0.98]
const H := 62.0
const W := 62.0

class Stub:
	var rolls := {"motion": {"heft": {}}}
	var player := {"p": Vector2.ZERO, "face": 0.0}

func _initialize():
	var a := OS.get_cmdline_user_args()
	var cover := a[1] == "cover"
	var key := str(a[2]) if a.size() > 2 else "marine"
	var zoom := float(a[3]) if a.size() > 3 else 4.0
	var gun := str(a[4]) if a.size() > 4 else "rifle"
	var heft: Dictionary = Heft.KINDS[a[6] if a.size() > 6 else "medium"]
	var per = Personal.new(null)
	await process_frame
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var bg := ColorRect.new()
	bg.color = Color(0.42, 0.45, 0.5)
	bg.size = Vector2(9000, 9000)
	root.add_child(bg)
	var look := {"torso": key, "legs": key, "helmet": key, "pack": str(a[5]) if a.size() > 5 else "", "head": "round", "hair": "crop",
		"guns": [{"key": gun}] if gun != "none" else [], "gun": 0 if gun != "none" else -1}
	var hold := "idle" if gun == "none" else "low"
	root.size = Vector2i(int(AT.size() * W * zoom), int(H * zoom))
	var l = Voxel.new(null)
	l.view_tan = 1.0
	var sq := cos(atan(l.view_tan))
	l.scale = Vector2(zoom, zoom * sq)
	root.add_child(l)
	var ways := [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]
	var sheet := Image.create(root.size.x, root.size.y * ways.size(), false, Image.FORMAT_RGBA8)
	for i in range(ways.size()):
		var w: Vector2 = ways[i]
		l.draw_fn = func(v):
			v.material.set_shader_parameter("sun_dir", Vector3(-0.45, 0.6, 0.65))
			for k in range(AT.size()):
				per.cloth = {}
				var mid := Vector2((k + 0.5) * W, (H - 24.0) / sq)
				var turned: bool = w.x != 0.0
				if not cover or k != 3 and k != 4 and k != 5:
					v.put("vx_int_low_facility_0", mid, PI * 0.5 if turned else 0.0, 1.0, Color(0, 0, 0, 1), 0.0, mid.y)
				if cover:
					var q: Dictionary = [Tuck.DOWN, Rig.mix(Tuck.DOWN, Tuck.OVER, 0.5), Tuck.OVER, Tuck.BACK, Rig.mix(Tuck.BACK, Tuck.OVER, 0.5), Tuck.OVER, Tuck.DOWN, Tuck.OVER][k].duplicate()
					q = Tuck.heavy(q, heft, not k in [3, 4, 5], [0.0, 0.5, 1.0, 0.0, 0.5, 1.0, 0.0, 1.0][k], 0.0)
					var face: float = w.angle() if k != 3 else (-w).angle()
					var p := mid - w * (14.7 if turned else 12.0)
					per.draw(v, p, face, 0.0, p.y + 0.1, "aim" if not k in [3, 4] and gun != "none" else hold, look, 0.0, 0.0, q)
					continue
				var s := Stub.new()
				s.rolls.motion.heft = heft
				var x = Vault.new(s)
				x.from = mid - w * 24.0
				x.to = mid + w * 19.0
				x.dir = w
				x.top = 11.25
				x.in_u = 0.2
				x.out_u = 0.85
				x.front = mid.y + 7.5
				x.u = AT[k]
				s.player = {"p": (x.from as Vector2).lerp(x.to, AT[k]), "face": w.angle()}
				per.draw(v, s.player.p, w.angle(), x.lift(), x.order(s.player.p.y) + 0.1, hold, look, 0.0, 0.0, x.joints())
		l.queue_redraw()
		for n in range(3):
			await process_frame
		await RenderingServer.frame_post_draw
		var im := root.get_texture().get_image()
		im.convert(Image.FORMAT_RGBA8)
		sheet.blit_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i(0, i * im.get_height()))
	sheet.save_png(a[0])
	quit()
