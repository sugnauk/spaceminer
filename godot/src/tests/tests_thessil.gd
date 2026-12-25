extends RefCounted
## The Thessil as friends (factions/kith.gd): their four kinds of job flown to
## the end and failed (careers/thessil_jobs.gd), what Sprig carries and finds,
## and what the Bloom pack does.

const Desk := preload("res://src/stations/kith_desk.gd")
const Throwables := preload("res://src/onfoot/throwables.gd")
const Ships := preload("res://src/factions/kith_ships.gd")

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_welcome, test_sow, test_rounds, test_herd, test_blight, test_sprig, test_bloom, test_ships]

func ok(c: bool, what: String):
	t.ok(c, what)

func _setup():
	t.fresh()
	if g.get("scenes") != null and g.scenes.in_mode():
		g.scenes.exit({})
	g.S.contracts.offers.clear()
	g.S.contracts.active.clear()
	for h in [3, 6]:
		if not g.S.hull_owned.has(h):
			g.S.hull_owned.append(h)
	g.S.velocity = Vector2.ZERO
	for w in g.S.worlds:
		w.warships = []

## tier: how hard, once they know you.
func _take(kind: String, tier := 0) -> Dictionary:
	var o: Dictionary = {}
	for i in range(80):
		o = g.kith.job("thessil", kind)
		if int(o.get("tier", -1)) == tier:
			break
	ok(not o.is_empty() and str(o.faction) == "thessil" and int(o.tier) == tier, "the envoy has a %s job" % kind)
	g.kith.offers("thessil")
	ok(g.kith.take("thessil", o) == "", "and you can take it")
	g.rocks.ensure(int(o.planet))
	g.S.current = int(o.planet)
	g.S.player = (o.site as Vector2) + Vector2(4000, 0)
	_step(0.1)
	return o

func _step(secs: float, dt := 0.1):
	for i in range(maxi(1, int(secs / dt))):
		g.time += dt
		g.jobs.step(int(g.S.current), g.S.player, dt)

func _on(o: Dictionary) -> bool:
	return g.S.contracts.active.has(o)

func _raiders(o: Dictionary) -> Array:
	return g.tjobs.ships(o).filter(func(s): return str(s.fac) == "rust")

func _clear(o: Dictionary):
	for s in _raiders(o):
		g.S.worlds[int(o.planet)].warships.erase(s)

func test_welcome():
	_setup()
	var k = g.kith
	ok(k.offers("thessil").size() == 1 and str(k.offers("thessil")[0].kind) == "sow", "a stranger is asked for one sowing run")
	k.did("thessil", "sow")
	g.orgs.change("thessil", 150.0, "test")
	ok(k.trust("thessil") == 2 and k.trust("oruun") == 0 and k.waiting("thessil") == ["sprig", "bloom"], "their trust is their own, with two gifts of its own")
	var kinds: Array = k.offers("thessil").map(func(o): return str(o.kind))
	ok(["rounds", "herd", "blight", "sow"].all(func(x): return kinds.has(x)), "a guest is asked for every kind of work (%s)" % ", ".join(kinds))
	var v: float = g.orgs.value("thessil")
	k.harmed({"model": "vx_thessil_boat"}, "assault")
	ok(g.orgs.value("thessil") < v and g.orgs.value("oruun") == 0.0, "firing on one of their ships costs their trust")
	var room = Node.new()
	var d = Desk.new(g, room, "thessil")
	for tab in ["work", "gifts", "you"]:
		d.pick_tab(tab)
		ok(d.box.get_child_count() > 2, "their envoy's %s page is filled" % tab)
	d.free()
	room.free()
	ok(preload("res://src/onfoot/cast.gd").key_of(str(k.RACES.thessil.envoy)) == "imbry", "and the envoy has a face")

