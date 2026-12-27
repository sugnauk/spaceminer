extends RefCounted
## The casino (src/casino/): the odds of its games worked out in full, its money,
## its tables played through, and the hall.

const Orbit := preload("res://src/casino/orbit.gd")
const Redline := preload("res://src/casino/redline.gd")
const Meteors := preload("res://src/casino/meteors.gd")
const Reels := preload("res://src/casino/reels.gd")
const DT := 1.0 / 30.0

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_orbit, test_redline, test_meteors, test_reels, test_money, test_tables, test_high, test_place, test_hall, test_night, test_gala, test_guests, test_company, test_home_reels, test_heist_plan, test_heist_below, test_heist_out]

func ok(c: bool, what: String):
	t.ok(c, what)

func rich(n := 100000.0):
	g.S = g.new_state(true)
	g.S.credits = n

func test_orbit():
	var l := Orbit.RING.duplicate()
	l.sort()
	ok(l == range(25) and Orbit.EMBER.size() == 12, "twenty-five pockets, twelve of them ember")
	var keys: Array = Orbit.HALVES + ["n0", "n7", "n24", "t0", "t1", "t2"]
	var fair := true
	for k in keys:
		var sum := 0
		for n in range(25):
			sum += Orbit.back(k, n)
		fair = fair and sum == 24
	ok(fair, "every bet gives back 24 in 25")
	var turns := true
	for i in range(1, 25):
		turns = turns and (i == 1 or Orbit.ember(Orbit.RING[i]) != Orbit.ember(Orbit.RING[i - 1]))
	ok(turns, "ember and ice take turns round the wheel")

func test_redline():
	ok(Redline.heat([12, 12, 7]) == 21 and Redline.heat([12, 11]) == 21 and Redline.heat([11, 10, 0]) == 22, "aces are one or eleven")
	ok(Redline.soft([12, 4]) and not Redline.soft([12, 4, 11]) and Redline.perfect([12, 8]) and not Redline.perfect([12, 4, 2]), "what a soft hand and a perfect burn are")
	var put := 0.0
	var back := 0.0
	var good := true
	for i in range(30000):
		var m := Redline.new()
		m.start(100.0, 1000 + i)
		var n := 0
		while not m.over and n < 30:
			n += 1
			match m.book():
				"hit": m.hit()
				"stand": m.stand()
				"double": m.double_up()
				"split": m.split()
		good = good and m.over and (m.house.size() == 2 or Redline.heat(m.house) >= 17)
		for h in m.hands:
			put += h.bet
		back += m.paid
	ok(good, "every hand ends, and the house draws to seventeen")
	ok(back / put > 0.965 and back / put < 1.005, "played by the book it gives back about 99 in 100 (%.1f)" % (back / put * 100.0))
	var m := Redline.new()
	m.start(50.0, 5)
	var c := Redline.new()
	ok(c.load_(JSON.parse_string(JSON.stringify(m.save()))) and c.hands[0].cards == m.hands[0].cards and c.bag == m.bag, "a hand can be put down and taken up again")

## Every throw there is, worked out: what one credit on a bet gives back.
func test_meteors():
	var dust := 0.0
	for a in range(1, 7):
		for b in range(1, 7):
			var m := Meteors.new()
			m.bets = {"dust": 36.0}
			dust += m.roll(a, b).paid / 1296.0
	ok(absf(dust - 35.0 / 36.0) < 0.0001, "stardust gives back 35 in 36")
	var r := RandomNumberGenerator.new()
	r.seed = 4
	var got := {"safe": 0.0, "hit": 0.0, "6": 0.0, "10": 0.0}
	var put := got.duplicate()
	for k in got:
		var m := Meteors.new()
		for i in range(60000):
			if not m.bets.has(k):
				if k in ["safe", "hit"] and m.course != 0:
					m.course = 0
				m.bets[k] = 30.0
				put[k] += 30.0
			got[k] += m.roll(r.randi_range(1, 6), r.randi_range(1, 6)).paid
	ok(got.safe / put.safe > 0.95 and got.safe / put.safe < 1.01 and got.hit / put.hit > 0.95 and got.hit / put.hit < 1.01, "for or against the ship, about 98 in 100 (%.3f, %.3f)" % [got.safe / put.safe, got.hit / put.hit])
	# a number is paid until a 7: 5 sixes to 6 sevens at 7 for 6, 3 tens to 6 sevens at 9 for 5
	ok(absf(got["6"] / put["6"] - 35.0 / 36.0) < 0.05 and absf(got["10"] / put["10"] - 0.9) < 0.06, "the numbers keep a little too (%.3f, %.3f)" % [got["6"] / put["6"], got["10"] / put["10"]])
	var m := Meteors.new()
	m.bets = {"safe": 10.0, "6": 60.0}
	var o := m.roll(2, 2)
	ok(m.course == 4 and o.paid == 0.0 and not m.open("safe") and m.open("6"), "four is the course, and the bet on the ship is shut")
	o = m.roll(3, 3)
	ok(o.paid == 70.0 and m.bets["6"] == 60.0, "a six pays 70 for 60 and stays up")
	o = m.roll(3, 1)
	ok(o.over and o.safe and o.paid == 20.0 and m.course == 0 and m.bets.has("6"), "the course comes again: safe")
	o = m.roll(3, 4)
	ok(o.over and o.lost == ["6"] and m.bets.is_empty(), "a seven clears the numbers")

