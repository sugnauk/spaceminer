extends RefCounted
## How other ships react to you and to each other (flight/reactions.gd).
## dev: tools/test.sh reactions

var t
var g
var wi := 0

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_make_way, test_greet, test_flee, test_chase, test_patrol_helps, test_friend_helps, test_beside, test_holdup, test_reactions_leave]

func ok(c: bool, what: String):
	t.ok(c, what)

## An empty lawful system with only the ships a test puts there.
func _start():
	g.S = g.new_state(true)
	g.rebuild_all()
	wi = g.db.capital_planet(1)
	g.S.current = wi
	g.S.player = Vector2(20000, 20000)
	g.S.velocity = Vector2.ZERO
	g.rocks.ensure(wi)
	g.S.worlds[wi]["warships"] = []
	g.traffic.build()
	for a in g.traffic.agents.duplicate():
		g.traffic.agents.erase(a)
		g.traffic.by_id.erase(int(a.id))
	var re = g.traffic.reactions
	re.rng.seed = 33077
	re.shots.clear()

## A ship of a role on a straight run from p, along dir.
func _ship(role: String, p: Vector2, dir := Vector2.RIGHT) -> Dictionary:
	var tf = g.traffic
	var a: Dictionary = tf.make(role, tf.st_by_wi[wi])
	a.leg = {"k": "free", "wi": wi, "p": p, "a": dir.angle(), "v": 0.0, "mode": "", "t": 0.0, "dur": 1.0}
	a.plan = [{"k": "fly", "wi": wi, "pts": [p, p + dir * 9000.0], "spd": tf.CRUISE, "flash_out": true}, {"k": "jump", "from": wi, "to": wi, "dur": 400.0}]
	tf.next_leg(a)
	return a

func _run(sec: float, each := Callable()):
	for i in range(int(sec / 0.05)):
		g.time += 0.05
		g.traffic.reactions.step(0.05, wi)
		for a in g.traffic.agents.duplicate():
			if not a.has("lead"):
				g.traffic.tick(a, 0.05, wi)
		if each.is_valid():
			each.call()

func _pirate(p: Vector2) -> Dictionary:
	var s: Dictionary = g.combat.spawn_pirate(wi, "fighter", p)
	s.aggro = true
	s.sh = 0.0
	s.hp = float(s.hp) * 0.8
	s.calm = 0.0
	return s

func test_make_way():
	_start()
	var re = g.traffic.reactions
	var p: Vector2 = g.S.player
	var a := _ship("hauler", p + Vector2(-2500, 5))
	var near := [INF]
	var last := [g.traffic.where(a)[0], 0.0]
	_run(12.0, func():
		var q = g.traffic.where(a)[0]
		near[0] = minf(near[0], (q as Vector2).distance_to(p))
		last[1] = maxf(last[1], (q as Vector2).distance_to(last[0]))
		last[0] = q)
	ok(near[0] > 90.0, "a ship whose way leads through you goes round (%d)" % near[0])
	ok(last[1] < 60.0, "smoothly, with no jumps (%.1f a step)" % last[1])
	ok(not a.has("dodge"), "and is back on its line afterwards")
	# two of them head on
	_start()
	a = _ship("hauler", Vector2(0, 0))
	var b := _ship("courier", Vector2(5000, 0), Vector2.LEFT)
	near[0] = INF
	_run(9.0, func(): near[0] = minf(near[0], (g.traffic.where(a)[0] as Vector2).distance_to(g.traffic.where(b)[0])))
	ok(near[0] > 60.0, "two ships head on pass each other (%d)" % near[0])
	# wanted: they keep well clear
	_start()
	g.law.set_wanted(g.db.system_of(wi), 1)
	a = _ship("hauler", g.S.player + Vector2(-3000, 100))
	near[0] = INF
	_run(12.0, func(): near[0] = minf(near[0], (g.traffic.where(a)[0] as Vector2).distance_to(g.S.player)))
	ok(near[0] > 300.0, "while you are wanted they keep well clear (%d)" % near[0])
	g.law.set_wanted(g.db.system_of(wi), 0)
	# at the end of a leg the next one starts where the ship is
	a = _ship("hauler", g.S.player + Vector2(-100, 60))
	a.leg.t = float(a.leg.dur) - 0.01
	a["dodge"] = Vector2(0, 80)
	a.plan.push_front({"k": "fly", "wi": wi, "pts": [Vector2.ZERO, Vector2(9000, 0)], "spd": 500.0})
	var was: Vector2 = g.traffic.where(a)[0]
	g.traffic.next_leg(a)
	ok((g.traffic.where(a)[0] as Vector2).distance_to(was) < 1.0, "a new leg starts from where it really is")

