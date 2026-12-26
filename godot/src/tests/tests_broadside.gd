extends RefCounted
## Broadside: hands of poker, a round, raising, hits, every special move, what an
## opponent is told, the tables, the match on the screen and the album. Run with tools/test.sh broadside.

const Rules := preload("res://src/broadside/rules.gd")
const Ships := preload("res://src/broadside/ships.gd")
const AI := preload("res://src/broadside/ai.gd")
const People := preload("res://src/broadside/people.gd")
const Lesson := preload("res://src/broadside/lesson.gd")
const Courts := preload("res://src/stations/deck_courts.gd")
const CardTable := preload("res://src/broadside/table.gd")
const Style := preload("res://src/ui/ui_style.gd")
const Album := preload("res://src/broadside/album.gd")
const AlbumPage := preload("res://src/broadside/album_page.gd")

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_hands, test_deal, test_round, test_raise, test_settle, test_moves, test_cards, test_opponents, test_matches, test_tables, test_station, test_screen, test_mouse, test_whole_screen, test_lesson, test_album, test_finds, test_album_page]

func ok(c: bool, what: String):
	t.ok(c, what)

func same(a: Array, b: Array) -> bool:
	var x := a.duplicate()
	var y := b.duplicate()
	x.sort()
	y.sort()
	return x == y

const MINE := ["mistral", "pirate.grapnel", "culverin", "claymore"]
const THEIRS := ["flint", "aurelia", "vharr.cradle", "worldbreaker"]

func match_(mine := MINE, theirs := THEIRS) -> Rules:
	var m := Rules.new()
	m.start(5, {"fleets": [mine, theirs]})
	return m

## "Kh 9s": the cards.
func cards(x: String) -> Array:
	return Array(x.split(" ")).map(func(c): return "hdcs".find(c.right(1)) * 13 + Rules.RANKS.find(c.left(-1)))

## All cards down as you say, a pair of cards a lane, and the raising to come.
func table_(board: String, mine: Array, theirs: Array, a := MINE, b := THEIRS) -> Rules:
	var m := match_(a, b)
	m.board = cards(board)
	m.laid = [mine.map(cards), theirs.map(cards)]
	m.phase = "raise"
	m.late = true
	return m

## Lay the first cards of the hand, or change none.
func lay(m: Rules) -> bool:
	return m.play({"k": "lay", "cards": m.hands[m.turn].slice(0, m.on().size())})

func calm(m: Rules):
	for i in range(2):
		m.play({"k": "raise", "ships": []})

## No raise from either side: the cards turn over.
func fire(m: Rules) -> Array:
	calm(m)
	return m.told.filter(func(e): return e[0] == "settle").map(func(e): return e[1])

func test_hands():
	var kind := func(x: String) -> int: return Rules.kind_of(Rules.score(cards(x)))
	var i := 0
	for x in ["Kh Ad 2c 3s 4h", "9h 9d 2c 3s 4h", "9h 9d 4c 4s 5h", "9h 9d 9c 4s 5h", "Ah 2d 3c 4s 5h", "2h 9h 4h Kh 5h", "9h 9d 9c 4s 4h", "9h 9d 9c 9s 5h", "9h 8h 7h 6h 5h"]:
		ok(kind.call(x) == i, "%s is %s" % [x, Rules.KINDS[i].to_lower()])
		i += 1
	ok(kind.call("10h Jd Qc Ks Ah") == 4 and kind.call("Qh Kd Ac 2s 3h") == 0, "an ace goes over a king or under a two, not round")
	var more := func(a: String, b: String) -> bool: return Rules.score(cards(a)) > Rules.score(cards(b))
	ok(more.call("6h 2d 3c 4s 5h", "Ah 2d 3c 4s 5h"), "the higher straight wins")
	ok(more.call("Ah Ad 3c 4s 5h", "Kh Kd Ac 4s 5h") and more.call("9h 9d Ac 4s 5h", "9c 9s Kc 4s 5h"), "pairs by rank, then by the other cards")
	ok(Rules.score(cards("9h 9d Ac 4s 5h")) == Rules.score(cards("9c 9s Ah 4d 5c")), "suits don't break a tie")

func test_deal():
	for sd in range(30):
		var m := Rules.new()
		m.start(sd)
		var had: Array = (m.fleets[0] + m.fleets[1]).map(func(s): return s.id) + m.spare
		if not same(had, Ships.ids()) or range(2).any(func(p): return m.fleets[p].map(func(s): return s.cls) != Ships.ORDER):
			ok(false, "each is dealt a ship of every size, seed %d" % sd)
			return
		m.play({"k": "pick", "ship": -1})
		m.play({"k": "pick", "ship": -1})
		if not same(m.all_cards(), range(52)) or m.hands[0].size() != 8 or m.hands[1].size() != 8 or m.board.size() != 3:
			ok(false, "a fair deal, seed %d" % sd)
			return
	ok(true, "three open cards, eight each, 52 different ones")
	var a := match_()
	var b := match_()
	ok(a.hands == b.hands and a.board == b.board, "the same seed deals the same match")
	var m := Rules.new()
	m.start(1)
	var old: Array = m.fleets[0].map(func(s): return s.id)
	var left: Array = m.spare.duplicate()
	ok(m.play({"k": "pick", "ship": 2}) and m.fleets[0][2].id == left[2] and m.spare[2] == old[2] and m.fleets[0][1].id == old[1], "a ship thrown back is another of its size")
	ok(m.play({"k": "pick", "ship": -1}) and m.phase == "first" and m.turn == 0 and m.round_ == 1, "then the first round is dealt")

