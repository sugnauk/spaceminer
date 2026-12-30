extends RefCounted
## Faction windows: factions, diplomacy pages, your stations.
## Split out of ui.gd, which keeps forwarders.

const UI := preload("res://src/ui/ui.gd")

const Page := preload("res://src/ui/page_kit.gd")
const Models := preload("res://src/ui/page_model.gd")
const FStyle := preload("res://src/factions/faction_style.gd")

var ui: UI
var g

func _init(owner_ui):
	ui = owner_ui
	g = owner_ui.g

func dip_page(p: String):
	if ui.dip_ui == null:
		ui.dip_ui = preload("res://src/ui/ui_diplomacy.gd").new(ui)
	ui.dip_ui.page = p


func build_factions():
	if ui.dip_ui == null:
		ui.dip_ui = preload("res://src/ui/ui_diplomacy.gd").new(ui)
	ui.dip_ui.build_factions(ui.body)


func build_colonies():
	var co = g.colonies
	var wi := int(g.S.current)
	ui.body.add_child(ui.wrap_lbl("Your stations across the galaxy. The drop-off hub at any planet in a charted system can be opened as your own Station with a station kit, and later raised to a Great station. Each station follows a speciality that sets its bonus and its look; a lawless Free port fences contraband and draws smugglers instead of patrols. Your stations see their own traffic. Population grows when you supply Fuel cells (and Electronics at Great stations) and pays taxes into the station account, which you collect by docking (it holds %d minutes of taxes, then stops filling). A Great station is crowned with its speciality's megastructure and brings its effect. Land at your station's pads to walk its decks: it is built from the same modules as your home base, and its command hub has its own planner." % int(g.accounts.HOLD_MINUTES), 8, ui.C_DIM, 760))
	var st: int = co.stage(wi)
	ui.body.add_child(ui.header(g.db.planets[wi].name.to_upper() + "  •  " + str(co.STAGES[st])))
	if st == 0:
		var lock: String = co.found_lock(wi)
		ui.body.add_child(ui.lbl("Station kit: ₢%s + 40 Steel, 10 Electronics, 12 Fuel cells" % g.fmt(co.colony_cost(wi)), 8, ui.C_TEXT))
		var kits := Page.grid(ui, 270.0, 4)
		ui.body.add_child(kits)
		for t in co.ORDER:
			var d: Dictionary = co.TEMPLATES[t]
			var b := ui.btn("Open", func(): co.found(wi, t), lock != "", lock if lock != "" else str(d.desc), 8)
			kits.add_child(Page.tile(ui, Page.cell_w(kits), 120.0, {"col": d.col, "title": str(d.name), "sub": str(d.desc), "acts": [b]}.merged(Models.of("colony", t))))
	else:
		var c: Dictionary = co.colony(wi)
		var d: Dictionary = co.TEMPLATES[str(c.template)]
		ui.body.add_child(Page.card(ui, ui.content_size().x - 26.0, {"px": Vector2(170, 110), "col": d.col, "title": str(d.name), "sub": str(d.desc)}.merged(Models.of("colony", str(c.template)))))
		var pb := ui.bar(240, 8, d.col)
		ui.add_live(pb, func(): return float(c.pop) / maxf(1.0, co.pop_cap(wi)))
		ui.body.add_child(ui.hbox([ui.lbl("Population %d of %d" % [int(c.pop), int(co.pop_cap(wi))], 8, ui.C_TEXT), pb]))
		ui.body.add_child(ui.lbl("Taxes ₢%s/s  •  goods supplied %d%%  •  earned ₢%s in total" % [g.fmt(co.tax_rate(wi)), int(float(c.get("met", 1.0)) * 100.0), g.fmt(float(c.made))], 8, ui.C_DIM))
		var acct := ui.lbl("", 8, ui.C_GOLD)
		ui.add_live(acct, func(): return "Station account: ₢%s waiting%s" % [g.fmt(g.accounts.held(wi)), " (full: dock to collect)" if g.accounts.full(wi, "tax", co.tax_rate(wi)) and co.tax_rate(wi) > 0.0 else ", dock at the station to collect"])
		acct.text = "…"
		ui.body.add_child(acct)
		var traffic: int = g.traffic.count_in(wi) if g.get("traffic") != null else 0
		ui.body.add_child(ui.lbl("Traffic: %d ships based here" % traffic, 8, ui.C_DIM))
		var pols: Array = ["low", "normal", "high"]
		var names: Array = []
		for p in pols:
			names.append(co.POLICY[p].name)
		ui.body.add_child(ui.hbox([ui.lbl("Tax policy", 8, ui.C_TEXT), ui.option(names, pols.find(str(c.policy)), func(i): co.set_policy(wi, pols[i]))]))
		var tr := ui.hbox([ui.lbl("Production targets", 8, ui.C_TEXT)])
		for ri in co.TARGETABLE:
			var cur := int((c.targets as Dictionary).get(str(ri), 0))
			var lv: Array = [0, 20, 50, 100]
			var o2: Array = []
			for x in lv:
				o2.append("%s %s" % [g.db.res(ri).name, "off" if x == 0 else str(x)])
			tr.add_child(ui.option(o2, lv.find(cur) if lv.has(cur) else 0, func(i): co.set_target(wi, ri, lv[i])))
		ui.body.add_child(tr)
		if st == 1:
			var hl: String = co.hub_lock(wi)
			var mk := str(co.MEGA_OF.get(str(c.template), ""))
			var crown: String = (" Crowned with the %s: %s" % [str(g.db.mega_by_key[mk].name), str(g.db.mega_by_key[mk].get("desc", ""))]) if mk != "" and g.db.mega_by_key.has(mk) else ""
			ui.body.add_child(ui.btn("Raise to a Great station  ₢%s + 30 Hull plating, 10 Machinery, 4 Adv components" % g.fmt(co.hub_cost(wi)), func(): co.raise_hub(wi), hl != "", hl if hl != "" else "A shipyard, room for one more ship on guard and more traffic." + crown, 8))
	ui.body.add_child(ui.header("YOUR STATIONS"))
	var any := false
	var mine := Page.grid(ui, 330.0, 3)
	ui.body.add_child(mine)
	for k in range(g.S.worlds.size()):
		if co.stage(k) > 0:
			any = true
			var c2: Dictionary = co.colony(k)
			var tm: Dictionary = co.TEMPLATES[str(c2.template)]
			mine.add_child(Page.card(ui, Page.cell_w(mine), {"px": Vector2(100, 76), "col": tm.col, "title": str(g.db.planets[k].name), "tag": str(co.STAGES[co.stage(k)]), "sub": str(tm.name),
				"chips": [["%d people" % int(c2.pop), ui.C_CYAN], ["₢%s/s" % g.fmt(co.tax_rate(k)), ui.C_GOLD], ["₢%s waiting" % g.fmt(g.accounts.held(k)), ui.C_GOLD]]}.merged(Models.of("colony", str(c2.template)))))
	if not any:
		ui.body.add_child(ui.lbl("None yet.", 8, ui.C_DIM))
