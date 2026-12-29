extends RefCounted
## Your ships on guard (careers/guards.gd), what the old company navy, power
## stations and assay laboratories pay back (core/save.gd refund_company), and
## the invasion by whoever you went to war with (factions/endgame.gd).

const Gen := preload("res://src/onfoot/crew_gen.gd")

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_guard_post, test_guard_fight, test_guard_page, test_batteries, test_company_refund, test_invasion, test_invasion_off]

func ok(c: bool, what: String):
	t.ok(c, what)

func _own(cls: String) -> int:
	for i in range(g.db.data.HULLS.size()):
		if str(g.db.hull(i).cls) == cls and not g.S.hull_owned.has(i) and float(g.db.hull(i).get("price", 0.0)) > 0.0 and not g.laurels.earned_only(i):
			g.S.hull_owned.append(i)
			return i
	return -1

func _hand(key: String) -> Dictionary:
	return g.crew.hire(Gen.roll(key), 0.0)

func test_guard_post():
	var gd = g.guards
	var hull := _own("M")
	var c := _hand("guard:1")
	var home: int = g.base.base_wi()
	ok(gd.stations() == [home] and gd.slots(home) == 2, "guards: your home station has room for two")
	ok(gd.ship_lock(int(g.db.starter)) != "" and gd.ships() == [hull], "guards: not your first ship, only one to spare")
	ok(not gd.post(hull, -1, home), "guards: nobody flies it, nobody goes")
	ok(gd.post(hull, int(c.id), home), "guards: a ship and a pilot take the post")
	var s: Dictionary = gd.ship_of(gd.list()[0])
	ok(str(s.model) == "vx_ship_" + str(g.db.hull(hull).key) and is_equal_approx(g.combat.hp_cap(s), maxf(g.combat.flag_max(hull), 160.0)), "guards: it is your ship, with your ship's hull (%d)" % int(s.hp))
	ok(g.ownership.free_copies(hull) == 0 and not g.crew.ready(c) and not g.crew.at_base().has(c) and g.crew.where(c).begins_with("On guard"), "guards: neither can be in two places")
	ok(gd.ships().is_empty() and gd.pilots().is_empty(), "guards: nor be posted twice")
	g.S.worlds[home].warships.erase(s)
	gd.step(1.1)
	ok(not gd.ship_of(gd.list()[0]).is_empty(), "guards: a post without its ship gets it back")
	gd.recall(int(gd.list()[0].id))
	ok(gd.list().is_empty() and g.ownership.free_copies(hull) == 1 and g.S.worlds[home].warships.is_empty(), "guards: called home, it is yours to fly again")
	gd.post(hull, int(c.id), home)
	g.crew.dismiss(int(c.id))
	gd.step(1.1)
	ok(gd.list().is_empty(), "guards: a pilot who leaves you brings it home")

func test_guard_fight():
	var gd = g.guards
	var hull := _own("M")
	var c := _hand("guard:2")
	var wi: int = g.base.base_wi()
	gd.post(hull, int(c.id), wi)
	var s: Dictionary = gd.ship_of(gd.list()[0])
	var foe: Dictionary = g.combat.spawn(wi, "vharr", "fighter", Vector2(600, 200))
	foe.raid = true
	g.S.player = Vector2(9000, 9000)
	for i in range(200):
		g.combat.step_world(wi, 0.1, false)
	ok(not g.S.worlds[wi].warships.has(foe) and int(s.kills) == 1, "guards: it hunts down a raider")
	s.hp = 10.0
	var cr := float(g.S.credits)
	for i in range(400):
		g.combat.step_world(wi, 0.1, false)
	ok(float(s.hp) > g.combat.hp_cap(s) * 0.9 and float(g.S.credits) == cr, "guards: the station patches it up for nothing")
	g.combat.destroy(wi, s)
	ok(gd.list().is_empty() and g.ownership.claims_of(hull).size() == 1, "guards: shot down, the insurers replace the ship")
	ok(not (c.pod as Dictionary).is_empty() and int(c.pod.wi) == wi and float(c.hurt) > 0.0, "guards: and the pilot is in a pod")
	ok((g.S.worlds[wi].get("wrecks", []) as Array).filter(func(x): return str(x.fac) == "you").is_empty(), "guards: your losses pay nothing")

