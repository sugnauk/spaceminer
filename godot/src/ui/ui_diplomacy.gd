extends RefCounted
## Factions window pages for stage 4 (standing and treaties, land, trade
## routes, foreign technology). Everything here is a remote purchase: the same records
## (stable keys in ftech.gd, diplomacy.gd) can later be shown at
## a physical shop counter.

const Page := preload("res://src/ui/page_kit.gd")
const Models := preload("res://src/ui/page_model.gd")
const Style := preload("res://src/ui/ui_style.gd")

var ui
var g
var page := "rep"

const PAGES := [["rep", "Reputation"], ["standing", "Standing & treaties"], ["tech", "Foreign tech"]]

func _init(u):
	ui = u
	g = u.g

func build_factions(body: VBoxContainer):
	var row := HBoxContainer.new()
	for p in PAGES:
		var b: Button = ui.btn(p[1], func(): page = p[0], false, "", 8)
		if p[0] == page:
			b.add_theme_stylebox_override("normal", Style.tab_line(Style.ACCENT, true))
			b.add_theme_color_override("font_color", Style.INK)
			b.add_theme_color_override("font_hover_color", Style.INK)
		row.add_child(b)
	body.add_child(row)
	match page:
		"rep": preload("res://src/ui/win_reputation.gd").new(ui).build(body)
		"standing": build_standing(body)
		"tech": build_ftech(body)

# ------------------------------------------------------------ standing

func build_standing(body: VBoxContainer):
	var fx = g.factions
	var dp = g.diplomacy
	body.add_child(ui.wrap_lbl("Gifts, trade and contracts raise standing; mining in their sectors lowers it. Standing sets prices, land, technology and treaties.", 8, ui.C_DIM, 760))
	for d in fx.DEFS:
		var key: String = d.key
		var v: float = fx.standing(key)
		var held: int = fx.sectors_of(key)
		var led := ""
		var pic: Control = null
		if g.get("people") != null:
			var pp = g.people
			var who: String = pp.head_of(key)
			led = "Led by %s, fleet under %s" % [pp.name_of(who), pp.name_of(pp.admiral_of(key))]
			pic = Page.face(pp.name_of(who), pp.role(who), key, 8)
		var lock: String = fx.gift_lock(key)
		var gb: Button = ui.btn(("Pay tribute  " if key == "vharr" else "Send gift  ") + "₢" + g.fmt(fx.gift_cost(key)), func(): fx.gift(key), lock != "",
			lock if lock != "" else ("Credit tribute calms the Vharr, but never past Unfriendly." if key == "vharr" else "Raises standing by 6."), 8)
		gb.custom_minimum_size = Vector2(200, 30)
		gb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		body.add_child(ui.header(str(d.name)))
		body.add_child(Page.card(ui, ui.content_size().x - 26.0, {"pic": pic, "px": Vector2(84, 84), "col": Color(d.col).lightened(0.2), "title": led, "tag": "%s  %+d" % [fx.tier(key), int(v)],
			"sub": str(d.desc), "bar": (v + 100.0) / 200.0, "bar_col": Color(d.col).lightened(0.15),
			"chips": [[str(d.role), ui.C_CYAN], ["%d sector%s held" % [held, "" if held == 1 else "s"], ui.C_DIM], ["Treasury ₢%s" % g.fmt(float(fx.econ(key).credits)), ui.C_GOLD]], "acts": [gb]}))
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
				ui.btn(("Extend truce" if left > 0.0 else "Buy a truce") + " with ore tribute  (₢" + g.fmt(dp.truce_value()) + " of ore)", func(): dp.pay_truce(), tl != "", tl if tl != "" else tip, 8)]))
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
				b = ui.btn(str(t.name) + "  ₢" + g.fmt(dp.treaty_cost(tk)), func(): dp.sign_treaty(key, tk), tlock != "",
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

# ---------------------------------------------------------- foreign tech

func build_ftech(body: VBoxContainer):
	var ft = g.ftech
	body.add_child(ui.header("FOREIGN TECHNOLOGY  •  %d of %d integration slots used" % [ft.used_slots(), ft.slots()]))
	body.add_child(ui.wrap_lbl("Buy it, reverse-engineer it with that faction's goods, or rebuild it from %d salvage fragments, then integrate it to switch it on. You have two slots, plus one for every four plans you own." % ft.FRAGMENTS, 8, ui.C_DIM, 760))
	var gd: Array = []
	for f in ft.GOODS:
		gd.append("%d %s" % [ft.goods_of(f), ft.GOODS[f].name])
	body.add_child(ui.lbl("In store: " + "  •  ".join(gd), 8, ui.C_GOLD))
	for fac in ["vharr", "rust", "concord"]:
		body.add_child(ui.header(str(g.factions.def(fac).name)))
		var gr := Page.grid(ui, 340.0, 3)
		body.add_child(gr)
		for d in ft.of_faction(fac):
			var key: String = d.key
			var owned: bool = ft.owned(key)
			var active: bool = ft.active(key)
			var chips: Array = []
			if d.get("combat", false):
				chips.append(["Combat", ui.C_BAD])
			if owned and str(ft.st().src.get(key, "")) != "":
				chips.append([str(ft.st().src.get(key, "")).capitalize(), ui.C_DIM])
			if not owned and ft.fragments(key) > 0:
				chips.append(["Salvage %d/%d" % [ft.fragments(key), ft.FRAGMENTS], ui.C_GOLD])
			var acts: Array = []
			if owned:
				var il: String = ft.integrate_lock(key)
				acts.append(ui.btn("Remove" if active else "Integrate", func(): ft.toggle(key), il != "", il if il != "" else ("Switch this technology off to free a slot." if active else "Fit it into your systems."), 8))
			else:
				if fac != "vharr":
					var bl: String = ft.buy_lock(key)
					acts.append(ui.btn("Buy ₢" + g.fmt(ft.price(key)), func(): ft.buy(key), bl != "", bl if bl != "" else "Buy it outright.", 8))
				var rl: String = ft.reverse_lock(key)
				acts.append(ui.btn("Reverse-engineer ₢%s + %d %s" % [g.fmt(float(d.re)), int(d.goods), ft.GOODS[fac].short], func(): ft.reverse_engineer(key), rl != "", rl if rl != "" else "Reverse-engineer it from %s." % ft.GOODS[fac].name, 8))
			gr.add_child(Page.card(ui, Page.cell_w(gr), {"col": ui.C_GOOD if active else g.factions.color(fac).lightened(0.2), "title": str(d.name),
				"tag": "FITTED" if active else ("NOT FITTED" if owned else ""), "tag_col": ui.C_GOOD if active else ui.C_GOLD, "sub": str(d.desc), "chips": chips, "acts": acts}.merged(Models.of("tech", key))))
