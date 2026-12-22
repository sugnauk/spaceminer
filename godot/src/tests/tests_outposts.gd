extends RefCounted
## v0.83 planet outposts (src/planets/outposts.gd), run as part of the
## headless suite in tests.gd (dev: -- --smoke --outposts-only).

const Gen := preload("res://src/planets/surface_gen.gd")
const Outposts := preload("res://src/planets/outposts.gd")

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_claim, test_planner, test_drills, test_lift, test_raids, test_full_raid, test_lab, test_presence, test_claim_map, test_claim_landing, test_claim_save, test_claim_ui]

func ok(c: bool, what: String):
	t.ok(c, what)

## A landable world that isn't a capital or gas giant, in a system of this
## security ("" any).
func world(sec := "") -> int:
	for si in range(g.db.systems.size()):
		if sec != "" and g.universe.security(si) != sec:
			continue
		var sy: Dictionary = g.db.systems[si]
		for wi in range(int(sy.first), int(sy.first) + int(sy.count)):
			if wi != g.db.capital_planet(si) and str(g.db.planets[wi].type) != "gas":
				return wi
	return -1

func open_all():
	for si in range(g.db.systems.size()):
		g.progress.open_system(si)
	g.S.unlocked = g.db.planets.size()

func claimed(sec := "") -> int:
	open_all()
	var wi := world(sec)
	g.S.credits = 2000000.0
	g.outposts.claim(wi)
	return wi

func gas() -> int:
	for wi in range(g.db.planets.size()):
		if str(g.db.planets[wi].type) == "gas":
			return wi
	return -1

func test_claim():
	open_all()
	var op = g.outposts
	var wi := world()
	g.S.credits = 0.0
	ok(op.claim_lock(wi).begins_with("Needs"), "a claim costs credits")
	ok(op.claim_lock(gas()) != "", "no claims on gas giants")
	g.S.credits = 1000000.0
	var c0: float = op.claim_cost(wi)
	ok(c0 >= 20000.0, "a claim costs at least 20,000 CR (%s)" % g.fmt(c0))
	ok(op.claim(wi), "buy a land claim")
	ok(is_equal_approx(float(g.S.credits), 1000000.0 - c0), "the claim is paid for")
	ok(not op.claim(wi), "one claim per planet")
	ok(op.cells_of(wi, "terminal").size() == 1, "a claim comes with its terminal")
	ok(op.claim_cost(wi) > c0 * 1.3, "each further claim costs more")
	var s: Dictionary = g.sites.site(op.site_key(wi))
	ok(not s.is_empty() and str(s.kind) == "claim", "the claim is a landing site on its planet")
	ok(g.sites.planet_of(s) == wi, "the claim site is reached from its planet")
	ok(op.seams(wi).size() == Outposts.SEAMS, "the plot has %d ore seams" % Outposts.SEAMS)
	ok(op.seams(wi) == op.seams(wi), "seams stay put")

