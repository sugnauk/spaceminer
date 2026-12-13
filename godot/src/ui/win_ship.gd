extends RefCounted
## Ship windows: upgrades, shipyard (hull list, stats, equipment deltas) and
## the fleet tab. Split out of ui.gd, which keeps forwarders.

const UI := preload("res://src/ui/ui.gd")

var ui: UI
var g

func _init(owner_ui):
	ui = owner_ui
	g = owner_ui.g

func build_upgrades():
	ui.body.add_child(ui.wrap_lbl("Upgrades improve your own ship and the whole fleet. Costs grow per level.", 8, ui.C_DIM, 600))
	if ui.remote_shop():
		ui.body.add_child(ui.guide_note("outfit", "Upgrades"))
	for u in g.db.data.UP:
		var lvl := int(g.S.upgrades[u.key])
		var cost: int = g.price(u.base, u.grow, lvl)
		var maxed := lvl >= int(u.max)
		var um: Dictionary = g.upgrade_mats(lvl)
		var ptxt: String = g.fmt(cost) + " CR" + ("" if um.is_empty() else "\n+ " + g.db.mats_text(um))
		var b := ui.shop_gate(ui.btn(("MAX" if maxed else ptxt), func(): g.buy_upgrade(u.key), maxed or not g.industry.can_pay(cost, um), g.industry.missing_text(cost, um)), "outfit", not maxed, ptxt)
		b.custom_minimum_size.x = 140
		var info := ui.vbox([ui.lbl(u.name + "  Lv " + str(lvl) + "/" + str(int(u.max)), 16), ui.lbl(u.desc, 8, ui.C_DIM)])
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var pb := ui.bar(120, 6, ui.C_ACC)
		pb.value = float(lvl) / float(u.max)
		ui.body.add_child(ui.hbox([info, pb, b]))

# ---------------------------------------------------------- shipyard tab


func stat_line(name: String, a: float, b: float, fmt := "%d") -> HBoxContainer:
	var d := b - a
	var col := ui.C_TEXT if absf(d) < 0.001 else (Color("#7be07b") if d > 0 else ui.C_BAD)
	var l1 := ui.lbl(name, 8, ui.C_DIM)
	l1.custom_minimum_size.x = 110
	var l2 := ui.lbl(fmt % b, 8, col)
	l2.custom_minimum_size.x = 70
	var l3 := ui.lbl(("" if absf(d) < 0.001 else ("+" if d > 0 else "") + fmt % d), 8, col)
	return ui.hbox([l1, l2, l3])


func hull_stats(i: int) -> Dictionary:
	var h: Dictionary = g.db.hull(i)
	return {"Mining power": 45.0 * float(h.hp), "Cargo bonus": float(h.cap), "Top speed": 200.0 * float(h.spd), "Accel (t/m)": float(h.thrust) / float(h.mass) * 100.0,
		"Turn rate": float(h.turn), "Weapon mounts": float(h.mounts), "Companions": float(h.drones), "Cooling x": float(h.cool), "Reactor x": float(h.energy), "Mass": float(h.mass)}


