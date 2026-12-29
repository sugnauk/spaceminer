extends RefCounted
## City street jobs (planets/street_jobs.gd): the board has them, the way
## through a city can be walked, and each job plays through from landing to
## pay with all its variations, on your own feet and at your own speed. Then
## the law of the street: when weapons unlock, and what a bystander costs.

const StreetJobs := preload("res://src/planets/street_jobs.gd")
const CityForm := preload("res://src/planets/city_form.gd")
const Score := preload("res://src/core/score.gd")
const SiteOffer := preload("res://src/stations/site_offer.gd")
var t
var g
var h

## Moves you like a player would: a stick, a sprint key, nothing else.
class Legs:
	var move_dir := Vector2.ZERO
	var aim_dir := Vector2.RIGHT
	var ads := false
	var sprint := false
	var offer_side := -1
	var path: Array = []
	var goal := Vector2.INF
	var again := 0.0

	func go(room, to: Vector2, near := 8.0) -> bool:
		if room.player.p.distance_to(to) <= near:
			move_dir = Vector2.ZERO
			return true
		again -= 0.05
		if goal == Vector2.INF or goal.distance_to(to) > 40.0 or again <= 0.0:
			goal = to
			again = 1.0
			path = room.street.nav.route(room.player.p, to)
		while path.size() > 1 and room.player.p.distance_to(path[0]) < 7.0:
			path.pop_front()
		move_dir = ((path[0] if not path.is_empty() else to) - room.player.p).normalized()
		return false

func _init(tests):
	t = tests
	g = tests.g
	h = preload("res://src/tests/tests_missions.gd").new(tests)

func suites() -> Array:
	return [test_street_board, test_street_ways, test_street_forms, test_street_lowtown, test_tail, test_tail_seen, test_tail_contact, test_chase, test_chase_lost, test_witness, test_street_moves, test_street_guns, test_street_music, test_street_crowd]

func ok(c: bool, what: String):
	t.ok(c, what)

func _start(ty: String, sv := "", patch := {}) -> Variant:
	g.S.current = 0
	g.S.worlds[0].warships = []
	var o: Dictionary = g.ground.street_offer(0, 1, ty)
	var p := {"dil": null, "bonus": null, "tier": 1, "foe": "bandit", "seed": 4242, "reward": 1000.0, "sv": sv if sv != "" else null}
	p.merge(patch, true)
	var room = h._land(o, p)
	if room != null:
		room.bot = Legs.new()
		room.traffic.map(func(tr): tr.t = 9999.0)
	return room

## Straight to a place in the city, as if you had walked and ridden there.
func _to(room, p: Vector2):
	room.player.p = room.clear_spot(p)
	room.bot.path = []
	room.bot.goal = Vector2.INF

## Eleven metres from the courier, on a side with nothing in between.
func _beside(room):
	var nav = room.street.nav
	var p: Vector2 = room.street.job.run.p
	for d in [Vector2(-130, 0), Vector2(130, 0), Vector2(0, 90), Vector2(0, -90)]:
		var i: int = nav.near(p + d, 8)
		if i < 0 or nav.length(nav.at(i), p) == INF:
			continue
		_to(room, nav.at(i))
		if room.street.seen(p):
			return

func _run(room, secs: float, each: Callable) -> float:
	var i := 0
	while i * 0.05 < secs and not room.street.over:
		each.call()
		room._process(0.05)
		i += 1
	return i * 0.05

func _paid() -> float:
	return float(g.S.credits)

func test_street_board():
	var n := 0
	var kinds := {}
	for k in range(120):
		var o: Dictionary = g.ground.street_offer(0, k)
		if o.is_empty():
			continue
		n += 1
		kinds[str(o.type)] = int(kinds.get(str(o.type), 0)) + 1
		if not (str(g.sites.site(str(o.site_key)).kind) == "city" and not bool(o.illegal) and float(o.reward) > 0.0 and str(o.get("bonus", "")) != ""):
			ok(false, "a street job is a lawful job in a city, with a bonus")
	ok(n > 40 and n < 80, "about half the boards in a capital's system have a street job (%d of 120)" % n)
	ok(kinds.size() == 4, "all four kinds turn up %s" % str(kinds))
	var mk := func(ty): return float(g.ground.surface_pay(1, float(g.ground.SURFACE_TYPES[ty].pay)))
	ok(mk.call("witness") > mk.call("tail") and mk.call("tail") > mk.call("chase") and is_equal_approx(mk.call("chase"), g.ground.surface_pay(1, 1.0)), "the longer the job the better it pays, and a chase pays like clearing a camp")
	var st: int = g.ground.rng.state
	g.ground.street_offer(0, 5)
	ok(g.ground.rng.state == st, "street jobs roll their own dice")
	for ty in StreetJobs.TYPES:
		ok(g.mlog.TYPES.has("surface:" + ty), "%s has a line in the mission record" % ty)

