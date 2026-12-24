extends RefCounted
## Faction windows: factions, diplomacy pages, your stations and warships.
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
		ui.body.add_child(ui.lbl("Station kit: %s CR + 40 Steel, 10 Electronics, 12 Fuel cells" % g.fmt(co.colony_cost(wi)), 8, ui.C_TEXT))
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
		ui.body.add_child(ui.lbl("Taxes %s CR/s  •  goods supplied %d%%  •  earned %s CR in total" % [g.fmt(co.tax_rate(wi)), int(float(c.get("met", 1.0)) * 100.0), g.fmt(float(c.made))], 8, ui.C_DIM))
		var acct := ui.lbl("", 8, ui.C_GOLD)
		ui.add_live(acct, func(): return "Station account: %s CR waiting%s" % [g.fmt(g.accounts.held(wi)), " (full: dock to collect)" if g.accounts.full(wi, "tax", co.tax_rate(wi)) and co.tax_rate(wi) > 0.0 else ", dock at the station to collect"])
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
			ui.body.add_child(ui.btn("Raise to a Great station  %s CR + 30 Hull plating, 10 Machinery, 4 Adv components" % g.fmt(co.hub_cost(wi)), func(): co.raise_hub(wi), hl != "", hl if hl != "" else "A shipyard, room to base 4 more warships and more traffic." + crown, 8))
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
				"chips": [["%d people" % int(c2.pop), ui.C_CYAN], ["%s CR/s" % g.fmt(co.tax_rate(k)), ui.C_GOLD], ["%s CR waiting" % g.fmt(g.accounts.held(k)), ui.C_GOLD]]}.merged(Models.of("colony", str(c2.template)))))
	if not any:
		ui.body.add_child(ui.lbl("None yet.", 8, ui.C_DIM))

## Warships (v0.79, the end of the Military page): a section at the foot of
## Corp > Fleet. One order per planet (Guard station / Escort me), a
## shipyard queue and what's based here. Faction modules for warships are
## in Records > Factions > Foreign tech.
func build_warships():
	var cb = g.combat
	var wi := int(g.S.current)
	var nv: Dictionary = cb.navy()
	var yard: bool = not cb.shipyard(wi).is_empty()
	ui.body.add_child(ui.header("Warships at %s  •  %d of %d based" % [g.db.planets[wi].name, cb.based(wi), cb.based_cap(wi)]))
	ui.body.add_child(Page.intro(ui, "Built one hull at a time at a shipyard (Industry). Damaged ships fall back to repair, and losses are replaced while the yard has parts."))
	var ords: Array = cb.ORDERS
	ui.body.add_child(ui.hbox([ui.lbl("Order here:", 8, ui.C_DIM),
		ui.option(ords.map(func(x): return str(cb.ORDER_NAMES[x])), maxi(0, ords.find(cb.war_order(wi))), func(i): cb.set_war_order(wi, ords[i])),
		ui.check_btn("Replace losses", nv.fleets[0].get("auto", true), func(on): nv.fleets[0].auto = on)]))
	ui.body.add_child(ui.lbl("  " + str(cb.ORDER_TEXT[cb.war_order(wi)]), 8, ui.C_DIM))
	var counts := {}
	for s in g.S.worlds[wi].get("warships", []):
		if str(s.fac) == "you" and not s.has("from"):
			counts[str(s.cls)] = int(counts.get(str(s.cls), 0)) + 1
	var comp: Array = []
	for k in counts:
		comp.append(str(counts[k]) + " " + str(cb.cls(k).name))
	ui.body.add_child(ui.lbl(("  Based here: " + ", ".join(comp)) if not comp.is_empty() else "  No warships based here yet", 8, ui.C_TEXT))
	for q in nv.queue:
		var row := ui.hbox([ui.lbl("  Building: " + str(cb.cls(str(q.cls)).name) + " at " + g.db.planets[int(q.wi)].name, 8, ui.C_TEXT)])
		var pb := ui.bar(160, 6, ui.C_GOLD)
		ui.add_live(pb, func(): return float(q.prog))
		pb.value = float(q.prog)
		row.add_child(pb)
		ui.body.add_child(row)
	if not yard:
		ui.body.add_child(ui.lbl("  No shipyard here: point-defence turrets only.", 8, ui.C_DIM))
	var grid := Page.grid(ui, 330.0, 3)
	for k in cb.ORDER:
		var c: Dictionary = cb.cls(k)
		var lock: String = cb.build_lock(k, wi)
		var best: Array = []
		for sz in ["small", "light", "medium", "heavy", "capital"]:
			if float(cb.COUNTER[k][sz]) >= 1.4:
				best.append(sz)
		var chips: Array = [["Strong vs " + "/".join(best) if not best.is_empty() else "All-round", ui.C_CYAN]]
		if counts.has(k):
			chips.append(["%d based here" % int(counts[k]), ui.C_GOOD])
		grid.add_child(Page.tile(ui, Page.cell_w(grid), 128.0, {"title": str(c.name), "tag": g.fmt(float(c.cost)) + " CR", "tag_col": ui.C_GOLD,
			"sub": str(c.role), "chips": chips, "lines": [["Needs " + g.db.mats_text(cb.mats(k)), ui.C_DIM]],
			"acts": [ui.btn("Build", func(): cb.order(k, wi), lock != "", lock if lock != "" else str(c.role), 8)]}.merged(Models.pic(str(FStyle.SHIPS.you.get(k, "vx_war_fighter"))))))
	ui.body.add_child(grid)
	ui.body.add_child(ui.btn("Faction modules for warships (Foreign tech)", func(): ui.open("foreign_tech"), false, "", 8))
