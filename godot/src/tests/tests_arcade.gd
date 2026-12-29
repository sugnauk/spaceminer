extends RefCounted
## The old machines and pool tables (src/arcade/): the four games, eight-ball,
## the lists of best scores, and where they stand in stations and cities.

const Arcade := preload("res://src/arcade/arcade.gd")
const Spots := preload("res://src/arcade/spots.gd")
const Pool := preload("res://src/arcade/pool.gd")
const Darts := preload("res://src/arcade/darts.gd")
const DartsSpot := preload("res://src/arcade/darts_spot.gd")
const Gallery := preload("res://src/arcade/gallery.gd")
const Race := preload("res://src/arcade/race.gd")
const Courses := preload("res://src/arcade/race_courses.gd")
const Sizes := preload("res://src/stations/hangar_sizes.gd")
const DT := 1.0 / 30.0

var t
var g
var st                           # tests_station.gd: walks into a station

func _init(tests):
	t = tests
	g = tests.g
	st = preload("res://src/tests/tests_station.gd").new(tests)

func suites() -> Array:
	return [test_games, test_board, test_pool_rules, test_pool_match, test_touch, test_darts_rules, test_darts_hand, test_darts_match, test_gallery_rules, test_gallery, test_race_rules, test_race, test_race_hangar, test_stations, test_dens, test_cabinets, test_home, test_cities]

func ok(c: bool, what: String):
	t.ok(c, what)

## Every game plays itself to the end, scores on the way, and ends alone when nobody plays.
func test_games():
	for id in Arcade.GAMES:
		var row: Dictionary = Arcade.GAMES[id]
		ok(ResourceLoader.exists("res://assets/voxel/%s.png" % row.model), "%s has its model" % id)
		var game = row.script.new()
		game.start(7)
		var s := 0.0
		while s < 240.0 and not game.over:
			var m: Array = game.demo()
			game.step(DT, m[0], m[1])
			s += DT
		ok(game.score > 0 and game.wave >= 1, "%s plays itself (%d points in %d s)" % [id, game.score, s])
		for h in game.heard:
			if not g.audio.REAL.has("ar_" + h):
				ok(false, "%s has the sound %s" % [id, h])
				break
		game = row.script.new()
		game.start(7)
		s = 0.0
		while s < 400.0 and not game.over:
			game.step(DT, Vector2.ZERO, fmod(s, 0.5) < 0.25)
			s += DT
		ok(game.over and game.lives <= 0, "%s is lost if you only fire (%d s)" % [id, s])

func test_board():
	g.S = g.new_state(true)
	var a = g.arcade
	var l: Array = a.board("swarm", "kepler")
	ok(l.size() == Arcade.KEEP and l == a.board("swarm", "kepler") and l != a.board("swarm", "anvil"), "each machine has a list of its own, always the same")
	ok(a.played("swarm", "kepler", 10) == 0 and int(a.st().best["kepler/swarm"]) == 10, "a poor score is kept but not on the list")
	ok(a.played("swarm", "kepler", int(l[0].score) + 10) == 1 and a.board("swarm", "kepler")[0].you, "the best one tops it")
	ok(a.played("swarm", "kepler", 50) == 0 and a.board("swarm", "kepler")[0].you, "a worse one after changes nothing")
	ok(a.st().tried == ["swarm"], "what you have played is remembered")
	var c: float = g.S.credits
	a.pooled(true)
	ok(a.st().pool == [1, 0] and g.S.credits == c, "pool is counted and pays nothing")

func _rest(p) -> void:
	for i in range(900):
		if not p.moving:
			return
		p.step(DT)

## An open table with only these balls: {id: place}.
func _lay(at: Dictionary, kind: Array) -> Pool:
	var p := Pool.new()
	p.start(1)
	p.opening = false
	p.kind = kind
	for i in range(16):
		p.balls[i].on = at.has(i)
		if at.has(i):
			p.balls[i].p = at[i]
	return p

