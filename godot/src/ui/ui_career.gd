extends RefCounted
## Career windows for the rework: the Trade terminal (commodities, cargo
## contracts, price data) and the Pilot record (combat loadout,
## law, contraband, plots, salvage and exploration). Built with ui.gd's
## helpers; the data lives in merchant.gd, pilot.gd, law.gd and friends.

var g

func _init(game):
	g = game

func _age(t: float) -> String:
	if t < 90.0:
		return "%ds ago" % int(t)
	if t < 5400.0:
		return "%dm ago" % int(t / 60.0)
	return "%dh ago" % int(t / 3600.0)

# ------------------------------------------------------------ trade terminal

func build_trade(body: VBoxContainer):
	var ui = g.ui
	var m = g.merchant
	var si: int = m.here_si()
	var at: bool = m.docked()
	var sname: String = g.universe.station_name(si)
	body.add_child(ui.wrap_lbl("Buy where a station produces, sell where it consumes. Every station holds real stock: buying it out runs the price up, filling its store runs it down, and both drift back over time. What you know about other stations is only as fresh as your last visit.", 8, ui.C_DIM, 620))
	body.add_child(ui.header("%s  //  freight %d/%d  //  %s" % [sname.to_upper(), m.used(), m.hold_cap(), "DOCKED" if at else "NOT DOCKED: fly to the station hub to trade"]))
	var ev: String = m.event_text(si)
	if ev != "":
		body.add_child(ui.lbl("Station event: " + ev, 8, ui.C_GOLD))
	var cat := ""
	for k in m.ORDER:
		var bp: float = m.buy_price(si, k)
		var sp: float = m.sell_price(si, k)
		var have := int(m.st().hold.get(k, 0))
		if bp <= 0.0 and sp <= 0.0 and have == 0:
			continue
		# task 8.1: goods grouped by tier, each with the station's stock
		var kc := str(m.GOODS[k].get("cat", ""))
		if kc != cat:
			cat = kc
			body.add_child(ui.lbl(cat.to_upper(), 7, ui.C_CYAN))
		var name_l: Label = ui.lbl(str(m.GOODS[k].name), 8, ui.C_TEXT)
		name_l.custom_minimum_size.x = 150
		var stx: String = g.market.stock_text(si, k)
		var info: Label = ui.lbl(("sells %s" % g.fmt(bp) if bp > 0.0 else "") + ("   buys %s" % g.fmt(sp) if sp > 0.0 else "") + ("   (%s)" % stx if stx != "" else "") + ("   hold %d" % have if have > 0 else ""), 8, ui.C_DIM)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var row: HBoxContainer = ui.hbox([name_l, info])
		if bp > 0.0:
			var dry: bool = g.market.stock(si, k) < 1.0
			row.add_child(ui.btn("Buy 10", func(): m.buy(k, 10), not at or m.room() <= 0 or dry, "Sold out" if dry else "", 8))
			row.add_child(ui.btn("Fill", func(): m.buy(k, m.room()), not at or m.room() <= 0 or dry, "Sold out" if dry else "", 8))
		if sp > 0.0 and have > 0:
			var full: bool = g.market.room(si, k) <= 0
			row.add_child(ui.btn("Sell all", func(): m.sell(k, have), not at or full, "The station's store is full" if full else "", 8))
		body.add_child(row)
		# plan step 5: why a good is short here, from the live sim
		var cz: String = g.market.cause(si, k)
		if cz != "":
			body.add_child(ui.lbl("      Why: " + cz, 7, ui.C_GOLD))
	# v0.173: mined ore sells only on a station market; stage 2 of the UI
	# overhaul moved the selling to the bay's cargo screen (prices shown here)
	var ind = g.industry
	if ind.hold_ore() > 0:
		body.add_child(ui.lbl("MINED ORE", 7, ui.C_CYAN))
		for i in range(g.S.cargo.size()):
			var n := int(g.S.cargo[i])
			if n <= 0:
				continue
			var lock: String = ind.hold_lock(i) if at else "Dock to sell"
			var ore_l: Label = ui.lbl(str(g.db.res(i).name), 8, ui.C_TEXT)
			ore_l.custom_minimum_size.x = 150
			var ore_i: Label = ui.lbl(("buys %s" % g.fmt(ind.hold_price(i)) if lock == "" else lock) + "   hold %d" % n, 8, ui.C_DIM)
			ore_i.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var ore_row: HBoxContainer = ui.hbox([ore_l, ore_i])
			# UI overhaul stage 2: ore sells from the cargo screen at your bay
			ore_row.add_child(ui.lbl("Sell at your bay", 7, ui.C_DIM))
			body.add_child(ore_row)
	var hv: float = m.hold_value()
	if hv > 0.0:
		var ins: float = float(m.st().insured)
		body.add_child(ui.hbox([ui.lbl("Cargo value %s CR%s" % [g.fmt(hv), ("  //  insured for %s" % g.fmt(ins)) if ins > 0.0 else ""], 8, ui.C_TEXT),
			ui.btn("Insure cargo: %s CR" % g.fmt(roundf(hv * m.INSURE_RATE)), func(): m.insure(), ins >= hv or m.insure_lock() != "", m.insure_lock() if m.insure_lock() != "" else "Pays out 80% of the value if your ship is destroyed", 8)]))
	# contracts
	body.add_child(ui.header("Cargo contracts"))
	for j in m.st().jobs:
		var tl: float = m.time_left(j)
		body.add_child(ui.lbl("ACTIVE: %d %s to %s  //  %s CR%s" % [int(j.n), m.goods_name(str(j.res)), g.universe.station_name(int(j.to)), g.fmt(m.payout(j)), ("  //  %ds left" % int(tl)) if tl < INF else ""], 8, ui.C_GOOD))
	if at:
		if m.offers(si).is_empty():
			body.add_child(ui.lbl("No station within reach is short of what %s makes right now." % g.universe.station_name(si), 8, ui.C_DIM))
		for o in m.offers(si):
			var tw: String = str(m.TWIST_TEXT[o.twist])
			var inf: VBoxContainer = ui.vbox([ui.lbl("%d %s to %s (%d jumps)" % [int(o.n), m.goods_name(str(o.res)), g.universe.station_name(int(o.to)), int(o.hops)], 8, ui.C_TEXT),
				ui.lbl("%s CR%s" % [g.fmt(float(o.pay)), ("  //  " + tw) if tw != "" else ""], 8, ui.C_GOLD if tw != "" else ui.C_DIM)])
			if m.need_text(o) != "":
				inf.add_child(ui.wrap_lbl(m.need_text(o), 8, ui.C_DIM, 520))
			if str(o.twist) == "smuggle" and g.get("smuggling") != null:
				inf.add_child(ui.wrap_lbl(g.smuggling.run_text(o), 8, ui.C_DIM, 520))
			inf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			body.add_child(ui.hbox([inf, ui.btn("Accept", func(): m.accept(int(o.id)), (m.smuggle_room() if str(o.twist) == "smuggle" else m.room()) < int(o.n), "", 8)]))
	else:
		body.add_child(ui.lbl("Dock at a station to see its contract board.", 8, ui.C_DIM))
	# price data
	body.add_child(ui.header("Price data"))
	for s2 in range(g.db.systems.size()):
		var kn: Dictionary = m.known(s2)
		if kn.is_empty():
			continue
		var best_b := ""
		var best_s := ""
		for k in m.ORDER:
			var pr: Array = kn.prices.get(k, [0.0, 0.0])
			if float(pr[0]) > 0.0:
				best_b += "%s %s  " % [str(m.GOODS[k].name).split(" ")[-1], g.fmt(float(pr[0]))]
			if float(pr[1]) > 0.0:
				best_s += "%s %s  " % [str(m.GOODS[k].name).split(" ")[-1], g.fmt(float(pr[1]))]
		var col: Color = ui.C_DIM if kn.stale else ui.C_TEXT
		body.add_child(ui.lbl("%s  (%s%s)" % [g.universe.station_name(s2), _age(float(kn.age)), ", stale" if kn.stale else ""], 8, ui.C_CYAN))
		body.add_child(ui.wrap_lbl("Sells: " + best_b + "\nBuys: " + best_s, 8, col, 620))

