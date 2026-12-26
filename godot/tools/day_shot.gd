extends SceneTree
## Dev tool: a station's day (stations/day_shift.gd) in pictures.
##   xvfb-run godot --path godot -s res://tools/day_shot.gd -- out_dir SYSTEM_KEY hour:place[:secs[:zoom]] ...
## hour: the station's clock when you get there; secs: how long you then stand
## and wait before the picture. place: dock (the hands at work), bar (their
## seats), a shop's id, floor0 to floor3 (Gallows Rock, SYSTEM_KEY den), clean0, clean1, guard0, guard1 (somebody on duty), face0 to face2 (a traveller, whom you know), reg0 to reg3 (a regular, saying hello), chat0 to chat3 (people in a group), deck (a street).
## guns/cheer@0.2: the gun shop's keeper in that state (folk.gd carriage()), so
## many seconds in; guns/work at their own work, as if you were out of sight.
## Each picture is named after its place and hour. Add "log" for what everyone
## with a routine is doing.

var game: Node
var frame := 0
var out := ""
var sys_key := ""
var stops: Array = []
var at := -1
var since := 0
var zoom0 := 0.0
var talk := false
var keep := {}                   # the shopkeeper of a "guns/cheer" stop

func _initialize():
	var args := OS.get_cmdline_user_args()
	out = args[0]
	sys_key = args[1]
	for a in args.slice(2):
		if a == "log":
			talk = true
			continue
		var q := a.split(":")
		stops.append([float(q[0]), q[1], float(q[2]) if q.size() > 2 else 0.0, float(q[3]) if q.size() > 3 else 1.0])
	root.size = Vector2i(320, 180)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _dock_in(h: float):
	var g = game
	if g.exchange.node != null:
		g.exchange._unmount()
	g.S.play_time = fposmod(h - g.routines.FIRST, 24.0) * g.routines.HOUR
	for i in range(g.routines.FACES.size()):
		g.S.routines.met["t%d" % i] = 5
	if sys_key == "den":
		var dw: int = g.universe.station_planet(g.universe.outlaw_si())
		g.S.current = dw
		var od := {"wi": dw, "style": "den", "label": "GALLOWS ROCK"}
		g.exchange._swap(g.exchange.DEN, od)
		return
	var wi: int = g.db.capital_planet(g.db.system_by_key(sys_key))
	g.S.current = wi
	for q in g.exchange.ports(wi):
		if str(q.kind) == "exchange":
			g.S.player = q.entry
			var o := {"wi": wi, "label": g.exchange.label(wi).to_upper(), "region": g.exchange.FStyle.station_key(g, g.galaxy.system_of(wi))}
			g.exchange._swap(g.exchange.hall_scene(o), o)
			return

func _process(_dt: float) -> bool:
	frame += 1
	# draw only the last frames before a picture: slow without a graphics card (run with --fixed-fps 60)
	RenderingServer.render_loop_enabled = at >= 0 and since >= 7
	var g = game
	if frame == 3:
		g.visible = false
	if frame == 20:
		if g.ui.get("front") != null:
			g.ui.front.visible = false
		g.ui.menu = false
		g.ui.visible = false
		g.S = g.new_state(true)
		g.rebuild_all()
	g.ui.visible = false
	if g.exchange.node != null and g.exchange.node.get("panel") != null:
		g.exchange.node.panel.visible = false
	if frame < 60:
		return false
	since += 1
	if not keep.is_empty():
		keep.erase("away")
		var how: String = stops[at][1].get_slice("/", 1)
		g.exchange.node.player.p = keep.p + Vector2(26, 50)
		g.exchange.node.cam = keep.p + Vector2(0, 14)
		if how == "work":              # out of their sight
			keep.room = Rect2()
			keep["play"] = []
		keep["calm"] = 9.0                # hands stay up
		keep.state = how.get_slice("@", 0) if how != "work" else "idle"
		keep.st = float(how.get_slice("@", 1)) if how.contains("@") else 0.2
	if at >= 0 and since < 12:
		return false
	if at >= 0:
		RenderingServer.force_draw()
		var s: Array = stops[at]
		root.get_texture().get_image().save_png("%s/%s_%s_%02d.png" % [out, sys_key, str(s[1]).replace("/", "_"), int(s[0])])
	at += 1
	since = 0
	if at >= stops.size():
		OS.kill(OS.get_process_id())
		return true
	root.size = Vector2i(1600, 900)
	_go(stops[at])
	return false

