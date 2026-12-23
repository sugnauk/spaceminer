extends RefCounted
## The desert that sings (planets/giants/relay_hunt.gd): the main story's Great
## worm. Both ways to silence the relay, what is kept over a landing, and saves
## from before the mission was there.
## dev: -- --smoke --group=relay

const HUNT := "the_hunt"
const RelayHunt := preload("res://src/planets/giants/relay_hunt.gd")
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
	return [test_relay_ground, test_relay_patrol, test_relay_cut, test_relay_lead, test_relay_again, test_relay_old_saves]

func ok(c: bool, what: String):
	t.ok(c, what)

## On the ground at the relay with the mission taken off the board.
func _land(flags := []) -> Dictionary:
	_leave()
	t.fresh()
	preload("res://src/onfoot/foot_bot.gd").dev_kit(g, "mid")
	g.settings[g.devmode.KEY] = false
	g.S.unlocked = g.db.planets.size()
	for x in [3, 6]:
		if not g.S.hull_owned.has(x):
			g.S.hull_owned.append(x)
	g.story.rec("dead_air").closed = true
	for f in flags:
		g.story.st().flags[f] = true
	var r: Dictionary = g.story.rec(HUNT)
	r.opened = true
	r.step = 3
	g.S.contracts.offers = []
	g.S.contracts.active = []
	g.story.sync()
	var of: Array = g.S.contracts.offers.filter(func(o): return str(o.get("story", "")) == HUNT)
	if of.is_empty() or not g.economy.accept(int(of[0].id)):
		ok(false, "the mission is on the board (%s)" % ("no offer" if of.is_empty() else g.jobs.lock_text(of[0]) + g.story.offer_lock(of[0])))
		return {}
	_enter()
	return of[0]

func _enter():
	if g.scenes.in_mode():
		g.scenes.exit({})
	g.S.current = g.sites.planet_of(g.sites.site("singing_relay"))
	g.sites.enter("singing_relay", 0, {})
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
		for e in sc.enemies:
			if not e.dead and h.drives(e, STEP):
				pass
		h.step(STEP)
		if until.is_valid() and until.call():
			return true
	return false

func _on(o: Dictionary) -> bool:
	return g.S.contracts.active.any(func(x): return int(x.id) == int(o.id))

func test_relay_ground():
	var o := _land()
	if o.is_empty():
		return
	ok(h is RelayHunt and h.phase == "reach" and h.throats.size() == 3 and h.singing() == 3, "you land within hearing of the relay")
	ok(int(o.planet) == int(g.S.current) and str(g.db.systems[g.db.system_of(int(g.S.current))].key) == "haven", "on Pithead, in Haven")
	var Gen := preload("res://src/planets/surface_gen.gd")
	var seen: PackedByteArray = Gen.reach(sc.map, Gen.tile_of(sc.map.spawn))
	for q in [["the breaker", h.breaker], ["the shard", h.cradle], ["the miners' crates", h.stash]] + h.throats.map(func(x): return ["a throat", x.p + Vector2(0, 40)]):
		var c: Vector2i = Gen.tile_of(q[1])
		ok(seen[c.y * Gen.W + c.x] == 1 and not sc.blocked(q[1], 6.0), "you can walk to %s" % q[0])
	var up := INF
	for i in range(sc.map.ramp.size()):
		if sc.map.ramp[i] == 1:
			var d: Vector2 = (Vector2(i % Gen.W, i / Gen.W) + Vector2(0.5, 0.5)) * 24.0 - sc.ramp_p
			if d.y < 0.0:
				up = minf(up, d.length())
	ok(up < 420.0, "a ramp leads up to the sand close to your ship (%d)" % int(up))
	ok(not h.rock(h.breaker).is_empty() and not h.rock(h.cradle).is_empty(), "both stand on rock, where it can't hear you")
	ok(h.throats.all(func(x): return h.rock(x.p).is_empty()), "the throats stand in the sand")
	var n: int = sc.enemies.filter(func(e): return not e.get("bare", false)).size()       # a litter of broodlings counts once
	ok(n == 20 and str(sc.mission.foe) == "husk", "the Vharr hold it (%d of them)" % n)
	for m in ["mast", "mast_x", "dish", "dish_x", "throat", "throat_x", "horn", "cradle", "shard"]:
		if not FileAccess.file_exists("res://assets/voxel/vx_rl_%s.json" % m):
			ok(false, "model %s" % m)
	var Score := preload("res://src/core/score.gd")
	ok(Score.site_piece(sc) == "song", "the forty voices play over it")
	for q in [h.breaker, h.cradle]:
		sc.player.p = q
		sc.update_near()
		ok(sc.near is Dictionary and str(sc.near.get("kind", "")) == "giant" and str(sc.near.ref.key) == ("cut" if q == h.breaker else "take"), str(sc.prompt))
	w.shot({"p": Vector2.ZERO, "v": Vector2.RIGHT, "dmg": 9999.0}, Vector2(10, 0))
	ok(w.hp == w.top, "nothing hurts it while the song has it")
	_leave()

