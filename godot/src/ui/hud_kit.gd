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
			s.bg_color = Color(0.03, 0.075, 0.115, alpha)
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
		chip.visible = key != ""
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

## Crimestat chip: a badge per wanted level with an optional note (fines,
## bounty, prison time), and under it any clock that is running (police on the
## way, hunters). Hidden at zero. law_kit.gd feed_chip() fills it.
class CrimeChip extends PanelContainer:
	var ui
	var badges: Array = []
	var note: Label
	var live_row: HBoxContainer
	var live_sig := ""
	var level := -1

	func _init(owner_ui):
		ui = owner_ui
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 1)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(v)
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 2)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(row)
		for i in range(5):
			var p := Style.icon_rect("badge", 1)
			p.custom_minimum_size = Vector2(17, 17)
			p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(p)
			badges.append(p)
		note = ui.lbl("", 8, Style.TEXT)
		if ui.ui_bold != null:
			note.add_theme_font_override("font", ui.ui_bold)
		note.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var gap := Control.new()
		gap.custom_minimum_size.x = 4
		gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(gap)
		row.add_child(note)
		live_row = HBoxContainer.new()
		live_row.alignment = BoxContainer.ALIGNMENT_CENTER
		live_row.add_theme_constant_override("separation", 12)
		live_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		live_row.hide()
		v.add_child(live_row)
		set_level(0, "")

	func set_level(n: int, extra: String):
		visible = n > 0 or extra != ""
		if n != level:
			level = n
			var c: Color = Style.BAD if n >= 2 else (Style.WARN if n == 1 else Style.GOLD)
			add_theme_stylebox_override("panel", Kit.neon_box(c, true, 0.7, 7.0))
			for i in range(badges.size()):
				var r: TextureRect = badges[i]
				r.texture = Style.icon("badge", c if i < n else Style.STEEL, 2)
				r.modulate = Color.WHITE if i < n else Color(1, 1, 1, 0.35)
		if note.text != extra:
			note.text = extra
		note.visible = extra != ""

	## Running clocks: [[icon, text, colour], ...].
	func set_live(items: Array):
		if not items.is_empty():
			visible = true
		live_row.visible = not items.is_empty()
		var sig := "|".join(items.map(func(i): return str(i[0])))
		if sig != live_sig:
			live_sig = sig
			for c in live_row.get_children():
				live_row.remove_child(c)
				c.queue_free()
			for it in items:
				var h := HBoxContainer.new()
				h.add_theme_constant_override("separation", 4)
				h.mouse_filter = Control.MOUSE_FILTER_IGNORE
				var ic := Style.icon_rect(str(it[0]), 1, it[2])
				ic.custom_minimum_size = Vector2(16, 16)
				ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				h.add_child(ic)
				h.add_child(ui.lbl("", 8, (it[2] as Color).lerp(Color.WHITE, 0.3)))
				live_row.add_child(h)
		for i in range(items.size()):
			var l: Label = live_row.get_child(i).get_child(1)
			if l.text != str(items[i][1]):
				l.text = str(items[i][1])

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


