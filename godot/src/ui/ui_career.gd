extends RefCounted
## Career windows for the rework: the Trade terminal (commodities, cargo
## contracts, price data) and the Pilot record (ship state,
## career totals and mining plots; jobs, crew and law have their own pages). Built with ui.gd's
## helpers; the data lives in merchant.gd, pilot.gd, law.gd and friends.

const Style := preload("res://src/ui/ui_style.gd")
const Page := preload("res://src/ui/page_kit.gd")
const GOOD_ICONS := {"water": "drop", "bulkore": "ore", "volatiles": "cloud", "biomass": "leaf", "food": "food", "coolant": "canister",
	"alloys": "ingot", "plating": "shield", "parts": "gear", "meds": "rescue", "textiles": "cloth", "cores": "chip"}
const CAT_COL := {"raw": "#9fd0c0", "processed": "#ffb35c", "manufactured": "#7fb2ff"}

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
	body.add_child(Page.intro(ui, "Buy where a good is made, sell where it is used. Prices follow each station's real stock."))
	body.add_child(ui.header(sname))
	var used: int = m.used()
	body.add_child(Page.tiles(ui, [["HOLD", "%d / %d" % [used, m.hold_cap()], float(used) / maxf(1.0, float(m.hold_cap())), Style.CYAN],
		["CARGO VALUE", g.fmt(m.hold_value()) + " CR", -1.0, Style.GOLD],
		["DOCKING", "Docked" if at else "Not docked", -1.0, Style.GOOD if at else Style.BAD]], 140.0))
	if not at:
		body.add_child(ui.lbl("Fly to the station hub to trade.", 8, Style.DIM))
	var ev: String = m.event_text(si)
	if ev != "":
		body.add_child(ui.lbl("Station event: " + ev, 8, ui.C_GOLD))
	_deals(body)
	# v0.173: mined ore sells only on a station market; stage 2 of the UI
	# overhaul moved the selling to the bay's cargo screen (prices shown here)
	var ind = g.industry
	if ind.hold_ore() > 0:
		body.add_child(ui.header("Mined ore aboard"))
		if at:
			body.add_child(ui.lbl("Refine it here: fewer units that sell for more. Quick wastes half of it, slow a third.", 8, ui.C_DIM))
		var og := Page.grid(ui, 240.0, 5)
		body.add_child(og)
		for i in range(g.S.cargo.size()):
			var n := int(g.S.cargo[i])
			if n <= 0:
				continue
			var lock: String = ind.hold_lock(i) if at else "Dock to sell"
			og.add_child(Page.card(ui, Page.cell_w(og), {"icon": "ore", "col": Color(str(g.db.res(i).get("color", "#9fb4c8"))), "title": str(g.db.res(i).name), "tag": "×%d" % n,
				"sub": "Sell at your bay" if lock == "" else lock, "chips": ([["%s CR each" % g.fmt(ind.hold_price(i)), Style.GOLD]] if lock == "" else []) + ([["%d refined" % int(g.refinery.refined(i).n), Style.GOOD]] if int(g.refinery.refined(i).n) > 0 else []),
				"acts": _refine_acts(i) if at else []}))
	_batches(body)
	# task 8.1: goods grouped by tier, each with the station's stock
	var cat := ""
	var gr: GridContainer = null
	for k in m.ORDER:
		if m.buy_price(si, k) <= 0.0 and m.sell_price(si, k) <= 0.0 and int(m.st().hold.get(k, 0)) == 0:
			continue
		var kc := str(m.GOODS[k].get("cat", ""))
		if kc != cat or gr == null:
			cat = kc
			body.add_child(ui.header(cat.capitalize() + " goods"))
			gr = Page.grid(ui, 300.0, 4)
			body.add_child(gr)
		gr.add_child(_good_card(k, si, at, Page.cell_w(gr)))
	var hv: float = m.hold_value()
	if hv > 0.0:
		var ins: float = float(m.st().insured)
		body.add_child(ui.hbox([ui.lbl("Insured for %s CR" % g.fmt(ins) if ins > 0.0 else "Cargo not insured", 8, ui.C_TEXT),
			ui.btn("Insure cargo: %s CR" % g.fmt(roundf(hv * m.INSURE_RATE)), func(): m.insure(), ins >= hv or m.insure_lock() != "", m.insure_lock() if m.insure_lock() != "" else "Pays out 80% of the value if your ship is destroyed", 8)]))
	# contracts
	body.add_child(ui.header("Cargo contracts"))
	var cg := Page.grid(ui, 380.0, 3)
	var cw := Page.cell_w(cg)
	for j in m.st().jobs:
		var tl: float = m.time_left(j)
		cg.add_child(Page.card(ui, cw, {"icon": GOOD_ICONS.get(str(j.res), "crate"), "col": Style.GOOD, "title": "%d %s" % [int(j.n), m.load_name(j)], "tag": g.fmt(m.payout(j)) + " CR", "tag_col": Style.GOLD,
			"sub": "To %s" % g.universe.station_name(int(j.to)), "chips": [["ACTIVE", Style.GOOD]] + ([["%ds left" % int(tl), Style.BAD if tl < 60.0 else Style.GOLD]] if tl < INF else [])}))
	if at:
		for o in m.offers(si):
			var tw: String = str(m.TWIST_TEXT[o.twist])
			var lines: Array = []
			if m.need_text(o) != "":
				lines.append([m.need_text(o), Style.DIM])
			if str(o.twist) == "smuggle" and g.get("smuggling") != null:
				lines.append([g.smuggling.run_text(o), Style.DIM])
			var no_room: bool = (m.smuggle_room() if str(o.twist) == "smuggle" else m.room()) < int(o.n)
			cg.add_child(Page.card(ui, cw, {"icon": GOOD_ICONS.get(str(o.res), "crate"), "title": "%d %s" % [int(o.n), m.load_name(o)], "tag": g.fmt(float(o.pay)) + " CR", "tag_col": Style.GOLD,
				"sub": "To %s" % g.universe.station_name(int(o.to)), "lines": lines,
				"chips": [["%d jump%s" % [int(o.hops), "" if int(o.hops) == 1 else "s"], Style.CYAN]] + ([[tw, Style.GOLD]] if tw != "" else []),
				"acts": [ui.btn("Accept", func(): m.accept(int(o.id)), no_room, "Not enough room in the hold" if no_room else "", 8)]}))
	if cg.get_child_count() > 0:
		body.add_child(cg)
	else:
		cg.free()
	if not at:
		body.add_child(ui.lbl("Dock at a station to see its contract board.", 8, ui.C_DIM))
	elif m.offers(si).is_empty():
		body.add_child(ui.lbl("No station within reach is short of what %s makes right now." % g.universe.station_name(si), 8, ui.C_DIM))
	# price data
	body.add_child(ui.header("Price data"))
	var pg := Page.grid(ui, 380.0, 3)
	body.add_child(pg)
	for s2 in range(g.db.systems.size()):
		var kn: Dictionary = m.known(s2)
		if kn.is_empty():
			continue
		var chips: Array = []
		for side in [0, 1]:
			for k in m.ORDER:
				var pr := float((kn.prices.get(k, [0.0, 0.0]) as Array)[side])
				if pr > 0.0:
					chips.append(["%s %s %s" % ["Sells" if side == 0 else "Buys", str(m.GOODS[k].name).split(" ")[-1], g.fmt(pr)], Style.DIM if kn.stale else (Style.CYAN if side == 0 else Style.GOLD)])
		pg.add_child(Page.card(ui, Page.cell_w(pg), {"icon": "exchange", "px": Vector2(40, 40), "dim": bool(kn.stale), "title": g.universe.station_name(s2), "tag": _age(float(kn.age)) + (", stale" if kn.stale else ""), "tag_col": Style.DIM, "chips": chips}))

