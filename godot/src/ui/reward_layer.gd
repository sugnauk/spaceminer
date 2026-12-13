extends CanvasLayer
## Reward and crafting layer, above the HUD (its own CanvasLayer):
## - the crafting bench (X): materials, a 3x3 grid, the output slot and the
##   recipe book, Minecraft style;
## - level-up, new-recipe and new-tier cards with a burst of rays;
## - short stacked reward toasts;
## - a small goal line and corp level bar, drawn only while the HUD has no
##   tracker of its own (the neon HUD reads g.goals.tracker_lines()).
## Data and rules live in goals.gd.

const Style = preload("res://src/ui/ui_style.gd")

var g
var root: Control
var bench: PanelContainer
var card: PanelContainer
var card_t := 0.0
var burst: Control
var toast_box: VBoxContainer
var mini: Control
var held := -1                  # material picked up for the grid
var cells: Array = []           # 9 resource indices (-1 empty)
var needs: Array = []           # per-cell amount wanted by the auto-filled recipe
var picked := ""                # recipe chosen in the book
var tier_tab := 0               # 0 = all tiers
var toast_sig := ""

func _init(game):
	g = game
	layer = 7
	cells.resize(9)
	cells.fill(-1)
	needs.resize(9)
	needs.fill(0)

func _ready():
	root = Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = g.ui.theme_res
	add_child(root)
	burst = Burst.new()
	burst.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(burst)
	mini = MiniTracker.new()
	mini.g = g
	mini.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(mini)
	toast_box = VBoxContainer.new()
	toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_box.add_theme_constant_override("separation", 4)
	root.add_child(toast_box)
	fit()
	get_viewport().size_changed.connect(fit)

func fit():
	var s: float = g.ui.ui_scale
	root.scale = Vector2.ONE * s
	root.size = get_viewport().get_visible_rect().size / s
	burst.size = root.size
	toast_box.position = Vector2(root.size.x - 232, 150)
	toast_box.size = Vector2(224, 10)
	mini.position = Vector2(8, 166)
	mini.size = Vector2(230, 40)
	if bench:
		place_center(bench)
	if card:
		place_center(card)

func place_center(c: Control):
	c.reset_size()
	c.position = ((root.size - c.size) * 0.5).round()

func is_open() -> bool:
	return bench != null and bench.visible

func _process(dt: float):
	if root.scale.x != g.ui.ui_scale:
		fit()
	mini.visible = not g.ui.has_method("update_tracker") and not is_open() and not g.ui.win.visible
	if mini.visible and g.ui.get("hud_panel") != null:
		var hp: Control = g.ui.hud_panel
		mini.position = Vector2(hp.position.x, hp.position.y + hp.size.y + 6.0)
		mini.size.x = maxf(240.0, hp.size.x)
	mini.queue_redraw()
	# cards: one at a time, a few seconds each (click to dismiss)
	if card != null:
		card_t -= dt
		burst.t += dt
		burst.queue_redraw()
		if card_t <= 0.0:
			close_card()
	elif not g.goals.cards.is_empty() and not g.paused:
		show_card(g.goals.cards.pop_front())
	# toasts mirror goals.toasts
	var sig := ""
	for t in g.goals.toasts:
		sig += str(t.text) + "|"
	if sig != toast_sig:
		toast_sig = sig
		build_toasts()

func _unhandled_input(e):
	if e.is_action_pressed("win_craft") and not g.ui.blocking():
		toggle_bench()
		get_viewport().set_input_as_handled()
	elif (e.is_action_pressed("menu") or (e is InputEventJoypadButton and e.is_action_pressed("ui_cancel"))) and is_open():
		toggle_bench()
		get_viewport().set_input_as_handled()

# ---------------------------------------------------------------- toasts

func build_toasts():
	for c in toast_box.get_children():
		c.queue_free()
	for t in g.goals.toasts:
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", Style.panel(t.col, 6.0))
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 0)
		var head: Label = g.ui.lbl(str(t.text), 8, Color.WHITE)
		head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		head.custom_minimum_size.x = 206
		v.add_child(head)
		v.add_child(g.ui.lbl(str(t.sub), 8, t.col))
		p.add_child(v)
		toast_box.add_child(p)

# ----------------------------------------------------------------- cards

