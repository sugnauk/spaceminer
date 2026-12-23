extends RefCounted
## Small stories left behind in places (stations/site_tale.gd): each has its
## words, models and layout, fits real sites with every clue in reach, reads
## in any order, is kept in Records once and leaves the job alone.

const SiteTale := preload("res://src/stations/site_tale.gd")
const JOB := {"derelict": "clear", "bunker": "raid", "facility": "core", "outpost": "defend", "cave": "bounty"}
var t
var g
var h

func _init(tests):
	t = tests
	g = tests.g
	h = preload("res://src/tests/tests_missions.gd").new(tests)

func suites() -> Array:
	return [test_words, test_fit, test_read]

func ok(c: bool, what: String):
	t.ok(c, what)

func _go(key, where: String, seed_v: int) -> Variant:
	if g.scenes.mode != "":
		g.scenes.exit({})
	g.S.current = 0
	g.S.worlds[0].warships = []
	return h._board(JOB[where], seed_v, {"dil": null, "mtwist": null, "run": null, "named": null, "bonus": null, "tale": key, "tale_seen": null, "wild": -1})

func test_words():
	var there := func(nm): return FileAccess.file_exists("res://assets/voxel/%s.json" % nm)
	for r in g.db.data.TALES:
		var k := str(r.key)
		ok(SiteTale.SETS.has(k) and SiteTale.SETS[k].clues.size() == r.clues.size(), "%s: a layout with a spot for each clue" % k)
		ok(r.clues.all(func(c): return there.call(str(c[1]))) and SiteTale.SETS[k].put.all(func(q): return there.call(str(q[0]))), "%s: every model is there" % k)
		ok(g.codex.entry("tale_" + k).get("cat", "") == "tales", "%s: Records has a page for it" % k)
	ok(SiteTale.SETS.size() == g.db.data.TALES.size(), "no layout without a story")

func test_fit():
	for r in g.db.data.TALES:
		for where in r.where:
			var fits := 0
			for i in range(5):
				var room = _go(str(r.key), str(where), 311 + i * 97)
				if not SiteTale.on(room):
					continue
				fits += 1
				for c in room.tale.clues:
					var at: Vector2 = room.clear_spot(c)
					var way: Array = room.foot_path(room.exit_p, at)
					ok(at.distance_to(c) < 24.0 and not room.blocked(at, 6.0) and way.size() > 2, "%s (seed %d): you can stand at %s and get there" % [r.key, room.mission.seed, c - room.tale.at])
			ok(fits >= 2, "%s fits %d of 5 sites (%s)" % [r.key, fits, where])

func test_read():
	var room = null
	for i in range(12):
		room = _go("late", "derelict", 311 + i * 97)
		if SiteTale.on(room):
			break
	ok(SiteTale.on(room), "a station with the laid table")
	for e in room.enemies:
		e.dead = true
	var pay := float(room.mission.reward)
	for i in [2, 0, 1]:
		room.player.p = room.tale.clues[i]
		room.update_near()
		ok(room.near != null and str(room.near.kind) == "tale" and int(room.near.i) == i, "clue %d is offered where it stands" % i)
		ok(not g.codex.is_unlocked("tale_late"), "not whole before the last clue")
		room.interact()
		ok(room.tale.has("card"), "and opens a card")
	ok(g.codex.is_unlocked("tale_late") and room.tale.card.story == "The fourth place", "all three read, in any order: it is in Records")
	ok(is_equal_approx(float(room.mission.reward), pay), "the job is as it was")
	room.player.p = room.exit_p
	SiteTale.step(room, 0.1)
	ok(not room.tale.has("card"), "walking off puts the card away")
	ok(not SiteTale.pool(room).any(func(r): return str(r.key) == "late"), "a finished story never turns up again")
	ok(SiteTale._seen(room, 1) and str(room.mission.tale) == "late", "but it still stands where you found it")
