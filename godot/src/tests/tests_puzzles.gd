extends RefCounted
## Field engineering puzzles: every Beam Relay chamber is solvable by its
## stored solution in exactly par moves, starts with its doors shut, and a
## contract builds a playable site. Durak: the rules, a computer that
## doesn't peek, the tables and the game on the screen. Run with tools/test.sh puzzles.

const Beam := preload("res://src/puzzles/beam.gd")
const Chambers := preload("res://src/puzzles/beam_chambers.gd")
const SiteBeam := preload("res://src/stations/site_beam.gd")
const Durak := preload("res://src/puzzles/durak.gd")
const CardTable := preload("res://src/stations/card_table.gd")

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_beam_rules, test_beam_colours, test_beam_chambers, test_beam_walk, test_beam_doorway, test_beam_contract, test_durak_rules, test_durak_computer, test_durak_tables, test_durak_screen]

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

## Board a chamber the way a contract does.
func _board(i: int):
	t.fresh()
	var m: Dictionary = g.ground.make_offer(false, "beam")
	m.chamber = i
	m.wi = int(g.S.current)
	g.ground.st().active = m
	g.ground.board()
	return g.scenes.mode_node

## Walk to a point against the room's real walls. False if something stops you.
func _walk_to(room, to: Vector2) -> bool:
	for _i in range(200):
		var d: Vector2 = to - room.player.p
		if d.length() < 0.5:
			return true
		var was: Vector2 = room.player.p
		room.player.p = room.move(was, d.limit_length(2.0), 7.0)
		SiteBeam.step(room, 0.016)
		if room.player.p.is_equal_approx(was):
			return false
	return false

## The way to a cell, door by door, as Beam.walk_reach() finds it.
func _way(b: Dictionary, from: Vector2i, to: Vector2i) -> Array:
	var prev := {from: from}
	var todo: Array = [from]
	var keep: Dictionary = b.st.doors.duplicate()
	while not todo.is_empty() and not prev.has(to):
		var q: Vector2i = todo.pop_front()
		Beam.settle_fresh(b.c, b.st, q)
		for d in Beam.STEPS:
			if not prev.has(q + d) and Beam.walkable(b.c, b.st, q + d, int(b.st.held) >= 0):
				prev[q + d] = q
				todo.append(q + d)
	b.st.doors = keep
	if not prev.has(to):
		return []
	var out: Array = [to]
	while out[0] != from:
		out.push_front(prev[out[0]])
	return out

## Every chamber can be worked on foot, as you'd do it: walk there past the
## real walls, face the piece, and press what the prompt offers.
func test_beam_walk():
	for i in Chambers.count():
		var room = _board(i)
		if room == null:
			ok(false, "chamber %d boards" % i)
			continue
		var b: Dictionary = room.beam_st
		var why := ""
		for s in b.ch.solution:
			var kind := str(s[0])
			var q := Vector2i(int(s[1][0]), int(s[1][1]))
			var sv: Array = s[3] if kind == "place" else (s[1] if kind == "stand" else s[2])
			why = _go(room, Vector2i(int(sv[0]), int(sv[1])))
			if why != "":
				break
			if kind == "stand":
				continue
			room.player.face = Vector2(q - SiteBeam.cell_of(room.player.p)).angle()
			if kind == "place" and int(b.st.held) != int(s[2]):
				SiteBeam.turn(room)
			room.update_near()
			if kind == "turn" and b.st.cubes.has(q):
				SiteBeam.turn(room)          # a standing cube turns with the other button
				SiteBeam.step(room, 0.016)
				continue
			var want := "beam_" + kind
			var nr: Dictionary = room.near if room.near is Dictionary else {}
			if str(nr.get("kind", "")) != want or nr.get("q") != q:
				why = "%s %s: USE offers %s" % [kind, str(q), str(nr)]
				break
			room.interact()
			SiteBeam.step(room, 0.016)
		if why == "":
			why = "the console is out of reach"
			for d in Beam.STEPS:
				if not _way(b, SiteBeam.cell_of(room.player.p), b.c.console + d).is_empty():
					why = _go(room, b.c.console + d)
					room.update_near()
					room.interact()
					break
		ok(why == "" and bool(b.done), "%s: can be walked and worked to the end (%s)" % [b.ch.name, why])

func _go(room, to: Vector2i) -> String:
	var from: Vector2i = SiteBeam.cell_of(room.player.p)
	var way := _way(room.beam_st, from, to)
	if way.is_empty():
		return "no way from %s to %s" % [str(from), str(to)]
	for q in way:
		if not _walk_to(room, SiteBeam.at(q)):
			return "stopped at %s on the way to %s" % [str(room.player.p / 24.0), str(q)]
	return ""

