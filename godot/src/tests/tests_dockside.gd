extends RefCounted
## Ships that come and go at a station's docks, tugs and the fuel boat
## (flight/dockside.gd). dev: tools/test.sh dockside

var t
var g
var wi := 0

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_layout, test_in_and_out, test_tugs, test_fuel, test_your_way, test_trouble, test_phone, test_flown, test_run]

func ok(c: bool, what: String):
	t.ok(c, what)

## A busy station with nothing on the move, you beside it.
func _start(quiet := true):
	g.S = g.new_state(true)
	g.rebuild_all()
	wi = g.db.capital_planet(1)
	g.S.current = wi
	g.S.velocity = Vector2.ZERO
	g.rocks.ensure(wi)
	g.S.worlds[wi]["warships"] = []
	g.traffic.build()
	var c: Vector2 = g.exchange.spots(wi)[0]
	g.S.player = c + Vector2(-2600, -2600)
	var ds = g.traffic.dockside
	ds.open(wi)
	if quiet:
		for a in ds._mine():
			g.traffic.remove(a)
		ds.next_t = 1.0e9
	return ds

func _run(sec: float, until := Callable()) -> float:
	var n := int(sec / 0.05)
	for i in range(n):
		g.time += 0.05
		g.traffic.step(0.05)
		if until.is_valid() and until.call():
			return i * 0.05
	return sec

func test_layout():
	for si in range(mini(8, g.db.systems.size())):
		var at: int = g.universe.station_planet(si)
		if at < 0 or g.exchange.spots(at).is_empty():
			continue
		_start()
		g.S.current = at
		var ds = g.traffic.dockside
		ds.open(at)
		for i in range(ds.TRAFFIC):
			ok(ds.marks[i].size() > 0, "station %d: dock %d has a place to wait" % [at, i])
			for p in ds.marks[i]:
				ok(not g.exchange.bodies(at).any(func(q): return p.distance_to(q[0]) < float(q[1]) + 60.0), "clear of the hull")
		for i in [0, 1, 2]:
			ok(ds.berths.any(func(b): return int(b.i) == i and (b.p as Vector2).distance_to(ds.ports[i].bay) < 2.0), "a berth is where you would come to rest at dock %d" % i)

func test_in_and_out():
	var ds = _start()
	for b in ds.berths:
		if int(b.i) == 1:
			b.model = ""
	var a: Dictionary = ds.arrive(1)
	var id := int(a.id)
	ok(g.traffic.agents_in(wi).has(a) and str(a.role) == "visitor", "somebody comes in as part of the traffic")
	_run(30.0, func(): return a.leg.has("queue"))
	ok(a.leg.has("queue") and (a.leg.c as Vector2) == ds.marks[1][0], "and waits at the front of the line")
	var gate := [false]
	_run(60.0, func():
		gate[0] = gate[0] or g.traffic.departures.at_gate(ds.ports[1])
		return g.traffic.agent(id).is_empty())
	var b: Dictionary = ds.berths.filter(func(q): return int(q.i) == 1 and str(q.model) != "")[0]
	ok(str(b.model) == str(a.model) and int(b.due) == -1 and ds.lanes.is_empty(), "it docks, and stands in the berth")
	ok(gate[0], "the gate opens for it")
	var out: Dictionary = ds.leave(b)
	ok(str(b.model) == "" and ds.lanes.get(1, -1) == int(out.id), "it leaves an empty berth behind")
	var last := [g.traffic.where(out)[0], 0.0]
	var gone := _run(90.0, func():
		var p = g.traffic.where(out)[0]
		if p != null:
			last[1] = maxf(last[1], (p as Vector2).distance_to(last[0]))
			last[0] = p
		return g.traffic.agent(int(out.id)).is_empty())
	ok(gone < 90.0 and ds.lanes.is_empty() and int(b.due) == -1, "flies out and jumps (%.0f s)" % gone)
	ok(float(last[1]) < 40.0, "without a leap on the way (%.0f)" % last[1])

