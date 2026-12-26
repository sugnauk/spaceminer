extends SceneTree
## Dev tool: what the crew of a cave hideout, a bunker, a deserted station or a
## company's floors are at (src/stations/site_life.gd, site_shift.gd), several stills in one run. Run under xvfb-run:
##   godot --path godot --fixed-fps 60 -s res://tools/life_shot.gd -- out_dir <type> <seed> <late|supper|idle> <tier> spot [spot ...]
## type: bounty, hostage (caves), raid (bunker), clear, rescue, escort (deserted
## stations), core, vault, assassin, rob (companies). Spots: map, table, bed, sofa,
## staff, hands (one of them with their hands up), fire, cards, cots,
## talk, mend, kennel, digging, dog, held, siren, lights (the breaker pulled, at
## the fire), beg. The panels are hidden (hud to keep them).
var game: Node
var frame := 0
var a: PackedStringArray
var spots: Array = []
var at := -1
var wait := 0
var hud := false

func _initialize():
	a = OS.get_cmdline_user_args()
	spots = Array(a.slice(5))
	hud = "hud" in spots
	spots.erase("hud")
	root.size = Vector2i(1600, 900)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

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
		var m: Dictionary = g.ground.make_offer(false)
		m.merge({"type": a[1], "foe": g.ground.TYPES[a[1]].foes[0] if a[1] != "hostage" else "rust", "tier": int(a[4]), "seed": int(a[2]), "watch": a[3], "wi": int(g.S.current), "wild": -1}, true)
		if a[1] == "rob":
			m.theme = "facility"
		for k in ["mtwist", "run", "named", "dil"]:
			m.erase(k)
		g.ground.st().active = m
		g.ground.board()
	var s = g.scenes.mode_node
	if s != null and s.get("life") != null:
		s.life.blind = true
		for e in s.enemies:
			if str(e.role) == "turret":
				e.dead = true            # (a gun nest that sees you wakes the rest)
	if frame < 160 or s == null or s.get("life") == null:
		if frame > 400:
			print("nobody lives here")
			quit()
		return false
	s.player.hp = 999.0
	if wait > 0:
		wait -= 1
		if wait == 5:
			RenderingServer.render_loop_enabled = true
		if wait == 0:
			root.get_texture().get_image().save_png("%s/%s_%s_%s.png" % [a[0], a[1], a[3], spots[at]])
			RenderingServer.render_loop_enabled = false
		return false
	at += 1
	if at >= spots.size():
		OS.kill(OS.get_process_id())
		return true
	if at == 0:
		print("%d of them, %d busy, %d workers, nooks %s" % [s.alive(), s.enemies.filter(func(e): return e.has("life")).size(), s.life.workers.size(), str(s.life.nooks.map(func(n): return "%s@%d" % [n.k, n.room]))])
		g.smoke = true
		s.hud.visible = hud
	wait = 100
	s.overview = 0.0
	_stage(s, str(spots[at]))
	return false

func _by(s, p: Vector2, off := Vector2(24, 84)):
	s.player.p = s.clear_spot(p + off)
	s.aim = (p - s.player.p).normalized()
	s.cam = s.player.p

func _stage(s, k: String):
	var l = s.life
	match k:
		"map":
			s.overview = 0.32
			wait = 20
		"digging":
			if not l.workers.is_empty():
				_by(s, l.workers[0].p)
		"beg":
			var w: Dictionary = l.workers[0]
			_by(s, w.p, Vector2(30, 60))
			w.mood = "beg"
			l.on = true
		"staff", "staff2", "staff3":
			_by(s, l.workers[(int(k.right(1)) - 1 if k != "staff" else 0) % l.workers.size()].p)
		"hands":
			var w: Dictionary = l.workers[0]
			_by(s, w.p, Vector2(30, 60))
			w.mood = "beg"
			w.kneel = true
		"held":
			_by(s, s.hostages[0].p)
		"dog":
			for e in s.enemies:
				if e.has("dog"):
					_by(s, e.p)
					break
		"siren":
			_by(s, l.siren.p)
			l.siren.wail = 30.0
			l.siren.done = true
		"lights":
			l.douse(true)
			l.breaker.wait = 60.0
			_by(s, l.fire if l.fire != Vector2.INF else l.breaker.p)
		_:
			var n: Array = l.nooks.filter(func(o): return str(o.k) == k)
			if n.is_empty():
				print("no %s here" % k)
				wait = 0
			else:
				_by(s, n[0].p)
