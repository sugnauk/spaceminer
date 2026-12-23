extends RefCounted
## The hill that walks (planets/giants/hill_walk.gd): the Hillback of the side
## story Higher Ground. The village, the herding, both ends, and what is kept
## over a landing. dev: -- --smoke --group=walk

const TALE := "higher_ground"
const HillWalk := preload("res://src/planets/giants/hill_walk.gd")
const STEP := 1.0 / 60.0

var t
var g
var sc
var h
var w

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_walk_ground, test_walk_doors, test_walk_late, test_walk_calm, test_walk_rope, test_walk_fence, test_walk_home, test_walk_fight, test_walk_temper]

func ok(c: bool, what: String):
	t.ok(c, what)

## On the ground at Barrow Hill with the mission taken off the board.
func _land() -> Dictionary:
	_leave()
	t.fresh()
	preload("res://src/onfoot/foot_bot.gd").dev_kit(g, "mid")
	g.settings[g.devmode.KEY] = false
	g.S.unlocked = g.db.planets.size()
	for x in [3, 6]:
		if not g.S.hull_owned.has(x):
			g.S.hull_owned.append(x)
	var r: Dictionary = g.story.rec(TALE)
	r.opened = true
	r.step = 2
	g.S.contracts.offers = []
	g.S.contracts.active = []
	g.story.sync()
	var of: Array = g.S.contracts.offers.filter(func(o): return str(o.get("story", "")) == TALE)
	if of.is_empty() or not g.economy.accept(int(of[0].id)):
		ok(false, "the mission is on the board (%s)" % ("no offer" if of.is_empty() else g.jobs.lock_text(of[0]) + g.story.offer_lock(of[0])))
		return {}
	_enter()
	return of[0]

func _enter():
	if g.scenes.in_mode():
		g.scenes.exit({})
	g.S.current = g.sites.planet_of(g.sites.site("barrow_hill"))
	g.sites.enter("barrow_hill", 0, {})
	sc = g.sites.scene()
	sc.pfly = null
	h = sc.giant
	w = h.beast

func _leave():
	if g.scenes.in_mode():
		g.scenes.exit({})
	g.ground.st().active = {}

func _run(secs: float, until := Callable()) -> bool:
	for i in range(int(secs / STEP)):
		sc.t += STEP
		h.step(STEP)
		if until.is_valid() and until.call():
			return true
	return false

func _on(o: Dictionary) -> bool:
	return g.S.contracts.active.any(func(x): return int(x.id) == int(o.id))

## Everybody out, the hill up and strolling.
func _up() -> Dictionary:
	var o := _land()
	if o.is_empty():
		return o
	sc.player.p = sc.ramp_p
	for i in range(3):
		h._knock(i)
	ok(_run(24.0, func(): return w.st == "roam"), "the hill gets up and walks (%s)" % w.st)
	sc.player.hp = g.personal.max_hp()
	return o

func _freed() -> Dictionary:
	var o := _up()
	if not o.is_empty():
		for a in h.folk:
			if a.st == "ride":
				h._off(a, 0.0)
		h._all_down()
	return o

func test_walk_ground():
	var o := _land()
	if o.is_empty():
		return
	ok(h is HillWalk and h.phase == "doors" and w.st == "sleep" and h.at_home() == 3, "you land by a village on a hill, three doors shut")
	ok(str(g.db.systems[g.db.system_of(int(g.S.current))].key) == "free_port" and "3/3" in str(o.cname), str(o.cname))
	var Gen := preload("res://src/planets/surface_gen.gd")
	var seen: PackedByteArray = Gen.reach(sc.map, Gen.tile_of(sc.map.spawn))
	var list: Array = [["the hunters' horn", h.baits[0].p], ["the switch", h.switch + Vector2(0, 24)], ["the long horn", h.long_horn + Vector2(0, 26)]]
	for x in h.homes:
		list.append(["a door", x.door])
	for q in h.horns:
		list.append(["a horn", q + Vector2(0, 24)])
	for q in list:
		var c: Vector2i = Gen.tile_of(q[1])
		ok(seen[c.y * Gen.W + c.x] == 1 and not sc.blocked(q[1], 6.0), "you can walk to %s" % q[0])
	sc.player.p = h.homes[1].door
	sc.update_near()
	ok(sc.near is Dictionary and str(sc.near.ref.key) == "door", str(sc.prompt))
	for m in ["horn", "horn_long", "fence", "fence_x", "wire", "switch", "switch_x", "ladder", "peg"]:
		ok(FileAccess.file_exists("res://assets/voxel/vx_hv_%s.json" % m), "model %s" % m)
	for q in w.HOUSES:
		ok(FileAccess.file_exists("res://assets/voxel/%s.json" % q[0]), "model %s" % q[0])
	ok(sc.enemies.is_empty() and h.folk.size() == 12, "nobody to fight here, %d settlers" % h.folk.size())
	w._strike("head", 9999.0)
	w._wound(9999.0)
	ok(w.hp == w.top, "nothing hurts it yet")
	_leave()
	if not _land().is_empty():
		g.story.st().flags["hill_told"] = true
		_enter()
		ok(h.at_home() == 2, "told in time, one household has already gone")
	_leave()

