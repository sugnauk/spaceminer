extends SceneTree
## Dev tool: the captains (galaxy/captains.gd) in pictures.
##   xvfb-run godot --path godot -s res://tools/captain_shot.gd -- out_dir stage ...
## bar: one at a station saying hello. card: talking to a friend. robbed: to one
## you robbed. captive: the choice at the outlaw port. pod: one adrift by their
## wreck. fly: one passing by, calling you up. people: the Wristlink's page.
## hangar: their ships in the bays. eat, shop, song: one busy with that. hire:
## asking a friend to join you. refuse: asking one who hates you.

var game: Node
var frame := 0
var out := ""
var stops: Array = []
var at := -1
var since := 0

func _initialize():
	var a := OS.get_cmdline_user_args()
	out = a[0]
	stops = a.slice(1)
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(320, 180)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _process(_dt: float) -> bool:
	frame += 1
	var g = game
	if frame == 20:
		if g.ui.get("front") != null:
			g.ui.front.visible = false
		g.ui.menu = false
	if frame < 40:
		return false
	since += 1
	g.S.fuel = g.fuel.cap()
	g.goals.cards.clear()
	for q in root.find_children("*", "CanvasLayer", true, false):
		if q.has_method("show_debrief") and q.card != null:
			q.close_card()
	if since == 14 and str(stops[at]) == "people":
		g.ui.scroll.scroll_vertical = 560
	if since == 16:
		root.size = Vector2i(1600, 900)      # small until then: quicker
	if at >= 0 and since < 20:
		return false
	if at >= 0:
		if game.S.has("fuel"):
			game.S.fuel = game.fuel.cap()
		RenderingServer.force_draw()
		root.get_texture().get_image().save_png("%s/%s.png" % [out, stops[at]])
	at += 1
	since = 0
	if at >= stops.size():
		OS.kill(OS.get_process_id())
		return true
	root.size = Vector2i(1600, 900) if str(stops[at]) == "people" else Vector2i(480, 270)
	_go(str(stops[at]))
	return false

func _space(wi: int, p: Vector2):
	var g = game
	if g.exchange.node != null:
		g.exchange._unmount()
	g.S.current = wi
	g.S.player = p
	g.S.velocity = Vector2.ZERO
	g.S.heading = 0.3

func _go(what: String):
	var g = game
	g.S = g.new_state(true)
	g.S.credits = 40000.0
	g.S.play_time = 5000.0
	g.rebuild_all()
	var cp = g.captains
	cp._make()
	var wi: int = g.db.capital_planet(1)
	g.S.current = wi
	while cp.docked_at(wi).size() < 3:
		g.S.play_time += 40.0
	if what in ["eat", "shop"]:
		while cp.docked_at(wi).is_empty() or cp.doing(cp.docked_at(wi)[0]) != what:
			g.S.play_time += 20.0
	elif what == "song":
		g.festivals.plan("song")
		g.festivals.cur().help = 7
		g.festivals.cur().level = 2
		wi = g.universe.station_planet(int(g.festivals.cur().si))
		g.S.current = wi
		g.S.play_time = float(g.festivals.cur().t0) + 1400.0
	var l: Array = cp.docked_at(wi)
	g.ui.visible = what in ["pod", "fly", "people"]
	match what:
		"bar", "card", "robbed", "captive", "eat", "shop", "song", "hire", "refuse":
			if what == "captive":
				wi = g.universe.outlaw_wi()
				g.S.current = wi
				cp.eject(l[0], wi, Vector2.ZERO).aboard = true
				cp.deed(l[0], "shot")
			elif what in ["card", "hire"]:
				cp.deed(l[0], "rescued")
				cp.deed(l[0], "job")
			var o := {"wi": wi, "style": "den", "label": "GALLOWS ROCK"} if what == "captive" else {"wi": wi, "label": g.exchange.label(wi).to_upper(), "region": g.exchange.FStyle.station_key(g, g.galaxy.system_of(wi))}
			g.festivals.dock(o)
			g.exchange._swap(g.exchange.DEN if what == "captive" else g.exchange.hall_scene(o), o)
			var room = g.exchange.node
			if what == "captive":
				return
			for x in room.regulars.captains:      # they stay where they are
				x.t = 500.0
			for i in range(60):
				room._process(0.05)
			var who: int = cp.docked_at(wi)[0]
			if what == "robbed":
				cp.deed(who, "robbed")
			elif what == "refuse":
				cp.deed(who, "shot")
			var n: Dictionary = room.regulars.captains.filter(func(x): return int(x.regular.captain) == who)[0]
			room.player.p = n.p + Vector2(30, 22)
			room.enter_floor(room.floor_of(n.p))
			room.cam = n.p
			room.player.face = -PI * 0.75
			for i in range(8):
				room._process(0.05)
			if what in ["eat", "shop", "song"]:
				room.talk.hello(n, cp.chat(who, 0, what), str(cp.who(who).name))
				room.talk.cur.len = 90.0
			elif what == "hire":
				room.open_modal(load("res://src/ui/crew_ui.gd").Haggle.new(g, room, cp.hand(who), "cap:%d" % who, n))
			elif what != "bar":
				g.crew.beside(room, [n])
				load("res://src/ui/crew_ui.gd").talk_to(g, room, {"captain": who})
				if what == "refuse":
					room.modal.said = cp.refusal(who)
					room.modal.rebuild()
			elif room.talk.greeting():
				room.talk.cur.len = 90.0
				n.hail = 60.0
		"hangar":
			g.exchange._swap(g.exchange.HANGAR, {"wi": wi, "bay": 1, "label": g.exchange.label(wi).to_upper()})
		"pod":
			var p := Vector2(2600, 5200)
			_space(wi, p + Vector2(-170, 90))
			var o: Dictionary = g.combat.spawn(wi, "concord", "corvette", p)
			o.model = cp.model(l[0])
			o.captain = l[0]
			g.combat.destroy(wi, o)
			if not cp.pods().is_empty():
				cp.pods()[0].p = p + Vector2(70, -60)
		"fly":
			for i in cp.round_of(wi):
				var a: Dictionary = cp.at(i)
				if str(a.k) != "work":
					a = {"k": "out", "wi": wi, "to": cp.homes[3], "dur": 75.0, "t": 9.0, "serial": 1}
				var s: Dictionary = cp.fly(i, a)
				cp.deed(i, "rescued")
				var q = g.traffic.where(s)[0]
				if q == null:
					continue
				_space(wi, q + Vector2(90, 330))
				cp.say(i, cp.radio(i))
				break
		"people":
			for k in ["rescued", "robbed", "drink", "left", "sold", "saved"]:
				cp.deed(cp.DEEDS.keys().find(k) * 9 + 4, k)
			g.ui.open("people")
