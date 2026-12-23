extends RefCounted
## Old security machines (onfoot/foe_robots.gd): where they turn up, that
## every move has its frames, and what each does in a fight.
## dev: -- --smoke --group=robots

const Robots := preload("res://src/onfoot/foe_robots.gd")
const Sites := preload("res://src/planets/wilds.gd")
const STEP := 1.0 / 60.0

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_robot_table, test_robot_places, test_warden, test_ticks, test_arc_pair, test_mender, test_breaker]

func ok(c: bool, what: String):
	t.ok(c, what)

func _start():
	g.S.current = g.db.capital_planet(1)
	g.settings[g.devmode.KEY] = false

func test_robot_table():
	var used := {"warden": ["open", "burst", "spent", "rise"], "tick": ["gather", "hop"], "arc": ["charge", "live", "zap", "rise"], "mender": ["mend"], "breaker": ["ram", "vent", "rise"]}
	var bad: Array = []
	var moves := {}
	for k in Robots.KINDS:
		var fr: Array = ["", "_w0", "_w1", "_w2", "_w3"] + (["_r"] if k == "tick" else ["_fall0", "_fall1", "_down"]) + (["_a0", "_a1", "_a2", "_a3"] if k == "arc" else [])
		for mv in used[k]:
			moves[mv] = true
			for f in Robots.MOVES[mv].f:
				fr.append(str(f[0]))
			for at in Robots.MOVES[mv].at:
				if float(at) > Robots.length(mv):
					bad.append("%s lands late" % mv)
		for f in fr:
			if not FileAccess.file_exists("res://assets/voxel/vx_rb_%s%s.json" % [k, f]):
				bad.append(k + f)
	ok(bad.is_empty(), "every robot has its walk, its wreck and a frame for each part of every move %s" % str(bad))
	ok(moves.size() == Robots.MOVES.size(), "no move goes unused")

func _site(tier: int, seed_v: int, foe := "machine", ty := "clear"):
	if g.get("scenes") != null and g.scenes.in_mode():
		g.scenes.exit({})
	g.ground.ensure_mode()
	g.scenes.enter("derelict", {"mission": {"id": "gtest", "type": ty, "illegal": false, "foe": foe, "tier": tier, "seed": seed_v, "name": "Test", "site": "Test", "wi": int(g.S.current), "reward": 1000.0}})
	return g.scenes.mode_node

func _kinds(room) -> Dictionary:
	var n := {}
	for e in room.enemies:
		var k: String = room.robots.kind(e)
		n[k] = int(n.get(k, 0)) + 1
	return n

func test_robot_places():
	_start()
	var easy := {}
	var hard := {}
	for sd in [3, 7, 11, 19, 23]:
		for ty in ["clear", "raid"]:
			easy.merge(_kinds(_site(1, sd, "machine", ty)))
			var room = _site(4, sd, "machine", ty)
			var n := _kinds(room)
			hard.merge(n)
			ok(int(n.get("", 0)) == room.enemies.filter(func(e): return str(e.role) in ["drone", "turret"]).size(), "nobody but robots and drones holds the place (%s)" % str(n))
			ok(int(n.get("arc", 0)) % 2 == 0 and room.enemies.all(func(e): return e.bot != "arc" or room.robots.mate(e).bot == "arc"), "arc sentries come in pairs")
	ok(not easy.has("mender") and not easy.has("breaker"), "easy sites leave out menders and breakers (%s)" % str(easy.keys()))
	ok(Robots.KINDS.keys().all(func(k): return hard.has(k)), "hard ones bring every kind (%s)" % str(hard.keys()))
	ok(_kinds(_site(4, 3, "guard")).keys() == [""], "guards stay guards")
	var left: Array = g.sites.all().filter(func(q): return str(q.get("foe", "")) == "machine")
	ok(not left.is_empty() and left.all(func(q): return str(q.kind) == "ore"), "some abandoned workings on planets have them too (%d)" % left.size())

## An open floor with one robot on it, l away from you.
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
	return [room, _put(room, k, c + Vector2(l * 0.5, 0))]

func _put(room, k: String, p: Vector2) -> Dictionary:
	var e: Dictionary = room.spawn_enemy(p, 0, "")
	e.bare = true                    # a tick alone
	room.robots.become(e, k)
	e.state = "fight"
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
				seen[room.robots.frame(e)] = true
		room.step_bullets(STEP)
		room.robots.step(STEP)
		if until.is_valid() and until.call():
			break
	return seen

func _hit(room, e: Dictionary, from: Vector2) -> float:
	var was := float(e.hp)
	room.hurt_enemy(e, 10.0, from)
	return was - float(e.hp)

func test_warden():
	_start()
	var q: Array = _duel("warden", 180.0)
	var room = q[0]
	var e: Dictionary = q[1]
	var front: Vector2 = e.p + Vector2.from_angle(float(e.face)) * 60.0
	ok(_hit(room, e, front) < 1.5, "a shut warden barely feels a shot")
	var hp := _life(room)
	var seen := _run(room, 6.0, func(): return str(e.get("rmv", "")) == "spent")
	ok(seen.has("_o0") and seen.has("_o") and seen.has("_a") and _life(room) < hp, "it opens its doors and fires (%s)" % str(seen.keys()))
	front = e.p + Vector2.from_angle(float(e.face)) * 60.0
	ok(_hit(room, e, front) > 15.0 and _hit(room, e, e.p * 2.0 - front) < 6.0, "open, its core takes far more than its back")
	_run(room, 3.0, func(): return not e.has("rmv"))
	ok(_hit(room, e, front) < 1.5, "and it shuts again")
	e.stagger = 0.5
	ok(room.robots.open(e) and room.robots.frame(e) == "_o", "a knock swings the doors open")

