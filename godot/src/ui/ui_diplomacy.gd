extends RefCounted
## Factions window pages for stage 4 (standing and treaties, land, trade
## routes, foreign technology) and the foreign technology section of the
## Research window. Everything here is a remote purchase: the same records
## (stable keys in ftech.gd, diplomacy.gd and trade.gd) can later be shown at
## a physical shop counter.

var ui
var g
var page := "rep"

const PAGES := [["rep", "Reputation"], ["standing", "Standing & treaties"], ["land", "Land"], ["trade", "Trade routes"], ["tech", "Foreign tech"]]

func _init(u):
	ui = u
	g = u.g

func build_factions(body: VBoxContainer):
	var row := HBoxContainer.new()
	for p in PAGES:
		var b: Button = ui.btn(p[1], func(): page = p[0], false, "", 8)
		if p[0] == page:
			b.add_theme_stylebox_override("normal", ui.theme_res.get_stylebox("pressed", "Button"))
		row.add_child(b)
	body.add_child(row)
	match page:
		"rep": preload("res://src/ui/win_reputation.gd").new(ui).build(body)
		"standing": build_standing(body)
		"land": build_land(body)
		"trade": build_trade(body)
		"tech": build_ftech(body)

# ------------------------------------------------------------ standing

func build_standing(body: VBoxContainer):
	var fx = g.factions
	var dp = g.diplomacy
	body.add_child(ui.wrap_lbl("Three factions share the galaxy with you. Gifts, trade and their contracts raise standing; mining in their sectors lowers it. Standing sets their prices, whether they sell you land and technology, and which treaties they will sign.", 8, ui.C_DIM, 760))
	for d in fx.DEFS:
		var key: String = d.key
		var v: float = fx.standing(key)
		body.add_child(ui.header(str(d.name).to_upper() + "  •  " + str(d.role)))
		var sb2: Control = ui.bar(240, 8, d.col)
		sb2.value = (v + 100.0) / 200.0
		var held: int = fx.sectors_of(key)
		var info: VBoxContainer = ui.vbox([ui.wrap_lbl(str(d.desc), 8, ui.C_DIM, 520),
			ui.hbox([ui.lbl("Standing %+d  %s" % [int(v), fx.tier(key)], 8, d.col), sb2]),
			ui.lbl("Holds %d sector%s on the planets you have charted  •  treasury %s CR" % [held, "" if held == 1 else "s", g.fmt(float(fx.econ(key).credits))], 8, ui.C_DIM)])
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var lock: String = fx.gift_lock(key)
		var gb: Button = ui.btn(("Pay tribute  " if key == "vharr" else "Send gift  ") + g.fmt(fx.gift_cost(key)) + " CR", func(): fx.gift(key), lock != "",
			lock if lock != "" else ("Credit tribute calms the Vharr, but never past Unfriendly." if key == "vharr" else "Raises standing by 6."), 8)
		gb.custom_minimum_size = Vector2(200, 30)
		gb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		body.add_child(ui.hbox([info, gb]))
		if key == "vharr":
			var left: float = dp.truce_left()
			var tl: String = dp.truce_lock()
			var ore: Dictionary = dp.truce_ore()
			var tip := "The Vharr accept raw ore for a %d-minute truce: no Vharr raids on your sectors or freighters. Each truce in a row costs more." % int(dp.TRUCE_TIME / 60.0)
			if not ore.is_empty():
				var parts: Array = []
				for i in ore:
					parts.append(str(ore[i]) + " " + g.db.res(int(i)).name)
				tip += "\nTakes: " + ", ".join(parts)
			var status := ("TRUCE: %dm %02ds left" % [int(left) / 60, int(left) % 60]) if left > 0.0 else "No truce: Vharr raids possible"
			body.add_child(ui.hbox([ui.lbl(status, 8, ui.C_GOOD if left > 0.0 else ui.C_BAD),
				ui.btn(("Extend truce" if left > 0.0 else "Buy a truce") + " with ore tribute  (" + g.fmt(dp.truce_value()) + " CR of ore)", func(): dp.pay_truce(), tl != "", tl if tl != "" else tip, 8)]))
			continue
		var tr := HBoxContainer.new()
		for t in dp.TREATIES:
			var tk: String = t.key
			var inforce: bool = dp.st().treaties.get(key, {}).has(tk)
			var tlock: String = dp.treaty_lock(key, tk)
			var b: Button
			if inforce:
				b = ui.btn("✓ " + str(t.name) + "  (cancel)", func(): dp.cancel(key, tk), false, str(t.desc) + "\nCancelling costs 5 standing.", 8)
				b.add_theme_color_override("font_color", ui.C_GOOD)
			else:
				b = ui.btn(str(t.name) + "  " + g.fmt(dp.treaty_cost(tk)) + " CR", func(): dp.sign_treaty(key, tk), tlock != "",
					str(t.desc) + "\nNeeds standing %+d." % int(t.min) + ("\n" + tlock if tlock != "" else ""), 8)
			tr.add_child(b)
		body.add_child(tr)
	body.add_child(ui.header("YOUR DIVISIONS"))
	var reps: Array = []
	for f in g.db.data.FACTIONS:
		reps.append(f.name + " " + str(int(g.S.rep.get(f.key, 0.0))))
	body.add_child(ui.wrap_lbl("The Kepler Mining Authority, Halvorsen Heavy Industries, the Meridian Research Institute and the Free Haulers Guild are divisions of your corporation. They post contracts in the Market window. Reputation: " + "  •  ".join(reps), 8, ui.C_DIM, 760))

