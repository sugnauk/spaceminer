extends "res://src/tests/tests_fields.gd"
## The two big planet contracts (planets/base_assault.gd, crashed_ship.gd):
## the board, the ground (big_gen.gd), the Burro's work and each way through.

func suites() -> Array:
	return [test_big_board, test_big_ground, test_base_ways, test_base_burro, test_base_posts, test_base_wants, test_base_life, test_base_alarm, test_base_people, test_base_dogs, test_ship_ground, test_ship_ways, test_ship_crews, test_ship_people, test_ship_wants]

func _start(ty: String, sv := "", patch := {}, illegal := false) -> Variant:
	return super(ty, sv, {"night": null, "dawn": null, "storm": null}.merged(patch, true), illegal)

func _hold_on(room, secs: float):
	room.interact()
	_run(room, secs, func():
		room.bot.move_dir = Vector2.ZERO
		_safe(room))

func _safe(room):
	room.player.hp = 9999.0
	room.player.since_hit = 0.0

func _foes(room) -> Array:
	return room.enemies.filter(func(e): return not e.dead)

func test_big_board():
	var seen := {}
	for si in range(mini(14, g.db.systems.size())):
		for salt in range(24):
			var o: Dictionary = g.ground.field_offer(si, salt)
			if str(o.get("type", "")) in FieldJobs.LENDS:
				seen["%s:%s" % [o.type, o.sv]] = o
				if "%s" in str(o.desc) or g.db.system_of(int(o.wi)) != si:
					ok(false, "%s is posted right" % str(o))
	for ty in g.ground.BIG_VARS:
		for sv in g.ground.BIG_VARS[ty]:
			ok(seen.has("%s:%s" % [ty, sv]), "the boards post %s, %s" % [ty, sv])
	ok(g.ground.SURFACE_TYPES.assault.pay == 1.6, "breaking a base pays what the plan says")

func _reached(m: Dictionary, r: PackedByteArray, p: Vector2) -> bool:
	return r[Gen.idx(Gen.tile_of(p).x, Gen.tile_of(p).y)] != 0

func test_big_ground():
	for sd in range(1, 9):
		var m: Dictionary = Gen.generate({"kind": "fortress", "seed": sd * 7919, "ptype": "rocky", "name": "x", "i": 0})
		var r: PackedByteArray = Gen.reach(m, Gen.tile_of(m.spawn))
		var f: Dictionary = m.fort
		var pts: Array = f.cliff + f.mine + f.dig + f.work.values() + f.nests + [f.gap, f.gate, f.breach, f.mouth, f.desk, f.tanks + Vector2(0, 26), f.door]
		var bad: Array = pts.filter(func(p): return not _reached(m, r, p))
		ok(bad.is_empty(), "fortress %d: you can walk everywhere the job needs %s" % [sd, str(bad)])
		var i := Gen.idx(Gen.tile_of(f.breach).x - 3, Gen.tile_of(f.breach).y)
		var lane := range(-2, 3).all(func(dx): return range(-3, 4).all(func(dy): return m.nat[i] < 3 and m.nat[Gen.idx(Gen.tile_of(f.gate).x + dx, Gen.tile_of(f.gate).y + dy)] < 3))
		ok(lane, "fortress %d: no rock grows in the gate or the breach" % sd)
		ok(f.dig[0].distance_to(f.dig[1]) > 60.0 and f.jam.size.x > 70.0 and f.gap.x - f.jam.end.x > 11.0, "fortress %d: two heaps in the mine, a gap beside the wreck" % sd)

