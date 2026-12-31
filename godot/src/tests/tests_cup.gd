extends RefCounted
## The Broadside cups (broadside/cup.gd): when and where they are held, two,
## three and four wins in a row, what it costs and brings, losing, a level match
## and an old save, the board, the choice of three, and the deck of a station.

const Cup := preload("res://src/broadside/cup.gd")
const Ships := preload("res://src/broadside/ships.gd")
const People := preload("res://src/broadside/people.gd")
const Album := preload("res://src/broadside/album.gd")
const Board := preload("res://src/broadside/board.gd")
const FS := preload("res://src/factions/faction_style.gd")

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_cup_calendar, test_cup_rounds, test_cup_stakes, test_cup_win, test_cup_out, test_cup_save, test_cup_table, test_cup_ground, test_watch]

func ok(c: bool, what: String):
	t.ok(c, what)

func _setup():
	t.fresh()
	g.S.broadside = g.broadside.store_default()
	g.S.credits = 10000.0

func _tick(secs: float):
	g.S.play_time = float(g.S.play_time) + secs
	g.broadside.cup.tick = 0.0
	g.broadside.cup.step(0.1)

func _hold(kind: String, key := "crossroads", seed_ := 14) -> int:
	var si: int = g.db.system_by_key(key)
	ok(g.broadside.cup.plan(kind, si, 0.0, seed_), "%s is planned at %s" % [kind, key])
	g.broadside.cup.cur().told = 2
	return si

## Your match in this round, through the table as the game does it.
func _match(w: int) -> int:
	var cup = g.broadside.cup
	g.broadside.open(cup.foe(), 0, cup.deal_seed(), int(cup.cur().n))
	return g.broadside.count(w)

func test_cup_calendar():
	_setup()
	var cup = g.broadside.cup
	_tick(0.0)
	g.S.play_time = Cup.FIRST - 10.0
	_tick(1.0)
	ok(cup.phase() == "" and cup.cur().is_empty(), "no cup for the first while")
	_tick(20.0)
	ok(cup.phase() == "soon" and str(cup.cur().kind) == "dock", "then the Dockside Cup is announced")
	var si := int(cup.cur().si)
	ok(cup.fits(si) and g.festivals.reach(si) <= Cup.FAR, "at a station you can get to (%s)" % g.db.systems[si].key)
	_tick(1.0)
	ok(cup.text(si).contains("Dockside Cup, starts in"), "the map says when: %s" % cup.text(si))
	ok(g.news.st().items.any(func(r): return str(r.kind) == "cup"), "and the news says so")
	ok(not cup.at(si) and not cup.can_enter(), "nobody sits down before it starts")
	_tick(Cup.NOTICE)
	_tick(1.0)
	ok(cup.at(si), "it starts when it said")
	var f = g.festivals
	ok(f.place() != si, "no festival comes to the same deck")
	_tick(Cup.LAST)
	ok(cup.cur().is_empty() and g.news.st().items.any(func(r): return str(r.text).contains("One seat stayed empty")), "it is played without you, and the news says who won")
	var been := {}
	for i in range(5):
		_tick(Cup.GAP + 1.0)
		ok(not cup.cur().is_empty(), "the next is announced")
		if cup.cur().is_empty():
			return
		been[int(cup.cur().si)] = true
		ok(str(cup.cur().kind) == "dock", "only the first cup until you have won it")
		while not cup.cur().is_empty():
			_tick(600.0)
	ok(been.size() >= 4, "it goes round the stations (%d)" % been.size())
	# never on a festival's deck
	f.plan("song", si, 0.0)
	ok(not cup.fits(si) and cup.place() != si, "nor a cup where there is a festival")
	# once in, it waits
	_setup()
	si = _hold("dock")
	ok(cup.enter(), "you sit down")
	_tick(Cup.LAST * 3.0)
	ok(cup.phase() == "on" and cup.text(si).contains("waits for you"), "however long you are away, it waits for you")

