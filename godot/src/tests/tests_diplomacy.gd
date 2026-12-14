extends RefCounted
## Stage 4 checks (diplomacy, trade routes, foreign technology), run as part
## of the headless suite in tests.gd. Each suite starts from a fresh state.

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_ftech, test_ftech_salvage, test_treaties, test_truce, test_no_land, test_trade, test_trade_raids, test_trade_offline, test_diplo_save, test_diplo_perf]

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
	ok(ft.DEFS.size() == 12, "twelve foreign technologies (%d)" % ft.DEFS.size())
	for fac in ["vharr", "rust", "concord"]:
		ok(ft.of_faction(fac).size() == 4, "four technologies for the %s" % fac)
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
	ok(ft.buy("rust_mercs") and ft.owned("rust_mercs") and not ft.active("rust_mercs"), "a third technology waits for a free slot")
	ok(not ft.toggle("rust_mercs"), "cannot integrate past the slot limit")
	ok(ft.toggle("rust_salvage") and not g.combat.has_tech("rust_salvage") and g.combat.owns_tech("rust_salvage"), "removing tech switches its effect off but keeps it owned")
	ok(ft.toggle("rust_mercs") and ft.active("rust_mercs"), "the freed slot takes another technology")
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
	var lv0 := int(g.goals.state().level)
	var signed: bool = dp.sign_treaty("concord", "nonaggression")
	var lvl_pay := 0.0     # a treaty pays corp XP, which can level up and pay credits
	for l in range(lv0, int(g.goals.state().level)):
		lvl_pay += float(g.goals.level_reward(l).credits)
	ok(signed and absf(c0 - float(g.S.credits) + lvl_pay - cost) < 0.01, "sign a non-aggression pact")
	ok(not dp.raids_allowed("concord", 0) and dp.raids_allowed("rust", 0), "a pact stops that faction's raids only")
	ok(dp.sign_treaty("rust", "border") and dp.border_frozen("rust") and dp.border_pact("rust"), "a border pact freezes the border")
	ok(dp.treaty_lock("rust", "trade").begins_with("Needs"), "open trade needs better standing")
	g.S.standing["rust"] = 20.0
	var tp: float = g.trade.unit_price("rust", 1)
	ok(dp.sign_treaty("rust", "trade") and g.trade.unit_price("rust", 1) > tp, "open trade removes the tariff")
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
	ok(g.combat.threat(chart(3)).has("vharr") == true, "Vharr raids come back after it")

# ------------------------------------------------------------------- land

## v0.75: no buying or leasing faction sectors. A mining contract is the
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

# ------------------------------------------------------------------ trade

func setup_route() -> Dictionary:
	var tr = g.trade
	var kp := chart(0, 1)
	g.S.credits = 1e6
	ok(tr.freighter_lock().begins_with("Needs"), "freighters need refined iron and copper wire")
	g.S.stock[32] = 100
	g.S.stock[34] = 100
	ok(tr.buy_freighter() and int(g.S.stock[32]) == 90 and int(g.S.stock[34]) == 94, "build a freighter from credits and materials")
	tr.buy_freighter()
	var ports: Array = tr.ports()
	ok(ports.size() >= 1 and str(ports[0].fac) == "rust" and int(ports[0].wi) == kp, "the Clans' port on the second planet is listed")
	var r: Dictionary = tr.open_route(0, int(ports[0].wi), int(ports[0].k))
	ok(not r.is_empty() and tr.idle() == 1, "open a route with one freighter")
	ok(tr.set_freighters(int(r.id), 2) and tr.idle() == 0, "assign the second freighter")
	ok(not tr.set_freighters(int(r.id), 3), "cannot assign freighters you do not have")
	return r