func show_card(c: Dictionary):
	card = PanelContainer.new()
	card.add_theme_stylebox_override("panel", Style.panel(Style.ACCENT, 14.0))
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 6)
	card.add_child(v)
	var kind := str(c.kind)
	var cap: String = {"level": "CORPORATION", "recipe": "NEW RECIPE", "tier": "CRAFTING"}.get(kind, "")
	var l1: Label = g.ui.lbl(cap, 8, Style.ACCENT)
	l1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l1)
	var t := Label.new()
	t.text = str(c.title)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_override("font", g.ui.ui_title)
	t.add_theme_font_size_override("font_size", 34 if kind == "level" else 22)
	t.add_theme_color_override("font_color", Color.WHITE)
	t.add_theme_color_override("font_outline_color", Color(1.0, 0.55, 0.15, 0.6))
	t.add_theme_constant_override("outline_size", 6)
	v.add_child(t)
	if kind == "level":
		var r: Dictionary = c.reward
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 8)
		row.add_child(chip("+" + g.fmt(float(r.credits)) + " CR", "credits"))
		row.add_child(chip("+" + str(int(r.rp)) + " RP", "research"))
		if int(r.bp) > 0:
			row.add_child(chip(str(int(r.bp)) + " BLUEPRINT", "for tech"))
		v.add_child(row)
		var nx: Label = g.ui.lbl(str(c.next), 8, Style.DIM)
		nx.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(nx)
	else:
		var b: Label = g.ui.lbl(str(c.get("body", "")), 8, Style.CYAN)
		b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.custom_minimum_size.x = 320
		v.add_child(b)
	var row2 := HBoxContainer.new()
	row2.alignment = BoxContainer.ALIGNMENT_CENTER
	if kind != "level":
		var ob: Button = g.ui.btn("OPEN BENCH  " + g.controls.hotkey("win_craft"), func(): open_bench(), false, "", 8)
		ob.pressed.connect(close_card)
		row2.add_child(ob)
	var cb: Button = g.ui.btn("CONTINUE", func(): pass, false, "", 8)
	cb.pressed.connect(close_card)
	row2.add_child(cb)
	v.add_child(row2)
	root.add_child(card)
	place_center(card)
	card_t = 5.0 if kind == "level" else 4.5
	burst.t = 0.0
	burst.col = Style.ACCENT if kind == "level" else Style.CYAN
	burst.center = card.position + card.size * 0.5
	burst.visible = true
	if not g.smoke:
		g.shake(3.0)

func chip(big: String, small: String) -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Style.glass(Color(0.3, 0.16, 0.04, 0.5), Color(0.15, 0.08, 0.02, 0.6), Style.ACCENT, Color(0, 0, 0, 0), 0, 6.0, 2))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	var a: Label = g.ui.lbl(big, 16, Color.WHITE)
	a.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var b: Label = g.ui.lbl(small, 8, Style.DIM)
	b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(a)
	v.add_child(b)
	p.add_child(v)
	return p

func close_card():
	if card:
		card.queue_free()
		card = null
	burst.visible = false

class Burst extends Control:
	var t := 0.0
	var col := Color.ORANGE
	var center := Vector2.ZERO
	func _draw():
		if t <= 0.0:
			return
		var a := clampf(1.0 - t / 6.0, 0.0, 1.0)
		var grow := minf(1.0, t * 4.0)
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.02, 0.04, 0.45 * a))
		for i in range(16):
			var ang := float(i) / 16.0 * TAU + t * 0.25
			var tip := center + Vector2.from_angle(ang) * 520.0 * grow
			var side := Vector2.from_angle(ang + PI / 2.0) * 18.0
			draw_colored_polygon(PackedVector2Array([center, tip + side, tip - side]), Color(col.r, col.g, col.b, 0.10 * a))
		# a quick expanding ring at the start
		if t < 0.8:
			draw_arc(center, 40.0 + t * 400.0, 0.0, TAU, 48, Color(col.r, col.g, col.b, (0.8 - t)), 3.0)

# ------------------------------------------------------ fallback tracker

