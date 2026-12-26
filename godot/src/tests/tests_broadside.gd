extends RefCounted
## Broadside: the 52 cards, what a ship takes, the orders of a turn,
## firing, discards, the last hands, every ability, who wins, what an opponent is told, the tables and the
## match on the screen. Run with tools/test.sh broadside.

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
const H := 0                     # suits: add the rank less two
const D := 13
const C := 26
const S := 39

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_deal, test_pick, test_ships_take, test_orders, test_fire, test_discard, test_swap, test_endgame, test_winner, test_abilities, test_cards, test_opponents, test_matches, test_tables, test_station, test_screen, test_mouse, test_whole_screen, test_lesson, test_album, test_finds, test_album_page]

func ok(c: bool, what: String):
	t.ok(c, what)

func same(a: Array, b: Array) -> bool:
	var x := a.duplicate()
	var y := b.duplicate()
	x.sort()
	y.sort()
	return x == y

## A match with plain ships and the hands and pack you ask for: the pack is
## given in the order it is drawn.
func match_(mine: Array, theirs: Array, pack: Array, ab := [["plain", 0, 10], ["plain", 0, 10], ["plain", 0, 10]]) -> Rules:
	var m := Rules.new()
	m.start(5, "galactic", {"first": 0})
	for p in range(2):
		m.fleets[p] = []
		for i in range(3):
			var s := Rules.Ship.new()
			s.id = "skiff"
			s.ab = ab[i][0] if p == 0 else "plain"
			s.n = ab[i][1] if p == 0 else 0
			s.base = ab[i][2] if p == 0 else 10
			s.suit = 0
			m.fleets[p].append(s)
	m.hands = [mine.duplicate(), theirs.duplicate()]
	m.pack = pack.duplicate()
	m.pack.reverse()
	return m

## Play cards, and leave the turn at that.
func put(m: Rules, ship: int, cards: Array) -> bool:
	var p: int = m.turn
	var did: bool = m.play({"k": "play", "cards": cards, "ship": ship})
	if did and m.turn == p and m.can_pass():
		m.play({"k": "pass", "cards": []})
	return did

func shoot(m: Rules, ship: int, card := -1) -> bool:
	return m.play({"k": "fire", "cards": [], "ship": ship, "card": card})

func dump(m: Rules, cards: Array) -> bool:
	return m.play({"k": "dump", "cards": cards})

func test_deal():
	var sum := 0
	for c in range(52):
		sum += Rules.value(c)
	ok(sum == 416 and Rules.value(12) == 14 and Rules.value(0) == 2, "an ace is worth 14, and the pack 416")
	for sd in range(30):
		var m := Rules.new()
		m.start(sd)
		var all := m.all_cards()
		all.sort()
		if all != range(52) or m.hands[0].size() != 5 or m.hands[1].size() != 5 or m.fleets[0].size() != 4 or m.fleets[1].size() != 4:
			ok(false, "a fair deal, seed %d" % sd)
			return
	ok(true, "52 different cards, five each, four ships each")
	var a := Rules.new()
	var b := Rules.new()
	a.start(77, "outlaw")
	b.start(77, "outlaw")
	ok(a.hands == b.hands and a.fleets[1][2].id == b.fleets[1][2].id and a.first == b.first, "the same seed deals the same match")
	var ids: Array = []
	for f in a.fleets:
		for s in f:
			ids.append(s.id)
	ok(ids.all(func(i): return ids.count(i) == 1 and Ships.deck("outlaw").has(i)), "ships come from the chosen deck, none twice")

func test_pick():
	var fair := [0, 0]
	for sd in range(20):
		var m := Rules.new()
		m.start(sd, "swarm", {"pick": true})
		ok(m.picking() and m.pool.size() == Rules.POOL and m.taken() == 0, "ten ships on the table, none taken") if sd == 0 else null
		var who: Array = []
		var ai := AI.new()
		ai.rng.seed = sd
		while m.picking():
			who.append(m.turn == m.first)
			ok(m.plays(m.turn).is_empty() and not m.legal({"k": "dump", "cards": [m.hands[m.turn][0]]}), "no cards before the ships") if who.size() == 1 and sd == 0 else null
			ai.think(m.view(m.turn), "regular")
			if not m.play(ai.best):
				ok(false, "a legal pick")
				break
		ok(who == [false, true, true, false, true, false, false, true], "you take turns, whoever starts the match last") if sd == 0 else null
		if m.fleets[0].size() != 4 or m.fleets[1].size() != 4 or m.turn != m.first:
			ok(false, "two fleets of four, and whoever starts, starts")
		for i in range(4):
			for p in range(2):
				var a = m.fleets[p][i]
				if (a.hunt == Rules.HUNT) != Rules.hunts(a, m.fleets[1 - p][i]):
					ok(false, "a hunter gains from its prey, and only from that")
				fair[p] += 1 if a.hunt > 0 else 0
		if sd == 0:
			var p: int = m.turn
			var h: Array = m.hands[p].duplicate()
			ok(m.opening == 2 and not m.legal({"k": "play", "cards": [h[0]], "ship": 0}), "first you look over your hand")
			ok(m.play({"k": "hand", "cards": h.slice(0, 2)}) and m.hands[p].size() == 5 and not m.hands[p].has(h[0]) and m.hands[p].has(h[4]) and m.pack.has(h[0]), "two cards changed, and they go back in the pack")
			ok(m.turn == 1 - p and m.play({"k": "hand", "cards": []}) and m.turn == p and m.opening == 0, "the other keeps theirs, and the match begins")
			ok(not m.legal({"k": "hand", "cards": []}) and m.orders == 1, "once only; whoever starts has one order in the first turn")
		var again := Rules.new()
		if not again.load_(JSON.parse_string(JSON.stringify(m.save()))) or again.table() != m.table() or again.leads() != m.leads():
			ok(false, "a save picks the same ships")
	var free := Rules.new()
	free.start(3, "galactic", {"pick": true})
	var ids: Array = free.pool.duplicate()
	free.play({"k": "pick", "id": ids[0], "ship": 2})
	ok(free.fleets[1 - free.first][2].id == ids[0] and not free.legal({"k": "pick", "id": ids[0], "ship": 0}), "a ship goes to the battle you say, and is gone from the table")
	free.play({"k": "pick", "id": ids[1], "ship": 0})
	ok(not free.legal({"k": "pick", "id": ids[2], "ship": 0}) and free.legal({"k": "pick", "id": ids[2], "ship": 2}), "one ship a battle, and theirs needn't be answered")
	ok(fair[0] + fair[1] > 30, "what you answer with is often a hunter (%d)" % (fair[0] + fair[1]))
	var h := Rules.make("skiff")
	var x := Rules.make("titan.rust")
	ok(Rules.hunts(h, x) and not Rules.hunts(x, h), "small ships hunt the giants")
	for d in Ships.DECKS:
		if Ships.deck(d).size() < Rules.POOL:
			ok(false, "ten ships in the deck " + d)

