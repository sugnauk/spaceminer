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
	return [test_duel_tables, test_duel_arena, test_duel_start, test_duel_plate, test_duel_dodge, test_duel_moves, test_duel_phases, test_duel_tries, test_duel_win,
		test_duel_ivy, test_duel_dax, test_duel_keeper,
		test_duel_vale, test_duel_greenwing, test_duel_marshal, test_duel_king,
		test_duel_malo, test_duel_vesna, test_duel_thorn, test_duel_warden]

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
	ok(g.sites.enter(str(m.site_key)) if m.has("site_key") else g.ground.board(), "board %s" % m.site)
	room = g.scenes.mode_node
	room.set_process(false)
	d = room.duel

func leave():
	room.leave()
	if g.scenes.in_mode():
		g.scenes.exit()
	g.landing.st().site = ""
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
		ok(_walkable(room.exit_p, d.box.get_center()), "seed %d: you can walk in" % sd)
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

# ---------------------------------------------------- the ones built on fighter.gd

## Every move ends and costs whoever stands there; a full fight can be won.
func _all_moves(key: String, far: Dictionary, near := 70.0):
	for mv in d.b.MOVES:
		room.player.hp = 9999.0
		d.phase = 2
		d.b.reset()
		for bl in d.b.blocks:
			d.b.smash(bl)
		d.at = d.box.get_center() - Vector2(0, 50)
		var was: float = float(room.player.hp) + float(room.player.shield)
		d.stop()
		d.rest = 99.0
		room.player.p = d.at + Vector2(0, float(far.get(mv, near)))
		d.yaw = PI * 0.5
		d.seq = [mv]
		d.ending = ""
		run(8.0, func(): return d.mv == "" and d.seq.is_empty())
		ok(d.mv == "", "%s: %s ends" % [key, mv])
		run(2.5, func(): return float(room.player.hp) + float(room.player.shield) < was - 8.0)
		ok(float(room.player.hp) + float(room.player.shield) < was - 8.0, "%s: %s hurts whoever stands there" % [key, mv])
	d.b.reset()

## Can you get from a to b on foot? Outdoors nobody has a map of tiles: walk it.
func _walkable(a: Vector2, b: Vector2) -> bool:
	if room.astar != null:
		return room.path_to(a, b).size() > 1
	var seen := {}
	var next: Array = [a]
	while not next.is_empty():
		var p: Vector2 = next.pop_front()
		if p.distance_to(b) < 24.0:
			return true
		for k in range(4):
			var q: Vector2 = p + Vector2.from_angle(PI * 0.5 * k) * 16.0
			var at := Vector2i((q / 16.0).round())
			if not seen.has(at) and room.move(p, q - p, 7.0).distance_to(q) < 3.0:
				seen[at] = true
				next.append(q)
	return false

func _ground(key: String):
	for sd in [11, 22]:
		enter(key, sd)
		ok(Vector2i(d.box.size / room.T) == Duel.ARENAS[key] and d.on() and d.ph == "wait" and not d.gates.is_empty(), "%s, seed %d: the arena, with doors to shut" % [key, sd])
		room.SitePower.restore(room, true)      # a dead station: its breaker first
		room.SiteStealth.quiet(room)            # a facility: its keycard first
		ok(_walkable(room.exit_p, d.box.get_center()), "%s, seed %d: you can walk in" % [key, sd])
		ok(not room.blocked(d.at, 10.0) and d.b.blocks.size() >= 3, "%s, seed %d: room to stand, and things to stand behind" % [key, sd])
		ok(room.power.is_empty() or not room.power.vac.keys().any(func(q): return d.box.has_point((Vector2(q) + Vector2(0.5, 0.5)) * room.T)), "%s, seed %d: and air to breathe" % [key, sd])
		if sd != 22:
			leave()

func _win(key: String):
	for k in range(3):
		d.open_up(str(d.b.CRACKED))
		var n := 0
		while d.ph == "fight" and not d.e.dead and n < 120:
			room.hurt_enemy(d.e, 100.0, room.player.p, false)
			n += 1
		if not d.e.dead:
			ok(d.ph == "turn" and d.phase == k + 1, "%s: phase %d" % [key, k + 2])
			run(4.0, func(): return d.ph == "fight")
	run(4.0)
	ok(d.e.dead and d.ph == "won" and bool(room.objective.done) and not room.solids.has(d.gates[0].r), "%s falls, the doors open, the contract is done" % key)
	leave()