class MiniTracker extends Control:
	var g
	func _draw():
		if g == null or g.goals == null:
			return
		var f: Font = g.ui.ui_font
		var lines: Array = g.goals.tracker_lines()
		var cl: Dictionary = g.goals.corp_level()
		var h := 20.0 + 22.0 * lines.size()
		draw_rect(Rect2(Vector2.ZERO, Vector2(size.x, h)), Color(0.02, 0.04, 0.07, 0.78))
		draw_rect(Rect2(Vector2.ZERO, Vector2(size.x, h)), Color(0.24, 0.91, 1.0, 0.45), false, 1.0)
		draw_string(f, Vector2(8, 14), "CORP LV %d" % int(cl.level), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#56d8ff"))
		var bx := 84.0
		draw_rect(Rect2(bx, 6, size.x - bx - 10, 7), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(bx, 6, (size.x - bx - 10) * float(cl.frac), 7), Color("#56d8ff"))
		var y := 20.0
		for l in lines:
			draw_string(f, Vector2(8, y + 12), str(l.text), HORIZONTAL_ALIGNMENT_LEFT, size.x - 76, 12, l.color)
			var vt := str(l.value_text)
			draw_string(f, Vector2(size.x - 68, y + 12), vt, HORIZONTAL_ALIGNMENT_RIGHT, 60, 12, Color.WHITE)
			draw_rect(Rect2(8, y + 16, (size.x - 16) * clampf(float(l.progress), 0.0, 1.0), 2), Color(l.color, 0.8))
			y += 22.0

# ------------------------------------------------------------------ bench

func toggle_bench():
	if is_open():
		bench.hide()
	else:
		open_bench()

func open_bench(key := ""):
	if g.ui.win.visible:
		g.ui.close()
	if key != "":
		pick(key)
	if bench == null:
		bench = PanelContainer.new()
		bench.add_theme_stylebox_override("panel", Style.panel(Style.ACCENT, 10.0))
		root.add_child(bench)
	bench.show()
	rebuild()

func rebuild():
	if bench == null or not bench.visible:
		return
	for c in bench.get_children():
		c.queue_free()
	var ui = g.ui
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	bench.add_child(v)
	var top := HBoxContainer.new()
	var title: Label = ui.title_lbl("CRAFTING BENCH", 16, Style.INK)
	title.add_theme_stylebox_override("normal", Style.title_plate(Style.ACCENT))
	top.add_child(title)
	var cl: Dictionary = g.goals.corp_level()
	top.add_child(ui.lbl("   CORP LV %d  ·  %s / %s XP" % [int(cl.level), g.fmt(cl.xp), g.fmt(cl.next)], 8, Style.CYAN))
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(gap)
	top.add_child(bbtn("X", func(): bench.hide(), false, "Close [%s / Esc / B]" % g.controls.label("win_craft", "kb")))
	v.add_child(top)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	v.add_child(row)
	row.add_child(build_materials())
	row.add_child(build_grid())
	row.add_child(build_book())
	place_center(bench)

## Button that also redraws the bench after its action.
func bbtn(text: String, cb: Callable, disabled := false, tip := "", size := 8) -> Button:
	var b: Button = g.ui.btn(text, cb, disabled, tip, size)
	b.pressed.connect(rebuild)
	return b

func build_materials() -> Control:
	var v := VBoxContainer.new()
	v.add_child(g.ui.header("Materials"))
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 3)
	grid.add_theme_constant_override("v_separation", 3)
	var shown := 0
	for i in range(g.db.res_count):
		if g.db.is_money(i):
			continue
		var have := int(g.S.stock[i])
		if have <= 0 and not g.S.discovered.get(str(i), false):
			continue
		var t := Tile.new()
		t.g = g
		t.res = i
		t.count = have
		t.sel = held == i
		t.custom_minimum_size = Vector2(38, 38)
		t.tooltip_text = "%s (tier %d %s): %d in stock. Click, then click a grid cell to place it." % [g.db.res(i).name, g.db.tier(i), g.db.tier_name(g.db.tier(i)), have]
		t.gui_input.connect(func(e):
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				held = -1 if held == i else i
				g.audio.play("tick", Vector2.ZERO)
				rebuild())
		grid.add_child(t)
		shown += 1
	if shown == 0:
		v.add_child(g.ui.wrap_lbl("No materials yet. Mine iron, copper and nickel: crafting ores are kept, money ores are sold.", 8, Style.DIM, 200))
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(212, 250)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.add_child(grid)
	v.add_child(sc)
	v.add_child(g.ui.wrap_lbl("Tiers: 1 Iron · 2 Titanium · 3 Cobalt · 4 Iridium · 5 Exotic", 8, Style.DIM, 210))
	return v

