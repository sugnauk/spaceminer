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

const PLACES := ["dax", "vesna", "malo", "thorn", "ivy", "vale", "tinman", "keeper"]      # rooms with a picture of their own (duel_place.gd)

func suites() -> Array:
	return [test_duel_tables, test_duel_arena, test_duel_start, test_duel_plate, test_duel_dodge, test_duel_moves, test_duel_phases, test_duel_tries, test_duel_win,
		test_duel_rules, test_duel_wait, test_duel_scars, test_duel_furnace, test_duel_ivy, test_duel_dax, test_duel_keeper,
		test_duel_vale, test_duel_greenwing, test_duel_marshal, test_duel_king,
		test_duel_malo, test_duel_vesna, test_duel_thorn, test_duel_warden, test_duel_doukas, test_duel_doukas_ground]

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
	room.rolls.edge = 1.0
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
	run(2.0, func(): return d.mt > 0.86)
	var hp := float(room.player.hp)
	room.player.roll_cd = 0.0
	room.player.stam = 60.0
	room.roll()
	run(0.25)
	ok(float(room.player.hp) == hp and d.dodges == 1 and room.rolls.edge > 0.0, "roll through it and it pays")
	room.player.roll = 0.05
	room.player.roll_cd = 0.12
	room.roll()
	ok(room.rolls.keep > 0.0, "a roll asked for early is remembered")
	run(0.25)
	ok(float(room.player.roll) > 0.0, "and comes")
	leave()

func test_duel_moves():
	enter("tinman")
	begin()
	var god := func():
		room.player.hp = 9999.0
	for mv in d.b.MOVES:
		god.call()
		var was: float = float(room.player.hp) + float(room.player.shield)
		if mv in ["stoke", "drink"]:           # test_duel_furnace
			continue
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
		if mv in ["under", "swap"]:             # she comes up at a grave, not at you; he only changes coats
			continue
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
		if key in PLACES:
			var over: bool = d.place.box.size / room.T == Vector2(Duel.ARENAS[key]) and d.place.shows(Vector2i(d.box.get_center() / room.T))
			ok(over and not d.gates.any(func(q): return d.place.shows(Vector2i(q.p / room.T))), "%s, seed %d: the place lies over its floor, and not over the way in" % [key, sd])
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

## Stage n, from its start, with nothing going on.
func _stage(n: int):
	d.stop()
	d.phase = n
	d.b.reset()
	d.e.hp = float(d.e.max_hp) * (1.0 - n * 0.34)
	d.rest = 99.0
	d.new_aims()
	room.player.hp = 9999.0

## Every target of this stage, broken.
func _snap_all():
	for a in d.aims:
		if float(a.left) > 0.0:
			d.snap(a)

## One round of yours, from p.
func _round_at(p: Vector2, v: Vector2, dmg := 10.0):
	room.bullets.append({"p": p, "v": v, "dmg": dmg, "player": true, "life": 1.0, "col": Color.WHITE})
	run(0.12)

## What the redone ones keep to: wind-ups you have time to read, one held blow
## that always gives itself away, openings long enough for a gun.
func test_duel_rules():
	var redone := 0
	for key in Duel.MOVESETS:
		var bo: Dictionary = (load(Duel.MOVESETS[key]) as Script).get_script_constant_map()
		if not bo.has("TARGETS"):
			continue
		redone += 1
		var bad: Array = []
		for n in bo.MOVES:
			var m: Dictionary = bo.MOVES[n]
			var one: float = Duel.first(m)
			var more: float = Duel.extra(m)
			if one != INF and one + more < 1.1 or more > Duel.LATE_MOST or one != INF and one >= Duel.LATE_BY and more > 0.0:
				bad.append("%s comes %.2f late" % [n, more])
			if one < 0.8 or m.has("held") and one > 1.61:
				bad.append("%s falls at %.2f" % [n, one])
		for k in bo.OPENS:
			if float(bo.OPENS[k].t) < 3.5:
				bad.append("%s is short" % k)
		if float(bo.OPENS.stagger.t) < 5.0 or bo.AGAIN.size() < 2:
			bad.append("stagger or lines")
		for list in bo.TARGETS:                # the part itself glows: every target on them has one
			for x in list:
				if not x.get("world", false) and (bo.GLOWS.get(x.k, []) as Array).is_empty():
					bad.append("nothing glows for %s" % x.k)
		for ph in range(3):
			if not bo.SEQS[ph].any(func(q): return q.get("reach", false)):
				bad.append("nothing reaches in %d" % ph)
			var on := {}
			for q in bo.SEQS[ph]:
				on[q.end] = true
				for i in range(q.moves.size()):
					on[q.moves[i]] = true
					if i == 0:
						continue
					var a: Dictionary = bo.MOVES[q.moves[i - 1]]
					var z: float = Duel.first(bo.MOVES[q.moves[i]])
					if not (a.hits as Array).is_empty() and z != INF and float(a.get("link", a.t)) - float(a.hits[-1].at) + z < 0.75:
						bad.append("%s after %s" % [q.moves[i], q.moves[i - 1]])
				if q.moves.size() > 3 + int(ph == 2):
					bad.append("%s is long" % q.k)
			for x in bo.TARGETS[ph]:
				var inn: Array = (x.get("in", {}) as Dictionary).keys()
				if not x.has("own") and not inn.any(func(n): return on.has(n)):
					bad.append("%s never shows in %d" % [x.k, ph])
				for n in inn + (x.get("open", []) as Array):
					if not bo.MOVES.has(n) and not bo.OPENS.has(n):
						bad.append("%s in no %s" % [x.k, n])
		ok(bad.is_empty(), "%s: keeps to the rules %s" % [key, str(bad)])
	ok(redone >= 10, "%d bosses are redone" % redone)

