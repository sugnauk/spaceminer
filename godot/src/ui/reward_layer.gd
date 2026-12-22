extends CanvasLayer
## Reward and crafting layer, above the HUD (its own CanvasLayer):
## - level-up, new-recipe and new-tier cards (the HUD kit's reward card,
##   hud_kit.gd) with a burst of rays;
## - reward toasts, which go into the one notification stack (ui.notify).
## v0.28: the fallback MiniTracker is gone; the visor's objective tracker
## reads g.goals.tracker_lines() itself.
## Data and rules live in goals.gd. (The X-key 3x3 crafting grid was
## retired in v0.28: its recipes are Ship > Bench.)

const Style = preload("res://src/ui/ui_style.gd")
const Kit = preload("res://src/ui/hud_kit.gd")

var g
var root: Control
var card: PanelContainer
var card_t := 0.0
var burst: Control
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
	fit()
	get_viewport().size_changed.connect(fit)

func fit():
	var s: float = g.ui.ui_scale
	root.scale = Vector2.ONE * s
	root.size = get_viewport().get_visible_rect().size / s
	burst.size = root.size
	if card:
		place_center(card)

func place_center(c: Control):
	c.reset_size()
	c.position = ((root.size - c.size) * 0.5).round()

func _process(dt: float):
	if root.scale.x != g.ui.ui_scale:
		fit()
	# cards: one at a time, a few seconds each (click to dismiss); they wait
	# while you cross a battle in a pod or a big entrance plays
	if card != null:
		card_t -= dt
		burst.t += dt
		burst.queue_redraw()
		if card_t <= 0.0:
			close_card()
	elif not g.goals.cards.is_empty() and not g.paused and not (g.battle != null and g.battle.pod_on()) and not (g.entrances != null and g.entrances.on()):
		show_card(g.goals.cards.pop_front())
	# new goals.toasts go into the notification stack, once each
	for t in g.goals.toasts:
		if not t.has("shown"):
			t["shown"] = true
			push_toast(t)

# ---------------------------------------------------------------- toasts

## A reward toast as a notification: "Recipe unlocked · Fusion core".
func push_toast(t: Dictionary):
	var sub := str(t.get("sub", ""))
	g.ui.notify(str(t.text) + ("  ·  " + sub if sub != "" else ""), t.get("col", Style.ACCENT))

# ----------------------------------------------------------------- cards

func show_card(c: Dictionary):
	var kind := str(c.kind)
	if kind in ["debrief", "failed"]:
		show_debrief(c)
		return
	var k := Kit.Card.new(g.ui, "reward", 340.0, Style.ACCENT if kind == "level" else Style.CYAN)
	card = k
	var cap: String = {"level": "CORPORATION", "recipe": "NEW RECIPE", "tier": "CRAFTING"}.get(kind, "")
	k.set_text(cap, str(c.title), "")
	k.title.add_theme_font_size_override("font_size", 34 if kind == "level" else 22)
	k.title.add_theme_color_override("font_outline_color", Color(1.0, 0.55, 0.15, 0.6))
	k.title.add_theme_constant_override("outline_size", 6)
	if kind == "level":
		var r: Dictionary = c.reward
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 8)
		row.add_child(chip("+" + g.fmt(float(r.credits)) + " CR", "credits"))
		k.box.add_child(row)
		k.box.move_child(row, k.body.get_index())
		k.body.text = str(c.next)
		k.body.add_theme_color_override("font_color", Style.DIM)
	else:
		k.body.text = str(c.get("body", ""))
		k.body.add_theme_color_override("font_color", Style.CYAN)
	k.body.visible = k.body.text != ""
	if kind != "level":
		k.add_button("OPEN CRAFT", func():
			g.ui.open("craft_bench")
			close_card(), true)
	k.add_button("CONTINUE", func(): close_card())
	root.add_child(card)
	place_center(card)
	card_t = 5.0 if kind == "level" else 4.5
	burst.t = 0.0
	burst.col = Style.ACCENT if kind == "level" else Style.CYAN
	burst.center = card.position + card.size * 0.5
	burst.visible = true
	if not g.smoke:
		g.shake(3.0)

## Missions pass 1 (briefing.gd): the debrief after a space mission, or
## the failure card. Contractor, what you did, the pay and any bonus.
func show_debrief(c: Dictionary):
	var failed := str(c.kind) == "failed"
	var k := Kit.Card.new(g.ui, "danger" if failed else "report", 380.0, Style.BAD if failed else Style.GOOD)
	card = k
	k.set_text(("MISSION FAILED  ·  " if failed else "MISSION COMPLETE  ·  ") + str(c.get("from", "")).to_upper(), str(c.title), "")
	k.title.add_theme_font_size_override("font_size", 22)
	if failed:
		k.body.text = str(c.get("why", "")).left(1).to_upper() + str(c.get("why", "")).substr(1) + "."
		k.body.add_theme_color_override("font_color", Style.TEXT)
	else:
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 8)
		row.add_child(chip("+" + g.fmt(float(c.credits)) + " CR", "paid"))
		if float(c.get("bonus", 0.0)) > 0.0:
			row.add_child(chip("+" + g.fmt(float(c.bonus)) + " CR", "bonus"))
		k.box.add_child(row)
		k.box.move_child(row, k.body.get_index())
		var obs := VBoxContainer.new()
		obs.add_theme_constant_override("separation", 1)
		for ln in c.get("lines", []):
			var s := str(ln)
			var col: Color = Style.GOOD if s.begins_with("✓") else (Style.GOLD if s.begins_with("★") else Style.DIM)
			var l: Label = g.ui.lbl(s, 8, col)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			obs.add_child(l)
		k.box.add_child(obs)
		k.box.move_child(obs, k.body.get_index())
		k.body.text = "\"%s\"" % str(c.get("thanks", ""))
		k.body.add_theme_color_override("font_color", Style.DIM)
	k.body.visible = k.body.text != ""
	k.add_button("CONTINUE", func(): close_card(), true)
	root.add_child(card)
	place_center(card)
	card_t = 4.0 if failed else 5.5
	burst.visible = false

func chip(big: String, small: String) -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Style.glass(Color(0.07, 0.17, 0.24, 0.6), Color(0.05, 0.13, 0.19, 0.7), Style.ACCENT, Color(0, 0, 0, 0), 0, 6.0, 2))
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
