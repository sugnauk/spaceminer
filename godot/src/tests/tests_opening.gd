extends RefCounted
## The first ship built up a part at a time (progression/first_ship.gd), what
## stays shut until she is finished, and the game opening a step at a time
## (progression/opening.gd). The missions themselves are played through in
## rework.test_guided_start. (dev: tools/test.sh opening)

const Voxel := preload("res://src/art/voxel.gd")
const Routes := preload("res://src/ui/routes.gd")
const FirstJob := preload("res://src/progression/first_job.gd")

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_first_ship_parts, test_first_ship_sales, test_first_ship_safe, test_first_ship_saves, test_opening_pages, test_opening_lessons]

func ok(c: bool, what: String):
	t.ok(c, what)

func test_first_ship_parts():
	var fs = g.first_ship
	var h: Dictionary = g.db.hull(int(g.db.starter))
	ok(fs.complete() and Voxel.stands.is_empty() and h.guns == ["S", "S", "Sm"], "a plain state has the finished ship")
	var top := float(g.ship.st.top)
	var cap := int(g.ship.st.cap)
	ok(FirstJob.JOBS.size() == fs.DONE and fs.PARTS.size() == fs.DONE and (h.stages as Array).size() == fs.DONE, "one job and one step for each part")
	for i in range(fs.DONE):
		ok(ResourceLoader.exists("res://assets/voxel/vx_ship_cruiser_%d.png" % i), "step %d has its model" % i)
	fs.begin()
	ok(not g.ship.can_mine() and g.ship.guns().is_empty() and g.abilities.slots().is_empty(), "handed over, she only flies")
	ok(Voxel.stands.get("vx_ship_cruiser", "") == "vx_ship_cruiser_0", "and looks it")
	ok(g.pilot.missiles_max() == 0 and not g.pilot.fire_missile(), "no racks, no missiles")
	g.explore.ping_cd = 0.0
	ok(g.explore.ping() == -1, "no scanner, no ping")
	fs.fit_next()
	g.explore.ping_cd = 0.0
	ok(fs.has("scan") and g.explore.ping() >= 0, "the scanner lets her ping")
	fs.fit_next()
	ok(g.ship.can_mine() and g.ship.guns().is_empty(), "then she mines, still without guns")
	fs.fit_next()
	ok(g.ship.guns() == ["S", "S"] and g.abilities.slots() == ["swarm_rockets"] and int(g.pilot.st().missiles) == g.pilot.missiles_max() and g.pilot.missiles_max() > 0, "then she has guns and her ability")
	ok(int(g.ship.st.cap) < cap, "a small hold until the holds are on")
	fs.fit_next()
	ok(int(g.ship.st.cap) == cap and float(g.ship.st.top) < top, "then she carries all she can")
	fs.fit_next()
	ok(fs.complete() and is_equal_approx(float(g.ship.st.top), top) and Voxel.stands.is_empty() and fs.fit_next().is_empty(), "the main engine finishes her")
	ok(float(g.db.hull(0).cargo) > float(h.cargo) and float(g.db.hull(0).hp) > float(h.hp), "the Prospector is still a step up")
	fs.set_stage(2)
	g.S.hull_owned.append(0)
	g.S.hull_id = 0
	g.ship.compute()
	ok(fs.has("guns") and not g.ship.guns().is_empty(), "another ship has everything it is meant to have")
	fs.finish()

func test_first_ship_sales():
	var fs = g.first_ship
	g.S.credits = 1e7
	fs.set_stage(4)
	ok(g.hull_lock(0) == fs.sales_lock() and fs.sales_lock().contains("1 part to go"), "every ship says what is missing (%s)" % fs.sales_lock())
	ok(not g.purchases.select_hull(0) and not g.S.hull_owned.has(0) and float(g.S.credits) == 1e7, "none is sold")
	ok(not g.sales_hall_enter(), "the sales hall is shut")
	ok(g.ownership.spare_lock(int(g.db.starter)) == fs.sales_lock() and g.auctions.bid_lock() == fs.sales_lock(), "no spares, no bids")
	fs.fit_next()
	ok(g.hull_lock(0) == "" and g.purchases.select_hull(0) and g.S.hull_owned.has(0), "finished, a ship can be bought")
	var skiff: int = g.purchases._hull_id("skiff")
	ok(g.hull_lock(skiff) != "" and not g.purchases.select_hull(skiff), "the old first ship is no longer handed out")

func test_first_ship_safe():
	var fs = g.first_ship
	g.S.play_time = 1e6
	fs.set_stage(2)
	ok(g.travel_events.lock() == "no guns", "nobody ambushes a ship without guns")
	var o := {"kind": "extract", "tier": 0, "faction": "concord", "org": "kma"}
	ok(not g.jobs.lock_text(o).begins_with("Your Cruiser"), "with the laser on she can take mining work")
	ok(g.jobs.lock_text({"kind": "combat", "rung": 0}).contains("guns"), "but not a fight")
	fs.set_stage(1)
	ok(g.jobs.lock_text(o).contains("mining laser"), "and no mining without the laser")
	fs.set_stage(3)
	ok(g.travel_events.lock() != "no guns" and not g.jobs.lock_text({"kind": "combat", "rung": 0}).begins_with("Your Cruiser"), "with guns on, both are open")
	fs.finish()