func _go(s: Array):
	keep = {}
	if at == 0:
		_dock_in(s[0])
	var room = game.exchange.node
	if at == 0:
		zoom0 = room.ZOOM
		for i in range(60):             # out of the lift
			room._process(0.05)
	game.S.play_time = fposmod(s[0] - game.routines.FIRST, 24.0) * game.routines.HOUR
	room.day.settle()
	var d = room.day
	var p := Vector2.ZERO
	match s[1]:
		"dock":
			p = (d.sites[0].a + d.sites[0].b) * 0.5 + Vector2(0, 52)
		"bar":
			p = d.seats[0].p + Vector2(0, 40)
		"face0", "face1", "face2":
			p = d.faces[int(s[1].right(1))].p + Vector2(34, 14)
		"reg0", "reg1", "reg2", "reg3":
			p = room.regulars.all[int(s[1].right(1))].p + Vector2(30, 22)
		"chat0", "chat1", "chat2", "chat3":
			var l: Array = room.crowd.npcs.filter(func(n): return n.get("ring") != null and is_same(n.ring.who[0], n))
			l.sort_custom(func(a, b): return a.ring.who.size() > b.ring.who.size())
			p = l[int(s[1].right(1))].ring.mid + Vector2(44, 34)
		"floor0", "floor1", "floor2", "floor3":      # Gallows Rock's halls
			p = room.at(int(s[1].right(1)), 24.0, 12.6)
		"clean0", "clean1", "guard0", "guard1":      # somebody on duty
			var l: Array = d.staff.filter(func(n): return str(n.duty.kind) == s[1].left(5) and not n.duty.has("led"))
			p = l[int(s[1].right(1)) * l.size() / 2].p + Vector2(40, 30)
		"deck":
			p = room.house_fronts[room.house_fronts.size() / 2].p + Vector2(0, 70)
		_:
			var z := preload("res://src/stations/shop_items.gd").zone_index(s[1].get_slice("/", 0))
			p = room.shop_entry(z) + Vector2(48, 26)
			for k in room.keepers:
				if s[1].contains("/") and int(k.zone) == z:
					keep = k
					p = k.p + Vector2(26, 50)
	d.seen.clear()
	if room.regulars != null:
		room.regulars.greeted.clear()
	room.talk._end()
	if room.roster != null:
		room.roster.greeted.clear()
	room.player.p = p
	if room.floor_of(p) != room.fl:
		room.enter_floor(room.floor_of(p))
	room.player.face = -PI * 0.5
	room.cam = p
	room.ZOOM = zoom0 * s[3]
	for i in range(int(s[2] * 20.0)):
		game.S.play_time += 0.05
		room._process(0.05)
	if room.talk.greeting():
		room.talk.cur.t = 1.0
		room.talk.cur.len = 90.0
		room.talk.cur.who.hail = 60.0
	for n in d.faces:                   # the frames that follow take a while
		if n.has("hail"):
			n.hail = 60.0
	if talk:
		print("%s %s %s" % [s[1], game.routines.clock(), p])
		for n in d.hands + d.faces:
			print("  %s %s at %s leg %s %s seen %s" % [n.get("face_id", ""), n.get("rt", {}).get("id", ""), n.get("rt", {}).get("at", ""), n.get("rt", {}).get("leg", ""), str((n.p as Vector2).round()) + " " + str(n.state), n.vis])
		for c in d.shops:
			print("  %-9s on %2d shut %s  way %s  %s" % [c.id, c.on, c.shut, c.way.size(), c.staff.map(func(n): return str(n.rt.want) + "/" + str(n.rt.at) + "/" + str(n.rt.leg))])
