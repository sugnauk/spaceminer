extends RefCounted
## v0.47 capital ships as mobile bases (flagship.gd) and walking your ship
## in space (aboard.gd, hangar.gd aboard mode). Run with the headless suite
## in tests.gd.

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_capitals, test_leave_seat, test_walk_aboard, test_flight_deck, test_respawn_and_loss]

func ok(c: bool, what: String):
	t.ok(c, what)

func _hull(k: String) -> int:
	for i in range(g.db.data.HULLS.size()):
		if str(g.db.data.HULLS[i].get("key", "")) == k:
			return i
	return 0

func _space():
	g.S.current = 0
	g.S.player = Vector2(2600, 0)
	g.S.velocity = Vector2.ZERO
	g.S.worlds[0].warships = []
	g.ship.autopilot = false
	g.waypoint = null
	g.S.cargo.fill(0)

func _fly(key: String) -> int:
	var i := _hull(key)
	if not g.S.hull_owned.has(i):
		g.S.hull_owned.append(i)
	g.S.hull_id = i
	g.ship.compute()
	g.S.fuel = g.fuel.cap()
	return i

func _own(key: String) -> int:
	var i := _hull(key)
	if not g.S.hull_owned.has(i):
		g.S.hull_owned.append(i)
	return i

## Breadth-first walk over the room from a point: the points reached.
func _reach(room, start: Vector2, goals: Array) -> Array:
	var step := 6.0
	var seen := {}
	var q: Array = [start]
	seen[Vector2i(start / step)] = true
	var hit: Array = []
	for _i in goals:
		hit.append(false)
	while not q.is_empty() and seen.size() < 40000:
		var p: Vector2 = q.pop_front()
		for k in range(goals.size()):
			if not hit[k] and p.distance_to(goals[k]) < 22.0:
				hit[k] = true
		for d in [Vector2(step, 0), Vector2(-step, 0), Vector2(0, step), Vector2(0, -step)]:
			var np: Vector2 = p + d
			var key := Vector2i(np / step)
			if seen.has(key) or room.blocked(np, 6.0):
				continue
			seen[key] = true
			q.append(np)
	return hit

func test_capitals():
	var fs = g.flagship
	var caps: Array = []
	for h in g.db.data.HULLS:
		if fs.is_capital(_hull(str(h.key))):
			caps.append(str(h.key))
		ok(fs.is_capital(_hull(str(h.key))) == (str(h.cls) in ["XL", "X"]), "%s is a capital exactly when it is class XL or X" % str(h.name))
	ok(caps.size() == 4 and not caps.has("paragon"), "four capitals; the Paragon is not one (%s)" % str(caps))
	for k in fs.CAPITALS:
		ok(_hull(k) > 0 and str(g.db.hull(_hull(k)).key) == k, "capital data names a real hull: " + k)

func test_leave_seat():
	var ab = g.aboard
	_space()
	_fly("nomad")
	ok(ab.leave_lock() == "", "a parked ship lets you leave the seat")
	g.S.velocity = Vector2(300, 0)
	ok(ab.leave_lock() != "", "not while flying by hand")
	g.set_waypoint(Vector2(-3000, 0))
	ok(ab.leave_lock() == "", "on autopilot you can leave the seat")
	var e: Dictionary = g.combat.spawn(0, "rust", "fighter", g.S.player + Vector2(120, 0))
	e.aggro = true
	g.pilot.st().crew = false
	ok(ab.threat() and (ab.crewed() or ab.leave_lock() != ""), "with hostiles close and no crew the seat stays taken")
	g.S.worlds[0].warships = []
	g.ship.autopilot = false
	g.S.velocity = Vector2.ZERO