## A door that shuts as you leave it, and a field you lift a cube beside,
## never hold you fast.
func test_beam_doorway():
	var room = _board(0)
	var b: Dictionary = room.beam_st
	var door := Vector2i(4, 4)
	b.st.cubes.erase(Vector2i(3, 4))
	for way in [Vector2(-1, 0), Vector2(1, 0)]:
		b.st.doors[door] = true
		room.player.p = SiteBeam.at(door)
		var free := true
		for _i in range(40):
			var was: Vector2 = room.player.p
			room.player.p = room.move(was, way * 1.5, 7.0)
			SiteBeam.step(room, 0.016)      # nothing lights its receiver: it shuts behind you
			free = free and not room.player.p.is_equal_approx(was)
		ok(free and not bool(b.st.doors[door]), "a door shutting behind you lets you walk on (%s)" % str(way))
		for _i in range(40):
			room.player.p = room.move(room.player.p, -way * 1.5, 7.0)
		ok(SiteBeam.cell_of(room.player.p) != door, "and a shut door still stops you")
	ok("Door 1 of 2 is locked" in SiteBeam.objective_text(room), "the objective names the locked door")
	room.player.p = SiteBeam.at(door + Vector2i(-1, 0))
	room.player.face = 0.0
	room.update_near()
	ok("Locked" in str(room.prompt), "and so does the door when you face it")
	var was_touch: bool = g.touch
	g.touch = true
	var pads: Array = g.ui.touch_ctrl.foot.buttons().map(func(x): return x[1])
	ok(pads.has("TURN") and not pads.has("FIRE"), "touch: a chamber has a TURN button and no trigger")
	ok(g.controls.prompt("reload") == "[TURN]" and g.controls.prompt("interact") == "[USE]", "touch: prompts name the buttons on the glass")
	g.touch = was_touch

func test_beam_contract():
	var m: Dictionary = g.ground.make_offer(false, "beam")
	ok(str(m.type) == "beam" and m.has("chamber"), "a beam contract carries its chamber")
	ok(not bool(m.illegal), "field engineering is legal work")
	ok(not m.has("mtwist") and not m.has("bonus"), "no combat twist or bonus on a safe job")
	var legal: Array = g.ground.offers("legal")
	ok(legal.size() >= 3, "the board still shows its three contracts")

# ------------------------------------------------------------------- durak

const SUNS := 0
const MOONS := 9
const COMETS := 27

## A game as you want it: your hand, the computer's, the pack (its first card
## is the trump) and who attacks. The rest has been thrown away.
static func dealt(d, mine: Array, its: Array, pack: Array, trump: int, attacker := 0):
	d.deal()
	d.hands = [mine.duplicate(), its.duplicate()]
	d.shown = [[], []]
	d.deck = pack.duplicate()
	d.gone = range(36).filter(func(c): return not (mine + its + pack).has(c))
	d.trump = trump
	d.attacker = attacker

func test_durak_rules():
	var d = Durak.new()
	d.rng.seed = 5
	d.deal()
	ok(d.hands[0].size() == 6 and d.hands[1].size() == 6 and d.deck.size() == 24 and d.trump == Durak.suit(d.deck[0]), "six cards each, and the bottom one names the trumps")
	ok(d.beats(SUNS + 3, SUNS + 2) and not d.beats(SUNS + 1, SUNS + 2), "a higher card of the suit beats")
	d.trump = 1
	ok(d.beats(MOONS, SUNS + 8) and not d.beats(COMETS + 8, SUNS), "any trump beats the other suits, and nothing else does")
	# attack a six, beaten by a seven; a six or a seven may follow
	var pack := [MOONS + 5, 18, 19, 20, 21, 22, 23, 24]
	dealt(d, [SUNS, COMETS, COMETS + 1, SUNS + 8], [SUNS + 1, COMETS + 2, COMETS + 3, MOONS + 1], pack, 1)
	ok(d.play(SUNS) and d.turn() == 1 and d.moves() == [SUNS + 1, MOONS + 1, Durak.PASS], "it may beat the six with its suit, a trump, or take it")
	ok(d.play(SUNS + 1) and d.moves() == [COMETS, COMETS + 1, Durak.PASS], "you may go on with the ranks on the table")
	ok(not d.play(SUNS + 8), "and with nothing else")
	d.play(Durak.PASS)
	ok(d.last == "beaten" and d.attacker == 1 and d.gone.has(SUNS) and d.hands[0].size() == 6 and d.hands[1].size() == 6, "beaten cards go, hands fill up, and the other attacks")
	# taking them
	dealt(d, [SUNS, COMETS, SUNS + 8], [SUNS + 1, COMETS + 2, COMETS + 3], pack, 1)
	d.play(SUNS)
	d.play(Durak.PASS)
	ok(d.taking and d.turn() == 0 and d.moves() == [COMETS, Durak.PASS], "who takes may be thrown more of the same rank")
	d.play(COMETS)
	d.play(Durak.PASS)
	ok(d.last == "taken" and d.attacker == 0 and d.hands[1].has(SUNS) and d.hands[1].has(COMETS) and d.shown[1].size() == 2, "it takes the lot, and you attack again")
	# the end
	dealt(d, [SUNS + 8], [SUNS, COMETS], [], 1)
	d.play(SUNS + 8)
	d.play(Durak.PASS)
	ok(d.result == 0 and d.moves().is_empty(), "out of cards with the pack gone: you win")
	dealt(d, [SUNS], [SUNS + 1], [], 1)
	d.play(SUNS)
	d.play(SUNS + 1)
	ok(d.result == 2, "both out at once is a draw")

