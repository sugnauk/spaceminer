extends RefCounted
## The old freight line (galaxy/old_line.gd): taking The Works back, the lane
## home, what your haulers earn on it, and what the yard does for your ships.

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func ok(c: bool, m: String):
	t.ok(c, m)

func suites() -> Array:
	return [test_line_story, test_line_lane, test_line_pay, test_line_works, test_line_trade, test_line_gate, test_line_yard, test_line_deck, test_line_shut, test_line_run]

func _setup(flag := ""):
	t.fresh()
	g.S = g.new_state(true)
	g.S.credits = 1.0e8
	g.line._t = 0.0
	g.rebuild_all()
	if flag != "":
		g.story.st().flags[flag] = true

func test_line_story():
	var side = load("res://src/tests/tests_side.gd").new(t)
	for b in [0, 1]:
		_setup()
		ok(not g.line.open("works") and g.line.lanes().is_empty() and g.line.rate() == 0.0, "The Works is shut to begin with")
		side._play("line_works", b)
		ok(g.line.way("works") == b and g.line.lanes().size() == 1, "taken back, it is open and has its lane")
		side._play("line_trade", b)
		ok(g.line.way("trade") == b and g.line.lanes().size() == 1, "and so is The Trade House")
		side._play("line_gate", b)
		ok(g.line.way("gate") == b and g.line.lanes().size() == 1, "and The Gatehouse")
	for id in g.line.STATIONS:
		var d: Dictionary = g.line.STATIONS[id]
		ok(g.line.si_of(id) >= 0 and g.story.steps(str(d.chain)).size() == 3, "%s has its system and three missions" % d.name)
		ok(g.story.def(str(d.chain)).finale.map(func(f): return str(f.flag)) == d.flags, "and both endings open it")
	t.fresh()

func test_line_lane():
	_setup()
	var a: int = g.line.si_of("works")
	var h: int = g.line.home_si()
	g.galaxy.reveal(a, 2, "test")
	ok(g.routes.between(a, h).is_empty(), "no route joins The Works and home")
	var all: int = g.routes.all().size()
	g.S.current = g.base.base_wi()
	var to: int = g.universe.station_planet(a)
	ok(g.galaxy.route(h, a, false).size() != 2, "it is more than a jump away")
	g.story.st().flags["works_public"] = true
	var r: Dictionary = g.routes.between(a, h)
	ok(not r.is_empty() and g.routes.usable(r) and g.routes.class_name_of(r) == "Freight line", "open, it has a lane home")
	ok(g.galaxy.route(h, a, false) == [h, a] and g.universe.drive_cost(to) == 0.0 and g.universe.toll_cost(to) == 0.0, "one jump, no fuel and no toll")
	ok(g.routes.all().size() == all, "nobody else blockades, taxes or raids it")
	g.S.erase("nothing")
	g.story.st().flags.erase("works_public")
	ok(g.routes.between(a, h).is_empty(), "shut again, it is gone")
	# a base next door: the route that is there turns free
	var hb: int = g.db.system_by_key("highbank")
	var was: Dictionary = g.routes.between(a, hb)
	g.base.st().wi = g.universe.station_planet(hb)
	g.story.st().flags["works_public"] = true
	var now: Dictionary = g.routes.between(a, hb)
	ok(str(now.id) == str(was.id) and g.routes.fuel_mult(now) == 0.0 and g.routes.fuel_mult(was) > 0.0, "a route already there keeps its gates and costs nothing")
	t.fresh()

func test_line_pay():
	_setup("works_private")
	var own: float = g.line.rate()
	g.story.st().flags.erase("works_private")
	g.story.st().flags["works_public"] = true
	var pub: float = g.line.rate()
	ok(own > 0.0 and pub > own, "strangers' bills pay more than a yard to yourself")
	for i in range(g.db.data.HULLS.size()):
		if str(g.db.hull(i).key) in ["mule", "packhorse"] and not g.S.hull_owned.has(i):
			g.S.hull_owned.append(i)
	ok(g.line.haulers().size() >= 1 and g.line.rate() > pub, "your own haulers add to it (%d)" % g.line.haulers().size())
	var wi: int = g.base.base_wi()
	for i in range(12):
		g.line.step(5.0)
	ok(absf(g.accounts.held(wi) - g.line.rate() * 60.0) < 1.0, "a minute's pay waits at home")
	for i in range(400):
		g.line.step(5.0)
	ok(absf(g.accounts.held(wi) - g.line.rate() * 600.0) < 1.0, "and it stops at what the account holds")
	t.fresh()

