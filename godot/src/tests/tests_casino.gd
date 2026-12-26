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
	return [test_orbit, test_redline, test_meteors, test_reels, test_money, test_tables, test_high]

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
				if fits and not (Rect2(Vector2.ZERO, m.seen).encloses(m.spots[s]) and (m.spots[s] as Rect2).size.x > 15.0):
					fits = false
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