func test_street_ways():
	var room = _start("chase")
	if room == null:
		return
	var nav = room.street.nav
	for d in ["market", "show"]:
		ok(nav.length(room.ramp_p, room.map.stops[d]) < INF, "you can walk from your ship to the %s" % d)
	# a body really can walk one, stairs and all
	var from: Vector2 = nav.at(nav.near(room.map.run_spots[0][0], 8)) if room.map.has("run_spots") else room.map.stops.market
	var to: Vector2 = nav.at(nav.near(room.street.area("market").get_center() + Vector2(300, 700), 12))
	_to(room, from)
	room.street.over = true
	var i := 0
	while i < 1600 and not room.bot.go(room, to, 12.0):
		room._process(0.05)
		i += 1
	ok(room.player.p.distance_to(to) < 20.0, "you walk from the top of the market to the river (%d s, %d units short)" % [i / 20, int(room.player.p.distance_to(to))])
	ok(nav.level(from) - nav.level(to) >= 4, "that is down %d levels" % (nav.level(from) - nav.level(to)))

## Every shape of city has room for these jobs.
func test_street_forms():
	var seen := {}
	for si in g.sites.all():
		var form := "" if str(si.kind) != "city" else str(CityForm.form_of(si))
		if form == "" or seen.has(form):
			continue
		var ty: String = ["chase", "witness"][seen.size() % 2]
		seen[form] = ty
		var room = _start(ty, "", {"site_key": si.key, "site": si.name, "wi": g.sites.planet_of(si)})
		if room == null:
			continue
		var job = room.street.job
		var nav = room.street.nav
		if ty == "chase":
			_beside(room)
			room._process(0.05)
			ok(job.stage == "run" and job.total > 3500.0 and not job.ledges.is_empty(), "%s: a run of %d m to %s, %d drops" % [form, int(job.total / 12.0), str(job.RIDES[job.end_kind]), job.ledges.size()])
		else:
			var a: float = nav.measure(job.busy, job.vip.p)
			var b: float = nav.measure(job.calm, job.vip.p)
			ok(a > 2500.0 and b < a * 1.4 and job._apart(job.busy, job.calm) > 200.0 and job.hands.size() >= 5, "%s: two ways to the train, %d m and %d m" % [form, int(a / 12.0), int(b / 12.0)])
	ok(seen.size() == 8, "all eight shapes tried (%d)" % seen.size())

## Find them, stay a good way back, record the meeting.
func _tail(room, on_told := Callable()) -> float:
	var job = room.street.job
	var bot = room.bot
	_to(room, room.map.stops.market)
	_run(room, 1.0, func(): pass)
	_to(room, job.others[0].p)
	room.update_near()
	if room.near is Dictionary and str(room.near.get("do", "")) == "peer":
		room.interact()
	_to(room, job.mark.p + Vector2(0, 20))
	var spent := 0
	while job.stage == "find" and spent < 40:
		_to(room, job.mark.p)
		room.update_near()
		room.interact()
		spent += 1
	ok(job.stage == "follow", "you pick them out: %s" % job.clue_text())
	_to(room, room.street.nav.at(room.street.nav.near(job.mark.p + Vector2(-190, 10), 10)))
	return _run(room, 400.0, func():
		h._top_up(room)
		if on_told.is_valid() and job.stage == "told":
			on_told.call()
		if not job.get("rival").is_empty() and not job.rival.has("leave"):
			job.use("word", job.rival)
		if job.stage == "follow" and not job.ride.is_empty():
			bot.move_dir = Vector2.ZERO
			if room.ride.is_empty() and room.street.district(room.player.p) != str(job.ride.to):
				_to(room, room.map.stops[room.street.district(room.player.p)])
				room._ride(str(job.ride.to))
			return
		var d: float = job.mark.p.distance_to(room.player.p)
		var see: bool = room.los(room.player.p, job.mark.p)
		if job.look_t > 0.0 and job.stage == "follow" or (d < 210.0 and see):
			bot.move_dir = Vector2.ZERO
		else:
			bot.go(room, job.mark.p)
		if job.stage == "meet":
			if job.can_record() == "":
				bot.move_dir = Vector2.ZERO
				if not job.recording and not room.player.moving:
					job.use("record", null)
		elif job.stage == "ambush":
			h._kill_all(room)
		elif job.stage == "beaten":
			_to(room, job.mark.p)
			room.update_near()
			room.interact())

