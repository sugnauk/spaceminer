extends SceneTree
## Dev tool: stills of the Kettle (planets/canyon.gd). Under xvfb-run:
##   godot --path godot --fixed-fps 60 -s res://tools/canyon_shot.gd -- out_dir name@x:y[/hour],... [px wide]
## x:y is the tile you stand on.
var g
var out := ""
var todo: Array = []
var frame := 0
var from := 0
var cur := ""
var sc

func _initialize():
	var a := OS.get_cmdline_user_args()
	out = a[0]
	todo = Array(a[1].split(","))
	var px := int(a[2]) if a.size() > 2 else 1600
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(px, px * 9 / 16)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	g = main if main.get("S") != null else main.get_child(0)

func _begin():
	if g.ui.front != null:
		g.ui.front.visible = false
	g.ui.menu = false
	g.S = g.new_state(true)
	g.rebuild_all()
	for sl in ["torso", "legs", "helmet"]:
		g.personal.look()[sl] = "marine"
	g.personal.st().guns = [{"key": "rifle", "r": 0}, {"key": "pistol", "r": 0}]
	g.personal.st().gun = 0
	var hour := float(cur.get_slice("/", 1)) if cur.contains("/") else 11.0
	g.S.play_time = fposmod(hour - g.routines.FIRST, 24.0) * g.routines.HOUR
	g.S.current = g.sites.planet_of(g.sites.site("kettle"))
	g.sites.enter("kettle", 0, {})

func _process(_dt: float) -> bool:
	frame += 1
	if frame < 40:
		return false
	if cur == "":
		if todo.is_empty():
			return true
		cur = todo.pop_front()
		sc = null
		_begin()
		from = frame
		return false
	var k := frame - from
	if sc != null and k == 100:
		for c in g.ui.find_children("*", "Button", true, false):
			if c.is_visible_in_tree() and c.text == "Got it":
				c.pressed.emit()
	if g.scenes.in_mode() and sc == null and g.sites.scene() != null and k > 5:
		sc = g.sites.scene()
		from = frame - 6                   # the loading picture took as long as it took
		k = 6
		sc.pfly = null
		sc._dev_storm = 0.0
		var q := cur.get_slice("@", 1).get_slice("/", 0).split(":")
		sc.player.p = Vector2(float(q[0]), float(q[1])) * 24.0
		sc.cam = sc.player.p
	RenderingServer.render_loop_enabled = sc != null and k > 190      # needs --fixed-fps; take it out if the game gets GPU particles
	if k == 188 and g.ui.get("notes") != null:
		g.ui.notes.visible = false
	if k > 200 and sc != null:
		root.get_texture().get_image().save_png("%s/%s.png" % [out, cur.get_slice("@", 0)])
		cur = ""
		RenderingServer.render_loop_enabled = false
		if g.scenes.in_mode():
			g.scenes._unmount()
	return false