# ------------------------------------------------------------- pilot record

func build_career(body: VBoxContainer):
	var ui = g.ui
	var pl = g.pilot
	var law = g.law
	body.add_child(ui.header("Ship and loadout"))
	body.add_child(ui.lbl(pl.hud_line(), 8, ui.C_TEXT))
	body.add_child(ui.wrap_lbl("Power: 1 weapons, 2 shields, 3 engines, 4 balance. 5 fires a missile once the lock ring turns red, 6 drops flares, 7 toggles weapons free (firing on lawful ships is a crime), 8 pings the scanner.", 8, ui.C_DIM, 620))
	var rc: float = pl.repair_cost()
	if rc > 0.0:
		body.add_child(ui.btn("Full station repair: %s CR" % g.fmt(rc), func(): pl.repair_all(), not g.fuel.at_station(), "Dock at a station to repair", 8))
		body.add_child(ui.wrap_lbl("Or walk to the damage aboard your ship in the hangar and fix each spot yourself for 60% of its share.", 8, ui.C_DIM, 620))
	var hid := int(g.S.hull_id)
	var hn: String = g.db.hull(hid).name
	if g.purchases.insured(hid):
		body.add_child(ui.lbl("%s: insured. The stock-up (missiles, flares, cargo, crew) is still lost if it goes down." % hn, 8, ui.C_DIM))
	else:
		body.add_child(ui.btn("Insure the %s: %s CR (lost for good if destroyed uninsured)" % [hn, g.fmt(g.purchases.insure_fee(hid))], func(): g.purchases.insure(hid); ui.refresh(), not g.fuel.at_station(), "Dock at a station to buy insurance", 8))
	if not g.ship.guns(true).is_empty():
		var idle := 0
		for c in pl.turret_crew():
			if str(c.by) == "idle":
				idle += 1
		if pl.rented():
			body.add_child(ui.lbl("Robot pilots are manning your other turrets until you dock", 8, ui.C_CYAN))
		elif idle > 0:
			body.add_child(ui.btn("Rent robot turret pilots for %d turret%s: %s CR (until you next dock)" % [idle, "" if idle == 1 else "s", g.fmt(g.ship.crew_fee())], func(): pl.rent_crew(); ui.refresh(), not g.fuel.at_station(), "Dock at a station to hire turret pilots", 8))
	build_companions(body)
	body.add_child(ui.lbl("Deaths %d  //  sites cleared %d" % [int(pl.st().deaths), int(pl.st().get("sites_cleared", 0))], 8, ui.C_DIM))
	body.add_child(ui.header("Law"))
	var any := false
	for k in law.st().wanted:
		any = true
		body.add_child(ui.lbl("Wanted %d in %s" % [int(law.st().wanted[k]), g.galaxy.sys(int(k)).name], 8, ui.C_BAD))
	for k in law.st().fines:
		any = true
		body.add_child(ui.lbl("Fines %s CR in %s (paid when you dock there)" % [g.fmt(float(law.st().fines[k].amount)), g.galaxy.sys(int(k)).name], 8, ui.C_GOLD))
	for ln in law.wide_lines():
		any = true
		body.add_child(ui.lbl(str(ln[0]), 8, ui.C_BAD if ln[1] else ui.C_GOLD))
	if not any:
		body.add_child(ui.lbl("Clean record.", 8, ui.C_GOOD))
	if law.bounty_on_you() > 0.0:
		body.add_child(ui.lbl("Bounty on your head: %s CR. Hunters will come." % g.fmt(law.bounty_on_you()), 8, ui.C_BAD))
	body.add_child(ui.lbl("Sentences served %d  //  escapes %d" % [int(law.st().served), int(law.st().escapes)], 8, ui.C_DIM))
	var cb = g.contraband
	if cb.total() > 0:
		body.add_child(ui.header("Contraband"))
		for where in ["hold", "hidden", "ghost"]:
			for k in cb.st()[where]:
				var wn: String = {"hidden": "shielded", "ghost": "hidden hold" if cb.hidden_hold_cap() > 0 else "hidden hold, but this ship has none: scans see it"}.get(where, "open hold")
				body.add_child(ui.lbl("%s x%d  (%s)" % [str(cb.GOODS[k].name), int(cb.st()[where][k]), wn], 8, ui.C_TEXT))
		body.add_child(ui.lbl("Sell at a black market: Gallows Rock or a Clan station.", 8, ui.C_DIM))
	build_plots(body)
	build_merc(body)
	build_roles(body)
	for extra in ["base", "home", "flagship", "plots", "salvage", "explore", "merc", "outlaws", "gevents", "roles", "crafting", "travel_events"]:
		var mod = g.get(extra)
		if mod != null and mod.has_method("career_lines"):
			var lines: Array = mod.career_lines()
			if not lines.is_empty():
				body.add_child(ui.header(str(lines[0])))
				for i in range(1, lines.size()):
					body.add_child(ui.lbl(str(lines[i]), 8, ui.C_TEXT))

