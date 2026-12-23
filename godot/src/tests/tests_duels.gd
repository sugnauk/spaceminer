extends RefCounted
## The bosses you have to learn (src/onfoot/duel.gd, duels/): their tables, the
## arena, what plate and weak spots let through, dodging, phases, tries and
## the whole fight. Run as part of the headless suite in tests.gd
## (dev: -- --smoke --group=duels).

const Duel := preload("res://src/onfoot/duel.gd")
const DT := 1.0 / 30.0

var t
var g
var room
var d

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_duel_tables, test_duel_arena, test_duel_start, test_duel_plate, test_duel_dodge, test_duel_moves, test_duel_phases, test_duel_tries, test_duel_win]

func ok(c: bool, what: String):
	t.ok(c, what)

func enter(key: String, sd := 11):
	g.S.unlocked = g.db.planets.size()
	for si in range(g.db.systems.size()):
		g.progress.open_system(si)
	g.ground.st().done = 40
	var m := {}
	for si in g.bosses.homes(key):
		m = g.bosses.make(key, si)
		if not m.is_empty():
			break
	m.seed = sd
	g.S.current = int(m.wi)
	g.ground.st().active = m
	ok(g.ground.board(), "board %s" % m.site)
	room = g.scenes.mode_node
	room.set_process(false)
	d = room.duel

func leave():
	room.leave()
	g.ground.abandon()

func run(s: float, until := Callable()):
	for i in range(int(s / DT)):
		if until.is_valid() and until.call():
			return
		g.time += DT
		room._process(DT)

## Guards gone, you in the room, the scene over.
func begin():
	room.SiteBunker.quiet(room)   # its own door is breached by now
	for e in room.enemies:
		if not d.owns(e):
			e.dead = true
	room.player.p = d.box.get_center() + Vector2(0, d.box.size.y * 0.32)
	run(4.0, func(): return d.ph == "fight")
	d.rest = 99.0

## Play one move with you standing at `off` in front of him.
func play(mv: String, off: float, s := 4.0):
	d.stop()
	d.b.reset()
	d.rest = 99.0
	room.player.p = d.at + Vector2(0, off)
	d.yaw = PI * 0.5
	d.seq = [mv]
	d.ending = ""
	run(s, func(): return d.mv == "" and d.seq.is_empty())

func test_duel_tables():
	for key in Duel.MOVESETS:
		var b = load(Duel.MOVESETS[key]).new(Duel.new({"g": g}))
		var bad: Array = []
		for n in b.MOVES:
			var m: Dictionary = b.MOVES[n]
			for k in m.keys:
				if not b.POSES.has(str(k[1])):
					bad.append("%s pose %s" % [n, k[1]])
			for h in m.hits:
				if float(h.at) < 0.39 or float(h.to) > float(m.t):
					bad.append("%s lands at %.2f" % [n, h.at])
			if not g.audio.streams.has(str(m.cue)):
				bad.append("%s has no sound" % n)
		for o in b.OPENS:
			if not b.POSES.has(str(b.OPENS[o].pose)) or float(b.OPENS[o].t) < 1.0:
				bad.append(o)
		var openers := {}
		for ph in range(3):
			for q in b.SEQS[ph]:
				openers["%d %s" % [ph, q.moves[0]]] = int(openers.get("%d %s" % [ph, q.moves[0]], 0)) + 1
				for n in q.moves:
					if not b.MOVES.has(n):
						bad.append("%s in %s" % [n, q.k])
				if str(q.end) != "" and not b.OPENS.has(str(q.end)):
					bad.append(str(q.end))
			if b.SEQS[ph].size() < 4:
				bad.append("phase %d is short" % ph)
		ok(bad.is_empty(), "%s: every move has its poses, sound and a wind-up you can see %s" % [key, str(bad)])
		ok(openers.values().any(func(n): return n > 1), "%s: the same first blow can lead to more than one thing" % key)
		ok(b.MOVES.size() >= 6 and b.SEQS.size() == 3, "%s: %d moves over three phases" % [key, b.MOVES.size()])

