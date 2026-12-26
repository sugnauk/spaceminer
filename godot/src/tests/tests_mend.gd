extends RefCounted
## Mending battle damage by hand aboard your ship (stations/ship_repair.gd,
## flight/damage.gd): where it lies on the deck, the work, the air, the bots
## that help, and each ship keeping its own damage. Run with the headless suite
## in tests.gd.

var t
var g
var deaths := 0                  # ships lost before this one

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_mend_places, test_mend_work, test_mend_docked, test_mend_air, test_mend_bots, test_mend_per_ship,
		test_spread_fire, test_spread_ways_out, test_spread_reactor, test_spread_eject, test_spread_waits, test_spread_tale,
		test_pod_rescue, test_pod_wreck, test_pod_foes]

func ok(c: bool, what: String):
	t.ok(c, what)

func _hull(k: String) -> int:
	for i in range(g.db.data.HULLS.size()):
		if str(g.db.data.HULLS[i].get("key", "")) == k:
			return i
	return 0

func _fly(k: String):
	var i := _hull(k)
	if not g.S.hull_owned.has(i):
		g.S.hull_owned.append(i)
	g.S.hull_id = i
	g.ship.compute()
	g.S.current = 0
	g.S.player = Vector2(2600, 0)
	g.S.velocity = Vector2.ZERO
	g.S.facing = 0.0
	g.S.worlds[0].warships = []
	g.ship.autopilot = false
	g.S.credits = 50000.0
	g.damage.repaired()
	g.S.flag_hp = g.combat.flag_max()
	for s in g.pilot.SUBSYSTEMS:
		g.pilot.st().sub[s] = 1.0

## n big holes round the hull, no fires.
func _hurt(n: int):
	for i in range(n):
		g.damage.tear(0.06, g.S.player + Vector2.from_angle(i * TAU / n + 0.4) * 300.0)
		g.damage.st().scar += 0.06
	for w in g.damage.wounds():
		w.f = 0.0
		w.t = 100.0
	g.S.flag_hp = g.damage.hull_cap()

func _aboard():
	if not g.aboard.active():
		g.aboard.enter({})
	return g.scenes.mode_node

## Hold the key until this one is mended; returns the seconds it took.
func _do(room, id: String) -> float:
	var r = room.repair
	var s := 0.0
	for tries in range(4):
		var spot: Dictionary = g.damage.spot_by_id(id)
		if spot.is_empty():
			break
		if not r.start({"id": id, "p": g.damage.spot_pos(room.ship, id), "r": 12.0, "spot": spot}):
			return -1.0
		while r.busy() and s < 30.0:
			r.step(0.1)
			s += 0.1
	return s

func test_mend_places():
	for k in ["hound", "skiff", "cruiser", "mule", "nomad", "harrow", "worldbreaker"]:
		_fly(k)
		_hurt(6)
		var n: int = g.damage.open_wounds().size()
		g.damage.wounds()[0].f = 1.0
		for w in g.damage.wounds():
			w.t = 4.0                     # just now: there is still air for a fire
		var room = _aboard()
		var r = room.repair
		ok(r != null and r.holes.size() == n and r.fires.size() == 1, "mend: the %s shows its %d holes and the fire inside" % [k, n])
		var bad: Array = []
		for s in g.damage.spots():
			var p: Vector2 = g.damage.spot_pos(room.ship, str(s.id))
			var reach := func(q: Vector2) -> bool: return r.near(q) != null
			if not room.ship.on_deck(p) or not r.free.any(func(q): return q.distance_to(p) < 14.0 and reach.call(q)):
				bad.append(s.id)
		ok(bad.is_empty(), "mend: all of it can be walked to on the %s %s" % [k, bad])
		g.aboard.force_exit()
	# the side of the ship it is on: a hit to starboard is inside to starboard
	_fly("nomad")
	g.damage.tear(0.07, g.S.player + Vector2(0, 300))
	g.damage.st().scar = 0.07
	var room2 = _aboard()
	var h: Dictionary = room2.repair.holes[0]
	ok(h.p.x > room2.ship.tile(room2.ship.cc, 0).x, "mend: a hit from starboard is a hole on the starboard side of the deck")
	var c: Vector2 = (h.p - room2.ship.o) / 24.0
	ok(room2.repair.tiles.has(Vector2i(c.floor())), "mend: the deck is cut there")
	g.aboard.force_exit()
	g.damage.repaired()

