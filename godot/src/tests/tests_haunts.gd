extends RefCounted
## Bosses that live somewhere (careers/haunts.gd): finding their homes, fighting
## there with no contract, what is left afterwards, contracts that point there,
## and old saves. dev: -- --smoke --group=haunts

const Giants := preload("res://src/planets/giants/giants.gd")
const STEP := 1.0 / 60.0

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_home_rows, test_home_found, test_home_talk, test_stand_asleep, test_stand_gate, test_stand_run, test_stand_won, test_stand_after, test_stand_contract, test_dens_ground, test_dens_before, test_dens_won, test_dens_after, test_crab_moves, test_dens_contract, test_moon_home, test_moon_contract, test_deep_homes, test_deep_contract, test_home_old_save,
		test_hold_door, test_hold_visit, test_hold_contract, test_hold_run, test_hold_after, test_malo_camp, test_vesna_road, test_thorn_wood, test_warden_base, test_king_voice]

func ok(c: bool, what: String):
	t.ok(c, what)

func _hull(key: String):
	for i in range(g.db.data.HULLS.size()):
		if str(g.db.hull(i).key) == key:
			g.S.hull_id = i

func _fresh():
	t.fresh()
	g.haunts.clear()
	g.settings[g.devmode.KEY] = false
	_hull("sparrow")

func _leave():
	if g.scenes.in_mode():
		g.scenes.exit({})
	g.ground.st().active = {}

func _land():
	preload("res://src/onfoot/foot_bot.gd").dev_kit(g, "late")
	g.S.current = g.haunts.planet("stilt")
	g.sites.enter("old_stand", 0, {})
	var sc = g.sites.scene()
	sc.pfly = null
	return sc

func _run(sc, secs: float, until := Callable()):
	for i in range(int(secs / STEP)):
		sc.player.hp = maxf(float(sc.player.hp), 60.0)
		sc.t += STEP
		sc.giant.step(STEP)
		if until.is_valid() and until.call():
			return

func _wake(sc):
	var p: Vector2 = sc.giant.beast.p
	sc.giant.shot({"p": p + Vector2(0, 200), "life": 1.0, "dmg": 10.0}, p)

func test_home_rows():
	_fresh()
	var h = g.haunts
	var bad: Array = []
	for k in h.HOMES:
		var r: Dictionary = h.HOMES[k]
		var ground: bool = h.on_ground(k)
		if h.planet(k) < 0 or ground and (h.site(k).is_empty() or str(h.site(k).get("home", "")) != k or not Giants.KINDS.has(Giants.kind_of(k)) and not g.once.outlaw(k)) or not ground and not g.dhunts.BEASTS.has(k) and not (g.holds.OF.has(k) and g.once.outlaw(k)):
			bad.append(k)
		if (r.talk as Array).is_empty() or (r.after as Array).is_empty() or str(r.radio.say) == "" or r.get("boats", false) and not h.HAILS.has(k) and not g.dhomes.OF.has(k):
			bad.append(k + " says nothing")
	for s in g.db.data.SITES:
		if s.has("home") and not h.HOMES.has(str(s.home)):
			bad.append(str(s.key))
	ok(bad.is_empty(), "every home has its place, its boss and something said about it: %s" % str(bad))
	ok(["vx_os_crawler", "vx_os_lamp", "vx_os_saw_0", "vx_os_saw_1", "vx_os_saw_2", "vx_os_road_0", "vx_os_road_1", "vx_os_wall_0", "vx_os_wall_1", "vx_os_wall_2", "vx_os_gate", "vx_os_gate_x", "vx_os_keepout"].all(func(n): return FileAccess.file_exists("res://assets/voxel/%s.json" % n)), "the loggers' things have their models")

func test_home_found():
	_fresh()
	var h = g.haunts
	var s: Dictionary = h.site("stilt")
	g.S.current = h.planet("stilt")
	g.S.player = Vector2(0, -90000)
	h.step(1.0)
	ok(not h.found("stilt") and not g.landing.beacons.known(s) and g.landing.lock("old_stand").begins_with("Hidden"), "nobody has shown you the wood on Terra: no marker")
	var at: Vector2 = h.spot("stilt")
	var town: Vector2 = g.landing.beacons.spot("greenfall")
	ok(at.distance_to(town) > 200.0, "it has a spot of its own on the planet")
	g.S.player = at + Vector2(60, 0)
	h.step(1.0)
	ok(h.found("stilt") and g.landing.beacons.known(s) and not g.landing.lock("old_stand").begins_with("Hidden"), "fly over it and it is on your map for good")
	g.S.current = h.planet("moon")
	ok(h.marks(h.planet("moon")).is_empty(), "nor a mark for the moon off Nyx")
	ok(h.swept(h.planet("moon"), h.spot("moon") + Vector2(2000, 0), 1500.0) == 0 and h.swept(h.planet("moon"), h.spot("moon") + Vector2(900, 0), 1500.0) == 1, "a ping in range finds it")
	ok(h.marks(h.planet("moon")).size() == 1, "and it is on the radar")

func test_home_talk():
	_fresh()
	var h = g.haunts
	var si: int = g.db.system_of(h.planet("stilt"))
	var says := func(): return h.gossip(si).map(func(x): return str(x.line))
	var was: Array = says.call()
	ok(was.size() >= 4 and range(g.db.systems.size()).filter(func(x): return not h.HOMES.keys().any(func(k): return g.db.system_of(h.planet(k)) == x)).all(func(x): return h.gossip(x).is_empty()), "the crowds of Kepler Reach talk about both of them")
	h.auto = true
	ok(g.legacy.gossip(si).any(func(x): return str(x.k) == "home"), "where you can hear them")
	h.auto = false
	h.beat("stilt")
	h.beat("moon")
	ok(not says.call().any(func(l): return was.has(l)), "and about something else once they are dead")
	_fresh()
	g.comms.said.clear()
	h._call("stilt")
	h._call("moon")
	ok(g.comms.said.size() == 2 and not g.comms.said.any(func(l): return str(l).contains("%s")) and g.comms.said.all(func(l): return h.WAYS.any(func(w): return str(l).contains(w))), "each has somebody who calls you, and says which way")