func test_duel_arena():
	for sd in [11, 12, 13, 22, 4242]:
		enter("tinman", sd)
		var r: Rect2i = room.rooms[room.goal_room]
		ok(r.size == Duel.ARENAS.tinman, "seed %d: the smelter is %s tiles" % [sd, str(r.size)])
		ok(d.on() and d.ph == "wait" and not d.gates.is_empty(), "seed %d: he is at work, and there are doors to shut" % sd)
		room.SiteBunker.quiet(room)
		ok(room.path_to(room.exit_p, d.box.get_center()).size() > 1, "seed %d: you can walk in" % sd)
		ok(not room.blocked(d.at, 12.0), "seed %d: he has room to stand" % sd)
		d.step(DT)
		ok(room.enemies.all(func(x): return d.owns(x) or not d.box.has_point(x.p) or not room.blocked(x.p, 7.0)), "seed %d: no guard stands inside his furniture" % sd)
		leave()

func test_duel_start():
	enter("tinman")
	var hp := float(d.e.hp)
	room.hurt_enemy(d.e, 200.0, d.at + Vector2(0, 80), false)
	ok(float(d.e.hp) == hp, "nothing hurts him before the fight")
	var guard: Dictionary = room.spawn_enemy(d.box.get_center(), room.goal_room, "")
	for e in room.enemies:
		if not d.owns(e) and not is_same(e, guard):
			e.dead = true
	room.player.p = d.box.get_center() + Vector2(0, 90)
	d.step(DT)
	ok(d.ph == "wait", "he leaves you to his last guard")
	d.provoked = Duel.PROVOKE - 1
	ok(d.ph == "wait", "a few shots don't change his mind")
	guard.dead = true
	d.step(DT)
	ok(d.shut_in(), "and nobody else comes in")
	ok(d.ph == "intro" and room.solids.has(d.gates[0].r), "then the doors drop")
	var was := float(room.player.hp)
	room.hurt_player(50.0, d.at, true)
	ok(float(room.player.hp) == was, "you can't be hurt while he comes in")
	run(4.0, func(): return d.ph == "fight")
	ok(d.ph == "fight", "and it begins")
	leave()
	enter("tinman")
	room.player.p = d.box.get_center() + Vector2(0, 90)
	room.spawn_enemy(d.box.get_center(), room.goal_room, "")
	d.step(DT)
	for i in range(Duel.PROVOKE):
		room.hurt_enemy(d.e, 20.0, room.player.p, false)
	d.step(DT)
	ok(d.ph == "intro", "keep shooting him and he comes, guards or not")
	leave()

func test_duel_plate():
	enter("tinman")
	begin()
	d.yaw = PI * 0.5
	var front: Vector2 = d.at + Vector2(0, 90)
	var back: Vector2 = d.at - Vector2(0, 60)
	var hit := func(from: Vector2) -> float:
		var was := float(d.e.hp)
		room.hurt_enemy(d.e, 100.0, from, false)
		return was - float(d.e.hp)
	var plate: float = hit.call(front)
	ok(plate < 20.0 and d.glance, "plate stops most of a shot (%.0f of 100)" % plate)
	ok(hit.call(back) > plate * 2.0, "his back is softer")
	d.open_up("vent")
	ok(hit.call(front) >= 149.0, "the open door lets it in")
	ok(hit.call(back) < 50.0, "... from the front only")
	d.open_up("stuck")
	ok(hit.call(back) >= 149.0 and hit.call(front) >= 149.0, "bent over his sledge he is open all round")
	d.edge = 1.0
	ok(hit.call(front) > 190.0, "and more so just after a dodge")
	leave()

func test_duel_dodge():
	enter("tinman")
	begin()
	var full: float = float(room.player.hp) + float(room.player.shield)
	play("swing", 50.0)
	var lost: float = full - float(room.player.hp) - float(room.player.shield)
	ok(lost > 15.0, "stand still and the sledge finds you (%.0f)" % lost)
	room.player.hp = g.personal.max_hp()
	d.stop()
	d.b.reset()
	d.rest = 99.0
	room.player.p = d.at + Vector2(0, 50)
	d.yaw = PI * 0.5
	d.seq = ["swing"]
	run(2.0, func(): return d.mt > 0.42)
	var hp := float(room.player.hp)
	room.player.roll_cd = 0.0
	room.player.stam = 60.0
	room.roll()
	run(0.25)
	ok(float(room.player.hp) == hp and d.dodges == 1 and d.edge > 0.0, "roll through it and it pays")
	room.player.roll = 0.05
	room.player.roll_cd = 0.12
	room.roll()
	ok(d.keep_roll > 0.0, "a roll asked for early is remembered")
	run(0.25)
	ok(float(room.player.roll) > 0.0, "and comes")
	ok(is_equal_approx(Duel.ROLL_CD, 0.45) and Duel.ROLL_CD > room.ROLL_T, "quicker rolls, but never back to back")
	leave()

