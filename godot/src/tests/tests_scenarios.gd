extends RefCounted
## Galaxy task 10.5: the brief's four scenarios as sim tests. Each one sets
## off a single root cause (or waits for the sim to raise it by itself) and
## then only runs the live galaxy (economy, freight, factions, conflicts,
## news) with no further steps, and checks the chain of consequences that
## follows. Where a link is a difference (shorter, dearer, weaker), it is
## measured against a twin galaxy run from the same seed without the cause.
##
##   industrial disruption  the galaxy's volatile gas works stop: freight
##                          finds the other maker, then stores run dry,
##                          prices climb, coolant works run out of their
##                          input, the news and cargo runs say why, and all
##                          of it recovers once the works restart
##   Narrows blockade       the war closes a route into the Narrows by
##                          itself: jumps and freight go round, both sides
##                          post work, patrols turn out, the news reports it,
##                          and the route reopens when it ends
##   Pale Reach discovery   a smuggler's trust opens the Gallows Rock to
##                          Farwatch passage: the map, the planner, the
##                          Gulf lane beyond, first visits in your history,
##                          brokers who pay for the charts, and Pale Reach's
##                          landmark and contracts
##   Veil pirates           Gallows Rock pirates raid by themselves: freight
##                          crossing the route loses its share, haulers'
##                          buyers go without, the news and the board react,
##                          and the outlaw port stays lawless however long
##                          the factions fight round it

var g
var t      # tests.gd harness (ok, fresh)

func _init(game, harness):
	g = game
	t = harness

func ok(c: bool, what: String):
	t.ok(c, what)

func suites() -> Array:
	return [test_industrial_disruption, test_narrows_blockade, test_pale_reach_discovery, test_veil_pirates]

## The live galaxy for secs: economy and freight, then the factions (which
## run diplomacy, colonies, battles, conflicts and the news scan). Stops
## early when stop() says so; returns the seconds run.
func _live(secs: float, stop := Callable(), dt := 60.0) -> float:
	var x := 0.0
	while x < secs:
		g.S.play_time = float(g.S.play_time) + dt
		g.market.sim(dt)
		g.gsim.strategy(dt, true)
		x += dt
		if stop.is_valid() and stop.call():
			break
	return x

func _sname(si: int) -> String:
	return str(g.db.systems[si].name)

func _first_conflict(test: Callable) -> Dictionary:
	for e in g.conflicts.active():
		if test.call(e):
			return e
	return {}

# --------------------------------------------------- industrial disruption