# ---------------------------------------------------------------- land

func build_land(body: VBoxContainer):
	var dp = g.diplomacy
	body.add_child(ui.wrap_lbl("Buy faction sectors outright, or lease them: your vehicles work a leased sector and the owner takes a share of the ore value mined there. The Clans sell readily, the Concord only to friends, and the Vharr never. Better standing means lower prices; open trade takes 10% off. Every faction keeps half of its home region.", 8, ui.C_DIM, 760))
	var list: Array = dp.faction_sectors()
	if list.is_empty():
		body.add_child(ui.lbl("No faction sectors on the planets you have charted yet. Chart more planets from the Galaxy map.", 8, ui.C_DIM))
		return
	var last := -1
	for e in list:
		var wi := int(e[0])
		var k := int(e[1])
		var fac := str(e[2])
		if wi != last:
			last = wi
			body.add_child(ui.header(str(g.db.planets[wi].name) + "  •  " + str(g.db.systems[g.db.system_of(wi)].name)))
		var leased: bool = dp.leased(wi, k)
		var name: Label = ui.lbl("Sector %d  •  %s%s  •  %s CR of ore" % [k + 1, g.factions.def(fac).short, "  •  LEASED" if leased else "", g.fmt(dp.sector_value(wi, k))], 8, g.factions.color(fac))
		name.custom_minimum_size.x = 330
		var bl: String = dp.buy_lock(wi, k)
		var buy: Button = ui.btn("Buy  " + g.fmt(dp.buy_cost(wi, k)) + " CR", func(): dp.buy(wi, k), bl != "", bl if bl != "" else "The sector becomes yours: claim beacon, outposts and vehicles.", 8)
		var lb: Button
		if leased:
			lb = ui.btn("End lease", func(): dp.end_lease(wi, k, "you ended it"), false, "Hand the sector back.", 8)
		else:
			var ll: String = dp.lease_lock(wi, k)
			lb = ui.btn("Lease  " + g.fmt(dp.lease_cost(wi, k)) + " CR", func(): dp.lease(wi, k), ll != "",
				ll if ll != "" else "Up front, then %d%% of the ore value you mine there." % int(dp.lease_share(fac) * 100.0), 8)
		body.add_child(ui.hbox([name, buy, lb]))
	var roy: Dictionary = dp.st().royalties
	if not roy.is_empty():
		var parts: Array = []
		for f in roy:
			parts.append("%s %s CR" % [g.factions.def(f).short, g.fmt(float(roy[f]))])
		body.add_child(ui.lbl("Lease royalties paid so far: " + ",  ".join(parts), 8, ui.C_DIM))

# --------------------------------------------------------------- trade