func test_ships_take():
	var m := match_([H + 6, D + 6, H + 2, S + 9, C + 9], [H + 0, D + 0, C + 0, S + 0, H + 1], range(27, 36))
	ok(not m.legal({"k": "play", "cards": [H + 6, H + 2], "ship": 0}), "only cards of one rank go together")
	ok(not m.legal({"k": "play", "cards": [H + 0], "ship": 0}), "and only your own")
	ok(m.play({"k": "play", "cards": [H + 6], "ship": 0}), "a card goes on a ship")
	ok(m.fleets[0][0].power() == 18 and m.hands[0].size() == 5 and m.turn == 1, "it adds what it is worth, you draw back to five, and the turn passes")
	put(m, 0, [H + 0])
	ok(not m.legal({"k": "play", "cards": [H + 2], "ship": 0}) and m.legal({"k": "play", "cards": [H + 2], "ship": 1}), "that ship can't take the suit again, another can")
	ok(put(m, 0, [S + 9, C + 9]), "two jacks go together")
	ok(m.fleets[0][0].power() == 40, "and both count")
	ok(not m.fleets[0][0].takes([S + 1]) and not m.fleets[0][0].takes([C + 1]) and not m.fleets[0][0].takes([H + 2]), "a suit it holds never goes there again")
	ok(m.fleets[0][0].takes([D + 6]) and not m.fleets[0][0].takes([D + 1, S + 1]), "the one it lacks does, alone")

## Two orders a turn.
func test_orders():
	var m := match_([H + 6, D + 7, H + 2, S + 9, C + 9], [H + 0, D + 0, C + 0, S + 0, H + 1], range(27, 36))
	ok(m.orders == 1 and not m.can_pass(), "one in the first turn, and it can't be left out")
	m.play({"k": "play", "cards": [H + 6], "ship": 0})
	ok(m.turn == 1 and m.orders == 2, "then the other side has two")
	m.play({"k": "play", "cards": [H + 0], "ship": 0})
	ok(m.turn == 1 and m.orders == 1 and m.hands[1].size() == 5 and m.can_pass(), "after one you hold five again and have one left")
	m.play({"k": "play", "cards": [D + 0], "ship": 0})
	ok(m.turn == 0 and m.told.any(func(e): return e == ["turn", 0]), "after two the turn passes")
	m.play({"k": "play", "cards": [D + 7], "ship": 0})
	ok(m.play({"k": "pass", "cards": []}) and m.turn == 1, "and you may stop after one")

## A full ship may fire.
func test_fire():
	var m := match_([H + 3, D + 3, C + 3, S + 3, H + 1], [H + 0, D + 9, C + 9, S + 9, D + 1], range(27, 36))
	m.orders = 2
	m.play({"k": "play", "cards": [H + 3, D + 3, C + 3, S + 3], "ship": 1})
	ok(m.fleets[1][1].done == 0 and m.told.any(func(e): return e[0] == "full") and m.shots(0).size() == 1, "with all four suits a ship can fire, when you say so")
	ok(shoot(m, 1) and m.fleets[1][1].done == -1 and m.fleets[0][1].done == 1 and m.sunk(0) == 1, "it sinks a weaker ship")
	ok(m.turn == 0 and m.orders == 1 and m.told.any(func(e): return e[0] == "again"), "and that order is not spent")
	ok(range(52).all(func(c): return not m.fleets[0][1].takes([c]) and not m.fleets[1][1].takes([c])), "that battle is over for both")
	ok(m.leads()[1] > 0.0 and m.result().score == [1, 0], "and won, whatever the powers")
	# a weaker one shoots off a card of your choice
	m = match_([H + 1, D + 5], [H + 9, D + 9, D + 1], range(27, 36))
	m.orders = 2
	m.fleets[0][0].lay([H + 0, D + 0, C + 0, S + 0], null)
	m.fleets[1][0].lay([S + 12], null)
	m.fleets[1][0].lay([C + 9], null)
	m.fleets[1][0].base = 30
	ok(m.shots(0).size() == 2 and not m.legal({"k": "fire", "ship": 0, "card": H + 9}), "against a stronger ship you aim at one of its cards")
	ok(shoot(m, 0, C + 9) and m.fleets[1][0].done == 0 and m.wreck == [C + 9] and m.fleets[1][0].power() == 30 + 14, "and that one is shot off, not the best")
	ok(m.fleets[1][0].takes([C + 1]) and m.turn == 0 and m.orders == 1, "its place is free again, and an order spent")
	ok(m.view(1).unseen.count(C + 9) == 0, "everybody saw it go")
	ok(m.shots(0).is_empty(), "a ship fires once a turn")
	put(m, 1, [H + 1])
	put(m, 0, [H + 9])
	ok(m.turn == 0 and m.shots(0).size() == 2, "and again in the next, while it is full")
	ok(m.shots(1).is_empty(), "three suits don't fire")
	# three sunk is the end at once
	m = match_([H + 0, H + 1, H + 2], [D + 0, D + 1], range(27, 36))
	for i in range(3):
		m.fleets[0][i].lay([H + 8, D + 9, C + 9, S + 9], null)
	shoot(m, 0)
	ok(not m.over and m.turn == 0, "one sunk")
	shoot(m, 1)
	ok(m.over and m.result().winner == 0 and not m.hands[0].is_empty(), "more than half of their fleet sunk ends it there")