func test_pool_rules():
	var p := Pool.new()
	p.start(3)
	ok(range(16).all(func(i): return range(i).all(func(j): return p.balls[i].p.distance_to(p.balls[j].p) >= Pool.R * 2.0)), "the rack is sixteen balls and none in another")
	p.shoot(Vector2.RIGHT, 1.0)
	_rest(p)
	ok(not p.moving and range(1, 16).filter(func(i): return p.balls[i].on and p.balls[i].p.x < 135.0).size() >= 3, "a hard break spreads them")
	# a straight one into the far corner
	var line := (Vector2(Pool.L, 0) - Vector2(160, 40)).normalized()
	p = _lay({0: Vector2(160, 40) - line * 40.0, 3: Vector2(160, 40), 8: Vector2(60, 80), 11: Vector2(20, 80)}, [-1, -1])
	p.shoot(line, 0.4)
	_rest(p)
	ok(p.potted.has(3) and p.kind == [0, 1] and p.turn == 0, "potting a plain one makes them yours, and you go on")
	p = _lay({0: Vector2(100, 50), 3: Vector2(30, 80), 8: Vector2(60, 90), 11: Vector2(130, 50)}, [0, 1])
	p.shoot(Vector2.RIGHT, 0.2)
	_rest(p)
	ok(p.turn == 1 and p.hand and p.said.begins_with("Foul"), "theirs first is a foul and gives them the white")
	p.place(Vector2(40, 20))
	ok(p.balls[0].p == Vector2(40, 20) and not p.fits(p.balls[3].p), "who has it in hand sets it down, but not on a ball")
	p = _lay({0: Vector2(160, 40) - line * 40.0, 3: Vector2(30, 80), 8: Vector2(160, 40)}, [0, 1])
	p.shoot(line, 0.4)
	_rest(p)
	ok(p.winner == 1, "the black too soon loses")
	p = _lay({0: Vector2(160, 40) - line * 40.0, 8: Vector2(160, 40), 11: Vector2(30, 80)}, [0, 1])
	p.shoot(line, 0.4)
	_rest(p)
	ok(p.winner == 0, "the black last wins (%s)" % p.said)

## Two of them play whole games: they end, and the better one wins more.
func test_pool_match():
	var done := 0
	var shots := 0
	var good := 0
	for k in range(6):
		var p := Pool.new()
		p.start(100 + k, k % 2)
		for n in range(160):
			if p.winner >= 0:
				break
			var s: Dictionary = p.think(0.95 if p.turn == 0 else 0.1)
			p.shoot(s.dir, s.power)
			_rest(p)
			shots += 1
			if p.balls.any(func(b): return b.on and not Rect2(-8, -8, Pool.L + 16, Pool.W + 16).has_point(b.p)):
				ok(false, "no ball leaves the table")
		done += int(p.winner >= 0)
		good += int(p.winner == 0)
	ok(done == 6, "six games end (%d shots)" % shots)
	ok(good >= 4, "the better player wins more (%d of 6)" % good)

func _touch(i: int, p: Vector2, down: bool):
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = p
	e.pressed = down
	g.get_viewport().push_input(e, true)

func _drag(i: int, p: Vector2):
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = p
	g.get_viewport().push_input(e, true)

## Thumbs on the glass, in a station, with the walking pad about.
func test_touch():
	var was: bool = g.touch
	g.touch = true
	var room = st._enter("crossroads")
	room.open_modal(g.arcade.screen("swarm", "crossroads"))
	var m = room.modal
	var mid: Vector2 = m.seen * 0.5
	_touch(0, mid, true)
	_touch(0, mid, false)
	ok(m.live and m.thumbs.is_empty(), "a tap starts the game")
	var a := Vector2(80, m.seen.y - 90)
	_touch(0, a, true)
	_drag(0, a + Vector2(60, 0))
	_touch(1, Vector2(m.seen.x - 60, a.y), true)
	m._process(0.02)
	ok(m.stick.x > 0.9 and m.fire, "left thumb steers, right one fires, at once")
	_touch(0, a, false)
	_touch(1, a, false)
	m._process(0.02)
	ok(m.stick == Vector2.ZERO and not m.fire, "and both let go")
	m.close()
	ok(room.modal == null, "leaving gives the station back")
	room.open_modal(g.arcade.screen("pool", "crossroads"))
	m = room.modal
	m.rack(5)
	_touch(0, mid, true)
	_drag(0, mid + Vector2(-100, 0))
	ok(m.pull > 0.5 and m.dir.x > 0.99, "pulling back aims the other way")
	_drag(0, mid + Vector2(-2, 0))
	_touch(0, mid, false)
	ok(not m.game.moving, "in again calls it off")
	_touch(0, mid, true)
	_drag(0, mid + Vector2(-100, 0))
	_touch(0, mid + Vector2(-100, 0), false)
	ok(m.game.moving, "letting go shoots")
	m.close()
	g.touch = was