## Companion bots: your follower on foot, their crew jobs aboard (gunner,
## engineer, co-pilot) and upgrade chips.
func build_companions(body: VBoxContainer):
	var ui = g.ui
	var cm = g.companions
	if cm == null:
		return
	body.add_child(ui.header("Companions  %d/%d" % [cm.owned().size(), cm.MAX_BOTS]))
	if cm.owned().is_empty():
		body.add_child(ui.wrap_lbl("Companion bots follow you on foot and work aboard for free: as a gunner, an engineer who patches systems mid-fight, or a co-pilot who takes the helm and the flares. Buy one at BOLT & BEEP on any station's Promenade (Tink %s, Rollo %s, Glim %s CR)." % [g.fmt(cm.KINDS.tink.price), g.fmt(cm.KINDS.rollo.price), g.fmt(cm.KINDS.glim.price)], 8, ui.C_DIM, 620))
		return
	var ts: Array = g.ship.guns(true)
	var tm: Array = cm.turret_map()
	var crew: Array = g.pilot.turret_crew()
	if not ts.is_empty():
		var parts: Array = []
		for i in range(ts.size()):
			var who := "idle"
			if int(tm[i]) >= 0:
				who = str(cm.by_id(int(tm[i])).name)
			elif str(crew[i].by) == "rent":
				who = "rented"
			parts.append("%d %s: %s" % [i + 1, str(ts[i]), who])
		body.add_child(ui.lbl("Turrets  //  " + "   ".join(parts), 8, ui.C_TEXT))
	else:
		body.add_child(ui.lbl("This ship has no turrets for your bots to crew.", 8, ui.C_DIM))
	var en: Dictionary = cm.engineer()
	var cpb: Dictionary = cm.copilot()
	body.add_child(ui.lbl("Stations  //  Engineer: %s   Co-pilot: %s" % [str(en.get("name", "none")), str(cpb.get("name", "none"))], 8, ui.C_TEXT))
	body.add_child(ui.wrap_lbl("Engineers patch damaged systems in flight, failed ones first, up to %d%% (the rest is a hangar job). A co-pilot lets you leave the seat with hostiles close and drops flares when a missile closes in." % int(cm.FIELD_CAP * 100.0), 8, ui.C_DIM, 620))
	for b in cm.owned():
		var bid := int(b.id)
		var nm: Label = ui.lbl("%s  (%s)" % [str(b.name), str(cm.kind_of(b).get("name", ""))], 8, ui.C_CYAN if bid == int(cm.st().active) else ui.C_TEXT)
		nm.custom_minimum_size.x = 130
		var inf: Label = ui.lbl(cm.status(b), 8, ui.C_DIM)
		inf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var row: HBoxContainer = ui.hbox([nm, inf])
		var act: bool = bid == int(cm.st().active)
		row.add_child(ui.btn("Following" if act else "Follow me", func(): cm.set_active(bid); ui.refresh(), act, "Your active follower on foot", 8))
		var job: String = cm.job_of(b)
		row.add_child(ui.btn("Gunner", func(): cm.assign_job(bid, "gunner"); ui.refresh(), job == "gunner" or ts.is_empty() or cm.free_turrets().is_empty(), "Crews a free turret on this ship", 8))
		row.add_child(ui.btn("Engineer", func(): cm.assign_job(bid, "engineer"); ui.refresh(), job == "engineer", "Patches damaged systems in flight", 8))
		row.add_child(ui.btn("Co-pilot", func(): cm.assign_job(bid, "copilot"); ui.refresh(), job == "copilot", "Takes the helm and drops flares against missiles", 8))
		row.add_child(ui.btn("Off duty", func(): cm.unassign(bid); ui.refresh(), job == "" and int(b.get("hull", -1)) < 0, "No job aboard", 8))
		var cp: float = cm.chip_price(b)
		row.add_child(ui.btn("Chip: %s CR" % g.fmt(cp) if cp > 0.0 else "Chips maxed", func(): cm.buy_chip(bid); ui.refresh(), cp <= 0.0 or float(g.S.credits) < cp, "Better at every job: +10% aim, faster repairs, quicker flares", 8))
		body.add_child(row)
	var fn := "Nobody"
	if not cm.active().is_empty():
		fn = str(cm.active().name)
	body.add_child(ui.btn("Stop following (%s)" % fn, func(): cm.set_active(-1); ui.refresh(), cm.active().is_empty(), "No bot follows you on foot", 8))

