extends RefCounted
## The old machines and pool tables (src/arcade/): the four games, eight-ball,
## the lists of best scores, and where they stand in stations and cities.

const Arcade := preload("res://src/arcade/arcade.gd")
const Spots := preload("res://src/arcade/spots.gd")
const Pool := preload("res://src/arcade/pool.gd")
const DT := 1.0 / 30.0

var t
var g
var st                           # tests_station.gd: walks into a station

func _init(tests):
	t = tests
	g = tests.g
	st = preload("res://src/tests/tests_station.gd").new(tests)

func suites() -> Array:
	return [test_games, test_board, test_pool_rules, test_pool_match, test_touch, test_stations, test_dens, test_cabinets, test_home, test_cities]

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

func _spots(room, key: String, what: Callable):
	var want: Array = Spots.AT[key].map(func(e): return e[0] if e is Array else e)
	var got: Array = room.games.list.map(func(a): return a.kind)
	ok(got == want, "%s has its %s (%s)" % [key, want, got])
	for a in room.games.list:
		var q: Vector2 = a.p + Vector2(0, 28 if a.kind == "pool" else 22)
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