func test_base_ways():
	for way in ["gate", "cliff", "mine"]:
		var room = _start("assault", "plans")
		var j = room.street.job
		room.enemies.clear()
		var via: Array = {"gate": [j.f.gate + Vector2(0, 180), j.f.gap + Vector2(0, 80), j.f.gap, j.f.gap + Vector2(0, -90)], "cliff": j.f.cliff + [j.f.breach + Vector2(60, 0)], "mine": [j.f.mouth, j.f.dig[0] + Vector2(0, 32)]}[way]
		var leg := [0]
		_run(room, 120.0, func():
			_safe(room)
			if int(leg[0]) < via.size() and room.bot.go(room, via[int(leg[0])], 16.0):
				leg[0] += 1)
		ok(int(leg[0]) >= via.size() and j.inside(room.player.p) == (way != "mine"), "%s: you can walk it (%d of %d legs, at %s)" % [way, int(leg[0]), via.size(), str(room.player.p)])
		if way == "mine":
			for i in range(2):
				_at(room, j.f.dig[i] + Vector2(0, 28))
				room._process(0.05)
				ok(str(room.near.get("do", "")) == "heavy", "you can dig at heap %d by hand" % i)
				_hold_on(room, 12.0)
				ok(not bool(j.works[i].done) and float(j.works[i].k) > 0.3, "it takes a while")
				var k := float(j.works[i].k)
				room.bot.move_dir = Vector2.DOWN
				_run(room, 0.2, func(): pass)
				_at(room, j.f.dig[i] + Vector2(0, 28))
				_run(room, 0.5, func(): pass)
				_hold_on(room, 20.0)
				ok(bool(j.works[i].done) and k < 1.0, "and what you had dug stays dug")
			_run(room, 60.0, func():
				_safe(room)
				room.bot.go(room, j.f.mine[-1], 10.0))
			ok(j.inside(room.player.p), "then the mine leads inside")

func test_base_burro():
	var room = _start("assault", "charges")
	var j = room.street.job
	room.enemies.clear()
	ok(room.mech != null and room.mech.lent and not bool(g.sites.kit.rv().wrecked), "the client leaves a Burro by your ship")
	for id in ["dig0", "dig1", "jam", "drag"]:
		var w: Dictionary = j._work(id)
		room.mech.p = w.p + Vector2(0, 40)
		room.mech.board()
		room.mech.ang = -PI * 0.5
		room._process(0.05)
		ok(room.near is Dictionary and str(room.near.kind) == "mech_job", "%s is work for the Burro (%s)" % [id, room.prompt])
		room.interact()
		var secs := 0.0
		while secs < 9.0 and not bool(w.done):
			room._process(0.05)
			secs += 0.05
		ok(bool(w.done) and secs < 5.5, "the Burro does %s in %.1f s" % [id, secs])
		room.mech.climb_out()
	_run(room, 2.0, func(): pass)
	ok(j.jam.on and room.street.nav.straight(j.f.gate + Vector2(-30, 62), j.f.gate + Vector2(-30, -62)), "the gate is open from side to side")
	room.mech.driving = true
	room.mech.absorb(99999.0)
	ok(room.mech.wrecked and not bool(g.sites.kit.rv().wrecked), "losing the client's Burro doesn't cost you your own")

func _shut(room, k: String):
	var j = room.street.job
	_at(room, j.f.work[k])
	room._process(0.05)
	if str(room.near.get("do", "")) != "shut":
		ok(false, "%s can be shut down (%s)" % [k, str(room.near)])
	_hold_on(room, 7.4)

func test_base_posts():
	var room = _start("assault", "plans")
	var j = room.street.job
	var nests: Array = room.enemies.filter(func(e): return e.get("nest", false))
	var dogs: Array = room.enemies.filter(func(e): return e.has("dog"))
	ok(nests.size() == 2 and dogs.size() == 1 and room.enemies.size() == 18, "a first base has twelve people, three more off duty, a dog and two gun nests (%d, %d)" % [room.enemies.size(), nests.size()])
	ok(room.enemies.all(func(e): return str(e.state) == "patrol") and room.see_r() < 420.0, "and nobody has noticed you")
	_run(room, 10.0, func(): _safe(room))
	ok(room.enemies.all(func(e): return str(e.state) == "patrol"), "they don't see your ship land")
	for e in room.enemies:
		if not e.get("nest", false):
			e.dead = true
	_shut(room, "radio")
	ok(j.off.has("radio") and j.boss == null, "one post down: their commander stays in")
	_at(room, j.f.work.guns)
	room._process(0.05)
	ok(str(room.near.get("do", "")) == "heavy", "the dead turret has to go from the door to the guns first")
	j._work("drag").do.call()
	j._work("drag").done = true
	_shut(room, "guns")
	ok(nests.all(func(e): return e.dead), "without power the nests are dead")
	ok(j.stage == "boss" and j.boss != null and j.boss.boss, "two down: their commander comes out")
	var b: Dictionary = j.boss
	var was := float(b.hp)
	room.covers.clear()
	room.hurt_enemy(b, 20.0, b.p + Vector2(0, 60), true)
	ok(is_equal_approx(was - float(b.hp), 10.0), "the shield still up takes half of every hit")
	j._shut("shield")
	was = float(b.hp)
	room.hurt_enemy(b, 20.0, b.p + Vector2(0, 60), true)
	ok(is_equal_approx(was - float(b.hp), 20.0), "and not once it is down")
	# leave the radio on: it calls for help
	room = _start("assault", "plans")
	j = room.street.job
	j._shut("shield")
	j._shut("guns")
	ok(room.ships.size() == 1, "a radio left on brings a dropship with the commander")
	room = _start("assault", "plans")
	j = room.street.job
	room.enemies[0].state = "fight"
	j.loud = 1.0
	j.call_t = 0.1
	_at(room, j.f.gate + Vector2(0, 100))
	room.enemies[0].p = j.f.gate + Vector2(0, 40)
	_run(room, 0.4, func(): _safe(room))
	ok(j.calls == 1 and room.ships.size() == 1, "and so does a long fight")

