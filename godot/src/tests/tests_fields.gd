extends RefCounted
## Settlement and convoy contracts (planets/field_jobs.gd): the board has
## them, their ground can be walked and is only theirs, and each plays
## through from landing to pay on your own feet, with its variations.

const Gen := preload("res://src/planets/surface_gen.gd")
const FieldJobs := preload("res://src/planets/field_jobs.gd")
const Legs := preload("res://src/tests/tests_streets.gd").Legs
const Score := preload("res://src/core/score.gd")
var t
var g
var h

func _init(tests):
	t = tests
	g = tests.g
	h = preload("res://src/tests/tests_missions.gd").new(tests)

func suites() -> Array:
	return [test_field_board, test_field_ground, test_settle, test_settle_defences, test_settle_people, test_settle_chores, test_settle_evac, test_settle_heavies, test_convoy_rocks, test_convoy_charge, test_convoy_ridge, test_convoy_medicine, test_convoy_missed, test_ride, test_specialists]

func ok(c: bool, what: String):
	t.ok(c, what)

func _offer(ty: String, illegal := false) -> Dictionary:
	for si in range(g.db.systems.size()):
		var o: Dictionary = g.ground.field_offer(si, 1, ty, illegal)
		if not o.is_empty():
			return o
	return {}

func _start(ty: String, sv := "", patch := {}, illegal := false) -> Variant:
	var o := _offer(ty, illegal)
	g.S.current = int(o.wi)
	g.S.worlds[int(o.wi)].warships = []
	var p := {"dil": null, "bonus": null, "mtwist": null, "tier": 1, "foe": "guard" if illegal else "bandit", "seed": 4242, "reward": 1000.0, "sv": sv if sv != "" else null}
	p.merge(patch, true)
	var room = h._land(o, p)
	if room != null:
		room.bot = Legs.new()
	return room

func _run(room, secs: float, each: Callable) -> float:
	var i := 0
	while i * 0.05 < secs and not room.street.over:
		each.call()
		room._process(0.05)
		i += 1
	return i * 0.05

func _at(room, p: Vector2):
	room.player.p = p
	room.bot.move_dir = Vector2.ZERO

func _slay(room):
	for e in room.enemies:
		if not e.dead:
			room.hurt_enemy(e, 99999.0, room.player.p, true)

func test_field_board():
	var seen := {}
	for si in range(mini(12, g.db.systems.size())):
		for salt in range(10):
			for bad in [false, true]:
				var o: Dictionary = g.ground.field_offer(si, salt, "", bad)
				if o.is_empty():
					continue
				seen[str(o.type) + str(o.get("sv", "")) + ("!" if bad else "")] = o
				if g.db.system_of(int(o.wi)) != si or bool(o.illegal) != bad or "%s" in str(o.desc):
					ok(false, "%s is posted right" % str(o))
	for k in ["settle", "settleevac", "convoy", "ride", "convoy!"]:
		ok(seen.has(k), "the boards post %s (%s)" % [k, str(seen.keys())])
	var pay := func(k: String) -> float:
		var td: Dictionary = g.ground.SURFACE_TYPES[k]
		return float(td.pay)
	ok(pay.call("settle") == 1.5 and pay.call("convoy") == 1.35 and g.ground.CORP_PAY == 2.2, "they pay what the plan says")
	for k in FieldJobs.FIELD:
		ok(Score.JOB_MUSIC.get(k, "") == "line", "%s has its music" % k)
		ok(g.mlog.TYPES.has("surface:" + k), "%s is in the mission log" % k)

