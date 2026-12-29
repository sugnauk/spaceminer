extends RefCounted
## Stage 4 checks (diplomacy, foreign technology), run as part
## of the headless suite in tests.gd. Each suite starts from a fresh state.

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_ftech, test_ftech_salvage, test_treaties, test_truce, test_no_land, test_route_refund, test_diplo_save, test_diplo_perf]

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
	ok(ft.DEFS.size() == 11, "eleven foreign technologies (%d)" % ft.DEFS.size())
	for fac in ["vharr", "rust", "concord"]:
		ok(ft.of_faction(fac).size() == (3 if fac == "rust" else 4), "technologies for the %s" % fac)
	for k in ["vharr_lance", "vharr_regen", "rust_scrap", "rust_salvage", "concord_shield", "concord_focus"]:
		ok(ft.by_key.has(k), "combat tech %s is defined" % k)
	ok(ft.buy_lock("vharr_lance") != "", "the Vharr never sell technology")
	ok(ft.slots() == 2, "two integration slots to start")
	# buying from the Clans at neutral standing
	g.S.credits = 1e6
	var price: float = ft.price("rust_salvage")
	var c0 := float(g.S.credits)
	var e0 := float(g.factions.econ("rust").credits)
	var rate0 := float(g.ship.st.rate)
	ok(ft.buy("rust_salvage"), "buy a Clan technology")
	ok(absf(c0 - float(g.S.credits) - price) < 0.01 and absf(float(g.factions.econ("rust").credits) - e0 - price) < 0.01, "the price moves from you to their treasury")
	ok(ft.owned("rust_salvage") and ft.active("rust_salvage"), "bought tech is integrated while a slot is free")
	ok(absf(float(g.ship.st.rate) / rate0 - 1.25) < 0.01, "Scavenger rigs pull 25%% faster (%.2f)" % (float(g.ship.st.rate) / rate0))
	ok(g.combat.has_tech("rust_salvage") and g.combat.owns_tech("rust_salvage"), "combat reads integrated foreign tech")
	# the Concord sell only to friends
	g.S.standing["concord"] = 10.0
	ok(ft.buy_lock("concord_shield").begins_with("Needs standing"), "the Concord will not sell below Friendly")
	g.S.standing["concord"] = 60.0
	var cheap: float = ft.price("concord_shield")
	g.S.standing["concord"] = 20.0
	ok(cheap < ft.price("concord_shield"), "better standing, lower price")
	g.S.standing["concord"] = 60.0
	ok(ft.buy("concord_harmonic"), "buy a Concord technology at high standing")
	# slots run out
	ok(ft.buy("rust_scrap") and ft.owned("rust_scrap") and not ft.active("rust_scrap"), "a third technology waits for a free slot")
	ok(not ft.toggle("rust_scrap"), "cannot integrate past the slot limit")
	ok(ft.toggle("rust_salvage") and not g.combat.has_tech("rust_salvage") and g.combat.owns_tech("rust_salvage"), "removing tech switches its effect off but keeps it owned")
	ok(ft.toggle("rust_scrap") and ft.active("rust_scrap"), "the freed slot takes another technology")
	for k in g.plans.by_key.keys().slice(0, 4):
		g.S.plans[k] = true
	ok(ft.slots() == 3, "four plans add a slot (%d)" % ft.slots())
	# economy effects
	var pw: Vector2 = g.industry.power(0)
	ft.st().active.erase("concord_harmonic")
	var pw0: Vector2 = g.industry.power(0)
	ok(absf(pw.x / pw0.x - 1.2) < 0.01, "Harmonic reactors give 20% more grid power")
	var cc0: float = g.colonies.colony_cost(0)
	ft.grant("vharr_spawn", "researched")
	ft.st().active["vharr_spawn"] = true
	ok(absf(g.colonies.colony_cost(0) / cc0 - 0.7) < 0.02, "Spawning pods cut the cost of a station by 30%")
	# reverse-engineering needs that faction's goods
	ok(ft.reverse_lock("concord_relic").begins_with("Needs"), "reverse-engineering needs relic shards")
	ft.add_goods("concord", 20)
	g.S.credits = 10000.0
	ok(ft.reverse_engineer("concord_relic") and ft.goods_of("concord") == 6 and absf(float(g.S.credits) - 2000.0) < 0.01, "reverse-engineering spends credits and goods")

func test_ftech_salvage():
	var ft = g.ftech
	for i in range(4):
		ft.add_salvage("vharr", 1)
	ok(ft.goods_of("vharr") == 4, "salvage yields Vharr cores")
	var got := ""
	for d in ft.of_faction("vharr"):
		if ft.owned(d.key):
			got = d.key
	ok(got != "" and ft.def(got).get("combat", false), "four fragments rebuild a Vharr combat technology (%s)" % got)
	ok(str(ft.st().src.get(got, "")) == "salvaged", "it is marked as salvaged")
	# stage 3 saves kept fragments in S.navy: they carry over
	t.fresh()
	g.S.navy = {"tech": {"concord_focus": true}, "frag": {"rust_scrap": 3}}
	g.S.erase("ftech")
	ok(g.ftech.owned("concord_focus") and g.ftech.fragments("rust_scrap") == 3, "stage 3 salvaged tech and fragments migrate")
	g.ftech.add_fragment("rust_scrap", 1)
	ok(g.ftech.owned("rust_scrap"), "the fourth fragment completes it")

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
	var tp: float = g.ftech.price("rust_jury")
	ok(dp.sign_treaty("rust", "trade") and g.ftech.price("rust_jury") < tp, "open trade takes 10% off their technology")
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
	g.ftech.st().owned["rust_mercs"] = true
	g.ftech.st().active["rust_mercs"] = true
	g.ftech.st().src["rust_mercs"] = "bought"
	g.merc.st().jobs.append({"id": 77, "kind": "escort", "wi": 0, "route": 1})
	g.saver.refund_routes(s)
	var back := 100.0 + 2500.0 + 2950.0 + 8000.0
	ok(absf(float(s.credits) - back) < 0.01, "freighters and the charter are refunded (%s)" % g.fmt(float(s.credits)))
	ok(int(s.stock[32]) == 20 and int(s.stock[34]) == 12, "and the freighters' materials come back")
	ok(not s.has("trade") and not g.ftech.owned("rust_mercs") and g.ftech.used_slots() == 0 and g.merc.st().jobs.is_empty(), "nothing of the routes is left")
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
	g.ftech.buy("rust_jury")
	g.ftech.add_goods("vharr", 3)
	var path := "user://test_diplo.save"
	g.saver.save(path)
	g.S = g.new_state(true)
	g.saver.load_game(path)
	ok(g.diplomacy.has_treaty("concord", "border") and g.diplomacy.truce_left() > 0.0, "treaties and truces survive a save")
	ok(g.ftech.active("rust_jury") and g.ftech.goods_of("vharr") == 3, "foreign tech and goods survive a save")
	# a stage 3 save has none of these keys: the modules create them
	for key in ["diplo", "ftech", "fgoods"]:
		g.S.erase(key)
	g.saver.save(path)
	g.S = g.new_state(true)
	ok(g.saver.load_game(path), "a save without stage 4 data loads")
	ok(g.ftech.owned_count() == 0 and g.diplomacy.raids_allowed("concord", 0), "stage 4 starts empty on an older save")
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
