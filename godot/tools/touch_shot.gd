extends SceneTree
## Dev tool: the touch controls (ui/touch.gd) as a phone shows them, in the
## running game. Run under xvfb-run:
##   godot --path godot -s res://tools/touch_shot.gd -- out_dir view ... [hull=talon] [size=1664x838]
## views: space (mining, nobody near), dock (something to use), fight, hall (a
## station), boarding (a gunfight on foot).

const LAST := {"space": 60, "dock": 60, "fight": 70, "hall": 90, "boarding": 120}

var game: Node
var frame := 0
var n := 0
var tries := 0
var out := "/tmp/touch"
var views: Array = []
var hull := "talon"
var size := Vector2i(1664, 838)     # an iPhone Pro Max on its side, two pixels a point

func _initialize():
	for a in OS.get_cmdline_user_args():
		if a.begins_with("hull="):
			hull = a.substr(5)
		elif a.begins_with("size="):
			size = Vector2i(int(a.substr(5).get_slice("x", 0)), int(a.get_slice("x", 1)))
		elif "/" in a:
			out = a
		else:
			views.append(a)
	DirAccess.make_dir_recursive_absolute(out)
	root.size = size
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _process(_dt: float) -> bool:
	var g = game
	if g.loading != null and is_instance_valid(g.loading):
		return false
	frame += 1
	RenderingServer.render_loop_enabled = frame > 50 and n >= LAST.get(views[0], 60) - 2      # only the picture is drawn
	if frame == 40:
		if g.ui.get("front") != null and g.ui.front != null:
			g.ui.front.visible = false
		g.ui.menu = false
		root.size = size
		g.set_touch(true)
	if frame < 50:
		return false
	var v: String = views[0]
	if n == 0:
		print("view ", v)
		_stage(v)
	n += 1
	if n % 10 == 0:
		print("n ", n, " at ", Time.get_ticks_msec() / 1000)
	_keep(v)
	if g.get("rewards") != null and g.rewards.card != null and g.rewards.card.visible:
		g.rewards.close_card()
	if v in ["hall", "boarding"] and (g.scenes.busy() or g.exchange.busy()):
		n = mini(n, 38)
	if n < LAST.get(v, 60):
		return false
	root.get_texture().get_image().save_png("%s/%s.png" % [out, v])
	g.bot_fire = false
	n = 0
	views.pop_front()
	if views.is_empty():
		OS.kill(OS.get_process_id())
		return true
	return false

func _fresh():
	var g = game
	g.S = g.new_state(true)
	for i in range(g.db.data.HULLS.size()):
		if str(g.db.hull(i).key) == hull:
			g.S.hull_owned.append(i)
			g.S.hull_id = i
	g.rebuild_all()
	g.S.fuel = 1e6
	g.S.velocity = Vector2.ZERO

func _stage(v: String):
	var g = game
	if g.exchange.inside():
		g.exchange.undock()
	_fresh()
	var wi := int(g.S.current)
	match v:
		"space":
			var best := INF
			var at: Vector2 = g.S.player
			for r in g.S.worlds[wi].rocks:
				var d: float = (r.p as Vector2).distance_to(g.S.player)
				if d < best:
					best = d
					at = r.p
			g.S.player = at + Vector2(-90, 50)
		"dock":
			for q in g.exchange.ports(wi):
				if str(q.kind) == "exchange":
					g.S.player = q.entry
		"fight":
			g.S.player = Vector2(-2600, 2200)
			var i := 0
			for c in ["fighter", "fighter", "interceptor", "gunship"]:
				var s: Dictionary = g.combat.spawn(wi, "vharr", c, g.S.player + Vector2.from_angle(TAU * i / 4.0 + 0.4) * (230.0 + 30.0 * i))
				s.aggro = true
				i += 1
		"hall":
			for q in g.exchange.ports(wi):
				if str(q.kind) == "exchange":
					g.S.player = q.entry
					g.exchange.dock(q)
					break
		"boarding":
			g.settings[g.devmode.KEY] = true
			g.settings[g.devmode.GOD] = true
			var gr = g.ground
			seed(11)
			if gr.get("rng") != null:
				gr.rng.seed = 11
			var m: Dictionary = gr.make_offer(false)
			m.type = "clear"
			m.foe = "guard"
			m.tier = 3
			m.seed = 4242
			m.wi = wi
			gr.st().active = m
			gr.board()

func _keep(v: String):
	var g = game
	match v:
		"space":
			g.zoom = 1.3
			g.zoom_target = 1.3
		"fight":
			g.zoom = 1.0
			g.zoom_target = 1.0
			g.S.flag_hp = g.combat.flag_max()
			g.S.energy = 1e4
			g.bot_fire = true
			if n == 50:
				g.abilities.use(0)
			var df = g.dogfight
			var t: Dictionary = g.combat.find(g.S.worlds[int(g.S.current)], int(df.target_id))
			if not t.is_empty():
				df.face_at = df.pip(t)
				g.S.facing = (df.pip(t) - g.S.player).angle()
		"hall":
			if g.exchange.node == null or not g.exchange.node.has_method("open_modal"):
				if n % 10 == 5 and not g.exchange.busy():
					print("concourse ", g.exchange.to_concourse())
				tries += 1
				if tries < 900:
					n = mini(n, 38)
		"boarding":
			var room = g.scenes.mode_node
			if room == null or n < 30:
				return
			for en in room.enemies:
				en.stagger = 1.0
				en.hp = 99999.0
			if n == 40:
				g.personal.st().guns = [{"key": "rifle", "r": 0}, {"key": "pistol", "r": 0}]
				g.personal.st().gun = 0
				room.swapped()
				room.player.p = room.enemies[0].p + Vector2(-120, 30)
				room.player.ammo = 17
