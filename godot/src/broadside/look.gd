extends RefCounted
## How Broadside looks: the game's own dark glass and lettering, made cosier. Warm
## lamp light, slightly round corners. The same calls as the kiosks'
## (ui/kiosk.gd), so its pages read alike.

const Kiosk := preload("res://src/ui/kiosk.gd")
const Style := preload("res://src/ui/ui_style.gd")
const Album := preload("res://src/broadside/album.gd")
const FACE: Font = preload("res://assets/fonts/Rajdhani-Bold.ttf")

const COLS := {"page": Color("#1a2133"), "edge": Color("#8f6c46"), "go": Color("#eab46c"), "go_ink": Color("#2a1b10"), "calm": Color("#263047"), "calm_edge": Color("#475673"),
	"ink": Color("#f3eee4"), "dim": Color("#a2a9ba"), "head": Color("#f2c78a"), "card": Color("#212a3e"), "line": Color("#0e121d"), "side": Color("#171d2d"),
	"mine": Color("#86dcae"), "theirs": Color("#f49a78")}
## The classes' colours, on cards: soft ones.
const CLASS := {"S": Color("#7cc7dc"), "M": Color("#86cfa6"), "L": Color("#e6b878"), "XL": Color("#e68f78"), "X": Color("#bfa0ea")}
const ROUND := 0.4                # how round corners are, of the sizes asked for
static var _boxes := {}

static func col(k: String) -> Color:
	return COLS[k]

## A rounded plate.
static func box(fill: Color, line: Color, w := 1, r := 9) -> StyleBoxFlat:
	var key := "%s%s%d,%d" % [fill.to_html(), line.to_html(), w, r]
	if not _boxes.has(key):
		var s := StyleBoxFlat.new()
		s.bg_color = fill
		s.border_color = line
		s.set_border_width_all(w)
		s.set_corner_radius_all(maxi(2, roundi(r * ROUND)) if r > 0 else 0)
		s.corner_detail = 6
		_boxes[key] = s
	return _boxes[key]

static func plate(ci: CanvasItem, r: Rect2, fill: Color, line: Color, w := 1, round_ := 9):
	ci.draw_style_box(box(fill, line, w, round_), r)

## A picture's corners rounded off, by painting over them in what lies behind.
static func corners(ci: CanvasItem, r: Rect2, tint: Color, n := 6.0):
	n = maxf(2.0, n * ROUND)
	for c in [[r.position, 0.0], [Vector2(r.end.x, r.position.y), 1.0], [r.end, 2.0], [Vector2(r.position.x, r.end.y), 3.0]]:
		var turn: float = c[1] * PI * 0.5
		var pts := PackedVector2Array([c[0]])
		var mid: Vector2 = c[0] + Vector2(n, n).rotated(turn)
		for i in range(7):
			pts.append(mid + Vector2.from_angle(turn + PI + i * PI / 12.0) * n)
		ci.draw_colored_polygon(pts, tint)

static func frame(_tint: Color, _margin := 12.0) -> StyleBox:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(col("page"), 0.98)
	s.border_color = col("edge")
	s.set_border_width_all(1)
	s.set_corner_radius_all(roundi(18 * ROUND))
	s.corner_detail = 8
	s.set_content_margin_all(14.0)
	s.shadow_color = Color(1.0, 0.68, 0.35, 0.10)
	s.shadow_size = 12
	return s

static func skin(g, tint: Color) -> Theme:
	return Kiosk.skin(g, tint)

static func caps(g, text: String, _col: Color, size := 8) -> Label:
	var t := text.to_lower()
	var l: Label = g.ui.lbl(t.left(1).to_upper() + t.substr(1), size, col("head"))
	l.add_theme_font_override("font", FACE)
	l.add_theme_color_override("font_color", col("head"))
	l.set_meta("done", true)
	return l

