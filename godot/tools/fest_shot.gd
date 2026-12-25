extends SceneTree
## Dev tool: stills of the festivals (stations/festivals.gd) in the game.
##   xvfb-run godot --path godot --fixed-fps 20 -s res://tools/fest_shot.gd -- out_dir --no-loading [song|bloom] stop ...
## Stops on the deck at Crossroads (or at=<system key>): sing (your turn on the
## steps), pollen, lantern, work, stall, you (the host's pages), host; in space there:
## lane, fguests, ffetch, flights, farrive; and map. level=0..3, gold.

var game: Node
var frame := 0
var out := "/tmp"
var kind := "song"
var key := "crossroads"
var lvl := 2
var gold := false
var stops: Array = []
var i := -1
var since := 0

func _initialize():
	var args := OS.get_cmdline_user_args()
	out = args[0]
	for a in args.slice(1):
		if a.begins_with("--"):
			continue
		if a in ["song", "bloom"]:
			kind = a
		elif a.begins_with("at="):
			key = a.substr(3)
		elif a.begins_with("level="):
			lvl = int(a.substr(6))
		elif a == "gold":
			gold = true
		else:
			stops.append(a)
	root.size = Vector2i(320, 180)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _start():
	var g = game
	if g.ui.get("front") != null:
		g.ui.front.visible = false
	g.ui.menu = false
	g.S = g.new_state(true)
	g.rebuild_all()
	g.S.credits = 90000.0
	g.kith.did("oruun", "bells")
	if gold:
		g.story.st().flags["bloom_gold"] = true
	var si: int = g.db.system_by_key(key)
	g.festivals.plan(kind, si, 0.0)
	g.festivals.cur().told = 2
	g.festivals.cur().help = g.festivals.LEVELS[lvl]
	g.festivals.cur().level = lvl
	g.S.current = g.universe.station_planet(si)
	g.rocks.ensure(int(g.S.current))
	root.size = Vector2i(1600, 900)

func _deck():
	var g = game
	if g.exchange.node != null:
		return g.exchange.node
	var wi := int(g.S.current)
	g.exchange._swap(g.exchange.SCENE, {"wi": wi, "label": g.exchange.label(wi).to_upper(), "region": g.exchange.FStyle.station_key(g, g.db.system_of(wi))})
	return g.exchange.node

func _go(s: String):
	var g = game
	if s in ["sing", "pollen", "lantern", "work", "stall", "you", "host"]:
		var room = _deck()
		var p = room.fest.play
		if room.modal != null:
			room.modal.close()
		room.player.p = room.fest.c + Vector2(0, 150)
		match s:
			"sing":
				p.start()
				for k in range(100):
					p.step(0.05)
				p._note(int(p.tune[0]))
				p.i_note = 1
				p._tell("Now you: stand on each step until it rings  1/3")
				room.player.p = p.pads[int(p.tune[0])].p
			"pollen":
				p.start()
				for k in range(50):
					p.step(0.05)
				for m in p.motes.slice(0, 3):
					room.player.p = m.p
					p.step(0.05)
				for k in range(8):
					room.player.p += Vector2(-6, 2)
					p.step(0.05)
			"lantern":
				p.stop()
				room.player.p = p.stand + Vector2(-20, 22)
				p.let_go(0)
				for k in range(46):
					p.step(0.05)
			"host":
				p.stop()
				room.player.p = p.host.p + Vector2(16, 20)
				print("host ", p.host.p - room.fest.c, " stand ", p.stand - room.fest.c, " stalls ", room.fest.stalls.map(func(q): return q - room.fest.c))
			_:
				p.stop()
				room.open_modal(preload("res://src/stations/festival_panel.gd").new(g, room, kind, s))
		room.cam = room.player.p
		return
	if g.exchange.node != null:
		g.exchange._unmount()
	g.ui.visible = true
	g.visible = true
	if s == "map":
		g.ui.open("map")
		return
	g.zoom_target = 0.62
	g.zoom = 0.62
	var wi := int(g.S.current)
	g.S.contracts.active.clear()
	if s == "lane":
		var pt: Dictionary = g.fjobs.port(wi)
		g.S.player = pt.entry + pt.dir * 210.0
		return
	var o: Dictionary = g.fjobs.job(s)
	g.fjobs.slips = {"S": g.S, "n": int(o.fest), "list": [o], "at": {}}
	g.fjobs.take(o)
	g.fjobs.setup(o)
	g.S.player = (o.spots[0].p as Vector2) + Vector2(-70, 60)
	if s == "flights":
		for k in range(3):
			g.fjobs._lights(o, wi, o.spots[k].p, 0.1)
		g.S.player = (o.spots[2].p as Vector2).lerp(o.spots[3].p, 0.4)

func _process(_dt: float) -> bool:
	frame += 1
	if frame == 3:
		game.visible = false
	if frame == 20:
		_start()
	if frame < 30:
		return false
	since += 1
	if i >= 0 and since == 14:
		root.get_texture().get_image().save_png("%s/%s_%s.png" % [out, kind, stops[i]])
	if i < 0 or since > 14:
		i += 1
		since = 0
		if i >= stops.size():
			OS.kill(OS.get_process_id())
			return true
		_go(stops[i])
	return false