func test_round():
	var m := match_()
	var h: Array = m.hands[0].duplicate()
	ok(not m.legal({"k": "change", "cards": h.slice(0, 4)}), "three discards at most")
	ok(m.play({"k": "change", "cards": h.slice(0, 3)}) and m.hands[0].size() == 8 and not m.hands[0].has(h[0]) and m.gone[0] == h.slice(0, 3), "three go, three new ones come")
	ok(not m.legal({"k": "change", "cards": []}), "once a round")
	ok(not m.legal({"k": "lay", "cards": m.hands[0].slice(0, 3)}), "every ship gets a card")
	ok(lay(m) and m.turn == 1 and m.hands[0].size() == 4 and m.view(1).laid[0].all(func(l): return l == [-1]), "yours lie hidden until they have laid theirs")
	ok(lay(m) and m.turn == 0 and m.phase == "raise" and not m.late and m.view(0).laid[1] == m.laid[1] and m.view(1).laid[0] == m.laid[0], "then both sides see them")
	calm(m)
	ok(m.phase == "second" and m.turn == 0 and m.late and not m.legal({"k": "change", "cards": []}), "after the raising comes turn two, without discards")
	lay(m)
	lay(m)
	ok(m.phase == "ready" and m.view(0).laid[1].all(func(l): return l[0] >= 0 and l[1] == -1), "the second card stays face down")
	m.play({"k": "ready"})
	ok(m.turn == 0 and m.phase == "raise", "then you may raise again")
	fire(m)
	ok(m.phase == "done" and m.view(0).laid[1] == m.laid[1], "at the end all cards turn over")
	ok(same(m.all_cards(), range(52)), "no card is lost")
	m.fleets[0][1].hull = 0
	var last: String = m.fleets[0][3].id
	ok(m.play({"k": "deal"}) and m.round_ == 2 and m.fleets[0][3].hull == 0 and m.fleets[0][2].id == last and m.live() == [0, 1, 2], "ships that are left close ranks")
	ok(lay(m) and m.log.back().cards.size() == 3, "and only those with somebody to fight get cards")

const PAIR := ["9h 2d", "Kh 9c", "2h 3d", "2c 3h"]      # on 9s Kd 6c: a pair, two pairs, nothing, nothing
const LESS := ["Ah 4d", "9d Jh", "2s 3s", "Ac Ad"]       # nothing, a pair, the same nothing, a pair

func test_settle():
	var m := table_("9s Kd 6c", PAIR, LESS)
	var r := fire(m)
	ok(r.size() == 4 and r[0].who == 0 and r[0].hits == [0, 1] and m.fleets[1][0].hull == 2, "the better hand hits once")
	ok(r[2].who == -1 and m.fleets[0][2].hull == 3 and m.fleets[1][2].hull == 3, "level hands both miss")
	ok(r[3].who == 1 and m.fleets[0][3].hull == 2, "and theirs hit you")
	m = table_("9s Kd 6c", PAIR, LESS)
	for i in range(3):
		m.fleets[1][i].hull = 1
	m.laid[0][2] = cards("6h 6d")
	fire(m)
	ok(m.over and m.winner() == 0 and m.sunk(0) == 3 and not m.legal({"k": "deal"}), "three sunk win")
	for q in [[0, 2, 1], [1, 1, -1], [2, 1, 0]]:      # hull left on each side's last ship, and who wins
		for p in range(2):
			for i in range(4):
				m.fleets[p][i].hull = 0 if i < 3 else q[p]
		ok(m.winner() == q[2], "both sank three: more sunk, then more hull, else you play on (%s)" % str(q))

