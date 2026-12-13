extends CanvasLayer
## Reward layer, above the HUD (its own CanvasLayer):
## - level-up, new-recipe and new-tier cards with a burst of rays;
## - short stacked reward toasts;
## - a small goal line and corp level bar, drawn only while the HUD has no
##   tracker of its own (the neon HUD reads g.goals.tracker_lines()).
## Data and rules live in goals.gd. (The X-key 3x3 crafting grid was
## retired in v0.28: its recipes are the Craft app's Refine tab.)

const Style = preload("res://src/ui/ui_style.gd")

var g
var root: Control
var card: PanelContainer
var card_t := 0.0
var burst: Control
var toast_box: VBoxContainer
var mini: Control
var toast_sig := ""

func _init(game):
	g = game
	layer = 7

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
	if card:
		place_center(card)

func place_center(c: Control):
	c.reset_size()
	c.position = ((root.size - c.size) * 0.5).round()

func _process(dt: float):
	if root.scale.x != g.ui.ui_scale:
		fit()
	mini.visible = not g.ui.has_method("update_tracker") and not g.ui.win.visible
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
		var ob: Button = g.ui.btn("OPEN CRAFT  " + g.controls.hotkey("win_craft"), func(): g.ui.open("refine"), false, "", 8)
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