func test_walk_doors():
	if _land().is_empty():
		return
	for i in range(3):
		sc.player.p = h.homes[i].door
		sc.update_near()
		h.use(sc.near)
		ok(_run(3.0, func(): return h.homes[i].out), "they answer door %d" % (i + 1))
	ok(h.at_home() == 0 and h.rise_t <= h.SOON and h.told.has("all"), "all out, and the hill can feel it")
	sc.player.p = sc.ramp_p
	ok(_run(12.0, func(): return h.phase == "walk"), "it gets up")
	ok(_run(30.0, func(): return not h.folk.any(func(a): return a.st in ["home", "run"])), "they all reach your ship")
	_run(12.0, func(): return h.told.has("up"))
	ok(h.folk.filter(func(a): return a.st == "ride").size() == 2 and h.told.has("up"), "and two are still on its back")
	_leave()

func test_walk_late():
	if _land().is_empty():
		return
	sc.player.p = h.hill_p() + Vector2(0, 330)
	ok(_run(h.RISE + 2.0, func(): return h.phase == "walk"), "it won't wait for you")
	ok(h.at_home() == 0 and h.told.has("late"), "whoever was left runs for it")
	_leave()

func test_walk_calm():
	if _up().is_empty():
		return
	var lo: Vector2 = w.p
	var hi: Vector2 = w.p
	for i in range(60):
		_run(1.0)
		lo = lo.min(w.p)
		hi = hi.max(w.p)
	ok(w.up() and hi.x - lo.x > 150.0, "it strolls about (%d x %d)" % [int(hi.x - lo.x), int(hi.y - lo.y)])
	ok(lo.x > h.fence_x and w.hp == w.top, "and keeps inside the fence")
	ok(h.standing() >= 1, "%d houses left after a minute of it" % h.standing())
	w._annoy(20.0)
	ok(h.told.has("shot") and w.up(), "shoot at it with people up there and you hear about it")
	_leave()

func test_walk_rope():
	if _up().is_empty():
		return
	var q: Vector2 = h.horns[1]
	sc.player.p = h.hunters + Vector2(0, 24)
	sc.update_near()
	ok(not sc.near is Dictionary or str(sc.near.get("ref", {}).get("key", "")) != "hunters", "no fight while they're up there: %s" % sc.prompt)
	sc.player.p = q + Vector2(0, 24)
	sc.update_near()
	ok(sc.near is Dictionary and str(sc.near.ref.key) == "horn", str(sc.prompt))
	h._baited(sc.near.ref)
	ok(w.st == "come", "it hears the horn")
	ok(_run(40.0, func(): return w.low()), "comes, and lies down to listen (%s)" % w.st)
	ok(w.p.distance_to(q) < 420.0, "%d units off" % int(w.p.distance_to(q)))
	var at: Vector2 = w.rope_p()
	ok(not sc.blocked(at, 5.0) and h.field.grow(60.0).has_point(at), "you can stand under it")
	sc.player.p = at
	sc.update_near()
	ok(sc.near is Dictionary and str(sc.near.ref.key) == "rope", str(sc.prompt))
	h._baited(sc.near.ref)
	ok(_run(12.0, func(): return h.freed) and w.st == "listen", "two people come down a rope, and it lies still for them")
	ok(h.told.has("down") and bool(sc.contract.hunt.freed), "both safe")
	_enter()
	ok(h.phase == "walk" and h.freed and w.st == "roam" and h.at_home() == 0, "land again and it is all as you left it")
	_leave()

