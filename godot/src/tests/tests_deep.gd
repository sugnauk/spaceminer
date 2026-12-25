extends RefCounted
## The prison ship, the refinery and the Vharr nest (stations/deep_site.gd,
## prison_ship.gd, refinery.gd, vharr_nest.gd): the boards, that every room can be walked to on many seeds,
## what is only there (cells, gates, the watch post, valves, tanks, the
## crucible, the nest's doors, eggs, sleepers and vats), and each job from boarding to its pay.

const Score := preload("res://src/core/score.gd")
var t
var g
var map := 0                     # which of each place's two maps _in() enters

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_deep_board, test_hulk_ways, test_hulk_gates, test_hulk_watch, test_hulk_levers, test_breakout, test_fugitive, test_riot, test_trapped,
		test_refinery_ways, test_channels, test_steam_tanks, test_crucible, test_meltdown, test_raiders, test_engineers, test_sabotage,
		test_nest_ways, test_nest_doors, test_nest_noise, test_nest_sleepers, test_nest_acid, test_nest_vats, test_nest_heart, test_nest_crew, test_nest_map, test_nest_egg, test_crates,
		test_two_maps, test_wheel, test_wheel_jobs, test_falls, test_falls_jobs, test_shell, test_shell_jobs]

func ok(c: bool, what: String):
	t.ok(c, what)

func _in(ty: String, sv: String, patch := {}):
	if g.scenes.in_mode():
		g.scenes.exit({})
	g.S.current = 0
	g.S.worlds[0].warships = []
	var o: Dictionary = g.ground.deep_offer(g.ground.system_here(), 1, ty, false, sv)
	o.merge({"tier": 1, "seed": 4242, "reward": 1000.0, "wi": 0, "map": map}, true)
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
	ok(legal.size() == 9 and dark.size() == 3, "all twelve jobs turn up, three of them only in the Back Room (%s, %s)" % [legal.keys(), dark.keys()])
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
			ok(bad == ["The spine, aft", "Wing A", "Wing D"] or bad.is_empty() or bad.size() <= (3 if map == 0 else 5), "seed %d: with the gates down only the stretch between two gates is cut off (%s)" % [s, bad])
			for q in room.gates:
				q.down = false
				room.unblock(q.r)
			bad = range(room.names.size()).filter(func(i): return not _there(room, room.hatch, room.clear_spot(room._in_place(i))))
		ok(bad.is_empty(), "seed %d: every place on the ship can be walked to (%s)" % [s, bad])
		var far: Array = room.uses.filter(func(u): return not u.shut and not _there(room, room.hatch, u.p)).map(func(u): return u.k)
		ok(far.is_empty(), "seed %d: and everything there is to use (%s)" % [s, far])
		var tight: Array = room.uses.filter(func(u): return not u.shut and room.blocked(u.p, 7.0)).map(func(u): return [u.k, u.p / room.T])
		ok(tight.is_empty(), "seed %d: with room to stand at each (%s)" % [s, tight])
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

func test_hulk_levers(wings := 6):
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
	var n: int = room.enemies.filter(func(e): return range(wings).any(func(k): return room.in_wing(e.p, k)) and not e.boss).size()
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
	if "watch_on" in room:
		room.watch_on = false
	room.player.p = room.clear_spot(room.hatch + Vector2(20, 20))
	var s := _run(room, 90.0, func(): return room.objective.done)      # (the second nest winds a long way round)
	ok(s < 89.0, "whoever follows you finds the way back (%d s)" % int(s))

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

func test_riot(wings := 6):
	var room = _in("hulk", "riot")
	ok(room.gates.all(func(q): return q.down), "in a riot the gates are down already")
	ok(room.enemies.filter(func(e): return e.has("street")).size() >= 8, "rioters wear what they were locked up in")
	room.hurt_enemy(room.boss, 99999.0, room.player.p, true)
	_run(room, 0.2)
	ok(not room.objective.done, "the leader isn't all of it")
	for e in room.enemies:
		if range(wings).all(func(k): return not room.in_wing(e.p, k)):
			e.dead = true
		else:
			e.shocked = 999.0
	for u in room.uses:
		if str(u.k) == "mouth" and not room.quiet(int(u.i)):
			ok(_use(room, u) and room.wings[int(u.i)].shut, "a wing can be shut on the rioters in it")
			ok(not room.in_wing(room.player.p, int(u.i)), "with you outside it")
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