func test_base_wants():
	for sv in ["charges", "plans", "prisoners"]:
		var room = _start("assault", sv)
		var j = room.street.job
		var cr := float(g.S.credits)
		if sv == "prisoners":
			for e in room.enemies:
				e.dead = true
			_at(room, j.f.work.cells)
			room._process(0.05)
			_hold_on(room, 5.6)
			ok(j.mates.size() == 3 and room.allies.size() >= 3, "three prisoners out, on your side")
		j._shut("radio")
		j._shut("shield")
		_slay(room)
		_run(room, 0.2, func(): _safe(room))
		ok(j.stage == "out", "%s: with their commander down it is time to go" % sv)
		room.ships.clear()
		_slay(room)
		match sv:
			"plans":
				_at(room, j.f.desk + Vector2(0, 18))
				room._process(0.05)
				_hold_on(room, 4.4)
				ok(j.plans, "the plans are yours")
			"charges":
				for b in j.bombs:
					_at(room, room.clear_spot(b.p + Vector2(0, 14)))
					room._process(0.05)
					_hold_on(room, 3.0)
				ok(j._primed() and j.blown < 0.0, "three charges set, and they wait for you (%s)" % str(j.bombs.map(func(b): return b.set)))
				_at(room, j.f.gate + Vector2(0, 160))
				_run(room, 4.0, func(): _safe(room))
				ok(j.blown > 3.0, "outside the wall, they go")
			"prisoners":
				room.allies[-1].down = true
				_run(room, 1.0, func(): _safe(room))
		var pay := float(room.contract.reward)
		_at(room, room.ramp_p + Vector2(0, 30))
		_run(room, 1.0, func(): _safe(room))
		var got: float = float(g.S.credits) - cr
		ok(room.street.over and got > 0.0 and (sv != "prisoners" or got < pay), "%s: paid at your ship (%d of %d)" % [sv, int(got), int(pay)])

func test_ship_ground():
	for sd in range(1, 9):
		var m: Dictionary = Gen.generate({"kind": "fallen", "seed": sd * 7919, "ptype": "rocky", "name": "x", "i": 0})
		var r: PackedByteArray = Gen.reach(m, Gen.tile_of(m.spawn))
		var f: Dictionary = m.fallen
		var pts: Array = f.valves + f.scar + f.parts.map(func(q): return q.p) + [f.hatch + Vector2(0, -22), f.gap, f.recorder, f.cabin, f.pirates, f.clan, f.nest]
		var bad: Array = pts.filter(func(p): return not _reached(m, r, p))
		ok(bad.is_empty(), "wreck %d: you can walk everywhere the job needs %s" % [sd, str(bad)])

func _walks(room, to: Vector2, what: String):
	var there := [false]
	_run(room, 60.0, func():
		_safe(room)
		if room.bot.go(room, to, 26.0):
			there[0] = true
			room.bot.move_dir = Vector2.ZERO)
	ok(there[0], "%s (at %s, for %s)" % [what, str(room.player.p), str(to)])

func _alone(room):
	for e in room.enemies:
		e.dead = true
	room.fauna.beasts = room.fauna.beasts.filter(func(a): return not a.has("hp"))

