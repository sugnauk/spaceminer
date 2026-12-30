extends RefCounted
## Gravelock from the inside (stations/prison.gd), the way out of it
## (prison_shafts.gd, planets/prison_run.gd) and the job that makes you nobody
## again (careers/records_job.gd).

const Shafts := preload("res://src/stations/prison_shafts.gd")
const Run := preload("res://src/planets/prison_run.gd")
const After := preload("res://src/planets/after_hours.gd")
const Legs := preload("res://src/tests/tests_streets.gd").Legs
var t
var g
var law

func _init(tests):
	t = tests
	g = tests.g
	law = g.law

func suites() -> Array:
	return [test_intake, test_jobs, test_guards, test_way_out, test_plan, test_shafts, test_ice, test_ice_bot, test_on_the_run, test_records]

func ok(c: bool, what: String):
	t.ok(c, what)

func _cell(lvl := 3):
	law.set_wanted(0, lvl)
	law.imprison()
	law.step(0.1, false)
	return g.scenes.mode_node

func _use(cell, kind: String) -> Dictionary:
	for u in cell.uses:
		if str(u.k) == kind and cell.can_use(u):
			return u
	return {}

## Walk up, press, and stay until it is done.
func _do(cell, kind: String) -> bool:
	var u := _use(cell, kind)
	if u.is_empty():
		return false
	cell.player.p = u.p
	cell.update_near()
	if not (cell.near is Dictionary) or str(cell.near.kind) != "use" or not is_same(cell.near.u, u):
		return false
	cell.used(u)
	return true

func test_intake():
	law.set_wanted(0, 3)
	g.S.cargo[0] = 5
	g.contraband.st().hold["starsalt"] = 4
	g.pilot.die("concord")
	ok(int(g.contraband.st().hold.get("starsalt", 0)) == 0, "contraband in the open hold is confiscated at intake")
	ok(law.in_prison() and int(g.S.current) == law.prison_wi(), "dying with wanted 3 sends you to Gravelock prison")
	ok(law.max_wanted() == 0 and not g.pilot.claim_pending(), "the sentence replaces the insurance claim and wipes the record")
	ok(is_equal_approx(law.sentence(), float(law.SENTENCE[3])), "the sentence follows the wanted level")
	ok(g.total(g.S.cargo) == 0, "ore in your hold at intake is impounded")
	ok(g.ship.border() == law.YARD_RADIUS and g.universe.travel_lock(0) != "", "you are held there, and can't leave by lightspeed")
	law.step(0.1, false)
	var cell = g.scenes.mode_node
	ok(g.scenes.mode == law.PRISON_MODE and cell != null and cell.has_method("offence"), "you wake on foot in the cell block")
	ok(cell.in_cell() and cell.crates.is_empty(), "in your own cell, nothing to loot")
	ok(not cell.fire(), "your guns are in the impound")
	g.personal.look().helmet = "classic"
	var jump: Dictionary = cell.player_look()
	ok(str(jump.helmet) == "" and str(jump.torso) == "" and cell.vox.tints_img.get_pixel(g.personal.SLOT_SUIT, 0).is_equal_approx(Color(cell.PR_ORANGE)), "intake puts you in an orange jumpsuit")
	ok(str(g.personal.look().helmet) == "classic", "your own gear stays in your saved look")
	cell._new_phase(cell.ROLL)
	cell.player.p = cell.mark_p()
	for i in range(420):
		cell._process(0.05)
	ok(cell.phase == cell.WORK and not cell.dead and not cell.alarm and law.st().prison.merits == cell.ROLL_PAY, "standing by your cell counts as roll call, then the work starts")
	# every room can be walked to from the cell, except past the coded door
	cell.build_nav()
	for u in cell.uses:
		var way: Array = cell.path_to(cell.player.p, u.p)
		var shut: bool = str(u.k) == "vent" or u.has("inside")
		ok(way.size() > 1 or cell.player.p.distance_to(u.p) < 60.0 or shut, "%s can be reached" % str(u.k))
	law.st().prison.left = 0.5
	law.step(1.0, false)
	ok(not law.in_prison() and law.max_wanted() == 0 and g.scenes.mode == "", "serving the sentence opens the gate, with a clean record")

