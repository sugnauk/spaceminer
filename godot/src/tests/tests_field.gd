extends "res://src/tests/tests_hideout.gd"
## Life at camps, bunkers, caves, ore fields and crash sites on planets
## (planets/field_life.gd).

func suites() -> Array:
	return [test_field_places, test_field_siren, test_field_wreck, test_field_clear]

## Land on the nth site of a kind that people hold.
func _down(ty: String, at: String, nth: int, patch := {}) -> Variant:
	g.S.worlds[0].warships = []
	for si in range(g.db.systems.size()):
		for st in g.sites.sites_in_system(si):
			if str(st.kind) != at or not str(st.foe) in ["bandit", "rust", "wrecker"]:
				continue
			nth -= 1
			if nth > 0:
				continue
			var wi: int = g.sites.planet_of(st)
			g.S.current = wi
			g.ground.st().active = {"id": "gf", "type": ty, "illegal": false, "foe": str(st.foe), "tier": 2, "wi": wi, "reward": 1000, "seed": 900 + nth + wi,
				"site": str(st.name), "site_key": str(st.key), "name": "A test", "desc": "", "boss": "Somebody"}.merged(patch, true)
			g.sites.enter(str(st.key), 0, {})
			var room = g.sites.scene()
			room.set_process(false)
			return room
	return null

func _off(room):
	g.ground.st().active = {}
	g.scenes.exit({})

func test_field_places():
	for q in [["clear", "camp", "supper"], ["bounty", "camp", "late"], ["bounty", "bunker", "late"], ["clear", "cave", "idle"], ["clear", "ore", "supper"], ["salvage", "crash", "idle"], ["rescue", "crash", "storm"]]:
		for nth in [1, 2]:
			var nm := "%s at a %s %d, %s" % [q[0], q[1], nth, q[2]]
			var room = _down(q[0], q[1], nth, {"watch": q[2], "night": q[2] == "late"})
			ok(room != null and room.life != null, "%s: people live there" % nm)
			if room == null or room.life == null:
				continue
			var l = room.life
			ok(l.nooks.size() >= 3 and _doing(room).size() >= 3, "%s: they have places and things to do (%d places, %d people, %d workers)" % [nm, l.nooks.size(), _doing(room).size(), l.workers.size()])
			var goals: Array = l.workers.map(func(a): return a.p) + room.enemies.filter(func(e): return e.has("life")).map(func(e): return e.p)
			for w in [l.siren, l.breaker]:
				if not w.is_empty():
					goals.append(w.p)
			var lost: Array = goals.filter(func(p): return l.nav.route(room.ramp_p, room.clear_spot(p)).is_empty())
			ok(lost.is_empty(), "%s: you can walk to all of it %s" % [nm, str(lost)])
			_pass(room, 8.0)
			ok(room.enemies.all(func(e): return e.dead or str(e.state) != "fight"), "%s: nobody minds you at your ship" % nm)
			_off(room)
	var room = _down("clear", "camp", 1, {"foe": "husk"})
	ok(room == null or room.life == null, "husks play no cards")
	_off(room)

func test_field_siren():
	var room = _down("bounty", "bunker", 1, {"watch": "late", "night": true})
	var l = room.life
	l.blind = true
	ok(l.can_cut() and l.can_douse() and l.workers.size() >= 2, "a bunker at night has a siren, a breaker and people made to work (%d)" % l.workers.size())
	for i in range(2):
		l.ask(l.workers[i])
	ok(str(l.workers[0].mood) == "siren" and str(l.workers[1].mood) == "lights", "one goes to the siren, the other to the lights")
	_pass(room, 90.0, func(): return not l.can_cut() and not l.can_douse())
	ok(not l.can_cut() and not l.can_douse(), "and both get it done")
	_pass(room, 120.0, func(): return l.can_douse())
	ok(l.can_douse(), "somebody puts the lights on again")
	_pass(room, 120.0, func(): return l.workers.slice(0, 2).all(func(a): return a.has("gone")))
	ok(l.workers.slice(0, 2).all(func(a): return a.has("gone")), "the two reach your ship")
	_off(room)
	room = _down("clear", "camp", 1, {"watch": "supper"})
	l = room.life
	room.player.p = room.clear_spot(l.siren.p + Vector2(0, 22))
	l.blind = true
	room._process(0.05)
	ok(str(room.near.get("do", "")) == "siren", "you can cut it yourself (%s)" % room.prompt)
	l.wail()
	_pass(room, 0.1)
	var up: int = room.enemies.filter(func(e): return not e.dead and str(e.state) == "fight").size()
	ok(up >= 1 and up <= l.HURRY, "a siren sends no more than you can hold off (%d)" % up)
	_off(room)

func test_field_wreck():
	var room = _down("salvage", "crash", 1, {"watch": "idle"})
	ok(room.life.nooks.any(func(n): return str(n.k) == "strip" and n.seats[0].who != null), "somebody is taking the wreck apart")
	_off(room)
	room = _down("rescue", "crash", 1, {"watch": "idle"})
	var l = room.life
	l.blind = true
	room.player.p = room.clear_spot(room.crew.p + Vector2(0, 120))
	_pass(room, 0.2)
	ok(l.called, "survivors call to you when you come near")
	_off(room)

func test_field_clear():
	var room = _down("clear", "camp", 2, {"watch": "supper"})
	room.life.blind = true
	for e in room.enemies:
		if e.has("dog"):
			room.hurt_enemy(e, 9999.0, Vector2.RIGHT)
		else:
			e.dead = true
	_pass(room, 12.0, func(): return bool(room.objective.done))
	ok(bool(room.objective.done), "with all of them down, dogs run off, the camp is clear")
	_off(room)