func test_line_works():
	_setup()
	var i := 0
	for h in range(g.db.data.HULLS.size()):
		if str(g.db.hull(h).key) == "mule":
			i = h
	if not g.S.hull_owned.has(i):
		g.S.hull_owned.append(i)
	for h in g.S.hull_owned:
		if int(h) != i:
			g.S.hull_id = int(h)
	var scar := {"scar": 0.4, "wounds": [], "shut": [], "sub": {}, "hp": 0.3}
	g.damage.st().others[str(i)] = scar
	ok(g.line.mend_lock(i) != "" and g.line.fit_lock(i, "cargo") != "", "a shut yard does nothing")
	g.story.st().flags["works_public"] = true
	var cr: float = g.S.credits
	ok(g.line.mend(i) and not g.line.hurt(i) and float(g.S.credits) < cr, "open, it mends a ship you are not flying")
	ok(not g.line.mend(i), "once")
	for r in range(g.S.stock.size()):
		g.S.stock[r] = 100000
	var full: float = g.line.fit_cost(i, "cargo")
	ok(full == float(g.ups.cost("cargo", i)), "an upgrade costs what it costs at any station")
	ok(g.line.fit(i, "cargo") and g.ups.level("cargo", i) == 1 and g.ups.level("cargo") == 0, "and goes into the ship you picked, not the one you fly")
	for k in range(6):
		g.line.fit(i, "cargo")
	ok(g.ups.level("cargo", i) <= 3 or g.ups.lock("cargo", i) != "", "the last marks are earned like anywhere (%d)" % g.ups.level("cargo", i))
	full = g.line.fit_cost(i, "engine")
	g.story.st().flags.erase("works_public")
	g.story.st().flags["works_private"] = true
	ok(g.line.fit_cost(i, "engine") < full * 0.6, "a yard to yourself does it for half")
	t.fresh()

## The Trade House fetches the ore you left at stations, and only that.
func test_line_trade():
	_setup()
	var iron := "ore:0"
	var si: int = g.db.system_by_key("kepler")
	var other: int = g.db.system_by_key("highbank")
	for s in [si, other]:
		g.galaxy.reveal(s, 3, "test")
	var a := str(si)
	if si == g.home.base_si():
		a = str(other)
	g.cbay.items(a)[iron] = 5000
	g.cbay.items(a)["goods:x"] = 7
	var cr: float = g.S.credits
	ok(g.line.haul() == 0, "shut, it hauls nothing")
	g.story.st().flags["trade_public"] = true
	g.line.hold(a, true)
	ok(g.line.haul() == 0 and g.line.ore_at().size() == 1, "nor from a station you told it to leave")
	g.line.hold(a, false)
	var n: int = g.line.haul()
	ok(n > 0 and n <= g.line.HAUL * g.cbay.unit() and int(g.cbay.items(a)[iron]) == 5000 - n, "open, a boat takes a load (%d)" % n)
	ok(int(g.cbay.items(a)["goods:x"]) == 7 and float(g.S.credits) == cr, "only ore, and for nothing")
	ok(g.line.haul() == 0 and g.line.on_way() == n, "one boat at a time")
	for s in g.cbay.st().ship:
		s.eta = 0.0
	ok(int(g.cbay.items("base").get(iron, 0)) == n and g.line.on_way() == 0, "it lands in your cargo bay")
	g.line.st().next = 0.0
	g.story.st().flags.erase("trade_public")
	g.story.st().flags["trade_private"] = true
	ok(g.line.haul() == mini(n * 2, 5000 - n), "with no strangers' ore aboard it takes twice as much")
	for k in range(200):
		g.line.st().next = 0.0
		g.line.haul()
	ok(g.cbay.used("base") <= g.cbay.cells("base") and int(g.cbay.items("base").get(iron, 0)) + g.line.on_way() + int(g.cbay.items(a).get(iron, 0)) == 5000, "a full bay stops it, and nothing is lost")
	t.fresh()