## Volatile gas comes from two works: Glacier Drift's ice works and the
## Vharr Hive. Stop Glacier's alone and freight turns to the Hive; stop
## both and the chain runs through every buyer and the works that need gas.
func test_industrial_disruption():
	var mk = g.market
	var gl: int = g.db.system_by_key("glacier")
	var vh: int = g.db.system_by_key("vharr_hive")
	var k := "volatiles"
	var makers: Array = []
	var buyers: Array = []
	var works: Array = []     # makers that use volatile gas as an input
	for si in range(g.db.systems.size()):
		match mk.role(si, k):
			"sell": makers.append(si)
			"buy": buyers.append(si)
		for p in g.merchant.profile(si).produces:
			if mk.recipe(si, str(p)).has(k) and mk.role(si, k) == "buy":
				works.append([si, str(p)])
	ok(makers.size() == 2 and makers.has(gl) and makers.has(vh), "volatile gas has two works, Glacier Drift and the Vharr Hive (%s)" % ", ".join(makers.map(_sname)))
	ok(buyers.size() >= 6 and works.size() >= 3, "%d stations use it and %d works need it as an input" % [buyers.size(), works.size()])
	var snap := func() -> Dictionary:
		var st := 0.0
		var fsum := 0.0
		for si in buyers:
			st += mk.stock(si, k)
			fsum += mk.factor(si, k)
		var out := 0.0
		for w in works:
			out += mk.stock(int(w[0]), str(w[1]))
		return {"stock": st, "price": fsum / buyers.size(), "made": out}
	# the twin galaxy, left alone
	t.fresh()
	_live(3600.0)
	_live(1800.0)
	var calm_30: Dictionary = snap.call()
	_live(9000.0)
	var calm: Dictionary = snap.call()
	_live(5400.0)
	var calm_back: Dictionary = snap.call()
	# the same galaxy: an hour in, Glacier's works stop
	t.fresh()
	_live(3600.0)
	var from_gl: Array = buyers.filter(func(si): return mk.source(si, k) == gl)
	ok(not from_gl.is_empty(), "an hour in, %s draw their gas from Glacier Drift" % ", ".join(from_gl.map(_sname)))
	mk.disrupt(gl, 3.0 * 3600.0 + 600.0)
	ok(mk.stock_text(gl, k).ends_with("works down") and mk.cause(gl, k) == "works stopped", "Glacier's works stop: the trade terminal shows \"%s\"" % mk.stock_text(gl, k))
	var moved := {"v": false}
	_live(1800.0, func():
		for si in from_gl:
			if mk.source(si, k) == vh:
				moved.v = true
		return false)
	var mid: Dictionary = snap.call()
	ok(moved.v, "freight turns to the Vharr Hive for the gas Glacier no longer makes")
	ok(float(mid.stock) >= float(calm_30.stock) * 0.75, "so half an hour on nobody has run dry yet (%d units in store against %d)" % [int(mid.stock), int(calm_30.stock)])
	# then the Hive's works stop too
	mk.disrupt(vh, 2.5 * 3600.0 + 600.0)
	var seen := {"cause": "", "news": "", "short": "", "need": 0.0, "calm_need": 0.0}
	_live(9000.0, func():
		for si in buyers:
			var c: String = mk.cause(si, k)
			if seen.cause == "" and "works stopped" in c:
				seen.cause = "%s: %s" % [_sname(si), c]
		for w in works:
			if seen.short == "" and mk.short(int(w[0]), str(w[1])).has(k):
				seen.short = "%s %s: %s" % [_sname(int(w[0])), str(w[1]), mk.cause(int(w[0]), str(w[1]))]
		return false)
	var dry: Dictionary = snap.call()
	ok(float(dry.stock) < float(calm.stock) * 0.4, "with both works stopped the stores run down: %d units of gas left in store against %d in the calm galaxy" % [int(dry.stock), int(calm.stock)])
	ok(float(dry.price) > float(calm.price) + 0.3, "and the price climbs (x%.2f on average against x%.2f)" % [float(dry.price), float(calm.price)])
	ok(mk.stock(gl, k) < mk.target(gl, k) * 0.25, "Glacier sells what it still had to its buyers rather than sit on it (%d units left of %d)" % [int(mk.stock(gl, k)), int(mk.target(gl, k))])
	ok(seen.cause != "", "the trade terminal says why: %s" % str(seen.cause))
	ok(seen.short != "", "works that need gas run out of it: %s" % str(seen.short))
	ok(float(dry.made) < float(calm.made), "and make less (%d units of their goods in store against %d)" % [int(dry.made), int(calm.made)])
	var news: Array = (g.news.st().items as Array).filter(func(x): return str(x.kind) == "economy" and "volatile gas" in str(x.text) and "works stopped" in str(x.text))
	ok(not news.is_empty(), "the news reports the shortage and its cause: \"%s\"" % (str(news[0].text) if not news.is_empty() else "none"))
	var worst: int = buyers[0]
	for si in buyers:
		if mk.stock(si, k) / mk.target(si, k) < mk.stock(worst, k) / mk.target(worst, k):
			worst = si
	ok(mk.need(worst, k) >= mk.NEED_MIN and "Why:" in mk.need_text(worst, k), "a cargo run for gas pays for the need: %s" % mk.need_text(worst, k))
	# the works restart and it all comes back
	_live(5400.0)
	var back: Dictionary = snap.call()
	ok(not mk.is_down(gl) and not mk.is_down(vh), "the works restart on their own")
	ok(float(back.stock) >= float(calm_back.stock) * 0.8 and float(back.price) < float(calm_back.price) + 0.15, "eighty minutes after the restart stores are back (%d units against %d, price x%.2f against x%.2f)" % [int(back.stock), int(calm_back.stock), float(back.price), float(calm_back.price)])

# ------------------------------------------------------- Narrows blockade