func test_discard():
	var m := match_([H + 0, D + 1, C + 5, S + 3, H + 9], [H + 1, D + 0, C + 0, S + 0, H + 2], range(27, 40))
	m.orders = 2
	ok(dump(m, [H + 0, D + 1, S + 3]), "any cards go, as many as you like")
	ok(m.turn == 0 and m.orders == 2 and m.hands[0].size() == 5 and m.hands[0].has(27) and m.hands[0].has(29), "you draw as many, and it costs no order")
	ok(m.pack[0] == S + 3 and m.pack.size() == 13 and m.bin[0].is_empty(), "they go under the pack")
	ok(dump(m, [H + 9]) and m.orders == 1 and m.bin[0] == [H + 9], "a second time it costs one, and the cards are gone")
	put(m, 0, [C + 5])
	ok(m.turn == 1 and m.view(1).free, "the other side has a free one too")
	put(m, 0, [H + 1])
	ok(m.turn == 0 and m.view(0).free, "and next turn you have one again")
	m = match_([H + 0, D + 1, D + 3], [H + 1, D + 0], [])
	ok(dump(m, [H + 0]) and m.hands[0] == [D + 1, D + 3] and m.bin[0] == [H + 0], "once the pack is gone nothing is drawn for it")

func test_swap():
	var m := match_([H + 0, D + 1, C + 5], [H + 1, D + 0, C + 0], range(27, 40))
	m.orders = 2
	m.fleets[0][0].lay([S + 9], null)
	m.fleets[0][0].cls = "S"
	m.fleets[1][2].cls = "XL"
	var s = m.fleets[0][0]
	ok(m.switches(0).size() == 3 and m.play({"k": "swap", "cards": [], "ship": 0, "with": 2}), "two of your ships change places")
	ok(m.fleets[0][2] == s and s.held.size() == 1 and s.hunt == Rules.HUNT and m.orders == 1 and m.swaps == [1, 2], "with their cards, and hunt what they face now")
	m.play({"k": "swap", "cards": [], "ship": 1, "with": 2})
	ok(m.fleets[0][1] == s and s.hunt == 0 and m.turn == 1, "or no longer")
	ok(m.switches(0).is_empty(), "twice a match")
	m.fleets[1][0].done = 1
	ok(m.switches(1).size() == 1, "never a ship whose battle is over")

func test_endgame():
	var m := match_([H + 0, D + 1, C + 5, S + 3, H + 9], [H + 1, D + 0, C + 0, S + 0, H + 2], [30])
	put(m, 0, [H + 0])
	ok(m.final() and m.told.any(func(e): return e[0] == "final") and m.hands[0].size() == 5, "the last card is drawn, and said to be")
	put(m, 0, [H + 1])
	ok(m.hands[1].size() == 4 and not m.over, "nobody draws after it")
	m = match_([H + 0], [H + 1, D + 5, C + 6], [])
	put(m, 0, [H + 0])
	put(m, 0, [H + 1])
	ok(m.turn == 1 and not m.over, "who still holds cards plays on")
	put(m, 0, [D + 5])
	put(m, 1, [C + 6])
	ok(m.over and m.moves().is_empty(), "until both hands are empty")
	# nothing fits: the turn can be given up, and a match never hangs
	m = match_([H + 0, H + 4], [D + 0, D + 1], [])
	ok(not m.can_pass(), "you can't pass while a card fits")
	for q in m.fleets[0]:
		q.lay([H + 7], null)
	ok(m.plays(0).is_empty() and m.can_pass(), "with hearts barred everywhere you can")
	# a side that is full waits; when both are, it is over
	m = match_([H + 0, H + 1], [D + 0, D + 1, D + 2], [])
	for q in m.fleets[0]:
		q.lay([H + 5, D + 9, C + 9, S + 9], null)
	m.fleets[0][0].done = 1
	m.fleets[1][0].done = -1
	m.fleets[1][1].base = 90
	m.fleets[1][2].base = 90
	m.turn = 1
	ok(not m.can_go(0), "full ships with nothing to hit can do no more")
	m.play({"k": "play", "cards": [D + 0], "ship": 2})
	ok(m.can_go(0), "until there is a card to shoot off")

