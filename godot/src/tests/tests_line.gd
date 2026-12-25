extends RefCounted
## The old freight line (galaxy/old_line.gd): taking The Works back, the lane
## home, what your haulers earn on it, and what the yard does for your ships.

const Refit := preload("res://src/core/refit.gd")

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func ok(c: bool, m: String):
	t.ok(c, m)

func suites() -> Array:
	return [test_line_story, test_line_lane, test_line_pay, test_line_works]

func _setup(flag := ""):
	t.fresh()
	g.S = g.new_state(true)
	g.S.credits = 1.0e8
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
	ok(g.line.mend_lock(i) != "" and g.line.fit_lock(i, "skin") != "", "a shut yard does nothing")
	g.story.st().flags["works_public"] = true
	var cr: float = g.S.credits
	ok(g.line.mend(i) and not g.line.hurt(i) and float(g.S.credits) < cr, "open, it mends a ship you are not flying")
	ok(not g.line.mend(i), "once")
	var full: float = g.line.fit_cost(i)
	var hull: float = Refit.mult(g.S, i, "hull")
	ok(g.line.fit(i, "skin") and Refit.mult(g.S, i, "hull") > hull * 1.1, "and builds a second skin into it")
	ok(not g.line.fit(i, "skin"), "not twice")
	for k in g.line.fits(i):
		g.line.fit(i, k)
	ok(Refit.works_of(g.S, i).have.size() == Refit.WORKS_ON, "three and no more")
	g.story.st().flags.erase("works_public")
	g.story.st().flags["works_private"] = true
	ok(g.line.fit_cost(i) < full * 0.6, "a yard to yourself does it for half")
	t.fresh()
