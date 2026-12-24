extends RefCounted
## Freight charters (careers/freight.gd): the offer, hooking up, the swing,
## pirates at the tail, escorts and the pay for what arrives.

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_offer, test_hook_and_pay, test_swing, test_cut, test_escort, test_lost, test_partial]

func ok(cond: bool, msg: String):
	t.ok(cond, "freight: " + msg)

const DT := 1.0 / 30.0

func _job(tier := 0, hull := "") -> Dictionary:
	t.fresh()
	if g.scenes.in_mode():
		g.scenes.exit({})
	for w in g.S.worlds:
		w.warships = []
	g.S.contracts.offers.clear()
	g.S.contracts.active.clear()
	if hull != "":
		g.S.hull_id = g.db.data.HULLS.find_custom(func(h): return str(h.key) == hull)
	g.ship.compute()
	g.S.velocity = Vector2.ZERO
	var o := {"id": 9100 + tier, "faction": "concord", "kind": "freight", "res": -1, "n": 0, "planet": -1, "sector": -1, "key": "", "tier": tier}
	var r := {"credits": 0.0, "items": {}, "rep": 20.0}
	ok(g.jobs.make(o, r, 0), "a charter can be made at tier %d" % tier)
	o.reward = r
	g.S.contracts.active.append(o)      # the higher tiers are locked for a new save
	g.jobs.on_accept(o)
	return o

func _run(o: Dictionary, sec: float):
	for i in range(int(sec / DT)):
		if not g.S.contracts.active.has(o):
			return
		g.freight.step(o, int(g.S.current), g.S.player, DT)

func _load(o: Dictionary):
	g.S.current = int(o.from)
	g.S.player = o.site
	_run(o, 10.0)

func test_offer():
	for tier in range(5):
		var o := _job(tier)
		ok(int(o.from) != int(o.to) and g.galaxy.local().has(g.db.system_of(int(o.to))), "it goes to another station within two jumps")
		ok(float(o.reward.credits) == float(o.per) * g.freight.can_take(o) and float(o.per) > 0.0, "paid for each container (%d x %d)" % [g.freight.can_take(o), int(o.per)])
	var small: int = g.freight.slots()
	g.S.hull_id = g.db.data.HULLS.size() - 1
	var most := 0
	for i in range(g.db.data.HULLS.size()):
		g.S.hull_id = i
		g.ship.compute()
		most = maxi(most, g.freight.slots())
	ok(small == 3 or small == 2, "a starter tows a few (%d)" % small)
	ok(most == g.freight.MAX_CARS, "the big haulers tow %d" % most)

func test_hook_and_pay():
	var o := _job(0)
	_load(o)
	var n: int = g.freight.sim.size()
	ok(o.left and n == g.freight.can_take(o), "stopped in the yard, all %d hook up" % n)
	ok(g.freight.drag() < 1.0 and g.freight.helm() < 1.0, "a train slows the ship")
	ok(int(g.jobs.target(o).planet) == int(o.to), "then it leads to the other station")
	g.S.current = int(o.to)
	g.S.player = g.freight.yard(int(o.to))
	var cr := float(g.S.credits)
	_run(o, 1.0)
	ok(not g.S.contracts.active.has(o), "flown into the yard, the job is done")
	ok(float(g.S.credits) >= cr + float(o.per) * n, "and pays for %d containers" % n)
	ok(g.freight.sim.is_empty() and g.freight.drag() == 1.0, "the ship is free again")

func test_swing():
	var o := _job(1, "mule")
	_load(o)
	g.S.facing = 0.0
	g.S.velocity = Vector2(200, 0)
	for i in range(90):
		g.S.player = (g.S.player as Vector2) + Vector2(200.0 * DT, 0)
		g.freight._tow(DT)
	var s: Array = g.freight.sim
	ok(absf((s.back().p as Vector2).y - (g.S.player as Vector2).y) < 25.0, "flying straight it hangs in line behind")
	g.S.facing = PI / 2
	for i in range(6):
		g.S.player = (g.S.player as Vector2) + Vector2(0, 200.0 * DT)
		g.freight._tow(DT)
	ok((s.back().v as Vector2).x > 40.0, "in a turn the tail swings on the old way")
	var gap := 0.0
	for i in range(1, s.size()):
		gap = maxf(gap, (s[i].p as Vector2).distance_to(s[i - 1].p))
	ok(gap < g.freight.LEN + g.freight.CHAIN + 4.0, "and no chain stretches (%d)" % int(gap))
	g.S.player = (g.S.player as Vector2) + Vector2(9000, 0)
	g.freight._tow(DT)
	ok((s[0].p as Vector2).distance_to(g.S.player) < 300.0, "after lightspeed it is behind you again")

