extends RefCounted
## Interstellar Contractor UI kit: the one place the interface's look is defined.
## "Ice glass": dark blue glass, a thin teal keyline, ice-white for whatever
## is lit or picked, and voxel icons. No orange: Angus ruled it out for menus.
## Use it from any screen (HUD, command windows, exchange shop panels) so the
## whole game reads as one style:
##   const Style = preload("res://src/ui/ui_style.gd")
##   panel.add_theme_stylebox_override("panel", Style.panel(Style.EXCHANGE))
##   var skin: Theme = Style.skin(base_theme, Style.EXCHANGE)  # vendor tint

# ---------------------------------------------------------------- palette
# Ice white lights what is picked, teal draws the lines.
const ACCENT := Color("#dff2fa")
const ACCENT_DARK := Color("#3f8f9c")
const WHITE := Color("#eef2f6")
const INK := Color("#08131c")
const GUN := Color("#10293a")
const GUN_DEEP := Color("#07111b")
const STEEL := Color("#2b5f6d")
const STEEL_LIGHT := Color("#4c8593")
const TEXT := Color("#eaf2f7")
const DIM := Color("#8ea6b4")
# Signal colours carry meaning only: pale gold is money, teal is data and
# headings, yellow is a warning, red is danger.
const GOLD := Color("#f6e3a6")
const CYAN := Color("#7fd9e6")
const GOOD := Color("#7fe3b4")
const BAD := Color("#ff5468")
const WARN := Color("#ffe14d")
# Vendor tints for shop panels.
const EXCHANGE := Color("#6fb4ff")
# The keyline and its glow, and the glass itself.
const NEON := Color("#54b4c4")
const GLASS_TOP := Color(0.043, 0.102, 0.149, 0.93)
const GLASS_BOT := Color(0.027, 0.067, 0.106, 0.95)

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

## Standard window / HUD panel. accent only matters to skin(), which passes
## the vendor colour as the keyline too.
static func panel(_accent: Color = ACCENT, margin := 8.0, keyline: Color = NEON) -> StyleBoxTexture:
	return glass(GLASS_TOP, GLASS_BOT, keyline, Color(0, 0, 0, 0), 13, margin)

## Glass 9-patch: a one-pixel keyline, a soft glow outside it and a teal
## sheen inside the rim. The glow sits outside the content (expand margins
## match its width). A solid bracket colour adds short corner ticks.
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
				var a := keyline.a * 0.2 * pow(1.0 - float(d) / float(glow + 1), 2.0)
				img.set_pixel(x, y, Color(keyline.r, keyline.g, keyline.b, a))
			elif d == 0:
				img.set_pixel(x, y, Color(keyline.r, keyline.g, keyline.b, keyline.a * 0.72))
			else:
				var f := fill_top.lerp(fill_bot, float(y - lo) / float(hi - lo))
				var rim := pow(clampf(1.0 - float(-d) / 14.0, 0.0, 1.0), 2.0) * 0.16 * keyline.a
				f = f.lerp(Color(keyline.r, keyline.g, keyline.b, f.a), rim)
				img.set_pixel(x, y, f)
	if bracket.a > 0.0:
		for k in range(bracket_len):
			for t in range(1):
				for c in [[lo + k, lo + t], [lo + t, lo + k], [hi - k, hi - t], [hi - t, hi - k]]:
					img.set_pixel(c[0], c[1], bracket.lightened(0.15))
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

## Button face: glass with a thin keyline, lit ice white when pressed or on.
static func button(state: String, accent: Color = ACCENT, margin := 7.0) -> StyleBox:
	match state:
		"hover":
			return glass(Color(0.12, 0.28, 0.37, 0.85), Color(0.09, 0.22, 0.3, 0.88), accent, Color(0, 0, 0, 0), 0, margin, 3)
		"pressed":
			return glass(accent.lightened(0.25), accent, accent.lightened(0.5), Color(0, 0, 0, 0), 0, margin, 5)
		"disabled":
			return glass(Color(0.05, 0.1, 0.14, 0.5), Color(0.04, 0.08, 0.12, 0.5), Color(0.25, 0.42, 0.48, 0.45), Color(0, 0, 0, 0), 0, margin, 1)
		_:
			return glass(Color(0.07, 0.17, 0.24, 0.78), Color(0.055, 0.14, 0.2, 0.82), Color(NEON.r, NEON.g, NEON.b, 0.62), Color(0, 0, 0, 0), 0, margin, 1)

## A window title: big white italics beside a slim accent bar.
static func title_plate(accent: Color = ACCENT) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0, 0, 0, 0)
	s.border_color = accent
	s.border_width_left = 3
	s.content_margin_left = 12
	s.content_margin_right = 12
	return s

