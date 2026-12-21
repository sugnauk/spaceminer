extends RefCounted
## Balance probe (dev): prints the numbers the balance pass tunes against.
## Run: godot --headless --path godot -- --smoke --balance [--income]

var g
var t

func _init(game, tests):
	g = game
	t = tests

func run():
	if "--income" in OS.get_cmdline_user_args():
		income()
	economy_v26()
	colonies()
	passive()
	raids()
	incursion()

## Earnings in the opening hour of real autoplay.
func income():
	t.fresh()
	print("== income (autoplay, planet 1)")
	var marks := [300.0, 600.0, 1200.0, 1800.0, 2700.0, 3600.0]
	var mi := 0
	var dt := 1.0 / 20.0
	var tt := 0.0
	g.settings.assist = true
	var buy_t := 0.0
	while mi < marks.size():
		tt += dt
		var st: Dictionary = g.ship.st
		var full: bool = g.total(g.S.cargo) >= int(st.cap)
		var target := Vector2.ZERO
		var loose: Dictionary = g.rocks.nearest(0, g.S.player, 600.0, Callable(), true)
		if not full:
			if not loose.is_empty():
				target = loose.p
			else:
				var r: Dictionary = g.rocks.nearest(0, g.S.player, 6000.0, func(x): return not x.has("layers"))
				target = r.p if not r.is_empty() else Vector2.ZERO
		var to: Vector2 = target - g.S.player
		g.input_dir = to.normalized() if to.length() > (40.0 if full or not loose.is_empty() else 70.0) else Vector2.ZERO
		g.bot_fire = not full and loose.is_empty()
		if g.input_dir != Vector2.ZERO:
			g.S.facing = to.angle()
		g.sim_step(dt)
		buy_t += dt
		if buy_t >= 1.0:
			buy_t = 0.0
			for k in ["laser", "cargo", "engine", "tractor"]:
				if int(g.S.upgrades.get(k, 0)) < 8:
					g.buy_upgrade(k)
			g.buy_unit([0, 0, 1, 2, 0, 3][g.world().units.size() % 6])
		if tt >= marks[mi]:
			print("  t=%4d min  earned %s  credits %s  units %d" % [int(tt / 60.0), g.fmt(float(g.S.earned)), g.fmt(float(g.S.credits)), g.progress.units_total()])
			mi += 1

func colonies():
	print("== colonies")
	for wi in [0, 8, 19]:
		for tp in ["balanced", "commercial", "research"]:
			t.fresh()
			var co = g.colonies
			g.S.credits = 1e9
			for i in range(g.db.res_count):
				g.S.stock[i] = 100000
			var c: Dictionary = co.colony(wi)
			var cost: float = co.colony_cost(wi)
			c.stage = 1
			c.template = tp
			c.pop = 200.0
			c.jobs = []
			var line := "  %-6s %-10s cost %s" % [g.db.planets[wi].name, tp, g.fmt(cost)]
			var hub_at := -1.0
			var fuel0 := int(g.S.stock[39])
			for m in range(1, 241):
				for k in range(6):
					co.step(wi, 10.0)
				if hub_at < 0.0 and float(c.pop) >= co.HUB_POP:
					hub_at = m
				if m in [15, 30, 60, 120, 240]:
					line += "  | %dm pop %d tax %.1f/s" % [m, int(c.pop), co.tax_rate(wi)]
			var fuel_used := fuel0 - int(g.S.stock[39])
			line += "  | hub-ready %s min, fuel %d/4h, payback %.0f min" % [str(hub_at), fuel_used, cost / maxf(0.01, co.tax_rate(wi)) / 60.0]
			print(line)