## Cutting through a deck tile leaves a map that agrees with its voxels.
func test_mend_work():
	var R = load("res://src/stations/ship_repair.gd")
	var W := 34
	var D := 15
	var px := PackedByteArray()
	px.resize(W * (1 + D) * W * 4)
	for y in range(1, 33):
		for x in range(1, 33):
			for z in range(-1, 12):
				var i: int = (y * W * (1 + D) + (1 + z) * W + x) * 4
				px[i] = 12 if z < 0 else 8
				px[i + 3] = 255
	var q := {"w": W, "h": W, "d": D, "fine": 0.5, "px": px}
	R.bite(q, Vector2.ZERO, Vector2(4, 0), 10.0, 3, true)
	var clear := 0
	var wrong := 0
	for y in range(W):
		for x in range(W):
			var i: int = (y * W * (1 + D) + x) * 4
			if q.px[i + 3] < 128:
				clear += 1 if x > 0 and y > 0 and x < 33 and y < 33 else 0
			elif q.px[i + W * int(q.px[i]) * 4 + 3] < 128:
				wrong += 1
	ok(clear > 100 and wrong == 0, "mend: a hole goes right through the deck (%d clear, %d wrong)" % [clear, wrong])
	_fly("nomad")
	_hurt(3)
	var dm = g.damage
	dm.wounds()[0].f = 1.0
	g.pilot.st().sub.weapons = 0.0
	var room = _aboard()
	var hole: Dictionary = dm.open_wounds()[1]
	var id := "hole:%d" % int(hole.s)
	var was: float = dm.scar()
	var hp: float = g.combat.flag_hp()
	var part: float = hole.c
	var cr := float(g.S.credits)
	var cost: float = dm.fix_cost(dm.spot_by_id(id))
	var took := _do(room, id)
	ok(took > 1.0 and took < 5.0 and hole.p and absf(dm.scar() - (was - part)) < 0.002, "mend: a few seconds of welding plates a hole (%.1f s)" % took)
	ok(is_equal_approx(float(g.S.credits), cr - cost) and g.combat.flag_hp() > hp, "mend: it costs its parts and the hull gets that much back")
	took = _do(room, "fire:%d" % int(dm.wounds()[0].s))
	ok(took > 1.0 and took < 4.0 and room.repair.fires.is_empty() and not dm.wounds()[0].p, "mend: the fire is out, the hole beside it still open")
	took = _do(room, "weapons")
	ok(took > 0.0 and g.pilot.sub("weapons") == 1.0 and not dm.guns_offline(), "mend: three steps at the fuse box bring the guns back")
	# broke, far from home: still not stuck with a hole
	g.S.credits = 5.0
	for w in dm.open_wounds().duplicate():
		_do(room, "hole:%d" % int(w.s))
	ok(dm.open_wounds().is_empty() and dm.scar() == 0.0 and float(g.S.credits) == 0.0, "mend: out in space you use what you have when you can't pay")
	ok(dm.plate_cost() > 0.0, "mend: what you welded are plates, which a yard can replace")
	g.aboard.force_exit()
	dm.repaired()

func test_mend_docked():
	_fly("nomad")
	_hurt(3)
	g.damage.wounds()[0].f = 1.0
	g.travel(0)
	ok(g.exchange.dock(), "mend: docked with holes in the hull")
	var room = g.exchange.node
	ok(room.repair.fires.is_empty() and room.repair.holes.size() == 3 and room.repair.air_line() == "", "mend: in a hangar there is no fire and air enough")
	g.S.credits = 1.0
	var w: Dictionary = g.damage.open_wounds()[0]
	ok(_do(room, "hole:%d" % int(w.s)) < 0.0, "mend: there you pay for the parts")
	g.S.credits = 5000.0
	_do(room, "hole:%d" % int(w.s))
	ok(g.damage.wounds().size() == 2 and g.damage.plate_cost() == 0.0, "mend: and get new plating, not a patch")
	ok(g.pilot.repair_all() and g.damage.spots().is_empty(), "mend: or have the yard do the lot")
	room.repair.step(0.1)
	ok(room.repair.holes.is_empty() and room.repair.tiles.is_empty(), "mend: and the deck is whole again")
	g.exchange.launch_done()