## Lowtown has streets of its own (city_lowtown.gd): the jobs find their way there.
func test_street_lowtown():
	var si: Dictionary = g.sites.site("city_gibbet")
	var at := {"site_key": si.key, "site": si.name, "wi": g.sites.planet_of(si)}
	for sv in ["", "split"]:
		var room = _start("tail", sv, at)
		if room == null:
			return
		var secs := _tail(room)
		ok(g.ground.active().is_empty(), "Lowtown: a tail can be followed to its end (%d s, stage %s)" % [int(secs), room.street.job.stage])
	for sd in [11, 4242, 777]:
		at["seed"] = sd
		var room2 = _start("chase", "", at)
		var job = room2.street.job
		ok(room2.street.nav.length(job.run.p, job.end_p) < INF, "Lowtown: a runner has somewhere to go")
		_beside(room2)
		room2._process(0.05)
		ok(job.stage == "run" and job.total > 3500.0, "Lowtown: and it is a proper run (%d m to %s)" % [int(job.total / 12.0), str(job.RIDES[job.end_kind])])

func test_tail():
	for sv in ["", "split", "rival", "ambush"]:
		var room = _start("tail", sv)
		if room == null:
			continue
		var job = room.street.job
		var cr := _paid()
		var secs := _tail(room)
		ok(g.ground.active().is_empty() and _paid() > cr, "tail%s: followed, recorded and paid (%d s, stage %s, wary %.2f, lost %.1f)" % [" (%s)" % sv if sv != "" else "", int(secs), job.stage, job.wary, job.lost_t])
		if sv == "ambush":
			ok(_paid() - cr > 1100.0, "walking into the trap and out again pays a little more")
		if sv == "split":
			ok(job.split_done and job.mark.get("case", false), "you end up on the one with the case")
		ok(room.contract.is_empty() and str(room.objective.kind) == "none", "you are free to go about the city after it")
		h._tick(room, 1.0)

func test_tail_seen():
	var room = _start("tail")
	if room == null:
		return
	var job = room.street.job
	_to(room, job.mark.p)
	room.update_near()
	while job.stage == "find":
		_to(room, job.mark.p)
		room.update_near()
		room.interact()
	job.next_look = 99.0
	var secs := _run(room, 60.0, func():
		if room.street.job == job:
			room.bot.go(room, job.mark.p, 20.0))
	ok(room.street.job != job and str(room.street.job.stage) in ["run", "gone", "done"], "walk on their heels and they run for it")
	ok(g.ground.active().is_empty() or float(g.ground.active().reward) == 600.0, "for part of the pay")
	ok(secs > 1.0, "but not at once (%.1f s)" % secs)
	# losing them
	room = _start("tail")
	job = room.street.job
	while job.stage == "find":
		_to(room, job.mark.p)
		room.update_near()
		room.interact()
	_to(room, room.ramp_p)
	secs = _run(room, 60.0, func(): room.bot.move_dir = Vector2.ZERO)
	ok(room.street.over and g.ground.active().is_empty() and secs > 12.0, "stop following and you lose them after a while (%d s)" % int(secs))
	# standing among people hides you
	room = _start("tail")
	job = room.street.job
	_to(room, room.npcs[0].p)
	room.street.by = room.npcs.slice(0, 3)
	for n in room.street.by:
		n.p = room.player.p + Vector2(10, 0)
	job.still = 1.0
	ok(job.hidden(), "standing still among people hides you")
	job.still = 0.0
	ok(not job.hidden(), "walking doesn't")

