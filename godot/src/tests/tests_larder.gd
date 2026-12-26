extends RefCounted
## The Larder, the Swarm's prison (stations/larder.gd), the way out of it
## (larder_gullet.gd, larder_split.gd), the buy-out, and the nest that remembers
## your scent (careers/records_job.gd, stations/vharr_nest.gd).

var t
var g
var law
var hive := -1                   # a system under Swarm law

func _init(tests):
	t = tests
	g = tests.g
	law = g.law

func suites() -> Array:
	return [test_arrest, test_cell, test_scent, test_buy_out, test_way_out, test_gullet, test_split, test_scent_job]

func ok(c: bool, what: String):
	t.ok(c, what)

func _cell():
	hive = law.wide_systems("swarm")[0]
	law.set_wanted(hive, 3)
	law.imprison(1.0, "", "swarm")
	law.step(0.1, false)
	return g.scenes.mode_node

func _at(sc, kind: String) -> Dictionary:
	for u in sc.uses:
		if str(u.k) == kind and sc.can_use(u):
			return u
	return {}

func _legs(sc):
	sc.bot = preload("res://src/tests/tests_streets.gd").Legs.new()
	sc.build_nav()

## Walk to a place the way a person would, waiting at shut doors.
func _go(sc, to: Vector2, near := 20.0, most := 60.0, till := func(): return false) -> float:
	var clock := 0.0
	var path: Array = []
	while clock < most and not sc.dead and not sc.leaving and sc.player.p.distance_to(to) > near and not till.call():
		if path.is_empty() or fmod(clock, 0.5) < 0.05:
			path = sc.path_to(sc.player.p, to)
		while path.size() > 1 and sc.player.p.distance_to(path[0]) < 14.0:
			path.pop_front()
		var d: Dictionary = sc.door_by(sc.player.p, 40.0)
		var dir: Vector2 = ((path[0] if not path.is_empty() else to) - sc.player.p).normalized()
		sc.bot.move_dir = Vector2.ZERO if not d.is_empty() and dir.dot(d.p - sc.player.p) > 0.0 else dir
		var free: bool = sc.get("fading") == null or sc.fading.is_empty()
		sc._process(0.05)
		clock += 0.05
		if free and sc.get("fading") != null and not sc.fading.is_empty():
			print("    caught at %s after %.0f s" % [str((sc.player.p / 24.0).round()), clock])
	sc.bot.move_dir = Vector2.ZERO
	print("    leg to %s: at %s, %.0f s" % [str((to / 24.0).round()), str((sc.player.p / 24.0).round()), clock])
	return clock

func test_arrest():
	hive = law.wide_systems("swarm")[0]
	ok(law.keeper(hive) == "swarm" and law.jailer(hive) == "swarm" and law.jailer(0) == "concord", "the Swarm keeps its own prisoners")
	law.set_wanted(hive, 3)
	law.set_wanted(0, 2)
	g.progress.open_system(hive)
	g.travel(g.universe.station_planet(hive))
	ok(law.arrests_here() == "swarm", "go down in its space and it takes you")
	law.imprison()
	ok(law.held() and str(g.galaxy.sys(g.db.system_of(int(g.S.current))).name) == "Vharr Gate" and law.sentence() == 0.0, "to the Larder at Vharr Gate, with no sentence")
	ok(law.wanted_by("swarm") == 0 and law.local_wanted(0) == 2, "only its own warrant is settled")
	for i in range(20):
		law.step(1.0, false)
	ok(law.in_prison() and g.scenes.mode == law.LARDER_MODE, "and no clock lets you out")
	law.release(false)
	law.set_wanted(0, 0)
	ok(not law.in_prison() and g.scenes.mode == "", "out")

