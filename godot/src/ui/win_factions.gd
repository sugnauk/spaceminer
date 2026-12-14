extends RefCounted
## Faction windows: factions, diplomacy pages, your stations and military.
## Split out of ui.gd, which keeps forwarders.

const UI := preload("res://src/ui/ui.gd")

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
		for t in co.ORDER:
			var d: Dictionary = co.TEMPLATES[t]
			var b := ui.btn("Open a " + str(d.name), func(): co.found(wi, t), lock != "", lock if lock != "" else str(d.desc), 8)
			b.custom_minimum_size = Vector2(240, 30)
			var info := ui.wrap_lbl(str(d.desc), 8, d.col, 480)
			ui.body.add_child(ui.hbox([b, info]))
	else:
		var c: Dictionary = co.colony(wi)
		var d: Dictionary = co.TEMPLATES[str(c.template)]
		ui.body.add_child(ui.lbl(str(d.name) + ": " + str(d.desc), 8, d.col))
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
			ui.body.add_child(ui.btn("Raise to a Great station  %s CR + 30 Hull plating, 10 Machinery, 4 Adv components" % g.fmt(co.hub_cost(wi)), func(): co.raise_hub(wi), hl != "", hl if hl != "" else "A shipyard, +4 command points and more traffic." + crown, 8))
	ui.body.add_child(ui.header("YOUR STATIONS"))
	var any := false
	for k in range(g.S.worlds.size()):
		if co.stage(k) > 0:
			any = true
			var c2: Dictionary = co.colony(k)
			ui.body.add_child(ui.lbl("%s  •  %s  •  %s  •  %d people  •  %s CR/s  •  %s CR waiting" % [g.db.planets[k].name, co.TEMPLATES[str(c2.template)].name, co.STAGES[co.stage(k)], int(c2.pop), g.fmt(co.tax_rate(k)), g.fmt(g.accounts.held(k))], 8, co.TEMPLATES[str(c2.template)].col))
	if not any:
		ui.body.add_child(ui.lbl("None yet.", 8, ui.C_DIM))

## Military window: shipyard queue, war fleets and doctrines, salvaged tech.