func test_cup_rounds():
	for k in Cup.KINDS:
		var kind: Dictionary = Cup.KINDS[k]
		ok(int(kind.purse) <= int(kind.fee) * int(kind.seats), "%s: nobody is paid more than was put in" % k)
		ok(kind.who.size() >= int(kind.seats) - 1, "%s: enough players" % k)
		ok(g.decor.CATALOGUE.has("cup_" + k) and ResourceLoader.exists("res://assets/voxel/%s.png" % kind.trophy), "%s: has its trophy" % k)
		for s in range(12):
			_setup()
			var cup = g.broadside.cup
			_hold(k, "crossroads", 100 + s)
			var c: Dictionary = cup.cur()
			var seen := {}
			for id in c.field:
				seen[id] = true
				ok(id == "you" or People.LIST.has(id) or People.CUP.has(id), "%s is somebody" % id)
			ok(seen.size() == int(kind.seats) and seen.has("you") and not seen.has(str(c.champ)), "%s: %d different players, you one of them" % [k, seen.size()])
			ok(kind.rare.has(Album.rarity(Ships.card(str(c.prize)))), "%s: the winner's ship is a rare one (%s)" % [k, c.prize])
			cup.enter()
			var met := {}
			var wins := 0
			while cup.foe() != "" and wins < 9:
				met[cup.foe()] = true
				if wins == int(kind.wins) - 1 and str(c.champ) != "":
					ok(cup.foe() == str(c.champ), "the champion comes last")
				_match(0)
				wins += 1
				ok(c.rounds[wins - 1].size() == maxi(1, int(kind.seats) >> wins), "%s: half of them are left" % k)
			ok(wins == int(kind.wins) and met.size() == wins and cup.winner() == "you", "%s: %d wins in a row take it" % [k, wins])
	ok([Cup.KINDS.dock.wins, Cup.KINDS.lanes.wins, Cup.KINDS.captains.wins] == [2, 3, 4], "two, three and four")

func test_cup_stakes():
	_setup()
	var cup = g.broadside.cup
	for k in Cup.KINDS:
		_hold(k)
		ok(cup.stake("fee") == int(Cup.KINDS[k].fee) and cup.stake("purse") == int(Cup.KINDS[k].purse), "%s: a new pilot plays for what it says" % k)
		for r in range(5):
			ok(cup.stake_at("purse", r) <= cup.stake_at("fee", r) * int(Cup.KINDS[k].seats), "%s: nobody is paid more than was put in, at rank %d" % [k, r])
			ok(r == 0 or cup.stake_at("purse", r) > cup.stake_at("purse", r - 1), "%s: and a better ship plays for more" % k)
	_hold("dock")
	cup.enter()
	var big := -1
	for i in range(g.db.data.HULLS.size()):
		if g.pay.hull_rank(i) == 4:
			big = i
	g.S.hull_owned.append(big)
	ok(g.pay.rank() == 4 and cup.stake("purse") == 800, "what you paid for is what you win, whatever you buy meanwhile")
	g.S.hull_owned.erase(big)