## A quick blow takes longer to come than its table says, and until() knows it.
func test_duel_wait():
	enter("ivy")
	begin()
	d.stop()
	d.b.reset()
	d.rest = 99.0
	room.player.p = d.at + Vector2(0, 50)
	d.seq = ["sweep"]
	d.ending = ""
	run(1.0, func(): return d.mv == "sweep")
	var at: float = Duel.first(d.b.MOVES.sweep)
	var said: float = d.until(at)
	var from: float = d.pt
	run(3.0, func(): return d.mt >= at)
	ok(absf(d.pt - from - said) < 0.08 and said > at + 0.15, "the sweep falls after %.2f s, as until() said (%.2f), not %.2f" % [d.pt - from, said, at])
	ok(d.hush >= 1.0, "and the room has stepped back")
	leave()

## Dust falls on just the ground that hurt; a stagger; you can't stay away.
func test_duel_scars():
	enter("tinman")
	begin()
	room.player.hp = 9999.0
	for mv in ["swing", "slam"]:
		play(mv, 60.0, 0.1)
		d.scars = []
		var h: Dictionary = d.b.MOVES[mv].hits[0]
		run(3.0, func(): return not d.scars.is_empty())
		var bad := 0
		var c: Vector2 = d.at + Vector2.from_angle(d.yaw) * float(h.get("d", 0.0))
		for i in range(200):
			var p: Vector2 = c + Vector2.from_angle(i * 2.4) * (float(h.r) + 14.0) * sqrt(i / 200.0)
			if Geometry2D.is_point_in_polygon(p, d.scars[0].pts) and not d.inside(h, p):
				bad += 1
		ok(bad == 0 and d.scars[0].bits.size() > 60, "%s: dust only where it hurt (%d wrong)" % [mv, bad])
	d.stop()
	d.b.reset()
	d.phase = 1
	d.new_aims()
	d.e.hp = float(d.e.max_hp) * 0.6
	d.open_up("stuck")
	ok(d.showing().size() == 2 and d.lures().size() == 2, "both bellows show, and a thumb is helped to them")
	d.snap(d.aim_of("bellow_l"))
	ok(d.left() == 1 and str(d.opened.k) == "stuck", "one gone, one to go")
	d.snap(d.aim_of("bellow_r"))
	ok(str(d.opened.k) == "stagger", "both gone: he staggers")
	var hp := float(d.e.hp)
	room.hurt_enemy(d.e, 50.0, room.player.p, false)
	ok(hp - float(d.e.hp) > 100.0, "and takes high damage (%.0f of 50)" % (hp - float(d.e.hp)))
	run(6.0, func(): return d.opened.is_empty())
	ok(d.left() == 2, "then he has them again")
	# keep well away and he comes to you
	d.stop()
	d.rest = 0.1
	d.far_t = 3.0
	d.at = d.box.position + Vector2(60, 200)
	room.player.p = Vector2(d.box.end.x - 60, d.box.position.y + 200)
	run(6.0, func(): return not d.seq.is_empty())
	ok(d.b.SEQS[1].any(func(q): return q.k == d.last_seq and q.get("reach", false)), "stay away and he comes to you (%s)" % d.last_seq)
	leave()