func test_guard_page():
	var hull := _own("L")
	var c := _hand("guard:3")
	g.ui.open("fleet")
	g.guards.post(hull, int(c.id), g.base.base_wi())
	g.ui.refresh()
	ok(g.ui.body.get_child_count() > 0 and g.guards.list().size() == 1, "guards: the Fleet page draws with a ship on guard")
	g.ui.close()

func test_batteries():
	var gd = g.guards
	var wi: int = g.base.base_wi()
	g.S.credits = 3000.0
	g.S.stock[33] = 4
	g.S.stock[34] = 4
	ok(gd.build_battery(wi) and float(g.S.credits) == 0.0 and int(g.S.stock[33]) == 0 and gd.battery_lock(wi) != "", "batteries: bought with credits and parts")
	gd.step(gd.BUILD_T + 1.0)
	ok(gd.batteries(wi) == 1 and gd.building(wi) == 0, "batteries: it stands by the station when built")
	var foe: Dictionary = g.combat.spawn(wi, "vharr", "fighter", g.combat.turret_spot(wi).normalized() * 330.0)
	foe.scripted = true
	var gun: Dictionary = g.S.worlds[wi].warships[0]
	foe.p = gun.p + Vector2(60, 0)
	foe.cool = 0.0
	for i in range(100):
		g.combat.step_world(wi, 0.1, false)
	ok(not g.S.worlds[wi].warships.has(foe) and g.S.worlds[wi].warships.has(gun), "batteries: it shoots down what comes near")
	g.S.credits = 3000.0
	g.S.stock[33] = 4
	g.S.stock[34] = 4
	g.S.worlds[wi].structures.append({"key": "shipyard", "p": Vector2(-260, -120), "recipe": "auto", "prog": 0.0, "busy": "", "status": "idle", "built": 0.0})
	g.combat.destroy(wi, gun)
	ok(gd.batteries(wi) == 0 and gd.building(wi) == 1, "batteries: a lost one is built again where a shipyard stands")

func test_company_refund():
	var s: Dictionary = g.S
	s.credits = 100.0
	for i in range(g.db.res_count):
		s.stock[i] = 0
	var w: Dictionary = s.worlds[0]
	w.war_order = "escort"
	for k in ["power", "power", "lab", "factory"]:
		w.structures.append({"key": k, "p": Vector2.ZERO, "recipe": "auto", "prog": 0.0, "busy": "", "status": "idle", "built": 0.0})
	s.upgrades["fleetPower"] = 2
	g.combat.spawn(0, "you", "gunship", Vector2.ZERO)
	var car: Dictionary = g.combat.spawn(0, "you", "carrier", Vector2.ZERO)
	g.combat.spawn(0, "you", "fighter", Vector2.ZERO).from = int(car.id)
	var gun: Dictionary = g.combat.spawn(0, "you", "pdturret", Vector2.ZERO)
	var bay: Dictionary = g.combat.spawn(0, "you", "fighter", Vector2.ZERO)
	bay.from = "bay"
	var foe: Dictionary = g.combat.spawn(0, "rust", "fighter", Vector2.ZERO)
	s.navy.queue = [{"cls": "destroyer", "wi": 0, "prog": 0.4, "fleet": 0}, {"cls": "pdturret", "wi": 0, "prog": 0.5, "fleet": 0}]
	s.navy.fleets = [{"name": "Warships"}]
	w.wrecks = [{"p": Vector2.ZERO, "fac": "you", "cls": "frigate", "t": 0.0}]
	g.goals.state().goal = "ship:gunship:0"
	g.saver.refund_company(s)
	var want: float = 100.0 + 2 * 1500.0 + 2000.0 + g.price(500, 1.7, 0) + g.price(500, 1.7, 1) + 4000.0 + 110000.0 + 18000.0 + 6000.0
	ok(is_equal_approx(float(s.credits), want), "refund: ships, buildings and routing all pay back (%s of %s)" % [g.fmt(float(s.credits)), g.fmt(want)])
	ok(int(s.stock[33]) == 4 and int(s.stock[34]) == 6 and int(s.stock[43]) == 22, "refund: and the parts")
	ok(w.warships == [gun, bay, foe] and g.guards.building(0) == 1 and w.structures.map(func(b): return str(b.key)) == ["factory"] and w.wrecks.is_empty(), "refund: the ones that fly with you stay, and everybody else's")
	ok(not s.navy.has("queue") and int(s.navy.next) > 1 and not s.upgrades.has("fleetPower") and not w.has("war_order") and str(g.goals.state().goal) == "", "refund: nothing of the navy is left")
	ok(str(s.get("company_refund", "")).contains(g.fmt(want - 100.0)), "refund: the player is told")
	g.saver.refund_company(s)
	ok(is_equal_approx(float(s.credits), want), "refund: once only")
	s.erase("company_refund")