func test_field_ground():
	for kind in ["settlement", "gorge"]:
		for sd in range(1, 9):
			var m: Dictionary = Gen.generate({"kind": kind, "seed": sd * 7919, "ptype": "rocky", "name": "x", "i": 0})
			var r: PackedByteArray = Gen.reach(m, Gen.tile_of(m.spawn))
			var pts: Array = []
			if kind == "settlement":
				pts = m.town.gates.values() + m.town.roads.values().map(func(q): return q[0]) + [m.town.door, m.town.cart, m.town.drop] + m.town.shuttles
				ok(m.town.homes.size() >= 6, "village %d has homes" % sd)
			else:
				pts = [m.gorge.road[0], m.gorge.road[-1], m.gorge.narrows.rocks, m.gorge.ridge.spot, m.gorge.ford.road]
			ok(pts.all(func(p): return r[Gen.idx(Gen.tile_of(p).x, Gen.tile_of(p).y)] != 0), "%s %d: you can walk everywhere the job needs" % [kind, sd])
	# the wild site itself is what it was
	var room = _start("settle")
	ok(room != null and str(room.map.kind) == "settlement" and str(g.sites.site(str(room.contract.site_key)).kind) != "settlement", "the village is there for the contract, the site is unchanged")

func test_settle():
	var room = _start("settle")
	var job = room.street.job
	var cr := float(g.S.credits)
	ok(job.living() == 9 and room.enemies.is_empty() and job.stage == "prep", "nine settlers, two minutes, nobody shooting yet")
	_at(room, job.tn.cart + Vector2(0, 30))
	room._process(0.05)
	ok(room.near is Dictionary and str(room.near.get("do", "")) == "take", "the cart hands out what it has")
	room.interact()
	ok(job.carry == "turret" and room.street.pace() < 1.0, "a turret in your arms slows you down")
	_at(room, job.tn.gates[job.roads[0]].lerp(job.tn.door, 0.25))
	room.bot.aim_dir = (job.tn.gates[job.roads[0]] - room.player.p).normalized()
	_run(room, 0.3, func(): pass)
	room.interact()
	ok(job.turrets.size() == 1 and job.carry == "", "and it goes down where you look")
	_at(room, job._bell() + Vector2(0, 14))
	room._process(0.05)
	room.interact()
	_run(room, 1.0, func(): pass)
	ok(job.stage == "wave" and job.wave == 1, "the bell brings them early")
	var most := 0
	var walked := [0.0]
	for w in range(job.waves):
		var secs := _run(room, 40.0, func(): room.player.hp = 500.0)
		most = maxi(most, room.street.standing())
		if w == 0:
			var near: float = room.enemies.map(func(e): return e.p.distance_to(job.tn.door)).min()
			ok(near < 420.0 or room.enemies.any(func(e): return e.dead), "they come in through the gates (%d away after %.0f s)" % [int(near), secs])
		var i := 0
		while job.wave == w + 1 and job.stage == "wave" and i < 60 and not room.street.over:
			_slay(room)
			job.herd.clear()
			_run(room, 1.0, func(): room.player.hp = 500.0)
			i += 1
		if not room.street.over:
			ok(job.stage == "lull", "wave %d beaten: time to mend" % (w + 1))
			job.left = 0.1
	ok(most >= 3, "a real fight (%d at once)" % most)
	ok(room.street.over and g.ground.active().is_empty() and float(g.S.credits) > cr, "held: paid on the spot")

func test_settle_defences():
	var room = _start("settle", "", {"tier": 3})
	var job = room.street.job
	var gate: Vector2 = job.tn.gates.w
	job.stock.turret = 2
	job.carry = "turret"
	_at(room, gate + Vector2(120, 0))
	room.aim = Vector2.LEFT
	job._place()
	var tu: Dictionary = job.turrets[0]
	job.stage = "wave"
	job.wave = 1
	var e: Dictionary = room.street.attacker(gate + Vector2(-60, 0), job.tn.door)
	var hp := float(e.hp)
	_at(room, job.tn.door)
	_run(room, 2.5, func(): pass)
	ok(float(e.hp) < hp or e.dead, "a turret shoots what comes in front of it")
	var far: Dictionary = room.street.attacker(tu.p + Vector2(-350, 0), job.tn.door)
	ok(job._sight(tu).get("n", -1) != far.n, "but not that far in the dusk")
	job.carry = "light"
	_at(room, gate + Vector2(90, 40))
	room.aim = Vector2.LEFT
	job._place()
	ok(job.lit(far.p) and not job.lit(tu.p + Vector2(300, 0)), "a floodlight lights the road it points down")
	# barricades: in the way, round them if there is a way, through them if not
	job.carry = "wall"
	_at(room, gate + Vector2(60, 0))
	room.aim = Vector2.LEFT
	var n: int = room.covers.size()
	job._place()
	var w: Dictionary = job.walls[0]
	ok(room.covers.size() == n + 3 and room.blocked(w.p, 6.0), "a barricade is cover and stands in the way")
	room.street.hurt_thing(w, 9999.0, gate)
	ok(room.covers.size() == n and not room.blocked(w.p, 6.0), "until it is shot to pieces")
	room.street.hurt_thing(tu, 9999.0, gate)
	_slay(room)
	_at(room, tu.p + Vector2(0, 26))
	room._process(0.05)
	ok(str(room.near.get("do", "")) == "fix", "a broken turret can be mended")
	room.interact()
	_run(room, 4.2, func(): pass)
	ok(float(tu.hp) == float(tu.max), "stand still by it and it works again")