func test_narrows_blockade():
	t.fresh()
	var cf = g.conflicts
	var nar: int = g.db.system_by_key("narrows")
	var touches := func(e: Dictionary) -> bool:
		var r: Dictionary = g.routes.of(str(e.get("route", "")))
		return not r.is_empty() and (int(r.ia) == nar or int(r.ib) == nar)
	var hold := {}
	var took := _live(6.0 * 3600.0, func():
		hold.e = _first_conflict(func(x): return str(x.kind) == "blockade" and str(x.phase) == "on" and touches.call(x))
		return not hold.e.is_empty())
	var e: Dictionary = hold.get("e", {})
	ok(not e.is_empty(), "the war shuts a route into the Narrows by itself, %d min in" % int(took / 60.0))
	if e.is_empty():
		return
	var r: Dictionary = g.routes.of(str(e.route))
	var a := int(r.ia)
	var b := int(r.ib)
	var by := str(e.by)
	ok(str(e.why).length() > 20 and g.gsim.at_war(by, str(e.vs)), "for a reason: \"%s\"" % str(e.why))
	ok(g.routes.status(r) == "blockaded", "the %s route is blockaded" % g.routes.route_name(r))
	for si in range(g.db.systems.size()):
		g.galaxy.reveal(si, 1)
	var p: Array = g.galaxy.route(a, b, false)
	var through := false
	for i in range(p.size() - 1):
		through = through or (int(p[i]) == a and int(p[i + 1]) == b) or (int(p[i]) == b and int(p[i + 1]) == a)
	ok(p.size() >= 3 and not through, "jumps go round it: %s" % " > ".join(p.map(func(x): return _sname(int(x)))))
	var last_id := 0
	for f in g.market.freight():
		last_id = maxi(last_id, int(f.id))
	# you are docked next door: both sides post work about it
	g.S.current = g.universe.station_planet(a if g.galaxy.owner(a) != "" else b)
	g.S.standing["vharr"] = -30.0
	g.S.contracts.offers = []
	g.cjobs.sync()
	var jobs: Array = (g.S.contracts.offers as Array).filter(func(o): return int(o.get("cid", -1)) == int(e.id))
	var roles: Array = jobs.map(func(o): return str(o.role))
	ok(roles.has("break") and roles.has("run"), "the contract board posts a break and a blockade run (%s)" % ", ".join(roles))
	var pu = g.traffic.purpose
	var pat: Dictionary = {}
	for si in [a, b]:
		var w: Dictionary = pu.wants(si)
		if w.has("patrol") and "blockade" in str(w.patrol.why):
			pat = w.patrol
	ok(not pat.is_empty(), "war patrols turn out for it: %s" % str(pat.get("why", "none")))
	var panel: Array = cf.panel_lines(nar)
	ok(not panel.is_empty() and "blockade" in str(panel), "the map panel shows it: %s" % str(panel))
	# ten minutes on: new freight never crosses it
	_live(600.0)
	var crossed := false
	for f in g.market.freight():
		if int(f.id) > last_id and (f.get("via", []) as Array).has(str(r.id)):
			crossed = true
	ok(not crossed and g.routes.status(r) == "blockaded" and g.market.hops(a, b) >= 2.0, "freight goes round it too (%d hops): ten minutes on, no new lot is routed across it" % int(g.market.hops(a, b)))
	var news: Array = (g.news.st().items as Array).filter(func(x): return str(x.kind) == "blockade" and (x.sis as Array).has(nar))
	ok(not news.is_empty(), "the news reports it: \"%s\"" % (str(news[0].text) if not news.is_empty() else "none"))
	# it ends by itself; the route opens and its work leaves the board
	var left := _live(3600.0, func(): return str(e.phase) == "over")
	ok(str(e.phase) == "over" and g.routes.status(r) == "open", "%d min later it ends (%s) and the route reopens" % [int(left / 60.0), str(e.end)])
	g.cjobs.sync()
	ok((g.S.contracts.offers as Array).filter(func(o): return int(o.get("cid", -1)) == int(e.id)).is_empty(), "and its work leaves the board")
	_live(60.0)
	ok(g.market.hops(a, b) == 1.0, "freight goes straight through again")

# --------------------------------------------------- Pale Reach discovery