# ------------------------------------------------------------ the refinery

const FAR := ["The fuel yard", "The valve house", "The far tanks", "The control room"]

func test_refinery_ways():
	for s in range(8):
		var room = _in("refinery", ["raiders", "engineers", "meltdown", "sabotage"][s % 4], {"seed": 300 + s * 41 + s / 4})
		var cut: Array = range(room.names.size()).filter(func(i): return not _there(room, room.hatch, room.clear_spot(room._in_place(i)))).map(func(i): return room.names[i])
		ok(cut == (["The valve house", "The control room"] if map == 1 else ["The valve house", "The far tanks", "The control room"]), "seed %d: without a valve you get everywhere but past a few channels (%s)" % [s, cut])
		var pens := 0
		for ch in room.chans:
			for q in ch.tiles:
				for d in [Vector2i(1, 0), Vector2i(-1, 0)]:
					var p: Vector2 = (Vector2(q + d) + Vector2(0.5, 0.5)) * room.T
					if room.floor_at(p) and room.gr.model(q.x + d.x, q.y + d.y) == "grate" and room.open_tile(p).x >= 0:
						if not room.uses.any(func(u): return u.k == "valve" and room.chans[int(u.i)] == ch and _there(room, p, u.p)):
							pens += 1
		ok(pens <= 2, "seed %d: from anywhere beside a channel, but for a corner, you can get to its valve (%d)" % [s, pens])
		for i in range(4):
			room.cool(i, 60.0)
		cut = range(room.names.size()).filter(func(i): return not _there(room, room.hatch, room.clear_spot(room._in_place(i))))
		var far: Array = room.uses.filter(func(u): return not _there(room, room.hatch, u.p)).map(func(u): return u.k)
		ok(cut.is_empty() and far.is_empty(), "seed %d: with them all cool, everywhere, and to all there is to use (%s, %s)" % [s, cut, far])
		var tight: Array = room.uses.filter(func(u): return room.blocked(u.p, 7.0)).map(func(u): return [u.k, u.p / room.T])
		ok(tight.is_empty(), "seed %d: with room to stand at each (%s)" % [s, tight])
		ok(room.tanks.size() >= 9 and room.pumps.size() == 3 and room.chans.all(func(ch): return ch.tiles.size() > 40), "seed %d: tanks, pumps and channels are all there (%d tanks)" % [s, room.tanks.size()])
	# the edge of an island is ragged: never under where you work the controls
	for s in range(8):
		var room = _in("refinery", ["meltdown", "sabotage"][s / 2 % 2], {"seed": [16919, 48595, 56514, 72352, 119866, 191137, 230732, 88190][s]})
		for i in range(4):
			room.cool(i, 60.0)
		ok(room.uses.all(func(u): return not room.blocked(u.p, 7.0) and _there(room, room.hatch, u.p)), "ragged edge %d: the controls can be worked" % s)
	var us := Time.get_ticks_usec()
	var room = _in("refinery", "raiders")
	var made := (Time.get_ticks_usec() - us) / 1000.0
	us = Time.get_ticks_usec()
	_run(room, 5.0)
	print("   built in %d ms, %.1f ms a step" % [int(made), (Time.get_ticks_usec() - us) / 100000.0])

func test_channels():
	var room = _in("refinery", "raiders")
	_empty(room)
	var ch: Dictionary = room.chans[0]
	var mid: Vector2 = (Vector2(ch.tiles[ch.tiles.size() / 2]) + Vector2(0.5, 0.5)) * room.T
	ok(not room.floor_at(mid), "nobody walks on the melt")
	var u: Dictionary = room.uses.filter(func(x): return x.k == "valve" and int(x.i) == 0)[0]
	ok(_use(room, u) and room.floor_at(mid), "its valve puts a skin on it")
	for c in room.chans:
		for q in c.tiles:
			var b: Vector2 = room.bank(c, (Vector2(q) + Vector2(0.5, 0.5)) * room.T)
			if room.blocked(b, 6.0) or not room.uses.any(func(x): return x.k == "valve" and _there(room, b, x.p)):
				ok(false, "whoever it throws off lands with a way to a valve (%s)" % q)
	room.player.p = mid
	room.player.hp = 100.0
	room.player.shield = 0.0
	_run(room, 40.0, func(): return not room.floor_at(mid))
	ok(not room.floor_at(mid) and float(room.player.hp) < 95.0 and float(room.player.hp) > 40.0 and room.floor_at(room.player.p), "it melts again, burns you and leaves you on the bank (%d)" % int(room.player.hp))