func test_cut():
	var o := _job(0)
	_load(o)
	g.S.player = (g.S.player as Vector2) + Vector2(1500, 0)
	var n: int = g.freight.sim.size()
	_run(o, g.freight.FIRST + 1.0)
	var foes: Array = g.freight.pirates(o, int(g.S.current))
	ok(foes.size() == g.freight.PARTY[0], "pirates come for the train")
	_run(o, 22.0)
	ok(g.freight.sim.size() < n, "left alone, they cut off the last container")
	var lost: Array = g.freight.cars(o, "loose")
	if lost.size() > 0:
		for s in foes:
			s.hp = 0.0
		lost[0].free = 0.0
		g.S.player = lost[0].p + Vector2(60, 0)
		for s in g.freight.sim:
			s.p = g.S.player
		g.freight._line_up()
		lost[0].p = g.freight.tail()
		_run(o, 0.2)
		ok(g.freight.sim.size() == n, "with them gone, the tail picks it up again")
	g.freight.cut_last(int(foes[0].id))
	foes[0].hp = 10.0
	_run(o, 22.0)
	ok(g.freight.cars(o, "gone").size() == 1, "or a pirate gets away with it")
	ok(g.brief.bonus_state({"kind": "freight", "bonus": "train", "cars": o.cars}) == "missed", "which costs the bonus")

func test_escort():
	var o := _job(2, "mule")
	g.S.current = int(o.from)
	g.S.player = o.site
	g.S.credits = 1000000.0
	var p: Dictionary = g.freight.interact()
	ok(str(p.get("kind", "")) == "escort", "the yard offers an escort")
	ok(p.run.call() and g.S.credits < 1000000.0, "which costs credits")
	ok(g.freight.escorts(o, int(g.S.current)).size() == 2 and g.freight.interact().is_empty(), "two fighters join, once")
	_load(o)
	g.S.worlds[int(o.from)].warships.erase(g.freight.escorts(o, int(o.from))[0])
	g.S.current = int(o.to)
	g.S.player = Vector2(5000, 5000)
	_run(o, 0.1)
	ok(g.freight.escorts(o, int(o.to)).size() == 1 and g.freight.escorts(o, int(o.from)).is_empty(), "the one that is left jumps with you")
	g.economy.abandon(int(o.id))
	ok(g.freight.escorts(o, int(o.to)).is_empty() and g.freight.sim.is_empty(), "giving up the job sends it all home")

func test_lost():
	var o := _job(0)
	_load(o)
	for i in range(3):
		while not g.freight.sim.is_empty():
			g.freight.cut_last()
	for c in o.cars:
		c.st = "gone"
	_run(o, 0.2)
	ok(not g.S.contracts.active.has(o), "no containers left, no job")
	o = _job(0)
	_load(o)
	g.jobs.on_drone_lost()
	ok(not g.S.contracts.active.has(o) and g.freight.sim.is_empty(), "losing the ship loses the train")

func test_partial():
	var o := _job(1, "mule")
	g.S.current = int(o.from)
	g.S.player = o.site
	_run(o, 1.0)
	var n: int = g.freight.sim.size()
	ok(n == 1 and not o.get("left", false), "one hooked up so far")
	var save = JSON.parse_string(JSON.stringify(o.cars.map(func(c): return c.st)))
	ok(save[0] == "on", "what is on the chain is kept on the job")
	g.S.player = (o.site as Vector2) + Vector2(2000, 0)
	_run(o, 0.2)
	ok(o.left and g.freight.sim.size() == 1, "fly off early and you go with what you have")
	ok(float(o.reward.credits) == float(o.per), "for the pay of that one")