func test_darts_rules():
	for n in Darts.NUMS:
		for by in [1, 2, 3]:
			ok(int(Darts.score(Darts.spot(n, by)).n) == n * by and int(Darts.score(Darts.spot(n, by)).by) == by, "%d times %d is where it should be" % [by, n])
	ok(Darts.score(Vector2.ZERO).n == 50 and Darts.score(Darts.spot(25)).n == 25 and Darts.score(Vector2(0, 17)).n == 0, "the bull, the ring round it, and nothing outside")
	ok(Darts.score(Vector2(8, 0.5)).n == 6 and Darts.score(Vector2(-8, 0.5)).n == 11, "six is on the right, eleven on the left")
	var d := Darts.new()
	d.start()
	for i in range(3):
		d.land(Darts.spot(20, 3))
	ok(d.left[0] == 21 and d.done(), "180 off, and the turn is over")
	d.next()
	d.land(Vector2(0, 17))
	d.land(Vector2(0, 17))
	d.land(Vector2(0, 17))
	d.next()
	d.land(Darts.spot(20))
	d.land(Darts.spot(5))
	ok(d.bust and d.left[0] == 21 and d.done() and d.winner < 0, "too many and the turn counts for nothing")
	for n in range(1, 202):
		var a := Darts.aim_for(n)
		var worth: int = Darts.score(Darts.spot(a[0], a[1])).n
		if worth > n or worth <= 0:
			ok(false, "with %d left it tells you to throw %d" % [n, worth])
	# a poor player and a good one, on their own
	var took: Array = []
	for skill in [0.1, 0.85]:
		var sum := 0
		var r := RandomNumberGenerator.new()
		r.seed = 4
		for k in range(40):
			var m := Darts.new()
			m.start()
			while m.winner < 0 and m.darts[0] < 300:
				m.land(m.theirs(skill, r))
				if m.done() and m.winner < 0:
					m.next()
					m.next()
			sum += m.darts[0]
		took.append(sum / 40.0)
	ok(took[0] > took[1] * 1.3 and took[0] < 60.0 and took[1] > 9.0, "regulars get there in %.0f to %.0f darts" % took)

func test_darts_hand():
	var r := RandomNumberGenerator.new()
	r.seed = 9
	var miss := func(hold: float) -> float:
		var sum := 0.0
		for i in range(300):
			var h := Darts.Hand.new()
			h.t = i * 0.37
			h.rest(Darts.spot(20, 3))
			h.held = 0.0
			while h.held < hold:
				h.step(1.0 / 60.0)
			sum += h.let_go(r).distance_to(Darts.spot(20, 3))
		return sum / 300.0
	var quick: float = miss.call(0.2)
	var still: float = miss.call(1.1)
	var late: float = miss.call(3.4)
	ok(still < 1.1 and quick > still * 2.0 and late > still * 2.0, "a steady throw lands %.1f off, a hasty one %.1f, a late one %.1f" % [still, quick, late])
	var h := Darts.Hand.new()
	h.rest(Vector2.ZERO)
	h.held = 0.0
	for i in range(60):
		h.aim.x += 0.3
		h.step(1.0 / 60.0)
	ok(h.v.x > 10.0 and h.let_go(r).x > h.aim.x - 1.5, "a hand that moves takes the dart along")

func _until(m, phase: String):
	for i in range(4000):
		if m.phase == phase:
			return
		m._process(DT)