func test_stand_asleep():
	_fresh()
	var sc = _land()
	var h = sc.giant
	ok(h != null and g.haunts.found("stilt") and str(h.terms.home) == "stilt" and str(h.terms.name) == "The Wrong Tree", "land there with no contract, and it is at home")
	ok(h.folk.size() == 3 and not h.chores.dog.is_empty() and h.signs.size() == 3, "with three loggers, their dog, and what it left behind")
	_run(sc, 8.0)
	ok(not h.awake(), "it leaves you alone")
	sc.player.p = h.signs[1].p
	ok(h.near() and sc.near.has("ref"), "you can read its marks")
	h.use(sc.near)
	_run(sc, 4.0)
	ok(h.read("wreck"), "and learn from them")
	g.comms.said.clear()
	sc.player.p = h.folk[0].p + Vector2(10, 10)
	ok(h.near_last(), "and talk to the loggers")
	h.use(sc.near)
	ok(g.comms.said.size() > 0, "who answer")
	g.S.play_time = float(g.S.play_time) + fposmod(23.0 - g.routines.hour(), 24.0) * g.routines.HOUR
	_run(sc, 12.0)
	ok(h.folk.filter(func(a): return a.st == "in").size() == 2, "at night one of them sits up")
	_leave()

## Walk him from a to b as a player would, and say where he ends up.
func _walk(sc, a: Vector2, b: Vector2) -> Vector2:
	var p := a
	for i in range(400):
		p = sc._move(p, (b - p).limit_length(3.0), 6.0)
	return p

func test_stand_gate():
	_fresh()
	var sc = _land()
	var h = sc.giant
	var mid: Vector2 = h.gate()
	ok(sc.map.spawn.y > mid.y and h.folk.all(func(a): return a.p.y > mid.y) and h.camp.y > mid.y and h.beast.p.y < mid.y - 300.0, "your ship and the loggers are outside the wall, and it is inside")
	ok(h.field.size.is_equal_approx(Vector2(100, 40) * 24.0) and (h.signs + h.slabs).all(func(x): return x.p.y < h.field.end.y), "with as much ground as in any other wood")
	ok(_walk(sc, mid + Vector2(0, 90), mid + Vector2(0, -90)).distance_to(mid + Vector2(0, -90)) < 4.0 and _walk(sc, mid + Vector2(0, -90), mid + Vector2(0, 90)).distance_to(mid + Vector2(0, 90)) < 4.0, "you can walk in through the gap, and out again")
	var shut := true
	for x in range(80, int(sc.map.w * 24.0) - 80, 60):
		if absf(x - mid.x) > 60.0 and _walk(sc, Vector2(x, mid.y + 60.0), Vector2(x, mid.y - 60.0)).y < mid.y - 20.0:
			shut = false
	ok(shut, "and nowhere else")
	ok(h.hides(mid + Vector2(0, -60)) and not h.hides(mid + Vector2(0, 60)), "the trunks thin out while you stand behind them")
	_wake(sc)
	_run(sc, 14.0, func(): return h.phase == "fight")
	ok(h.beast.p.y < h.field.end.y, "it stays inside")
	h.beast.hp = 0.0
	h.beast._lie_dead()
	h.killed()
	var worst := 0.0
	for i in range(900):
		_run(sc, STEP)
		for a in h.folk:
			if absf(a.p.y - mid.y) < 20.0:
				worst = maxf(worst, absf(a.p.x - mid.x))
	ok(worst < 33.0 and h.folk.any(func(a): return a.p.y < mid.y), "the loggers come in through the gap too (%.0f)" % worst)
	_leave()

func test_stand_run():
	_fresh()
	var cash: float = g.S.credits
	for go in range(5):
		var sc = _land()
		var h = sc.giant
		ok(is_equal_approx(h.beast.hp, h.beast.top) and not h.terms.get("gone", false), "visit %d: it is whole again" % (go + 1))
		_wake(sc)
		_run(sc, 6.0)
		if go == 0:
			ok(h.awake() and h.roused and h.folk.all(func(a): return a.st == "hide"), "shoot it: it wakes, and they run for their crawler")
		h.terms.tries = 2
		sc.leave()
		_leave()
	ok(not g.haunts.beaten("stilt") and g.S.credits == cash, "run as often as you like: it stays where it lives")

func test_stand_won():
	_fresh()
	var sc = _land()
	var h = sc.giant
	var legs: float = h.beast.legs[1]
	h.terms.read = ["wreck"]
	_wake(sc)
	ok(h.beast.legs[1] < legs * 0.6, "the leg the crawler cut is weak in the fight you read about it for")
	_run(sc, 20.0, func(): return h.phase == "fight")
	ok(h.phase == "fight", "the fight is on")
	var cash: float = g.S.credits
	h.beast.hp = 0.0
	h.beast._lie_dead()
	h.killed()
	ok(g.haunts.beaten("stilt") and g.giants.kills("stilt") == 1 and g.giants.heads().size() == 1, "dead, for good, with its head for your wall")
	ok(not h.beast.loot_at().is_empty() and g.giants.loot(h.terms).size() > 0, "and it drops what it always drops")
	_run(sc, 10.0)
	ok(h.folk.all(func(a): return a.st == "look"), "the loggers come to look")
	var m: Dictionary = g.haunts.visit(g.haunts.site("stilt"))
	ok(m.id == sc.contract.id, "a save made beside it comes back to it")
	sc.leave()
	ok(g.S.credits == cash and g.haunts.st().visit.is_empty(), "nobody pays you for it")
	_leave()

func test_stand_after():
	_fresh()
	g.haunts.beat("stilt")
	var sc = _land()
	var h = sc.giant
	ok(h.phase == "after" and h.text() == "" and h.folk.size() == 6, "come back: the loggers are at work")
	ok(h.road.size() > 15 and h.lamps.size() > 4 and h.wall.all(func(q): return absf(q[0].x - h.camp.x) > 130.0), "and a road goes right through the wood")
	var where: Array = h.folk.map(func(a): return a.p)
	_wake(sc)
	_run(sc, 10.0)
	ok(not h.awake() and h.folk[2].p != where[2], "one carries logs, and nothing wakes")
	var free: bool = h.road.all(func(r): return r[0].y > h.field.end.y or not sc.blocked(r[0], 7.0) or r[0].y < h.field.position.y)
	ok(free, "nothing stands on the road")
	var heads: int = g.giants.heads().size()
	sc.leave()
	ok(g.giants.heads().size() == heads and str(g.bhunts.st().tip) == "", "and leaving means nothing")
	_leave()

