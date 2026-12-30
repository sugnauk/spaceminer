extends "res://src/tests/tests_hideout.gd"
## Life in deserted stations and on a company's floors (stations/site_shift.gd).

const JOBS := {"clear": "bandit", "rescue": "rust", "escort": "wrecker", "core": "guard", "vault": "guard", "assassin": "guard", "rob": "guard"}

func suites() -> Array:
	return [test_shift_places, test_shift_wreck, test_shift_staff, test_shift_lights, test_shift_miners]

func _job(ty: String, sd: int, patch := {}) -> Variant:
	return _in(ty, sd, {"foe": JOBS[ty]}.merged({"theme": "facility"} if ty == "rob" else {}).merged(patch, true))

func test_shift_places():
	for ty in JOBS:
		for sd in [101, 202, 303]:
			var when: String = ["late", "supper", "idle"][(sd / 101 + JOBS.keys().find(ty)) % 3]
			var room = _job(ty, sd, {"watch": when})
			if room == null:
				continue
			var l = room.life
			var nm := "%s %d %s" % [ty, sd, when]
			ok(l != null and l.nooks.size() >= 4 and _doing(room).size() >= 3 and l.workers.size() >= 1, "%s: a place with people in it (%d places, %d people, %d at work)" % [nm, l.nooks.size(), _doing(room).size(), l.workers.size()])
			var goals: Array = l.workers.map(func(a): return a.p)
			for n in l.nooks:
				goals.append_array(n.seats.map(func(q): return q.p))
			for i in range(room.rooms.size()):
				if l.open_room(i):
					goals.append(room.room_centre(i))
			var lost: Array = goals.filter(func(p): return room.path_to(room.exit_p, room.clear_spot(p)).size() <= 1)
			ok(lost.is_empty(), "%s: you can still walk everywhere %s" % [nm, str(lost)])
			_pass(room, 10.0)
			ok(room.enemies.all(func(e): return e.dead or str(e.role) == "turret" or str(e.state) in ["patrol", "ambush"]) and not room.alarm, "%s: nobody minds you at the door" % nm)
			_leave(room)

func test_shift_wreck():
	var room = _job("clear", 202, {"watch": "late"})
	var l = room.life
	l.blind = true
	ok(_doing(room, "sleep").size() >= 1, "somebody sleeps in the wreck")
	ok(l.can_cut(), "its sentry guns wait for the power")
	var a: Dictionary = l.workers[0]
	l.ask(a)
	_pass(room, 90.0, func(): return not l.can_cut())
	ok(not l.can_cut(), "one of the people they hold pulls the fuse")
	room.SitePower.restore(room)
	_pass(room, 0.2)
	ok(_doing(room, "sleep").is_empty(), "the lights wake whoever slept")
	_pass(room, 90.0, func(): return not bool(l.breaker.off))
	ok(not bool(l.breaker.off) and not l.out(), "and one of them goes to look at the breaker")
	_leave(room)

func test_shift_staff():
	var room = _job("core", 101, {"watch": "idle"})
	var l = room.life
	for e in room.enemies:
		e.dead = true
	var a: Dictionary = l.workers[0]
	var was: Array = l.workers.map(func(w): return w.p)
	_pass(room, 60.0, func(): return range(was.size()).any(func(i): return (l.workers[i].p as Vector2).distance_to(was[i]) > 30.0))
	ok(range(was.size()).any(func(i): return (l.workers[i].p as Vector2).distance_to(was[i]) > 30.0), "the staff go from one place to another")
	ok(not room.alarm, "and leave the alarm alone")
	room.player.p = room.clear_spot(a.p + Vector2(0, 40))
	a.face = (room.player.p - a.p).angle()
	a.mood = "beg"
	room.sec.card = false
	room.sec.looped = false
	l.ask(a)
	ok(bool(room.sec.card) or bool(room.sec.open), "the first you speak to hands you a card")
	l.ask(l.workers[1])
	ok(bool(room.sec.looped), "the second sees to the cameras")
	_leave(room)
	room = _job("vault", 303, {"watch": "idle"})
	l = room.life
	for e in room.enemies:
		e.dead = true
	a = l.workers[0]
	a.mood = "beg"
	room.player.p = room.exit_p
	for c in room.sec.cams:
		c.dead = true
	_pass(room, 90.0, func(): return room.alarm)
	ok(room.alarm, "left alone with their hands up, they raise the alarm")
	room.alarm_wave = 0
	_pass(room, 90.0, func(): return l.workers.all(func(w): return w.has("gone")))
	ok(l.workers.all(func(w): return w.has("gone")), "and then everybody makes for the way out")
	_leave(room)

func test_shift_lights():
	for ty in ["core", "vault"]:
		var room = _job(ty, 202)
		var l = room.life
		l.blind = true
		ok(not l.breaker.is_empty(), "%s: there is a breaker" % ty)
		l.douse(true)
		ok(l.out() and bool(room.sec.cut), "%s: lights out, and the cameras with them" % ty)
		if not bool(room.sec.open):
			room.player.p = room.clear_spot((room.sec.locks[0].rects[0] as Rect2).get_center())
			room.SiteStealth._doors(room)
			ok(bool(room.sec.open), "%s: the keycard doors push open" % ty)
		_pass(room, 120.0, func(): return not l.out())
		ok(not l.out() and not bool(room.sec.cut), "%s: somebody puts them on again" % ty)
		_leave(room)

## Hold the outpost: its miners (stations/site_miners.gd).
func test_shift_miners():
	for sd in [101, 202, 303]:
		var room = _in("defend", sd, {"theme": "outpost"})
		if room == null:
			continue
		var l = room.life
		ok(l != null and l.workers.size() >= 3 and room.alive() == 0, "%d: miners at work, nobody else yet (%d)" % [sd, l.workers.size() if l != null else 0])
		if l == null:
			continue
		var lost: Array = l.workers.filter(func(a): return room.path_to(room.exit_p, room.clear_spot(a.p)).size() <= 1)
		ok(lost.is_empty(), "%d: you can walk to all of them" % sd)
		room.player.p = room.clear_spot(l.workers[0].p + Vector2(0, 24))
		room._process(0.05)
		ok(str(room.near.get("do", "")) == "worker", "%d: you can speak to one (%s)" % [sd, room.prompt])
		l.ask(l.workers[0])
		l.ask(l.workers[1])
		ok(l.gave == 1, "%d: magazines, once a wave" % sd)
		room.player.p = room.exit_p
		_pass(room, 20.0, func(): return room.alive() > 0)
		_pass(room, 9.0)
		ok(l.workers.all(func(a): return a.get("kneel", false)), "%d: they keep their heads down" % sd)
		for e in room.enemies:
			e.dead = true
		_pass(room, 4.0)
		ok(l.workers.all(func(a): return str(a.mood) == "" and not a.get("kneel", false)), "%d: and get up when it is over" % sd)
		_leave(room)
