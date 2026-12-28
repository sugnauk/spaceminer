extends SceneTree
## The energy blades and shields (onfoot/arc_pairs.gd) big enough to judge, on
## a plain floor: a row a set, held at rest, shield up, cutting, and its own
## trick. A few seconds, where blade_shot.gd shows them in a real site.
##   godot --path godot -s res://tools/blade_sheet.gd -- out.png [mirage,dread,shade,mantis] [zoom] [moments]

const Voxel = preload("res://src/art/voxel.gd")
const Personal = preload("res://src/onfoot/personal.gd")
const ArcPairs = preload("res://src/onfoot/arc_pairs.gd")
const W := 74.0
const H := 66.0

## As much of a scene as the pair looks at when it is drawn.
class Stage extends RefCounted:
	var t := 1.3
	var dead := false
	var enemies: Array = []
	var aim := Vector2.RIGHT
	var player := {"p": Vector2.ZERO, "face": 0.0, "walk": 0.0, "moving": false, "roll": 0.0}
	var acts = self
	func ground_lift(_p): return 0.0
	func player_bob(_p): return 0.0
	func face(a): return a
	func pose(): return ""

func _initialize():
	var a := OS.get_cmdline_user_args()
	var sets := (a[1] if a.size() > 1 else "mirage,dread,shade,mantis").split(",")
	var zoom := float(a[2]) if a.size() > 2 else 7.0
	var moments := (a[3] if a.size() > 3 else "rest,block,cut,special").split(",")
	var per = Personal.new(null)
	await process_frame
	root.size = Vector2i(int(moments.size() * W * zoom), int(sets.size() * H * zoom))
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var bg := ColorRect.new()
	bg.color = Color(0.075, 0.09, 0.12)
	bg.size = Vector2(9000, 9000)
	root.add_child(bg)
	var l = Voxel.new(null)
	l.view_tan = 1.6
	var sq := cos(atan(l.view_tan))
	l.scale = Vector2(zoom, zoom * sq)
	l.draw_fn = func(v):
		v.material.set_shader_parameter("sun_dir", Vector3(-0.45, 0.6, 0.65))
		for i in range(sets.size()):
			for k in range(moments.size()):
				var st := Stage.new()
				st.player.p = Vector2((k + 0.36) * W, ((i + 1) * H - 19.0) / sq)
				st.aim = Vector2.from_angle(deg_to_rad(38.0))
				st.player.face = st.aim.angle()
				var pr = ArcPairs.new(st)
				pr.key = sets[i]
				pr.out = true
				pr.wake = 1.0
				var special := str(pr.kit().special)
				match moments[k]:
					"block":
						pr.block = true
						pr.open = 1.0
						if special == "plates":
							pr.plates = [1.0, 1.0, 0.0, 1.0, 0.0, 0.0]
					"cut":
						pr.cut = {"n": 0, "t": 0.21, "dur": 0.46, "hit": true}
						pr.arcs = [{"t": 0.08, "flip": true, "a": st.aim.angle(), "r": 40.0}]
					"special":
						match special:
							"plant":
								pr.out = false
								pr.planted = {"p": st.player.p + st.aim * ArcPairs.PLANT_AT, "a": st.aim.angle(), "t": 1.0, "hit": 0.3}
							"throw":
								pr.flying = [{"p": st.player.p + st.aim * 38.0, "t": 0.31, "side": 0.0}]
							"hurl":
								pr.flying = [{"p": st.player.p + st.aim * 40.0, "t": 0.1, "side": 0.0, "dir": st.aim, "n": 0}]
							"split":
								pr.flying = [{"p": st.player.p + st.aim.rotated(0.75) * 30.0, "t": 0.11, "side": 1.0}, {"p": st.player.p + st.aim.rotated(-0.75) * 32.0, "t": 0.17, "side": -1.0}]
							"plates":
								pr.plates = [0.0, -2.0, -2.0, 0.0, -2.0, 0.0]
								for j in range(3):
									pr.darts.append({"p": st.player.p + st.aim.rotated((j - 1) * 0.5) * 36.0, "v": st.aim.rotated((j - 1) * 0.4) * 300.0, "t": 0.1 * j})
				pr._ease(1.0)
				var lk := {"torso": sets[i], "legs": sets[i], "helmet": sets[i], "pack": "", "head": "round", "hair": "crop"}
				if special == "plant" and moments[k] == "special":
					lk.guns = [{"key": "rifle"}]
					lk.gun = 0
				var pose: String = pr.pose()
				per.draw(v, st.player.p, st.aim.angle(), 0.0, st.player.p.y + 0.1, pose if pose != "" else "aim", lk)
				pr.draw(v)
	root.add_child(l)
	for i in range(3):
		await process_frame
	l.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(a[0])
	quit()
