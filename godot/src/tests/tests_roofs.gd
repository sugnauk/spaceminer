extends RefCounted
## Over the city (planets/street_lift.gd, rooftops.gd, after_hours.gd): the
## ways up in every city, that every roof and floor can be walked, and each
## job from the street to its pay, quietly and loudly.

const StreetJobs := preload("res://src/planets/street_jobs.gd")
const Score := preload("res://src/core/score.gd")
const PLANK_WAIT := 3.0
var t
var g
var h
var map := 0                     # which of the two maps of the rooftops _offer() asks for

func _init(tests):
	t = tests
	g = tests.g
	h = preload("res://src/tests/tests_missions.gd").new(tests)

func suites() -> Array:
	return [test_high_board, test_way_up, test_roof_ways, test_roof_planks, test_roof_leader, test_roof_masts, test_horseshoe, test_floor_ways, test_quiet_job, test_pass, test_alarm, test_high_music]

func ok(c: bool, what: String):
	t.ok(c, what)

func _offer(ty: String, patch := {}) -> Dictionary:
	g.S.current = 0
	g.S.worlds[0].warships = []
	var o: Dictionary = g.ground.street_offer(0, 1, ty)
	var p := {"dil": null, "bonus": null, "tier": 1, "seed": 4242, "reward": 1000.0, "weather": "clear", "map": map}
	p.merge(patch, true)
	o.merge(p, true)
	for k in p:
		if p[k] == null:
			o.erase(k)
	return o

## Straight up, without the walk through the city.
func _up(ty: String, sv: String, patch := {}, way := "roof"):
	if g.scenes.in_mode():
		g.scenes.exit({})
	var o := _offer(ty, patch.merged({"sv": sv}, true))
	g.S.current = int(o.wi)
	g.ground.st().active = o
	g.ground.ensure_mode()
	g.scenes.enter("roofs" if ty == "rooftop" else "afterhours", {"mission": o, "site_key": str(o.site_key), "way": way, "lift_p": Vector2(900, 900)})
	return g.scenes.mode_node

func _run(room, secs: float, until := Callable()) -> float:
	var i := 0
	while i * 0.05 < secs and is_instance_valid(room) and not room.leaving and not (until.is_valid() and until.call()):
		room._process(0.05)
		i += 1
	return i * 0.05

func _clear(room):
	for e in room.enemies:
		if not e.dead:
			room.hurt_enemy(e, 99999.0, room.player.p)

func _there(room, a: Vector2, b: Vector2) -> bool:
	return room.path_to(a, b).size() > 1 or a.distance_to(b) < 30.0

func test_high_board():
	var legal := 0
	var dark := {}
	for k in range(120):
		var o: Dictionary = g.ground.street_offer(0, k)
		if str(o.get("type", "")) == "rooftop":
			legal += 1
			ok(not bool(o.illegal) and str(o.desc) != "" and not "%" in str(o.desc) and str(o.get("bonus", "")) != "", "a rooftop job is lawful, says what it is and has a bonus") if legal == 1 else null
		var a: Dictionary = g.ground.street_offer(0, k, "", true)
		if not a.is_empty():
			dark[str(a.sv)] = int(dark.get(str(a.sv), 0)) + 1
			if not (bool(a.illegal) and str(a.type) == "afterhours" and str(g.sites.site(str(a.site_key)).kind) == "city"):
				ok(false, "the Back Room's city job is an illegal one after hours")
	ok(legal >= 6, "rooftop jobs turn up on the boards (%d of 120)" % legal)
	ok(dark.size() == 2 and int(dark.home) + int(dark.works) > 25, "both kinds of break-in turn up in the Back Room %s" % str(dark))
	var pay := func(ty): return float(g.ground.SURFACE_TYPES[ty].pay)
	ok(pay.call("rooftop") > pay.call("witness") and pay.call("afterhours") > pay.call("rooftop"), "the roofs pay better than the street, a break-in best of all")

