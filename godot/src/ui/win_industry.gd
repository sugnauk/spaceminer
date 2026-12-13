extends RefCounted
## Industry windows: industry, sectors, goals, research, market and the
## mission board. Split out of ui.gd, which keeps forwarders.

const UI := preload("res://src/ui/ui.gd")

var ui: UI
var g

func _init(owner_ui):
	ui = owner_ui
	g = owner_ui.g

func build_industry():
	var wi := int(g.S.current)
	var w: Dictionary = g.world()
	if g.goals_ui:
		g.goals_ui.build(ui.body)
	var pw: Vector2 = g.industry.power(wi)
	ui.body.add_child(ui.lbl("Power " + str(int(pw.x)) + " supply / " + str(int(pw.y)) + " demand (vehicles " + str(int(g.industry.fleet_power(wi))) + ")" + ("  (UNDERPOWERED)" if pw.x < pw.y else "") + "   •   Storage " + str(g.industry.stock_total()) + "/" + str(g.industry.storage_cap()), 8, ui.C_BAD if pw.x < pw.y else ui.C_DIM))
	ui.body.add_child(ui.header("Station position on the ring"))
	var local: int = g.rocks.local_ore(wi)
	var total: int = g.rocks.remaining(w)
	var share := 0.0 if total <= 0 else float(local) / float(total)
	ui.body.add_child(ui.lbl("The ring turns past the station: a full turn takes about %d min. Ore within reach now: %s of %s left on the ring." % [int(g.ring_turn_minutes(wi)), g.fmt(float(local)), g.fmt(float(total))], 8, ui.C_DIM))
	var rc: float = g.relocate_cost(wi)
	var rb := ui.btn("Relocate station to the richest arc\n" + g.fmt(rc) + " CR", func(): g.relocate_station(), float(g.S.credits) < rc or total <= 0,
		"Moves the station along the ring so the densest untouched arc flows in next. Vehicles and structures move with it. Worth it when the nearby belt is stripped (%d%% of the ring's ore is in reach)." % int(share * 100.0), 8)
	rb.custom_minimum_size = Vector2(300, 34)
	ui.body.add_child(rb)
	ui.build_sectors(wi)
	ui.body.add_child(ui.header("Construct at " + g.db.planets[wi].name))
	if ui.remote_shop():
		ui.body.add_child(ui.guide_note("modules", "Station modules"))
	var grid := GridContainer.new()
	grid.columns = 3
	for b in ([] if ui.remote_shop() else g.db.data.STRUCTURES):
		var ok: bool = g.industry.can_build(b.key)
		var tip: String = b.desc + ("" if ok else "\nRequires research: " + g.db.tech_by_key[b.research].name)
		var bt := ui.shop_gate(ui.btn(b.name + "\n" + g.fmt(float(b.cost)) + " CR", func(): g.industry.build(b.key, wi), not ok or float(g.S.credits) < float(b.cost), tip, 8), "modules", ok, b.name + "\n" + g.fmt(float(b.cost)) + " CR")
		bt.custom_minimum_size = Vector2(190, 34)
		grid.add_child(bt)
	ui.body.add_child(grid)
	ui.body.add_child(ui.header("Installations here"))
	if w.structures.is_empty():
		ui.body.add_child(ui.lbl("None yet. Field depots shorten hauling; refineries and plants turn ore into products.", 8, ui.C_DIM))
	for b in w.structures:
		var def: Dictionary = g.db.struct_by_key[b.key]
		var st := ui.lbl("", 8, ui.C_DIM)
		st.custom_minimum_size.x = 260
		ui.add_live(st, func(): return str(b.get("status", "")))
		st.text = str(b.get("status", ""))
		var row := ui.hbox([ui.icon(g.drawer.building_sprite(b.key).tex, 1.0), ui.lbl(def.name, 8)])
		if b.key in ["refinery", "factory"]:
			var recs: Array = g.industry.available_recipes(b.key)
			var names := ["Auto (goal first, then best value)"]
			var keys := ["auto"]
			for r in recs:
				keys.append(r.key)
				var outs: Array = []
				for k in r.out:
					outs.append(g.db.res(int(k)).name)
				names.append(", ".join(outs) + " ← " + g.db.mats_text(r.inp))
			row.add_child(ui.option(names, maxi(0, keys.find(str(b.get("recipe", "auto")))), func(i): b.recipe = keys[i]))
			var pb := ui.bar(80, 6, ui.C_GOLD)
			ui.add_live(pb, func(): return float(b.get("prog", 0.0)))
			row.add_child(pb)
		row.add_child(st)
		ui.body.add_child(row)
	ui.body.add_child(ui.header("Corporate stock"))
	ui.body.add_child(ui.wrap_lbl("Money ores are sold the moment they are delivered. Crafting materials are kept for the bench (X) and your plants. The exchange buys materials back at half price and sells them at full price.", 8, ui.C_DIM, 700))
	var sg := GridContainer.new()
	sg.columns = 3
	for i in range(g.db.res_count):
		if g.db.is_money(i):
			continue
		var have := int(g.S.stock[i])
		if have <= 0 and not g.S.discovered.get(str(i), false):
			continue
		var r: Dictionary = g.db.res(i)
		var name := ui.lbl(r.name + "  T" + str(g.db.tier(i)), 8, g.db.rarity_color(g.db.rarity(i)))
		name.custom_minimum_size.x = 120
		var cnt := ui.lbl("", 8, ui.C_TEXT)
		cnt.custom_minimum_size.x = 40
		ui.add_live(cnt, func(): return str(int(g.S.stock[i])))
		cnt.text = str(have)
		var bp: float = g.industry.material_buy_price(i)
		var buy := ui.shop_gate(ui.btn("Buy 10", func(): g.industry.buy_material(i, 10), float(g.S.credits) < bp * 10.0, "10 for " + g.fmt(bp * 10.0) + " CR", 8), "gear", true, "Buy")
		var sell := ui.shop_gate(ui.btn("Sell 10", func(): g.industry.sell_stock(i, 10), have <= 0, "Half price: about " + g.fmt(g.economy.price(i, wi) * 0.5) + " CR each", 8), "gear", true, "Sell")
		buy.custom_minimum_size.x = 52
		sell.custom_minimum_size.x = 52
		var cell := ui.hbox([name, cnt, buy, sell])
		cell.custom_minimum_size.x = 300
		sg.add_child(cell)
	ui.body.add_child(sg)
	ui.body.add_child(ui.header("Megastructures"))
	for m in g.db.data.MEGA:
		var stt: Dictionary = g.industry.mega_state(m.key)
		var ok2: bool = g.has_tech(m.research)
		var line := ui.vbox([ui.lbl(m.name, 16, ui.C_GOLD if ok2 else ui.C_DIM), ui.lbl(m.desc, 8, ui.C_DIM)])
		line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var right := VBoxContainer.new()
		if stt.is_empty():
			right.add_child(ui.btn("Survey site at " + g.db.planets[wi].name, func(): g.industry.mega_start(m.key, wi), not ok2, "Requires " + g.db.tech_by_key[m.research].name, 8))
		elif int(stt.stage) >= m.stages.size():
			right.add_child(ui.lbl("COMPLETE at " + g.db.planets[int(stt.planet)].name, 8, Color("#7be07b")))
		else:
			var s: Dictionary = m.stages[int(stt.stage)]
			right.add_child(ui.lbl("Stage " + str(int(stt.stage) + 1) + "/" + str(m.stages.size()) + ": " + s.name + " (" + g.db.planets[int(stt.planet)].name + ")", 8))
			if stt.funded:
				var pb3 := ui.bar(180, 6, ui.C_GOLD)
				ui.add_live(pb3, func(): return float(stt.progress))
				right.add_child(pb3)
			else:
				right.add_child(ui.lbl(g.fmt(float(s.credits)) + " CR + " + g.db.mats_text(s.mats), 8, ui.C_DIM))
				right.add_child(ui.btn("Supply stage", func(): g.industry.mega_fund(m.key), not g.industry.can_pay(float(s.credits), s.mats), g.industry.missing_text(float(s.credits), s.mats), 8))
		ui.body.add_child(ui.hbox([line, right]))