func test_trade():
	var tr = g.trade
	var r := setup_route()
	for i in range(g.db.res_count):
		g.S.stock[i] = 0
	g.S.stock[1] = 1000         # iron: the Clans want common raw ore
	ok(tr.unit_price("rust", 1) / float(g.db.res(1).value) > tr.unit_price("rust", 37) / float(g.db.res(37).value), "the Clans pay a premium for common ore over refined goods")
	ok(tr.unit_price("concord", 37) / float(g.db.res(37).value) > tr.unit_price("concord", 1) / float(g.db.res(1).value), "the Concord pay a premium for refined goods")
	g.S.stock[2] = 10
	ok(tr.export_list(r)[0] == 2, "auto export loads the best-paying goods first")
	var s0: Array = g.S.stock.duplicate()
	var c0 := float(g.S.credits)
	var st0: float = g.factions.standing("rust")
	seed(7)
	var o: Dictionary = tr.trip(r)
	var left := 0
	for i in range(g.db.res_count):
		left += int(s0[i]) - int(g.S.stock[i])
	ok(left == int(o.sold) + int(o.stolen) and left == 2 * tr.CAP, "a trip moves exactly two holds out of stock (%d)" % left)
	ok(float(g.S.credits) == c0 and absf(float(g.accounts.account(0).trade) - float(o.credits)) < 0.01 and float(o.credits) > 0.0, "an unescorted sale waits in the home station's account")
	ok(int(r.unclaimed) == 1 and not tr.waiting(r), "one trip unclaimed")
	ok(absf(g.accounts.collect(0, true) - float(o.credits)) < 0.01 and absf(float(g.S.credits) - c0 - float(o.credits)) < 0.01 and int(r.unclaimed) == 0, "collecting at the station pays the sale and clears the route")
	ok(int(o.goods) >= 2 and g.ftech.goods_of("rust") == int(o.goods), "freighters bring back contraband (%d)" % int(o.goods))
	ok(g.factions.standing("rust") > st0, "trade raises standing")
	# the clock drives trips
	var trips := int(r.trips)
	r.t = 0.0
	for i in range(int(tr.trip_time(r) / 0.5) + 2):
		tr.step(0.5)
	ok(int(r.trips) == trips + 1, "a trip completes every %ds" % int(tr.trip_time(r)))
	# unclaimed trips: the freighters wait at port until you collect
	g.S.stock[1] = 5000
	r.unclaimed = tr.HOLD_TRIPS
	ok(tr.waiting(r), "after %d unclaimed trips the freighters wait at port" % tr.HOLD_TRIPS)
	trips = int(r.trips)
	r.t = 0.0
	for i in range(int(tr.trip_time(r) / 0.5) + 2):
		tr.step(0.5)
	ok(int(r.trips) == trips, "a waiting route makes no trips")
	g.accounts.collect(0, true)
	ok(not tr.waiting(r), "collecting sends them back out")
	# escort a convoy yourself: no raid, a bonus, paid on arrival
	g.S.current = 0
	ok(tr.convoy_lock(r) == "", "you can escort the next convoy from the home planet")
	var cv: float = tr.convoy_value(r)
	var c1 := float(g.S.credits)
	var st1: float = g.factions.standing("rust")
	ok(tr.start_convoy(int(r.id)) and tr.convoy_active(r), "launch an escorted convoy")
	ok(tr.convoy_lock(r) == "A convoy is already under way", "one convoy at a time")
	var held1: float = g.accounts.held(0)
	r.t = tr.trip_time(r) - 0.1
	tr.step(1.0)
	ok(g.accounts.held(0) == held1, "the route's clock waits while you escort its convoy")
	var j: Dictionary = {}
	for jj in g.merc.st().jobs:
		if int(jj.get("route", -1)) == int(r.id):
			j = jj
	ok(not j.is_empty() and str(j.kind) == "escort" and g.merc.describe(j).begins_with("escort your convoy"), "the convoy is an escort contract on your own freighter")
	g.merc.finish(j, true)
	ok(absf(float(g.S.credits) - c1 - cv) < 1.0 and cv > 0.0, "a delivered convoy pays %d%% more, straight to you (%s CR)" % [roundi(tr.CONVOY_BONUS * 100.0), g.fmt(cv)])
	ok(g.factions.standing("rust") - st1 > 0.5, "and earns double standing")
	ok(not tr.convoy_active(r) and int(r.unclaimed) == 0, "the convoy is done and nothing waits at the station")
	tr.start_convoy(int(r.id))
	for jj in g.merc.st().jobs.duplicate():
		if int(jj.get("route", -1)) == int(r.id):
			g.merc.finish(jj, false, "test")
	ok(int(r.down) == 1, "a lost convoy puts the freighter in repair")
	r.down = 0
	g.S.current = 0
	ok(tr.convoy_lock(r) == "", "convoys can run again")
	g.S.current = 1
	ok(tr.convoy_lock(r).begins_with("Fly to"), "convoys leave from the route's home planet")
	g.S.current = 0
	# nothing to export: the trip sells nothing
	for i in range(g.db.res_count):
		g.S.stock[i] = 0
	var o2: Dictionary = tr.trip(r)
	ok(int(o2.sold) == 0 and float(o2.credits) == 0.0, "an empty stock ships nothing")
	# route timing
	var far := {"from": 0, "to": int(g.db.systems[4].first), "sec": 6, "fac": "concord", "mercs": false}
	ok(tr.trip_time(far) > tr.trip_time(r), "longer routes take longer")
	ok(float(tr.risk(r).risk) < 0.02, "the home route is almost safe (%.3f)" % float(tr.risk(r).risk))
	ok(float(tr.risk(far).risk) > float(tr.risk(r).risk) * 3.0, "routes into Vharr space are riskier")

