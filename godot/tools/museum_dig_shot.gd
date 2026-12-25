extends SceneTree
## Dev tool: a still of a bone dig (planets/dig.gd).
##   godot --path godot -s res://tools/museum_dig_shot.gd -- out.png bone zoom
var game
var frame := 0
var a: PackedStringArray

func _initialize():
	a = OS.get_cmdline_user_args()
	root.size = Vector2i(1600, 900)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _process(_dt: float) -> bool:
	if frame != 59 or game.sites.scene() != null:      # the landing takes as long as it takes
		frame += 1
	RenderingServer.render_loop_enabled = frame > 100
	var g = game
	if frame == 38:
		root.size = Vector2i(2560, 1440)
	if frame == 40:
		if g.ui.get("front") != null and g.ui.front != null:
			g.ui.front.visible = false
		g.ui.menu = false
		g.S = g.new_state(true)
		g.rebuild_all()
		g.museum.look_round()
		var m: Dictionary = g.museum.make(a[1])
		g.ground.st().active = m
		g.sites.enter(str(m.site_key), 0, {})
	if frame >= 60:
		var sc = g.sites.scene()
		var d = sc.survey
		if frame == 60:
			var bone: Dictionary = d.pit()
			bone.t = 3.4
			sc.player.p = bone.p + Vector2(0, 40)
			sc.player.face = -PI * 0.5
			sc.work = {"kind": "scan", "ref": bone, "acc": 0.0}
			var other: Dictionary = d.marks.filter(func(p): return not p.bone)[0]
			other.p = bone.p + Vector2(-150, -30)
			d.marks.filter(func(p): return not p.bone)[1].p = bone.p + Vector2(150, -60)
			other.t = 5.0
			other.done = true
			other.k = "shell"
		sc.cam = d.pit().p
		sc.zoom = sc.SF_ZOOM * float(a[2])
	if frame == 112:
		root.get_texture().get_image().save_png(a[0])
		quit()
	return false
