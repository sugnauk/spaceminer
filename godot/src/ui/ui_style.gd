extends RefCounted
## Galaxy at Large UI kit: the one place the interface's look is defined.
## Palette tokens, chamfered gunmetal plates, white armour title plates,
## hazard stripes, chips, tab underlines and 12px voxel-style hub icons.
## Use it from any screen (HUD, command windows, exchange shop panels) so the
## whole game reads as one style:
##   const Style = preload("res://src/ui/ui_style.gd")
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
# Neon: holographic keyline and glow.
const NEON := Color("#3ee8ff")
const GLASS_TOP := Color(0.06, 0.1, 0.15, 0.86)
const GLASS_BOT := Color(0.02, 0.035, 0.06, 0.93)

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

## Standard window / HUD panel: holographic glass with a glowing keyline and
## accent corner brackets (top-left and bottom-right), white tick marks on the
## other corners and faint scanlines.
static func panel(accent: Color = ACCENT, margin := 8.0, keyline: Color = NEON) -> StyleBoxTexture:
	return glass(GLASS_TOP, GLASS_BOT, keyline, accent, 13, margin)

## Neon glass 9-patch. The texture carries its own soft outer glow, so the
## glow sits outside the content (expand margins match the glow width).
static func glass(fill_top: Color, fill_bot: Color, keyline: Color, bracket: Color, bracket_len := 13, margin := 8.0, glow := 4) -> StyleBoxTexture:
	var n := 48
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var lo := glow
	var hi := n - 1 - glow
	for y in range(n):
		for x in range(n):
			# distance outside the keyline rectangle
			var dx := maxi(lo - x, x - hi)
			var dy := maxi(lo - y, y - hi)
			var d := maxi(dx, dy)
			if d > 0:
				var a := keyline.a * 0.32 * pow(1.0 - float(d) / float(glow + 1), 2.0)
				img.set_pixel(x, y, Color(keyline.r, keyline.g, keyline.b, a))
			elif d == 0:
				img.set_pixel(x, y, Color(keyline.r, keyline.g, keyline.b, 0.75))
			else:
				var f := fill_top.lerp(fill_bot, float(y - lo) / float(hi - lo))
				# inner rim glow and scanlines
				var rim := clampf(1.0 - float(-d) / 6.0, 0.0, 1.0) * 0.18
				f = f.lerp(Color(keyline.r, keyline.g, keyline.b, f.a), rim)
				if y % 3 == 0:
					f = f.lightened(0.03)
				img.set_pixel(x, y, f)
	if bracket.a > 0.0:
		# glowing L brackets: 2px thick, drawn over the keyline
		for k in range(bracket_len):
			for t in range(2):
				for c in [[lo + k, lo + t], [lo + t, lo + k], [hi - k, hi - t], [hi - t, hi - k]]:
					img.set_pixel(c[0], c[1], bracket.lightened(0.15))
		# bracket halo
		for k in range(-1, bracket_len + 1):
			for c in [[lo + k, lo - 1], [lo - 1, lo + k], [hi - k, hi + 1], [hi + 1, hi - k]]:
				if c[0] >= 0 and c[1] >= 0 and c[0] < n and c[1] < n:
					img.set_pixel(c[0], c[1], Color(bracket.r, bracket.g, bracket.b, 0.55))
		for k in range(4):
			img.set_pixel(hi - k, lo, WHITE)
			img.set_pixel(lo + k, hi, WHITE)
	var st := StyleBoxTexture.new()
	st.texture = ImageTexture.create_from_image(img)
	var tm := glow + bracket_len + 2
	st.texture_margin_left = tm
	st.texture_margin_right = tm
	st.texture_margin_top = tm
	st.texture_margin_bottom = tm
	st.expand_margin_left = glow
	st.expand_margin_right = glow
	st.expand_margin_top = glow
	st.expand_margin_bottom = glow
	st.content_margin_left = margin
	st.content_margin_right = margin
	st.content_margin_top = margin * 0.55
	st.content_margin_bottom = margin * 0.55
	return st