func test_settle_chores():
	for sd in [0, 1]:
		var room = _start("settle", "", {"tier": 3} if sd == 1 else {})
		var job = room.street.job
		var lost: Array = job.folk.filter(func(a): return room.street.nav.route(a.p, job.tn.door).is_empty() and a.p.distance_to(job.tn.door) > 30.0)
		ok(job.folk.all(func(a): return a.has("chore")) and lost.is_empty(), "everybody has something to do before they come (%d cut off)" % lost.size())
		var was: Array = job.folk.map(func(a): return a.p)
		_run(room, 12.0, func(): room.player.hp = 500.0)
		ok(range(3).any(func(i): return (job.folk[i].p as Vector2).distance_to(was[i]) > 40.0), "sacks are carried into the hall")
		job.left = job.Chores.DOG_T - 0.1
		_run(room, 9.0, func(): room.player.hp = 500.0)
		ok(str(job.chores.dog.st) == "bark" and job.roads.any(func(k): return str(job.NAMES[k]) != "" and job.chores.dog.gate == job.tn.gates[k]), "the dog barks at a road they really use")
		job.left = job.HOME_T - 0.1
		_run(room, 10.0, func(): room.player.hp = 500.0)
		ok(job.stage == "prep" and job.folk.filter(func(a): return str(a.st) == "in").size() >= 8, "and they are all inside before the first shot (%d)" % job.folk.filter(func(a): return str(a.st) == "in").size())
	var room = _start("ride")
	var job = room.street.job
	ok(job.drivers.size() == 6, "the convoy's crew are out of their cabs")
	_run(room, 5.0, func(): room.player.hp = 500.0)
	job.left = 0.0
	_run(room, 6.0, func(): room.player.hp = 500.0)
	ok(job.drivers.is_empty() and job.stage != "set", "and climb back in when it rolls")