func test_mend_air():
	_fly("nomad")
	var dm = g.damage
	dm.tear(0.07, g.S.player + Vector2(-300, 60))
	dm.st().scar = 0.07
	dm.wounds()[0].t = 100.0
	dm.wounds()[0].f = 0.0
	g.personal.look().helmet = "classic"
	var room = _aboard()
	var r = room.repair
	ok(r.rooms.size() >= 2 and r.doors.size() == r.rooms.size() - 1, "mend: rooms with a door between each (%s)" % str(r.rooms.map(func(m): return m.name)))
	var hi: int = r.room_at(r.holes[0].p)
	ok(hi > 0 and float(r.rooms[hi].air) < 0.9, "mend: the holed room is short of air")
	var before: float = r.rooms[0].air
	r.toggle(hi - 1)
	for i in range(400):
		r.step_air(0.25)
	ok(float(r.rooms[0].air) > 0.97 and float(r.rooms[0].air) > before and float(r.rooms[hi].air) < 0.4, "mend: shut the door and the rooms ahead of it fill up again (%.2f, %.2f)" % [r.rooms[0].air, r.rooms[hi].air])
	ok(room.blocked(r.doors[hi - 1].p, 6.0) and dm.st().shut == [r.doors[hi - 1].r], "mend: a shut door is shut, and stays so")
	# a fire goes out in there by itself
	dm.wounds()[0].f = 1.0
	r.place()
	r.rooms[hi].air = 0.05
	r.step(0.05)
	ok(float(dm.wounds()[0].f) == 0.0, "mend: no air, no fire")
	# you: the helmet lasts a while, then it wears you down but never kills
	room.player.p = r.holes[0].p
	g.roles.set_injury(0.0)
	for i in range(550):
		r.rooms[hi].air = 0.1
		r._step_you(0.1)
	ok(g.roles.injury() == 0.0 and r.pace() == 1.0, "mend: a helmet gives you a minute")
	for i in range(3000):
		r.rooms[hi].air = 0.1
		r._step_you(0.1)
	ok(g.roles.injury() > 10.0 and g.roles.injury() <= g.personal.max_hp() * r.HURT_MAX + 0.01 and r.pace() < 1.0, "mend: then you slow down and get hurt, but it doesn't kill you (%.0f)" % g.roles.injury())
	g.roles.set_injury(0.0)
	g.aboard.force_exit()
	dm.repaired()
	ok((dm.st().shut as Array).is_empty(), "mend: a yard opens the doors again")

func test_mend_bots():
	_fly("nomad")
	var cm = g.companions
	cm.st().list = [{"id": 1, "kind": "tink", "name": "Tink", "chips": 0, "hull": -1, "slot": -1, "job": ""}]
	cm.st().active = 1
	_hurt(2)
	g.damage.wounds()[0].f = 1.0
	g.pilot.st().sub.shields = 0.5
	var spent := float(g.S.credits)
	for i in range(100):
		cm.step_crew(0.5)
	ok(g.damage.open_wounds().size() == 2, "mend: a bot with no job does nothing while you fly")
	var room = _aboard()
	var s := 0.0
	while not (g.damage.open_wounds().is_empty() and g.pilot.sub("shields") >= cm.FIELD_CAP - 0.01) and s < 400.0:
		cm.step_crew(0.5)
		s += 0.5
	ok(s > 60.0 and s < 200.0 and float(g.damage.wounds()[0].f) == 0.0, "mend: aboard, your bot works through the list by itself, slowly (%.0f s)" % s)
	ok(float(g.S.credits) == spent and g.damage.wounds().all(func(w): return w.p), "mend: it charges nothing and leaves plates")
	room.repair.step(0.1)
	g.aboard.force_exit()
	cm.st().list = []
	cm.st().active = -1
	g.damage.repaired()