func build_trade(body: VBoxContainer):
	var tr = g.trade
	body.add_child(ui.wrap_lbl("Freighters carry goods from your stock to a faction port and come back with goods only that faction sells. The Clans pay best for common raw ore, the Concord for refined goods. Sales wait in your station account at the route's home planet until you dock there, and after %d unclaimed trips the freighters wait at port. Escort a convoy yourself and it can't be raided, pays %d%% more on arrival and earns double standing. Routes stand still while you are offline. Unescorted routes into Vharr space can be raided: mercenaries, a Vharr truce and alliances cut the risk." % [tr.HOLD_TRIPS, roundi(tr.CONVOY_BONUS * 100.0)], 8, ui.C_DIM, 760))
	var fl: String = tr.freighter_lock()
	var top: HBoxContainer = ui.hbox([ui.lbl("Freighters: %d  (%d idle)" % [int(tr.st().freighters), tr.idle()], 16, ui.C_TEXT),
		ui.btn("Build freighter  " + g.fmt(tr.freighter_cost()) + " CR + " + g.db.mats_text(tr.FREIGHTER_MATS), func(): tr.buy_freighter(), fl != "", fl if fl != "" else "Each freighter carries %d units a trip." % tr.CAP, 8)])
	body.add_child(top)
	var gd: Array = []
	for f in g.ftech.GOODS:
		gd.append("%d %s" % [g.ftech.goods_of(f), g.ftech.GOODS[f].name])
	body.add_child(ui.lbl("Faction goods in store: " + "  •  ".join(gd) + "  •  route income about " + g.fmt(tr.income_rate() * 60.0) + " CR a minute", 8, ui.C_DIM))
	body.add_child(ui.header("ROUTES (%d of %d)" % [tr.routes().size(), tr.MAX_ROUTES]))
	if tr.routes().is_empty():
		body.add_child(ui.lbl("No routes yet. Build a freighter, then open a route to a port below.", 8, ui.C_DIM))
	for r in tr.routes():
		var id := int(r.id)
		var fac := str(r.fac)
		var rk: Dictionary = tr.risk(r)
		var tt: float = tr.trip_time(r)
		var head: Label = ui.lbl("%s  →  %s" % [g.db.planets[int(r.from)].name, tr.port_name(int(r.to), int(r.sec))], 8, g.factions.color(fac))
		head.custom_minimum_size.x = 330
		var fl2: Label = ui.lbl("%d freighter%s%s" % [int(r.freighters), "" if int(r.freighters) == 1 else "s", ", %d in repair" % int(r.down) if int(r.down) > 0 else ""], 8, ui.C_TEXT)
		var minus: Button = ui.btn("-", func(): tr.set_freighters(id, int(r.freighters) - 1), int(r.freighters) <= 1, "Take a freighter off this route", 8)
		var plus: Button = ui.btn("+", func(): tr.set_freighters(id, int(r.freighters) + 1), tr.idle() < 1 or int(r.freighters) >= tr.MAX_PER_ROUTE, "Assign an idle freighter", 8)
		var why: String = (" (" + ", ".join(rk.why) + ")") if not rk.why.is_empty() else ""
		var stat: Label = ui.lbl("", 8, ui.C_DIM)
		ui.add_live(stat, func(): return ("waiting at port, %d trips unclaimed" % int(r.get("unclaimed", 0)) if tr.waiting(r) else "trip %ds, next in %ds" % [int(tt), int(maxf(0.0, tt - float(r.t)))]) + "  •  raid risk %d%%%s" % [roundi(float(rk.risk) * 100.0), why])
		stat.text = "…"
		body.add_child(ui.hbox([head, fl2, minus, plus, stat]))
		var items: Array = ["Auto: best price"]
		var idx: Array = [-1]
		for i in range(g.db.res_count):
			if int(g.S.stock[i]) > 0 or int(r.export) == i:
				items.append("%s (%d, %s CR each)" % [g.db.res(i).name, int(g.S.stock[i]), str(snappedf(tr.unit_price(fac, i), 0.1))])
				idx.append(i)
		var sel: OptionButton = ui.option(items, maxi(0, idx.find(int(r.export))), func(i): r.export = int(idx[i]))
		var mo: bool = tr.merc_ok()
		var merc: Button = ui.btn(("✓ Mercenaries" if bool(r.mercs) else "Hire mercenaries") + "  (%d%% of sales)" % roundi(tr.merc_share() * 100.0), func(): r.mercs = not bool(r.mercs), not mo and not bool(r.mercs),
			"Rustbanner mercenaries escort the freighters: raids are about a third as likely." if mo else "The Clans hire out mercenaries at standing 0 or better, or with the Mercenary charter.", 8)
		var close: Button = ui.btn("Close route", func(): tr.close_route(id), false, "The freighters return to idle.", 8)
		var cl: String = tr.convoy_lock(r)
		var convoy: Button = ui.btn("Escort convoy  ~%s CR" % g.fmt(tr.convoy_value(r)), func(): tr.start_convoy(id), cl != "",
			cl if cl != "" else "Fly with the next freighter to the %s. Raiders will come for it. Delivered, it pays %d%% more, straight to you." % ["port" if int(r.from) == int(r.to) else "jump point", roundi(tr.CONVOY_BONUS * 100.0)], 8)
		body.add_child(ui.hbox([ui.lbl("   Export:", 8, ui.C_DIM), sel, merc, convoy, close]))
		body.add_child(ui.lbl("   %d trips  •  earned %s CR  •  +%d %s  •  %d raids, %d units stolen  •  last: %s" % [int(r.trips), g.fmt(float(r.earned)), int(r.goods), g.ftech.GOODS[fac].name, int(r.raids), int(r.stolen), str(r.last) if str(r.last) != "" else "-"], 8, ui.C_DIM))
	body.add_child(ui.header("OPEN A ROUTE FROM " + str(g.db.planets[int(g.S.current)].name).to_upper()))
	var ports: Array = tr.ports()
	if ports.is_empty():
		body.add_child(ui.lbl("No faction ports on the planets you have charted. The Clans keep a port on the second planet of this system.", 8, ui.C_DIM))
	for p in ports:
		var wi := int(p.wi)
		var k := int(p.k)
		var lock: String = tr.open_lock(int(g.S.current), wi, k)
		var probe := {"from": int(g.S.current), "to": wi, "sec": k, "fac": p.fac, "mercs": false}
		var rk2: Dictionary = tr.risk(probe)
		var wants := "wants common raw ore" if p.fac == "rust" else "wants refined goods"
		body.add_child(ui.hbox([ui.lbl("%s  •  %s  •  trip %ds  •  raid risk %d%%" % [tr.port_name(wi, k), wants, int(tr.trip_time(probe)), roundi(float(rk2.risk) * 100.0)], 8, g.factions.color(str(p.fac))),
			ui.btn("Open route", func(): tr.open_route(int(g.S.current), wi, k), lock != "", lock if lock != "" else "Assign one idle freighter to this route.", 8)]))

