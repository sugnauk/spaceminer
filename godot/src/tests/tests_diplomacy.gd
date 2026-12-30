extends RefCounted
## Stage 4 checks (diplomacy, foreign ship parts), run as part
## of the headless suite in tests.gd. Each suite starts from a fresh state.

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_ftech, test_ftech_salvage, test_ftech_refund, test_treaties, test_truce, test_no_land, test_route_refund, test_diplo_save, test_diplo_perf]

func ok(c: bool, what: String):
	t.ok(c, what)

## A charted planet in a given system, with its ring generated.
func chart(si: int, n := 0) -> int:
	var wi := int(g.db.systems[si].first) + n
	g.S.unlocked = maxi(int(g.S.unlocked), wi + 1)
	g.progress.open_system(si)
	g.rocks.ensure(wi)
	return wi

func first_sector(wi: int, fac: String) -> int:
	var secs: Array = g.claims.sectors(wi)
	for k in range(secs.size()):
		if str(secs[k].owner) == fac:
			return k
	return -1

# ------------------------------------------------------------ foreign tech

func test_ftech():
	var ft = g.ftech
	var cr = g.crafting
	var hid := int(g.S.hull_id)
	g.S.stock.fill(0)
	ok(ft.DEFS.size() == 6 and ["vharr", "rust", "concord"].all(func(f): return ft.of_faction(f).size() == 2), "six foreign parts, two from each faction")
	for b in ft.bps():
		for r in b.mats:
			ok(int(r) >= 0, "%s: a material the game has" % b.key)
	# building one
	ok(cr.lock("concord_shield", "station") != "" and cr.lock("concord_shield", "workshop").contains("relic shards"), "only your own bench builds it, from their goods")
	ft.add_goods("concord", 10)
	ok(cr.lock("concord_shield", "workshop").begins_with("Short of"), "and it takes materials too")
	for r in cr.bp("concord_shield").mats:
		g.S.stock[int(r)] = int(cr.bp("concord_shield").mats[r])
	var sh0: float = g.pilot.shield_max()
	ok(cr.craft("concord_shield", "workshop") and ft.goods_of("concord") == 0 and int(g.S.stock[40]) == 0, "building it uses both")
	cr.step(1000.0)
	ok(ft.on(hid) == "concord_shield" and ft.loose("concord_shield") == 0 and cr.used_slots(hid) == 1, "it goes on the ship you fly and takes a mod slot")
	ok(is_equal_approx(g.pilot.shield_max() / sh0, 1.25), "25% more shield")
	# one to a ship, and it comes off whole
	ft.add_part("concord_focus")
	ok(ft.fit("concord_focus", hid) and ft.loose("concord_shield") == 1 and cr.used_slots(hid) == 1, "another part takes its place, and the first is yours to keep")
	ok(is_equal_approx(g.pilot.shield_max(), sh0) and ft.reach_k() == 1.2, "its effect goes with it: the guns reach further instead")
	ft.take_off(hid)
	ok(ft.on(hid) == "" and ft.loose("concord_focus") == 1 and ft.reach_k() == 1.0, "taken off")
	cr.st().fitted[str(hid)] = {"speed": 1, "turn": 1, "hull": 1, "regen": 1}
	ok(ft.fit_lock("concord_focus", hid).contains("slots are full"), "no free slot, no part")
	cr.st().fitted[str(hid)] = {}
	# guns
	ft.add_part("vharr_lance")
	ft.fit("vharr_lance", hid)
	ok(ft.gun_k("laser") == 1.15 and ft.gun_k("cannon") == 1.0, "lances help energy guns only")
	ft.add_part("rust_jury")
	ft.fit("rust_jury", hid)
	ok(ft.gun_k("laser") == 1.0 and ft.gun_k("cannon") == 1.15, "flingers help ballistic guns only")
	# living armour, in a fight
	ft.add_part("vharr_regen")
	ft.fit("vharr_regen", hid)
	g.S.flag_hp = g.combat.flag_max() * 0.5
	g.S.flag_calm = 0.0
	g.combat.step_player(int(g.S.current), 2.0, false)
	ok(absf(g.combat.flag_hp() / g.combat.flag_max() - 0.51) < 0.001, "living armour heals 1% in two seconds, even in a fight")
	# your ships on guard have theirs too
	var s: Dictionary = g.combat.spawn(0, "you", "corvette", Vector2.ZERO)
	var cap: float = g.combat.sh_cap(s)
	s.own = hid
	ft.fit("concord_shield", hid)
	ok(is_equal_approx(g.combat.sh_cap(s) / cap, 1.25), "a ship of yours on guard has its part")
	g.purchases.refit.strip(hid)
	ok(ft.on(hid) == "", "a lost ship takes its part with it")