func build_plots(body: VBoxContainer):
	var ui = g.ui
	var pp = g.plots
	var wi := int(g.S.current)
	body.add_child(ui.header("Plots at %s" % str(g.db.planets[wi].name)))
	body.add_child(ui.wrap_lbl("Fly through a plot in the ring to survey it. A plot a faction holds is its concession: buy a licence (or take a mining contract) to mine it by right, or it is unlicensed mining. Deposits wear as they are mined and recover over a few hours; a worked plot yields less of its grade.", 8, ui.C_DIM, 620))
	for k in range(g.claims.SECTORS):
		var own: String = g.claims.owner(wi, k)
		var who := "home" if own == g.claims.PLAYER else ("free" if own == "" else str(g.factions.def(own).get("short", own)) + " concession")
		var rights := ""
		if not pp.contract_on(wi, k).is_empty():
			rights = "contract"
		elif pp.licensed(wi, k):
			rights = "licensed %d min" % int(pp.licence_left(wi, k) / 60.0)
		var cind := "  CINDRITE" if pp.surveyed(wi, k) and pp.cindrite(wi, k) else ""
		var rich := "  deposit %d%%" % int(roundf(pp.richness(wi, k) * 100.0)) if pp.wear(wi, k) >= 0.01 else ""
		var info: Label = ui.lbl("Plot %d  grade %s  %s%s%s  %s" % [k + 1, pp.known_grade(wi, k), who, cind, rich, rights], 8, ui.C_TEXT)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var row: HBoxContainer = ui.hbox([info])
		if pp.concession(wi, k):
			var kk := k
			var lock: String = pp.licence_lock(wi, k)
			row.add_child(ui.btn(("Renew" if pp.licensed(wi, k) else "Licence") + ": %s CR" % g.fmt(pp.licence_fee(wi, k)), func(): pp.buy_licence(wi, kk); ui.refresh(), lock != "", lock if lock != "" else "Mine this plot by right for %d hours" % int(pp.LIC_TIME / 3600.0), 8))
		body.add_child(row)
	body.add_child(ui.header("Mining contracts"))
	for o in pp.offers(wi):
		body.add_child(ui.hbox([ui.lbl("Mine %d units in plot %d  //  %s CR" % [int(o.n), int(o.k) + 1, g.fmt(float(o.pay))], 8, ui.C_TEXT), ui.btn("Accept", func(): pp.accept(int(o.id)), false, "", 8)]))
	var bs = g.base
	body.add_child(ui.header("Hauler and crew"))
	body.add_child(ui.wrap_lbl("Away from your base (%s), ore goes home by hauler. Mining contracts supply one; otherwise rent one here. Fly close and press F to tip your hold into it. Outside Secured space raiders go after it." % str(g.db.planets[bs.base_wi()].name), 8, ui.C_DIM, 620))
	var h: Dictionary = bs.hauler()
	var lock: String = bs.hauler_lock()
	var hrow: HBoxContainer = ui.hbox([ui.lbl(("Hauler %d/%d" % [bs.hold_n(h), bs.HAUL_CAP]) if not h.is_empty() else (lock if lock != "" else "No hauler here"), 8, ui.C_TEXT)])
	hrow.add_child(ui.btn("Rent: %s CR" % g.fmt(bs.rent_cost()), func(): bs.call_hauler(false), lock != "" or float(g.S.credits) < bs.rent_cost(), "A hauler and crew for this run", 8))
	hrow.add_child(ui.btn("Send home", func(): bs.send_home(h), h.is_empty() or bs.hold_n(h) == 0, "Fly the load to your base", 8))
	body.add_child(hrow)
	# your own vehicles: parked at the base until you bring them on a run
	var fl = g.fleet
	body.add_child(ui.header("Mining wing"))
	body.add_child(ui.wrap_lbl("Your vehicles stay parked at your base and earn nothing on their own. Bring some along for a run: they fly out to you, mine and haul around you, and go home when you send them. Wing %d/%d." % [fl.wing().size(), fl.wing_size()], 8, ui.C_DIM, 620))
	var pc: Dictionary = fl.parked_counts()
	if pc.is_empty():
		body.add_child(ui.lbl("No vehicles parked at your base", 8, ui.C_DIM))
	for k in pc:
		var kk := int(k)
		var full: bool = fl.wing().size() >= fl.wing_size()
		body.add_child(ui.hbox([ui.lbl("%s ×%d parked" % [str(g.db.unit(kk).name), int(pc[k])], 8, ui.C_TEXT),
			ui.btn("Bring 1", func(): fl.hire(kk, 1), full, "", 8),
			ui.btn("Bring all", func(): fl.hire(kk, 99), full, "", 8)]))
	body.add_child(ui.btn("Send the wing home (%d)" % fl.wing().size(), func(): fl.send_wing_home(), fl.wing().is_empty(), "", 8))

