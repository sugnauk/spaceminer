extends SceneTree
## Dev tool: your home base from space (stations/base_hull.gd).
##   godot --path godot -s res://tools/base_space_shot.gd -- out.png "museum,hydro,hire" [zoom] [building] [yard, ice, forge or den]
## The second argument names the rooms to buy first (museum+2: with two of its expansions).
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
		g.S.credits = 1e7
		g.S.hull_owned = [0, 3, 6]
		g.rebuild_all()
		if a.size() > 3 and a[3] != "":
			g.S.worlds[g.base.base_wi()].structures = [{"key": a[3], "p": Vector2.ZERO, "recipe": "auto", "prog": 0.0, "busy": "", "status": "idle", "built": 0.0}, {"key": a[3], "p": Vector2.ZERO, "recipe": "auto", "prog": 0.0, "busy": "", "status": "idle", "built": 0.0}]
		if a.size() > 4:
			g.home.set_style(a[4])
		for k in a[1].split(",", false):
			g.home.buy(k.get_slice("+", 0))
			for i in range(int(k.get_slice("+", 1)) if "+" in k else 0):
				g.home.grow_museum()
		g.travel(g.base.base_wi())
	if frame > 40:
		var box: Rect2 = g.base_hull.plan().box
		g.S.player = box.get_center() + Vector2(0, 40)
		g.S.velocity = Vector2.ZERO
		g.ui.visible = false
		g.zoom = float(a[2]) if a.size() > 2 else 0.85
		g.zoom_target = g.zoom
	if frame == 116:
		root.get_texture().get_image().save_png(a[0])
		quit()
	return false