## v0.47 passive income: what colonies, cleared belts and a trade route
## used to pay in an hour on their own, against what they pay now (held in
## station accounts, at most accounts.HOLD_MINUTES each, nothing offline).
func passive():
	print("== passive income (v0.47 station accounts)")
	for wi in [0, 8, 19]:
		t.fresh()
		var co = g.colonies
		g.S.credits = 1e9
		for i in range(g.db.res_count):
			g.S.stock[i] = 100000
		var c: Dictionary = co.colony(wi)
		c.stage = 1
		c.template = "commercial"
		c.pop = 4000.0
		c.jobs = []
		g.S.worlds[wi].done = true
		g.S.player = Vector2(1e5, 1e5)    # nowhere near a station
		var tax: float = co.tax_rate(wi)
		var roy := 0.0     # belt royalties ended in v0.79
		var cr0 := float(g.S.credits)
		for m in range(60):
			for k in range(6):
				co.step(wi, 10.0)
				g.accounts.step(10.0)
		var old_hour := (tax + roy) * 3600.0
		var held: float = g.accounts.held(wi)
		var c1 := float(g.S.credits)
		var off: Dictionary = g.saver.offline(8.0 * 3600.0)
		print("  %-8s tax %.1f/s royalty %.1f/s  | old: %s CR an hour away, %s over 8h offline  | now: %s held after an hour away (cap), wallet %+.0f, offline %+.0f" % [g.db.planets[wi].name, tax, roy, g.fmt(old_hour), g.fmt(old_hour * 8.0), g.fmt(held), c1 - cr0, float(off.get("credits", 0.0))])
	# trade: an hour unattended vs escorting convoys
	t.fresh()
	var tr = g.trade
	g.S.credits = 1e6
	g.S.stock[32] = 100
	g.S.stock[34] = 100
	tr.buy_freighter()
	tr.buy_freighter()
	var kp := int(g.db.systems[0].first) + 1     # chart the Clans' port on the second planet
	g.S.unlocked = maxi(int(g.S.unlocked), kp + 1)
	g.progress.open_system(0)
	g.rocks.ensure(kp)
	var ports: Array = tr.ports()
	if ports.is_empty():
		print("  trade: no port charted in a fresh game")
		return
	var r: Dictionary = tr.open_route(0, int(ports[0].wi), int(ports[0].k))
	tr.set_freighters(int(r.id), 2)
	g.S.stock[1] = 100000
	var tt: float = tr.trip_time(r)
	var one: float = float(tr.load_cargo(r)[1])
	g.S.player = Vector2(1e5, 1e5)
	for i in range(3600):
		tr.step(1.0)
	print("  trade route (%ds trips, ~%s CR a trip): old %s CR an hour unattended; now %d trips then waits, %s held; an escorted convoy pays ~%s" % [int(tt), g.fmt(one), g.fmt(one * 3600.0 / tt), int(r.trips), g.fmt(g.accounts.held(0)), g.fmt(tr.convoy_value(r))])

func raids():
	print("== raids")
	var cb = g.combat
	for scen in [[3, 4], [6, 8], [10, 20], [15, 40]]:
		t.fresh()
		g.S.unlocked = scen[0]
		var extra: int = scen[1]
		var wi := 0
		while extra > 0 and wi < scen[0]:
			g.S.worlds[wi].stub = false
			var secs: Array = g.claims.sectors(wi)
			for k in range(secs.size()):
				if extra > 0 and str(secs[k].owner) == "":
					secs[k].owner = "you"
					extra -= 1
			wi += 1
		var esc: float = cb.escalation()
		var e: Dictionary = g.factions.econ("vharr")
		print("  unlocked %d, extra sectors %d: escalation %.2f, raid %s CR (vharr treasury %s), first raid in %ds" % [scen[0], scen[1], esc, g.fmt(cb.raid_size("vharr")), g.fmt(float(e.credits)), int(600.0 / (1.0 + esc * 0.15))])
	# a raid vs a home guard at Halo
	for setup in [[["fighter", "fighter", "gunship"], 6000.0], [["gunship", "gunship", "corvette", "fighter", "fighter"], 15000.0], [["destroyer", "frigate", "gunship", "gunship", "corvette"], 40000.0]]:
		t.fresh()
		var vp := 19
		g.S.worlds[vp].stub = false
		for k in setup[0]:
			cb.spawn(vp, "you", k, Vector2(0, 300))
		g.factions.econ("vharr").credits = 1e7
		var n: int = cb.launch(vp, "vharr", setup[1], cb.raid_origin(vp, "vharr"), true)
		var lost := 0.0
		var lost0 := int(g.S.stats.get("ships_lost", 0))
		var killed0 := int(g.S.stats.get("ships_destroyed", 0))
		var tt := 0.0
		while tt < 240.0 and cb.enemies_present(vp):
			cb.step_world(vp, 0.1, false)
			tt += 0.1
		var mine := 0
		for s in g.S.worlds[vp].warships:
			if str(s.fac) == "you":
				mine += 1
		print("  guard %s vs raid of %s CR (%d ships): %s after %ds, lost %d, killed %d" % [str(setup[0]), g.fmt(setup[1]), n, "held" if not cb.enemies_present(vp) else "overrun", int(tt), int(g.S.stats.get("ships_lost", 0)) - lost0, int(g.S.stats.get("ships_destroyed", 0)) - killed0])