func build_merc(body: VBoxContainer):
	var ui = g.ui
	var mc = g.merc
	var wi := int(g.S.current)
	body.add_child(ui.header("Mercenary board"))
	body.add_child(ui.wrap_lbl("Escorts and bounties pay on completion. Key 9 interdicts a passing trader (piracy in lawful space); disable it and fly over to board.", 8, ui.C_DIM, 620))
	for o in mc.offers(wi):
		body.add_child(ui.hbox([ui.lbl(mc.describe(o).capitalize(), 8, ui.C_TEXT), ui.btn("Accept", func(): mc.accept(int(o.id)), false, "", 8)]))
	var full: bool = mc.st().wing.size() >= mc.WING_MAX
	body.add_child(ui.hbox([ui.lbl("Wingmen %d/%d  (%s CR a minute each)" % [mc.st().wing.size(), mc.WING_MAX, g.fmt(mc.WING_WAGE)], 8, ui.C_TEXT),
		ui.btn("Hire: %s CR" % g.fmt(mc.WING_HIRE), func(): mc.hire_wingman(), full or float(g.S.credits) < mc.WING_HIRE, "", 8),
		ui.btn("Dismiss", func(): mc.dismiss_wingmen(), mc.st().wing.is_empty(), "", 8)]))

## Dropship crew (Harrow) and rescue calls (pay more in a Lifeline).
func build_roles(body: VBoxContainer):
	var ui = g.ui
	var rl = g.roles
	var wi := int(g.S.current)
	body.add_child(ui.header("Dropship crew"))
	body.add_child(ui.wrap_lbl("A ship with a crew bay (the Harrow seats %d) brings hired crew into on-foot contracts. They follow you, take cover and shoot; revive anyone who goes down with E. %s CR each per mission." % [4, g.fmt(rl.SQUAD_FEE)], 8, ui.C_DIM, 620))
	var lock: String = rl.hire_lock()
	body.add_child(ui.hbox([ui.lbl("Crew %d/%d" % [rl.squad().size(), rl.seats()], 8, ui.C_TEXT),
		ui.btn("Hire: %s CR" % g.fmt(rl.SQUAD_FEE), func(): rl.hire(); ui.refresh(), lock != "", lock, 8)]))
	body.add_child(ui.header("Rescue calls"))
	body.add_child(ui.wrap_lbl("Pick up stranded pilots and escape pods, then dock at any station to deliver them. A ship with a med bay (the Lifeline) earns %d%% more." % int((rl.LIFELINE_BONUS - 1.0) * 100.0), 8, ui.C_DIM, 620))
	if g.fuel.at_station():
		for o in rl.offers(wi):
			body.add_child(ui.hbox([ui.lbl(rl.describe(o).left(1).to_upper() + rl.describe(o).substr(1), 8, ui.C_TEXT), ui.btn("Accept", func(): rl.accept(int(o.id)); ui.refresh(), false, "", 8)]))
	else:
		body.add_child(ui.lbl("Dock at a station to see its rescue calls.", 8, ui.C_DIM))