func test_mend_per_ship():
	_fly("nomad")
	var dm = g.damage
	_hurt(3)
	g.pilot.st().sub.engines = 0.4
	dm.st().shut = [3]
	var n: int = dm.wounds().size()
	var hp: float = g.combat.flag_hp()
	var scar: float = dm.scar()
	g.S.hull_id = _hull("mule")
	if not g.S.hull_owned.has(_hull("mule")):
		g.S.hull_owned.append(_hull("mule"))
	ok(dm.wounds().is_empty() and dm.scar() == 0.0 and g.pilot.sub("engines") == 1.0 and is_equal_approx(g.combat.flag_hp(), g.combat.flag_max()), "mend: another ship doesn't have this one's holes")
	dm.tear(0.05)
	dm.st().scar = 0.05
	var box := {"damage": JSON.parse_string(JSON.stringify(g.S.damage))}
	dm.store_migrate(box, 1)
	ok(box.damage.others.size() == 1 and box.damage.ship == _hull("mule") and box.damage.others.values()[0].wounds.size() == n, "mend: both are in the save")
	g.S.hull_id = _hull("nomad")
	ok(dm.wounds().size() == n and is_equal_approx(dm.scar(), scar) and is_equal_approx(g.pilot.sub("engines"), 0.4) and absf(g.combat.flag_hp() - hp) < 0.5 and dm.st().shut == [3], "mend: and she is as you left her when you come back")
	dm.repaired()
	g.pilot.st().sub.engines = 1.0
	# a save from before: one set of damage, for the ship you fly
	var old := {"damage": {"scar": 0.2, "wounds": []}}
	dm.store_migrate(old, 1)
	g.S.damage = old.damage
	ok(dm.scar() == 0.2 and int(dm.st().ship) == int(g.S.hull_id), "mend: an old save's damage stays with the ship you fly")
	dm.repaired()

# --------------------------------------------- damage that spreads (spread.gd)

## Out in the open with nothing wrong.
func _clear(k: String):
	_fly(k)
	g.aboard.force_exit()
	g.S.relaunch = 0.0
	g.travel(0)
	g.S.player = Vector2(2600, 0)
	g.damage.spread.reset()
	g.pilot.st().sh_f = 0.0
	g.pilot.st().sh_r = 0.0
	g.pilot.st().calm = 0.0
	deaths = _deaths()

func _deaths() -> int:
	return int(g.S.stats.get("deaths", 0))

func _lost() -> bool:
	return _deaths() > deaths

## A burning hole in the first or the last room.
func _burn(aft := false, k := 0.3):
	g.damage.tear(0.02, g.S.player + Vector2(-300.0 if aft else 300.0, 20))
	g.damage.st().scar = 0.02
	var w: Dictionary = g.damage.wounds().back()
	w.f = 1.0
	w.k = k
	w.x = -0.9 if aft else 0.9

func _run(secs: float):
	for i in range(int(secs / 0.1)):
		if _lost():
			return
		g.S.play_time = float(g.S.play_time) + 0.1
		g.damage.spread.step(0.1)

func test_spread_fire():
	_clear("nomad")
	var sp = g.damage.spread
	_burn()
	_run(1.0)
	var n: int = sp.rooms.size()
	ok(sp.live() and n >= 2 and sp.doors.size() == n - 1, "spread: the ship's rooms are known from the seat (%d)" % n)
	ok(absf(sp.eta() - (sp.SPREAD_T * n - 1.0)) < 1.0, "spread: the card says when it reaches the reactor (%.0f s)" % sp.eta())
	ok(sp.can() == "vent", "spread: and that you can vent")
	_run(sp.SPREAD_T)
	ok(g.damage.fires().size() == 2 and sp.room_of(g.damage.fires()[1]) == 1 and sp.heat() == 0.0, "spread: a fire left alone gets into the next room")
	var spots: Array = g.damage.spots().filter(func(s): return str(s.kind) == "fire")
	ok(spots.size() == 2, "spread: both are there to put out")
	_run(sp.SPREAD_T * (n - 1) + 5.0)
	ok(sp.heat() > 0.0 and sp.crit() == 0.0, "spread: then the reactor heats up")
	_run(sp.HEAT_T)
	ok(sp.crit() > 0.0 and not _lost(), "spread: then it is critical")
	_run(30.0)
	ok(_lost(), "spread: and only then is she lost")
	ok(str(g.losses.st().last.how).contains("reached the reactor"), "spread: the screen says what did it (%s)" % str(g.losses.st().last.how))
	ok(sp.crit() == 0.0 and g.damage.fires().is_empty() and g.damage.wounds().is_empty(), "spread: the next ship is whole")
	# a ship of one room has fewer steps, but the same warnings
	_clear("sparrow")
	_burn()
	_run(1.0)
	ok(sp.rooms.size() == 1 and absf(sp.eta() - sp.SPREAD_T) < 2.0, "spread: one room: the reactor is next")
	_run(60.0)
	ok(not _lost() and sp.heat() > 0.5, "spread: over a minute to do something about it")

