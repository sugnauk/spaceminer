extends "res://src/tests/tests_deep.gd"
## Life in the prison ship, the refinery and the Vharr nest (stations/deep_life.gd).

const JOBS := [["hulk", "breakout", "guard"], ["hulk", "bounty", "guard"], ["hulk", "riot", "bandit"], ["hulk", "trapped", "bandit"], ["refinery", "raiders", "bandit"], ["refinery", "engineers", "wrecker"], ["refinery", "sabotage", "guard"], ["refinery", "meltdown", "machine"], ["nest", "crew", "husk"], ["nest", "map", "husk"]]

func suites() -> Array:
	return [test_life_places, test_life_trusties, test_life_riot, test_life_works, test_life_nest]

func _doing(room, what := "") -> Array:
	return room.enemies.filter(func(e): return not e.dead and room.life.doing(e) != "" and (what == "" or room.life.doing(e) == what))

func _job(ty: String, sv: String, foe: String, patch := {}) -> Variant:
	return _in(ty, sv, {"foe": foe}.merged(patch, true))

## `a` goes and does what it offered.
func _asked(room, a: Dictionary, secs := 110.0):
	room.life.ask(a)
	_run(room, secs, func():
		room.player.hp = 9999.0
		return str(a.mood) != "gun")

func test_life_places():
	for j in JOBS:
		for sd in [4242, 1717]:
			map = 1 if sd == 1717 else 0
			var when: String = ["late", "supper", "idle"][(sd + JOBS.find(j)) % 3]
			var room = _job(j[0], j[1], j[2], {"seed": sd, "watch": when})
			var l = room.life
			var nm := "%s %s %d %s" % [j[0], j[1], sd, when]
			var kin: int = room.brood.kin.people.size() if j[0] == "nest" else 0
			print("   %s: %d places, %d of them busy, %d workers, %d Vharr at work" % [nm, l.nooks.size(), _doing(room).size(), l.workers.size(), kin])
			ok(l != null and l.workers.size() + kin >= 1, "%s: somebody there who doesn't fight" % nm)
			ok(j[2] in ["machine", "husk"] or _doing(room).size() >= 3, "%s: some of them are busy (%d)" % [nm, _doing(room).size()])
			var goals: Array = l.workers.map(func(a): return a.p) + room.uses.filter(func(u): return not str(u.k) in ["cell", "look"]).map(func(u): return u.p)
			for n in l.nooks:
				goals.append_array(n.seats.map(func(q): return q.p))
			ok(goals.all(func(p): return room.open_tile(room.clear_spot(p)).x >= 0), "%s: room to stand everywhere" % nm)
			ok(l.workers.all(func(a): return _there(room, room.hatch, a.p)), "%s: you can walk to them all" % nm)
			_run(room, 8.0, func():
				room.player.hp = 9999.0
				return false)
			var up: Array = room.enemies.filter(func(e): return not e.dead and str(e.state) == "fight" and (int(e.room) > 0 or room.life.doing(e) != ""))
			ok(not room.alarm and up.is_empty(), "%s: nobody minds you at the door %s" % [nm, str(up.map(func(e): return [int(e.room), e.p.distance_to(room.hatch), e.has("dog"), e.has("life"), str(e.role)]))])
	map = 0

func test_life_trusties():
	var room = _job("hulk", "breakout", "guard", {"watch": "idle"})
	var l = room.life
	ok(l.workers.size() >= 2, "trusties at work (%d)" % l.workers.size())
	l.blind = true
	room.player.p = room.hatch
	_asked(room, l.workers[0])
	ok(not room.watch_on, "the first pulls the watch post's breakers")
	_run(room, 0.2)
	ok(l.looked, "and somebody goes to see about it")
	l.ask(l.workers[1])
	ok(room.key, "the second has the cell key")
	var e: Dictionary = _doing(room)[0]
	ok(not room.visible_to(e), "whoever is busy and hasn't looked up doesn't see you")
	room.raise_alarm()
	_run(room, 3.0, func():
		room.player.hp = 9999.0
		return false)
	ok(_doing(room).is_empty(), "the alarm gets them all to their feet")

func test_life_riot():
	var room = _job("hulk", "riot", "bandit")
	var l = room.life
	ok(_doing(room).all(func(e): return e.has("street")), "prisoners sit round the fires, not guards")
	_empty(room)
	ok(l.workers.size() == 2 and l.workers.all(func(a): return a.has("tied")), "two officers tied up")
	for e in room.enemies:                   # every wing still loose
		e.dead = not room.wings.any(func(w): return int(w.i) == int(e.room))
	l.blind = true
	room.player.p = room.hatch
	_asked(room, l.workers[0])
	ok(room.wings.any(func(w): return w.shut), "cut loose, the first shuts a wing")

func test_life_works():
	var room = _job("refinery", "meltdown", "machine")
	var l = room.life
	ok(_doing(room).is_empty(), "machines play no cards")
	ok(l.workers.size() >= 1 and l.workers.all(func(a): return str(a.mood) == "hide"), "the works crew hide from the melt")
	_empty(room)
	_asked(room, l.workers[0])
	ok(room.chans.filter(func(ch): return ch.done).size() == 1, "one of them opens the first valve")
	room = _job("refinery", "raiders", "bandit")
	ok(room.crew0 < room.enemies.size() + 1 and room.life.workers.size() >= 1, "raiders make them work on")

func test_life_nest():
	var room = _job("nest", "map", "husk")
	var l = room.life
	var kin: Array = room.brood.kin.people
	ok(kin.any(func(q): return str(q.k) == "worker") and kin.any(func(q): return str(q.k) == "tender"), "workers and tenders")
	room.player.p = room.hatch
	var was: Array = kin.map(func(q): return q.p)
	_run(room, 20.0, func(): return range(kin.size()).all(func(i): return (kin[i].p as Vector2).distance_to(was[i]) > 60.0 or str(kin[i].k) == "tender"))
	ok(range(kin.size()).any(func(i): return str(kin[i].k) == "worker" and (kin[i].p as Vector2).distance_to(was[i]) > 60.0), "they walk from chamber to chamber")
	kin[0].p = room.doors[0].p
	room.beat = room.OPEN_T + 0.5
	_run(room, 0.6, func(): return float(room.doors[0].k) < 0.3)
	ok(float(room.doors[0].k) < 0.5, "a door opens for them between beats")
	ok(l.workers.size() == 1, "somebody hides in a dry corner")
	if l.workers.size() == 1:
		l.ask(l.workers[0])
	ok(l.shown, "and knows where the sleepers are")