func test_relay_patrol():
	if _land().is_empty():
		return
	var n: int = sc.enemies.size()
	sc.player.p = sc.ramp_p + Vector2(0, 20)
	ok(not _run(8.0, func(): return h.fed), "the patrol marches up and down until you come (%d away)" % int(sc.ramp_p.distance_to(h.column[0].p)))
	sc.player.p = h._spot(0.5, 1.15)
	ok(_run(40.0, func(): return h.fed), "it takes the patrol before your eyes")
	ok(sc.enemies.filter(func(e): return not e.dead).size() < n and float(sc.player.hp) == g.personal.max_hp(), "and not you")
	# standing still in the open it does not hear you, running it does
	sc.enemies.clear()
	_run(6.0)
	w._to("hunt")
	w.cd = 0.0
	w.heard_t = -99.0
	sc.player.p = h.sand_near(h.home_p() + Vector2(120, 150), 40.0)
	sc.player.moving = false
	ok(not _run(12.0, func(): return w.st == "heave"), "stand still on the sand and it goes by")
	sc.player.moving = true
	sc.player.sprint = true
	ok(_run(20.0, func(): return w.st == "path"), "run and it comes up under you")
	sc.player.moving = false
	sc.player.sprint = false
	_leave()

func test_relay_cut():
	var o := _land()
	if o.is_empty():
		return
	var tr: int = g.giants.kills("worm")
	h._baited({"key": "cut", "p": h.breaker})
	ok(h.phase == "wake" and h.singing() == 0 and str(sc.contract.hunt.stage) == "cut", "pull the breaker and the song stops")
	ok(sc.enemies.all(func(e): return e.get("bolt", false)), "the Vharr run for it")
	sc.player.p = h.relay + Vector2(0, 60)
	ok(_run(30.0, func(): return h.phase == "fight"), "and the worm comes for you")
	ok(preload("res://src/core/score.gd").site_piece(sc) == "game", "to the hunt's music")
	_run(12.0)
	ok(sc.enemies.is_empty(), "nobody is left on the sand but you")
	h.phase = "last"
	w.st = "hunt"
	w.line = PackedVector3Array()
	w.changed = true
	w._stand_last()
	w._wound(99999.0, Color.WHITE)
	_run(8.0)
	ok(h.phase == "dead" and str(sc.contract.hunt.way) == "slain", "it dies like any other")
	ok(g.giants.kills("worm") == tr and g.giants.heads().any(func(x): return str(x.name) == "The Undersong"), "its head is yours, the contracts stay as they were")
	sc.check_objective()
	ok(sc.objective.done, "that is the mission")
	var was: float = g.factions.standing("rust")
	g.ground.complete("test")
	ok(not _on(o) and g.story.flag("worm_slain") and not g.story.flag("worm_led") and g.factions.standing("rust") > was, "the Clans hear who did it")
	ok(int(g.story.rec(HUNT).step) == 4, "and the story goes on")
	_leave()