func test_pale_reach_discovery():
	t.fresh()
	var gr: int = g.universe.outlaw_si()
	var far: int = g.db.system_by_key("farwatch")
	var pale: int = g.db.system_by_key("pale_reach")
	var pas: Dictionary = g.routes.of("outlaw_port-farwatch")
	var lane: Dictionary = g.routes.between(far, pale)
	g.galaxy.arrive(gr)
	g.S.current = g.universe.station_planet(gr)
	ok(not g.routes.known(pas) and g.galaxy.known(far) == 0 and g.galaxy.known(pale) == 0, "at Gallows Rock, Farwatch and Pale Reach are blank on the map")
	ok(g.galaxy.route(gr, pale, false).size() <= 1, "and the planner has no way there")
	# the root: Crowe, the Gallows Rock fixer, comes to trust you
	var crowe := "crowe"
	g.smuggling.st().met[crowe] = true
	g.smuggling.st().trust[crowe] = 3
	g.finds.step(g.finds.CHECK_EVERY + 0.1)
	ok(g.routes.known(pas), "Crowe's trust opens the hidden passage to Farwatch")
	ok(g.galaxy.known(far) >= 1 and g.galaxy.known(pale) == 0, "Farwatch appears on the map, Pale Reach still does not")
	var hist: Array = g.news.history().filter(func(x): return "Hidden passage" in str(x.text))
	ok(not hist.is_empty(), "your history notes the find: \"%s\"" % (str(hist[0].text) if not hist.is_empty() else "none"))
	var p: Array = g.galaxy.route(gr, far, false)
	ok(p.size() == 2, "the planner plots the passage straight to Farwatch")
	# fly it: Farwatch is surveyed, and the Gulf lane beyond it charts
	g.galaxy.arrive(far)
	ok(g.galaxy.known(far) == 2 and g.routes.known(lane) and g.galaxy.known(pale) >= 1, "at Farwatch the Gulf lane to Pale Reach charts")
	p = g.galaxy.route(gr, pale, false)
	ok(p.size() == 3 and int(p[1]) == far, "so the planner reaches Pale Reach through Farwatch")
	g.galaxy.arrive(pale)
	ok(g.galaxy.known(pale) == 2, "Pale Reach surveyed")
	var first: Array = g.news.history().filter(func(x): return str(x.kind) == "discovery" and "Pale Reach" in str(x.text))
	ok(not first.is_empty() and str(first[0].src) == g.news.MINE, "the first visit goes into your history at once")
	var rec: Dictionary = g.intel.rec("chart", pale)
	ok(not rec.is_empty(), "and its chart into what you know")
	# brokers pay for what you found: rare Gulf charts more than home ones
	var B = g.brokers
	var home: Dictionary = g.intel.rec("chart", g.db.system_of(0))
	ok(B.worth(rec, "outlaw_port") > 0.0 and B.worth(rec, "outlaw_port") > B.worth(home, "outlaw_port"), "the Gallows Rock broker pays for the Pale Reach chart (%d CR) and nothing like that for a home chart (%d CR)" % [int(B.worth(rec, "outlaw_port")), int(B.worth(home, "outlaw_port"))])
	var pr_rec: Dictionary = g.intel.rec("passage", "outlaw_port-farwatch")
	ok(B.worth(pr_rec, "crossroads") > 0.0, "and the Crossroads broker for the passage itself (%d CR)" % int(B.worth(pr_rec, "crossroads")))
	var c0 := float(g.S.credits)
	var v: float = B.sell(rec, "outlaw_port")
	ok(v > 0.0 and is_equal_approx(float(g.S.credits), c0 + v) and B.worth(rec, "outlaw_port") == 0.0 and B.worth(rec, "farwatch") > 0.0, "sold once at Gallows Rock, it still sells at Farwatch")
	# what is out there
	var lm: Dictionary = g.landmarks.of_system(pale)
	ok(not lm.is_empty(), "Pale Reach has its landmark in orbit: %s" % str(g.galaxy.identity(pale).get("landmark", ["?"])[0]))
	ok(not (g.galaxy.showcase(pale).get("contracts", []) as Array).is_empty(), "and its own signature contracts")
	ok(g.regions.key_of_system(pale) == "gulf" and float(g.regions.mods("gulf").get("fuel", 1.0)) > 1.0, "the Gulf burns more fuel and offers: %s" % g.regions.finds("gulf"))