func test_planner():
	var op = g.outposts
	var wi := claimed()
	var ta: Vector2i = Outposts.TERMINAL_AT
	ok(op.place_lock(wi, "silo", ta.x, ta.y) == "That space is taken", "you can't build on the terminal")
	ok(op.place_lock(wi, "pad_l", Outposts.GW - 2, 0) == "Keep it on the plot", "modules stay on the plot")
	var sm: Dictionary = op.seams(wi)[0]
	ok(op.place_lock(wi, "silo", int(sm.x), int(sm.y)).contains("seams"), "only drills go on seams")
	var off := Vector2i(-1, -1)
	for y in range(Outposts.GH):
		for x in range(Outposts.GW):
			if off.x < 0 and op.seam_at(wi, x, y).is_empty() and op.occupancy(wi).get(Vector2i(x, y), -1) < 0:
				off = Vector2i(x, y)
	ok(op.place_lock(wi, "drill", off.x, off.y) == "Drills go on an ore seam", "drills need a seam")
	# the terminal's 4 power runs two drills; a third needs solar
	ok(op.place(wi, "drill", int(sm.x), int(sm.y)) >= 0, "build a drill on a seam")
	var sm2: Dictionary = op.seams(wi)[1]
	ok(op.place(wi, "drill", int(sm2.x), int(sm2.y)) >= 0, "and a second")
	var sm3: Dictionary = op.seams(wi)[2]
	ok(op.place_lock(wi, "drill", int(sm3.x), int(sm3.y)).contains("power"), "a third drill needs more power")
	var sp: Array = op.free_spots(wi, "solar")
	ok(not sp.is_empty() and op.place(wi, "solar", sp[0].x, sp[0].y) >= 0, "build a solar array")
	ok(op.place(wi, "drill", int(sm3.x), int(sm3.y)) >= 0, "now the third drill fits")
	ok(op.utilities_ok(op.utilities(wi)), "the outpost has the power it needs")
	var sol: int = int(op.cells_of(wi, "solar")[0].id)
	ok(op.remove_lock(wi, sol) != "", "you can't sell the solar the drills run on")
	ok(op.remove_lock(wi, int(op.cells_of(wi, "terminal")[0].id)) != "", "the terminal stays")
	var c0 := float(g.S.credits)
	var d0: int = int(op.cells_of(wi, "drill")[2].id)
	ok(op.remove(wi, d0) and is_equal_approx(float(g.S.credits) - c0, 12000.0 * Outposts.SELL_BACK), "sell a drill back for half")
	# the geothermal tap is for hot worlds only
	if not op.ptype(wi) in ["volcanic", "magnetic"]:
		ok(op.place_lock(wi, "geo", sp[1].x, sp[1].y).begins_with("Only on"), "geothermal taps need a volcanic or magnetic world")
	# a hab needs life support where the air is bad
	ok(op.module_life(wi, "hab") == (0 if op.ptype(wi) in Outposts.GOOD_AIR else -2), "habs need life support only where the air is bad")
	ok(op.cells_of(wi, "uplink").is_empty() and op.place_lock(wi, "uplink", 0, 0) != "Up to 1 per outpost", "one uplink allowed")

func test_drills():
	var op = g.outposts
	var wi := claimed()
	var sm: Dictionary = op.seams(wi)[0]
	op.place(wi, "drill", int(sm.x), int(sm.y))
	ok(op.silo_units(wi) == 0, "the silo starts empty")
	op.step(600.0, false)
	var n: int = op.silo_units(wi)
	ok(n > 0, "a drill fills the silo while you're away (%d units in 10 min)" % n)
	ok(int(op.silo(wi).get(str(sm.res), 0)) == n, "with its seam's ore")
	# value check: a drill makes about a twelfth of your active pay
	var value := float(n) * float(g.db.res(int(sm.res)).value)
	var pay: float = g.pay.rate(g.pay.rank()) * 10.0
	ok(value > pay * 0.05 and value < pay * 0.12, "a drill earns about a twelfth of your pay rate (%s vs %s)" % [g.fmt(value), g.fmt(pay)])
	op.step(100000.0, false)
	ok(op.silo_units(wi) == op.silo_cap(wi), "the silo fills to its cap (%d)" % op.silo_cap(wi))
	var sp: Array = op.free_spots(wi, "silo")
	op.place(wi, "silo", sp[0].x, sp[0].y)
	ok(op.silo_cap(wi) == Outposts.TERMINAL_CAP + Outposts.SILO_CAP, "a silo adds room")
	# no power, no drilling
	var before: int = op.silo_units(wi)
	for c in op.cells(wi):
		if str(c.key) == "terminal":
			c.on = false
	ok(not op.powered(wi), "with the terminal down there's no power")
	op.step(600.0, false)
	ok(op.silo_units(wi) == before, "without power the drills stop")
	for c in op.cells(wi):
		c.on = true
	# load it into the hold
	g.S.cargo.fill(0)
	var moved: int = op.load_hold(wi)
	ok(moved > 0 and g.total(g.S.cargo) == moved, "load the silo into your hold (%d)" % moved)
	# the ground refinery runs a refinery recipe on silo ore
	var rec: Array = op.recipes_here(wi)
	if not rec.is_empty():
		var r: Dictionary = rec[0]
		op.silo(wi).clear()
		for i in r.inp:
			op.silo(wi)[str(i)] = int(r.inp[i]) * 3
		ok(op.refine_once(wi), "the ground refinery runs %s" % str(r.key))
		var out_k := str(r.out.keys()[0])
		ok(int(op.silo(wi).get(out_k, 0)) == int(r.out[r.out.keys()[0]]), "and puts the product in the silo")

