extends RefCounted
## How Broadside, the casino and the arcade look: the cards, cloth and chips are
## things on a table, and every panel and button round them is the ice glass of
## the other menus (ui/ui_style.gd, by way of ui/kiosk.gd).

const Kiosk := preload("res://src/ui/kiosk.gd")
const Style := preload("res://src/ui/ui_style.gd")
const Album := preload("res://src/broadside/album.gd")
const FACE: Font = preload("res://assets/fonts/Rajdhani-Bold.ttf")

const COLS := {"page": Style.GUN_DEEP, "go": Style.ACCENT, "go_ink": Style.INK, "ink": Style.TEXT, "dim": Style.DIM, "head": Style.CYAN,
	"line": Color("#0e121d"), "mine": Style.GOOD, "theirs": Style.BAD}
## The classes' colours, on cards: soft ones.
const CLASS := {"S": Color("#7cc7dc"), "M": Color("#86cfa6"), "L": Color("#e6b878"), "XL": Color("#e68f78")}
const ROUND := 0.4                # how round corners are, of the sizes asked for
static var _boxes := {}
static var _panes := {}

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

static func frame(_tint := Style.NEON, margin := 14.0) -> StyleBox:
	return Kiosk.frame(Style.NEON, margin)

static func skin(g, _tint := Style.ACCENT) -> Theme:
	return Kiosk.skin(g, Style.ACCENT)

## A heading: large ones are the title of a page.
static func caps(g, text: String, _col: Color, size := 8) -> Label:
	if size < 16:
		return Kiosk.caps(g, text, col("head"), size)
	var l: Label = g.ui.lbl(text, size, Style.WHITE)
	l.add_theme_font_override("font", g.ui.ui_title)
	return l

static func action_bar(g, text: String, cb: Callable, _tint: Color, key := "", lit := true, disabled := false, tip := "") -> Button:
	return Kiosk.action_bar(g, text, cb, Style.ACCENT, key, lit, disabled, tip)

static func list_row(g, title: String, sub: String, sub_col: Color, _tint: Color, selected: bool, cb: Callable, disabled := false) -> Button:
	return Kiosk.list_row(g, title, sub, sub_col, Style.ACCENT, selected, cb, disabled)

static func tab_strip(g, tabs: Array, current: String, _tint: Color, on_pick: Callable) -> HFlowContainer:
	return Kiosk.tab_strip(g, tabs, current, Style.ACCENT, on_pick)

## The way out of anything you sit down at: the same button, always in the top
## right corner, on the menu key.
static func leave(g, cb: Callable) -> Button:
	var b := action_bar(g, "Leave", cb, Style.ACCENT, Kiosk.key_for(g, "menu"), false)
	b.size_flags_horizontal = Control.SIZE_SHRINK_END
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size.x = 84.0
	if b.has_meta("key_chip"):       # room for the key beside the word
		b.custom_minimum_size.x += b.get_meta("key_chip").get_combined_minimum_size().x + 6.0
	return b

## Puts it there. inset: what a phone's notch covers (notch.gd).
static func corner(b: Button, seen: Vector2, inset: Vector3):
	b.size = b.get_combined_minimum_size()
	b.position = Vector2(seen.x - inset.y - 12.0 - b.size.x, 10.0)

## Somebody's picture in a frame, n high and wide.
static func face(pic: Texture2D, n: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(n, n)
	c.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	c.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	c.draw.connect(func(): put_face(c, pic, Rect2(0, 0, n, n)))
	return c

static func put_face(ci: CanvasItem, pic: Texture2D, r: Rect2, dim := Color.WHITE):
	pane(ci, r, "normal")
	if pic != null:
		var z := pic.get_size()
		ci.draw_texture_rect_region(pic, r.grow(-1.0), Rect2(z * 0.05, z * 0.9), dim)

## A pane of the same glass, drawn. how: "" a panel; a button's "normal", "hover",
## "disabled", or "lit".
static func pane(ci: CanvasItem, r: Rect2, how := ""):
	if not _panes.has(how):
		_panes[how] = Style.panel() if how == "" else Style.button("pressed" if how == "lit" else how)
	ci.draw_style_box(_panes[how], r)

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

## One of the game's 3D icons (ui_style.gd), with its shadow under it.
static func icon(ci: CanvasItem, name: String, r: Rect2, tint: Color, fade := 1.0):
	var tex: Texture2D = Style.icon(name, tint, 6)
	ci.draw_texture_rect(tex, Rect2(r.position + Vector2(0.8, 2.0) * r.size.x / 22.0, r.size), false, Color(0, 0, 0, 0.5 * fade))
	ci.draw_texture_rect(tex, r, false, Color(1, 1, 1, fade))

## A shadow that is soft at its edge: `up` is how far a thing is off the table.
static func shade(ci: CanvasItem, r: Rect2, up := 5.0, round_ := 11):
	for i in range(4):
		var n := up * (0.9 - i * 0.45)
		plate(ci, Rect2(r.position + Vector2(up * 0.25, up), r.size).grow(n), Color(0, 0, 0, 0.13), Color(0, 0, 0, 0), 0, round_ + int(maxf(n, 0.0) * 2.0))

static func felt(i: int) -> Array:
	return Album.FELTS[i]