func test_settle_people():
	var room = _start("settle", "", {"tier": 2})
	var job = room.street.job
	job.left = 0.0
	_run(room, 9.0, func(): room.player.hp = 500.0)
	ok(job.folk.filter(func(a): return str(a.st) == "in").size() >= 7, "they run for the hall when it starts")
	_slay(room)
	job.carry = "turret"
	_at(room, job.tn.door + Vector2(90, 60))
	room.aim = Vector2.DOWN
	job._place()
	job.queue = [{"t": 60.0, "road": "w", "role": ""}]
	room.street.hurt_thing(job.turrets[0], 9999.0, Vector2.ZERO)
	_run(room, 2.0, func(): pass)
	var out: Array = job.folk.filter(func(a): return str(a.st) in ["out", "mend"])
	ok(out.size() == 1, "one runs out to a broken turret")
	job.help = false
	_run(room, 0.2, func(): pass)
	ok(str(out[0].st) == "back", "and goes back in when you say so")
	job.help = true
	_run(room, 16.0, func(): job.queue[0].t = 60.0)
	ok(float(job.turrets[0].hp) > 0.0, "left to it, they mend it")
	var a: Dictionary = job.folk.filter(func(x): return str(x.st) == "in")[0]
	a.st = "idle"
	a.hidden = false
	a.p = job.tn.door + Vector2(0, 50)
	a.moving = false
	_run(room, 0.1, func(): pass)
	var had: int = job.living()
	room.street.hurt_thing(a.th, 999.0, Vector2.ZERO)
	ok(str(a.st) == "down" and job.living() == had, "one is hit: down, not dead")
	_at(room, a.p + Vector2(14, 0))
	room._process(0.05)
	room.interact()
	_run(room, 2.6, func(): pass)
	ok(str(a.st) in ["back", "in"], "you get them on their feet")
	room.street.hurt_thing(a.th, 999.0, Vector2.ZERO)
	a.st = "down"
	a.t = 0.01
	_run(room, 0.2, func(): pass)
	ok(job.living() == had - 1, "too late for one of them")
	job._won()
	ok(absf(float(room.mission.reward) - g.pay.tidy(1000.0 * (0.4 + 0.6 * job.living() / 9.0))) < 1.0, "the pay is by how many live")
	# taking off before it starts keeps the job, in the middle loses it
	room = _start("settle")
	room.street.left()
	ok(not g.ground.active().is_empty(), "you can still leave before they come")
	room.street.job.left = 0.0
	room._process(0.05)
	room.street.left()
	ok(g.ground.active().is_empty(), "leaving them in the middle of it loses the job")

func test_settle_evac():
	var room = _start("settle", "evac")
	var job = room.street.job
	ok(job.ships.size() == 3 and job.folk.all(func(a): return a.p.distance_to(room.ramp_p) < 1100.0) and job.tn.cart.distance_to(room.ramp_p) < 700.0, "nine people and the guns wait by the pad")
	_at(room, job.ships[1].p + Vector2(0, 130))
	var secs := _run(room, 330.0, func():
		room.player.hp = 500.0
		if room.street.standing() > 3:
			_slay(room))
	ok(room.street.over and job.ships.all(func(d): return str(d.st) in ["up", "gone"]), "three shuttles come, load and go (%d s)" % int(secs))
	ok(job.living() >= 5 and int(room.mission.get("lived", 0)) == job.living(), "with the people on them (%d)" % job.living())

func test_settle_heavies():
	for foe in ["husk", "bandit"]:
		for what in (["brute"] if foe == "husk" else ["captain", "herd"]):
			var room = _start("settle", "", {"foe": foe, "tier": 2})
			var job = room.street.job
			job.heavy = what
			job.wave = job.waves - 1
			job.left = 0.0
			_at(room, job.tn.door + Vector2(0, 30))
			_run(room, 9.0, func(): room.player.hp = 500.0)
			if what == "herd":
				ok(job.herd.size() > 6, "a herd is on the road")
				var p0: Array = job.herd.map(func(b): return b.p)
				_run(room, 6.0, func(): room.player.hp = 500.0)
				ok(job.herd.is_empty() or job.herd[0].p.distance_to(p0[0]) > 200.0, "and it runs")
				_run(room, 60.0, func():
					room.player.hp = 500.0
					_slay(room))
				ok(room.street.over or job.herd.is_empty(), "through the village and out the other side")
			else:
				ok(job.boss != null and float(job.boss.max_hp) > float(room.foe.hp) * 2.0, "the last wave brings %s" % what)
				if foe == "husk":
					ok(str(job.boss.brood) == "brute", "and it is one of the brood")

# ------------------------------------------------------------------ convoy

func _safe_step(room):
	room.player.hp = 500.0