func test_lift():
	var op = g.outposts
	var wi := claimed()
	ok(not op.lifted(wi), "without a station or uplink the silo waits for you")
	op.silo(wi)["1"] = 50
	ok(op.lift(wi) == 0 and op.silo_units(wi) == 50, "nothing goes up by itself")
	var sp: Array = op.free_spots(wi, "uplink")
	ok(op.place(wi, "uplink", sp[0].x, sp[0].y) >= 0, "build a comms uplink")
	g.cbay.st().base = {}
	var s0: int = int(g.S.stock[1])
	var sold0 := float(g.S.market.sold[1])
	var n: int = op.lift(wi)
	ok(n == int(floor(50 * Outposts.UPLINK_KEEP)), "the uplink sends 85%% up (%d)" % n)
	var bay: int = int(g.cbay.items("base").get("ore:1", 0))
	ok(op.silo_units(wi) == 0 and int(g.S.stock[1]) - s0 + bay == n, "into corporation stock and the base's cargo bay")
	ok(is_equal_approx(float(g.S.market.sold[1]), sold0), "the lift sells nothing (stage 8)")
	# contraband never goes up
	op.silo(wi)["illicit:starsalt"] = 5
	op.lift(wi)
	ok(int(op.silo(wi).get("illicit:starsalt", 0)) == 5, "contraband stays in the silo")
	op.silo(wi).clear()
	g.cbay.st().base = {}
	# your station above takes it all
	g.colonies.colony(wi).stage = 1
	op.silo(wi)["1"] = 40
	ok(op.has_station(wi) and op.lift(wi) == 40, "your station above takes the whole silo")
	g.colonies.colony(wi).stage = 0

func test_raids():
	var op = g.outposts
	var core := world("core")
	var wi := claimed("outer")
	ok(wi >= 0, "an Outer Rim world for raids")
	if wi < 0:
		return
	if core >= 0:
		g.S.credits = 2000000.0
		op.claim(core)
		ok(float(op.claim_of(core).raid_t) < 0.0, "raiders leave Core outposts alone")
	ok(float(op.claim_of(wi).raid_t) > 0.0, "Outer Rim outposts get raided")
	ok(op.raiders_for(wi) >= 4, "a raid brings at least four raiders")
	# you're there: a window to land
	g.S.current = wi
	op.start_raid(wi)
	ok(op.raid_active(wi), "a raid at your planet waits for you to land")
	ok(int(g.sites.site(op.site_key(wi)).raiders) > 0, "the claim site has raiders on it")
	op.step(Outposts.RAID_WINDOW + 1.0)
	ok(not op.raid_active(wi), "don't land in time and the turrets settle it")
	# a lost raid: a share of the silo taken and a module knocked offline
	var sm: Dictionary = op.seams(wi)[0]
	op.place(wi, "drill", int(sm.x), int(sm.y))
	op.silo(wi)["1"] = 100
	op.claim_of(wi).raid = {"t": 10.0, "foe": "rust", "n": 4}
	ok(not op.settle(wi, 0.99), "with no turrets the raiders usually win")
	ok(op.silo_units(wi) == 60, "they take 40% of the silo")
	ok(op.offline_cells(wi).size() == 1 and str(op.offline_cells(wi)[0].key) == "drill", "and knock a module offline")
	var id: int = int(op.offline_cells(wi)[0].id)
	var cost: float = op.repair_cost(wi, id)
	var c0 := float(g.S.credits)
	ok(op.repair(wi, id) and is_equal_approx(c0 - float(g.S.credits), cost), "repair it for a quarter of its price")
	# turrets
	var sp: Array = op.free_spots(wi, "solar")
	op.place(wi, "solar", sp[0].x, sp[0].y)
	sp = op.free_spots(wi, "turret")
	op.place(wi, "turret", sp[0].x, sp[0].y)
	ok(op.win_chance(wi) > Outposts.BASE_WIN, "turrets make raids likelier to fail")
	op.claim_of(wi).raid = {"t": 10.0, "foe": "rust", "n": 5}
	ok(op.settle(wi, 0.0), "the turrets can hold")
	op.claim_of(wi).raid = {"t": 10.0, "foe": "rust", "n": 5}
	op.rev += 1
	ok(int(g.sites.site(op.site_key(wi)).raiders) == 4, "each turret takes a raider out before you land")
	c0 = float(g.S.credits)
	op.repelled(wi)
	ok(not op.raid_active(wi) and float(g.S.credits) > c0, "fight them off yourself and it pays")
	# away: the turrets settle at once
	g.S.current = core if core >= 0 else 0
	op.start_raid(wi)
	ok(not op.raid_active(wi), "a raid while you're away is settled by the turrets")

