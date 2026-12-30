extends RefCounted
## Deadweight, the Clans' mine prison (stations/mine_prison.gd), the way out of
## it (mine_drift.gd, mine_ride.gd) and the job that burns your page in their
## debt book (careers/records_job.gd).

var t
var g
var law
var clan := -1                   # a system under Clan law

func _init(tests):
	t = tests
	g = tests.g
	law = g.law

func suites() -> Array:
	return [test_arrest, test_places, test_work, test_guards, test_way_out, test_drift, test_ride, test_ride_bot, test_debt_book]

func ok(c: bool, what: String):
	t.ok(c, what)

func _cell(lvl := 3):
	clan = law.wide_systems("clans")[0]
	law.set_wanted(clan, lvl)
	law.imprison(1.0, "", "clans")
	law.step(0.1, false)
	return g.scenes.mode_node

func _use(cell, kind: String, ok_ := func(_u): return true) -> Dictionary:
	for u in cell.uses:
		if str(u.k) == kind and cell.can_use(u) and ok_.call(u):
			return u
	return {}

## Walk up, press, and stay until it is done.
func _do(cell, kind: String, which := func(_u): return true) -> bool:
	var u := _use(cell, kind, which)
	if u.is_empty():
		return false
	cell.player.p = u.p
	cell.update_near()
	if not (cell.near is Dictionary) or str(cell.near.kind) != "use" or not is_same(cell.near.u, u):
		return false
	cell.used(u)
	return true

func test_arrest():
	var cl: int = law.wide_systems("clans")[0]
	ok(str(g.galaxy.sys(int(law.HOUSES.clans.si)).name) == "Ironwake", "Deadweight is at Ironwake")
	ok(law.jailer(cl) == "clans" and law.jailer(0) == "concord", "each law has its own prison")
	g.progress.open_system(cl)
	law.set_wanted(cl, 3)
	law.set_wanted(0, 2)
	g.travel(0)
	ok(law.arrests_here() == "", "the Concord doesn't jail you for the Clans")
	g.travel(g.universe.station_planet(cl))
	ok(law.arrests_here() == "clans", "the Clans do")
	law.on_dock()
	if not law.in_prison():
		law.arrest()
	ok(law.in_prison() and int(g.S.current) == law.prison_wi() and g.db.system_of(law.prison_wi()) == int(law.HOUSES.clans.si), "and it is Deadweight you wake up in")
	ok(law.wanted_by("clans") == 0 and law.local_wanted(0) == 2, "they settle their own warrant, not the Concord's")
	law.step(0.1, false)
	ok(g.scenes.mode == law.MINE_MODE and g.scenes.mode_node.has_method("horn_in"), "on foot, in the mine")
	law.st().prison.left = 0.5
	law.step(1.0, false)
	ok(not law.in_prison() and g.scenes.mode == "" and law.wanted_by("clans") == 0, "served: out, and the page is settled")
	law.set_wanted(0, 0)

func test_places():
	var cell = _cell()
	cell.build_nav()
	for u in cell.uses:
		if str(u.k) == "through":
			continue
		var from: Vector2 = cell.at_tile(cell.CAGE_DOWN.x, cell.CAGE_DOWN.y) if cell.below_ground(u.p) else cell.home_p()
		var way: Array = cell.path_to(from, u.p)
		ok(way.size() > 1 or from.distance_to(u.p) < 60.0, "%s at %s can be reached" % [str(u.k), str((u.p / 24.0).round())])
	for i in range(cell.BEATS.size()):
		for b in cell.enemies[i].beat:
			ok(not cell.blocked(b[0], 6.0), "guard %d has room to stand at %s" % [i, str(b[0] / 24.0)])
	for ph in [0, 2]:
		for m in cell.inmates:
			var to: Array = cell.place_of(m.k, ph)
			ok(cell.floor_at(to[0]), "%s has a place on shift %d (%s)" % [str(m.name), ph, str(to[0] / 24.0)])
	law.release(false)