## The Gatehouse: boats when you are losing, beds, and one word of a find at a time.
func test_line_gate():
	_setup()
	g.S.play_time = 5000.0
	var wi := int(g.S.current)
	g.S.worlds[wi].warships = []
	var foe: Dictionary = g.combat.spawn_pirate(wi, "fighter", (g.S.player as Vector2) + Vector2(300, 0))
	foe.state = "engage"
	g.S.flag_hp = g.combat.flag_max() * 0.2
	g.legacy._rescue()
	ok(g.legacy.wing().is_empty(), "shut, nobody comes")
	for b in [0, 1]:
		_setup(["gate_public", "gate_private"][b])
		g.S.play_time = 5000.0
		g.S.worlds[wi].warships = []
		foe = g.combat.spawn_pirate(wi, "fighter", (g.S.player as Vector2) + Vector2(300, 0))
		foe.state = "engage"
		g.S.flag_hp = g.combat.flag_max() * 0.9
		g.legacy._rescue()
		ok(g.legacy.wing().is_empty(), "nor while you are winning")
		g.S.flag_hp = g.combat.flag_max() * 0.2
		g.legacy._rescue()
		ok(g.legacy.wing().size() == 2 + b and str(g.legacy.wing()[0].model) == str(g.line.BOATS[0]), "losing, its boats come (%d)" % g.legacy.wing().size())
		var hp: float = g.combat.flag_hp()
		g.legacy._wing_home(1.0)
		ok(g.combat.flag_hp() > hp, "and the rescue ship closes your hull")
		for k in range(200):
			g.line.tend(1.0)
		ok(g.combat.flag_hp() <= g.combat.flag_max() * g.line.TEND_TO + 0.01, "but not all the way")
		g.S.worlds[wi].warships = []
		g.S.flag_hp = g.combat.flag_max() * 0.2
		g.S.worlds[wi].warships.append(foe)
		g.legacy._rescue()
		ok(g.legacy.wing().is_empty() and g.line.boats_wait() > 0.0, "they need time between two calls")
		g.S.play_time = 5000.0 + g.line.boats_cool()
		g.legacy._rescue()
		ok(not g.legacy.wing().is_empty(), "and then come again")
		g.S.worlds[wi].warships = []
	g.personal.st().medpens = 0
	ok(g.line.patch_up() and int(g.personal.st().medpens) == int(g.personal.MEDPEN_MAX) and not g.line.patch_up(), "the hospital fills your belt, for nothing")
	# a system with hidden places in it
	var far := -1
	for si in range(g.db.systems.size()):
		var hid: bool = g.galaxy.planets_of(si).any(func(w): return g.discoveries.open(int(w)).any(func(p): return g.finds.hidden_kind(str(p.kind))))
		if hid and far < 0:
			far = si
	ok(far >= 0, "there are hidden places")
	var base: int = g.universe.station_planet(far)
	g.base.st().wi = base
	g.galaxy.reveal(far, 3, "test")
	g.S.play_time = 90000.0
	var n: int = g.line.unheard().size()
	ok(n > 0 and g.line.hark(), "she hears of one of them (%d)" % n)
	var q: Dictionary = g.line.tip()
	ok(not q.is_empty() and g.finds.place_seen(int(q.wi), q) and g.line.unheard().size() == n - 1, "and it is on your chart")
	g.S.play_time = 200000.0
	ok(not g.line.hark(), "one at a time")
	g.discoveries.found(int(q.wi)).append(int(q.id))
	ok(g.line.tip().is_empty(), "fetched, it is off her list")
	ok(n < 2 or g.line.hark(), "and the next one comes")
	t.fresh()