func test_reels():
	var n: int = Reels.STRIPS[0].size()
	var times := 0.0
	var pots := 0
	for a in range(n):
		for b in range(n):
			for c in range(n):
				var o := Reels.read([a, b, c])
				times += o.times
				pots += 1 if o.pot else 0
	var back: float = times / pow(n, 3) / Reels.LINES.size() + Reels.FEED
	ok(pots == 1 and back > 0.94 and back < 0.97, "the reels give back %.1f in 100 with the pot, which is one spin in %d" % [back * 100.0, int(pow(n, 3))])

func test_money():
	rich()
	var c = g.casino
	ok(not c.take("orbit", 100001.0) and not c.take("orbit", 0.0) and g.S.credits == 100000.0, "you can't bet what you haven't got")
	ok(c.take("orbit", 100000.0) and g.S.credits == 0.0, "but all of it")
	c.pay("orbit", 2400.5)
	ok(g.S.credits == 2400.0 and c.st().tally.orbit == [100000.0, 2400.0, 2400.0], "it is paid in whole credits and counted")
	rich(1e9)
	ok(c.chips().size() == 5 and c.chips()[-1] >= 1e8, "a rich captain gets chips to match")
	rich(40.0)
	ok(c.chips()[0] == 1.0, "and a poor one small ones")
	rich()
	var stops := [Reels.STRIPS[0].find(7) - 1, Reels.STRIPS[1].find(7) - 1, Reels.STRIPS[2].find(7) - 1]
	var o: Dictionary = c.spin(100.0, stops)
	ok(o.pot and o.won >= 5002.0 and c.st().pot == Reels.SEED, "three black holes empty the pot")

## Each table is played with taps for a while: no credit comes or goes that the
## tally doesn't know of.
func test_tables():
	for id in g.casino.GAMES:
		rich()
		var over := CanvasLayer.new()
		g.add_child(over)
		var m: Control = g.casino.screen(id)
		over.add_child(m)
		m.set_process(false)
		m._process(DT)
		var rounds := 0
		var fits := true
		for i in range(1500):
			for s in m.spots:
				var r: Rect2 = m.spots[s]
				var on := Rect2(m.on_screen(r.position), Vector2.ZERO).expand(m.on_screen(r.end))
				fits = fits and Rect2(Vector2.ZERO, m.seen).encloses(on) and on.size.x > 15.0
			if m.main.is_valid():
				m.main.call()
				rounds += 1
			elif not m.spots.is_empty() and m._last.size() > 0:
				m.lay_chip(m.spots.keys()[i % m.spots.size()])
			m._process(DT)
		var l: Array = g.casino.st().tally.get(id, [0.0, 0.0, 0.0])
		ok(rounds > 5 and absf(float(g.S.credits) - (100000.0 - l[0] + l[1])) < 0.5, "%s: %d buttons pressed, the books are right" % [id, rounds])
		ok(fits, "%s: every spot is on the screen" % id)
		m.close()
		over.queue_free()
	# a hand you got up from waits for you
	rich()
	var a: Control = g.casino.screen("redline")
	g.add_child(a)
	a.set_process(false)
	a.lay_chip("bet")
	a.deal(5)
	var held: Array = a.m.hands[0].cards.duplicate()
	a.close()
	var b: Control = g.casino.screen("redline")
	g.add_child(b)
	ok(b.m != null and b.m.hands[0].cards == held and not b.counted, "your hand is as you left it")
	b.close()