func test_durak_computer():
	var d = Durak.new()
	d.rng.seed = 9
	var bad := 0
	var torn := 0
	var ended := 0
	for i in range(30):
		d.deal()
		for n in range(400):
			if d.result != Durak.PASS:
				ended += 1
				break
			d.think("easy" if d.turn() == 0 else "normal")
			if not d.play(d.best):
				bad += 1
				break
			var e = Durak.new()
			if not e.unpack(JSON.parse_string(JSON.stringify(d.pack()))) or e.pack() != d.pack():
				torn += 1
	ok(bad == 0 and ended == 30, "thirty games come to an end by the rules")
	ok(torn == 0, "a save holds every one of their positions")
	var s: Dictionary = d.pack()
	s.gone = [3, 3]
	ok(not Durak.new().unpack(s), "and a save with a card missing is refused")
	# it knows what it saw and no more
	var pack := [MOONS + 5, 18, 19, 20, 21, 22, 23, 24]
	dealt(d, [SUNS, SUNS + 4, COMETS + 8, MOONS + 8], [SUNS + 1, COMETS + 2, COMETS + 3], pack, 1, 1)
	d.shown[0] = [SUNS]
	var held := {}
	for i in range(60):
		var o = d._deal_for(1)
		ok(o.hands[1] == d.hands[1] and o.hands[0].size() == 4 and o.hands[0].has(SUNS) and o.deck[0] == pack[0], "it deals itself in as it is") if i == 0 else null
		for c in o.hands[0]:
			held[c] = true
	ok(held.size() > 8, "the cards it has not seen could be anywhere, for all it knows")
	# many short slices, and it can be stopped
	d.think("hard")
	d.step(2000)
	ok(d.busy and d.deals > 0, "the hard one thinks on over many frames")
	var was: Dictionary = d.pack()
	d.step(2000)
	d.stop()
	ok(not d.busy and d.pack() == was, "without touching the cards")

func _asks(ship, p: Vector2) -> bool:
	var n = ship.near(p, false)
	return n != null and str(n.kind) == "cards" and not ship.blocked(Rect2(p - Vector2(5, 4), Vector2(10, 8)), p)