func test_stand_contract():
	_fresh()
	var si: int = g.db.system_of(g.haunts.planet("stilt"))
	var m: Dictionary = g.giants.make("stilt", si)
	ok(str(m.site_key) == "old_stand" and str(m.hunt.home) == "stilt" and float(m.reward) > 0.0 and str(m.name).contains("The Wrong Tree") and str(m.desc).contains("The Old Stand"), "a contract for a Stiltwalker sends you to its home, and pays")
	g.ground.st().active = m
	ok(g.landing.beacons.known(g.haunts.site("stilt")), "which it puts on your map")
	var sc = _land()
	var h = sc.giant
	ok(h.loose == null and h.phase == "signs" and h.baits.size() == 3 and h.host != Vector2.INF and h.folk.size() == 3, "with Hedda, her bait and the loggers there")
	h.to("fight")
	h.terms.tries = 2
	h.lost()
	ok(not bool(h.terms.get("gone", false)) and h.tries_left() == h.TRIES, "lose three times and it is still at home")
	h.beast._lie_dead()
	h.killed()
	ok(g.haunts.beaten("stilt") and h.check(), "win, and it counts as both")
	_leave()
	ok(g.once.dead("stilt") and range(g.db.systems.size()).all(func(x): return g.giants.make("stilt", x).is_empty()), "and there is never another one")

const Surf := preload("res://src/planets/surface_gen.gd")
const FLOORED := ["worm", "kraken", "stone", "spotted"]          # on a ground of their own
const DENS := FLOORED + ["hill", "crab", "stag"]

## The giants at home (planets/giants/den_home.gd).
func _den(key: String, hour := 11.0):
	preload("res://src/onfoot/foot_bot.gd").dev_kit(g, "late")
	g.S.play_time = fposmod(hour - g.routines.FIRST, 24.0) * g.routines.HOUR
	g.S.current = g.haunts.planet(key)
	g.sites.enter(str(g.haunts.HOMES[key].site), 0, {})
	var sc = g.sites.scene()
	sc.pfly = null
	sc._dev_storm = 0.0
	sc.wx.strength = 0.0
	return sc

## The ground of each is one picture, and what grows and lies on it gives way (den_floor.gd, meadow.gd).
func test_dens_ground():
	var bad: Array = []
	for k in FLOORED:
		_fresh()
		var sc = _den(k)
		var h = sc.giant
		var low := INF
		var high := -INF
		var pool := Vector2.INF
		for i in range(400):
			var p: Vector2 = h.field.position + h.field.size * Vector2(fmod(i * 0.618, 1.0), fmod(i * 0.324, 1.0))
			low = minf(low, sc.den_floor.height(p))
			high = maxf(high, sc.den_floor.height(p))
			if sc.den_floor.wet(p):
				pool = p
		if high - low < 4.0 or high > 40.0:
			bad.append("%s is flat, or a wall (%.1f to %.1f)" % [k, low, high])
		if h.field.size.x > 0.0 and h.slabs.any(func(s): return absf(sc.den_floor.height(s.p)) > 24.0):
			bad.append(k + ": its cover stands in the air")
		if k in ["stone", "spotted"]:
			sc.den_floor.struck(pool, 40.0)
			if sc.den_floor.rings.is_empty():
				bad.append(k + ": nothing in the water")
		if (sc.map.meadow as Array).size() < 200:
			bad.append("%s: %d plants" % [k, sc.map.meadow.size()])
		if k in ["kraken", "spotted"]:
			var md = sc.meadow
			var stiff: Array = sc.map.meadow.filter(func(e): return float(e[4]) == 0.0)
			for i in range(stiff.size()):                  # laid out by hand: nothing is drawn here
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_2D
				mm.use_custom_data = true
				mm.instance_count = 1
				md.brittle.get_or_add(Vector2i((stiff[i][1] / md.T).floor()), []).append([stiff[i], mm, 0, Vector2.ZERO])
				for nm in [md.DEN + md.kind_of(stiff[i][0]) + "_x", md.DEN + md.kind_of(stiff[i][0]) + "_x_v2"]:
					md.numbers[nm] = 0
					md.cut[nm] = range(8).map(func(_j): return [Rect2(), Vector2.ZERO, Vector2.ONE])
			var whole := func(): return stiff.filter(func(e): return not "_x" in str(e[0])).size()
			var n: int = whole.call()
			var at: Vector2 = stiff[0][1] if n > 0 else Vector2.ZERO
			h.strike(at, 40.0)
			if n < 50 or whole.call() >= n or stiff.any(func(e): return "_x" in str(e[0]) and at.distance_to(e[1]) > 90.0):
				bad.append("%s: %d of %d stand" % [k, whole.call(), n])
		_leave()
	ok(bad.is_empty(), "dunes, ice, slate and star pools: they rise and fall, water rings and crystals break: %s" % str(bad))

func test_dens_before():
	var bad: Array = []
	for k in DENS:
		_fresh()
		var sc = _den(k)
		var h = sc.giant
		var m: Dictionary = sc.contract
		if str(m.hunt.get("form", m.hunt.kind)) != k or str(m.hunt.name) != str(g.haunts.HOMES[k].called) or (sc.den_floor == null) == (k in FLOORED) or h.key != k:
			bad.append(k + " is somebody else's")
		if h.awake() or h.loose == null or h.folk.size() != 3 or h.signs.is_empty():
			bad.append(k + " isn't asleep with its people and signs there")
		var where: Vector2 = h.beast.p
		_run(sc, 6.0)
		if h.folk.any(func(a): return sc.blocked(a.p, 3.0) and str(a.st) != "hide"):
			bad.append(k + ": somebody stands in something")
		if k == "worm" and (h.boots.size() != 11 or h.herd.size() < 10 or h.herd.any(func(x): return h.field.position.y + h.field.size.y * 0.8 > x.p.y)):
			bad.append("the goats went on the sand")
		if k == "kraken" and h.lamps.back().x > h.field.position.x + h.field.size.x * 0.72:
			bad.append("the lamps go all the way")
		var on_road := func(x: float, y: float) -> bool: return sc.map.surf[Surf.idx(int(h._spot(x, y).x / 24.0), int(h._spot(x, y).y / 24.0))] == Surf.SURF_PATH
		if k == "hill" and (not on_road.call(0.10, 0.43) or on_road.call(0.72, 0.43) or not on_road.call(0.72, 0.635) or h._by_road(h.beast.p)):
			bad.append("no road goes round the hill")
		if k == "stag" and (not h.herd.is_empty() or not str(h.bark).begins_with("vx_dh_scored")):
			bad.append("the trees aren't scored")
		h.rouse()
		_run(sc, 4.0)
		if not h.awake() or h.state != "hide":
			bad.append(k + " doesn't wake, or nobody hides (%s)" % where)
		sc.leave()
		if g.haunts.beaten(k):
			bad.append(k + " died of nothing")
		_leave()
	ok(bad.is_empty(), "each of them sleeps at home, with people beside it who hide when it wakes: %s" % str(bad))

