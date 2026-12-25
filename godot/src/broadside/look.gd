extends RefCounted
## How Broadside looks: a game on a table in a bar, not a ship's console. Its own
## letters, colours, buttons and frames, with the same calls as the kiosks'
## (ui/kiosk.gd) so its pages read alike. LOOKS holds the colours; `now` is the
## one in use.

const Kiosk := preload("res://src/ui/kiosk.gd")
const Style := preload("res://src/ui/ui_style.gd")
const Album := preload("res://src/broadside/album.gd")
const BIG: Font = preload("res://assets/fonts/LilitaOne.ttf")
static var TEXT: Font = _tight(preload("res://assets/fonts/Baloo2-Bold.ttf"))

const LOOKS := {
	# lamp light, wood, cream paper and enamel
	"bar": {"page": "#f3e3c0", "page_edge": "#7a3f1d", "ink": "#4a2614", "dim": "#8a6242", "gold": "#c0561a", "good": "#2f7d3f", "bad": "#c4302b", "head": "#c8401f",
		"card": "#f7ead0", "card_ink": "#4a2614", "outline": "#3a1c0e", "go": "#f5a623", "go_ink": "#4a2614", "calm": "#fbf2dc", "calm_ink": "#6b3b1f",
		"red": "#e5493a", "blue": "#3f8fd2", "mine": "#5cc26a", "theirs": "#f0603c", "wood": true, "side": "#5b2f18"},
	# a cartoon about space
	"toon": {"page": "#3a2a78", "page_edge": "#120a33", "ink": "#ffffff", "dim": "#c9bdf5", "gold": "#ffd84a", "good": "#7dff9a", "bad": "#ff7a8a", "head": "#ffd84a",
		"card": "#ffffff", "card_ink": "#2a1a5e", "outline": "#160c3d", "go": "#ffcf33", "go_ink": "#3a1d00", "calm": "#6b52cf", "calm_ink": "#ffffff",
		"red": "#ff4f6d", "blue": "#29b6f6", "mine": "#4ade6b", "theirs": "#ff6b3d", "wood": false, "side": "#2a1c62"},
}
## The classes' colours, on cards.
const CLASS := {"S": Color("#36b7d6"), "M": Color("#4fbf6b"), "L": Color("#f2a52b"), "XL": Color("#ee5a3c"), "X": Color("#a666e8")}
static var now := "bar"
static var _boxes := {}

## Baloo stands far apart by itself: its lines closer together.
static func _tight(f: Font) -> Font:
	var v := FontVariation.new()
	v.base_font = f
	v.spacing_top = -3
	v.spacing_bottom = -3
	return v

## The size, at most px, at which words fit in w.
static func fit(f: Font, text: String, w: float, px: float, least := 7.0) -> float:
	return clampf(px * w / maxf(1.0, f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x / 40.0 * px), least, px)

static func col(k: String) -> Color:
	return Color(LOOKS[now][k])

static func wood() -> bool:
	return LOOKS[now].wood

## A rounded plate. `lip` is a darker foot, which makes it a button.
static func box(fill: Color, line: Color, w := 2, r := 8, lip := 0, pad := 0.0) -> StyleBoxFlat:
	var key := "%s%s%d,%d,%d,%f" % [fill.to_html(), line.to_html(), w, r, lip, pad]
	if not _boxes.has(key):
		var s := StyleBoxFlat.new()
		s.bg_color = fill
		s.border_color = line
		s.set_border_width_all(w)
		s.border_width_bottom = w + lip
		s.set_corner_radius_all(r)
		s.corner_detail = 5
		s.set_content_margin_all(pad)
		_boxes[key] = s
	return _boxes[key]

static func plate(ci: CanvasItem, r: Rect2, fill: Color, line: Color, w := 2, round_ := 8, lip := 0):
	ci.draw_style_box(box(fill, line, w, round_, lip), r)

static func frame(_tint: Color, _margin := 12.0) -> StyleBox:
	var s := StyleBoxFlat.new()
	s.bg_color = col("page")
	s.border_color = col("page_edge")
	s.set_border_width_all(5)
	s.set_corner_radius_all(16)
	s.set_content_margin_all(14.0)
	s.shadow_color = Color(0, 0, 0, 0.35)
	s.shadow_size = 6
	s.shadow_offset = Vector2(0, 5)
	return s

static func skin(g, tint: Color) -> Theme:
	return Kiosk.skin(g, tint)