func incursion():
	print("== incursion")
	var eg = g.endgame
	var m: float = 1.0 + eg.ARC_ESCALATION * 0.25
	print("  triggers at escalation %.1f; waves %s CR" % [eg.ARC_ESCALATION, str([g.fmt(25000.0 * m), g.fmt(50000.0 * m), g.fmt(100000.0 * m)])])

# ------------------------------------------------------------ v0.26 economy

## The pay scale, the ladder path and career parity (issues #91, #66).
func economy_v26():
	print("== pay scale (CR per minute of focused work by rank)")
	for r in range(g.pay.RATE.size()):
		print("  rank %d %-7s %6d CR/min  (%s an hour)" % [r, g.pay.RANK_NAMES[r], int(g.pay.RATE[r]), g.fmt(g.pay.RATE[r] * 60.0)])
	print("== combat ladder pay")
	for lr in g.ladder.board_rows():
		print("  rung %d %-16s about %s CR (before travel)" % [int(lr.rung) + 1, str(lr.name), g.fmt(float(lr.pay))])
	for eff in [0.5, 0.6, 0.7]:
		var m := career_path(eff)
		print("  ladder path at %d%% paid time: %s" % [int(eff * 100.0), str(m)])
	for r in range(5):
		var cr := career_rates(r)
		var parts: Array = []
		for k in cr:
			parts.append("%s %.2f" % [k, float(cr[k]) / g.pay.rate(r)])
		print("  rank %d career pay vs RATE: %s" % [r, ", ".join(parts)])
	for hid in [0]:
		t.fresh()
		print("  mining %s at Terra: %d CR/min" % [str(g.db.hull(hid).name), int(mining_rate(hid, 480.0))])

## Hull index of the cheapest hull matching a test.
func cheapest(test: Callable) -> int:
	var best := -1
	for i in range(g.db.data.HULLS.size()):
		var h: Dictionary = g.db.data.HULLS[i]
		if test.call(h) and (best < 0 or float(h.price) < float(g.db.data.HULLS[best].price)):
			best = i
	return best