## In every shape of city: the ways up are there, apart, and can be reached.
func test_way_up():
	for ty in ["rooftop", "afterhours"]:
		var room = h._land(_offer(ty), {})
		ok(room != null and room.street != null and room.street.job.ways.size() == (1 if ty == "rooftop" else 3), "%s: the ways up are in the street" % ty)
		var job = room.street.job
		var nv = room.street.nav
		for w in job.ways:
			ok(not nv.route(room.player.p, w.p).is_empty(), "%s: you can walk to the %s" % [ty, w.k])
			ok(not room.blocked(w.p, 7.0), "%s: nothing stands in front of the %s" % [ty, w.k])
			for o in job.ways:
				if o != w and (o.p as Vector2).distance_to(w.p) < 120.0:
					ok(false, "%s: the %s and the %s are on top of each other" % [ty, w.k, o.k])
		room._draw() if room.has_method("_draw") else null
		var w0: Dictionary = job.ways[-1]
		room.player.p = w0.p
		room._process(0.05)
		ok(room.near is Dictionary and str(room.near.get("do", "")) == "up", "%s: standing at it offers the way up" % ty)
		room.interact()
		var up = g.scenes.mode_node
		ok(g.scenes.mode == ("roofs" if ty == "rooftop" else "afterhours") and "way_out" in up, "%s: it takes you up" % ty)
		# back down with nothing done: the job stays, and you are where you went up
		up.leave()
		var down = g.scenes.mode_node
		ok(g.scenes.mode == "surface" and down.player.p.distance_to(w0.p) < 60.0, "%s: down again where you went up" % ty)
		ok(not g.ground.active().is_empty() and down.street != null, "%s: leaving early keeps the job open" % ty)
		g.ground.st().active = {}
		g.scenes.exit({})

func test_roof_ways():
	for sd in [4, 5]:
		var room = _up("rooftop", "gang", {"seed": sd})
		for i in range(room.rooms.size()):
			ok(_there(room, room.player.p, room.clear_spot(room.room_centre(i))), "seed %d: roof %d can be walked to" % [sd, i])
		for w in room.way_out:
			ok(not room.blocked(w.p, 7.0), "seed %d: the lift is clear" % sd)
		for e in room.enemies:
			if room.blocked(e.p, 5.0) and not e.has("perch"):
				ok(false, "seed %d: nobody stands inside something %s" % [sd, str(e.p)])
		# with every plank gone there is still a way to everything
		var n := 0
		for pl in room.planks:
			if room.can_kick(pl):
				room.kick(pl)
				n += 1
				ok(_there(room, room.player.p, room.leader.p) or not room.car.is_empty(), "seed %d: a plank down still leaves a way round" % sd)
		ok(n > 0, "seed %d: there are planks to kick (%d)" % [sd, n])
		_run(room, PLANK_WAIT)

func test_roof_planks():
	var room = _up("rooftop", "gang")
	var pl: Dictionary = room.planks[1]
	var e: Dictionary = room.enemies[1]
	e.p = (pl.ends[0] + pl.ends[1]) * 0.5
	room.player.p = room.clear_spot(pl.ends[0] + (pl.ends[0] - pl.ends[1]).normalized() * 14.0)
	room.kick(pl)
	_run(room, PLANK_WAIT)
	ok(e.dead, "whoever is on a plank goes down with it")
	ok(not room.player.get("dead", false) and float(room.player.hp) > 0.0, "and you don't")

func test_roof_leader():
	var room = _up("rooftop", "bounty")
	room.player.hp = 99999.0
	room.leader.state = "fight"
	room.hurt_enemy(room.leader, float(room.leader.hp) * 0.8, room.player.p, true)
	_run(room, 1.0)
	ok(bool(room.leader.get("runs", false)) or room.leader.dead, "hurt, they run for the ship")
	_run(room, 60.0, func(): return room.gone)
	ok(room.gone and not room.objective.done, "left alone, they get away")
	room = _up("rooftop", "gang")
	room.player.hp = 99999.0
	var was := float(g.S.credits)
	room.hurt_enemy(room.leader, 99999.0, room.player.p)
	_run(room, 0.2)
	ok(not room.objective.done, "a gang fights on while most of it is standing")
	for e in room.enemies.slice(0, room.need_n()):
		room.hurt_enemy(e, 99999.0, room.player.p)
	_run(room, 1.0)
	ok(room.objective.done, "with the leader and half of them down the roofs are free")
	room.leave()
	ok(float(g.S.credits) > was and g.ground.active().is_empty(), "and it pays on the way down")

func test_roof_masts():
	var room = _up("rooftop", "jammers")
	_clear(room)
	var order: Array = [2, 0, 3, 1]
	for i in order:
		var q: Dictionary = room.goals[i]
		room.player.p = room.clear_spot(q.p)
		_run(room, 0.2)
		room.interact()
		_run(room, 14.0, func(): return bool(q.done))
		ok(bool(q.done), "mast %d comes down" % i)
		if i == order[1]:
			var o: Dictionary = g.ground.active()
			ok((o.get("cut", []) as Array).size() == 2, "the contract remembers which are down")
	ok(room.objective.done, "all four, in any order")

## All of that again on the second map.
func test_horseshoe():
	map = 1
	for f in [test_roof_ways, test_roof_planks, test_roof_leader, test_roof_masts]:
		f.call()
	map = 0
	var seen := {}
	for k in range(40):
		seen[int(g.ground.street_offer(0, k, "rooftop").map)] = true
	ok(seen.size() == 2, "rooftop contracts share out both maps")

