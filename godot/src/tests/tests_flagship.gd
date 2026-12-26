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
	return [test_capitals, test_leave_seat, test_walk_aboard, test_attacked_aboard, test_flight_deck, test_respawn_and_loss, test_prices, test_copies_and_claims, test_bay_wingmen]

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
	ok(caps.size() == 9 and not caps.has("paragon"), "nine capitals; the Paragon is not one (%s)" % str(caps))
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
	ab.step(ab.CLEAR_T + 0.1)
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

## Attacked while you walk: a warning before they are in range, then time to
## reach the seat before the ship can be lost.
func test_attacked_aboard():
	var ab = g.aboard
	_space()
	_fly("nomad")
	g.pilot.st().crew = false
	g.S.flag_hp = g.combat.flag_max()
	ok(ab.leave_seat() and ab.active(), "you get up with nobody about")
	var e: Dictionary = g.combat.spawn_pirate(0, "gunship", g.S.player + Vector2(850, 0))
	ab.step(0.1)
	ok(ab.alarm and ab.hold > 0.0 and not ab.card().is_empty(), "the alarm goes off before a pirate is in range, and the hull is braced")
	ok(ab.leave_lock() != "", "and you can't get up while they are that close")
	var hp0: float = g.combat.flag_max()
	for i in range(int((ab.HOLD_T - 1.0) / 0.1)):
		ab.step(0.1)
		g.combat.hit_player(hp0 * 0.2, "rust", e.p)
	g.damage.crash_lethal = true
	g.pilot.take_hit(hp0 * 2.0, e.p, "collision", true)      # the autopilot flew into them
	g.damage.crash_lethal = false
	ok(not g.combat.flag_down() and g.combat.flag_hp() >= hp0 * ab.HOLD_HULL - 0.01 and g.damage.spread.crit() <= 0.0,
		"no fire takes the hull below half while it is braced (%d%%)" % roundi(g.combat.flag_hp() / hp0 * 100.0))
	ab.step(1.5)
	for i in range(8):
		g.combat.hit_player(hp0 * 0.2, "rust", e.p)
	ok(g.combat.flag_down() or g.combat.flag_hp() < hp0 * ab.HOLD_HULL, "stay out of the seat and the ship can be lost")
	if ab.active():
		ab.take_seat()
	g.S.relaunch = 0.0
	g.S.worlds[0].warships = []
	g.damage.spread.reset()
	# a hit from out of sight raises it too, and the seat keeps only a moment of it
	_space()
	_fly("nomad")
	g.S.flag_hp = g.combat.flag_max()
	ab.leave_seat()
	g.combat.hit_player(1.0, "rust", g.S.player + Vector2(2000, 0))
	ok(ab.alarm and ab.hold > 0.0, "the first hit raises the alarm whoever fired it")
	ab.take_seat()
	ab.step(0.1)
	ok(ab.hold <= ab.SEAT_T, "back in the seat it lasts a moment longer")
	ab.step(ab.SEAT_T)
	ok(is_equal_approx(ab.brace(5.0), 5.0), "and then every hit counts")
	g.S.flag_hp = g.combat.flag_max()
	# the autopilot stops short of pirates on its course, and goes on after
	_space()
	_fly("nomad")
	g.set_waypoint(g.S.player + Vector2(-4000, 0))
	ab.leave_seat()
	var foe: Dictionary = g.combat.spawn_pirate(0, "fighter", g.S.player + Vector2(-1100, 0))
	foe.scripted = true                # it sits on the course and holds still
	foe.aggro = true
	var at: Vector2 = foe.p
	var near := INF
	for i in range(200):
		g.input_dir = Vector2.ZERO
		foe.p = at
		foe.erase("scripted")
		ab.step(0.0)
		foe.scripted = true
		g.sim_step(0.05)
		near = minf(near, (g.S.player as Vector2).distance_to(at))
	ok(near > 200.0 and g.ship.autopilot, "the autopilot keeps clear of pirates on its course (%d m)" % near)
	g.S.worlds[0].warships = []
	ab.step(ab.CLEAR_T + 0.1)
	var p1: Vector2 = g.S.player
	for i in range(60):
		g.input_dir = Vector2.ZERO
		g.sim_step(0.05)
	ok(g.S.player.x < p1.x - 60.0, "with them gone it flies on")
	ab.take_seat()
	g.ship.autopilot = false
	g.waypoint = null
	g.S.flag_hp = g.combat.flag_max()
	# the walk to the seat fits in the time, on every ship
	var worst := 0.0
	var who := ""
	for h in g.db.data.HULLS:
		_space()
		_fly(str(h.key))
		if not ab.leave_seat():
			continue
		var room = g.scenes.mode_node
		var secs: float = _walk_far(room, room.ship.seat_p + Vector2(0, 14)) / (room.SPEED * float(room.spec.pace))
		if secs > worst:
			worst = secs
			who = str(h.name)
		ab.take_seat()
	ok(worst > 0.0 and worst < ab.HOLD_T - 3.0, "the longest walk to the seat leaves time to spare (%s, %.1f s)" % [who, worst])