## Ring sectors: claim the arcs your vehicles may work and put outposts in them.


func build_sectors(wi: int):
	var cl = g.claims
	ui.body.add_child(ui.header("Ring sectors (%d of %d claimed)" % [cl.owned_count(wi), cl.SECTORS]))
	ui.body.add_child(ui.wrap_lbl("Vehicles only mine in sectors you own. Claims must border one you hold, and each claim on this planet costs more than the last. An outpost is a drop-off depot inside the sector.", 8, ui.C_DIM, 700))
	var grid := GridContainer.new()
	grid.columns = 2
	for k in range(cl.SECTORS):
		var s: Dictionary = cl.sectors(wi)[k]
		var mine: bool = cl.owned(wi, k)
		var other: bool = g.factions.is_ai(str(s.owner))
		var state := "Home (station)" if bool(s.home) else ("Yours" + (", outpost" if cl.has_outpost(wi, k) else ", beacon") if mine else ("Held by " + str(g.factions.def(str(s.owner)).short) if other else "Unclaimed"))
		var name := ui.lbl("Sector %d  •  %s  •  %s ore" % [k + 1, state, g.fmt(float(cl.ore_in(wi, k)))], 8, ui.C_GOLD if mine else (g.factions.color(str(s.owner)) if other else ui.C_DIM))
		name.custom_minimum_size.x = 250
		var act: Button
		if not mine:
			var lock: String = cl.claim_lock(wi, k)
			act = ui.btn("Claim  " + g.fmt(cl.claim_cost(wi)) + " CR", func(): cl.claim(wi, k), lock != "", lock if lock != "" else "Plant a claim beacon: your vehicles start working this sector.", 8)
		elif not bool(s.home) and not cl.has_outpost(wi, k):
			var lock2: String = cl.outpost_lock(wi, k)
			act = ui.btn("Outpost  " + g.fmt(cl.outpost_cost(wi)) + " CR", func(): cl.build_outpost(wi, k), lock2 != "", lock2 if lock2 != "" else "Build a drop-off depot in this sector so vehicles working it unload nearby.", 8)
		var cell := ui.hbox([name] if act == null else [name, act])
		cell.custom_minimum_size.x = 360
		grid.add_child(cell)
	ui.body.add_child(grid)