func test_work():
	var cell = _cell(1)
	for i in range(3):
		ok(_do(cell, "drill", func(u): return int(u.v.face) == 0), "a load off the iron face")
	var c: Dictionary = cell.carts[0]
	ok(int(c.n) == 3 and _use(cell, "drill", func(u): return int(u.v.face) == 0).is_empty(), "three fill the cart")
	cell.player.p = _use(cell, "push").p
	cell.update_near()
	cell.used(_use(cell, "push"))
	ok(is_same(cell.pushing, c), "you take hold of it")
	var bot = preload("res://src/tests/tests_streets.gd").Legs.new()
	cell.bot = bot
	var secs := 0.0
	while not cell.pushing.is_empty() and secs < 40.0:
		bot.move_dir = -(cell.along(c.line, maxf(0.0, c.s - 5.0))[1] as Vector2)
		cell.step_player(0.05)
		secs += 0.05
	ok(not cell.haul.is_empty() and int(c.n) == 0, "pushed to the cage in %.0f s, and up it goes" % secs)
	for i in range(40):
		cell._step_lift(0.05)
	ok(not cell.below_ground(cell.player.p) and cell.lift.is_empty(), "you with it")
	var left: float = law.sentence()
	ok(_do(cell, "haul"), "it stands at the top for you")
	secs = 0.0
	while not cell.pushing.is_empty() and secs < 40.0:
		bot.move_dir = cell.along(cell.haul.line, minf(cell.haul.len, cell.haul.s + 5.0))[1]
		cell.step_player(0.05)
		secs += 0.05
	for i in range(40):
		cell._step_weigh(0.05)
	ok(cell.haul.is_empty() and is_equal_approx(law.sentence(), left - 30 * law.MERIT_SECONDS), "round the ring in %.0f s, and the scale takes %d s off" % [secs, int(30 * law.MERIT_SECONDS)])
	cell.bot = null
	# the roof over the titanium
	cell.player.p = cell.at_tile(74, 106)
	cell.roof_t = 0.0
	cell.step_roof(0.05, true)
	ok(cell.roof.size() == 1, "the titanium roof comes down on you")
	cell.player.p = cell.at_tile(70, 104)
	var hp: float = cell.player.hp
	cell.step_roof(2.0, false)
	ok(cell.player.hp == hp, "step away and it misses")
	for i in range(int(cell.SHIFTS[0][1] * 20.0) + 40):
		cell._step_day(0.05)
		cell._step_inmates(0.05)
	ok(cell.phase == 1 and cell.horn_t > 0.0, "the horn blows at the end of the shift")
	for i in range(1500):
		cell._step_day(0.05)
		cell._step_inmates(0.05)
	ok(cell.inmates.all(func(m): return m.p.distance_to(m.at[0]) < 20.0), "and the crews have changed places")
	law.release(false)

func test_guards():
	var cell = _cell()
	cell.t = 10.0
	cell.player.p = cell.enemies[2].p + Vector2(30, 0)
	ok(cell.offence() == "", "guards leave a working prisoner alone")
	cell.player.p = cell.at_tile(30, 81)
	ok(cell.offence() != "", "not in the powder store")
	ok(_do(cell, "charge") and law.st().prison.charge, "a charge")
	var left: float = law.sentence()
	cell.send_back()
	for i in range(30):
		cell._step_fade(0.05)
	ok(not law.st().prison.has("charge") and cell.player.p.distance_to(cell.home_p()) < 40.0 and is_equal_approx(law.sentence(), left + law.CAUGHT_TIME), "caught: the charge is gone and time is added")
	left = law.sentence()
	cell.die()
	ok(law.in_prison() and law.sentence() > left * 1.4, "knocked out: the sentence grows")
	law.step(0.1, false)
	ok(g.scenes.mode == law.MINE_MODE, "and you wake in the same prison")
	law.release(false)

func test_way_out():
	var cell = _cell()
	for i in range(8):
		cell._step_plan(3.0)
	ok(cell.way_n() == 0 and cell.step_text().is_empty(), "a short weight: nobody offers")
	law.st().prison.full = law.LONG_STRETCH + 1.0
	for i in range(8):
		cell._step_plan(3.0)
	ok(cell.way_n() == 1 and cell.step_text()[1] == cell.fixer().p, "over ten minutes Old Marl wants a word")
	cell.player.p = cell.fixer().p
	cell.update_near()
	cell.interact()
	ok(cell.way_n() == 2 and "charge" in cell.step_text()[0] and not cell.below_ground(cell.step_text()[1]), "you are on it, and shown to the cage first")
	ok(_do(cell, "charge") and "roof fall" in cell.step_text()[0], "the charge")
	ok(_use(cell, "through").is_empty() and _do(cell, "set"), "set at the fall")
	cell.horn_t = cell.HORN_T
	ok(_do(cell, "fuse"), "lit")
	cell.player.p = cell.at_tile(72, 87)
	for i in range(90):
		cell._step_fuse(0.05)
	ok(cell.blown() and not cell.alarm, "under the horn nobody hears it")
	cell.send_back()
	ok(not cell.blown(), "caught after that, they shore it up")
	cell.fading = {}
	law.st().prison.set = true
	cell.horn_t = 0.0
	cell.player.p = cell.at_tile(79.8, 85.6)
	cell.used(_use(cell, "fuse"))
	cell.player.p = cell.at_tile(72, 87)
	for i in range(90):
		cell._step_fuse(0.05)
	ok(cell.blown() and cell.alarm, "without it the whole mine does")
	ok(_do(cell, "through") and law.loose() and g.scenes.mode == law.DRIFT_MODE, "through the hole, into the drift")
	law.recapture("test")
	ok(not law.st().prison.has("blown") and not law.loose(), "recaptured: shut again")
	law.release(false)