## Stage 8: a silo left full too long draws raiders, even in lawful space.
func test_full_raid():
	var op = g.outposts
	open_all()
	var wi := world("core")
	if wi < 0:
		wi = world()
	g.S.credits = 2000000.0
	if not op.has_claim(wi):
		op.claim(wi)
	ok(float(op.claim_of(wi).get("raid_t", -1.0)) < 0.0 or g.universe.security_of_planet(wi) != "core", "no timed raids here")
	op.silo(wi)["1"] = op.silo_cap(wi)
	ok(op.full_left(wi) >= 0.0, "a full silo starts the clock")
	g.S.current = wi + 1 if wi + 1 < g.db.planets.size() else 0
	op.step(Outposts.FULL_RAID * 0.5)
	ok(not op.raid_active(wi) and op.full_left(wi) > 0.0, "raiders don't come at once")
	var lost0 := int(op.st().raids_lost) + int(op.st().raids_won)
	op.step(Outposts.FULL_RAID * 0.5 + 1.0)
	ok(int(op.st().raids_lost) + int(op.st().raids_won) == lost0 + 1, "left full too long, raiders hit it")
	# collected in time: no raid
	op.silo(wi).clear()
	op.silo(wi)["1"] = op.silo_cap(wi)
	op.step(Outposts.FULL_RAID * 0.5)
	op.silo(wi)["1"] = 10
	op.step(Outposts.FULL_RAID)
	ok(int(op.st().raids_lost) + int(op.st().raids_won) == lost0 + 1 and op.full_left(wi) < 0.0, "collect it and they leave it alone")
	# contraband brings them twice as fast
	op.silo(wi)["1"] = op.silo_cap(wi) - 4
	op.silo(wi)["illicit:starsalt"] = 4
	ok(is_equal_approx(op.full_limit(wi), Outposts.FULL_RAID * 0.5), "contraband in the silo halves the wait")
	op.silo(wi).clear()