func test_ship_ways():
	var room = _start("fallen", "recorder")
	var j = room.street.job
	_alone(room)
	_walks(room, j.f.gap, "you can walk to the break")
	_walks(room, j.f.recorder + Vector2(0, 24), "and through the dark to the far end")
	ok(j.dim > 0.9 and room.vox.material.get_shader_parameter("sun_power") < 0.1, "it is dark in there")
	_at(room, j.f.vent + Vector2(0, 40))
	_walks(room, j.f.valves[0] + Vector2(0, 14), "the burnt hole leads to the reactor")
	var w: Dictionary = j.works[0]
	room.mech.p = w.p + Vector2(0, -40)
	room.mech.board()
	room.mech.ang = PI * 0.5
	room._process(0.05)
	ok(str(room.near.get("kind", "")) == "mech_job", "the Burro can lift the wreckage off the hatch (%s)" % room.prompt)
	room.interact()
	_run(room, 6.0, func(): _safe(room))
	ok(bool(w.done), "in seconds")
	room.mech.climb_out()
	_at(room, w.p + Vector2(0, -20))
	_walks(room, j.f.hatch + Vector2(0, 50), "then you can go in by it")
	ok(room.ground_lift(j.f.front.get_center() + Vector2(0, -120)) > room.ground_lift(j.f.front.get_center() + Vector2(0, 120)) + 15.0, "the front half's deck is tilted")

func test_ship_crews():
	var room = _start("fallen", "recorder")
	var j = room.street.job
	ok(j.standing("pirates") == 5 and j.standing("clan") == 5, "two crews of five")
	_at(room, room.ramp_p + Vector2(0, 40))
	var hp: float = room.enemies.reduce(func(n, e): return n + float(e.hp), 0.0)
	_run(room, 25.0, func(): _safe(room))
	var hp2: float = room.enemies.reduce(func(n, e): return n + float(e.hp), 0.0)
	ok(hp2 < hp - 4.0, "they are fighting each other (%d of %d)" % [int(hp2), int(hp)])
	ok(j.standing("pirates") + j.standing("clan") >= 8, "slowly")
	ok(not j.mad.pirates and not j.mad.clan, "and leave you alone")
	# stay in sight
	var e: Dictionary = j.crew.pirates[2]
	_run(room, 8.0, func():
		_safe(room)
		_at(room, room.clear_spot(e.p + Vector2(0, 60))))
	ok(j.mad.pirates and not e.turned, "stay in their sight and they turn on you")
	# take a side
	room = _start("fallen", "recorder")
	j = room.street.job
	_at(room, j.chief.clan.p + Vector2(0, 26))
	room._process(0.05)
	ok(str(room.near.get("do", "")) == "side", "their captain will talk (%s)" % str(room.prompt))
	room.interact()
	ok(j.side == "clan" and j.mad.pirates and not j.mad.clan, "side with one crew and the other is after you")
	room.hurt_enemy(j.crew.clan[1], 1.0, room.player.p)
	ok(j.mad.clan and j.side == "", "shoot your own side and you have none")

## Those in the camps who don't shoot (planets/fallen_life.gd).
func test_ship_people():
	var room = _start("fallen", "recorder")
	var j = room.street.job
	var l = room.life
	for k in j.CREWS:
		ok(l.workers.filter(func(a): return str(a.camp) == k).size() == 4, "%s: a cook, a medic, one hurt, one who carries" % k)
	var cook: Dictionary = l.workers.filter(func(a): return str(a.part) == "cook" and str(a.camp) == "pirates")[0]
	_at(room, room.clear_spot(cook.p + Vector2(0, 22)))
	room._process(0.05)
	ok(str(room.near.get("do", "")) == "worker", "the cook will talk (%s)" % str(room.prompt))
	room.interact()
	ok(float(j.ease.pirates) < 1.0 and not j.mad.pirates, "and speaks for you")
	for e in j.crew.clan:
		e.dead = true
	_at(room, room.ramp_p + Vector2(0, 40))
	_run(room, 1.0, func(): _safe(room))
	var sat: Array = j.crew.pirates.filter(func(e): return e.has("life"))
	ok(l.won == "pirates" and sat.size() >= 2, "the winners go back to their fire (%d)" % sat.size())
	j.anger("pirates")
	ok(sat.all(func(e): return str(e.state) == "fight"), "and get up again for you")

func _go_home(room) -> Array:
	var pay := float(room.contract.reward)
	var cr := float(g.S.credits)
	_at(room, room.ramp_p + Vector2(0, 30))
	for a in room.street.job.folk:
		if str(a.st) == "follow":
			a.p = room.ramp_p + Vector2(20, 60)
	_run(room, 1.0, func(): _safe(room))
	return [room.street.over, float(g.S.credits) - cr, pay]