func build_shipyard():
	var remote := ui.remote_shop()
	if ui.sel_hull < 0 or (remote and not g.S.hull_owned.has(ui.sel_hull)):
		ui.sel_hull = int(g.S.hull_id)
	if remote:
		ui.body.add_child(ui.guide_note("yard", "New hulls and equipment"))
	var cols := HBoxContainer.new()
	ui.body.add_child(cols)
	# hull list
	var list := VBoxContainer.new()
	list.custom_minimum_size.x = 240
	cols.add_child(list)
	var tiers := ["", "TIER 1 CIVILIAN PROSPECTORS", "TIER 2 COMMERCIAL VESSELS", "TIER 3 SPECIALIST INDUSTRIAL", "TIER 4 HEAVY CAPITAL", "TIER 5 EXOTIC"]
	for t in range(1, 6):
		var any := false
		for i in range(g.db.data.HULLS.size()):
			any = any or (int(g.db.hull(i).tier) == t and (not remote or g.S.hull_owned.has(i)))
		if not any:
			continue
		list.add_child(ui.lbl(tiers[t], 8, ui.C_ACC))
		for i in range(g.db.data.HULLS.size()):
			var h: Dictionary = g.db.hull(i)
			if int(h.tier) != t:
				continue
			var owned: bool = g.S.hull_owned.has(i)
			if remote and not owned:
				continue
			var tag = " [ACTIVE]" if i == int(g.S.hull_id) else (" (owned)" if owned else "  " + g.fmt(g.hull_cost(i)) + " CR")
			var b := ui.btn(h.name + tag, func(): ui.sel_hull = i, false, h.desc + "\nRole: " + h.role, 8)
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			if i == ui.sel_hull:
				b.add_theme_color_override("font_color", ui.C_GOLD)
			list.add_child(ui.hbox([ui.icon(g.drawer.hull_sprite(i).tex, 1.0), b]))
	# preview and stats
	var mid := VBoxContainer.new()
	mid.custom_minimum_size.x = 300
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(mid)
	var pv = ui.Preview.new(g)
	pv.hull = ui.sel_hull
	mid.add_child(pv)
	var h: Dictionary = g.db.hull(ui.sel_hull)
	mid.add_child(ui.lbl(h.name.to_upper() + "  •  " + h.role, 16, ui.C_GOLD))
	mid.add_child(ui.wrap_lbl(h.desc + (". Special: " + str(h.special) if h.has("special") else ""), 8, ui.C_DIM, 290))
	var a := ui.hull_stats(int(g.S.hull_id))
	var b2 := ui.hull_stats(ui.sel_hull)
	for k in a:
		mid.add_child(ui.stat_line(k, float(a[k]), float(b2[k]), "%.1f" if float(b2[k]) < 10 else "%d"))
	var lock: String = g.hull_lock(ui.sel_hull)
	if ui.sel_hull != int(g.S.hull_id):
		var owned2: bool = g.S.hull_owned.has(ui.sel_hull)
		var mats: Dictionary = h.get("mats", {})
		var label = "Fly this hull" if owned2 else "Buy " + g.fmt(g.hull_cost(ui.sel_hull)) + " CR" + ("" if mats.is_empty() else " + " + g.db.mats_text(mats))
		mid.add_child(ui.shop_gate(ui.btn(label, func(): g.select_hull(ui.sel_hull), lock != "" or (not owned2 and not g.industry.can_pay(g.hull_cost(ui.sel_hull), mats)), g.industry.missing_text(g.hull_cost(ui.sel_hull), mats)), "yard", not owned2, label))
		if lock != "":
			mid.add_child(ui.lbl(lock, 8, ui.C_BAD))
	# mastery
	mid.add_child(ui.spacer())
	var m: Dictionary = g.progress.mastery()
	mid.add_child(ui.lbl("MASTERY " + str(g.progress.mastery_level()) + "/5  (" + str(int(m.xp)) + " xp)  " + g.db.hull(int(g.S.hull_id)).name, 8, Color("#c79bff")))
	var specs := HBoxContainer.new()
	for sp in g.db.data.MASTERY:
		var active: bool = str(m.spec) == sp.key
		var tip: String = sp.desc + ":\nRank 1 (Lv1): " + sp.ranks[0] + "\nRank 2 (Lv3): " + sp.ranks[1] + "\nRank 3 (Lv5): " + sp.ranks[2]
		var sb2 := ui.btn(("> " if active else "") + sp.name, func(): g.progress.choose_spec(sp.key), g.progress.mastery_level() < 1, tip, 8)
		specs.add_child(sb2)
	mid.add_child(specs)
	if str(m.spec) != "":
		var rank: int = g.ship.spec(str(m.spec))
		for sp in g.db.data.MASTERY:
			if sp.key == m.spec:
				for r in range(3):
					mid.add_child(ui.lbl(("✓ " if rank > r else "  ") + sp.ranks[r], 8, Color("#7be07b") if rank > r else ui.C_DIM))
	# equipment
	var eqcol := VBoxContainer.new()
	eqcol.custom_minimum_size.x = 330
	eqcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(eqcol)
	eqcol.add_child(ui.lbl("EQUIPMENT", 16, ui.C_ACC))
	var grid := GridContainer.new()
	grid.columns = 3
	for slot in g.db.slots:
		var cur: Dictionary = g.db.eq(slot, int(g.S.equipment[slot]))
		var sbn := ui.btn(slot.to_upper() + "\n" + cur.name, func(): ui.sel_slot = slot, false, "", 8)
		sbn.custom_minimum_size = Vector2(110, 30)
		if slot == ui.sel_slot:
			sbn.add_theme_color_override("font_color", ui.C_GOLD)
		grid.add_child(sbn)
	eqcol.add_child(grid)
	var items: Array = g.db.data.EQUIPMENT[ui.sel_slot]
	var curi := int(g.S.equipment[ui.sel_slot])
	for i in range(items.size()):
		var e: Dictionary = items[i]
		var owned3: bool = g.S.owned[ui.sel_slot].has(i)
		if remote and not owned3 and i != curi:
			continue
		var lk: String = g.equip_lock(ui.sel_slot, i)
		var mats2: Dictionary = e.get("mats", {})
		var price_t = "ACTIVE" if i == curi else ("Fit" if owned3 else g.fmt(float(e.cost)) + " CR" + ("" if mats2.is_empty() else " + mats"))
		var tip2: String = e.desc + "\n" + ui.eq_summary(ui.sel_slot, e) + ("\nCost: " + g.db.mats_text(mats2) if not mats2.is_empty() else "") + ("\n" + lk if lk != "" else "")
		var eb := ui.shop_gate(ui.btn(price_t, func(): g.equip(ui.sel_slot, i), i == curi or lk != "" or (not owned3 and not g.industry.can_pay(float(e.cost), mats2)), tip2, 8), "gear", not owned3 and lk == "", str(price_t))
		eb.custom_minimum_size.x = 92
		var info := ui.vbox([ui.lbl(e.name, 8, ui.C_GOLD if i == curi else (ui.C_TEXT if lk == "" else ui.C_DIM)), ui.wrap_lbl(ui.eq_summary(ui.sel_slot, e), 8, ui.C_DIM, 220), ui.wrap_lbl(ui.eq_delta(ui.sel_slot, items[curi], e), 8, Color("#9fe8ff"), 220)])
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		eqcol.add_child(ui.hbox([info, eb]))
	eqcol.add_child(ui.spacer())
	eqcol.add_child(ui.lbl("LOADOUTS", 8, ui.C_ACC))
	for k in range(4):
		var l: Dictionary = g.S.loadouts[k]
		var name: String = l.get("name", "Loadout " + str(k + 1))
		var text = name + (": " + g.db.hull(int(l.hull)).name if not l.is_empty() else " (empty)")
		var row := ui.hbox([ui.lbl(text, 8), ui.btn("Save", func(): g.save_loadout(k, "Loadout " + str(k + 1)), false, "Store current hull and equipment", 8),
			ui.btn("Apply", func(): g.notify(g.apply_loadout(k)), l.is_empty(), "", 8)])
		eqcol.add_child(row)


