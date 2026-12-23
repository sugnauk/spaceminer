extends RefCounted
## What the shaft woke (planets/giants/lake_hunt.gd): the Ice kraken of the
## side story The White Ravager. Both ways to make the lake quiet, what is kept
## over a landing, and saves from before the mission was there.
## dev: -- --smoke --group=lake

const TALE := "white_ravager"
const LakeHunt := preload("res://src/planets/giants/lake_hunt.gd")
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
	return [test_lake_ground, test_lake_white, test_lake_steps, test_lake_knock, test_lake_quiet, test_lake_fire, test_lake_again, test_lake_old_saves]

func ok(c: bool, what: String):
	t.ok(c, what)

## On the ground at the lake with the mission taken off the board.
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
	g.S.current = g.sites.planet_of(g.sites.site("stillwater"))
	g.sites.enter("stillwater", 0, {})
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

## Past the scene with the White Ravager.
func _seen():
	h.shown = true
	h.beat = 0.0

func test_lake_ground():
	var o := _land()
	if o.is_empty():
		return
	ok(h is LakeHunt and h.phase == "reach" and h.live() == 3, "you land by the lake, three charges on the clock")
	ok(str(g.db.systems[g.db.system_of(int(g.S.current))].key) == "pale_reach" and "3/4" in str(o.cname), str(o.cname))
	var Gen := preload("res://src/planets/surface_gen.gd")
	var seen: PackedByteArray = Gen.reach(sc.map, Gen.tile_of(sc.map.spawn))
	for q in [["the clock", h.clock]] + h.charges.map(func(x): return ["a charge", x.p]):
		var at: Vector2 = q[1] + Vector2(0, 24)
		var c: Vector2i = Gen.tile_of(at)
		ok(seen[c.y * Gen.W + c.x] == 1 and not sc.blocked(at, 6.0) and not h.rock(at).is_empty(), "you can walk to %s, and it stands on thick ice" % q[0])
		sc.player.p = at
		sc.update_near()
		ok(sc.near is Dictionary and str(sc.near.get("kind", "")) == "giant" and str(sc.near.ref.key) == ("clock" if q[0] == "the clock" else "pull"), str(sc.prompt))
	ok(h.lake.on(h.baits[0].p) and h.rock(h.baits[0].p, 40.0).is_empty(), "the middle of the lake is thin ice")
	for m in ["charge", "charge_x", "clock", "clock_x", "cable", "den"]:
		if not FileAccess.file_exists("res://assets/voxel/vx_lk_%s.json" % m):
			ok(false, "model %s" % m)
	ok(sc.enemies.is_empty() and preload("res://src/core/score.gd").site_piece(sc) == "cold", "nobody else is here")
	w.arms[1].st = "stuck"
	w._strike([Vector2.ZERO, "arm", Vector3.ZERO, 25.0, w.arms[1]], 9999.0)
	w._wound(9999.0)
	ok(w.hp == w.top and float(w.arms[1].hp) == float(w.arms[1].top), "nothing hurts it yet")
	_leave()

func test_lake_white():
	if _land().is_empty():
		return
	sc.player.p = sc.ramp_p + Vector2(0, 20)
	_run(5.0)
	ok(h.white.is_empty() and not h.shown, "nothing happens before you come to the ice")
	sc.player.p = h._spot(0.5, 0.98)
	ok(_run(4.0, func(): return h.show > 0.0) and str(h.white.nm) == "vx_an_ravager_v2", "the White Ravager crosses its lake")
	ok(_run(8.0, func(): return w.arms.any(func(a): return a.st == "slam")), "an arm comes down on it")
	ok(_run(8.0, func(): return h.show <= 0.0) and h.white.is_empty(), "and it runs")
	ok(float(sc.player.hp) == g.personal.max_hp() and h.told.has("white"), "you only watched")
	_leave()