func test_first_ship_saves():
	var fs = g.first_ship
	var old: Dictionary = g.S.duplicate(true)
	old.erase("first_ship")
	old.erase("opening")
	old.hull_owned = [0]
	old.hull_id = 0
	g.saver.sanitize(old)
	g.stores.migrate(old, 9)
	ok(int(old.first_ship.stage) == fs.DONE and bool(old.opening.all) and old.hull_owned.has(int(g.db.starter)), "an older save gets the finished Cruiser with everything open")
	fs.set_stage(3)
	var mid: Dictionary = g.S.duplicate(true)
	fs.finish()
	g.S = mid
	g.ship.compute()
	ok(fs.stage() == 3 and g.ship.guns().size() == 2 and Voxel.stands.get("vx_ship_cruiser", "") == "vx_ship_cruiser_3", "a save half-way through comes back half-way")
	g.guided.on_begin(false)
	g.ui.modal.hide()
	g.guided.skip()
	ok(fs.complete() and g.opening.page_lock("fleet") == "", "skipping the tutorial hands over the finished ship and opens everything")

func test_opening_pages():
	var op = g.opening
	var fs = g.first_ship
	for p in Routes.pages():
		ok(op.page_lock(p) == "", "page %s is open in a plain state" % p)
	for gt in op.GATES:
		for p in gt[3]:
			ok(Routes.pages().has(p), "gate %s: %s is a real page" % [gt[0], p])
	op.begin()
	fs.begin()
	ok(op.page_lock("c_all") == "" and op.page_lock("system") == "" and op.page_lock("upgrades") == "" and op.page_lock("inventory") == "", "contracts, the map and your ship are open on the first day")
	ok(op.page_lock("market") != "" and op.page_lock("trade") != "" and not op.app_open("market") and not op.app_open("corp"), "the market and your company are not")
	g.ui.open("trade")
	ok(not g.ui.win.visible or str(g.ui.tab) != "trade", "a shut page doesn't open")
	g.ui.open("c_all")
	ok(str(g.ui.tab) == "c_all" and not g.ui.tab_btns["c_combat"].visible and g.ui.tab_btns["c_active"].visible, "and has no tab")
	for i in range(12):
		g.ui.hub.cycle_page(1)
		ok(op.page_lock(str(g.ui.tab)) == "", "stepping through the tabs only finds open ones (%s)" % str(g.ui.tab))
	g.ui.close()
	fs.set_stage(2)
	ok(op.page_lock("market") == "" and op.page_lock("c_combat") != "", "the laser opens the ore market")
	fs.set_stage(3)
	ok(op.page_lock("c_combat") == "", "the guns open combat")
	fs.finish()
	op.tutorial_over(false)
	ok(op.page_lock("trade") == "" and op.page_lock("c_onfoot") == "" and op.page_lock("crew") != "", "the finished ship opens trade and work on foot")
	g.bus.emit_event("contract", {"id": "ground:1", "kind": "ground", "state": "done", "wi": 0, "illegal": false, "type": "clear", "foe": "husk"})
	ok(op.page_lock("crew") == "" and op.page_lock("factions") != "", "a job on foot opens the crew")
	g.S.contracts.done = int(g.S.contracts.get("done", 0)) + 2
	ok(op.own_jobs() == 3 and op.page_lock("factions") == "" and op.page_lock("fleet") != "", "three jobs open the factions")
	g.S.hull_owned.append(0)
	ok(op.page_lock("fleet") == "" and Routes.pages().all(func(p): return op.page_lock(p) == ""), "a second ship opens the last of it")

func test_opening_lessons():
	var op = g.opening
	for id in op.LESSONS:
		ok(op.lesson(id) != "" and not op.lesson(id).contains("%s"), "lesson %s has its words" % id)
	ok(op.taught("roll"), "a plain state needs no lessons")
	op.begin()
	g.base.choose(0)
	g.first_ship.set_stage(2)
	ok(op.foot_fight().is_empty() and not op.due("roll"), "no lesson about rolling out in space")
	var said: int = g.comms.said.size()
	op.quiet = 0.0
	op.look()
	ok(g.comms.said.size() == said + 1 and (op.st().told as Array).has("ore") and op.quiet > 0.0, "a gate that opened is announced")
	op.look()
	ok(g.comms.said.size() == said + 1, "one thing at a time")
	op.quiet = 0.0
	op.look()
	ok(g.comms.said.size() == said + 1, "and never twice")