func test_sow():
	_setup()
	var o := _take("sow")
	var full := float(o.reward.credits)
	g.S.velocity = Vector2(60, 0)
	g.S.player = o.spots[0].p
	_step(1.0)
	ok(int(o.got) == 0, "too slow, and the seed doesn't bite")
	g.S.velocity = Vector2(180, 0)
	for sp in o.spots.duplicate():
		g.S.player = (sp.p as Vector2) + Vector2(100, 0)
		_step(0.3)
	ok(int(o.got) == int(o.n) and _on(o), "a fast pass each seeds them all")
	_step(5.0)
	ok(not _on(o) and float(o.reward.credits) > full, "they take root, and a run without a stop pays more")
	ok((g.tjobs.st().green[str(int(o.planet))] as Array).size() == int(o.n), "the rocks stay green")
	ok(g.kith.trust("thessil") == 1, "and you are a Guest")
	o = _take("sow", 1)
	full = float(o.reward.credits)
	g.S.velocity = Vector2(180, 0)
	g.S.player = o.spots[0].p
	_step(0.2)
	ok(_raiders(o).size() > 0, "harder runs bring pirates")
	_clear(o)
	_step(5.0)
	g.S.velocity = Vector2.ZERO
	_step(0.5)
	ok(not bool(o.even), "a stop between two rocks is noticed")
	g.S.velocity = Vector2(180, 0)
	for sp in o.spots.duplicate():
		g.S.player = sp.p
		_step(0.3)
	_step(5.0)
	ok(not _on(o) and is_equal_approx(float(o.reward.credits), full), "and pays the usual")

func test_rounds():
	_setup()
	g.kith.did("thessil", "sow")
	var o := _take("rounds")
	var boats: Array = g.tjobs.ships(o)
	ok(boats.size() == int(o.n) and boats.all(func(s): return str(s.model) == "vx_thessil_boat"), "the sick wait aboard Thessil boats")
	var left: Array = o.spots.map(func(sp): return float(sp.left))
	_step(3.0)
	ok(o.spots.map(func(sp): return float(sp.left)) == left, "no clock runs before you are there")
	# a fair pilot, the most urgent first, at cruising speed for a small ship
	var at: Vector2 = o.site
	for i in range(3000):
		if not _on(o):
			break
		var sp: Dictionary = g.tjobs.urgent(o)
		if not sp.is_empty():
			at = at.move_toward((sp.p as Vector2) + Vector2(50, 0), 150.0 * 0.1)
		g.S.player = at
		_step(0.1)
	ok(not _on(o) and int(o.got) == int(o.n), "a steady round reaches every one in time (%d of %d)" % [int(o.got), int(o.n)])
	o = _take("rounds")
	g.S.player = (o.site as Vector2) + Vector2(1400, 0)
	_step(400.0, 0.5)
	ok(not _on(o) and int(o.got) == 0, "leave them waiting and the job is lost")
	ok(g.tjobs.ships(o).is_empty(), "and nobody is left behind")

func test_herd():
	_setup()
	g.kith.did("thessil", "sow")
	for tier in [0, 1]:
		var o := _take("herd", tier)
		var c: Vector2 = o.site
		var mouth := Vector2.from_angle(float(o.gap))
		var secs := 0.0
		var me: Vector2 = c + mouth * 1200.0
		var sp: Dictionary = {}
		while _on(o) and secs < 400.0:
			_clear(o)
			# one at a time: a pilot who turns for whichever is nearest hangs
			# between two pods on either side and brings neither home
			if not sp.is_empty() and str(sp.st) != "wait":
				sp = {}
			var pick := sp.is_empty()
			for x in o.spots:
				if pick and str(x.st) == "wait" and (sp.is_empty() or (x.p as Vector2).distance_to(c) < (sp.p as Vector2).distance_to(c)):
					sp = x
			if not sp.is_empty():
				var off: Vector2 = (sp.p as Vector2) - c
				var lined: bool = absf(wrapf(off.angle() - float(o.gap), -PI, PI)) < 0.45
				var goal := c if lined else c + mouth * 420.0
				var want: Vector2 = (sp.p as Vector2) + ((sp.p as Vector2) - goal).normalized() * 110.0
				me = me.move_toward(want, 190.0 * 0.1)
			g.S.player = me
			_step(0.1)
			secs += 0.1
		ok(not _on(o) and int(o.got) == int(o.n), "tier %d: driven from behind, every pod goes home (%d of %d in %d s)" % [tier, int(o.got), int(o.n), int(secs)])
	var o2 := _take("herd")
	g.S.player = (o2.site as Vector2) + Vector2(4000, 0)
	_step(60.0)
	ok(int(o2.got) == 0 and o2.spots.all(func(sp): return (sp.p as Vector2).distance_to(o2.site) < 1700.0), "left alone they neither go home nor get lost (%d home, %s off)" % [int(o2.got), str(o2.spots.map(func(sp): return int((sp.p as Vector2).distance_to(o2.site))))])

