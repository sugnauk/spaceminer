extends RefCounted
## Beltbreaker UI kit: the one place the interface's look is defined.
## Palette tokens, chamfered gunmetal plates, white armour title plates,
## hazard stripes, chips, tab underlines and 12px voxel-style hub icons.
## Use it from any screen (HUD, command windows, exchange shop panels) so the
## whole game reads as one style:
##   const Style = preload("res://src/ui_style.gd")
##   panel.add_theme_stylebox_override("panel", Style.panel(Style.EXCHANGE))
##   var skin: Theme = Style.skin(base_theme, Style.EXCHANGE)  # vendor tint

# ---------------------------------------------------------------- palette
# Corp colours: safety orange, armour white, gunmetal.
const ACCENT := Color("#f39a2b")
const ACCENT_DARK := Color("#a85a10")
const WHITE := Color("#eef2f6")
const PLATE_TOP := Color("#f4f7fa")
const PLATE_BOT := Color("#c9d1da")
const INK := Color("#1a2029")
const GUN := Color("#1c232e")
const GUN_DEEP := Color("#0b0f15")
const STEEL := Color("#3d4859")
const STEEL_LIGHT := Color("#566377")
const TEXT := Color("#e3e8ee")
const DIM := Color("#8d99a8")
# Signal colours carry meaning only: gold is money, cyan is data, red is danger.
const GOLD := Color("#ffc457")
const CYAN := Color("#56d8ff")
const GOOD := Color("#8fe07a")
const BAD := Color("#ff5a3c")
# Vendor tints for shop panels.
const EXCHANGE := Color("#6fb4ff")

# ------------------------------------------------------------ styleboxes

## Chamfered industrial frame drawn into a 9-patch: gunmetal plate, steel
## keyline, cut top-left and bottom-right corners, optional accent corner tab.
static func plate(fill_top: Color, fill_bot: Color, edge: Color, tab: Color = Color(0, 0, 0, 0), cut := 5, margin := 6.0) -> StyleBoxTexture:
	var n := 24
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(n):
		var fill := fill_top.lerp(fill_bot, float(y) / float(n - 1))
		for x in range(n):
			if x + y < cut or (n - 1 - x) + (n - 1 - y) < cut:
				continue
			var on_edge := x == 0 or y == 0 or x == n - 1 or y == n - 1 or x + y == cut or (n - 1 - x) + (n - 1 - y) == cut
			img.set_pixel(x, y, edge if on_edge else fill)
	if tab.a > 0.0:
		for k in range(cut + 1):
			img.set_pixel(k, cut - k, tab)
			if cut - k + 1 < n:
				img.set_pixel(k, cut - k + 1, tab)
		for x in range(cut, cut + 6):
			img.set_pixel(x, 0, tab)
			img.set_pixel(x, 1, tab)
	var st := StyleBoxTexture.new()
	st.texture = ImageTexture.create_from_image(img)
	st.texture_margin_left = 8
	st.texture_margin_right = 8
	st.texture_margin_top = 8
	st.texture_margin_bottom = 8
	st.content_margin_left = margin
	st.content_margin_right = margin
	st.content_margin_top = margin * 0.55
	st.content_margin_bottom = margin * 0.55
	st.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	st.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	return st

## Standard window / HUD panel with an accent corner tab.
static func panel(accent: Color = ACCENT, margin := 8.0) -> StyleBoxTexture:
	return plate(Color(0.08, 0.1, 0.14, 0.97), Color(0.04, 0.055, 0.08, 0.97), STEEL, accent, 6, margin)