func test_tugs():
	var ds = _start()
	var b: Dictionary = ds.berths.filter(func(q): return str(q.cls) == "XL" and int(q.i) == 0)[0]
	b.model = ""
	var tugs: Array = ds.boats.filter(func(q): return str(q.kind) == "tug")
	var pool: Array = ds.PARKED.XL
	var a: Dictionary = ds._agent("XL", 0, pool[0])
	a["mark_n"] = 0
	a.leg = ds._wait_leg(0, 0).merged({"t": 10.0})
	ds.step(0.05, wi)
	ok(tugs.all(func(q): return int(q.job.get("ship", -1)) == int(a.id)), "both tugs come for a capital ship")
	var at: Vector2 = g.traffic.where(a)[0]
	_run(4.0)
	ok((g.traffic.where(a)[0] as Vector2).distance_to(at) < 30.0 or tugs.all(func(q): return q.job.on), "she waits for them")
	_run(80.0, func(): return str(b.model) != "")
	ok(str(b.model) == pool[0] and tugs.all(func(q): return q.job.is_empty()), "they bring her to her berth and let go")
	_run(40.0)
	ok(tugs.all(func(q): return (q.p as Vector2).distance_to(q.home) < 5.0), "and go home")
	var out: Dictionary = ds.leave(b)
	var back := [false]
	_run(120.0, func():
		if out.leg.has("astern"):
			back[0] = true
		return g.traffic.agent(int(out.id)).is_empty())
	ok(back[0] and g.traffic.agent(int(out.id)).is_empty(), "she goes out stern first, turns and jumps")

func test_fuel():
	var ds = _start()
	var arm: Dictionary = ds.berths.filter(func(q): return int(q.i) == ds.ARM)[0]
	arm.model = ds.PARKED.XL[1]
	arm.fuel = false
	arm.until = 1.0e9
	var boat: Dictionary = ds.boats.filter(func(q): return str(q.kind) == "fuel")[0]
	var hose := [0.0]
	_run(70.0, func():
		if float(boat.job.get("t", 0.0)) > 0.0:
			hose[0] += 0.05
		return arm.fuel)
	ok(arm.fuel and float(hose[0]) > ds.FUEL_T * 0.9, "the ship at the arm is fuelled (%.0f s)" % hose[0])
	ok(not ds.can_leave(arm) or not boat.job.has("berth"), "and stays for as long as the hose is on")

func test_your_way():
	var ds = _start()
	var pt: Dictionary = g.exchange.dock_for(ds.centre, g.exchange.my_class(), wi)
	var i := int(pt.i)
	ds.next_t = 0.0
	var most := [0]
	_run(150.0, func():
		ds.next_t = minf(ds.next_t, 2.0)
		most[0] = maxi(most[0], ds._moving())
		return false)
	ok(not ds._mine().any(func(a): return int(a.port[1]) == i and int(a.berth) >= 0 and ds.yours(ds.berth(i, int(a.berth)))), "nobody is sent to your berth")
	ok(int(most[0]) >= 3 and int(most[0]) <= ds.busy() + 1, "some ships on the move, and no more than the station has room for (%d)" % most[0])
	for a in ds._mine():
		g.traffic.remove(a)
	ds.lanes.clear()
	ds.next_t = 1.0e9
	g.S.player = (pt.door as Vector2) + (pt.dir as Vector2) * 200.0
	for b in ds.berths:
		if int(b.i) == i:
			b.model = ""
			b.due = -1
	var a: Dictionary = ds.arrive(i)
	_run(40.0)
	ok(a.leg.has("queue") and not ds.lanes.has(i), "nobody goes in while you are in the lane")
	g.S.player = (pt.door as Vector2) - (pt.dir as Vector2).orthogonal() * 3000.0
	_run(20.0, func(): return ds.lanes.has(i))
	ok(ds.lanes.has(i), "and they do once you are out of it")
	ds.settle(i)
	ok(ds.lanes.is_empty() and g.traffic.agent(int(a.id)).is_empty(), "coming out of the dock you find its lane clear")