func test_high():
	rich(80000.0)
	g.S.play_time = 5000.0
	var l: Array = g.broadside.stakes("vane")
	ok(l.has(5000) and l[-1] == 80000 and g.broadside.stakes("mother")[-1] == 2500, "the house plays for all you have, and nobody else does")
	g.broadside.open("vane", 80000, 3)
	ok(g.S.credits == 0.0, "the stake is down")
	g.broadside.count(0)
	ok(g.S.credits == 160000.0 and g.broadside.stakes("vane")[-1] == 2500, "it pays double, and then she wants a rest")
	g.S.play_time = 5000.0 + g.casino.AGAIN
	ok(g.broadside.stakes("vane")[-1] == 160000, "half an hour later she is back")

## Where it hangs, its dock, and walking in and out.
func test_place():
	rich()
	var c = g.casino.space
	var w: int = c.wi()
	ok(w >= 0 and int(g.db.system_of(w)) == c.si(), "it hangs in Ember Verge")
	var p: Vector2 = c.pos()
	var rg: Dictionary = g.rocks.ring(w)
	ok(p.distance_to(rg.c) > float(rg.out) + c.HALF.y, "clear of the belt")
	for x in g.exchange.spots(w):
		ok(p.distance_to(x) > 2200.0, "and of the station")
	ok(c.ports(0).is_empty() and c.bodies(0).is_empty() and c.sprite_names(0).is_empty(), "there is only the one")
	var ps: Array = g.exchange.ports(w).filter(func(q): return str(q.kind) == "casino")
	ok(ps.size() == 1 and g.exchange.port_label(ps[0]) == c.NAME, "it has a dock")
	var pt: Dictionary = ps[0]
	var clear := true
	for i in range(12):                  # the lane and the way over the quay are free
		var q: Vector2 = (pt.entry as Vector2).lerp(pt.bay, i / 11.0)
		for b in g.casino.space.bodies(w):
			clear = clear and q.distance_to(b[0]) > float(b[1]) + 20.0
	ok(clear, "nothing solid stands in its lane")
	ok(c.clear_spot(w, p + Vector2(100, 60)).distance_to(p) > 700.0, "jobs are put elsewhere")
	for q in c.sprite_names(w):
		if not ResourceLoader.exists("res://assets/voxel/%s.png" % q) or load("res://assets/voxel/%s.png" % q).get_width() > 16384:
			ok(false, "%s is there and a phone can hold it" % q)