## UI overhaul stage 4 (v0.202): a small vector icon for HUD tiles and
## gauges, drawn straight onto any CanvasItem so nothing needs a texture.
## Kinds: laser, cannon, scatter, rail, distort, mining, missile, flare,
## cargo, fuel, drive; on foot (Suit HUD): health, armour, stamina, medpen,
## food, water, grenade, melee, roll, slide, light. Unknown kinds draw a plain diamond.
class Icons:
	static func draw(ci: CanvasItem, kind: String, r: Rect2, col: Color):
		var c := r.get_center()
		var s := minf(r.size.x, r.size.y) * 0.5
		var w := maxf(1.5, s * 0.14)
		match kind:
			"laser":
				for i in range(3):
					var y := c.y + (i - 1) * s * 0.42
					ci.draw_line(Vector2(c.x - s * 0.8, y), Vector2(c.x + s * 0.8, y), Color(col, 0.35 if i != 1 else 1.0), w * (1.0 if i != 1 else 1.6))
				ci.draw_circle(Vector2(c.x + s * 0.8, c.y), w * 1.6, col.lightened(0.5))
			"cannon":
				var body := PackedVector2Array([Vector2(c.x - s * 0.7, c.y - s * 0.3), Vector2(c.x + s * 0.25, c.y - s * 0.3),
					Vector2(c.x + s * 0.8, c.y), Vector2(c.x + s * 0.25, c.y + s * 0.3), Vector2(c.x - s * 0.7, c.y + s * 0.3)])
				ci.draw_colored_polygon(body, Color(col, 0.85))
				ci.draw_line(Vector2(c.x - s * 0.45, c.y - s * 0.3), Vector2(c.x - s * 0.45, c.y + s * 0.3), Color(0, 0, 0, 0.6), w)
			"scatter":
				for a in [-0.5, -0.17, 0.17, 0.5]:
					var d := Vector2.from_angle(a)
					ci.draw_line(c - Vector2(s * 0.7, 0), c - Vector2(s * 0.7, 0) + d * s * 1.3, Color(col, 0.45), w * 0.7)
					ci.draw_circle(c - Vector2(s * 0.7, 0) + d * s * 1.45, w * 1.2, col)
			"rail":
				ci.draw_line(Vector2(c.x - s * 0.85, c.y), Vector2(c.x + s * 0.85, c.y), col, w * 1.4)
				for i in range(3):
					var x := c.x - s * 0.45 + i * s * 0.4
					ci.draw_arc(Vector2(x, c.y), s * 0.32, 0.0, TAU, 12, Color(col, 0.6), w * 0.7)
			"distort":
				var pts := PackedVector2Array()
				for i in range(17):
					var f := i / 16.0
					pts.append(Vector2(c.x - s * 0.85 + f * s * 1.7, c.y + sin(f * TAU * 1.5) * s * 0.4))
				ci.draw_polyline(pts, col, w * 1.2)
				ci.draw_arc(c, s * 0.85, 0.0, TAU, 20, Color(col, 0.3), w * 0.6)
			"mining":
				var gem := PackedVector2Array([Vector2(c.x + s * 0.25, c.y - s * 0.75), Vector2(c.x + s * 0.8, c.y - s * 0.15),
					Vector2(c.x + s * 0.45, c.y + s * 0.7), Vector2(c.x - s * 0.1, c.y + s * 0.2)])
				ci.draw_colored_polygon(gem, Color(col, 0.8))
				ci.draw_line(Vector2(c.x - s * 0.85, c.y + s * 0.75), Vector2(c.x + s * 0.1, c.y), col.lightened(0.5), w * 1.3)
			"missile":
				var m := PackedVector2Array([Vector2(c.x - s * 0.6, c.y - s * 0.16), Vector2(c.x + s * 0.45, c.y - s * 0.16),
					Vector2(c.x + s * 0.85, c.y), Vector2(c.x + s * 0.45, c.y + s * 0.16), Vector2(c.x - s * 0.6, c.y + s * 0.16)])
				ci.draw_colored_polygon(m, col)
				ci.draw_colored_polygon(PackedVector2Array([Vector2(c.x - s * 0.6, c.y - s * 0.16), Vector2(c.x - s * 0.85, c.y - s * 0.5),
					Vector2(c.x - s * 0.35, c.y - s * 0.16)]), Color(col, 0.7))
				ci.draw_colored_polygon(PackedVector2Array([Vector2(c.x - s * 0.6, c.y + s * 0.16), Vector2(c.x - s * 0.85, c.y + s * 0.5),
					Vector2(c.x - s * 0.35, c.y + s * 0.16)]), Color(col, 0.7))
			"flare":
				ci.draw_circle(c, s * 0.28, col.lightened(0.4))
				for i in range(8):
					var d := Vector2.from_angle(i * TAU / 8.0)
					ci.draw_line(c + d * s * 0.42, c + d * s * (0.85 if i % 2 == 0 else 0.62), Color(col, 0.8), w)
			"cargo":
				var b := Rect2(c - Vector2(s * 0.75, s * 0.6), Vector2(s * 1.5, s * 1.2))
				ci.draw_rect(b, Color(col, 0.25))
				ci.draw_rect(b, col, false, w)
				ci.draw_line(b.position, b.end, Color(col, 0.7), w * 0.7)
				ci.draw_line(Vector2(b.end.x, b.position.y), Vector2(b.position.x, b.end.y), Color(col, 0.7), w * 0.7)
			"fuel":
				var bc := Vector2(c.x, c.y + s * 0.25)
				ci.draw_circle(bc, s * 0.5, Color(col, 0.85))
				ci.draw_colored_polygon(PackedVector2Array([Vector2(c.x, c.y - s * 0.85), Vector2(c.x + s * 0.47, bc.y - s * 0.17), Vector2(c.x - s * 0.47, bc.y - s * 0.17)]), Color(col, 0.85))
			"drive":
				ci.draw_arc(c, s * 0.75, 0.0, TAU, 24, Color(col, 0.5), w)
				ci.draw_arc(c, s * 0.42, 0.0, TAU, 18, col, w * 1.2)
				ci.draw_circle(c, s * 0.14, col.lightened(0.5))
			"health":
				ci.draw_rect(Rect2(c - Vector2(s * 0.26, s * 0.8), Vector2(s * 0.52, s * 1.6)), col)
				ci.draw_rect(Rect2(c - Vector2(s * 0.8, s * 0.26), Vector2(s * 1.6, s * 0.52)), col)
			"armour":
				ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s * 0.85), c + Vector2(s * 0.7, -s * 0.55), c + Vector2(s * 0.6, s * 0.2),
					c + Vector2(0, s * 0.85), c + Vector2(-s * 0.6, s * 0.2), c + Vector2(-s * 0.7, -s * 0.55)]), Color(col, 0.85))
				ci.draw_line(c + Vector2(0, -s * 0.6), c + Vector2(0, s * 0.6), Color(0, 0, 0, 0.4), w)
			"stamina":
				ci.draw_colored_polygon(PackedVector2Array([c + Vector2(s * 0.25, -s * 0.9), c + Vector2(-s * 0.55, s * 0.15), c + Vector2(-s * 0.05, s * 0.15)]), col)
				ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.25, s * 0.9), c + Vector2(s * 0.55, -s * 0.15), c + Vector2(s * 0.05, -s * 0.15)]), col)
			"medpen", "stim":
				var ax := Vector2(0.707, -0.707)
				var nx := Vector2(0.707, 0.707)
				ci.draw_line(c - ax * s * 0.95, c - ax * s * 0.5, col.lightened(0.6), w)
				ci.draw_colored_polygon(PackedVector2Array([c - ax * s * 0.5 - nx * s * 0.26, c + ax * s * 0.55 - nx * s * 0.26,
					c + ax * s * 0.55 + nx * s * 0.26, c - ax * s * 0.5 + nx * s * 0.26]), Color(col, 0.85))
				ci.draw_line(c - ax * s * 0.1 - nx * s * 0.26, c - ax * s * 0.1 + nx * s * 0.26, Color(0, 0, 0, 0.5), w)
				ci.draw_line(c + ax * s * 0.55, c + ax * s * 0.85, col, w * 1.4)
				ci.draw_line(c + ax * s * 0.88 - nx * s * 0.28, c + ax * s * 0.88 + nx * s * 0.28, col.lightened(0.4), w * 1.4)
			"water":
				ci.draw_circle(c + Vector2(0, s * 0.25), s * 0.55, Color(col, 0.85))
				ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s * 0.9), c + Vector2(s * 0.48, 0), c + Vector2(-s * 0.48, 0)]), Color(col, 0.85))
			"food":
				ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.8, 0), c + Vector2(s * 0.8, 0), c + Vector2(s * 0.45, s * 0.65), c + Vector2(-s * 0.45, s * 0.65)]), Color(col, 0.85))
				ci.draw_line(c + Vector2(-s * 0.9, 0), c + Vector2(s * 0.9, 0), col.lightened(0.4), w * 1.2)
				for i in range(3):
					var x := c.x + (i - 1) * s * 0.4
					ci.draw_polyline(PackedVector2Array([Vector2(x, c.y - s * 0.2), Vector2(x + s * 0.1, c.y - s * 0.42), Vector2(x - s * 0.06, c.y - s * 0.62), Vector2(x + s * 0.06, c.y - s * 0.85)]), Color(col.lightened(0.4), 0.7), w * 0.8)
			"grenade":
				ci.draw_circle(c + Vector2(-s * 0.08, s * 0.22), s * 0.55, Color(col, 0.85))
				ci.draw_line(c + Vector2(-s * 0.6, s * 0.22), c + Vector2(s * 0.44, s * 0.22), Color(0, 0, 0, 0.4), w)
				ci.draw_rect(Rect2(c + Vector2(-s * 0.26, -s * 0.6), Vector2(s * 0.36, s * 0.3)), col.lightened(0.3))
				ci.draw_line(c + Vector2(s * 0.1, -s * 0.52), c + Vector2(s * 0.58, -s * 0.05), col.lightened(0.3), w)
				ci.draw_arc(c + Vector2(-s * 0.48, -s * 0.62), s * 0.2, 0.0, TAU, 12, Color(col.lightened(0.5), 0.9), w * 0.7)
			"melee":
				ci.draw_colored_polygon(PackedVector2Array([c + Vector2(s * 0.85, -s * 0.85), c + Vector2(s * 0.05, s * 0.35), c + Vector2(-s * 0.3, 0)]), Color(col, 0.9))
				ci.draw_line(c + Vector2(-s * 0.45, -s * 0.12), c + Vector2(s * 0.15, s * 0.48), col.lightened(0.4), w * 1.4)
				ci.draw_line(c + Vector2(-s * 0.18, s * 0.2), c + Vector2(-s * 0.75, s * 0.78), Color(col, 0.7), w * 1.8)
			"roll":
				ci.draw_arc(c, s * 0.62, -2.3, 2.4, 20, col, w * 1.4)
				var e := c + Vector2.from_angle(2.4) * s * 0.62
				ci.draw_colored_polygon(PackedVector2Array([e + Vector2(-s * 0.32, -s * 0.36), e + Vector2(s * 0.34, -s * 0.06), e + Vector2(-s * 0.18, s * 0.32)]), col)
				ci.draw_circle(c, s * 0.16, Color(col, 0.7))
			"slide":                    # leaning back, a leg out, lines behind
				ci.draw_circle(c + Vector2(-s * 0.3, -s * 0.5), s * 0.2, col)
				ci.draw_line(c + Vector2(-s * 0.22, -s * 0.22), c + Vector2(s * 0.02, s * 0.42), col, w * 2.0)
				ci.draw_line(c + Vector2(s * 0.02, s * 0.42), c + Vector2(s * 0.85, s * 0.56), col, w * 1.8)
				ci.draw_polyline(PackedVector2Array([c + Vector2(s * 0.02, s * 0.42), c + Vector2(s * 0.4, s * 0.02), c + Vector2(s * 0.5, s * 0.46)]), col, w * 1.5)
				for k in range(3):
					ci.draw_line(c + Vector2(-s * (0.5 + 0.1 * k), s * (0.1 + 0.24 * k)), c + Vector2(-s * (0.85 + 0.05 * k), s * (0.1 + 0.24 * k)), Color(col, 0.55), w * 0.8)
			"light":
				ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.15, -s * 0.22), c + Vector2(s * 0.9, -s * 0.75), c + Vector2(s * 0.9, s * 0.75), c + Vector2(-s * 0.15, s * 0.22)]), Color(col, 0.35))
				ci.draw_rect(Rect2(c + Vector2(-s * 0.85, -s * 0.18), Vector2(s * 0.5, s * 0.36)), Color(col, 0.85))
				ci.draw_rect(Rect2(c + Vector2(-s * 0.38, -s * 0.3), Vector2(s * 0.24, s * 0.6)), col.lightened(0.3))
			_:
				ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s * 0.7), c + Vector2(s * 0.7, 0), c + Vector2(0, s * 0.7), c + Vector2(-s * 0.7, 0)]), col)