# ---------------------------------------------------------- foreign tech

func build_ftech(body: VBoxContainer):
	var ft = g.ftech
	body.add_child(ui.header("FOREIGN TECHNOLOGY  •  %d of %d integration slots used" % [ft.used_slots(), ft.slots()]))
	body.add_child(ui.wrap_lbl("Each faction's technology does something no other faction's can. Buy it from the Clans or the Concord, reverse-engineer it with research points and that faction's goods (from trade routes and salvage; Vharr cores also turn up when you break rocks in Vharr space), or rebuild it from %d salvage fragments. Integrate what you acquire to switch it on: your corporation's modular design gives you two slots, plus one for every eight corporation technologies." % ft.FRAGMENTS, 8, ui.C_DIM, 760))
	var gd: Array = []
	for f in ft.GOODS:
		gd.append("%d %s" % [ft.goods_of(f), ft.GOODS[f].name])
	body.add_child(ui.lbl("In store: " + "  •  ".join(gd), 8, ui.C_GOLD))
	var cols := HBoxContainer.new()
	body.add_child(cols)
	for fac in ["vharr", "rust", "concord"]:
		var col := VBoxContainer.new()
		col.custom_minimum_size.x = 250
		col.add_child(ui.lbl(str(g.factions.def(fac).name).to_upper(), 8, g.factions.color(fac)))
		for d in ft.of_faction(fac):
			var key: String = d.key
			var owned: bool = ft.owned(key)
			var t: Label = ui.lbl(("✓ " if ft.active(key) else "") + str(d.name) + (" (combat)" if d.get("combat", false) else "") + ("  (not fitted)" if owned and not ft.active(key) else ""), 8, ui.C_GOOD if ft.active(key) else (ui.C_TEXT if owned else ui.C_DIM))
			t.tooltip_text = str(d.desc)
			t.mouse_filter = Control.MOUSE_FILTER_PASS
			col.add_child(t)
			col.add_child(ui.wrap_lbl(str(d.desc), 8, ui.C_DIM, 240))
			var row := HBoxContainer.new()
			if owned:
				var il: String = ft.integrate_lock(key)
				var b: Button = ui.btn("Remove" if ft.active(key) else "Integrate", func(): ft.toggle(key), il != "", il if il != "" else ("Switch this technology off to free a slot." if ft.active(key) else "Fit it into your systems."), 8)
				row.add_child(b)
				row.add_child(ui.lbl(str(ft.st().src.get(key, "")), 8, ui.C_DIM))
			else:
				if fac != "vharr":
					var bl: String = ft.buy_lock(key)
					row.add_child(ui.btn("Buy " + g.fmt(ft.price(key)) + " CR", func(): ft.buy(key), bl != "", bl if bl != "" else "Buy it outright.", 8))
				var rl: String = ft.research_lock(key)
				row.add_child(ui.btn("Research %d RP + %d %s" % [int(d.rp), int(d.goods), ft.GOODS[fac].short], func(): ft.research(key), rl != "", rl if rl != "" else "Reverse-engineer it from %s." % ft.GOODS[fac].name, 8))
				if ft.fragments(key) > 0:
					row.add_child(ui.lbl("salvage %d/%d" % [ft.fragments(key), ft.FRAGMENTS], 8, ui.C_GOLD))
			col.add_child(row)
			col.add_child(ui.spacer(4))
		cols.add_child(col)