## Factions window (stage 4 pages live in ui_diplomacy.gd).


func build_goals():
	var eg = g.endgame
	var share: float = eg.galaxy_share()
	ui.body.add_child(ui.wrap_lbl("Galaxy share is the main measure of your corporation: the part of every ring sector in the galaxy that you hold. Milestones mark progress in eight areas. Each victory path can be won once, and you can keep playing after winning.", 8, ui.C_DIM, 760))
	var sb := ui.bar(300, 10, ui.C_GOLD)
	sb.value = share
	sb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ui.body.add_child(ui.hbox([ui.lbl("Galaxy share %.1f%%" % (share * 100.0), 16, ui.C_GOLD), sb]))
	ui.body.add_child(ui.header("VICTORY PATHS"))
	for p in eg.PATHS:
		var pb := ui.bar(220, 8, Color("#7be07b") if eg.won(p) else ui.C_GOLD)
		pb.value = eg.path_progress(p)
		pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var nm: String = str(eg.PATHS[p].name) + ("  (WON)" if eg.won(p) else "  %d%%" % int(eg.path_progress(p) * 100.0))
		var info := ui.vbox([ui.lbl(nm, 8, Color("#7be07b") if eg.won(p) else ui.C_TEXT), ui.wrap_lbl(str(eg.PATHS[p].desc), 8, ui.C_DIM, 460)])
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ui.body.add_child(ui.hbox([info, pb]))
	ui.body.add_child(ui.header("MILESTONES  •  %d of %d" % [eg.milestone_count(), eg.CATS.size() * 3]))
	for cat in eg.CATS:
		var parts: Array = []
		for t in range(3):
			var m: Array = eg.MILESTONES[cat][t]
			parts.append(("✓ " if eg.reached(cat, t) else "○ ") + str(m[1]))
		ui.body.add_child(ui.hbox([ui.lbl(str(eg.CAT_NAMES[cat]), 8, ui.C_TEXT), ui.lbl("   ".join(parts), 8, ui.C_GOLD if eg.tier_of(cat) > 0 else ui.C_DIM)]))
	var a: Dictionary = eg.state().arc
	ui.body.add_child(ui.header("VHARR INCURSION"))
	var txt := "Quiet for now. The Vharr launch a major offensive once your territory grows large."
	if a.get("done", false):
		txt = "Broken. The Vharr offensive was defeated."
	elif not a.is_empty():
		txt = "Under way against %s: wave %d of %d%s." % [g.db.planets[int(a.wi)].name, int(a.wave) + 1, eg.ARC_WAVES, " is attacking" if a.get("live", false) else " arrives in %ds" % int(maxf(0.0, float(a.t)))]
	ui.body.add_child(ui.wrap_lbl(txt, 8, ui.C_TEXT, 760))
	ui.body.add_child(ui.wrap_lbl("Concord relic sites: %d recovered. Look for a glowing site on the fourth planet you chart and beyond, then hold your ship next to it to excavate." % int(g.S.stats.get("relics", 0)), 8, ui.C_DIM, 760))