func test_cell():
	var sc = _cell()
	sc.build_nav()
	for p in [sc.captives[0].p, _gland(sc).p, sc.VAT * 24.0 + Vector2(0, 60), sc.DOWN * 24.0]:
		ok(sc.path_to(sc.home_p(), p).size() > 1, "there is a way to %s" % str((p / 24.0).round()))
	for e in sc.enemies:
		for b in e.beat:
			ok(sc.floor_at(b[0]) and (e.has("bed") or not sc.blocked(b[0], 6.0)), "%s has room at %s" % [str(e.brood), str(b[0] / 24.0)])
	for i in range(2):
		sc.beat = 3.0
		sc.used(_at(sc, "tear"))
	ok(sc.strips == 0 and not sc.torn(), "tear it between beats and they seal it again")
	for i in range(sc.STRIPS):
		sc.beat = 0.5
		sc.used(_at(sc, "tear"))
	ok(sc.torn(), "on the beat nothing hears")
	sc.player.p = sc.captives[1].p + Vector2(0, 24)
	sc.update_near()
	sc.interact()
	ok(sc.captives[1].told, "the others will talk")
	law.release(false)

func _gland(sc) -> Dictionary:
	return sc.uses.filter(func(u): return str(u.k) == "gland")[0]

func test_scent():
	var sc = _cell()
	law.st().prison.torn = true
	sc.t = 10.0
	sc.player.p = sc.at(36, 25)
	ok(not sc.offence(), "nobody minds a prisoner at the feeder")
	sc.player.p = sc.at(41, 49)
	ok(sc.offence(), "in the hall they do")
	sc.used(_gland(sc))
	ok(not sc.offence() and _gland(sc).wet > 0.0, "unless you smell like them")
	sc.player.moving = true
	sc.player.sprint = true
	ok(sc.offence(), "and don't run")
	sc.player.sprint = false
	var s: Dictionary = sc.sleepers()[0]
	sc.player.p = s.p + Vector2(0, 30)
	for i in range(40):
		sc.step_enemy(s, 0.05)
	ok(s.get("asleep", false), "a sleeper lets you by")
	sc.player.p = s.p + Vector2(0, 12)
	sc.step_enemy(s, 0.05)
	ok(not s.get("asleep", false) and sc.hunted(), "touch it and it is up")
	sc.player.moving = false
	for i in range(80):
		sc._process(0.05)
	ok(sc.fading.is_empty() and not sc.torn() and sc.player.p.distance_to(sc.home_p()) < 5.0 and int(law.st().prison.tries) == 1 and not sc.hunted(), "it carries you back to your cell")
	ok(sc.sleepers().size() == 7, "and they lie down again")
	law.release(false)

func test_buy_out():
	var sc = _cell()
	g.S.credits = 20000.0
	for i in range(3):
		ok(not law.ransom_open(), "try %d" % (i + 1))
		law.st().prison.torn = true
		sc.send_back()
		for k in range(30):
			sc._step_fade(0.05)
	law.st().prison.torn = true
	ok(law.ransom_open() and not _at(sc, "ransom").is_empty(), "after three somebody will buy you out")
	sc.used(_at(sc, "ransom"))
	ok(not law.in_prison() and is_equal_approx(g.S.credits, 20000.0 - law.RANSOM) and law.st().escaped.is_empty(), "paid, and the record is clean")

## The whole way through the Larder at a walk, the way the marker shows.
func test_way_out():
	var sc = _cell()
	_legs(sc)
	for i in range(sc.STRIPS):
		sc.beat = 0.5
		sc.used(_at(sc, "tear"))
	_go(sc, sc.captives[0].p, 30.0)
	sc.captives[0].told = true
	var secs := _go(sc, sc.at(15, 31), 30.0) + _go(sc, _gland(sc).p, 20.0, 60.0)
	ok(sc.torn() and _gland(sc).p == sc.step_text()[1], "to the glands in %.0f s (%s, %s)" % [secs, str(sc.player.p / 24.0), str(sc.step_text())])
	sc.used(_gland(sc))
	secs = _go(sc, sc.at(75, 47), 30.0, 80.0, func(): return sc.crack >= 0.0)
	ok(sc.torn() and sc.crack >= 0.0 and sc.masked(), "through the hall in %.0f s, scent to spare: %d s" % [secs, int(sc.scent)])
	secs = _go(sc, sc.DOWN * 24.0, 10.0, 60.0)
	ok(not sc.dbl.is_empty() and sc.leaving and law.loose() and g.scenes.mode == law.GULLET_MODE, "and down the gullet %.0f s after it woke (health %d)" % [secs, int(sc.player.hp)])
	law.release(false)