func eq_summary(slot: String, e: Dictionary) -> String:
	match slot:
		"weapon": return str(e.kind).to_upper() + " dmg x" + str(e.dmg) + " • range " + str(e.range) + " • " + str(e.energy) + " E/s • " + str(e.heat) + " heat/s"
		"engine": return "thrust x" + str(e.thrust) + " • speed x" + str(e.speed) + " • turn x" + str(e.turn) + " • mass " + str(e.mass)
		"cargo": return "+" + str(e.cap) + " cargo • mass " + str(e.mass)
		"reactor": return str(e.output) + " E/s • capacitor " + str(e.capacitor) + (" • +" + str(e.heat) + " heat/s" if int(e.heat) > 0 else "")
		"scanner": return "range " + str(e.range) + " • rare +" + str(int(float(e.rare) * 100)) + "%"
		"tractor": return "reach " + str(e.reach) + " • " + str(e.rate) + " ore/s • " + str(e.streams) + " streams"
		"bay": return str(e.drones.size()) + " companions"
		"cooling": return str(e.cool) + " cooling/s • buffer " + str(e.buffer)
		"aux": return str(e.desc)
	return ""


func eq_delta(slot: String, a: Dictionary, b: Dictionary) -> String:
	var keys := {"weapon": ["dmg", "range", "energy", "heat"], "engine": ["thrust", "speed", "turn", "mass"], "cargo": ["cap", "mass"], "reactor": ["output", "capacitor"],
		"scanner": ["range", "rare"], "tractor": ["reach", "rate", "streams"], "cooling": ["cool", "buffer"], "bay": [], "aux": []}
	var parts: Array = []
	for k in keys[slot]:
		var d := float(b.get(k, 0)) - float(a.get(k, 0))
		if absf(d) > 0.001:
			parts.append(k + " " + ("+" if d > 0 else "") + str(snappedf(d, 0.01)))
	return "vs fitted: " + (", ".join(parts) if not parts.is_empty() else "same")