func test_tail_contact():
	for take in [false, true]:
		var was: bool = g.dilemmas.auto
		var room = _start("tail", "", {"dil": "contact"})
		if room == null:
			continue
		var cr := _paid()
		_tail(room, func():
			room.bot.move_dir = Vector2.ZERO
			room.player.since_hit = 99.0
			if SiteOffer.is_open(room):
				SiteOffer.answer(room, take))
		ok(g.ground.active().is_empty(), "the contact speaks up and you answer")
		ok(is_equal_approx(_paid(), cr) if take else _paid() > cr, "warn them and lose the pay" if take else "hand it over and be paid")
		g.dilemmas.auto = was

func test_chase():
	for sv in ["", "friends", "drop", "ship"]:
		var room = _start("chase", sv)
		if room == null:
			continue
		var job = room.street.job
		var cr := _paid()
		ok(job.stage == "wait" and job.end_p != Vector2.ZERO, "the courier has a way out: %s" % job.end_kind)
		_beside(room)
		var gap := [0.0, 9999.0]
		var secs := _run(room, 200.0, func():
			h._top_up(room)
			if room.street.hot:
				h._kill_all(room)
			gap[0] = maxf(gap[0], job.gap())
			gap[1] = minf(gap[1], job.left())
			room.bot.sprint = float(room.player.stam) > (20.0 if not room.bot.sprint else 1.0)
			room.bot.go(room, job.run.p, 2.0)
			room.update_near()
			if room.near is Dictionary and str(room.near.get("do", "")) == "tackle":
				room.interact())
		ok(g.ground.active().is_empty() and _paid() - cr >= 1190.0, "chase%s: run down on foot in starter gear, unhurt (%d s, at most %d behind, %d from %s, paid %d)" % [" (%s)" % sv if sv != "" else "", int(secs), int(gap[0]), int(gap[1]), job.end_kind, int(_paid() - cr)])
		ok(job.ledges.size() >= 1 or sv == "ship", "with %d ways to cut a corner" % job.ledges.size())
		if sv == "friends":
			ok(job.sprung, "their friends had to be passed")
	# a drop off a terrace lands you where it says
	var room2 = _start("chase")
	if room2 != null:
		_beside(room2)
		room2._process(0.05)
	if room2 != null and not room2.street.job.ledges.is_empty():
		var l: Dictionary = room2.street.job.ledges[0]
		_to(room2, l.p)
		room2.street.leap(l)
		for i in range(20):
			room2._process(0.05)
		ok(room2.player.p.distance_to(l.q) < 14.0 and room2.street.jump.is_empty(), "jumping down saves %d m" % int(float(l.save) / 12.0))
	# the goods instead of the runner
	var room3 = _start("chase", "drop")
	if room3 != null:
		var cr3 := _paid()
		var j3 = room3.street.job
		_to(room3, j3.run.p + Vector2(-60, 0))
		_run(room3, 120.0, func():
			h._top_up(room3)
			if str(j3.bag.get("k", "")) == "bag" and j3.run.p.distance_to(j3.bag.p) > 90.0:
				_to(room3, j3.bag.p)
				room3.update_near()
				room3.interact())
		ok(is_equal_approx(_paid() - cr3, 1000.0), "bring back the goods alone and it pays the plain price")

func test_chase_lost():
	var room = _start("chase")
	if room == null:
		return
	var job = room.street.job
	_to(room, job.run.p + Vector2(-90, 0))
	var secs := _run(room, 200.0, func(): room.bot.move_dir = Vector2.ZERO)
	ok(room.street.over and g.ground.active().is_empty() and job.stage == "gone", "stand and watch, and they get away (%d s)" % int(secs))
	ok(secs > 35.0, "there is time to catch them")