func test_spread_ways_out():
	var sp = g.damage.spread
	# vent
	_clear("nomad")
	_burn()
	_run(sp.SPREAD_T + 2.0)
	ok(sp.act() and sp.vents() == sp.VENTS - 1, "spread: venting takes a charge")
	_run(sp.VENT_T + 1.0)
	ok(g.damage.fires().is_empty() and float(sp.rooms[0].air) < 0.3, "spread: the air goes and every fire with it")
	_run(60.0)
	ok(float(sp.rooms[0].air) > 0.6 and not sp.trouble(), "spread: life support fills her up again")
	# by hand, the fire it spread to as well
	_clear("nomad")
	_burn()
	_run(sp.SPREAD_T + 2.0)
	var room = _aboard()
	ok(room.repair.fires.size() == 2 and room.repair.rooms == sp.rooms, "spread: both fires are on the deck")
	for f in room.repair.fires.duplicate():
		ok(room.repair.room_at(f.p) == sp.room_of(f.w) and room.repair.free.any(func(q): return q.distance_to(f.p) < 16.0), "spread: in its own room, where you can get at it")
		_do(room, str(f.id))
	ok(g.damage.fires().is_empty(), "spread: put out by hand")
	g.aboard.force_exit()
	# shut in
	_clear("nomad")
	_burn()
	_run(1.0)
	sp.doors[0].shut = true
	ok(sp.sealed(0) and sp.eta() == INF, "spread: a shut door holds it")
	_run(60.0)
	ok(g.damage.fires().is_empty() and sp.heat() == 0.0, "spread: and it dies when its air is gone")
	# docking
	_clear("nomad")
	_burn(true)
	_run(sp.SPREAD_T + 5.0)
	ok(sp.heat() > 0.0, "spread: a fire aft is at the reactor sooner")
	sp.st().vents = 0
	ok(g.exchange.dock() and g.damage.fires().is_empty() and sp.heat() == 0.0 and sp.vents() == sp.VENTS, "spread: a dock's crew puts it out and fills the charges")
	g.exchange.launch_done()
	ok(g.S.damage.log.is_empty() or g.S.damage.log.has("dock"), "spread: flying out unmended is written down")
	g.damage.repaired()

