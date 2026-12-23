extends RefCounted
## The Wreckers (onfoot/foe_wreckers.gd): where they turn up, that every
## move has its frames, and what each specialist does in a fight.
## dev: -- --smoke --group=wreckers

const Wreckers := preload("res://src/onfoot/foe_wreckers.gd")
const STEP := 1.0 / 60.0

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_wrecker_table, test_wrecker_places, test_harpooner, test_sapper, test_burner, test_mortar, test_bike]

func ok(c: bool, what: String):
	t.ok(c, what)

func _start():
	g.S.current = g.db.capital_planet(1)
	g.settings[g.devmode.KEY] = false

func test_wrecker_table():
	var used := {"harpooner": ["stab", "brace", "cast", "haul", "load"], "sapper": ["stab", "plant"], "burner": ["stab", "light", "jet"], "mortar": ["stab", "kneel", "shell", "wait", "pack"], "bike": ["spin"]}
	var bad: Array = []
	var moves := {}
	for k in Wreckers.KINDS:
		var fr: Array = ["", "_fall0", "_fall1", "_down"] + (["_a", "_l", "_r"] if k == "bike" else ["_w0", "_w1", "_w2", "_w3"])
		for mv in used[k]:
			moves[mv] = true
			for f in Wreckers.MOVES[mv].f:
				fr.append(str(f[0]))
			for at in Wreckers.MOVES[mv].at:
				if float(at) > Wreckers.length(mv):
					bad.append("%s lands late" % mv)
		for f in fr:
			if not FileAccess.file_exists("res://assets/voxel/vx_wr_%s%s.json" % [k, f]):
				bad.append(k + f)
	ok(bad.is_empty(), "every specialist has its walk, its fall and a frame for each part of every move %s" % str(bad))
	ok(moves.size() == Wreckers.MOVES.size(), "no move goes unused")

func _site(tier: int, seed_v: int, foe := "wrecker", ty := "clear"):
	if g.get("scenes") != null and g.scenes.in_mode():
		g.scenes.exit({})
	g.ground.ensure_mode()
	g.scenes.enter("derelict", {"mission": {"id": "gtest", "type": ty, "illegal": false, "foe": foe, "tier": tier, "seed": seed_v, "name": "Test", "site": "Test", "wi": int(g.S.current), "reward": 1000.0}})
	return g.scenes.mode_node

func _kinds(room) -> Dictionary:
	var n := {}
	for e in room.enemies:
		var k: String = room.wreckers.kind(e)
		n[k] = int(n.get(k, 0)) + 1
	return n

func test_wrecker_places():
	_start()
	var easy := {}
	var hard := {}
	for sd in [3, 7, 11, 19, 23, 31]:
		for ty in ["clear", "raid", "defend"]:
			easy.merge(_kinds(_site(1, sd, "wrecker", ty)))
			var n := _kinds(_site(4, sd, "wrecker", ty))
			hard.merge(n)
			ok(int(n.get("", 0)) * 2 >= n.values().reduce(func(a, b): return a + b, 0), "at least half of them are the plain crew (%s)" % str(n))
	ok(not easy.has("burner") and not easy.has("mortar"), "easy sites leave out burners and mortars (%s)" % str(easy.keys()))
	ok(["harpooner", "sapper", "burner", "mortar"].all(func(k): return hard.has(k)) and not hard.has("bike"), "hard ones bring everyone but the bikes, which need open ground (%s)" % str(hard.keys()))
	ok(_kinds(_site(4, 3, "bandit")).keys() == [""], "bandits stay bandits")
	var all: Array = g.sites.all()
	var held: Array = all.filter(func(q): return str(q.get("foe", "")) == "wrecker")
	var still: Array = all.filter(func(q): return bool(q.get("wild", false)) and str(q.get("foe", "")) == "bandit")
	ok(not held.is_empty() and not still.is_empty(), "they hold some wild sites and bandits the others (%d and %d)" % [held.size(), still.size()])
	var foes := {}
	for i in range(160):
		foes[str(g.ground.make_offer(false, "rescue").foe)] = true
	ok(foes.has("wrecker") and foes.has("bandit"), "contracts name them too (%s)" % str(foes.keys()))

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
	return [room, _put(room, k, c + Vector2(l * 0.5, 0))]