## Colonies window: found a colony from a template, raise hubs, set taxes.


func check_btn(text: String, on: bool, cb: Callable) -> Button:
	var b := Button.new()
	b.text = ("[x] " if on else "[ ] ") + text
	b.add_theme_font_size_override("font_size", 8)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func():
		cb.call(not on)
		ui.refresh())
	return b

# ----------------------------------------------------------- research tab


func build_research():
	var top := ui.lbl("", 16, ui.C_TEXT)
	ui.add_live(top, func(): return str(int(g.S.rp)) + " research points  •  " + str(int(g.S.blueprints)) + " blueprints  •  " + str(g.S.research.size()) + "/" + str(g.db.data.TECH.size()) + " technologies")
	top.text = "…"
	ui.body.add_child(top)
	ui.body.add_child(ui.wrap_lbl("Research points come from laboratories, discoveries, rare cores, contracts and cleared belts. Blueprints come from rare asteroid cores. Gold-bordered entries need a unique blueprint found in the field. There are no skill trees: beyond your corporation's own technology, progress comes from the other factions' technology, below.", 8, ui.C_DIM, 760))
	ui.body.add_child(ui.header("CORPORATION TECHNOLOGY  •  modular equipment, adaptable manufacturing, conventional weapons"))
	var cols := HBoxContainer.new()
	ui.body.add_child(cols)
	var branches := ["Mining", "Engineering", "Robotics", "Logistics", "Manufacturing", "Energy", "Exotic"]
	for br in branches:
		var col := VBoxContainer.new()
		col.custom_minimum_size.x = 150
		col.add_child(ui.lbl(br.to_upper(), 8, ui.C_ACC))
		for t in g.db.data.TECH:
			if t.branch != br:
				continue
			var stt: String = g.progress.tech_state(t)
			var reqs: Array = []
			for q in t.req:
				reqs.append(g.db.tech_by_key[q].name)
			var tip: String = t.desc + ("\nRequires: " + ", ".join(reqs) if not reqs.is_empty() else "") + ("\nNeeds unique blueprint" if t.has("blueprint") else "")
			var cost := str(int(t.rp)) + " RP" + (" + " + str(t.bp) + " BP" if int(t.get("bp", 0)) > 0 else "")
			var b := ui.btn(t.name + "\n" + ("DONE" if stt == "done" else ("BLUEPRINT NEEDED" if stt == "blueprint" else cost)), func(): g.progress.research(t.key), not g.progress.can_research(t), tip, 8)
			b.custom_minimum_size = Vector2(146, 30)
			b.clip_text = true
			if stt == "done":
				b.add_theme_color_override("font_disabled_color", Color("#7be07b"))
			elif stt == "locked":
				b.add_theme_color_override("font_disabled_color", Color("#3e4e5e"))
			elif stt == "blueprint":
				b.add_theme_color_override("font_disabled_color", Color("#b38a3a"))
			col.add_child(b)
		cols.add_child(col)
	ui.body.add_child(ui.header("Unique blueprints"))
	for u in g.db.data.UNIQUE:
		var found: bool = g.S.uniques.get(u.key, false)
		ui.body.add_child(ui.lbl(("★ " + u.name if found else "? Undiscovered (found in rare cores beyond planet " + str(int(u.min_planet) + 1) + ")"), 8, ui.C_GOLD if found else ui.C_DIM))
	if ui.dip_ui == null:
		ui.dip_ui = preload("res://src/ui/ui_diplomacy.gd").new(ui)
	ui.dip_ui.build_ftech(ui.body)


# ------------------------------------------------------------- market tab