func test_raise():
	var m := table_("9s Kd 6c", PAIR, LESS)
	ok(not m.legal({"k": "raise", "ships": [0, 0]}) and not m.legal({"k": "raise", "ships": [4]}) and not m.legal({"k": "answer", "fold": []}), "each battle once")
	ok(m.play({"k": "raise", "ships": [0, 1]}) and m.phase == "answer" and m.turn == 1 and m.asked == [0, 1], "you raise two, they answer")
	ok(not m.legal({"k": "answer", "fold": [2]}) and m.play({"k": "answer", "fold": [1]}) and m.turn == 1 and m.phase == "raise" and not m.can_raise(0) and not m.can_raise(1) and m.can_raise(3), "they fold one; then they may raise the others")
	m.play({"k": "raise", "ships": [3]})
	ok(m.turn == 0 and m.phase == "answer", "and you answer")
	m.play({"k": "answer", "fold": [3]})
	ok(m.fleets[1][0].hull == 1, "a raise that is met costs the loser two hits")
	ok(m.fleets[0][3].hull == 2 and m.fleets[1][1].hull == 2, "a fold costs one")
	ok(m.view(0).laid[1][1][1] == -1 and m.view(0).laid[1][0][1] >= 0, "and its cards stay hidden")
	m = table_("9s Kd 6c", PAIR, LESS)
	m.fleets[0][1].fx = "gun"
	m.play({"k": "raise", "ships": [1]})
	ok(m.phase == "raise" and m.turn == 1, "nobody folds against the big gun")
	# both turns
	m = match_()
	lay(m)
	lay(m)
	m.play({"k": "raise", "ships": [0, 1]})
	m.play({"k": "answer", "fold": [1]})
	m.play({"k": "raise", "ships": []})
	ok(m.late and m.on() == [0, 2, 3] and lay(m) and m.log.back().cards.size() == 3, "a battle that was folded gets no second card")
	lay(m)
	m.play({"k": "ready"})
	m.play({"k": "raise", "ships": [0]})
	m.play({"k": "answer", "fold": []})
	ok(m.stake(0) == 3, "raised in both turns, it is worth three")
	m = match_()
	lay(m)
	lay(m)
	m.play({"k": "raise", "ships": [0, 1, 2, 3]})
	m.play({"k": "answer", "fold": [0, 1, 2, 3]})
	ok(m.phase == "done" and range(4).all(func(i): return m.fleets[1][i].hull == 2), "with every battle folded the round is over")

func use(m: Rules, lane: int, at := -1) -> bool:
	return m.play({"k": "move", "ship": lane, "at": at})

func test_moves():
	var seen := {}
	var with_ := func(id: String) -> Rules:
		seen[id] = true
		var a := MINE.duplicate()
		a[Ships.ORDER.find(Ships.CARDS[id].cls)] = id
		return table_("9s Kd 6c", PAIR, LESS, a, ["pirate.flenser" if id != "pirate.flenser" else "flint"] + THEIRS.slice(1))
	var m: Rules = with_.call("mistral")
	ok(use(m, 0, 2) and m.fleets[0][2].id == "mistral" and m.laid[0][2] == cards("9h 2d") and m.fleets[0][0].id == "culverin", "Slip away: two of yours trade places, cards and all")
	ok(not m.legal({"k": "move", "ship": 1, "at": 0}) and m.why_not(0, 2).contains("once a match"), "one move a round, each once a match")
	m = with_.call("flint")
	ok(use(m, 0) and m.laid[1][0][0] != cards("Ah")[0] and m.laid[1][0][1] == cards("4d")[0], "Bomb run: their open card is another one")
	m = with_.call("pirate.flenser")
	ok(use(m, 0) and m.laid[0][0] == cards("Ah 2d") and m.laid[1][0] == cards("9h 4d"), "Steal: the open cards change hands")
	m = with_.call("pirate.grapnel")
	ok(use(m, 1, 3) and m.fleets[1][1].id == "worldbreaker" and m.laid[1][1] == cards("Ac Ad"), "Hook: another ship of theirs in front of it")
	m = with_.call("hunter.headsman")
	ok(m.view(0).laid[1][0][1] == -1 and use(m, 1) and m.view(0).laid[1] == m.laid[1] and m.view(1).laid[0][0][1] == -1, "Hunt: you see all their cards, they don't see yours")
	m = with_.call("aurelia")
	ok(use(m, 1, 1) and m.board == cards("9s Kh 6c") and m.laid[0][1] == cards("Kd 9c"), "Trade: its open card for one on the table")
	m = with_.call("culverin")
	m.laid[0][2] = cards("6h 6d")
	use(m, 2)
	fire(m)
	ok(m.fleets[1][2].hull == 1, "Big gun: two hits")
	m = with_.call("pirate.gallowglass")
	var before: int = m.score_of(0, 2, [m.laid[0][2][0], m.pack[0]])
	ok(use(m, 2) and m.laid[0][2][0] == cards("2h")[0] and m.score_of(0, 2) >= before and m.gone[0].size() == 3 and m.view(1).laid[0][2][1] == -1, "Smuggle: another face-down card, the best of three")
	m = with_.call("vharr.cradle")
	var was: int = m.score_of(0, 2)
	ok(use(m, 2) and m.fleets[0][2].more.size() == 2 and m.score_of(0, 2) >= was, "Hatch: two more cards, the best two count")
	m = with_.call("worldbreaker")
	ok(use(m, 3, 0) and m.board[0] != cards("9s")[0] and m.board.slice(1) == cards("Kd 6c"), "Smash: another open card")
	m = with_.call("titan.vharr")
	was = m.score_of(0, 3)
	ok(use(m, 3) and m.score_of(0, 3) == was + Rules.KIND, "Devour: one kind better")
	m = with_.call("claymore")
	m.laid[0][3] = cards("6h 6d")
	use(m, 3)
	fire(m)
	ok(m.fleets[1][3].hull == 2 and m.fleets[1][2].hull == 2, "Broadside: the ship beside is hit as well")
	ok(same(seen.keys(), Ships.ids()), "every ship's move is tried here")
	m = match_(["flint", "hunter.headsman", "pirate.gallowglass", "titan.vharr"])
	var none := func() -> bool: return range(4).all(func(i): return not m.can_move(0, i))
	var was_none: bool = none.call()
	lay(m)
	lay(m)
	ok(was_none and none.call() and m.why_not(0, 0).contains("all cards"), "no moves before all cards are down")