# -------------------------------------------------------------- fleet tab


func build_fleet_tab():
	var w: Dictionary = g.world()
	var wi := int(g.S.current)
	var counts := {}
	for u in w.units:
		counts[int(u.kind)] = int(counts.get(int(u.kind), 0)) + 1
	var info := ui.lbl("", 8, ui.C_DIM)
	ui.add_live(info, func():
		var mined := 0.0
		var hauled := 0.0
		for u in w.units:
			mined += float(u.mined)
			hauled += float(u.hauled)
		return str(w.units.size()) + " vehicles at " + g.db.planets[wi].name + " • " + str(g.progress.units_total()) + " corporation-wide • lifetime here: " + g.fmt(mined) + " ore cut, " + g.fmt(hauled) + " hauled")
	info.text = "…"
	ui.body.add_child(info)
	ui.body.add_child(ui.header("Fleets"))
	var fleet_names: Array = []
	for f in g.S.fleets:
		fleet_names.append(f.name)
	var res_names := ["Any resource"]
	var res_ids := [-1]
	for r in g.db.planets[wi].resources:
		if not res_ids.has(int(r)):
			res_ids.append(int(r))
			res_names.append(g.db.res(int(r)).name)
	for fi in range(g.S.fleets.size()):
		var f: Dictionary = g.S.fleets[fi]
		var n := 0
		for u in w.units:
			if int(u.get("fleet", 0)) == fi:
				n += 1
		var name := LineEdit.new()
		name.text = f.name
		name.custom_minimum_size.x = 150
		name.add_theme_font_size_override("font_size", ui.fs(8))
		name.text_submitted.connect(func(t): f.name = t; name.release_focus(); ui.refresh())
		name.focus_exited.connect(func(): f.name = name.text)
		var sectors := ["All sectors"]
		for k in range(8):
			sectors.append("Sector " + str(k + 1))
		ui.body.add_child(ui.hbox([name, ui.lbl(str(n) + " here", 8, ui.C_DIM),
			ui.option(sectors, int(f.sector) + 1, func(i): f.sector = i - 1),
			ui.option(g.fleet.BEHAVIORS, g.fleet.BEHAVIORS.find(str(f.behavior)), func(i): f.behavior = g.fleet.BEHAVIORS[i]),
			ui.option(res_names, maxi(0, res_ids.find(int(f.pref))), func(i): f.pref = res_ids[i])]))
	ui.body.add_child(ui.btn("+ New fleet", func(): g.S.fleets.append({"name": "Fleet " + str(g.S.fleets.size() + 1), "sector": -1, "behavior": "balanced", "pref": -1}), g.S.fleets.size() >= 8, "", 8))
	ui.body.add_child(ui.header("Build vehicles"))
	var fpw: Vector2 = g.industry.power(wi)
	ui.body.add_child(ui.wrap_lbl("Vehicles draw %d of this planet's %d power (grid demand %d). Each extra vehicle raises every vehicle's draw; an underpowered grid slows the fleet and cuts its mining. Prices climb steeply with each unit of a kind." % [int(g.industry.fleet_power(wi)), int(fpw.x), int(fpw.y)], 8, ui.C_BAD if fpw.x < fpw.y else ui.C_DIM, 600))
	if ui.remote_shop():
		ui.body.add_child(ui.guide_note("fleet", "Drones and vehicles"))
	else:
		ui.body.add_child(ui.hbox([ui.lbl("Assign new vehicles to:", 8, ui.C_DIM), ui.option(fleet_names, ui.build_fleet, func(i): ui.build_fleet = i)]))
	for k in range(0 if ui.remote_shop() else g.db.data.UNITS.size()):
		var u: Dictionary = g.db.unit(k)
		var cost: int = g.unit_cost(k)
		var lock: String = g.unit_lock(k)
		var mats: Dictionary = u.get("mats", {})
		var b := ui.shop_gate(ui.btn(g.fmt(cost) + " CR" + ("" if mats.is_empty() else " + mats"), func(): g.buy_unit(k, ui.build_fleet), lock != "" or not g.industry.can_pay(cost, mats), lock if lock != "" else g.industry.missing_text(cost, mats), 8), "fleet", lock == "", g.fmt(cost) + " CR")
		b.custom_minimum_size.x = 120
		var stats := str(u.role).to_upper() + " • power " + str(u.get("power", 0)) + " • speed " + str(u.spd) + (" • dmg " + str(u.dmg) if float(u.dmg) > 0 else "") + (" • cargo " + str(u.cap) if int(u.cap) > 0 else "")
		var inf := ui.vbox([ui.lbl(u.name + "  ×" + str(counts.get(k, 0)), 8, ui.C_TEXT if lock == "" else ui.C_DIM), ui.wrap_lbl(u.desc, 8, ui.C_DIM, 300), ui.lbl(stats + ("   " + lock if lock != "" else ""), 8, ui.C_BAD if lock != "" else ui.C_DIM)])
		inf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var ic := ui.icon(g.drawer.unit_sprite(k).tex, 2.0)
		ic.custom_minimum_size = Vector2(64, 28)
		ui.body.add_child(ui.hbox([ic, inf, b]))
	ui.body.add_child(ui.header("Vehicles"))
	var open_planets: Array = []
	var open_names: Array = ["Relocate…"]
	for pi in range(g.db.planets.size()):
		if g.progress.planet_open(pi) and pi != wi:
			open_planets.append(pi)
			open_names.append("→ " + g.db.planets[pi].name)
	for k in counts:
		var u: Dictionary = g.db.unit(int(k))
		var kk := int(k)
		ui.body.add_child(ui.hbox([ui.lbl(u.name + " ×" + str(counts[k]), 8, ui.C_TEXT),
			ui.option(["Assign all to…"] + fleet_names, 0, func(i):
				if i > 0:
					for x in w.units:
						if int(x.kind) == kk and not x.get("companion", false):
							x.fleet = i - 1),
			ui.option(open_names, 0, func(i):
				if i > 0:
					var moved := 0
					for x in w.units.duplicate():
						if int(x.kind) == kk and not x.get("companion", false):
							g.fleet.relocate(x, wi, open_planets[i - 1])
							moved += 1
					g.notify(str(moved) + " " + u.name + " relocating to " + g.db.planets[open_planets[i - 1]].name))]))
	var shown := 0
	for x in w.units:
		if shown >= 40:
			ui.body.add_child(ui.lbl("… and " + str(w.units.size() - 40) + " more", 8, ui.C_DIM))
			break
		shown += 1
		var u: Dictionary = g.db.unit(int(x.kind))
		var cap: int = g.fleet.capacity(x)
		var task := ui.lbl("", 8, ui.C_DIM)
		task.custom_minimum_size.x = 160
		ui.add_live(task, func(): return g.fleet.task(x) + ("  " + str(g.total(x.cargo)) + "/" + str(cap) if cap > 0 else ""))
		task.text = g.fleet.task(x)
		var prod := ui.lbl("", 8, ui.C_DIM)
		ui.add_live(prod, func(): return "cut " + g.fmt(float(x.mined)) + " • hauled " + g.fmt(float(x.hauled)))
		var nm := ui.lbl(u.name + " #" + str(x.uid) + (" (escort)" if x.get("companion", false) else ""), 8, ui.C_TEXT)
		nm.custom_minimum_size.x = 170
		var row := ui.hbox([nm, ui.option(fleet_names, int(x.get("fleet", 0)), func(i): x.fleet = i), task, prod])
		if not x.get("companion", false):
			row.add_child(ui.option(open_names, 0, func(i):
				if i > 0:
					g.fleet.relocate(x, wi, open_planets[i - 1])))
		ui.body.add_child(row)

# ----------------------------------------------------------- industry tab