func test_dens_won():
	var bad: Array = []
	for k in DENS:
		_fresh()
		var sc = _den(k)
		var h = sc.giant
		h.rouse()
		_run(sc, 25.0, func(): return h.phase == "fight")
		h.beast.hp = 0.0
		h.killed()
		_run(sc, 2.0)
		if not g.haunts.beaten(k) or not g.once.dead(k) or not h.folk.all(func(a): return a.st == "look"):
			bad.append(k)
		sc.leave()
		_leave()
	ok(bad.is_empty(), "kill one at home and it is dead for good, and they come to look: %s" % str(bad))

func test_dens_after():
	var bad: Array = []
	for k in DENS:
		_fresh()
		g.once.st().dead[k] = 1.0                       # (killed before it had a home)
		var sc = _den(k)
		var h = sc.giant
		if not g.haunts.beaten(k) or h.phase != "after" or h.folk.size() < 5 or not h.boots.is_empty():
			bad.append(k)
		var goats: Array = h.herd.map(func(x): return x.p)
		var c: Vector2 = h.crawler()
		_run(sc, 12.0)
		if h.awake() or h.folk.any(func(a): return a.st != "" or sc.blocked(a.p, 3.0)):
			bad.append(k + ": they aren't all at work")
		if k == "worm" and range(goats.size()).any(func(i): return goats[i].distance_to(h.herd[i].p) < 60.0):
			bad.append("the herd stands still")
		if k == "kraken" and (h.crawler().distance_to(c) < 60.0 or h.lamps.back().x < h.field.end.x - 300.0):
			bad.append("nobody drives over the ice")
		if k == "hill" and sc.map.surf[Surf.idx(int(h._spot(0.72, 0.43).x / 24.0), int(h._spot(0.72, 0.43).y / 24.0))] != Surf.SURF_PATH:
			bad.append("the road still bends")
		if k in ["hill", "stag"] and (h.herd.size() < 10 or range(h.herd.size()).all(func(i): return goats[i].distance_to(h.herd[i].p) < 20.0)):
			bad.append(k + ": no herd grazes there")
		if k == "crab" and not sc.blocked(h._spot(0.5, 0.60), 3.0):
			bad.append("the shell is gone")
		_leave()
		_fresh()
		g.once.st().dead[k] = 1.0
		sc = _den(k, 23.0)
		_run(sc, 20.0)
		if sc.giant.state != "night" or sc.giant.folk.filter(func(a): return a.st == "in").size() < 3:
			bad.append(k + ": nobody sleeps")
		_leave()
	ok(bad.is_empty(), "come back and the place is another one: herds, crawlers, rigs, visitors, and beds at night: %s" % str(bad))

## The volcano on Emberlode is somewhere else each time you come.
func test_crab_moves():
	var at := {}
	for i in range(6):
		_fresh()
		var sc = _den("crab")
		sc.contract.id = i
		sc.giant._lay()
		at[roundi(sc.giant.lair.x)] = true
		_leave()
	ok(at.size() >= 3, "the volcano is never where it was: %d places in 6 visits" % at.size())

func test_dens_contract():
	_fresh()
	var bad: Array = []
	for k in DENS:
		var si: int = g.db.system_of(g.haunts.planet(k))
		g.progress.open_system(si)
		var m: Dictionary = g.giants.make_id(k, si)
		if m.is_empty() or str(m.site_key) != str(g.haunts.HOMES[k].site) or str(m.hunt.get("home", "")) != k or float(m.reward) <= 0.0:
			bad.append(k)
		g.once.kill(k)
		if not g.giants.make_id(k, si).is_empty():
			bad.append(k + " again")
	ok(bad.is_empty(), "a contract for one of them leads to its home, and there is none once it is dead: %s" % str(bad))
	ok(range(g.db.systems.size()).all(func(x): return g.giants.make("ray", x).is_empty()), "with both rays dead there is no hunt for a third")

func test_moon_home():
	_fresh()
	var h = g.haunts
	var wi: int = h.planet("moon")
	g.S.current = wi
	var at: Vector2 = h.spot("moon")
	ok(at == h.spot("moon") and g.dhunts.places(wi).size() == 1 and g.dhunts.places(wi)[0].alive, "the split moon is always there, and glows")
	g.S.player = at + Vector2(60, 40)
	ok(str(h.prompt().get("kind", "")) == "deep" and str(h.prompt().held) == "", "fly in with no contract")
	_hull("behemoth")
	for i in range(g.db.data.HULLS.size()):
		if not g.dhunts.fits({"beast": "moon"}) and str(g.db.hull(i).cls) != g.deep.CLS:
			break
		g.S.hull_id = i
	ok(g.dhunts.fits({"beast": "moon"}) or str(h.prompt().held) != "", "not in a big ship")
	g.bhunts.st().met = true
	ok(g.dhunts.fits({"beast": "moon"}) or str(h.prompt().held) == "" and str(h.prompt().text).contains("Hedda"), "unless Hedda knows you, and lends you a small one")
	_hull("sparrow")
	var before: int = h.boats().size()
	ok(before >= 1, "survey boats keep their distance")
	h.fear = 1.0
	ok(h.boats().is_empty(), "and leave when there is shooting")
	h.fear = 0.0
	g.S.player = h.boats()[0].p
	ok(str(h.prompt().get("kind", "")) == "hail" and h.hail("moon"), "you can hail them")
	g.S.player = at + Vector2(60, 40)
	var cash: float = g.S.credits
	ok(h.go_in("moon") and g.deep.inside(), "in")
	g.deep._go_out("beaten")
	ok(not h.beaten("moon") and g.S.credits == cash, "thrown out: it is still there")
	h.go_in("moon")
	var had := 0
	for x in g.S.stock:
		had += int(x)
	g.deep._go_out("won")
	var has := 0
	for x in g.S.stock:
		has += int(x)
	ok(h.beaten("moon") and g.S.credits == cash and has > had and int(g.dhunts.st().kills.moon) == 1, "won: its spoils, the kill, and no pay")
	ok(g.dhunts.places(wi).size() == 1 and not g.dhunts.places(wi)[0].alive, "the glow is out")
	g.S.player = at + Vector2(60, 40)
	ok(str(h.prompt().get("kind", "")) != "deep" and not h.go_in("moon"), "and there is nothing left to fight")
	ok(h.boats().size() > 0 and not h.beams(0.0).is_empty() or h.boats().any(func(b): return b.work), "miners work it instead")