func test_steam_tanks():
	var room = _in("refinery", "raiders")
	_empty(room)
	var e: Dictionary = room.spawn_enemy(room.steams[1].vents[0], 6, "")
	var hp: float = e.hp
	ok(_use(room, _first(room, "steam")), "a steam wheel turns")
	room.blow(1)
	_run(room, 1.0)
	ok(float(e.hp) < hp and float(e.stagger) > 0.0, "steam burns whoever is over a vent")
	var q: Vector2 = room.steams[1].vents[0]
	ok(room.smoked(q + Vector2(-90, 0), q + Vector2(90, 0)), "and nobody sees through it")
	var tk: Dictionary = room.tanks[0]
	for x in room.tanks:
		x.p = x.p
	e = room.spawn_enemy(room.clear_spot(tk.p + Vector2(40, 0)), 4, "")
	hp = e.hp
	room.player.p = room.clear_spot(tk.p + Vector2(0, 160))
	room.bullets.append({"p": tk.p + Vector2(0, 30), "v": Vector2(0, -900), "dmg": 1.0, "player": true, "life": 1.0, "col": Color.WHITE})
	_run(room, 1.0)
	ok(tk.gone and (float(e.hp) < hp or e.dead), "a red tank goes up when you hit it")
	ok(not room.covers.has(tk.r), "and is out of the way")

func test_crucible():
	var room = _in("refinery", "raiders")
	_empty(room)
	room.player.p = room.clear_spot(room.pot.p + Vector2(0, 150))
	room.player.hp = 9999.0
	_run(room, 30.0, func():
		room.player.hp = 9999.0
		return room.pot.st == "warn")
	ok(room.pot.st == "warn" and absf(angle_difference(float(room.pot.to), PI * 0.5)) < 0.4, "the crucible turns to where you are and gives you a warning")
	var e: Dictionary = room.spawn_enemy(room.player.p + Vector2(0, 20), 6, "")
	var hp: float = e.hp
	room.player.p = room.clear_spot(room.pot.p + Vector2(0, -160))
	room.player.hp = 100.0
	_run(room, 6.0, func():
		e.p = room.pot.p + Vector2(0, 170)
		return room.pot.st == "back")
	ok(e.dead or float(e.hp) < hp, "it burns whoever is still there")
	ok(float(room.player.hp) >= 99.0, "and not you, on the other side")
	room = _in("refinery", "raiders")
	_empty(room)
	var pull := func(what): return _use(room, room.uses.filter(func(u): return u.k == "lever" and u.what == what)[0])
	ok(pull.call("cool") and room.chans.all(func(ch): return float(ch.cool) > 50.0), "the control room cools every channel at once")
	ok(pull.call("steam") and room.steams.all(func(s): return float(s.t) > 0.0), "or opens all the steam")
	ok(pull.call("pot") and room.pot.st == "warn", "or tips the crucible")
	room.player.p = room.clear_spot(room.pot.p + Vector2(0, 150))
	_run(room, 45.0, func():
		room.player.hp = 9999.0
		return room.pot.get("off", false))
	ok(room.pot.get("off", false), "for the last time")

func test_meltdown():
	var room = _in("refinery", "meltdown")
	_empty(room)
	ok(room.clock > 300.0 and not room.clock_text().is_empty(), "the clock is running")
	for i in range(4):
		ok(_use(room, room.uses.filter(func(u): return u.k == "valve" and int(u.i) == i)[0]) and room.chans[i].done, "valve %d opens" % (i + 1))
	ok(not room.objective.done and _use(room, _first(room, "dump")) and room.objective.done, "and the heat is dumped in the control room")
	_paid(room, "stopping the meltdown")
	room = _in("refinery", "meltdown")
	_empty(room)
	room.clock = 0.2
	_run(room, 0.5)
	ok(room.objective.get("failed", false), "too slow, and the melt is lost")
	g.scenes.exit({})
	g.ground.st().active = {}