## Neon button face: glass with a keyline, or a lit accent fill when active.
static func button(state: String, accent: Color = ACCENT, margin := 7.0) -> StyleBox:
	match state:
		"hover":
			return glass(Color(0.1, 0.17, 0.24, 0.8), Color(0.04, 0.07, 0.11, 0.85), accent, Color(0, 0, 0, 0), 0, margin, 3)
		"pressed":
			return glass(accent.lightened(0.15), accent.darkened(0.2), accent.lightened(0.4), Color(0, 0, 0, 0), 0, margin, 3)
		"disabled":
			return glass(Color(0.05, 0.07, 0.1, 0.6), Color(0.03, 0.04, 0.06, 0.6), Color(0.24, 0.3, 0.36, 0.6), Color(0, 0, 0, 0), 0, margin, 1)
		_:
			return glass(Color(0.08, 0.14, 0.2, 0.72), Color(0.03, 0.06, 0.1, 0.82), Color(NEON.r, NEON.g, NEON.b, 0.55), Color(0, 0, 0, 0), 0, margin, 2)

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
	s.border_color = Color(0.24, 0.91, 1.0, 0.25)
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
static func hazard(col: Color = ACCENT, size := 32) -> ImageTexture:
	# anti-aliased diagonal stripes: each pixel takes its share of the edge
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var half := size / 2.0
	for y in range(size):
		for x in range(size):
			var t := fposmod(x + y + 1.0, float(size))
			var cov := clampf(minf(t, half - t) + 0.5, 0.0, 1.0) if t < half + 0.5 else clampf(t - (size - 0.5), 0.0, 1.0)
			img.set_pixel(x, y, INK.lerp(col, cov))
	return ImageTexture.create_from_image(img)

## Rect filled with hazard stripes, e.g. the left edge of an alert card.
static func hazard_rect(col: Color = ACCENT, width := 8.0) -> TextureRect:
	var r := TextureRect.new()
	r.texture = hazard(col)
	r.stretch_mode = TextureRect.STRETCH_TILE
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.custom_minimum_size = Vector2(width, 0)
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	r.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

## Re-tint a theme's accent for a vendor or faction: panels, hover and
## pressed buttons, and focus all take the new colour. The base is untouched.
static func skin(base: Theme, accent: Color) -> Theme:
	var t: Theme = base.duplicate()
	var p := panel(accent, 8.0, accent)
	t.set_stylebox("panel", "PanelContainer", p)
	t.set_stylebox("panel", "Panel", p)
	var hover := button("hover", accent)
	var press := button("pressed", accent)
	for k in ["Button", "OptionButton"]:
		t.set_stylebox("hover", k, hover)
		t.set_stylebox("pressed", k, press)
		t.set_stylebox("hover_pressed", k, press)
		t.set_color("font_pressed_color", k, INK)
		t.set_color("font_hover_pressed_color", k, INK)
	return t

