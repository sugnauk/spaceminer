extends SceneTree
## Dev tool: stills of the museum at your home base (stations/museum.gd).
##   godot --path godot -s res://tools/museum_shot.gd -- out.png look zoom x y
## look: day, night or old; x, y: the camera, tiles from the room's corner.
var game
var node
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
		g.rebuild_all()
		g.S.credits = 1e6
		g.home.st()["museum_look"] = a[1]
		g.home.buy("museum")
		var wi: int = g.base.base_wi()
		g.travel(wi)
		g.exchange._swap(g.exchange.BASE, {"wi": wi, "home": true, "label": "HOME BASE", "sub": ""})
	if frame == 60:
		node = g.exchange.node
		g.ui.visible = false
		node.hud.visible = false
		node.museum.ships = range(0, 90, 3)
		if a.size() > 5:
			node.museum.shown = float(a[5])
			node.museum.bones = [0, 3]
			node.museum.ships = range(0, 12, 3)
	if frame == 108:
		for c in root.find_children("*", "CanvasLayer", true, false):
			if not c.is_ancestor_of(node):
				c.visible = false
		if node.decor_ui.get("deco_btn") != null:
			node.decor_ui.deco_btn.modulate.a = 0.0
	if frame >= 60:
		var r: Dictionary = node.first_room("museum")
		node.player.p = node.at(r, 26.5, 6.6)
		node.player.face = PI
		node.ZOOM = 2.9 * float(a[2])
		node.cam = node.at(r, float(a[3]), float(a[4]))
	if frame == 112:
		root.get_texture().get_image().save_png(a[0])
		quit()
	return false