func test_raiders():
	var room = _in("refinery", "raiders")
	room.hurt_enemy(room.boss, 99999.0, room.player.p, true)
	_run(room, 0.2)
	ok(not room.objective.done, "the leader alone doesn't break them")
	for e in room.enemies:
		if room.down_n() < room.half_n():
			room.hurt_enemy(e, 99999.0, room.player.p, true)
	_run(room, 0.2)
	ok(room.objective.done and room.enemies.all(func(e): return e.dead or e.get("surrendered", false)), "with half of them down the rest give up")
	_paid(room, "clearing the raiders out")

func test_engineers():
	for s in [4242, 77]:
		var room = _in("refinery", "engineers", {"seed": s})
		_empty(room)
		var l: Array = room.uses.filter(func(u): return u.k == "free")
		ok(l.size() == 4, "four engineers are cut off")
		for u in l:
			ok(_use(room, u), "%s gets up" % str(u.name))
		for i in range(4):
			room.cool(i, 200.0)
		_walk_out(room)
		if s == 77:
			_paid(room, "bringing them home")

func test_sabotage():
	var room = _in("refinery", "sabotage")
	_empty(room)
	for u in room.uses.filter(func(x): return x.k in ["pump", "desk"]):
		ok(_use(room, u), "a charge is set")
	room.player.p = room.clear_spot(room.at(50.0, 47.5) if map == 0 else room.at(24.0, 81.0))
	_run(room, 9.0, func(): return room.clock > 0.0)
	ok(room.clock > 0.0 and room.pumps.all(func(q): return q.gone) and room.alarm, "they all go, and the clock starts")
	ok(_there(room, room.sp("desk") + Vector2(0, 60), room.hatch) and room.chans.all(func(ch): return ch.set), "everything sets solid, so the way back is straight")
	room.player.p = room.clear_spot(room.hatch)
	_run(room, 0.2)
	ok(room.objective.done, "back at the landing arm it's done")
	_paid(room, "the sabotage")
	ok(Score.SITE_MUSIC.refinery == "pressure", "the refinery has its music")

# --------------------------------------------------------- the Vharr nest

func _uses(room, k: String) -> Array:
	return room.uses.filter(func(u): return str(u.k) == k)

func test_nest_ways():
	for s in range(8):
		var room = _in("nest", ["heart", "crew", "map", "egg"][s % 4], {"seed": 100 + s * 37})
		var bad: Array = range(room.halls.size()).filter(func(i): return not _there(room, room.hatch, room.clear_spot(room.mid(i))))
		ok(bad.is_empty(), "seed %d: every chamber can be walked to (%s)" % [s, bad])
		var far: Array = room.uses.filter(func(u): return not u.shut and not _there(room, room.hatch, u.p)).map(func(u): return u.k)
		ok(far.is_empty(), "seed %d: and everything there is to use (%s)" % [s, far])
		var tight: Array = room.uses.filter(func(u): return not u.shut and room.blocked(u.p, 7.0)).map(func(u): return [u.k, u.p / room.T])
		ok(tight.is_empty(), "seed %d: with room to stand at each (%s)" % [s, tight])
		var lost: Array = (room.crates + room.cargo).filter(func(c): return not room.floor_at(c.p))
		ok(lost.is_empty(), "seed %d: nothing to pick up is inside a wall (%s)" % [s, lost.map(func(c): return c.p / room.T)])
		ok(room.enemies.all(func(e): return e.has("heart") or not room.blocked(e.p, 5.0)), "seed %d: and nobody stands in one" % s)
	var us := Time.get_ticks_usec()
	var room = _in("nest", "heart")
	var made := (Time.get_ticks_usec() - us) / 1000.0
	us = Time.get_ticks_usec()
	_run(room, 5.0)
	print("   built in %d ms, %.1f ms a step" % [int(made), (Time.get_ticks_usec() - us) / 100000.0])