func test_relay_lead():
	var o := _land()
	if o.is_empty():
		return
	h._baited({"key": "take", "p": h.cradle})
	ok(h.phase == "lead" and h.held and h.singing() == 3, "take the shard and it follows you")
	sc.player.p = h.relay + Vector2(0, 50)
	w.cd = 0.0
	ok(not _run(6.0, func(): return w.st == "heave"), "on rock it can't find you")
	for i in range(3):
		var x: Dictionary = h.throats[i]
		var guards: Array = sc.enemies.filter(func(e): return e.p.distance_to(x.p) < 90.0)
		sc.player.p = h.inside(x.p + Vector2(-210 if i != 0 else 210, 30), 20.0)
		sc.aim = (x.p - sc.player.p).normalized()
		if not h.held:
			h.use({"shard": true})
		sc.update_near()
		h.use({"throw": true})
		ok(not h.held and (h.shard.p as Vector2).distance_to(x.p) < 60.0, "thrown by throat %d" % (i + 1))
		ok(_run(40.0, func(): return not x.on), "it comes up for it, and the throat is gone")
		ok(guards.size() >= 4 and guards.any(func(e): return e.dead or not sc.enemies.has(e)), "with its guards")
	ok(h.phase == "over" and str(sc.contract.hunt.way) == "led", "all three silent")
	ok(_run(20.0, func(): return h.shard.is_empty()) and w.st == "path", "it gets its shard")
	_run(25.0)
	ok(h.phase == "over" and w.show_wake < 0.05 and w.st == "hunt", "and goes")
	sc.check_objective()
	ok(sc.objective.done and float(w.hp) == float(w.top), "the mission is done and it lives")
	g.ground.complete("test")
	ok(not _on(o) and g.story.flag("worm_led"), "word gets round")
	g.story.sync()
	var next: Array = g.S.contracts.offers.filter(func(x): return str(x.get("story", "")) == HUNT)
	ok(next.size() == 1 and int(next[0].escorts) == 2, "the pack that comes for the song is one hunter short")
	_leave()

func test_relay_again():
	if _land().is_empty():
		return
	# halfway through leading it, off and back
	h._baited({"key": "take", "p": h.cradle})
	h._break_throat(1)
	h.lost()
	ok(int(sc.contract.hunt.get("tries", 0)) == 0, "leaving before the fight costs nothing")
	_enter()
	ok(h.phase == "lead" and h.held and h.singing() == 2 and not h.throats[1].on and sc.enemies.filter(func(e): return not e.get("bare", false)).size() == 8, "the shard is still yours, and what is down stays down")
	# lost the fight: it can be called again, three times
	_land()
	h._baited({"key": "cut", "p": h.breaker})
	h.to("fight")
	h.lost()
	_enter()
	ok(h.phase == "bait" and sc.enemies.is_empty() and h.singing() == 0 and h.tries_left() == 2, "after a lost fight the relay is as you left it")
	sc.player.p = h.baits[0].p
	sc.update_near()
	ok(sc.near is Dictionary and sc.near.get("ref", {}) == h.baits[0], str(sc.prompt))
	h._baited(h.baits[0])
	ok(h.phase == "wake" and _run(30.0, func(): return h.phase == "fight"), "and the worm can be called up again")
	_leave()

func test_relay_old_saves():
	var from := func(step: int, ask: int, active: Array) -> Dictionary:
		var s := {"story": {"chains": {HUNT: {"step": step, "ask": ask, "branch": -1, "opened": true, "closed": false}}, "flags": {}, "allies": {}},
			"contracts": {"offers": [{"story": HUNT, "sstep": step}], "active": active}}
		g.story.store_migrate(s, 13)
		return s
	var s: Dictionary = from.call(2, -1, [])
	ok(int(s.story.chains[HUNT].step) == 2 and s.contracts.offers.size() == 1, "before it, nothing changes")
	s = from.call(3, -1, [])
	ok(int(s.story.chains[HUNT].step) == 3 and s.contracts.offers.is_empty(), "about to fight the pack: the relay comes first")
	s = from.call(3, -1, [{"story": HUNT, "sstep": 3}])
	ok(int(s.story.chains[HUNT].step) == 4 and int(s.contracts.active[0].sstep) == 4, "fighting it already: carry on")
	s = from.call(4, 3, [])
	ok(int(s.story.chains[HUNT].step) == 5 and int(s.story.chains[HUNT].ask) == 4, "Sketh's question stays Sketh's")
	s = from.call(5, -1, [])
	ok(int(s.story.chains[HUNT].step) == 6, "a finished act stays finished")
	g.story.store_migrate(s, 14)
	ok(int(s.story.chains[HUNT].step) == 6, "once only")