func test_darts_match():
	g.S = g.new_state(true)
	var busy = st._enter("crossroads")
	for a in busy.games.list:
		ok(not busy.crowd.npcs.any(func(n): return n.p.distance_to(a.p) < 14.0), "nobody stands in the %s" % a.kind)
	g.S.credits = 1000.0
	var room = st._enter("eidolon")
	var a: Dictionary = room.games.list[0]
	room.player.p = Spots.stand(a)
	room.update_near()
	ok(room.near is Dictionary and is_same(room.near.get("machine"), a), "you are asked to play darts")
	var stood: Vector2 = room.player.p
	room.interact()
	var m = room.modal
	ok(m != null and m.phase == "ask", "the match is offered")
	m.set_process(false)
	m.rng.seed = 3
	var q := Vector2(5.0, 9.0)
	room._process(0.0)
	ok(m.on_board(m.on_screen(q)).distance_to(q) < 0.05, "a point of the screen is a point of the board")
	ok(m.stakes().max() <= int(a.who.most), "for no more than they would play for")
	m.stake = 50
	m.begin()
	ok(int(g.S.credits) == 950, "what you put in leaves your account")
	_until(m, "you")
	ok(m.yours() and (room.player.p as Vector2).distance_to(a.p + DartsSpot.LINE) < 2.0, "you walk up to the line")
	# a tap throws nothing
	_down(m, 0, Vector2(300, 300))
	_lift(m, 0, Vector2(300, 300))
	ok(m.hand.held < 0.0 and a.fly.is_empty(), "a tap throws nothing")
	# dragging moves the ring as far as the finger went
	_down(m, 0, Vector2(300, 300))
	var was: Vector2 = m.hand.aim
	var e := InputEventScreenDrag.new()
	e.index = 0
	e.position = Vector2(340, 300)
	e.relative = Vector2(40, 0)
	m._input(e)
	ok(m.hand.aim.x > was.x + 0.5 and absf(m.hand.aim.y - was.y) < 0.1, "a drag moves the ring")
	m.hand.aim = Darts.spot(20, 3)
	for i in range(33):
		m._process(DT)
	ok(m.hand.steady() and m.pose() == "act:swing0:idle", "held, it comes to rest and your arm is back")
	_lift(m, 0, Vector2(340, 300))
	ok(not a.fly.is_empty(), "letting go throws")
	for i in range(20):
		m._process(DT)
	ok(a.stuck.size() == 1 and m.game.thrown.size() == 1 and m.game.left[0] < 201, "and it sticks and counts (%s)" % m.game.thrown[0].text)
	m.game.left[0] = 1
	m.game.before = 1
	m.game.thrown = []
	for i in range(4):
		if m.phase != "you" or m.game.winner >= 0:
			break
		m.hand.rest(Darts.spot(1) + Vector2.ZERO)
		m._hold(-1)
		for j in range(33):
			m._process(DT)
		m._release()
		for j in range(20):
			m._process(DT)
	_until(m, "over")
	ok(m.game.winner == 0 and int(g.S.credits) == 1050 and g.arcade.st().darts == [1, 0], "down to nothing wins both stakes (%d)" % g.S.credits)
	# they can finish one by themselves
	m.stake = 0
	m.begin()
	_until(m, "you")
	m.game.next()
	m.game.left[1] = 2
	m.game.before = 2
	m._up()
	for i in range(20000):
		if m.phase == "over":
			break
		if m.phase == "you":
			m.game.next()
			m._up()
		m._process(DT)
	ok(m.phase == "over" and m.game.winner == 1 and g.arcade.st().darts == [1, 1], "and they can win one")
	m.stake = 50
	m.begin()
	m.close()
	ok(int(g.S.credits) == 1050 and room.player.p == stood and room.gaze == null, "leaving before a dart is thrown costs nothing, and you stand where you stood")
	g.arcade.darts_bet(100)
	g.arcade.darts_back()
	ok(int(g.S.credits) == 1050, "a match the game was shut on gives your money back")
	g.exchange._unmount()