func test_cup_win():
	_setup()
	var cup = g.broadside.cup
	var album = g.broadside.album
	ok(cup.open_kinds() == ["dock"], "one cup is open at first")
	_hold("dock")
	g.S.credits = 199.0
	ok(not cup.enter() and int(g.S.credits) == 199, "you pay or you don't play")
	g.S.credits = 1000.0
	ok(cup.enter() and int(g.S.credits) == 800 and not cup.enter(), "once")
	var first: String = cup.foe()
	ok(_match(0) == 0, "a first win pays nothing yet")
	var c: Dictionary = cup.cur()
	ok(c.spoils.size() == 3 and str(c["from"]) == first, "you take one of three of theirs")
	var ids := {}
	for q in c.spoils:
		ids[q.id] = true
		ok(Ships.has(str(q.id)) and Album.EDITIONS.has(str(q.ed)) and str(q.ed) != "cup", "a card there is")
	ok(ids.size() == 3, "three different ships")
	var had: int = g.S.broadside.cards.size()
	var pick: Dictionary = c.spoils[1]
	cup.take(1)
	ok(album.has(str(pick.id), str(pick.ed)) and c.spoils.is_empty(), "the one you took is in your album")
	ok(cup.take(0).is_empty() and g.S.broadside.cards.size() <= had + 1, "and only that one")
	ok(not album.has(str(c.prize), "cup"), "no Champion before the end")
	var cr := int(g.S.credits)
	ok(_match(0) == 800 and int(g.S.credits) == cr + 800, "the winner takes the purse")
	ok(album.has(str(c.prize), "cup"), "the Champion card")
	ok(int(g.decor.st().inv.get("cup_dock", 0)) == 1, "and the trophy")
	ok(g.decor.buy_lock("cup_dock") != "", "which no shop sells")
	ok(cup.open_kinds() == ["dock", "lanes"], "the next cup is open to you")
	ok(cup.played(0) == 0 and int(g.S.credits) == cr + 800, "nothing is won twice")
	# Champions come from nowhere else, and are only a look
	for from in Album.FROM:
		ok(not Album.FROM[from].has("cup"), "no Champion from %s" % from)
	var a = g.broadside.open("oda", 0, 77).save()
	g.S.broadside.cards = {}
	g.S.broadside.on = false
	ok(var_to_str(a) == var_to_str(g.broadside.open("oda", 0, 77).save()), "owning one changes nothing in a match")
	# all three
	g.S.broadside.on = false
	for k in ["lanes", "captains"]:
		_hold(k)
		g.S.credits = 10000.0
		cup.enter()
		for i in range(int(Cup.KINDS[k].wins)):
			_match(0)
			cup.take(0)
		ok(int(g.decor.st().inv.get("cup_" + k, 0)) == 1, "%s: its own trophy" % k)
	var champ := str(cup.cur().champ)
	_hold("captains")
	ok(str(cup.cur().champ) != champ, "another champion the next time")

func test_cup_out():
	_setup()
	var cup = g.broadside.cup
	_hold("lanes")
	cup.enter()
	# level on everything: again, with a new deal
	var s0: int = cup.deal_seed()
	_match(-1)
	ok(cup.round_now() == 0 and cup.foe() != "" and cup.deal_seed() != s0, "a level match is played again, with other cards")
	var cr := int(g.S.credits)
	_match(1)
	ok(cup.foe() == "" and not cup.playing() and cup.winner() != "" and cup.winner() != "you", "lose once and you are out, and the others play on")
	ok(int(g.S.credits) == cr and cup.cur().spoils.is_empty(), "with nothing")
	ok(cup.cur().rounds.size() == 3 and cup.cur().rounds.all(func(l): return not l.has("you")), "you are in none of the later rounds")
	ok(cup.played(0) == 0 and not cup.can_enter(), "and can't come back")
	_hold("lanes")
	cup.enter()
	_match(0)
	_match(0)
	cr = int(g.S.credits)
	ok(_match(1) == 2000 and int(g.S.credits) == cr + 2000, "losing the final pays the runner-up")
	# a match for its own sake is not the cup's
	_hold("dock")
	cup.enter()
	g.broadside.open("oda", 0, 5)
	g.broadside.count(1)
	ok(cup.round_now() == 0 and cup.foe() != "", "losing at another table leaves the cup alone")
	# a station you can't dock at any more
	_tick(Cup.LAST + 10.0)
	ok(cup.playing(), "it waits")

func test_cup_save():
	_setup()
	var cup = g.broadside.cup
	_hold("captains")
	cup.enter()
	_match(0)
	g.S.broadside = JSON.parse_string(JSON.stringify(g.S.broadside))
	ok(cup.playing() and cup.cur().spoils.size() == 3 and cup.round_now() == 1, "the choice is still there after a save")
	cup.take(2)
	var who: String = cup.foe()
	var seed_: int = cup.deal_seed()
	g.broadside.open(who, 0, seed_, int(cup.cur().n))
	g.S.broadside = JSON.parse_string(JSON.stringify(g.S.broadside))
	ok(cup.foe() == who and cup.deal_seed() == seed_ and g.broadside.in_cup(), "and so is the match")
	g.broadside.drop()               # an update changed the ships
	ok(not g.broadside.in_cup() and cup.foe() == who and cup.round_now() == 1, "one that can't go on is played again")
	_match(0)
	ok(cup.round_now() == 2, "and counts")
	var old: Dictionary = g.broadside.store_default()      # from before there were cups
	old.erase("cup")
	g.S.broadside = old
	ok(cup.phase() == "" and cup.text(0) == "" and not g.broadside.in_cup(), "an old save has no cup on")
	_tick(1.0)
	ok(float(cup.st().next) > 0.0, "and gets its first in a while")

