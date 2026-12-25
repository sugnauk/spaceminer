extends SceneTree
## Dev tool: Act 3 of the story (tools/content_act3.py): the closed lanes, the
## night before, the last battle, the heart on foot and both endings.
##   xvfb-run -s "-screen 0 1600x900x24" godot --path godot -s res://tools/act3_shot.gd -- out_dir view [view ...]
## views: lanes[:n] (n spires already broken), eve:<floor>:<x>:<y>, ask:<stop>,
## plan, battle, door, room:<x>:<y>[:cuts=n][:boss=stage][:out=0|1][:t=s]
## [:zoom=0.5] (x, y in deck tiles), choice, home[:s], lure[:s] (s seconds into
## that ending), quarter[:<flag>].
## CHAIN=patient_light shows the war against the Concord: the endings are then
## carry[:s] and beacon[:s], the room is the vault, boss=1..3 her three phases
## [:mv=<move>[+<move>]][:mt=s into the last], and room:...:read=<page> the file.
## CHAIN=first_hands shows the war against the Clans: chains[:s] and moot[:s], the
## dry dock, boss=1..3 Kell's phases, read=<page> the wheel. eve is Old Thunder.
## God mode is on.
var game: Node
var frame := 0
var out := "/tmp/act3"
var views: Array = []
var at := -1
var wait := 0
var layer: CanvasLayer = null
var K := "sixth_ship"
var foe := "vharr"
var ally := "concord"

func _initialize():
	var a := OS.get_cmdline_user_args()
	out = a[0]
	if OS.get_environment("CHAIN") == "patient_light":
		K = "patient_light"
		foe = "concord"
		ally = "vharr"
	elif OS.get_environment("CHAIN") == "first_hands":
		K = "first_hands"
		foe = "rust"
		ally = "vharr"
	views = Array(a.slice(1))
	DirAccess.make_dir_recursive_absolute(out)
	var small := OS.get_environment("SHOT_W")
	root.size = Vector2i(1600, 900) if small == "" else Vector2i(int(small), int(small) * 9 / 16)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _fresh(g):
	if layer != null:
		layer.queue_free()
		layer = null
		g.visible = true
		g.set_process(true)
	if g.scenes.in_mode():
		g.scenes.exit({})
	if g.exchange.node != null:
		g.exchange._unmount()
	g.ui.modal.hide()
	g.S = g.new_state(true)
	g.S.unlocked = g.db.planets.size()
	for h in [3, 6]:
		if not g.S.hull_owned.has(h):
			g.S.hull_owned.append(h)
	g.S.hull = 3
	g.rebuild_all()
	g.ship.compute()
	for f in {"vharr": ["concord", "rust"], "concord": ["vharr", "rust"], "rust": ["vharr", "concord"]}[foe]:
		g.factions.change(f, 45.0, "shot")
	if foe != "vharr":
		g.orgs.change("lantern", 200.0, "shot")
	g.settings[g.devmode.KEY] = true
	g.settings[g.devmode.GOD] = true
	for k in ["dead_air", "the_hunt"]:
		g.story.rec(k).opened = true
		g.story.rec(k).closed = true

func _num(v: PackedStringArray, i: int, d: float) -> float:
	return float(v[i]) if v.size() > i else d