## The two shooting galleries on their own: they end, and who aims well does better.
func test_gallery_rules():
	var r := RandomNumberGenerator.new()
	r.seed = 11
	for id in ["stall", "cans"]:
		var got := {}
		for off in [2.0, 9.0]:
			var sum := 0
			for n in range(6):
				var q = Gallery.Stall.new(n) if id == "stall" else Gallery.Cans.new()
				if id == "cans":
					q.set_up()
				var w := 0.0
				var secs := 0.0
				while not q.over and secs < 90.0:
					q.step(DT)
					secs += DT
					w += DT
					if id == "cans" and q.bare():
						q.set_up()
					var p: Vector2 = q.best(0.9)
					if w > 0.45 and q.can_fire() and p != Vector2.INF:
						w = 0.0
						q.shoot(p + Vector2(r.randfn(0.0, off), r.randfn(0.0, off)), 0.9, r)
				ok(q.over and secs < 80.0, "%s: a game ends (%d s)" % [id, secs])
				sum += q.score
			got[off] = sum / 6
		ok(got[2.0] > got[9.0] * 1.4, "%s: good aim pays (%s)" % [id, got])
		var par: int = g.arcade.board(id, "outpost_redmarch")[-1].score
		ok(got[2.0] > par, "%s: a good shot gets on the list (%d, the last has %d)" % [id, got[2.0], par])
	var s := Gallery.Stall.new(3)
	for n in range(s.MAG):
		s.gun.ready = 0.0
		s.shoot(Vector2(0, 500), 0.9, r)
	ok(not s.can_fire() and s.load_t > 0.0 and s.score == 0, "eight shots and it loads by itself")
	var c := Gallery.Cans.new()
	c.set_up(1)
	c.cans[0].x = 0.0
	c.shoot(Vector2(0, (c.RAIL + c.MID) * 0.9), 0.9, r)
	for n in range(20):
		c.step(DT)
	c.gun.kick = 0.0
	c.shoot(c.best(0.9), 0.9, r)
	ok(c.score == 30 and c.cans[0].hits == 2, "a can hit again in the air is worth twice as much (%d)" % c.score)

## Where they stand: you play one of each and are put on the list.
func test_gallery():
	for key in ["city_prime", "outpost_redmarch"]:
		if g.scenes.in_mode():
			g.scenes.exit({})
		g.sites.enter(key, 0, {})
		var room = g.sites.scene()
		var a: Dictionary = room.games.list[0]
		room.player.p = Spots.stand(a) + Vector2(0, 6)
		var stood: Vector2 = room.player.p
		room.games.open(room, a)
		var m = room.modal
		ok(m != null and a.play == m, "%s: it opens" % key)
		m.begin()
		var r := RandomNumberGenerator.new()
		r.seed = 2
		for n in range(6000):
			if m.phase == "over":
				break
			m.advance(1.0 / 30.0)
			if m.phase == "play" and n % 12 == 0 and m.game.best(m.lean()) != Vector2.INF:
				m.point(m.game.best(m.lean()))
				m.fire()
		ok(m.phase == "over" and m.game.score > 0 and int(g.arcade.st().best.get(key + "/" + a.kind, 0)) == m.game.score, "%s: played to the end, %d points kept" % [key, m.game.score])
		ok(room.player_pose() == "aim" and not room.games.look().is_empty(), "you hold a gun meanwhile")
		m.close()
		ok(room.player.p == stood and room.gaze == null and room.games.look().is_empty(), "and are back where you stood")
	g.scenes.exit({})