func test_durak_tables():
	var d = g.decor
	d.st().placed = []
	d.st().inv = {}
	ok(d.keys_in("furniture").has(CardTable.KEY), "the table is on sale with the furniture")
	var wi: int = g.base.base_wi()
	g.travel(wi)
	g.exchange._swap(g.exchange.BASE, {"wi": wi, "home": true, "label": "HOME BASE", "sub": ""})
	var node = g.exchange.node
	ok(node.stations.any(func(s): return str(s.kind) == "cards"), "the common room's game table can be played at")
	var r: Dictionary = node.first_room("quarters")
	var ui = node.decor_ui
	d.grant(CardTable.KEY)
	ui.hroom = int(r.id)
	var id := -1
	for y in range(r.rect.size.y):
		for x in range(r.rect.size.x):
			if id < 0:
				id = d.place(CardTable.KEY, ui.space(), x, y, 0, ui.ok_tile)
	ok(id >= 0, "it goes in a room of your base")
	var e: Dictionary = d.entry(id)
	var box: Rect2 = CardTable.Decor.solid(e, ui.tiles_of(e))
	var by := box.get_center() + Vector2(0, box.size.y * 0.5 + 8.0)
	var n = g.durak.near(ui, by)
	ok(n != null and str(n.kind) == "cards", "beside it you are asked to play")
	ok(g.durak.near(ui, by + Vector2(0, 90)) == null, "further off you are not")
	node.near = n
	node.interact()
	ok(node.modal is CardTable.Board, "using it deals you in")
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
	var piece: String = CardTable.PIECES[1]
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
	node.near = g.durak.near(ui, CardTable.Decor.solid(d.entry(id), ui.tiles_of(d.entry(id))).get_center())
	node.interact()
	ok(node.modal is CardTable.Board, "and is played at there")
	node.modal.close()
	d.st().placed = []
	d.st().inv = {}
	# the tables some ships carry
	var Decks = load("res://src/stations/ship_decks.gd")
	for k in CardTable.ABOARD:
		ok((Decks.all()[k].set as Array).any(func(q): return str(q[0]) == CardTable.ABOARD[k]), "the %s has its table" % k)
		for i in range(g.db.data.HULLS.size()):
			if str(g.db.hull(i).key) == k:
				g.S.hull_id = i
		g.exchange._swap(g.exchange.HANGAR, {"wi": 0, "bay": 0, "label": "TEST", "sub": ""})
		var spot: Vector2 = g.exchange.node.ship.boards[0]
		ok(range(24).any(func(i): return _asks(g.exchange.node.ship, spot + Vector2.from_angle(i * TAU / 24.0) * 32.0)), "and you can walk up to it and play")

func test_durak_screen():
	g.S.durak = g.durak.store_default()
	var b = CardTable.Board.new(g, null)
	g.add_child(b)
	ok(b.setting, "a new table asks how hard the computer should play")
	b.level = "easy"
	b.start()
	var pack := [MOONS + 5, 18, 19, 20, 21, 22, 23, 24]
	dealt(b.d, [SUNS, COMETS, COMETS + 1, SUNS + 8], [SUNS + 1, COMETS + 2, COMETS + 3, MOONS + 1], pack, 1)
	b.refresh()
	ok(b.cards[SUNS].up and not b.cards[SUNS + 1].up and not b.cards[18].up and b.cards[pack[0]].up, "you see your cards and the trump, not the computer's")
	ok(b.cards.all(func(k): return k.can == [SUNS, COMETS, COMETS + 1, SUNS + 8].has(k.c)), "and may play what you hold")
	b.tap(SUNS + 1)
	ok(b.d.table.is_empty(), "a card that isn't yours stays where it is")
	b.tap(SUNS)
	ok(b.d.table.size() == 1 and b.d.turn() == 1, "a tap plays one")
	for i in range(200):
		b._process(0.05)
		if b.my_move():
			break
	ok(b.my_move(), "the computer answers")
	var was: Dictionary = b.d.pack()
	b.close()
	# it is still there at the next table, and in a save
	g.S.durak = JSON.parse_string(JSON.stringify(g.S.durak))
	var b2 = CardTable.Board.new(g, null)
	g.add_child(b2)
	ok(not b2.setting and b2.d.pack() == was and b2.level == "easy", "the game waits for you")
	b2.again()
	b2.level = "hard"
	b2.resume()
	ok(b2.level == "easy" and b2.d.pack() == was, "and goes on if you think better of a new one")
	b2.close()
	# a win is counted once
	g.S.durak = g.durak.store_default()
	var b3 = CardTable.Board.new(g, null)
	g.add_child(b3)
	b3.start()
	dealt(b3.d, [SUNS + 8], [SUNS, COMETS], [], 1)
	b3.tap(SUNS + 8)
	for i in range(200):
		b3._process(0.05)
	ok(b3.d.result == 0 and g.durak.tally("normal") == [1, 0, 0] and not bool(g.S.durak.on), "a win is counted once")
	b3.close()
	# a crowded hand stays on the table, with room for what can be played
	var b4 = CardTable.Board.new(g, null)
	g.add_child(b4)
	b4.start()
	var many: Array = range(0, 9) + range(18, 36)
	dealt(b4.d, many, [MOONS, MOONS + 1], [], 1, 1)
	b4.d.play(MOONS)
	b4.refresh()
	ok(many.all(func(c): return b4.cards[c].to.x >= 0.0 and b4.cards[c].to.x + b4.cs.x <= b4.under.size.x), "twenty-seven cards fit in your hand")
	b4.close()
	g.S.durak = g.durak.store_default()