func test_winner():
	var m := match_([], [], [])
	var set_ := func(a: Array, b: Array):
		for i in range(3):
			m.fleets[0][i].base = a[i]
			m.fleets[1][i].base = b[i]
	set_.call([11, 11, 0], [10, 10, 90])
	ok(m.result().winner == 0 and not m.result().tie, "more battles win, whatever the power")
	set_.call([12, 10, 5], [10, 10, 9])
	ok(m.result().score == [1, 1] and m.result().winner == 1 and m.result().tie, "level on battles, the greater fleet power wins")
	set_.call([12, 10, 8], [10, 10, 10])
	ok(m.result().winner == -1, "level on both is a draw")
	m.fleets[0][0].done = 1
	m.fleets[1][0].done = -1
	set_.call([1, 10, 8], [40, 10, 10])
	ok(m.result().winner == 0 and m.result().tie, "and before power, whoever sank more")
	m.fleets[0][0].done = 0
	m.fleets[1][0].done = 0
	set_.call([12, 10, 8], [10, 10, 10])
	m.fleets[1][1].ab = "ties"
	ok(m.result().winner == 1, "and a ship that holds the line wins a level battle")

func one(ab: String, n: int) -> Rules:
	return match_([H + 0, D + 0, C + 0, S + 0, H + 12], [H + 1, D + 1], range(27, 36), [[ab, n, 10], ["plain", 0, 10], ["plain", 0, 10]])

func test_abilities():
	var seen := {}
	var p := func(ab: String, n: int, plays: Array, want: int):
		var s: Rules.Ship = one(ab, n).fleets[0][0]
		var foe := Rules.Ship.new()
		foe.ranks = 1 << 5
		for l in plays:
			s.lay(l, foe)
		seen[ab] = true
		ok(s.power() == 10 + want, "%s %d: %s adds %d (%d)" % [ab, n, plays, want, s.power() - 10])
	p.call("plain", 0, [[H + 5], [D + 5]], 14)
	p.call("low", 3, [[H + 3], [D + 4]], 5 + 3 + 6)
	p.call("ore", 8, [[H + 2], [D + 3]], 8 + 5)
	p.call("suit", 3, [[H + 2], [D + 2]], 4 + 3 + 4)
	p.call("pair", 6, [[H + 2, D + 2], [C + 2]], 8 + 6 + 4)
	p.call("raid", 6, [[H + 5], [D + 6]], 7 + 2 + 8)
	p.call("variety", 2, [[H + 0], [D + 0]], 2 + 2 + 4)
	p.call("court", 3, [[H + 9], [D + 12]], 11 + 3 + 14)
	p.call("first", 9, [[H + 0, D + 0], [C + 0]], 2 + 9 + 2 + 2)
	p.call("cargo", 9, [[H + 0, D + 0], [C + 0]], 6)
	p.call("cargo", 9, [[H + 0, D + 0], [C + 0], [S + 0]], 8 + 9)
	p.call("grow", 2, [[H + 0], [D + 0]], 4 + 4)
	p.call("grow", 2, [[H + 0], [D + 0], [C + 0], [S + 0]], 8 + 6)
	p.call("late", 5, [[H + 0], [D + 0], [C + 0]], 6)
	p.call("late", 5, [[H + 0], [D + 0], [C + 0], [S + 0]], 8 + 5)
	var s: Rules.Ship = one("ignore", 0).fleets[0][0]
	s.lay([H + 0], null)
	ok(s.takes([H + 1]), "ignore: takes a suit it has")
	s.lay([H + 1], null)
	ok(not s.takes([H + 2]), "but once")
	s = one("free", 0).fleets[0][0]
	s.lay([H + 0], null)
	ok(s.takes([H + 1]), "free: takes more hearts")
	s.lay([D + 0], null)
	ok(not s.takes([D + 1]), "but diamonds are")
	s = one("few", 2).fleets[0][0]
	for l in [[H + 0], [D + 0]]:
		s.lay(l, null)
	ok(not s.takes([C + 1]) and not s.open(), "few: two plays and no more")
	s = one("single", 0).fleets[0][0]
	ok(s.takes([H + 0]) and not s.takes([H + 0, D + 0]), "single: never two cards at once")
	s = one("proud", 7).fleets[0][0]
	ok(s.takes([H + 5]) and not s.takes([H + 4]), "proud: a seven will do, a six won't")
	var m := one("carrier", 7)
	put(m, 1, [H + 0])
	ok(m.fleets[0][0].power() == 11, "carrier: a play on another ship helps it")
	put(m, 0, [H + 1])
	put(m, 0, [D + 0])
	ok(m.fleets[0][0].power() == 13, "one on itself doesn't")
	m = one("smuggle", 6)
	m.play({"k": "dump", "cards": [H + 0]})
	ok(m.fleets[0][0].power() == 12, "smuggle: a discard adds two")
	m = one("salvage", 6)
	m.play({"k": "dump", "cards": [H + 0]})
	ok(m.fleets[0][0].power() == 11, "salvage: one for each card thrown away")
	m = one("swarm", 2)
	m._meet(0)
	ok(m.fleets[0][0].power() == 16, "swarm: two for each ship of yours")
	m.fleets[0][1].done = -1
	m.fleets[1][2].lay([H + 1, D + 9, C + 9, S + 9], null)
	m.turn = 1
	shoot(m, 2)
	ok(m.sunk(1) == 1 and m.fleets[0][0].power() == 14, "and two less when one is sunk")
	m = one("underdog", 5)
	m.fleets[1][0].base = 11
	m._meet(0)
	ok(m.fleets[0][0].power() == 15, "underdog: stronger against the stronger")
	for k in ["ignore", "free", "few", "single", "proud", "carrier", "smuggle", "salvage", "swarm", "underdog", "ties"]:
		seen[k] = true
	ok(same(seen.keys(), Ships.ABILITIES.keys()), "every ability is tried here")