# ----------------------------------------------------------------- icons
# 12x12 icon designs in the voxel palette, built up into voxel objects by icon(). W armour white, O accent (tintable),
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
	"records": ["............", ".WWWW..WWWW.", "WOOOOWWOOOOW", "WOWWOWWOWWOW", "WOOOOWWOOOOW", "WOWWOWWOWWOW",
		"WOOOOWWOOOOW", "WOWWOWWOWWOW", "WOOOOWWOOOOW", "WWWWWCCWWWWW", ".....CC.....", "............"],
	"menu": ["............", "............", "..WWWWWWWW..", "..WWWWWWWW..", "............", "..WWWWWWWW..",
		"..WWWWWWWW..", "............", "..OOOOOOOO..", "..OOOOOOOO..", "............", "............"],
	"race": ["............", ".G..........", ".GWWGGWWGG..", ".GWWGGWWGG..", ".GGGWWGGWW..", ".GGGWWGGWW..",
		".GWWGGWWGG..", ".G..........", ".G..........", ".G..........", "GGG.........", "............"],
	"jobs": ["............", "..GGGGGGGG..", "..GWWWWWWG..", "..GWOOOOWG..", "..GWWWWWWG..", "..GWCCCWWG..",
		"..GWWWWWWG..", "..GWCCCCWG..", "..GWWWWWWG..", "..GWCCWWWG..", "..GGGOOGGG..", "............"],
	"alert": ["............", ".....OO.....", "....OOOO....", "....OGGO....", "...OOGGOO...", "...OOGGOO...",
		"..OOOGGOOO..", "..OOOOOOOO..", ".OOOOGGOOOO.", ".OOOOOOOOOO.", "............", "............"],
	"overlay": ["............", ".CCCC..CCCC.", ".C........C.", ".C..OOOO..C.", ".C.O....O.C.", "...O.WW.O...",
		"...O.WW.O...", ".C.O....O.C.", ".C..OOOO..C.", ".C........C.", ".CCCC..CCCC.", "............"],
	# v0.28 Wristlink apps and contract types (src/ui/routes.gd)
	"home": ["............", ".....OO.....", "....OWWO....", "...OWWWWO...", "..OWWWWWWO..", ".OWWWWWWWWO.",
		"..WWGGWWWW..", "..WWGGWCCW..", "..WWGGWCCW..", "..WWGGWWWW..", "..GGGGGGGG..", "............"],
	"map": ["............", "....OOOO....", "...OOWWOO...", "..OOWCCWOO..", "..OOWCCWOO..", "..OOOWWOOO..",
		"...OOOOOO...", "....OOOO....", ".....OO.....", "..G..OO..G..", "...GGGGGG...", "............"],
	"inventory": ["............", "..GGGGGGGG..", ".GWWWWWWWWG.", ".GWWWWWWWWG.", ".GGGGOOGGGG.", ".GWWWOOWWWG.",
		".GWWWWWWWWG.", ".GWCCWWCCWG.", ".GWWWWWWWWG.", ".GWWWWWWWWG.", ".GGGGGGGGGG.", "............"],
	"corp": ["............", ".......O....", ".......OO...", ".......G....", ".G.....G....", ".GG..G.G....",
		".GGGGGGGGGG.", ".GWWWWWWWWG.", ".GWCWWCWWCG.", ".GWWWWWWWWG.", ".GGGGGGGGGG.", "............"],
	"craft": ["............", "...GGGGG....", "...GWWWG....", "...GGGGG....", ".....G......", ".....G......",
		"..OOOOOOOO..", ".OOWWWWWWOO.", "...WWWWWW...", "....WCCW....", "..GGGGGGGG..", "............"],
	"combat": ["............", ".....OO.....", "....OOOO....", "...O.OO.O...", "..O..OO..O..", ".OOOOWWOOOO.",
		".OOOOWWOOOO.", "..O..OO..O..", "...O.OO.O...", "....OOOO....", ".....OO.....", "............"],
	"onfoot": ["............", ".....WW.....", ".....WW.....", "....OOOO....", "...OOWWOO...", "...O.WW.O...",
		".....WW.....", "....GGGG....", "....G..G....", "....G..G....", "...GG..GG...", "............"],
	"salvage": ["............", "........GG..", ".......G..G.", "......GG..G.", ".....GOOGG..", "....GOO.....",
		"...GOO......", "..GOO.......", ".GOO........", ".GO.........", "..G.........", "............"],
	"backroom": ["............", "............", "..GGGGGGGG..", ".GOOOOOOOOG.", ".GOCCOOCCOG.", ".GOCCOOCCOG.",
		".GOOOWWOOOG.", "..GOOWWOOG..", "...GGGGGG...", "............", "............", "............"],
	"rescue": ["............", "....OOOO....", "....OWWO....", "....OWWO....", ".OOOOWWOOOO.", ".OWWWWWWWWO.",
		".OWWWWWWWWO.", ".OOOOWWOOOO.", "....OWWO....", "....OWWO....", "....OOOO....", "............"],
	## v0.86 item icons for the slot grids (slot_grid.gd)
	"gun": ["............", "............", ".GOOOOOOOOW.", ".OOOOOOOOOO.", ".OOOOGGG....", ".OOO.G.G....",
		".OOO..G.....", ".OOO........", ".OOO........", "..GG........", "............", "............"],
	"armour": ["............", "..OO....OO..", ".OOOO..OOOO.", ".OOOOWWOOOO.", ".OOOOOOOOOO.", "..OOOCCOOO..",
		"..OOOCCOOO..", "..OOOOOOOO..", "..OOOOOOOO..", "..GGGGGGGG..", "............", "............"],
	"helmet": ["............", "....OOOO....", "..OOOOOOOO..", ".OOOOOOOOOO.", ".OOCCCCCCOO.", ".OOCCWCCCOO.",
		".OOCCCCCCOO.", ".OOOOOOOOOO.", "..OO....OO..", "..GG....GG..", "............", "............"],
	"legs": ["............", "..GGGGGGGG..", "..OOOOOOOO..", "..OOOOOOOO..", "..OOO..OOO..", "..OOO..OOO..",
		"..OOO..OOO..", "..OWO..OWO..", "..OOO..OOO..", ".OOOO..OOOO.", ".GGGG..GGGG.", "............"],
	"backpack": ["............", "....GGGG....", "...G....G...", "..OOOOOOOO..", "..OOOOOOOO..", "..OWWWWWWO..",
		"..OOOOOOOO..", "..OOOCCOOO..", "..OOOCCOOO..", "..OOOOOOOO..", "...G....G...", "............"],
	"food": ["............", "............", "...GGGGGG...", "..OOOOOOOO..", "..OWWWWWWO..", "..OWOOOOWO..",
		"..OWOOOOWO..", "..OWWWWWWO..", "..OOOOOOOO..", "...GGGGGG...", "............", "............"],
	"medpen": ["............", ".....GG.....", "....WWWW....", "....WOOW....", "....WOOW....", "....WOOW....",
		"....WOOW....", "....WWWW....", ".....GG.....", ".....GG.....", "......G.....", "............"],
	"grenade": ["............", ".....GGG....", "....G..GG...", "...OOOO.....", "..OOOOOO....", "..OWOOOOO...",
		"..OOOOOOO...", "..OOOOOOO...", "...OOOOO....", "....OOO.....", "............", "............"],
	"mag": ["............", "....WWWW....", "....GGGG....", "....OOOO....", "....OWOO....", "....OWOO....",
		"....OWOOO...", ".....OWOO...", ".....OWOO...", "......OOO...", "......GGG...", "............"],
	"crate": ["............", ".GGGGGGGGGG.", ".GOOOOOOOOG.", ".GOWOOOOWOG.", ".GOOWOOWOOG.", ".GOOOWWOOOG.",
		".GOOOWWOOOG.", ".GOOWOOWOOG.", ".GOWOOOOWOG.", ".GOOOOOOOOG.", ".GGGGGGGGGG.", "............"],
	"gem": ["............", "............", "...OOOOOO...", "..OWWOOOOO..", ".OWOOOOOOOO.", ".OOOOOOOOOO.",
		"..OOOOOOOO..", "...OOOOOO...", "....OOOO....", ".....OO.....", "............", "............"],
	"ore": ["............", "............", "....GGG.....", "..GGOOGG....", ".GOOOOOOGG..", ".GOWOOOOOG..",
		".GOOOOCOOOG.", "..GOOOOOOOG.", "..GGOOOOGG..", "....GGGG....", "............", "............"],
	"module": ["............", "...G.G.G.G..", "..GGGGGGGGG.", ".GOOOOOOOOG.", "..OCCCCCCO..", ".GOCWWWWCOG.",
		"..OCCCCCCO..", ".GOOOOOOOOG.", "..GGGGGGGGG.", "...G.G.G.G..", "............", "............"],
	"coin": ["............", "....OOOO....", "..OOWWWWOO..", "..OWOOOOOO..", ".OWOOOOOOOO.", ".OWOOOOOOOO.",
		".OOOOOOOOOO.", ".OOOOOOOOGO.", "..OOOOOOGO..", "..OOGGGGOO..", "....OOOO....", "............"],
	## v0.218 commodity and page icons (page_kit.gd cards)
	## v0.250 what hunting gives (loadout.gd LOOT)
	"hide": ["............", ".OO......OO.", ".OOO.OO.OOO.", "..OOOOOOOO..", "...OWWWWO...", "..OOWWWWOO..", "..OOWWWWOO..", "...OWWWWO...", "..OOOOOOOO..", ".OOO.OO.OOO.", ".OO..OO..OO.", "............"],
	"horn": ["............", ".........OO.", "........OOO.", ".......OWO..", "......OWOO..", ".....OWOO...", "...OOWOO....", "..OWWOO.....", ".GOWOO......", ".GGOO.......", "..GG........", "............"],
	"meat": ["............", "....OOOO....", "...OOOOOOO..", "..OOWWOOOO..", "..OWOOOOOO..", "..OOOOOOOO..", "..OOOOOOO...", "...OOOOO....", "...WWO......", "..WW........", ".WWW........", "..W........."],
	"drop": ["............", ".....O......", ".....OO.....", "....OOO.....", "....OOOO....", "...OWOOO....", "...OWOOOO...", "..OOWOOOO...", "..OOOOOOO...", "...OOOOO....", "....OOO.....", "............"],
	"cloud": ["............", "............", "....OOO.....", "...OWWOOO...", "..OOWOOOOO..", ".OOOOOOOOOO.", ".OOOOOOOOOO.", "..GGGGGGGG..", "............", "...G.G.G....", "..G.G.G.....", "............"],
	"leaf": ["............", "........OOO.", "......OOOOO.", "....OOOWOO..", "...OOOWOOO..", "..OOOWOOOO..", "..OOWOOOO...", "..OWOOOO....", "...GOOO.....", "..G.........", ".G..........", "............"],
	"canister": ["............", "....GGGG....", ".....GG.....", "...GGGGGG...", "...OOOOOO...", "...OWOOOO...", "...OWCCOO...", "...OWCCOO...", "...OWOOOO...", "...OOOOOO...", "...GGGGGG...", "............"],
	"ingot": ["............", "............", "....OOOOO...", "...OWWWOO...", "...OOOOOO...", "............", ".OOOO.OOOOO.", ".OWWO.OWWWO.", "OOOOO.OOOOOO", "GGGGG.GGGGGG", "............", "............"],
	"gear": ["............", ".....OO.....", "..O.OOOO.O..", "..OOOOOOOO..", "...OOGGOO...", ".OOOG..GOOO.", ".OOOG..GOOO.", "...OOGGOO...", "..OOOOOOOO..", "..O.OOOO.O..", ".....OO.....", "............"],
	"cloth": ["............", "..OOOOOOO...", ".OWWWWWWOO..", ".OOOOOOOOG..", ".OOOOOOOOG..", ".OWOOWOOWG..", ".OOOOOOOOG..", ".OOWOOWOOG..", ".OOOOOOOOG..", ".OOOOOOOOG..", "..GGGGGGG...", "............"],
	"chip": ["............", "...G.G.G.G..", "..OOOOOOOO..", ".GOCCCCCCOG.", "..OCWWWWCO..", ".GOCWOOWCOG.", "..OCWOOWCO..", ".GOCWWWWCOG.", "..OCCCCCCO..", ".GOOOOOOOOG.", "...G.G.G.G..", "............"],
	"shield": ["............", "..OOOOOOOO..", "..OWWOOOOO..", "..OWOOOOOO..", "..OWOOOOOO..", "..OOOOOOOO..", "..OOOOOOOO..", "...OOOOOO...", "...OOOOOO...", "....OOOO....", ".....OO.....", "............"],
	"people": ["............", "...OO..OO...", "...OO..OO...", "..WWW..WWW..", "..WWWWWWWW..", "..WW.OO.WW..", "....OOOO....", "....OOOO....", "...WWWWWW...", "...WWWWWW...", "...WWWWWW...", "............"],
	"news": ["............", ".WWWWWWWWW..", ".WOOOOOOOW..", ".WWWWWWWWWG.", ".WGGG.OOOWG.", ".WWWW.OOOWG.", ".WGGG.OOOWG.", ".WWWWWWWWWG.", ".WGGGGGGGWG.", ".WWWWWWWWWG.", "..GGGGGGGGG.", "............"],
	"law": ["............", ".....OO.....", "..OOOOOOOO..", ".O...OO...O.", ".O...OO...O.", "WWW..OO..WWW", "WWW..OO..WWW", ".W...OO...W.", ".....OO.....", ".....OO.....", "...GGGGGG...", "............"],
}