func test_ship_wants():
	var room = _start("fallen", "recorder")
	var j = room.street.job
	_alone(room)
	_at(room, j.f.recorder + Vector2(0, 24))
	_run(room, 0.2, func(): _safe(room))
	_hold_on(room, 7.4)
	ok(j.got and j.stage == "out", "the recorder comes off its mount")
	var p := _go_home(room)
	ok(p[0] and p[1] >= p[2] * 0.99, "and pays at your ship")
	# the leak
	room = _start("fallen", "reactor")
	j = room.street.job
	_alone(room)
	for i in range(3):
		j.air = 30.0
		_at(room, room.clear_spot(j.f.valves[i] + Vector2(0, 16)))
		_run(room, 0.2, func(): _safe(room))
		_hold_on(room, 7.0)
		if i == 0:
			ok(j.air < 25.0, "the leak eats your air (%.0f s left)" % j.air)
			j.air = 0.0
			room.player.shield = 0.0
			room.player.hp = 50.0
			for k in range(20):
				room._process(0.05)
			ok(float(room.player.hp) < 45.0, "and then you")
	ok(j.leak_shut() and j.stage == "out", "three valves shut the reactor down (%s)" % str(j.shut))
	p = _go_home(room)
	ok(p[0] and p[1] > 0.0, "and it pays")
	# survivors
	room = _start("fallen", "survivors")
	j = room.street.job
	_alone(room)
	_at(room, j.f.cabin)
	_run(room, 0.2, func(): _safe(room))
	_hold_on(room, 5.4)
	ok(j.freed, "three people get up")
	for a in j.folk:
		a.th.hp = 1.0e9                      # nobody brings them down on the way: that comes last
	_walks(room, j.f.gap + Vector2(-60, 0), "you lead them out")
	_run(room, 3.0, func():
		_safe(room)
		room.bot.move_dir = Vector2.ZERO)
	ok(j.folk.all(func(a): return a.p.distance_to(room.player.p) < 170.0), "and they keep up (%s)" % str(j.folk.map(func(a): return int(a.p.distance_to(room.player.p)))))
	j.folk[0].th.off = false
	room.street.hurt_thing(j.folk[0].th, 1.0e12, room.player.p)
	ok(j.folk[0].st == "down", "one of them can be hurt")
	j.folk[0].t = 0.01
	_run(room, 0.2, func(): _safe(room))
	p = _go_home(room)
	ok(p[0] and p[1] > 0.0 and p[1] < p[2] * 0.85, "two of three pay less (%d of %d)" % [int(p[1]), int(p[2])])
	# salvage, against the clock
	room = _start("fallen", "salvage")
	j = room.street.job
	j.cut_t = 0.1
	_run(room, 0.3, func(): _safe(room))
	ok(j.theirs == 1 and j._left() == 7, "the crews take a part")
	_at(room, j.f.gap)
	_alone(room)
	for q in room.salvage_pts:
		if not q.done and j.mine < 5:
			room.finish_cut(q)
			room._process(0.05)
	ok(j.mine == 5 and j.stage == "out", "five are enough")
	p = _go_home(room)
	ok(p[0] and p[1] >= p[2] * 0.99, "and pay in full")

# --------------------------------------------------- their day (base_life.gd)

func _busy(room, what := "") -> Array:
	return _foes(room).filter(func(e): return room.life.doing(e) != "" and (what == "" or room.life.doing(e) == what))

func test_base_life():
	for when in ["dusk", "dawn", "night"]:
		var room = _start("assault", "plans", {} if when == "dusk" else {when: true})
		var l = room.life
		ok(l.hour == when and _busy(room).size() >= 5, "%s: they have things to do (%d)" % [when, _busy(room).size()])
		var asleep := _busy(room, "sleep").size()
		ok(asleep == {"dusk": 0, "dawn": 1, "night": 3}[when], "%s: %d asleep" % [when, asleep])
		ok(_foes(room).filter(func(e): return int(e.room) == 3 and not e.has("life") and str(e.role) != "turret").size() >= 1, "%s: the gate is still watched" % when)
		_run(room, 70.0, func(): _safe(room))
		ok(_foes(room).all(func(e): return str(e.state) == "patrol"), "%s: a minute goes by and nobody minds you" % when)
	var room = _start("assault", "plans", {"night": true})
	var e: Dictionary = _busy(room, "sleep")[0]
	_at(room, e.p + Vector2(0, 60))
	ok(not room.life.looks(e, room.player.p) and room.life.helpless(e), "someone asleep sees nothing")
	room.alert_near(e.p, 10.0)
	room._process(0.05)
	ok(str(e.state) == "fight" and e.has("life") and float(e.life.up) > 1.0, "a noise wakes them, and they need a moment")
	room = _start("assault", "plans", {"storm": true})
	ok(_busy(room, "cards").is_empty() and room.life.indoors == 3, "in a storm nobody plays cards outside")