## Every course can be flown, the better ones come home first, and drifting, gates and boost do what they say.
func test_race_rules():
	var l := {"river": Courses.river()}
	for size in ["S_pad", "M", "L", "XL"]:
		var z: Dictionary = Sizes.spec(size)
		l[size] = Courses.hangar(int(z.w), z.bays, int(z.bay_d))
	for key in l:
		var c: Dictionary = l[key]
		var out := false
		for i in range(c.way.size()):
			out = out or (c.way[i] as Vector2).distance_to(c.way[(i + 1) % c.way.size()]) > Race.STEP * 1.5
		ok(not out, "%s: the lane goes all the way round" % key)
		var race := Race.new()
		race.rng.seed = 3
		race.course = c
		for skill in [0.0, 0.5, 1.0]:
			race.add({}, g.racing.numbers({}), skill)
		while not race.over and race.t < 260.0:
			race.step(1.0 / 60.0, Vector2.ZERO, false, false)
		ok(race.racers.all(func(r): return r.done > 0.0 and r.laps.size() == int(c.laps)), "%s: everybody gets home (%s)" % [key, race.racers.map(func(r): return "%.0f" % r.done)])
		var alone: Array = [0.0, 0.5, 1.0].map(func(skill):
			var one := Race.new()
			one.rng.seed = 3
			one.course = c
			one.add({}, g.racing.numbers({}), skill)
			while not one.over and one.t < 260.0:
				one.step(1.0 / 60.0, Vector2.ZERO, false, false)
			return one.racers[0].done)
		ok(alone[2] < alone[1] and alone[1] < alone[0], "%s: the better the pilot the sooner (%s)" % [key, alone])
		ok(race.racers.all(func(r): return r.missed <= int(c.gates.size()) / 3), "%s: they fly through the gates (%s missed)" % [key, race.racers.map(func(r): return r.missed)])
	var tank := {}
	for brake in [false, true]:
		var race := Race.new()
		race.course = l.river
		race.add({}, g.racing.numbers({}))
		race.t = 0.0
		for n in range(90):
			race.step(1.0 / 60.0, l.river.dir[race.racers[0].i], false, false)
		race.racers[0].tank = 0.2
		for n in range(24):
			race.step(1.0 / 60.0, (l.river.dir[race.racers[0].i] as Vector2).rotated(1.3), false, brake)
		tank[brake] = race.racers[0].tank
	ok(tank[true] > tank[false] + 0.03, "braking in a turn fills the boost (%s)" % tank)
	var kit = g.racing
	ok(not kit.fit("rotor", "twin") and str(kit.mine().rotor) == "three", "what you haven't won stays off")
	ok(not kit.open("river", "quick"), "and the next class is shut")
	var was := float(g.S.credits)
	var got: Dictionary = kit.done("river", "easy", 1, 90.0)
	ok(got.pay > 0 and is_equal_approx(float(g.S.credits), was + got.pay) and got.items == ["rotor:twin"] and got.best, "a win pays, and gives its part")
	ok(kit.open("river", "quick") and kit.fit("rotor", "twin"), "which you can fit, and the next class opens")
	ok(kit.done("river", "easy", 1, 95.0).items.is_empty() and is_equal_approx(float(kit.st().best.river), 90.0), "only once, and the best time stays")
	for item in kit.PRIZES.values() + kit.EXTRA.values():
		ok(kit.SETS[item.get_slice(":", 0)].has(item.get_slice(":", 1)), "%s is a part" % item)
	for body in kit.BODY:
		for rotor in kit.ROTOR:
			ok(ResourceLoader.exists("res://assets/voxel/vx_rd_%s_%s_1.png" % [body, rotor]), "%s with %s has its model" % [body, rotor])

## A race from the desk to the finish, in a place.
func _race(room, a: Dictionary, name: String):
	ok(room.games.near(Spots.stand(a)) == a and room.games.ask(a) == "Race: " + Courses.COURSES[a.key].name, "%s: you are asked" % name)
	room.player.p = Spots.stand(a)
	var stood: Vector2 = room.player.p
	room.games.open(room, a)
	var m = room.modal
	ok(m != null and a.play == m and m.phase == "garage", "%s: the garage opens" % name)
	m.turn("body", 1)
	ok(str(g.racing.mine().body) == "ray", "another body goes on")
	m.bot = true
	room.games.draw(room.vox, Rect2(a.p - Vector2(400, 300), Vector2(800, 600)), room.games.level, 1.0)
	m.begin()
	for n in range(9000):
		if m.phase == "over":
			break
		m.advance(DT)
		if n % 60 == 0:
			m._draw_race(m.over)
			m.over.queue.clear()
			m.over.lights.clear()
	ok(m.phase == "over" and m.secs > 0.0 and float(g.racing.st().best.get(a.key, 0.0)) > 0.0, "%s: flown to the end in %.1f s, place %d" % [name, m.secs, m.place])
	for k in m.SOUNDS.values():
		ok(g.audio.REAL.has(k), "%s has its sound" % k)
	m.close()
	ok(room.player.p == stood and room.gaze == null and a.play == null, "%s: and you are back at the desk" % name)
	room.vox.queue.clear()