## Icons whose shape swells toward the middle (a coin, a gem, a grenade);
## the rest are slabs with raised and sunk parts.
const ROUND := ["coin", "gem", "ore", "grenade", "helmet", "drop", "cloud", "leaf", "medpen", "canister", "food",
	"armour", "shield", "backpack", "galaxy", "gear", "onfoot", "people", "ship", "module", "legs", "cloth"]
const ICON_K := 0.34          # how far one voxel of depth moves on screen, in cells

static var _icon_cache := {}

## Icon texture by name at 12 * scale points. The 12x12 grids in ICONS are
## only the front view: each is built up into a little voxel object and
## drawn from above and to the right (lit fronts, bright tops, dark sides),
## then rasterised as an SVG at the size asked for. Big icons use voxels
## half the size, so they stay fine-grained instead of blocky.
## tint replaces the accent pixels (faction or vendor colour).
static func icon(name: String, tint: Color = ACCENT, scale := 1) -> Texture2D:
	var key := "%s%s%d" % [name, tint.to_html(), scale]
	if _icon_cache.has(key):
		return _icon_cache[key]
	var svg := icon_svg(ICONS.get(name, ICONS["alert"]), tint, 12 * maxi(1, scale), ROUND.has(name))
	var tex: Texture2D = DPITexture.create_from_string(svg)
	if tex == null or tex.get_width() <= 0:
		tex = _fallback_icon(tint, scale)
	_icon_cache[key] = tex
	return tex