func test_cards():
	var names := {}
	var drawn: Dictionary = preload("res://src/broadside/ship_art.gd").index()
	ok(Ships.ids().size() == 12 and Ships.ORDER.all(func(c): return Ships.of(c).size() == 3), "twelve ships, three of every size")
	for i in Ships.ids():
		var c := Ships.card(i)
		if not drawn.has(i) and not ResourceLoader.exists("res://assets/voxel/%s.png" % c.model):
			ok(false, "%s has its model %s" % [i, c.model])
		if not Style.has_icon(str(c.icon)):
			ok(false, "%s has its icon" % i)
		if c.words == "" or c.text == "" or names.has(c.name) or names.has(c.short):
			ok(false, "%s reads well: %s" % [i, c])
		names[c.name] = true
		names[c.short] = true

## An opponent is given nothing a player could not know.
func test_opponents():
	var ai := AI.new()
	var m := Rules.new()
	m.start(3)
	for q in range(200):
		if m.over:
			break
		var p: int = m.turn
		var v: Rules = m.view(p)
		var hid: Array = m.pack + m.hands[1 - p] + m.gone[1 - p]
		for i in range(m.laid[1 - p].size()):
			for n in range(m.laid[1 - p][i].size()):
				if not m.sees(p, i, n):
					hid.append(m.laid[1 - p][i][n])
		if not v.hands[1 - p].is_empty() or not v.pack.is_empty() or not v.gone[1 - p].is_empty() or not v.log.is_empty() or v.seed_ != 0 or v.all_cards().any(func(c): return hid.has(c)):
			ok(false, "nothing hidden shows (%s)" % m.phase)
			return
		ai.think(v, "casual")
		ai.step(10000000)
		m.play(ai.best)
	ok(m.over, "a whole match with nothing shown that a player can't see")

## Whole matches: always legal, all 52 cards there, an end, and the same again from a save.
func test_matches():
	var i := 0
	var wins := [0, 0]
	for lv in [["regular", "casual"], ["veteran", "casual"], ["master", "casual"]]:
		for sd in range(5 if lv[0] != "master" else 2):
			var m := Rules.new()
			m.start(900 + i)
			i += 1
			var ai := [AI.new(), AI.new()]
			ai[0].rng.seed = i
			ai[1].rng.seed = i + 50
			while not m.over:
				var p: int = m.turn
				ai[p].think(m.view(p), lv[p], AI.WAYS.keys()[i % AI.WAYS.size()])
				while not ai[p].step(100000):
					pass
				if not m.play(ai[p].best):
					ok(false, "%s plays by the rules in %s: %s" % [lv[p], m.phase, ai[p].best])
					return
				if m.phase != "pick" and not same(m.all_cards(), range(52)):
					ok(false, "no card goes missing")
					return
			var again := Rules.new()
			ok(again.load_(JSON.parse_string(JSON.stringify(m.save()))) and again.over and again.result() == m.result(), "%s against %s: %d rounds, and the same from a save" % [lv[0], lv[1], m.round_])
			if m.winner() >= 0:
				wins[m.winner()] += 1
	ok(wins[0] > wins[1], "the better player mostly beats the casual one (%d to %d)" % wins)

func _asks(ship, p: Vector2) -> bool:
	var n = ship.near(p, false)
	return n != null and str(n.kind) == "cards" and not ship.blocked(Rect2(p - Vector2(5, 4), Vector2(10, 8)), p)

func test_tables():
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
	var n = g.broadside.near(ui, by)
	ok(n != null and str(n.kind) == "cards", "beside it you are asked to play")
	ok(g.broadside.near(ui, by + Vector2(0, 90)) == null, "further off you are not")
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
	node.near = g.broadside.near(ui, CardTable.Decor.solid(d.entry(id), ui.tiles_of(d.entry(id))).get_center())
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

## A table in the court of every great station, somebody at it, and a way to it.
func test_station():
	var ex = g.exchange
	var seen := {}
	var none: Array = []
	var tables: Array = []
	for key in ["crossroads", "kepler", "glacier"]:
		var o := {"wi": g.db.capital_planet(g.db.system_by_key(key)), "label": "X", "sub": ""}
		ex._swap(ex.SCENE, o)
		var room = ex.node
		var ct = room.court
		seen[key] = ct.host
		tables.append(room.corners.groups.size())
		if ct.cards_at == Vector2.INF:
			none.append(key)
			continue
		room.player.p = ct.cards_at + Vector2(0, 24)
		room.update_near()
		if not (room.near is Dictionary and room.near.get("cards", false)) or room.blocked(room.player.p, 6.0):
			none.append(key)
			continue
		if seen.size() == 1:
			room.interact()
			ok(room.modal is CardTable.Board and room.modal.over_.who == ct.host and room.modal.hosts.size() == 2, "stepping up to it deals you in with whoever sits there")
			room.modal.close()
	ok(tables.min() >= 2, "and more tables with people round them %s" % [tables])
	ok(seen.size() == 3 and none.is_empty(), "stations have a table you can walk up to %s, not %s" % [seen, none])