func test_ftech_salvage():
	var ft = g.ftech
	var hid := int(g.S.hull_id)
	var pay := []
	for i in range(2):
		g.S.worlds[0].wrecks = [{"p": Vector2.ZERO, "fac": "rust", "cls": "corvette", "t": 0.0}]
		var c0 := float(g.S.credits)
		g.combat.salvage(0, g.S.worlds[0].wrecks[0])
		pay.append(float(g.S.credits) - c0)
		ft.add_part("rust_salvage")
		ft.fit("rust_salvage", hid)
	ok(ft.goods_of("rust") == 2, "their wrecks give their goods")
	ok(absf(pay[1] / pay[0] - 1.5) < 0.01, "scavenger rigs: half as much again (%.2f)" % (pay[1] / pay[0]))

## Foreign technology from before it was ship parts.
func test_ftech_refund():
	var s: Dictionary = g.S
	s.credits = 100.0
	s.fgoods = {"vharr": 1, "rust": 0, "concord": 0}
	s.ftech = {"owned": {"vharr_lance": true, "rust_salvage": true, "rust_scrap": true, "concord_relic": true, "vharr_spawn": true}, "active": {"vharr_lance": true},
		"src": {"vharr_lance": "salvaged", "rust_salvage": "bought", "rust_scrap": "bought", "concord_relic": "reversed", "vharr_spawn": "salvaged"}, "frag": {"vharr_swarm": 3}}
	g.saver.refund_tech(s)
	ok(g.ftech.loose("vharr_lance") == 1 and g.ftech.loose("rust_salvage") == 1 and g.ftech.st().parts.size() == 2, "the ones that stayed are finished parts")
	ok(is_equal_approx(float(s.credits), 100.0 + 7500.0 + 8000.0), "the ones that went pay back their credits (%s)" % g.fmt(float(s.credits)))
	ok(g.ftech.goods_of("concord") == 14 and g.ftech.goods_of("vharr") == 1 + 8 + 3 and g.ftech.goods_of("rust") == 0, "and their goods, with what was salvaged towards one")
	ok(str(s.tech_refund).contains("Vharr lance emitters") and str(s.tech_refund).contains("3 that are gone"), "the player is told")
	g.saver.refund_tech(s)
	ok(is_equal_approx(float(s.credits), 15600.0) and g.ftech.loose("vharr_lance") == 1, "once only")
	# older still: what the navy salvaged
	s.erase("ftech")
	s.erase("fgoods")
	s.navy = {"next": 5, "tech": {"concord_focus": true}, "frag": {"rust_scrap": 3}}
	g.saver.refund_tech(s)
	ok(g.ftech.loose("concord_focus") == 1 and g.ftech.goods_of("rust") == 3 and int(s.navy.next) == 5 and not s.navy.has("tech"), "salvage from before that carries over")
	for k in ["tech_refund", "company_cr"]:
		s.erase(k)

# --------------------------------------------------------------- treaties