func test_trouble():
	var ds = _start()
	var a: Dictionary = ds.arrive(2)
	_run(30.0, func(): return a.leg.has("queue"))
	g.traffic.reactions.wi = wi
	g.traffic.reactions.flee(a, (g.traffic.where(a)[0] as Vector2) + Vector2(50, 0))
	_run(20.0, func(): return g.traffic.agent(int(a.id)).is_empty())
	ok(g.traffic.agent(int(a.id)).is_empty() and ds._waiting(2).is_empty(), "a ship in line runs from shooting and is gone")
	var home: int = g.S.current
	ds.arrive(1)
	g.S.current = g.db.capital_planet(2)
	g.traffic.step(0.05)
	ok(ds.wi == int(g.S.current) and not g.traffic.agents_in(home).any(func(x): return x.has("berth")), "the old station's visitors go when you do")

## On a phone a visitor wears a hull that is on the graphics card already.
func test_phone():
	var ds = _start()
	for cls in ds.PARKED:
		for m in ds.PARKED[cls]:
			for b in ds.berths:
				if str(b.cls) == cls:
					b.model = m
			ok(ds.hulls(cls, true) == [m], "a phone sees only the %s hulls in dock" % cls)
			break
		for b in ds.berths:
			b.model = ""
		ok(ds.hulls(cls, true).size() == 1 and ds.hulls(cls, false).size() == ds.PARKED[cls].size(), "one when there are none, all of them elsewhere")

## The flight in and out, seen from behind your ship (stations/dock_fly.gd):
## it ends over your bay, and out beyond the mouth on the way out.
func test_flown():
	_start()
	var DockFly = load("res://src/stations/dock_fly.gd")
	var pts: Array = g.exchange.ports(wi)
	g.S.current = g.base.base_wi()
	pts.append_array(g.exchange.ports(int(g.S.current)).filter(func(p): return str(p.kind) == "base"))
	ok(pts.size() >= 2, "a station and your base to fly into")
	for pt in pts:
		for out in [false, true]:
			g.S.current = g.base.base_wi() if str(pt.kind) == "base" else wi
			var fly = DockFly.new()
			g.add_child(fly)
			fly.setup(g, pt, {"out": out})
			var bay: Vector2 = pt.get("bay", pt.door)
			if str(pt.kind) == "base" and pt.has("half"):
				bay = g.base_hull.door().at
			ok(fly.flat_at(0.0 if out else 1.0).distance_to(bay) < 2.0, "%s: the flight %s at your bay" % [pt.kind, "starts" if out else "ends"])
			ok(fly.flat_at(1.0 if out else 0.0).distance_to(bay) > 300.0, "and well clear of it at its other end")
			var last := -1.0
			for w in fly.way:
				ok(float(w[0]) > last, "its keys run on in time")
				last = float(w[0])
			for i in int(last / 0.05) + 3:
				fly._process(0.05)
			ok(fly.done, "and it comes to an end")
			fly.free()

## Tests and reduced motion keep the plain docking, and nobody shoots at you on the way.
func test_run():
	_start()
	var run = g.exchange.run
	ok(not run.shows(g.exchange.ports(wi)[0]) and not run.holds(), "no flight in the tests")
	var hp: float = g.combat.flag_hp()
	run.way = "in"
	ok(run.holds() and g.exchange.busy() and g.ship.docking(), "while it plays you are docking")
	ok(not g.pilot.take_hit(50.0, Vector2.ZERO, "vharr") and g.combat.flag_hp() == hp, "and can't be hit")
	run.going = true
	ok(not run.holds() and not g.exchange.busy(), "yours again as it fades")
	run.way = ""
	run.going = false
