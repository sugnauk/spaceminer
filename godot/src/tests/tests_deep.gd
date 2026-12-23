extends RefCounted
## The prison ship and the refinery (stations/deep_site.gd, prison_ship.gd,
## refinery.gd): the boards, that every room can be walked to on many seeds,
## what is only there (cells, gates, the watch post, valves, tanks, the
## crucible), and each job from boarding to its pay.

const Score := preload("res://src/core/score.gd")
var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_deep_board, test_hulk_ways, test_hulk_gates, test_hulk_watch, test_hulk_levers, test_breakout, test_fugitive, test_riot, test_trapped]

func ok(c: bool, what: String):
	t.ok(c, what)

func _in(ty: String, sv: String, patch := {}):
	if g.scenes.in_mode():
		g.scenes.exit({})
	g.S.current = 0
	g.S.worlds[0].warships = []
	var o: Dictionary = g.ground.deep_offer(g.ground.system_here(), 1, ty, false, sv)
	o.merge({"tier": 1, "seed": 4242, "reward": 1000.0, "wi": 0}, true)
	o.merge(patch, true)
	o.erase("dil")
	o.erase("bonus")
	g.ground.st().active = o
	g.ground.board()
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
			room.hurt_enemy(e, 99999.0, room.player.p, true)

## Nobody about, and nobody coming.
func _empty(room):
	for e in room.enemies:
		e.dead = true

## On foot, by the people's own grid: round furniture, gates and bars.
func _there(room, a: Vector2, b: Vector2) -> bool:
	var ta: Vector2i = room.open_tile(a)
	var tb: Vector2i = room.open_tile(b)
	return ta.x >= 0 and tb.x >= 0 and not room.walk_astar.get_id_path(ta, tb).is_empty()

## Stand at it and hold F until it is done.
func _use(room, u: Dictionary) -> bool:
	room.player.p = room.clear_spot(u.p)
	room.player.hp = 9999.0
	room.player.since_hit = 9.0
	_run(room, 0.1)
	if not (room.near is Dictionary and str(room.near.get("kind", "")) == "use" and room.near.u == u):
		print("   near is ", room.near, " wanted ", u.k)
		return false
	room.interact()
	_run(room, float(u.need) + 1.0, func(): return not bool(u.on))
	return true

func _first(room, k: String) -> Dictionary:
	for u in room.uses:
		if str(u.k) == k and room.can_use(u):
			return u
	return {}

# --------------------------------------------------------------- the board

func test_deep_board():
	var legal := {}
	var dark := {}
	for k in range(200):
		for ill in [false, true]:
			var o: Dictionary = g.ground.deep_offer(0, k, "", ill)
			if o.is_empty():
				continue
			(dark if ill else legal)[str(o.sv)] = true
			if bool(o.illegal) != ill or "%" in str(o.desc) or "{" in str(o.desc) or str(o.get("bonus", "")) == "" or float(o.reward) <= 0.0:
				ok(false, "a %s contract is whole: %s" % [str(o.sv), str(o.desc)])
	ok(legal.size() == 6 and dark.size() == 2, "all eight jobs turn up, two of them only in the Back Room (%s, %s)" % [legal.keys(), dark.keys()])
	for ty in g.ground.DEEP_TYPES:
		ok(g.mlog.TYPES.has("foot:" + str(ty)), "the mission record knows %s" % ty)

# --------------------------------------------------------- the prison ship

