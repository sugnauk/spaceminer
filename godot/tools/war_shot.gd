extends SceneTree
## Dev tool: Act 2 of the story (tools/content_act2.py), the war room contracts
## (careers/war_jobs.gd) and the war bases from inside (warbase_raid.gd).
##   xvfb-run godot --path godot -s res://tools/war_shot.gd -- out_dir view [view ...]
## views: barge, run (raiders on the shells), scan, trail, hatch,
## pack (the hunters at Crossroads), table (the war room's contracts),
## raid:<fac>:<sabotage|listen>:<x>:<y>[:alarm][:zoom=0.5] (x, y in deck tiles),
## round:<step>:<floor>:<x>:<y> (the people aboard in mission <step>),
## ask:<step>, stop:<step>:<key>, end, app (the war on the Contracts app).
## God mode is on.
var game: Node
var frame := 0
var out := "/tmp/war"
var views: Array = []
var at := -1
var wait := 0
var posed := true
const HUNT := "the_hunt"

func _initialize():
	var a := OS.get_cmdline_user_args()
	out = a[0]
	views = Array(a.slice(1))
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1600, 900)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _fresh(g):
	if g.scenes.in_mode():
		g.scenes.exit({})
	if g.exchange.node != null:
		g.exchange._unmount()
	g.ui.close_all() if g.ui.has_method("close_all") else null
	g.S = g.new_state(true)
	g.S.unlocked = 5
	for h in [3, 6]:
		g.S.hull_owned.append(h)
	g.S.hull = 3
	g.rebuild_all()
	g.ship.compute()
	g.settings[g.devmode.KEY] = true
	g.settings[g.devmode.GOD] = true
	g.story.rec("dead_air").closed = true

func _go(g, wi: int, p: Vector2):
	g.rocks.ensure(wi)
	g.S.current = wi
	g.S.player = p
	g.S.velocity = Vector2.ZERO
	g.rebuild_all()

func _step_job(g, step: int) -> Dictionary:
	var r: Dictionary = g.story.rec(HUNT)
	r.opened = true
	r.step = step
	g.story.sync()
	for x in g.S.contracts.offers:
		if str(x.get("story", "")) == HUNT:
			g.economy.accept(int(x.id))
			return x
	print("NO OFFER ", step)
	return {}

func _contract(g, kind: String) -> Dictionary:
	var o: Dictionary = g.wjobs.make("concord", kind)
	g.S.contracts.offers.append(o)
	g.economy.accept(int(o.id))
	return o

func _aboard(g, id: String):
	var m: Dictionary = g.mothers.by_id(id)
	g.S.current = int(m.wi)
	var o: Dictionary = g.mothers.dock_opts(id)
	o["wi"] = int(m.wi)
	g.exchange._swap(g.exchange.MOTHER, o)

func _start(g, v: PackedStringArray) -> int:
	_fresh(g)
	match v[0]:
		"barge", "run":
			var o := _contract(g, "supply")
			_go(g, int(o.planet), g.wjobs.site(o) + Vector2(70, 40))
			if v[0] == "run":
				o.loaded = true
				o.run = 3000.0
				g.S.player = g.wjobs.mouth(o) + Vector2(900, 200)
		"scan", "trail":
			var o := _contract(g, "scout")
			var q: Dictionary = g.mothers.by_id(str(o.quarry))
			var c: Dictionary = o.cands.filter(func(x): return (int(x.si) == int(q.si)) == (v[0] == "scan"))[0]
			var wi: int = g.universe.station_planet(int(c.si))
			_go(g, wi, g.mothers.pos(wi, "ship") + Vector2(0, 750 if v[0] == "scan" else 160))
		"hatch":
			var o := _contract(g, "warbase")
			_go(g, int(o.planet), g.wjobs.hatch(int(o.planet)) + Vector2(-190, 70))
		"pack":
			var o := _step_job(g, 4)
			_go(g, int(o.planet), (o.site as Vector2) + Vector2(400, 200))
		"table":
			_aboard(g, "ship:concord")
			var room = g.exchange.node
			room.open_modal(load("res://src/stations/mother_desk.gd").WarTable.new(g, room))
			room.modal.tab = "war" if "tab" in room.modal else ""
			return 40
		"raid":
			var fac := v[1]
			var o := {"id": 77, "kind": "warbase", "mother": "base:" + fac, "mname": str(g.mothers.by_id("base:" + fac).name), "cname": "War base " + v[2], "text": "", "tier": 1, "planet": int(g.mothers.by_id("base:" + fac).wi), "faction": "concord", "foe": fac}
			g.ground.st().active = g.wjobs.contract(o, v[2], ["a", "b", "c"])
			g.S.current = int(o.planet)
			g.ground.board()
			posed = false
			return 40
		"round":
			var o := _step_job(g, int(v[1]))
			_aboard(g, str(o.mother))
			var room = g.exchange.node
			room.enter_floor(int(v[2]))
			room.player.p = room.at(int(v[2]), float(v[3]), float(v[4]))
			room.cam = room.player.p
			return 50
		"ask":
			_step_job(g, int(v[1]))
			g.S.contracts.active.clear()
			g.story.rec(HUNT).step = int(v[1]) + 1
			g.story.rec(HUNT).ask = int(v[1])
			g.choice.open(g.story.pending(HUNT))
			return 40
		"stop":
			_step_job(g, int(v[1]))
			g.story.rec(HUNT).stop = v[2]
			g.choice.open(g.story.pending(HUNT))
			return 40
		"end":
			g.story.rec(HUNT).opened = true
			g.story.rec(HUNT).step = 6
			g.S.standing["concord"] = 30.0
			g.choice.open(g.story.pending(HUNT))
			return 40
		"app":
			g.war.declare("vharr")
			g.ui.open("contracts") if g.ui.has_method("open") else null
			return 40
	return 90

func _pose(sc, v: PackedStringArray):
	posed = true
	sc.player.p = sc.at_deck(Vector2(float(v[3]), float(v[4])))
	sc.cam = sc.player.p
	for e in v.slice(5):
		if e == "alarm":
			sc.raise_alarm()
		elif e == "fuse":
			for q in sc.goals:
				sc._finish(q)
		elif e.begins_with("zoom="):
			sc.set_meta("zoom", float(e.substr(5)))

func _process(_dt: float) -> bool:
	frame += 1
	var g = game
	if frame < 40:
		if frame == 30:
			if g.ui.get("front") != null and g.ui.front != null:
				g.ui.front.visible = false
			g.ui.menu = false
		return false
	var sc = g.scenes.mode_node if g.scenes.in_mode() else null
	if not posed:
		if sc == null or g.scenes.busy():
			return false
		_pose(sc, str(views[at]).split(":"))
	wait -= 1
	if str(views[at]).begins_with("hatch") if at >= 0 else false:
		for w in g.S.worlds:
			w.warships = []          # nobody else in the picture
	if sc != null and sc.has_meta("zoom"):
		sc.world.scale = Vector2.ONE * float(sc.get_meta("zoom"))
	if wait > 0:
		return false
	if at >= 0:
		root.get_texture().get_image().save_png("%s/%s.png" % [out, str(views[at]).replace(":", "_")])
	at += 1
	if at >= views.size():
		OS.kill(OS.get_process_id())
		return true
	print("VIEW ", views[at])
	wait = _start(g, str(views[at]).split(":"))
	return false