## What is worth flying for right now (careers/deals.gd).
func _deals(body: VBoxContainer):
	var ui = g.ui
	var m = g.merchant
	var here: int = m.here_si()
	var ds: Array = g.deals.list().slice(0, 4)
	if ds.is_empty():
		return
	body.add_child(ui.header("Deals right now"))
	var gr := Page.grid(ui, 380.0, 2)
	body.add_child(gr)
	for d in ds:
		var glut: bool = float(m.EVENTS.get(str(d.kind), 1.0)) < 1.0
		var from: String = "here" if int(d.buy) == here else "at " + g.universe.station_name(int(d.buy))
		var to: String = "here" if int(d.sell) == here else "at " + g.universe.station_name(int(d.sell))
		var go: int = int(d.buy) if int(d.buy) != here and int(m.st().hold.get(str(d.k), 0)) <= 0 else int(d.sell)
		var n: int = mini(m.room(), int(d.stock))
		var c := Page.card(ui, Page.cell_w(gr), {"icon": GOOD_ICONS.get(str(d.k), "crate"), "col": Style.GOLD, "title": m.goods_name(str(d.k)), "tag": "+%s CR each" % g.fmt(float(d.pays) - float(d.cost)), "tag_col": Style.GOOD,
			"sub": g.deals.clock(d),
			"lines": [["Buy %s for %s CR" % [from, g.fmt(float(d.cost))], Style.CYAN], ["Sell %s for %s CR" % [to, g.fmt(float(d.pays))], Style.GOLD]],
			"chips": [["%s: %s" % ["Too much of it" if glut else str(m.EVENT_NAMES.get(str(d.kind), str(d.kind).capitalize())), g.universe.station_name(int(d.buy if glut else d.sell))], Style.DIM], ["%d jump%s" % [int(d.hops), "" if int(d.hops) == 1 else "s"], Style.DIM]],
			"acts": ([ui.btn("Buy %d" % n, func(): m.buy(str(d.k), n), n <= 0, "No room in the hold" if n <= 0 else "", 8)] if int(d.buy) == here and m.docked() else [])
				+ ([ui.btn("Show on the map", func(): _show_system(go), false, "", 8)] if go != here else [])})
		ui.add_live(c.get_meta("sub"), func(): return g.deals.clock(d))
		gr.add_child(c)