func test_treaties():
	var dp = g.diplomacy
	g.S.credits = 1e6
	ok(dp.treaty_lock("vharr", "border") != "", "the Vharr sign no treaties")
	ok(dp.treaty_lock("concord", "alliance").begins_with("Needs standing"), "an alliance needs Allied standing")
	var c0 := float(g.S.credits)
	var cost: float = dp.treaty_cost("nonaggression")
	var signed: bool = dp.sign_treaty("concord", "nonaggression")
	ok(signed and absf(c0 - float(g.S.credits) - cost) < 0.01, "sign a non-aggression pact")
	ok(not dp.raids_allowed("concord", 0) and dp.raids_allowed("rust", 0), "a pact stops that faction's raids only")
	ok(dp.sign_treaty("rust", "border") and dp.border_frozen("rust") and dp.border_pact("rust"), "a border pact freezes the border")
	ok(dp.treaty_lock("rust", "trade").begins_with("Needs"), "open trade needs better standing")
	g.S.standing["rust"] = 20.0
	ok(g.ftech.need("rust_jury") == 6 and dp.sign_treaty("rust", "trade") and g.ftech.need("rust_jury") == 5, "open trade: their parts take fewer of their goods")
	# collapse of standing breaks treaties
	g.S.standing["rust"] = -40.0
	dp.tick = 0.0
	dp.step(0.1)
	ok(not dp.has_treaty("rust", "border") and not dp.has_treaty("rust", "trade"), "treaties lapse when standing collapses")
	g.S.standing["concord"] = 70.0
	ok(dp.sign_treaty("concord", "alliance") and "concord" in dp.allies_defend(0), "allies are listed for shared defence")
	ok(dp.has_treaty("concord", "nonaggression"), "an alliance includes non-aggression")
	dp.cancel("concord", "alliance")
	ok(not ("concord" in dp.allies_defend(0)) and g.factions.standing("concord") < 73.0, "cancelling a treaty costs standing")

func test_truce():
	var dp = g.diplomacy
	ok(dp.truce_lock() != "" and dp.raids_allowed("vharr", 0), "no truce without ore")
	g.S.stock[1] = 5000
	g.S.stock[2] = 500
	var take: Dictionary = dp.truce_ore()
	var value := 0.0
	for i in take:
		value += int(take[i]) * float(g.db.res(int(i)).value)
	var s0: Array = g.S.stock.duplicate()
	var v0 := float(g.factions.econ("vharr").credits)
	ok(dp.pay_truce(), "pay ore tribute for a truce")
	var removed := 0.0
	for i in range(g.db.res_count):
		removed += (int(s0[i]) - int(g.S.stock[i])) * float(g.db.res(i).value)
	ok(absf(removed - value) < 0.01 and absf(float(g.factions.econ("vharr").credits) - v0 - value) < 0.01, "the tribute leaves your stock and reaches their treasury")
	ok(value >= dp.truce_value() / dp.TRUCE_GROW - 0.01, "the tribute covers the asking value")
	ok(not dp.raids_allowed("vharr", 0) and absf(dp.truce_left() - dp.TRUCE_TIME) < 0.1, "a truce stops Vharr raids for 30 minutes")
	var next: float = dp.truce_value()
	ok(next > value, "each truce in a row costs more")
	dp.step(dp.TRUCE_TIME + 1.0)
	ok(dp.raids_allowed("vharr", 0), "the truce expires")
	ok(g.combat.threat(chart(4)).has("vharr") == true, "Vharr raids come back after it")

# ------------------------------------------------------------------- land