func test_lake_steps():
	if _land().is_empty():
		return
	_seen()
	h.beat = -999.0
	sc.player.p = h._spot(0.58, 0.48)
	sc.player.moving = false
	w.p = sc.player.p + Vector2(200, 0)
	ok(not _run(10.0, func(): return w.arms.any(func(a): return a.st != "under")), "stand still and it swims by")
	w.p = sc.player.p + Vector2(200, 0)
	w.rest = 0.0
	sc.player.moving = true
	ok(_run(8.0, func(): return w.arms.any(func(a): return a.st == "mark")), "walk and it finds you")
	sc.player.moving = false
	sc.player.p += Vector2(140, 0)
	ok(_run(8.0, func(): return w.arms.all(func(a): return a.st == "under")), "it feels about, and goes down again")
	sc.player.p = h.clock + Vector2(0, 26)
	w.p = sc.player.p + Vector2(160, 0)
	w.rest = 0.0
	w.heard_t = -99.0
	sc.player.moving = true
	ok(not _run(8.0, func(): return w.arms.any(func(a): return a.st != "under")), "on the thick ice it can't feel you")
	sc.player.moving = false
	_leave()

func test_lake_knock():
	if _land().is_empty():
		return
	_seen()
	sc.player.moving = false
	for i in range(3):
		var x: Dictionary = h.charges[i]
		sc.player.p = x.p + Vector2(0, 26)
		h.beat = h.KNOCK - 0.1
		h.next = -1
		ok(_run(1.0, func(): return h.beat < 0.05) and (w.heard as Vector2).distance_to(x.p) < 1.0, "the clock knocks at charge %d, where you are" % (i + 1))
		var up := func(): return w.arms.any(func(a): return a.st == "slam")
		ok(_run(8.0, up), "an arm comes up beside it")
		var a: Dictionary = w.arms.filter(func(q): return q.st == "slam")[0]
		var c := Geometry2D.get_closest_point_to_segment(x.p, a.p, w._slam_end(a))
		ok(c.distance_to(x.p) < 40.0, "and slams down across it")
		_run(0.4)
		ok(int(h.slabs[i + 1].state) == 1 and not h.rock(x.p).is_empty(), "the old ice cracks, and holds")
		var hurt: float = g.personal.max_hp() + g.personal.max_shield() - float(sc.player.hp) - float(sc.player.shield) if g.personal.has_method("max_shield") else g.personal.max_hp() - float(sc.player.hp)
		ok(not sc.dead, "a blow there does not kill you (%d)" % int(hurt))
		sc.player.hp = g.personal.max_hp()
		ok(_run(12.0, func(): return w.arms.all(func(q): return q.st == "under")), "then it goes under")
	_leave()

func test_lake_quiet():
	var o := _land()
	if o.is_empty():
		return
	_seen()
	sc.player.moving = false
	for i in range(3):
		var x: Dictionary = h.charges[i]
		sc.player.p = x.p + Vector2(0, 26)
		h.beat = 0.0
		sc.update_near()
		h.use(sc.near)
		ok(_run(4.0, func(): return not x.on) and h.live() == 2 - i, "charge %d is off the clock" % (i + 1))
		h._scene(0.0)
	ok(h.phase == "over" and str(sc.contract.hunt.way) == "quiet", "all three pulled: quiet")
	sc.player.p = h.charges[2].p + Vector2(0, 30)
	ok(_run(8.0, func(): return w.gone > 0.0) and w.p.distance_to(sc.player.p) < 260.0, "it comes and looks at you")
	ok(_run(12.0, func(): return not h.white.is_empty()), "the White Ravager comes to the shore")
	_run(14.0)
	ok(w.gone >= 1.0 and h.lake.under.is_empty() and h.lake.eyes.is_empty() and h.white.is_empty(), "and both are gone")
	sc.check_objective()
	ok(sc.objective.done and w.hp == w.top and w.arms.all(func(a): return a.st == "under"), "the mission is done and it lives")
	_enter()
	ok(h.phase == "over" and w.st == "watch" and w.gone >= 1.0, "land again and it still sleeps")
	var was: float = g.orgs.value("meridian")
	var kills: int = g.giants.kills("kraken")
	g.ground.complete("test")
	ok(not _on(o) and g.story.flag("lodger_sleeps") and not g.story.flag("lodger_slain") and g.orgs.value("meridian") > was and g.giants.kills("kraken") == kills, "the Institute hears of it")
	g.story.sync()
	var next: Array = g.S.contracts.offers.filter(func(x): return str(x.get("story", "")) == TALE)
	ok(next.size() == 2 and next.all(func(x): return x.has("branch")), "and now what to do about the White Ravager")
	_leave()