func test_walk_aboard():
	var ab = g.aboard
	_space()
	_fly("nomad")
	ok(ab.leave_seat() and ab.active(), "leaving the seat opens the walkable interior")
	var room = g.scenes.mode_node
	ok(room != null and room.aboard and room.ship != null and not room.player.seated, "you stand up beside the seat, aboard in open space")
	ok(room.BAYS == 1 and room.traffic.is_empty() and room.npcs.is_empty() and room.bots.is_empty(), "no hangar, traffic, crew or loader robots around you")
	var lay = room.ship
	var goals: Array = [lay.bench_p + Vector2(0, 14), lay.cargo_p, lay.ramp_foot()]
	for e in lay.storage:
		if str(e.kind) in ["galley", "wall", "med_station"]:
			goals.append(e.use)
			break
	var hit: Array = _reach(room, room.player.p, goals)
	ok(hit[0] and hit[1], "the bench and cargo bay can be walked to in flight")
	ok(not hit[2], "the ramp is shut: you can't walk off the ship into space")
	if goals.size() > 3:
		ok(hit[3], "the galley, weapon wall or med station can be reached")
	# the ship keeps flying on autopilot while you walk
	g.set_waypoint(g.S.player + Vector2(-2500, 0))
	var p0: Vector2 = g.S.player
	for i in range(20):
		g.input_dir = Vector2.ZERO     # what game.gd does each step while a mode is on screen
		g.sim_step(0.1)
	ok(g.S.player.distance_to(p0) > 30.0 and g.ship.autopilot, "the autopilot keeps flying while you're out of the seat")
	# hostiles turn up: the alarm sounds
	var e2: Dictionary = g.combat.spawn(0, "rust", "fighter", g.S.player + Vector2(100, 0))
	e2.aggro = true
	ab.step(0.1)
	ok(ab.alert_text() != "", "hostiles close raise the alarm aboard")
	g.S.worlds[0].warships = []
	ab.step(0.1)
	ok(ab.alert_text() == "", "the alarm clears when they're gone")
	# back to the seat
	room.player.p = lay.seat_p + Vector2(0, 12)
	room.update_near()
	ok(room.near is Dictionary and str(room.near.kind) == "seat", "the pilot seat is the way back")
	room.interact()
	ok(not ab.active(), "taking the seat returns you to flight")
	# re-seated in space, the launch key must not run the hangar launch (bug: stuck)
	ok(ab.leave_seat() and ab.active(), "you can get up again")
	var room2 = g.scenes.mode_node
	room2.player.seated = true
	room2.start_launch()
	ok(room2.launch < 0.0 and not ab.active(), "launch key in your seat aboard just resumes flying")
	g.ship.autopilot = false
	g.waypoint = null