static func _paint(b: Button, fill: Color, line: Color, ink: Color, r := 13):
	for k in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		var hot: bool = k in ["hover", "focus", "hover_pressed"]
		var s: StyleBoxFlat = box(fill.lightened(0.1) if hot else (fill.darkened(0.1) if k == "pressed" else fill), col("head") if hot else line, 1, r).duplicate()
		s.content_margin_left = 13
		s.content_margin_right = 13
		s.content_margin_top = 4
		s.content_margin_bottom = 4
		b.add_theme_stylebox_override(k, s)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, ink)
	b.add_theme_color_override("font_disabled_color", Color(col("dim"), 0.7))
	b.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))

static func action_bar(g, text: String, cb: Callable, tint: Color, key := "", lit := true, disabled := false, tip := "") -> Button:
	var b: Button = Kiosk.action_bar(g, text, cb, tint, key, lit, disabled, tip)
	b.add_theme_font_override("font", FACE)
	b.add_theme_font_size_override("font_size", roundi(b.get_theme_font_size("font_size") * 1.15))
	if disabled:
		_paint(b, Color(col("calm"), 0.45), Color(col("calm_edge"), 0.5), col("dim"))
	elif lit:
		_paint(b, col("go"), col("go").lightened(0.25), col("go_ink"))
	else:
		_paint(b, col("calm"), col("calm_edge"), col("ink"))
	return b

static func list_row(g, title: String, sub: String, _sub_col: Color, tint: Color, selected: bool, cb: Callable, disabled := false) -> Button:
	var b: Button = Kiosk.list_row(g, title, sub, Color.WHITE, tint, selected, cb, disabled)
	if disabled:
		_paint(b, Color(col("calm"), 0.35), Color(col("calm_edge"), 0.4), col("dim"), 11)
	elif selected:
		_paint(b, Color("#4a3b34"), col("go"), col("ink"), 11)
	else:
		_paint(b, Color(col("calm"), 0.8), Color(col("calm_edge"), 0.8), col("ink"), 11)
	return b

static func tab_strip(g, tabs: Array, current: String, tint: Color, on_pick: Callable) -> HFlowContainer:
	var h: HFlowContainer = Kiosk.tab_strip(g, tabs, current, tint, on_pick)
	for b in h.get_children():
		var on: bool = str(b.get_meta("tab_id")) == current
		b.add_theme_font_override("font", FACE)
		b.custom_minimum_size.y = 34.0 if g.touch else 32.0
		_paint(b, col("go") if on else col("calm"), col("go").lightened(0.25) if on else col("calm_edge"), col("go_ink") if on else col("ink"), 16)
	return h

## The rest of a page to match: soft whites, thin round scroll bars.
static func dress(n: Node):
	if not n.has_meta("done"):
		if n is Label:
			n.set_meta("done", true)
			var c: Color = n.get_theme_color("font_color")
			if c.s < 0.35:
				n.add_theme_color_override("font_color", col("ink") if c.get_luminance() > 0.72 else col("dim"))
		elif n is ScrollContainer:
			n.set_meta("done", true)
			var bar: VScrollBar = n.get_v_scroll_bar()
			for k in ["scroll", "grabber", "grabber_highlight", "grabber_pressed"]:
				var s: StyleBoxFlat = box(Color(1, 1, 1, 0.05) if k == "scroll" else col("edge"), Color(0, 0, 0, 0), 0, 3).duplicate()
				s.set_content_margin_all(2.5)
				bar.add_theme_stylebox_override(k, s)
	for q in n.get_children():
		dress(q)

## A soft light, kept inside a box.
static func light(ci: CanvasItem, r: Rect2, at: Vector2, size: Vector2, tint: Color, glow: Texture2D):
	var q := Rect2(at - size * 0.5, size)
	var c := q.intersection(r)
	if c.has_area():
		var u := Vector2(glow.get_size())
		ci.draw_texture_rect_region(glow, c, Rect2((c.position - q.position) / q.size * u, c.size / q.size * u), tint)

