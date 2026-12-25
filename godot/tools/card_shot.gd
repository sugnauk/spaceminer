extends SceneTree
## Dev tool: Broadside (src/broadside) in the game.
##   xvfb-run -a godot --path godot -s res://tools/card_shot.gd -- out.png [what] [touch]
## what: board (a match under way), pick (cards held up), seven (seven battles),
## show (the showdown), end, setup, ship (one card, large), rules, call; station (the table in a great station; station:<system> for another), or
## table (the table you buy, standing in the quarters), common (the base's own
## game table), hull (the table aboard your ship); touch: the phone layout.

var game: Node
var node
var frame := 0
var out := "/tmp/cards.png"
var what := "board"
var touch := false
var piece := "cards"

func _initialize():
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: out = a[0]
	if a.size() > 1: what = a[1]
	touch = a.has("touch")
	root.size = Vector2i(1688, 780) if touch else Vector2i(1600, 900)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func stand(ui, room: int, cols: int, rows: int) -> Rect2:
	var D = load("res://src/stations/decor.gd")
	game.decor.grant(piece)
	for rot in [0, 1]:
		for y in range(rows):
			for x in range(cols):
				ui.hover = Vector2i(x, y)
				ui.sel_key = piece
				ui.rot = rot
				var id: int = game.decor.place(piece, ui.space(), x, y, rot, ui.ok_tile)
				ui.sel_key = ""
				if id >= 0:
					ui._changed()
					return D.solid(game.decor.entry(id), ui.tiles_of(game.decor.entry(id)))
	print("no room for the table in ", room)
	return Rect2()

func _process(_dt: float) -> bool:
	frame += 1
	var g = game
	RenderingServer.render_loop_enabled = frame > 100
	if frame == 40:
		g.ui.front.visible = false
		g.ui.menu = false
		g.S = g.new_state(true)
		g.rebuild_all()
		if touch:
			g.set_touch(true)
		if what.begins_with("station"):      # station or station:<system key>
			var key: String = what.get_slice(":", 1) if what.contains(":") else "crossroads"
			g.S.current = g.db.capital_planet(g.db.system_by_key(key))
			g.exchange._swap(g.exchange.SCENE, {"wi": g.S.current, "label": "STATION", "sub": ""})
		elif what == "hull":
			g.travel(0)
			g.exchange._swap(g.exchange.HANGAR, {"wi": 0, "label": g.exchange.label(0).to_upper(), "sub": "", "arrive": false})
		else:
			g.home.take_new()
			g.home.cells()
			var wi: int = g.base.base_wi()
			g.travel(wi)
			g.exchange._swap(g.exchange.BASE, {"wi": wi, "home": true, "label": "HOME BASE", "sub": ""})
	if frame == 60:
		node = g.exchange.node
		if what.begins_with("station"):
			node.player.p = node.court.cards_at + Vector2(6, 26)
			node.player.face = -PI * 0.5
		elif what == "hull":
			node.arrive = -1.0
			node.player.seated = false
			var s = node.ship
			piece = "cards_s"              # the starter ship is a narrow one
			node.player.p = s.tile(float(s.cc), float(s.deck) - 1.5)
			var r := stand(node.decor_ui, 0, int(s.cols), int(s.deck))
			node.player.p = r.get_center() + Vector2(-22.0, r.size.y * 0.5 + 9.0)
			node.player.face = -PI * 0.5
		elif what == "common":
			var s: Dictionary = node.stations.filter(func(q): return str(q.kind) == "cards")[0]
			node.player.p = s.p + Vector2(-30, 0)
			node.player.face = -PI * 0.5
		else:
			var rm: Dictionary = node.first_room("quarters")
			node.decor_ui.hroom = int(rm.id)
			var r := stand(node.decor_ui, int(rm.id), rm.rect.size.x, rm.rect.size.y)
			node.player.p = r.get_center() + Vector2(22.0, r.size.y * 0.5 + 9.0)
			node.player.face = -PI * 0.5
	if frame == 70 and not what.begins_with("station") and not what in ["table", "common", "hull"]:
		node.interact()
		var b = node.modal
		var AI = load("res://src/broadside/ai.gd")
		var ai = AI.new()
		ai.rng.seed = 5
		if what == "lesson":
			b.teach()
			b.wait = 0.0
			b.place(true)
		elif what != "setup":
			b.deal("sable", "galactic", 100, 21 if what != "seven" else 4)
			b.wait = 0.0
			var want: int = {"show": 99, "end": 99, "seven": 60}.get(what, 24)
			while not b.m.over and (b.m.log.size() < want or b.m.turn != 0):
				if what == "seven" and b.m.can_call(b.m.turn):
					b.go({"k": "call", "cards": b.m.hands[b.m.turn].slice(0, 2)})
				else:
					ai.think(b.m.view(b.m.turn), "veteran")
					b.go(ai.best)
				if what == "seven" and b.m.log.size() > 26 and b.m.turn == 0:
					break
			b.pops = []
			b.wait = 0.0
			b.place(true)
	if frame >= 90 and what.begins_with("station"):      # the lift walks you out meanwhile
		node.player.p = node.court.cards_at + Vector2(6, 26)
		node.player.face = -PI * 0.5
		node.cam = node.player.p
	if frame == 90 and what in ["pick", "ship", "rules", "call", "end"]:
		var b = node.modal
		match what:
			"pick": b.tap(b.m.plays(0).back().cards[0])
			"ship": b.inspect(b.views[0][1])
			"rules": b.rules_page()
			"call":
				b.set_mode("call")
				b.tap(b.m.hands[0][0])
			"end":
				b._start_show()
				b.fast = 2.5
				b.skip()
	if frame == 100 and what == "show":
		var b = node.modal
		b._start_show()
		b.set_process(false)
		for i in range(400):
			b._process(0.03)
			if b.show_i == 1 and b.show_t > 0.72:
				break
	if frame < 135:
		return false
	root.get_texture().get_image().save_png(out)
	print("saved ", out)
	return true