func test_greet():
	_start()
	var re = g.traffic.reactions
	var a := _ship("courier", g.S.player + Vector2(-600, 200))
	_run(3.0)
	ok(a.has("wave"), "somebody who passes close greets you")
	var at := float(a.wave)
	_run(1.0)
	ok(float(a.wave) == at, "once")
	var b := _ship("bandit", g.S.player + Vector2(-600, 260))
	_run(3.0)
	ok(not b.has("wave"), "a bandit doesn't")

func test_flee():
	_start()
	var tf = g.traffic
	var a := _ship("hauler", g.S.player + Vector2(-700, 300))
	tf.load_cargo(a, "goods")
	var cargo := str(a.cargo)
	var m := _ship("miner", g.S.player + Vector2(400, 700))
	var spot: Vector2 = tf.where(m)[0]
	m.leg = {"k": "work", "wi": wi, "t": 0.0, "dur": 300.0, "c": spot, "face": 0.0, "mine": true}
	m.plan = [{"k": "hold", "wi": wi}, {"k": "lane_in", "wi": wi}, {"k": "dock", "wi": wi, "dur": 90.0}]
	var far := _ship("hauler", g.S.player + Vector2(-700, 5000))
	var s := _pirate(g.S.player + Vector2(120, 0))
	_run(1.0, func(): s.calm = 0.0)
	ok(str(a.leg.get("mode", "")) == "flee" and str(m.leg.get("mode", "")) == "flee", "honest ships run from shooting")
	ok(str(far.leg.k) == "fly", "one far off flies on")
	ok(tf.raidable(a), "a ship on the run can still be pulled over")
	_run(9.0, func(): s.calm = 0.0)
	ok(str(a.leg.k) == "jump" and str(a.cargo) == cargo and not a.has("was"), "it jumps out with its load, on its way")
	ok(str(m.leg.k) == "jump" and str(m.plan[0].k) == "fly", "one that was working here comes back later")
	g.S.worlds[wi].warships.clear()
	_run(70.0)
	ok(str(m.leg.k) in ["fly", "hold", "dock"], "and does (%s)" % str(m.leg.k))

func test_chase():
	_start()
	var re = g.traffic.reactions
	var b := _ship("bandit", Vector2(0, 0))
	var c := _ship("police", Vector2(0, 700))
	re.chase_t = 0.0
	_run(1.0)
	ok(str(b.leg.get("mode", "")) == "flee" and str(c.leg.get("mode", "")) == "chase", "a patrol goes after a smuggler")
	_run(12.0)
	ok(str(b.leg.k) == "jump" and str(c.leg.k) == "fly" and not c.has("was"), "who gets away, and the patrol goes back to its round")

func test_patrol_helps():
	_start()
	var tf = g.traffic
	var re = tf.reactions
	var c := _ship("police", g.S.player + Vector2(900, 900))
	var foes := [_pirate(g.S.player + Vector2(150, 0)), _pirate(g.S.player + Vector2(0, 160))]
	var hold := func():
		for s in foes:
			s.calm = 0.0
	_run(6.0, hold)
	var ws: Array = g.S.worlds[wi].warships.filter(func(s): return s.has("react"))
	g.law.step_response(1.0, wi, g.db.system_of(wi), g.S.worlds[wi])
	ok(ws.size() > 0 and ws.all(func(s): return g.S.worlds[wi].warships.has(s)), "the law leaves them to it")
	ok(ws.size() == 1 + c.wings.size() and re.helpers.size() == 1, "a patrol nearby comes to help, wingman and all (%d)" % ws.size())
	ok(ws.all(func(s): return s.police and not g.combat.foe_of_player(s) and int(s.tid) >= 0), "on your side, with a target")
	var full := float(ws[0].hp) + float(ws[0].sh)
	g.combat.player_damage(wi, ws[0], 20.0)
	ok(float(ws[0].hp) + float(ws[0].sh) == full and g.law.wanted(g.db.system_of(wi)) == 0, "a stray shot of yours does them no harm, and is no crime")
	ok(foes.any(func(s): return s.has("prey")), "one of the pirates turns on them")
	ok(tf.where(c)[0] == null, "its traffic ship is not there twice")
	foes[0].hp = 0.5
	for i in range(200):
		g.time += 0.05
		re.step(0.05, wi)
		g.combat.step_world(wi, 0.05, false)
	ok(not g.S.worlds[wi].warships.has(foes[0]), "they shoot pirates down")
	g.S.worlds[wi].warships = g.S.worlds[wi].warships.filter(func(s): return s.has("react"))
	_run(3.0)
	ok(g.S.worlds[wi].warships.is_empty() and re.helpers.is_empty() and str(c.leg.k) == "fly" and tf.where(c)[0] != null, "and fly on when it is over (%s)" % str(c.leg.k))
	# not for somebody they are looking for, nor in a job of yours
	g.law.set_wanted(g.db.system_of(wi), 1)
	ok(not re.would_help(c), "nobody helps a wanted pilot")
	g.law.set_wanted(g.db.system_of(wi), 0)
	var s := _pirate(g.S.player + Vector2(100, 0))
	s.bounty = 5
	ok(re._foes().is_empty(), "nor with somebody you are paid to fight")