## The Tinman's job, stage by stage: chutes, then the furnace doors, then his own fire.
func test_duel_furnace():
	enter("tinman")
	begin()
	room.player.hp = 9999.0
	for i in range(2):
		var c: Vector2 = d.b.chutes[i].p
		d.stop()
		d.rest = 99.0
		d.at = c + Vector2(0, 74)
		room.player.p = c + Vector2(0, 28)
		d.yaw = -PI * 0.5
		d.seq = ["slam"]
		run(3.0, func(): return not d.b.chutes[i].up)
		ok(not d.b.chutes[i].up, "his own hammer breaks chute %d" % i)
	ok(str(d.opened.get("k", "")) == "stagger", "both down and he staggers")
	d.phase = 2
	d.stop()
	d.new_aims()
	d.rest = 99.0
	d.e.hp = float(d.e.max_hp) * 0.3
	room.player.p = d.b.furnace + Vector2(150, 110)
	d.seq = ["stoke"]
	run(6.0, func(): return not d.showing().is_empty())
	ok(d.showing().size() == 2, "he goes back to the furnace and holds its doors")
	for k in ["door_l", "door_r"]:
		var w: Vector3 = d.b.spot_of(k)
		for i in range(40):
			if float(d.aim_of(k).left) > 0.0:
				d.shot({"p": Vector2(w.x + 20, w.y + 60), "dmg": 40.0}, Vector2(w.x, w.y))
	ok(d.b.cold and str(d.opened.get("k", "")) == "stagger", "shot shut, both of them, he goes cold")
	run(7.0, func(): return d.opened.is_empty())
	ok(d.b.lanes.is_empty() or str(d.aims[0].k) == "fire", "then it is the fire in his chest")
	if not d.b.lanes.is_empty():
		d.stop()
		d.rest = 99.0
		d.seq = ["drink"]
		run(6.0, func(): return not d.showing().is_empty())
		ok(d.showing().size() == 1, "which he opens up to drink from the slag")
		run(6.0, func(): return d.mv == "")
		ok(not d.b.cold and d.left() == 2, "let him, and he is hot again")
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
	hp = float(d.aim_of("drum").left)
	room.hurt_enemy(d.e, 60.0, room.player.p, false)
	ok(float(d.aim_of("drum").left) <= hp - 60.0, "ivy: the drum she drinks into can be shot")
	for i in range(20):
		if d.left() > 0:
			room.hurt_enemy(d.e, 60.0, room.player.p, false)
	ok(str(d.opened.get("k", "")) == "stagger" and d.b.drain.is_empty(), "ivy: enough into it and she is off her feet")
	# the graves: stand at one and it closes, but never the last
	d.b.reset()
	d.stop()
	d.rest = 99.0
	d.new_aims()
	d.at = d.box.get_center()
	ok(d.b.open_holes().size() == 5, "ivy: five graves stand open (%d)" % d.b.open_holes().size())
	for x in d.b.holes:
		if not x.shut:
			room.player.p = x.p
			run(1.6)
	ok(d.b.open_holes().size() == 1, "ivy: stand at one and it is filled in, but not the last (%d open)" % d.b.open_holes().size())
	var last: Vector2 = d.b.open_holes()[0].p
	room.player.hp = 9999.0
	room.player.p = last + Vector2(0, 90)
	d.seq = ["under"]
	run(6.0, func(): return not d.opened.is_empty())
	ok(str(d.opened.get("k", "")) == "climb" and d.at.distance_to(last) < 12.0, "ivy: with one left she comes up there, and has to climb")
	d.b.turned(1)
	ok(d.b.open_holes().size() == 3, "ivy: a new stage opens three again")
	d.b.halt()
	d.stop()
	d.begin("fight")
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
	d.new_aims()
	d.e.hp = float(d.e.max_hp) * 0.3
	run(3.0, func(): return not d.b.arc.is_empty())
	ok(d.showing().size() == 1, "dax: at the end he opens the pack himself")
	run(4.0, func(): return d.mv == "")
	ok(d.showing().size() == 1 and d.b.warm > 3.0, "dax: and it takes a while to cool")
	_break("pack")
	ok(str(d.opened.get("k", "")) == "stagger", "dax: shoot it before it has and he goes down")
	# every shot he misses heats him
	d.b.reset()
	d.phase = 0
	d.e.hp = d.e.max_hp
	d.stop()
	d.new_aims()
	for bl2 in d.b.blocks:
		d.b.smash(bl2)
	for i in range(2):
		d.stop()
		d.at = d.box.get_center() - Vector2(0, 60)
		room.player.p = d.at + Vector2(0, 100)
		d.yaw = PI * 0.5
		d.rest = 99.0
		d.seq = ["rail"]
		run(3.0, func(): return d.mt > 0.9)
		room.player.p = d.at + Vector2(110, 0)
		run(3.0, func(): return d.mv == "")
		ok(d.showing().size() == i + 1, "dax: %d shots gone by, %d coils out" % [i + 1, d.showing().size()])
	_break("coil_l")
	_break("coil_r")
	ok(str(d.opened.get("k", "")) == "stagger", "dax: break both and he staggers")
	# his own fence
	d.b.reset()
	d.phase = 1
	d.e.hp = float(d.e.max_hp) * 0.6
	d.stop()
	d.new_aims()
	d.rest = 99.0
	d.at = d.box.get_center() - Vector2(100, 0)
	room.player.p = d.at + Vector2(200, 0)
	d.yaw = 0.0
	var mid: Vector2 = d.at + Vector2(100, 0)
	d.b.traps = [{"p": mid - Vector2(0, 30), "from": mid, "t": 1.0}, {"p": mid + Vector2(0, 30), "from": mid, "t": 1.0}]
	d.b.links = [{"a": mid - Vector2(0, 30), "b": mid + Vector2(0, 30), "t": 1.0}]
	d.seq = ["dash"]
	run(3.0, func(): return not d.opened.is_empty())
	ok(str(d.opened.get("k", "")) == "fuse" and d.showing().size() == 2, "dax: he dashes through his own traps, and both coils are out")
	d.stop()
	d.b.reset()
	d.phase = 0
	d.e.hp = d.e.max_hp
	_win("dax")