func test_hall():
	rich()
	var ex = g.exchange
	var o: Dictionary = g.casino.space.dock_opts()
	o.wi = g.casino.space.wi()
	if ex.node != null:
		ex._unmount()
	g.S.current = o.wi
	ok(ex.hall_scene(o) == ex.CASINO, "the lift from the hangar comes up in the hall")
	ex._swap(ex.CASINO, o)
	var room = ex.node
	ok(room != null and room.tables.size() > 18, "you can walk aboard (%d tables and machines with a place free)" % (room.tables.size() if room != null else 0))
	if room == null:
		return
	# from the lift you can walk to every kind of table
	var gr = room.FLOORS[0].grid
	var T: float = room.T
	var start: Vector2 = room.player.p
	var open := {Vector2i(floori(start.x / T), floori(start.y / T)): true}
	var todo: Array = open.keys()
	while not todo.is_empty():
		var a: Vector2i = todo.pop_back()
		for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var b: Vector2i = a + d
			if open.has(b) or gr.at(b.x, b.y) == room.Grid.VOID or room.blocked((Vector2(b) + Vector2(0.5, 0.5)) * T, 5.0):
				continue
			open[b] = true
			todo.append(b)
	var got := {}
	for q in room.tables:
		for b in open:
			var p: Vector2 = (Vector2(b) + Vector2(0.5, 0.5)) * T
			if (q.r as Rect2).has_point(p) and absf(room.floor_z(p) - room.floor_z(q.p)) < room.STEP:
				got[q.id] = int(got.get(q.id, 0)) + 1
				break
	ok(got.size() == 5 and got.values().reduce(func(a, b): return a + b, 0) == room.tables.size(), "every table can be walked up to %s" % str(got))
	for id in ["orbit", "redline", "meteors", "reels", "broadside"]:
		var q: Dictionary = room.tables.filter(func(x): return x.id == id and (not x.has("seat") or x.seat.taken == null))[0]
		for b in open:
			var p: Vector2 = (Vector2(b) + Vector2(0.5, 0.5)) * T
			if (q.r as Rect2).has_point(p) and absf(room.floor_z(p) - room.floor_z(q.p)) < room.STEP:
				room.player.p = p
				room.update_near()
				if room.near is Dictionary and str(room.near.get("play", "")) == id:
					break
		room.interact()
		ok(room.modal != null, "the use key opens %s" % id)
		if room.modal == null:
			continue
		var m = room.modal
		if id != "broadside":                # you sit there, and every spot is in sight and can be tapped
			var stood: Vector2 = room.player.p
			ok(stood.is_equal_approx((room.near.p as Vector2) + room.MINE[id]) and room.at_table == m, "%s: you have a place" % id)
			for i in range(90):
				room._process(DT)
				m._process(DT)
			var good := true
			for s in m.spots:
				var tap := InputEventMouseButton.new()
				tap.button_index = MOUSE_BUTTON_LEFT
				tap.pressed = true
				tap.position = m.on_screen((m.spots[s] as Rect2).get_center())
				var had: float = m.put_down()
				m._gui_input(tap)
				good = good and Rect2(Vector2.ZERO, m.seen).has_point(tap.position) and (m.put_down() > had or not m.takes(s))
			ok(good, "%s: a tap on the screen finds its spot on the table" % id)
		m.close()
		room.modal = null
		ok(not room.seated and room.gaze == null, "%s: and you get up again" % id)
	ex._unmount()
	g.S.current = 0

## How many guests are about at an hour of the stations' clock.
func _about(room, h: float) -> int:
	g.S.play_time = fposmod(h - g.routines.FIRST, 24.0) * g.routines.HOUR
	room.day.settle()
	return room.crowd.npcs.filter(func(n): return str(n.state) != "gone").size()

func test_night():
	rich()
	var room = _hall()
	var noon := _about(room, 12.0)
	var late := _about(room, 23.0)
	ok(noon > 15 and late > noon * 2, "a few guests at noon (%d), a full house at eleven at night (%d)" % [noon, late])
	var plain: Array = room.props[0].map(func(p): return str(p[0])).filter(func(n): return n.begins_with("vx_int_wall") or n.begins_with("vx_int_rail") or n.begins_with("vx_int_deck") or n.begins_with("vx_int_stairs"))
	ok(plain.is_empty(), "none of its walls, rails and stairs is a station's %s" % str(plain.slice(0, 3)))
	room._music(DT)
	ok(g.audio.score.on_stage == "house" or g.audio.score == null, "the house band plays")
	g.casino.take("orbit", 10.0)
	g.casino.pay("orbit", 20.0)
	room._music(DT)
	ok(room.band == 0.0, "twice your bet is no big win")
	g.casino.take("orbit", 10.0)
	g.casino.pay("orbit", 360.0)
	room._music(DT)
	ok(room.band > 0.0 and int(g.audio.score.stage_to) == 1, "the band gets up when you win big")
	g.exchange._unmount()