## The table: dark, a few stars deep in it, warm where the lamp falls.
static func bed(ci: CanvasItem, r: Rect2, fill: Color, line: Color, lamp: Color, glow: Texture2D):
	plate(ci, r, fill, Color("#3a4358"), 2, 18)
	var q := r.grow(-3)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in range(90):
		ci.draw_circle(q.position + q.size * Vector2(rng.randf_range(0.02, 0.98), rng.randf_range(0.02, 0.98)), rng.randf_range(0.4, 0.9), Color(0.85, 0.9, 1.0, rng.randf_range(0.10, 0.35)))
	light(ci, q, Vector2(r.get_center().x, r.position.y + r.size.y * 0.42), Vector2(r.size.x * 1.25, r.size.y * 1.5), Color(lamp, 0.34), glow)
	light(ci, q, Vector2(r.position.x + r.size.x * 0.5, r.end.y), Vector2(r.size.x * 0.9, r.size.y * 0.7), Color(lamp, 0.18), glow)
	corners(ci, r.grow(-1), Color("#0b0e16"), 17.0)
	ci.draw_style_box(box(Color(0, 0, 0, 0), Color("#4b5468"), 2, 18), r)
	ci.draw_style_box(box(Color(0, 0, 0, 0), Color(line, 0.6), 1, 13), r.grow(-6))

## A thing that lies on the table: its shadow, its edge, its top. `up` is how
## thick it is.
static func slab(ci: CanvasItem, r: Rect2, top: Color, up := 3.0, round_ := 9, line := Color(0, 0, 0, 0)):
	plate(ci, Rect2(r.position + Vector2(1, up + 2.0), r.size), Color(0, 0, 0, 0.32), Color(0, 0, 0, 0), 0, round_ + 1)
	plate(ci, Rect2(r.position + Vector2(0, up), r.size), top.darkened(0.45), Color(0, 0, 0, 0), 0, round_)
	plate(ci, r, top, line if line.a > 0.0 else top.lightened(0.16), 1, round_)

## A tray let into the table.
static func tray(ci: CanvasItem, r: Rect2, round_ := 9):
	plate(ci, Rect2(r.position, r.size + Vector2(0, 1.2)), Color(1, 1, 1, 0.10), Color(0, 0, 0, 0), 0, round_)
	plate(ci, r, Color(0.02, 0.025, 0.045, 0.62), Color(0, 0, 0, 0.35), 1, round_)

## A round counter seen a little from the front.
static func chip(ci: CanvasItem, p: Vector2, tint: Color, n := 11.0):
	for q in [[Vector2(0.5, 3.6), Color(0, 0, 0, 0.35)], [Vector2(0, 2.4), tint.darkened(0.5)], [Vector2.ZERO, tint]]:
		ci.draw_set_transform(p + q[0], 0.0, Vector2(1.0, 0.62))
		ci.draw_circle(Vector2.ZERO, n, q[1], true, -1.0, true)
	for i in range(8):
		ci.draw_arc(Vector2.ZERO, n - 1.4, i * TAU / 8.0, i * TAU / 8.0 + 0.34, 5, tint.lightened(0.55), 2.2, true)
	ci.draw_arc(Vector2.ZERO, n * 0.58, 0, TAU, 28, tint.darkened(0.25), 1.0, true)
	ci.draw_set_transform(Vector2.ZERO)

## The size, at most px, at which words fit in w.
static func fit(f: Font, text: String, w: float, px: float, least := 7.0) -> float:
	return clampf(40.0 * w / maxf(1.0, f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x), least, px)

## Words that lie on a picture: a soft dark edge keeps them readable.
static func shout(ci: CanvasItem, at: Vector2, text: String, align: int, w: float, px: float, tint: Color, k: float, base := Vector2.ZERO, line := 3):
	ci.draw_set_transform(base + at, 0.0, Vector2.ONE / k)
	var ww := w * k if w > 0.0 else -1.0
	if line > 0:
		ci.draw_string_outline(FACE, Vector2.ZERO, text, align, ww, roundi(px * k), roundi(line * k), Color(col("line"), 0.8 * tint.a))
	ci.draw_string(FACE, Vector2.ZERO, text, align, ww, roundi(px * k), tint)
	ci.draw_set_transform(base)

static func felt(i: int) -> Array:
	return Album.FELTS[i]