func test_race():
	if g.scenes.in_mode():
		g.scenes.exit({})
	g.sites.enter("city_terra", 0, {})
	var room = g.sites.scene()
	var a: Dictionary = room.games.list.filter(func(q): return q.kind == "race")[0]
	_race(room, a, "Meridian")
	ok(a.high.size() == a.course.way.size() and range(a.high.size()).all(func(i): return a.high[i] > a.ground[i] + 12.0), "nobody flies into the ground")
	# two thumbs
	room.games.open(room, a)
	var m = room.modal
	m._place()
	m.begin()
	_down(m, 0, Vector2(120, 300))
	var e := InputEventScreenDrag.new()
	e.index = 0
	e.position = Vector2(120, 300) + Vector2(0, -90)
	m._input(e)
	_down(m, 1, m._knobs().boost[0])
	var h: Array = m.hands()
	ok(h[0].y < -0.9 and h[1] and not h[2], "a thumb steers and the other boosts (%s)" % [h])
	_lift(m, 1, Vector2.ZERO)
	_lift(m, 0, Vector2.ZERO)
	ok(not m.hands()[1] and m.hands()[0] == Vector2.ZERO, "and lets go")
	m.close()
	g.scenes.exit({})

## Kepler Reach's hangar, whatever its size; no other has one.
func test_race_hangar():
	var ex = g.exchange
	if ex.node != null:
		ex._unmount()
	g.S.current = g.db.capital_planet(g.db.system_by_key("kepler"))
	for size in ["S_pad", "XL"]:
		ex._swap(ex.HANGAR, {"wi": g.S.current, "bay": 0, "label": "TEST", "region": "colony", "size": size})
		var room = ex.node
		var l: Array = room.games.list.filter(func(q): return q.kind == "race")
		ok(l.size() == 1, "%s: drones race here" % size)
		if l.is_empty():
			continue
		ok(not room.blocked(Spots.stand(l[0]), 5.0), "%s: you can stand at the desk" % size)
		room.arrive = -1.0
		room.player.seated = false
		if size == "S_pad":
			_race(room, l[0], "the hangar")
	ex._unmount()
	g.S.current = g.db.capital_planet(g.db.system_by_key("outlaw_port"))
	ex._swap(ex.HANGAR, {"wi": g.S.current, "bay": 0, "label": "TEST", "region": "colony"})
	ok(not ex.node.games.list.any(func(q): return q.kind == "race"), "and nowhere else")
	ex._unmount()

func _down(m, i: int, p: Vector2):
	_finger(m, i, p, true)

func _lift(m, i: int, p: Vector2):
	_finger(m, i, p, false)

func _finger(m, i: int, p: Vector2, on: bool):
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = p
	e.pressed = on
	m._input(e)

func _spots(room, key: String, what: Callable):
	var want: Array = Spots.AT[key].map(func(e): return e[0] if e is Array else e)
	var got: Array = room.games.list.map(func(a): return a.kind)
	ok(got == want, "%s has its %s (%s)" % [key, want, got])
	for a in room.games.list:
		var q: Vector2 = Spots.stand(a) if a.kind in ["darts", "stall", "cans", "race"] else a.p + Vector2(0, 28 if a.kind == "pool" else 22)
		ok(what.call(q) and is_same(room.games.near(q), a), "%s: you can stand at the %s" % [key, a.kind])
	_mapped(key, want.size())

## They are on the map of the place, in a list of their own.
func _mapped(key: String, n: int):
	var info: Dictionary = g.area_map.current()
	var on := 0
	for f in range(info.floors.size()):
		on += g.area_map.places(info, f).filter(func(p): return p.group == "Games" and p.name != "Broadside table").size()
	ok(on == n, "%s: the map shows %d of %d" % [key, on, n])

## A pool table at every criminal base, and a corner of machines at the casino.
func test_dens():
	var ex = g.exchange
	var all: Array = g.dens.DENS.keys().map(func(k): return [ex.LAIR, g.dens.dock_opts(k), "lair:" + k])
	for o in all + [[ex.CASINO, g.casino.space.dock_opts(), "casino"]]:
		if ex.node != null:
			ex._unmount()
		g.S.current = int(g.dens.one(str(o[1].get("lair", ""))).get("wi", g.casino.space.wi()))
		ex._swap(o[0], (o[1] as Dictionary).merged({"wi": g.S.current}, true))
		_spots(ex.node, o[2], func(q): return not ex.node.blocked(q, 5.0))
	ex._unmount()