func _run(b, s: float):
	for i in range(int(s / 0.05)):
		b._process(0.05)

## Let time pass until you may do something.
func _until(b):
	for i in range(1200):
		b._process(0.05)
		if b.my_move() or b.ended:
			return

func test_screen():
	g.S.broadside = g.broadside.store_default()
	g.S.credits = 1000.0
	var b = CardTable.Board.new(g, null)
	g.add_child(b)
	ok(b.m == null and b.over_ != null, "a table asks who you play")
	b.deal("oda", 250, 12)
	ok(int(g.S.credits) == 750 and bool(g.S.broadside.on), "what you put on it is paid at once")
	ok(b.draft != null and b.views == [[], []] and b.draft.views.size() == 4, "first the ships are dealt")
	var had: Array = b.m.fleets[0].map(func(s): return s.id)
	b.draft.tap(1)
	b.draft.tap(3)
	ok(b.draft.back == 3 and b.acts()[0][0] == "Throw it back", "you may throw one back")
	b.acts()[0][2].call()
	_until(b)
	ok(b.draft == null and b.m.fleets[0][3].id != had[3] and b.m.fleets[0][0].id == had[0] and b.doing() == "change", "the round begins with your discards")
	ok(b.m.hands[0].all(func(c): return b.cards[c].up) and b.m.board.all(func(c): return b.cards[c].up) and b.m.hands[1].all(func(c): return not b.cards[c].up) and b.m.pack.all(func(c): return not b.cards[c].up), "you see your cards and the open ones, not theirs or the pack")
	for i in range(4):
		b.tap(b.hand_order(0)[i])
	ok(b.picks.size() == 3 and b.note_t > 0.0, "you hold up three, a fourth is refused")
	b.acts()[0][2].call()
	_until(b)
	ok(b.doing() == "lay" and b.acts()[0].is_empty(), "then the cards go behind the ships")
	b.tap_ship(b.views[0][0])
	ok(b.over_ != null, "a ship with no card held up shows itself")
	b.done_page()
	var c: int = b.hand_order(0)[0]
	b.tap(c)
	b.views[0][2].pressed.emit()
	ok(b.pend[2] == c and b.over_ == null and not b.hand_order(0).has(c), "a card, then a ship, puts it there")
	b.tap(c)
	ok(b.pend[2] == -1 and b.hand_order(0).has(c), "a tap on it takes it back")
	b.fill()
	ok(b.full() and not b.acts()[0].is_empty(), "or they are filled for you")
	b.acts()[0][2].call()
	_until(b)
	ok(b.m.phase == "raise" and b.m.laid[1].all(func(l): return b.cards[l[0]].up), "they answer, and you see their first cards")
	var was: Array = [b.m.hands.duplicate(true), b.m.laid.duplicate(true), b.m.log.size()]
	b.close()
	g.S.broadside = JSON.parse_string(JSON.stringify(g.S.broadside))
	b = CardTable.Board.new(g, null)
	g.add_child(b)
	ok(b.m != null and [b.m.hands, b.m.laid, b.m.log.size()] == was and b.who == "oda", "the match waits for you, also in a save")
	ok(int(g.S.credits) == 750, "and is not paid for twice")
	b.wait = 0.0
	ok(b.can_bet(0) and b.acts()[0][0] == "Don't raise", "you may raise")
	b.bet(0)
	b.bet(2)
	b.bet(2)
	ok(b.bets == [0] and b.acts()[0][0] == "Raise 1 battle", "a tap raises a battle, another takes it back")
	for i in range(4000):
		b._process(0.05)
		if b.my_move():
			if b.m.phase == "raise" and b.m.late or b.m.phase == "done":
				break
			if b.doing() == "lay":
				b.fill()
			b.acts()[0][2].call()
	ok(b.m.log.any(func(q): return q.k == "raise" and q.ships == [0]), "and it is played")
	ok(b.m.phase == "done" or b.m.laid[1].all(func(l): return l.size() < 2 or not b.cards[l[1]].up), "their second cards stay face down")
	# play it out
	var turned := false
	for i in range(40000):
		b._process(0.05)
		if not b.shows.is_empty() and not b.open_.is_empty():
			turned = turned or b.cards[b.m.laid[1][b.open_[0]][1]].up
		if b.my_move():
			if b.doing() == "lay":
				b.fill()
				b._lay()
			else:
				b.acts()[0][2].call()
		if b.ended:
			break
	ok(b.ended and b.m.over and turned, "round after round the cards turn over, to an end")
	ok(range(2).all(func(p): return range(4).all(func(i): return b.views[p][i].hull == b.m.fleets[p][i].hull)), "and the ships show the hits they took")
	var w: int = b.m.winner()
	ok(int(g.S.credits) == [1250, 750, 1000][w], "the winner takes both stakes")
	ok(g.broadside.tally("oda").count(1) == 1 and not bool(g.S.broadside.on), "and it is counted once")
	b._finish()
	g.broadside.count(0)
	ok(int(g.S.credits) == [1250, 750, 1000][w], "never paid twice")
	b.deal("pip", 0)
	b.resign()
	ok(g.broadside.tally("pip") == [0, 1, 0], "to resign is to lose")
	b.close()
	g.S.broadside = {"game": {"seed": 1, "log": []}, "on": true, "stake": 50, "who": "pip", "deck": "galactic", "tally": {}, "cards": {}, "fresh": ["talon", "flint"]}
	g.S.credits = 0.0
	b = CardTable.Board.new(g, null)
	g.add_child(b)
	ok(b.m == null and int(g.S.credits) == 50 and g.S.broadside.fresh == ["flint"], "a match under the old rules is off, and your money back")
	b.close()
	g.S.broadside = g.broadside.store_default()