func test_moon_contract():
	_fresh()
	var h = g.haunts
	g.bhunts.st().met = true
	g.giants.st().kills["worm"] = 1
	g.S.current = h.planet("moon")
	ok(g.dhunts.ring() and str(g.dhunts.st().open.get("home", "")) == "moon" and int(g.dhunts.st().open.planet) == h.planet("moon"), "Hedda's first hunt in space is the moon off Nyx")
	g.dhunts.take()
	var o: Dictionary = g.dhunts.active()
	g.S.player = o.site + Vector2(40, 0)
	ok(o.site == h.spot("moon") and h.prompt().is_empty() and str(g.dhunts.prompt().get("kind", "")) == "deep", "one way in, not two")
	ok(g.dhunts.places(int(o.planet)).size() == 1, "and one moon")
	var cash: float = g.S.credits
	g.dhunts.go_in()
	g.deep._go_out("won")
	ok(h.beaten("moon") and g.S.credits > cash, "won for pay, and it is beaten at home")
	ok(g.once.dead("moon") and g.dhunts.next_beast() != "moon", "and she never has another Moon worm")
	_fresh()
	g.dhunts.st().open = g.dhunts.make(-1, "moon")
	g.bhunts.st().open = g.giants.make("stilt", g.ground.system_here())
	h.beat("moon")
	h.beat("stilt")
	ok(g.dhunts.st().open.is_empty() and g.bhunts.st().open.is_empty(), "beat them yourself and she takes them off her list")

## Every other giant in space at home (careers/deep_homes.gd): seen, entered, won, and what is left.
func test_deep_homes():
	var bad: Array = []
	for key in g.dhomes.OF:
		_fresh()
		_open_all()
		var h = g.haunts
		var d = g.dhomes
		var wi: int = h.planet(key)
		g.S.current = wi
		var at: Vector2 = h.spot(key)
		var say := func(c: bool, what: String):
			if not c:
				bad.append("%s: %s" % [key, what])
		say.call(h.here() == key and g.dhunts.places(wi).size() == 1 and g.dhunts.places(wi)[0].alive, "its place stands there")
		for r in d.OF[key].boats + d.OF[key].later + d.OF[key].get("lane", []):
			say.call(FileAccess.file_exists("res://assets/voxel/vx_ship_%s.json" % r[0]), "no ship " + str(r[0]))
		var before: Array = d.drift(key)
		say.call(before.size() > 5 and before.all(func(x): return FileAccess.file_exists("res://assets/voxel/%s.json" % x[0])), "what drifts there has its models")
		say.call(before.any(func(x): return (x[1] as Vector2).length() > 1000.0), "and leads in from the belt")
		g.S.player = at + Vector2(60, 40)
		var big: bool = g.dhunts.big(key)
		_hull("sparrow")
		say.call(str(h.prompt().get("kind", "")) == "deep" and (str(h.prompt().held) != "") == big and h.go_in(key) == not big, "a small ship")
		if g.deep.inside():
			g.deep._go_out("beaten")
		g.bhunts.st().met = true
		g.S.hull_id = range(g.db.data.HULLS.size()).filter(func(i): return str(g.db.hull(i).cls) == "L")[0]
		say.call(str(h.prompt().held) == "" and str(h.prompt().text).contains("Hedda") == not big, "a big ship")
		g.S.player = h.boats()[0].p
		say.call(h.boats().size() >= 1 and str(h.prompt().get("kind", "")) == "hail" and h.hail(key), "somebody to hail")
		say.call(h.boats().all(func(b): return b.p.distance_to(at) > g.dhunts.REACH + 60.0), "who keeps clear of the way in")
		h.fear = 1.0
		say.call(h.boats().is_empty(), "and runs from a fight")
		h.fear = 0.0
		var cash: float = g.S.credits
		g.S.player = at + Vector2(60, 40)
		if not big:
			_hull("sparrow")
		say.call(h.go_in(key) and g.deep.inside(), "in")
		g.deep._go_out("won")
		say.call(h.beaten(key) and g.S.credits == cash and int(g.dhunts.st().kills[key]) == 1 and not h.go_in(key), "won once, for good, unpaid")
		say.call(g.dhunts.places(wi).size() == 1 and not g.dhunts.places(wi)[0].alive, "and the place shows it")
		var after: Array = d.drift(key)
		say.call(after.all(func(x): return FileAccess.file_exists("res://assets/voxel/%s.json" % x[0])) and str(after) != str(before), "with other things there")
		say.call(h.boats().size() > 0 and h.hail(key), "and people who have come back")
		for w in d.hulks(wi):
			say.call(g.salvage.hulks(wi).any(func(x): return x.id == w.id) and FileAccess.file_exists("res://assets/voxel/%s.json" % w.model) and g.salvage.strip_all(w) > 0 and g.salvage.stripped(str(w.id)), "a hull to cut up, once")
		for t_ in range(40):                         # none on top of another, whatever the time
			g.time = t_ * 7.3
			var bs: Array = h.boats()
			for i in range(bs.size()):
				for j in range(i):
					if (bs[i].p as Vector2).distance_to(bs[j].p) < 45.0 and not bad.has(key + " ships cross"):
						bad.append(key + " ships cross")
	ok(bad.is_empty(), "%d more giants in space live where they live: %s" % [g.dhomes.OF.size(), str(bad)])
	_fresh()