func test_nest_doors():
	var room = _in("nest", "heart")
	_empty(room)
	ok(room.doors.size() >= 4, "muscle closes the tunnels (%d doors)" % room.doors.size())
	var d: Dictionary = room.doors[1]
	var shut := 0
	var open := 0
	for i in range(240):
		_run(room, 0.05)
		if room.blocked(d.p, 7.0):
			shut += 1
		else:
			open += 1
	ok(shut > 40 and open > 40, "they open and close on the beat (%d open, %d shut)" % [open, shut])
	_run(room, 12.0, func(): return float(d.k) >= 0.9)
	ok(not room.los(d.p - d.n * 40.0, d.p + d.n * 40.0), "nobody sees through a shut one")
	ok(_use(room, _uses(room, "burn").filter(func(u): return int(u.i) == 1)[0]) and d.burnt, "a cutting torch burns one open")
	var kept := true
	for i in range(140):
		_run(room, 0.05)
		kept = kept and not room.blocked(d.p, 7.0)
	ok(kept, "and it stays open")

func test_nest_noise():
	var room = _in("nest", "map")
	_empty(room)
	var c: Dictionary = room.clutches[0]
	var stand := func():
		room.player.p = room.clear_spot(c.p + Vector2(0, 60))
		room.aim = Vector2(0, 1)
	stand.call()
	for i in range(100):
		room.noise(room.player.p, room.hear_r() * 0.35)
		_run(room, 0.05)
		if str(c.st) != "":
			break
	var quiet: bool = str(c.st) == ""
	var stirred: float = c.stir
	_run(room, 20.0)
	ok(float(c.stir) < stirred or stirred == 0.0, "left alone a clutch settles")
	var n: int = room.young()
	for i in range(200):
		room.noise(room.player.p, room.hear_r())
		_run(room, 0.05)
		if str(c.st) != "":
			break
	ok(str(c.st) == "open" and room.young() > n, "loud shots hatch a clutch (silenced: %s after 5 s)" % ("still shut" if quiet else "hatched"))
	ok(quiet, "five seconds of silenced fire next to one doesn't")
	room = _in("nest", "map")
	_empty(room)
	ok(_use(room, _uses(room, "slit")[2]) and str(room.clutches[2].st) == "cut" and room.young() == 0, "slit by hand, nothing comes out")
	room.explode(room.clutches[3].p, true)
	ok(str(room.clutches[3].st) == "cut", "a grenade on a clutch ends it")

func test_nest_sleepers():
	var room = _in("nest", "map")
	var l: Array = room.sleepers()
	ok(l.size() >= 3, "%d of them sleep in the resting hall" % l.size())
	for e in room.enemies:
		if not e in l:
			e.dead = true
	var e: Dictionary = l[0]
	room.player.p = room.clear_spot(e.p + Vector2(0, 90))
	_run(room, 6.0)
	ok(e.get("asleep", false) and not room.alarm, "standing still among them wakes nobody")
	room.alert_near(e.p + Vector2(0, 20), 200.0)
	_run(room, 0.2)
	ok(not e.get("asleep", false) and str(e.state) == "fight", "a shot beside one does")
	_run(room, 4.0)
	ok(room.sleepers().size() < l.size() - 1, "and it wakes the ones next to it")
	room = _in("nest", "map")
	room.raise_alarm()
	_run(room, 8.0)
	ok(room.sleepers().is_empty(), "the alarm wakes them all")

func test_nest_acid():
	var room = _in("nest", "crew")
	_empty(room)
	var mid: Vector2 = room.at(room.pool_c.x, room.pool_c.y)
	ok(room.in_acid(mid) and not room.in_acid(room.in_room_at(4, 0.0, 6.2)), "the pool has an edge")
	room.player.p = mid
	room.player.hp = 100.0
	_run(room, 1.0)
	ok(float(room.player.hp) < 100.0 and not room.dead, "it burns you, but not at once")
	room.player.hp = 9999.0
	var e: Dictionary = room.spawn_enemy(mid + Vector2(0, 150), 4, "")
	var hp: float = e.hp
	ok(not room.in_acid(e.p) and _use(room, _first(room, "gland")), "its gland can be pricked")
	room.player.p = room.hatch
	_run(room, 5.0, func():
		e.p = mid + Vector2(0, 125)
		return e.dead or float(e.hp) < hp * 0.8)
	ok(e.dead or float(e.hp) < hp * 0.8, "and the acid comes out over whoever is near")