func _button(b, text: String):
	for q in b.over_.find_children("*", "Button", true, false):
		if str(q.get("text")).contains(text) or q.find_children("*", "Label", true, false).any(func(l): return l.text.contains(text)):
			return q
	return null

func test_cup_table():
	_setup()
	var cup = g.broadside.cup
	for k in Cup.KINDS:
		_setup()
		_hold(k)
		var b = Board.new(g, null)
		b.at_cup = true
		g.add_child(b)
		ok(b.over_ is Board.CupPage and b.over_.words()[0] == "One seat is open", "%s: the board first" % k)
		b.over_._enter()
		ok(cup.playing() and b.over_.words()[0].contains(str(People.who(cup.foe()).name)), "%s: then who you meet" % k)
		b.deal(cup.foe(), 0, cup.deal_seed(), int(cup.cur().n))
		ok(b.cup_match and b.draft != null, "%s: ships are picked as always" % k)
		b.close()
		b = Board.new(g, null)           # at any other table
		g.add_child(b)
		ok(b.m != null and b.cup_match, "%s: the match goes on at the next table" % k)
		b.resign()
		ok(not cup.playing() and cup.winner() != "", "%s: resigning is losing" % k)
		b._page(Board.CupPage.new(b))
		ok(b.over_.words()[0].contains("took it"), "%s: and the board says who won" % k)
		b.close()
	_setup()
	_hold("dock")
	cup.enter()
	_match(0)
	var b = Board.new(g, null)
	b.at_cup = true
	g.add_child(b)
	ok(b.over_.spoils != null and b.over_.spoils.get_child_count() == 3, "three cards are laid out")
	b.over_.spoils.get_child(0).pressed.emit()
	ok(cup.cur().spoils.is_empty() and b.over_.spoils == null, "you take one by touching it")
	_match(0)
	cup.take(0)
	b.setup()
	ok(b.over_.words()[0].contains("is yours"), "the board of a cup you won")
	b.close()
	cup.st().cur = {}
	b = Board.new(g, null)
	b.at_cup = true
	g.add_child(b)
	ok(b.over_ is Board.Setup and People.LIST.has(b.over_.who), "no cup: a table like any other")
	b.close()

func _enter(wi: int):
	var ex = g.exchange
	if ex.node != null:
		ex._unmount()
	var o := {"wi": wi, "label": ex.label(wi).to_upper(), "region": FS.station_key(g, g.db.system_of(wi))}
	ex._swap(ex.hall_scene(o), o)
	return ex.node

func test_cup_ground():
	_setup()
	var cup = g.broadside.cup
	for key in ["crossroads", "kepler", "haven", "free_port", "clan_hold"]:
		var si := _hold(["dock", "lanes", "captains"][key.length() % 3], key)
		var wi: int = g.universe.station_planet(si)
		g.S.current = wi
		g.rocks.ensure(wi)
		var room = _enter(wi)
		var d = room.cup
		ok(cup.fits(si) and d != null and d.c != Vector2.INF, "%s: has the ground" % key)
		if d == null or d.c == Vector2.INF:
			continue
		ok(d.tables.size() >= 2 and d.places.size() >= 6, "%s: with tables and places to look on (%d, %d)" % [key, d.tables.size(), d.places.size()])
		ok(not d.real and d.watch.m != null and d.seats.size() >= 3, "%s: two of them play over the middle" % key)
		var q: Vector2 = d.c + Vector2(0, 58)
		ok(not room.blocked(q, 6.0) and d.near(q) != null, "%s: you can stand at the table" % key)
		var way: AStar2D = room.crowd.way(0)[0]
		var a: int = room.crowd.tile_at(0, room.stops[room.area_of(room._tiles(q))].p if room.has_method("ride_tube") and not room.stops.is_empty() else room.player.p)
		var e: int = room.crowd.tile_at(0, q)
		ok(a >= 0 and e >= 0 and not way.get_id_path(a, e).is_empty(), "%s: and walk there" % key)
		ok(cup.gossip(si).size() >= 4 and cup.gossip(si + 1).is_empty(), "%s: people talk about it" % key)
		var n: int = d.seats.size()
		cup.enter()
		var m = g.broadside.open(cup.foe(), 0, cup.deal_seed(), int(cup.cur().n))
		var ai = load("res://src/broadside/ai.gd").new()
		while m.sunk(0) + m.sunk(1) == 0 and not m.over:
			ai.think(m.view(m.turn), "casual")
			ai.step(10000000)
			m.play(ai.best)
		g.S.broadside.game = m.save()
		d.refresh()
		ok(d.real and d.watch.up[0].size() == 4 and d.watch.sunk(0) == m.sunk(0) and d.watch.sunk(1) == m.sunk(1), "%s: your own match hangs over the table, without the ships that were sunk" % key)
		_match(0)
		d.refresh()
		ok(d.seats.size() <= n and d.faces.any(func(f): return f[0] == "you"), "%s: the board follows the cup" % key)
		cup.st().cur.t1 = 0.0
		cup.st().cur.rounds = [["pip"], ["pip"], ["pip"], ["pip"]]
		cup.cur().spoils = []
		_tick(1.0)
		ok(not cup.cur().is_empty(), "%s: it isn't cleared away round you" % key)
	g.exchange._unmount()
	_tick(1.0)
	ok(cup.cur().is_empty(), "but it is once you leave")
	g.S.current = 0

