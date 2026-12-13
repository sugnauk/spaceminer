extends RefCounted
## HUD kit (v0.28, issue #98): the small widgets the Visor HUD (flight) and
## the Suit HUD (on foot) share, so a prompt, a crimestat chip or a card looks
## and reads the same in every scene. "Kit for hardware, neon for light": the
## HUD side is thin neon lines on dark glass, coloured only from ui_style.gd.
##
## Every stylebox is built once and cached (the web build's HUD frame time
## was dominated by re-theming; see hud.gd and ui.gd font_col).

const Style := preload("res://src/ui/ui_style.gd")

class Kit:
	static var _boxes := {}

	## Dark glass strip with a coloured edge (left edge by default, or all round).
	static func neon_box(col: Color, all_round := false, alpha := 0.74, margin := 8.0) -> StyleBoxFlat:
		var k := "%s|%s|%.2f|%.1f" % [col.to_html(), str(all_round), alpha, margin]
		if not _boxes.has(k):
			var s := StyleBoxFlat.new()
			s.bg_color = Color(0.02, 0.04, 0.07, alpha)
			s.border_color = Color(col.r, col.g, col.b, 0.85)
			if all_round:
				s.set_border_width_all(1)
			else:
				s.border_width_left = 3
			s.content_margin_left = margin + (0.0 if all_round else 2.0)
			s.content_margin_right = margin
			s.content_margin_top = margin * 0.5
			s.content_margin_bottom = margin * 0.5
			s.shadow_color = Color(col.r, col.g, col.b, 0.12)
			s.shadow_size = 3
			_boxes[k] = s
		return _boxes[k]

	## The key chip: a white-outlined box with the key's name ("Tab", "E", "A").
	static func chip_box() -> StyleBoxFlat:
		if not _boxes.has("chip"):
			var s := StyleBoxFlat.new()
			s.bg_color = Color(0.02, 0.03, 0.05, 0.85)
			s.border_color = Style.WHITE
			s.set_border_width_all(1)
			s.content_margin_left = 5
			s.content_margin_right = 5
			s.content_margin_top = 0
			s.content_margin_bottom = 0
			_boxes["chip"] = s
		return _boxes["chip"]

	## Card frame per variant (cached): danger, reward, report, choice.
	static func card_box(col: Color) -> StyleBox:
		var k := "card|" + col.to_html()
		if not _boxes.has(k):
			_boxes[k] = Style.glass(Style.GLASS_TOP, Style.GLASS_BOT, col, col, 13, 14.0)
		return _boxes[k]

	static func caps(ui, text: String, col: Color, size := 8) -> Label:
		var l: Label = ui.lbl(text, size, col)
		if ui.ui_caps != null:
			l.add_theme_font_override("font", ui.ui_caps)
		return l

	static func key_chip(ui, text: String) -> Label:
		var l: Label = ui.lbl(text, 8, Style.WHITE)
		if ui.ui_bold != null:
			l.add_theme_font_override("font", ui.ui_bold)
		l.add_theme_stylebox_override("normal", chip_box())
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		return l


## Shortcuts for other scripts (the inner classes use Kit directly).
static func neon_box(col: Color, all_round := false, alpha := 0.74, margin := 8.0) -> StyleBoxFlat:
	return Kit.neon_box(col, all_round, alpha, margin)
static func key_chip(ui, text: String) -> Label:
	return Kit.key_chip(ui, text)
static func caps(ui, text: String, col: Color, size := 8) -> Label:
	return Kit.caps(ui, text, col, size)

