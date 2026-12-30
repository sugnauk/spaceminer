extends RefCounted
## The wild animals of space (flight/space_life.gd): the herds and what they do
## when left alone, scared or shot, a hunt of every kind and all five giants
## flown by a simple hand in a new ship, and what a body gives.
## Run with tools/test.sh wildlife.

const Data := preload("res://src/flight/space_life_data.gd")
const Model := preload("res://src/ui/codex_model.gd")
const FishBody := preload("res://src/art/fish_body.gd")
const DT := 1.0 / 30.0
const HUNT_DT := 1.0 / 20.0

var t
var g
var f

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_data, test_herds, test_rocks, test_trigger, test_moods, test_touch, test_hunts_cold, test_hunts_warm, test_hunts_odd, test_belt_hunts, test_giants_a, test_giants_b, test_attacks, test_stages, test_bodies, test_maps, test_save]

func ok(cond: bool, msg: String):
	t.ok(cond, "space life: " + msg)

## By the first herd of this water, nobody about; open: the rocks taken away.
func _fresh(water := "ice", open := true):
	t.fresh()
	f = g.life
	f.homes.clear()
	g.pilot.st().calm = 1.0e6
	for i in range(g.db.planets.size()):
		if (f.water_of(i) == water and g.rocks.belt(i) != "none") or (water == "wreck" and f._homes(i).any(func(h): return h.water == "wreck" and h.giant == "")):
			g.S.current = i
			break
	g.rocks.ensure(int(g.S.current))
	g.rebuild_all()
	f.wi_was = int(g.S.current)
	f.clear()
	g.S.worlds[int(g.S.current)]["warships"] = []
	for h in f.about(int(g.S.current)):
		if h.water == water and h.giant == "":
			g.S.player = h.p + Vector2(-400, 0)
			break
	if open:
		g.S.worlds[int(g.S.current)].rocks.clear()      # the belt comes back with the next fresh()
		g.rocks.rebuild(int(g.S.current))
	g.S.velocity = Vector2.ZERO

## One animal on its own, ahead of the ship.
func _one(k: String, off := 200.0) -> Dictionary:
	var h := {"p": (g.S.player as Vector2) + Vector2(off, 0), "water": Data.KINDS[k].water, "giant": k if int(Data.KINDS[k].rank) == 3 else "", "id": "test", "list": [], "met": true}
	var a: Dictionary = f.make(k, h.p)
	a.size = 0.5
	a.max = float(Data.KINDS[k].hp) * f.toughness()
	a.hp = a.max
	h.list.append(a)
	f.homes[int(g.S.current)] = []      # nobody else about
	f.herds = {"test": h}
	g.S.facing = 0.0
	return a

## What stands between you and the end: shields and hull.
func _left() -> float:
	return g.combat.flag_hp() + g.pilot.shield("f") + g.pilot.shield("r")

## Fly at it, hold the trigger, and step aside when it warns. Gives
## [killed, seconds, share of the hull lost].
func _hunt(a: Dictionary, limit: float, dodge := true) -> Array:
	var s := 0.0
	var lost := 0.0
	var was: float = _left()
	while s < limit and float(a.hp) > 0.0:
		var me: Vector2 = g.S.player
		var to: Vector2 = (a.p as Vector2) - me
		var way: Vector2 = to.normalized()
		var go: Vector2 = way if to.length() > 230.0 + f.half(a).x else (-way if to.length() < 130.0 + f.half(a).x else way.orthogonal() * 0.5)
		if dodge and str(a["do"]) in ["tell", "go"]:
			go = way.orthogonal()
		for z in f.haz:
			if dodge and z.kind == "pull":
				go = (me - (z.p as Vector2)).normalized()
			elif dodge and me.distance_to(z.p) < 80.0 and z.kind != "ring":
				go = (me - (z.p as Vector2)).normalized() if me.distance_to(z.p) > 1.0 else Vector2.UP
		if not g.S.worlds[int(g.S.current)].rocks.is_empty():
			if f._blocked(me, a.p) and to.length() < 330.0:
				go = way.orthogonal()          # round the rock for a clear shot
			go = g.ship.avoid(go)
		g.input_dir = go
		f.herds.test.p = a.p
		# a finger that lifts once a second until it has something
		g.sim_step(HUNT_DT, not f.target.is_empty() or fmod(s, 1.0) > 0.15)
		s += HUNT_DT
		var now: float = _left()
		lost += maxf(0.0, was - now)
		was = now
		if g.combat.flag_hp() < g.combat.flag_max() * 0.4:
			g.S.flag_hp = g.combat.flag_max()
			was = _left()
	g.input_dir = Vector2.ZERO
	if float(a.hp) > 0.0 and dodge:
		print("  got away: %s hp %d of %d, %d off, %s, %d hits, facing %.1f to it" % [a.k, a.hp, a.max, (a.p as Vector2).distance_to(g.S.player), a["do"], a.hits, angle_difference(float(g.S.facing), ((a.p as Vector2) - (g.S.player as Vector2)).angle())])
	return [float(a.hp) <= 0.0, s, lost / g.combat.flag_max()]