func test_witness():
	for way in ["busy", "calm", "hands"]:
		var room = _start("witness")
		if room == null:
			continue
		var job = room.street.job
		var cr := _paid()
		_to(room, job.vip.p + Vector2(0, 12))
		room._process(0.05)
		room.interact()
		ok(job.stage == "walk" and not room.vip.is_empty(), "%s comes with you" % str(job.vip.who))
		var road: Array = (job.calm if way == "calm" else job.busy).duplicate()
		var fought := [0]
		var secs := _run(room, 300.0, func():
			room.player.hp = g.personal.max_hp()
			if room.street.hot:
				# you need a moment to shoot back
				fought[0] += 1
				if fought[0] % 40 == 0:
					h._kill_all(room)
				room.bot.move_dir = Vector2.ZERO
				return
			var a: Dictionary = job._reach()
			if way == "hands" and not a.is_empty():
				job.use("stop", a)
			while road.size() > 1 and room.player.p.distance_to(road[0]) < 24.0:
				road.pop_front()
			if job.vip.p.distance_to(room.player.p) > 120.0:
				room.bot.move_dir = Vector2.ZERO
			else:
				room.bot.go(room, road[0], 12.0))
		ok(g.ground.active().is_empty() and _paid() > cr, "witness (%s): walked to the train and paid (%d s, health %d%%, %d stopped, stage %s, %d to go)" % [way, int(secs), int(100.0 * job.vip.hp / job.vip.max_hp), job.stopped, job.stage, int(job.vip.p.distance_to(room.map.stops.market))])
		if way != "hands":
			ok(fought[0] > 0, "somebody tried to stop you")
	var room2 = _start("witness")
	if room2 != null:
		var j = room2.street.job
		_to(room2, j.vip.p + Vector2(0, 12))
		room2._process(0.05)
		room2.interact()
		room2.hurt_vip(9999.0, j.vip.p + Vector2(50, 0))
		room2._process(0.05)
		ok(g.ground.active().is_empty() and int(g.ground.st().failed) > 0, "lose the witness and you lose the job")
		h._tick(room2, 1.0)

## Things to vault and hide behind along the ways, a way past each, and a slide
## that brings people down (street_rows.gd).
func test_street_moves():
	var probe = preload("res://src/tests/moves_probe.gd").new(g, t)
	var room = _start("witness")
	if room == null:
		return
	var job = room.street.job
	var nav = room.street.nav
	var put: Array = nav.put.keys()
	ok(put.size() >= 16, "planters and crates along both ways (%d)" % put.size())
	ok(put.all(func(r): return room.covers.has(r)) and room.blocked((put[0] as Rect2).get_center(), 7.0), "they are cover, and you can't walk through them")
	var low: Array = probe.low_things(room)
	var over := put.filter(func(r): return low.has(r)).size()
	ok(over >= put.size() * 0.9, "and you can vault them (%d of %d)" % [over, put.size()])
	for w in [job.busy, job.calm]:
		var a: Vector2 = job.vip.p
		var free := true
		for q: Vector2 in w:
			free = free and not put.any(func(r): return room.street.Rows.crosses((r as Rect2).grow(5.0), a, q))
			a = q
		ok(free, "none of it across the way")
	job.use("go", null)
	var a: Dictionary = job.hands[0]
	a.st = "stalk"
	_to(room, a.p + Vector2(18, 0))
	room.rolls.begin(Vector2.LEFT)
	room.street.step(0.02)
	ok(job.stopped == 1 and a.get("tied", false), "slide into one of them and they are stopped")
	# a stall pulled down behind a runner is a thing to vault
	var room2 = _start("chase")
	var j = room2.street.job
	_beside(room2)
	room2._process(0.05)
	var q := {}
	for i in range(400):
		_to(room2, j.run.p + Vector2(-90, 0))
		j.spill_t = 0.0
		room2._process(0.05)
		var held: Array = j.spills.filter(func(x): return x.has("r"))
		if not held.is_empty() or j.stage != "run":
			q = {} if held.is_empty() else held[0]
			break
	ok(not q.is_empty(), "a stall comes down in the way")
	if not q.is_empty():
		ok(room2.covers.has(q.r) and room2.vaults.tall(q.r) > 10.0 and room2.vaults.tall(q.r) < room2.vaults.HIGH, "low enough to vault")
		q.t = 0.01
		j.step(0.02)
		ok(not room2.covers.has(q.r) and not room2.street.nav.put.has(q.r), "and it is cleared away again")
	if j.stage == "run":
		room2.player.p = j.run.p + Vector2(18, 0)
		room2.rolls.begin(Vector2.LEFT)
		room2.street.step(0.02)
		ok(j.stage == "down", "slide into the courier and you have them")

