extends SceneTree
## Dev tool: Broadside (src/broadside) in the game.
##   xvfb-run -a godot --path godot -s res://tools/card_shot.gd -- out.png [what] [touch]
## what: board (a match under way), pick (cards held up), fire (a ship going down),
## draft and answer (picking the ships), hand (changing the first one), dump, aim
## and swap (the orders), show (the showdown), end, win, lesson, setup, fancy (your ships in special editions), ship (one card, large), rules; album,
## editions (one ship in all ten), pack; station (the table in a great station; station:<system> for another), or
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
				al.give("ghostrunner", e)
			st.fresh = st.fresh.slice(-6)
			game.S.credits = 5000.0
			b.dress()
			b.album_page()
			var p = b.over_
			if what == "one":
				p.card = "ghostrunner"
			elif what == "pack":
				p.got = [al.give("cantor", "legendary"), al.give("dragline", "blueprint"), al.give("rust.gunship", "scarred")]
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
				var ids := ["ghostrunner", "vharr.cruiser", "rust.frigate", "cantor", "talon", "concord.fighter", "dragline", "seeker", "samara", "titan.vharr"]
				var i := 0
				for e in al.EDITIONS:
					gr.add_child(T.new(game, load("res://src/broadside/ships.gd").card(ids[i]), e, w, str(al.EDITIONS[e][0])))
					i += 1
		elif what != "setup":
			if what == "fancy":
				game.broadside.st().merge({"felt": 1, "back": 5}, true)
			if what == "fancy":              # your ships in special editions
				for x in load("res://src/broadside/ships.gd").ids():
					game.broadside.album.give(x, game.broadside.album.EDITIONS.keys()[1 + hash(x) % 9])
			b.dress()
			game.S.credits = 5000.0
			b.deal("sable", "galactic", 100, 21)
			b.wait = 0.0
			var want: int = {"show": 99, "end": 99, "early": 12, "draft": 0, "answer": 0, "hand": 8}.get(what, 21)
			while not b.m.over and (b.m.log.size() < want or b.m.turn != 0 or (what == "answer" and b.draft.foe() == null) or (what == "aim" and not b.m.shots(0).any(func(q): return q.card >= 0))):
				ai.think(b.m.view(b.m.turn), "veteran")
				b.go(ai.best)
			for p in range(2):
				for v in b.views[p]:
					v.sunk_t = -1.0
			b.bolts = []
			b.pops = []
			b.wait = 0.0
			b.place(true)
	if frame >= 90 and what.begins_with("station"):      # the lift walks you out meanwhile
		node.player.p = node.court.cards_at + Vector2(6, 26)
		node.player.face = -PI * 0.5
		node.cam = node.player.p
	if frame == 90 and what in ["pick", "ship", "rules", "dump", "end", "win", "answer", "swap", "aim"]:
		var b = node.modal
		match what:
			"pick": b.tap(b.m.plays(0).back().cards[0])
			"answer":                    # a ship held up against theirs
				for i in range(b.m.pool.size()):
					if b.m.pool[i] != "" and b.Rules.hunts(b.draft.views[i].s, b.draft.foe()):
						b.draft.tap(i)
						break
				if b.draft.chosen < 0:
					b.draft.tap(4)
			"ship": b.inspect(b.views[0][1])
			"rules": b.rules_page()
			"dump":
				b.order("dump")
				b.tap(b.m.hands[0][0])
				b.tap(b.m.hands[0][3])
			"swap":
				b.m.swaps = [2, 2]
				b.order("swap")
				b.tap_ship(b.views[0][b.m.switches(0)[0].ship])
			"aim": b.shoot(b.m.shots(0).filter(func(q): return q.card >= 0)[0].ship)
			"win":                       # what the end looks like when you win
				b.table.prize = [b.table.album.give("ghostrunner", "signed"), b.table.album.give("culverin", "foil")]
				b.paid = 200
				b.end_page(0)
			"end":
				b._start_show()
				b.fast = 2.5
				b.skip()
	if frame == 100 and what == "fire":     # play on to a broadside, and stop in it
		var b = node.modal
		var AI = load("res://src/broadside/ai.gd")
		var ai = AI.new()
		ai.rng.seed = 5
		while not b.m.over:
			ai.think(b.m.view(b.m.turn), "veteran")
			b.wait = 0.0
			for i in range(60):
				b._process(0.03)
				b.thinking = true
				b.wait = 0.0
			b.bolts = []
			b.pops = []
			var p: int = b.m.turn
			b.go(ai.best)
			if p == 0 and b.m.told.any(func(e): return e[0] == "fire" and e[3] == -1):
				break
		for i in range(17):
			b._process(0.03)
		b.set_process(false)
	if frame == 100 and what == "show":
		var b = node.modal
		b._start_show()
		b.set_process(false)
		for i in range(400):
			b._process(0.03)
			if b.show_i >= 0 and b.show_t > 0.72:
				break
	if frame < 135:
		return false
	root.get_texture().get_image().save_png(out)
	print("saved ", out)
	return true