func test_base_alarm():
	var room = _start("assault", "plans")
	var l = room.life
	_at(room, room.street.job.f.work.radio)
	l.wail()
	room._process(0.05)
	ok(l.locked() and str(room.near.get("do", "x")) == "", "the siren locks the posts (%s)" % room.prompt)
	ok(_foes(room).filter(func(e): return str(e.state) == "fight" and str(e.role) != "turret").size() <= 5 + 1, "no more come for you than you can hold off")
	l._cut()
	room._process(0.05)
	ok(not l.locked() and str(room.near.get("do", "")) == "shut", "cut it and they open again")
	room = _start("assault", "plans")
	l = room.life
	var e: Dictionary = _foes(room).filter(func(o): return not o.has("life") and not o.has("dog") and str(o.role) == "")[0]
	e.p = room.clear_spot(l.siren.p + Vector2(90, 40))
	e.state = "fight"
	_at(room, room.clear_spot(l.siren.p + Vector2(200, 160)))
	_run(room, 9.0, func(): _safe(room))
	ok(l.wailing(), "one of them runs for the siren and gets there")
	room = _start("assault", "plans", {"night": true})
	l = room.life
	var lamps: int = room.terrain.lamps.size()
	l.douse(true)
	ok(room.terrain.lamps.size() < lamps, "the breaker puts their lamps out (%d of %d left)" % [room.terrain.lamps.size(), lamps])
	_run(room, 60.0, func(): _safe(room))
	ok(not bool(l.breaker.off) and room.terrain.lamps.size() == lamps, "and someone comes to put them on again")

func test_base_people():
	var room = _start("assault", "prisoners")
	var l = room.life
	ok(l.workers.size() == 4 and l.herd.size() in [0, 6], "four people are made to work there")
	for e in room.enemies:
		e.dead = true
	var a: Dictionary = l.workers[0]
	_at(room, room.clear_spot(a.p + Vector2(0, 20)))
	room._process(0.05)
	ok(str(room.near.get("do", "")) == "worker", "you can speak to one (%s)" % room.prompt)
	room.interact()
	_run(room, 45.0, func(): _safe(room))
	ok(bool(l.siren.cut), "the first one cuts the siren for you")
	l.ask(l.workers[1])
	_run(room, 60.0, func(): _safe(room))
	ok(bool(room.street.job._work("drag").done), "the next one shifts the turret")
	_run(room, 40.0, func(): _safe(room))
	ok(l.lost >= 1, "and then they are away through the wall (%d)" % l.lost)
	for k in ["hide", "beg", "run"]:
		var b: Dictionary = l.workers[2]
		b.temper = k
		l._panic(b)
		_run(room, 4.0, func(): _safe(room))
		ok(str(b.mood) == k, "a worker can %s" % k)

func test_base_dogs():
	var room = _start("assault", "plans")
	var l = room.life
	var d: Dictionary = _foes(room).filter(func(e): return e.has("dog"))[0]
	for e in room.enemies:
		if not is_same(e, d) and not is_same(e, d.dog.of):
			e.dead = true
	room.t = 10.0
	l.blind = true
	_at(room, room.clear_spot(d.p + Vector2(0, 110)))
	_run(room, 0.4, func(): _safe(room))
	ok(str(d.state) == "patrol" and float(d.dog.nose) > 0.0, "a dog smells you before anyone sees you")
	_run(room, 4.0, func(): _safe(room))
	ok(str(d.state) == "fight" and str(d.dog.of.state) == "fight", "stay, and it gives you away")
	d.dog.of.dead = true
	room._process(0.05)
	ok(bool(d.dead) and l.loose.size() == 1, "with its handler gone it gives up the fight")
	d = l.hound(room.player.p + Vector2(60, 0), null)
	room.hurt_enemy(d, 9999.0, room.player.p)
	ok(bool(d.dead) and l.loose.size() == 2 and room.acts.fallen.is_empty(), "and a beaten one runs, it doesn't die")