func _mouse(b, at: Vector2, down = null, held := false):
	var e: InputEventMouse
	if down == null:
		e = InputEventMouseMotion.new()
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	else:
		e = InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	e.position = at
	e.global_position = at
	b.get_viewport().push_input(e, true)

func _click(b, at: Vector2):
	_mouse(b, at)
	_mouse(b, at, true)
	_mouse(b, at, false)

## From one place to another, as a hand does it: in small steps.
func _move(b, from: Vector2, to: Vector2, held := false):
	for i in range(1, 41):
		_mouse(b, from.lerp(to, i / 40.0), null, held)

func test_mouse():
	g.S.broadside = g.broadside.store_default()
	var over := CanvasLayer.new()
	over.layer = 120
	g.add_child(over)
	var b = CardTable.Board.new(g, null)
	over.add_child(b)
	b.over_.hide()                   # it is gone a frame later only
	b._close_page()
	b.m = match_(["mistral", "hunter.headsman", "culverin", "worldbreaker"])
	b._seat()
	b.layout()
	var still := func():
		b.wait = 0.0
		b.place(true)
		b._words()
	still.call()
	var mid := func(c: Control) -> Vector2: return c.get_global_transform() * (c.size * 0.5)
	var low := func(c: Control) -> Vector2: return c.get_global_transform() * (c.size * Vector2(0.2, 0.9))      # a ship below its cards
	var h: Array = b.hand_order(0)
	_click(b, mid.call(b.cards[h[0]]))
	_move(b, mid.call(b.cards[h[0]]), low.call(b.views[0][0]))
	ok(b.picks == [h[0]] and b.cards.all(func(c): return not c.held), "a click holds a card up, and it stays when the mouse moves on")
	_click(b, mid.call(b.btns.go))
	ok(b.m.gone[0] == [h[0]] and b.m.changed, "Discard throws it away")
	still.call()
	h = b.hand_order(0)
	_click(b, mid.call(b.cards[h[1]]))
	_click(b, low.call(b.views[0][0]))
	ok(b.pend[0] == h[1], "a card and a ship")
	still.call()
	h = b.hand_order(0)
	var from: Vector2 = mid.call(b.cards[h[2]])
	_mouse(b, from, true)
	_move(b, from, low.call(b.views[0][1]), true)
	ok(b.cards[h[2]].held, "a card can be dragged")
	_mouse(b, low.call(b.views[0][1]), false)
	ok(b.pend[1] == h[2] and b.cards.all(func(c): return not c.held), "onto a ship")
	still.call()
	b.drag = {}
	from = mid.call(b.cards[h[2]])
	_mouse(b, from, true)
	_move(b, from, low.call(b.views[0][0]), true)
	_mouse(b, low.call(b.views[0][0]), false)
	ok(b.pend[0] == h[2] and b.pend[1] >= 0, "and from one ship to another: they trade")
	still.call()
	b.drag = {}
	_click(b, mid.call(b.cards[h[2]]))
	ok(b.pend[0] == -1, "a click on a laid card takes it back")
	still.call()
	_click(b, mid.call(b.btns.alt))
	still.call()
	_click(b, mid.call(b.btns.go))
	ok(b.m.turn == 1 and b.m.laid[0].all(func(l): return l.size() == 1), "Fill for me, then Done")
	lay(b.m)
	still.call()
	var first: Array = b.m.laid[0].map(func(l): return l[0])
	calm(b.m)
	b.fill()
	b._lay()
	lay(b.m)
	b.m.play({"k": "ready"})
	still.call()
	b.special(0)
	still.call()
	ok(b.aiming == 0 and b.aim_at() == "mine", "a special move asks for its target")
	_click(b, low.call(b.views[0][2]))
	ok(b.m.fleets[0][2].id == "mistral" and b.m.laid[0][2][0] == first[0] and b.views[0][2].s.id == "mistral" and b.aiming < 0, "and a click gives it one")
	still.call()
	b.m.moved[0] = false
	still.call()
	b.special(3)
	still.call()
	var was: int = b.m.board[1]
	_click(b, mid.call(b.cards[was]))
	ok(b.m.board[1] != was, "an open card can be the target too")
	still.call()
	_click(b, mid.call(b.btns.bet1))
	ok(b.bets == [1], "a click on what lies under a ship raises its battle")
	b.inspect(b.views[0][0])
	_click(b, Vector2(6, 6))
	ok(b.over_ == null, "a click beside a page puts it away")
	b.close()
	over.queue_free()
	g.S.broadside = g.broadside.store_default()