## The row at Gallows Rock, and those past the walkway of two styles of hangar.
func test_cabinets():
	var ex = g.exchange
	if ex.node != null:
		ex._unmount()
	g.S.current = g.db.capital_planet(g.db.system_by_key("outlaw_port"))
	ex._swap(ex.DEN, {"wi": g.S.current, "style": "den", "label": "GALLOWS ROCK"})
	var room = ex.node
	ok(room.games != null and room.games.list.size() == 4, "Gallows Rock has its row of four")
	for a in room.games.list:
		room.fl = room.floor_of(a.p)
		room.player.p = Spots.stand(a)
		room.update_near()
		ok(room.near is Dictionary and is_same(room.near.get("machine"), a), "you are asked to play %s" % a.kind)
		room.interact()
		ok(room.modal != null, "and it opens")
		if room.modal != null:
			room.modal.close()
	_mapped("outlaw_port", 4)
	ok(not room.props.any(func(p): return str(p[0]) == "vx_int_arcade"), "no dead cabinet is left")
	for style in ["colony", "syndicate"]:
		ex._unmount()
		ex._swap(ex.HANGAR, {"wi": g.S.current, "bay": 0, "label": "TEST", "region": style})
		room = ex.node
		ok(room.games != null and room.games.list.size() == 1, "the %s hangar has its machine" % style)
		if room.games == null:
			continue
		var a: Dictionary = room.games.list[0]
		ok(not room.blocked(Spots.stand(a) + Vector2(0, 4), 5.0), "you can stand at it")
		room.arrive = -1.0
		room.player.seated = false
		room.player.p = Spots.stand(a) + Vector2(0, 4)
		room.update_near()
		ok(room.near is Dictionary and str(room.near.kind) == "play", "and are asked to play")
		room.interact()
		ok(room.modal != null, "it opens")
		if room.modal != null:
			room.modal.close()
	ex._unmount()

## The ones you buy: placed in your base, they can be played.
func test_home():
	var d = g.decor
	d.st().placed = []
	d.st().inv = {}
	var wi: int = g.base.base_wi()
	g.travel(wi)
	g.exchange._swap(g.exchange.BASE, {"wi": wi, "home": true, "label": "HOME BASE", "sub": ""})
	var node = g.exchange.node
	var ui = node.decor_ui
	for k in Arcade.PIECES:
		var id := -1
		d.grant(k)
		for r in node.rooms:
			ui.hroom = int(r.id)
			for y in range(r.rect.size.y):
				for x in range(r.rect.size.x):
					if id < 0:
						id = d.place(k, ui.space(), x, y, 0, ui.ok_tile)
			if id >= 0:
				break
		ok(id >= 0, "%s goes in your base" % k)
		var e: Dictionary = d.entry(id)
		var box: Rect2 = d.solid(e, ui.tiles_of(e))
		var n = g.arcade.near(ui, box.get_center() + Vector2(0, box.size.y * 0.5 + 8.0))
		ok(n != null and str(n.game) == Arcade.PIECES[k], "beside it you are asked to play")
		node.near = n
		node.interact()
		ok(node.modal != null, "and it opens")
		if node.modal != null:
			node.modal.close()
		d.st().placed = []
	d.st().inv = {}
	g.exchange._unmount()

func test_stations():
	for key in Spots.AT:
		if key.begins_with("city_") or key.begins_with("outpost_") or key.begins_with("lair:") or key == "casino":
			continue
		var room = st._enter(key)
		_spots(room, key, func(q): return not room.blocked(q, 5.0))
	var other = st._enter("highbank")
	ok(other.games == null or other.games.list.is_empty(), "and most stations have none")

func test_cities():
	for key in Spots.AT:
		if not key.begins_with("city_") and not key.begins_with("outpost_"):
			continue
		if g.scenes.in_mode():
			g.scenes.exit({})
		if not g.sites.enter(key, 0, {}):
			ok(false, "landed at " + key)
			continue
		var room = g.sites.scene()
		_spots(room, key, func(q): return not room.blocked(q, 5.0))
	if g.scenes.in_mode():
		g.scenes.exit({})
