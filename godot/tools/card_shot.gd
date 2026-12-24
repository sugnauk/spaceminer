extends SceneTree
## Dev tool: durak (stations/card_table.gd) in the game.
##   xvfb-run -a godot --path godot -s res://tools/card_shot.gd -- out.png [what] [touch]
## what: board (a game under way, your turn to beat a card), attack (your turn
## to go on), late (the pack gone), setup (choosing a level), won, table (the
## table you buy, standing in the
## quarters), common (the base's own game table), ship (the table aboard your
## ship in a station hangar); touch: the phone layout.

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
		if what == "ship":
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
		if what == "ship":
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
			node.player.p = r.get_center() + Vector2(-22.0, r.size.y * 0.5 + 9.0)
			node.player.face = -PI * 0.5
	if frame == 70 and what in ["board", "attack", "late", "setup", "won"]:
		node.interact()
		var b = node.modal
		if what != "setup":
			b.d.rng.seed = 11
			b.start()
			while not _there(b):         # both sides play until it looks as asked
				if b.d.result != -1:
					if what == "won" and b.d.result == 0:
						break
					b.start()
				b.go(b.d.sound())
				b.hold = 0.0
			b.refresh()
			for k in b.cards:
				k.position = k.to
	if frame < 135:
		return false
	root.get_texture().get_image().save_png(out)
	print("saved ", out)
	return true

func _there(b) -> bool:
	var d = b.d
	if d.result != -1 or d.turn() != 0:
		return false
	match what:
		"board": return d.attacker == 1 and d.table.size() == 2 and d.deck.size() < 18 and d.moves().size() > 2
		"attack": return d.attacker == 0 and d.table.size() == 1 and not d.taking and d.moves().size() > 1
		"late": return d.deck.is_empty() and d.hands[0].size() > 8
	return false