func _show_system(si: int):
	var ui = g.ui
	if ui.gmap.is_empty():
		ui.Galaxy.new(g).free()
	ui.gmap.sys = si
	ui.gmap.level = 1.0
	ui.open("galaxy")

func _refine_acts(i: int) -> Array:
	var ui = g.ui
	var rf = g.refinery
	var no: String = rf.lock(i)
	var out: Array = []
	for how in rf.WAYS:
		var p: Dictionary = rf.plan(i, how)
		out.append(ui.btn("%s: +%d%%, %d min" % [rf.WAYS[how].name, roundi((float(rf.WAYS[how].pay) - 1.0) * 100.0), ceili(float(p.t) / 60.0)], func(): rf.start(i, how), no != "", no if no != "" else
			"%d raw units become %d. They sell for about %s CR here, against %s CR raw." % [int(p.raw), int(p.n), g.fmt(roundf(float(p.cr))), g.fmt(roundf(float(p.was)))], 8))
	return out

func _batches(body: VBoxContainer):
	var ui = g.ui
	var rf = g.refinery
	var bs: Array = rf.st().batches
	if bs.is_empty():
		return
	body.add_child(ui.header("Refinery"))
	var gr := Page.grid(ui, 300.0, 4)
	body.add_child(gr)
	for b in bs:
		var no: String = rf.take_lock(b)
		var say := func(): return "Ready at %s" % g.universe.station_name(int(b.si)) if rf.left(b) <= 0.0 else "%d:%02d left at %s" % [int(rf.left(b)) / 60, int(rf.left(b)) % 60, g.universe.station_name(int(b.si))]
		var c := Page.card(ui, Page.cell_w(gr), {"icon": "ingot", "col": Color(str(g.db.res(int(b.i)).get("color", "#9fb4c8"))), "title": str(g.db.res(int(b.i)).name), "tag": "×%d" % int(b.n), "sub": say.call(),
			"bar": clampf(1.0 - rf.left(b) / maxf(1.0, float(b.ready) - float(b.t0)), 0.0, 1.0),
			"chips": [["%s, from %d raw" % [str(rf.WAYS[b.how].name), int(b.raw)], Style.DIM]],
			"acts": [ui.btn("Take it", func(): rf.take(b), no != "", no, 8)]})
		ui.add_live(c.get_meta("sub"), say)
		gr.add_child(c)