func test_whole_screen():
	var Notch := load("res://src/broadside/notch.gd")
	ok(Notch.parse("47 47 21 844", Vector2(1688, 780)) == Vector3(94, 94, 42), "it keeps clear of a phone's notch and bar")
	ok(Notch.parse("0 0 0 1440", Vector2(1440, 800)) == Vector3.ZERO and Notch.parse("null", Vector2(1440, 800)) == Vector3.ZERO, "where there is none it takes nothing")
	var b = CardTable.Board.new(g, null)
	g.add_child(b)
	ok(b.cloth.size == b.get_viewport_rect().size, "the cloth covers the whole screen")
	b.close()

func test_lesson():
	g.S.broadside = g.broadside.store_default()
	var b = CardTable.Board.new(g, null)
	g.add_child(b)
	b.teach()
	var said := {}
	for i in range(40000):
		_until(b)
		if b.ended:
			break
		said[b.lesson.words()] = true
		if b.doing() == "lay":
			b.fill()
			said[b.lesson.words()] = true
			b._lay()
		else:
			b.acts()[0][2].call()
	ok(["change", "1lay", "1full", "1raise", "2lay", "2full", "2raise", "done"].all(func(k): return said.has(Lesson.SAY[k])), "the lesson says what to do at every step of the first round")
	var m := Lesson.deal()
	ok(same(m.hands[0], cards("9h 9s Ks Jc 10d 2h 3c 5s")) and same(m.board, cards("Kh 9d 8c")), "you hold the cards it speaks of")
	ok(b.ended and bool(g.S.broadside.taught) and not bool(g.S.broadside.on) and g.broadside.tally("pip") == [0, 0, 0], "then a match of your own, which counts for nothing")
	b.close()
	g.S.broadside = g.broadside.store_default()

# ------------------------------------------------------------ the album

func _album():
	g.S.broadside = g.broadside.store_default()
	g.S.broadside.luck = 4242
	return g.broadside.album

## What you own, and that a match, a pack and a save each give it once.
func test_album():
	var al = _album()
	ok(al.count(Ships.ids()) == 0 and al.owned("flint").is_empty() and al.look("flint") == "standard", "a new album is empty")
	var c: Dictionary = al.give("flint", "foil")
	ok(c.new and c.spare == 0 and al.has("flint") and al.look("flint") == "foil", "a card goes in, and its edition is on the table")
	var cr := float(g.S.credits)
	c = al.give("flint", "foil")
	ok(c.spare == Album.SPARE and float(g.S.credits) == cr + Album.SPARE and al.owned("flint").size() == 1, "one you have is worth %d cr and isn't kept twice" % Album.SPARE)
	al.set_look("flint", "legendary")
	ok(al.look("flint") == "foil", "an edition you lack can't be chosen")
	al.give("flint", "standard")
	al.set_look("flint", "standard")
	ok(al.look("flint") == "standard" and al.owned("flint") == ["standard", "foil"], "you choose which one you play with")
	# a match pays once, and only a win
	var tb = g.broadside
	for w in [0, 1, -1]:
		_album()
		tb.open("tamsin", 0, 9)
		tb.count(w)
		var n: int = tb.prize.size()
		ok(n == (2 if w == 0 else 0), "%s gives %d cards" % [["a win", "a loss", "a draw"][w], n])
		tb.count(w)
		ok(tb.prize.is_empty(), "and nothing more for the same match")
		if w == 0:
			ok(al.has(Album.SIGNED.tamsin, "signed"), "the first win against somebody is signed")
			tb.open("tamsin", 0, 9)
			tb.count(0)
			ok(tb.prize.size() == 1 and tb.prize[0].ed != "signed", "the second is not")
	# packs
	al = _album()
	g.S.credits = Album.PACK - 1.0
	ok(al.buy().is_empty() and float(g.S.credits) == Album.PACK - 1.0, "no pack without the money")
	g.S.credits = float(Album.PACK)
	var luck: int = al.st().luck
	var one: Array = al.buy()
	ok(one.size() == 3, "three cards in a pack")
	al = _album()
	g.S.credits = float(Album.PACK)
	al.st().luck = luck
	ok(str(al.buy()) == str(one), "loading the game again gives the same pack")
	# nothing in it changes a match
	al = _album()
	var a := Rules.new()
	a.start(77)
	for id in Ships.ids():
		al.give(id, "legendary")
	var b := Rules.new()
	b.start(77)
	ok(JSON.stringify(a.save()) == JSON.stringify(b.save()), "owning every card changes nothing in a match")
	# through a save, and from one made before there was an album
	var s = JSON.parse_string(JSON.stringify(g.S.broadside))
	g.S.broadside = s
	ok(al.count(Ships.ids()) == Ships.ids().size() and al.look("flint") == "legendary", "the album comes back from a save")
	var old: Dictionary = g.S.duplicate(true)
	old.broadside = {"game": {}, "on": false, "who": "oda", "tally": {"oda": [1, 0, 0]}}
	g.stores.migrate(old, int(old.get("version", 0)))
	ok(old.broadside.cards == {} and old.broadside.beaten == [] and int(old.broadside.tally.oda[0]) == 1, "an older save gets an empty album and keeps the rest")
	for e in Album.EDITIONS:
		var from: bool = e in ["standard", "signed", "cup"] or Album.FROM.values().any(func(f): return f.has(e))
		ok(from, "%s cards can be found" % e)
	for w in Album.SIGNED:
		ok(People.LIST.has(w) and Ships.has(Album.SIGNED[w]), "%s has a card to sign" % w)
	var sum := [0, 0, 0, 0, 0]
	for id in Ships.ids():
		sum[Album.rarity(Ships.card(id))] += 1
	ok(sum.min() >= 1, "ships in every rarity: %s" % str(sum))
	_album()

