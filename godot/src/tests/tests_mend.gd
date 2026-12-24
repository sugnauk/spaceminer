extends RefCounted
## Mending battle damage by hand aboard your ship (stations/ship_repair.gd,
## flight/damage.gd): where it lies on the deck, the work, the air, the bots
## that help, and each ship keeping its own damage. Run with the headless suite
## in tests.gd.

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_mend_places, test_mend_work, test_mend_docked, test_mend_air, test_mend_bots, test_mend_per_ship]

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
	for k in ["hound", "skiff", "mule", "nomad", "harrow", "worldbreaker"]:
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