static func caps(g, text: String, _col: Color, size := 8) -> Label:
	var t := text.to_lower()
	var l: Label = g.ui.lbl(t.left(1).to_upper() + t.substr(1), size, col("head"))
	l.add_theme_font_override("font", BIG)
	l.set_meta("done", true)
	if size > 8:
		l.add_theme_font_size_override("font_size", roundi(l.get_theme_font_size("font_size") * 1.25))
	l.add_theme_color_override("font_color", col("head"))
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	return l

static func _paint(b: Button, fill: Color, ink: Color, r := 11, lip := 4, line := Color(0, 0, 0, 0)):
	var edge := line if line.a > 0.0 else col("outline")
	for k in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		var f := fill.lightened(0.18) if k in ["hover", "focus"] else fill
		var s: StyleBoxFlat = box(f, edge, 2, r, lip if k != "pressed" else 1, 0.0).duplicate()
		s.content_margin_left = 10
		s.content_margin_right = 10
		s.content_margin_top = 4 if k != "pressed" else 6
		s.content_margin_bottom = 7 if k != "pressed" else 5
		b.add_theme_stylebox_override(k, s)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, ink)
	b.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	b.set_meta("done", true)

## A big button. `tint` "red" or "blue" (a colour's name) is for the table's own.
static func action_bar(g, text: String, cb: Callable, tint, key := "", lit := true, disabled := false, tip := "") -> Button:
	var b: Button = Kiosk.action_bar(g, text, cb, Color.WHITE, key, lit, disabled, tip)
	b.add_theme_font_override("font", BIG)
	b.add_theme_font_size_override("font_size", roundi(b.get_theme_font_size("font_size") * 1.35))
	if disabled:
		_paint(b, col("calm").lerp(col("page"), 0.6), col("dim"), 11, 2, Color(col("dim"), 0.5))
		b.add_theme_color_override("font_disabled_color", col("dim"))
	elif tint is String:
		_paint(b, col(tint), Color.WHITE)
		b.add_theme_constant_override("outline_size", 5)
		b.add_theme_color_override("font_outline_color", col(tint).darkened(0.55))
	elif lit:
		_paint(b, col("go"), col("go_ink"))
	else:
		_paint(b, col("calm"), col("calm_ink"))
	return b

static func list_row(g, title: String, sub: String, _sub_col: Color, _tint: Color, selected: bool, cb: Callable, disabled := false) -> Button:
	var b: Button = Kiosk.list_row(g, title, sub, Color.WHITE, Color.WHITE, selected, cb, disabled)
	b.add_theme_font_override("font", TEXT)
	b.add_theme_constant_override("line_spacing", 0)
	if disabled:
		_paint(b, Color(col("page").darkened(0.06), 1.0), col("dim"), 9, 0, Color(col("dim"), 0.4))
		b.add_theme_color_override("font_disabled_color", col("dim"))
	elif selected:
		_paint(b, col("go"), col("go_ink"), 9, 3)
	else:
		_paint(b, col("calm"), col("calm_ink"), 9, 3, Color(col("outline"), 0.75))
	return b

static func tab_strip(g, tabs: Array, current: String, tint: Color, on_pick: Callable) -> HFlowContainer:
	var h: HFlowContainer = Kiosk.tab_strip(g, tabs, current, tint, on_pick)
	for b in h.get_children():
		var on: bool = str(b.get_meta("tab_id")) == current
		b.add_theme_font_override("font", BIG)
		b.custom_minimum_size.y = 34.0 if g.touch else 32.0
		_paint(b, col("go") if on else col("calm"), col("go_ink") if on else col("calm_ink"), 10, 3)
	return h

## The words of a page in its letters and colours: what was made for the dark
## screens of the rest of the game becomes ink on this one's paper.
static func dress(n: Node):
	if n is Label and not n.has_meta("done"):
		n.set_meta("done", true)
		var c: Color = n.get_theme_color("font_color")
		n.add_theme_font_override("font", BIG if n.get_theme_font_size("font_size") > 17 and n.get_theme_font("font") != TEXT and int(n.get_meta("fs", 8)) >= 16 else TEXT)
		n.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
		n.add_theme_constant_override("line_spacing", 0)
		n.add_theme_color_override("font_color", _on_page(c))
	if n is ScrollContainer and not n.has_meta("done"):
		n.set_meta("done", true)
		var bar: VScrollBar = n.get_v_scroll_bar()
		bar.add_theme_stylebox_override("scroll", box(Color(col("outline"), 0.12), Color(0, 0, 0, 0), 0, 4, 0, 3.0))
		for k in ["grabber", "grabber_highlight", "grabber_pressed"]:
			bar.add_theme_stylebox_override(k, box(Color(col("outline"), 0.55), Color(0, 0, 0, 0), 0, 4, 0, 3.0))
	for q in n.get_children():
		dress(q)