## The longest walk from a point to anywhere on the deck, in world units.
func _walk_far(room, start: Vector2) -> float:
	var step := 8.0
	var dist := {Vector2i.ZERO: 0.0}
	var q: Array = [Vector2i.ZERO]
	var far := 0.0
	var i := 0
	while i < q.size() and i < 40000:
		var c: Vector2i = q[i]
		i += 1
		far = maxf(far, float(dist[c]))
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if not dist.has(n) and not room.blocked(start + Vector2(n) * step, 6.0):
				dist[n] = float(dist[c]) + step
				q.append(n)
	return far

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
	var sw := _own("swift")
	var ta := _own("talon")
	ok(fs.stow(mon, sw) and fs.stow(mon, ta) and fs.places_used(mon) == 6, "v0.196: the Monarch's hangar has six places")
	var extra := _own("hound")
	ok(fs.stow_lock(mon, extra) == "Hangar full", "six places fill the Monarch's hangar")
	fs.unstow(mon, sw)
	fs.unstow(mon, ta)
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
	ok(fs.launch(sp), "launch the sparrow")
	var at: Vector2 = fs.carrier().p
	g.S.player = at + Vector2(900, 0)
	g.pilot.die("")
	ok(int(g.S.hull_id) == mon and g.S.player.distance_to(at) < 1.0 and not fs.is_parked(), "going down, you wake in the capital's med bay")
	ok(float(g.S.relaunch) <= 0.0, "no claim wait to fly the capital")
	ok(g.ownership.claims_of(sp).size() == 1, "the lost Sparrow went into an insurance claim")
	g.ownership.st().claims.clear()     # back from its claim
	# losing a parked capital
	if g.S.hull_owned.has(sp):
		if fs.carrier_of(sp) < 0:
			fs.stow(mon, sp)
		ok(fs.launch(sp), "launch again")
		var s: Dictionary = fs.carrier()
		g.combat.destroy(0, s)
		ok(not fs.is_parked() and fs.stowed(mon).is_empty() and g.S.hull_owned.has(sp), "a destroyed capital takes its hangar with it")
		ok(g.S.hull_owned.has(mon) and g.ownership.ready_copies(mon) == 0, "a destroyed capital goes into an insurance claim, still yours")
	g.ownership.st().claims.clear()

# ------------------------------------------------------- v0.196 fleet stage 1

func test_prices():
	var sk := _hull("skiff")
	ok(float(g.db.hull(sk).price) == 0.0, "the old starter, the Skiff, stays free")
	var per_h := {"S": 800.0, "M": 1800.0, "L": 3500.0, "XL": 5500.0, "X": 8000.0}
	var span := {"S": [1.0, 2.0], "M": [3.0, 5.0], "L": [8.0, 12.0], "XL": [20.0, 30.0], "X": [40.0, 40.0]}
	var bad: Array = []
	for i in range(g.db.data.HULLS.size()):
		var h: Dictionary = g.db.hull(i)
		if float(h.price) <= 0.0:
			continue
		var c := str(h.cls)
		var hrs := float(h.price) / (float(per_h[c]) * 60.0 * 0.6)
		if hrs < float(span[c][0]) * 0.95 or hrs > float(span[c][1]) * 1.05 or not h.has("value"):
			bad.append("%s %.1fh" % [h.key, hrs])
	ok(bad.is_empty(), "every hull costs its class's hours of play (%s)" % ", ".join(bad))
	var wb := _hull("worldbreaker")
	ok(float(g.db.hull(wb).hours) >= 40.0, "the Worldbreaker costs 40 hours or more")
	ok(is_equal_approx(g.pay.cost_mult(wb), sqrt(3500000.0 / 10000.0)), "running costs still use the old value")