## A card for every ship in the game.
func test_cards():
	Ships.load_data(g.db.data)
	var ids := Ships.ids()
	for h in g.db.data.HULLS:
		if not ids.has(str(h.key)):
			ok(false, "%s has a card" % h.key)
	var FStyle = load("res://src/factions/faction_style.gd")
	for f in ["concord", "rust", "vharr"]:
		for k in FStyle.SHIPS[f]:
			ok(ids.any(func(i): return Ships.card(i).model == FStyle.SHIPS[f][k]), "the %s %s has a card" % [f, k])
	var in_deck := {}
	for d in Ships.DECKS:
		ok(Ships.deck(d).size() >= 8, "%s has ships enough for two fleets (%d)" % [d, Ships.deck(d).size()])
		if d != "galactic":
			for i in Ships.deck(d):
				in_deck[i] = true
	var names := {}
	var drawn: Dictionary = preload("res://src/broadside/ship_art.gd").index()
	ok(drawn.size() >= 200 and drawn.has("@0"), "the pictures are packed (%d)" % drawn.size())
	for i in ids:
		var c := Ships.card(i)
		ok(in_deck.has(i) or i == "", "%s is in a themed deck" % i) if not in_deck.has(i) else null
		if not drawn.has(i) and not ResourceLoader.exists("res://assets/voxel/%s.png" % c.model):
			ok(false, "%s has its model %s" % [i, c.model])
		if c.words == "" or c.text.contains("%") or c.text.contains("$") or names.has(c.name):
			ok(false, "%s reads well: %s" % [i, c])
		names[c.name] = true
	ok(ids.size() >= 170, "%d ships in all" % ids.size())

## What an opponent is given holds nothing a player could not know.
func test_opponents():
	var m := Rules.new()
	m.start(3)
	for i in range(9):
		m.play(m.moves()[i % m.moves().size()])
	for p in range(2):
		var v := m.view(p)
		ok(same(v.hand, m.hands[p]) and v.foe_hand == m.hands[1 - p].size() and v.pack == m.pack.size(), "it sees its own hand, and how many cards the rest are")
		var hid: Array = m.pack + m.hands[1 - p] + m.bin[1 - p]
		ok(same(v.unseen, hid), "the pack, your hand and what you threw away are one heap to it")
		var sorted: Array = v.unseen.duplicate()
		sorted.sort()
		ok(v.unseen == sorted, "in no order that tells it anything")
		ok(not v.values().any(func(x): return x is Rules), "and never the match itself")
	# the same view gives the same move, whatever is really in the hand it can't see
	var n := Rules.new()
	n.load_(m.save())
	var q: int = m.turn
	var a: int = n.hands[1 - q][0]
	n.hands[1 - q][0] = n.pack[0]
	n.pack[0] = a
	for level in AI.LEVELS:
		var x := AI.new()
		var y := AI.new()
		x.rng.seed = 4
		y.rng.seed = 4
		x.think(m.view(q), level)
		y.think(n.view(q), level)
		ok(x.best == y.best, "%s doesn't notice your cards changing" % level)

## Whole matches at every level: always legal, all 52 cards there, and an end.
func test_matches():
	var i := 0
	var wins := [0, 0]
	for lv in [["casual", "regular"], ["regular", "veteran"], ["veteran", "casual"], ["master", "casual"]]:
		for sd in range(6 if lv[0] != "master" else 1):
			var m := Rules.new()
			m.start(900 + i, Ships.DECKS.keys()[i % Ships.DECKS.size()])
			i += 1
			var ai := [AI.new(), AI.new()]
			ai[0].rng.seed = i
			ai[1].rng.seed = i + 50
			var turns := 0
			while not m.over and turns < 200:
				turns += 1
				var p: int = m.turn
				ai[p].think(m.view(p), lv[p], People.LIST.values()[i % People.LIST.size()].way)
				while not ai[p].step(100000):
					pass
				if not m.play(ai[p].best):
					ok(false, "%s plays by the rules: %s" % [lv[p], ai[p].best])
					return
				if m.all_cards().size() != 52 or m.fleets[0].size() != m.fleets[1].size():
					ok(false, "no card or ship goes missing")
					return
			ok(m.over, "%s against %s comes to an end in %d moves" % [lv[0], lv[1], turns])
			var again := Rules.new()
			ok(again.load_(JSON.parse_string(JSON.stringify(m.save()))) and again.over and again.result() == m.result(), "and plays again the same from a save")
			if lv[1] == "casual" and m.result().winner >= 0:
				wins[m.result().winner] += 1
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
	for key in ["crossroads", "kepler", "glacier"]:
		var o := {"wi": g.db.capital_planet(g.db.system_by_key(key)), "label": "X", "sub": ""}
		ex._swap(ex.SCENE, o)
		var room = ex.node
		var ct = room.court
		seen[key] = ct.host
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
			ok(room.modal is CardTable.Board and room.modal.over_.who == ct.host, "stepping up to it deals you in with whoever sits there")
			room.modal.close()
	ok(seen.size() == 3 and none.is_empty(), "stations have a table you can walk up to %s, not %s" % [seen, none])

