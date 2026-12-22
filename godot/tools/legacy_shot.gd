extends SceneTree
## Dev tool: what your deeds leave behind (galaxy/legacy.gd), several views in one run.
##   xvfb-run godot --path godot -s res://tools/legacy_shot.gd -- out_dir view [view ...]
## fight (a small fight's wrecks), battle (a battlefield, days old), fresh (still
## burning), titan (with a dead titan), wide (battlefield zoomed out), wing (a
## friendly wing jumps in beside you), relief (a third fleet joins a battle),
## bench (frame times with and without a battlefield in view), station:SYSTEM
## (people talking about you there), city:SITE_KEY. A station or a city goes last.

const WAIT := {"wing": 30, "relief": 27, "bench": 80}

var game: Node
var frame := 0
var out := "/tmp/legacy"
var views: Array = []
var n := 0
var t0 := 0
var room = null

func _initialize():
	var a := OS.get_cmdline_user_args()
	out = a[0]
	views = Array(a.slice(1))
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1600, 900) if not str(views[0]).contains(":") else Vector2i(320, 180)      # docking is slow to draw
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func fresh_game():
	var g = game
	if g.ui.get("front") != null and g.ui.front != null:
		g.ui.front.visible = false
	g.ui.menu = false
	g.S = g.new_state(true)
	g.rebuild_all()
	g.battle.cur = {}
	g.S.velocity = Vector2.ZERO
	g.S.fuel = 1e6
	g.S.facing = -0.6

func deeds(si: int):
	var L = game.legacy
	L.deed("titan", si, "concord", "vharr", 6)
	L.deed("battle", si, "concord", "vharr", 6)
	L.deed("convoy", si, "concord", "rust")
	L.deed("work", si, "concord", "", 7)

func stage(v: String):
	var g = game
	var L = g.legacy
	fresh_game()
	g.ui.visible = v in ["wing", "relief", "wide"]
	g.zoom = 1.0
	var at := Vector2(-2800, -600)
	match v:
		"fight":
			L.leave(0, at, "fight", "WRECKS OF YOUR FIGHT", 5, "rust")
			g.zoom = 1.5
		"battle", "fresh", "wide", "bench":
			L.leave(0, at, "battle", "BATTLE OF KEPLER", 64, "vharr", "concord")
			g.zoom = 0.45 if v == "wide" else 0.95
			if v == "wide":
				at += Vector2(0, 520)
		"titan":
			L.leave(0, at, "titan", "BATTLE OF KEPLER", 91, "vharr", "concord")
			g.zoom = 0.8
	for f in L.st().fields:
		f.t = -9000.0 if v != "fresh" else float(g.S.play_time)
	if v in ["wing", "relief"]:
		g.S.standing["rust"] = 60.0
		L.help("rust", 5)
		deeds(g.db.system_of(0))
		L.st().deeds[1].f = "rust"
	if v == "wing":
		for i in range(4):
			var s: Dictionary = g.combat.spawn(0, "vharr", ["fighter", "gunship"][i % 2], at + Vector2(330, -120 + i * 80))
			s.aggro = true
		g.S.flag_hp = g.combat.flag_max() * 0.3
	elif v == "relief":
		var si: int = g.db.system_of(0)
		var gs: Dictionary = g.galaxy.state()
		gs.owner[str(si)] = "concord"
		gs.strength[str(si)] = 100.0
		gs.known[str(si)] = 1
		gs.contested[str(si)] = {"att": "vharr", "def": "concord", "s": 120.0, "from": si, "t": 0.0}
		var e: Dictionary = g.gevents.open(si)
		g.gevents.join(int(e.id), "concord")
		g.zoom = 0.5
		at = e.p + Vector2(500, 60)
	g.S.player = at + (Vector2(40, 60) if v != "relief" else Vector2.ZERO)
	g.zoom_target = g.zoom
	g.camera.position = g.S.player

func snap(name: String):
	root.get_texture().get_image().save_png("%s/%s.png" % [out, name])

func done() -> bool:
	n = 0
	views.pop_front()
	if views.is_empty():
		OS.kill(OS.get_process_id())
		return true
	return false

func _process(_dt: float) -> bool:
	var g = game
	if g.loading != null and is_instance_valid(g.loading):
		return false
	frame += 1
	if frame < 30:
		return false
	var v: String = views[0]
	n += 1
	if v.contains(":"):
		return on_foot(v)
	if n == 1:
		stage(v)
		return false
	if v == "relief" and n == 20:
		var e: Dictionary = g.battle.cur
		if not e.is_empty():
			g.diplomacy.rel("rust", "concord").state = "peace"
			g.battle.set_strength(e, "concord", float(e.bt.s0.concord) * 0.45)
			g.legacy.step(1.0)
	if v == "bench":
		if n == 30:
			t0 = Time.get_ticks_usec()
		elif n == 54:
			print("with a battlefield %.1f ms a frame" % ((Time.get_ticks_usec() - t0) / 24000.0))
			g.legacy.st().fields.clear()
		elif n == 56:
			t0 = Time.get_ticks_usec()
	if n < int(WAIT.get(v, 16)):
		return false
	if v == "bench":
		print("without %.1f ms a frame" % ((Time.get_ticks_usec() - t0) / 24000.0))
	snap(v)
	return done()

func on_foot(v: String) -> bool:
	var g = game
	var key := v.get_slice(":", 1)
	var city := v.begins_with("city")
	if n == 1:
		fresh_game()
		g.ui.visible = false
		if city:
			var st: Dictionary = g.landing.st()
			st.site = key
			st.pad = g.landing.assign_pad(key)
			st.body = str(g.landing.site(key).body)
			g.landing.resumed = true
			g.sites.enter(key, int(st.pad), {"district": "market"})
		else:
			var wi: int = g.db.capital_planet(g.db.system_by_key(key))
			g.S.current = wi
			for q in g.exchange.ports(wi):
				if str(q.kind) == "exchange":
					g.S.player = q.entry
					g.exchange.dock(q)
					break
		return false
	if g.scenes.busy() or g.exchange.busy():
		return false
	if room == null:
		room = g.scenes.mode_node if city else g.exchange.node
		if room != null and not city and not room.has_method("open_modal"):
			g.exchange.to_concourse()
			room = null
		if room == null:
			return false
		n = 100
		var home: int = room.talk.si
		deeds(home)
		return false
	var people: Array = room.npcs if city else room.crowd.floors[room.fl]
	if n == 105:
		root.size = Vector2i(1600, 900)
		var best: Dictionary = people[0]
		var most := -1
		for a in people:
			var k: int = people.filter(func(b): return (b.p as Vector2).distance_to(a.p) < 110.0).size() + (6 if a.get("talk") != null else 0)
			if k > most and not room.blocked(a.p + Vector2(0, 34), 7.0):
				most = k
				best = a
		room.player.p = best.p + Vector2(0, 34)
		room.cam = room.player.p
		room.talk.pool_t = 0.0
		room.talk.wait = 0.0
	if n > 106 and room.talk.cur.is_empty():
		room.talk.wait = 0.0
	if n > 112 and not room.talk.cur.is_empty() and float(room.talk.cur.t) > 0.4:
		snap(v.replace(":", "_"))
		return done()
	if n > 400:
		print("nobody said anything")
		return done()
	return false