func test_duel_keeper():
	_ground("keeper")
	begin()
	_all_moves("keeper", {"swing": 90.0, "back": 90.0, "haul": 120.0, "whirl": 90.0, "drop": 100.0, "butt": 36.0, "rites": 110.0, "bowl": 130.0, "toll": 110.0, "souls": 110.0, "burial": 110.0}, 90.0)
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
	# his bell, stage by stage: ring it, ring it when he is away from it, crack it
	d.b.reset()
	d.phase = 0
	d.stop()
	d.new_aims()
	d.rest = 99.0
	d.at = d.b.bell + Vector2(-120, 130)
	room.player.p = d.b.rope_at() + Vector2(0, 8)
	run(5.0, func(): return not d.opened.is_empty())
	ok(str(d.opened.get("k", "")) == "kneel", "keeper: ring his bell and his own ghosts bring him down")
	d.b.reset()
	d.stop()
	d.rest = 99.0
	d.at = d.box.get_center()
	room.player.p = d.at + Vector2(0, 90)
	d.yaw = PI * 0.5
	d.seq = ["swing"]
	run(2.0, func(): return not d.showing().is_empty())
	ok(d.showing().size() == 1 and d.showing()[0].k == "chain", "keeper: the chain shows, drawn tight before a swing")
	_break("chain")
	ok(str(d.opened.get("k", "")) == "stagger", "keeper: and it can be shot through")
	d.b.reset()
	d.phase = 1
	d.stop()
	d.new_aims()
	d.rest = 99.0
	d.at = d.b.bell + Vector2(0, 80)
	room.player.p = d.b.rope_at() + Vector2(0, 8)
	run(1.0)
	d.at = d.b.bell + Vector2(0, 80)
	run(1.5)
	ok(d.b.pull == 0.0 and d.opened.is_empty(), "keeper: with him beside it the rope is out of reach")
	d.at = Vector2(d.box.position.x + 40, d.box.end.y - 40)
	run(3.0, func(): return not d.opened.is_empty())
	ok(str(d.opened.get("k", "")) == "stagger", "keeper: lead him off and it rings (%s)" % str(d.opened))
	d.b.reset()
	d.stop()
	d.begin("fight")
	d.phase = 2
	d.b.turned(2)
	d.new_aims()
	d.rest = 99.0
	d.at = d.box.get_center()
	room.player.p = d.at + Vector2(0, 100)
	d.yaw = PI * 0.5
	d.seq = ["drop"]
	run(3.0, func(): return not d.showing().is_empty())
	_break("bell")
	ok(d.b.cracked and str(d.opened.get("k", "")) == "stagger", "keeper: the bell he swings can be cracked")
	d.stop()
	d.b.reset()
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