## One commodity at this station: what it costs against its usual price, how
## full the station's store is, and what you can do with it.
func _good_card(k: String, si: int, at: bool, w: float) -> PanelContainer:
	var ui = g.ui
	var m = g.merchant
	var mk = g.market
	var bp: float = m.buy_price(si, k)
	var sp: float = m.sell_price(si, k)
	var have := int(m.st().hold.get(k, 0))
	var col := Color(str(CAT_COL.get(str(m.GOODS[k].get("cat", "")), "#9fb4c8")))
	var stock: float = mk.stock(si, k)
	var room: int = mk.room(si, k)
	var chips: Array = []
	var base := float(m.GOODS[k].price)
	if bp > 0.0:
		var off := int(roundf((bp / base - 1.0) * 100.0))
		chips.append(["%+d%%" % off, Style.GOOD if off < 0 else (Style.BAD if off > 0 else Style.DIM)])
	elif sp > 0.0:
		var up := int(roundf((sp / base - 1.0) * 100.0))
		chips.append(["%+d%%" % up, Style.GOOD if up > 0 else (Style.BAD if up < 0 else Style.DIM)])
	var stx: String = mk.stock_text(si, k)
	if stx != "":
		chips.append([stx.left(1).to_upper() + stx.substr(1), Style.DIM])
	if have > 0:
		chips.append(["%d in your hold" % have, Style.CYAN])
	var acts: Array = []
	if bp > 0.0:
		var no: bool = not at or m.room() <= 0 or stock < 1.0
		var why := "Sold out" if stock < 1.0 else ("Dock to trade" if not at else ("Hold full" if no else ""))
		acts.append(ui.btn("Buy 10", func(): m.buy(k, 10), no, why, 8))
		acts.append(ui.btn("Fill", func(): m.buy(k, m.room()), no, why, 8))
	if sp > 0.0 and have > 0:
		var full := room <= 0
		acts.append(ui.btn("Sell all", func(): m.sell(k, have), not at or full, "The station's store is full" if full else "", 8))
	var lines: Array = []
	# plan step 5: why a good is short here, from the live sim
	var cz: String = mk.cause(si, k)
	if cz != "":
		lines.append(["Why: " + cz, Style.GOLD])
	return Page.card(ui, w, {"icon": GOOD_ICONS.get(k, "crate"), "col": col, "title": str(m.GOODS[k].name),
		"tag": ("Sells at %s" % g.fmt(bp)) if bp > 0.0 else (("Buys at %s" % g.fmt(sp)) if sp > 0.0 else ""), "tag_col": Style.CYAN if bp > 0.0 else Style.GOLD,
		"bar": stock / maxf(1.0, stock + float(room)), "chips": chips, "lines": lines, "acts": acts,
		"tip": "Usual price %s CR. The bar is how full the station's store is." % g.fmt(base)})

# ------------------------------------------------------------- pilot record

func build_career(body: VBoxContainer):
	var ui = g.ui
	var pl = g.pilot
	body.add_child(ui.header("Ship and loadout"))
	var ps: Dictionary = pl.st()
	var items: Array = [["HULL", "%d%%" % int(100.0 * g.combat.flag_hp() / maxf(1.0, g.combat.flag_max())), g.combat.flag_hp() / maxf(1.0, g.combat.flag_max()), Style.ACCENT],
		["SHIELD", "%d / %d" % [int(pl.shield("f")), int(pl.shield("r"))], -1.0, Style.CYAN], ["MISSILES", str(int(ps.missiles)), -1.0, Style.GOLD], ["FLARES", str(int(ps.flares)), -1.0, Style.GOLD]]
	for k in pl.SUBSYSTEMS:
		items.append([str(k).to_upper(), "%d%%" % int(pl.sub(k) * 100.0), pl.sub(k), Style.GOOD if pl.sub(k) >= 0.7 else Style.BAD])
	items.append(["DEATHS", str(int(ps.deaths)), -1.0, Style.DIM])
	items.append(["SITES CLEARED", str(int(ps.get("sites_cleared", 0))), -1.0, Style.TEXT])
	body.add_child(Page.tiles(ui, items))
	var rc: float = pl.repair_cost()
	if rc > 0.0:
		body.add_child(ui.btn("Full station repair: %s CR" % g.fmt(rc), func(): pl.repair_all(), not g.fuel.at_station(), "Dock at a station to repair", 8))
		body.add_child(ui.lbl("Or fix each spot yourself aboard your ship in the hangar for 60% of its share.", 8, ui.C_DIM))
	if not g.ship.guns(true).is_empty():
		var idle := 0
		for c in pl.turret_crew():
			if str(c.by) == "idle":
				idle += 1
		if pl.rented():
			body.add_child(ui.lbl("Robot pilots are manning your other turrets until you dock", 8, ui.C_CYAN))
		elif idle > 0:
			body.add_child(ui.btn("Rent robot turret pilots for %d turret%s: %s CR (until you next dock)" % [idle, "" if idle == 1 else "s", g.fmt(g.ship.crew_fee())], func(): pl.rent_crew(); ui.refresh(), not g.fuel.at_station(), "Dock at a station to hire turret pilots", 8))
	body.add_child(ui.header("Career so far"))
	var gr := Page.grid(ui, 380.0, 3)
	for e in RECORDS:
		var mod = g.get(e[0])
		if mod != null and mod.has_method("career_lines"):
			var lines: Array = mod.career_lines()
			if lines.size() > 1:
				gr.add_child(Page.stat_card(ui, Page.cell_w(gr), str(e[1]), Color(str(e[2])), str(lines[0]), lines.slice(1)))
	body.add_child(gr)
	build_plots(body)