func test_gala():
	rich()
	var n = g.casino.night
	var si: int = g.db.system_of(g.casino.space.wi())
	var days: Array = range(12).filter(func(d): return n.gala(d * n.DAY + 1.0))
	ok(days == [n.GALA, n.GALA + n.EVERY], "one day in %d is gala night %s" % [n.EVERY, str(days)])
	g.S.play_time = 100.0
	ok(n.gala_text(si) == "" and n.here().size() <= 1, "an ordinary day: no word of it and one captain")
	g.S.play_time = (n.GALA - 1) * n.DAY + 100.0
	ok(n.gala_text(si) != "" and n.gala_text(si + 1) == "", "the galaxy map tells of it a day ahead, at its own system (%s)" % n.gala_text(si))
	var told := func(): return g.news.st().items.filter(func(e): return str(e.text).begins_with("Gala night")).size()
	n.step(true)
	n.step(true)
	g.S.play_time = n.GALA * n.DAY + 100.0
	n.step(true)
	ok(told.call() == 1, "the news has it once (%d)" % told.call())
	var l: Array = n.invited(g.S.play_time)
	ok(l.size() > 1 and n.here().size() > 1, "more captains come (%d)" % n.here().size())
	var room = _hall()
	var up: Array = room.props[0].map(func(p): return str(p[0]))
	ok(up.count("vx_cas_gala_string") == room.STRINGS.size() and up.count("vx_cas_gala_banner") == room.BANNERS.size() and room.sparks != null, "the hall is dressed")
	room._music(DT)
	ok(g.audio.score == null or int(g.audio.score.stage_to) == 1, "the band plays flat out")
	g.exchange._unmount()
	g.S.play_time = 100.0
	room = _hall()
	ok(room.sparks == null and not room.props[0].any(func(p): return str(p[0]).begins_with("vx_cas_gala")), "and it is all taken down after")
	g.exchange._unmount()

func test_guests():
	rich()
	var room = _hall()
	_about(room, 23.0)
	var at: Array = room.spots[0].filter(func(s): return s.has("play") and s.taken != null)
	ok(at.size() > 20, "they play and look on (%d places taken)" % at.size())
	var mine := true
	for q in room.tables:
		mine = mine and (q.has("seat") or not room.spots[0].any(func(s): return (s.p as Vector2).distance_to(q.p + room.MINE.get(q.id, Vector2(0, 24))) < 4.0))
	ok(mine, "your own place at every table stays free")
	var was := {}
	for n in room.crowd.npcs:
		was[n.id] = n.p
		n.t = minf(float(n.t), 2.0)
	for i in range(900):
		room.crowd.step(DT, 0)
	var moved: Array = room.crowd.npcs.filter(func(n): return not n.has("rt") and (n.p as Vector2).distance_to(was[n.id]) > 60.0)
	ok(moved.size() > 8, "and go from one game to the next (%d moved)" % moved.size())
	g.exchange._unmount()

func test_company():
	rich()
	var i: int = g.casino.night.captain(g.captains.now())
	var a: Dictionary = g.captains.at(i)
	ok(str(a.event) == "play" and g.captains.doing(i) == "play", "one captain spends the day at the casino")
	ok(not g.captains.docked_at(g.casino.space.wi()).has(i), "and not at the station beside it as well")
	var c: Dictionary = g.crew.hire(g.crew.Gen.roll("casino:test"), 0.0)
	c.duty = true
	c.ride = true                    # the first ship has no bunk to spare
	c.bond = 80.0
	ok(g.crew.aboard().has(c), "somebody flies with you")
	g.casino.night.st().next = 0.0
	g.casino.night.step(true)
	ok(int(g.casino.night.st().who) == 0, "nobody asks while you are docked")
	g.casino.night.step(false)
	ok(int(g.casino.night.st().who) == int(c.id), "they ask to go to the casino")
	var room = _hall()
	ok(room.crew.size() == 1 and is_same(room.crew[0].spot.taken, c) and float(c.bond) == 80.0 + g.casino.night.BOND, "take them, and they sit down at a table and like you for it")
	ok(room.regulars.captains.size() == 1 and int(room.regulars.captains[0].regular.captain) == i, "the captain of the day is in the hall")
	g.exchange._unmount()

func test_home_reels():
	rich(5000.0)
	var m = g.arcade.at_home("reels")
	g.add_child(m)
	m.house.take("reels", 100.0)
	m.house.pay("reels", 700.0)
	ok(float(g.S.credits) == 5000.0 and m.house.purse() == m.house.DRAWER + 600.0 and g.casino.st().tally.is_empty(), "the machine at home runs on tokens, not money")
	ok(m.house.money(40.0) == "40 tokens", "and says so")
	m.close()

# ---------------------------------------------------- the heist (careers/casino_heist.gd)

func _hall(opts := {}):
	var ex = g.exchange
	if g.scenes.in_mode():
		g.scenes._unmount()
	if ex.node != null:
		ex._unmount()
	var o: Dictionary = g.casino.space.dock_opts()
	o.wi = g.casino.space.wi()
	o.merge(opts, true)
	g.S.current = o.wi
	ex._swap(ex.CASINO, o)
	return ex.node