## Shortcut for other scripts.
static func draw_icon(ci: CanvasItem, kind: String, r: Rect2, col: Color):
	Icons.draw(ci, kind, r, col)

## A small icon on its own, sized by custom_minimum_size (toasts, gauges).
class Icon extends Control:
	var kind := ""
	var col := Style.CYAN

	func _init(k := "", c := Style.CYAN, px := 16.0):
		kind = k
		col = c
		custom_minimum_size = Vector2(px, px)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_icon(k: String, c: Color):
		if k == kind and c == col:
			return
		kind = k
		col = c
		queue_redraw()

	func _draw():
		Icons.draw(self, kind, Rect2(Vector2.ZERO, size), col)

## One loadout tile in the weapon rack: the icon, a short name, a key, a
## count, an ammo bar and a cooldown or charge sweep. set_state() only
## redraws when something you can see changed.
class IconTile extends Control:
	var font: Font
	var v := {}

	func _init(f: Font, px := Vector2(62, 64)):
		font = f
		custom_minimum_size = px
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	## d: icon, col, name, key, count, bar (-1 none), cd (0..1 dark sweep),
	## charge (0..1 bright fill), dim (bool), warn (bool), hot (bool),
	## tex (a picture shown instead of the icon: guns on foot)
	func set_state(d: Dictionary):
		if d == v:
			return
		v = d.duplicate()
		queue_redraw()

	func _draw():
		if v.is_empty():
			return
		var rc := Rect2(Vector2.ZERO, size)
		var col: Color = v.get("col", Style.CYAN)
		if v.get("dim", false):
			col = col.lerp(Style.STEEL, 0.65)
		if v.get("warn", false):
			col = Style.BAD
		draw_rect(rc, Color(0.02, 0.04, 0.07, 0.78))
		draw_rect(Rect2(rc.position, Vector2(rc.size.x, rc.size.y - 22.0)), Color(col, 0.12))
		var ch := float(v.get("charge", 0.0))
		if ch > 0.0:
			draw_rect(Rect2(Vector2(0, rc.size.y * (1.0 - ch)), Vector2(rc.size.x, rc.size.y * ch)), Color(col, 0.28))
		var ir := Rect2(Vector2(rc.size.x * 0.22, 18.0), Vector2(rc.size.x * 0.56, rc.size.y - 42.0))
		var tex = v.get("tex")
		if tex is Texture2D:
			var ts: Vector2 = tex.get_size()
			ts *= minf((rc.size.x - 8.0) / ts.x, (rc.size.y - 38.0) / ts.y)
			draw_texture_rect(tex, Rect2(Vector2((rc.size.x - ts.x) * 0.5, 16.0 + (rc.size.y - 38.0 - ts.y) * 0.5), ts), false, Color(1, 1, 1, 0.55 if v.get("dim", false) else 1.0))
		else:
			Icons.draw(self, str(v.get("icon", "")), ir, col)
		var cd := float(v.get("cd", 0.0))
		if cd > 0.0:
			draw_rect(Rect2(Vector2.ZERO, Vector2(rc.size.x, rc.size.y * cd)), Color(0, 0, 0, 0.55))
		draw_rect(rc, Color(col, 0.95) if v.get("hot", false) else Color(col, 0.55), false, 2.0 if v.get("hot", false) else 1.0)
		var fs := 10
		var nm := str(v.get("name", ""))
		draw_string(font, Vector2(0, rc.size.y - 15.0), nm, HORIZONTAL_ALIGNMENT_CENTER, rc.size.x, fs - 1, Style.TEXT if not v.get("dim", false) else Style.DIM)
		var bar := float(v.get("bar", -1.0))
		if bar >= 0.0:
			var br := Rect2(Vector2(4.0, rc.size.y - 9.0), Vector2(rc.size.x - 8.0, 4.0))
			draw_rect(br, Color(0, 0, 0, 0.6))
			draw_rect(Rect2(br.position, Vector2(br.size.x * clampf(bar, 0.0, 1.0), br.size.y)), Style.BAD if bar < 0.2 else col)
		var cnt := str(v.get("count", ""))
		if cnt != "":
			draw_string_outline(font, Vector2(0, 14.0), cnt, HORIZONTAL_ALIGNMENT_RIGHT, rc.size.x - 4.0, fs + 1, 3, Color(0, 0, 0, 0.85))
			draw_string(font, Vector2(0, 14.0), cnt, HORIZONTAL_ALIGNMENT_RIGHT, rc.size.x - 4.0, fs + 1, Color.WHITE)
		var k := str(v.get("key", ""))
		if k != "":
			var kw := font.get_string_size(k, HORIZONTAL_ALIGNMENT_LEFT, -1, fs - 1).x + 6.0
			var kr := Rect2(Vector2(3, 3), Vector2(kw, 12))
			draw_rect(kr, Color(0.02, 0.03, 0.05, 0.9))
			draw_rect(kr, Style.WHITE, false, 1.0)
			draw_string(font, Vector2(6, 13), k, HORIZONTAL_ALIGNMENT_LEFT, -1, fs - 1, Style.WHITE)
