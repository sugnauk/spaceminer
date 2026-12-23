extends RefCounted
## Company security's specialists (onfoot/foe_company.gd): where they turn
## up, that every move has its frames, and what each does in a fight.
## dev: -- --smoke --group=company

const Company := preload("res://src/onfoot/foe_company.gd")
const STEP := 1.0 / 60.0

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_company_table, test_company_places, test_handler, test_screener, test_hound]

func ok(c: bool, what: String):
	t.ok(c, what)

func _start():
	g.S.current = g.db.capital_planet(1)
	g.settings[g.devmode.KEY] = false

func test_company_table():
	var used := {"handler": ["send", "draw", "shots"], "screener": ["raise", "burst"], "hound": ["crouch", "spring", "pin", "thrown"]}
	var bad: Array = []
	var moves := {}
	for k in used:
		var fr: Array = ["", "_w0", "_w1", "_w2", "_w3", "_fall0", "_fall1", "_down"]
		for mv in used[k]:
			moves[mv] = true
			for f in Company.MOVES[mv].f:
				fr.append(str(f[0]))
			for at in Company.MOVES[mv].at:
				if float(at) > Company.length(mv):
					bad.append("%s lands late" % mv)
		for f in fr:
			if not FileAccess.file_exists("res://assets/voxel/vx_co_%s%s.json" % [k, f]):
				bad.append(k + f)
	for n in ["gundrone", "gundrone_1", "screen", "screen_1", "screen_2"]:
		if not FileAccess.file_exists("res://assets/voxel/vx_co_%s.json" % n):
			bad.append(n)
	ok(bad.is_empty(), "every specialist has its walk, its fall and a frame for each part of every move %s" % str(bad))
	ok(moves.size() == Company.MOVES.size(), "no move goes unused")

func _site(tier: int, seed_v: int, foe := "guard", ty := "core"):
	if g.get("scenes") != null and g.scenes.in_mode():
		g.scenes.exit({})
	g.ground.ensure_mode()
	g.scenes.enter("derelict", {"mission": {"id": "gtest", "type": ty, "illegal": true, "foe": foe, "tier": tier, "seed": seed_v, "name": "Test", "site": "Test", "wi": int(g.S.current), "reward": 1000.0}})
	return g.scenes.mode_node

func _kinds(room) -> Dictionary:
	var n := {}
	for e in room.enemies.duplicate():
		room.company.kind(e)
	for e in room.enemies:
		n[e.co] = int(n.get(e.co, 0)) + 1
	return n

func test_company_places():
	_start()
	var easy := {}
	var hard := {}
	for sd in [3, 7, 11, 19, 23, 31]:
		for ty in ["core", "vault"]:
			easy.merge(_kinds(_site(1, sd, "guard", ty)))
			var n := _kinds(_site(4, sd, "guard", ty))
			hard.merge(n)
			ok(int(n.get("gundrone", 0)) == int(n.get("handler", 0)) * Company.DRONES, "every handler has its drones (%s)" % str(n))
	ok(not easy.has("handler") and not easy.has("screener"), "easy sites have nothing worse than a hound (%s)" % str(easy.keys()))
	ok(["handler", "screener", "hound"].all(func(k): return hard.has(k)), "hard ones bring all three (%s)" % str(hard.keys()))
	ok(_kinds(_site(4, 3, "rust", "clear")).keys() == [""], "nobody else has them")

## An open floor with one of them on it, l away from you.
func _duel(k: String, l: float):
	var room = _site(3, 7)
	room.enemies.clear()
	room.t = 10.0
	room.solids.clear()
	room.covers.clear()
	var r: Rect2i = room.rooms[room.goal_room]
	for i in range(room.rooms.size()):
		if room.rooms[i].size.x > r.size.x:
			r = room.rooms[i]
	var c: Vector2 = (Vector2(r.position) + Vector2(r.size) * 0.5) * 24.0
	room.player.p = c - Vector2(l * 0.5, 0)
	room.player.face = 0.0
	return [room, _put(room, k, c + Vector2(l * 0.5, 0))]

func _put(room, k: String, p: Vector2) -> Dictionary:
	var e: Dictionary = room.spawn_enemy(p, 0, "")
	e.state = "fight"
	if k != "":
		room.company.become(e, k)
	else:
		e.co = ""
	e.face = (room.player.p - e.p).angle()
	e.next = 0.0
	return e

func _life(room) -> float:
	return float(room.player.hp) + float(room.player.shield)

func _run(room, secs: float, until := Callable()) -> Dictionary:
	var seen := {}
	for i in range(int(secs / STEP)):
		room.t += STEP
		for e in room.enemies.duplicate():
			if not e.dead:
				room.step_enemy(e, STEP)
				if e.co != "":
					seen[room.company.frame(e)] = true
		room.step_bullets(STEP)
		room.company.step(STEP)
		if until.is_valid() and until.call():
			break
	return seen