func test_walk_fence():
	if _freed().is_empty():
		return
	sc.player.p = h.long_horn + Vector2(0, 26)
	h._blow(h.long_horn, true)
	ok(_run(60.0, func(): return w.st == "balk"), "the live fence turns it back")
	ok(h.told.has("fence") and w.p.x > h.fence_x, "it stays inside")
	ok(_run(20.0, func(): return w.st == "roam"), "and calms down")
	_leave()

func test_walk_home():
	var o := _freed()
	if o.is_empty():
		return
	sc.player.p = h.switch + Vector2(0, 24)
	sc.update_near()
	h._baited(sc.near.ref)
	ok(not h.fence_on, "the fence is off")
	sc.player.p = h.long_horn + Vector2(0, 26)
	sc.update_near()
	h._baited(sc.near.ref)
	ok(_run(70.0, func(): return h.phase == "over"), "the long horn leads it home (%s)" % w.st)
	ok(h.posts.any(func(x): return x.down) and w.st == "sleep" and w.p.distance_to(h.trail_bed()) < 80.0, "through the fence, and down where the trail is")
	ok(w.lift < 6.0 and w._sunk() == 0.0, "it is a hill again")
	sc.check_objective()
	ok(sc.objective.done and str(sc.contract.hunt.way) == "led", "that is the mission")
	_enter()
	ok(h.phase == "over" and w.st == "sleep" and w.p.distance_to(h.trail_bed()) < 5.0, "land again and it still sleeps")
	var was: float = g.orgs.value("meridian")
	var kills: int = g.giants.kills("hill")
	g.ground.complete("test")
	ok(not _on(o) and g.story.flag("hill_walks") and not g.story.flag("hill_dead") and g.orgs.value("meridian") > was and g.giants.kills("hill") == kills, "the Institute hears of it")
	_leave()

func test_walk_fight():
	var o := _freed()
	if o.is_empty():
		return
	var kills: int = g.giants.kills("hill")
	sc.player.p = h.hunters + Vector2(0, 24)
	sc.update_near()
	ok(sc.near is Dictionary and str(sc.near.ref.key) == "hunters", str(sc.prompt))
	h._baited(sc.near.ref)
	ok(h.phase == "wake" and w.st == "rouse", "it takes you for a rival")
	ok(_run(20.0, func(): return h.phase == "fight"), "and it comes for you (%s)" % w.st)
	ok(w.built.is_empty(), "the houses are off its back")
	_run(2.0)
	ok(w.litter.size() == w.HOUSES.size() and preload("res://src/core/score.gd").site_piece(sc) == "game", "and lie in the grass: from here on it is a hunt")
	h.lost()
	_enter()
	ok(h.phase == "bait" and h.tries_left() == 2 and w.st == "sleep" and w.built.is_empty(), "lose, and it lies down again")
	sc.player.p = h.baits[0].p
	sc.update_near()
	h._baited(sc.near.ref)
	ok(h.phase == "wake" and _run(30.0, func(): return h.phase == "fight"), "and the horn calls it out again")
	w.hp = 1.0
	h.phase = "last"
	w.changed = true
	w._wound(99999.0)
	_run(8.0)
	ok(h.phase == "dead" and str(sc.contract.hunt.way) == "slain", "it dies like any other")
	ok(g.giants.kills("hill") == kills, "the contracts stay as they were")
	sc.check_objective()
	g.ground.complete("test")
	ok(not _on(o) and g.story.flag("hill_dead"), "and the village hears it")
	_leave()

func test_walk_temper():
	if _freed().is_empty():
		return
	sc.player.p = w.p + Vector2(0, 300)
	w._annoy(w.ANGER * 0.5)
	ok(h.phase == "walk", "it puts up with some of it")
	w._annoy(w.ANGER)
	ok(h.phase == "wake" and _run(20.0, func(): return h.phase == "fight"), "shoot at it for long and you have your fight")
	_leave()