func test_deep_contract():
	var bad: Array = []
	for key in g.dhomes.OF:
		_fresh()
		_open_all()
		var o: Dictionary = g.dhunts.make(-1, key)
		if str(o.get("home", "")) != key or int(o.planet) != g.haunts.planet(key) or o.site != g.haunts.spot(key):
			bad.append(key)
		g.dhunts.st().open = o
		g.dhunts.take()
		g.S.current = int(o.planet)
		g.S.player = o.site + Vector2(40, 0)
		if not g.haunts.prompt().is_empty() or str(g.dhunts.prompt().get("kind", "")) != "deep" or g.dhunts.places(int(o.planet)).size() != 1:
			bad.append(key + " has two ways in")
	ok(bad.is_empty(), "Hedda sends you to each of them at home: %s" % str(bad))
	_fresh()

func test_home_old_save():
	_fresh()
	var h = g.haunts
	# a save from before there were homes: a Stiltwalker dead, a hunt for another under way
	g.giants.st().kills["stilt"] = 2
	g.dhunts.st().done = 1
	g.dhunts.st().kills["moon"] = 1
	var wood: Dictionary = g.sites.all().filter(func(q): return bool(q.get("wild", false)) and not q.get("story", false) and Giants.Biomes.key_of(q) in Giants.KINDS.stilt.biomes)[0]
	var m: Dictionary = g.giants.make("stilt", g.db.system_of(g.sites.planet_of(wood)), wood)
	ok(not m.hunt.has("home") and str(m.site_key) == str(wood.key), "a hunt you had already taken stays where it was")
	g.ground.st().active = m
	var s: Dictionary = g.S.duplicate(true)
	for k in s:
		if s[k] is Dictionary and (s[k] as Dictionary).has("haunts"):
			s[k].erase("haunts")
	s.erase("haunts")
	g.S = s
	ok(not h.found("stilt") and not h.beaten("stilt") and not h.beaten("moon"), "the homes are there to be found, whatever you killed before")
	preload("res://src/onfoot/foot_bot.gd").dev_kit(g, "late")
	g.S.current = g.sites.planet_of(wood)
	g.sites.enter(str(wood.key), 0, {})
	var sc = g.sites.scene()
	sc.pfly = null
	ok(sc.giant != null and not "folk" in sc.giant and sc.giant.signs.size() == 3, "and that hunt is as it was")
	sc.giant.to("fight")
	sc.giant.terms.tries = 2
	sc.giant.lost()
	ok(bool(sc.giant.terms.get("gone", false)), "there, three tries and it goes")
	_leave()

# ------------------------------------------------- outlaws (strongholds.gd)

func _open_all():
	g.S.unlocked = g.db.planets.size()
	for si in range(g.db.systems.size()):
		g.progress.open_system(si)
	g.ground.st().done = 40
	g.ground.st().veteran = 9
	for i in range(40):                       # a ship for any tier
		if g.ground.tier_lock({"tier": 5}) != "":
			g.S.hull_owned.append(g.db.data.HULLS.size() - 1 - i)

func _at_door(key: String):
	preload("res://src/onfoot/foot_bot.gd").dev_kit(g, "late")
	_open_all()
	g.S.current = g.haunts.planet(key)
	g.S.player = g.haunts.spot(key) + Vector2(30, 60)

func _boss(sc) -> Dictionary:
	var them: Array = sc.enemies.filter(func(x): return x.has("named"))
	return them[0] if them.size() == 1 else {}

## They die, and what they wore lies there.
func _kill(sc):
	var e := _boss(sc)
	g.bosses.spoils(e, sc.mission)
	e.dead = true
	sc.check_objective()

func test_hold_door():
	_fresh()
	var bad: Array = []
	for key in g.holds.OF.keys().filter(func(k): return not g.holds.in_base(k)):
		_at_door(key)
		var wi: int = g.haunts.planet(key)
		var on: Array = g.dhunts.places(wi)
		if g.holds.here() != key or on.size() != 1 or not on[0].alive or not on[0].whole:
			bad.append(key + " isn't there")
		for k in ["on", "off"]:
			if not ResourceLoader.exists("res://assets/deep/home_%s_%s.webp" % [key, k]):
				bad.append("%s has no picture %s" % [key, k])
		var p: Dictionary = g.haunts.prompt()
		if str(p.get("kind", "")) != "deep" or str(p.held) != "":
			bad.append(key + " has no way in")
		if g.haunts.boats().size() > 0 or g.holds.boats(key).is_empty():
			bad.append(key + " and its boats")
		g.S.player = g.holds.boats(key)[0].p
		if str(g.haunts.prompt().get("kind", "")) != "hail" or not g.holds.hail(key):
			bad.append(key + " answers nobody")
		var was: int = g.holds.drift(key).size()
		g.haunts.beat(key)
		if key != "vale" and (was == 0 or g.holds.drift(key).size() >= was) or g.dhunts.places(wi)[0].alive or g.holds.boats(key).is_empty():
			bad.append(key + " stays the same")
	ok(bad.is_empty(), "the eight in space: a place with a way in, people near by, and a change once it is over %s" % str(bad))
	ok(g.holds.guarded(g.db.system_of(g.haunts.planet("dax"))) and not g.holds.guarded(g.db.system_of(g.haunts.planet("vale"))), "wardens where Dax was: fewer ambushes in the Narrows, and only there")