func test_spread_reactor():
	var sp = g.damage.spread
	var mx: float
	_clear("nomad")
	mx = g.combat.flag_max()
	g.S.flag_hp = mx * 0.05
	ok(not g.pilot.take_hit(mx * 0.1, Vector2(2700, 0), "rust") and sp.crit() > 12.0 and not _lost(), "spread: a hull with nothing left is not lost at once (%.0f s)" % sp.crit())
	var c0: float = sp.crit()
	ok(not g.pilot.take_hit(mx * 0.05, Vector2(2700, 0), "rust") and sp.crit() < c0 - 1.0, "spread: hits take time off the clock")
	for i in range(100):
		g.combat.step_player(0, 0.1, false)
	ok(g.combat.flag_hp() < 2.0, "spread: the hull doesn't mend itself meanwhile")
	ok(sp.can() == "shut" and sp.act() and sp.dark() and g.damage.guns_offline() and g.damage.shields_offline() and g.pilot.engine_mult() == 0.0, "spread: shut the reactor down and you drift with no power")
	c0 = sp.crit()
	_run(5.0)
	ok(is_equal_approx(sp.crit(), c0), "spread: the clock stands still")
	_run(sp.DARK_T)
	ok(sp.crit() == 0.0 and not sp.dark() and g.combat.flag_hp() > mx * 0.05 and g.pilot.engine_mult() > 0.0, "spread: and then she flies again, just")
	g.pilot.take_hit(mx, Vector2(2700, 0), "rust")
	ok(sp.crit() > 0.0 and sp.crit() <= sp.CRIT_T[1], "spread: the second time is shorter (%.0f s)" % sp.crit())
	g.S.flag_hp = mx * 0.2
	_run(0.2)
	ok(sp.crit() == 0.0, "spread: getting the hull back stops it too")
	g.pilot.take_hit(mx * 0.6, Vector2(2700, 0), "rust")
	ok(g.pilot.take_hit(mx * 3.0, Vector2(2700, 0), "rust") and _lost(), "spread: keep taking hits and it goes early")
	# a save in the middle of it
	_clear("nomad")
	_burn()
	_run(sp.SPREAD_T + 1.0)
	sp.st().crit = 11.0
	var box := {"damage": JSON.parse_string(JSON.stringify(g.S.damage))}
	g.damage.store_migrate(box, 1)
	ok(box.damage.crit == 11.0 and box.damage.blaze.size() == 1 and box.damage.blaze[0].r == 1, "spread: it is all in the save")
	g.damage.repaired()

func test_spread_eject():
	var sp = g.damage.spread
	_clear("nomad")
	g.loadout.pack_add("gold", 2)
	g.loadout.locker()["gold"] = 3
	ok(not sp.eject() and not _lost(), "spread: no ejecting from a sound ship")
	sp.critical("rust", "hull")
	ok(not sp.eject() and not _lost(), "spread: the first press only asks")
	ok(sp.eject(), "spread: the second one goes")
	ok(int(g.loadout.pack().filter(func(it): return str(it.k) == "gold").size()) == 1 and g.loadout.locker().is_empty(), "spread: you keep what is on you and lose what was aboard")
	ok(bool(g.loss_screen.last.out) and str(g.losses.st().last.title) == "Ship lost", "spread: the screen says so")
	g.loadout.pack().clear()
	g.S.relaunch = 0.0

func test_spread_waits():
	var sp = g.damage.spread
	_clear("nomad")
	_burn()
	_run(1.0)
	var b: float = g.damage.fires()[0].b
	g.scenes.mode = "derelict"
	_run(100.0)
	g.scenes.mode = ""
	ok(is_equal_approx(float(g.damage.fires()[0].b), b), "spread: nothing burns down while you are away from the ship")
	# nothing wrong, nothing to do
	_clear("nomad")
	_run(5.0)
	ok(not sp.trouble() and sp.can() == "" and sp.headline().is_empty() and sp.rooms.is_empty(), "spread: a sound ship has nothing on the card")
	# a playtest bot answers by itself
	_burn()
	sp.auto = true
	_run(12.0)
	sp.auto = false
	ok(g.damage.fires().is_empty(), "spread: the mission bot vents")
	g.damage.repaired()

func test_spread_tale():
	var sp = g.damage.spread
	_clear("nomad")
	var mx: float = g.combat.flag_max()
	for i in range(6):
		g.pilot.take_hit(mx * 0.03, Vector2(2700, 0), "rust")
	_burn(true)
	g.damage.wounds().back().f = 1.0
	_run(sp.SPREAD_T + sp.HEAT_T + 40.0)
	var d: Dictionary = g.loss_screen.last
	var ks: Array = d.slips.map(func(s): return s.k)
	ok(_lost() and ks.has("reactor") and ks.has("noshut") and ks.has("vents") and ks.has("shield"), "spread: the screen lists what you did wrong %s" % str(ks))
	ok(d.slips.all(func(s): return not str(s.text).contains("{")) and str(d.tip) != "" and float(d.slips[0].ago) >= float(d.slips.back().ago), "spread: in the order it happened, with what to do next time")
	g.S.relaunch = 0.0
	g.loss_screen.open(d)
	ok(g.ui.modal.visible, "spread: and it opens")
	g.ui.modal.hide()
	g.pilot.die("rust")
	ok(g.loss_screen.last.slips.is_empty() and str(g.loss_screen.last.tip) != "", "spread: a new ship starts with a clean book")
	g.S.relaunch = 0.0