## The Works in space: a dark hulk, then a dock like a station's.
func test_line_yard():
	for id in g.yards.PLACES:
		_setup()
		var wi: int = g.yards.wi_of(id)
		var p: Vector2 = g.yards.pos(id)
		var ex = g.exchange
		g.exchange = null                         # as when a save is loaded after time away
		g.yards.spots = {}
		ok(g.yards.pos(id) == p, "%s is found before the exchange is there" % id)
		g.exchange = ex
		var rg: Dictionary = g.rocks.ring(wi)
		ok(p.distance_to(rg.c) > float(rg.out) + g.yards.HALF.y, "%s hangs clear of the belt" % id)
		var near: Array = g.universe.sites(wi).map(func(s): return s.p) + g.dens.here(wi).map(func(m): return m.p) + [g.mothers.pos(wi, "ship"), g.mothers.pos(wi, "base")]
		ok(near.all(func(q): return absf(q.x - p.x) > 1500.0 or absf(q.y - p.y) > 900.0), "and of everything else there")
		ok(g.yards.ports(wi).is_empty() and g.yards.sprite_names(wi).all(func(n): return "_shut_" in n), "shut, it has no dock and only its dark model")
		ok(g.ship.bodies(wi).size() >= g.yards.bodies(wi).size() and not g.yards.bodies(wi).is_empty(), "but it is solid")
		g.story.st().flags[str(g.line.STATIONS[id].flags[1])] = true
		var pts: Array = g.exchange.ports(wi).filter(func(q): return q.has("line"))
		ok(pts.size() == 1 and g.exchange.port_label(pts[0]) == str(g.line.STATIONS[id].name), "open, you can dock there")
		ok(g.yards.sprite_names(wi).all(func(n): return "_open_" in n), "and it is lit")
		for k in range(12):
			var q: Vector2 = pts[0].door + Vector2(k * 45.0, 0.0)
			ok(g.yards.bodies(wi).all(func(b): return q.distance_to(b[0]) > float(b[1]) + 30.0), "nothing stands in the lane, %d in" % k)
		g.S.current = wi
		g.S.player = p + Vector2(200, 1500)
		g.lightspeed.targets()
		ok(g.lightspeed.targets().any(func(q): return str(q.key) == "line:" + id), "you can hop to it")
		var moved: Vector2 = g.mothers.clear_spot(wi, p + Vector2(40, 40))
		ok(moved.distance_to(p) > 500.0, "jobs keep off it")
	t.fresh()

## Aboard: everything can be walked to, robots included, and the desk works.
func test_line_deck():
	for id in g.yards.PLACES:
		_setup(str(g.line.STATIONS[id].flags[0]))
		var wi: int = g.yards.wi_of(id)
		g.S.current = wi
		var room = load(g.exchange.LINE).instantiate()
		g.add_child(room)
		room.setup(g, (g.yards.dock_opts(id) as Dictionary).merged({"wi": wi}))
		var gr = room.FLOORS[0].grid
		var lift: Dictionary = room.deck.lifts[0]
		var free := {}
		var todo: Array = [Vector2i(int(float(lift.x) * 2.0), int(float(lift.y) * 2.0) + 3)]
		while not todo.is_empty():            # half a tile at a time, past what stands there
			var c: Vector2i = todo.pop_back()
			if free.has(c):
				continue
			var q := Vector2(c) * 0.5 + Vector2(0.25, 0.25)
			if gr.at(int(q.x), int(q.y)) == 0 or room.blocked(room.at(0, q.x, q.y), 6.0):
				continue
			free[c] = true
			for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				todo.append(c + d)
		var got := func(x: float, y: float) -> bool: return free.has(Vector2i(int(x * 2.0), int(y * 2.0)))
		var names := {}
		for c in free:
			names[gr.place(c.x / 2, c.y / 2)] = true
		var all := {}
		for r in gr.room:
			if r != "":
				all[r] = true
		ok(all.size() >= 5, "%s has its places" % id)
		for pl in all:
			ok(names.has(pl), "you can walk to %s" % pl)
		for m in room.deck.marks:
			if m[0] in ["desk", "counter", "surgeon"]:
				ok(got.call(m[1], float(m[2]) + 1.6), "and stand at the desk")
		for q in room.deck.robots:
			if q.size() == 5:
				var clear := true
				for k in range(41):
					clear = clear and not room.blocked(room.at(0, lerpf(q[1], q[3], k / 40.0), q[4]), 5.0)
				ok(clear, "the %s keeps clear of everything on its round" % q[0])
		var desk = room.Desk.new(g, room)
		desk.rebuild()
		var most := int(g.S.hull_id)
		if id == "works":
			ok(desk.ship == most and desk.part != "", "the desk opens on the ship you fly")
		elif id == "gate":
			ok(desk.tab == "help", "the desk opens on what they can do for you")
		else:
			g.cbay.items(str(g.db.system_by_key("kepler")))["ore:0"] = 40
			desk.rebuild()
			ok(desk.tab == "ore", "the desk opens on your ore")
		desk.tab = "line"
		desk.rebuild()
		desk.free()
		room.free()
	t.fresh()

