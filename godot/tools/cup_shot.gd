extends SceneTree
## Dev tool: stills of the Broadside cups (broadside/cup*.gd) in the game.
##   xvfb-run -a godot --path godot --fixed-fps 20 -s res://tools/cup_shot.gd -- out_dir stop ...
## Stops: board (before you sit down), next (your second match), take (choose a
## card), top (the last match), won, out, match (at the table), fight (both fleets out), deck, map.
## With deck: watch=<n>, a match goes on over the table until its nth ship is lost
## and a still is taken of each part of that battle; table: one of the station's own
## tables, table=<n>.
## cup=dock|lanes|captains, at=<system key>, rounds=<won before the deck is drawn>.

var game: Node
var frame := 0
var out := "/tmp"
var key := "kepler"
var kind := "lanes"
var rounds := 0
var stops: Array = []
var i := -1
var since := 0
var over: CanvasLayer
var lost := 0                    # watch=
var part := 0
var nth := 0                     # table=: which of the station's tables
var shots := 0
const PARTS := [0.9, 2.05, 2.6, 3.3]     # s into it

func _initialize():
	var args := OS.get_cmdline_user_args()
	out = args[0]
	for a in args.slice(1):
		if a.begins_with("at="):
			key = a.substr(3)
		elif a.begins_with("cup="):
			kind = a.substr(4)
		elif a.begins_with("table="):
			nth = int(a.substr(6))
		elif a.begins_with("watch="):
			lost = int(a.substr(6))
		elif a.begins_with("rounds="):
			rounds = int(a.substr(7))
		elif not a.begins_with("--"):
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
	var si: int = g.db.system_by_key(key)
	g.S.current = g.universe.station_planet(si)
	g.rocks.ensure(int(g.S.current))
	root.size = Vector2i(1600, 900)

func _win(n: int, leave := false):
	var cup = game.broadside.cup
	for q in range(n):
		cup.played(0)
		if not leave or q < n - 1:
			cup.take(0)

func _go(s: String):
	var g = game
	var cup = g.broadside.cup
	if over != null:
		over.queue_free()
	over = CanvasLayer.new()
	over.layer = 90
	root.add_child(over)
	g.S.credits = 5000.0
	g.S.broadside.on = false
	cup.plan(kind, g.db.system_by_key(key), 0.0, 14)
	cup.cur().told = 2
	if s != "board":
		cup.enter()
	var n: int = {"next": 1, "take": 1, "top": int(cup.kind().wins) - 1, "won": int(cup.kind().wins), "deck": rounds}.get(s, 0)
	_win(n, s == "take")
	if s == "out":
		cup.played(1)
	if s == "table":
		cup.st().cur = {}
	if s in ["deck", "table"]:
		if g.exchange.node != null:
			g.exchange._unmount()
		var wi := int(g.S.current)
		g.exchange._swap(g.exchange.SCENE, {"wi": wi, "label": g.exchange.label(wi).to_upper(), "region": g.exchange.FStyle.station_key(g, g.db.system_of(wi))})
		var room = g.exchange.node
		if s == "table":
			room.player.p = room.corners.groups[mini(nth, room.corners.groups.size() - 1)].at + Vector2(6, 40)
			return
		room.player.p = room.cup.c + Vector2(0, 66)
		room.player.face = -PI * 0.5
		return
	if s == "map":
		if g.exchange.node != null:
			g.exchange._unmount()
		g.visible = true
		g.ui.visible = true
		g.ui.open("map")
		return
	var b = load("res://src/broadside/board.gd").new(g, null)
	b.at_cup = true
	over.add_child(b)
	if s in ["match", "fight"]:
		b.deal(cup.foe(), 0, cup.deal_seed(), int(cup.cur().n))

func _process(_dt: float) -> bool:
	frame += 1
	if frame == 3:
		game.visible = false
	if frame == 20:
		_start()
	if frame < 30:
		RenderingServer.render_loop_enabled = false      # slow without a graphics card
		return false
	since += 1
	var end := 90 if i >= 0 and i < stops.size() and stops[i] == "match" else (60 if lost > 0 else 14)
	if i >= 0 and i < stops.size() and stops[i] == "fight":      # both fleets picked and on the table
		end = 200
		if since == 4:
			over.get_child(over.get_child_count() - 1).draft.take()
	RenderingServer.render_loop_enabled = since >= end - 6
	var deck: bool = i >= 0 and i < stops.size() and stops[i] in ["deck", "table"]
	if deck:
		var room = game.exchange.node
		var w = room.cup.watch if stops[i] == "deck" else room.corners.groups[mini(nth, room.corners.groups.size() - 1)].watch
		room.cam = room.cup.c + Vector2(0, -14) if stops[i] == "deck" else room.corners.groups[mini(nth, room.corners.groups.size() - 1)].at + Vector2(0, -20)
		if stops[i] == "table":
			room.player.p = room.corners.groups[mini(nth, room.corners.groups.size() - 1)].at + Vector2(16, 46)
			room.player.face = -PI * 0.5
		if lost > 0 and since >= 40:
			while w.beat.is_empty() or w.sunk(0) + w.sunk(1) < lost - 1 or not w.up.any(func(l): return l[w.beat.lane].hull <= w.beat.hits[w.up.find(l)]):
				w.step(0.05)
				if w.ended() or w.m == null:
					room.cup.draw(room.vox) if stops[i] == "deck" else room.corners.draw(room.vox)
			if part < PARTS.size():
				while not w.beat.is_empty() and w.clock - w.beat.t0 < PARTS[part]:
					w.step(0.02)
				RenderingServer.render_loop_enabled = true
				shots += 1
				if shots % 4 == 0:
					root.get_texture().get_image().save_png("%s/%s_%s_%d.png" % [out, kind, stops[i], part])
					print("saved part ", part)
					part += 1
				return false
			part = 0
			since = end + 1
	if i >= 0 and since == end:
		root.get_texture().get_image().save_png("%s/%s_%s.png" % [out, kind, stops[i]])
		print("saved ", stops[i])
	if i < 0 or since > end:
		i += 1
		since = 0
		if i >= stops.size():
			OS.kill(OS.get_process_id())
			return true
		_go(stops[i])
	return false