func test_trade_raids():
	var tr = g.trade
	var r := setup_route()
	var ep := chart(4)
	r.to = ep
	r.sec = first_sector(ep, "concord")
	r.fac = "concord"
	# a big empire (many stations of your own) draws raiders
	for wi in range(4):
		g.colonies.colony(wi).stage = 1
		g.colonies.colony(wi).template = "commercial"
	var base: float = tr.risk(r).risk
	ok(base > 0.15, "a large empire's route into Vharr space is risky (%.2f)" % base)
	r.mercs = true
	g.S.standing["rust"] = 10.0
	ok(float(tr.risk(r).risk) < base * 0.4, "mercenaries cut the risk")
	r.mercs = false
	g.S.stock[1] = 5000
	g.S.stock[2] = 2000
	g.diplomacy.pay_truce()
	ok(float(tr.risk(r).risk) < base * 0.3, "a Vharr truce removes the Vharr threat")
	g.diplomacy.st().truce = 0.0
	g.S.stock[37] = 100000
	var raids := 0
	var stolen := 0
	var out0 := 0
	var s0 := int(g.S.stock[37]) + int(g.S.stock[1]) + int(g.S.stock[2])
	seed(11)
	for i in range(40):
		r.down = 0
		var o: Dictionary = tr.trip(r)
		if o.raided:
			raids += 1
			stolen += int(o.stolen)
		out0 += int(o.sold) + int(o.stolen)
	ok(raids > 0 and raids < 30, "raids happen at roughly the stated rate (%d of 40)" % raids)
	ok(s0 - (int(g.S.stock[37]) + int(g.S.stock[1]) + int(g.S.stock[2])) == out0, "raided cargo is taken from what left stock, nothing more")
	ok(stolen > 0 and stolen <= raids * tr.CAP, "a raid takes one freighter's cargo at most")
	r.down = 0
	seed(3)
	while true:
		var o: Dictionary = tr.trip(r)
		if o.raided:
			break
	ok(int(r.down) == 1 and int(r.freighters) == 2, "a raided freighter goes into repair, never lost")
	for i in range(int(tr.REPAIR) + 2):
		tr.step(1.0)
	ok(int(r.down) == 0, "it is back after repairs")