func test_copies_and_claims():
	var ow = g.ownership
	_space()
	g.ownership.st().claims.clear()
	g.ownership.st().spares.clear()
	var sp := _fly("sparrow")
	var dm := _own("dreadminer")
	g.S.credits = 10000000.0
	ok(ow.copies(sp) == 1 and ow.multi(sp), "one Sparrow, and more can be bought")
	ok(ow.spare_lock(dm) != "" and not ow.buy_spare(dm), "large ships are one of each")
	var cr := float(g.S.credits)
	ok(ow.buy_spare(sp) and ow.copies(sp) == 2, "buy a second Sparrow")
	ok(is_equal_approx(cr - float(g.S.credits), g.hull_cost(sp)), "a copy costs the hull's price")
	ok(ow.free_copies(sp) == 1, "one flown, one free")
	# lose one: claim filed, the other copy is flown
	var fee: float = ow.fee(sp)
	ok(is_equal_approx(fee, roundf(float(g.db.hull(sp).price) * 0.1 / 10.0) * 10.0), "the claim is a tenth of the price")
	cr = float(g.S.credits)
	g.pilot.die("")
	ok(int(g.S.hull_id) == sp and ow.claims_of(sp).size() == 1 and ow.ready_copies(sp) == 1, "losing one Sparrow files a claim and you fly the other")
	ok(is_equal_approx(cr - float(g.S.credits), fee) and bool(ow.claims_of(sp)[0].paid), "the claim fee is paid at once")
	ok(is_equal_approx(float(ow.claims_of(sp)[0].left), 300.0), "a small ship waits 5 minutes")
	g.S.relaunch = 0.0
	# lose the second: no copy left, you switch to the best ship at hand
	g.pilot.die("")
	ok(int(g.S.hull_id) != sp and ow.ready_copies(sp) == 0, "both in claims: you fly another ship")
	ok(int(g.S.hull_id) == dm, "the best ship at hand (the Dreadminer)")
	ok(not g.select_hull(sp), "a ship in a claim can't be flown")
	var c: Dictionary = ow.claims_of(sp)[1]
	ok(ow.rush(c) and is_equal_approx(float(c.left), 150.0) and not ow.rush(c), "a rush halves the wait, once")
	ow.step(151.0)
	ok(ow.ready_copies(sp) == 1, "the rushed claim comes back first")
	# unpaid claims wait
	g.S.credits = 0.0
	var dmf: Dictionary = ow.file(dm)
	ok(not bool(dmf.paid) and is_equal_approx(float(dmf.left), 1800.0), "broke: a large ship's 30-minute claim waits unpaid")
	ow.step(4000.0)
	ok(ow.ready_copies(dm) == 0 and ow.claims_of(sp).is_empty(), "unpaid claims don't count down; paid ones finish")
	g.S.credits = 10000000.0
	ok(ow.pay(dmf), "pay it later")
	ow.step(1800.0)
	ok(ow.ready_copies(dm) == 1 and ow.st().claims.is_empty(), "then it counts down and the ship is back")
	ok(is_equal_approx(ow.wait_of(_hull("monarch")), 3600.0) and is_equal_approx(ow.wait_of(_hull("nomad")), 900.0), "medium 15 min, capital 60 min")
	ok(ow.fee(_hull("cruiser")) == 0.0 and ow.file(_hull("cruiser")).is_empty(), "the starter has no claim")
	# save keeps copies and claims
	ow.file(sp)
	var path := "user://test_fleet_own.save"
	g.saver.save(path)
	g.S = g.new_state(true)
	g.saver.load_game(path)
	ok(g.ownership.copies(sp) == 2 and g.ownership.claims_of(sp).size() == 1, "copies and claims survive a save")
	for e in ["", ".bak1", ".bak2"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path + e))
	g.ownership.st().claims.clear()
	g.S.relaunch = 0.0

func test_bay_wingmen():
	var fs = g.flagship
	var ow = g.ownership
	_space()
	ow.st().claims.clear()
	ow.st().spares.clear()
	var mon := _fly("monarch")
	fs.st().stowed.clear()
	var sp := _own("sparrow")
	g.S.credits = 10000000.0
	ow.buy_spare(sp)
	ow.buy_spare(sp)
	ok(fs.stow(mon, sp) and fs.stow(mon, sp) and fs.stow(mon, sp), "three Sparrows deck out the Monarch")
	ok(fs.stow_lock(mon, sp) != "", "no fourth copy to stow")
	ok(fs.wing_out().is_empty(), "no wingmen out while it's quiet")
	var foe: Dictionary = g.combat.spawn(0, "vharr", "fighter", g.S.player + Vector2(500, 0))
	foe.aggro = true
	fs.step(0.1)
	var wing: Array = fs.wing_out()
	ok(wing.size() == 3, "a foe near: the bay launches its three Sparrows (%d)" % wing.size())
	ok(str(wing[0].fac) == "you" and str(wing[0].model) == "vx_ship_sparrow", "they fly as your ships, drawn as Sparrows")
	g.merc.step_wing(g.S.worlds[0], 0.1)
	ok(int(wing[0].tid) == int(foe.id), "wingmen go after the foe")
	# a wingman shot down: claim filed, out of the hangar
	g.combat.destroy(0, wing[0])
	ok(fs.stowed_count(sp) == 2 and ow.claims_of(sp).size() == 1, "a lost wingman leaves the hangar and goes into a claim")
	# fight over: they land back aboard
	g.combat.destroy(0, foe)
	for k in range(20):
		fs.step(1.0)
	ok(fs.wing_out().is_empty() and fs.stowed_count(sp) == 2, "the fight over, the wingmen land back aboard")
	# launching your own ship from the bay: the rest fly with you
	var foe2: Dictionary = g.combat.spawn(0, "vharr", "fighter", g.S.player + Vector2(500, 0))
	foe2.aggro = true
	ok(fs.launch(sp), "launch a Sparrow yourself")
	fs.armed = true
	fs.step(0.1)
	ok(fs.wing_out().size() == 1, "the one left in the bay launches as your wingman")
	g.combat.destroy(0, foe2)
	fs.recover()
	ok(fs.wing_out().is_empty() and fs.stowed_count(sp) == 2, "landing aboard brings everyone home")
	g.aboard.force_exit()
	fs.st().stowed.clear()
	ow.st().claims.clear()
	ow.st().spares.clear()
	g.S.worlds[0].warships = []