# ----------------------------------------------------------- Veil pirates

func test_veil_pirates():
	t.fresh()
	var cf = g.conflicts
	var mk = g.market
	var gr: int = g.universe.outlaw_si()
	var law0: String = g.authority.key_of(gr)
	ok(g.regions.key_of_system(gr) == "veil" and float(g.regions.mods("veil").get("scan", 1.0)) < 1.0, "Gallows Rock sits in the Veil, where scanners see half as far")
	var hold := {}
	var took := _live(6.0 * 3600.0, func():
		hold.e = _first_conflict(func(x): return str(x.kind) == "raid" and str(x.by) == cf.PIRATES)
		return not hold.e.is_empty())
	var e: Dictionary = hold.get("e", {})
	ok(not e.is_empty(), "Gallows Rock pirates go raiding by themselves, %d min in" % int(took / 60.0))
	if e.is_empty():
		return
	var r: Dictionary = g.routes.of(str(e.route))
	var near: bool = int(r.ia) == gr or int(r.ib) == gr or g.db.systems[gr].lanes.has(int(r.ia)) or g.db.systems[gr].lanes.has(int(r.ib))
	ok(near and mk.raided(str(e.route)), "on a route round their port: %s" % g.routes.route_name(r))
	# what the galaxy does about it while it lasts
	var o_si: int = int(r.ib) if int(r.ia) == gr else int(r.ia)
	for si in range(g.db.systems.size()):
		g.galaxy.reveal(si, 1)
	g.S.current = g.universe.station_planet(o_si)
	g.S.standing["vharr"] = -30.0
	g.S.contracts.offers = []
	g.cjobs.sync()
	var jobs: Array = (g.S.contracts.offers as Array).filter(func(o): return int(o.get("cid", -1)) == int(e.id))
	ok(not jobs.is_empty(), "the board near it posts %s" % ", ".join(jobs.map(func(o): return str(o.get("cname", o.role)))))
	var why := ""
	for si in [int(r.ia), int(r.ib)]:
		var w: Dictionary = g.traffic.purpose.wants(si)
		if w.has("patrol"):
			why = str(w.patrol.why)
	ok("raiders" in why or g.universe.security(int(r.ia)) == "lawless", "and patrols hunt them: %s" % why)
	# a lot crossing it lands short by the pirates' share
	var lot := {}
	for f in mk.freight():
		if (f.get("via", []) as Array).has(str(r.id)) and int(f.hauler) != mk.PLAYER and float(f.n) >= 2.0:
			lot = f
			break
	ok(not lot.is_empty(), "freight is crossing it (%d units)" % int(cf.freight_on(str(r.id))))
	if not lot.is_empty():
		var lost0 := float(mk.st().lost.get(str(lot.k), 0.0))
		var n := float(lot.n)
		var lid := int(lot.id)
		_live(3600.0, func(): return mk.lot(lid).is_empty())
		var lost := float(mk.st().lost.get(str(lot.k), 0.0)) - lost0
		ok(mk.lot(lid).is_empty() and lost >= n * mk.PIRACY_LOSS - 0.01, "a lot of %d %s lands at %s with %d taken" % [int(n), str(lot.k), _sname(int(lot.to)), int(roundf(lost))])
	var news: Array = (g.news.st().items as Array).filter(func(x): return str(x.kind) == "raid")
	ok(not news.is_empty(), "the news carries it: \"%s\"" % (str(news[0].text) if not news.is_empty() else "none"))
	_live(3600.0, func(): return str(e.phase) == "over")
	ok(str(e.phase) == "over" and not mk.raided(str(e.route)), "then the pirates move on (%s)" % str(e.end))
	# however the factions fight round it, the outlaw port stays lawless
	var owned := {"by": ""}
	_live(6.0 * 3600.0, func():
		if owned.by == "" and g.galaxy.owner(gr) != "":
			owned.by = g.galaxy.owner(gr)
		return false)
	ok(owned.by == "" and g.authority.key_of(gr) == law0, "six hours on, no faction has taken Gallows Rock and its law is still its own (%s)" % law0)
	var later: Array = cf.log_list().filter(func(l): return "Gallows Rock pirates raiding" in str(l.text))
	ok(later.size() >= 2, "and its pirates keep raiding (%d raids)" % later.size())
