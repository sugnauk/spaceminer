extends RefCounted
## UI kit widgets (v0.28, issue #98): the shared pieces every screen builds
## from, on top of the look defined in ui_style.gd. "Kit for hardware, neon
## for light": panels, kiosks and the Wristlink use the Sheet;
## holograms and the visor use ui_style's glass.
##
##   const Kit = preload("res://src/ui/ui_kit.gd")
##   panel.add_theme_stylebox_override("panel", Kit.sheet(true))     # focused frame
##   box.add_child(Kit.text(g.ui, "heading", "Cargo"))                # type role
##   box.add_child(Kit.prompt_chip(g, "interact", "Board"))            # [E] Board
##   g.ui.modal.add_child(Kit.card(g.ui, "reward", "Level up", ["..."], [["OK", cb]]))
##
## Palette lock: ui_style.gd's tokens are the only colours. PALETTE names
## them; ui.gd's C_* constants are aliases of these (test_ui_kit checks).

const Style := preload("res://src/ui/ui_style.gd")

const PALETTE := {
	"ice": Style.ACCENT, "warn": Style.WARN, "white": Style.WHITE, "gunmetal": Style.GUN, "steel": Style.STEEL,
	"gold": Style.GOLD, "cyan": Style.CYAN, "good": Style.GOOD, "danger": Style.BAD, "exchange": Style.EXCHANGE,
	"text": Style.TEXT, "dim": Style.DIM, "ink": Style.INK, "neon": Style.NEON,
}

## Type roles (proposal section 4): [font, ui.gd size step]. Fonts:
## "title" Exo 2 heavy italic, "caps" tracked Rajdhani Bold caps, "bold"
## Rajdhani Bold, "body" Rajdhani SemiBold.
const ROLES := {
	"display": ["title", 32],    # TERRA, 240.4K CR
	"title": ["title", 16],      # sheet and card titles
	"heading": ["caps", 16],     # section headings
	"label": ["caps", 8],        # tabs, chips, small labels
	"number": ["title", 16],     # big numbers in tiles
	"body": ["body", 8],         # running text
	"strong": ["bold", 8],       # emphasised body text
}

## Card variants (proposal 3.8) and their tint.
const CARDS := {"danger": Style.BAD, "reward": Style.GOLD, "report": Style.CYAN, "choice": Style.ACCENT}

## Minimum touch target (proposal 5.3).
const TOUCH_MIN := 48.0

static var _cache := {}

# ------------------------------------------------------------------ frame

## The Sheet: the big glass pane a page sits on. focused brightens the
## keyline; an optional brand tint colours it (kiosks). Cached per look.
static func sheet(focused := false, tint: Color = Color(0, 0, 0, 0), margin := 10.0) -> StyleBoxTexture:
	var edge: Color = tint if tint.a > 0.0 else (Style.NEON if focused else Style.STEEL)
	var key := "sheet%s%s%d" % [str(focused), edge.to_html(), int(margin)]
	if not _cache.has(key):
		var st := Style.glass(Color(Style.GLASS_TOP, 0.965), Color(Style.GLASS_BOT, 0.975), edge, Color(0, 0, 0, 0), 13, margin)
		st.content_margin_top = margin * 0.7
		st.content_margin_bottom = margin * 0.7
		_cache[key] = st
	return _cache[key]

## Thin divider rail between a sheet's regions (the Wristlink's app rail).
static func rail_line() -> StyleBoxFlat:
	if not _cache.has("rail"):
		var s := StyleBoxFlat.new()
		s.bg_color = Color(0, 0, 0, 0)
		s.content_margin_left = 2
		s.content_margin_right = 6
		s.content_margin_top = 4
		s.content_margin_bottom = 4
		_cache["rail"] = s
	return _cache["rail"]

## App button face on the rail: lit (ice white, pair with INK text) or
## plain glass. state: "normal", "hover", "lit".
static func rail_button(state: String, margin := 8.0) -> StyleBoxFlat:
	var key := "rb%s%d" % [state, int(margin)]
	if _cache.has(key):
		return _cache[key]
	var s := StyleBoxFlat.new()
	s.content_margin_left = margin + 4.0
	s.content_margin_right = margin
	s.content_margin_top = margin * 0.6
	s.content_margin_bottom = margin * 0.6
	s.set_border_width_all(1)
	match state:
		"lit":
			s.bg_color = Color("#eaf6fc")
			s.border_color = Color.WHITE
			s.shadow_color = Color(0.75, 0.92, 1.0, 0.28)
			s.shadow_size = 6
		"hover":
			s.bg_color = Color(0.12, 0.28, 0.37, 0.8)
			s.border_color = Style.ACCENT
		_:
			s.bg_color = Color(0.063, 0.161, 0.227, 0.6)
			s.border_color = Color(Style.NEON, 0.45)
	_cache[key] = s
	return s

