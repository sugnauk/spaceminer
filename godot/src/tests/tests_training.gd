extends RefCounted
## The lesson on your firing range and the loading dock
## (stations/set_piece.gd, training_range.gd, loading_dock.gd).

const FirstJob := preload("res://src/progression/first_job.gd")

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_course, test_dock, test_dock_again]

func ok(c: bool, m: String):
	t.ok(c, m)

func _enter(which: String):
	g.exchange.enter_base()
	ok(g.home.enter_range(which), "into the %s" % which)
	return g.scenes.mode_node

func _run(room, s: float):
	for i in range(ceili(s / 0.05)):
		room._process(0.05)

func _hit(room, e: Dictionary):
	room.hurt_enemy(e, 5.0, room.player.p)

## Can you walk there?
func _way(room, to: Vector2) -> bool:
	var seen := {Vector2i((room.player.p / 12.0).round()): true}
	var open: Array = seen.keys()
	while not open.is_empty():
		var c: Vector2i = open.pop_back()
		if (Vector2(c) * 12.0).distance_to(to) < 20.0:
			return true
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var q: Vector2i = c + d
			if not seen.has(q) and not room.blocked(Vector2(q) * 12.0, 7.0):
				seen[q] = true
				open.append(q)
	return false

func test_course():
	var room = _enter("range")
	ok(room != null and room.now() == "hip" and room.practice(), "the course starts with shooting from the hip")
	var credits := float(g.S.credits)
	var pack: Dictionary = (g.S.loadout as Dictionary).duplicate(true)
	room.hurt_player(50.0, Vector2.ZERO)
	ok(room.player.hp == g.personal.max_hp(), "nothing in there hurts you")
	for k in ["hip", "aim"]:
		ok(room.now() == k and room.left() > 0, "%s has targets up" % k)
		for e in room.mine():
			_hit(room, e)
		_run(room, 1.5)
	ok(room.now() == "reload", "then reloading (%s)" % room.now())
	room.reload()
	_run(room, 4.0)
	ok(room.now() == "vault", "a reload, quick or not, moves on (%s)" % room.now())
	for q in [Vector2(9.0, 14.0), Vector2(17.0, 13.6)]:
		ok(_way(room, q * room.T), "you can walk to the lower lane")
	var low: Array = room.covers.filter(func(c): return c.get_center().y > 13.0 * room.T and c.get_center().x < 20.0 * room.T)
	low = low.filter(func(c): return not room.vaults.ahead(Vector2(c.position.x - 24.0, 15.6 * room.T), Vector2.RIGHT, 60.0).is_empty())
	ok(low.size() >= 2, "both barriers can be vaulted (%d)" % low.size())
	room.vaults.count += 2
	_run(room, 0.1)
	ok(room.now() == "cover", "two barriers vaulted, then cover")
	_hit(room, room.mine()[0])
	_run(room, 1.5)
	ok(room.now() == "cover" and room.left() == 1, "hit without being in cover it comes back up")
	var crate: Rect2 = room.solids.filter(func(c): return c.get_center().distance_to(Vector2(22.6, 14.9) * room.T) < 20.0)[0]
	room.player.p = Vector2(crate.position.x - 50.0, crate.get_center().y)
	room.rolls.begin(Vector2.RIGHT)
	_run(room, 0.8)
	ok(room.tuck.on and room.tucked, "sliding into the crates puts you in cover")
	_hit(room, room.mine()[0])
	_run(room, 0.1)
	ok(room.now() == "door" and room.left() == 2, "then the door")
	ok(room.doorways.list.size() == 1 and room.doorways.shut(room.doorways.list[0]), "which is shut")
	for e in room.mine():
		_hit(room, e)
	_run(room, 0.2)
	ok(room.now() == "done" and room.objective.done and float(g.home.st().range_time) > 0.0, "and the time is kept (%s)" % str(g.home.st().range_time))
	room.leave()
	var base = g.exchange.node
	ok(not g.scenes.in_mode() and base != null and str(base.room_at(base.player.p).get("key", "")) == "range", "leaving puts you back in the range room")
	ok(is_equal_approx(float(g.S.credits), credits) and str(g.S.loadout) == str(pack), "with what you had")

func _dock():
	g.S.guided.ranged = true
	var o: Dictionary = FirstJob.take(g, "dock")
	ok(not o.is_empty(), "the dock job is taken")
	var m: Dictionary = g.ground.active()
	m.picket_done = true
	ok(g.ground.board(), "aboard")
	return [g.scenes.mode_node, o]

func test_dock():
	var d: Array = _dock()
	var room = d[0]
	ok(room.enemies.filter(func(e): return not e.has("dog")).size() == 7 and room.enemies.any(func(e): return e.has("dog")), "seven scavengers and their dog (%d)" % room.enemies.size())
	ok(room.hostages.size() == 1 and room.life != null, "a dockhand, and people with something to do")
	for e in room.enemies:
		ok(not room.blocked(e.p, 3.0) or e.has("life"), "%s stands clear at %s" % [e.get("name", ""), str((e.p / room.T).round())])
	# a fight in the yard is not heard behind the door
	_run(room, 1.0)
	room.alert_near(room.player.p, 4000.0)
	ok(room.enemies.filter(func(e): return e.p.x > 31.0 * room.T and e.state != "patrol").is_empty(), "nobody behind the shut door hears the yard")
	# the kick
	var leaf: Dictionary = room.doorways.list[0]
	room.player.p = Vector2(30.6, 10.4) * room.T
	room.aim = Vector2.RIGHT
	room.player.face = 0.0
	ok(room.doorways.kick() or not room.doorways.shut(leaf), "the door can be kicked in")
	_run(room, 0.4)
	ok(room.enemies.filter(func(e): return float(e.get("stagger", 0.0)) > 0.0).size() >= 3, "and the card players are stunned (%d)" % room.enemies.filter(func(e): return float(e.get("stagger", 0.0)) > 0.0).size())
	# falling costs nothing
	var credits := float(g.S.credits)
	var first: Dictionary = room.enemies[0]
	for i in range(20):
		room.hurt_enemy(first, 500.0, room.player.p)
	room.die()
	_run(room, 2.0)
	ok(g.scenes.in_mode() and not room.dead and room.player.hp == g.personal.max_hp() and first.dead and is_equal_approx(float(g.S.credits), credits), "you get up in the yard, and who you beat stays beaten")
	# not while they shoot, then free
	room.player.p = room.hostages[0].p + Vector2(-20, 6)
	room.update_near()
	ok(not (room.near is Dictionary and str(room.near.kind) == "hostage"), "no cutting loose with guns about")
	for e in room.enemies:
		if not e.dead:
			e.dead = true
	room.update_near()
	ok(room.near is Dictionary and str(room.near.kind) == "hostage", "then you can")
	room.interact()
	_run(room, 2.0)
	ok(room.objective.done and room.exit_p == room.OUT * room.T, "free, and the hatch is the way out")
	room.leave()
	ok(not g.S.contracts.active.any(func(o): return int(o.id) == int(d[1].id)) and g.ground.active().is_empty(), "the job is done")
	ok(float(g.S.credits) > credits, "and paid")

func test_dock_again():
	var room = _enter("loaddock")
	ok(room != null and room.practice() and room.enemies.all(func(e): return bool(e.get("bare", false)) or e.has("dog")), "the dock can be run again, with nothing to take")
	var credits := float(g.S.credits)
	room.hostages[0].following = true
	_run(room, 0.2)
	room.leave()
	ok(g.exchange.node != null and not g.scenes.in_mode() and is_equal_approx(float(g.S.credits), credits), "and pays nothing")