# ------------------------------------------------- the escape pod (flight/escape_pod.gd)

## Lose the ship out in the open and fly the pod.
func _pod(foes := false, out := false):
	_clear("nomad")
	var ep = g.epod
	ep.reset()
	g.loadout.boxes().clear()
	if not foes:
		g.world().warships.clear()
	g.S.player = Vector2(5200, 2600)
	ep.testing = true
	g.pilot.die("rust", out)

func _drift(secs: float, dir := Vector2.ZERO) -> float:
	var t := 0.0
	while t < secs and g.epod.on() and not g.epod.pod.held:
		g.epod.step(0.05, dir)
		g.time += 0.05
		t += 0.05
	return t

func test_pod_rescue():
	var ep = g.epod
	_pod()
	ok(ep.on() and g.combat.flag_down() and not ep.prompt().is_empty(), "pod: a lost ship puts you in the pod, not the med bay")
	var from: Vector2 = ep.pod.p
	_drift(1.0, Vector2.RIGHT)
	var vx: float = ep.pod.v.x
	_drift(1.0, Vector2.RIGHT)
	ok((ep.pod.p as Vector2).distance_to(from) > 60.0 and ep.pod.v.x > vx, "pod: thrown clear, and it steers")
	ok(ep.call_rescue() and not ep.call_rescue() and not (ep.pod.ship as Dictionary).is_empty(), "pod: one call, and somebody comes")
	var secs := _drift(60.0)
	ok(not ep.on() and secs < 28.0, "pod: picked up within half a minute (%.1f s)" % secs)
	ok(g.S.player == Vector2(0, 60) and str(g.losses.st().last.title) == "Ship lost", "pod: and set down at the station")
	# say nothing and the beacon calls by itself
	_pod()
	secs = _drift(60.0)
	ok(not ep.on() and secs < 33.0, "pod: the beacon calls by itself (%.1f s)" % secs)
	# a ship already flying here stops for you, and its agent is told where that was
	_pod()
	var ag := {"id": 987654, "role": "courier", "model": "vx_ship_sparrow", "sc": 0.7, "leg": {"k": "dock", "wi": int(g.S.current), "t": 0.0, "dur": 1.0}, "plan": []}
	g.traffic.by_id[987654] = ag
	ep.pod.call = 0.0
	ep.pod.ship = ep._hail(ag, "A passing courier", "vx_ship_sparrow", ep.pod.p + Vector2(900, 0), -1)
	secs = _drift(60.0)
	ok(not ep.on() and str(g.losses.st().last.how).contains("passing courier") and ag.has("at") and str(ag.leg.k) == "engaged", "pod: a passing ship stops for you")
	g.traffic.by_id.erase(987654)
	# close to the station you drift in
	_pod()
	ep.pod.p = Vector2(0, 40)
	ep.pod.v = Vector2.ZERO
	ep.pod.t = 3.0
	ep.step(0.05, Vector2.ZERO)
	ok(not ep.on() and str(g.losses.st().last.how).contains("drifted"), "pod: or drift to the station")
	ep.testing = false
	g.loadout.boxes().clear()
	g.S.relaunch = 0.0