## A pilot who climbs the combat ladder and spends `eff` of play time on paid
## work. Buys the cheapest WarTech combat hull of each size as the ladder
## asks for it (every owned ship is insured, v0.196), then a capital and the
## Worldbreaker.
## Returns hours at each milestone: first_ship, earned_50k, earned_1m, mid,
## large, capital (the 3.5M Worldbreaker). Uses the live ladder, pay scale
## and hull prices; travel is the board's other-planet bonus (1.35).
func career_path(eff := 0.6) -> Dictionary:
	t.fresh()
	var L = g.ladder
	var buys: Array = []
	for tier in [1, 2, 3]:
		buys.append(cheapest(func(h): return int(h.tier) == tier and float(h.price) > 0.0 and str(h.brand).contains("WarTech")))
	buys.append(cheapest(func(h): return int(h.tier) == 4 and str(h.brand).contains("WarTech")))
	buys.append(cheapest(func(h): return int(h.tier) == 5))
	var names := ["first_ship", "mid", "large", "capital_xl", "capital"]
	var marks := {}
	var tm := 0.0
	var cr := 0.0
	var earned := 0.0
	var bi := 0
	g.S.hull_owned = [g.db.starter]
	while tm < 120.0 * 60.0 and bi < buys.size():
		var price: float = float(g.db.hull(int(buys[bi])).price)     # v0.196: no up-front insurance
		if cr >= price:
			cr -= price
			g.S.hull_owned.append(int(buys[bi]))
			marks[names[bi]] = snappedf(tm / 60.0, 0.01)
			bi += 1
			continue
		var r: int = L.top()
		var rd: Dictionary = L.RUNGS[r]
		var travel := 1.0 if r == 0 else minf(L.TRAVEL_CAP, 1.35)
		var p: float = g.pay.job_pay(L.pay_tier(r), float(rd.minutes) * travel)
		tm += float(rd.minutes) * travel / eff
		cr += p
		earned += p
		L.st().done[r] = int(L.st().done[r]) + 1
		for k in [[50000.0, "earned_50k"], [1000000.0, "earned_1m"]]:
			if earned >= float(k[0]) and not marks.has(k[1]):
				marks[k[1]] = snappedf(tm / 60.0, 0.01)
	return marks

## CR per minute for one round of each career at a rank, from offers the
## game really generates divided by the minutes the job takes a player (the
## constants each module documents; found goods use the estimates noted).
func career_rates(rank: int) -> Dictionary:
	t.fresh()
	var hid: int = g.db.starter
	if rank > 0:
		hid = cheapest(func(h): return float(h.price) > 0.0 and clampi(int(h.tier), 1, 4) == rank)
	g.S.hull_owned = [g.db.starter, hid]
	g.S.hull_id = hid
	g.ship.compute()
	var out := {}
	# combat: the ladder rung paid at this rank (the warlord hunt from rank 3)
	var L = g.ladder
	var rung: int = [0, 2, 3, 4, 4][rank]
	var rd: Dictionary = L.RUNGS[rung]
	out.combat = g.pay.job_pay(L.pay_tier(rung), float(rd.minutes) * 1.35) / (float(rd.minutes) * 1.35)
	# merc bounty and escort, rescue, cargo hauling: offers from the modules
	# (v0.48: the board's offers at your own tier; tiers.gd)
	var bsum := 0.0
	var bmin := 0.0
	var at := mini(g.pay.flying_rank(), 4)
	# v0.60: bounties go where their tier's danger lives; map the galaxy so
	# the far Outer Rim is on offer to a late-game pilot
	for si in range(g.db.systems.size()):
		g.galaxy.reveal(si, 1)
	for k in range(8):
		g.merc.st().offers.erase(str(int(g.S.current)))
		for o in g.merc.offers(int(g.S.current)):
			if str(o.kind) in ["escort", "bounty"] and int(o.get("tier", at)) == at:
				bsum += float(o.pay)
				bmin += (g.merc.ESCORT_MIN if str(o.kind) == "escort" else g.merc.BOUNTY_MIN) * (1.0 + 0.05 * minf(10.0, g.db.rank(int(o.wi)))) * (1.0 + 0.08 * at)
	out.bounty = bsum / maxf(0.1, bmin)
	# (v0.60: rescue calls at your own tier too)
	var rsum := 0.0
	var rmin := 0.0
	for k in range(10):
		g.roles.st().offers.erase(str(int(g.S.current)))
		for o in g.roles.offers(int(g.S.current)):
			if int(o.get("tier", at)) != at:
				continue
			rsum += float(o.pay)
			rmin += (g.roles.RESCUE_MIN + g.roles.RESCUE_PER * int(o.n)) * (1.0 + 0.1 * at) * (1.0 + 0.04 * minf(10.0, g.db.rank(int(o.wi))))
	out.rescue = rsum / maxf(0.1, rmin)
	var M = g.merchant
	var hsum := 0.0
	var hmin := 0.0
	for k in range(6):
		var o: Dictionary = M.make_offer(0, 1)
		hsum += float(o.pay) / float(M.TWIST_PAY[str(o.twist)])
		hmin += M.HAUL_MIN + M.HAUL_HOP * int(o.hops)
	out.hauling = hsum / maxf(0.1, hmin)
	# board missions at the tier this rank opens (salvage and prospecting)
	var bt: int = mini(rank, 2)
	out.board = g.pay.job_pay(bt, g.jobs.MINUTES.salvage * 1.35) / (g.jobs.MINUTES.salvage * 1.35)
	# found goods: a derelict hulk (3 parts, 40% black box) is about 3 minutes
	# of flying and cutting; a scanner signal about 1.2 minutes to reach and
	# resolve; a fenced Clan stash (12 units at average street price) about 5
	# minutes of fighting plus the run to a black market
	var S2 = g.salvage
	var parts := 0.0
	for k in S2.PARTS:
		parts += float(S2.PARTS[k].value)
	var hulk: float = (parts / S2.PARTS.size() * 3.0 + S2.BLACK_BOX_VALUE * S2.BLACK_BOX_CHANCE) * g.pay.found_mult()
	out.salvage = hulk / 3.0
	var sig := 0.0
	for k in g.explore.SIGNALS:
		sig += float(g.explore.SIGNALS[k].value)
	out.explore = sig / g.explore.SIGNALS.size() * g.pay.found_mult() / 1.2
	var C = g.contraband
	var street := 0.0
	for k in ["starsalt", "driftmoss", "burnrush"]:
		street += float(C.GOODS[k].price)
	out.smuggling = street / 3.0 * 12.0 * g.pay.found_mult() / 5.0
	# on-foot contracts at the top tier this rank opens (legal clear job)
	var G = g.ground
	var gt := 1
	for t2 in range(2, G.MAX_TIER + 1):
		if rank >= int(G.RANK_NEED[t2]) and (t2 < G.MAX_TIER or rank >= 4):     # Elite: proven late-game pilots
			gt = t2
	out.ground = G.pay_for(gt) / float(G.MINUTES[gt])
	return out