const RECORDS := [["base", "home", "#7fb2ff"], ["home", "home", "#7fb2ff"], ["flagship", "ship", "#ffce69"], ["plots", "ore", "#c78bff"], ["salvage", "salvage", "#8fe07a"],
	["explore", "map", "#3ee8d8"], ["merc", "combat", "#ff7a5a"], ["outlaws", "alert", "#ff5a4a"], ["gevents", "galaxy", "#7fb2ff"], ["wranks", "factions", "#ffce69"], ["finale", "combat", "#ffce69"],
	["roles", "rescue", "#8fe07a"], ["crafting", "craft", "#ffb35c"], ["travel_events", "fleet", "#9fb4c8"]]

## Companion bots: your follower on foot, their crew jobs aboard (gunner,
## engineer, co-pilot) and upgrade chips.
func build_companions(body: VBoxContainer):
	var ui = g.ui
	var cm = g.companions
	if cm == null:
		return
	body.add_child(ui.header("Companions  %d/%d" % [cm.owned().size(), cm.MAX_BOTS]))
	if cm.owned().is_empty():
		body.add_child(Page.intro(ui, "Bots follow you on foot and crew your ship for free: gunner, engineer or co-pilot. Sold at BOLT & BEEP on any station's Promenade."))
		var bg := Page.grid(ui, 240.0, 3)
		for k in cm.ORDER:
			bg.add_child(Page.card(ui, Page.cell_w(bg), {"pic": _bot_pic(k), "px": Vector2(60, 60), "title": str(cm.KINDS[k].get("name", str(k).capitalize())), "tag": g.fmt(cm.KINDS[k].price) + " CR", "tag_col": Style.GOLD, "sub": str(cm.KINDS[k].get("desc", ""))}))
		body.add_child(bg)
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
	var gr := Page.grid(ui, 440.0, 2)
	body.add_child(gr)
	for b in cm.owned():
		var bid := int(b.id)
		var act: bool = bid == int(cm.st().active)
		var job: String = cm.job_of(b)
		var cp: float = cm.chip_price(b)
		gr.add_child(Page.card(ui, Page.cell_w(gr), {"pic": _bot_pic(str(b.kind)), "px": Vector2(60, 60), "col": Style.CYAN if act else Style.STEEL_LIGHT,
			"title": "%s  (%s)" % [str(b.name), str(cm.kind_of(b).get("name", ""))], "tag": "FOLLOWING" if act else "", "sub": cm.status(b), "acts": [
				ui.btn("Following" if act else "Follow me", func(): cm.set_active(bid); ui.refresh(), act, "Your active follower on foot", 8),
				ui.btn("Gunner", func(): cm.assign_job(bid, "gunner"); ui.refresh(), job == "gunner" or ts.is_empty() or cm.free_turrets().is_empty(), "Crews a free turret on this ship", 8),
				ui.btn("Engineer", func(): cm.assign_job(bid, "engineer"); ui.refresh(), job == "engineer", "Patches damaged systems in flight", 8),
				ui.btn("Co-pilot", func(): cm.assign_job(bid, "copilot"); ui.refresh(), job == "copilot", "Takes the helm and drops flares against missiles", 8),
				ui.btn("Off duty", func(): cm.unassign(bid); ui.refresh(), job == "" and int(b.get("hull", -1)) < 0, "No job aboard", 8),
				ui.btn("Chip: %s CR" % g.fmt(cp) if cp > 0.0 else "Chips maxed", func(): cm.buy_chip(bid); ui.refresh(), cp <= 0.0 or float(g.S.credits) < cp, "Better at every job: +10% aim, faster repairs, quicker flares", 8)]}))
	var fn := "Nobody"
	if not cm.active().is_empty():
		fn = str(cm.active().name)
	body.add_child(ui.btn("Stop following (%s)" % fn, func(): cm.set_active(-1); ui.refresh(), cm.active().is_empty(), "No bot follows you on foot", 8))

