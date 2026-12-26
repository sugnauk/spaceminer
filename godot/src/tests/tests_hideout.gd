extends "res://src/tests/tests_missions.gd"
## Life in cave hideouts and bunkers (stations/site_life.gd).

func suites() -> Array:
	return [test_hideout_places, test_hideout_alarm, test_hideout_lights, test_hideout_workers]

func _in(ty: String, seed_v: int, patch := {}) -> Variant:
	g.S.current = 0
	g.S.worlds[0].warships = []
	var room = _board(ty, seed_v, {"mtwist": null, "run": null, "named": null, "dil": null, "wild": -1, "foe": "bandit"}.merged(patch, true), false)
	if room != null:
		room.player.p = room.exit_p
	return room

func _pass(room, secs: float, until := Callable()):
	var i := 0
	while i * 0.05 < secs and not (until.is_valid() and until.call()):
		room.player.hp = 9999.0
		room._process(0.05)
		i += 1

func _doing(room, what := "") -> Array:
	return room.enemies.filter(func(e): return not e.dead and room.life.doing(e) != "" and (what == "" or room.life.doing(e) == what))

func test_hideout_places():
	for ty in ["bounty", "hostage", "raid"]:
		for sd in [101, 202, 303]:
			for when in ["late", "supper", "idle"] if sd == 101 else ["supper"]:
				var room = _in(ty, sd, {"watch": when})
				if room == null:
					continue
				var l = room.life
				var nm := "%s %d %s" % [ty, sd, when]
				ok(l != null and l.nooks.size() >= 6 and _doing(room).size() >= 3, "%s: they have places and things to do (%d places, %d people)" % [nm, l.nooks.size(), _doing(room).size()])
				var goals: Array = l.nooks.filter(func(n): return not (n.seats as Array).is_empty()).map(func(n): return n.p + Vector2(0, float(n.half.y) + 10.0)) + l.workers.map(func(a): return a.p)
				for i in range(room.rooms.size()):
					if i != room.goal_room or room.bunker.is_empty():
						goals.append(room.room_centre(i))
				var lost: Array = goals.filter(func(p): return room.path_to(room.exit_p, room.clear_spot(p)).size() <= 1)
				ok(lost.is_empty(), "%s: you can still walk everywhere %s" % [nm, str(lost)])
				ok(when != "late" or _doing(room, "sleep").size() >= 1, "%s: somebody sleeps" % nm)
				_pass(room, 12.0)          # (later somebody may well walk by)
				ok(room.enemies.all(func(e): return e.dead or str(e.role) == "turret" or str(e.state) in ["patrol", "ambush"]), "%s: nobody minds you at the door" % nm)
				_leave(room)
	var room = _in("bounty", 101, {"foe": "husk"})
	ok(room == null or room.life == null, "husks play no cards")
	if room != null:
		_leave(room)

func test_hideout_alarm():
	var room = _in("bounty", 101)
	var l = room.life
	ok(not l.siren.is_empty(), "a hideout has a siren")
	l.wail()
	_pass(room, 0.1)
	var up: int = room.enemies.filter(func(e): return not e.dead and str(e.state) == "fight").size()
	ok(l.wailing() and up >= 1 and up <= l.HURRY, "it wakes them, and no more than you can hold off come at once (%d)" % up)
	_leave(room)
	room = _in("bounty", 101)
	l = room.life
	room.player.p = l.siren.p + Vector2(0, 22)
	l.blind = true
	room._process(0.05)
	ok(str(room.near.get("do", "")) == "siren", "you can cut it yourself (%s)" % room.prompt)
	room.interact()
	_pass(room, 3.0)
	ok(bool(l.siren.cut), "and then it is cut")
	_leave(room)

func test_hideout_lights():
	for ty in ["hostage", "raid"]:
		var room = _in(ty, 303)
		var l = room.life
		l.blind = true
		var lum := func(): return range(room.rooms.size()).reduce(func(a, i): return a + room.lmap.at(room.room_centre(i)).get_luminance(), 0.0)
		var before: float = lum.call()
		l.douse(true)
		var dark: float = lum.call()
		ok(dark < before * 0.6, "%s: the breaker puts it in the dark (%.2f from %.2f)" % [ty, dark, before])
		_pass(room, 90.0, func(): return not l.out())
		ok(not l.out() and is_equal_approx(lum.call(), before), "%s: somebody comes and puts them on again" % ty)
		_leave(room)

func test_hideout_workers():
	for ty in ["bounty", "raid"]:
		var room = _in(ty, 101)
		var l = room.life
		ok(l.workers.size() >= 1, "%s: people are made to work there (%d)" % [ty, l.workers.size()])
		if l.workers.is_empty():
			_leave(room)
			continue
		for e in room.enemies:
			if not e.boss:
				e.dead = true
			else:
				l.blind = true
		var a: Dictionary = l.workers[0]
		room.player.p = room.clear_spot(a.p + Vector2(0, 22))
		room._process(0.05)
		ok(str(room.near.get("do", "")) == "worker", "%s: you can speak to one (%s)" % [ty, room.prompt])
		room.interact()
		_pass(room, 60.0, func(): return not l.can_cut())
		ok(not l.can_cut(), "%s: they cut the alarm for you" % ty)
		_pass(room, 90.0, func(): return a.has("gone"))
		ok(a.has("gone"), "%s: and leave by the lock" % ty)
		_leave(room)