func build_grid() -> Control:
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = 290
	v.add_child(g.ui.header("3 × 3 grid"))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	for k in range(9):
		var t := Tile.new()
		t.g = g
		t.res = int(cells[k])
		t.count = int(needs[k])
		t.slot = true
		t.custom_minimum_size = Vector2(48, 48)
		t.tooltip_text = "Left click: place the picked material. Right click: clear."
		t.gui_input.connect(func(e):
			if e is InputEventMouseButton and e.pressed:
				if e.button_index == MOUSE_BUTTON_RIGHT:
					cells[k] = -1
					needs[k] = 0
				elif e.button_index == MOUSE_BUTTON_LEFT:
					cells[k] = held if cells[k] != held else -1
					needs[k] = 0
				picked = ""
				g.audio.play("tick", Vector2.ZERO)
				rebuild())
		grid.add_child(t)
	h.add_child(grid)
	var arrow: Label = g.ui.lbl(">>", 16, Style.ACCENT)
	arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(arrow)
	var c: Dictionary = g.goals.match_grid(cells)
	var out := Tile.new()
	out.g = g
	out.slot = true
	out.big = true
	out.custom_minimum_size = Vector2(64, 64)
	out.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if not c.is_empty():
		if c.has("eq"):
			out.gear = str(c.eq[0])
		else:
			for k in c.out:
				out.res = int(k)
				out.count = int(c.out[k])
		out.ok = g.goals.can_craft(c)
	h.add_child(out)
	v.add_child(h)
	if c.is_empty():
		var any := false
		for x in cells:
			any = any or int(x) >= 0
		v.add_child(g.ui.wrap_lbl("No recipe matches this pattern yet." if any else "Pick a recipe on the right to fill the grid, or place materials yourself.", 8, Style.DIM, 280))
		v.add_child(bbtn("Clear grid", func(): clear(), false))
		return v
	var t: int = g.goals.craft_tier(c)
	v.add_child(g.ui.lbl(g.goals.craft_name(c), 16, Color.WHITE))
	v.add_child(g.ui.lbl("TIER %d · %s%s" % [t, g.db.tier_name(t).to_upper(), "  ·  GEAR" if c.has("eq") else ""], 8, Style.GOLD))
	if c.has("eq"):
		var e: Dictionary = g.db.eq(str(c.eq[0]), int(c.eq[1]))
		v.add_child(g.ui.wrap_lbl(str(e.get("desc", "")) + " (" + str(c.eq[0]) + " slot)", 8, Style.TEXT, 280))
	var lock: String = g.goals.craft_lock(c)
	var m: Dictionary = g.goals.craft_mats(c)
	var miss: String = g.industry.missing_text(0.0, m)
	if lock != "":
		v.add_child(g.ui.lbl(lock, 8, Style.BAD))
	elif miss != "":
		v.add_child(g.ui.wrap_lbl(miss, 8, Style.BAD, 280))
	var acts := HBoxContainer.new()
	var cb := bbtn("CRAFT", func(): g.goals.craft(str(c.key), 1), not g.goals.can_craft(c), "Uses " + g.db.mats_text(m), 16)
	cb.add_theme_color_override("font_color", Style.ACCENT)
	acts.add_child(cb)
	if not c.has("eq"):
		acts.add_child(bbtn("×5", func(): g.goals.craft(str(c.key), 5), not g.goals.can_craft(c, 5), "Craft five", 16))
		var maxn := 0
		while maxn < 99 and g.goals.can_craft(c, maxn + 1):
			maxn += 1
		acts.add_child(bbtn("MAX (%d)" % maxn, func(): g.goals.craft(str(c.key), maxn), maxn <= 0, "Craft as many as you can", 8))
	elif lock == "" and miss != "":
		acts.add_child(bbtn("Track as goal", func(): g.goals.set_goal("gear:" + str(c.key), true), false, "Show it in the tracker; plants on Auto make the parts", 8))
	acts.add_child(bbtn("Clear", func(): clear(), false))
	v.add_child(acts)
	if c.has("recipe"):
		v.add_child(g.ui.wrap_lbl("Plants can make this in bulk too (Industry, I).", 8, Style.DIM, 280))
	return v

func clear():
	cells.fill(-1)
	needs.fill(0)
	picked = ""

func pick(key: String):
	var c: Dictionary = g.goals.craft_by_key(key)
	if c.is_empty():
		return
	picked = key
	for k in range(9):
		var cell = c.grid[k]
		cells[k] = -1 if cell == null else int(cell[0])
		needs[k] = 0 if cell == null else int(cell[1])

