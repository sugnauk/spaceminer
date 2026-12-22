extends RefCounted
## Crafting bench window (v0.26, issue #63): the panel opened at a crafting
## spot (home workshop bench, galley, ship's bench, station fabricator).
## Tabs: Ship mods, Weapons, Munitions, Hides, Cooking, Blueprints. Every entry
## shows its materials (have / need), the bench time, what it would cost to
## make against the shop price, and why it can't be made here if it can't.
## The data and rules are in src/careers/crafting.gd.

const CharPanels := preload("res://src/stations/char_panels.gd")
const Style := preload("res://src/ui/ui_style.gd")

class Bench extends CharPanels.Base:
	var ctx := "workshop"
	var tab := ""
	var job_lbl: Label
	var job_bar

	func _init(game, r, c := "workshop"):
		ctx = c
		var allowed: Array = game.crafting.tabs_for(c)
		tab = str(allowed[0]) if not allowed.is_empty() else "blueprints"
		super(game, r)
		panel.custom_minimum_size = Vector2(620, 0)
		var sc: ScrollContainer = panel.get_child(0)
		sc.custom_minimum_size = Vector2(620, 500)

	func accent() -> Color:
		return Color("#7be07b") if ctx == "galley" else Style.ACCENT

	func cr():
		return g.crafting

	func _process(dt: float):
		super(dt)
		if job_lbl != null and is_instance_valid(job_lbl):
			job_lbl.text = job_text()
			job_bar.value = float(cr().current_job().get("frac", 0.0))
			job_bar.queue_redraw()

	func job_text() -> String:
		var j: Dictionary = cr().current_job()
		if j.is_empty():
			return "Bench idle"
		return "Working: %s  ·  %s left%s" % [str(j.name), cr().time_text(float(j.left)), ("  ·  %d queued" % (int(j.n) - 1)) if int(j.n) > 1 else ""]

	func rebuild():
		clear()
		var ui = g.ui
		heading("CRAFTING BENCH", "%s  ·  %d of %d blueprints  ·  %s CR" % [str(cr().CTX_NAMES.get(ctx, ctx)), cr().owned_count(), cr().listed().size(), g.fmt(float(g.S.credits))])
		var tabs := HFlowContainer.new()
		for k in cr().TABS:
			var key: String = k
			var here: bool = cr().tabs_for(ctx).has(key)
			var b: Button = ui.btn(str(cr().TAB_NAMES[key]), func():
				tab = key
				rebuild(), false, "" if here else "Browse only: make these at another crafting spot", 8)
			b.add_theme_stylebox_override("normal", Style.tab_line(accent(), key == tab))
			b.add_theme_color_override("font_color", Style.ink_on(accent()) if key == tab else (ui.C_TEXT if here else ui.C_DIM))
			tabs.add_child(b)
		box.add_child(tabs)
		job_bar = ui.bar(200, 6, accent())
		job_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		job_lbl = ui.lbl(job_text(), 8, ui.C_CYAN)
		row([job_bar, job_lbl])
		box.add_child(HSeparator.new())
		match tab:
			"mods":
				build_mods()
			"weapons":
				build_list("weapon", "Unique guns: craft-only. One of each.")
			"munitions":
				build_munitions()
			"hides":
				build_list("hide", "Gear from the animals you hunt on wild planet sites. Parts come from your pack and the ship's lockers. Clean kills and alphas give the rare ones.")
			"cooking":
				build_list("meal", "Meals from food packs in your pouch and the ship's fridge. Longer and stronger than stall food.")
			"blueprints":
				build_blueprints()
		if ctx != "galley":
			box.add_child(g.ui.btn("Make ship gear from stock (Ship > Bench)", func():
				close()
				g.ui.open("craft_bench"), false, "Ship gear made from your corporation's stock", 8))
		box.add_child(g.ui.btn("Done", close))

	## Materials as coloured "have/need name" chips.
	func mats_flow(m: Dictionary) -> HFlowContainer:
		var f := HFlowContainer.new()
		for r in m:
			var have: int = cr().have(int(r))
			var ok: bool = have >= int(m[r])
			f.add_child(g.ui.lbl("%d/%d %s " % [have, int(m[r]), str(g.db.res(int(r)).name)], 8, g.ui.C_GOOD if ok else g.ui.C_BAD))
		return f

	func ing_flow(ing: Dictionary, parts := {}) -> HFlowContainer:
		var f := HFlowContainer.new()
		for k in parts:
			var got: int = cr().loot_have(str(k))
			f.add_child(g.ui.lbl("%d/%d %s " % [got, int(parts[k]), g.loadout.item_name(str(k))], 8, g.ui.C_GOOD if got >= int(parts[k]) else g.ui.C_BAD))
		for k in ing:
			var have: int = cr().food_have(str(k))
			f.add_child(g.ui.lbl("%d/%d %s " % [have, int(ing[k]), cr().food_name(str(k))], 8, g.ui.C_GOOD if have >= int(ing[k]) else g.ui.C_BAD))
		return f

	## One blueprint: name, what it does, materials, cost, craft button.
	func entry(b: Dictionary, extra := ""):
		var ui = g.ui
		var key := str(b.key)
		var owned: bool = cr().has(key)
		var title: Label = ui.lbl(str(b.name) + ("" if owned else "  (no blueprint)"), 8, Color.WHITE if owned else ui.C_DIM)
		box.add_child(title)
		var desc := str(b.get("desc", ""))
		if str(b.kind) == "meal":
			desc = g.personal.food_text(g.personal.FOODS.get(str(b.food), {})) + " on foot for %d minutes." % int(g.personal.FOODS.get(str(b.food), {}).get("mins", 0))
		if extra != "":
			desc += "  " + extra
		box.add_child(ui.wrap_lbl(desc, 8, ui.C_DIM, 590))
		if str(b.kind) == "meal":
			box.add_child(ing_flow(b.get("ing", {}), b.get("loot", {})))
		else:
			if b.has("loot"):
				box.add_child(ing_flow({}, b.loot))
			box.add_child(mats_flow(cr().mats_for(b)))
		var lc: Dictionary = cr().local_cost(b)
		var cost: float = float(lc.cr)
		var shop: float = cr().shop_price(b)
		var info := "Bench %s" % cr().time_text(cr().craft_time(b))
		if str(b.kind) != "meal":
			# one economy: materials priced from this system's station stores
			info += "  ·  costs about %s CR to make at %s prices" % [g.fmt(cost), g.universe.station_name(g.industry.exchange_si())]
			info += ("  ·  shop %s CR (%d%%)" % [g.fmt(shop), int(round(cost / shop * 100.0))]) if shop > 0.0 else "  ·  craft-only"
			if not bool(lc.local):
				info += "  ·  mine or fetch: " + ", ".join(lc.off)
		var lock: String = cr().lock(key, ctx)
		var cb: Button = ui.btn("COOK" if str(b.kind) == "meal" else "CRAFT", func():
			cr().craft(key, ctx)
			rebuild(), lock != "", lock, 8)
		cb.add_theme_color_override("font_color", accent())
		var parts: Array = [cb, ui.lbl(info, 8, ui.C_TEXT)]
		if lock.begins_with("Short of") and str(b.kind) != "meal":
			# one economy: buy the shortfall from this system's station stores
			var mats: Dictionary = cr().mats_for(b)
			var bl: String = g.industry.buy_missing_lock(mats)
			var bm: Button = ui.shop_gate(ui.btn("Buy missing", func():
				g.industry.buy_missing(mats)
				rebuild(), bl != "", bl if bl != "" else "%s CR from the station stores" % g.fmt(g.industry.buy_missing_cost(mats)), 8), "gear", true)
			parts.append(bm)
		if lock != "" and owned:
			parts.append(ui.lbl(lock, 8, ui.C_BAD))
		row(parts)
		box.add_child(ui.spacer(4))

	func build_list(kind: String, note: String):
		box.add_child(g.ui.wrap_lbl(note, 8, g.ui.C_DIM, 590))
		for b in cr().of_kind(kind):
			entry(b)

	func build_mods():
		var ui = g.ui
		var hid := int(g.S.hull_id)
		var h: Dictionary = g.db.hull(hid)
		var fit: Dictionary = cr().fitted(hid)
		box.add_child(ui.lbl("%s  ·  class %s  ·  craft slots %d / %d" % [str(h.name), cr().cls_of(hid), fit.size(), cr().slots(hid)], 8, ui.C_GOLD))
		box.add_child(ui.wrap_lbl("Small tweaks: one stat each, +3% (Mk I), +4% (Mk II) or +5% (Mk III), built for this hull. One mod per stat; a bought refit mod on the same stat doesn't stack with it (the better one counts).", 8, ui.C_DIM, 590))
		for stat in fit:
			var s2: String = stat
			var nm := s2
			for b in cr().of_kind("mod"):
				if str(b.stat) == s2 and int(b.mk) == int(fit[s2]):
					nm = str(b.name)
			row([ui.lbl("✓ " + nm, 8, ui.C_GOOD), ui.btn("Scrap", func():
				cr().remove_mod(hid, s2)
				rebuild(), false, "Frees the slot. Nothing comes back.", 8)])
		box.add_child(HSeparator.new())
		for b in cr().of_kind("mod"):
			if cr().has(str(b.key)):
				entry(b)
		var locked: int = cr().of_kind("mod").filter(func(b): return not cr().has(str(b.key))).size()
		if locked > 0:
			box.add_child(ui.lbl("%d more mod blueprints to find (see Blueprints)" % locked, 8, ui.C_DIM))

	func build_munitions():
		var ui = g.ui
		var c = cr()
		box.add_child(ui.lbl("Missiles %d / %d   ·   EMP %d   ·   Cluster %d   ·   AP rounds %ds   ·   Incendiary %ds" % [int(g.pilot.st().missiles), g.pilot.missiles_max(), c.mun("emp"), c.mun("cluster"), c.mun("ap"), c.mun("incendiary")], 8, ui.C_GOLD))
		var sel_m := str(c.st().sel_missile)
		var sel_a := str(c.st().sel_ammo)
		var mrow: Array = [ui.lbl("Missile (5, cycle 0):", 8, ui.C_TEXT)]
		for k in [""] + c.SPECIAL_MISSILES:
			var key: String = k
			var nm: String = "Standard" if key == "" else key.to_upper()
			var b: Button = ui.btn(("● " if sel_m == key else "") + nm, func():
				c.select_missile(key)
				rebuild(), key != "" and c.mun(key) <= 0, "", 8)
			mrow.append(b)
		row(mrow)
		var arow: Array = [ui.lbl("Gun rounds:", 8, ui.C_TEXT)]
		for k in [""] + c.ROUNDS:
			var key: String = k
			var nm: String = "Standard" if key == "" else ("Armour-piercing" if key == "ap" else "Incendiary")
			var b: Button = ui.btn(("● " if sel_a == key else "") + nm, func():
				c.select_ammo(key)
				rebuild(), key != "" and c.mun(key) <= 0, "", 8)
			arow.append(b)
		row(arow)
		box.add_child(HSeparator.new())
		for b in c.of_kind("munition"):
			entry(b)

	func build_blueprints():
		var ui = g.ui
		box.add_child(ui.wrap_lbl("Blueprints are yours for good. They drop from vaults, bosses, derelict hulks and wrecks, and Priority and Elite missions; station fabricators sell the basic ones.", 8, ui.C_DIM, 590))
		for kind in ["mod", "weapon", "munition", "hide", "meal"]:
			var list: Array = cr().of_kind(kind)
			var n: int = list.filter(func(b): return cr().has(str(b.key))).size()
			box.add_child(ui.header("%s  %d / %d" % [str(cr().TAB_NAMES[cr().KIND_TAB[kind]]), n, list.size()]))
			for b in list:
				var key := str(b.key)
				var owned: bool = cr().has(key)
				var parts: Array = [ui.lbl(("✓ " if owned else "○ ") + str(b.name), 8, ui.C_GOOD if owned else ui.C_TEXT)]
				if not owned:
					parts.append(ui.lbl("  " + cr().source_text(b), 8, ui.C_DIM))
					if int(b.get("price", 0)) > 0:
						var bl: String = cr().buy_lock(key, ctx)
						parts.append(ui.btn("Buy %s CR" % g.fmt(float(b.price)), func():
							cr().buy(key, ctx)
							rebuild(), bl != "", bl, 8))
				row(parts)

## Open the bench in a scene that hosts side panels (open_modal).
static func open(game, host, ctx: String):
	var b := Bench.new(game, host, ctx)
	if host != null and host.has_method("open_modal"):
		host.open_modal(b)
	return b