## White armour title plate: light gradient, accent bar on the left, slanted
## right end. Pair with INK text.
static func title_plate(accent: Color = ACCENT) -> StyleBoxTexture:
	var w := 40
	var h := 24
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(h):
		var c := PLATE_TOP.lerp(PLATE_BOT, float(y) / float(h - 1))
		# slant: the right edge leans out towards the bottom
		var right := w - 1 - int(float(h - 1 - y) * 0.6)
		for x in range(right + 1):
			img.set_pixel(x, y, accent if x < 3 else c)
	var st := StyleBoxTexture.new()
	st.texture = ImageTexture.create_from_image(img)
	st.texture_margin_left = 4
	st.texture_margin_right = 16
	st.texture_margin_top = 2
	st.texture_margin_bottom = 2
	st.content_margin_left = 12
	st.content_margin_right = 22
	st.content_margin_top = 2
	st.content_margin_bottom = 1
	st.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	st.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	return st

## Flat underline for a sub-tab: accent bar along the bottom when active.
static func tab_line(accent: Color, active: bool, margin := 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(accent.r, accent.g, accent.b, 0.12) if active else Color(0, 0, 0, 0)
	s.border_color = accent if active else Color(0, 0, 0, 0)
	s.border_width_bottom = 3
	s.content_margin_left = margin
	s.content_margin_right = margin
	s.content_margin_top = 3
	s.content_margin_bottom = 4
	return s

## Section header rule: a steel keyline under the heading.
static func section_line() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0, 0, 0, 0)
	s.border_color = Color("#273040")
	s.border_width_bottom = 1
	s.content_margin_top = 6
	s.content_margin_bottom = 2
	return s