func _put(room, k: String, p: Vector2) -> Dictionary:
	var e: Dictionary = room.spawn_enemy(p, 0, "")
	room.wreckers.become(e, k)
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
				seen[room.wreckers.frame(e)] = true
		room.step_bullets(STEP)
		room.wreckers.step(STEP)
		if until.is_valid() and until.call():
			break
	return seen

func _behind(e: Dictionary) -> Vector2:
	return e.p - Vector2.from_angle(float(e.face)) * 50.0

func test_harpooner():
	_start()
	var q: Array = _duel("harpooner", 170.0)
	var room = q[0]
	var e: Dictionary = q[1]
	var w = room.wreckers
	var hp := _life(room)
	var seen := _run(room, 5.0, func(): return not w.hooked().is_empty())
	ok(is_same(w.hooked(), e) and seen.has("_c") and _life(room) < hp, "it braces, fires, and has a line in you (%s)" % str(seen.keys()))
	var was: float = room.player.p.distance_to(e.p)
	_run(room, 0.6)
	ok(room.player.p.distance_to(e.p) < was - 25.0, "the line drags you towards it")
	room.player.roll = 0.2
	_run(room, STEP * 2.0)
	room.player.roll = 0.0
	ok(w.hooked().is_empty(), "a roll gets you loose")
	seen = _run(room, 9.0, func(): return not w.hooked().is_empty())
	ok(seen.has("_r") and not w.hooked().is_empty(), "it loads another and does it again")
	var a: float = (e.p - room.player.p).angle()
	for i in range(w.LINE_HP):
		room.bullets.append({"p": room.player.p + Vector2.from_angle(a) * (30.0 + i * 9.0), "v": Vector2.from_angle(a) * 300.0, "dmg": 0.1, "player": true, "life": 0.05, "col": Color.WHITE})
	_run(room, STEP * 3.0)
	ok(w.hooked().is_empty(), "so do two rounds down the line")
	room.player.p = e.p - Vector2(60, 0)
	_go_haul(room, e)
	hp = _life(room)
	seen = _run(room, 3.0, func(): return _life(room) < hp)
	ok(seen.has("_b0") and _life(room) < hp, "let it reel you in and it stabs you")

func _go_haul(room, e: Dictionary):
	e.line = 9
	room.wreckers._go(e, "haul")

func test_sapper():
	_start()
	var q: Array = _duel("sapper", 170.0)
	var room = q[0]
	var e: Dictionary = q[1]
	var w = room.wreckers
	var c: Vector2 = room.player.p + Vector2(34, 0)
	room.covers.append(Rect2(c - Vector2(7, 16), Vector2(14, 32)))
	room.props.append(["vx_int_cover_barricade", c, 0.0, room.RUST_SLOT, 0.0, c.y])
	var seen := _run(room, 6.0, func(): return not w.charges.is_empty())
	ok(seen.has("_p") and not w.charges.is_empty() and w.charges[0].p.distance_to(c) < 50.0, "a sapper sets its charge at the cover you are behind")
	var hp := _life(room)
	_run(room, 2.2, func(): return w.charges.is_empty())
	ok(room.covers.is_empty() and _life(room) < hp, "it goes off and the cover is gone")
	ok(not e.dead and e.p.distance_to(c) > 40.0, "the sapper is clear by then")
	var o := _put(room, "harpooner", e.p + Vector2(20, 0))
	hp = float(o.hp)
	room.hurt_enemy(e, float(e.max_hp) * 0.1, _behind(e))
	ok(not e.dead, "one light shot in the pack is not enough")
	room.hurt_enemy(e, float(e.max_hp) * 0.2, _behind(e))
	ok(e.dead and float(o.hp) < hp, "a few set it off, and catch whoever is close")