## Real mining: a bot flies the hull at Terra for `secs`; returns the base
## value of the ore it delivered per minute (sold or kept as stock), so
## level-ups and milestones paid on the way don't count.
func mining_rate(hid: int, secs: float) -> float:
	if not g.S.hull_owned.has(hid):
		g.S.hull_owned.append(hid)
	g.S.hull_id = hid
	g.ship.compute()
	var e0 := float(g.S.stats.get("ore_value", 0.0))
	var sold := 0.0
	var dt := 1.0 / 20.0
	g.settings.assist = true
	for k in range(int(secs / dt)):
		var st: Dictionary = g.ship.st
		var full: bool = g.total(g.S.cargo) >= int(st.cap)
		var target := Vector2.ZERO
		var loose: Dictionary = g.rocks.nearest(0, g.S.player, 600.0, Callable(), true)
		if not full:
			if not loose.is_empty():
				target = loose.p
			else:
				var r: Dictionary = g.rocks.nearest(0, g.S.player, 6000.0, func(x): return not x.has("layers"))
				target = r.p if not r.is_empty() else Vector2.ZERO
		var to: Vector2 = target - g.S.player
		g.input_dir = to.normalized() if to.length() > (40.0 if full or not loose.is_empty() else 70.0) else Vector2.ZERO
		g.bot_fire = not full and loose.is_empty()
		if g.input_dir != Vector2.ZERO:
			g.S.facing = to.angle()
		g.sim_step(dt)
		# v0.173: money ore only sells at a station; back at the hub, what the
		# drop-off left aboard counts as sold (the station run isn't timed)
		if g.total(g.S.cargo) > 0 and g.industry.in_drop_zone(g.fleet.dropoff(g.world(), g.S.player), g.S.player):
			for i in range(g.S.cargo.size()):
				sold += float(g.db.res(i).value) * int(g.S.cargo[i])
				g.S.cargo[i] = 0
	g.input_dir = Vector2.ZERO
	g.bot_fire = false
	return (float(g.S.stats.get("ore_value", 0.0)) - e0 + sold) / (secs / 60.0)