func _below(way: String, crew := []):
	rich()
	g.S.current = g.casino.space.wi()
	var b = g.bigjob
	b.st().merge({"stage": "go", "found": b.WAYS.keys(), "way": way, "crew": crew, "tier": 1}, true)
	if g.scenes.in_mode():
		g.scenes._unmount()
	g.ground.ensure_mode()
	ResourceLoader.load_threaded_request(str(g.scenes.modes.casinovault.scene))
	g.scenes._mount("casinovault", {"mission": b.contract(), "way": way, "back": {}})
	return g.scenes.mode_node

func test_heist_plan():
	rich()
	var b = g.bigjob
	ok(not b.open() and not b.take(), "he says nothing about it to a stranger")
	g.heists.st().done = b.FIRST
	ok(b.open() and b.owed() == 0.0, "after a few break-ins he does, and nothing of yours is in the vault")
	g.casino._row("orbit")[0] = 9000.0
	g.casino._row("orbit")[1] = 2500.0
	g.casino._row("redline")[1] = 1000.0
	ok(b.owed() == 5500.0, "what you have lost there, less what you have won, is")
	g.casino._row("redline")[1] = 9000.0
	ok(b.owed() == 0.0, "ahead of the house, none of it is yours")
	g.casino._row("redline")[1] = 0.0
	ok(b.take() and b.stage() == "case" and not b.plan("dock", []), "first you go and look")
	var room = _hall()
	for k in room.watch.SPOTS:
		var p: Vector2 = room.watch._at(room.watch.SPOTS[k]) + Vector2(0, 24)
		ok(not room.blocked(p, 6.0) and absf(room.floor_z(p) - room.floor_z(room.player.p)) < 1.0, "%s: you can stand there" % k)
	room.player.p = room.watch.boss.p + Vector2(0, 20)
	room.watch.boss.face = PI * 0.5
	ok(str(room.watch.near().job) == "wait", "no pass while they look at you")
	room.watch.boss.face = -PI * 0.5
	room.near = room.watch.near()
	room.interact()
	ok(b.found("front") and b.stage() == "plan", "from behind it is yours")
	ok(b.lock("dock", []) != "" and b.lock("front", ["wire", "box"]) != "" and b.plan("front", ["wire"]), "planned with what you found and whom he lends you")
	ok(b.entries(_App.new()).size() == 1, "it is on the contracts page")
	var w: Array = b.worth(b.BAGS)
	ok(float(w[0]) < b.house(1) and float(w[1]) == 6500.0, "the crew are paid by the house, never out of your own money")

class _App:
	func _e(key, cat, title, reward, sub, active) -> Dictionary:
		return {"key": key, "cat": cat, "title": title, "reward": reward, "sub": sub, "active": active}

func test_heist_below():
	for way in ["front", "service", "dock"]:
		var room = _below(way)
		ok(room.passes() == (way != "dock"), "%s: %s" % [way, "nobody minds you at first" if way != "dock" else "out of a crate you are nobody's guest"])
		for i in range(room.rooms.size()):
			var to: bool = room.path_to(room.player.p, room.clear_spot(room.room_centre(i))).size() > 1 or room.in_room(room.player.p, i)
			ok(to == (i != room.goal_room), "%s: %s %s" % [way, room.pd.rooms[i][0], "can be walked to" if i != room.goal_room else "is behind the door"])
		for q in room.goals:
			ok(not room.blocked(q.p, 7.0), "%s: you can stand at %s" % [way, q.name])
		for w in room.way_out:
			ok(room.path_to(room.player.p, w.p).size() > 1 or room.player.p.distance_to(w.p) < 60.0, "%s: you can get out by %s" % [way, w.name])
		room._finish(room.goals[0])
		ok(room.path_to(room.player.p, room.goals[4].p).size() > 1, "%s: the door open, you can go in" % way)
	# the staff
	var r = _below("dock")
	var c: Dictionary = r.staff[0]
	r.t = 10.0
	r.enemies.clear()
	r.player.p = r.clear_spot(c.p + Vector2(0, 70))
	for i in range(60):
		r._step_staff(c, DT)
	ok(str(c.st) == "run" and r.sec.panels.size() > 0, "a clerk who sees you runs for the alarm")
	r.player.aim = true
	r.aim = ((c.p as Vector2) - (r.player.p as Vector2)).normalized()
	r._step_staff(c, DT)
	ok(str(c.st) == "held", "a gun stops them")
	r.player.aim = false
	r.player.p = Vector2(-999, -999)
	c.st = "run"
	for i in range(1200):
		if not r.alarm:
			r._step_staff(c, DT)
	ok(r.alarm and r.way_out[0].shut and r.way_out[1].shut and not r.way_out[2].get("shut", false), "at the panel it rings: only the docks stay open")
	r = _below("service", ["driver", "box", "wire"])
	ok(bool(r.sec.looped) and r.work_t() == r.DOOR_T * 0.5, "the wire and the box man do their part")
	r.raise_alarm()
	ok(not r.shut_way.get("shut", false) and r.way_out[0].shut, "the driver holds the way you came by")
	for q in r.goals:
		r._finish(q)
	ok(r.bags == g.bigjob.BAGS and not r.want_sprint(Vector2.RIGHT) and r.pace_mult() < 0.7, "six bags, and you walk like it")

