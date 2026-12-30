extends SceneTree
## Dev tool: stills of the heist on the casino (careers/casino_heist.gd). Run under xvfb-run:
##   godot --path godot --fixed-fps 30 -s res://tools/heist_shot.gd -- /tmp/out name:<way>:<x>,<y>[:open|alarm|bags] ... name:hall:<x>,<y>[:case|bags] ...
## x and y are tiles, of the staff floor or of the hall. Saves out/<name>.png.

var game: Node
var out := ""
var list: Array = []
var at := -1
var frame := 0

func _initialize():
	var a := OS.get_cmdline_user_args()
	out = a[0]
	DirAccess.make_dir_recursive_absolute(out)
	list = Array(a.slice(1))
	root.size = Vector2i(1600, 900)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func start(s: PackedStringArray):
	var g = game
	if g.ui.get("front") != null and g.ui.front != null:
		g.ui.front.visible = false
	g.ui.menu = false
	g.S = g.new_state(true)
	g.rebuild_all()
	for sl in ["torso", "legs", "helmet"]:
		g.personal.look()[sl] = "blackout"
	g.personal.st().guns = [{"key": "rifle", "r": 1}, {"key": "pistol", "r": 0}]
	g.personal.st().gun = 0
	if g.scenes.in_mode():
		g.scenes._unmount()
	if g.exchange.node != null:
		g.exchange._unmount()
	g.S.current = g.casino.space.wi()
	g.casino._row("orbit")[0] = 48000.0
	var b = g.bigjob
	var how := s[3] if s.size() > 3 else ""
	b.st().merge({"found": b.WAYS.keys(), "way": "front", "crew": ["box"], "tier": 2, "bags": 4}, true)
	if s[1] == "hall":
		b.st().stage = "hall" if how == "bags" else "case"
		if how != "bags":
			b.st().found = []
		var o: Dictionary = g.casino.space.dock_opts()
		o.wi = g.S.current
		g.exchange._swap(g.exchange.CASINO, o)
		return
	b.st().merge({"stage": "go", "way": s[1]}, true)
	g.ground.ensure_mode()
	ResourceLoader.load_threaded_request(str(g.scenes.modes.casinovault.scene))
	g.scenes._mount("casinovault", {"mission": b.contract(), "way": s[1], "back": {}})

func stage(s: PackedStringArray):
	var g = game
	var hall := s[1] == "hall"
	var n = g.exchange.node if hall else g.scenes.mode_node
	var q := s[2].split(",")
	var p: Vector2 = n.at(0, float(q[0]), float(q[1])) if hall else Vector2(float(q[0]), float(q[1])) * 24.0
	n.player.p = p
	n.cam = p
	if OS.get_environment("CLEAN") != "":          # the place alone, without the screen's own things
		for l in root.find_children("*", "CanvasLayer", true, false):
			l.visible = l.is_ancestor_of(n)
		for k in ["hud", "suit", "panel", "talk"]:
			var q2 = n.get(k)
			if q2 is CanvasItem or q2 is CanvasLayer:
				q2.visible = false
	if hall:
		return
	var how := s[3] if s.size() > 3 else ""
	if how in ["open", "bags"]:
		n._finish(n.goals[0])
	if how == "bags":
		n._finish(n.goals[2])
		n._finish(n.goals[5])
	if how == "alarm":
		n.raise_alarm()

func _process(_dt: float) -> bool:
	frame += 1
	# only the frames before a picture are drawn: needs --fixed-fps, and no GPU particles in view
	RenderingServer.render_loop_enabled = at >= 0 and frame > 47
	if at < 0:
		if frame == 60:
			at = 0
			start(list[0].split(":"))
			frame = 0
		return false
	if frame == 25:
		stage(list[at].split(":"))
	if frame < 55:
		return false
	root.get_texture().get_image().save_png("%s/%s.png" % [out, list[at].get_slice(":", 0)])
	at += 1
	if at >= list.size():
		OS.kill(OS.get_process_id())
		return true
	start(list[at].split(":"))
	frame = 0
	return false