## A 12x12 design at twice the resolution with its diagonals smoothed
## (Scale2x: a corner takes its neighbours' colour where the two agree).
static func _finer(rows: Array) -> Array:
	var n := rows.size()
	var at := func(x: int, y: int) -> String:
		return "." if x < 0 or y < 0 or x >= n or y >= n else String(rows[y])[x]
	var out := []
	for y in range(n):
		var r0 := ""
		var r1 := ""
		for x in range(n):
			var p: String = at.call(x, y)
			var u: String = at.call(x, y - 1)
			var d: String = at.call(x, y + 1)
			var l: String = at.call(x - 1, y)
			var r: String = at.call(x + 1, y)
			var free := u != d and l != r
			r0 += l if free and l == u else p
			r0 += r if free and u == r else p
			r1 += l if free and l == d else p
			r1 += r if free and d == r else p
		out.append(r0)
		out.append(r1)
	return out

## Depth of each voxel column of an icon, in cells of the 12-cell design.
static func _icon_depths(rows: Array, swell: bool) -> PackedFloat32Array:
	var n := rows.size()
	var cell := 12.0 / n
	var edge := PackedInt32Array()     # steps in from the outline
	edge.resize(n * n)
	for y in range(n):
		for x in range(n):
			edge[y * n + x] = 0 if String(rows[y])[x] == "." else 99
	for step in range(1, n):
		var changed := false
		for y in range(n):
			for x in range(n):
				if edge[y * n + x] != 99:
					continue
				for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var q := Vector2i(x, y) + d
					if q.x < 0 or q.y < 0 or q.x >= n or q.y >= n or edge[q.y * n + q.x] == step - 1:
						edge[y * n + x] = step
						changed = true
						break
		if not changed:
			break
	var out := PackedFloat32Array()
	out.resize(n * n)
	var lift := {"G": 1.4, "O": 2.0, "C": 1.6, "W": 2.5}
	for i in range(n * n):
		var ch := String(rows[i / n])[i % n]
		if lift.has(ch):
			var d: float = lift[ch]
			if swell:
				d = 0.7 + minf(edge[i] * cell, 4.0) * 0.65 + (0.3 if ch == "W" else (-0.35 if ch == "C" else 0.0))
			out[i] = roundf(d / cell) * cell      # whole voxels
	return out

