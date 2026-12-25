extends SceneTree
## Pictures of the hand-drawn deserted stations, in the game:
## godot --path . -s res://tools/dead_shot.gd -- out.png w h zoom place tier lit [x,y] [boss]
## zoom 0 fits the whole place; place is one of dead_plans.gd PLACES, lit 0 or
## 1, x,y (tiles, or -) where you stand, boss a key of bosses.gd. "line:works"
## (trade, gate) is a station of the old freight line, shut (line_dead.gd).
var game: Node
var frame := 0
var a := OS.get_cmdline_user_args()
func _initialize():
	root.size = Vector2i(320, 180)            # small until the picture: it is slow to draw
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)
func _process(_dt: float) -> bool:
	frame += 1
	var g = game
	if frame == 2:
		root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
		root.size = Vector2i(320, 180)
	if frame == 40:
		if g.ui.get("front") != null and g.ui.front != null: g.ui.front.visible = false
		g.ui.menu = false
		g.S = g.new_state(true)
		g.rebuild_all()
		load("res://src/stations/dead_plans.gd").only = "" if a[4].begins_with("line:") else a[4]
		var m: Dictionary = g.ground.make_offer(false)
		for k in ["run", "named", "mtwist", "boss", "wild", "offer"]: m.erase(k)
		m.type = "clear"; m.foe = "bandit"; m.tier = int(a[5]); m.seed = 4242; m.wi = int(g.S.current); m.powered = a[6] == "1"; m.theme = "derelict";  m.wild = -1
		if a[4].begins_with("line:"):
			m.deck = a[4].substr(5); m.foe = "machine"
		if a.size() > 8:
			m.type = "bounty"; m.named = a[8]
		g.ground.st().active = m
		g.ground.board()
	var s = g.scenes.mode_node if frame > 60 else null
	if frame >= 100 and s != null:
		root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
		s.hud.visible = false
		_hide(root)
		if frame == 118: root.size = Vector2i(int(a[1]), int(a[2]))
		for c in g.ui.get_children():
			if c is CanvasItem: c.visible = false
	if frame == 120:
		for e in s.enemies: e.cool = 99.0
		var z := float(a[3])
		if z == 0.0:
			z = minf(s.get_viewport_rect().size.x / (s.mw * 24.0 + 40.0), s.get_viewport_rect().size.y / ((s.mh * 24.0 + 60.0) * cos(deg_to_rad(s.view_deg)))) / s.ZOOM
		s.overview = z
		if a.size() > 7 and a[7] != "-":
			var q: PackedStringArray = a[7].split(",")
			s.overview = 0.0; s.player.p = s.clear_spot(Vector2(float(q[0]), float(q[1])) * 24.0)
		s.hud.visible = false
		g.ui.visible = false
	if frame == 135:
		root.get_texture().get_image().save_png(a[0])
		return true
	return false

func _hide(n: Node):
	for c in n.get_children(true):
		var sc = c.get_script()
		if sc != null and str(sc.resource_path).contains("foot_map") and c is CanvasItem: c.visible = false
		_hide(c)