func test_duel_ivy():
	_ground("ivy")
	begin()
	_all_moves("ivy", {"leech": 130.0})
	# down she goes, and nothing finds her there
	d.stop()
	d.rest = 99.0
	room.player.hp = 9999.0
	room.player.p = d.at + Vector2(0, 120)
	d.seq = ["under"]
	run(3.0, func(): return d.b.away())
	var hp := float(d.e.hp)
	room.hurt_enemy(d.e, 200.0, room.player.p, false)
	ok(d.b.away() and float(d.e.hp) == hp, "ivy: no shot reaches her under the floor")
	run(4.0, func(): return not d.b.away())
	ok(not d.b.away(), "ivy: and up she comes")
	# the Leech: it heals her, and shooting her while she drinks spills it
	d.b.reset()
	d.phase = 0
	d.e.hp = float(d.e.max_hp) * 0.8
	for bl in d.b.blocks:
		d.b.smash(bl)
	d.stop()
	d.rest = 99.0
	d.at = d.box.get_center() - Vector2(0, 60)
	room.player.p = d.at + Vector2(0, 120)
	d.yaw = PI * 0.5
	d.seq = ["leech"]
	hp = float(d.e.hp)
	run(3.0, func(): return float(d.b.drain.get("t", 0.0)) > 0.8)
	ok(not d.b.drain.is_empty() and float(d.e.hp) > hp, "ivy: what it takes from you she keeps")
	for i in range(3):
		room.hurt_enemy(d.e, 60.0, room.player.p, false)
	ok(str(d.opened.get("k", "")) == "spill" and d.b.drain.is_empty(), "ivy: shot while she drinks, it all comes out")
	room.player.p = d.box.get_center() + Vector2(0, 90)
	_win("ivy")

func test_duel_dax():
	_ground("dax")
	begin()
	_all_moves("dax", {"rail": 110.0, "snap": 110.0, "arc": 110.0, "dash": 110.0, "toll": 110.0})
	# a crate stops the rail, once
	d.stop()
	d.rest = 99.0
	var bl: Dictionary = d.b.blocks[0]
	d.at = bl.p + Vector2(130, 0)
	room.player.p = bl.p - Vector2(50, 0)
	d.yaw = PI
	room.player.hp = 9999.0
	var was := float(room.player.hp) + float(room.player.shield)
	d.seq = ["rail"]
	run(3.0, func(): return d.mv == "" and d.seq.is_empty())
	ok(float(room.player.hp) + float(room.player.shield) >= was and not bl.up and not room.solids.has(bl.r), "dax: freight stops his rail, and is gone")
	# into the open capacitor
	d.b.reset()
	d.phase = 2
	d.stop()
	d.rest = 99.0
	d.at = d.box.get_center() - Vector2(0, 60)
	room.player.p = d.at + Vector2(0, 100)
	d.yaw = PI * 0.5
	d.seq = ["arc"]
	run(3.0, func(): return not d.b.arc.is_empty())
	for i in range(8):
		room.hurt_enemy(d.e, 60.0, room.player.p, false)
	ok(str(d.opened.get("k", "")) == "fuse" and d.b.arc.is_empty(), "dax: enough into the open pack and it goes")
	d.b.reset()
	d.phase = 0
	d.e.hp = d.e.max_hp
	_win("dax")

func test_duel_keeper():
	_ground("keeper")
	begin()
	_all_moves("keeper", {"swing": 90.0, "haul": 90.0, "whirl": 90.0, "drop": 100.0, "butt": 36.0, "rites": 110.0, "bowl": 130.0, "toll": 110.0, "souls": 110.0, "burial": 110.0}, 90.0)
	# up close the coffin goes over you
	d.b.reset()
	d.stop()
	d.rest = 99.0
	d.at = d.box.get_center() - Vector2(0, 30)
	room.player.p = d.at + Vector2(0, 34)
	d.yaw = PI * 0.5
	var was := float(room.player.hp) + float(room.player.shield)
	d.seq = ["swing"]
	run(3.0, func(): return d.mv == "" and d.seq.is_empty())
	ok(float(room.player.hp) + float(room.player.shield) >= was, "keeper: beside him the coffin goes over your head")
	# what he lets out can be shot
	d.b.wisps = [{"p": d.at + Vector2(0, 90), "v": Vector2.ZERO, "t": 1.0}]
	room.player.p = d.at + Vector2(0, 150)
	room.bullets.append({"p": d.at + Vector2(0, 96), "v": Vector2(0, -300), "dmg": 10.0, "player": true, "life": 1.0, "col": Color.WHITE})
	run(0.1)
	ok(d.b.wisps.is_empty(), "keeper: a shot puts one of them out")
	d.phase = 0
	d.e.hp = d.e.max_hp
	room.player.p = d.box.get_center() + Vector2(0, 90)
	_win("keeper")