## Wears one of the targets on them down, if it shows.
func _break(k: String):
	for a in d.showing():
		if str(a.k) == k:
			d.chip(a, float(a.left) + 1.0)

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
	# shoot a double and it goes up in smoke, and throws you a coin
	_one("split", 60.0, func(): return not d.b.twins.is_empty())
	var fake: Dictionary = d.b.twins.filter(func(x): return not x.real)[0]
	ok(d.lures().size() >= 3, "vale: a thumb's aim can't tell them apart")
	_round_at((fake.p as Vector2) + Vector2(0, 20), Vector2(0, -300))
	ok(d.b.twins.size() == 2 and d.b.marks.any(func(m): return str(m.k) == "coin"), "vale: shoot a double and a coin comes out of the smoke")
	# only his coins are worth anything
	_stage(1)
	_one("split", 60.0, func(): return not d.b.marks.is_empty(), 1)
	ok(d.b.marks.size() == 3 and d.b.marks.filter(func(m): return float(m.dmg) > 0.0).size() == 1 and d.showing().size() == 1, "vale: three coins in the air, and one is meant")
	_stage(2)
	_one("split", 60.0, func(): return d.b._bowed() > 0.6, 2)
	ok(d.showing().size() == 1, "vale: he bows, and the cane shows")
	_snap_all()
	ok(str(d.opened.get("k", "")) == "stagger" and d.b.twins.is_empty(), "vale: break it and he staggers")
	_stage(0)
	# a safe stops his shot
	d.b.reset()
	var bl: Dictionary = d.b.blocks[0]
	ok(d.b.reach_of(bl.p - Vector2(70, 0), 0.0, 400.0) < 70.0, "vale: a safe stops a shot")
	_last("vale")