func test_burner():
	_start()
	var q: Array = _duel("burner", 110.0)
	var room = q[0]
	var e: Dictionary = q[1]
	var w = room.wreckers
	var hp := _life(room)
	var seen := _run(room, 6.0, func(): return str(e.get("wmv", "")) == "" and _life(room) < hp)
	ok(seen.has("_c") and seen.has("_a") and _life(room) < hp and not w.fires.is_empty(), "it lights up, burns you and leaves the floor on fire (%d)" % w.fires.size())
	e.dead = true
	room.player.p = w.fires.back().p
	hp = _life(room)
	_run(room, 0.9)
	ok(_life(room) < hp, "standing in it burns")
	_run(room, 5.0)
	ok(w.fires.is_empty(), "it goes out")
	e = _put(room, "burner", room.player.p + Vector2(160, 0))
	var front: Vector2 = e.p * 2.0 - _behind(e)
	room.hurt_enemy(e, float(e.max_hp) * 0.5, front)
	ok(not e.dead, "from in front it takes a shot like anyone")
	room.hurt_enemy(e, float(e.max_hp) * 0.4, _behind(e))
	ok(e.dead and not w.fires.is_empty(), "the tanks on its back burst")

func test_mortar():
	_start()
	var q: Array = _duel("mortar", 190.0)
	var room = q[0]
	var e: Dictionary = q[1]
	var w = room.wreckers
	var c: Vector2 = room.player.p + Vector2(16, 0)
	room.covers.append(Rect2(c - Vector2(6, 14), Vector2(12, 28)))
	var hp := _life(room)
	var seen := _run(room, 4.0, func(): return not w.shells.is_empty())
	ok(seen.has("_k") and seen.has("_c") and not w.shells.is_empty() and w.shells[0].p1.distance_to(room.player.p) < 16.0, "it kneels and drops a shell on you, cover or not")
	_run(room, 6.0, func(): return _life(room) < hp)
	ok(_life(room) < hp, "stay in the ring and it hurts")
	room.player.p = e.p - Vector2(60, 0)
	_run(room, 3.0, func(): return str(e.get("wmv", "")) == "pack")
	ok(str(e.get("wmv", "")) == "pack", "get close and it has to pack up")
	_run(room, 1.0, func(): return not e.has("wmv"))
	var n: int = w.shells.size()
	_run(room, 1.5)
	ok(w.shells.size() <= n and not str(e.get("wmv", "")) in ["kneel", "shell"], "it can't fire with you on top of it")

func test_bike():
	_start()
	if g.scenes.in_mode():
		g.scenes.exit({})
	var st: Dictionary = g.sites.all().filter(func(q): return str(q.get("foe", "")) == "wrecker" and str(q.kind) == "ore")[0]
	g.S.current = g.sites.planet_of(st)
	g.sites.enter(str(st.key), 0, {})
	var room = g.sites.scene()
	var w = room.wreckers
	room.enemies.clear()
	room.covers.clear()
	room.solids.clear()
	room.player.hp = 9999.0
	var e := _put(room, "bike", room.clear_spot(room.player.p + Vector2(200, 60)))
	e.next = 2.5
	var hp := _life(room)
	var far := 0.0
	var turned := 0.0
	for i in range(int(9.0 / STEP)):
		var was := float(e.face)
		var p: Vector2 = e.p
		_run(room, STEP * 1.5)
		turned += absf(angle_difference(was, float(e.face)))
		far += e.p.distance_to(p)
	ok(far > 700.0 and turned > 5.0, "a bike keeps moving and circles you (%.0f wu, %.1f turned)" % [far, turned])
	ok(_life(room) < hp, "and comes in with its guns")
	room.hurt_enemy(e, float(e.max_hp) * 0.4, _behind(e))
	ok(not e.dead and str(e.get("wmv", "")) == "spin", "an engine shot out sends it spinning")
	var seen := _run(room, 2.0, func(): return e.dead)
	ok(e.dead and seen.has("_s2"), "and that is the end of it")
