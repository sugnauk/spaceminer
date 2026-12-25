extends SceneTree
# out.png w h zoom(0 = fit)
var game: Node
var frame := 0
var a := OS.get_cmdline_user_args()
func _initialize():
	root.size = Vector2i(int(a[1]), int(a[2]))
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)
func _process(_dt: float) -> bool:
	frame += 1
	var g = game
	if frame == 40:
		if g.ui.get("front") != null and g.ui.front != null: g.ui.front.visible = false
		g.ui.menu = false
		g.S = g.new_state(true)
		g.rebuild_all()
		g.settings[g.devmode.KEY] = true
		g.settings[g.devmode.GOD] = true
		var m: Dictionary = g.ground.make_offer(false)
		for k in ["run", "named", "mtwist", "boss", "wild"]: m.erase(k)
		m.type = "clear"; m.foe = "bandit"; m.tier = 1; m.seed = 4242; m.wi = int(g.S.current); m.powered = true; m.wild = -1
		g.ground.st().active = m
		g.ground.board()
	var s = g.scenes.mode_node if frame > 60 else null
	if frame >= 100 and s != null:
		root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
		s.hud.visible = false
		_hide(root)
		if frame == 100: root.size = Vector2i(int(a[1]), int(a[2]))
		for c in g.ui.get_children():
			if c is CanvasItem: c.visible = false
	if frame == 120:
		s.enemies.clear(); s.crates.clear(); s.allies.clear()
		var z := float(a[3])
		if z == 0.0:
			z = minf(s.get_viewport_rect().size.x / (s.mw * 24.0 + 40.0), s.get_viewport_rect().size.y / ((s.mh * 24.0 + 60.0) * cos(deg_to_rad(s.view_deg)))) / s.ZOOM
		s.overview = z
		s.hud.visible = false
		g.ui.visible = false
	if frame == 190:
		root.get_texture().get_image().save_png(a[0])
		OS.kill(OS.get_process_id())
		return true
	return false

func _hide(n: Node):
	for c in n.get_children(true):
		var sc = c.get_script()
		if sc != null and str(sc.resource_path).contains("foot_map") and c is CanvasItem: c.visible = false
		_hide(c)