func _leg(mode: String):
	_cell()
	law.breakout_started()
	g.scenes.switch(mode, {})
	return g.scenes.mode_node

func test_gullet():
	var sc = _leg(law.GULLET_MODE)
	_legs(sc)
	var hp: float = sc.player.hp
	var secs := _go(sc, sc.OUT * 24.0, 10.0, 90.0)
	ok(not sc.dead and g.scenes.mode == law.SPLIT_MODE, "a steady walker gets out in %.0f s (health %d of %d)" % [secs, int(sc.player.hp), int(hp)])
	law.release(false)
	sc = _leg(law.GULLET_MODE)
	_legs(sc)
	for i in range(900):
		if not sc.dead:
			sc._process(0.05)
	ok(sc.dead and int(law.st().prison.tries) == 1 and law.in_prison(), "stand still and it has you")
	law.release(false)

func test_split():
	var sc = _leg(law.SPLIT_MODE)
	_legs(sc)
	var clock := 0.0
	for i in sc.WAY:
		var tries := 0
		while sc.room_depth(i, sc.player.p) < 0.0 and tries < 12 and not sc.dead:
			tries += 1
			var dir: Vector2 = (sc.mid(i) - sc.player.p).normalized()
			sc.bot.move_dir = dir
			for k in range(80):
				if sc.at_edge(dir):
					break
				sc._process(0.05)
				clock += 0.05
			sc.roll()
			for k in range(80):
				sc._process(0.05)
				clock += 0.05
				if sc.hop.is_empty():
					break
		ok(sc.room_depth(i, sc.player.p) > 0.0, "onto piece %d in %d" % [i, tries])
	ok(not sc.outside() and sc.air_left > 5.0, "over in %.0f s with %d s of air left" % [clock, int(sc.air_left)])
	sc.bot.move_dir = Vector2.ZERO
	ok(_at(sc, "board").is_empty(), "she is tied down")
	var n := 0
	while sc.left_() > 0 and not sc.dead:
		var u: Dictionary = sc.nearest("tendon")
		_go(sc, u.p, 16.0, 30.0)
		ok(sc.player.p.distance_to(u.p) < 40.0, "a tendon can be reached")
		sc.used(u)
		n += 1
		if n == 2:
			sc.dbl.p = sc.player.p + Vector2(40, 0)
			sc.floor_double(0.0)
	ok(not sc.dbl.is_empty(), "it came after you")
	sc.floor_double(20.0)
	var b := _at(sc, "board")
	_go(sc, b.p, 16.0, 30.0)
	sc.used(b)
	ok(law.breaking() and g.scenes.mode == "", "aboard, the flight leg starts")
	g.S.player = law.st().prison.brk.to
	law.step(0.1, false)
	ok(not law.in_prison() and law.on_the_run(law.wide_systems("swarm")[0]) and not law.on_the_run(0), "out, and only the Swarm hunts you")
	law.st().escaped = {}
	law.set_wanted(law.here(), 0)
	# without air
	sc = _leg(law.SPLIT_MODE)
	_legs(sc)
	sc.air_left = 0.0
	for i in range(600):
		if not sc.dead:
			sc._process(0.05)
	ok(sc.dead and law.in_prison(), "without air you don't get far")
	law.release(false)

func test_scent_job():
	law.st().escaped = {"swarm": 1.0}
	var m: Dictionary = g.records.offer("swarm")
	ok(str(m.get("sv", "")) == "scent" and str(m.type) == "nest" and g.authority.key_of(g.db.system_of(int(m.wi))) != "swarm", "the nest that remembers you, outside its space")
	ok(g.records.take("swarm"), "taken")
	g.ground.ensure_mode()
	g.scenes.enter("nest", {"mission": g.ground.active()})
	var sc = g.scenes.mode_node
	sc.build_nav()
	var u: Dictionary = _at(sc, "glass")
	ok(sc.path_to(sc.player.p, u.p).size() > 1 and "glass" in sc.objective_text(), "there is a way to the glass")
	sc.used(u)
	ok(sc.objective.done and sc.alarm, "smashed, and they all heard")
	g.ground.complete()
	ok(not law.on_the_run(law.wide_systems("swarm")[0]) and law.st().escaped.is_empty(), "they have forgotten you")
	g.scenes.exit({})
