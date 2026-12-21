extends RefCounted
## Industry windows: industry, sectors, goals, plans, market and the
## mission board. Split out of ui.gd, which keeps forwarders.

const UI := preload("res://src/ui/ui.gd")
const Style := preload("res://src/ui/ui_style.gd")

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
	ui.body.add_child(ui.header("Construct at " + g.db.planets[wi].name))
	if ui.remote_shop():
		ui.body.add_child(ui.guide_note("modules", "Station modules"))
	var grid := GridContainer.new()
	grid.columns = 3
	for b in ([] if ui.remote_shop() else g.db.data.STRUCTURES):
		var ok: bool = g.industry.can_build(b.key)
		var tip: String = b.desc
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
		var row := ui.hbox([ui.vicon(g.vworld.struct_thumb(b.key) if g.vworld else null, Vector2(40, 28)), ui.lbl(def.name, 8)])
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
	ui.body.add_child(ui.wrap_lbl("Money ores are sold the moment they are delivered. Crafting materials are kept for crafting (Ship > Recipes, X) and your plants. Common materials trade through this system's station stores: you buy them from any store that holds their good (cheapest where the station makes it) and sell them where the station uses it, at half its rate. Rare finds trade at the old exchange price. What your hub can't store goes to your base's cargo bay as crates: load it into your hold and sell it at a station.", 8, ui.C_DIM, 700))
	var ex: String = g.industry.stockpile_text()
	if ex != "":
		ui.body.add_child(ui.wrap_lbl(ex, 8, ui.C_TEXT, 700))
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
		var bl: String = g.industry.buy_lock(i, 10)
		var sl: String = g.industry.sell_lock(i, 10)
		var gk: String = g.industry.material_good(i)
		var as_good := ("  (trades as %s)" % g.merchant.goods_name(gk)) if gk != "" else ""
		var buy := ui.shop_gate(ui.btn("Buy 10", func(): g.industry.buy_material(i, 10), float(g.S.credits) < bp * 10.0 or bl != "", (bl if bl != "" else "10 for " + g.fmt(bp * 10.0) + " CR") + as_good, 8), "gear", true, "Buy")
		var sell := ui.shop_gate(ui.btn("Sell 10", func(): g.industry.sell_stock(i, 10), have <= 0 or sl != "", (sl if sl != "" else "About " + g.fmt(g.industry.material_sell_price(i)) + " CR each") + as_good, 8), "gear", true, "Sell")
		buy.custom_minimum_size.x = 52
		sell.custom_minimum_size.x = 52
		var cell := ui.hbox([name, cnt, buy, sell])
		cell.custom_minimum_size.x = 300
		sg.add_child(cell)
	ui.body.add_child(sg)
	ui.body.add_child(ui.header("Megastructures"))
	ui.body.add_child(ui.wrap_lbl("Megastructures crown your Great stations: raise a station to a Great station and it is crowned with its speciality's megastructure, which brings that effect. Corp > Stations shows which.", 8, ui.C_DIM, 700))
	for m in g.db.data.MEGA:
		var at: int = g.colonies.mega_station(str(m.key))
		var where := ("Crowning your station at " + str(g.db.planets[at].name)) if at >= 0 else "Not built"
		ui.body.add_child(ui.hbox([ui.lbl(str(m.name), 8, ui.C_GOLD if at >= 0 else ui.C_DIM), ui.lbl(str(m.desc), 8, ui.C_DIM), ui.lbl(where, 8, Color("#7be07b") if at >= 0 else ui.C_DIM)]))

## Factions window (stage 4 pages live in ui_diplomacy.gd).


## Home > Goals (v0.71: one goals page): corporation level and the goal list
## (ui_craft.gd), then the Vharr incursion and relic sites.
func build_goals():
	g.goals_ui.build(ui.body)
	var eg = g.endgame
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

# ------------------------------------------------------------- plans tab
## v0.66: research is gone. v0.79: the Plans page is gone too; these
## sections sit under the bench blueprints on Ship > Blueprints
## (hub_apps.build_recipes). They list every factory blueprint and retrofit,
## which you own and where each is sold; they are bought at the shop
## counters (src/stations/shop_items.gd), or here when the current system
## sells them.