## One move, from a clean floor, with you `off` in front of them; stops when until() does.
func _one(mv: String, off: float, until: Callable, ph := 2, s := 6.0):
	d.b.reset()
	d.phase = ph
	d.e.hp = float(d.e.max_hp) * 0.9
	for bl in d.b.blocks:
		d.b.smash(bl)
	d.stop()
	d.rest = 99.0
	room.player.hp = 9999.0
	d.at = d.box.get_center() - Vector2(0, 50)
	room.player.p = d.at + Vector2(0, off)
	d.yaw = PI * 0.5
	d.seq = [mv]
	d.ending = ""
	run(s, until)

func _shoot(n: int):
	for i in range(n):
		if d.mv != "":
			room.hurt_enemy(d.e, 60.0, room.player.p, false)

func _last(key: String):
	d.b.reset()
	d.phase = 0
	d.e.hp = d.e.max_hp
	room.player.p = d.box.get_center() + Vector2(0, 90)
	_win(key)

func test_duel_vale():
	_ground("vale")
	begin()
	_all_moves("vale", {"fold": 60.0, "tip": 60.0, "point": 90.0, "hush": 130.0, "tender": 130.0, "split": 60.0, "favours": 110.0}, 60.0)
	# three of him, and the one that bleeds is him
	_one("split", 60.0, func(): return not d.b.twins.is_empty())
	ok(d.b.twins.size() == 3 and d.b.twins.filter(func(x): return x.real).size() == 1, "vale: three of him, one of them real")
	ok(d.b.twins.any(func(x): return x.real and (x.p as Vector2).distance_to(d.at) < 1.0), "vale: and that is where he is")
	_shoot(12)
	ok(str(d.opened.get("k", "")) == "caught" and d.b.twins.is_empty(), "vale: shoot the right one and the others go out")
	# a safe stops his shot
	d.b.reset()
	var bl: Dictionary = d.b.blocks[0]
	ok(d.b.reach_of(bl.p - Vector2(70, 0), 0.0, 400.0) < 70.0, "vale: a safe stops a shot")
	_last("vale")

func test_duel_greenwing():
	_ground("greenwing")
	begin()
	_all_moves("greenwing", {"snip": 60.0, "snap": 60.0, "pray": 60.0, "needles": 120.0, "hover": 110.0, "passes": 110.0, "sow": 110.0}, 90.0)
	# over you on her wings: enough of it and she comes down
	_one("hover", 110.0, func(): return not d.b.hang_.is_empty())
	run(0.3)
	ok(d.bare(room.player.p), "greenwing: in the air she is all soft")
	_shoot(12)
	ok(str(d.opened.get("k", "")) == "fallen" and d.b.hang_.is_empty(), "greenwing: shot out of the air")
	_one("passes", 110.0, func(): return d.b.away())
	ok(d.b.away(), "greenwing: up in the dark nothing finds her")
	run(8.0, func(): return d.mv == "")
	ok(not d.b.away() and d.box.has_point(d.at), "greenwing: and down she comes, inside the room")
	d.open_up("wings")
	d.yaw = PI * 0.5
	ok(not d.bare(d.at + Vector2(0, 80)) and d.bare(d.at - Vector2(0, 60)), "greenwing: with her wings out it is her back you want")
	_last("greenwing")