func test_hulk_ways():
	for s in range(8):
		var room = _in("hulk", ["breakout", "riot", "bounty", "trapped"][s % 4], {"seed": 100 + s * 37})
		var bad: Array = []
		for i in range(room.names.size()):
			var p: Vector2 = room.clear_spot(room._in_place(i))
			if not _there(room, room.hatch, p):
				bad.append(room.names[i])
		if room.riot():
			ok(bad == ["The spine, aft", "Wing A", "Wing D"] or bad.is_empty() or bad.size() <= 3, "seed %d: with the gates down only the stretch between two gates is cut off (%s)" % [s, bad])
			for q in room.gates:
				q.down = false
				room.unblock(q.r)
			bad = range(room.names.size()).filter(func(i): return not _there(room, room.hatch, room.clear_spot(room._in_place(i))))
		ok(bad.is_empty(), "seed %d: every place on the ship can be walked to (%s)" % [s, bad])
		var far: Array = room.uses.filter(func(u): return not u.shut and not _there(room, room.hatch, u.p)).map(func(u): return u.k)
		ok(far.is_empty(), "seed %d: and everything there is to use (%s)" % [s, far])
	var us := Time.get_ticks_usec()
	var room = _in("hulk", "breakout")
	var made := (Time.get_ticks_usec() - us) / 1000.0
	us = Time.get_ticks_usec()
	_run(room, 5.0)
	print("   built in %d ms, %.1f ms a step" % [int(made), (Time.get_ticks_usec() - us) / 100000.0])


func test_hulk_gates():
	var room = _in("hulk", "breakout")
	_empty(room)
	var past: Vector2 = room.at(38.0, 28.5)
	ok(_there(room, room.hatch, past), "the spine is open while nobody knows")
	room.raise_alarm()
	ok(room.gates.all(func(q): return q.down) and not _there(room, room.hatch, past), "the alarm drops the gates")
	ok(_there(room, room.hatch, room.tower_p + Vector2(0, 100)) and _there(room, room.hatch, room.at(113.0, 33.0)), "the pipe run and the guard walk still go round them, all the way to the bridge")
	var u: Dictionary = room.uses.filter(func(x): return x.k == "crank" and int(x.i) == 0)[0]
	ok(_use(room, u) and _there(room, room.hatch, past), "a gate winds back up")
	room.raise_alarm()
	ok(not room.gates[0].down, "and stays up")

func test_hulk_watch():
	var room = _in("hulk", "breakout")
	_empty(room)
	room.t = 10.0
	room.player.p = room.eyes[0].p
	_run(room, 2.5, func(): return room.alarm)
	ok(room.alarm, "standing in the watch post's light raises the alarm")
	room = _in("hulk", "breakout")
	_empty(room)
	ok(_use(room, _first(room, "breaker")) and not room.watching(), "its breakers can be pulled")
	room.t = 10.0
	room.player.p = room.eyes[0].p
	_run(room, 2.5)
	ok(not room.alarm, "and then it sees nothing")

func test_hulk_levers():
	var room = _in("hulk", "breakout")
	_empty(room)
	var pull := func(what): return _use(room, room.uses.filter(func(u): return u.k == "lever" and u.what == what)[0])
	var far: float = room.see_r()
	ok(pull.call("lights") and room.see_r() < far * 0.6 and not room.watching(), "the lights lever leaves everyone half blind")
	var shut: int = room.cells.filter(func(c): return str(c.kind) in ["friend", "danger"]).size()
	ok(pull.call("locks") and room.cells.all(func(c): return c.open) and room.alarm, "the locks lever opens every cell, and everyone knows")
	var out: Array = room.twist.get("rivals", [])
	ok(out.size() == shut and shut >= 8, "their prisoners come out (%d)" % shut)
	ok(out.any(func(e): return e.turned) and out.any(func(e): return not e.turned), "most to fight the guards, some to fight anyone")
	room = _in("hulk", "riot")
	var n: int = room.enemies.filter(func(e): return range(6).any(func(k): return room.in_wing(e.p, k)) and not e.boss).size()
	pull = func(what): return _use(room, room.uses.filter(func(u): return u.k == "lever" and u.what == what)[0])
	for e in room.enemies:
		if e.p.distance_to(room.uses.back().p) < 600.0:
			e.dead = true
	pull.call("air")
	ok(n >= 6 and room.enemies.filter(func(e): return e.get("surrendered", false)).size() >= n - 3, "thin air puts the wings on their knees (%d)" % n)