const PLAN_KINDS := [["schematic", "BLUEPRINTS  •  factory recipes and bench gear"], ["retrofit", "RETROFITS  •  lasting bonuses"]]
const ZONE_SHOP := {"modules": "Habitat Works", "gear": "Rustbanner Works", "systems": "Rustbanner Systems", "outfit": "Outfitter", "outfit2": "Outfitter Mining", "fleet": "Drone Fleets"}

func build_plans():
	var pl = g.plans
	var top := ui.lbl("", 8, ui.C_CYAN)
	ui.add_live(top, func(): return "%d of %d factory blueprints and retrofits owned" % [pl.owned_count(), g.db.data.PLANS.size()])
	top.text = "…"
	ui.body.add_child(top)
	ui.body.add_child(ui.wrap_lbl("Factory blueprints and retrofits are bought at shop counters. Every station stocks the basics, capitals and your home system carry the broad range, and specialist lines are sold only in their makers' space (Rustbanner, Concord, Free Port and Vharr systems). A few come only from unique blueprints found in rare asteroid cores.", 8, ui.C_DIM, 760))
	for kk in PLAN_KINDS:
		ui.body.add_child(ui.header(str(kk[1])))
		var grid := GridContainer.new()
		grid.columns = 2
		for p in g.db.data.PLANS:
			if str(p.kind) != str(kk[0]):
				continue
			var key := str(p.key)
			var owned: bool = pl.has(key)
			var where := ("Unique blueprint, found in rare cores" if p.has("unique") else "%s, %s" % [ZONE_SHOP.get(str(p.get("zone", "")), "shops"), pl.where_text(str(p.get("sold", "")))])
			var info := ui.vbox([ui.lbl(("✓ " if owned else "") + str(p.name), 8, ui.C_GOOD if owned else ui.C_TEXT), ui.wrap_lbl(str(p.desc) + "  " + where + ".", 8, ui.C_DIM, 420)])
			info.custom_minimum_size.x = 440
			grid.add_child(info)
			if owned:
				grid.add_child(ui.lbl("OWNED", 8, ui.C_GOOD))
			elif p.has("unique"):
				grid.add_child(ui.lbl("FIND IT", 8, ui.C_GOLD))
			else:
				var lk: String = pl.lock(key)
				grid.add_child(ui.btn("Buy  %s CR" % g.fmt(pl.price(key)), func(): pl.buy(key), lk != "", lk if lk != "" else "Buy it here.", 8))
		ui.body.add_child(grid)
	ui.body.add_child(ui.header("Unique blueprints"))
	for u in g.db.data.UNIQUE:
		var found: bool = g.S.uniques.get(u.key, false)
		ui.body.add_child(ui.lbl(("★ " + u.name if found else "? Undiscovered (found in rare cores beyond planet " + str(int(u.min_planet) + 1) + ")"), 8, ui.C_GOLD if found else ui.C_DIM))


# ------------------------------------------------------------- market tab