func test_duel_marshal():
	_ground("marshal")
	begin()
	_all_moves("marshal", {"cut": 60.0, "riposte": 60.0, "salute": 60.0, "lance": 90.0, "bank": 120.0, "volley": 120.0, "shards": 100.0, "rise": 100.0, "prism": 110.0}, 60.0)
	# a mirror turns the line, and gives in the end
	d.b.reset()
	d.stop()
	var bl: Dictionary = d.b.blocks[0]
	var flat: bool = Rect2(bl.r).size.x > Rect2(bl.r).size.y
	var from: Vector2 = bl.p + (Vector2(14, 60) if flat else Vector2(60, 14))
	var a: float = ((bl.p as Vector2) - from).angle()
	var way: Array = d.b.path(from, a, 2)
	ok(way.size() >= 2 and is_same(way[0][3], bl), "marshal: a line meets a mirror and goes on")
	var f0 := Vector2.from_angle(way[0][1])
	var f1 := Vector2.from_angle(way[1][1])
	ok((is_equal_approx(f0.x, f1.x) and is_equal_approx(f0.y, -f1.y)) if flat else (is_equal_approx(f0.x, -f1.x) and is_equal_approx(f0.y, f1.y)), "marshal: at the angle it came in")
	for i in range(d.b.PANE_HITS):
		d.b.barred({"p": from, "a": a, "far": 60.0, "w": 6.0, "k": "snap", "n": 0, "pane": bl})
	ok(not bl.up and not room.solids.has(bl.r), "marshal: and a few shots later the mirror goes")
	# the lens, shut in her face
	_one("prism", 110.0, func(): return not d.b.prism.is_empty())
	ok(d.at.distance_to(d.b.centre) < 10.0, "marshal: she goes to the lens")
	d.yaw = PI * 0.5
	_shoot(14)
	ok(str(d.opened.get("k", "")) == "shatter" and d.b.prism.is_empty(), "marshal: shoot her while she feeds it and it blows")
	_last("marshal")

func test_duel_king():
	_ground("king")
	begin()
	_all_moves("king", {"skewer": 110.0, "leap": 100.0, "horns": 120.0, "kneel": 110.0, "eclipse": 130.0}, 80.0)
	# the maw takes hold, and can be shot
	_one("pull", 200.0, func(): return not d.b.hold_.is_empty())
	var was: float = d.to_you().length()
	run(0.6)
	ok(d.to_you().length() < was - 25.0, "king: the Voidcaster drags you in (%.0f to %.0f)" % [was, d.to_you().length()])
	_shoot(14)
	ok(str(d.opened.get("k", "")) == "burst" and d.b.hold_.is_empty(), "king: enough into the mouth of it and it goes off in his arm")
	# lights out: only beside him
	_one("eclipse", 50.0, func(): return d.mt > 2.2)
	room.player.p = d.at + Vector2(0, 50)
	was = float(room.player.hp) + float(room.player.shield)
	run(0.4)
	ok(float(room.player.hp) + float(room.player.shield) >= was, "king: beside him the dark goes over you")
	_last("king")

# ------------------------------------------- outdoors, and in the war base

## You walk up from where you landed: his camp first, then the way in.
func _outside(key: String):
	enter(key, 31)
	ok(room.map.has("lair") and room.enemies.size() > 2 and not room.enemies.any(func(x): return not d.owns(x) and d.box.has_point(x.p)), "%s: a camp of guards, and nobody else inside" % key)
	ok(d.gates.size() == 3 and _walkable(room.exit_p, d.box.get_center()), "%s: a way in, up from the landing pad" % key)
	begin()
	ok(d.ph == "fight" and d.gates.all(func(q): return room.solids.has(q.r)), "%s: and it shuts behind you" % key)
	ok(absf(room.ground_lift(d.at) - d.up) < 1.0 and absf(room.ground_lift(room.player.p) - d.up) < 1.0, "%s: on one level" % key)

func test_duel_malo():
	_ground("malo")
	leave()
	_outside("malo")
	_all_moves("malo", {"saw": 150.0, "fan": 150.0, "gore": 150.0})
	# he comes at you, and there is something in the way
	d.phase = 0
	d.b.reset()
	var bl: Dictionary = d.b.blocks.filter(func(x): return x.p.distance_to(d.box.get_center()) < 40.0)[0]
	d.at = bl.p + Vector2(0, -90)
	room.player.p = bl.p + Vector2(0, 50)
	d.yaw = PI * 0.5
	d.stop()
	d.rest = 99.0
	d.seq = ["gore"]
	run(4.0, func(): return not d.opened.is_empty())
	ok(str(d.opened.get("k", "")) == "stuck" and not bl.up, "malo: horns first into a heap, and he's stuck in it")
	# the saws in the wall
	d.phase = 1
	d.stop()
	d.take(d.e.hp)
	run(5.0, func(): return d.ph == "fight")
	d.rest = 99.0
	ok(d.phase == 2 and d.b.loose.size() == 2 and d.b.torso() == "torso_2", "malo: no coats, and two saws loose in the yard")
	room.player.hp = 9999.0
	room.player.p = d.b.round_at(float(d.b.loose[0].u) + 0.02)
	var hp: float = float(room.player.hp) + float(room.player.shield)
	run(2.0, func(): return float(room.player.hp) + float(room.player.shield) < hp)
	ok(float(room.player.hp) + float(room.player.shield) < hp, "malo: not a place to stand")
	d.b.reset()
	d.phase = 0
	d.e.hp = d.e.max_hp
	_win("malo")