func test_lake_fire():
	var o := _land()
	if o.is_empty():
		return
	_seen()
	var kills: int = g.giants.kills("kraken")
	h._pull(0)
	sc.player.p = h.clock + Vector2(0, 26)
	h._baited({"key": "clock", "p": h.clock})
	ok(h.phase == "wake" and h.live() == 0 and str(sc.contract.hunt.stage) == "cut" and h.charges[1].blown and not h.charges[0].blown, "push the plunger and every charge left goes off")
	ok(absf(w.frac() - (1.0 - 2.0 * h.SCORCH)) < 0.01, "that hurts it (%d%% left)" % int(w.frac() * 100.0))
	ok(_run(30.0, func(): return h.phase == "fight"), "and it comes for you")
	ok(preload("res://src/core/score.gd").site_piece(sc) == "game" and w.soft("arm", w.arms[1]) > 0.1, "from here on it is a hunt")
	w.hp = 1.0
	h.phase = "last"
	w.changed = true
	w._wound(99999.0)
	_run(10.0)
	ok(h.phase == "dead" and str(sc.contract.hunt.way) == "slain", "it dies like any other")
	ok(g.giants.kills("kraken") == kills and g.giants.heads().any(func(x): return str(x.name) == "The Lodger"), "its head is yours, the contracts stay as they were")
	sc.check_objective()
	ok(sc.objective.done, "that is the mission")
	g.ground.complete("test")
	ok(not _on(o) and g.story.flag("lodger_slain") and int(g.story.rec(TALE).step) == 3, "the town hears it, and the story goes on")
	_leave()

func test_lake_again():
	if _land().is_empty():
		return
	_seen()
	h._pull(1)
	h.lost()
	ok(int(sc.contract.hunt.get("tries", 0)) == 0, "leaving before the fight costs nothing")
	_enter()
	ok(h.phase == "reach" and h.live() == 2 and not h.charges[1].on and h.shown, "what you pulled stays pulled")
	h._baited({"key": "clock", "p": h.clock})
	h.to("fight")
	h.lost()
	_enter()
	ok(h.phase == "bait" and h.live() == 0 and h.tries_left() == 2 and w.frac() < 0.9, "after a lost fight the charges are gone, and it is still hurt")
	sc.player.p = h.baits[0].p
	sc.update_near()
	ok(sc.near is Dictionary and str(sc.near.get("ref", {}).get("key", "")) == "camp", str(sc.prompt))
	h._baited(h.baits[0])
	ok(h.phase == "wake" and _run(30.0, func(): return h.phase == "fight"), "and it can be called up again")
	_leave()

func test_lake_old_saves():
	var from := func(step: int, ask: int, active: Array) -> Dictionary:
		var s := {"story": {"chains": {TALE: {"step": step, "ask": ask, "branch": -1, "opened": true, "closed": false}}, "flags": {}, "allies": {}},
			"contracts": {"offers": [{"story": TALE, "sstep": step, "branch": 0}, {"story": TALE, "sstep": step, "branch": 1}] if step == 2 else [{"story": TALE, "sstep": step}], "active": active}}
		g.story.store_migrate(s, 14)
		return s
	var s: Dictionary = from.call(1, 0, [])
	ok(int(s.story.chains[TALE].step) == 1 and s.contracts.offers.size() == 1, "before it, nothing changes")
	s = from.call(2, 1, [])
	ok(int(s.story.chains[TALE].step) == 2 and int(s.story.chains[TALE].ask) == 1 and s.contracts.offers.is_empty(), "about to choose how it ends: the lake comes first, and Hanne's question stays open")
	s = from.call(2, -1, [{"story": TALE, "sstep": 2, "branch": 1}])
	ok(int(s.story.chains[TALE].step) == 3 and int(s.contracts.active[0].sstep) == 3, "at the High Den already: carry on")
	s = from.call(3, -1, [])
	ok(int(s.story.chains[TALE].step) == 4, "a finished story stays finished")
	g.story.store_migrate(s, 15)
	ok(int(s.story.chains[TALE].step) == 4, "once only")