## One prompt: [key] what it does. Clickable when given a callback, so mouse
## and touch players can use every prompt they can see.
class PromptItem extends HBoxContainer:
	var chip: Label
	var text: Label
	var cb := Callable()

	func _init(ui, key: String, what: String, on_press := Callable()):
		add_theme_constant_override("separation", 6)
		chip = Kit.key_chip(ui, key)
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(chip)
		text = ui.lbl(what, 8, Style.TEXT)
		text.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(text)
		set_cb(on_press)

	func set_cb(on_press: Callable):
		cb = on_press
		mouse_filter = Control.MOUSE_FILTER_STOP if cb.is_valid() else Control.MOUSE_FILTER_IGNORE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if cb.is_valid() else Control.CURSOR_ARROW

	func set_prompt(key: String, what: String):
		chip.visible = key != ""
		if chip.text != key:
			chip.text = key
		if text.text != what:
			text.text = what

	func _gui_input(e):
		if cb.is_valid() and ((e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or (e is InputEventScreenTouch and e.pressed)):
			cb.call()
			accept_event()

## A column of prompts that only rebuilds when what it shows changes.
## set_items([[key, text, callable-or-null], ...])
class PromptLine extends VBoxContainer:
	var ui
	var sig := ""
	var per_row := 3

	func _init(owner_ui, row_len := 3):
		ui = owner_ui
		per_row = row_len
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_theme_constant_override("separation", 6)

	func set_items(items: Array):
		var s := ""
		for it in items:
			s += str(it[0]) + ":" + str(it[1]) + "|"
		if s == sig:
			return
		sig = s
		for c in get_children():
			remove_child(c)
			c.queue_free()
		var row: HBoxContainer = null
		for i in range(items.size()):
			if row == null or i % per_row == 0:
				row = HBoxContainer.new()
				row.mouse_filter = Control.MOUSE_FILTER_IGNORE
				row.add_theme_constant_override("separation", 18)
				add_child(row)
			var it: Array = items[i]
			var cb: Callable = it[2] if it.size() > 2 and it[2] is Callable else Callable()
			row.add_child(PromptItem.new(ui, str(it[0]), str(it[1]), cb))

## Crimestat chip: CRIME and five pips (wanted level), with an optional note
## (fines, bounty, prison time). Hidden at zero.
class CrimeChip extends PanelContainer:
	var pips: Array = []
	var note: Label
	var level := -1

	func _init(ui):
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_theme_stylebox_override("panel", Kit.neon_box(Style.BAD, true, 0.7, 7.0))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 3)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(row)
		var l := Kit.caps(ui, "CRIME", Style.DIM)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(l)
		row.add_child(_gap(5))
		for i in range(5):
			var p := ColorRect.new()
			p.custom_minimum_size = Vector2(10, 10)
			p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			p.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(p)
			pips.append(p)
		note = ui.lbl("", 8, Style.BAD.lerp(Color.WHITE, 0.3))
		note.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(_gap(4))
		row.add_child(note)
		set_level(0, "")

	func _gap(w: float) -> Control:
		var c := Control.new()
		c.custom_minimum_size.x = w
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return c

	func set_level(n: int, extra: String):
		visible = n > 0 or extra != ""
		if n != level:
			level = n
			for i in range(pips.size()):
				(pips[i] as ColorRect).color = Style.BAD if i < n else Color(0.24, 0.28, 0.34, 0.9)
		if note.text != extra:
			note.text = extra
		note.visible = extra != ""

## One card frame for the big moments, in four variants:
## danger (ship destroyed, out of fuel, prison), reward (level-up, recipe,
## tier), report (away report, debrief) and choice (travel events, confirms).
class Card extends PanelContainer:
	const COLS := {"danger": Style.BAD, "reward": Style.ACCENT, "report": Style.CYAN, "choice": Style.NEON}
	var ui
	var variant := ""
	var col := Style.ACCENT
	var stripe: TextureRect
	var cap: Label
	var title: Label
	var body: Label
	var row: HBoxContainer
	var box: VBoxContainer

	func _init(owner_ui, kind := "report", width := 420.0, tint := Color(0, 0, 0, 0)):
		ui = owner_ui
		mouse_filter = Control.MOUSE_FILTER_STOP
		box = VBoxContainer.new()
		box.add_theme_constant_override("separation", 6)
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		add_child(box)
		stripe = Style.hazard_rect(Style.BAD, 6.0)
		stripe.custom_minimum_size = Vector2(0, 6)
		box.add_child(stripe)
		cap = Kit.caps(ui, "", Style.DIM)
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(cap)
		title = ui.title_lbl("", 32, Color.WHITE)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(title)
		body = ui.wrap_lbl("", 8, Style.TEXT, width)
		body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(body)
		row = HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 10)
		box.add_child(row)
		set_variant(kind, tint)

	func set_variant(kind: String, tint := Color(0, 0, 0, 0)):
		var c: Color = tint if tint.a > 0.0 else COLS.get(kind, Style.ACCENT)
		if kind == variant and c == col:
			return
		variant = kind
		col = c
		add_theme_stylebox_override("panel", Kit.card_box(c))
		stripe.visible = kind == "danger"
		cap.add_theme_color_override("font_color", c.lerp(Color.WHITE, 0.25))
		if kind == "danger":
			title.add_theme_color_override("font_color", Style.BAD)
			title.add_theme_color_override("font_shadow_color", Color(Style.BAD, 0.4))
		else:
			title.add_theme_color_override("font_color", Color.WHITE)

	func set_text(caption: String, head: String, text: String):
		if cap.text != caption:
			cap.text = caption
		cap.visible = caption != ""
		if title.text != head:
			title.text = head
		title.visible = head != ""
		if body.text != text:
			body.text = text
		body.visible = text != ""

	## A button on the card's action row; the primary one is lit in the card's colour.
	func add_button(text: String, cb: Callable, primary := false, tip := "") -> Button:
		var b: Button = ui.btn(text, cb, false, tip, 8)
		if primary:
			b.add_theme_stylebox_override("normal", Style.button("hover", col, 8.0))
			b.add_theme_color_override("font_color", col.lerp(Color.WHITE, 0.5))
		row.add_child(b)
		return b