func test_duel_vesna():
	_ground("vesna")
	leave()
	_outside("vesna")
	_all_moves("vesna", {"carom": 150.0, "spray": 150.0, "stoop": 120.0, "strafe": 120.0, "seed": 120.0, "kick": 45.0})
	# a round turns on the walls, and never goes through a block
	d.b.reset()
	for a in [0.3, 1.2, 2.5, 4.0]:
		var all: Array = d.b.path(d.box.get_center() + Vector2(0, -40), a, 5)
		ok(all.size() >= 4 and all.all(func(x): return d.box.grow(2.0).has_point(x[0]) and not d.b._shut((x[0] as Vector2) + Vector2.from_angle(float(x[1])) * (float(x[2]) * 0.5))), "vesna: a round goes %d ways and stays inside" % all.size())
	# up, and out of reach of any gun
	d.phase = 0
	d.stop()
	d.rest = 99.0
	d.seq = ["stoop"]
	run(3.0, func(): return d.away())
	var hp: float = d.e.hp
	room.hurt_enemy(d.e, 50.0, room.player.p)
	ok(d.away() and float(d.e.hp) == hp, "vesna: out of sight, out of reach")
	run(4.0, func(): return not d.away())
	ok(not d.away(), "vesna: and down again")
	d.b.reset()
	d.stop()
	d.rest = 99.0
	_win("vesna")

func test_duel_thorn():
	_ground("thorn")
	leave()
	_outside("thorn")
	_all_moves("thorn", {"spit": 120.0, "whistle": 120.0, "snare": 110.0, "lurk": 120.0, "pounce": 120.0})
	d.phase = 2
	d.b.reset()
	run(3.0)
	ok(d.b.in_hedge(d.box.position + Vector2(30, 60)) and not d.b.in_hedge(d.box.get_center()), "thorn: the hedge has come in")
	d.phase = 0
	d.b.reset()
	d.b.pool(room.player.p, 30.0, 6.0, 9.0)
	room.player.hp = 9999.0
	var hp: float = float(room.player.hp) + float(room.player.shield)
	run(1.0)
	ok(float(room.player.hp) + float(room.player.shield) < hp, "thorn: acid bites whoever stands in it")
	run(6.0)
	ok(d.b.pools.is_empty(), "thorn: and dries up")
	d.b.reset()
	_win("thorn")

func test_duel_warden():
	_ground("warden")
	leave()
	enter("warden", 31)
	ok(not room.alarm and not room.enemies.any(func(x): return not d.owns(x) and d.box.has_point(x.p)), "warden: nobody else is let into the cradle")
	begin()
	_all_moves("warden", {"spit": 120.0, "wake": 90.0, "lull": 100.0, "shriek": 110.0})
	# shot in the throat while it sings
	d.phase = 0
	d.b.reset()
	d.e.hp = d.e.max_hp
	room.player.p = d.at + Vector2(0, 100)
	d.yaw = PI * 0.5
	d.stop()
	d.rest = 99.0
	d.seq = ["lull"]
	run(2.0, func(): return not d.b.song.is_empty())
	ok(d.bare(room.player.p), "warden: its throat is open while it sings")
	for k in range(8):
		if d.opened.is_empty():
			room.hurt_enemy(d.e, 60.0, room.player.p, false)
	ok(str(d.opened.get("k", "")) == "reel" and d.b.rings.is_empty(), "warden: and it chokes on it")
	d.stop()
	d.b.reset()
	d.e.hp = d.e.max_hp
	d.rest = 99.0
	_win("warden")