## Stage 8: the criminal career's drug lab cooks contraband into the silo.
func test_lab():
	var op = g.outposts
	var wi := claimed("outer")
	if wi < 0:
		return
	g.smuggling.st().trust = {}
	ok(op.lab_lock(wi).begins_with("Needs a smuggler"), "a lab needs a smuggler contact's trust")
	var ck: String = str(g.smuggling.contacts().keys()[0])
	g.smuggling.st().trust[ck] = Outposts.LAB_TRUST
	ok(op.lab_lock(wi) == "", "with it, a lab can go up out here")
	var core := world("core")
	if core >= 0:
		ok(op.lab_lock(core) != "", "but not in well-policed space")
	var sp: Array = op.free_spots(wi, "solar")
	op.place(wi, "solar", sp[0].x, sp[0].y)
	sp = op.free_spots(wi, "solar")
	op.place(wi, "solar", sp[0].x, sp[0].y)
	sp = op.free_spots(wi, "lab")
	ok(not sp.is_empty() and op.place(wi, "lab", sp[0].x, sp[0].y) >= 0, "build a drug lab")
	op.silo(wi).clear()
	var key: String = "illicit:" + op.lab_product(wi)
	op.step(3.0 / op.lab_rate(wi), false)
	ok(int(op.silo(wi).get(key, 0)) >= 2, "it cooks %s into the silo (%d)" % [op.lab_product(wi), int(op.silo(wi).get(key, 0))])
	ok(op.silo_text(wi).contains(str(g.contraband.GOODS[op.lab_product(wi)].name)), "the silo names it")
	var h0: int = g.contraband.total()
	var n: int = op.load_hold(wi)
	ok(n > 0 and g.contraband.total() == h0 + n, "collect it into the smuggler's hold")
	g.contraband.st().hold = {}
	g.contraband.st().hidden = {}
	g.contraband.st().ghost = {}
	g.smuggling.st().trust = {}

## Economy stage 4: your base, outposts and drones count in the galaxy sim.
func test_presence():
	var pr = g.presence
	var bsi: int = g.home.base_si()
	ok(bool(pr.of(bsi).base) and pr.score(bsi) >= pr.W_BASE, "your base is a presence in its system")
	var wi := claimed("outer")
	if wi < 0:
		return
	var si: int = g.db.system_of(wi)
	ok(int(pr.of(si).outposts) >= 1, "an outpost counts where it stands")
	ok(pr.text(si) != "", "the map panel says what you have there")
	var f: String = g.galaxy.owner(si)
	if f != "" and not g.reputation.hostile(f):
		ok(pr.supply_bonus(si) > 0.0 and pr.dues(si) > 0.0, "it supplies and pays the system's holder (%s)" % f)
		var inc_with: float = g.gsim.income(si)
		ok(inc_with >= pr.dues(si), "its dues add to the holder's income")
	var empty := -1
	for s2 in range(g.db.systems.size()):
		if pr.score(s2) <= 0.0:
			empty = s2
			break
	if empty >= 0:
		ok(pr.supply_bonus(empty) == 0.0 and pr.dues(empty) == 0.0 and pr.text(empty) == "", "no presence, no effect")

func test_claim_map():
	var op = g.outposts
	var wi := claimed()
	var sm: Dictionary = op.seams(wi)[0]
	op.place(wi, "drill", int(sm.x), int(sm.y))
	var sp: Array = op.free_spots(wi, "pad_m")
	ok(not sp.is_empty() and op.place(wi, "pad_m", sp[0].x, sp[0].y) >= 0, "build a landing pad")
	sp = op.free_spots(wi, "silo")
	op.place(wi, "silo", sp[0].x, sp[0].y)
	var s: Dictionary = g.sites.site(op.site_key(wi))
	ok(int(s.pads) == 2, "the claim has the bare ground and your pad")
	var m: Dictionary = Gen.generate(s)
	ok((m.pads as Array).size() == int(s.pads), "the map has a pad for each")
	ok((m.kiosks as Array).any(func(k): return str(k.kind) == "sf_claim"), "the claim terminal stands on the plot")
	ok((m.kiosks as Array).any(func(k): return str(k.kind) == "sf_silo"), "and the silo")
	ok((m.kiosks as Array).any(func(k): return str(k.kind) == "sf_fuel"), "the pad has a fuel pump")
	ok((m.ore as Array).size() == Outposts.SEAMS - 1, "undrilled seams are ore you can hand-mine")
	ok((m.props as Array).any(func(p): return str(p[0]) == "vx_hs_drill"), "the drill stands on its seam")
	ok((m.foes as Array).is_empty(), "no raiders without a raid")
	var dr: Dictionary = (m.props as Array).filter(func(p): return str(p[0]) == "vx_hs_drill").map(func(p): return {"p": p[1]})[0]
	ok(m.surf[Gen.idx(Gen.tile_of(dr.p).x, Gen.tile_of(dr.p).y)] == Gen.SURF_DAIS, "on a raised footing")
	var reach: PackedByteArray = Gen.reach(m, Gen.tile_of(m.pads[0].c))
	var term: Dictionary = (m.kiosks as Array).filter(func(k): return str(k.kind) == "sf_claim")[0]
	var tt: Vector2i = Gen.tile_of(term.p)
	ok(reach[tt.y * Gen.W + tt.x] != 0, "you can walk from the landing patch to the terminal")
	for k in ["vx_hs_terminal", "vx_hs_drill", "vx_hs_silo", "vx_hs_refinery", "vx_hs_geo", "vx_hs_lifesup", "vx_hs_garage", "vx_hs_turret", "vx_hs_uplink"]:
		ok(ResourceLoader.exists("res://assets/voxel/%s.png" % k), "outpost model %s exists" % k)