func _start(g, v: PackedStringArray) -> int:
	_fresh(g)
	var w = g.wfinale
	match v[0]:
		"lanes":
			w.dev_start(K, "lanes")
			if g.S.contracts.active.is_empty():
				print("NO JOB ", g.S.contracts.offers.map(func(x): return [x.get("story", ""), g.jobs.lock_text(x)]), g.story.rec(K), g.story.held(K), g.war.foe())
				return 1
			var o: Dictionary = g.S.contracts.active[0]
			g.S.player = g.muster.site(o) + Vector2(0, 330)
			g.jobs.step(int(o.planet), g.S.player, 0.1)
			for i in range(int(_num(v, 1, 0))):
				g.combat.destroy(int(o.planet), g.muster.spire(o, i))
				g.jobs.step(int(o.planet), g.S.player, 0.1)
				g.S.player = g.muster.spot(o, i) * 0.6 + g.muster.site(o) * 0.4
			return 25
		"eve":
			w.dev_start(K, "eve")
			var host := "ship:" + (ally if foe != "rust" else foe)
			var m: Dictionary = g.mothers.by_id(host)
			var o: Dictionary = g.mothers.dock_opts(host)
			o["wi"] = int(m.wi)
			g.exchange._swap(g.exchange.MOTHER, o)
			var room = g.exchange.node
			room.enter_floor(int(v[1]))
			room.player.p = room.at(int(v[1]), float(v[2]), float(v[3]))
			room.cam = room.player.p
			return 50
		"ask", "plan":
			w.dev_start(K, "eve")
			if v[0] == "ask":
				g.story.rec(K).stop = v[1]
			else:
				g.S.contracts.active.clear()
				g.story.rec(K).step = 2
				g.story.rec(K).ask = 1
			g.choice.open(g.story.pending(K))
			return 40
		"battle", "door", "home", "lure", "carry", "beacon", "chains", "moot":
			w.dev_start(K, v[0])
			var e: Dictionary = g.battle.cur
			if v[0] == "battle":
				g.S.player = g.msiege.place(e, foe) + Vector2(300, 650)
			if v[0] in ["home", "lure", "carry", "beacon", "chains", "moot"]:
				for i in range(int(_num(v, 1, 0.0) * 10.0)):
					g.gevents.step(0.1)
					g.combat.step_world(int(e.wi), 0.1, true)
				g.S.player = (e.end.p as Vector2) + Vector2(180, 200)
			g.comms.clear()
			return 14
		"room", "choice":
			# on its own, with space standing still behind it
			w.dev_start(K, "door")
			var sc = load("res://src/stations/%s.gd" % {"vharr": "heart_raid", "concord": "vault_raid", "rust": "dock_raid"}[foe]).new()
			layer = CanvasLayer.new()
			layer.layer = 40
			root.add_child(layer)
			layer.add_child(sc)
			sc.setup(g, {"mission": w.mission(g.battle.cur)})
			g.visible = false
			g.set_process(false)
			if foe == "vharr":
				_room(sc, v)
			else:
				_vault(sc, v)
			layer.set_meta("room", sc)
			return 14
		"quarter":
			g.story.st().flags[v[1] if v.size() > 1 else "song_home"] = true
			var wi: int = g.db.capital_planet(g.story._si("crossroads"))
			g.S.current = wi
			g.exchange._swap(g.exchange.QUARTER, {"wi": wi})
			var room = g.exchange.node
			room.player.p = room.at(room.fl, 27.4, 28.0)
			room.cam = room.player.p
			return 60
	return 60

func _room(sc, v: PackedStringArray):
	for e in sc.enemies:
		e.shocked = 0.0
	var o := {}
	for x in v.slice(1):
		if "=" in x:
			o[x.get_slice("=", 0)] = float(x.get_slice("=", 1))
	for i in range(int(o.get("cuts", 2 if o.has("boss") or v[0] == "choice" else 0))):
		sc._finish(sc.goals[i])
	if v.size() > 2 and not "=" in v[1]:
		sc.player.p = sc.at_deck(Vector2(float(v[1]), float(v[2])))
	if o.has("boss"):
		sc._boss()
		for i in range(int(o.boss) - 1):
			sc._stage(sc.stage + 1)
			sc.calm = 0.0
	if v[0] == "choice" or o.has("out"):
		sc.player.p = sc.at_deck(Vector2(31.0, 23.0))
		sc._boss()
		sc._beaten()
		sc._finish(sc.goals[2])
		sc.wait = 0.05
		if o.has("out"):
			sc.g.wfinale.ask(K, sc)
			sc.g.story.choose(K, int(o.out))
			if v.size() > 2 and not "=" in v[1]:
				sc.player.p = sc.at_deck(Vector2(float(v[1]), float(v[2])))
	for i in range(int(o.get("t", 0.0) * 20.0)):
		sc._process(0.05)
	sc.cam = sc.player.p
	if o.has("zoom"):
		sc.set_meta("zoom", float(o.zoom))