const GRADE_COL := {"A": Color("#f6e3a6"), "B": Color("#8fe07a"), "C": Color("#7fb2ff"), "D": Color("#9fb4c8")}

func _bot_pic(kind: String) -> Control:
	return g.ui.vicon(g.vworld.thumb("vx_bot_" + kind, Vector2i(64, 64), 0.0) if g.vworld else null, Vector2(54, 54))

func build_plots(body: VBoxContainer):
	var ui = g.ui
	var pp = g.plots
	var wi := int(g.S.current)
	body.add_child(ui.header("Plots at %s" % str(g.db.planets[wi].name)))
	body.add_child(Page.intro(ui, "Fly through a plot in the ring to survey it. Mining a faction's plot without a licence or contract is a crime."))
	var gr := Page.grid(ui, 220.0, 6)
	body.add_child(gr)
	for k in range(g.claims.SECTORS):
		var own: String = g.claims.owner(wi, k)
		var home: bool = own == g.claims.PLAYER
		var grade := str(pp.known_grade(wi, k))
		var chips: Array = [["Yours" if home else ("Free" if own == "" else str(g.factions.def(own).get("short", own)) + " concession"), Style.GOOD if home or own == "" else Style.GOLD]]
		if not pp.contract_on(wi, k).is_empty():
			chips.append(["Contract", Style.CYAN])
		elif pp.licensed(wi, k):
			chips.append(["Licensed %d min" % int(pp.licence_left(wi, k) / 60.0), Style.CYAN])
		if pp.surveyed(wi, k) and pp.cindrite(wi, k):
			chips.append(["Cindrite", Style.BAD])
		var col: Color = GRADE_COL.get(grade, Style.STEEL_LIGHT)
		var gl: Label = ui.title_lbl(grade, 16, col)
		var d := {"pic": gl, "px": Vector2(36, 36), "col": col, "title": "Plot %d" % (k + 1), "chips": chips}
		if pp.wear(wi, k) >= 0.01:
			d.bar = pp.richness(wi, k)
		if pp.concession(wi, k):
			var kk := k
			var lock: String = pp.licence_lock(wi, k)
			d.acts = [ui.btn(("Renew" if pp.licensed(wi, k) else "Licence") + ": %s CR" % g.fmt(pp.licence_fee(wi, k)), func(): pp.buy_licence(wi, kk); ui.refresh(), lock != "", lock if lock != "" else "Mine this plot by right for %d hours" % int(pp.LIC_TIME / 3600.0), 8)]
		gr.add_child(Page.card(ui, Page.cell_w(gr), d))
	body.add_child(ui.header("Mining contracts"))
	var mg := Page.grid(ui, 300.0, 4)
	for o in pp.offers(wi):
		mg.add_child(Page.card(ui, Page.cell_w(mg), {"icon": "gem", "col": Color("#c78bff"), "title": "Mine %d units" % int(o.n), "tag": g.fmt(float(o.pay)) + " CR", "tag_col": Style.GOLD,
			"sub": "Plot %d" % (int(o.k) + 1), "acts": [ui.btn("Accept", func(): pp.accept(int(o.id)), false, "", 8)]}))
	body.add_child(mg)