## Face of a tab: a glass key, filled when active (pair with INK text).
static func tab_line(accent: Color, active: bool, margin := 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = accent if active else Color(0.063, 0.161, 0.227, 0.6)
	s.border_color = accent.lightened(0.5) if active else Color(NEON, 0.45)
	s.set_border_width_all(1)
	if active:
		s.shadow_color = Color(accent, 0.28)
		s.shadow_size = 5
	s.content_margin_left = margin + 3
	s.content_margin_right = margin + 3
	s.content_margin_top = 3
	s.content_margin_bottom = 3
	return s

## Orange has no place in the menus: warm orange text becomes pale gold, red
## orange the danger red. ui.gd runs every label and toast through this.
static func cool(c: Color) -> Color:
	if c.h <= 0.02 or c.h >= 0.128 or c.s < 0.45 or c.v < 0.55:
		return c
	return Color(BAD, c.a) if c.h < 0.05 else Color(GOLD, c.a)

## Text colour that reads on a surface filled with bg.
static func ink_on(bg: Color) -> Color:
	return INK if bg.get_luminance() > 0.35 else Color.WHITE

## Section header rule: a steel keyline under the heading.
static func section_line() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0, 0, 0, 0)
	s.border_color = Color(NEON, 0.35)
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

## Diagonal hazard stripes, tiled. Yellow for warnings, red for combat.
static func hazard(col: Color = WARN, size := 32) -> ImageTexture:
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
static func hazard_rect(col: Color = WARN, width := 8.0) -> TextureRect:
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
# Little voxel objects modelled and rendered by art/voxel/pipeline/icons.py:
# a sheet of colour cells, then as many cells saying how much of the tint
# each pixel takes. icons.json names them in cell order.

const ICON_SHEET := "res://assets/ui/icons.png"      # imported as an Image, so it reads without a GPU
const ICON_LIST := "res://assets/ui/icons.json"
const ICON_SS := 2          # texture pixels per interface point

static var _icon_cache := {}
static var _sheet: Image
static var _sheet_info := {}

static func _icon_info() -> Dictionary:
	if _sheet_info.is_empty():
		_sheet_info = JSON.parse_string(FileAccess.get_file_as_string(ICON_LIST))
		_sheet = load(ICON_SHEET)
	return _sheet_info

static func has_icon(name: String) -> bool:
	return (_icon_info().names as Array).has(name)

## Icon texture by name at 12 * scale points, its accent parts in tint
## (faction or vendor colour). Unknown names draw the alert triangle.
static func icon(name: String, tint: Color = ACCENT, scale := 1) -> Texture2D:
	var key := "%s%s%d" % [name, tint.to_html(), scale]
	if _icon_cache.has(key):
		return _icon_cache[key]
	var d := _icon_info()
	var i := maxi((d.names as Array).find(name if has_icon(name) else "alert"), 0)
	var cell := int(d.cell)
	var at := Vector2i(i % int(d.cols), i / int(d.cols)) * cell
	var pts := 12 * maxi(1, scale)
	var px := mini(pts * ICON_SS, cell)
	var img := _sheet.get_region(Rect2i(at, Vector2i(cell, cell)))
	var mask := _sheet.get_region(Rect2i(at + Vector2i(0, int(d.rows) * cell), Vector2i(cell, cell)))
	img.resize(px, px, Image.INTERPOLATE_LANCZOS)
	mask.resize(px, px, Image.INTERPOLATE_LANCZOS)
	var a := img.get_data()
	var m := mask.get_data()
	var rgb := [tint.r, tint.g, tint.b]
	for k in range(0, a.size(), 4):
		var share := m[k]
		if share == 0 or a[k + 3] == 0:
			continue
		for c in range(3):
			a[k + c] = mini(255, a[k + c] + int(share * rgb[c]))
	var tex := ImageTexture.create_from_image(Image.create_from_data(px, px, false, Image.FORMAT_RGBA8, a))
	tex.set_size_override(Vector2i(pts, pts))
	_icon_cache[key] = tex
	return tex

static var _guns := {}

## A gun as it is: its picture, or with attachments on it (gun_mods.gd) the
## model itself.
static func gun_view(g, gd: Dictionary) -> Texture2D:
	var key := str(gd.get("key", "pistol"))
	var tag := preload("res://src/onfoot/gun_mods.gd").tag(gd)
	if tag != "" and g.get("vworld") != null and g.vworld != null:
		var t: Texture2D = g.vworld.thumb("vx_gun_" + key + tag, Vector2i(212, 80), 0.0, Color(0, 0, 0, 1), 0.35, 1.0)
		if t != null:
			return t
	return gun_pic(key)

## Picture of a gun by key (guns.png, art/voxel/pipeline/gun_pics.py), null
## for one that has none.
static func gun_pic(key: String) -> Texture2D:
	if _guns.is_empty():
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/ui/guns.json"))
		var sheet: Texture2D = load("res://assets/ui/guns.png")
		for i in range(d.names.size()):
			var t := AtlasTexture.new()
			t.atlas = sheet
			t.region = Rect2(i % int(d.cols) * d.w, i / int(d.cols) * d.h, d.w, d.h)
			_guns[d.names[i]] = t
	return _guns.get(key)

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