func test_flight_deck():
	var fs = g.flagship
	_space()
	var mon := _fly("monarch")
	var lev := _own("leviathan")
	var sp := _own("sparrow")
	var ke := _own("kestrel")
	var no := _own("nomad")
	var la := _own("lancer")
	var dm := _own("dreadminer")
	ok(fs.stow_lock(mon, sp) == "" and fs.stow(mon, sp), "a capital stows an S ship you own")
	ok(fs.stow_lock(mon, mon) != "" and fs.stow_lock(mon, lev) != "", "not itself, and not another capital")
	ok(fs.stow_lock(mon, dm) != "", "L ships don't fit a hangar")
	ok(fs.stow_lock(lev, no) != "", "the Leviathan's deck takes no M ship")
	ok(fs.stow(mon, no), "the Monarch takes one M ship")
	ok(fs.stow_lock(mon, la) != "", "but only one")
	ok(fs.places_used(mon) == 3 and fs.stow(mon, ke) and fs.places_used(mon) == 4, "an M ship takes two places")
	var extra := _own("swift")
	ok(fs.stow_lock(mon, extra) == "Hangar full", "four places fill the Monarch's hangar")
	ok(fs.carrier_of(sp) == mon and fs.carrier_of(ke) == mon, "stowed ships know their carrier")
	# the interior shows the hangar
	ok(g.aboard.enter({}), "walk the capital in space")
	var room = g.scenes.mode_node
	ok(room.ship.carrier and room.ship.big, "a capital deck has a hangar bay and flight deck")
	ok(room.ship.bay_ships.size() >= 2, "the bay shows the ships stowed in it (%d)" % room.ship.bay_ships.size())
	var hit: Array = _reach(room, room.player.p, [room.ship.deck_p + Vector2(0, 16)])
	ok(hit[0], "the flight deck console can be walked to")
	# launch
	g.S.cargo[0] = 20
	ok(fs.launch_lock(sp) == "", "parked in space, a stowed ship can launch")
	var at: Vector2 = g.S.player
	ok(fs.launch(sp), "launch from the flight deck")
	room.launched()
	ok(not g.aboard.active() and int(g.S.hull_id) == sp, "you fly the launched ship out")
	ok(fs.is_parked() and int(fs.parked().hull) == mon and not fs.carrier().is_empty(), "the capital stays parked as a ship in the world")
	ok(fs.carrier().p.distance_to(at) < 1.0 and str(fs.carrier().model) == "vx_ship_monarch", "it stays where you left it, drawn as your hull")
	ok(g.total(g.S.cargo) == 0 and int(fs.parked().cargo[0]) == 20, "the hold stays aboard the capital")
	ok(g.select_hull(mon) == false and int(g.S.hull_id) == sp, "you can't switch to the parked capital from afar")
	# mining camp: tip ore into its hold
	g.S.cargo[1] = 15
	ok(fs.unload_to_parked() == 15 and g.total(g.S.cargo) == 0, "ore tips into the parked capital's hold")
	# fly away, then back alongside
	g.S.player = fs.carrier().p + Vector2(600, 0)
	g.S.velocity = Vector2.ZERO
	fs.step(0.1, false)
	g.S.player = fs.carrier().p + Vector2(60, 0)
	fs.step(0.1, false)
	ok(fs.is_parked(), "flying alongside does not land you aboard by itself (v0.58)")
	ok(str(g.interact.current().get("kind", "")) == "recover" and str(g.interact.current().text).begins_with("Land aboard"), "alongside, the interact key offers to land aboard")
	g.interact.use()
	ok(not fs.is_parked() and int(g.S.hull_id) == mon, "pressing it lands you back aboard")
	ok(fs.stowed(mon).has(sp) and int(g.S.cargo[0]) == 20 and int(g.S.cargo[1]) == 15, "the ship is back in the hangar and the hold has everything")
	ok(g.aboard.active() and g.scenes.mode_node.player.p.distance_to(g.scenes.mode_node.ship.deck_p) < 40.0, "you walk out onto the flight deck")
	g.aboard.take_seat()
	ok(g.S.worlds[0].warships.is_empty(), "no parked capital left behind")
	# save and load
	var path := "user://test_flagship.save"
	g.saver.save(path)
	g.S = g.new_state(true)
	g.saver.load_game(path)
	ok(g.flagship.stowed(mon).size() == 3 and g.flagship.places_used(mon) == 4, "the hangar survives a save")
	for e in ["", ".bak1", ".bak2"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path + e))

func test_respawn_and_loss():
	var fs = g.flagship
	_space()
	var mon := _fly("bastion")
	var sp := _own("sparrow")
	fs.stow(mon, sp)
	ok(fs.set_spawn(), "resting aboard a capital sets where you wake")
	if not g.S.has("insured"):
		g.S.insured = []
	g.S.insured.append(sp)
	ok(fs.launch(sp), "launch the sparrow")
	var at: Vector2 = fs.carrier().p
	g.S.player = at + Vector2(900, 0)
	g.pilot.die("")
	ok(int(g.S.hull_id) == mon and g.S.player.distance_to(at) < 1.0 and not fs.is_parked(), "going down, you wake in the capital's med bay")
	ok(float(g.S.relaunch) <= 0.0, "no claim wait to fly the capital")
	# losing a parked capital
	if g.S.hull_owned.has(sp):
		if fs.carrier_of(sp) < 0:
			fs.stow(mon, sp)
		ok(fs.launch(sp), "launch again")
		var s: Dictionary = fs.carrier()
		g.combat.destroy(0, s)
		ok(not fs.is_parked() and fs.stowed(mon).is_empty() and g.S.hull_owned.has(sp), "a destroyed capital frees its hangar's ships")
		ok(g.purchases.insured(mon) == g.S.hull_owned.has(mon), "an uninsured capital is gone, an insured one kept")