func build_market():
	var wi := int(g.S.current)
	ui.body.add_child(ui.hbox([ui.wrap_lbl("Contracts and missions are in the Contracts app (%s)." % g.controls.label("win_contracts"), 8, ui.C_DIM, 420), ui.btn("Open contracts", func(): ui.open("contracts"), false, "", 8)]))
	ui.body.add_child(ui.header("Market at " + g.db.planets[wi].name))
	var ore_note := ui.lbl("", 8, ui.C_DIM)
	ui.add_live(ore_note, func(): return g.economy.region_note(g.db.system_of(wi)))
	ore_note.text = g.economy.region_note(g.db.system_of(wi))
	ui.body.add_child(ore_note)
	for e in g.S.market.events:
		ui.body.add_child(ui.lbl("• " + e.text + " (" + str(int(e.time)) + "s)", 8, ui.C_GOLD))
	# v0.205 (UI overhaul stage 7): a card per ore: rarity-tinted icon, the
	# price here, a trend bar (60% floor to 140%) and an arrow; ores you have
	# not found yet stay as dim "?" cards so you can see what is out there
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	var demand: Array = g.world().get("demand", [])
	var cw: float = clampf((ui.content_size().x - 30.0) / 3.0, 200.0, 320.0)
	var unfound := 0
	for i in range(g.db.res_count):
		var known: bool = g.S.discovered.get(str(i), false)
		if not known:
			unfound += 1
			if unfound > 1:
				continue
		var r: Dictionary = g.db.res(i)
		var rc: Color = g.db.rarity_color(g.db.rarity(i)) if known else ui.C_DIM
		var card := PanelContainer.new()
		card.custom_minimum_size.x = cw
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.03, 0.05, 0.08, 0.85 if known else 0.5)
		sb.border_color = Color(rc.r, rc.g, rc.b, 0.55 if known else 0.25)
		sb.set_border_width_all(1)
		sb.border_width_left = 3
		sb.set_content_margin_all(6)
		card.add_theme_stylebox_override("panel", sb)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		card.add_child(h)
		var ic := Style.icon_rect("ore" if known else "alert", 2, rc)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(ic)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 1)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(v)
		var nm: Label = ui.lbl((str(r.name) + (" *" if demand.has(i) else "")) if known else "Undiscovered", 8, rc)
		nm.add_theme_font_override("font", ui.ui_bold)
		v.add_child(nm)
		if known:
			var m0: float = g.economy.mult(i)
			var pr: Label = ui.lbl("", 8, ui.C_GOLD)
			var pf := func():
				var m: float = g.economy.mult(i)
				var arrow := "▲" if m > 1.03 else ("▼" if m < 0.97 else "•")
				return "%d CR  %s %d%%" % [int(g.economy.price(i, wi)), arrow, int(m * 100)]
			ui.add_live(pr, pf)
			pr.text = pf.call()
			v.add_child(pr)
			var tb: UI.Bar = ui.bar(cw - 60.0, 4, ui.C_GOOD if m0 >= 1.0 else ui.C_BAD)
			tb.value = clampf((m0 - 0.6) / 0.8, 0.0, 1.0)
			v.add_child(tb)
		else:
			v.add_child(ui.lbl("Mine them to see their prices" if unfound > 1 else "Mine it to see its price", 8, ui.C_DIM))
			card.set_meta("unfound", true)
		grid.add_child(card)
	# the undiscovered stay as one card that counts them
	for c in grid.get_children():
		if c.get_meta("unfound", false):
			grid.move_child(c, -1)
			var lb: Label = c.get_child(0).get_child(1).get_child(0)
			lb.text = "%d ore%s undiscovered" % [unfound, "" if unfound == 1 else "s"]
	ui.body.add_child(grid)
	ui.body.add_child(ui.lbl("* imported by this planet: +15%. Prices never fall below 60% of base value and recover over time.", 8, ui.C_DIM))

# ------------------------------------------------------------- job board


func job_reward_text(o: Dictionary, rep := false) -> String:
	var r: Dictionary = o.reward
	var parts: Array = [g.fmt(float(r.credits)) + " CR"]
	if not r.items.is_empty():
		parts.append(g.db.mats_text(r.items))
	if r.has("blueprint"):
		parts.append("blueprint")
	if rep:
		if str(o.get("org", "")) != "":
			# a Concord body's work: Concord standing plus the body's own score
			parts.append("+%d standing  •  +%d %s rep" % [maxi(1, roundi(float(r.rep) / g.reputation.ORG_PACE)), int(r.rep), g.orgs.name_of(str(o.org))])
		else:
			parts.append("+%d standing" % int(6.0 * (1.0 + 0.5 * int(o.get("tier", 0)))))
	return "  •  ".join(parts)


func job_chip(o: Dictionary) -> Label:
	var t := int(o.get("tier", 0))
	var sub := ("RUNG %d  %s" % [int(o.get("rung", 0)) + 1, str(g.jobs.TIER_NAMES[t]).to_upper()]) if str(o.kind) == "combat" else str(g.jobs.TIER_NAMES[t]).to_upper()
	var l := ui.lbl(str(g.jobs.KIND_NAMES.get(str(o.kind), "Job")).to_upper() + "\n" + sub, 8, Color(g.jobs.TIER_COL[t]))
	l.custom_minimum_size.x = 92
	return l


# ------------------------------------------------------------- galaxy tab

## Strategic map view state (overlay, zoom, pan, selection); kept across
## window rebuilds so orders don't reset the map.