func _run(b, s: float):
	for i in range(int(s / 0.05)):
		b._process(0.05)

func test_screen():
	g.S.broadside = g.broadside.store_default()
	g.S.credits = 1000.0
	var b = CardTable.Board.new(g, null)
	g.add_child(b)
	ok(b.m == null and b.over_ != null, "a table asks who you play, and with which ships")
	b.deal("oda", "frontier", 250, 12)
	ok(int(g.S.credits) == 750 and bool(g.S.broadside.on), "what you put on it is paid at once")
	ok(b.draft != null and b.views == [[], []], "first the ships are picked")
	for i in range(900):
		b._process(0.05)
		if b.draft != null and b.my_move():
			var j: int = range(10).filter(func(q): return b.m.pool[q] != "")[0]
			b.tap(b.m.hands[0][0])
			b.draft.tap(j)
			if b.m.taken(0) == 1 and b.draft.chosen == j:
				g.S.broadside.game = JSON.parse_string(JSON.stringify(g.S.broadside.game))
				b.close()                # got up in the middle of it
				b = CardTable.Board.new(g, null)
				g.add_child(b)
				ok(b.draft != null and b.m.taken(0) == 1, "a half picked fleet waits for you")
				b.draft.tap(j)
			b.draft.tap(j)
			continue
		if b.draft != null:
			continue
		if b.my_move() and b.m.opening > 0:
			ok(b.mode == "hand" and b.btns.hand.visible and not b.btns.dump.visible, "then you may change your first hand")
			b.tap(b.m.hands[0][0])
			b.order("hand")
			continue
		if b.my_move():
			break
	ok(b.my_move(), "your turn comes")
	ok(b.m.hands[0].all(func(c): return b.cards[c].up) and b.m.hands[1].all(func(c): return not b.cards[c].up) and b.m.pack.all(func(c): return not b.cards[c].up), "you see your cards, not theirs or the pack")
	var mv: Dictionary = b.m.plays(0)[0]
	var n: int = b.m.log.size()
	b.tap_ship(b.views[0][0])
	ok(b.m.log.size() == n and b.over_ != null, "a ship with no card held up shows itself")
	b.done_page()
	for c in mv.cards:
		b.tap(c)
	b.views[0][mv.ship].pressed.emit()
	ok(b.m.log.size() == n + 1 and b.over_ == null, "a card, then a ship, plays it and opens nothing")
	b.wait = 0.0
	if b.my_move():
		b._words()
		ok(b.btns.done.visible, "one order given, you may end your turn")
		b.go({"k": "pass", "cards": []})
	n = b.m.log.size()
	_run(b, 20.0)
	ok(b.m.log.size() > n and b.my_move(), "and they answer")
	var was: Array = [b.m.hands.duplicate(true), b.m.pack.duplicate(), b.m.leads(), b.m.log.size()]
	b.close()
	g.S.broadside = JSON.parse_string(JSON.stringify(g.S.broadside))
	b = CardTable.Board.new(g, null)
	g.add_child(b)
	ok(b.m != null and [b.m.hands, b.m.pack, b.m.leads(), b.m.log.size()] == was and b.who == "oda", "the match waits for you, also in a save")
	ok(int(g.S.credits) == 750, "and is not paid for twice")
	# play it out
	for i in range(6000):
		b._process(0.05)
		if b.my_move():
			b.go(b.m.moves()[0])
		if b.ended:
			break
	ok(b.ended and b.m.over, "it runs through the showdown to an end")
	var w: int = b.m.result().winner
	ok(int(g.S.credits) == [1250, 750, 1000][w], "the winner takes both stakes")
	ok(g.broadside.tally("oda").count(1) == 1 and not bool(g.S.broadside.on), "and it is counted once")
	b._finish()
	g.broadside.count(0)
	ok(int(g.S.credits) == [1250, 750, 1000][w], "never paid twice")
	b.deal("pip", "galactic", 0)
	b.resign()
	ok(g.broadside.tally("pip") == [0, 1, 0], "to resign is to lose")
	b.close()
	g.S.broadside = {"game": {"seed": 1, "log": []}, "on": true, "stake": 50, "who": "pip", "deck": "galactic", "tally": {}}
	g.S.credits = 0.0
	b = CardTable.Board.new(g, null)
	g.add_child(b)
	ok(b.m == null and int(g.S.credits) == 50, "a match under the old rules is off, and your money back")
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
	b.m = match_([H + 5, C + 5, D + 9, S + 3, H + 1], [H + 8, C + 8, D + 8, S + 8, H + 2], [S, S + 1, S + 2, S + 4, C + 1, C + 2, C + 3, D + 1, D + 2, D + 3, D + 4, C + 6, C + 9, C + 10, S + 9, S + 10])
	b._seat()
	b.layout()
	b.wait = 0.0
	b.place(true)
	b._words()
	var mid := func(c: Control) -> Vector2: return c.get_global_transform() * (c.size * 0.5)
	var seven: Vector2 = mid.call(b.cards[H + 5])
	var ship: Vector2 = mid.call(b.views[0][0])
	_click(b, seven)
	ok(b.picks == [H + 5], "a click holds a card up")
	_move(b, seven, ship)
	ok(b.cards.all(func(c): return not c.held) and b.picks == [H + 5], "it stays in your hand when the mouse moves on")
	_click(b, mid.call(b.cards[C + 5]))
	ok(b.picks == [H + 5, C + 5], "another of its rank goes with it")
	_click(b, ship)
	ok(b.m.log.size() == 1 and b.m.fleets[0][0].held.size() == 2, "a click on a ship plays them")
	b.wait = 0.0
	b.place(true)
	ok(b.m.turn == 1, "their turn")
	var nine: Vector2 = mid.call(b.cards[D + 9])
	_click(b, nine)
	ok(b.picks == [D + 9], "a card can be held up while they think")
	_click(b, mid.call(b.views[0][1]))
	ok(b.m.log.size() == 1 and b.over_ == null and b.note_t > 0.0, "but not played, and it says why")
	b.go(b.m.plays(1)[0])
	b.go({"k": "pass", "cards": []})
	ok(b.picks == [D + 9], "it stays up when they have played")
	b.wait = 0.0
	b.place(true)
	_mouse(b, nine, true)
	_move(b, nine, nine + Vector2(0, -14.0 * b.k), true)
	_mouse(b, nine + Vector2(0, -14.0 * b.k), false)
	ok(b.picks.is_empty() and not b.cards[D + 9].held, "an unsteady click on it puts it down")
	b.drag = {}
	b.place(true)
	var to: Vector2 = mid.call(b.views[0][1])
	_mouse(b, nine, true)
	_move(b, nine, to, true)
	ok(b.cards[D + 9].held, "a card can be dragged")
	_mouse(b, to, false)
	ok(b.m.fleets[0][1].held.size() == 1 and b.cards.all(func(c): return not c.held), "onto a ship")
	b.go({"k": "pass", "cards": []})
	b.go(b.m.plays(1).filter(func(q): return q.ship == 0)[0])
	b.go({"k": "pass", "cards": []})
	# the orders beside the hand
	b.wait = 0.0
	b.place(true)
	b._words()
	_click(b, mid.call(b.btns.dump))
	ok(b.mode == "dump" and b.picks.is_empty(), "Discard asks which cards")
	var h: Array = b.hand_order(0)
	for c in [h[0], h[3]]:
		_click(b, mid.call(b.cards[c]))
	ok(b.picks == [h[0], h[3]], "any of them, of any rank")
	_click(b, mid.call(b.btns.dump))
	ok(not b.m.hands[0].has(h[0]) and not b.m.hands[0].has(h[3]) and b.m.hands[0].size() == 5 and b.m.orders == 2 and b.mode == "", "and a second click throws them away and draws two")
	b.wait = 0.0
	b.place(true)
	b._words()
	_click(b, mid.call(b.btns.swap))
	_click(b, mid.call(b.views[0][0]))
	var held = b.m.fleets[0][0]
	_click(b, mid.call(b.views[0][2]))
	ok(b.m.fleets[0][2] == held and b.m.orders == 1, "Swap and two ships change their places")
	b.m.fleets[0][1].lay([H + 4, C + 4, S + 6], null)
	b.m.fleets[1][1].base = 90
	b.m.fleets[1][1].lay([H + 10, D + 10], null)
	b.wait = 0.0
	b.place(true)
	b._words()
	ok(b.guns[1].visible and not b.guns[0].visible, "a full ship has a button to fire")
	_click(b, mid.call(b.guns[1]))
	ok(b.aim == 1 and b.aim_c == H + 10 and b.m.fleets[1][1].held.size() == 2, "against a stronger ship you take aim")
	var foe = b.views[1][1]
	_click(b, foe.get_global_transform() * foe.slot(1, foe.goal).get_center())
	ok(b.aim_c == D + 10, "at the card you click")
	_click(b, mid.call(b.guns[1]))
	ok(b.m.wreck == [D + 10] and b.m.turn == 1, "and the next click shoots it off")
	b.go(b.m.plays(1).filter(func(q): return q.ship == 0)[0])
	b.go({"k": "pass", "cards": []})
	b.wait = 0.0
	b.place(true)
	b._words()
	h = b.hand_order(0)
	var from: Vector2 = mid.call(b.cards[h[1]])
	to = mid.call(b.btns.dump)
	_mouse(b, from, true)
	_move(b, from, to, true)
	_mouse(b, to, false)
	ok(not b.m.hands[0].has(h[1]), "a card can be dragged to Discard too")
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
	for a in Ships.ABILITIES:
		if not Style.has_icon(str(Ships.ABILITIES[a].get("icon", ""))):
			ok(false, "%s has its icon" % a)
	b.close()