func _captain(p: Vector2, feel: int) -> Dictionary:
	var a := _ship("hauler", p)
	a["captain"] = 5
	a["serial"] = 1
	g.captains.rec(5).feel = feel
	return a

func test_friend_helps():
	_start()
	var re = g.traffic.reactions
	var a := _captain(g.S.player + Vector2(700, 700), 0)
	var s := _pirate(g.S.player + Vector2(150, 0))
	var hold := func(): s.calm = 0.0
	_run(1.0, hold)
	ok(str(a.leg.get("mode", "")) == "flee", "a captain you hardly know runs")
	g.traffic.remove(a)
	a = _captain(g.S.player + Vector2(700, 700), 3)
	_run(5.0, hold)
	var ws: Array = g.S.worlds[wi].warships.filter(func(x): return x.has("captain"))
	ok(ws.size() == 1 and int(ws[0].captain) == 5, "a friend stays and fights for you")
	if ws.is_empty():
		return
	g.combat.destroy(wi, ws[0])
	_run(0.5, hold)
	ok(not g.captains.pod_of(5).is_empty() and not g.traffic.by_id.has(int(a.id)) and re.helpers.is_empty(), "shot down, they are in an escape pod")

func test_beside():
	_start()
	var a := _captain(g.S.player + Vector2(-500, 300), 3)
	g.S.velocity = Vector2(300, 0)
	var move := func(): g.S.player += g.S.velocity * 0.05
	_run(1.0, move)
	ok(str(a.leg.get("mode", "")) == "beside", "a friend falls in beside you")
	_run(9.0, move)
	var d: float = (g.traffic.where(a)[0] as Vector2).distance_to(g.S.player)
	ok(d > 90.0 and d < 200.0, "and keeps their place off your wing (%d)" % d)
	_run(9.0, move)
	ok(str(a.leg.k) == "fly" and not a.has("was"), "then goes their own way")

func test_holdup():
	_start()
	var tf = g.traffic
	var re = tf.reactions
	var a := _ship("hauler", g.S.player + Vector2(2600, 0))
	tf.load_cargo(a, "goods")
	var b := _ship("bandit", g.S.player + Vector2(3000, 600))
	re.start_holdup(a, b)
	_run(2.0)
	ok(str(a.leg.mode) == "hunted" and str(b.leg.mode) == "rob", "a bandit goes for a trader")
	_run(re.HOLD_T)
	ok(re.holdup.is_empty() and (a.items as Dictionary).is_empty() and str(b.leg.k) == "jump" and str(a.leg.k) == "fly", "left alone, it gets the load")
	# this time you do something
	a = _ship("hauler", g.S.player + Vector2(1300, 0))
	tf.load_cargo(a, "goods")
	b = _ship("bandit", g.S.player + Vector2(1600, 300))
	var n := 1 + (b.wings as Array).size()
	re.start_holdup(a, b)
	g.S.player = tf.where(a)[0] + Vector2(500, 0)
	_run(0.5)
	ok(re.holdup.real and re.holdup.ships.size() == n and not tf.by_id.has(int(b.id)), "fly over and it is a fight (%d)" % n)
	var cr := float(g.S.credits)
	for id in re.holdup.ships:
		var s: Dictionary = g.combat.find(g.S.worlds[wi], int(id))
		s.by_player = true
		g.combat.destroy(wi, s)
	_run(0.5)
	ok(re.holdup.is_empty() and float(g.S.credits) > cr and not (a.items as Dictionary).is_empty(), "drive them off and the trader pays you")
	ok(tf.where(a)[0] != null and not g.S.worlds[wi].warships.any(func(s): return s.has("react")), "and flies on")

func test_reactions_leave():
	_start()
	var tf = g.traffic
	var re = tf.reactions
	var c := _ship("police", g.S.player + Vector2(300, 300))
	var s := _pirate(g.S.player + Vector2(150, 0))
	_run(3.0, func(): s.calm = 0.0)
	ok(re.helpers.size() == 1 and int(re.helpers[0].ship) >= 0, "a patrol is helping")
	var other: int = tf.stations.filter(func(st): return int(st.wi) != wi)[0].wi
	g.S.current = other
	re.step(0.05, other)
	ok(re.helpers.is_empty() and not g.S.worlds[wi].warships.any(func(x): return x.has("react")) and str(c.leg.k) == "fly", "leave, and it is a patrol again")
	g.S.current = wi
	re.step(0.05, wi)
	re._warship(c, g.S.player, 0.0)
	tf.build()
	ok(not g.S.worlds[wi].warships.any(func(x): return x.has("react")), "a saved one is gone when the game loads")