# ------------------------------------------------------------------- type

## A label in one of the type roles, coloured from the palette.
static func text(ui, role: String, s: String, col: Color = Style.TEXT) -> Label:
	var r: Array = ROLES.get(role, ROLES["body"])
	var l: Label
	if r[0] == "title":
		l = ui.title_lbl(s, int(r[1]), col)
	else:
		l = ui.lbl(s.to_upper() if r[0] == "caps" else s, int(r[1]), col)
		var f: Font = {"caps": ui.ui_caps, "bold": ui.ui_bold, "body": ui.ui_font}.get(r[0], ui.ui_font)
		if f != null:
			l.add_theme_font_override("font", f)
	l.set_meta("role", role)
	return l

# --------------------------------------------------------- prompt chip

## The one prompt widget: a key chip with the live binding ("[E]" or "[A]")
## and the action's text. Used by the Wristlink footer, the HUD prompt line
## and world prompts alike. action may also be a literal key text like "Esc".
static func prompt_chip(g, action: String, what: String) -> HBoxContainer:
	var ui = g.ui
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 5)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var key: String = g.controls.label(action) if g.controls.by_id.has(action) or action in ["move", "aim"] else action
	var k: Label = ui.lbl(key, 8, Style.WHITE)
	k.add_theme_font_override("font", ui.ui_bold)
	k.add_theme_stylebox_override("normal", key_box())
	k.set_meta("action", action)
	h.add_child(k)
	if what != "":
		h.add_child(ui.lbl(what, 8, Style.DIM))
	return h

static func key_box() -> StyleBoxFlat:
	if not _cache.has("keybox"):
		var s := StyleBoxFlat.new()
		s.bg_color = Color(Style.GUN_DEEP.r, Style.GUN_DEEP.g, Style.GUN_DEEP.b, 0.9)
		s.border_color = Style.WHITE
		s.set_border_width_all(1)
		s.content_margin_left = 5
		s.content_margin_right = 5
		s.content_margin_top = 0
		s.content_margin_bottom = 0
		_cache["keybox"] = s
	return _cache["keybox"]

# ---------------------------------------------------------- notification

## Notification card face: dark glass with a colour-coded left edge.
static func notice_box(tint: Color) -> StyleBoxFlat:
	tint = Style.cool(tint)
	var k := "note" + tint.to_html()
	if not _cache.has(k):
		var st := StyleBoxFlat.new()
		st.bg_color = Color(0.03, 0.075, 0.115, 0.86)
		st.border_color = tint
		st.border_width_left = 3
		st.content_margin_left = 9
		st.content_margin_right = 10
		st.content_margin_top = 3
		st.content_margin_bottom = 3
		st.shadow_color = Color(tint.r, tint.g, tint.b, 0.18)
		st.shadow_size = 3
		_cache[k] = st
	return _cache[k]

## A notification as a control (the toast stack and the Home log share it).
static func notice(ui, s: String, col: Color = Style.TEXT) -> PanelContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", notice_box(col if col != Style.TEXT else Style.CYAN))
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var l: Label = ui.lbl(s, 8, col)
	card.add_child(l)
	card.set_meta("label", l)
	return card

# ------------------------------------------------------------------ card

## The one card frame (proposal 3.8): variant "danger", "reward", "report"
## or "choice". lines are body paragraphs; buttons are [text, Callable].
static func card(ui, variant: String, title: String, lines: Array, buttons: Array, width := 560.0) -> VBoxContainer:
	var tint: Color = CARDS.get(variant, Style.ACCENT)
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(width, 0)
	v.add_theme_constant_override("separation", 8)
	v.set_meta("card", variant)
	var head := HBoxContainer.new()
	if variant == "danger":
		var hz := Style.hazard_rect(tint, 10)
		hz.custom_minimum_size.y = 28
		head.add_child(hz)
	var t: Label = ui.title_lbl(title.to_upper(), 16, Color.WHITE)
	t.add_theme_stylebox_override("normal", Style.title_plate(tint))
	head.add_child(t)
	v.add_child(head)
	for s in lines:
		v.add_child(ui.wrap_lbl(str(s), 8, Style.TEXT, width - 20.0))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	for b in buttons:
		row.add_child(ui.btn(str(b[0]), b[1], false, "", 8))
	v.add_child(row)
	return v

# --------------------------------------------------------------- icons

## App and contract-type icons are voxel objects by name (ui_style.gd).
static func icon_tex(name: String, tint: Color = Style.ACCENT, scale := 2) -> Texture2D:
	return Style.icon(name, tint, scale)