func test_duel_greenwing():
	_ground("greenwing")
	begin()
	room.aim = Vector2.ZERO
	var lamps: Array = d.b.lures              # with none standing it is all aimed at you
	d.b.lures = []
	_all_moves("greenwing", {"snip": 60.0, "snap": 60.0, "pray": 60.0, "needles": 120.0, "hover": 110.0, "passes": 110.0, "sow": 110.0}, 90.0)
	d.b.lures = lamps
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
	# a lamp you light is where she goes, and sticks
	_stage(0)
	var lamp: Dictionary = d.b.lures[0]
	for i in range(3):
		_round_at((lamp.p as Vector2) + Vector2(0, 20), Vector2(0, -300), 30.0)
	ok(float(lamp.on) > 0.0 and d._orders().all(func(q): return q.moves == ["lamp"]), "greenwing: light a lamp and she thinks of nothing else")
	room.player.p = d.box.get_center() + Vector2(0, 60)
	d.rest = 0.0
	run(8.0, func(): return not d.opened.is_empty())
	ok(str(d.opened.get("k", "")) == "tangled" and d.at.distance_to(lamp.p) < 50.0 and d.showing().size() == 2, "greenwing: she dives at it, sticks, and both wings show")
	_snap_all()
	ok(str(d.opened.get("k", "")) == "stagger", "greenwing: break them and she staggers")
	_stage(1)
	_one("cull", 110.0, func(): return d.b.lures.any(func(x): return not x.up), 1)
	ok(d.b.lures.any(func(x): return not x.up), "greenwing: later she smashes them")
	_stage(2)
	d.b.turned(2)
	ok(not d.b.lures.any(func(x): return x.up), "greenwing: and at the end there are none")
	d.at = room.player.p + Vector2(120, 0)
	room.aim = Vector2.RIGHT
	d.b.stare = 1.0
	ok(d.b.shone() and d.showing().size() == 1, "greenwing: your own light finds her eyes")
	room.aim = Vector2.LEFT
	ok(not d.b.shone(), "greenwing: when it is on her")
	_stage(0)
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
	# yours can break a plain one, never a caged one: that takes hers
	_stage(0)
	bl = d.b.blocks[1]
	for i in range(14):
		if bl.up:
			_round_at((bl.p as Vector2) + Vector2(12, 12), Vector2(-300, -300), 25.0)
	ok(not bl.up, "marshal: your bullets break a mirror")
	_stage(1)
	d.b.turned(1)
	d.new_aims()
	ok(d.b.cages.all(func(x): return not x.is_empty() and x.up) and d.left() == 2, "marshal: two caged mirrors come up")
	for i in range(2):
		bl = d.b.cages[i]
		d.b._chip(bl, 5000.0)
		ok(bl.up, "marshal: bullets don't break a caged one")
		d.b.barred({"p": from, "a": a, "far": 60.0, "w": 8.0, "k": "rail", "n": 0, "pane": bl})
		ok(not bl.up and d.left() == 1 - i, "marshal: her own shot does")
	ok(str(d.opened.get("k", "")) == "stagger", "marshal: both gone, she staggers")
	run(6.0, func(): return d.opened.is_empty())
	ok(d.left() == 2 and d.b.cages.all(func(x): return x.up), "marshal: then there are two more")
	# at the end a mirror is shelter from the lens, for a while
	_stage(2)
	bl = d.b.blocks[0]
	var ray: float = ((bl.p as Vector2) - d.b.centre).angle()
	ok(d.b._beam(ray) < (bl.p as Vector2).distance_to(d.b.centre) + 8.0, "marshal: a mirror stops the light")
	_one("prism", 110.0, func(): return float(d.b.prism.get("t", 0.0)) > 0.7, 2)
	ok(d.showing().size() == 1 and str(d.showing()[0].k) == "lens", "marshal: and the lens can be shot")
	_snap_all()
	ok(str(d.opened.get("k", "")) == "stagger" and d.b.prism.is_empty(), "marshal: crack it and it goes dark")
	_stage(0)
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
	ok(d.phase == 2 and d.b.loose.size() == 2, "malo: two saws loose in the yard")
	var worn: String = d.b.coat
	d.at = d.box.get_center()
	d.seq = ["swap"]
	run(3.0, func(): return d.b.coat == "")
	ok(d.showing().size() == 2 and d.b.torso() == "torso_2", "malo: between coats all of him is bare")
	run(3.0, func(): return d.mv == "")
	ok(d.b.coat != worn and d.b.coat != "", "malo: and then he fights the other way (%s to %s)" % [worn, d.b.coat])
	ok(d.b.SEQS[2].filter(func(q): return d.b.may(q)).size() >= 2 and not d.b.SEQS[2].any(func(q): return d.b.may(q) and q.coat != d.b.coat), "malo: never both at once")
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
	_all_moves("vesna", {"carom": 150.0, "spray": 150.0, "stoop": 120.0, "seed": 120.0, "kick": 45.0})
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
	# her wings: shot as she climbs, then torn off on a block
	d.b.reset()
	d.stop()
	d.new_aims()
	d.rest = 99.0
	d.at = d.box.get_center() - Vector2(0, 60)
	room.player.p = d.at + Vector2(0, 120)
	room.player.hp = 9999.0
	d.seq = ["stoop"]
	run(2.0, func(): return d.mt > 0.8)
	_break("wing_r")
	ok(d.b.clip.has("wing_r") and str(d.opened.get("k", "")) == "stagger", "vesna: one wing shot off as she climbs, and she falls")
	d.stop()
	d.new_aims()
	d.rest = 99.0
	d.b.halt()
	var bl: Dictionary = d.b.blocks.filter(func(x): return x.up)[0]
	room.player.p = bl.p + Vector2(0, float(Rect2(bl.r).size.y) * 0.5 + 9.0)
	d.seq = ["stoop"]
	run(6.0, func(): return not d.opened.is_empty())
	ok(str(d.opened.get("k", "")) == "spun" and not bl.up and d.showing().size() == 1, "vesna: beside a block the other one catches in it (%s)" % str(d.opened))
	_break("wing_l")
	ok(d.b.clip.size() == 2 and not d.b.SEQS[1].any(func(q): return d.b.may(q) and q.moves.has("stoop")), "vesna: and she doesn't fly again")
	d.stop()
	d.new_aims()
	ok(str(d.aims[0].k) == "jets", "vesna: then it is her pack")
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
	# what hits an egg lets it out
	_stage(0)
	d.b.young = []
	var egg: Dictionary = d.b.blocks[0]
	for i in range(4):
		if egg.up:
			_round_at((egg.p as Vector2) + Vector2(0, 24), Vector2(0, -300), 25.0)
	ok(not egg.up and d.b.hatched == 1 and d.b.young.size() == 3, "warden: shoot an egg and it hatches")
	# the other song, and how to stop it
	_stage(1)
	d.at = d.box.get_center() - Vector2(0, 50)
	room.player.p = d.at + Vector2(0, 100)
	d.yaw = PI * 0.5
	d.seq = ["wake"]
	run(3.0, func(): return not d.b.stir.is_empty())
	ok(d.b.stir.up and d.showing().size() == 1, "warden: it sings one egg awake at a time, with its throat open")
	_snap_all()
	run(3.0)
	ok(str(d.opened.get("k", "")) == "stagger" and d.b.hatched == 0 and d.b.stir.is_empty(), "warden: shoot its throat and they sleep on")
	# at the end it won't swing near one
	_stage(2)
	room.player.p = (d.b.blocks[0].p as Vector2) + Vector2(0, 50)
	var calm: Array = d._orders()
	room.player.p = d.at + Vector2(0, 60)
	for x in d.b.blocks:
		d.b.smash(x)
	ok(calm.size() >= 2 and calm.size() < d._orders().size(), "warden: by a sleeping egg it leaves %d of its orders" % calm.size())
	_stage(0)
	d.rest = 99.0
	_win("warden")