func build_book() -> Control:
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = 250
	v.add_child(g.ui.header("Recipe book"))
	var tabs := HBoxContainer.new()
	for t in range(6):
		var b := bbtn("ALL" if t == 0 else "T%d" % t, func(): tier_tab = t, false, "" if t == 0 else g.db.tier_name(t) + " tier", 8)
		if t == tier_tab:
			b.add_theme_color_override("font_color", Style.ACCENT)
		tabs.add_child(b)
	v.add_child(tabs)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 1)
	var hidden := 0
	var rows: Array = []
	for c in g.goals.craft_list():
		var t: int = g.goals.craft_tier(c)
		if tier_tab != 0 and t != tier_tab:
			continue
		if not g.goals.craft_known(c):
			hidden += 1
			continue
		rows.append(c)
	# craftable first, then by tier; gear after parts of the same tier
	rows.sort_custom(func(a, b):
		var ca: bool = g.goals.can_craft(a)
		var cb: bool = g.goals.can_craft(b)
		if ca != cb:
			return ca
		return g.goals.craft_tier(a) * 2 + int(a.has("eq")) < g.goals.craft_tier(b) * 2 + int(b.has("eq")))
	for c in rows:
		var lock: String = g.goals.craft_lock(c)
		var can: bool = g.goals.can_craft(c)
		var col: Color = Style.GOOD if can else (Style.DIM if lock != "" else Style.TEXT)
		var mark := "● " if can else ("× " if lock != "" else "○ ")
		var txt: String = mark + g.goals.craft_name(c) + ("  [gear]" if c.has("eq") else "") + "   T%d" % g.goals.craft_tier(c)
		var b := bbtn(txt, func(): pick(str(c.key)), false, (lock + "\n" if lock != "" else "") + "Needs " + g.db.mats_text(g.goals.craft_mats(c)), 8)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_color_override("font_color", Style.ACCENT if str(c.key) == picked else col)
		list.add_child(b)
	if hidden > 0:
		list.add_child(g.ui.lbl("? ? ?  %d recipes need materials you haven't found" % hidden, 8, Style.DIM))
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(250, 270)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.add_child(list)
	v.add_child(sc)
	return v

## One material / grid / output tile: a faceted gem in the material colour.
class Tile extends Control:
	var g
	var res := -1
	var count := 0
	var sel := false
	var slot := false
	var big := false
	var ok := true
	var gear := ""
	func _draw():
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color(0.02, 0.04, 0.07, 0.92))
		var edge := Color(1.0, 0.6, 0.18) if sel or (big and (res >= 0 or gear != "")) else Color(0.24, 0.91, 1.0, 0.35)
		draw_rect(r, edge, false, 2.0 if sel or big else 1.0)
		var c := size * 0.5
		var rad := minf(size.x, size.y) * 0.3
		if gear != "":
			# gear: a cog in corp orange
			var pts := PackedVector2Array()
			for i in range(16):
				var a := float(i) / 16.0 * TAU
				pts.append(c + Vector2.from_angle(a) * rad * (1.15 if i % 2 == 0 else 0.85))
			draw_colored_polygon(pts, Color("#f39a2b") if ok else Color("#6d5a44"))
			draw_circle(c, rad * 0.35, Color(0.02, 0.04, 0.07))
		elif res >= 0:
			var col := Color(g.db.res(res).color)
			if not ok:
				col = col.darkened(0.5)
			var made: bool = str(g.db.res(res).source) == "made"
			var pts := PackedVector2Array()
			if made:
				# ingot / part: a trapezoid bar
				pts = PackedVector2Array([c + Vector2(-rad * 0.8, -rad * 0.45), c + Vector2(rad * 0.8, -rad * 0.45), c + Vector2(rad * 1.15, rad * 0.5), c + Vector2(-rad * 1.15, rad * 0.5)])
			else:
				for i in range(7):
					var a := float(i) / 7.0 * TAU - 0.3
					pts.append(c + Vector2.from_angle(a) * rad * (1.0 if i % 2 == 0 else 0.82))
			draw_colored_polygon(pts, col)
			draw_colored_polygon(PackedVector2Array([pts[0], pts[1], c]), col.lightened(0.35))
			var f: Font = g.ui.ui_bold
			if count > 0 and (not slot or count > 1 or big):
				draw_string(f, Vector2(2, size.y - 3), str(count), HORIZONTAL_ALIGNMENT_RIGHT, size.x - 4, 10 if not big else 13, Color.WHITE)
			if not slot:
				var t: int = g.db.tier(res)
				draw_string(f, Vector2(3, 10), "T%d" % t, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.6, 0.7, 0.8))