func test_jobs():
	var cell = _cell(1)
	ok(law.sentence() <= 240.0, "a small crime is a short sentence")
	cell._new_phase(cell.WORK)
	var left: float = law.sentence()
	ok(_do(cell, "mop") and law.sentence() < left, "mopping takes time off")
	left = law.sentence()
	ok(_do(cell, "dirty") and cell.carry == "dirty" and _do(cell, "wash") and cell.carry == "", "a load goes in the machine")
	cell.player.p = cell.spot(61, 20)
	for i in range(int(cell.WASH_T * 20.0) + 10):
		cell._step_day(0.05)
	ok(_do(cell, "wash") and cell.carry == "clean" and _do(cell, "fold") and law.sentence() < left, "washed, folded and put away: more time off")
	cell._new_phase(cell.MEAL)
	for i in range(700):
		cell._step_inmates(0.05)
	left = law.sentence()
	ok(_do(cell, "tray") and cell.carry == "tray", "a tray off the counter")
	cell.update_near()
	ok(_do(cell, "feed") and cell.carry == "" and law.sentence() < left, "and to somebody who is hungry")
	# working beats sleeping
	var work: float = (cell.WASH_PAY + cell.MOP_PAY * 3) * float(law.MERIT_SECONDS) / 40.0
	ok(work > law.REST_SPEED - 1.0, "jobs shorten it faster than sleep (%.1f a second)" % work)
	law.release(false)

func test_guards():
	var cell = _cell()
	cell._new_phase(cell.WORK)
	cell.t = 10.0
	var e: Dictionary = cell.enemies[0]
	cell.player.p = e.p + Vector2(30, 0)
	ok(cell.offence() == "" and cell.target_of(e).is_empty(), "guards leave a working inmate alone")
	var u := {}
	for q in cell.uses:
		if str(q.k) == "code":
			u = q
	cell.player.p = u.p
	ok(cell.offence() == "", "you may be in the guard station to mop it")
	for s in cell.spills.duplicate():
		if s.has("station"):
			cell.spills.erase(s)
	ok(cell.offence() != "", "but not without a reason")
	u.on = true
	ok(cell.offence() != "" and cell.hot(), "reading their console is never fine")
	var left: float = law.sentence()
	cell._noticed("test")
	ok(not cell.fading.is_empty(), "caught at it: no warning")
	for i in range(30):
		cell._step_fade(0.05)
	ok(cell.in_cell() and is_equal_approx(law.sentence(), left + law.CAUGHT_TIME), "back in your cell, with time added")
	cell.warned = -99.0
	cell._noticed("test")
	ok(cell.fading.is_empty(), "a word first, for being in the wrong place")
	cell.hurt_enemy(e, 5.0, cell.player.p)
	ok(cell.alarm, "hit one and the alarm rings")
	left = law.sentence()
	cell.die()
	ok(law.in_prison() and law.sentence() > left * 1.4 and g.scenes.mode == "", "knocked out: the sentence grows")
	law.step(0.1, false)
	ok(g.scenes.mode == law.PRISON_MODE, "and you wake in the cell block")
	law.st().prison.merits = law.SOLES_MERITS
	ok(law.buy_soles() and law.st().prison.soles and not law.buy_soles(), "soft soles over the counter, once")
	law.release(false)

func test_way_out():
	var cell = _cell()
	cell._new_phase(cell.WORK)
	ok(_use(cell, "door").has("inside") if not _use(cell, "door").is_empty() else true, "no code, no door")
	ok(cell.blocked(cell.door.p, 6.0), "the staff door is shut")
	ok(_do(cell, "code") and str(law.st().prison.code).length() == 4, "the code off the console")
	ok(_do(cell, "door") and not cell.blocked(cell.door.p, 6.0), "keyed in, it opens")
	cell.build_nav()
	ok(cell.path_to(cell.door.p, cell.vent_p + Vector2(0, 10)).size() > 0, "the vent is on the other side")
	ok(_do(cell, "vent") and law.loose() and g.scenes.mode == law.SHAFT_MODE, "smash it and you are in the shafts")
	law.recapture("test")
	ok(not law.loose() and str(law.st().prison.get("code", "")) == "", "caught: they change the code")
	law.release(false)

func test_plan():
	var cell = _cell()
	for i in range(8):
		cell._step_plan(3.0)
	ok(cell.way_n() == 0 and cell.step_text().is_empty(), "a short stretch: nobody offers")
	law.st().prison.full = law.LONG_STRETCH + 1.0
	cell._new_phase(cell.WORK)
	for i in range(8):
		cell._step_plan(3.0)
	ok(cell.way_n() == 1 and cell.step_text()[1] == cell.fixer().p, "over ten minutes somebody wants a word, and you are shown to them")
	cell.player.p = cell.fixer().p
	cell.update_near()
	cell.interact()
	ok(cell.way_n() == 2 and "guard station" in cell.step_text()[0], "talk to them and you are on it: the code first")
	_do(cell, "code")
	ok(cell.step_text()[1] == cell.door.p and str(law.st().prison.code) in cell.step_text()[0], "then the staff door")
	cell.player.p = cell.door.p + Vector2(40, 0)
	ok(cell.step_text()[1] == cell.vent_p, "then the vent")
	law.recapture("test")
	ok(law.st().prison.plan == 2 and "code" in cell.step_text()[0], "caught, you are still on it, with a new code to find")
	law.release(false)
	law.set_wanted(0, 4)
	law.imprison()
	ok(law.long_stretch(), "wanted level 4 is a long stretch")
	law.release(false)