## Every guard down, and the cargo, the prisoners and the pay.
func _take(room, how := "take"):
	var job = room.street.job
	var i := 0
	while job.stage == "fight" and i < 60 and not room.street.over:
		_slay(room)
		_run(room, 1.0, func(): _safe_step(room))
		i += 1
	if room.street.over:
		return
	ok(job.stage == "take" and not job.driver.is_empty(), "the guards are down and the driver has their hands up")
	job.aid = 999.0
	if how == "burn":
		_at(room, job.on(job.cars[1], Vector2(84, 0)))
		room._process(0.05)
		ok(str(room.near.get("do", "")) == "burn", "you can burn it")
		room.interact()
		_run(room, 3.0, func(): _safe_step(room))
		ok(str(job.cars[1].st) == "burnt" and job.crates.is_empty(), "burnt, and nothing for your hold")
	else:
		_at(room, job.on(job.cars[1], Vector2(0, 50)))
		room._process(0.05)
		room.interact()
		ok(job.crates.size() == 4 and bool(job.cars[1].empty), "four crates come off it")
	if str(job.cars[2].st) == "stop":
		_at(room, job.on(job.cars[2], Vector2(-32, 50)))
		room._process(0.05)
		ok(str(room.near.get("do", "")) == "cut", "the cage has a lock to cut")
		room.interact()
		_run(room, 4.6, func(): _safe_step(room))
		ok(job.freed >= 3, "they run for it (%d)" % job.freed)

func test_convoy_rocks():
	var room = _start("convoy")
	var job = room.street.job
	ok(job.stage == "set" and room.enemies.is_empty() and str(room.map.kind) == "gorge", "ninety seconds and nobody there yet")
	_at(room, job.rocks.p + Vector2(0, -30))
	room._process(0.05)
	ok(str(room.near.get("do", "")) == "loosen", "the rocks over the narrows can be loosened")
	room.interact()
	_run(room, 4.4, func(): pass)
	ok(str(job.rocks.st) == "loose", "four seconds' work")
	job.left = 0.0
	var secs := 0.0
	while float(job.cars[0].at) < float(job.rocks.at) - 40.0 and secs < 90.0:
		secs += _run(room, 0.5, func(): _safe_step(room))
	ok(secs < 80.0, "the convoy drives the road (%d s to the narrows)" % int(secs))
	room.interact()
	_run(room, 1.4, func(): _safe_step(room))
	ok(str(job.cars[0].st) == "stop" and float(job.cars[0].drive) <= 0.0 and job.stage == "fight", "down on the lead crawler")
	_run(room, 6.0, func(): _safe_step(room))
	ok(job.cars.all(func(c): return str(c.st) == "stop") and room.street.standing() >= 4, "the others stop behind it and the guards climb out (%d)" % room.street.standing())
	ok(room.blocked(job.cars[1].p, 6.0), "a crawler is in the way")
	var cr := float(g.S.credits)
	_take(room)
	_run(room, 60.0, func(): _safe_step(room))
	ok(room.street.over and float(g.S.credits) - cr >= 1000.0, "all three: full pay (%d)" % int(float(g.S.credits) - cr))
	for i in range(900):
		room._process(0.05)
	ok(job.crates.all(func(k): return str(k.st) == "in"), "and the robots bring the crates home (%s)" % str(job.crates.map(func(k): return k.st)))

func test_convoy_charge():
	var room = _start("convoy", "", {}, true)
	var job = room.street.job
	ok(bool(room.contract.illegal) and job.look == "corp", "a company's convoy")
	var w0: int = g.law.wanted(g.db.system_of(int(room.contract.wi)))
	_at(room, job.gg.ford.road)
	room._process(0.05)
	room.interact()
	_run(room, 3.4, func(): pass)
	ok(job.charge == "buried", "the charge is in the ford")
	_at(room, job.gg.ford.road + Vector2(200, 60))
	job.left = 0.0
	job.cars[0].at = job.ford_at - 200.0
	job.cars[1].at = job.ford_at - 420.0
	job.cars[2].at = job.ford_at - 640.0
	_run(room, 9.0, func(): _safe_step(room))
	ok(job.charge == "gone" and str(job.cars[0].st) == "stop" and job.stage == "fight", "the lead crawler finds it")
	ok(g.law.wanted(g.db.system_of(int(room.contract.wi))) > w0, "and it is a crime")
	_take(room, "burn")
	_run(room, 5.0, func(): _safe_step(room))
	ok(room.street.over, "burnt and freed counts as done")