## Cards out in space: the right ones, not too many.
func test_finds():
	var al = _album()
	ok(Album.of_ship({"who": "rust", "cls": "frigate"}) .size() == 12, "a Clan frigate holds any card")
	ok(Album.of_ship({"who": "rust", "cls": "fighter", "crew": "pirate"}).all(func(x): return Ships.card(x).brand == "Pirates"), "pirates hold pirate cards")
	ok(Album.of_ship({"who": "rust", "cls": "fighter", "hunter": true}) == ["hunter.headsman"], "a bounty hunter holds a Headsman")
	ok(Album.of_ship({"who": "player", "cls": ""}).is_empty() and Album.of_ship({"who": "rust", "cls": "pdturret"}).is_empty(), "guns and you hold none")
	for i in range(200):             # one long battle
		al._on_destroyed({"who": "vharr", "cls": "fighter", "by": "you"})
	var n: int = al.st().cards.size()
	ok(n == 1 and (al.has("vharr.cradle") or al.has("titan.vharr")), "a long battle holds one card")
	al = _album()
	al._on_destroyed({"who": "vharr", "cls": "corvette", "by": ""})
	ok(al.st().cards.is_empty(), "what others destroy is not yours")
	var got := 0
	for i in range(400):
		if not al._maybe(Album.JOB, "job", []).is_empty():
			got += 1
	ok(got > 70 and got < 130, "about one contract in four holds a card (%d of 400)" % got)
	al = _album()
	var eds := {}
	for i in range(1500):
		var c: Dictionary = al.draw("pack", [], 1.0)
		eds[c.ed] = int(eds.get(c.ed, 0)) + 1
	ok(eds.standard > eds.foil and eds.foil > eds.get("legendary", 0), "special editions are rarer: %s" % str(eds))
	_album()

func test_album_page():
	var al = _album()
	var b = CardTable.Board.new(g, null)
	g.add_child(b)
	b.setup()
	b.album_page()
	var p = b.over_
	ok(p is AlbumPage, "the album opens from the table")
	for way in AlbumPage.SORTS:
		if way[0] == "looks":
			continue
		var all := {}
		for q in p.groups(way[0]):
			for id in q[1]:
				all[id] = true
		ok(all.size() == Ships.ids().size(), "sorted by %s, every ship is somewhere" % str(way[1]).to_lower())
	ok(not al.open(Album.BACKS, 1) and al.open(Album.BACKS, 0), "other card backs wait for a larger collection")
	al.choose("back", 1)
	ok(al.chosen("back") == 0, "and can't be chosen before")
	for e in Album.EDITIONS:
		al.give("flint", e)
	for way in AlbumPage.SORTS:
		p.by = way[0]
		p.build()
		var need: Vector2 = p.frame.get_combined_minimum_size()
		ok(need.x <= minf(p.size.x - 16.0, 1080.0) + 0.5, "sorted by %s, the page fits the screen (%d of %d)" % [str(way[1]).to_lower(), need.x, p.size.x])
	p.card = "flint"
	p.build()
	var rows: Array = p.frame.find_children("*", "Button", true, false).filter(func(x): return Album.EDITIONS.values().any(func(e): return x.text.begins_with(e[0] + "\n")))
	ok(rows.size() == Album.EDITIONS.size(), "ten editions to choose from (%d)" % rows.size())
	for id in Ships.ids():
		for e in Album.EDITIONS:
			al.give(id, e)
	ok(range(Album.BACKS.size()).all(func(i): return al.open(Album.BACKS, i)) and range(Album.FELTS.size()).all(func(i): return al.open(Album.FELTS, i)), "a full album opens them all")
	al.choose("back", 6)
	b.dress()
	ok(al.chosen("back") == 6 and Album.BACKS.size() == CardTable.Board.Card.BACK_AT.size(), "every back has its picture")
	rows[2].pressed.emit()
	ok(al.look("flint") == "holo", "a tap chooses one")
	p.card = ""
	g.S.credits = 1000.0
	p.build()
	p._pack_button().pressed.emit()
	ok(p.got.size() == 3 and float(g.S.credits) < 1000.0, "a pack opens on the page")
	b.close()
	b.queue_free()
	_album()