## v0.77: no buying or leasing faction sectors. A mining contract is the
## way to work a faction plot.
func test_no_land():
	var dp = g.diplomacy
	var cl = g.claims
	ok(not dp.has_method("buy") and not dp.has_method("lease") and not dp.has_method("on_ore"), "no land sales or leases")
	var kp := chart(0, 1)
	var k := first_sector(kp, "rust")
	ok(k >= 0 and not cl.can_mine(kp, cl.centre(kp, k)), "your vehicles stay out of a Clan sector")
	g.plots.st().jobs.append({"id": 999, "wi": kp, "k": k, "n": 10, "got": 0, "pay": 100.0, "tier": 0})
	ok(cl.can_mine(kp, cl.centre(kp, k)) and not g.plots.illegal(kp, k), "a mining contract gives rights to the plot")
	g.plots.st().jobs.clear()

# ----------------------------------------------------------- cut routes

## The company freighter routes were cut: an older save gets its money back.
func test_route_refund():
	var s: Dictionary = g.S
	s.credits = 100.0
	s.stock[32] = 0
	s.stock[34] = 0
	s.trade = {"freighters": 2, "bought": 2, "next": 2, "routes": [{"id": 1, "from": 0, "to": 1}]}
	s.ftech = {"owned": {"rust_mercs": true}, "active": {"rust_mercs": true}, "src": {"rust_mercs": "bought"}, "frag": {}}
	g.merc.st().jobs.append({"id": 77, "kind": "escort", "wi": 0, "route": 1})
	g.saver.refund_routes(s)
	var back := 100.0 + 2500.0 + 2950.0 + 8000.0
	ok(absf(float(s.credits) - back) < 0.01, "freighters and the charter are refunded (%s)" % g.fmt(float(s.credits)))
	ok(int(s.stock[32]) == 20 and int(s.stock[34]) == 12, "and the freighters' materials come back")
	ok(not s.has("trade") and s.ftech.owned.is_empty() and s.ftech.active.is_empty() and g.merc.st().jobs.is_empty(), "nothing of the routes is left")
	ok(str(s.get("route_refund", "")).contains("2 freighters"), "the player is told")
	g.saver.refund_routes(s)
	ok(absf(float(s.credits) - back) < 0.01, "once only")
	s.erase("route_refund")

# ------------------------------------------------------------------- save

func test_diplo_save():
	g.S.credits = 1e7
	g.diplomacy.sign_treaty("concord", "border")
	g.S.stock[1] = 5000
	g.diplomacy.pay_truce()
	g.ftech.add_part("rust_jury", 2)
	g.ftech.fit("rust_jury", int(g.S.hull_id))
	g.ftech.add_goods("vharr", 3)
	var path := "user://test_diplo.save"
	g.saver.save(path)
	g.S = g.new_state(true)
	g.saver.load_game(path)
	ok(g.diplomacy.has_treaty("concord", "border") and g.diplomacy.truce_left() > 0.0, "treaties and truces survive a save")
	ok(g.ftech.flown("rust_jury") and g.ftech.loose("rust_jury") == 1 and g.ftech.goods_of("vharr") == 3, "foreign tech and goods survive a save")
	# a stage 3 save has none of these keys: the modules create them
	for key in ["diplo", "ftech", "fgoods"]:
		g.S.erase(key)
	g.saver.save(path)
	g.S = g.new_state(true)
	ok(g.saver.load_game(path), "a save without stage 4 data loads")
	ok(g.ftech.st().parts.is_empty() and g.diplomacy.raids_allowed("concord", 0), "stage 4 starts empty on an older save")
	for e in ["", ".bak1", ".bak2"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path + e))

# ------------------------------------------------------------ performance

## The stage 4 systems must cost next to nothing per frame.
func test_diplo_perf():
	for si in range(3):
		chart(si, 1)
	g.S.standing["rust"] = 40.0
	g.S.standing["concord"] = 40.0
	var frames := 12000
	var t0 := Time.get_ticks_usec()
	for i in range(frames):
		g.diplomacy.step(1.0 / 60.0)
	var per := float(Time.get_ticks_usec() - t0) / frames / 1000.0
	print("  stage 4 per frame: %.4f ms" % per)
	ok(per < 0.5, "diplomacy costs under 0.5 ms a frame (%.4f)" % per)
