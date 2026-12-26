extends SceneTree
## Dev tool: Broadside (src/broadside) in the game.
##   xvfb-run -a godot --path godot -s res://tools/card_shot.gd -- out.png [what] [touch]
## what: board (turn two, your first cards laid), draft (the ships you are dealt), change
## (discarding), first (raising after turn one), raise, answer, aim (a special move that wants a target), show (the cards turn
## over), end, win, lesson, setup, fancy (your ships in special editions), ship (one
## card, large), rules; album, editions (one ship in all ten), pack; station (the table in a great station; station:<system> for another), or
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
		elif what in ["album", "one", "pack", "editions", "looks", "maker"]:
			var al = game.broadside.album
			var st = game.broadside.st()
			st.luck = 77
			for i in range(60):
				al.draw(["win", "pack", "job", "wreck", "place"][i % 5], [], 2.0)
			for e in al.EDITIONS:
				al.give("mistral", e)
			st.fresh = st.fresh.slice(-6)
			game.S.credits = 5000.0
			b.dress()
			b.album_page()
			var p = b.over_
			if what == "one":
				p.card = "mistral"
			elif what == "pack":
				p.got = [al.give("aurelia", "legendary"), al.give("culverin", "blueprint"), al.give("pirate.grapnel", "scarred")]
			elif what == "looks":
				p.by = "looks"
			elif what == "maker":
				p.by = "maker"
			elif what == "editions":
				p.by = "maker"
			p.build()
			if what == "editions":        # one ship ten times over
				for c in p.frame.get_children():
					c.queue_free()
				var T = load("res://src/broadside/album_tile.gd")
				var gr := GridContainer.new()
				gr.columns = 5
				gr.add_theme_constant_override("h_separation", 10)
				gr.add_theme_constant_override("v_separation", 14)
				p.frame.add_child(gr)
				var w: float = (p.frame.size.x - 80.0) / 5.0
				var ids: Array = load("res://src/broadside/ships.gd").ids()
				var i := 0
				for e in al.EDITIONS:
					gr.add_child(T.new(game, load("res://src/broadside/ships.gd").card(ids[i]), e, w, str(al.EDITIONS[e][0])))
					i += 1
		elif what != "setup":
			if what == "fancy":              # your ships in special editions
				game.broadside.st().merge({"felt": 1, "back": 5}, true)
				for x in load("res://src/broadside/ships.gd").ids():
					game.broadside.album.give(x, game.broadside.album.EDITIONS.keys()[1 + hash(x) % 9])
			b.dress()
			game.S.credits = 5000.0
			b.deal("sable", 100, 21)
			var stop := func() -> bool:      # play on to the moment asked for
				match what:
					"draft": return true
					"change": return b.m.phase == "first" and b.m.turn == 0
					"first": return b.m.phase == "raise" and b.m.turn == 0
					"answer": return b.m.phase == "answer" and b.m.turn == 0
					"raise", "show", "aim", "ship": return b.m.round_ == 2 and b.m.phase == "raise" and b.m.late and b.m.turn == 0
					"end", "win": return b.m.over
				return b.m.round_ == 2 and b.m.phase == "second" and b.m.turn == 0
			while not stop.call():
				ai.think(b.m.view(b.m.turn), "veteran")
				ai.step(10000000)
				b.go(ai.best)
				b.shows = []
				if b.m.over:
					break
			b.bolts = []
			b.pops = []
			b.wait = 0.0
			b.place(true)
			b._words()
	if frame >= 90 and what.begins_with("station"):      # the lift walks you out meanwhile
		node.player.p = node.court.cards_at + Vector2(6, 26)
		node.player.face = -PI * 0.5
		node.cam = node.player.p
	if frame == 90:
		var b = node.modal
		match what:
			"change":
				for i in [0, 2, 3]:
					b.tap(b.hand_order(0)[i])
			"draft": b.draft.tap(2)
			"first", "raise": b.bet(b.m.on()[1])
			"answer": b.bet(b.m.asked[0])
			"board", "fancy":
				b.put(b.m.on()[0], b.hand_order(0)[2])
				b.tap(b.hand_order(0)[1])
			"aim":
				for i in b.m.live():
					if b.m.can_move(0, i) and b.m.aims(0, i).size() > 0:
						b.special(i)
						break
			"ship": b.tap_ship(b.views[0][b.m.live()[0]])
			"rules": b.rules_page()
			"win":                       # what the end looks like when you win
				b.ended = true
				b.table.prize = [b.table.album.give("mistral", "signed"), b.table.album.give("culverin", "foil")]
				b.paid = 200
				b.end_page(0)
	if frame == 100 and what == "show":
		var b = node.modal
		b.go({"k": "raise", "ships": b.m.on().filter(b.m.can_raise).slice(0, 2)})
		b.set_process(false)
		var AI = load("res://src/broadside/ai.gd")
		var ai = AI.new()
		while b.m.phase != "done":
			ai.think(b.m.view(b.m.turn))
			b.go(ai.best)
		b.pops = []
		b.wait = 0.0
		for i in range(400):
			b._process(0.03)
			if b.shows.size() < 4 and b.show_t > 1.05:
				break
	if frame < 135:
		return false
	root.get_texture().get_image().save_png(out)
	print("saved ", out)
	return true