func test_duel_moves():
	enter("tinman")
	begin()
	var god := func():
		room.player.hp = 9999.0
	for mv in d.b.MOVES:
		god.call()
		var was: float = float(room.player.hp) + float(room.player.shield)
		play(mv, 70.0 if mv != "charge" else 120.0, 6.0)
		ok(d.mv == "", "%s ends" % mv)
		if mv != "slag":
			ok(float(room.player.hp) + float(room.player.shield) < was - 8.0, "%s hurts whoever stands there" % mv)
		else:
			run(1.0)
			ok(not d.b.pools.is_empty(), "slag burns where it fell")
	# a pillar in the way of a charge
	d.b.reset()
	d.stop()
	var pl: Dictionary = d.b.pillars[0]
	d.at = pl.p + Vector2(110, 0)
	room.player.p = pl.p - Vector2(40, 0)
	d.yaw = PI
	d.rest = 99.0
	d.seq = ["charge"]
	run(4.0, func(): return not d.opened.is_empty())
	ok(not pl.up and str(d.opened.get("k", "")) == "stun" and not room.solids.has(pl.r), "he runs into a pillar: it falls, he reels")
	# the roar cut short
	d.b.reset()
	d.stop()
	d.rest = 99.0
	room.player.p = d.at + Vector2(0, 90)
	d.seq = ["roar"]
	run(3.0, func(): return d.mt > 1.0)
	d.yaw = PI * 0.5
	for i in range(6):
		room.hurt_enemy(d.e, 60.0, room.player.p, false)
	ok(str(d.opened.get("k", "")) == "down", "enough into the open door ends the roar")
	leave()

func test_duel_phases():
	enter("tinman")
	begin()
	d.open_up("stuck")
	var n := 0
	while d.ph == "fight" and n < 80:
		room.hurt_enemy(d.e, 100.0, room.player.p, false)
		n += 1
	ok(d.ph == "turn" and d.phase == 1 and is_equal_approx(float(d.e.hp), float(d.e.max_hp) * 0.66), "one phase never runs into the next")
	ok(d.b.pools.size() > 0, "the channels run over")
	var hp := float(d.e.hp)
	room.hurt_enemy(d.e, 500.0, room.player.p, true)
	ok(float(d.e.hp) == hp, "he can't be hurt while he turns")
	run(4.0, func(): return d.ph == "fight")
	room.player.hp = 9999.0
	var kinds := {}
	run(40.0, func():
		room.player.hp = 9999.0
		if d.mv != "":
			kinds[d.mv] = true
		return kinds.size() >= 5)
	ok(kinds.size() >= 5, "lit, he uses more of what he has: %s" % str(kinds.keys()))
	leave()

func test_duel_tries():
	enter("tinman")
	begin()
	d.phase = 1
	d.e.hp = 10.0
	g.personal.st().medpens = 0
	for k in range(Duel.TRIES - 1):
		room.hurt_player(9999.0, d.at, true)
		ok(not room.dead and d.ph == "fell", "try %d is lost, not the job" % (k + 1))
		run(5.0, func(): return d.ph == "fight")
		ok(d.ph == "fight" and d.phase == 0 and float(d.e.hp) == float(d.e.max_hp), "he starts whole again")
		ok(float(room.player.hp) == g.personal.max_hp() and room.player.p.distance_to(d.door) < 60.0 and int(g.personal.st().medpens) >= 2, "and so do you, at the door")
	ok(d.tries == 1, "one left")
	room.hurt_player(9999.0, d.at, true)
	ok(room.dead, "the last one counts")
	leave()

func test_duel_win():
	enter("tinman", 12)
	begin()
	for k in range(3):
		d.open_up("stuck")
		var n := 0
		while d.ph == "fight" and not d.e.dead and n < 80:
			room.hurt_enemy(d.e, 100.0, room.player.p, false)
			n += 1
		if not d.e.dead:
			run(4.0, func(): return d.ph == "fight")
	ok(d.e.dead and d.ph == "won" and not room.solids.has(d.gates[0].r), "he falls and the doors open")
	run(3.0)
	ok(bool(room.objective.done), "and the contract is done")
	leave()