func test_data():
	_fresh()
	var each := {}
	for k in Data.KINDS:
		var d: Dictionary = Data.KINDS[k]
		each["%s%d" % [d.water, d.rank]] = true
		ok(FishBody.solid(k).x > 8.0, k + " has a body")
		for e in d.body:
			ok(g.loadout.LOOT.has(e[0]), "%s gives a thing the game knows: %s" % [k, e[0]])
		ok(d.temper == "shy" or (d.has("how") and d.has("bite")), k + " can fight if it does")
	ok(each.size() == 20, "every water has a common, uncommon, rare and giant animal")
	for w in Data.WATERS:
		ok(g.codex.by_key.has("thr_wild_" + w) and not Model.of(g, "thr_wild_" + w).is_empty(), "codex: the animals of " + w)
		ok(g.codex.by_key.has("thr_wild_" + f.giant_of(w)) and not Model.of(g, "thr_wild_" + f.giant_of(w)).is_empty(), "codex: the giant of " + w)

func test_herds():
	_fresh("ice", false)
	var giants := 0
	for i in range(g.db.planets.size()):
		var hs: Array = f._homes(i)
		giants += hs.filter(func(h): return h.giant != "").size()
		ok(hs.size() >= 4 or g.rocks.belt(i) == "none", "belt %d has its herds" % i)
	var share: float = float(giants) / g.db.planets.size()
	ok(share > 0.15 and share < 0.5, "about one planet in three has a giant (%d of %d)" % [giants, g.db.planets.size()])
	f.step(DT)
	ok(not f.herds.is_empty(), "a herd appears as you come near")
	var h: Dictionary = f.herds.values()[0]
	ok(h.list.size() >= 4, "with a few animals in it (%d)" % h.list.size())
	var from: Array = h.list.map(func(a): return a.p)
	for i in range(150):
		f.step(DT)
	ok(range(h.list.size()).any(func(i): return (from[i] as Vector2).distance_to(h.list[i].p) > 25.0), "they swim about")
	ok(h.list.all(func(a): return (a.p as Vector2).distance_to(h.p) < 700.0), "and stay together")
	g.S.player = (g.S.player as Vector2) + Vector2(60000, 0)
	f.step(DT)
	ok(f.herds.is_empty(), "they are gone from memory when you are")

func test_rocks():
	_fresh("ice", false)
	var wi := int(g.S.current)
	for h in f.about(wi):
		if not str(h.id).ends_with(":w"):
			var n: int = g.rocks.query(wi, h.p, 420.0).size()
			ok(n >= 3, "herd %s lives amongst asteroids (%d round it)" % [h.id, n])
		if h.calm:
			ok(not f.stock(h).any(func(k): return f.Data.KINDS[k].temper == "hunter"), "none that hunt pilots by the station")
	# where they are holds when asked again, and through a save
	var was: Array = f.about(wi).map(func(h): return h.p)
	g.S.life = JSON.parse_string(JSON.stringify(g.S.life))
	ok(f.about(wi).map(func(h): return h.p) == was, "a herd keeps to its rock")
	var id := "%d:0" % wi
	var old := int(f.st().host[id])
	g.S.worlds[wi].rocks.erase(g.rocks.by_id(wi, old))
	g.rocks.rebuild(wi)
	f.about(wi)
	ok(int(f.st().host[id]) != old and not g.rocks.by_id(wi, int(f.st().host[id])).is_empty(), "mined away, they find another")
	# nobody swims through stone for long
	g.S.player = f.about(wi)[0].p + Vector2(300, 0)
	f.clear()
	var inside := 0
	var who := {}
	var all := 0
	for i in range(450):
		g.S.play_time = float(g.S.play_time) + DT
		f.step(DT)
		if i % 15 == 0:
			for h in f.herds.values():
				for a in h.list:
					if float(a.z) < -40.0:
						continue                 # a giant passing underneath
					all += 1
					if not f._rock_in(a.p, -6.0, 0.0).is_empty():
						inside += 1
						who[a.k] = int(who.get(a.k, 0)) + 1
	ok(float(inside) / maxi(1, all) < 0.04, "they swim round rocks (%d of %d looks inside one: %s)" % [inside, all, who])
	# hiding, cover and a charge into a rock
	_fresh()
	var a := _one("char", 150.0)
	var r: Dictionary = _rock((g.S.player as Vector2) + Vector2(260, 60), 44.0)
	a.scare = 6.0
	a.from = g.S.player
	for i in range(150):
		f.step(DT)
	ok(f._blocked(g.S.player, a.p), "a scared animal hides behind a rock")
	a = _one("pike", 260.0)
	r.p = (g.S.player as Vector2) + Vector2(110, 0)
	g.rocks.rebuild(int(g.S.current))
	f._anger(a, 60.0)
	a["do"] = "tell"
	var stunned := false
	var left := _left()
	for i in range(90):
		f.step(DT)
		stunned = stunned or str(a["do"]) == "stun"
	ok(stunned and _left() >= left, "a pike that charges into a rock is stunned, and you are not hit")
	f.herds.clear()
	f.haz = [{"kind": "shard", "p": (g.S.player as Vector2) + Vector2(230, 0), "v": Vector2(-330, 0), "r": 7.0, "t": 0.0, "life": 1.5, "hurt": 0.1, "col": Color.WHITE, "done": false}]
	for i in range(45):
		f.step(DT)
	ok(_left() >= left, "a rock is cover from what a giant throws")