func test_hold_visit():
	for key in ["ivy", "vale"]:
		_fresh()
		_at_door(key)
		var cash: float = g.S.credits
		ok(g.holds.go_in(key), "%s: in, with no contract" % key)
		var sc = g.scenes.mode_node
		var e := _boss(sc)
		ok(not e.is_empty() and sc.duel.on() and sc.enemies.size() > 4 and sc.mission.stray and float(sc.mission.reward) == 0.0, "%s: at home, with guards" % key)
		ok(sc.life != null, "%s: who are busy with something else" % key)
		var plan: Dictionary = sc.tiles.duplicate()
		var c: Dictionary = sc.crates[0]
		c.open = true
		c.items = []
		sc.save_crate(c)
		sc.leave()
		_leave()
		ok(g.S.credits == cash and not g.once.dead(key), "%s: turn back and nothing has happened" % key)
		_at_door(key)
		g.holds.go_in(key)
		sc = g.scenes.mode_node
		ok(sc.tiles == plan and sc.crates[0].open and not _boss(sc).is_empty(), "%s: the same place again, the boss alive, what you emptied still empty" % key)
		_kill(sc)
		ok(sc.objective.done and g.once.dead(key) and g.haunts.beaten(key), "%s: dead, for good" % key)
		sc.leave()
		_leave()
		ok(g.S.credits == cash, "%s: and nobody pays for it" % key)

func test_hold_contract():
	_fresh()
	var si: int = g.db.system_of(g.haunts.planet("keeper"))
	_open_all()
	var m: Dictionary = g.bosses.make("keeper", si)
	ok(str(m.site) == "The Tolling Bell" and int(m.wi) == g.haunts.planet("keeper") and float(m.reward) > 0.0 and g.ground.site_pos(m) == g.haunts.spot("keeper"), "a contract for the Gravekeeper sends you to his home, and pays")
	g.ground.st().active = m
	_at_door("keeper")
	g.ground.armed = true
	g.S.velocity = Vector2.ZERO
	g.ground.step(STEP)
	ok(not g.scenes.in_mode(), "you aren't pulled in as you fly past")
	ok(g.holds.go_in("keeper") and is_same(g.scenes.mode_node.mission, g.ground.active()), "the front door takes you in on your contract")
	var sc = g.scenes.mode_node
	var cash: float = g.S.credits
	_kill(sc)
	sc.leave()
	_leave()
	ok(g.S.credits > cash and g.haunts.beaten("keeper"), "won for pay")
	ok(range(g.db.systems.size()).all(func(x): return g.bosses.make("keeper", x).is_empty()), "and there is never another one")

func test_hold_run():
	_fresh()
	var r = g.runs
	var si: int = g.db.system_of(g.haunts.planet("dax"))
	r.st().runs = {}
	r.call_you("dax", si)
	r.take("dax")
	var rec: Dictionary = r.rec("dax")
	rec.res = [{"ok": true, "heat": -1, "alive": false, "letgo": ""}]
	rec.step = 1
	rec.paid = 1000.0
	_at_door("dax")
	var m: Dictionary = g.holds.ticket("dax")
	ok(m.stray and m.has("run_fx") and float(m.run_fx.get("guards", 0.0)) < 0.0, "go in early in a run and what you have done so far counts")
	var cash: float = g.S.credits
	g.once.kill("dax")
	ok(r.state("dax") == "done" and g.S.credits > cash and r.perk("dax"), "kill him that way and the run is finished")
	_fresh()
	r.st().runs = {}
	r.call_you("dax", si)
	r.take("dax")
	rec = r.rec("dax")
	rec.res = [{"ok": true, "heat": -1, "alive": false, "letgo": ""}, {"ok": true, "heat": 0, "alive": false, "letgo": ""}, {"ok": true, "heat": 0, "alive": false, "letgo": ""}]
	rec.step = 3
	_at_door("dax")
	m = g.holds.ticket("dax")
	ok(not m.get("stray", false) and is_same(m, g.ground.active()) and float(m.reward) > 0.0, "with all three jobs done, his door is the last one, and it pays")
	r.call_you("ivy", si)
	g.once.kill("ivy")
	ok(r.state("ivy") == "", "nobody goes on ringing about a dead woman")
	g.ground.st().active = {}
	r.st().runs = {}

func test_hold_after():
	for key in g.holds.OF.keys().filter(func(k): return not g.holds.in_base(k)):
		_fresh()
		g.haunts.beat(key)
		g.S.play_time = fposmod(11.0 - g.routines.FIRST, 24.0) * g.routines.HOUR
		_at_door(key)
		ok(g.holds.go_in(key), "%s after: you can go back" % key)
		var sc = g.scenes.mode_node
		ok(sc.enemies.is_empty() and sc.objective.done and sc.duel.quiet and sc.home_folk != null and sc.home_folk.folk.size() >= 4, "%s after: no guards, and people with things to do" % key)
		for i in range(30):
			sc._process(STEP)
		ok(not sc.dead and str(sc.duel.ph) == "wait" and sc.home_folk.folk.all(func(a): return sc.floor_at(a.p)), "%s after: all of it stays quiet" % key)
		var a: Dictionary = sc.home_folk.folk[0]
		sc.player.p = a.p + Vector2(0, 14)
		sc.update_near()
		ok(sc.near != null and str(sc.near.kind) == "folk", "%s after: you can talk to them" % key)
		if key == "tinman":
			g.S.credits = 100000.0
			var steel: int = sc.home_folk._steel()
			var had := int(g.S.stock[steel])
			sc.home_folk.use(sc.near)
			ok(int(g.S.stock[steel]) == had + 10 and g.S.credits < 100000.0 and sc.home_folk.steel_price() == 0.0, "he sells you steel, a load at a time")
		var cash: float = g.S.credits
		sc.leave()
		_leave()
		ok(g.S.credits == cash, "%s after: leaving means nothing" % key)

func test_malo_camp():
	_fresh()
	g.S.play_time = fposmod(11.0 - g.routines.FIRST, 24.0) * g.routines.HOUR
	_at_door("malo")
	g.sites.enter("twocoat", 0, {})
	var sc = g.sites.scene()
	sc.pfly = null
	ok(str(sc.map.kind) == "lair" and sc.duel.on() and not _boss(sc).is_empty() and sc.contract.stray, "malo: at home on Ashfall, with no contract")
	ok(sc.home_folk != null and sc.home_folk.of == "malo" and sc.home_folk.folk.size() == 5, "malo: traders wait at his gate")
	ok(sc.life != null, "malo: and his guards have their own evening")
	_kill(sc)
	sc.leave()
	_leave()
	ok(g.haunts.beaten("malo"), "malo: dead, for good")
	g.sites.enter("twocoat", 0, {})
	sc = g.sites.scene()
	sc.pfly = null
	ok(str(sc.map.kind) == "lair" and sc.enemies.is_empty() and sc.duel.quiet and sc.home_folk.of == "malo:after", "malo: then it is a market")
	for i in range(30):
		sc._process(STEP)
	ok(sc.home_folk.folk.all(func(a): return a.st == "" and sc.floor_at(a.p)), "malo: with people at the stalls")
	sc.leave()
	_leave()