func test_heist_out():
	var b = g.bigjob
	var r = _below("dock")
	g.casino._row("orbit")[0] = 6000.0
	var cr: float = g.S.credits
	var want: Array = b.worth(3)
	ok(want[1] == 3000.0, "half the bags, half of your own money")
	g.exchange.last_home = false
	b.leave("dock", 3, false, {})
	ok(g.S.credits == cr + float(want[0]) + 3000.0 and b.owed() == 3000.0 and b.stage() == "" and b.wait() > 0.0 and not b.take(), "out by the docks: paid, and the vault needs time to fill")
	g.S.play_time = float(g.S.get("play_time", 0.0)) + b.AGAIN + 1.0
	ok(b.take(), "then it can be done again")
	# up through the hall
	b.st().merge({"stage": "hall", "way": "front", "bags": 6}, true)
	var room = _hall({"from_job": "front"})
	ok(room.watch.guards.size() == 4 and room.player.p.distance_to(room.watch._at(room.watch.SPOTS.front)) < 40.0, "up in the hall with the bags, and the guards on their rounds")
	for e in room.watch.guards:
		for q in e.way:
			ok(not room.blocked(q, 4.0), "a guard's round is clear")
	cr = g.S.credits
	room.watch.leaving()
	ok(g.S.credits > cr and b.stage() == "" and b.owed() == 0.0, "past them to your berth: paid in full")
	b.st().merge({"stage": "hall", "way": "front", "bags": 6}, true)
	room = _hall({"from_job": "front"})
	var e: Dictionary = room.watch.guards[0]
	room.player.p = e.p + Vector2(0, 40)
	e.face = PI * 0.5
	cr = g.S.credits
	for i in range(40):
		room.watch.step(DT)
	ok(b.stage() == "" and b.banned() and g.S.credits == cr, "seen: they take the bags back, and they know you")
	ok(b.refusal() != "" and b.wait() > b.RETRY and not b.take(), "banned: no docking, and no second try until it is over")
	g.exchange._unmount()
	ok(not g.exchange.dock(g.casino.space.ports(g.casino.space.wi())[0]), "the lane is shut to you")
	var te = g.travel_events
	ok(te.st().debt.get("casino", false) and not te.amb.hunted(), "a hunter is hired, and needs time to find you")
	te.st().clock = float(te.st().clock) + te.amb.HUNT_WAIT + 1.0
	ok(te.amb.hunted(), "then they do")
	te.ev = {"crew": "hunter", "who": "Nobody", "ships": []}
	te.amb._beaten()
	ok(te.st().debt.get("casino", false) and not te.amb.hunted(), "beaten, the casino hires another")
	te.ev = {}
	g.S.play_time = float(g.S.play_time) + b.BAN + 1.0
	te.st().clock = float(te.st().clock) + te.amb.HUNT_WAIT + 1.0
	ok(not b.banned() and b.refusal() == "" and not te.amb.hunted() and te.st().debt.is_empty(), "when the ban is over nobody is looking for you")
	r = _hall()
	g.exchange._unmount()
	g.S.current = 0