func build_military():
	var cb = g.combat
	var wi := int(g.S.current)
	var nv: Dictionary = cb.navy()
	var yard: bool = not cb.shipyard(wi).is_empty()
	ui.body.add_child(ui.wrap_lbl("Warships are built from credits and factory parts at a shipyard, one hull at a time. Command points (%d of %d used) grow with your home space and your stations. Raids only come where hostile factions live, or once you own many stations; your home sectors can never be taken." % [cb.command_used(), cb.command_cap()], 8, ui.C_DIM, 760))
	ui.body.add_child(ui.header("Shipyard at " + g.db.planets[wi].name + ("" if yard else "  (none: build one in Industry)")))
	for q in nv.queue:
		var row := ui.hbox([ui.lbl(str(cb.cls(str(q.cls)).name) + " at " + g.db.planets[int(q.wi)].name, 8, ui.C_TEXT)])
		var pb := ui.bar(160, 6, ui.C_GOLD)
		ui.add_live(pb, func(): return float(q.prog))
		pb.value = float(q.prog)
		row.add_child(pb)
		ui.body.add_child(row)
	var names: Array = []
	for f in nv.fleets:
		names.append(str(f.name))
	ui.body.add_child(ui.hbox([ui.lbl("Assign new warships to:", 8, ui.C_DIM), ui.option(names, clampi(ui.war_fleet, 0, names.size() - 1), func(i): ui.war_fleet = i)]))
	var grid := GridContainer.new()
	grid.columns = 2
	for k in cb.ORDER:
		var c: Dictionary = cb.cls(k)
		var lock: String = cb.build_lock(k, wi)
		var mt: String = g.db.mats_text(cb.mats(k))
		var b := ui.btn(str(c.name) + "\n" + g.fmt(float(c.cost)) + " CR + " + mt, func(): cb.order(k, wi, ui.war_fleet), lock != "", lock if lock != "" else str(c.role), 8)
		b.custom_minimum_size = Vector2(250, 34)
		var best: Array = []
		for sz in ["small", "light", "medium", "heavy", "capital"]:
			if float(cb.COUNTER[k][sz]) >= 1.4:
				best.append(sz)
		var inf := ui.vbox([ui.lbl(str(c.role), 8, ui.C_TEXT if lock == "" else ui.C_DIM), ui.lbl("Strong vs %s  •  %d CP" % ["/".join(best) if not best.is_empty() else "all-round", int(c.cp)], 8, ui.C_DIM)])
		inf.custom_minimum_size.x = 250
		grid.add_child(ui.hbox([b, inf]))
	ui.body.add_child(grid)
	ui.body.add_child(ui.header("War fleets"))
	for fi in range(nv.fleets.size()):
		var f: Dictionary = nv.fleets[fi]
		var counts := {}
		for w in g.S.worlds:
			for s in w.get("warships", []):
				if str(s.fac) == "you" and int(s.fleet) == fi:
					counts[str(s.cls)] = int(counts.get(str(s.cls), 0)) + 1
		var comp: Array = []
		for k in counts:
			comp.append(str(counts[k]) + " " + str(cb.cls(k).name))
		var docs: Array = cb.DOCTRINES
		var tgt_names := ["No siege target"]
		var tgt_keys := [[-1, -1]]
		var secs: Array = g.claims.sectors(wi)
		for k in range(secs.size()):
			if g.factions.is_ai(str(secs[k].owner)):
				tgt_names.append("Sector %d (%s)" % [k + 1, g.factions.def(str(secs[k].owner)).short])
				tgt_keys.append([wi, k])
		var cur := 0
		for i in range(tgt_keys.size()):
			if tgt_keys[i] == f.get("target", [-1, -1]):
				cur = i
		var retreats := [0.1, 0.3, 0.5]
		ui.body.add_child(ui.hbox([ui.lbl(str(f.name), 8, ui.C_GOLD),
			ui.option(docs.map(func(x): return x.capitalize()), maxi(0, docs.find(str(f.doctrine))), func(i): f.doctrine = docs[i]),
			ui.option(["Retreat at 10%", "Retreat at 30%", "Retreat at 50%"], maxi(0, retreats.find(float(f.get("retreat", 0.3)))), func(i): f.retreat = retreats[i]),
			ui.option(tgt_names, cur, func(i): f.target = tgt_keys[i]),
			ui.check_btn("Replace losses", f.get("auto", true), func(on): f.auto = on)]))
		ui.body.add_child(ui.lbl(("  " + ", ".join(comp)) if not comp.is_empty() else "  No ships yet", 8, ui.C_DIM))
		ui.body.add_child(ui.lbl("  " + str(cb.DOCTRINE_TEXT[str(f.doctrine)]), 8, ui.C_DIM))
	ui.body.add_child(ui.btn("+ New war fleet", func(): nv.fleets.append({"name": "Battle group " + str(nv.fleets.size()), "doctrine": "aggressive", "retreat": 0.3, "target": [-1, -1], "auto": true, "want": {}}), nv.fleets.size() >= 4, "", 8))
	ui.body.add_child(ui.header("Faction technology"))
	ui.body.add_child(ui.wrap_lbl("Salvage foreign wrecks (fly your ship over them) for tech fragments. Every %d fragments reverse-engineer a faction module for all your warships. Carriers and dreadnoughts need at least one." % cb.FRAGMENTS, 8, ui.C_DIM, 760))
	for k in cb.TECH:
		var t: Dictionary = cb.TECH[k]
		var got: bool = cb.has_tech(k)
		ui.body.add_child(ui.lbl(("✓ " if got else "  ") + str(t.name) + "  •  " + str(t.desc) + ("" if got else "  (%s fragments: %d/%d)" % [g.factions.def(str(t.fac)).short, int(nv.frag.get(str(t.fac), 0)), cb.FRAGMENTS]), 8, g.factions.color(str(t.fac)) if got else ui.C_DIM))