func _land_at(key: String):
	g.sites.enter(str(g.haunts.HOMES[key].site), 0, {})
	var sc = g.sites.scene()
	sc.pfly = null
	return sc

func _frames(sc, n: int):
	for i in range(n):
		sc._process(STEP)

func test_vesna_road():
	_fresh()
	g.S.play_time = fposmod(11.0 - g.routines.FIRST, 24.0) * g.routines.HOUR
	_at_door("vesna")
	var sc = _land_at("vesna")
	ok(str(sc.map.kind) == "lair" and not _boss(sc).is_empty() and sc.contract.stray and sc.home_folk.folk.size() == 4, "vesna: at home on Vigil, with the road crew stuck at her gate")
	_frames(sc, 20)
	_kill(sc)
	sc.leave()
	_leave()
	ok(g.haunts.beaten("vesna"), "vesna: dead, for good")
	sc = _land_at("vesna")
	_frames(sc, 20)
	var h = sc.home_folk
	ok(sc.enemies.is_empty() and h.of == "vesna:after" and h.folk.all(func(a): return a.st == "" and sc.floor_at(a.p)), "vesna: then it is a place to stop")
	g.S.credits = 1.0e6
	g.universe.st().drive = 5.0
	sc.player.p = h.folk[0].p + Vector2(0, 14)
	ok(h.near() and "drive tank" in str(sc.prompt) and h.fuel_price() > 0.0, "vesna: that sells fuel")
	h.use(sc.near)
	ok(g.universe.drive() == g.universe.DRIVE_TANK and g.S.credits < 1.0e6 and h.fuel_price() == 0.0, "vesna: and fills your tank")
	sc.leave()
	_leave()

func test_thorn_wood():
	_fresh()
	g.S.play_time = fposmod(11.0 - g.routines.FIRST, 24.0) * g.routines.HOUR
	_at_door("thorn")
	var sc = _land_at("thorn")
	var h = sc.home_folk
	ok(not _boss(sc).is_empty() and h.folk.size() == 4 and h.folk.any(func(a): return a.who.has("vharr")), "thorn: at home on Cradle, with two of Ilith's hunters waiting")
	var at: Vector2 = h._at(Vector2(0, 16))
	var hp: float = sc.player.hp
	var close := INF
	for i in range(420):
		sc.player.p = at + Vector2(sin(i * 0.01) * 200.0, 0)
		h.step(STEP)
		for a in h.pack:
			close = minf(close, (a.p as Vector2).distance_to(sc.player.p)) if i > 200 else close
	ok(h.pack.size() == 6 and h.pack.all(func(a): return (a.p as Vector2).distance_to(sc.player.p) < 420.0) and close > 40.0 and sc.player.hp == hp, "thorn: her pack walks with you, and keeps off (%.0f)" % close)
	h._speak(h.folk[2], true)
	_kill(sc)
	sc.leave()
	_leave()
	sc = _land_at("thorn")
	_frames(sc, 20)
	ok(sc.enemies.is_empty() and sc.home_folk.folk.filter(func(a): return a.who.has("vharr")).size() == 4 and sc.home_folk.pack.size() == 4, "thorn: then the Swarm's hunters live there again")
	sc.leave()
	_leave()

func test_warden_base():
	_fresh()
	var h = g.haunts
	_at_door("warden")
	ok(h.planet("warden") == int(g.mothers.by_id("base:vharr").wi) and h.spot("warden") == g.wjobs.hatch(h.planet("warden")) and g.holds.here() == "warden", "warden: at home in the Vharr war base, wherever that is")
	ok(str(g.db.planets[h.planet("warden")].name).to_lower() == str(h.HOMES.warden.planet), "warden: at Keth, in a new galaxy")
	ok(g.dhunts.places(h.planet("warden")).is_empty(), "warden: with no second place beside it")
	ok(g.holds.boats("warden").all(func(b): return g.wjobs.blind({"kind": "base", "p": g.mothers.pos(h.planet("warden"), "base")}, b.p)), "warden: Clan scouts listen where its guns can't turn")
	ok(str(h.prompt().get("kind", "")) == "deep" and g.holds.go_in("warden"), "warden: in by the tail, with no contract")
	var sc = g.scenes.mode_node
	ok(sc.has_method("deck_id") and not _boss(sc).is_empty() and sc.mission.stray and float(sc.mission.reward) == 0.0, "warden: there it is, and nobody pays")
	var cash: float = g.S.credits
	_kill(sc)
	sc.leave()
	_leave()
	var si: int = g.db.system_of(h.planet("warden"))
	ok(h.beaten("warden") and g.S.credits == cash and g.wjobs.quiet("base:vharr") and g.holds.guarded(si), "warden: dead, the guns are quiet and raiders keep away")
	ok(str(h.prompt().get("kind", "")) != "deep" and g.bosses.make("warden", si).is_empty(), "warden: the hatch stays shut")
	g.S.play_time = float(g.S.play_time) + g.holds.HUSH + 10.0
	ok(not g.holds.guarded(si), "warden: for a while")
	_fresh()
	g.mothers.st().lost["base:vharr"] = {"t": 0.0, "k": 0.0, "half": false}
	ok(not h.stands("warden") and g.holds.here(h.planet("warden")) == "" and not h.gossip(si).any(func(x): return "war base" in str(x.line)), "warden: no base, no hatchery")
	g.mothers.restore("base:vharr")

func test_king_voice():
	_fresh()
	_at_door("king")
	g.comms.said.clear()
	g.holds.clear()
	g.time += 100.0
	g.holds.step(0.5)
	ok(g.comms.said.size() == 1 and "Kneel" in str(g.comms.said[0]), "king: a voice off Terminus tells you to kneel")
	g.haunts.beat("king")
	g.comms.said.clear()
	g.time += 100.0
	g.holds.step(0.5)
	ok(g.comms.said.is_empty(), "king: and stops once he is dead")