## The SVG drawing of an icon grid as a voxel object, px points square.
static func icon_svg(design: Array, tint: Color, px: int, swell := false) -> String:
	var rows := _finer(design) if px >= 36 else design
	var n := rows.size()
	var cell := 12.0 / n
	var pal := {"G": Color("#6b788d"), "O": tint, "C": CYAN, "W": WHITE}
	var depth := _icon_depths(rows, swell)
	var deep := 0.0
	for d in depth:
		deep = maxf(deep, d)
	# shallow columns first: a deeper one stands in front of its neighbours
	var order := range(n * n).filter(func(i): return depth[i] > 0.0)
	order.sort_custom(func(a, b): return depth[a] < depth[b] if depth[a] != depth[b] else a < b)
	var view := 12.0 + deep * ICON_K - 0.6
	var out := PackedStringArray()
	out.append('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="%.2f 0.3 %.2f %.2f">' % [px, px, 0.3 - deep * ICON_K, view, view])
	var shadow := PackedStringArray()
	for i in order:
		var s: float = depth[i] * ICON_K
		shadow.append("M%.2f %.2fh%.2fv%.2fh-%.2fz" % [(i % n) * cell - s + 0.15, (i / n) * cell + s + 0.45, cell, cell, cell])
	out.append('<path fill="#000" fill-opacity="0.35" d="%s"/>' % "".join(shadow))
	# a hair of stroke in the same colour closes the seams between faces.
	# Paths are written straight out: a big icon has some 500 faces
	var top := '<path d="M%.2f %.2fh%.2fl%.2f %.2fh-%.2fz" fill="#%s" stroke="#%s" stroke-width=".05"/>'
	var flank := '<path d="M%.2f %.2fv%.2fl%.2f %.2fv-%.2fz" fill="#%s" stroke="#%s" stroke-width=".05"/>'
	var front := '<path d="M%.2f %.2fh%.2fv%.2fh-%.2fz" fill="#%s" stroke="#%s" stroke-width=".05"/>'
	var lit := {}
	var dark := {}
	for ch in pal:
		lit[ch] = (pal[ch] as Color).lightened(0.45).to_html(false)
		dark[ch] = (pal[ch] as Color).darkened(0.5).to_html(false)
	for i in order:
		var x := int(i) % n
		var y := int(i) / n
		var d: float = depth[i]
		var ch := String(rows[y])[x]
		var c: Color = pal[ch]
		var ox := x * cell
		var oy := y * cell
		var f := d * ICON_K
		var up: float = depth[i - n] * ICON_K if y > 0 else 0.0
		var rt: float = depth[i + 1] * ICON_K if x < n - 1 else 0.0
		if up < f:
			out.append(top % [ox - up, oy + up, cell, up - f, f - up, cell, lit[ch], lit[ch]])
		if rt < f:
			out.append(flank % [ox + cell - rt, oy + rt, cell, rt - f, f - rt, cell, dark[ch], dark[ch]])
		# fronts: lit from the top left, each voxel a touch off its neighbour
		var k := 0.1 - 0.26 * (x + y) * cell / 22.0 + (0.035 if (x + y) % 2 == 0 else -0.035)
		var hex := (c.lightened(k) if k > 0.0 else c.darkened(-k)).to_html(false)
		out.append(front % [ox - f, oy + f, cell, cell, cell, hex, hex])
	out.append('</svg>')
	return "".join(out)

## Fallback when SVG rasterising is unavailable: a smooth, anti-aliased
## disc in the icon's accent colour with a soft glow.
static func _fallback_icon(tint: Color, scale: int) -> Texture2D:
	var n := 12 * maxi(1, scale) * 2
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var c := n * 0.5
	var r := n * 0.3
	for y in range(n):
		for x in range(n):
			var d := Vector2(x + 0.5 - c, y + 0.5 - c).length()
			var core := clampf(r - d + 0.5, 0.0, 1.0)
			var glow := clampf(1.0 - (d - r) / (n * 0.2), 0.0, 1.0) * 0.35
			var col := tint.lightened(0.2 * (1.0 - d / r)) if core > 0.0 else tint
			img.set_pixel(x, y, Color(col.r, col.g, col.b, maxf(core, glow * glow)))
	img.resize(n / 2, n / 2, Image.INTERPOLATE_LANCZOS)
	return ImageTexture.create_from_image(img)

## Icon as a control at 12 * scale points.
static func icon_rect(name: String, scale := 2, tint: Color = ACCENT) -> TextureRect:
	var r := TextureRect.new()
	r.texture = icon(name, tint, scale)
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(12 * scale, 12 * scale)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r
