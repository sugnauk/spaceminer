extends RefCounted
## Craft & goals panel at the top of the Industry window: the goal list, the
## selected goal's full recipe tree (what is in stock, what is missing, where
## it comes from), the "Make it" production order and the recipe book.
## Built with the helpers in ui.gd; the data comes from goals.gd.

const Style := preload("res://src/ui/ui_style.gd")
const Page := preload("res://src/ui/page_kit.gd")
const PageStage := preload("res://src/ui/page_stage.gd")
const Models := preload("res://src/ui/page_model.gd")

var g
var pick := ""            # goal shown in the tree (defaults to the current goal)
var book_open := false

func _init(game):
	g = game

func build(body: VBoxContainer):
	var ui = g.ui
	var goals = g.goals
	var cl: Dictionary = goals.corp_level()
	var lv: Control = ui.bar(220, 8, ui.C_CYAN)
	lv.value = float(cl.frac)
	ui.add_live(lv, func(): return float(goals.corp_level().frac))
	lv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var lvt: Label = ui.lbl("", 8, ui.C_TEXT)
	ui.add_live(lvt, func():
		var c: Dictionary = goals.corp_level()
		return "%s / %s XP   next: %s" % [g.fmt(c.xp), g.fmt(c.next), goals.reward_text(goals.level_reward(int(c.level)))])
	var lvl: Label = ui.lbl("CORP LV %d" % int(cl.level), 16, ui.C_CYAN)
	ui.add_live(lvl, func(): return "CORP LV %d" % int(goals.corp_level().level))
	body.add_child(ui.hbox([lvl, lv, lvt]))
	body.add_child(ui.header("Goals"))
	var keys: Array = goals.candidates()
	var cur: String = goals.current_key()
	if pick == "" or not keys.has(pick):
		pick = cur
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	body.add_child(row)
	# goal list
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 290
	left.add_theme_constant_override("separation", 6)
	row.add_child(left)
	if keys.is_empty():
		left.add_child(ui.wrap_lbl("No open goals right now. Chart new systems, open a station of your own or pick a craft order from the recipe book below.", 8, ui.C_DIM, 280))
	for k in keys:
		var d: Dictionary = goals.goal_def(k)
		var p: Dictionary = goals.plan(k)
		var ready: bool = p.get("ready", false)
		var card := Page.card(ui, 290.0, {"px": Vector2(70, 62), "col": ui.C_GOOD if ready else ui.C_CYAN, "title": str(d.title),
			"tag": "READY" if ready else "%d%%" % int(float(p.get("frac", 0.0)) * 100.0), "sub": str(d.sub), "bar": float(p.get("frac", 0.0)),
			"chips": [["+%s XP" % g.fmt(float(d.xp)), ui.C_GOLD]] + ([["Tracked", Style.ACCENT]] if k == cur else []), "tip": "Show this goal's recipe tree"}.merged(Models.goal(g, k)))
		if k == pick:
			var on: StyleBoxFlat = Page.box(ui.C_CYAN)
			on.bg_color = Color(0.12, 0.28, 0.37, 0.8)
			on.border_color = Style.ACCENT
			card.add_theme_stylebox_override("panel", on)
		card.mouse_filter = Control.MOUSE_FILTER_STOP
		card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		card.gui_input.connect(func(e):
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				pick = k
				g.audio.play("tick", Vector2.ZERO)
				ui.refresh())
		left.add_child(card)
	# recipe tree for the picked goal
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(right)
	if pick == "":
		return
	var plan: Dictionary = goals.plan(pick)
	if plan.is_empty():
		return
	var def: Dictionary = plan.def
	var pb: Control = ui.bar(260, 8, ui.C_GOOD if plan.ready else ui.C_GOLD)
	pb.value = float(plan.frac)
	pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	right.add_child(ui.hbox([ui.lbl(str(def.title), 16, Color.WHITE), pb, ui.lbl("%d%%" % int(plan.frac * 100.0), 8, ui.C_TEXT)]))
	for n in plan.items:
		add_node(right, n)
	if float(def.credits) > 0.0:
		var ok: bool = plan.credits_ok
		right.add_child(ui.lbl(("✓ " if ok else "○ ") + g.fmt(float(def.credits)) + " CR" + ("" if ok else "  (have " + g.fmt(float(g.S.credits)) + ")"), 8, ui.C_GOOD if ok else ui.C_TEXT))
	if not plan.raws.is_empty():
		# one economy, stage 3: the raw shortfall at this system's store prices
		var buy: Dictionary = plan.buy
		var bm: Dictionary = goals.buy_mats(plan)
		var bl: String = g.industry.buy_missing_lock(bm)
		var txt := "Raw materials short: about %s CR at %s prices" % [g.fmt(float(buy.cr)), g.universe.station_name(g.industry.exchange_si())]
		if not bool(buy.local):
			txt += " (mine or fetch: %s)" % ", ".join(buy.off)
		right.add_child(ui.hbox([ui.lbl(txt, 8, ui.C_TEXT), ui.shop_gate(ui.btn("Buy missing", func():
			g.industry.buy_missing(bm)
			goals.cache = {}
			g.ui.refresh(), bl != "", bl if bl != "" else "%s CR from the station stores" % g.fmt(g.industry.buy_missing_cost(bm)), 8), "gear", true)]))
	for l in plan.locks:
		var lk: Label = ui.lbl("! " + str(l), 8, ui.C_BAD)
		if str(l).begins_with("Buy a") and g.exchange != null:
			right.add_child(ui.hbox([lk, ui.btn("Route to Station Modules", func(): g.exchange.route_to("modules"), false, "Autopilot to the exchange's module shop", 8)]))
		elif str(l).begins_with("Buy the"):
			right.add_child(ui.hbox([lk, ui.btn("Open Blueprints", func(): ui.open("craft"), false, "Where each blueprint is sold", 8)]))
		else:
			right.add_child(lk)
	# actions
	var acts := Page.flow()
	right.add_child(ui.spacer(4))
	right.add_child(acts)
	var running: bool = goals.running() and str(goals.state().goal) == pick
	if plan.ready:
		var fb: Button = ui.btn("✓ FINISH: " + str(def.title), func(): goals.complete(pick), false, "Everything is in stock", 16)
		fb.add_theme_color_override("font_color", ui.C_GOOD)
		acts.add_child(fb)
	elif running:
		acts.add_child(ui.btn("■ Stop order", func(): goals.toggle_run(), false, "Plants go back to their usual Auto choice", 16))
	else:
		var mb: Button = ui.btn("▶ MAKE IT", func():
			goals.set_goal(pick, true)
			g.notify("Production order: " + str(def.title) + ". Auto plants now work on it.", Color("#f6e3a6")), false,
			"Plants on Auto work through this chain, ore it needs is kept instead of sold, and it finishes by itself when everything is in stock", 16)
		mb.add_theme_color_override("font_color", ui.C_ACC)
		acts.add_child(mb)
	if pick.begins_with("gear:"):
		acts.add_child(ui.btn("Where to build it", func(): ui.open("craft_bench"), false, "Ship parts are built at a crafting bench", 8))
	if pick != str(goals.state().goal):
		acts.add_child(ui.btn("Track in HUD", func(): goals.set_goal(pick, false), false, "Show this goal in the HUD tracker", 8))
	for r in plan.raws:
		acts.add_child(ui.btn("Send drones for " + str(g.db.res(int(r)).name), func(): goals.send_drones(int(r)), false, "Alpha fleet prefers this ore (" + str(int(plan.raws[r])) + " short)", 8))
	var eta: float = goals.eta(plan)
	if eta > 0.0:
		acts.add_child(ui.lbl("   ETA ≈ %d:%02d of plant time" % [int(eta) / 60, int(eta) % 60], 8, ui.C_DIM))
	if running:
		right.add_child(ui.wrap_lbl("Order running: plants on Auto make this chain first, and ore it needs is kept instead of sold. It finishes by itself.", 8, ui.C_CYAN, 520))
	# recipe book
	body.add_child(ui.btn(("▼ " if book_open else "► ") + "Recipe book", func(): book_open = not book_open, false, "Every recipe, and craft orders", 8))
	if book_open:
		build_book(body)

