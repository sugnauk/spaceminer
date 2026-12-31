extends SceneTree
## Dev tool: stills of sneaking on foot (src/onfoot/wits.gd, lug.gd), played out for real in the
## factory (work_plans.gd works). Run under xvfb-run:
##   godot --path godot --fixed-fps 60 -s res://tools/sneak_shot.gd -- out_dir spot [spot ...]
## Spots: notice (one of them working you out), search (they lost you), behind (a takedown to take),
## beam (lights out, a torch on you), drag, hide (beside a locker), can (thrown in the canteen, lights out), dark, body (somebody found one).
var game: Node
var frame := 0
var a: PackedStringArray
var at := -1
var wait := 0
var spot := ""
var keep := Vector2.INF
var look := 0.0

func _initialize():
	load("res://src/stations/work_plans.gd").only = "works"
	a = OS.get_cmdline_user_args()
	root.size = Vector2i(1600, 900)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _t(x: float, y: float) -> Vector2:
	return Vector2(x, y) * 24.0

func _process(_dt: float) -> bool:
	frame += 1
	var g = game
	if frame == 20:
		RenderingServer.render_loop_enabled = false      # needs --fixed-fps
		if g.ui.get("front") != null:
			g.ui.front.visible = false
		g.ui.menu = false
		g.S = g.new_state(true)
		g.rebuild_all()
		g.settings[g.devmode.KEY] = true
		g.settings[g.devmode.GOD] = true
		for sl in ["helmet", "torso", "legs"]:
			g.personal.look()[sl] = "blackout"
	if frame < 60:
		return false
	var s = g.scenes.mode_node
	if wait <= 0:
		at += 1
		if at + 1 >= a.size():
			OS.kill(OS.get_process_id())
			return true
		spot = str(a[at + 1])
		if g.scenes.in_mode():
			g.scenes.exit({})
		var m: Dictionary = g.ground.make_offer(false)
		m.merge({"type": "core", "foe": "guard", "tier": 3, "seed": 5, "watch": "late", "wi": int(g.S.current), "wild": -1, "theme": "facility"}, true)
		for k in ["mtwist", "run", "named", "dil"]:
			m.erase(k)
		g.ground.st().active = m
		g.ground.board()
		wait = 420
		return false
	if s == null or s.get("wits") == null or g.scenes.busy():
		return false
	wait -= 1
	g.smoke = true
	s.player.hp = 999.0
	if wait == 330:
		_stage(s)
	elif wait < 330:
		if keep != Vector2.INF:
			s.player.p = keep
		s.aim = Vector2.from_angle(look)
		_each(s)
	if wait == 4:
		RenderingServer.render_loop_enabled = true
	if wait == 0:
		root.get_texture().get_image().save_png("%s/sneak_%s.png" % [a[0], spot])
		RenderingServer.render_loop_enabled = false
	return false

func _cast(s, l: Array):
	var i := 0
	for e in s.enemies:
		if s.life != null:
			s.life.leave(e)
		if i < l.size() and str(e.role) == "" and not e.boss and not e.has("dog"):
			e.merge({"p": l[i][0], "to": l[i][0], "face": l[i][1], "state": "patrol", "wait": 99.0, "base_p": l[i][0], "n": i, "room": s.room_at(l[i][0]) if s.has_method("room_at") else e.room}, true)
			i += 1
		else:
			e.dead = true
	s.enemies = s.enemies.filter(func(e): return not e.dead)

func _stage(s):
	s.t = 20.0
	s.sec = {}
	s.dark.on = false
	match spot:
		"notice":
			_cast(s, [[_t(31, 43.6), 0.1], [_t(29.6, 45.6), PI]])
			keep = _t(37.4, 43.8)
			look = PI
		"search":
			_cast(s, [[_t(31, 43.6), 0.1], [_t(33, 45.8), 0.0], [_t(29.4, 42.6), 0.0]])
			keep = _t(37.6, 46.6)
			look = PI
			for e in s.enemies:
				e.state = "fight"
				e.wit = "fight"
			s.wits.last = _t(33.6, 43.4)
			s.wits.last_t = s.t
		"behind":
			_cast(s, [[_t(33, 43.6), 0.1]])
			keep = _t(31.5, 43.6)
			look = 0.0
		"drag", "hide":
			_cast(s, [[_t(33.4, 43.2), 0.1], [_t(38, 46.4), 0.2]])
			keep = _t(32.2, 43.2)
			s.player.p = keep
			look = 0.0
			s.lug.grab()
			s.drops.clear()
			s.lug.body = s.wits.bodies[0]
		"can", "dark":
			_cast(s, [[_t(53.4, 43.8), 0.2], [_t(55, 46.9), -0.6], [_t(50.4, 43.2), 1.2]])
			keep = _t(48.2, 47.4)
			look = -0.2
			s.life.douse(true)
		"beam":
			_cast(s, [[_t(55.2, 46.6), PI], [_t(50.6, 43.0), 0.5]])
			keep = _t(49.0, 47.2)
			look = 0.0
			s.life.douse(true)
		"body":
			_cast(s, [[_t(47.6, 8.2), 0.0], [_t(46, 7.2), 0.0], [_t(52.6, 9.0), PI], [_t(48.6, 8.9), 2.0]])
			s.hurt_enemy(s.enemies[0], 999.0, _t(46, 8.2), true)
			s.drops.clear()
			keep = _t(53.2, 5.4)
			look = PI

func _each(s):
	match spot:
		"beam":
			for e in s.enemies:
				e.notice = minf(float(e.get("notice", 0.0)), 0.43)
			s.player.moving = false
			if wait == 200:
				wait = 5
		"notice":
			for e in s.enemies:
				e.notice = minf(float(e.get("notice", 0.0)), 0.43)
			s.player.moving = false
		"search":
			if wait == 318:
				s.wits.lose()
			for e in s.enemies:
				e.notice = 0.0
			s.wits.lost_ring = 12.0
			if wait == 150:
				wait = 5
		"drag", "hide":
			if wait > 200:
				keep = _t(32.2, 43.2).lerp(_t(31.3, 42.5) if spot == "hide" else _t(30.2, 44.2), clampf((330.0 - wait) / 100.0, 0.0, 1.0))
				s.player.moving = true
				s.player.walk = float(s.player.walk) + 0.35
			for e in s.enemies:
				e.notice = 0.0
		"can":
			for e in s.enemies:
				e.notice = 0.0
			if wait == 90:
				s.throw_nade(s.player.p, _t(59.6, 44.2), true, "can")
			if wait == 40:
				wait = 5
		"dark", "body":
			for e in s.enemies:
				e.notice = 0.0
			if spot == "body" and wait == 250:
				wait = 5