func test_breakout():
	var room = _in("hulk", "breakout")
	_empty(room)
	var u: Dictionary = room.uses.filter(func(x): return x.k == "cell" and str(room.cells[int(x.i)].kind) == "target")[0]
	room.can_use(u)
	var slow: float = u.need
	ok(_use(room, _first(room, "key")), "the watch post keeps the key")
	room.can_use(u)
	ok(float(u.need) < slow * 0.4, "which is far quicker than a torch")
	ok(_use(room, u) and room.hostages.size() == 1, "the cell opens and they follow you")
	ok(not room.objective.done, "but they aren't out yet")
	_walk_out(room)
	ok(room.objective.done, "at the hatch they are")
	_paid(room, "a breakout")

## You at the hatch, and those behind you find their own way there.
func _walk_out(room):
	room.watch_on = false
	room.player.p = room.clear_spot(room.hatch + Vector2(20, 20))
	var s := _run(room, 60.0, func(): return room.objective.done)
	ok(s < 59.0, "whoever follows you finds the way back (%d s)" % int(s))

func _paid(room, what: String):
	var was: float = g.S.credits
	_empty(room)
	room.player.p = room.exit_p
	_run(room, 0.1)
	ok(room.near is Dictionary and str(room.near.kind) == "exit", "you can leave where you came in")
	room.interact()
	ok(float(g.S.credits) >= was + 900.0 and g.ground.active().is_empty(), "%s pays when you leave" % what)

func test_fugitive():
	var room = _in("hulk", "bounty", {"boss": "Finch Morrow"})
	_empty(room)
	var other: Array = room.uses.filter(func(x): return x.k == "look" and not x.shut and str(room.cells[int(x.i)].kind) != "target")
	ok(other.size() >= 5 and _use(room, other[0]) and room.boss.is_empty() or not room.boss.has("street"), "most cells hold somebody else")
	ok(_use(room, _first(room, "log")) and "log says" in room.objective_text(), "the log says which wing")
	var u: Dictionary = room.uses.filter(func(x): return x.k == "look" and str(room.cells[int(x.i)].kind) == "target")[0]
	ok(_use(room, u) and str(room.boss.name) == "Finch Morrow" and not room.boss.dead, "and there they are, armed")
	room.hurt_enemy(room.boss, 99999.0, room.player.p, true)
	_run(room, 0.2)
	ok(room.objective.done, "down they go")
	_paid(room, "the bounty")

func test_riot():
	var room = _in("hulk", "riot")
	ok(room.gates.all(func(q): return q.down), "in a riot the gates are down already")
	ok(room.enemies.filter(func(e): return e.has("street")).size() >= 8, "rioters wear what they were locked up in")
	room.hurt_enemy(room.boss, 99999.0, room.player.p, true)
	_run(room, 0.2)
	ok(not room.objective.done, "the leader isn't all of it")
	for e in room.enemies:
		if range(6).all(func(k): return not room.in_wing(e.p, k)):
			e.dead = true
		else:
			e.shocked = 999.0
	for u in room.uses:
		if str(u.k) == "mouth" and not room.quiet(int(u.i)):
			ok(_use(room, u) and room.wings[int(u.i)].shut, "a wing can be shut on the rioters in it")
	_run(room, 0.2)
	ok(room.objective.done, "with every wing shut the ship is quiet")
	_paid(room, "the riot")

func test_trapped():
	var room = _in("hulk", "trapped")
	_empty(room)
	for q in room.gates:
		q.down = false
		q.stuck = true
		room.unblock(q.r)
	for u in room.uses:
		if str(u.k) == "cell" and str(room.cells[int(u.i)].kind) == "crew":
			ok(_use(room, u), "a guard is cut out of a cell")
	ok(room.hostages.size() == 3 and not room.objective.done, "three of them follow")
	_walk_out(room)
	_paid(room, "the rescue")
	ok(Score.SITE_MUSIC.hulk == "cold", "the ship has its music")