func test_convoy_ridge():
	var room = _start("convoy", "", {"tier": 2})
	var job = room.street.job
	_at(room, job.gg.ridge.spot)
	room._process(0.05)
	ok(str(room.near.get("do", "")) == "ready", "wait for them on the ridge")
	job.left = 0.0
	for i in range(3):
		job.cars[i].at = job.ridge_at - 60.0 - 206.0 * i
	_run(room, 0.3, func(): _safe_step(room))
	var c: Dictionary = job.cars[0]
	var hp := float(c.drive)
	var hit := func(from: Vector2):
		var to: Vector2 = job.on(c, job.DRIVE)
		job.shot({"p": from, "from": from, "v": (to - from).normalized() * 600.0, "dmg": 10.0, "life": 1.0, "player": true}, to)
	hit.call(room.player.p)
	var high := hp - float(c.drive)
	hp = float(c.drive)
	hit.call(job.on(c, Vector2(-60, 90)))
	ok(is_equal_approx(high, 20.0) and is_equal_approx(hp - float(c.drive), 10.0), "from the ridge a drive takes twice the damage")
	job._hurt_drive(c, 9999.0)
	_run(room, 5.0, func(): _safe_step(room))
	ok(str(c.st) == "stop" and job.stage == "fight", "and stops")
	_run(room, 6.0, func(): _safe_step(room))
	ok(str(job.cars[2].st) == "back", "the last one backs away")
	var at0 := float(job.cars[2].at)
	_run(room, 2.0, func(): _safe_step(room))
	ok(float(job.cars[2].at) < at0, "up the road it came")
	job._hurt_drive(job.cars[2], 9999.0)
	ok(str(job.cars[2].st) == "stop", "until you stop it too")
	job.cars[2].st = "gone"
	job._free(job.cars[2])
	_take(room)
	var cr := float(g.S.credits)
	_run(room, 60.0, func(): _safe_step(room))
	ok(room.street.over and float(g.S.credits) - cr < 900.0, "one got away: less pay (%d)" % int(float(g.S.credits) - cr))

func test_convoy_medicine():
	for take in [true, false]:
		var room = _start("convoy", "", {"dil": "medicine"})
		var job = room.street.job
		ok(str(room.offer.get("k", "")) == "medicine", "the driver will ask")
		job.left = 0.0
		for i in range(3):
			job.cars[i].at = job.rocks.at - 300.0 - 206.0 * i
		job.rocks.st = "down"
		_at(room, job.rocks.to + Vector2(-330, 90))
		_run(room, 12.0, func(): _safe_step(room))
		var i := 0
		while job.stage == "fight" and i < 40:
			_slay(room)
			_run(room, 1.0, func(): _safe_step(room))
			i += 1
		job.aid = 999.0
		_at(room, job.driver.p + Vector2(0, 40))
		room.player.since_hit = 9.0
		_run(room, 3.0, func():
			_safe_step(room)
			room.player.since_hit = 9.0)
		ok(room.SiteOffer.is_open(room), "and does, once it is quiet")
		room.bot.offer_side = 1 if take else 0
		_run(room, 3.0, func():
			_safe_step(room)
			room.player.since_hit = 9.0)
		ok(str(room.contract.get("dil_end", "")) == ("take" if take else "keep"), "answered")
		job._unload()
		ok((str(job.crates[0].st) == "left") == take, "the medicine %s" % ("stays" if take else "goes with the rest"))
		_run(room, 40.0, func(): _safe_step(room))
		ok(job.crates.filter(func(k): return str(k.st) in ["up", "in"]).size() == (3 if take else 4), "the robots take what you said")

func test_convoy_missed():
	var room = _start("convoy")
	var job = room.street.job
	job.left = 0.0
	for i in range(3):
		job.cars[i].at = job.length - 60.0 - 206.0 * i
	_run(room, 20.0, func(): _safe_step(room))
	ok(room.street.over and g.ground.active().is_empty(), "they got through: the job is lost")