## Outlined status chip (BUSY, IDLE, HOSTILE ...).
static func chip(col: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(col.r, col.g, col.b, 0.1)
	s.border_color = col
	s.set_border_width_all(1)
	s.content_margin_left = 5
	s.content_margin_right = 5
	s.content_margin_top = 0
	s.content_margin_bottom = 0
	return s

## Diagonal hazard stripes, tiled. Orange for warnings, red for combat.
static func hazard(col: Color = ACCENT, size := 16) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in range(size):
		for x in range(size):
			img.set_pixel(x, y, col if ((x + y) % size) < size / 2 else INK)
	return ImageTexture.create_from_image(img)

## Rect filled with hazard stripes, e.g. the left edge of an alert card.
static func hazard_rect(col: Color = ACCENT, width := 8.0) -> TextureRect:
	var r := TextureRect.new()
	r.texture = hazard(col)
	r.stretch_mode = TextureRect.STRETCH_TILE
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.custom_minimum_size = Vector2(width, 0)
	r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

## Re-tint a theme's accent for a vendor or faction: panels, hover and
## pressed buttons, and focus all take the new colour. The base is untouched.
static func skin(base: Theme, accent: Color) -> Theme:
	var t: Theme = base.duplicate()
	var p := panel(accent)
	t.set_stylebox("panel", "PanelContainer", p)
	t.set_stylebox("panel", "Panel", p)
	var m := 7.0
	var hover := plate(Color("#343e4d"), Color("#222a35"), accent, accent, 4, m)
	var press := plate(accent.darkened(0.55), accent.darkened(0.75), accent, accent.lightened(0.3), 4, m)
	for k in ["Button", "OptionButton"]:
		t.set_stylebox("hover", k, hover)
		t.set_stylebox("pressed", k, press)
		t.set_stylebox("hover_pressed", k, press)
	return t

# ----------------------------------------------------------------- icons
# 12x12 pixel icons in the voxel palette. W armour white, O accent (tintable),
# G gunmetal, C emissive cyan. One per command hub plus common signals.

const ICONS := {
	"ship": ["............", ".....WW.....", "....WWWW....", "....WCCW....", "...WWWWWW...", "..OWWGGWWO..",
		".OOWWGGWWOO.", ".O.WWWWWW.O.", "...GWWWWG...", "...G.OO.G...", ".....CC.....", "............"],
	"fleet": ["............", "..W.........", ".WWW....W...", ".OWO...WWW..", "..C....OWO..", "........C...",
		"....W.......", "...WWW......", "...OWO..W...", "....C..WWW..", "........C...", "............"],
	"industry": ["............", ".GG.........", ".GG.........", ".GG..O..O...", ".GG.OO.OO...", ".GGOOOOOOO..",
		".GWWWWWWWWW.", ".GWCWWCWWCW.", ".GWWWWWWWWW.", ".GWWGGWWWWW.", ".GGGGGGGGGG.", "............"],
	"research": ["............", "....WWWW....", ".....WW.....", ".....WW.....", ".....WW.....", "....WCCW....",
		"...WCCCCW...", "..WCCCCCCW..", "..WCCOCCCW..", "..WCCCCOCW..", "...WWWWWW...", "............"],
	"factions": ["............", ".G..........", ".GOOOOOO....", ".GOOWWOOOO..", ".GOWWWWOOO..", ".GOOWWOOOO..",
		".GOOOOOOOO..", ".G....OOOO..", ".G..........", ".G..........", "GGG.........", "............"],
	"galaxy": ["............", "....WWWW....", "..WW....WW..", ".W..OOOO..W.", ".W.OCCCCO.W.", "W.OCCWCCCO.W",
		"W.OCCCCCCO.W", ".W.OCCCCO.W.", ".W..OOOO..W.", "..WW....WW..", "....WWWW....", "............"],
	"exchange": ["............", "...OOOOOO...", "..O......O..", "..O......O..", ".WWWWWWWWWW.", ".WGGGGGGGGW.",
		".WGOOGGOOGW.", ".WGOOGGOOGW.", ".WGGGGGGGGW.", ".WWWWWWWWWW.", "..G......G..", "............"],
	"menu": ["............", "............", "..WWWWWWWW..", "..WWWWWWWW..", "............", "..WWWWWWWW..",
		"..WWWWWWWW..", "............", "..OOOOOOOO..", "..OOOOOOOO..", "............", "............"],
	"race": ["............", ".G..........", ".GWWGGWWGG..", ".GWWGGWWGG..", ".GGGWWGGWW..", ".GGGWWGGWW..",
		".GWWGGWWGG..", ".G..........", ".G..........", ".G..........", "GGG.........", "............"],
	"alert": ["............", ".....OO.....", "....OOOO....", "....OGGO....", "...OOGGOO...", "...OOGGOO...",
		"..OOOGGOOO..", "..OOOOOOOO..", ".OOOOGGOOOO.", ".OOOOOOOOOO.", "............", "............"],
	"overlay": ["............", ".CCCC..CCCC.", ".C........C.", ".C..OOOO..C.", ".C.O....O.C.", "...O.WW.O...",
		"...O.WW.O...", ".C.O....O.C.", ".C..OOOO..C.", ".C........C.", ".CCCC..CCCC.", "............"],
}

static var _icon_cache := {}

## Icon texture by name, scaled up by an integer factor with crisp pixels.
## tint replaces the accent pixels (faction or vendor colour).
static func icon(name: String, tint: Color = ACCENT, scale := 1) -> Texture2D:
	var key := "%s%s%d" % [name, tint.to_html(), scale]
	if _icon_cache.has(key):
		return _icon_cache[key]
	var rows: Array = ICONS.get(name, ICONS["alert"])
	var pal := {"W": WHITE, "O": tint, "G": Color("#5d6a7e"), "C": CYAN}
	var img := Image.create(12, 12, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(12):
		var row: String = rows[y]
		for x in range(12):
			var ch := row[x]
			if pal.has(ch):
				img.set_pixel(x, y, pal[ch])
	if scale > 1:
		img.resize(12 * scale, 12 * scale, Image.INTERPOLATE_NEAREST)
	var tex := ImageTexture.create_from_image(img)
	_icon_cache[key] = tex
	return tex

## Icon as a pixel-crisp control at an integer scale.
static func icon_rect(name: String, scale := 2, tint: Color = ACCENT) -> TextureRect:
	var r := TextureRect.new()
	r.texture = icon(name, tint)
	r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(12 * scale, 12 * scale)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r
