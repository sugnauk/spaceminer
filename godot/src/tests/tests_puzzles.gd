extends RefCounted
## Field engineering puzzles: every Beam Relay chamber is solvable by its
## stored solution in exactly par moves, starts with its doors shut, and a
## contract builds a playable site. Space chess: the rules by the known counts of
## positions, the computer, the tables and the board. Run with tools/test.sh puzzles.

const Beam := preload("res://src/puzzles/beam.gd")
const Chambers := preload("res://src/puzzles/beam_chambers.gd")
const SiteBeam := preload("res://src/stations/site_beam.gd")
const Chess := preload("res://src/puzzles/chess.gd")
const ChessTable := preload("res://src/stations/chess_table.gd")

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_beam_rules, test_beam_colours, test_beam_chambers, test_beam_contract, test_chess_rules, test_chess_computer, test_chess_tables, test_chess_board]

func ok(c: bool, what: String):
	t.ok(c, what)

## Mirrors, splitters, filters, doors and the suit blocking the beam.
func test_beam_rules():
	var ch := {"map": [
		"#######",
		"#S...A#",
		"#.....#",
		"#B.../#",
		"###D###",
		"##.U.##",
		"#######"],
		"parts": {"A": {"k": "emit", "dir": "s", "col": "w"}, "B": {"k": "recv", "need": "w"}, "D": {"k": "door", "by": ["B"]}}}
	var c := Beam.parse(ch)
	var st := Beam.new_state(c)
	ok(Beam.reflect(Vector2i(0, 1), 0) == Vector2i(-1, 0), "a / mirror turns a southbound beam west")
	ok(Beam.reflect(Vector2i(0, 1), 1) == Vector2i(1, 0), "a \\ mirror turns a southbound beam east")
	var tr := Beam.settle(c, st, Vector2i(1, 1))
	ok(bool(st.doors.get(Vector2i(3, 4), false)), "the lit receiver opens its door")
	Beam.settle(c, st, Vector2i(2, 3))
	ok(not bool(st.doors.get(Vector2i(3, 4), true)), "standing in the beam cuts it and the door shuts")
	ok(tr != null, "trace returns")
	ok(not Beam.walkable(c, st, Vector2i(5, 3), false), "you can't walk through a mirror")

## Colours and splitter cubes: a filter tints white light, a two-tone
## receiver wants red and blue at once, a splitter cube lights both ways,
## and a field won't let you lift a cube out of it.
func test_beam_colours():
	var ch := {"map": [
		"#########",
		"#S..p...#",
		"#..R....#",
		"#A.....C#",
		"#..Bf...#",
		"#..../..#",
		"####D####",
		"###.U.###",
		"#########"],
		"parts": {"A": {"k": "emit", "dir": "e", "col": "w"}, "R": {"k": "filt", "col": "r"}, "B": {"k": "filt", "col": "b"},
			"C": {"k": "recv", "need": "w"}, "D": {"k": "door", "by": ["C"]}}}
	var c := Beam.parse(ch)
	var st := Beam.new_state(c)
	var off := Vector2i(1, 1)
	ok(int(st.cubes[Vector2i(4, 1)]) == 2, "a splitter cube reads from the map")
	ok(Beam.pick(st, Vector2i(4, 1)) and Beam.turn(st, null) and int(st.held) == 3, "a splitter cube turns and stays a splitter")
	ok(Beam.place(c, st, Vector2i(3, 3)), "it sets down in the beam")
	var tr := Beam.trace(c, st, off)
	ok((tr.lit.get("C", {}) as Dictionary).has("w"), "a splitter cube lets the beam straight on")
	ok(tr.segs.any(func(sg): return str(sg[2]) == "b" and sg[0] == Vector2i(3, 4)), "and turns a share, which a blue filter tints blue")
	ok(not Beam.can_pick(c, Vector2i(4, 4)) and Beam.can_pick(c, Vector2i(4, 3)), "no lifting a cube while you stand in a field")
	var ch2 := {"map": ["#######", "#S....#", "#A.R.B#", "#######"],
		"parts": {"A": {"k": "emit", "dir": "e", "col": "r"}, "B": {"k": "emit", "dir": "w", "col": "b"}, "R": {"k": "recv", "need": "rb"}}}
	var c2 := Beam.parse(ch2)
	var st2 := Beam.new_state(c2)
	ok((Beam.settle(c2, st2, off).live as Dictionary).has("R"), "red and blue together light a two-tone receiver")
	ok(not (Beam.settle(c2, st2, Vector2i(4, 2)).live as Dictionary).has("R"), "one colour alone does not")