func _rock(p: Vector2, size: float) -> Dictionary:
	var wi := int(g.S.current)
	var dice := RandomNumberGenerator.new()
	var r: Dictionary = g.rocks.add_rock(g.S.worlds[wi], p, size, 0, -1, 20, wi, dice, false)
	g.rocks.rebuild(wi)
	return r

## One button mines and hunts.
func test_trigger():
	_fresh()
	var a := _one("bream", 170.0)
	var r: Dictionary = _rock((g.S.player as Vector2) + Vector2(0, 90), 30.0)
	g.dogfight.face_at = null
	g.dogfight.trigger_held = false
	ok(g.ship.pick_target(false, Vector2.ZERO).get("id", -1) == r.id, "the rock is in reach")
	ok(not f.aim().is_empty() and f.takes(), "nose on the animal: fire hunts")
	r.p = (g.S.player as Vector2) + Vector2(90, 0)
	g.rocks.rebuild(int(g.S.current))
	ok(f.aim().is_empty(), "an animal behind the rock you point at: fire mines")
	r.p = (g.S.player as Vector2) + Vector2(0, 90)
	g.rocks.rebuild(int(g.S.current))
	g.S.facing = PI * 0.5
	ok(f.aim().is_empty() and not f.takes(), "nose on the rock: fire mines")
	g.dogfight.face_at = a.p
	ok(not f.aim().is_empty(), "pointer on the animal: fire hunts")
	g.dogfight.face_at = r.p
	ok(f.aim().is_empty(), "pointer on the rock: fire mines")
	g.dogfight.face_at = null
	g.S.facing = 0.0
	g.dogfight.trigger_held = true
	f.was_held = true
	f.hunter = false
	ok(f.aim().is_empty(), "a trigger held for mining doesn't turn on an animal that swims past")
	f._anger(f.make("pike", a.p), 5.0)
	a.mad = 5.0
	ok(not f.aim().is_empty(), "one that is after you comes first")

func test_moods():
	_fresh()
	var a := _one("sprat", 100.0)
	g.S.velocity = Vector2(300, 0)
	f.step(DT)
	ok(float(a.scare) > 0.0, "a fast ship scares a sprat")
	var d0: float = (a.p as Vector2).distance_to(g.S.player)
	for i in range(30):
		f.step(DT)
	ok((a.p as Vector2).distance_to(g.S.player) > d0 + 30.0, "and it goes away from you")
	g.S.velocity = Vector2.ZERO
	a = _one("char", 330.0)
	var least := INF
	for i in range(1800):
		f.step(DT)
		least = minf(least, (a.p as Vector2).distance_to(g.S.player))
	ok(least < 130.0, "a ship that lies still gets a visit (%d)" % least)
	a = _one("pike", 100.0)
	var came := false
	for i in range(900):
		f.herds.test.p = g.S.player
		f.step(DT)
		came = came or float(a.mad) > 0.0
	ok(came, "a pike comes for a ship that stays close")
	a = _one("rime", 150.0)
	for i in range(600):
		f.herds.test.p = (g.S.player as Vector2) + Vector2(150, 0)
		f.step(DT)
	ok(float(a.mad) <= 0.0 and float(a.z) > -60.0, "a giant comes up for a look and leaves you alone")