static func _on_page(c: Color) -> Color:
	if c.is_equal_approx(Style.GOLD):
		return col("gold")
	if c.is_equal_approx(Style.BAD):
		return col("bad")
	if c.s > 0.35:
		return c.darkened(0.45) if wood() else c.lightened(0.2)
	return col("ink") if c.get_luminance() > 0.72 else col("dim")

## Rays from a point, clipped to a box: the light behind things.
static func rays(ci: CanvasItem, r: Rect2, at: Vector2, tint: Color, n := 12, turn := 0.0):
	var around := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
	var far := r.size.length()
	for i in range(n):
		var a := TAU * i / n + turn
		for q in Geometry2D.intersect_polygons(PackedVector2Array([at, at + Vector2.from_angle(a) * far, at + Vector2.from_angle(a + PI / n) * far]), around):
			if q.size() >= 3:
				ci.draw_colored_polygon(q, tint)

## The table itself.
static func bed(ci: CanvasItem, r: Rect2, fill: Color, line: Color, lamp: Color, glow: Texture2D):
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	if wood():
		plate(ci, r, fill.darkened(0.45), fill.darkened(0.7), 3, 16)
		var y := r.position.y + 5.0
		while y < r.end.y - 8.0:                  # planks
			var h := minf(38.0, r.end.y - 5.0 - y)
			var c := fill.lightened(rng.randf_range(-0.02, 0.07))
			ci.draw_rect(Rect2(r.position.x + 5, y, r.size.x - 10, h - 1.5), c)
			ci.draw_rect(Rect2(r.position.x + 5, y, r.size.x - 10, 1.0), Color(1, 1, 1, 0.10))
			for i in range(5):                    # their grain
				var x := rng.randf_range(r.position.x + 10, r.end.x - 160)
				var w := minf(rng.randf_range(60, 240), r.end.x - 12 - x)
				ci.draw_rect(Rect2(x, y + rng.randf_range(5, maxf(6.0, h - 5)), w, 1.0), Color(0, 0, 0, 0.10))
			var joint := rng.randf_range(r.position.x + 60, r.end.x - 60)
			ci.draw_rect(Rect2(joint, y, 1.5, h - 1.5), Color(0, 0, 0, 0.25))
			for s in [-5.0, 6.0]:
				ci.draw_circle(Vector2(joint + s, y + h * 0.5), 1.4, Color(0, 0, 0, 0.35))
			y += h
		ci.draw_texture_rect(glow, Rect2(r.get_center() - Vector2(r.size.x * 0.6, r.size.y * 0.75), Vector2(r.size.x * 1.2, r.size.y * 1.3)), false, Color(lamp, 0.42))
	else:
		plate(ci, r, fill, col("outline"), 4, 16)
		var q := r.grow(-5)
		rays(ci, q, r.get_center(), Color(1, 1, 1, 0.055), 16)
		for i in range(70):
			var p := q.position + q.size * Vector2(rng.randf(), rng.randf())
			ci.draw_circle(p, rng.randf_range(0.6, 1.7), Color(1, 1, 1, rng.randf_range(0.3, 0.9)))
		ci.draw_texture_rect(glow, Rect2(r.get_center() - r.size * 0.6, r.size * 1.2), false, Color(lamp, 0.12))
	ci.draw_style_box(box(Color(0, 0, 0, 0), Color(line, 0.55), 1, 11), r.grow(-8))

## Large words with a dark line round them, as on a toy's box.
static func shout(ci: CanvasItem, at: Vector2, text: String, align: int, w: float, px: float, tint: Color, k: float, base := Vector2.ZERO, line := 5):
	ci.draw_set_transform(base + at, 0.0, Vector2.ONE / k)
	var ww := w * k if w > 0.0 else -1.0
	var dark := Color(col("outline"), tint.a)
	ci.draw_string_outline(BIG, Vector2(0, 1.5 * k), text, align, ww, roundi(px * k), roundi(line * k), dark)
	ci.draw_string_outline(BIG, Vector2.ZERO, text, align, ww, roundi(px * k), roundi(line * k), dark)
	ci.draw_string(BIG, Vector2.ZERO, text, align, ww, roundi(px * k), tint)
	ci.draw_set_transform(base)

static func felt(i: int) -> Array:
	var f: Array = Album.FELTS[i]
	if i == 0:
		return [f[0], 0, "#b0713d", "#ffe0a0", "#ffd890"] if wood() else [f[0], 0, "#4a37b0", "#b9a5ff", "#9ad7ff"]
	return f