func _drift():
	_cell()
	law.breakout_started()
	g.scenes.switch(law.DRIFT_MODE, {})
	return g.scenes.mode_node

func test_drift():
	var dr = _drift()
	dr.build_nav()
	ok(dr.path_to(dr.player.p, dr.at_tile(67, 12.6)).size() > 3, "there is a way through")
	for d in dr.doors:
		var u: Dictionary = dr.uses.filter(func(q): return is_same(q.get("d"), d))[0]
		ok(not dr.blocked(u.p, 6.0) and dr.progress(u.p) > float(d.s) + 4.0, "a door is wound from its dry side")
		dr.block(d.r)
		ok(range(-7, 8).all(func(k): return dr.blocked(d.p + Vector2(k * 12.0, 0), 6.0)), "and it fills the drift")
		dr.unblock(d.r)
	# somebody who runs, and winds the doors
	var won := []
	for wind in [true, false]:
		if not wind:
			law.release(false)
			dr = _drift()
			dr.build_nav()
		dr.bot = preload("res://src/tests/tests_streets.gd").Legs.new()
		var clock := 0.0
		var path: Array = []
		var least := INF
		while clock < 90.0 and not dr.dead and dr.player.p.distance_to(dr.at_tile(68, 12.4)) > 36.0:
			var todo := {}
			for u in dr.uses:
				if wind and str(u.k) == "wind" and dr.can_use(u) and dr.player.p.distance_to(u.p) < 60.0:
					todo = u
			if not todo.is_empty():
				dr.player.p = todo.p
				dr.bot.move_dir = Vector2.ZERO
				if not bool(todo.on):
					todo.on = true
			else:
				path = dr.foot_path(dr.player.p, dr.at_tile(68, 12.6)) if path.is_empty() or fmod(clock, 0.5) < 0.05 else path
				while path.size() > 1 and dr.player.p.distance_to(path[0]) < 16.0:
					path.pop_front()
				dr.bot.move_dir = ((path[0] if not path.is_empty() else dr.at_tile(68, 12.6)) - dr.player.p).normalized()
			dr._process(0.05)
			clock += 0.05
			least = minf(least, dr.gap_to())
		won.append(not dr.dead and clock < 90.0)
		print("    drift: %s after %.0f s, closest %d m, you %d" % ["down" if dr.dead else "through", clock, int(least / 24.0), int(dr.player.hp)])
	ok(won[0] and won[1], "a straight run gets there")
	dr.water = dr.progress(dr.player.p) + 300.0
	var hp: float = dr.player.hp + dr.player.shield
	for i in range(30):
		dr.step_site(0.05)
	ok(dr.player.hp + dr.player.shield < hp and dr.pace_mult() < 0.8, "in the water you wade, and it hurts")
	dr.used(dr.uses[-1])
	ok(g.scenes.mode == law.RIDE_MODE, "into the cart")
	law.release(false)

func _ride():
	_cell()
	law.breakout_started()
	g.scenes.switch(law.RIDE_MODE, {})
	return g.scenes.mode_node

func test_ride():
	var Ride := preload("res://src/stations/mine_ride.gd")
	ok((Ride.COURSE.size() * Ride.SET - Ride.OUT) % Ride.LOOP == 0, "the course ends where the map does")
	# from any track that is clear you can reach one that is clear past the next points
	for n in range(1, Ride.COURSE.size() - 1):
		for r in range(3):
			if Ride.lies(n, r) == "F":
				continue
			var good := false
			for a in [0, 1]:
				for b in [0, -1]:
					good = good or Ride.lies(n + 1, clampi(clampi(r + a, 0, 2) + b, 0, 2)) != "F"
			ok(good, "from track %d past set %d there is a way on" % [r, n])
	var ri = _ride()
	ok(ri.riding and not ri.fire(), "in the cart, without a gun")
	ri.gone = (2 * Ride.SET + 13.0) * 24.0
	ri.row = 0
	ri.from_row = 0
	ri.cross = 1.0
	var hp: float = ri.player.hp + ri.player.shield
	for i in range(10):
		ri.step_player(0.05)
	ok(ri.player.hp + ri.player.shield < hp and ri.speed < 160.0, "a roof fall stops you short")
	ri.gone = (5 * Ride.SET + 12.9) * 24.0
	ri.roll()
	hp = ri.player.hp + ri.player.shield
	for i in range(10):
		ri.step_player(0.05)
	ok(is_equal_approx(ri.player.hp + ri.player.shield, hp), "duck and the beam goes over")
	ri.theirs = [{"gone": (7 * Ride.SET + 12.0) * 24.0, "row": 0, "from": 0, "cross": 1.0, "cool": 9.0, "dead": false, "t": 0.0, "set": 6, "goal": 0}]
	ri.row = 1
	ri.gone = (7 * Ride.SET + 16.0) * 24.0
	for i in range(10):
		ri._step_theirs(0.05)
	ok(ri.theirs[0].dead, "and theirs runs into what you went round")
	law.release(false)