## Holding fire turns the nose onto an animal, as on a phone.
func test_touch():
	_fresh()
	var a := _one("bream", 0.0)
	a.p = (g.S.player as Vector2) + Vector2(120, 130)
	g.dogfight.trigger_held = false
	g.dogfight.face_at = null
	f.aim()                       # it is in your sights
	g.dogfight.trigger_held = true
	f.aim()
	var w = g.dogfight.want_face()
	ok(w != null and absf(angle_difference(float(w), 0.82)) < 0.5, "the nose turns to the animal while you fire")
	g.dogfight.trigger_held = false
	ok(g.dogfight.want_face() == null, "and not when you don't")
	ok(float(a.hp) == float(a.max), "looking hurts nobody")
	g.ship.firing = true
	f.target = {}
	ok(f.aim().is_empty(), "mining a rock doesn't shoot the animals beside it")
	g.ship.firing = false

func test_hunts_cold():
	_hunts(["ice", "gas"])

func test_hunts_warm():
	_hunts(["hot"])

func test_hunts_odd():
	_hunts(["veil", "wreck"])

## The same between the rocks, on the trigger that also mines.
func test_belt_hunts():
	var rows: Array = []
	for k in ["sprat", "char", "pike", "rime"]:
		_fresh("ice", false)
		g.S.player = f.about(int(g.S.current))[0].p
		var a := _one(k)
		var r := _hunt(a, 200.0)
		rows.append("%s %.0fs %d%%" % [k, r[1], roundi(r[2] * 100)])
		ok(r[0], "%s can be hunted in the belt (%.0f s)" % [k, r[1]])
	print("hunts, in the belt: ", ", ".join(rows))

func _hunts(waters: Array):
	var rows: Array = []
	for k in Data.KINDS:
		if int(Data.KINDS[k].rank) == 3 or not Data.KINDS[k].water in waters:
			continue
		_fresh(Data.KINDS[k].water)
		var a := _one(k)
		var r := _hunt(a, 90.0)
		rows.append("%s %.0fs %d%%" % [k, r[1], roundi(r[2] * 100)])
		ok(r[0], "%s can be brought down in a new ship (%.0f s)" % [k, r[1]])
		ok(r[2] < 0.8, "%s doesn't kill somebody who steps aside (%d%%)" % [k, roundi(r[2] * 100)])
		ok(f.bodies.size() == 1, k + " leaves a body")
	print("hunts, new ship: ", ", ".join(rows))

func test_giants_a():
	_giants(["rime", "cock"])

func test_giants_b():
	_giants(["furnace", "bride", "master"])

func _giants(who: Array):
	var rows: Array = []
	for k in who:
		_fresh(Data.KINDS[k].water)
		var a := _one(k)
		a.z = -12.0
		var r := _hunt(a, 300.0)
		rows.append("%s %.0fs %d%%" % [k, r[1], roundi(r[2] * 100)])
		ok(r[0], "%s can be killed in a new ship (%.0f s)" % [k, r[1]])
		ok(r[1] > 40.0, "%s is a real fight (%.0f s)" % [k, r[1]])
		ok(int(g.S.stats.get("alphas", 0)) == 1, "%s counts as an alpha" % k)
		_fresh(Data.KINDS[k].water)
		a = _one(k)
		a.z = -12.0
		r = _hunt(a, 45.0, false)
		rows.append("standing in its way %d%% in 45 s" % roundi(r[2] * 100))
		ok(r[2] > 0.3, "%s hurts a pilot who doesn't step aside (%d%%)" % [k, roundi(r[2] * 100)])
	print("giants, new ship: ", ", ".join(rows))