func test_claim_landing():
	var op = g.outposts
	var wi := claimed()
	g.S.current = wi
	var key: String = op.site_key(wi)
	var s: Dictionary = g.sites.site(key)
	ok(g.landing.fee(s) == 0.0, "no landing fee on your own claim")
	ok(g.landing.assign_pad(key) == 1, "with no pads you land on the bare ground")
	var sp: Array = op.free_spots(wi, "pad_m")
	op.place(wi, "pad_m", sp[0].x, sp[0].y)
	ok(g.landing.assign_pad(key) == 2, "with a pad you land on it")
	g.landing.choose(key)
	var sc = g.sites.scene()
	ok(sc != null and sc.claim_wi == wi, "land on your claim")
	if sc != null:
		var silo: Array = sc.kiosks.filter(func(k): return str(k.kind) == "sf_claim")
		ok(not silo.is_empty(), "walk up to the claim terminal")
		g.S.cargo.fill(0)
		op.silo(wi)["1"] = 20
		var k2 := {"kind": "sf_silo", "p": Vector2.ZERO}
		sc.use_kiosk(k2)
		ok(int(g.S.cargo[1]) == 20 and op.silo_units(wi) == 0, "load the silo at the silo")
		sc.leave()
	if g.scenes.in_mode():
		g.scenes.exit()
	g.landing.st().site = ""
	# a raid when you land: the raiders are on the plot and the fight is on
	g.S.credits = 2000000.0
	var wo := claimed("outer")
	if wo < 0:
		return
	g.S.current = wo
	op.start_raid(wo)
	g.landing.choose(op.site_key(wo))
	var sc2 = g.sites.scene()
	ok(sc2 != null and sc2.raid_on and sc2.alive() > 0, "land in a raid and the raiders are there")
	if sc2 != null:
		for e in sc2.enemies:
			e.dead = true
		sc2.check_objective()
		ok(not op.raid_active(wo), "clear them and the raid is beaten")
		sc2.leave()
	if g.scenes.in_mode():
		g.scenes.exit()
	g.landing.st().site = ""

func test_claim_save():
	var op = g.outposts
	var wi := claimed()
	var sm: Dictionary = op.seams(wi)[0]
	op.place(wi, "drill", int(sm.x), int(sm.y))
	op.silo(wi)["1"] = 33
	var path := "user://test_outposts.save"
	ok(g.saver.save(path), "save with an outpost")
	g.S = g.new_state(true)
	ok(not op.has_claim(wi), "a new game has no claims")
	ok(g.saver.load_game(path), "load it back")
	ok(op.has_claim(wi) and op.cells_of(wi, "drill").size() == 1 and op.silo_units(wi) == 33, "the outpost survives a save")
	ok(not g.sites.site(op.site_key(wi)).is_empty(), "and its landing site comes back")

func test_claim_ui():
	var wi := claimed()
	g.S.current = wi
	g.ui.open("outposts")
	ok(g.ui.tab == "outposts", "Corp > Outposts opens")
	g.ui.close()
	ok(g.ui.hub.target("land_claim") == "outposts", "claims route to the Outposts page")