func test_shafts():
	_cell()
	law.breakout_started()
	g.scenes.switch(law.SHAFT_MODE, {})
	var sh = g.scenes.mode_node
	sh.build_nav()
	ok(sh.path_to(sh.start_p, sh.hatch).size() > 3, "there is a way through")
	ok(Shafts.FANS.all(func(f): return Shafts.MAZE[int(f[1])][int(f[0])] != "#") and Shafts.STEAM.all(func(f): return Shafts.MAZE[int(f[1])][int(f[0])] != "#"), "every fan and joint is in a duct")
	var f: Dictionary = sh.fans[0]
	f.t = Shafts.FAST_T + 0.1
	sh.player.p = f.p
	sh.player.roll = 0.3
	sh.step_site(0.01)
	ok(sh.fading.is_empty(), "roll over while the blades are slow")
	f.t = 0.2
	sh.step_site(0.01)
	ok(not sh.fading.is_empty(), "or drop")
	var hp: float = sh.player.hp
	for i in range(30):
		sh.step_site(0.05)
	ok(sh.player.p == sh.start_p and sh.player.hp < hp and sh.fading.is_empty(), "back where you came in, and it hurt")
	sh.used(sh.uses[0])
	ok(g.scenes.mode == "surface" and g.scenes.mode_node.contract.get("type") == "icebreak", "kick the grille out: you are on the ice")
	law.release(false)

func _ice():
	_cell()
	law.breakout_started()
	g.scenes.switch(law.SHAFT_MODE, {})
	law.run_outside()
	var room = g.scenes.mode_node
	room.bot = Legs.new()
	return room

func test_ice():
	var room = _ice()
	var job = room.street.job
	ok(room.player_look().torso == "" and not room.fire() and room.hud_guns().is_empty(), "in the jumpsuit, without a gun")
	ok(job.h.nav.length(room.player.p, room.mech.p) < 1200.0, "the crawler can be walked to")
	ok(job.h.nav.length(room.mech.p, room.ramp_p) > 1300.0, "the ship is a real drive away")
	# out of a tower's sight it doesn't shoot
	var e: Dictionary = job.eyes[0]
	room.player.p = Vector2(13.4, 31.6) * 24.0
	job.t = 9.0
	for i in range(80):
		job._watch(e, 0.05)
	ok(not e.on and room.bullets.is_empty(), "behind the tanks the first light loses you")
	room.player.p = e.p + Vector2(90, 60)
	for i in range(100):
		job._watch(e, 0.05)
	ok(room.bullets.size() >= 3, "in the open it fires")
	room.bullets.clear()
	room.player.p = room.mech.p + Vector2(0, 30)
	room.update_near()
	ok(room.near is Dictionary and str(room.near.kind) == "sf_mech", "the crawler is there to take")
	room.interact()
	ok(room.driving(), "you drive")
	job.cars[0].p = room.mech.p + Vector2(80, 0)
	job.cars[0].a = PI
	job.cars[0].sp = 200.0
	job.cars[0].wait = 0.0
	job.stage = "drive"
	for i in range(20):
		job._hunt(job.cars[0], 0.05)
	ok(room.mech.hp < room.mech.HP and room.player.hp > 0.0, "they ram the crawler, not you")
	room.mech.hp = 1.0
	room.hurt_player(20.0, room.player.p + Vector2(50, 0))
	ok(room.mech.wrecked and not room.driving() and not room.dead, "a wrecked crawler leaves you on foot")
	var left: float = law.sentence()
	room.die()
	ok(law.in_prison() and not law.loose() and law.sentence() > left * 1.4 and g.scenes.mode == law.PRISON_MODE, "brought down out there: back in the cell")
	law.release(false)
	room = _ice()
	room.player.p = room.ramp_p
	room.use_ship()
	ok(law.breaking() and g.scenes.mode == "", "aboard, the flight leg starts")
	g.S.player = law.st().prison.brk.to
	law.step(0.1, false)
	ok(not law.in_prison() and law.on_the_run(0), "past the marker you are out, and on the run")

