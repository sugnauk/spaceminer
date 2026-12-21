extends RefCounted
## Mission navigation (src/galaxy/navigator.gd) and the places missions send
## you: every board's work, taken at every station, must point at a planet
## that exists, a spot inside that planet's flight border, a station where a
## station is wanted, a landing site where a landing is wanted, and a system
## you can reach from where you took it.

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_mission_places, test_course]

func ok(c: bool, what: String):
	t.ok(c, what)

## Why a mission target is wrong ("" when it is a real, reachable place).
func problem(m: Dictionary, from_si: int) -> String:
	var wi := int(m.get("wi", -1))
	var si := int(m.get("si", -1))
	if wi < 0 or wi >= g.db.planets.size():
		return "no planet"
	if si != g.db.system_of(wi):
		return "planet not in its system"
	if si != from_si:
		var r = g.galaxy.route(from_si, si, false)
		if typeof(r) != TYPE_ARRAY or (r as Array).size() < 2:
			return "no route from %s to %s" % [str(g.db.systems[from_si].name), str(g.db.systems[si].name)]
	match str(m.place):
		"station":
			var hub: bool = g.base.has_hub(wi) if g.get("base") != null else false
			if not g.universe.has_station(wi) and not hub and not g.exchange.spots(wi).size() > 0:
				return "station wanted at %s, none there" % str(g.db.planets[wi].name)
		"surface":
			if m.p == null:
				return "landing with no corridor"
	if m.p != null and str(m.place) != "station":
		var ring: Dictionary = g.rocks.ring(wi)
		var lim: float = float(ring.out) + float(g.ship.BORDER_MARGIN)
		if (m.p as Vector2).distance_to(ring.c) > lim:
			return "spot %s outside the flight border (%d)" % [str(m.p), int(lim)]
	return ""

func _audit(label: String, from_si: int, bad: Array):
	g.marks.invalidate()
	for m in g.marks.targets(true):
		var why := problem(m, from_si)
		if why != "":
			bad.append("%s %s [%s]: %s" % [label, str(m.key), str(m.label), why])

func test_mission_places():
	g.S.credits = 1.0e7
	g.S.unlocked = g.db.planets.size()
	for si in range(g.db.systems.size()):
		g.galaxy.reveal(si, 2)
		g.progress.open_system(si)
	var bad: Array = []
	var seen := 0
	var home_si: int = g.db.system_of(int(g.S.current))
	for si in range(g.db.systems.size()):
		var wi: int = g.universe.station_planet(si)
		if wi < 0 or not g.universe.has_station(wi):
			continue
		# stations you can get to from the start along charted routes
		if si != home_si and g.galaxy.route(home_si, si, false).size() < 2:
			continue
		g.S.current = wi
		g.S.player = Vector2(0, 60)
		var nm := str(g.db.systems[si].name)
		# space board
		g.S.contracts.active.clear()
		for i in range(14):
			var o: Dictionary = g.economy.make_contract()
			if o.is_empty():
				continue
			g.S.contracts.offers.append(o)
			if g.economy.accept(int(o.id)):
				seen += 1
				_audit(nm + " board", si, bad)
			g.S.contracts.active.clear()
		# cargo hauls and supply runs
		for o in g.merchant.offers(si).duplicate():
			var j: Dictionary = o.duplicate()
			g.merchant.st().jobs.append(j)
			seen += 1
			_audit(nm + " cargo", si, bad)
			g.merchant.st().jobs.erase(j)
		# mining plots, merc work, rescues
		for o in g.plots.offers(wi).duplicate():
			g.plots.st().jobs.append(o.duplicate())
			seen += 1
		_audit(nm + " plots", si, bad)
		g.plots.st().jobs.clear()
		for o in g.merc.offers(wi).duplicate():
			if g.merc.accept(int(o.id)):
				seen += 1
				_audit(nm + " merc", si, bad)
			g.merc.st().jobs.clear()
		for o in g.roles.offers(wi).duplicate():
			g.roles.rescues().append(o.duplicate())
			seen += 1
			_audit(nm + " rescue", si, bad)
			g.roles.rescues().clear()
		# on-foot work, legal and back room
		for key in ["legal", "illegal"]:
			for o in g.ground.offers(key).duplicate():
				o.tier = 0
				if g.ground.accept(str(o.id)):
					seen += 1
					_audit(nm + " ground", si, bad)
					g.ground.abandon()
	for b in bad.slice(0, 60):
		print("  BAD PLACE: ", b)
	ok(seen > 100, "missions from every board at every station were checked (%d)" % seen)
	ok(bad.is_empty(), "every mission points at a real, reachable place (%d bad)" % bad.size())

## Run the sim until done() holds (or `limit` seconds pass); returns seconds.
func _fly(done: Callable, limit := 300.0) -> float:
	var tt := 0.0
	while tt < limit and not done.call():
		g.S.fuel = g.fuel.cap()
		g.universe.st().drive = maxf(g.universe.drive(), 60.0)
		g.input_dir = Vector2.ZERO      # no hands on the stick (the game reads keys each frame)
		g.sim_step(0.1)
		tt += 0.1
	return tt