func test_invasion():
	var eg = g.endgame
	eg.step_arc(1.0)
	ok(eg.state().arc.is_empty(), "invasion: nobody comes while you are at war with nobody")
	g.war.declare("concord")
	eg.step_arc(1.0)
	var a: Dictionary = eg.state().arc
	ok(str(a.get("foe", "")) == "concord" and int(a.wave) == 0, "invasion: the side you chose to fight is coming")
	eg.step_arc(eg.ARC_FIRST + 1.0)
	var e: Dictionary = g.gevents.event_at(int(a.wi))
	ok(a.get("live", false) and str(e.att) == "concord" and str(e.def) == "vharr", "invasion: their enemies hold the line")
	for wave in range(eg.ARC_WAVES):
		var ev: Dictionary = g.gevents.get_event(int(a.ev))
		ev.bt = {"over": "vharr", "live": false}
		g.gevents.close(ev, "vharr")
		eg.step_arc(1.0)
		if not eg.won("concord"):
			eg.step_arc(200.0)
	ok(eg.won("concord") and eg.state().arc.is_empty() and int(g.S.stats.get("arc_won", 0)) == 1, "invasion: three waves beaten break it")
	eg.step_arc(1000.0)
	ok(eg.state().arc.is_empty(), "invasion: for good")
	ok(not g.combat.threat(0).has("vharr"), "invasion: the Vharr on your side don't raid you from deep space")

func test_invasion_off():
	var eg = g.endgame
	g.S.endgame = {"arc": {"wave": 1, "t": 50.0, "wi": 0, "live": false}, "relics": {}, "tick": 0.0}
	eg.step_arc(1.0)
	ok(eg.state().arc.is_empty(), "invasion: an old Vharr offensive is called off when you aren't at war with them")
	g.S.endgame = {"arc": {"wave": 3, "t": 0.0, "wi": 0, "done": true}, "relics": {}, "tick": 0.0}
	ok(eg.won("vharr") and eg.state().arc.is_empty(), "invasion: one you broke before stays broken")
	g.war.declare("rust")
	eg.step_arc(1.0)
	eg.step_arc(eg.ARC_FIRST + 1.0)
	var e: Dictionary = g.gevents.event_at(0)
	ok(e.has("arc") and str(e.att) == "rust", "invasion: the Clans strike")
	g.S.credits = 1e6
	g.war.truce()
	eg.step_arc(1.0)
	ok(eg.state().arc.is_empty() and e.get("done", false), "invasion: a truce sends them home")