func test_beam_chambers():
	ok(Chambers.count() >= 4, "there are chambers to play")
	var tiers := {}
	for i in Chambers.count():
		var ch: Dictionary = Chambers.get_chamber(i)
		tiers[int(ch.tier)] = true
		ok(not Beam.open_at_start(ch), "%s starts with its doors shut" % ch.name)
		var why := Beam.play(ch, ch.solution)
		ok(why == "", "%s: stored solution solves it (%s)" % [ch.name, why])
		ok((ch.solution as Array).size() == int(ch.par), "%s: par is the solution length" % ch.name)
	for tier in range(1, 6):
		ok(tiers.has(tier), "there is a tier %d chamber" % tier)
		var idx := Chambers.pick(tier, 12345)
		ok(idx >= 0 and idx < Chambers.count(), "tier %d picks a chamber" % tier)
		ok(int(Chambers.get_chamber(idx).tier) == tier, "a tier %d job gets a tier %d chamber" % [tier, tier])

func test_beam_contract():
	var m: Dictionary = g.ground.make_offer(false, "beam")
	ok(str(m.type) == "beam" and m.has("chamber"), "a beam contract carries its chamber")
	ok(not bool(m.illegal), "field engineering is legal work")
	ok(not m.has("mtwist") and not m.has("bonus"), "no combat twist or bonus on a safe job")
	var legal: Array = g.ground.offers("legal")
	ok(legal.size() >= 3, "the board still shows its three contracts")

# ------------------------------------------------------------- space chess

## Every line of play this many half moves deep, counted.
func lines(c, deep: int) -> int:
	if deep == 0:
		return 1
	var n := 0
	for m in c.moves():
		if c._do(m):
			n += lines(c, deep - 1)
		c._undo()
	return n

## The rules against the counts every chess program is checked by (perft).
func test_chess_rules():
	var c = Chess.new()
	for q in [["rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1", 3, 8902], ["r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1", 2, 2039],
			["8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1", 3, 2812], ["r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq - 0 1", 2, 264],
			["rnbq1k1r/pp1Pbppp/2p5/8/2B5/8/PPP1NnPP/RNBQK2R w KQ - 1 8", 2, 1486]]:
		c.set_up(q[0])
		var was: Array = [c.score, c.heavy, c._sign()]
		var n := lines(c, q[1])
		ok(n == q[2] and was == [c.score, c.heavy, c._sign()], "%d half moves on there are %d positions (%d), and taking back restores all" % [q[1], q[2], n])
	c.reset()
	for nm in ["f2f3", "e7e5", "g2g4", "d8h4"]:
		ok(c.over() == "" and c.play(say(c, nm)), nm)
	ok(c.over() == "mate" and c.turn == 1, "the shortest mate there is")
	ok(not c.play(say(c, "a2a3")), "and nothing after it")
	c.set_up("7k/5Q2/6K1/8/8/8/8/8 b - - 0 1")
	ok(c.over() == "stalemate", "no move and no check is a draw")
	c.set_up("7k/8/6K1/8/8/8/8/6N1 w - - 0 1")
	ok(c.over() == "bare", "a lone knight can't mate")
	c.set_up("7k/8/6K1/8/8/8/8/6R1 w - - 100 90")
	ok(c.over() == "fifty", "fifty quiet moves are a draw")
	c.reset()
	for i in range(2):
		for nm in ["g1f3", "g8f6", "f3g1", "f6g8"]:
			c.play(say(c, nm))
	ok(c.over() == "three", "the same position a third time is a draw")

static func say(c, nm: String) -> int:
	for m in c.legal():
		if Chess.move_name(m) == nm:
			return m
	return 0

func test_chess_computer():
	var c = Chess.new()
	c.rng.seed = 3
	for lv in Chess.LEVELS:
		c.set_up("6k1/5ppp/8/8/8/8/5PPP/3R2K1 w - - 0 1")
		c.think(lv)
		while not c.step(20000):
			pass
		ok(Chess.move_name(c.best) == "d1d8", "%s sees a mate in one" % lv)
	c.set_up("4k3/8/2p5/3p4/8/8/3Q4/4K3 w - - 0 1")
	c.think("normal")
	while not c.step(20000):
		pass
	ok(Chess.move_name(c.best) != "d2d5", "normal leaves a guarded pawn alone")
	# a slice is short, and giving up leaves the board as it was
	c.reset()
	c.play(say(c, "e2e4"))
	var was: String = c._sign()
	c.think("hard")
	for i in range(5):
		c.step(2000)
	ok(c.busy and c.nodes > 0, "a deep search goes on over many frames")
	c.stop()
	ok(not c.busy and c._sign() == was and c.score == c.score and c.legal().size() == 20, "stopping it puts the board back")
	# a game against itself runs by the rules
	c.reset()
	var bad := 0
	while c.over() == "" and c.played.size() < 24:
		c.think("easy")
		while not c.step(20000):
			pass
		if not c.play(c.best):
			bad += 1
			break
	ok(bad == 0 and c.played.size() > 8, "the computer only makes moves that are allowed")