func test_nest_vats():
	var room = _in("nest", "map")
	_empty(room)
	for u in _uses(room, "vat"):
		ok(_use(room, u), "a vat drains")
	room.raise_alarm()
	_run(room, 60.0)
	ok(room.enemies.filter(func(e): return not e.dead).is_empty(), "with the vats drained nobody answers the alarm")
	room = _in("nest", "crew")
	_empty(room)
	room.raise_alarm()
	_run(room, 60.0, func():
		room.player.hp = 9999.0
		return room.enemies.any(func(e): return not e.dead))
	ok(room.enemies.any(func(e): return not e.dead), "with them live, something does")

func test_nest_heart():
	var room = _in("nest", "heart")
	_empty(room)
	room.heart.dead = false
	room.player.p = room.clear_spot(room.heart_p + Vector2(0, 110))
	room.player.hp = 9999.0
	_run(room, 12.0, func(): return room.plates() < 0.05)
	var hp: float = room.heart.hp
	room.hurt_enemy(room.heart, 20.0, room.player.p)
	var shut: float = hp - float(room.heart.hp)
	_run(room, 12.0, func(): return room.plates() > 0.9)
	hp = room.heart.hp
	room.hurt_enemy(room.heart, 20.0, room.player.p)
	ok(hp - float(room.heart.hp) > shut * 3.0, "its plates turn most of a shot, until they open (%.0f, %.0f)" % [shut, hp - float(room.heart.hp)])
	for u in _uses(room, "artery"):
		ok(_use(room, u), "an artery is cut")
	ok(room.plates() == 1.0 and _use(room, _first(room, "finish")) and room.stopped and room.objective.done, "with all three cut it can be finished by hand")
	ok(str(room.TOLD.heart[0]) in g.comms.said and g.codex.nest_done("heart") == 1, "the Voice says something about the heart you stopped, and something else next time")
	g.codex.scan()
	ok(g.codex.is_unlocked("lore_scent"), "and a job in a nest teaches you how they give orders")
	ok(not room.leaving and room.dying >= 0.0 and "Get out" in room.objective_text(), "then the nest starts to die")
	_run(room, 1.0)
	ok(room.doors.all(func(d): return not room.blocked(d.p, 7.0)), "its doors hang open")
	ok(_there(room, room.heart_p + Vector2(0, 110), room.hatch), "so the way out is clear")
	room.player.p = room.clear_spot(room.heart_p + Vector2(0, 110))
	_run(room, 40.0, func():
		room.player.hp = 9999.0
		return false)
	ok(room.dark_n > 4 and not room._lit(room.heart_p), "the dark spreads from the heart")
	room.player.hp = 9999.0
	_paid(room, "killing the heart")
	ok(Score.SITE_MUSIC.nest == "cold", "the nest keeps the lonely sound")

func test_nest_crew():
	for s in [4242, 77]:
		var room = _in("nest", "crew", {"seed": s})
		_empty(room)
		var l: Array = _uses(room, "free")
		ok(l.size() == 3 and l[0].name != l[1].name and l[1].name != l[2].name and l[0].name != l[2].name, "three people in resin, each with a name")
		for u in l:
			ok(_use(room, u), "%s is cut out" % str(u.name))
		_walk_out(room)
		if s == 77:
			_paid(room, "bringing the crew out")

func test_nest_map():
	var room = _in("nest", "map")
	_empty(room)
	var pay: float = room.mission.reward
	room.drops.append({"p": _uses(room, "sensor")[0].p, "items": [{"k": "tags", "n": 1}], "kind": "body", "name": "Vharr"})
	for u in _uses(room, "sensor"):
		ok(_use(room, u), "a sensor is set in %s" % str(u.place).to_lower())
	_run(room, 60.0, func(): return room.objective.done)
	ok(room.objective.done and float(room.mission.reward) == pay, "all five read, and full pay while it sleeps")
	_paid(room, "the map")
	room = _in("nest", "map")
	_empty(room)
	room.raise_alarm()
	ok(float(room.mission.reward) < pay * 0.7 and float(room.mission.reward) > pay * 0.5, "wake it and they pay less")
	pay = room.mission.reward
	room.alarm = false
	room.raise_alarm()
	ok(float(room.mission.reward) == pay, "but only once")