## Somebody who runs for it: how much of them is left at each stage.
func test_ice_bot():
	var won := 0
	var hp := 0.0
	var secs := 0.0
	for n in range(3):
		seed(500 + n)
		var room = _ice()
		ok(not room.blocked(room.player.p, 6.0), "out of the vent onto clear ground")
		var job = room.street.job
		job.h.rng.seed = 90 + n
		var clock := 0.0
		var path: Array = []
		var again := 0.0
		while clock < 120.0 and not room.dead and g.scenes.mode == "surface":
			var to: Vector2 = room.ramp_p if room.driving() or room.mech.wrecked else room.mech.p
			if not room.driving() and not room.mech.wrecked and room.player.p.distance_to(room.mech.p) < 30.0:
				room.mech.board()
			if room.player.p.distance_to(room.ramp_p) < 70.0:
				hp += room.player.hp
				break
			again -= 0.05
			if again <= 0.0:
				again = 0.6
				path = job.h.nav.route(room.player.p, to)
			while path.size() > 1 and room.player.p.distance_to(path[0]) < 34.0:
				path.pop_front()
			room.bot.move_dir = ((path[0] if not path.is_empty() else to) - room.player.p).normalized()
			room._process(0.05)
			clock += 0.05
		secs += clock
		if not room.dead and clock < 120.0:
			won += 1
		print("    ice: %s after %.0f s, crawler %d, you %d" % ["down" if room.dead else "there", clock, int(room.mech.hp), int(room.player.hp)])
		law.release(false)
	ok(secs / 3.0 > 15.0, "it takes a while (%.0f s)" % (secs / 3.0))
	ok(won >= 1, "it can be done without a plan (%d of 3)" % won)

func test_on_the_run():
	_cell()
	law.release(true)
	var si: int = law.wide_systems("concord")[0]
	ok(law.wanted(si) >= law.PRISON_LEVEL and law.max_wanted() >= law.PRISON_LEVEL, "after an escape the Concord wants you everywhere")
	g.S.credits = 1.0e6
	ok(law.pay_lock(si) != "" and not law.pay_record(si), "and no fee settles it")
	for i in range(5):
		law.step(400.0, false)
	ok(law.wanted(si) >= law.PRISON_LEVEL, "nor does time")
	# a sentence served does
	law.imprison()
	ok(law.sentence() >= float(law.SENTENCE[3]), "caught again you serve it")
	law.release(false)
	ok(not law.on_the_run(si) and law.max_wanted() == 0, "and then you are done")
	# dying: only a prison-level warrant, and only where there is law
	law.set_wanted(0, 1)
	g.travel(0)
	ok(g.ground.on_death() == "med", "a small warrant doesn't jail you when you go down")
	law.set_wanted(0, 3)
	ok(g.ground.on_death() == "prison", "a prison-level one does")
	law.release(false)
	law.set_wanted(0, 3)
	for wi in range(g.db.planets.size()):
		if not g.universe.lawful(g.db.system_of(wi)):
			g.S.current = wi
			break
	ok(not g.universe.lawful(law.here()) and g.ground.on_death() == "med", "nobody arrests you in lawless space")
	law.set_wanted(0, 0)

func test_records():
	var app = g.contracts_app
	ok(g.records.entries(app).is_empty(), "no job while you have nothing to hide")
	_cell()
	law.release(true)
	var rows: Array = app.entries().filter(func(e): return str(e.key) == "records")
	ok(rows.size() == 1 and rows[0].accept != null, "on the run, the page has the way in")
	if rows.is_empty():
		return
	rows[0].accept.call()
	var m: Dictionary = g.ground.active()
	ok(str(m.get("sv", "")) == "records" and g.authority.key_of(g.db.system_of(int(m.wi))) == "concord", "a break-in at a Concord records office")
	ok(app.entries().filter(func(e): return str(e.key) == "records").is_empty(), "one at a time")
	g.ground.ensure_mode()
	for way in ["roof", "service", "front"]:
		for sd in [4, 5]:
			m.seed = sd
			g.scenes.enter("afterhours", {"mission": m, "way": way})
			var room = g.scenes.mode_node
			room.build_nav()
			ok(room.rooms.size() == After.PLANS.records.rooms.size() and room.path_to(room.player.p, room.goals[0].p).size() > 0, "the terminal can be reached by the %s way in" % way)
			if way != "front" or sd != 5:
				g.scenes._unmount()
	var room = g.scenes.mode_node
	room._finish(room.goals[0])
	ok(room.objective.done and law.on_the_run(0), "deleted; still inside")
	g.ground.complete()
	ok(not law.on_the_run(0) and law.max_wanted() == 0 and int(law.st().wiped) == 1, "out: nobody has ever heard of you")
	g.scenes._unmount()
	# arrested with the job in hand: it lapses
	_cell()
	law.release(true)
	g.records.take()
	law.imprison()
	ok(g.ground.active().is_empty(), "arrested again, the job is gone")
	law.release(false)