func build_market():
	var wi := int(g.S.current)
	ui.body.add_child(ui.hbox([ui.wrap_lbl("Contracts are now missions, in the Industry window.", 8, ui.C_DIM, 420), ui.btn("Open missions (Z)", func(): ui.open("jobs"), false, "", 8)]))
	ui.body.add_child(ui.header("Market at " + g.db.planets[wi].name))
	for e in g.S.market.events:
		ui.body.add_child(ui.lbl("• " + e.text + " (" + str(int(e.time)) + "s)", 8, ui.C_GOLD))
	var grid := GridContainer.new()
	grid.columns = 3
	var demand: Array = g.world().get("demand", [])
	for i in range(g.db.res_count):
		if not g.S.discovered.get(str(i), false):
			continue
		var r: Dictionary = g.db.res(i)
		var pr := ui.lbl("", 8, ui.C_TEXT)
		ui.add_live(pr, func():
			var m: float = g.economy.mult(i)
			var arrow := "↑" if m > 1.03 else ("↓" if m < 0.97 else "•")
			return r.name + ("*" if demand.has(i) else "") + "  " + str(int(g.economy.price(i, wi))) + " CR " + arrow + " " + str(int(m * 100)) + "%")
		pr.text = r.name
		pr.add_theme_color_override("font_color", g.db.rarity_color(g.db.rarity(i)))
		pr.custom_minimum_size.x = 250
		grid.add_child(pr)
	ui.body.add_child(grid)
	ui.body.add_child(ui.lbl("* imported by this planet: +15%. Prices never fall below 60% of base value and recover over time.", 8, ui.C_DIM))

# ------------------------------------------------------------- job board


func job_reward_text(o: Dictionary, rep := false) -> String:
	var r: Dictionary = o.reward
	var parts: Array = [g.fmt(float(r.credits)) + " CR"]
	if float(r.rp) > 0:
		parts.append(str(int(r.rp)) + " RP")
	if int(r.bp) > 0:
		parts.append(str(r.bp) + " BP")
	if not r.items.is_empty():
		parts.append(g.db.mats_text(r.items))
	if r.has("blueprint"):
		parts.append("blueprint")
	if rep:
		parts.append(("+%d standing" % int(6.0 * (1.0 + 0.5 * int(o.get("tier", 0))))) if g.factions.is_ai(str(o.faction)) else ("+%d rep" % int(r.rep)))
	return "  •  ".join(parts)


func job_chip(o: Dictionary) -> Label:
	var t := int(o.get("tier", 0))
	var sub := ("RUNG %d" % (int(o.get("rung", 0)) + 1)) if str(o.kind) == "combat" else str(g.jobs.TIER_NAMES[t]).to_upper()
	var l := ui.lbl(str(g.jobs.KIND_NAMES.get(str(o.kind), "Job")).to_upper() + "\n" + sub, 8, Color(g.jobs.TIER_COL[t]))
	l.custom_minimum_size.x = 92
	return l