func _take_salvage(id: int, wi: int, p: Vector2) -> Dictionary:
	var o := {"id": id, "faction": "concord", "kind": "salvage", "res": -1, "n": 0, "planet": -1, "sector": -1, "key": "", "tier": 0}
	var r := {"credits": 0.0, "rp": 0.0, "bp": 0, "items": {}, "rep": 10.0}
	g.jobs.make(o, r, 0)
	o.reward = r
	o.planet = wi
	o.site = p
	g.S.contracts.offers.append(o)
	g.economy.accept(id)
	g.marks.invalidate()
	return o

func test_course():
	var nav = g.nav
	ok(nav != null, "the navigator is set up")
	if nav == null:
		return
	g.S.credits = 1.0e7
	for si in range(g.db.systems.size()):
		g.progress.open_system(si)
	g.universe.st().ls_ready = 0.0
	# long legs hop at lightspeed as they do in play (off in smoke by default)
	var hop0: bool = g.lightspeed.auto_hop
	g.lightspeed.auto_hop = true
	g.S.contracts.active.clear()
	var here := int(g.S.current)
	g.S.player = Vector2(0, 60)
	g.S.velocity = Vector2.ZERO
	g.input_dir = Vector2.ZERO
	# 1. a marker in this planet's space: autopilot there
	var c: Vector2 = g.rocks.ring(here).c
	var spot: Vector2 = (c + Vector2(float(g.rocks.ring(here).out) * 0.7, 0)).round()
	var o := _take_salvage(9801, here, spot)
	ok(nav.start() == "", "a course can be set to the tracked job")
	ok(nav.active() and nav.key() == "job:9801", "the course is on the job")
	ok(nav.hud_text().begins_with("COURSE"), "the HUD shows the course")
	var n0: int = nav.arrived_n
	var s := _fly(func(): return nav.arrived_n > n0)
	ok(nav.arrived_n > n0, "the course flies to the marker (%d s)" % int(s))
	ok((g.S.player as Vector2).distance_to(spot) <= nav.ARRIVE + 50.0, "and ends at the marker")
	ok(not nav.active() and g.waypoint == null, "an arrived course clears itself")
	# 2. taking the stick pauses it; the nav key resumes
	g.S.player = Vector2(0, 60)
	nav.start("job:9801")
	_fly(func(): return g.ship.autopilot, 2.0)
	g.input_dir = Vector2(0, 1)
	g.sim_step(0.05)
	g.input_dir = Vector2.ZERO
	g.sim_step(0.05)
	g.input_dir = Vector2.ZERO
	ok(nav.paused(), "thrusting pauses the course")
	nav.press()
	ok(nav.active() and not nav.paused(), "the nav key resumes it")
	nav.press()
	ok(not nav.active(), "and pressed again clears it")
	g.S.contracts.active.erase(o)
	# 3. another planet in this system: a lightspeed trip, then the marker
	var si: int = g.db.system_of(here)
	var other := -1
	for w in g.galaxy.planets_of(si):
		if int(w) != here:
			other = int(w)
			break
	if other >= 0:
		g.rocks.ensure(other)
		var c2: Vector2 = g.rocks.ring(other).c
		var o2 := _take_salvage(9802, other, (c2 + Vector2(0, -float(g.rocks.ring(other).out) * 0.5)).round())
		ok(nav.start("job:9802") == "", "a course to another planet can be set")
		ok(nav.legs(g.marks.by_key("job:9802")).size() >= 2, "its legs list the lightspeed trip and the marker")
		n0 = nav.arrived_n
		s = _fly(func(): return nav.arrived_n > n0)
		ok(int(g.S.current) == other and nav.arrived_n > n0, "the course takes a lightspeed trip and flies on to the marker (%d s)" % int(s))
		g.S.contracts.active.erase(o2)
	# 4. a cargo haul to another system: gates and jumps to its station
	var from_si: int = g.db.system_of(int(g.S.current))
	var dest := -1
	for d in range(g.db.systems.size()):
		var rt: Array = g.galaxy.route(from_si, d, false)
		if rt.size() == 3 and g.universe.station_planet(d) >= 0:
			dest = d
			break
	ok(dest >= 0, "a station two jumps away")
	if dest >= 0:
		var j: Dictionary = g.merchant.make_offer(from_si, dest)
		j.twist = ""
		j.n = 1
		j.t0 = float(g.S.play_time)
		j.dmg = 0.0
		j.hull0 = g.combat.flag_hp()
		g.merchant.st().jobs.append(j)
		g.marks.invalidate()
		var key := "cargo:%s" % str(j.get("id", j.res))
		ok(nav.start(key) == "", "a course to a haul two systems away can be set")
		ok(nav.legs(g.marks.by_key(key)).size() >= 3, "its legs list both jumps and the dock")
		n0 = nav.arrived_n
		s = _fly(func(): return nav.arrived_n > n0 or not nav.active(), 600.0)
		ok(g.db.system_of(int(g.S.current)) == dest and nav.arrived_n > n0, "the course jumps system to system and reaches the drop-off station (%d s, %s)" % [int(s), nav.hud_text()])
		ok(g.lightspeed.hops > 0, "long legs on the way hopped at lightspeed")
		g.merchant.st().jobs.erase(j)
	# 5. a job that ends clears its course
	var o3 := _take_salvage(9803, int(g.S.current), Vector2(4000, 0))
	nav.start("job:9803")
	g.S.contracts.active.erase(o3)
	g.marks.invalidate()
	g.sim_step(0.05)
	ok(not nav.active(), "a course clears when its job ends")
	g.lightspeed.auto_hop = hop0