func test_blight():
	_setup()
	g.kith.did("thessil", "sow")
	var o := _take("blight")
	ok(not g.tjobs.guns_free(), "your guns stay safe on the way there")
	var full := float(o.reward.credits)
	g.S.player = o.site
	_step(4.0)
	ok((o.clots as Array).size() > 0 and g.tjobs.guns_free(), "the blight comes in, and you can fire at it")
	var x: Dictionary = o.clots[0]
	for i in range(2):
		g.dogfight.spawn(x.p, Vector2.ZERO, 1.0, 5.0, 0, "you")
		_step(0.1)
	ok(int(o.got) == 1, "two rounds break a clot")
	g.pilot.st().sh_f = -1.0
	g.pilot.st().sh_r = -1.0
	for i in range(900):
		if not _on(o):
			break
		if not (o.clots as Array).is_empty():
			var near: Dictionary = o.clots[0]
			for y in o.clots:
				if (y.p as Vector2).distance_to(o.site) < (near.p as Vector2).distance_to(o.site):
					near = y
			g.S.player = near.p
		g.pilot.st().sh_f = -1.0
		g.pilot.st().sh_r = -1.0
		_step(0.1)
	ok(not _on(o) and int(o.beds) == g.tjobs.BEDS and is_equal_approx(float(o.reward.credits), g.pay.tidy(full)), "your shields burn the rest, and a whole garden pays in full")
	o = _take("blight")
	g.S.player = (o.site as Vector2) + Vector2(900, 0)
	_step(0.1)
	g.S.player = (o.site as Vector2) + Vector2(4000, 0)
	_step(120.0)
	ok(not _on(o) and int(o.beds) == 0, "with nobody there it takes the garden")

class Site:
	var g
	var player := {"p": Vector2.ZERO, "face": 0.0, "hp": 20.0}
	var dead := false
	var enemies: Array = []
	var allies: Array = []
	var vip := {}
	var mission := {}
	var deck_z := 0.0
	var t := 0.0
	var rng := RandomNumberGenerator.new()
	var up: Array = []
	func floor_at(_p) -> bool:
		return true
	func los(_a, _b) -> bool:
		return true
	func revive(a):
		a.down = false
		up.append(a)

func test_sprig():
	_setup()
	var had: int = g.personal.pack_slots()
	g.kith.did("thessil", "sow")
	ok(g.kith.give("thessil", "sprig") and str(g.companions.active().kind) == "sprig", "Sprig comes with you")
	ok(g.personal.pack_slots() == had + 4, "and its basket carries four more")
	var s := Site.new()
	s.g = g
	var sp = preload("res://src/onfoot/sprig.gd").new(s)
	g.personal.st().medpens = 0
	for i in range(600):
		sp.step(0.05)
	ok(sp.left() <= 2, "left in peace it finds you something")
	s.enemies = [{"p": Vector2(100, 0), "dead": false, "state": "fight"}]
	var had_left: int = sp.left()
	for i in range(3000):
		sp.step(0.05)
	ok(sp.left() == had_left and sp.p.distance_to(s.player.p) < 40.0, "in a fight it stays at your heels")
	s.enemies = []
	for i in range(9000):
		sp.step(0.05)
	ok(sp.left() >= 0 and sp.left() < had_left, "a few times a job, never more than three (%d left)" % sp.left())
	for i in range(80):
		s.player.p += Vector2(4, 0)
		sp.step(0.05)
	ok(sp.p.distance_to(s.player.p) < 60.0, "and it keeps up")