func build_jobs():
	var c: Dictionary = g.S.contracts
	var cap: int = g.jobs.MAX_ACTIVE
	ui.body.add_child(ui.header("Active missions  %d/%d" % [c.active.size(), cap]))
	if c.active.is_empty():
		ui.body.add_child(ui.lbl("No active missions. Take up to %d from the board below." % cap, 8, ui.C_DIM))
	for o in c.active:
		var p := ui.bar(100, 6, Color("#7be07b"))
		ui.add_live(p, func(): return g.economy.progress_of(o))
		p.value = g.economy.progress_of(o)
		var sub := ui.lbl("", 8, ui.C_DIM)
		var poster: String = g.economy.faction_name(o.faction)
		ui.add_live(sub, func():
			var wt: String = g.jobs.where_text(o)
			var st := ""
			if str(o.kind) == "extract" and int(o.get("got", 0)) > 0:
				st = "  •  %d/%d delivered" % [int(o.got), int(o.n)]
			return poster + "  •  " + ui.job_reward_text(o) + st + ("  •  " + wt if wt != "" else ""))
		sub.text = poster
		var inf := ui.vbox([ui.lbl(o.text, 8, ui.C_TEXT), sub])
		inf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var row := ui.hbox([ui.job_chip(o), inf, p])
		if g.jobs.is_field(o):
			var tg: Dictionary = g.jobs.target(o)
			var here := not tg.is_empty() and int(tg.planet) == int(g.S.current)
			if here:
				row.add_child(ui.btn("Track", func(): g.jobs.track(o), false, "Set a waypoint to the mission's next stop", 8))
			else:
				var dest := int(tg.get("planet", 0))
				row.add_child(ui.btn("Travel", func():
					if ui.gmap.is_empty():
						ui.gmap.overlay = "territory"
						ui.gmap.gz = 1.0
						ui.gmap.pan = Vector2.ZERO
						ui.gmap.level = 0.0
					ui.gmap.sys = g.db.system_of(dest)
					ui.gmap.planet = dest
					ui.open("galaxy"), false, "Open the Galaxy map on " + str(g.db.planets[dest].name) + " to travel there", 8))
		elif str(o.kind) in ["deliver", "rare"]:
			row.add_child(ui.btn("Deliver from stock", func(): g.economy.try_complete(o), g.economy.progress_of(o) < 1.0, "Uses corporate stock (set the policy to KEEP or AUTO)", 8))
		row.add_child(ui.btn("Abandon", func(): g.economy.abandon(int(o.id)), false, "", 8))
		ui.body.add_child(row)
	ui.body.add_child(ui.header("Combat ladder"))
	var hint: String = g.ladder.start_hint()
	if hint != "":
		ui.body.add_child(ui.wrap_lbl(hint, 8, ui.C_GOLD, 640))
	for lr in g.ladder.board_rows():
		var col: Color = ui.C_TEXT if lr.open else ui.C_DIM
		var txt := "%d. %s  •  %s  •  about %s CR" % [int(lr.rung) + 1, str(lr.name), str(lr.progress), g.fmt(float(lr.pay))]
		if not lr.open:
			txt += "  •  " + str(lr.lock)
		ui.body.add_child(ui.lbl(txt, 8, col))
	ui.body.add_child(ui.header("Mission board"))
	var fl := HBoxContainer.new()
	for f in g.jobs.FILTERS:
		var key: String = f[0]
		var b := ui.btn(f[1], func(): ui.jobs_filter = key, false, "", 8)
		if key == ui.jobs_filter:
			b.add_theme_stylebox_override("normal", ui.theme_res.get_stylebox("pressed", "Button"))
			b.add_theme_color_override("font_color", ui.C_GOLD)
		fl.add_child(b)
	ui.body.add_child(fl)
	var shown := 0
	for o in c.offers:
		if ui.jobs_filter != "all" and g.jobs.category(o) != ui.jobs_filter:
			continue
		shown += 1
		var inf := ui.vbox([ui.lbl(o.text, 8, ui.C_TEXT), ui.lbl(g.economy.faction_name(o.faction) + "  •  " + ui.job_reward_text(o, true), 8, ui.C_DIM)])
		inf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var lk: bool = g.jobs.locked(o)
		var right: Control
		if lk:
			right = ui.wrap_lbl(g.jobs.lock_text(o).to_upper(), 8, Color("#b38a3a"), 150)
		else:
			right = ui.btn("Accept", func(): g.economy.accept(int(o.id)), c.active.size() >= cap, "" if c.active.size() < cap else "You already have %d missions" % cap, 8)
		ui.body.add_child(ui.hbox([ui.job_chip(o), inf, right]))
	if shown == 0:
		ui.body.add_child(ui.lbl("Nothing posted in this category right now. New jobs arrive every few minutes.", 8, ui.C_DIM))
	ui.body.add_child(ui.header("Reputation"))
	var rows: Array = []
	for f in g.db.data.FACTIONS:
		var t: int = g.jobs.tier_open(f.key)
		rows.append("%s %d rep: %s missions%s" % [f.name, int(g.S.rep.get(f.key, 0.0)), g.jobs.TIER_NAMES[t], ("" if t >= 2 else " (next at %d)" % (100 if t == 0 else 300))])
	for k in ["rust", "concord"]:
		if g.factions.is_ai(k):
			var t2: int = g.jobs.tier_open(k)
			rows.append("%s %s: %s missions%s" % [g.factions.def(k).name, g.factions.tier(k), g.jobs.TIER_NAMES[t2], ("" if t2 >= 2 else " (next at %s)" % ("Friendly" if t2 == 0 else "Allied"))])
	for r in rows:
		ui.body.add_child(ui.lbl(r, 8, ui.C_DIM))
	ui.body.add_child(ui.wrap_lbl("Priority missions also need a ship you bought, Elite ones a medium hull or bigger. Combat ladder: clear the raider group on the marked rim; a few contracts on a rung open the next. Extraction: break the marked prize rock and bring its ore home; harder ones are guarded. Bounties: claim-jumpers camp on another planet's outer rim, often in another system; any kill counts, yours or your fleet's. Salvage and prospecting: fly to the site. The further you travel, the more it pays. Every 100 division rep also adds 2% to sale prices (max +10%).", 8, ui.C_DIM, 640))

# ------------------------------------------------------------- galaxy tab

## Strategic map view state (overlay, zoom, pan, selection); kept across
## window rebuilds so orders don't reset the map.