func test_nest_egg():
	var room = _in("nest", "egg")
	_empty(room)
	var l: Array = _uses(room, "royal")
	ok(l.size() == 3 and _use(room, l[0]) and not room.carry.is_empty(), "a royal egg comes loose")
	ok(not room.want_sprint(Vector2.UP) and room.pace_mult() < 1.0, "it's heavy, and you can't run with it")
	for i in range(600):
		room.noise(room.player.p, room.hear_r())
		_run(room, 0.05)
		if room.carry.is_empty():
			break
	ok(room.carry.is_empty() and room.young() >= 0 and not room.objective.get("failed", false), "noise hatches it on your back, but there are two more")
	_empty(room)
	ok(_use(room, l[1]), "the next one")
	room.player.p = room.clear_spot(room.hatch + Vector2(0, 30))
	_run(room, 0.2)
	ok(room.objective.done, "at the hole you cut it's yours")
	_paid(room, "the egg")
	room = _in("nest", "egg")
	_empty(room)
	for i in range(3):
		_use(room, _uses(room, "royal")[i])
		room._egg_lost()
		_empty(room)
	ok(room.objective.get("failed", false), "lose all three and there is nothing to sell")
	g.scenes.exit({})
	g.ground.st().active = {}

func test_crates():
	for w in [["hulk", "riot"], ["refinery", "raiders"], ["nest", "heart"]]:
		var room = _in(w[0], w[1])
		var held: Array = room.crates.map(func(c): return room.crate_loot(c))
		ok(held.size() >= 2 and held.all(func(its): return its.size() >= 2 and str(its[0].k) == "cr"),
			"%s: its crates hold what crates everywhere hold (%d crates)" % [w[0], held.size()])

# -------------------------------------------------------- the second maps

func _on_second(l: Array):
	map = 1
	for f in l:
		f.call()
	map = 0

func test_two_maps():
	var n := {}
	for k in range(200):
		var o: Dictionary = g.ground.deep_offer(0, k, ["hulk", "refinery", "nest"][k % 3])
		n["%s%d" % [o.type, o.map]] = int(n.get("%s%d" % [o.type, o.map], 0)) + 1
		if not (preload("res://src/art/voxel.gd").new(null).has_sprite(g.ground.deep_model(o)) if k < 12 else true):
			ok(false, "%s has a look from space" % o.type)
	ok(n.size() == 6 and n.values().all(func(x): return x > 15), "contracts share out both maps of each place (%s)" % n)
	var room = _in("hulk", "breakout")
	ok(room.wings.size() == 6, "a contract from before there were two keeps the first")
	g.scenes.exit({})
	g.ground.st().active = {}

func test_wheel():
	_on_second([test_hulk_ways, test_hulk_watch])
	map = 1
	var room = _in("hulk", "breakout")
	_empty(room)
	ok(room.wings.size() == 4 and room.cells.size() == 24, "four wings of six cells round the well")
	var post: Vector2 = room.tower_p + Vector2(0, 100)
	ok(room.los(room.wings[0].path[4], post), "nothing but air between a wing and the watch post")
	ok(not room.floor_at(room.at(50.0, 25.0)), "and nobody walks on it")
	room.raise_alarm()
	ok(room.gates.all(func(q): return q.down), "the alarm drops the gates")
	ok(_there(room, room.hatch, post) and _there(room, room.hatch, room.from), "round by the wings and the catwalks you still get to the post and the bridge")
	map = 0

func test_wheel_jobs():
	_on_second([test_hulk_levers.bind(4), test_breakout, test_fugitive, test_riot.bind(4), test_trapped])

func test_falls():
	_on_second([test_refinery_ways, test_channels, test_steam_tanks, test_crucible])

func test_falls_jobs():
	_on_second([test_meltdown, test_raiders, test_engineers, test_sabotage])

func test_shell():
	_on_second([test_nest_ways, test_nest_doors, test_nest_noise, test_nest_sleepers, test_nest_acid, test_nest_vats])

func test_shell_jobs():
	_on_second([test_nest_heart, test_nest_crew, test_nest_map, test_nest_egg, test_crates])