## Somebody who looks two sets ahead and ducks.
func test_ride_bot():
	var Ride := preload("res://src/stations/mine_ride.gd")
	var hp := []
	for skill in [1.0, 0.0]:
		var ri = _ride()
		ri.bot = preload("res://src/tests/tests_streets.gd").Legs.new()
		ri.rng.seed = 11
		var clock := 0.0
		while clock < 90.0 and not ri.dead and ri.riding:
			var n := int(ri.gone / 24.0 / Ride.SET)
			var x := fposmod(ri.gone / 24.0, Ride.SET)
			if x >= 9.0:
				n += 1
			var best: int = ri.row
			var cost := 99
			for r in range(3):
				var c: int = absi(r - ri.row) * (3 if absi(r - ri.row) > 1 else 1) + (20 if Ride.lies(n, r) == "F" else 0) + (4 if Ride.lies(n + 1, r) == "F" and r != 1 else 0)
				if c < cost:
					cost = c
					best = r
			ri.bot.move_dir = Vector2(0, signi(best - ri.row)) if skill > 0.5 else Vector2.ZERO
			if skill > 0.5 and x > 11.5 and x < 12.6 and Ride.lies(int(ri.gone / 24.0 / Ride.SET), ri.row) == "B":
				ri.roll()
			ri._process(0.05)
			clock += 0.05
		hp.append(ri.player.hp if not ri.dead else 0.0)
		print("    ride: %s after %.0f s, you %d, %d carts sent" % ["down" if ri.dead else "there", clock, int(ri.player.hp), ri.sent])
		if skill > 0.5:
			ok(not ri.riding and ri.alarm, "the dock, and its guards have seen you")
			ri.build_nav()
			ok(ri.uses.size() == 1 and ri.path_to(ri.player.p, ri.uses[0].p).size() > 0, "your ship can be walked to")
			ri.used(ri.uses[0])
			ok(law.breaking() and g.scenes.mode == "", "aboard, the flight leg starts")
			g.S.player = law.st().prison.brk.to
			law.step(0.1, false)
			ok(not law.in_prison() and law.on_the_run(law.wide_systems("clans")[0]) and not law.on_the_run(0), "past the marker you are out, and only the Clans want you")
			law.st().escaped = {}
			law.set_wanted(law.here(), 0)
		else:
			law.release(false)
	ok(hp[0] > 30.0 and hp[1] < hp[0], "steering and ducking gets you there")

func test_debt_book():
	var After := preload("res://src/planets/after_hours.gd")
	var app = g.contracts_app
	_cell()
	law.release(true)
	var rows: Array = app.entries().filter(func(e): return str(e.key) == "records_clans")
	ok(rows.size() == 1 and rows[0].accept != null and app.entries().filter(func(e): return str(e.key) == "records").is_empty(), "on the run from the Clans, the page has their counting house and nobody else's")
	if rows.is_empty():
		law.st().escaped = {}
		return
	rows[0].accept.call()
	var m: Dictionary = g.ground.active()
	ok(str(m.get("sv", "")) == "tally" and g.authority.key_of(g.db.system_of(int(m.wi))) == "clans" and str(m.foe) == "rust", "a break-in in a Clan city")
	g.ground.ensure_mode()
	for way in ["roof", "service", "front"]:
		for sd in [4, 5]:
			m.seed = sd
			g.scenes.enter("afterhours", {"mission": m, "way": way})
			var room = g.scenes.mode_node
			room.build_nav()
			ok(room.rooms.size() == After.PLANS.tally.rooms.size() and room.path_to(room.player.p, room.goals[0].p).size() > 0, "the book can be reached by the %s way in" % way)
			if way != "front" or sd != 5:
				g.scenes._unmount()
	var room = g.scenes.mode_node
	room._finish(room.goals[0])
	g.ground.complete()
	ok(law.wanted_by("clans") == 0 and int(law.st().wiped) >= 1, "burned, and out: you owe nobody")
	g.scenes._unmount()
	law.st().escaped = {}