func test_trade_offline():
	var tr = g.trade
	var r := setup_route()
	var ep := chart(4)
	r.to = ep
	r.sec = first_sector(ep, "concord")
	r.fac = "concord"
	for k in range(g.claims.SECTORS):
		if g.claims.owner(0, k) == "":
			g.claims.sectors(0)[k].owner = "you"
	g.S.stock[37] = 100000
	var s0 := int(g.S.stock[37])
	var trips0 := int(r.trips)
	var goods0: int = g.ftech.goods_of("concord")
	var rep: Dictionary = g.saver.offline(8.0 * 3600.0)
	ok(not rep.has("trade") and int(r.trips) == trips0, "routes stand still while you are away (v0.47)")
	ok(int(g.S.stock[37]) == s0 and g.accounts.held(0) == 0.0, "nothing ships or sells offline")
	ok(int(r.down) == 0 and int(r.freighters) == 2, "no freighter is put out of action offline")
	ok(g.ftech.goods_of("concord") == goods0, "no relic shards arrive while away")

# ------------------------------------------------------------------- save

func test_diplo_save():
	g.S.credits = 1e7
	var r := setup_route()
	var kp := int(r.to)
	g.diplomacy.sign_treaty("concord", "border")
	g.S.stock[1] = 5000
	g.diplomacy.pay_truce()
	g.ftech.buy("rust_jury")
	g.ftech.add_goods("vharr", 3)
	var path := "user://test_diplo.save"
	g.saver.save(path)
	g.S = g.new_state(true)
	g.saver.load_game(path)
	ok(g.trade.routes().size() == 1 and int(g.trade.routes()[0].freighters) == 2 and int(g.trade.st().freighters) == 2, "routes and freighters survive a save")
	ok(g.diplomacy.has_treaty("concord", "border") and g.diplomacy.truce_left() > 0.0, "treaties and truces survive a save")
	ok(g.ftech.active("rust_jury") and g.ftech.goods_of("vharr") == 3, "foreign tech and goods survive a save")
	ok(int(r.to) == kp, "route target unchanged")
	# a stage 3 save has none of these keys: the modules create them
	for key in ["trade", "diplo", "ftech", "fgoods"]:
		g.S.erase(key)
	g.saver.save(path)
	g.S = g.new_state(true)
	ok(g.saver.load_game(path), "a save without stage 4 data loads")
	ok(g.trade.routes().is_empty() and g.ftech.owned_count() == 0 and g.diplomacy.raids_allowed("concord", 0), "stage 4 starts empty on an older save")
	for e in ["", ".bak1", ".bak2"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path + e))

# ------------------------------------------------------------ performance

## The stage 4 systems at their limits (six full routes) must cost next to
## nothing per frame.
func test_diplo_perf():
	g.S.credits = 1e9
	g.S.stock[32] = 1000
	g.S.stock[34] = 1000
	g.S.stock[1] = 100000
	for si in range(3):
		chart(si, 1)
	for i in range(36):
		g.trade.buy_freighter()
	var n := 0
	for p in g.trade.ports():
		for from in range(3):
			if n < g.trade.MAX_ROUTES:
				var r: Dictionary = g.trade.open_route(from, int(p.wi), int(p.k))
				if not r.is_empty():
					g.trade.set_freighters(int(r.id), g.trade.MAX_PER_ROUTE)
					n += 1
	g.S.standing["rust"] = 40.0
	g.S.standing["concord"] = 40.0
	var frames := 12000
	var t0 := Time.get_ticks_usec()
	for i in range(frames):
		g.trade.step(1.0 / 60.0)
		g.diplomacy.step(1.0 / 60.0)
	var per := float(Time.get_ticks_usec() - t0) / frames / 1000.0
	print("  stage 4 per frame: %.4f ms (%d routes, %d trips)" % [per, n, int(g.trade.routes()[0].trips)])
	ok(n == g.trade.MAX_ROUTES, "perf setup: six full routes")
	ok(per < 0.5, "trade and diplomacy cost under 0.5 ms a frame (%.4f)" % per)