## The matches you can look on at (watch.gd): real ones, and the cup goes by them.
func test_watch():
	_setup()
	var cup = g.broadside.cup
	_hold("lanes", "kepler")
	var wi: int = g.universe.station_planet(int(cup.cur().si))
	g.S.current = wi
	g.rocks.ensure(wi)
	var room = _enter(wi)
	var d = room.cup
	var w = d.watch
	for id in g.broadside.Ships.ids():
		var s = room.vox.sprite(w.model(id))
		ok(s != null and float(s.w) * float(s.h) * float(s.depth) * 4e-6 < 0.7, "%s: a small model, light enough for a phone" % id)
	ok(w.cut(room.vox, w.model("claymore")).all(func(n): return room.vox.has_sprite(n)), "a lost ship comes in two halves")
	var a: String = w.who[0]
	var b: String = w.who[1]
	ok(d.pairs.size() == 3 or d.tables.size() < 4, "the round's other matches are at the other tables")
	var fired := 0
	var names := {}
	var n := 0
	while w.over == -2 and n < 60000:
		n += 1
		var was: bool = w.beat.is_empty()
		w.step(0.1)
		if was and not w.beat.is_empty():
			fired += 1
			ok(w.beat.board.size() == 3 and (w.beat.cards[0].size() == 2 or w.beat.folded >= 0), "a battle is shown with its five cards")
			if w.beat.who >= 0:
				names[w.Rules.KINDS[w.Rules.kind_of(w.beat.sc[w.beat.who])]] = true
	ok(w.over != -2 and w.m.over and fired >= 4 and not names.is_empty(), "it is played to its end (%d battles, %.0f s)" % [fired, w.clock])
	ok(w.sunk(0) == w.m.sunk(0) and w.sunk(1) == w.m.sunk(1), "and what is seen to sink is what was sunk")
	if w.over >= 0:
		cup.watched(a, b, w.who[w.over])
		ok(cup.seen(a) == w.who[w.over] and cup.seen(b) == w.who[w.over], "the cup keeps who won it")
		cup.watched(a, b, w.who[1 - w.over])
		ok(cup.seen(a) == w.who[w.over], "a second match between them is for fun")
		cup.enter()
		_match(0)
		ok(cup.round_(1).has(w.who[w.over]) and not cup.round_(1).has(w.who[1 - w.over]), "and that is who comes through")
	var l: Array = room.corners.groups
	ok(l.size() >= 1 and l.all(func(q): return q.others.size() >= 2 and q.who[0] != q.who[1]), "people sit round the station's own tables (%d)" % l.size())
	var all: Array = []
	for q in l:
		all += q.who
		var p: Vector2 = q.at + Vector2(0, 24)
		var x = q.near(p)
		ok(not room.blocked(p, 6.0) and x != null and x.who == q.who, "and you can always sit down with them")
	ok(all.all(func(k): return all.count(k) == 1), "nobody sits at two of them")