func test_street_guns():
	var room = _start("witness")
	if room == null:
		return
	var hub = room.street
	_to(room, room.map.stops.market)
	ok(room.nofire and not room.fire(), "weapons are locked in the street")
	var p: Vector2 = hub.nav.at(hub.nav.near(room.player.p + Vector2(150, 40), 6))
	var e: Dictionary = hub.gunman(p, hub.gang(1), 0.2)
	ok(e.has("street") and room.vox.has_sprite("vx_folk_%s_a_rifle" % str(e.street.job)) and room.vox.has_sprite("vx_folk_%s_down" % str(e.street.job)), "a gunman in street clothes has a gun in hand, and a way to fall")
	ok(room.nofire, "a drawn gun alone doesn't unlock yours")
	for i in range(100):
		h._top_up(room)
		room._process(0.05)
		if hub.hot:
			break
	ok(hub.hot and not room.nofire, "their first shot does")
	h._kill_all(room)
	room.bullets = []
	h._tick(room, 3.0)
	ok(not room.nofire, "it stays that way for a few seconds after")
	h._tick(room, 3.0)
	ok(room.nofire and not hub.hot, "then they lock again")

## Each job has its own music, which rises with it and leaves with it.
func test_street_music():
	for ty in ["tail", "chase", "witness"]:
		var room = _start(ty)
		if room == null:
			continue
		var job = room.street.job
		room._process(0.05)
		ok(Score.site_piece(room) == str(Score.JOB_MUSIC[ty]), "%s plays its own piece" % ty)
		var calm: float = g.audio.score.on_foot(room).heat
		match ty:
			"tail":
				_to(room, job.mark.p)
				room.update_near()
				room.interact()
				job.wary = 0.8
			"chase":
				_beside(room)
			"witness":
				_to(room, job.vip.p + Vector2(0, 12))
				room._process(0.05)
				room.interact()
		room._process(0.05)
		room._process(0.05)
		var up: float = g.audio.score.on_foot(room).heat
		ok(up > calm, "and it rises as the job does (%.1f to %.1f)" % [calm, up])
		room.street.fail("a test")
		room._process(0.05)
		ok(float(room.music_heat) == 0.0 and not Score.site_piece(room) in ["followed", "runner"], "then the city's own again: %s" % Score.site_piece(room))

func test_street_crowd():
	var room = _start("tail", "", {"bonus": "unhurt"})
	if room == null:
		return
	var hub = room.street
	var m: Dictionary = room.contract
	_to(room, room.npcs[40].p + Vector2(30, 0))
	room._process(0.05)
	var law := [0]
	var heard := func(d): law[0] += 1
	g.bus.crime.connect(heard)
	hub.scare(room.player.p, 300.0)
	var n: Dictionary = room.npcs[40]
	var was := {}
	for i in range(room.npcs.size()):
		if room.npcs[i].p.distance_to(room.player.p) < 200.0:
			was[i] = room.npcs[i].p
	hub.hot = true
	room.nofire = false
	h._tick(room, 1.5)
	var ran: int = was.keys().filter(func(i): return room.npcs[i].p.distance_to(room.player.p) > was[i].distance_to(room.player.p) + 30.0 or float(room.npcs[i].get("flee_t", 1.0)) <= 0.0).size()
	ok(was.size() >= 3 and ran * 3 >= was.size() * 2, "people run from it, or get down (%d of %d)" % [ran, was.size()])
	hub.hot = true
	n.flee_t = 0.0
	hub.by = room.npcs
	var b := {"p": n.p - Vector2(20, 0), "v": Vector2(900, 0), "dmg": 10.0, "player": true, "life": 1.0, "col": Color.WHITE}
	hub.shot(b, n.p + Vector2(20, 0))
	ok(float(b.life) < 0.0 and hub.strays == 1 and law[0] == 1, "a round of yours in a bystander is a crime")
	ok(g.brief.foot_state(m) == "missed", "and the bonus is gone")
	hub.blast(n.p, 60.0, 200.0)
	ok(n.get("down", false) and law[0] >= 2, "a grenade among them is murder")
	h._tick(room, 7.0)
	ok(hub.police and room.enemies.any(func(e): return e.get("police", false)), "and brings the police")
	ok(room.npcs.has(n), "whoever you hit stays where they fell")
	g.scenes.exit()              # or the next suite is handed this city