func test_pod_wreck():
	var ep = g.epod
	g.loadout.pack().clear()
	g.loadout.pack_add("gold", 2)
	_pod()
	ok(ep.wrecks().is_empty() and g.loadout.pack().is_empty(), "wreck: your gear goes up with the ship")
	_drift(60.0)
	ok(not g.loss_screen.last.wreck and str(g.loss_screen.last.you) != "", "wreck: and the screen lists it")
	# the other rule, one switch away
	ep.go_back = true
	g.loadout.pack_add("gold", 2)
	_pod()
	ok(ep.wrecks().size() == 1 and g.loadout.pack().is_empty(), "wreck: only you fit in the pod, your gear is in the wreck")
	ok(ep.marks().size() == 1, "wreck: it is on the map")
	_drift(60.0)
	ok(g.loss_screen.last.wreck, "wreck: the screen says you can go back")
	g.S.relaunch = 0.0
	var b: Dictionary = ep.wrecks()[0]
	b.t0 = float(g.S.play_time)
	g.S.current = int(b.wi)
	g.S.player = ep.at(b) + Vector2(40, 0)
	g.S.velocity = Vector2(400, 0)
	ep.step_wrecks()
	ok(ep.wrecks().size() == 1, "wreck: not at full speed")
	g.S.velocity = Vector2.ZERO
	ep.step_wrecks()
	ok(ep.wrecks().is_empty() and g.loadout.pack().any(func(it): return str(it.k) == "gold" and int(it.n) == 2), "wreck: fly up slowly and it is yours again")
	# too late
	_pod()
	_drift(60.0)
	g.S.player = Vector2.ZERO
	g.losses.step(g.losses.BOX_TIME + 1.0)
	ok(ep.wrecks().is_empty(), "wreck: gone when the time is up")
	# out in time: nothing left behind
	ep.go_back = false
	g.loadout.pack_add("gold", 1)
	_pod(false, true)
	ok(ep.wrecks().is_empty() and not g.loadout.pack().is_empty(), "wreck: eject in time and you take it all")
	ep.reset()
	ep.testing = false
	g.loadout.pack().clear()
	g.S.relaunch = 0.0

func _foe(kind: String, far: float) -> Dictionary:
	var s: Dictionary = g.combat.spawn(int(g.S.current), "vharr" if kind == "shoot" else "rust", "fighter", (g.epod.pod.p as Vector2) + Vector2(far, 0))
	g.epod.pod.foe = {"s": s, "kind": kind}
	return s

func test_pod_foes():
	var ep = g.epod
	g.S.credits = 50000.0
	# pirates: wait for them, or run
	_pod()
	ep.pod.v = Vector2.ZERO
	var s := _foe("grab", 420.0)
	_drift(40.0)
	ok(ep.on() and ep.pod.held, "pod: sit still and the pirates have you")
	var cr := float(g.S.credits)
	var fee: float = ep.ransom()
	ep.pay()
	ok(not ep.on() and is_equal_approx(float(g.S.credits), cr - fee) and fee > 0.0 and not s.has("scripted"), "pod: a ransom gets you out")
	_pod()
	_foe("grab", 420.0)
	ep.pod.v = Vector2.LEFT * ep.KICK
	_drift(40.0, Vector2.LEFT)
	ok(not ep.on(), "pod: steer away and the rescue is there first")
	g.loadout.pack_add("gold", 1)
	_pod(false, true)
	ep.pod.v = Vector2.ZERO
	_foe("grab", 300.0)
	_drift(40.0)
	ep.refuse()
	ok(not ep.on() and g.loadout.pack().is_empty(), "pod: refuse and they take what you got out with")
	_pod()
	ep.pod.v = Vector2.ZERO
	_foe("grab", 300.0)
	_drift(40.0)
	ep.refuse()
	ok(not ep.on() and float(g.S.relaunch) >= ep.HELD_T, "pod: with nothing on you, it costs you time")
	# the Vharr shoot: drifting is worse than crossing their line
	_pod()
	ep.pod.v = Vector2.ZERO
	_foe("shoot", 300.0)
	_drift(9.0)
	var still: float = ep.pod.hp if ep.on() else 0.0
	_pod()
	ep.pod.v = Vector2.ZERO
	_foe("shoot", 300.0)
	_drift(9.0, Vector2.UP)
	ok(ep.on() and ep.pod.hp > still, "pod: crossing their line keeps it whole longer (%d against %d)" % [ep.pod.hp, still])
	g.loadout.pack_add("gold", 1)
	_pod(false, true)
	_foe("shoot", 200.0)
	ep.pod.hp = 1.0
	ep.pod.t = ep.GRACE
	ep.pod.v = Vector2.ZERO
	_drift(5.0)
	ok(not ep.on() and g.loadout.pack().is_empty() and str(g.losses.st().last.title) == "Ship and pod lost", "pod: shot apart, and only then do you die")
	ep.testing = false
	g.world().warships.clear()
	g.loadout.boxes().clear()
	g.S.relaunch = 0.0