func test_ticks():
	_start()
	var q: Array = _duel("tick", 70.0)
	var room = q[0]
	var e: Dictionary = q[1]
	var hp := _life(room)
	_run(room, 4.0, func(): return e.has("on"))
	ok(e.has("on") and _life(room) == hp, "a tick jumps onto you")
	room.player.roll = 0.2
	room.robots.step(STEP)
	room.player.roll = 0.0
	ok(not e.has("on") and not e.dead, "a roll throws it off")
	room.player.p = e.p + Vector2(-120, 0)
	_run(room, 2.0, func(): return e.dead)
	ok(e.dead and _life(room) == hp, "it goes off where it fell")
	e = _put(room, "tick", room.player.p + Vector2(50, 0))
	_run(room, 4.0, func(): return e.dead)
	ok(e.dead and _life(room) < hp, "left on you, it hurts")
	room.enemies.clear()
	for i in range(3):
		_put(room, "tick", room.player.p + Vector2(130 + i * 24, 0))
	var w := _put(room, "mender", room.player.p + Vector2(150, 20))
	var was := float(w.hp)
	room.hurt_enemy(room.enemies[0], 50.0, room.player.p)
	for i in range(40):
		room.robots.step(STEP)
	ok(room.enemies.slice(0, 3).all(func(o): return o.dead) and float(w.hp) < was, "shooting one sets off the rest, and hurts the other robots")

func test_arc_pair():
	_start()
	var q: Array = _duel("arc", 140.0)
	var room = q[0]
	var a: Dictionary = q[1]
	var b := _put(room, "arc", room.player.p + Vector2(60, 60))
	a.mate = b.n
	b.mate = a.n
	var hp := _life(room)
	var seen := _run(room, 9.0, func(): return _life(room) < hp)
	ok(seen.has("_c") and str(a.get("rmv", "")) == "live" and str(b.get("rmv", "")) == "live" and _life(room) < hp, "a pair strings lightning between them and carries it over you (%s)" % str(seen.keys()))
	hp = _life(room)
	room.player.roll = 0.2
	room.robots._jolt(a, b.p)
	room.player.roll = 0.0
	ok(_life(room) == hp, "you can roll through it")
	b.hp = 0.5
	room.hurt_enemy(b, 20.0, room.player.p)
	room.step_enemy(a, STEP)
	ok(b.dead and not a.has("rmv"), "drop either and it stops")
	seen = _run(room, 9.0, func(): return _life(room) < hp)
	ok(_life(room) < hp, "one left alone comes in close to shock you")

func test_mender():
	_start()
	var q: Array = _duel("mender", 260.0)
	var room = q[0]
	var m: Dictionary = q[1]
	var w := _put(room, "warden", m.p + Vector2(-60, 20))
	w.erase("bare")
	room.hurt_enemy(w, 9999.0, room.player.p)
	ok(w.dead, "a warden goes down")
	var seen := _run(room, 9.0, func(): return not w.dead)
	ok(not w.dead and seen.has("_a") and seen.has("_b") and float(w.hp) <= float(w.max_hp) * 0.5, "a mender welds it back up, at half strength")
	ok(not room.drops.any(func(d): return d.get("wreck", -1) == int(w.n)), "what it dropped goes back with it")
	var left: Array = w.kept
	room.hurt_enemy(w, 9999.0, room.player.p, true)
	room.hurt_enemy(w, 9999.0, room.player.p, true)
	ok(w.dead and (left.is_empty() or room.drops.any(func(d): return is_same(d.items, left))), "and drops again, no more than before")
	_run(room, 6.0)
	ok(w.dead, "it only works once")

func test_breaker():
	_start()
	var q: Array = _duel("breaker", 150.0)
	var room = q[0]
	var e: Dictionary = q[1]
	var c: Vector2 = room.player.p + Vector2(30, 0)
	room.covers.append(Rect2(c - Vector2(16, 7), Vector2(32, 14)))
	room.props.append(["vx_int_cover_barricade", c, 0.0, room.RUST_SLOT, 0.0, c.y])
	var n: int = room.props.size()
	var seen := _run(room, 9.0, func(): return room.covers.is_empty())
	ok(seen.has("_s0") and room.covers.is_empty() and room.props.size() == n - 1, "a breaker flattens the cover in front of you")
	var hp := _life(room)
	_run(room, 9.0, func(): return _life(room) < hp)
	ok(_life(room) < hp, "and then you")
	_run(room, 2.0, func(): return str(e.get("rmv", "")) == "vent")
	var f := Vector2.from_angle(float(e.face)) * 50.0
	ok(_hit(room, e, e.p - f) > 20.0 and _hit(room, e, e.p + f) < 6.0, "its vents glow after a swing: that is where to hit it")
	room.cargo.append({"i": 0, "p": c, "k": "cargo:ore:0", "n": 2, "size": "1x1", "tagged": false, "gone": false})
	room.covers.append(Rect2(c - Vector2(9, 7), Vector2(18, 14)))
	ok(room.robots.smash(c, 30.0) == 0, "cargo you could haul home is left alone")
