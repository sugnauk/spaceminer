extends SceneTree
## Dev tool: stills of what each drug does to you on foot (onfoot/highs.gd).
##   xvfb-run -a godot --path godot --fixed-fps 60 -s res://tools/high_shot.gd -- out_dir what [what ...]
## what: sober, starsalt, driftmoss, burnrush, spawnglass, cindrite, or one of
## them with :down for the crash (burnrush:down) or :hit for the rush as it lands.
const HOLD := 70
var game: Node
var frame := 0
var at := -1
var since := 0
var out := ""
var what: Array = []
var s = null
var start := Vector2.ZERO
var foes: Array = []

func _initialize():
	var a := OS.get_cmdline_user_args()
	out = a[0]
	what = a.slice(1)
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1600, 900)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _board():
	var g = game
	if g.ui.get("front") != null and g.ui.front != null:
		g.ui.front.visible = false
	g.ui.menu = false
	g.S = g.new_state(true)
	g.rebuild_all()
	g.settings[g.devmode.KEY] = true
	g.settings[g.devmode.GOD] = true
	for sl in ["torso", "legs", "helmet"]:
		g.personal.look()[sl] = "marine"
	g.personal.look()["pack"] = ""
	g.personal.st().guns = [{"key": "rifle", "r": 1}]
	g.personal.st().gun = 0
	var m: Dictionary = g.ground.make_offer(false)
	m.merge({"type": "clear", "foe": "bandit", "tier": 3, "seed": 4242, "wi": int(g.S.current)}, true)
	g.ground.st().active = m
	g.ground.board()

func _next() -> bool:
	at += 1
	since = 0
	if at >= what.size():
		OS.kill(OS.get_process_id())
		return true
	var g = game
	g.boosts.clear()
	g.highs.st().habit = {}
	g.highs.depth = 0.0
	g.highs.rate = 1.0
	s.bullets.clear()
	var k := str(what[at]).get_slice(":", 0)
	if k == "sober":
		return false
	g.boosts.add(k, 1)
	g.highs.take_now(k)
	return false

func _process(_dt: float) -> bool:
	var g = game
	if g.loading != null and is_instance_valid(g.loading):
		return false
	frame += 1
	if frame < 20 or g.scenes.busy():
		return false
	if frame == 20:
		_board()
		return false
	if not g.scenes.in_mode() or g.scenes.mode_node == null:
		return false
	if s == null:
		s = g.scenes.mode_node
		start = s.player.p
		foes = s.enemies.filter(func(e): return not str(e.role) in ["drone", "turret"]).slice(0, 6)
		# two in the room with you, the rest next door
		for e in s.enemies:
			if not e in foes:
				e.p = Vector2(-900, -900)
	if at < 0:
		return _next()
	since += 1
	var hold := 24 if str(what[at]).ends_with(":hit") else HOLD
	RenderingServer.render_loop_enabled = since < 3 or since >= hold - 5
	var down := str(what[at]).ends_with(":down")
	if down and since == 5:
		g.boosts.left = 0.01
	s.player.p = start
	var n := 0
	var spots := [Vector2(78, -34), Vector2(96, 30), Vector2(190, -60), Vector2(30, -150), Vector2(-175, 20), Vector2(-120, -140)]
	for e in foes:
		e.p = start + spots[n]
		e.face = (start - e.p).angle()
		e.hp = 900.0
		e.stagger = 1.0
		n += 1
	s.cam = start + Vector2(20, -20)
	if since > 20 and since % 9 == 0 and not foes.is_empty():
		s.player.ammo = 20
		s.shoot_at(foes[(since / 9) % 2].p)
	if since < hold:
		return false
	root.get_texture().get_image().save_png("%s/high_%s.png" % [out, str(what[at]).replace(":", "_")])
	return _next()