func test_lesson():
	g.S.broadside = g.broadside.store_default()
	var b = CardTable.Board.new(g, null)
	g.add_child(b)
	b.teach()
	for st in Lesson.STEPS:
		for i in range(300):
			b._process(0.05)
			if b.my_move():
				break
		ok(b.my_move() and b.lesson.words() == st.say, "the lesson says: %s" % st.say[0])
		ok(st.what.cards.all(func(c): return b.m.hands[0].has(c)), "you hold the cards it speaks of")
		var n: int = b.m.log.size()
		var other: Array = b.m.moves().filter(func(q): return not b.lesson.right(q))
		b.go(other[0])
		ok(b.m.log.size() == n, "nothing else is played yet")
		b.go(st.what.duplicate(true))
		ok(b.m.log.size() == n + 1, "the step is played")
	for i in range(3000):
		b._process(0.05)
		if b.my_move():
			b.go(b.m.plays(0)[0] if not b.m.plays(0).is_empty() else b.m.moves()[0])
		if b.ended:
			break
	ok(b.ended and bool(g.S.broadside.taught) and not bool(g.S.broadside.on) and g.broadside.tally("pip") == [0, 0, 0], "then a short match of your own, which counts for nothing")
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
	ok(al.count(Ships.ids()) == 0 and al.owned("skiff").is_empty() and al.look("skiff") == "standard", "a new album is empty")
	var c: Dictionary = al.give("skiff", "foil")
	ok(c.new and c.spare == 0 and al.has("skiff") and al.look("skiff") == "foil", "a card goes in, and its edition is on the table")
	var cr := float(g.S.credits)
	c = al.give("skiff", "foil")
	ok(c.spare == Album.SPARE and float(g.S.credits) == cr + Album.SPARE and al.owned("skiff").size() == 1, "one you have is worth %d cr and isn't kept twice" % Album.SPARE)
	al.set_look("skiff", "legendary")
	ok(al.look("skiff") == "foil", "an edition you lack can't be chosen")
	al.give("skiff", "standard")
	al.set_look("skiff", "standard")
	ok(al.look("skiff") == "standard" and al.owned("skiff") == ["standard", "foil"], "you choose which one you play with")
	# a match pays once, and only a win
	var tb = g.broadside
	for w in [0, 1, -1]:
		_album()
		tb.open("tamsin", "industrial", 0, 9)
		tb.count(w)
		var n: int = tb.prize.size()
		ok(n == (2 if w == 0 else 0), "%s gives %d cards" % [["a win", "a loss", "a draw"][w], n])
		tb.count(w)
		ok(tb.prize.is_empty(), "and nothing more for the same match")
		if w == 0:
			ok(al.has(Album.SIGNED.tamsin, "signed"), "the first win against somebody is signed")
			tb.open("tamsin", "industrial", 0, 9)
			tb.count(0)
			ok(tb.prize.size() == 1 and tb.prize[0].ed != "signed", "the second is not")
			ok(Ships.deck("industrial").has(tb.prize[0].id), "the card is from the deck you played")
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
	a.start(77, "galactic")
	for id in Ships.ids():
		al.give(id, "legendary")
	var b := Rules.new()
	b.start(77, "galactic")
	ok(JSON.stringify(a.save()) == JSON.stringify(b.save()), "owning every card changes nothing in a match")
	# through a save, and from one made before there was an album
	var s = JSON.parse_string(JSON.stringify(g.S.broadside))
	g.S.broadside = s
	ok(al.count(Ships.ids()) == Ships.ids().size() and al.look("skiff") == "legendary", "the album comes back from a save")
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
	ok(sum.min() >= 5, "ships in every rarity: %s" % str(sum))
	_album()