## The first mission of each station, on its own deck before the lights are on.
func test_line_shut():
	var missions = load("res://src/tests/tests_missions.gd").new(t)
	for id in g.line.STATIONS:
		for lit in [false, true]:
			_setup()
			g.S.current = 0
			g.S.worlds[0].warships = []
			var m: Dictionary = g.ground.make_offer(false)
			for k in ["run", "named", "mtwist", "boss"]:
				m.erase(k)
			m.merge({"type": "rescue" if id == "gate" else "clear", "foe": "machine", "tier": 3, "seed": 4242, "powered": lit, "deck": id, "wild": -1, "wi": 0}, true)
			g.ground.st().active = m
			g.ground.board()
			var room = g.scenes.mode_node
			ok(room != null and str(room.plan.place) == id, "%s, shut: its own deck" % id)
			if lit:
				var lost: Array = []
				for i in range(room.rooms.size()):
					if i != room.start_room and (room.path_to(room.exit_p, room.room_centre(i)).size() < 2 or room.blocked(room.room_centre(i), 8.0)):
						lost.append(i)
				ok(lost.is_empty(), "%s: every room can be walked to (%s)" % [id, lost])
				var gone: Array = room.props.filter(func(q): return not room.vox.has_sprite(str(q[0]))).map(func(q): return q[0])
				ok(gone.is_empty(), "%s: every piece has its model (%s)" % [id, gone])
			else:
				var pw: Dictionary = room.power
				ok(pw.breaker != Vector2.INF and room.path_to(room.exit_p, pw.breaker + Vector2(0, 15)).size() > 1, "%s: the breaker can be reached in the dark" % id)
			var stuck: Array = room.enemies.filter(func(e): return str(e.get("type", e.get("role", ""))) != "turret" and room.blocked(e.p, 4.0)).map(func(e): return [str(e.get("type", e.get("role", "?"))), e.p / 24.0])
			ok(not room.enemies.is_empty() and stuck.is_empty(), "%s: %d guards, none of them in the furniture (%s)" % [id, room.enemies.size(), stuck])
			missions._leave(room)
	t.fresh()

## With all three open the whole line comes home in one convoy.
func test_line_run():
	var side = load("res://src/tests/tests_side.gd").new(t)
	for b in [0, 1]:
		side._play("line_run", b)
		ok(g.line.run_way() == b, "the full run is flown, and you said who it is for")
	_setup("works_private")
	var own: float = g.line.rate()
	g.story.st().flags["run_public"] = true
	ok(g.line.rate() == own + g.line.LINE, "for everybody: the line's own freighters earn twice as much")
	g.story.st().flags.erase("run_public")
	for i in range(g.db.data.HULLS.size()):
		if str(g.db.hull(i).key) in ["mule", "packhorse"] and not g.S.hull_owned.has(i):
			g.S.hull_owned.append(i)
	own = g.line.rate()
	g.story.st().flags["run_private"] = true
	ok(is_equal_approx(g.line.rate(), own + g.line.PER_SHIP * g.line.haulers().size()), "yours first: your haulers do")
	var tr: Array = g.line.train()
	ok(tr.size() == g.line.TRAIN and str(tr[0]).begins_with("vx_ship_") and str(tr[-1]) == "vx_unit_freighter", "your haulers fly in it, ahead of the line's (%s)" % str(tr))
	var o: Dictionary = g.story.make("line_run", 1, g.story.step_at("line_run", 1), -1)
	ok(int(o.planet) == g.base.base_wi() and int(o.n) == g.line.TRAIN and int(o.need) == g.line.TRAIN_NEED, "it comes in where your base is: %s" % o.text)
	ok(g.jobs.helpers(o)[0] == ["line", 2], "with two boats from the Gatehouse: %s" % g.jobs.odds_text(o))
	g.S.current = int(o.planet)
	g.S.worlds[int(o.planet)].warships = []
	g.jobs.spawn_convoy(o)
	var ships: Array = g.jobs.convoy(o)
	var c: Vector2 = g.jobs.convoy_centre(ships)
	ok(ships.size() == g.line.TRAIN and ships.map(func(x): return str(x.model)) == tr, "every ship is there, as itself")
	ok(c.distance_to(o.site) < 900.0 and g.jobs.convoy_ends(o)[1] == g.jobs.CONVOY_START, "out at the edge, bound for your door")
	o.wave = int(o.waves)                   # nobody about: the train just flies home
	o.helped = true
	g.S.contracts.active.append(o)
	var n := 0
	while g.S.contracts.active.has(o) and n < 1200:
		n += 1
		var on: Array = g.jobs.convoy(o)
		if not on.is_empty():
			g.S.player = g.jobs.convoy_centre(on) + Vector2(0, 200)
		g.jobs.step(int(g.S.current), g.S.player, 0.5)
	ok(int(o.got) == g.line.TRAIN and not g.S.contracts.active.has(o), "all of it gets in, in %d s" % (n / 2))
	t.fresh()