## A giant's two stages: something to shoot out in each, and new moves.
func test_stages():
	for k in Data.KINDS:
		var d: Dictionary = Data.KINDS[k]
		if int(d.rank) < 3:
			continue
		ok(d.how2.size() == 3 and not str(d.how2[0]) in d.how and str(d.how2[1]) == "ram_late", "%s: one new attack late on, and one held back" % k)
		_fresh(d.water)
		var a := _one(k, 260.0)
		var h: Dictionary = f.herds.test
		a.a = 0.0
		f._anger(a, 40.0)
		ok(f.soft(a) == 2 and is_equal_approx(f.tell(a), f.TELL_BIG), "%s: its tail glows" % k)
		var tail: Vector2 = (a.p as Vector2) - Vector2(f.half(a).x * 0.8, 0)
		var hp: float = a.hp
		f.hurt(h, a, float(a.goal_hp) + 1.0, tail)
		ok(bool(a.down) and str(a["do"]) == "stun" and f.soft(a) < 0, "%s: shot out, it is stunned" % k)
		hp = a.hp
		f.hurt(h, a, 10.0, a.p)
		ok(absf(hp - float(a.hp) - 10.0 * f.DOWN_K) < 0.01, "%s: and every shot counts the most" % k)
		f.hurt(h, a, (float(a.hp) - float(a.max) * 0.45) / f.DOWN_K, a.p)
		ok(int(a.stage) == 1 and f.soft(a) == 0 and f._move(a) == d.how2[0], "%s: half dead, its head glows and it fights another way" % k)
		a.n = 1
		ok(f.how(a) == "ram" and f.tell(a) > f.TELL_BIG + 0.5, "%s: it holds a charge back" % k)

func test_attacks():
	for k in Data.KINDS:
		var d: Dictionary = Data.KINDS[k]
		if not d.has("how"):
			continue
		_fresh(d.water)
		for n in range(d.how.size()):
			var a := _one(k, 160.0)
			a.n = n
			a.z = 0.0
			f.haz.clear()
			f._anger(a, 60.0)
			var told := 0.0
			var hit := false
			var hp: float = g.combat.flag_max()
			for i in range(360):
				var was: float = _left()
				g.S.velocity = Vector2.ZERO
				f.step(DT)
				told += DT if str(a["do"]) == "tell" else 0.0
				if _left() < was - 0.5 or g.combat.flag_down():
					hit = true
					break
			ok(told > 0.6, "%s warns before its %s" % [k, d.how[n]])
			ok(hit, "%s's %s hits a ship that sits there" % [k, d.how[n]])
			ok(hp > 0.0 and not g.combat.flag_down(), "but one hit is never the end")
			_fresh(d.water)

func test_bodies():
	_fresh()
	var a := _one("pike", 60.0)
	var n0: int = g.loadout.locker_used()
	var h0 := int(g.crafting.loot_have("hide"))
	a.hits = 3
	f.hurt(f.herds.test, a, 1.0e6, a.p)
	ok(f.herds.test.list.is_empty() and int(f.st().kills.pike) == 1 and int(g.S.stats.hunted) == 1, "a kill is counted")
	ok(f.bodies[0].clean, "few hits is a clean kill")
	g.S.player = f.bodies[0].p
	for i in range(90):
		f.step(DT)
	ok(f.bodies.is_empty() and g.loadout.locker_used() > n0, "flying over it takes it aboard")
	ok(int(g.crafting.loot_have("hide")) > h0, "its hide is there to craft with")
	var b := {"k": "bride", "p": g.S.player, "clean": true, "giant": true, "size": 0.5}
	var got: Dictionary = f.body(b)
	ok(int(got.trophy) == 2 and int(got.prime) == 3, "a giant gives trophies and prime hides")
	# no room anywhere: nothing breaks, and you are told
	for i in range(80):
		f.take({"k": "bride", "p": g.S.player, "clean": true, "giant": true, "size": 0.5})
	ok(g.loadout.locker_used() <= g.loadout.locker_cap(), "the locker never overfills")
	# the herd remembers
	_fresh()
	var h: Dictionary = f.about(int(g.S.current))[0]
	var full: int = f.stock(h).size()
	f.st().gone[h.id] = [float(g.S.play_time), 3]
	ok(f.stock(h).size() == maxi(0, full - 3), "a hunted herd is smaller")
	g.S.play_time = float(g.S.play_time) + f.RESTOCK * 1.01
	ok(f.stock(h).size() >= 4, "and grows back")

func test_maps():
	_fresh("ice", false)
	var wi := int(g.S.current)
	ok(f.marks(wi).is_empty(), "nothing on the map before you look")
	f.chart(wi, g.S.player, 2500.0)
	ok(not f.marks(wi).is_empty(), "a ping puts a herd on the map")
	g.S.play_time = float(g.S.play_time) + f.RESTOCK * 1.1
	ok(f.marks(wi).is_empty(), "until the trail goes cold")

func test_save():
	_fresh()
	f.st().kills["pike"] = 2
	f.st().giants["3"] = 50.0
	var s = JSON.parse_string(JSON.stringify(g.S.life))
	g.S.life = s
	ok(int(f.st().kills.pike) == 2 and float(f.st().giants["3"]) == 50.0, "kills and dead giants are saved")
	g.S.erase("life")
	ok(f.st().kills.is_empty(), "an old save starts with none")