## The vault: where you stand, what is open, and what the Admiral is doing.
func _vault(sc, v: PackedStringArray):
	var o := {}
	for x in v.slice(1):
		if "=" in x:
			o[x.get_slice("=", 0)] = x.get_slice("=", 1)
	var deep: bool = o.has("boss") or o.has("read") or o.has("out") or v[0] == "choice"
	for i in range(int(o.get("cuts", "2" if deep else "0"))):
		sc._finish(sc.goals[i])
	var here: Vector2 = sc.at_deck(Vector2(float(v[1]), float(v[2]))) if v.size() > 2 and not "=" in v[1] else sc.at_deck(Vector2(19.0, 30.0))
	sc.player.p = here
	if deep:
		for e in sc.enemies:
			e.dead = not sc.duel.owns(e)
		sc._boss()
		sc.duel.begin("fight")
	var d = sc.duel
	if o.has("boss"):
		d.phase = int(o.boss) - 1
		d.b.turned(d.phase)
		d.new_aims()
		if o.has("mv"):
			d.rest = 99.0
			d.at = d.box.get_center() + Vector2(0, -50)
			var ms := str(o.mv).split("+")               # one after another; mt is for the last
			for m in ms:
				d._begin(m)
				for i in range(int((float(o.get("mt", "0.5")) if m == ms[-1] else float(d.b.MOVES[m].t) - 0.05) * 60.0)):
					sc.player.p = here
					sc.player.hp = 150.0
					sc._process(1.0 / 60.0)
	elif deep and foe == "rust":
		sc._beaten()
		sc._finish(sc.goals[2])
		sc.player.p = sc.helm_at()
		for i in range(int(o.get("read", "4"))):
			sc.read_t = 0.0
			sc._helm(0.01)
		sc.wait = 0.05
		if o.has("out"):
			sc.g.wfinale.ask(K, sc)
			sc.g.story.choose(K, int(o.out))
	elif deep:
		sc._beaten()
		for i in range(int(o.get("read", "3")) + 1):
			sc.read_t = 0.0
			if sc.read_i < 3 or not o.has("read"):
				sc._read(0.01)
		if not o.has("read"):
			sc._read(9.0)
			sc.wait = 0.05
		if o.has("out"):
			sc.g.wfinale.ask(K, sc)
			sc.g.story.choose(K, int(o.out))
	for i in range(int(float(o.get("t", "0.0" if o.has("mv") else "0.4")) * 30.0)):
		sc._process(1.0 / 30.0)
	sc.player.p = here
	sc.cam = here
	if o.has("zoom"):
		sc.set_meta("zoom", float(o.zoom))

func _process(_dt: float) -> bool:
	frame += 1
	var g = game
	if frame < 40:
		RenderingServer.render_loop_enabled = false
		if frame == 30:
			if g.ui.get("front") != null and g.ui.front != null:
				g.ui.front.visible = false
			g.ui.menu = false
		return false
	var sc = layer.get_meta("room") if layer != null else null
	if sc != null and sc.has_meta("zoom"):
		sc.overview = float(sc.get_meta("zoom"))
	if g.comms.get("queue") != null and not g.comms.queue.is_empty() and str(views[maxi(at, 0)]).begins_with("room"):
		g.comms.queue.clear()
	if g.rewards.card != null:
		g.rewards.card.hide()
	wait -= 1
	RenderingServer.render_loop_enabled = wait < 4      # only what is kept is drawn
	if wait > 0:
		return false
	if at >= 0:
		root.get_texture().get_image().save_png("%s/%s.png" % [out, str(views[at]).replace(":", "_").replace("=", "")])
	at += 1
	if at >= views.size():
		OS.kill(OS.get_process_id())
		return true
	print("VIEW ", views[at])
	wait = _start(g, str(views[at]).split(":"))
	return false