func test_floor_ways():
	for sv in ["home", "works"]:
		for sd in [4, 5, 6]:
			var room = _up("afterhours", sv, {"seed": sd})
			var sc: Dictionary = room.sec
			ok(not sc.is_empty() and sc.locks.size() == 1 and not sc.cams.is_empty() and not sc.panels.is_empty(), "%s %d: cameras, panels and a locked door" % [sv, sd])
			ok(not _there(room, room.player.p, room.goals[0].p), "%s %d: the prize is behind the lock" % [sv, sd])
			for tm in sc.terms:
				ok(_there(room, room.player.p, room.SiteStealth._front(tm.p)), "%s %d: you can get to the %s terminal" % [sv, sd, tm.kind])
			for w in room.way_out:
				ok(not room.blocked(w.p, 7.0) and _there(room, room.player.p, w.p), "%s %d: %s can be walked to" % [sv, sd, w.name])
			room.SiteStealth.open(room)
			ok(_there(room, room.player.p, room.goals[0].p), "%s %d: unlocked, you can reach it" % [sv, sd])
			for i in range(room.rooms.size()):
				ok(_there(room, room.player.p, room.clear_spot(room.room_centre(i))), "%s %d: into %s" % [sv, sd, room.pd.rooms[i][0]])

func test_quiet_job():
	var room = _up("afterhours", "home", {}, "service")
	for e in room.enemies:
		e.dead = true
	room.sec.cams.clear()
	room.SiteStealth.open(room)
	room.player.p = room.clear_spot(room.goals[0].p)
	_run(room, 0.2)
	room.interact()
	_run(room, 12.0, func(): return room.objective.done)
	ok(room.objective.done and not room.alarm, "the safe opens and nothing rings")
	var was := float(g.S.credits)
	room.leave()
	ok(float(g.S.credits) > was and g.ground.active().is_empty(), "out the way you came, and paid")

func test_pass():
	var room = h._land(_offer("afterhours"), {})
	var job = room.street.job
	var c: Dictionary = job.clerk
	room.player.p = job.way("front").p
	room._process(0.05)
	ok(str(room.near.get("do", "")) == "locked", "no pass, no front door")
	# to their face
	c.p = room.clear_spot(c.p)
	job.stroll = Vector2.INF
	job.idle = 99.0
	room.player.p = room.clear_spot(c.p + Vector2.from_angle(float(c.face)) * 20.0)
	job.use("pick", null)
	ok(job.misses == 1 and not job.has_pass(), "in front of them they notice")
	job.idle = 99.0
	job.stroll = Vector2.INF
	for a in range(8):
		c.face = a * TAU / 8.0
		room.player.p = c.p - Vector2.from_angle(float(c.face)) * 18.0
		if not room.blocked(room.player.p, 6.0):
			break
	job.use("pick", null)
	for k in range(40):
		job.step(0.05)
	ok(job.has_pass(), "from behind they don't")
	room.player.p = job.way("front").p
	room._process(0.05)
	room.interact()
	room = g.scenes.mode_node
	ok(g.scenes.mode == "afterhours" and room.pass_ok, "the pass opens the front door")
	_run(room, 1.0)
	ok(room.passes(), "and nobody minds you in the hall")
	var e: Dictionary = room.enemies[0]
	e.p = room.clear_spot(room.player.p + Vector2(0, -50))
	e.face = PI * 0.5
	ok(not room.visible_to(e), "not even right in front of a guard")
	room.player.p = room.clear_spot(room.room_centre(3))
	ok(not room.passes(), "but not in the private rooms")

func test_alarm():
	for way in ["roof", "service", "front"]:
		var room = _up("afterhours", "works", {}, way)
		_run(room, 0.3)
		room.player.hp = 99999.0
		room.raise_alarm()
		ok(bool(room.shut_way.shut) and room.nearest_way().k != way, "%s: the way in shuts" % way)
		for e in room.enemies:
			e.dead = true
		var n: int = room.enemies.size()
		_run(room, 80.0, func(): return room.dead)
		ok(room.enemies.size() == n, "%s: not before a minute and a half" % way)
		room.player.hp = 99999.0
		_run(room, 12.0, func(): return room.dead)
		ok(room.enemies.size() > n and room.enemies.any(func(e): return e.get("police", false)), "%s: then the police are there" % way)
		var open: Array = room.way_out.filter(func(w): return not w.get("shut", false))
		ok(open.size() == 2, "%s: two ways are still open" % way)
		for w in open:
			ok(_there(room, room.player.p, w.p), "%s: %s can be reached" % [way, w.name])

func test_high_music():
	var room = _up("rooftop", "gang")
	ok(Score.site_piece(room) == "rooflines", "the roofs play Rooflines")
	room = _up("afterhours", "home")
	ok(Score.site_piece(room) == "rooflines", "and so does the top floor")
	g.scenes.exit({})