func test_chess_tables():
	var d = g.decor
	d.st().placed = []
	d.st().inv = {}
	ok(d.keys_in("furniture").has(ChessTable.KEY), "the table is on sale with the furniture")
	var wi: int = g.base.base_wi()
	g.travel(wi)
	g.exchange._swap(g.exchange.BASE, {"wi": wi, "home": true, "label": "HOME BASE", "sub": ""})
	var node = g.exchange.node
	ok(node.stations.any(func(s): return str(s.kind) == "chess"), "the common room's game table can be played at")
	var r: Dictionary = node.first_room("quarters")
	var ui = node.decor_ui
	d.grant(ChessTable.KEY)
	ui.hroom = int(r.id)
	var id := -1
	for y in range(r.rect.size.y):
		for x in range(r.rect.size.x):
			if id < 0:
				id = d.place(ChessTable.KEY, ui.space(), x, y, 0, ui.ok_tile)
	ok(id >= 0, "it goes in a room of your base")
	var e: Dictionary = d.entry(id)
	var box: Rect2 = ChessTable.Decor.solid(e, ui.tiles_of(e))
	var by := box.get_center() + Vector2(0, box.size.y * 0.5 + 8.0)
	var n = g.chess.near(ui, by)
	ok(n != null and str(n.kind) == "chess", "beside it you are asked to play")
	ok(g.chess.near(ui, by + Vector2(0, 90)) == null, "further off you are not")
	node.near = n
	node.interact()
	ok(node.modal is ChessTable.Board, "using it opens the board")
	node.modal.close()
	ok(node.modal == null, "and you can get up again")
	d.st().placed = []
	d.st().inv = {}
	# aboard: the starter ship is the narrowest, and takes the small one
	for i in range(g.db.data.HULLS.size()):
		if str(g.db.hull(i).key) == "skiff":
			g.S.hull_id = i
	g.exchange._swap(g.exchange.HANGAR, {"wi": 0, "bay": 0, "label": "TEST", "sub": ""})
	node = g.exchange.node
	ui = node.decor_ui
	var piece: String = ChessTable.PIECES[1]
	d.grant(piece)
	ui.sel_key = piece
	id = -1
	for y in range(int(node.ship.deck)):
		for x in range(int(node.ship.cols)):
			ui.hover = Vector2i(x, y)
			if id < 0:
				id = d.place(piece, ui.space(), x, y, 0, ui.ok_tile)
	ui.sel_key = ""
	ok(id >= 0, "the small table fits aboard a Skiff")
	node.player.seated = false
	node.near = g.chess.near(ui, ChessTable.Decor.solid(d.entry(id), ui.tiles_of(d.entry(id))).get_center())
	node.interact()
	ok(node.modal is ChessTable.Board, "and is played at there")
	node.modal.close()
	d.st().placed = []
	d.st().inv = {}
	# the boards some ships carry
	var Decks = load("res://src/stations/ship_decks.gd")
	for k in ChessTable.ABOARD:
		ok((Decks.all()[k].set as Array).any(func(q): return str(q[0]) == ChessTable.ABOARD[k]), "the %s has its board" % k)

func test_chess_board():
	g.S.chess = g.chess.store_default()
	var b = ChessTable.Board.new(g, null)
	g.add_child(b)
	ok(b.setting, "a new table asks how you want to play")
	b.level = "easy"
	b.start()
	b.tap(Chess.square("e2"))
	ok(b.pick == Chess.square("e2"), "a tap picks up your man")
	b.tap(Chess.square("e4"))
	ok(b.c.played.size() == 1 and b.c.turn == -1, "and the next sends it off")
	for i in range(400):
		b._process(0.05)
		if b.c.played.size() == 2:
			break
	ok(b.c.played.size() == 2 and b.my_move(), "the computer answers")
	b.close()
	# it is still there at the next table, and in a save
	g.S.chess = JSON.parse_string(JSON.stringify(g.S.chess))
	var b2 = ChessTable.Board.new(g, null)
	g.add_child(b2)
	ok(not b2.setting and b2.c.played.size() == 2 and b2.level == "easy", "the game waits for you")
	b2.take_back()
	ok(b2.c.played.is_empty() and b2.my_move(), "take back undoes your move and the answer")
	b2.close()
	# a win is counted once
	g.S.chess = g.chess.store_default()
	var b3 = ChessTable.Board.new(g, null)
	g.add_child(b3)
	b3.start()
	for nm in ["e2e4", "e7e5", "f1c4", "b8c6", "d1h5", "g8f6", "h5f7"]:
		b3.go(say(b3.c, nm))
	b3.refresh()
	ok(b3.ended == "mate" and g.chess.tally("normal") == [1, 0, 0] and not bool(g.S.chess.on), "mate is a win, counted once")
	b3.close()
	# a pawn that gets across asks what it becomes
	var b4 = ChessTable.Board.new(g, null)
	g.add_child(b4)
	b4.start()
	b4.c.set_up("8/P6k/8/8/8/8/8/K7 w - - 0 1")
	b4.refresh()
	b4.tap(Chess.square("a7"))
	b4.tap(Chess.square("a8"))
	ok(b4.turning.size() == 4, "a pawn across the board may become any of four")
	b4.go(b4.turning[0])
	ok(b4.c.b[Chess.square("a8")] == Chess.QUEEN, "a queen, say")
	b4.close()
	g.S.chess = g.chess.store_default()