## One of his moves in a stage, with you `off` from him.
func _doukas(n: int, mv: String, off: Vector2) -> float:
	d.stop()
	d.phase = n
	d.b.reset()
	if n > 0:
		d.b.turned(n)
		room.solids.erase(d.b.hulk)             # the leap that takes him clear of the wreck is cut short here
	if n == 2:
		d.b.arrive()
	d.scars = []
	d.ph = "fight"
	d.rest = 99.0
	d.ending = ""
	room.player.p = d.at + off
	room.player.hp = 9999.0
	room.player.shield = 0.0
	d.yaw = off.angle()
	d.b.jump_ = {}
	d.seq = [mv]
	run(8.0, func(): return d.mv == "" and d.seq.is_empty())
	ok(d.mv == "" and (d.seq.is_empty() or not d.opened.is_empty()), "doukas: %s ends" % mv)
	run(3.0, func(): return float(room.player.hp) < 9990.0)
	return 9999.0 - float(room.player.hp)

func test_duel_doukas():
	enter("doukas")
	ok(Vector2i(d.box.size / room.T) == Duel.ARENAS.doukas and d.ph == "wait" and d.b.riding(), "doukas: the cliff top, and he is driving round it")
	begin()
	ok(d.ph == "fight" and d.gates.all(func(q): return room.solids.has(q.r)), "doukas: spears shut the road behind you")
	for x in [[0, "cast", Vector2(-160, 60)], [0, "late", Vector2(-160, 60)], [0, "rake", Vector2(-150, 60)], [0, "charge", Vector2(-190, 20)], [1, "thrust", Vector2(0, 70)], [1, "sweep", Vector2(0, 60)], [1, "bash", Vector2(0, 80)],
			[1, "hurl", Vector2(-110, 60)], [1, "vault", Vector2(0, 90)], [2, "heavy", Vector2(0, 80)], [2, "plunge", Vector2(0, 110)], [2, "volley", Vector2(0, 130)], [2, "plant", Vector2(0, 110)]]:
		for bl in d.b.blocks:
			room.solids.erase(bl.r)
		var was: Array = d.b.blocks
		d.b.blocks = []
		ok(_doukas(x[0], x[1], x[2]) > 8.0, "doukas: %s hurts whoever stands there" % x[1])
		d.b.blocks = was
	# a rock between you and them
	d.stop()
	d.phase = 0
	d.b.reset()
	d.new_aims()
	d.rest = 99.0
	var bl: Dictionary = d.b.blocks[0]
	d.b.car.p = bl.p + Vector2(230, 0)
	d.b.car.a = PI
	room.player.p = bl.p - Vector2(60, 0)
	room.player.hp = 9999.0
	d.seq = ["charge"]
	run(5.0, func(): return not d.opened.is_empty())
	ok(not bl.up and str(d.opened.get("k", "")) == "wedged" and float(room.player.hp) > 9990.0, "doukas: he runs up on a rock and sticks (%s)" % str(d.opened))
	ok(d.showing().size() == 3, "doukas: both wheels and the reins can be shot")
	d.snap(d.aim_of("wheel_l"))
	ok(d.b.riding(), "doukas: one wheel holds it up")
	d.snap(d.aim_of("wheel_r"))
	ok(not d.b.riding() and str(d.opened.get("k", "")) == "stagger" and d.b.rams.all(func(r): return r.free), "doukas: not without any, and the animals run")
	run(12.0, func(): return d.phase == 1 and d.ph == "fight")
	ok(d.phase == 1 and d.ph == "fight" and d.b.SPEED > 0.0, "doukas: then he is on foot, however little it cost him")
	ok(d.b.rams.all(func(r): return r.get("away", false)), "doukas: and they are gone")
	# he falls back, and you have to follow
	d.e.hp = float(d.e.max_hp) * 0.34
	d.rest = 99.0
	d.open_up("winded")
	var from: Vector2 = room.player.p
	for k in range(60):
		if d.ph == "fight":
			room.hurt_enemy(d.e, 100.0, room.player.p, false)
	ok(d.ph == "turn" and d.phase == 2, "doukas: the last stage")
	room.player.p = d.b.home_box.get_center()
	run(9.0)
	var c: Vector2 = room.map.platform.c
	ok(d.ph == "turn" and d.at.distance_to(c) < d.b.out_r, "doukas: he waits for you on the platform")
	ok(_walkable(room.player.p, c), "doukas: the walkway is open")
	room.player.p = c + Vector2(40, 40)
	run(1.0, func(): return d.ph == "fight")
	ok(d.ph == "fight" and d.box.has_point(d.at) and d.b.gate2.all(func(r): return room.solids.has(r)), "doukas: and it shuts behind you")
	ok(not room.step_ok(c + Vector2(d.b.out_r - 14.0, 100), c + Vector2(d.b.out_r + 40.0, 100), 7.0), "doukas: nobody walks off its edge")
	# the spear he leaves in the stone
	d.rest = 99.0
	room.player.hp = 9999.0
	d.yaw = d.to_you().angle()
	d.seq = ["plant"]
	run(4.0, func(): return d.b.bared("spear"))
	ok(d.b.bared("spear"), "doukas: it stands there")
	d.snap(d.aim_of("spear"))
	run(2.0)
	ok(not d.b.lance.is_empty() and str(d.b.lance.st) == "down", "doukas: shot down, it doesn't fly home")
	d.stop()
	d.b.reset()
	d.phase = 0
	d.e.hp = d.e.max_hp
	d.new_aims()
	room.player.p = d.box.get_center() + Vector2(0, 90)
	for k in range(3):
		d.open_up("winded" if k > 0 else "wedged")
		for n in range(200):
			if d.ph != "fight" or d.e.dead:
				break
			room.hurt_enemy(d.e, 100.0, room.player.p, false)
		if k == 1:
			run(5.0)
			room.player.p = c
		run(5.0, func(): return d.ph == "fight" or d.e.dead)
	run(4.0)
	ok(d.e.dead and d.ph == "won" and bool(room.objective.done) and not d.b.gate2.any(func(r): return room.solids.has(r)), "doukas falls, and both ways are open")
	leave()

## The cliff top: a way in from your ship, miners outside, and what it is afterwards.
func test_duel_doukas_ground():
	enter("doukas", 31)
	ok(_walkable(room.exit_p, d.box.get_center()), "doukas: you can walk in from the landing pad")
	ok(d.b.blocks.all(func(bl): return room.on_floor(bl.p) if room.has_method("on_floor") else room.floor_at(bl.p)), "doukas: his cover stands on something")
	ok(room.kettle.folk.size() == 6 and not room.kettle.folk.any(func(a): return d.box.has_point(a.p)), "doukas: the miners wait outside")
	leave()
	g.haunts.beat("doukas")
	ok(g.haunts.visit(g.sites.site("kettle")).is_empty() and g.bosses.make("doukas", g.db.system_of(g.haunts.planet("doukas"))).is_empty(), "doukas: he is dead for good")
	g.sites.enter("kettle", 0, {})
	room = g.scenes.mode_node
	room.set_process(false)
	d = room.duel
	run(1.0)
	ok(not d.on() and not room.kettle.team.is_empty() and _walkable(room.exit_p, room.map.platform.c), "the road is open afterwards, all the way to the lookout")
	leave()