func test_bloom():
	_setup()
	ok(g.boosts.nades("bloom") == 0, "no pack before they trust you")
	g.kith.did("thessil", "sow")
	g.orgs.change("thessil", 150.0, "test")
	ok(g.kith.give("thessil", "bloom") and g.boosts.nades("bloom") == 1 and g.boosts.room("bloom") == 0, "a friend gets one")
	g.personal.st()["nade"] = "bloom"
	g.boosts.spend_nade("bloom")
	ok(g.boosts.nades("bloom") == 0, "thrown, it is gone for a while")
	g.boosts.step(91.0)
	ok(g.boosts.nades("bloom") == 1, "and flowers again")
	var s := Site.new()
	s.g = g
	var mate := {"p": Vector2(40, 0), "hp": 30.0, "max_hp": 100.0, "down": false}
	var hurt := {"p": Vector2(-50, 0), "hp": 0.0, "max_hp": 100.0, "down": true}
	var far := {"p": Vector2(400, 0), "hp": 30.0, "max_hp": 100.0, "down": false}
	s.allies = [mate, hurt, far]
	var th = Throwables.new(s)
	th.blooms.append({"p": Vector2.ZERO, "t": 0.0, "a": 0.0})
	for i in range(260):
		th.step(0.05)
	ok(float(s.player.hp) > 60.0 and float(mate.hp) > 90.0, "it heals you and whoever is near (%d, %d)" % [int(s.player.hp), int(mate.hp)])
	ok(not hurt.down and is_equal_approx(float(far.hp), 30.0), "gets up who is down beside it, and nobody far away")
	ok(th.blooms.is_empty(), "then it withers")

## Their ships (factions/kith_ships.gd): who flies them and where, that they
## are earned and never sold, and that hurting one is remembered.
func test_ships():
	_setup()
	var tf = g.traffic
	tf.build()
	var seen := {}
	var astray: Array = []
	for a in tf.agents:
		var m := str(a.model)
		if not Ships.has(m):
			continue
		seen[m] = int(seen.get(m, 0)) + 1
		if str(a.role) != str(Ships.SHIPS[m].role) or a.has("lead") or str(a.fac) != "civilian" or tf.culture_of(g.db.system_of(int(a.home))) == "vharr":
			astray.append([m, a.role, a.home])
	ok(Ships.SHIPS.keys().all(func(m): return seen.has(m)), "their ships fly among the rest %s of %d" % [seen, tf.agents.size()])
	for m in Ships.SHIPS:
		ok(tf.agents.any(func(a): return str(a.model) == m and tf.system_key(g.db.system_of(int(a.home))) == Ships.HOME), "%s always works out of Crossroads" % m)
	ok(astray.is_empty(), "with freight and passengers only, and never from a Vharr port %s" % str(astray))
	var n := 0
	for m in seen:
		n += int(seen[m])
	ok(n * 4 < tf.agents.size(), "most ships are still human ones")
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var home := 0
	var clans := 0
	var wrong := 0
	for i in range(400):
		home += 1 if Ships.guest("hauler", "traders", "crossroads", rng) != "" else 0
		clans += 1 if Ships.guest("hauler", "rust", "", rng) != "" else 0
		wrong += 1 if ["police", "bandit", "patrol"].any(func(r): return Ships.guest(r, "concord", "", rng) != "") or Ships.guest("hauler", "vharr", "", rng) != "" else 0
	ok(wrong == 0, "never a patrol, a raider or a guest of the Vharr")
	ok(home > clans * 4 and clans > 0, "many where they live, few among the Clans (%d, %d of 400)" % [home, clans])
	g.S.credits = 9e6
	for m in Ships.SHIPS:
		var i: int = g.purchases._hull_id(str(m).trim_prefix("vx_ship_"))
		ok(g.laurels.earned_only(i) and g.hull_lock(i) != "" and not g.select_hull(i) and g.purchases.rentals.lock(i, 2) != "", "no yard sells or rents the %s: %s" % [g.db.hull(i).name, g.hull_lock(i)])
		ok(g.laurels.tag(i) == "EARN IT", "and its tag counts no jobs")
		g.orgs.change(str(g.kith.RACES[Ships.race_of(m)].org), 100.0, "test")
		var v: float = g.orgs.value(str(g.kith.RACES[Ships.race_of(m)].org))
		g.kith.harmed({"model": m}, "assault")
		ok(g.orgs.value(str(g.kith.RACES[Ships.race_of(m)].org)) < v, "firing on one costs their trust")
		ok(Ships.flame(m, Color.BLUE) != Color.BLUE and Ships.flame("vx_ship_mule", Color.BLUE) == Color.BLUE, "its engines burn their own colour")