## Cards out in space: the right ones, not too many.
func test_finds():
	var al = _album()
	ok(Album.of_ship({"who": "rust", "cls": "frigate"}) == ["rust.frigate"], "a Clan frigate holds its own card")
	ok(Album.of_ship({"who": "rust", "cls": "fighter", "crew": "pirate"}).all(func(x): return Ships.card(x).brand == "Pirates"), "pirates hold pirate cards")
	ok(Album.of_ship({"who": "rust", "cls": "fighter", "hunter": true}) == ["hunter.headsman"], "a bounty hunter holds a Headsman")
	ok(Album.of_ship({"who": "player", "cls": ""}).is_empty() and Album.of_ship({"who": "rust", "cls": "pdturret"}).is_empty(), "guns and you hold none")
	for i in range(200):             # one long battle
		al._on_destroyed({"who": "vharr", "cls": "fighter", "by": "you"})
	var n: int = al.st().cards.size()
	ok(n == 1 and al.has("vharr.fighter"), "a long battle holds one card")
	al._on_destroyed({"who": "vharr", "cls": "corvette", "by": ""})
	ok(not al.has("vharr.corvette"), "what others destroy is not yours")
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
	for e in Album.EDITIONS:
		al.give("skiff", e)
	for way in AlbumPage.SORTS:
		p.by = way[0]
		p.build()
		var need: Vector2 = p.frame.get_combined_minimum_size()
		ok(need.x <= minf(p.size.x - 16.0, 1080.0) + 0.5, "sorted by %s, the page fits the screen (%d of %d)" % [str(way[1]).to_lower(), need.x, p.size.x])
	p.card = "skiff"
	p.build()
	var rows: Array = p.frame.find_children("*", "Button", true, false).filter(func(x): return Album.EDITIONS.values().any(func(e): return x.text.begins_with(e[0] + "\n")))
	ok(rows.size() == Album.EDITIONS.size(), "ten editions to choose from (%d)" % rows.size())
	ok(not al.open(Album.BACKS, 1) and al.open(Album.BACKS, 0), "other card backs wait for a larger collection")
	al.choose("back", 1)
	ok(al.chosen("back") == 0, "and can't be chosen before")
	for id in Ships.ids():
		al.give(id, "standard")
	ok(range(Album.BACKS.size()).all(func(i): return al.open(Album.BACKS, i)) and range(Album.FELTS.size()).all(func(i): return al.open(Album.FELTS, i)), "a full album opens them all")
	al.choose("back", 6)
	b.dress()
	ok(al.chosen("back") == 6 and Album.BACKS.size() == CardTable.Board.Card.BACK_AT.size(), "every back has its picture")
	rows[2].pressed.emit()
	ok(al.look("skiff") == "holo", "a tap chooses one")
	p.card = ""
	g.S.credits = 1000.0
	p.build()
	p._pack_button().pressed.emit()
	ok(p.got.size() == 3 and float(g.S.credits) < 1000.0, "a pack opens on the page")
	b.close()
	b.queue_free()
	_album()