func add_node(box: VBoxContainer, n: Dictionary):
	var ui = g.ui
	var res := int(n.res)
	var nm := str(g.db.res(res).name)
	var done := int(n.short) <= 0
	var col: Color = ui.C_GOOD if done else (ui.C_BAD if str(n.lock) != "" else (ui.C_GOLD if n.made else ui.C_TEXT))
	var where := ""
	if not done:
		if n.made and not n.recipe.is_empty():
			where = "%s · %ss each" % [str(g.db.struct_by_key[n.recipe.building].name), str(n.recipe.time)]
		elif not n.made:
			where = g.goals.buy_text(res) + (" · found on " + spots(res) if spots(res) != "" else "")
	var pad := Control.new()
	pad.custom_minimum_size.x = 22.0 * int(n.depth)
	var rm := Models.res(g, res)
	var pic: Control = PageStage.slot(rm.model, rm.spec, Vector2(40, 32))
	pic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var l: Label = ui.lbl(("✓ " if done else "") + nm, 8, col)
	l.custom_minimum_size.x = 170.0 - 22.0 * int(n.depth)
	var cnt: Label = ui.lbl("%d/%d" % [int(n.have), int(n.need)], 8, ui.C_TEXT)
	cnt.custom_minimum_size.x = 54
	var b: Control = ui.bar(90, 5, col)
	b.value = float(n.have) / maxf(1.0, float(n.need))
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.add_child(ui.hbox([pad, pic, l, cnt, b, ui.lbl("  " + where, 8, ui.C_DIM)]))
	for k in n.kids:
		add_node(box, k)

## Open planets whose belts carry this ore (first two).
func spots(res: int) -> String:
	var out: Array = []
	for pi in range(mini(int(g.S.unlocked), g.db.planets.size())):
		if g.db.planets[pi].get("resources", []).has(res) or g.db.planets[pi].get("resources", []).has(float(res)):
			out.append(str(g.db.planets[pi].name))
			if out.size() >= 2:
				break
	return ", ".join(out)

func build_book(body: VBoxContainer):
	var ui = g.ui
	var grid := Page.grid(ui, 300.0, 3)
	for r in g.db.data.RECIPES:
		var outs: Array = []
		var res := -1
		for k in r.out:
			outs.append(str(g.db.res(int(k)).name))
			res = int(k)
		var unlocked: bool = not r.has("plan") or g.has_plan(r.plan)
		var d := {"title": ", ".join(outs), "sub": "From " + g.db.mats_text(r.inp), "dim": not unlocked}.merged(Models.res(g, res))
		if unlocked:
			d.acts = []
			for n in [5, 20]:
				d.acts.append(ui.btn("Make %d" % n, func(): g.goals.craft_order(res, int(g.S.stock[res]) + n), false, "Craft order: plants on Auto make %d more %s" % [n, ", ".join(outs)], 8))
		else:
			d.lines = [["Buy the " + str(g.plans.def(r.plan).name), ui.C_GOLD]]
		grid.add_child(Page.card(ui, Page.cell_w(grid), d))
	body.add_child(grid)