func _behind(e: Dictionary) -> Vector2:
	return e.p - Vector2.from_angle(float(e.face)) * 50.0

func _shoot(room, from: Vector2, at: Vector2, dmg := 5.0):
	var d := (at - from).normalized()
	room.bullets.append({"p": from + d * 12.0, "o": from, "v": d * 420.0, "dmg": dmg, "player": true, "life": 1.0, "col": Color.WHITE})

func test_handler():
	_start()
	var q: Array = _duel("handler", 260.0)
	var room = q[0]
	var e: Dictionary = q[1]
	var hp := _life(room)
	ok(room.company.drones(e).size() == 2 and room.company.drones(e).all(func(o): return room.flies(o)), "a handler has two drones in the air")
	_run(room, 5.0, func(): return _life(room) < hp)
	ok(_life(room) < hp, "they fire at you")
	room.hurt_enemy(room.company.drones(e)[0], 999.0, room.player.p)
	e.next = 0.0
	var seen := _run(room, 3.0, func(): return room.company.drones(e).size() == 2)
	ok(seen.has("_c") and room.company.drones(e).size() == 2, "shoot one down and it sends another")
	room.hurt_enemy(room.company.drones(e)[0], 999.0, room.player.p)
	e.next = 0.0
	_run(room, 3.0)
	ok(room.company.drones(e).size() == 1, "but only once")
	room.player.p = e.p - Vector2(70, 0)
	e.next = 0.0
	seen = _run(room, 1.5)
	ok(seen.has("_g") and seen.has("_a"), "close up it pulls a sidearm")
	room.hurt_enemy(e, 999.0, room.player.p)
	ok(e.dead and room.enemies.all(func(o): return o.dead), "drop the handler and the drones drop")

func test_screener():
	_start()
	var q: Array = _duel("screener", 170.0)
	var room = q[0]
	var e: Dictionary = q[1]
	var c = room.company
	var hp := _life(room)
	var seen := _run(room, 4.0, func(): return _life(room) < hp)
	ok(seen.has("_u") and c.lit(e) and _life(room) < hp, "it puts its screen up and fires through it")
	e.next = 9.0
	var was := float(e.hp)
	room.hurt_enemy(e, 20.0, room.player.p)
	ok(float(e.hp) == was, "your shots don't get through")
	var mate := _put(room, "", e.p + Vector2.from_angle(float(e.face)) * -24.0)
	var mhp := float(mate.hp)
	room.bullets.clear()
	mate.cool = 9.0
	for i in range(4):
		_shoot(room, room.player.p, mate.p)
		for k in range(30):
			room.step_bullets(STEP)
			c.step(STEP)
	ok(float(mate.hp) == mhp, "nor to whoever stands behind it")
	mate.dead = true
	room.hurt_enemy(e, 5.0, e.p + Vector2.from_angle(float(e.face) + 1.4) * 60.0)
	ok(float(e.hp) < was, "from the side they do")
	room.hurt_enemy(e, 1.0, room.player.p, true)
	ok(not c.lit(e), "a blast knocks it out")
	_run(room, 5.0, func(): return c.lit(e))
	ok(c.lit(e), "for a while")
	room.hurt_enemy(e, float(e.max_hp) * 0.26, _behind(e))
	ok(not c.lit(e) and not e.dead, "a few shots in the generator")
	_run(room, 6.0)
	ok(not e.lit, "and it is gone for good")

func test_hound():
	_start()
	var q: Array = _duel("hound", 150.0)
	var room = q[0]
	var e: Dictionary = q[1]
	var c = room.company
	var hp := _life(room)
	var side := 0.0
	room.player.hp = 100.0
	for i in range(600):
		_run(room, STEP * 1.5)
		if str(e.get("cmv", "")) == "crouch":
			side = absf(angle_difference(float(room.player.face), (e.p - room.player.p).angle()))
		if not c.pinned_by().is_empty():
			break
	ok(is_same(c.pinned_by(), e) and side > 1.4, "a hound comes round behind you and jumps on (%.2f)" % side)
	ok(c.pace() < 0.2, "you can hardly move")
	var seen := _run(room, 0.7)
	ok(seen.has("_p1") and _life(room) < hp, "and it bites")
	room.player.roll = 0.2
	_run(room, STEP * 1.5)
	room.player.roll = 0.0
	ok(c.pinned_by().is_empty() and c.pace() == 1.0 and c.frame(e).begins_with("_fall"), "a roll throws it off")
	_run(room, 1.4)
	ok(not e.dead and not e.has("cmv") or str(e.get("cmv", "")) != "thrown", "it gets back up")
	c.last_pin = -99.0
	room.player.hp = 100.0
	_run(room, 9.0, func(): return not c.pinned_by().is_empty())
	ok(not c.pinned_by().is_empty(), "and comes again")
	room.aim = Vector2.from_angle(float(e.on))
	room.melee_cd = 0.0
	room.melee()
	c.step(STEP)
	ok(c.pinned_by().is_empty(), "a strike gets it off too")
