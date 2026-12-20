extends RefCounted
## Factions window pages for stage 4 (standing and treaties, land, trade
## routes, foreign technology). Everything here is a remote purchase: the same records
## (stable keys in ftech.gd, diplomacy.gd and trade.gd) can later be shown at
## a physical shop counter.

var ui
var g
var page := "rep"

const PAGES := [["rep", "Reputation"], ["standing", "Standing & treaties"], ["trade", "Trade routes"], ["tech", "Foreign tech"]]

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
		var led := ""
		if g.get("people") != null:
			var pp = g.people
			led = "Led by %s  •  fleet under %s" % [pp.name_of(pp.head_of(key)), pp.name_of(pp.admiral_of(key))]
		var info: VBoxContainer = ui.vbox([ui.wrap_lbl(str(d.desc), 8, ui.C_DIM, 520), ui.lbl(led, 8, ui.C_DIM),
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
	build_influence(body)
	build_relations(body)
	body.add_child(ui.header("CONCORD BODIES"))
	var reps: Array = []
	for k in g.reputation.DIVISIONS.values():
		reps.append("%s %s" % [g.orgs.name_of(str(k)), g.orgs.rank_name(str(k))])
	body.add_child(ui.wrap_lbl("The Kepler Mining Authority, Halvorsen Heavy Industries, the Meridian Research Institute and the Free Haulers Guild are Concord bodies. Their contracts count as Concord work: they raise your Concord standing and strengthen the Concord. Their own standing: " + "  •  ".join(reps), 8, ui.C_DIM, 760))

## Mission influence: how the missions you pick have shifted faction power.
func build_influence(body: VBoxContainer):
	var inf = g.get("influence")
	if inf == null:
		return
	body.add_child(ui.header("YOUR INFLUENCE"))
	body.add_child(ui.wrap_lbl("Every faction posts work. Missions for a faction pay into its treasury, which buys garrisons and colonies; missions against one wear its garrisons down. Each faction feels the first few missions an hour in full, then less, and none can be wiped out. A faction losing ground pays more for help.", 8, ui.C_DIM, 760))
	var sm: String = inf.summary()
	if sm == "":
		body.add_child(ui.lbl("No missions yet.", 8, ui.C_DIM))
	else:
		body.add_child(ui.lbl(sm, 8, ui.C_TEXT))
		body.add_child(ui.wrap_lbl("Lately:\n•  " + "\n•  ".join(inf.recent(5)), 8, ui.C_DIM, 760))
	# plan step 5: the systems that changed hands partly because of you
	var fl: Array = inf.flips(5)
	if not fl.is_empty():
		body.add_child(ui.wrap_lbl("Changed hands partly because of you:\n•  " + "\n•  ".join(fl), 8, ui.C_GOLD, 760))

## Galaxy task 9.3: how the factions stand with each other, why, and the
## latest changes.
func build_relations(body: VBoxContainer):
	var dp = g.diplomacy
	var fx = g.factions
	body.add_child(ui.header("BETWEEN THE FACTIONS"))
	body.add_child(ui.wrap_lbl("The factions make war, ceasefires, embargoes and alliances with each other for reasons you can see: losses wear a war down, occupations and border clashes raise tension, a strong common enemy draws rivals together. The Vharr sign nothing.", 8, ui.C_DIM, 760))
	for pk in dp.relations():
		var ab: PackedStringArray = str(pk).split("|")
		var r: Dictionary = dp.rel(ab[0], ab[1])
		var tb: Control = ui.bar(120, 8, dp.rel_color(str(r.state)))
		tb.value = float(r.tension) / 100.0
		var tip := "Tension %d  •  war weariness %d\nNow driven by %s." % [int(r.tension), int(r.weary), str(r.get("cause", "")) if str(r.get("cause", "")) != "" else "old grievances"]
		var line: Label = ui.lbl("%s and %s: %s" % [fx.def(ab[0]).short, fx.def(ab[1]).short, dp.rel_text(ab[0], ab[1])], 8, dp.rel_color(str(r.state)))
		line.tooltip_text = tip
		line.mouse_filter = Control.MOUSE_FILTER_PASS
		body.add_child(ui.hbox([line, ui.lbl("tension", 8, ui.C_DIM), tb]))
		body.add_child(ui.wrap_lbl(str(r.why), 8, ui.C_DIM, 760))
	var lg: Array = dp.rel_log()
	if not lg.is_empty():
		var lines: Array = []
		for i in range(lg.size() - 1, maxi(-1, lg.size() - 6), -1):
			var e: Dictionary = lg[i]
			lines.append("•  %s and %s: %s" % [fx.def(str(e.a)).short, fx.def(str(e.b)).short, str(e.why)])
		body.add_child(ui.wrap_lbl("Lately:\n" + "\n".join(lines), 8, ui.C_DIM, 760))
	build_conflicts(body)
	build_colonies(body)

## Galaxy task 9.4: blockades, raids, sieges and liberations under way, and
## the latest ones.
func build_conflicts(body: VBoxContainer):
	var cf = g.conflicts
	if cf == null:
		return
	body.add_child(ui.header("CONFLICTS"))
	var live: Array = cf.active()
	if live.is_empty():
		body.add_child(ui.lbl("No blockades, raids or sieges under way.", 8, ui.C_DIM))
	for e in live:
		var l: Label = ui.lbl(cf.text(e), 8, cf.col(e))
		l.tooltip_text = str(e.why)
		l.mouse_filter = Control.MOUSE_FILTER_PASS
		body.add_child(l)
	var rc: Array = cf.recent(5)
	if not rc.is_empty():
		body.add_child(ui.wrap_lbl("Lately:\n•  " + "\n•  ".join(rc), 8, ui.C_DIM, 760))

## Galaxy task 9.5: the colonies the factions are growing, and what each
## still needs delivered.
func build_colonies(body: VBoxContainer):
	var co = g.colonies
	if co == null:
		return
	body.add_child(ui.header("FACTION COLONIES"))
	body.add_child(ui.wrap_lbl("A faction settles a free system in three stages: a survey, an outpost (the system becomes theirs) and a settlement. Each stage grows only with goods its freighters deliver, so a raided or blockaded supply line stalls it.", 8, ui.C_DIM, 760))
	var any := false
	for key in co.fcols():
		var si := int(key)
		if g.galaxy.known(si) < 1:
			continue
		any = true
		body.add_child(ui.wrap_lbl("%s: %s" % [str(g.db.systems[si].name), co.ftext(si)], 8, g.factions.color(str(co.fcol(si).fac)), 760))
	if not any:
		body.add_child(ui.lbl("No faction colonies in systems you know.", 8, ui.C_DIM))
	var rc: Array = co.frecent(5)
	if not rc.is_empty():
		body.add_child(ui.wrap_lbl("Lately:\n•  " + "\n•  ".join(rc), 8, ui.C_DIM, 760))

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
	body.add_child(ui.wrap_lbl("Each faction's technology does something no other faction's can. Buy it from the Clans or the Concord, reverse-engineer it for credits and that faction's goods (from trade routes and salvage; Vharr cores also turn up when you break rocks in Vharr space), or rebuild it from %d salvage fragments. Integrate what you acquire to switch it on: your corporation's modular design gives you two slots, plus one for every four plans you own (blueprints and retrofits from the shops)." % ft.FRAGMENTS, 8, ui.C_DIM, 760))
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
				var rl: String = ft.reverse_lock(key)
				row.add_child(ui.btn("Reverse-engineer %s CR + %d %s" % [g.fmt(float(d.re)), int(d.goods), ft.GOODS[fac].short], func(): ft.reverse_engineer(key), rl != "", rl if rl != "" else "Reverse-engineer it from %s." % ft.GOODS[fac].name, 8))
				if ft.fragments(key) > 0:
					row.add_child(ui.lbl("salvage %d/%d" % [ft.fragments(key), ft.FRAGMENTS], 8, ui.C_GOLD))
			col.add_child(row)
			col.add_child(ui.spacer(4))
		cols.add_child(col)