func test_ride():
	var room = _start("ride")
	var job = room.street.job
	ok(job.cars[0].p.distance_to(room.ramp_p) < 1100.0, "they wait near your pad (%d)" % int(job.cars[0].p.distance_to(room.ramp_p)))
	_at(room, room.clear_spot(job.on(job.cars[0], Vector2(0, 52))))
	room._process(0.05)
	ok(str(room.near.get("do", "")) == "go", "say when")
	room.interact()
	_run(room, 0.5, func(): _safe_step(room))
	room._process(0.05)
	ok(room.near is Dictionary and str(room.near.get("do", "")) == "climb", "you can climb on")
	room.interact()
	var p0: Vector2 = room.player.p
	_run(room, 4.0, func(): _safe_step(room))
	ok(not job.deck.is_empty() and room.player.p.distance_to(p0) > 100.0 and room.street.lift() > 10.0, "and be carried")
	var fixed := 0
	var fought := 0
	var cr := float(g.S.credits)
	var secs := 0.0
	while not room.street.over and secs < 400.0:
		secs += _run(room, 1.0, func(): _safe_step(room))
		if job.stage != "halt":
			continue
		fought = maxi(fought, room.street.standing())
		if job.since > 9.0:
			_slay(room)
		if not bool(job.cur.get("fixed", false)) and str(job.rocks.st) != "fall":
			if not job.deck.is_empty():
				job._hop()
			_at(room, job._fix_at())
			_run(room, 0.1, func(): _safe_step(room))
			if room.near is Dictionary and str(room.near.get("do", "")) == "mend":
				room.interact()
				_run(room, 5.4, func(): _safe_step(room))
				fixed += 1
	ok(fixed >= 3 and fought >= 3, "three stops, each put right under fire (%d fixed, %d at once)" % [fixed, fought])
	ok(room.street.over and float(g.S.credits) > cr, "through (%d s), and paid" % int(secs))
	# lost crawlers cost pay, all of them the job
	room = _start("ride")
	job = room.street.job
	job._go()
	for c in job.cars:
		room.street.hurt_thing(c.th, 99999.0, Vector2.ZERO)
	_run(room, 1.0, func(): _safe_step(room))
	ok(room.street.over and g.ground.active().is_empty(), "all three lost: the job is too")
	g.scenes.exit({})

## The Wreckers' and the company's own people (onfoot/foe_wreckers.gd,
## foe_company.gd) go for the place, not only for you.
func test_specialists():
	var room = _start("settle", "", {"foe": "wrecker", "tier": 3})
	ok(room != null and str(room.foe.name) == "Wreckers", "the Wreckers come for a settlement")
	if room == null:
		return
	var job = room.street.job
	var gate: Vector2 = job.tn.gates.w
	job.stock.turret = 2
	job.carry = "turret"
	_at(room, gate + Vector2(120, 0))
	room.aim = Vector2.LEFT
	job._place()
	var tu: Dictionary = job.turrets[0].get("th", job.turrets[0])
	job.stage = "wave"
	job.wave = 1
	_at(room, job.tn.door)
	for k in ["sapper", "burner", "harpooner", "mortar"]:
		_slay(room)
		room.street.over = false
		job.stage = "wave"
		tu.hp = float(tu.max)
		var e: Dictionary = room.street.attacker(room.clear_spot(gate + Vector2(-60 if k != "mortar" else -110, 0)), tu.p)
		room.wreckers.become(e, k)
		e.hp = 9999.0
		e.max_hp = 9999.0
		var hit := [false]
		_run(room, 22.0, func():
			room.player.hp = 100.0
			hit[0] = hit[0] or float(tu.hp) < float(tu.max))
		ok(hit[0], "a %s goes for a turret" % k)
	room = _start("convoy", "", {"tier": 4}, true)
	ok(room != null, "a company convoy")
	for k in ["screener", "handler", "hound"]:
		var e: Dictionary = room.spawn_enemy(room.clear_spot(room.player.p + Vector2(140, 0)), 0, "")
		room.company.become(e, k)
		e.state = "fight"
	_run(room, 6.0, func(): room.player.hp = 100.0)
	ok(room.enemies.filter(func(e): return str(e.get("co", "")) in ["gundrone", "hound", "screener"]).size() >= 3, "with its specialists")
