extends CanvasLayer
## Interface: pixel theme, HUD, notifications, discovery banner, minimap,
## command windows (upgrades, shipyard, fleet, industry, research, market &
## contracts, galaxy, settings, achievements), pause menu and reports.

const FontGen = preload("res://src/font.gd")
const Minimap = preload("res://src/minimap.gd")
const Preview = preload("res://src/preview.gd")
const Galaxy = preload("res://src/galaxy_map.gd")
const Touch = preload("res://src/touch.gd")
const Style = preload("res://src/ui_style.gd")

var g
var font: FontFile
var theme_res: Theme
var root: Control
var hud_left: Label
var hud_panel: PanelContainer
var top_bar: VBoxContainer
var hud_ship: VBoxContainer
var hud_sub: Label
var title_sub: Label
var bars := {}
var title: Label
var clear_bar
var hint: Label
var tut: Label
var tut_head: Label
var tut_card: PanelContainer
var tut_done_t := 0.0
var strand_box: VBoxContainer
var strand_btn: Button
var claim_box: VBoxContainer
var claim_lbl: Label
var claim_btn: Button
var pilot_lbl: Label
var law_lbl: Label
var prison_box: VBoxContainer
var prison_lbl: Label
var prison_btn: Button
var fence_box: VBoxContainer
var fence_btn: Button
var comp_btn: Button
var notes: VBoxContainer
var banner: Label
var banner_sub: Label
var flash_rect: ColorRect
var minimap
var dock: VBoxContainer
var win: PanelContainer
var win_title: Label
var win_credits: Label
var body: VBoxContainer
var scroll: ScrollContainer
var bottleneck: Label
var modal: PanelContainer
var tab := ""
var last_tab := "upgrades"
var live: Array = []
var live_t := 0.0
var shown_credits := 0.0
var menu := false
var capture := ""
var sel_hull := -1
var sel_slot := "weapon"
var build_fleet := 0
var galaxy_ctrl
var right_col: VBoxContainer
var touch_ctrl
var portrait: PanelContainer
var front  # title screen and pause card (src/front_menu.gd)

# Colour language of the voxel concept sheets: white/light-grey armour,
# gunmetal structure, orange safety accents, amber glow, blue/cyan emissives.
const C_TEXT := Color("#e3e8ee")
const C_DIM := Color("#8d99a8")
const C_ACC := Color("#f39a2b")
const C_GOLD := Color("#ffc457")
const C_BAD := Color("#ff6b4a")
const C_CYAN := Color("#56d8ff")
const C_GOOD := Color("#8fe07a")
const C_STEEL := Color("#3d4859")
const C_GUN := Color("#1c232e")
const C_PANEL := Color(0.05, 0.07, 0.1, 0.92)
const C_STEEL_LIGHT := Color("#566377")
## Hub icon for each command window (see ui_style.gd ICONS).
const TAB_ICONS := {"upgrades": "ship", "shipyard": "ship", "fleet": "fleet", "industry": "industry", "research": "research",
	"market": "exchange", "galaxy": "galaxy", "factions": "factions", "military": "fleet", "colonies": "factions", "goals": "galaxy", "guide": "exchange", "racing": "race", "jobs": "industry", "trade": "exchange", "career": "ship"}
const TABS := [["upgrades", "Upgrades", "U"], ["shipyard", "Shipyard", "B"], ["fleet", "Fleet", "N"], ["industry", "Industry", "I"],
	["research", "Research", "T"], ["guide", "Buyer's guide", "K"], ["market", "Market", "K"], ["galaxy", "Galaxy", "G"], ["factions", "Factions", "H"], ["military", "Military", "J"], ["colonies", "Colonies", "C"], ["goals", "Goals", "Y"],
	["racing", "Racing", "L"], ["jobs", "Missions", "Z"], ["trade", "Trade terminal", "K"], ["career", "Pilot record", "U"]]

## Segmented gauge in a gunmetal slot, like the readouts on the concept sheets.
class Bar extends Control:
	var value := 0.0
	var col := Color.WHITE
	var back := Color("#0a0e14")
	func _draw():
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, back)
		var w := (size.x - 2.0) * clampf(value, 0.0, 1.0)
		if w > 0.0:
			# neon bloom around the lit segment
			draw_rect(Rect2(Vector2(-1, -2), Vector2(w + 4.0, size.y + 4.0)), Color(col.r, col.g, col.b, 0.18))
			draw_rect(Rect2(Vector2(0, -1), Vector2(w + 2.0, size.y + 2.0)), Color(col.r, col.g, col.b, 0.22))
			draw_rect(Rect2(Vector2.ONE, Vector2(w, size.y - 2.0)), col.darkened(0.1))
			draw_rect(Rect2(Vector2.ONE, Vector2(w, maxf(1.0, (size.y - 2.0) * 0.45))), col)
			# soft emissive bloom at the leading edge
			draw_rect(Rect2(Vector2(1.0 + w - 2.0, 1.0), Vector2(2.0, size.y - 2.0)), col.lightened(0.5))
		var step := 6.0 if size.y > 5.0 else 4.0
		var x := step
		while x < size.x - 1.0:
			draw_rect(Rect2(Vector2(x, 1), Vector2(1, size.y - 2)), Color(0, 0, 0, 0.45))
			x += step
		draw_rect(r, Color(0.24, 0.91, 1.0, 0.35), false, 1.0)

func _init(game):
	g = game
	layer = 5

func _ready():
	font = FontGen.build()
	theme_res = make_theme()
	root = Control.new()
	root.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = theme_res
	add_child(root)
	flash_rect = ColorRect.new()
	flash_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash_rect.color = Color(0, 0, 0, 0)
	root.add_child(flash_rect)
	build_hud()
	touch_ctrl = Touch.new(g)
	add_child(touch_ctrl)
	front = preload("res://src/front_menu.gd").new(g, self)
	root.add_child(front)
	build_window()
	portrait = PanelContainer.new()
	portrait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var pc := CenterContainer.new()
	portrait.add_child(pc)
	var pl := lbl("ROTATE YOUR DEVICE\n\nBeltbreaker is played in landscape.", 16, C_ACC)
	pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var plogo := logo_rect(260)
	plogo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	pc.add_child(vbox([plogo, spacer(12), pl]))
	portrait.add_theme_stylebox_override("panel", sb(Color("#050a12"), Color("#050a12")))
	add_child(portrait)
	portrait.hide()
	apply_touch()
	shown_credits = float(g.S.credits)
	refresh_hud()

# ------------------------------------------------------------------ theme

var ui_font: Font
var ui_bold: Font
var ui_title: Font
var ui_caps: Font
var tab_btns := {}

## Interface text sizes. The layout was built on the 5x7 pixel font's
## 8/16/32 steps; these are the matching sizes in the industrial typeface.
## The touch layout is drawn larger, so its text steps are smaller.
func fs(size: int) -> int:
	var t: bool = g != null and g.touch
	if size <= 8:
		return 11 if t else 14
	if size <= 16:
		return 16 if t else 20
	return 30 if t else 38

## Re-apply text sizes after switching between the desktop and touch layouts.
func resize_text(n: Node):
	if n.has_meta("fs") and n is Control:
		n.add_theme_font_size_override("font_size", fs(int(n.get_meta("fs"))))
	for c in n.get_children():
		resize_text(c)

func make_fonts():
	var fb: Array[Font] = [font]
	var semi: FontFile = load("res://assets/fonts/Rajdhani-SemiBold.ttf").duplicate()
	semi.fallbacks = fb
	semi.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	semi.hinting = TextServer.HINTING_LIGHT
	ui_font = semi
	var bold: FontFile = load("res://assets/fonts/Rajdhani-Bold.ttf").duplicate()
	bold.fallbacks = fb
	ui_bold = bold
	var exo := FontVariation.new()
	exo.base_font = load("res://assets/fonts/Exo2-Italic.ttf")
	exo.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 850}
	exo.fallbacks = fb
	ui_title = exo
	# tracked-out bold caps for section headers and labels
	var caps := FontVariation.new()
	caps.base_font = bold
	caps.spacing_glyph = 2
	ui_caps = caps

## Chamfered industrial frame drawn into a 9-patch: gunmetal plate, steel
## keyline, cut top-left and bottom-right corners, optional orange corner tab.
func plate(fill_top: Color, fill_bot: Color, edge: Color, tab: Color = Color(0, 0, 0, 0), cut := 5, margin := 6.0) -> StyleBoxTexture:
	return Style.plate(fill_top, fill_bot, edge, tab, cut, margin)

func sb(bg: Color, border: Color, bw := 2, margin := 6) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(0)
	s.content_margin_left = margin
	s.content_margin_right = margin
	s.content_margin_top = margin * 0.6
	s.content_margin_bottom = margin * 0.6
	s.anti_aliasing = false
	return s

func make_theme() -> Theme:
	if ui_font == null:
		make_fonts()
	var t := Theme.new()
	t.default_font = ui_font
	t.default_font_size = fs(8)
	var panel := Style.panel(C_ACC, 8)
	t.set_stylebox("panel", "PanelContainer", panel)
	t.set_stylebox("panel", "Panel", panel)
	# larger padding on touch screens gives finger-sized targets
	var m := 10.0 if g.touch else 7.0
	var b_norm := Style.button("normal", C_ACC, m)
	var b_hover := Style.button("hover", C_ACC, m)
	var b_press := Style.button("pressed", C_ACC, m)
	var b_off := Style.button("disabled", C_ACC, m)
	for k in ["Button", "OptionButton"]:
		t.set_stylebox("normal", k, b_norm)
		t.set_stylebox("hover", k, b_hover)
		t.set_stylebox("pressed", k, b_press)
		t.set_stylebox("hover_pressed", k, b_press)
		t.set_stylebox("disabled", k, b_off)
		t.set_stylebox("focus", k, StyleBoxEmpty.new())
		t.set_color("font_color", k, C_TEXT)
		t.set_color("font_hover_color", k, Color.WHITE)
		t.set_color("font_pressed_color", k, Style.INK)
		t.set_color("font_hover_pressed_color", k, Style.INK)
		t.set_color("font_disabled_color", k, Color("#5a6472"))
		t.set_font("font", k, ui_bold)
	t.set_color("font_color", "Label", C_TEXT)
	t.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0.8))
	t.set_constant("shadow_offset_x", "Label", 1)
	t.set_constant("shadow_offset_y", "Label", 1)
	t.set_stylebox("normal", "LineEdit", plate(Color("#0b0f15"), Color("#0b0f15"), Color("#4b5768"), Color(0, 0, 0, 0), 3, 6))
	t.set_stylebox("focus", "LineEdit", plate(Color("#0b0f15"), Color("#0b0f15"), C_ACC, Color(0, 0, 0, 0), 3, 6))
	t.set_color("caret_color", "LineEdit", C_ACC)
	t.set_stylebox("panel", "PopupMenu", plate(Color("#1a2029"), Color("#11151c"), Color("#4b5768"), C_ACC, 4, 6))
	t.set_stylebox("hover", "PopupMenu", sb(Color("#4a2c0e"), C_ACC, 1, 4))
	t.set_color("font_hover_color", "PopupMenu", Color.WHITE)
	t.set_stylebox("panel", "TooltipPanel", plate(Color("#1a2029"), Color("#11151c"), C_ACC, C_ACC, 4, 8))
	t.set_font_size("font_size", "TooltipLabel", fs(8))
	t.set_font_size("font_size", "PopupMenu", fs(8))
	t.set_stylebox("slider", "HSlider", sb(Color("#0b0f15"), Color("#4b5768"), 1, 2))
	t.set_stylebox("grabber_area", "HSlider", sb(C_ACC.darkened(0.35), C_ACC, 1, 2))
	t.set_stylebox("grabber_area_highlight", "HSlider", sb(C_ACC, C_GOLD, 1, 2))
	t.set_constant("separation", "VBoxContainer", 4)
	t.set_constant("separation", "HBoxContainer", 6)
	t.set_constant("h_separation", "GridContainer", 4)
	t.set_constant("v_separation", "GridContainer", 4)
	for k in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", k, sb(Color("#0b0f15"), Color("#232a35"), 1, 2))
		t.set_stylebox("grabber", k, sb(Color("#4b5768"), Color("#4b5768"), 1, 2))
		t.set_stylebox("grabber_highlight", k, sb(C_ACC, C_ACC, 1, 2))
		t.set_stylebox("grabber_pressed", k, sb(C_GOLD, C_GOLD, 1, 2))
	return t

# ------------------------------------------------------------- helpers

## Purchases happen only in person, at a shop terminal inside a trade
## exchange. Away from one, buy buttons and unowned items are hidden and the
## window points to the buyer's guide [K], which can route you to the shop.
## Free actions (fitting owned gear, flying an owned hull) work everywhere.
func remote_shop() -> bool:
	return g.exchange != null and not g.exchange.can_buy()

func shop_gate(b: Button, _zone: String, purchase: bool, _price := "") -> Button:
	if purchase and remote_shop():
		b.visible = false
	return b

## One line in place of a shop list: where to buy, plus guide and route links.
func guide_note(zone: String, what: String) -> HBoxContainer:
	var name: String = g.exchange.zone_name(zone) if g.exchange != null else "the exchange"
	var t := wrap_lbl(what + " are bought in person at " + name + ", inside a trade exchange.", 8, C_CYAN, 420)
	var gb := btn("Buyer's guide  [K]", func(): open("guide"), false, "What is worth buying next", 8)
	var rb := btn("Route to " + name, func(): g.exchange.route_to(zone); close(), false, "Autopilot to the nearest exchange and walk in at this shop", 8)
	rb.add_theme_color_override("font_color", C_CYAN)
	return hbox([t, gb, rb])

## Buyer's guide: what is worth buying next, with a route to each shop.
func build_guide():
	if g.exchange == null:
		body.add_child(lbl("No exchange is reachable yet.", 8, C_DIM))
		return
	if g.exchange.can_buy():
		body.add_child(wrap_lbl("You are inside the exchange. Walk up to a shop terminal to buy.", 16, C_CYAN, 760))
	else:
		body.add_child(wrap_lbl("Ships, gear, drones and station modules are sold in person at the trade exchanges. Here is what is worth buying next for how you play right now. Pick one to fly there: autopilot takes you to the nearest exchange and you walk in at the right shop.", 8, C_DIM, 760))
		var rb := btn("Route to the nearest exchange", func(): g.exchange.route_to("outfit"); close(), false, "", 16)
		rb.add_theme_color_override("font_color", C_CYAN)
		body.add_child(rb)
	body.add_child(header("Worth buying next"))
	var adv: Array = g.exchange.advice()
	if adv.is_empty():
		body.add_child(lbl("Nothing stands out right now. Keep mining and check back.", 8, C_DIM))
	var cr := float(g.S.credits)
	for i in range(adv.size()):
		var a: Dictionary = adv[i]
		var price := float(a.price)
		var afford := cr >= price
		var num := lbl(str(i + 1), 16, C_ACC)
		num.custom_minimum_size.x = 24
		var info := vbox([lbl(str(a.title), 16, Color.WHITE), wrap_lbl(str(a.why), 8, C_DIM, 520),
			lbl(str(a.shop) + "  •  " + g.fmt(price) + " CR" + ("" if afford else "  (need " + g.fmt(price - cr) + " more)"), 8, C_GOLD if afford else C_DIM)])
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var b := btn("Route to " + str(a.shop), func(): g.exchange.route_to(str(a.zone)); close(), g.exchange.can_buy(), "", 8)
		b.add_theme_color_override("font_color", C_CYAN)
		b.custom_minimum_size.x = 190
		body.add_child(hbox([num, info, b]))

func lbl(text: String, size := 8, col := C_TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", fs(size))
	l.set_meta("fs", size)
	if size >= 16:
		l.add_theme_font_override("font", ui_bold)
	l.add_theme_color_override("font_color", col)
	return l

func wrap_lbl(text: String, size := 8, col := C_DIM, width := 300.0) -> Label:
	var l := lbl(text, size, col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = width
	return l

func btn(text: String, cb: Callable, disabled := false, tip := "", size := 8) -> Button:
	var b := Button.new()
	b.text = text
	b.disabled = disabled
	b.tooltip_text = tip
	b.add_theme_font_size_override("font_size", fs(size))
	b.set_meta("fs", size)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func():
		cb.call()
		g.audio.play("tick", Vector2.ZERO)
		refresh())
	return b

func hbox(children: Array) -> HBoxContainer:
	var h := HBoxContainer.new()
	for c in children:
		h.add_child(c)
	return h

func vbox(children: Array) -> VBoxContainer:
	var v := VBoxContainer.new()
	for c in children:
		v.add_child(c)
	return v

func bar(w: float, h: float, col: Color) -> Bar:
	var b := Bar.new()
	b.custom_minimum_size = Vector2(w, h)
	b.col = col
	return b

func icon(t: Texture2D, scale := 2.0) -> TextureRect:
	var r := TextureRect.new()
	r.texture = t
	r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(minf(96.0, t.get_width() * scale), minf(48.0, t.get_height() * scale))
	return r

## Section heading in the concept-sheet style: orange "//" and caps.
func header(text: String) -> Label:
	var l := lbl(text.to_upper(), 16, C_ACC)
	l.add_theme_font_override("font", ui_caps)
	l.add_theme_stylebox_override("normal", Style.section_line())
	l.add_theme_color_override("font_shadow_color", Color(C_ACC.r, C_ACC.g, C_ACC.b, 0.4))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 0)
	l.add_theme_constant_override("shadow_outline_size", 5)
	return l

## Big display text in the logo's heavy italic face.
func title_lbl(text: String, size := 32, col := Color.WHITE) -> Label:
	var l := lbl(text, size, col)
	l.add_theme_font_override("font", ui_title)
	# neon halo: a soft shadow outline in the glow colour
	l.add_theme_color_override("font_shadow_color", Color(Style.NEON.r, Style.NEON.g, Style.NEON.b, 0.45) if col == Color.WHITE else Color(col.r, col.g, col.b, 0.4))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 0)
	l.add_theme_constant_override("shadow_outline_size", 7)
	return l

## The BELTBREAKER wordmark (assets/brand/logo.png, built by tools/brand.py).
func logo_rect(w := 320.0) -> TextureRect:
	var t: Texture2D = load("res://assets/brand/logo.png")
	var r := TextureRect.new()
	r.texture = t
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	r.custom_minimum_size = Vector2(w, w * t.get_height() / t.get_width())
	r.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	return r

func spacer(h := 6.0) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	return c

func add_live(node: Object, fn: Callable):
	live.append([node, fn])

func option(items: Array, selected: int, cb: Callable) -> OptionButton:
	var o := OptionButton.new()
	o.add_theme_font_size_override("font_size", fs(8))
	o.focus_mode = Control.FOCUS_NONE
	for it in items:
		o.add_item(str(it))
	o.select(clampi(selected, 0, items.size() - 1))
	o.get_popup().add_theme_font_size_override("font_size", fs(8))
	o.item_selected.connect(func(i):
		cb.call(i)
		refresh())
	return o

# ------------------------------------------------------------------ HUD

## Command hubs: one button each on the command bar; each hub's window shows
## only its own sub-tabs. The old per-window keys still open their sub-tab.
const HUBS := [
	["ship", "Ship", "U", ["upgrades", "shipyard", "career"]],
	["fleet", "Fleet", "N", ["fleet", "military"]],
	["industry", "Industry", "I", ["industry", "jobs"]],
	["research", "Research", "T", ["research"]],
	["factions", "Factions", "H", ["factions", "colonies", "goals"]],
	["galaxy", "Galaxy", "G", ["galaxy", "racing"]],
	["exchange", "Exchange", "K", ["guide", "market", "trade"]],
]
var left_col: VBoxContainer
var ledger: PanelContainer
var ship_name: Label
var ship_sub: Label
var tracker: PanelContainer
var tracker_rows: VBoxContainer
var alerts: VBoxContainer
var alert_cards: Array = []
var hub_btns := {}
var cmd_bar: PanelContainer
var corp_row: HBoxContainer
var corp_lbl: Label
var corp_bar

func hub_of(t: String) -> String:
	for h in HUBS:
		if t in h[3]:
			return h[0]
	return ""

func hud_card() -> PanelContainer:
	var pc := PanelContainer.new()
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return pc

## Neon HUD. Each zone has one job: pilot card (your ship, top-left),
## tracker (pinned goals), location (top-centre), ledger and minimap
## (top-right), alerts (bottom-right), tutorial / context line and the
## event log (bottom), and the command bar of hubs (bottom-centre).
func build_hud():
	left_col = VBoxContainer.new()
	left_col.position = Vector2(8, 8)
	left_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_col.add_theme_constant_override("separation", 8)
	root.add_child(left_col)
	# pilot card
	var left := hud_card()
	hud_panel = left
	left_col.add_child(left)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 3)
	left.add_child(lv)
	ship_name = lbl("", 16, Color.WHITE)
	ship_name.add_theme_font_override("font", ui_caps)
	lv.add_child(ship_name)
	ship_sub = lbl("", 8, C_DIM)
	lv.add_child(ship_sub)
	for k in [["hull", "HULL", "#ff6a5a"], ["shield", "SHIELD", "#7fd3ff"], ["cargo", "CARGO", "#ffb43c"], ["fuel", "FUEL", "#8fe07a"], ["energy", "ENERGY", "#56d8ff"], ["heat", "HEAT", "#ff6a2a"]]:
		var l := lbl(k[1], 8, Color("#8fd8ff"))
		l.add_theme_font_override("font", ui_caps)
		l.custom_minimum_size.x = 62
		var b := bar(150, 8, Color(k[2]))
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var v := lbl("", 8, C_TEXT)
		v.custom_minimum_size.x = 56
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		bars[k[0]] = [b, v]
		lv.add_child(hbox([l, b, v]))
	pilot_lbl = lbl("", 8, C_DIM)
	lv.add_child(pilot_lbl)
	law_lbl = lbl("", 8, C_BAD)
	lv.add_child(law_lbl)
	hud_ship = lv
	# tracker: pinned goals
	tracker = hud_card()
	left_col.add_child(tracker)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 2)
	tracker.add_child(tv)
	var th := lbl("TRACKER", 8, C_ACC)
	th.add_theme_font_override("font", ui_caps)
	tv.add_child(th)
	tracker_rows = VBoxContainer.new()
	tracker_rows.add_theme_constant_override("separation", 2)
	tv.add_child(tracker_rows)
	for i in range(3):
		var dot := ColorRect.new()
		dot.custom_minimum_size = Vector2(6, 6)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var tl := lbl("", 8, C_TEXT)
		tl.custom_minimum_size.x = 230
		tl.clip_text = true
		var tr := lbl("", 8, C_TEXT)
		tracker_rows.add_child(hbox([dot, tl, tr]))
	# location
	var top := VBoxContainer.new()
	top_bar = top
	top.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	top.position.y = 8
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(top)
	title = title_lbl("", 16, Color.WHITE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(title)
	title_sub = lbl("", 8, C_DIM)
	title_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(title_sub)
	clear_bar = bar(180, 5, C_ACC)
	var cc := CenterContainer.new()
	cc.add_child(clear_bar)
	top.add_child(cc)
	top.grow_horizontal = Control.GROW_DIRECTION_BOTH
	# ledger and minimap
	var right := VBoxContainer.new()
	right_col = right
	right.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	right.position = Vector2(-188, 8)
	right.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	right.add_theme_constant_override("separation", 10)
	root.add_child(right)
	ledger = hud_card()
	right.add_child(ledger)
	var gv := VBoxContainer.new()
	gv.add_theme_constant_override("separation", 0)
	ledger.add_child(gv)
	hud_left = title_lbl("", 16, C_GOLD)
	gv.add_child(hud_left)
	hud_sub = lbl("", 8, C_DIM)
	gv.add_child(hud_sub)
	# corporation level (filled by g.goals.corp_level() when that exists)
	corp_lbl = lbl("", 8, Color("#8fd8ff"))
	corp_lbl.add_theme_font_override("font", ui_caps)
	corp_bar = bar(90, 6, C_CYAN)
	corp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	corp_row = hbox([corp_lbl, corp_bar])
	corp_row.hide()
	gv.add_child(corp_row)
	minimap = Minimap.new(g)
	right.add_child(minimap)
	var mrow := HBoxContainer.new()
	mrow.alignment = BoxContainer.ALIGNMENT_CENTER
	mrow.add_theme_constant_override("separation", 4)
	right.add_child(mrow)
	var ob := btn("Overlay O", func(): g.overlay = not g.overlay, false, "Industrial logistics overlay", 8)
	ob.icon = Style.icon("overlay", C_ACC, 1)
	mrow.add_child(ob)
	mrow.add_child(btn("Map M", func(): toggle("galaxy"), false, "Galaxy map", 8))
	# command bar
	cmd_bar = PanelContainer.new()
	cmd_bar.anchor_left = 0.5
	cmd_bar.anchor_right = 0.5
	cmd_bar.anchor_top = 1.0
	cmd_bar.anchor_bottom = 1.0
	cmd_bar.offset_bottom = -6
	cmd_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	cmd_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	root.add_child(cmd_bar)
	dock = VBoxContainer.new()
	cmd_bar.add_child(dock)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	dock.add_child(row)
	for h in HUBS:
		var hb := hub_button(h[0], h[1], h[2], func(): toggle(h[3][0]))
		hub_btns[h[0]] = hb
		row.add_child(hb)
	row.add_child(hub_button("menu", "Menu", "Esc", func(): escape()))
	# event log
	notes = VBoxContainer.new()
	notes.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	notes.position = Vector2(10, -150)
	notes.grow_vertical = Control.GROW_DIRECTION_BEGIN
	notes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	notes.add_theme_constant_override("separation", 3)
	root.add_child(notes)
	# tutorial objective card above the command bar
	tut_card = PanelContainer.new()
	tut_card.add_theme_stylebox_override("panel", Style.panel(C_ACC, 14.0))
	tut_card.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	tut_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	tut_card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	tut_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tvb := VBoxContainer.new()
	tvb.add_theme_constant_override("separation", 1)
	tut_card.add_child(tvb)
	tut_head = lbl("", 8, C_ACC)
	tut_head.add_theme_font_override("font", ui_caps)
	tut_head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tvb.add_child(tut_head)
	tut = lbl("", 16, Color.WHITE)
	tut.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tvb.add_child(tut)
	root.add_child(tut_card)
	# alerts: hazard-striped cards, bottom-right
	alerts = VBoxContainer.new()
	alerts.anchor_left = 1.0
	alerts.anchor_right = 1.0
	alerts.anchor_top = 1.0
	alerts.anchor_bottom = 1.0
	alerts.offset_right = -10
	alerts.offset_bottom = -80
	alerts.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	alerts.grow_vertical = Control.GROW_DIRECTION_BEGIN
	alerts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	alerts.add_theme_constant_override("separation", 6)
	root.add_child(alerts)
	for i in range(3):
		var card := PanelContainer.new()
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var row2 := HBoxContainer.new()
		var hz := Style.hazard_rect(C_ACC, 8)
		row2.add_child(hz)
		var al := lbl("", 8, C_TEXT)
		al.custom_minimum_size.x = 250
		al.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row2.add_child(al)
		card.add_child(row2)
		card.hide()
		alerts.add_child(card)
		alert_cards.append([card, hz, al])
	# out of fuel prompt
	strand_box = VBoxContainer.new()
	strand_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	strand_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	strand_box.grow_vertical = Control.GROW_DIRECTION_BOTH
	strand_box.position.y += 70
	strand_box.alignment = BoxContainer.ALIGNMENT_CENTER
	var sl := title_lbl("OUT OF FUEL", 32, C_BAD)
	sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	strand_box.add_child(sl)
	var sl2 := lbl("Your ship is drifting. A tug can tow you home for a fee (on credit if you\ncannot pay: you then mine off the debt), or a refuelling drone can reach you.", 8, C_TEXT)
	sl2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	strand_box.add_child(sl2)
	strand_btn = btn("Call rescue tug", func(): g.fuel.call_rescue(), false, "", 16)
	strand_box.add_child(strand_btn)
	root.add_child(strand_box)
	strand_box.hide()
	# ship destroyed: insurance claim prompt
	claim_box = VBoxContainer.new()
	claim_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	claim_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	claim_box.grow_vertical = Control.GROW_DIRECTION_BOTH
	claim_box.position.y += 70
	claim_box.alignment = BoxContainer.ALIGNMENT_CENTER
	var cl := title_lbl("SHIP DESTROYED", 32, C_BAD)
	cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	claim_box.add_child(cl)
	claim_lbl = lbl("", 8, C_TEXT)
	claim_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	claim_box.add_child(claim_lbl)
	claim_btn = btn("Expedite claim", func(): g.pilot.expedite(), false, "", 16)
	claim_box.add_child(claim_btn)
	root.add_child(claim_box)
	claim_box.hide()
	# Gravelock prison
	prison_box = VBoxContainer.new()
	prison_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	prison_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	prison_box.position.y += 90
	prison_box.alignment = BoxContainer.ALIGNMENT_CENTER
	var pt := title_lbl("GRAVELOCK PRISON", 16, C_BAD)
	pt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prison_box.add_child(pt)
	prison_lbl = lbl("", 8, C_TEXT)
	prison_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prison_box.add_child(prison_lbl)
	prison_btn = btn("Attempt escape", func(): g.law.try_escape(), false, "", 8)
	prison_box.add_child(prison_btn)
	root.add_child(prison_box)
	prison_box.hide()
	# Outer Rim black market (docked)
	fence_box = VBoxContainer.new()
	fence_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	fence_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	fence_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	fence_box.position.y -= 120
	fence_box.alignment = BoxContainer.ALIGNMENT_CENTER
	var ft := lbl("BLACK MARKET", 8, C_GOLD)
	ft.add_theme_font_override("font", ui_caps)
	ft.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fence_box.add_child(ft)
	fence_btn = btn("Fence contraband", func(): g.contraband.sell_all(), false, "", 8)
	fence_box.add_child(fence_btn)
	comp_btn = btn("Fit shielded compartment", func(): g.contraband.buy_compartment(), false, "", 8)
	fence_box.add_child(comp_btn)
	root.add_child(fence_box)
	fence_box.hide()
	hint = lbl("", 8, C_DIM)
	hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	hint.position.y = -22
	hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(hint)
	banner = title_lbl("", 32, C_GOLD)
	banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	banner.position.y = 90
	banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(banner)
	banner_sub = lbl("", 16, C_TEXT)
	banner_sub.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	banner_sub.position.y = 130
	banner_sub.grow_horizontal = Control.GROW_DIRECTION_BOTH
	banner_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(banner_sub)
	var bp := PanelContainer.new()
	bp.anchor_left = 1.0
	bp.anchor_right = 1.0
	bp.anchor_top = 1.0
	bp.anchor_bottom = 1.0
	bp.offset_right = -8
	bp.offset_bottom = -72
	bp.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	bp.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bp)
	bottleneck = lbl("", 8, C_TEXT)
	bottleneck.custom_minimum_size.x = 300
	bottleneck.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bp.add_child(bottleneck)
	bp.visible = false
	bottleneck.set_meta("panel", bp)

## Command bar button: glowing hub icon over the hub name, key hint in the corner.
func hub_button(id: String, text: String, key: String, cb: Callable) -> Button:
	var b := btn(text.to_upper(), cb, false, text + "  [" + key + "]", 8)
	b.icon = Style.icon(id, C_ACC, 2)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	b.custom_minimum_size = Vector2(74 if id != "menu" else 58, 50)
	b.add_theme_font_override("font", ui_caps)
	b.add_theme_font_size_override("font_size", fs(8) - 3)
	var k := lbl(key, 8, Color("#bff6ff"))
	k.add_theme_font_size_override("font_size", fs(8) - 4)
	k.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	k.position = Vector2(-4 - 8.0 * key.length(), 1)
	k.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(k)
	return b

## Show the alert cards: raids, the Vharr offensive, fuel and debt.
func update_alerts():
	var S: Dictionary = g.S
	var list: Array = []
	var w: Dictionary = g.world()
	var r: Dictionary = w.get("raid", {})
	if r.get("warned", false) and r.has("fac"):
		list.append([C_BAD, "RAID INBOUND  •  %s in %ds\nRally your warships in Fleet [N]" % [g.factions.def(str(r.fac)).name, int(maxf(0.0, float(r.t)))]])
	var eg = g.get("endgame")
	if eg != null:
		var a: Dictionary = eg.state().arc
		if not a.is_empty() and not a.get("done", false) and int(a.get("wi", -1)) >= 0:
			list.append([C_BAD, "VHARR OFFENSIVE  •  %s, wave %d%s" % [g.db.planets[int(a.wi)].name, int(a.wave) + 1, " attacking" if a.get("live", false) else " in %ds" % int(maxf(0.0, float(a.t)))]])
	var low: bool = float(S.fuel) < g.ship.fuel_to_home() and g.fuel.pump_dist() > g.fuel.DOCK_R * 3.0
	if low and not g.fuel.stranded():
		list.append([C_ACC, "BINGO FUEL  •  not enough to get home\n[R] return now"])
	elif g.fuel.frac() < 0.25 and not g.fuel.stranded():
		list.append([C_ACC, "FUEL %d%%  •  [R] return to refuel" % int(g.fuel.frac() * 100.0)])
	if float(S.credits) < 0.0:
		list.append([C_BAD, "IN DEBT  •  %s CR\nMining and sales pay it off" % g.fmt(-float(S.credits))])
	for i in range(alert_cards.size()):
		var c: Array = alert_cards[i]
		if i < list.size():
			c[0].show()
			var col: Color = list[i][0]
			if c[1].get_meta("col", Color.BLACK) != col:
				c[1].texture = Style.hazard(col)
				c[1].set_meta("col", col)
			c[2].text = list[i][1]
			c[2].add_theme_color_override("font_color", col.lerp(Color.WHITE, 0.35))
		else:
			c[0].hide()

## Tracker: up to three pinned goals (contracts, galaxy share, races).
func update_tracker():
	var rows: Array = []
	# goal chains from the progression system come first, when it exists:
	# g.goals.tracker_lines() -> [{text, progress 0..1, value_text, color}]
	# an active job comes first, then goal chains, then other jobs
	var con = g.S.get("contracts", {})
	var jobs: Array = con.get("active", []) if typeof(con) == TYPE_DICTIONARY else []
	if not jobs.is_empty():
		rows.append([C_GOLD, str(jobs[0].get("text", "Job")), g.jobs.where_text(jobs[0])])
	var gl = g.get("goals")
	if gl != null and gl.has_method("tracker_lines"):
		for e in gl.tracker_lines():
			if rows.size() >= 2:
				break
			var v: String = str(e.get("value_text", ""))
			if v == "" and e.has("progress"):
				v = "%d%%" % int(float(e.progress) * 100.0)
			rows.append([e.get("color", C_ACC), str(e.get("text", "")), v])
	if gl != null and gl.has_method("corp_level"):
		var cl: Dictionary = gl.corp_level()
		corp_row.show()
		corp_lbl.text = "CORP LV %d" % int(cl.get("level", 1))
		corp_bar.value = float(cl.get("frac", 0.0))
		corp_bar.queue_redraw()
	for o in jobs.slice(1):
		if rows.size() >= 2:
			break
		rows.append([C_GOLD, str(o.get("text", "Job")), g.jobs.where_text(o)])
	var eg = g.get("endgame")
	if eg != null and rows.size() < 3:
		rows.append([C_CYAN, "Galaxy share", "%.1f%%" % (eg.galaxy_share() * 100.0)])
	for i in range(tracker_rows.get_child_count()):
		var row: HBoxContainer = tracker_rows.get_child(i)
		row.visible = i < rows.size()
		if i < rows.size():
			row.get_child(0).color = rows[i][0]
			row.get_child(1).text = rows[i][1]
			row.get_child(2).text = rows[i][2]
	tracker.visible = not rows.is_empty() and not g.touch

## On the small touch layout the status panel fills the top-left, so the
## planet title and tutorial line centre on the free space beside it.
func place_top():
	var cx: float = root.size.x / 2.0
	if g.touch:
		var lo: float = hud_panel.global_position.x + hud_panel.size.x * ui_scale + 6.0
		var hi: float = right_col.global_position.x - 6.0
		cx = (lo + hi) / 2.0
		tut.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tut.custom_minimum_size.x = maxf(80.0, hi - lo - 30.0)
		tut_card.size.x = tut.custom_minimum_size.x + 30.0
		tut_card.position.x = cx - tut_card.size.x / 2.0
	top_bar.position.x = cx - top_bar.size.x / 2.0

func refresh_hud():
	var S: Dictionary = g.S
	place_top()
	var cr := float(S.credits)
	shown_credits = lerpf(shown_credits, cr, 0.6) if absf(cr - shown_credits) > 1.0 else cr
	var cap: int = g.industry.storage_cap()
	if float(S.credits) < 0.0:
		hud_left.text = "DEBT " + g.fmt(-shown_credits) + " CR"
		font_col(hud_left, C_BAD)
	else:
		hud_left.text = g.fmt(shown_credits) + " CR"
		font_col(hud_left, C_GOLD)
	hud_sub.text = str(int(S.rp)) + " RP  •  " + str(int(S.blueprints)) + " BP" + ("" if g.touch else "\nstock " + str(g.industry.stock_total()) + "/" + str(cap) + "  •  +" + g.fmt(g.royalty()) + "/s")
	var st: Dictionary = g.ship.st
	var c: int = g.total(S.cargo)
	var pl = g.pilot
	var claim: bool = pl.claim_pending()
	set_bar("hull", g.combat.flag_hp() / maxf(1.0, g.combat.flag_max()), ("CLAIM %ds" % int(float(S.get("relaunch", 0.0)))) if claim else str(int(g.combat.flag_hp())))
	set_bar("shield", (pl.shield("f") + pl.shield("r")) / maxf(1.0, 2.0 * pl.shield_max()), "%d / %d" % [int(pl.shield("f")), int(pl.shield("r"))])
	var ht: String = g.base.hud_text()
	pilot_lbl.text = pl.hud_line() + ("  WEAPONS FREE" if pl.weapons_free else "") + (("\n" + ht) if ht != "" else "")
	var lt: Array = []
	for t_ in [g.law.hud_text(), g.contraband.hud_text(), g.merchant.hud_text(), g.explore.hud_text(), g.ground.hud_text()]:
		if t_ != "":
			lt.append(t_)
	law_lbl.text = "  ".join(lt)
	var cb_ = g.contraband
	fence_box.visible = cb_.black_market() and not jail_now()
	if fence_box.visible:
		fence_btn.visible = cb_.total() > 0
		fence_btn.text = "Fence %d units: %s CR" % [cb_.total(), g.fmt(cb_.sale_value())]
		var lv_ := int(cb_.st().compartment) + 1
		comp_btn.visible = lv_ < cb_.COMPARTMENT.size()
		if comp_btn.visible:
			comp_btn.text = "Fit shielded compartment (%d units): %s CR" % [cb_.COMPARTMENT[lv_], g.fmt(cb_.COMPARTMENT_PRICE[lv_])]
	law_lbl.visible = law_lbl.text != ""
	var jail: bool = g.law.in_prison()
	prison_box.visible = jail and not (front != null and front.title_active())
	if jail:
		var pr: Dictionary = g.law.st().prison
		prison_lbl.text = "%d:%02d left. Mine the yard: every ore you haul in is a merit (-%ds).\nMerits so far: %d" % [int(g.law.sentence()) / 60, int(g.law.sentence()) % 60, int(g.law.MERIT_SECONDS), int(pr.get("merits", 0))]
		prison_btn.visible = pr.get("kit", false)
	claim_box.visible = claim and not (front != null and front.title_active())
	if claim:
		claim_lbl.text = "Your cargo is lost. You woke in the med bay at %s.\nThe insurer delivers a replacement hull in %d s." % [str(g.db.planets[int(S.current)].name), int(float(S.get("relaunch", 0.0)))]
		claim_btn.text = "Expedite claim: %s CR" % g.fmt(pl.expedite_fee())
	set_bar("cargo", float(c) / maxf(1, int(st.cap)), str(c) + "/" + str(st.cap))
	set_bar("energy", float(S.energy) / maxf(1.0, float(st.capacitor)), str(int(S.energy)) + ("  BROWNOUT" if g.ship.brownout < 1.0 else ""))
	set_bar("heat", float(S.heat) / maxf(1.0, float(st.heat_cap)), "OVERHEAT" if g.ship.overheated else str(int(S.heat)))
	var fu: float = g.fuel.frac()
	var low: bool = float(S.fuel) < g.ship.fuel_to_home() and g.fuel.pump_dist() > g.fuel.DOCK_R * 3.0
	var ftxt := str(int(S.fuel))
	if g.rescue_active():
		ftxt = "TOW"
	elif float(S.fuel) <= 0.0:
		ftxt = "EMPTY"
	elif low:
		ftxt += "  BINGO"
	set_bar("fuel", fu, ftxt)
	var fb: Bar = bars.fuel[0]
	var blink := (fu < 0.25 or low) and fmod(g.time, 0.8) < 0.4
	fb.col = Color("#ff8a4a") if blink else Color("#9be37a")
	# stranded: offer the rescue tug
	var str_on: bool = g.fuel.stranded()
	strand_box.visible = str_on and not (front != null and front.title_active())
	if str_on:
		var fee: int = g.fuel.rescue_fee()
		strand_btn.text = "Call rescue tug: " + str(fee) + " CR" + (" (on credit)" if float(S.credits) < fee else "") + ("" if g.touch else "  [R]")
	var wi := int(S.current)
	var p: Dictionary = g.db.planets[wi]
	var env: Dictionary = p.env
	title.text = p.name.to_upper()
	title_sub.text = g.db.systems[int(p.system)].name + "  •  " + str(env.get("label", "")) + "  •  " + str(int(g.rocks.clearance(wi) * 100.0)) + "% cleared"
	clear_bar.value = g.rocks.clearance(wi)
	clear_bar.queue_redraw()
	var h: Dictionary = g.db.hull(int(S.hull_id))
	ship_name.text = str(h.name).to_upper() + "  ·  " + str(h.get("role", ""))
	ship_sub.text = ("Assist" if g.settings.get("assist", true) else "Inertial") + " flight  •  " + g.ship.E("weapon").name + \
		("  •  AUTOPILOT" if g.ship.autopilot else "") + ("  •  PAUSED" if g.paused else "") + ("  •  Mastery " + str(g.progress.mastery_level()) if g.progress.mastery_level() > 0 else "")
	update_alerts()
	update_tracker()
	var open_hub := hub_of(tab) if win.visible else ""
	if open_hub != lit_hub:
		# theme overrides relayout the button: touch them only on a change
		lit_hub = open_hub
		for k in hub_btns:
			var hb: Button = hub_btns[k]
			if k == open_hub:
				hb.add_theme_stylebox_override("normal", theme_res.get_stylebox("hover", "Button"))
				hb.add_theme_color_override("font_color", C_ACC)
			else:
				hb.remove_theme_stylebox_override("normal")
				hb.remove_theme_color_override("font_color")
	hint.text = h.name + " • " + ("ASSIST" if g.settings.get("assist", true) else "INERTIAL") + " flight [V] • " + g.ship.E("weapon").name + \
		(" • AUTOPILOT" if g.ship.autopilot else "") + (" • PAUSED [P]" if g.paused else "") + "   |   SPACE mine • RMB waypoint • R return • F unload • wheel zoom"
	tut.text = g.progress.tutorial_text()
	var ti := int(S.tutorial)
	var tn: int = g.progress.TUTORIAL.size() - 1
	tut_head.text = ("OBJECTIVE  %d / %d" % [ti + 1, tn]) if ti < tn else "TRAINING COMPLETE"
	tut_card.visible = tut.text != "" and not (front != null and front.title_active()) and not win.visible and not (g.scenes != null and g.scenes.in_mode())
	var bn: Dictionary = g.progress.banner
	if bn.has("time"):
		banner.text = bn.text
		banner_sub.text = bn.sub
		var a := clampf(float(bn.time), 0.0, 1.0)
		font_col(banner, Color(bn.color, a))
		font_col(banner_sub, Color(C_TEXT, a))
	else:
		banner.text = ""
		banner_sub.text = ""
	var bp: Control = bottleneck.get_meta("panel")
	bp.visible = g.overlay
	if g.overlay:
		bottleneck.text = diagnose(wi)
	alerts.offset_bottom = -80.0 - (bp.size.y + 8.0 if bp.visible and not g.touch else 0.0)

## Set a label's colour override only when it changes: every override call
## re-themes and relayouts the control, which was a large share of the
## browser build's frame time when done for the whole HUD every frame.
func font_col(c: Control, col: Color):
	if not c.has_meta("font_col") or c.get_meta("font_col") != col:
		c.set_meta("font_col", col)
		c.add_theme_color_override("font_color", col)

func jail_now() -> bool:
	return g.law.in_prison()

func set_bar(k: String, v: float, text: String):
	var b: Bar = bars[k][0]
	b.value = v
	b.queue_redraw()
	bars[k][1].text = text

## Identify whether mining, transport or processing limits the operation.
func diagnose(wi: int) -> String:
	var w: Dictionary = g.S.worlds[wi]
	var f: Dictionary = g.industry.flow_of(wi)
	var loose := 0
	for o in w.ore:
		loose += int(o.n)
	var miners := 0
	var idle_m := 0
	var haulers := 0
	var full_h := 0
	for u in w.units:
		var r: String = g.fleet.role(u)
		if r in ["miner", "robot", "capital", "minehauler", "platform"]:
			miners += 1
			if int(u.get("tid", -1)) < 0 and u.state != "attached" and u.state != "anchored":
				idle_m += 1
		if g.fleet.capacity(u) > 0:
			haulers += 1
			if g.total(u.cargo) >= g.fleet.capacity(u) * 0.9:
				full_h += 1
	var starved := 0
	var plants := 0
	for b in w.structures:
		if b.key in ["refinery", "factory"]:
			plants += 1
			if str(b.get("status", "")).begins_with("starved"):
				starved += 1
	var out = "LOGISTICS — " + g.db.planets[wi].name.to_upper() + "\n"
	out += "Ore released " + str(snappedf(float(f.r_mined), 0.1)) + "/s • delivered " + str(snappedf(float(f.r_delivered), 0.1)) + "/s • batches " + str(snappedf(float(f.r_processed) * 60.0, 0.1)) + "/min\n"
	out += "Miners " + str(miners) + " (" + str(idle_m) + " idle) • carriers " + str(haulers) + " (" + str(full_h) + " full) • loose ore " + str(loose) + "\n"
	out += "Storage " + str(g.industry.stock_total()) + "/" + str(g.industry.storage_cap()) + " • power " + str(int(g.industry.power(wi).x)) + "/" + str(int(g.industry.power(wi).y)) + "\n"
	var diag := ""
	if w.rocks.is_empty() and loose == 0:
		diag = "Belt exhausted."
	elif loose > 150 and loose > float(f.r_delivered) * 20.0:
		diag = "BOTTLENECK: TRANSPORT. Ore is piling up; add collectors, shuttles or a field depot."
	elif miners == 0 or (idle_m == 0 and haulers > miners * 2 and loose < 30):
		diag = "BOTTLENECK: MINING. Carriers are waiting for ore; add miners or robots."
	elif plants > 0 and starved == plants:
		diag = "BOTTLENECK: PROCESSING INPUTS. Plants are starved; set policies to keep inputs."
	elif g.industry.stock_total() >= g.industry.storage_cap() * 0.95:
		diag = "BOTTLENECK: STORAGE. Build storage depots or sell stock."
	elif g.industry.power(wi).x < g.industry.power(wi).y:
		diag = "BOTTLENECK: POWER. Build a power station."
	else:
		diag = "Operation balanced."
	return out + diag

var note_items: Array = []

## Event toast: a slim glass card with a colour-coded edge, sliding in from
## the left. Repeats of the newest toast stack into "×N" instead of piling up.
func notify(text: String, col := C_TEXT, secs := 6.0):
	var tint: Color = col if col != C_TEXT else C_CYAN
	if g.audio and not g.smoke:
		g.audio.play("alert" if col == C_BAD else "notify", Vector2.ZERO, -6.0)
	if not note_items.is_empty():
		var last: Array = note_items[-1]
		if is_instance_valid(last[0]) and last[0].get_meta("text", "") == text:
			var n := int(last[0].get_meta("count", 1)) + 1
			last[0].set_meta("count", n)
			last[0].get_meta("label").text = text + "  ×" + str(n)
			last[1] = maxf(float(last[1]), secs)
			return
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _toast_box(tint))
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var l := lbl(text, 8, col if col != C_TEXT else C_TEXT)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	card.add_child(l)
	card.set_meta("text", text)
	card.set_meta("label", l)
	notes.add_child(card)
	if not g.settings.get("motion", false):
		card.modulate.a = 0.0
		var tw := card.create_tween()
		tw.tween_property(card, "modulate:a", 1.0, 0.18)
	note_items.append([card, secs])
	while note_items.size() > (4 if g.touch else 7):
		var o: Array = note_items.pop_front()
		o[0].queue_free()

var _toast_cache := {}
func _toast_box(tint: Color) -> StyleBoxFlat:
	var k := tint.to_html()
	if not _toast_cache.has(k):
		var st := StyleBoxFlat.new()
		st.bg_color = Color(0.02, 0.04, 0.07, 0.82)
		st.border_color = tint
		st.border_width_left = 3
		st.content_margin_left = 9
		st.content_margin_right = 10
		st.content_margin_top = 3
		st.content_margin_bottom = 3
		st.shadow_color = Color(tint.r, tint.g, tint.b, 0.18)
		st.shadow_size = 3
		_toast_cache[k] = st
	return _toast_cache[k]

var hud_t := 0.0
var lit_hub := "-"
const HUD_STEP := 0.1      # HUD text refreshes 10 times a second

func tick(dt: float):
	var vs := get_viewport().get_visible_rect().size
	portrait.visible = g.touch and vs.y > vs.x
	flash_rect.color = g.flash_col
	hud_t += dt
	if hud_t >= HUD_STEP:
		hud_t = 0.0
		refresh_hud()
	# the closing "training complete" line clears itself after a while
	if int(g.S.tutorial) == g.progress.TUTORIAL.size() - 1:
		tut_done_t += dt
		if tut_done_t > 15.0:
			g.S.tutorial = g.progress.TUTORIAL.size()
	else:
		tut_done_t = 0.0
	for n in note_items.duplicate():
		n[1] = float(n[1]) - dt
		var l: Control = n[0]
		if float(n[1]) < 1.0:
			l.modulate.a = clampf(float(n[1]), 0.0, 1.0)
		if float(n[1]) <= 0:
			note_items.erase(n)
			l.queue_free()
	live_t += dt
	if live_t > 0.25 and win.visible:
		live_t = 0.0
		win_credits.text = g.fmt(float(g.S.credits)) + " CR  •  " + str(int(g.S.rp)) + " RP   "
		for e in live:
			if is_instance_valid(e[0]):
				var v = e[1].call()
				if e[0] is Label:
					e[0].text = str(v)
				elif e[0] is Bar:
					e[0].value = float(v)
					e[0].queue_redraw()

func mouse_over_ui() -> bool:
	var c := get_viewport().gui_get_hovered_control()
	return c != null and c != root

func blocking() -> bool:
	return menu or (front != null and front.title_active()) or (modal != null and modal.visible) or capture != "" or (portrait != null and portrait.visible)

func minimap_bottom() -> float:
	return minimap.global_position.y + minimap.size.y * ui_scale

## Switch the HUD between the desktop and the landscape touch layout.
func apply_touch():
	var t: bool = g.touch
	theme_res = make_theme()
	root.theme = theme_res
	portrait.theme = theme_res
	touch_ctrl.visible = t
	dock.visible = not t
	cmd_bar.visible = not t
	alerts.visible = not t
	right_col.get_child(2).visible = not t
	# on touch the credits ride in the pilot card (the right column holds
	# the touch buttons under the minimap); on desktop they get the ledger
	var into: Node = hud_ship if t else ledger.get_child(0)
	for i in range(2):
		var n: Control = [hud_left, hud_sub][i]
		if n.get_parent() != into:
			n.get_parent().remove_child(n)
			into.add_child(n)
			into.move_child(n, i)
	ledger.visible = not t
	# the compact touch card keeps to credits and gauges
	ship_name.visible = not t
	ship_sub.visible = not t
	while note_items.size() > (4 if t else 7):
		var o: Array = note_items.pop_front()
		o[0].queue_free()
	# windows sit between the top HUD and the command bar on desktop
	win.anchor_top = 0.1 if t else 0.0
	win.anchor_bottom = 0.9 if t else 1.0
	win.offset_top = 0.0 if t else 92.0
	win.offset_bottom = 0.0 if t else -96.0
	resize_text(root)
	var ms := 112.0 if t else 176.0
	minimap.custom_minimum_size = Vector2(ms, ms)
	minimap.size = Vector2(ms, ms)
	right_col.offset_left = -(ms + 12.0)
	right_col.offset_right = -8.0
	hint.visible = false
	# offsets (not position) so the layout holds whatever the root size is
	tut_card.anchor_left = 0.5
	tut_card.anchor_right = 0.5
	tut_card.offset_left = 0
	tut_card.offset_right = 0
	if t:
		tut_card.anchor_top = 0.0
		tut_card.anchor_bottom = 0.0
		tut_card.offset_top = 64
		tut_card.offset_bottom = 64
		tut_card.grow_vertical = Control.GROW_DIRECTION_END
		tut.add_theme_font_size_override("font_size", fs(8))
	else:
		tut_card.anchor_top = 1.0
		tut_card.anchor_bottom = 1.0
		tut_card.offset_top = -104
		tut_card.offset_bottom = -104
		tut_card.grow_vertical = Control.GROW_DIRECTION_BEGIN
		tut.autowrap_mode = TextServer.AUTOWRAP_OFF
		tut.custom_minimum_size.x = 0
		tut.add_theme_font_size_override("font_size", fs(16) - 2)
	tut_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	var bp: Control = bottleneck.get_meta("panel")
	if t:
		bp.anchor_left = 0.0
		bp.anchor_right = 0.0
		bp.anchor_top = 0.0
		bp.anchor_bottom = 0.0
		bp.offset_left = 8
		bp.offset_top = 136
		bp.grow_horizontal = Control.GROW_DIRECTION_END
		bp.grow_vertical = Control.GROW_DIRECTION_END
	else:
		bp.anchor_left = 1.0
		bp.anchor_right = 1.0
		bp.anchor_top = 1.0
		bp.anchor_bottom = 1.0
		bp.offset_right = -8
		bp.offset_bottom = -72
		bp.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		bp.grow_vertical = Control.GROW_DIRECTION_BEGIN
	if win.visible:
		refresh()

# -------------------------------------------------------------- windows

func build_window():
	win = PanelContainer.new()
	win.set_anchors_preset(Control.PRESET_FULL_RECT)
	win.anchor_left = 0.02
	win.anchor_right = 0.985
	win.anchor_top = 0.1
	win.anchor_bottom = 0.9
	win.offset_left = 0
	win.offset_right = 0
	win.offset_top = 0
	win.offset_bottom = 0
	root.add_child(win)
	var v := VBoxContainer.new()
	win.add_child(v)
	var top := HBoxContainer.new()
	v.add_child(top)
	# white armour title plate with the corp accent bar
	win_title = title_lbl("", 16, Style.INK)
	win_title.add_theme_stylebox_override("normal", Style.title_plate(C_ACC))
	win_title.add_theme_color_override("font_shadow_color", Color(1, 1, 1, 0))
	top.add_child(win_title)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(gap)
	win_credits = lbl("", 8, C_GOLD)
	top.add_child(win_credits)
	top.add_child(btn("X", func(): close(), false, "Close [Esc]", 16))
	# the tabs get a row of their own and wrap, so the window never grows
	# past the screen as windows are added
	var tabs := HFlowContainer.new()
	v.add_child(tabs)
	for t in TABS:
		var tb := btn(t[1], func(): open(t[0]), false, "", 8)
		tab_btns[t[0]] = tb
		tabs.add_child(tb)
	scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	v.add_child(scroll)
	body = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	win.hide()
	modal = PanelContainer.new()
	modal.add_theme_stylebox_override("panel", Style.panel(C_ACC, 18.0))
	modal.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	modal.grow_horizontal = Control.GROW_DIRECTION_BOTH
	modal.grow_vertical = Control.GROW_DIRECTION_BOTH
	root.add_child(modal)
	modal.hide()

func toggle(t: String):
	if t == "command":
		t = last_tab
	elif t == "market":
		t = "guide"
	if win.visible and tab == t:
		close()
	else:
		open(t)

func open(t: String):
	if t == "menu":
		front.show_pause()
		return
	if not win.visible:
		g.audio.play("ui_open", Vector2.ZERO, -4.0)
	tab = t
	if hub_of(t) != "":
		last_tab = t
	win.show()
	refresh()

func close():
	if win.visible:
		g.audio.play("ui_close", Vector2.ZERO, -4.0)
	win.hide()
	tab = ""
	if menu:
		menu = false
	if front:
		front.window_closed()

func escape():
	if capture != "":
		capture = ""
		refresh()
	elif modal.visible:
		modal.hide()
	elif win.visible:
		close()
	elif front and front.mode == "pause":
		front.resume()
	elif front and not front.title_active():
		front.show_pause()

func refresh():
	if not win.visible:
		return
	var keep := scroll.scroll_vertical
	live.clear()
	for c in body.get_children():
		body.remove_child(c)
		c.queue_free()
	var names := {"upgrades": "Ship upgrades", "shipyard": "Shipyard", "fleet": "Fleet command", "industry": "Industry & stock",
		"research": "Technology", "market": "Market", "jobs": "Missions", "galaxy": "Galaxy map", "factions": "Factions & standing", "military": "Military command", "colonies": "Colonies", "goals": "Goals and victory", "racing": "Drone racing", "guide": "Buyer's guide", "settings": "Settings", "achievements": "Achievements", "trade": "Trade terminal", "career": "Pilot record"}
	win_title.text = str(names.get(tab, tab)).to_upper()
	var hub := hub_of(tab)
	for h in HUBS:
		if h[0] == hub:
			win_title.text = str(h[1]).to_upper() + "  //  " + str(names.get(tab, tab)).to_upper()
	for k in tab_btns:
		var tb: Button = tab_btns[k]
		tb.visible = hub != "" and hub_of(k) == hub
		if k == tab:
			tb.add_theme_stylebox_override("normal", Style.tab_line(C_ACC, true))
			tb.add_theme_stylebox_override("hover", Style.tab_line(C_ACC, true))
			tb.add_theme_color_override("font_color", Color.WHITE)
		else:
			tb.add_theme_stylebox_override("normal", Style.tab_line(C_ACC, false))
			tb.add_theme_stylebox_override("hover", Style.tab_line(C_STEEL_LIGHT, true))
			tb.add_theme_color_override("font_color", C_DIM)
	match tab:
		"upgrades": build_upgrades()
		"shipyard": build_shipyard()
		"fleet": build_fleet_tab()
		"industry": build_industry()
		"research": build_research()
		"market": build_market()
		"jobs": build_jobs()
		"galaxy": build_galaxy()
		"factions": build_factions()
		"military": build_military()
		"colonies": build_colonies()
		"goals": build_goals()
		"racing": build_racing()
		"guide": build_guide()
		"settings": build_settings()
		"achievements": build_achievements()
		"trade": g.career_ui.build_trade(body)
		"career": g.career_ui.build_career(body)
	await get_tree().process_frame
	scroll.scroll_vertical = keep

# ---------------------------------------------------------- upgrades tab

func build_upgrades():
	body.add_child(wrap_lbl("Upgrades improve your own ship and the whole fleet. Costs grow per level.", 8, C_DIM, 600))
	if remote_shop():
		body.add_child(guide_note("outfit", "Upgrades"))
	for u in g.db.data.UP:
		var lvl := int(g.S.upgrades[u.key])
		var cost: int = g.price(u.base, u.grow, lvl)
		var maxed := lvl >= int(u.max)
		var um: Dictionary = g.upgrade_mats(lvl)
		var ptxt: String = g.fmt(cost) + " CR" + ("" if um.is_empty() else "\n+ " + g.db.mats_text(um))
		var b := shop_gate(btn(("MAX" if maxed else ptxt), func(): g.buy_upgrade(u.key), maxed or not g.industry.can_pay(cost, um), g.industry.missing_text(cost, um)), "outfit", not maxed, ptxt)
		b.custom_minimum_size.x = 140
		var info := vbox([lbl(u.name + "  Lv " + str(lvl) + "/" + str(int(u.max)), 16), lbl(u.desc, 8, C_DIM)])
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var pb := bar(120, 6, C_ACC)
		pb.value = float(lvl) / float(u.max)
		body.add_child(hbox([info, pb, b]))

# ---------------------------------------------------------- shipyard tab

func stat_line(name: String, a: float, b: float, fmt := "%d") -> HBoxContainer:
	var d := b - a
	var col := C_TEXT if absf(d) < 0.001 else (Color("#7be07b") if d > 0 else C_BAD)
	var l1 := lbl(name, 8, C_DIM)
	l1.custom_minimum_size.x = 110
	var l2 := lbl(fmt % b, 8, col)
	l2.custom_minimum_size.x = 70
	var l3 := lbl(("" if absf(d) < 0.001 else ("+" if d > 0 else "") + fmt % d), 8, col)
	return hbox([l1, l2, l3])

func hull_stats(i: int) -> Dictionary:
	var h: Dictionary = g.db.hull(i)
	return {"Mining power": 45.0 * float(h.hp), "Cargo bonus": float(h.cap), "Top speed": 200.0 * float(h.spd), "Accel (t/m)": float(h.thrust) / float(h.mass) * 100.0,
		"Turn rate": float(h.turn), "Weapon mounts": float(h.mounts), "Companions": float(h.drones), "Cooling x": float(h.cool), "Reactor x": float(h.energy), "Mass": float(h.mass)}

func build_shipyard():
	var remote := remote_shop()
	if sel_hull < 0 or (remote and not g.S.hull_owned.has(sel_hull)):
		sel_hull = int(g.S.hull_id)
	if remote:
		body.add_child(guide_note("yard", "New hulls and equipment"))
	var cols := HBoxContainer.new()
	body.add_child(cols)
	# hull list
	var list := VBoxContainer.new()
	list.custom_minimum_size.x = 240
	cols.add_child(list)
	var tiers := ["", "TIER 1 CIVILIAN PROSPECTORS", "TIER 2 COMMERCIAL VESSELS", "TIER 3 SPECIALIST INDUSTRIAL", "TIER 4 HEAVY CAPITAL", "TIER 5 EXOTIC"]
	for t in range(1, 6):
		var any := false
		for i in range(g.db.data.HULLS.size()):
			any = any or (int(g.db.hull(i).tier) == t and (not remote or g.S.hull_owned.has(i)))
		if not any:
			continue
		list.add_child(lbl(tiers[t], 8, C_ACC))
		for i in range(g.db.data.HULLS.size()):
			var h: Dictionary = g.db.hull(i)
			if int(h.tier) != t:
				continue
			var owned: bool = g.S.hull_owned.has(i)
			if remote and not owned:
				continue
			var tag = " [ACTIVE]" if i == int(g.S.hull_id) else (" (owned)" if owned else "  " + g.fmt(g.hull_cost(i)) + " CR")
			var b := btn(h.name + tag, func(): sel_hull = i, false, h.desc + "\nRole: " + h.role, 8)
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			if i == sel_hull:
				b.add_theme_color_override("font_color", C_GOLD)
			list.add_child(hbox([icon(g.drawer.hull_sprite(i).tex, 1.0), b]))
	# preview and stats
	var mid := VBoxContainer.new()
	mid.custom_minimum_size.x = 300
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(mid)
	var pv = Preview.new(g)
	pv.hull = sel_hull
	mid.add_child(pv)
	var h: Dictionary = g.db.hull(sel_hull)
	mid.add_child(lbl(h.name.to_upper() + "  •  " + h.role, 16, C_GOLD))
	mid.add_child(wrap_lbl(h.desc + (". Special: " + str(h.special) if h.has("special") else ""), 8, C_DIM, 290))
	var a := hull_stats(int(g.S.hull_id))
	var b2 := hull_stats(sel_hull)
	for k in a:
		mid.add_child(stat_line(k, float(a[k]), float(b2[k]), "%.1f" if float(b2[k]) < 10 else "%d"))
	var lock: String = g.hull_lock(sel_hull)
	if sel_hull != int(g.S.hull_id):
		var owned2: bool = g.S.hull_owned.has(sel_hull)
		var mats: Dictionary = h.get("mats", {})
		var label = "Fly this hull" if owned2 else "Buy " + g.fmt(g.hull_cost(sel_hull)) + " CR" + ("" if mats.is_empty() else " + " + g.db.mats_text(mats))
		mid.add_child(shop_gate(btn(label, func(): g.select_hull(sel_hull), lock != "" or (not owned2 and not g.industry.can_pay(g.hull_cost(sel_hull), mats)), g.industry.missing_text(g.hull_cost(sel_hull), mats)), "yard", not owned2, label))
		if lock != "":
			mid.add_child(lbl(lock, 8, C_BAD))
	# mastery
	mid.add_child(spacer())
	var m: Dictionary = g.progress.mastery()
	mid.add_child(lbl("MASTERY " + str(g.progress.mastery_level()) + "/5  (" + str(int(m.xp)) + " xp)  " + g.db.hull(int(g.S.hull_id)).name, 8, Color("#c79bff")))
	var specs := HBoxContainer.new()
	for sp in g.db.data.MASTERY:
		var active: bool = str(m.spec) == sp.key
		var tip: String = sp.desc + ":\nRank 1 (Lv1): " + sp.ranks[0] + "\nRank 2 (Lv3): " + sp.ranks[1] + "\nRank 3 (Lv5): " + sp.ranks[2]
		var sb2 := btn(("> " if active else "") + sp.name, func(): g.progress.choose_spec(sp.key), g.progress.mastery_level() < 1, tip, 8)
		specs.add_child(sb2)
	mid.add_child(specs)
	if str(m.spec) != "":
		var rank: int = g.ship.spec(str(m.spec))
		for sp in g.db.data.MASTERY:
			if sp.key == m.spec:
				for r in range(3):
					mid.add_child(lbl(("✓ " if rank > r else "  ") + sp.ranks[r], 8, Color("#7be07b") if rank > r else C_DIM))
	# equipment
	var eqcol := VBoxContainer.new()
	eqcol.custom_minimum_size.x = 330
	eqcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(eqcol)
	eqcol.add_child(lbl("EQUIPMENT", 16, C_ACC))
	var grid := GridContainer.new()
	grid.columns = 3
	for slot in g.db.slots:
		var cur: Dictionary = g.db.eq(slot, int(g.S.equipment[slot]))
		var sbn := btn(slot.to_upper() + "\n" + cur.name, func(): sel_slot = slot, false, "", 8)
		sbn.custom_minimum_size = Vector2(110, 30)
		if slot == sel_slot:
			sbn.add_theme_color_override("font_color", C_GOLD)
		grid.add_child(sbn)
	eqcol.add_child(grid)
	var items: Array = g.db.data.EQUIPMENT[sel_slot]
	var curi := int(g.S.equipment[sel_slot])
	for i in range(items.size()):
		var e: Dictionary = items[i]
		var owned3: bool = g.S.owned[sel_slot].has(i)
		if remote and not owned3 and i != curi:
			continue
		var lk: String = g.equip_lock(sel_slot, i)
		var mats2: Dictionary = e.get("mats", {})
		var price_t = "ACTIVE" if i == curi else ("Fit" if owned3 else g.fmt(float(e.cost)) + " CR" + ("" if mats2.is_empty() else " + mats"))
		var tip2: String = e.desc + "\n" + eq_summary(sel_slot, e) + ("\nCost: " + g.db.mats_text(mats2) if not mats2.is_empty() else "") + ("\n" + lk if lk != "" else "")
		var eb := shop_gate(btn(price_t, func(): g.equip(sel_slot, i), i == curi or lk != "" or (not owned3 and not g.industry.can_pay(float(e.cost), mats2)), tip2, 8), "gear", not owned3 and lk == "", str(price_t))
		eb.custom_minimum_size.x = 92
		var info := vbox([lbl(e.name, 8, C_GOLD if i == curi else (C_TEXT if lk == "" else C_DIM)), wrap_lbl(eq_summary(sel_slot, e), 8, C_DIM, 220), wrap_lbl(eq_delta(sel_slot, items[curi], e), 8, Color("#9fe8ff"), 220)])
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		eqcol.add_child(hbox([info, eb]))
	eqcol.add_child(spacer())
	eqcol.add_child(lbl("LOADOUTS", 8, C_ACC))
	for k in range(4):
		var l: Dictionary = g.S.loadouts[k]
		var name: String = l.get("name", "Loadout " + str(k + 1))
		var text = name + (": " + g.db.hull(int(l.hull)).name if not l.is_empty() else " (empty)")
		var row := hbox([lbl(text, 8), btn("Save", func(): g.save_loadout(k, "Loadout " + str(k + 1)), false, "Store current hull and equipment", 8),
			btn("Apply", func(): g.notify(g.apply_loadout(k)), l.is_empty(), "", 8)])
		eqcol.add_child(row)

func eq_summary(slot: String, e: Dictionary) -> String:
	match slot:
		"weapon": return str(e.kind).to_upper() + " dmg x" + str(e.dmg) + " • range " + str(e.range) + " • " + str(e.energy) + " E/s • " + str(e.heat) + " heat/s"
		"engine": return "thrust x" + str(e.thrust) + " • speed x" + str(e.speed) + " • turn x" + str(e.turn) + " • mass " + str(e.mass)
		"cargo": return "+" + str(e.cap) + " cargo • mass " + str(e.mass)
		"reactor": return str(e.output) + " E/s • capacitor " + str(e.capacitor) + (" • +" + str(e.heat) + " heat/s" if int(e.heat) > 0 else "")
		"scanner": return "range " + str(e.range) + " • rare +" + str(int(float(e.rare) * 100)) + "%"
		"tractor": return "reach " + str(e.reach) + " • " + str(e.rate) + " ore/s • " + str(e.streams) + " streams"
		"bay": return str(e.drones.size()) + " companions"
		"cooling": return str(e.cool) + " cooling/s • buffer " + str(e.buffer)
		"aux": return str(e.desc)
	return ""

func eq_delta(slot: String, a: Dictionary, b: Dictionary) -> String:
	var keys := {"weapon": ["dmg", "range", "energy", "heat"], "engine": ["thrust", "speed", "turn", "mass"], "cargo": ["cap", "mass"], "reactor": ["output", "capacitor"],
		"scanner": ["range", "rare"], "tractor": ["reach", "rate", "streams"], "cooling": ["cool", "buffer"], "bay": [], "aux": []}
	var parts: Array = []
	for k in keys[slot]:
		var d := float(b.get(k, 0)) - float(a.get(k, 0))
		if absf(d) > 0.001:
			parts.append(k + " " + ("+" if d > 0 else "") + str(snappedf(d, 0.01)))
	return "vs fitted: " + (", ".join(parts) if not parts.is_empty() else "same")

# -------------------------------------------------------------- fleet tab

func build_fleet_tab():
	var w: Dictionary = g.world()
	var wi := int(g.S.current)
	var counts := {}
	for u in w.units:
		counts[int(u.kind)] = int(counts.get(int(u.kind), 0)) + 1
	var info := lbl("", 8, C_DIM)
	add_live(info, func():
		var mined := 0.0
		var hauled := 0.0
		for u in w.units:
			mined += float(u.mined)
			hauled += float(u.hauled)
		return str(w.units.size()) + " vehicles at " + g.db.planets[wi].name + " • " + str(g.progress.units_total()) + " corporation-wide • lifetime here: " + g.fmt(mined) + " ore cut, " + g.fmt(hauled) + " hauled")
	info.text = "…"
	body.add_child(info)
	body.add_child(header("Fleets"))
	var fleet_names: Array = []
	for f in g.S.fleets:
		fleet_names.append(f.name)
	var res_names := ["Any resource"]
	var res_ids := [-1]
	for r in g.db.planets[wi].resources:
		if not res_ids.has(int(r)):
			res_ids.append(int(r))
			res_names.append(g.db.res(int(r)).name)
	for fi in range(g.S.fleets.size()):
		var f: Dictionary = g.S.fleets[fi]
		var n := 0
		for u in w.units:
			if int(u.get("fleet", 0)) == fi:
				n += 1
		var name := LineEdit.new()
		name.text = f.name
		name.custom_minimum_size.x = 150
		name.add_theme_font_size_override("font_size", fs(8))
		name.text_submitted.connect(func(t): f.name = t; name.release_focus(); refresh())
		name.focus_exited.connect(func(): f.name = name.text)
		var sectors := ["All sectors"]
		for k in range(8):
			sectors.append("Sector " + str(k + 1))
		body.add_child(hbox([name, lbl(str(n) + " here", 8, C_DIM),
			option(sectors, int(f.sector) + 1, func(i): f.sector = i - 1),
			option(g.fleet.BEHAVIORS, g.fleet.BEHAVIORS.find(str(f.behavior)), func(i): f.behavior = g.fleet.BEHAVIORS[i]),
			option(res_names, maxi(0, res_ids.find(int(f.pref))), func(i): f.pref = res_ids[i])]))
	body.add_child(btn("+ New fleet", func(): g.S.fleets.append({"name": "Fleet " + str(g.S.fleets.size() + 1), "sector": -1, "behavior": "balanced", "pref": -1}), g.S.fleets.size() >= 8, "", 8))
	body.add_child(header("Build vehicles"))
	var fpw: Vector2 = g.industry.power(wi)
	body.add_child(wrap_lbl("Vehicles draw %d of this planet's %d power (grid demand %d). Each extra vehicle raises every vehicle's draw; an underpowered grid slows the fleet and cuts its mining. Prices climb steeply with each unit of a kind." % [int(g.industry.fleet_power(wi)), int(fpw.x), int(fpw.y)], 8, C_BAD if fpw.x < fpw.y else C_DIM, 600))
	if remote_shop():
		body.add_child(guide_note("fleet", "Drones and vehicles"))
	else:
		body.add_child(hbox([lbl("Assign new vehicles to:", 8, C_DIM), option(fleet_names, build_fleet, func(i): build_fleet = i)]))
	for k in range(0 if remote_shop() else g.db.data.UNITS.size()):
		var u: Dictionary = g.db.unit(k)
		var cost: int = g.unit_cost(k)
		var lock: String = g.unit_lock(k)
		var mats: Dictionary = u.get("mats", {})
		var b := shop_gate(btn(g.fmt(cost) + " CR" + ("" if mats.is_empty() else " + mats"), func(): g.buy_unit(k, build_fleet), lock != "" or not g.industry.can_pay(cost, mats), lock if lock != "" else g.industry.missing_text(cost, mats), 8), "fleet", lock == "", g.fmt(cost) + " CR")
		b.custom_minimum_size.x = 120
		var stats := str(u.role).to_upper() + " • power " + str(u.get("power", 0)) + " • speed " + str(u.spd) + (" • dmg " + str(u.dmg) if float(u.dmg) > 0 else "") + (" • cargo " + str(u.cap) if int(u.cap) > 0 else "")
		var inf := vbox([lbl(u.name + "  ×" + str(counts.get(k, 0)), 8, C_TEXT if lock == "" else C_DIM), wrap_lbl(u.desc, 8, C_DIM, 300), lbl(stats + ("   " + lock if lock != "" else ""), 8, C_BAD if lock != "" else C_DIM)])
		inf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var ic := icon(g.drawer.unit_sprite(k).tex, 2.0)
		ic.custom_minimum_size = Vector2(64, 28)
		body.add_child(hbox([ic, inf, b]))
	body.add_child(header("Vehicles"))
	var open_planets: Array = []
	var open_names: Array = ["Relocate…"]
	for pi in range(g.db.planets.size()):
		if g.progress.planet_open(pi) and pi != wi:
			open_planets.append(pi)
			open_names.append("→ " + g.db.planets[pi].name)
	for k in counts:
		var u: Dictionary = g.db.unit(int(k))
		var kk := int(k)
		body.add_child(hbox([lbl(u.name + " ×" + str(counts[k]), 8, C_TEXT),
			option(["Assign all to…"] + fleet_names, 0, func(i):
				if i > 0:
					for x in w.units:
						if int(x.kind) == kk and not x.get("companion", false):
							x.fleet = i - 1),
			option(open_names, 0, func(i):
				if i > 0:
					var moved := 0
					for x in w.units.duplicate():
						if int(x.kind) == kk and not x.get("companion", false):
							g.fleet.relocate(x, wi, open_planets[i - 1])
							moved += 1
					g.notify(str(moved) + " " + u.name + " relocating to " + g.db.planets[open_planets[i - 1]].name))]))
	var shown := 0
	for x in w.units:
		if shown >= 40:
			body.add_child(lbl("… and " + str(w.units.size() - 40) + " more", 8, C_DIM))
			break
		shown += 1
		var u: Dictionary = g.db.unit(int(x.kind))
		var cap: int = g.fleet.capacity(x)
		var task := lbl("", 8, C_DIM)
		task.custom_minimum_size.x = 160
		add_live(task, func(): return g.fleet.task(x) + ("  " + str(g.total(x.cargo)) + "/" + str(cap) if cap > 0 else ""))
		task.text = g.fleet.task(x)
		var prod := lbl("", 8, C_DIM)
		add_live(prod, func(): return "cut " + g.fmt(float(x.mined)) + " • hauled " + g.fmt(float(x.hauled)))
		var nm := lbl(u.name + " #" + str(x.uid) + (" (escort)" if x.get("companion", false) else ""), 8, C_TEXT)
		nm.custom_minimum_size.x = 170
		var row := hbox([nm, option(fleet_names, int(x.get("fleet", 0)), func(i): x.fleet = i), task, prod])
		if not x.get("companion", false):
			row.add_child(option(open_names, 0, func(i):
				if i > 0:
					g.fleet.relocate(x, wi, open_planets[i - 1])))
		body.add_child(row)

# ----------------------------------------------------------- industry tab

func build_industry():
	var wi := int(g.S.current)
	var w: Dictionary = g.world()
	if g.goals_ui:
		g.goals_ui.build(body)
	var pw: Vector2 = g.industry.power(wi)
	body.add_child(lbl("Power " + str(int(pw.x)) + " supply / " + str(int(pw.y)) + " demand (vehicles " + str(int(g.industry.fleet_power(wi))) + ")" + ("  (UNDERPOWERED)" if pw.x < pw.y else "") + "   •   Storage " + str(g.industry.stock_total()) + "/" + str(g.industry.storage_cap()), 8, C_BAD if pw.x < pw.y else C_DIM))
	body.add_child(header("Station position on the ring"))
	var local: int = g.rocks.local_ore(wi)
	var total: int = g.rocks.remaining(w)
	var share := 0.0 if total <= 0 else float(local) / float(total)
	body.add_child(lbl("The ring turns past the station: a full turn takes about %d min. Ore within reach now: %s of %s left on the ring." % [int(g.ring_turn_minutes(wi)), g.fmt(float(local)), g.fmt(float(total))], 8, C_DIM))
	var rc: float = g.relocate_cost(wi)
	var rb := btn("Relocate station to the richest arc\n" + g.fmt(rc) + " CR", func(): g.relocate_station(), float(g.S.credits) < rc or total <= 0,
		"Moves the station along the ring so the densest untouched arc flows in next. Vehicles and structures move with it. Worth it when the nearby belt is stripped (%d%% of the ring's ore is in reach)." % int(share * 100.0), 8)
	rb.custom_minimum_size = Vector2(300, 34)
	body.add_child(rb)
	build_sectors(wi)
	body.add_child(header("Construct at " + g.db.planets[wi].name))
	if remote_shop():
		body.add_child(guide_note("modules", "Station modules"))
	var grid := GridContainer.new()
	grid.columns = 3
	for b in ([] if remote_shop() else g.db.data.STRUCTURES):
		var ok: bool = g.industry.can_build(b.key)
		var tip: String = b.desc + ("" if ok else "\nRequires research: " + g.db.tech_by_key[b.research].name)
		var bt := shop_gate(btn(b.name + "\n" + g.fmt(float(b.cost)) + " CR", func(): g.industry.build(b.key, wi), not ok or float(g.S.credits) < float(b.cost), tip, 8), "modules", ok, b.name + "\n" + g.fmt(float(b.cost)) + " CR")
		bt.custom_minimum_size = Vector2(190, 34)
		grid.add_child(bt)
	body.add_child(grid)
	body.add_child(header("Installations here"))
	if w.structures.is_empty():
		body.add_child(lbl("None yet. Field depots shorten hauling; refineries and plants turn ore into products.", 8, C_DIM))
	for b in w.structures:
		var def: Dictionary = g.db.struct_by_key[b.key]
		var st := lbl("", 8, C_DIM)
		st.custom_minimum_size.x = 260
		add_live(st, func(): return str(b.get("status", "")))
		st.text = str(b.get("status", ""))
		var row := hbox([icon(g.drawer.building_sprite(b.key).tex, 1.0), lbl(def.name, 8)])
		if b.key in ["refinery", "factory"]:
			var recs: Array = g.industry.available_recipes(b.key)
			var names := ["Auto (goal first, then best value)"]
			var keys := ["auto"]
			for r in recs:
				keys.append(r.key)
				var outs: Array = []
				for k in r.out:
					outs.append(g.db.res(int(k)).name)
				names.append(", ".join(outs) + " ← " + g.db.mats_text(r.inp))
			row.add_child(option(names, maxi(0, keys.find(str(b.get("recipe", "auto")))), func(i): b.recipe = keys[i]))
			var pb := bar(80, 6, C_GOLD)
			add_live(pb, func(): return float(b.get("prog", 0.0)))
			row.add_child(pb)
		row.add_child(st)
		body.add_child(row)
	body.add_child(header("Corporate stock"))
	body.add_child(wrap_lbl("Money ores are sold the moment they are delivered. Crafting materials are kept for the bench (X) and your plants. The exchange buys materials back at half price and sells them at full price.", 8, C_DIM, 700))
	var sg := GridContainer.new()
	sg.columns = 3
	for i in range(g.db.res_count):
		if g.db.is_money(i):
			continue
		var have := int(g.S.stock[i])
		if have <= 0 and not g.S.discovered.get(str(i), false):
			continue
		var r: Dictionary = g.db.res(i)
		var name := lbl(r.name + "  T" + str(g.db.tier(i)), 8, g.db.rarity_color(g.db.rarity(i)))
		name.custom_minimum_size.x = 120
		var cnt := lbl("", 8, C_TEXT)
		cnt.custom_minimum_size.x = 40
		add_live(cnt, func(): return str(int(g.S.stock[i])))
		cnt.text = str(have)
		var bp: float = g.industry.material_buy_price(i)
		var buy := shop_gate(btn("Buy 10", func(): g.industry.buy_material(i, 10), float(g.S.credits) < bp * 10.0, "10 for " + g.fmt(bp * 10.0) + " CR", 8), "gear", true, "Buy")
		var sell := shop_gate(btn("Sell 10", func(): g.industry.sell_stock(i, 10), have <= 0, "Half price: about " + g.fmt(g.economy.price(i, wi) * 0.5) + " CR each", 8), "gear", true, "Sell")
		buy.custom_minimum_size.x = 52
		sell.custom_minimum_size.x = 52
		var cell := hbox([name, cnt, buy, sell])
		cell.custom_minimum_size.x = 300
		sg.add_child(cell)
	body.add_child(sg)
	body.add_child(header("Megastructures"))
	for m in g.db.data.MEGA:
		var stt: Dictionary = g.industry.mega_state(m.key)
		var ok2: bool = g.has_tech(m.research)
		var line := vbox([lbl(m.name, 16, C_GOLD if ok2 else C_DIM), lbl(m.desc, 8, C_DIM)])
		line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var right := VBoxContainer.new()
		if stt.is_empty():
			right.add_child(btn("Survey site at " + g.db.planets[wi].name, func(): g.industry.mega_start(m.key, wi), not ok2, "Requires " + g.db.tech_by_key[m.research].name, 8))
		elif int(stt.stage) >= m.stages.size():
			right.add_child(lbl("COMPLETE at " + g.db.planets[int(stt.planet)].name, 8, Color("#7be07b")))
		else:
			var s: Dictionary = m.stages[int(stt.stage)]
			right.add_child(lbl("Stage " + str(int(stt.stage) + 1) + "/" + str(m.stages.size()) + ": " + s.name + " (" + g.db.planets[int(stt.planet)].name + ")", 8))
			if stt.funded:
				var pb3 := bar(180, 6, C_GOLD)
				add_live(pb3, func(): return float(stt.progress))
				right.add_child(pb3)
			else:
				right.add_child(lbl(g.fmt(float(s.credits)) + " CR + " + g.db.mats_text(s.mats), 8, C_DIM))
				right.add_child(btn("Supply stage", func(): g.industry.mega_fund(m.key), not g.industry.can_pay(float(s.credits), s.mats), g.industry.missing_text(float(s.credits), s.mats), 8))
		body.add_child(hbox([line, right]))

## Ring sectors: claim the arcs your vehicles may work and put outposts in them.
func build_sectors(wi: int):
	var cl = g.claims
	body.add_child(header("Ring sectors (%d of %d claimed)" % [cl.owned_count(wi), cl.SECTORS]))
	body.add_child(wrap_lbl("Vehicles only mine in sectors you own. Claims must border one you hold, and each claim on this planet costs more than the last. An outpost is a drop-off depot inside the sector.", 8, C_DIM, 700))
	var grid := GridContainer.new()
	grid.columns = 2
	for k in range(cl.SECTORS):
		var s: Dictionary = cl.sectors(wi)[k]
		var mine: bool = cl.owned(wi, k)
		var other: bool = g.factions.is_ai(str(s.owner))
		var state := "Home (station)" if bool(s.home) else ("Yours" + (", outpost" if cl.has_outpost(wi, k) else ", beacon") if mine else ("Held by " + str(g.factions.def(str(s.owner)).short) if other else "Unclaimed"))
		var name := lbl("Sector %d  •  %s  •  %s ore" % [k + 1, state, g.fmt(float(cl.ore_in(wi, k)))], 8, C_GOLD if mine else (g.factions.color(str(s.owner)) if other else C_DIM))
		name.custom_minimum_size.x = 250
		var act: Button
		if not mine:
			var lock: String = cl.claim_lock(wi, k)
			act = btn("Claim  " + g.fmt(cl.claim_cost(wi)) + " CR", func(): cl.claim(wi, k), lock != "", lock if lock != "" else "Plant a claim beacon: your vehicles start working this sector.", 8)
		elif not bool(s.home) and not cl.has_outpost(wi, k):
			var lock2: String = cl.outpost_lock(wi, k)
			act = btn("Outpost  " + g.fmt(cl.outpost_cost(wi)) + " CR", func(): cl.build_outpost(wi, k), lock2 != "", lock2 if lock2 != "" else "Build a drop-off depot in this sector so vehicles working it unload nearby.", 8)
		var cell := hbox([name] if act == null else [name, act])
		cell.custom_minimum_size.x = 360
		grid.add_child(cell)
	body.add_child(grid)

## Factions window (stage 4 pages live in ui_diplomacy.gd).
var dip_ui

func dip_page(p: String):
	if dip_ui == null:
		dip_ui = preload("res://src/ui_diplomacy.gd").new(self)
	dip_ui.page = p

func build_factions():
	if dip_ui == null:
		dip_ui = preload("res://src/ui_diplomacy.gd").new(self)
	dip_ui.build_factions(body)

var war_fleet := 0

## Goals window: galaxy share, victory paths, milestones and the war arc.
func build_goals():
	var eg = g.endgame
	var share: float = eg.galaxy_share()
	body.add_child(wrap_lbl("Galaxy share is the main measure of your corporation: the part of every ring sector in the galaxy that you hold. Milestones mark progress in eight areas. Each victory path can be won once, and you can keep playing after winning.", 8, C_DIM, 760))
	var sb := bar(300, 10, C_GOLD)
	sb.value = share
	sb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	body.add_child(hbox([lbl("Galaxy share %.1f%%" % (share * 100.0), 16, C_GOLD), sb]))
	body.add_child(header("VICTORY PATHS"))
	for p in eg.PATHS:
		var pb := bar(220, 8, Color("#7be07b") if eg.won(p) else C_GOLD)
		pb.value = eg.path_progress(p)
		pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var nm: String = str(eg.PATHS[p].name) + ("  (WON)" if eg.won(p) else "  %d%%" % int(eg.path_progress(p) * 100.0))
		var info := vbox([lbl(nm, 8, Color("#7be07b") if eg.won(p) else C_TEXT), wrap_lbl(str(eg.PATHS[p].desc), 8, C_DIM, 460)])
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		body.add_child(hbox([info, pb]))
	body.add_child(header("MILESTONES  •  %d of %d" % [eg.milestone_count(), eg.CATS.size() * 3]))
	for cat in eg.CATS:
		var parts: Array = []
		for t in range(3):
			var m: Array = eg.MILESTONES[cat][t]
			parts.append(("✓ " if eg.reached(cat, t) else "○ ") + str(m[1]))
		body.add_child(hbox([lbl(str(eg.CAT_NAMES[cat]), 8, C_TEXT), lbl("   ".join(parts), 8, C_GOLD if eg.tier_of(cat) > 0 else C_DIM)]))
	var a: Dictionary = eg.state().arc
	body.add_child(header("VHARR INCURSION"))
	var txt := "Quiet for now. The Vharr launch a major offensive once your territory grows large."
	if a.get("done", false):
		txt = "Broken. The Vharr offensive was defeated."
	elif not a.is_empty():
		txt = "Under way against %s: wave %d of %d%s." % [g.db.planets[int(a.wi)].name, int(a.wave) + 1, eg.ARC_WAVES, " is attacking" if a.get("live", false) else " arrives in %ds" % int(maxf(0.0, float(a.t)))]
	body.add_child(wrap_lbl(txt, 8, C_TEXT, 760))
	body.add_child(wrap_lbl("Concord relic sites: %d recovered. Look for a glowing site on the fourth planet you chart and beyond, then hold your ship next to it to excavate." % int(g.S.stats.get("relics", 0)), 8, C_DIM, 760))

## Colonies window: found a colony from a template, raise hubs, set taxes.
func build_colonies():
	var co = g.colonies
	var wi := int(g.S.current)
	body.add_child(wrap_lbl("Settle a planet where you hold %d sectors. Colonies live in space, as orbital stations, ring habitats or colonies dug into large asteroids. Each colony follows a template that sets its bonus and its station's look. Population grows when you supply Fuel cells (and Electronics at hubs) and pays taxes, so a planet keeps earning after its belt is cleared. Colonies let you claim sectors two steps from your own; a hub reaches the whole planet and stops factions spreading there. Colonies are run by star system: each system supports two colonies plus two per hub (this system: %d of %d, tax efficiency %d%%)." % [co.COLONY_SECTORS, co.region_worlds(co.region(wi)).size(), co.admin_cap(co.region(wi)), int(co.efficiency(co.region(wi)) * 100.0)], 8, C_DIM, 760))
	var st: int = co.stage(wi)
	body.add_child(header(g.db.planets[wi].name.to_upper() + "  •  " + str(co.STAGES[st])))
	if st == 0:
		var lock: String = co.found_lock(wi)
		body.add_child(lbl("Founding costs %s CR + 40 Steel, 10 Electronics, 12 Fuel cells" % g.fmt(co.colony_cost(wi)), 8, C_TEXT))
		for t in co.ORDER:
			var d: Dictionary = co.TEMPLATES[t]
			var b := btn("Found a " + str(d.name) + " " + str(co.FORM_NAMES[co.FORMS[t]]), func(): co.found(wi, t), lock != "", lock if lock != "" else str(d.desc), 8)
			b.custom_minimum_size = Vector2(240, 30)
			var info := wrap_lbl(str(d.desc), 8, d.col, 480)
			body.add_child(hbox([b, info]))
	else:
		var c: Dictionary = co.colony(wi)
		var d: Dictionary = co.TEMPLATES[str(c.template)]
		body.add_child(lbl(str(d.name) + ": " + str(d.desc), 8, d.col))
		var pb := bar(240, 8, d.col)
		add_live(pb, func(): return float(c.pop) / maxf(1.0, co.pop_cap(wi)))
		body.add_child(hbox([lbl("Population %d of %d" % [int(c.pop), int(co.pop_cap(wi))], 8, C_TEXT), pb]))
		body.add_child(lbl("Taxes %s CR/s  •  goods supplied %d%%  •  earned %s CR in total" % [g.fmt(co.tax_rate(wi)), int(float(c.get("met", 1.0)) * 100.0), g.fmt(float(c.made))], 8, C_DIM))
		var pols: Array = ["low", "normal", "high"]
		var names: Array = []
		for p in pols:
			names.append(co.POLICY[p].name)
		body.add_child(hbox([lbl("Tax policy", 8, C_TEXT), option(names, pols.find(str(c.policy)), func(i): co.set_policy(wi, pols[i]))]))
		# budget and automation
		body.add_child(header("BUDGET AND AUTOMATION"))
		var shares: Array = []
		for sh in co.BUDGET_SHARES:
			shares.append("Keep %d%% of taxes" % int(sh * 100.0))
		var fl := lbl("Colony funds: %s CR" % g.fmt(float(c.funds)), 8, C_GOLD)
		add_live(fl, func(): return "Colony funds: %s CR" % g.fmt(float(c.funds)))
		body.add_child(hbox([lbl("Budget", 8, C_TEXT), option(shares, co.BUDGET_SHARES.find(float(c.budget)), func(i): c.budget = co.BUDGET_SHARES[i]), fl]))
		body.add_child(wrap_lbl("The colony spends its funds on these jobs automatically, top first. Untick a job to stop it.", 8, C_DIM, 760))
		var jobs_all: Array = (c.jobs as Array).duplicate()
		for jk in co.JOBS:
			if not jobs_all.has(jk):
				jobs_all.append(jk)
		for jk in jobs_all:
			var on: bool = (c.jobs as Array).has(jk)
			var row := hbox([check_btn(str(co.JOBS[jk]), on, func(_v): co.toggle_job(wi, jk))])
			if on:
				row.add_child(btn("▲", func(): co.move_job(wi, jk, -1), false, "Raise priority", 8))
				row.add_child(btn("▼", func(): co.move_job(wi, jk, 1), false, "Lower priority", 8))
			body.add_child(row)
		var tn: Array = ["0", "1", "2", "4", "6"]
		body.add_child(hbox([lbl("Point-defence batteries to keep", 8, C_TEXT), option(tn, tn.find(str(int(c.turrets))), func(i): c.turrets = int(tn[i]))]))
		var fcls: Array = ["fighter", "gunship", "corvette", "frigate", "destroyer", "cruiser"]
		var fr := hbox([lbl("Fleet requirement", 8, C_TEXT)])
		for fk in fcls:
			var have := int((c.fleet_req as Dictionary).get(fk, 0))
			var opts: Array = ["%s 0" % g.combat.cls(fk).name, "%s 2" % g.combat.cls(fk).name, "%s 4" % g.combat.cls(fk).name, "%s 8" % g.combat.cls(fk).name]
			fr.add_child(option(opts, [0, 2, 4, 8].find(have) if [0, 2, 4, 8].has(have) else 0, func(i): co.set_fleet_req(wi, fk, [0, 2, 4, 8][i])))
		body.add_child(fr)
		var tr := hbox([lbl("Production targets", 8, C_TEXT)])
		for ri in co.TARGETABLE:
			var cur := int((c.targets as Dictionary).get(str(ri), 0))
			var lv: Array = [0, 20, 50, 100]
			var o2: Array = []
			for x in lv:
				o2.append("%s %s" % [g.db.res(ri).name, "off" if x == 0 else str(x)])
			tr.add_child(option(o2, lv.find(cur) if lv.has(cur) else 0, func(i): co.set_target(wi, ri, lv[i])))
		body.add_child(tr)
		var others: int = co.region_worlds(co.region(wi)).size() - 1
		body.add_child(btn("Apply these settings to the %d other colon%s in this system" % [others, "y" if others == 1 else "ies"], func(): co.apply_region(wi), others <= 0, "Regional administration: one set of policies for the whole system.", 8))
		if st == 1:
			var hl: String = co.hub_lock(wi)
			body.add_child(btn("Raise to a hub  %s CR + 30 Hull plating, 10 Machinery, 4 Adv components" % g.fmt(co.hub_cost(wi)), func(): co.raise_hub(wi), hl != "", hl if hl != "" else "A system capital: shipyard, +4 command points, influence over the whole planet.", 8))
	body.add_child(header("YOUR SETTLEMENTS"))
	var any := false
	for k in range(g.S.worlds.size()):
		if co.stage(k) > 0:
			any = true
			var c2: Dictionary = co.colony(k)
			body.add_child(lbl("%s  •  %s %s  •  %d people  •  %s CR/s" % [g.db.planets[k].name, co.TEMPLATES[str(c2.template)].name, co.STAGES[co.stage(k)].to_lower(), int(c2.pop), g.fmt(co.tax_rate(k))], 8, co.TEMPLATES[str(c2.template)].col))
	if not any:
		body.add_child(lbl("None yet.", 8, C_DIM))

## Military window: shipyard queue, war fleets and doctrines, salvaged tech.
func build_military():
	var cb = g.combat
	var wi := int(g.S.current)
	var nv: Dictionary = cb.navy()
	var yard: bool = not cb.shipyard(wi).is_empty()
	body.add_child(wrap_lbl("Warships are built from credits and factory parts at a shipyard, one hull at a time. Command points (%d of %d used) grow with the sectors you hold. Raids only come where hostile factions live, or once your territory is large; your station and home sectors can never be taken." % [cb.command_used(), cb.command_cap()], 8, C_DIM, 760))
	body.add_child(header("Shipyard at " + g.db.planets[wi].name + ("" if yard else "  (none: build one in Industry)")))
	for q in nv.queue:
		var row := hbox([lbl(str(cb.cls(str(q.cls)).name) + " at " + g.db.planets[int(q.wi)].name, 8, C_TEXT)])
		var pb := bar(160, 6, C_GOLD)
		add_live(pb, func(): return float(q.prog))
		pb.value = float(q.prog)
		row.add_child(pb)
		body.add_child(row)
	var names: Array = []
	for f in nv.fleets:
		names.append(str(f.name))
	body.add_child(hbox([lbl("Assign new warships to:", 8, C_DIM), option(names, clampi(war_fleet, 0, names.size() - 1), func(i): war_fleet = i)]))
	var grid := GridContainer.new()
	grid.columns = 2
	for k in cb.ORDER:
		var c: Dictionary = cb.cls(k)
		var lock: String = cb.build_lock(k, wi)
		var mt: String = g.db.mats_text(cb.mats(k))
		var b := btn(str(c.name) + "\n" + g.fmt(float(c.cost)) + " CR + " + mt, func(): cb.order(k, wi, war_fleet), lock != "", lock if lock != "" else str(c.role), 8)
		b.custom_minimum_size = Vector2(250, 34)
		var best: Array = []
		for sz in ["small", "light", "medium", "heavy", "capital"]:
			if float(cb.COUNTER[k][sz]) >= 1.4:
				best.append(sz)
		var inf := vbox([lbl(str(c.role), 8, C_TEXT if lock == "" else C_DIM), lbl("Strong vs %s  •  %d CP" % ["/".join(best) if not best.is_empty() else "all-round", int(c.cp)], 8, C_DIM)])
		inf.custom_minimum_size.x = 250
		grid.add_child(hbox([b, inf]))
	body.add_child(grid)
	body.add_child(header("War fleets"))
	for fi in range(nv.fleets.size()):
		var f: Dictionary = nv.fleets[fi]
		var counts := {}
		for w in g.S.worlds:
			for s in w.get("warships", []):
				if str(s.fac) == "you" and int(s.fleet) == fi:
					counts[str(s.cls)] = int(counts.get(str(s.cls), 0)) + 1
		var comp: Array = []
		for k in counts:
			comp.append(str(counts[k]) + " " + str(cb.cls(k).name))
		var docs: Array = cb.DOCTRINES
		var tgt_names := ["No siege target"]
		var tgt_keys := [[-1, -1]]
		var secs: Array = g.claims.sectors(wi)
		for k in range(secs.size()):
			if g.factions.is_ai(str(secs[k].owner)):
				tgt_names.append("Sector %d (%s)" % [k + 1, g.factions.def(str(secs[k].owner)).short])
				tgt_keys.append([wi, k])
		var cur := 0
		for i in range(tgt_keys.size()):
			if tgt_keys[i] == f.get("target", [-1, -1]):
				cur = i
		var retreats := [0.1, 0.3, 0.5]
		body.add_child(hbox([lbl(str(f.name), 8, C_GOLD),
			option(docs.map(func(x): return x.capitalize()), maxi(0, docs.find(str(f.doctrine))), func(i): f.doctrine = docs[i]),
			option(["Retreat at 10%", "Retreat at 30%", "Retreat at 50%"], maxi(0, retreats.find(float(f.get("retreat", 0.3)))), func(i): f.retreat = retreats[i]),
			option(tgt_names, cur, func(i): f.target = tgt_keys[i]),
			check_btn("Replace losses", f.get("auto", true), func(on): f.auto = on)]))
		body.add_child(lbl(("  " + ", ".join(comp)) if not comp.is_empty() else "  No ships yet", 8, C_DIM))
		body.add_child(lbl("  " + str(cb.DOCTRINE_TEXT[str(f.doctrine)]), 8, C_DIM))
	body.add_child(btn("+ New war fleet", func(): nv.fleets.append({"name": "Battle group " + str(nv.fleets.size()), "doctrine": "aggressive", "retreat": 0.3, "target": [-1, -1], "auto": true, "want": {}}), nv.fleets.size() >= 4, "", 8))
	body.add_child(header("Faction technology"))
	body.add_child(wrap_lbl("Salvage foreign wrecks (fly your ship over them) for tech fragments. Every %d fragments reverse-engineer a faction module for all your warships. Carriers and dreadnoughts need at least one." % cb.FRAGMENTS, 8, C_DIM, 760))
	for k in cb.TECH:
		var t: Dictionary = cb.TECH[k]
		var got: bool = cb.has_tech(k)
		body.add_child(lbl(("✓ " if got else "  ") + str(t.name) + "  •  " + str(t.desc) + ("" if got else "  (%s fragments: %d/%d)" % [g.factions.def(str(t.fac)).short, int(nv.frag.get(str(t.fac), 0)), cb.FRAGMENTS]), 8, g.factions.color(str(t.fac)) if got else C_DIM))

func check_btn(text: String, on: bool, cb: Callable) -> Button:
	var b := Button.new()
	b.text = ("[x] " if on else "[ ] ") + text
	b.add_theme_font_size_override("font_size", 8)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func():
		cb.call(not on)
		refresh())
	return b

# ----------------------------------------------------------- research tab

func build_research():
	var top := lbl("", 16, C_TEXT)
	add_live(top, func(): return str(int(g.S.rp)) + " research points  •  " + str(int(g.S.blueprints)) + " blueprints  •  " + str(g.S.research.size()) + "/" + str(g.db.data.TECH.size()) + " technologies")
	top.text = "…"
	body.add_child(top)
	body.add_child(wrap_lbl("Research points come from laboratories, discoveries, rare cores, contracts and cleared belts. Blueprints come from rare asteroid cores. Gold-bordered entries need a unique blueprint found in the field. There are no skill trees: beyond your corporation's own technology, progress comes from the other factions' technology, below.", 8, C_DIM, 760))
	body.add_child(header("CORPORATION TECHNOLOGY  •  modular equipment, adaptable manufacturing, conventional weapons"))
	var cols := HBoxContainer.new()
	body.add_child(cols)
	var branches := ["Mining", "Engineering", "Robotics", "Logistics", "Manufacturing", "Energy", "Exotic"]
	for br in branches:
		var col := VBoxContainer.new()
		col.custom_minimum_size.x = 150
		col.add_child(lbl(br.to_upper(), 8, C_ACC))
		for t in g.db.data.TECH:
			if t.branch != br:
				continue
			var stt: String = g.progress.tech_state(t)
			var reqs: Array = []
			for q in t.req:
				reqs.append(g.db.tech_by_key[q].name)
			var tip: String = t.desc + ("\nRequires: " + ", ".join(reqs) if not reqs.is_empty() else "") + ("\nNeeds unique blueprint" if t.has("blueprint") else "")
			var cost := str(int(t.rp)) + " RP" + (" + " + str(t.bp) + " BP" if int(t.get("bp", 0)) > 0 else "")
			var b := btn(t.name + "\n" + ("DONE" if stt == "done" else ("BLUEPRINT NEEDED" if stt == "blueprint" else cost)), func(): g.progress.research(t.key), not g.progress.can_research(t), tip, 8)
			b.custom_minimum_size = Vector2(146, 30)
			b.clip_text = true
			if stt == "done":
				b.add_theme_color_override("font_disabled_color", Color("#7be07b"))
			elif stt == "locked":
				b.add_theme_color_override("font_disabled_color", Color("#3e4e5e"))
			elif stt == "blueprint":
				b.add_theme_color_override("font_disabled_color", Color("#b38a3a"))
			col.add_child(b)
		cols.add_child(col)
	body.add_child(header("Unique blueprints"))
	for u in g.db.data.UNIQUE:
		var found: bool = g.S.uniques.get(u.key, false)
		body.add_child(lbl(("★ " + u.name if found else "? Undiscovered (found in rare cores beyond planet " + str(int(u.min_planet) + 1) + ")"), 8, C_GOLD if found else C_DIM))
	if dip_ui == null:
		dip_ui = preload("res://src/ui_diplomacy.gd").new(self)
	dip_ui.build_ftech(body)


# ------------------------------------------------------------- market tab

func build_market():
	var wi := int(g.S.current)
	body.add_child(hbox([wrap_lbl("Contracts are now missions, in the Industry window.", 8, C_DIM, 420), btn("Open missions (Z)", func(): open("jobs"), false, "", 8)]))
	body.add_child(header("Market at " + g.db.planets[wi].name))
	for e in g.S.market.events:
		body.add_child(lbl("• " + e.text + " (" + str(int(e.time)) + "s)", 8, C_GOLD))
	var grid := GridContainer.new()
	grid.columns = 3
	var demand: Array = g.world().get("demand", [])
	for i in range(g.db.res_count):
		if not g.S.discovered.get(str(i), false):
			continue
		var r: Dictionary = g.db.res(i)
		var pr := lbl("", 8, C_TEXT)
		add_live(pr, func():
			var m: float = g.economy.mult(i)
			var arrow := "↑" if m > 1.03 else ("↓" if m < 0.97 else "•")
			return r.name + ("*" if demand.has(i) else "") + "  " + str(int(g.economy.price(i, wi))) + " CR " + arrow + " " + str(int(m * 100)) + "%")
		pr.text = r.name
		pr.add_theme_color_override("font_color", g.db.rarity_color(g.db.rarity(i)))
		pr.custom_minimum_size.x = 250
		grid.add_child(pr)
	body.add_child(grid)
	body.add_child(lbl("* imported by this planet: +15%. Prices never fall below 60% of base value and recover over time.", 8, C_DIM))

# ------------------------------------------------------------- job board

var jobs_filter := "all"

func job_reward_text(o: Dictionary, rep := false) -> String:
	var r: Dictionary = o.reward
	var parts: Array = [g.fmt(float(r.credits)) + " CR"]
	if float(r.rp) > 0:
		parts.append(str(int(r.rp)) + " RP")
	if int(r.bp) > 0:
		parts.append(str(r.bp) + " BP")
	if not r.items.is_empty():
		parts.append(g.db.mats_text(r.items))
	if r.has("blueprint"):
		parts.append("blueprint")
	if rep:
		parts.append(("+%d standing" % int(6.0 * (1.0 + 0.5 * int(o.get("tier", 0))))) if g.factions.is_ai(str(o.faction)) else ("+%d rep" % int(r.rep)))
	return "  •  ".join(parts)

func job_chip(o: Dictionary) -> Label:
	var t := int(o.get("tier", 0))
	var l := lbl(str(g.jobs.KIND_NAMES.get(str(o.kind), "Job")).to_upper() + "\n" + str(g.jobs.TIER_NAMES[t]).to_upper(), 8, Color(g.jobs.TIER_COL[t]))
	l.custom_minimum_size.x = 92
	return l

func build_jobs():
	var c: Dictionary = g.S.contracts
	var cap: int = g.jobs.MAX_ACTIVE
	body.add_child(header("Active missions  %d/%d" % [c.active.size(), cap]))
	if c.active.is_empty():
		body.add_child(lbl("No active missions. Take up to %d from the board below." % cap, 8, C_DIM))
	for o in c.active:
		var p := bar(100, 6, Color("#7be07b"))
		add_live(p, func(): return g.economy.progress_of(o))
		p.value = g.economy.progress_of(o)
		var sub := lbl("", 8, C_DIM)
		var poster: String = g.economy.faction_name(o.faction)
		add_live(sub, func():
			var wt: String = g.jobs.where_text(o)
			var st := ""
			if str(o.kind) == "extract" and int(o.get("got", 0)) > 0:
				st = "  •  %d/%d delivered" % [int(o.got), int(o.n)]
			return poster + "  •  " + job_reward_text(o) + st + ("  •  " + wt if wt != "" else ""))
		sub.text = poster
		var inf := vbox([lbl(o.text, 8, C_TEXT), sub])
		inf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var row := hbox([job_chip(o), inf, p])
		if g.jobs.is_field(o):
			var tg: Dictionary = g.jobs.target(o)
			var here := not tg.is_empty() and int(tg.planet) == int(g.S.current)
			if here:
				row.add_child(btn("Track", func(): g.jobs.track(o), false, "Set a waypoint to the mission's next stop", 8))
			else:
				var dest := int(tg.get("planet", 0))
				row.add_child(btn("Travel", func():
					if gmap.is_empty():
						gmap.overlay = "territory"
						gmap.gz = 1.0
						gmap.pan = Vector2.ZERO
						gmap.level = 0.0
					gmap.sys = g.db.system_of(dest)
					gmap.planet = dest
					open("galaxy"), false, "Open the Galaxy map on " + str(g.db.planets[dest].name) + " to travel there", 8))
		elif str(o.kind) in ["deliver", "rare"]:
			row.add_child(btn("Deliver from stock", func(): g.economy.try_complete(o), g.economy.progress_of(o) < 1.0, "Uses corporate stock (set the policy to KEEP or AUTO)", 8))
		row.add_child(btn("Abandon", func(): g.economy.abandon(int(o.id)), false, "", 8))
		body.add_child(row)
	body.add_child(header("Mission board"))
	var fl := HBoxContainer.new()
	for f in g.jobs.FILTERS:
		var key: String = f[0]
		var b := btn(f[1], func(): jobs_filter = key, false, "", 8)
		if key == jobs_filter:
			b.add_theme_stylebox_override("normal", theme_res.get_stylebox("pressed", "Button"))
			b.add_theme_color_override("font_color", C_GOLD)
		fl.add_child(b)
	body.add_child(fl)
	var shown := 0
	for o in c.offers:
		if jobs_filter != "all" and g.jobs.category(o) != jobs_filter:
			continue
		shown += 1
		var inf := vbox([lbl(o.text, 8, C_TEXT), lbl(g.economy.faction_name(o.faction) + "  •  " + job_reward_text(o, true), 8, C_DIM)])
		inf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var lk: bool = g.jobs.locked(o)
		var right: Control
		if lk:
			right = lbl(g.jobs.tier_need(str(o.faction), int(o.tier)).to_upper(), 8, Color("#b38a3a"))
		else:
			right = btn("Accept", func(): g.economy.accept(int(o.id)), c.active.size() >= cap, "" if c.active.size() < cap else "You already have %d missions" % cap, 8)
		body.add_child(hbox([job_chip(o), inf, right]))
	if shown == 0:
		body.add_child(lbl("Nothing posted in this category right now. New jobs arrive every few minutes.", 8, C_DIM))
	body.add_child(header("Reputation"))
	var rows: Array = []
	for f in g.db.data.FACTIONS:
		var t: int = g.jobs.tier_unlocked(f.key)
		rows.append("%s %d rep: %s missions%s" % [f.name, int(g.S.rep.get(f.key, 0.0)), g.jobs.TIER_NAMES[t], ("" if t >= 2 else " (next at %d)" % (100 if t == 0 else 300))])
	for k in ["rust", "concord"]:
		if g.factions.is_ai(k):
			var t2: int = g.jobs.tier_unlocked(k)
			rows.append("%s %s: %s missions%s" % [g.factions.def(k).name, g.factions.tier(k), g.jobs.TIER_NAMES[t2], ("" if t2 >= 2 else " (next at %s)" % ("Friendly" if t2 == 0 else "Allied"))])
	for r in rows:
		body.add_child(lbl(r, 8, C_DIM))
	body.add_child(wrap_lbl("Every mission is about mining, and most send you somewhere else. Extraction: break the marked prize rock and bring its ore home; harder ones are guarded. Bounties: claim-jumpers camp on another planet's outer rim, often in another system; any kill counts, yours or your fleet's. Salvage and prospecting: fly to the site. The further you travel, the more it pays. Every 100 division rep also adds 2% to sale prices (max +10%).", 8, C_DIM, 640))

# ------------------------------------------------------------- galaxy tab

## Strategic map view state (overlay, zoom, pan, selection); kept across
## window rebuilds so orders don't reset the map.
var gmap := {}

func build_galaxy():
	galaxy_ctrl = Galaxy.new(g)     # first: it reads dev flags into gmap
	var bar := HBoxContainer.new()
	body.add_child(bar)
	var cur_ov := str(gmap.get("overlay", "territory"))
	for o in Galaxy.OVERLAYS:
		var ok: String = o
		var b := btn(Galaxy.OVERLAY_NAMES[o], func(): gmap.overlay = ok, false, "Map overlay: " + Galaxy.OVERLAY_NAMES[o], 8)
		if o == cur_ov:
			b.add_theme_stylebox_override("normal", theme_res.get_stylebox("pressed", "Button"))
			b.add_theme_color_override("font_color", C_GOLD)
		bar.add_child(b)
	var h := HBoxContainer.new()
	body.add_child(h)
	# size from the window itself: the scroll area may not be laid out yet
	var avail: Vector2 = win.size - Vector2(24, 60) if win.size.x > 100 else Vector2(900, 460)
	galaxy_ctrl.custom_minimum_size = Vector2(maxf(560.0, avail.x - 320.0), maxf(360.0, avail.y - 46.0))
	galaxy_ctrl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(galaxy_ctrl)
	# the side panel scrolls on its own so a long panel never stretches the map
	var side_scroll := ScrollContainer.new()
	side_scroll.custom_minimum_size = Vector2(300, galaxy_ctrl.custom_minimum_size.y)
	side_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	h.add_child(side_scroll)
	var side := VBoxContainer.new()
	side.custom_minimum_size.x = 286
	side_scroll.add_child(side)
	galaxy_ctrl.on_select = func(): fill_galaxy_side(side)
	fill_galaxy_side(side)

func galaxy_share_line() -> String:
	var parts: Array = ["You %.1f%%" % (g.galaxy.share("player") * 100.0)]
	for d in g.factions.DEFS:
		parts.append("%s %.0f%%" % [d.short, g.galaxy.share(d.key) * 100.0])
	return "  ".join(parts)

func fill_galaxy_side(side: VBoxContainer):
	for c in side.get_children():
		c.queue_free()
	var si: int = galaxy_ctrl.sys_sel
	var s: Dictionary = g.db.systems[si]
	var here: int = g.db.system_of(int(g.S.current))
	var kn: int = g.galaxy.known(si)
	side.add_child(lbl("GALAXY SHARE", 8, C_DIM))
	side.add_child(wrap_lbl(galaxy_share_line(), 8, C_TEXT, 280))
	side.add_child(spacer(4))
	if kn < 1:
		side.add_child(lbl("UNCHARTED SYSTEM", 16, C_DIM))
		side.add_child(wrap_lbl("Only its star is visible. Open a neighbouring system to chart its lanes, owner and type.", 8, C_DIM, 280))
		return
	side.add_child(lbl(str(s.name).to_upper(), 16, Color(s.star)))
	side.add_child(lbl(g.galaxy.archetype_label(si), 8, C_CYAN))
	side.add_child(wrap_lbl(str(s.desc), 8, C_DIM, 280))
	var o: String = g.galaxy.owner(si)
	var otxt := "Owner: "
	if o == "player":
		otxt += "you"
	elif o == "":
		otxt += "unclaimed" if str(s.archetype) != "commercial" else "neutral free port"
	else:
		otxt += str(g.factions.def(o).name) + " (" + g.factions.tier(o) + ")"
	side.add_child(lbl(otxt, 8, galaxy_ctrl.owner_color(o)))
	if bool(s.protected) and not g.db.is_home(si):
		side.add_child(lbl("Protected home region: it cannot fall", 8, C_DIM))
	if bool(s.capital) and not g.db.is_home(si):
		side.add_child(lbl("Faction capital", 8, C_GOLD))
	var vals: Array = []
	for x in g.db.systems:
		vals.append(float(x.value))
	vals.sort()
	vals.reverse()
	var rank := vals.find(g.galaxy.value(si)) + 1
	side.add_child(lbl("Strategic value %d  (#%d of %d)" % [int(g.galaxy.value(si)), rank, vals.size()], 8, C_TEXT))
	var hp: int = g.galaxy.hops(here, si)
	side.add_child(lbl("You are here" if si == here else ("%d jumps from here" % hp if hp >= 0 else "No known route"), 8, C_ACC if si == here else C_TEXT))
	var gs: Dictionary = g.galaxy.state()
	var gar := float(gs.strength.get(str(si), 0.0))
	var th: float = g.gsim.threat(si)
	if gar > 0.5 or th > 0.5:
		side.add_child(lbl("Garrison %d   •   threat %d" % [int(gar), int(th)], 8, C_BAD if th > gar else C_TEXT))
	if gs.contested.has(str(si)):
		var c: Dictionary = gs.contested[str(si)]
		side.add_child(lbl("CONTESTED: %s attack %s (%d vs %d)" % [g.factions.def(str(c.att)).get("short", c.att), g.factions.def(str(c.get("def", ""))).get("short", "?"), int(c.s), int(gar)], 8, C_BAD))
	if kn >= 2:
		var names: Array = []
		var best := 0
		for pi in g.galaxy.planets_of(si):
			for r in g.db.planets[pi].resources:
				var nm: String = g.db.res(int(r)).name
				if not names.has(nm):
					names.append(nm)
				best = maxi(best, g.db.rarity(int(r)))
		side.add_child(lbl("%d planets  •  best find: %s" % [int(s.count), g.db.data.RARITY[best]], 8, g.db.rarity_color(best)))
		side.add_child(wrap_lbl("Resources: " + ", ".join(names), 8, C_DIM, 280))
	else:
		side.add_child(lbl("%d planets, not surveyed" % int(s.count), 8, C_DIM))
	# ---- orders
	side.add_child(spacer(4))
	side.add_child(lbl("ORDERS", 8, C_DIM))
	if si != here:
		var jlock := ""
		if not g.progress.system_open(si):
			jlock = "Needs a jump permit"
		elif g.galaxy.route(here, si).is_empty():
			jlock = "No route through open systems"
		elif g.galaxy.entry_planet(si) < 0:
			jlock = "No open planet there yet"
		side.add_child(btn("Jump here" if jlock == "" else "Jump here (" + jlock.to_lower() + ")", func():
			close()
			g.galaxy.jump(si), jlock != "", jlock, 8))
	if not g.progress.system_open(si):
		var pm: Dictionary = g.galaxy.permit(si)
		var plock: String = g.galaxy.permit_lock(si)
		side.add_child(wrap_lbl("Jump permit: " + g.fmt(float(pm.credits)) + " CR + " + g.db.mats_text(pm.mats), 8, C_TEXT, 280))
		side.add_child(btn("Buy jump permit", func(): g.galaxy.buy_permit(si), plock != "" or not g.industry.can_pay(float(pm.credits), pm.mats),
			plock if plock != "" else g.industry.missing_text(float(pm.credits), pm.mats), 8))
	if kn < 2:
		var slock: String = g.galaxy.survey_lock(si)
		var sc: float = g.galaxy.survey_cost(si)
		side.add_child(btn("Send survey probe (" + g.fmt(sc) + " CR)", func(): g.galaxy.survey(si), slock != "" or float(g.S.credits) < sc, slock, 8))
	if galaxy_ctrl.zoom_target < 0.5:
		side.add_child(btn("Open system view", func(): galaxy_ctrl.open_system(si), false, "Or double-click the system", 8))
	else:
		side.add_child(btn("Back to galaxy map", func(): galaxy_ctrl.close_system(), false, "Or scroll out", 8))
	# ---- planet
	var pi: int = galaxy_ctrl.planet_sel
	if pi < 0 or g.db.system_of(pi) != si or kn < 2:
		return
	var pl: Dictionary = g.db.planets[pi]
	var w: Dictionary = g.S.worlds[pi]
	side.add_child(spacer())
	side.add_child(lbl(pl.name.to_upper(), 16, C_GOLD))
	side.add_child(lbl(str(pl.env.get("label", "")) + " • " + g.rocks.belt_name(pi) + " • hardness " + str(pl.hard), 8, C_TEXT))
	side.add_child(wrap_lbl(str(pl.env.get("desc", "")), 8, C_DIM, 280))
	side.add_child(lbl(str(int(g.rocks.clearance(pi) * 100)) + "% cleared • " + str(w.rocks.size()) + " rocks left", 8, C_TEXT))
	side.add_child(lbl(str(w.units.size()) + " vehicles • " + str(w.structures.size()) + " installations", 8, C_TEXT))
	var f: Dictionary = g.industry.flow_of(pi)
	side.add_child(lbl("Production: " + str(snappedf(float(f.r_delivered), 0.1)) + " ore/s delivered", 8, C_TEXT))
	var pnames: Array = []
	for r in pl.resources:
		var nm2: String = g.db.res(int(r)).name
		if not pnames.has(nm2):
			pnames.append(nm2)
	side.add_child(wrap_lbl("Resources: " + ", ".join(pnames), 8, C_DIM, 280))
	var open: bool = g.progress.planet_open(pi)
	if pi == int(g.S.current):
		side.add_child(lbl("You are here.", 8, C_ACC))
	elif open:
		if si == here:
			var ll: String = g.universe.travel_lock(pi)
			side.add_child(btn("Lightspeed here (%d drive fuel)" % int(g.universe.drive_cost(pi)), func():
				close()
				g.universe.go(pi), ll != "", ll, 16))
		else:
			var tl := "" if not g.galaxy.route(here, si).is_empty() else "No route through open systems"
			side.add_child(btn("Jump here", func():
				close()
				g.galaxy.jump(si, pi), tl != "", tl, 16))
	else:
		side.add_child(lbl("Locked: buy this system's jump permit.", 8, C_BAD))
	if not open:
		return
	# fleet order: send a whole fleet from the current planet here
	if pi != int(g.S.current):
		var cw: Dictionary = g.world()
		var fnames: Array = ["Relocate fleet here…"]
		var counts: Array = []
		for fi in range(g.S.fleets.size()):
			var n := 0
			for x in cw.units:
				if int(x.get("fleet", 0)) == fi and not x.get("companion", false):
					n += 1
			counts.append(n)
			fnames.append("%s (%d)" % [g.S.fleets[fi].name, n])
		var cur_wi := int(g.S.current)
		side.add_child(option(fnames, 0, func(i):
			if i <= 0:
				return
			var moved := 0
			for x in cw.units.duplicate():
				if int(x.get("fleet", 0)) == i - 1 and not x.get("companion", false):
					g.fleet.relocate(x, cur_wi, pi)
					moved += 1
			g.notify("%d vehicles of %s relocating to %s" % [moved, g.S.fleets[i - 1].name, pl.name])))
	# colony order: claim the next free sector bordering yours
	if not w.get("stub", false):
		var k_free := -1
		var klock := ""
		for k in range(g.claims.sectors(pi).size()):
			var lk: String = g.claims.claim_lock(pi, k)
			if lk == "" or lk == "Not enough credits":
				k_free = k
				klock = lk
				break
		if k_free >= 0:
			var cc: float = g.claims.claim_cost(pi)
			side.add_child(btn("Claim next free sector (" + g.fmt(cc) + " CR)", func(): g.claims.claim(pi, k_free), klock != "", klock if klock != "" else "Claims sector %d of %s" % [k_free + 1, pl.name], 8))
		else:
			side.add_child(lbl("No claimable sector borders yours here.", 8, C_DIM))

# ------------------------------------------------------ settings and menu

var settings_page := "audio"
const SETTINGS_PAGES := [["audio", "Audio"], ["display", "Display"], ["access", "Accessibility"], ["controls", "Controls"], ["game", "Game"]]

## One settings row: name and a dim explanation on the left, the control on
## the right, on a faint glass strip.
func setting_row(name: String, desc: String, ctrl: Control) -> PanelContainer:
	var row := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.06, 0.1, 0.15, 0.55)
	st.border_color = Color(Style.NEON.r, Style.NEON.g, Style.NEON.b, 0.18)
	st.border_width_bottom = 1
	st.content_margin_left = 10
	st.content_margin_right = 10
	st.content_margin_top = 5
	st.content_margin_bottom = 5
	row.add_theme_stylebox_override("panel", st)
	row.custom_minimum_size.x = 640
	row.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	row.add_child(h)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(lbl(name, 8, C_TEXT))
	if desc != "":
		v.add_child(wrap_lbl(desc, 8, C_DIM, 380))
	h.add_child(v)
	ctrl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(ctrl)
	return row

## ON/OFF switch: a lit accent pill when on, a dark steel one when off.
func switch(on: bool, cb: Callable) -> Button:
	var b := btn("ON" if on else "OFF", cb, false, "", 8)
	b.custom_minimum_size = Vector2(72, 24)
	b.add_theme_font_override("font", ui_caps)
	if on:
		b.add_theme_stylebox_override("normal", Style.button("pressed", C_ACC, 6.0))
		b.add_theme_stylebox_override("hover", Style.button("pressed", C_ACC, 6.0))
		b.add_theme_color_override("font_color", Style.INK)
		b.add_theme_color_override("font_hover_color", Style.INK)
	else:
		b.add_theme_color_override("font_color", C_DIM)
	return b

func slider(name: String, key: String, lo: float, hi: float, desc := "") -> Control:
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = 0.05
	s.value = float(g.settings.get(key, 1.0))
	s.custom_minimum_size = Vector2(200, 16)
	var pct := lbl("%d%%" % int(round(s.value * 100.0)), 8, C_CYAN)
	pct.custom_minimum_size.x = 44
	pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	s.value_changed.connect(func(v):
		pct.text = "%d%%" % int(round(v * 100.0))
		g.settings[key] = v
		g.apply_settings()
		g.saver.save_settings())
	return setting_row(name, desc, hbox([s, pct]))

func check(name: String, key: String, tip := "", default := false) -> Control:
	var on: bool = g.settings.get(key, default)
	return setting_row(name, tip, switch(on, func():
		g.settings[key] = not g.settings.get(key, default)
		g.apply_settings()
		g.saver.save_settings()))

func build_settings():
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 2)
	for p in SETTINGS_PAGES:
		var tb := btn(p[1], func():
			settings_page = p[0]
			capture = "", false, "", 8)
		tb.add_theme_font_override("font", ui_caps)
		var on: bool = settings_page == p[0]
		tb.add_theme_stylebox_override("normal", Style.tab_line(C_ACC, on))
		tb.add_theme_stylebox_override("hover", Style.tab_line(C_ACC if on else C_STEEL_LIGHT, true))
		tb.add_theme_color_override("font_color", Color.WHITE if on else C_DIM)
		tabs.add_child(tb)
	body.add_child(tabs)
	body.add_child(spacer(6))
	match settings_page:
		"audio":
			body.add_child(slider("Master volume", "master", 0, 1, "Overall loudness"))
			body.add_child(slider("Music", "music", 0, 1, "Procedural soundtrack"))
			body.add_child(slider("Ambience", "ambience", 0, 1, "Engine hum, station and belt atmosphere"))
			body.add_child(slider("Sound effects", "sfx", 0, 1, "Lasers, impacts, pickups and interface"))
		"display":
			var scales := [1.0, 1.25, 1.5, 2.0]
			body.add_child(setting_row("Interface scale", "Size of the HUD and windows", option(["1x", "1.25x", "1.5x", "2x"], maxi(0, scales.find(float(g.settings.get("ui_scale", 1.0)))), func(i):
				g.settings.ui_scale = scales[i]
				g.apply_settings()
				g.saver.save_settings()
				refresh())))
			if not g.touch:
				var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
				body.add_child(setting_row("Fullscreen", "", switch(full, func():
					g.toggle_fullscreen()
					refresh.call_deferred())))
			if OS.has_feature("web") and g.render_scale:
				var rmodes := ["auto", "full", "fast"]
				var nat: float = g.render_scale.native()
				body.add_child(setting_row("Render resolution", "Auto drops the resolution on sharp (high-DPI) screens when frames run slow. Fast always draws one pixel per screen point." + (" This screen is %.3gx." % nat if nat > 1.01 else " This screen is standard DPI, so all three look the same."), option(["Auto", "Full", "Fast"], maxi(0, rmodes.find(str(g.settings.get("render", "auto")))), func(i):
					g.settings.render = rmodes[i]
					g.saver.save_settings()
					g.render_scale.apply())))
			var tmodes := ["auto", "on", "off"]
			body.add_child(setting_row("Touch controls", "Auto shows them on phones and tablets, or whenever the screen is touched", option(["Auto", "Always on", "Off"], maxi(0, tmodes.find(str(g.settings.get("touch", "auto")))), func(i):
				g.settings.touch = tmodes[i]
				g.saver.save_settings()
				g.set_touch(g.detect_touch()))))
		"access":
			body.add_child(slider("Screen shake", "shake", 0, 1, "How hard impacts and explosions shake the camera"))
			body.add_child(check("Flashing effects", "flash", "Turn off to remove screen flashes and fast light blinking", true))
			body.add_child(check("Reduced motion", "motion", "Less parallax, fewer particles, steadier rocks and no sliding interface"))
			body.add_child(check("Colour assistance", "colorblind", "Adds category symbols to scanned rocks so ore types never rely on colour alone"))
		"controls":
			body.add_child(check("Flight assist", "assist", "Arcade handling (on) or full inertia (off). V toggles it in flight.", true))
			body.add_child(wrap_lbl("Click a key, then press the new key. Esc cancels.", 8, C_DIM, 640))
			body.add_child(spacer(2))
			var grid := GridContainer.new()
			grid.columns = 2
			grid.add_theme_constant_override("h_separation", 24)
			grid.add_theme_constant_override("v_separation", 2)
			for a in g.ACTIONS:
				var ev: Array = InputMap.action_get_events(a)
				var key_name := "—"
				if not ev.is_empty() and ev[0] is InputEventKey:
					key_name = OS.get_keycode_string(ev[0].physical_keycode)
				var b := btn("Press a key…" if capture == a else key_name, func(): capture = a, false, "", 8)
				b.custom_minimum_size.x = 110
				if capture == a:
					b.add_theme_color_override("font_color", C_ACC)
				var l := lbl(g.ACTION_NAMES[a], 8)
				l.custom_minimum_size.x = 210
				grid.add_child(hbox([l, b]))
			body.add_child(grid)
		"game":
			body.add_child(check("Tutorial hints", "tutorial", "Show the objective card for the opening steps", true))
			body.add_child(setting_row("Restart tutorial", "Run the opening objectives again from the first step", btn("Restart", func():
				g.S.tutorial = 0
				g.settings.tutorial = true
				g.saver.save_settings(), false, "", 8)))
			body.add_child(spacer(8))
			body.add_child(header("Danger zone"))
			var rb := btn("Reset progress…", func(): confirm_reset(), false, "Erase your save and start a new game", 8)
			rb.add_theme_color_override("font_color", C_BAD)
			body.add_child(setting_row("Reset progress", "Erase your save and its backups and start a brand new game. Settings are kept.", rb))

## New game: pick where your base goes. Everything you own lives there.
func choose_base():
	for c in modal.get_children():
		c.queue_free()
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(460, 0)
	modal.add_child(v)
	v.add_child(lbl("CHOOSE YOUR HOME BASE", 16, C_ACC))
	v.add_child(wrap_lbl("Your base is where everything you own lives: hub and ore crusher, industry, hangar, fleet and med bay. Other systems have trade stations, not a base of yours, so mining far away means hiring a hauler and crew to carry the ore home.", 8, C_TEXT, 440))
	v.add_child(spacer(6))
	for i in range(g.base.OPTIONS.size()):
		var o: Dictionary = g.base.OPTIONS[i]
		var sysname: String = str(g.db.systems[int(o.si)].name)
		v.add_child(lbl("%s  ·  %s" % [str(o.name), sysname], 10, C_TEXT))
		v.add_child(wrap_lbl(str(o.tag) + ". " + str(o.desc), 8, C_DIM, 440))
		var idx := i
		v.add_child(btn("Set up base here", func():
			modal.hide()
			g.base.choose(idx), false, "", 8))
		v.add_child(spacer(4))
	modal.show()

## Confirmation for wiping the save: the button has to be held for a few
## seconds, so a stray click or tap can never erase progress.
func confirm_reset():
	for c in modal.get_children():
		c.queue_free()
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(420, 0)
	modal.add_child(v)
	v.add_child(lbl("RESET PROGRESS?", 16, C_BAD))
	v.add_child(wrap_lbl("This permanently erases your save, including its backups, and starts a brand new game. Credits, ships, research, fleets, factions and colonies are all lost. Your settings and key bindings are kept.", 8, C_TEXT, 400))
	v.add_child(spacer(4))
	v.add_child(wrap_lbl("Hold the button below for 3 seconds to confirm.", 8, C_DIM, 400))
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(400, 8)
	bar.modulate = C_BAD
	v.add_child(bar)
	var hold := Button.new()
	hold.text = "Hold to erase save"
	hold.add_theme_font_size_override("font_size", fs(8))
	hold.add_theme_color_override("font_color", C_BAD)
	hold.focus_mode = Control.FOCUS_NONE
	var tw := [null]
	hold.button_down.connect(func():
		tw[0] = create_tween()
		tw[0].tween_property(bar, "value", 100.0, 3.0).from(0.0)
		tw[0].tween_callback(func():
			if modal.visible:
				hold.disabled = true
				hold.text = "Erasing…"
				g.reset_progress()))
	hold.button_up.connect(func():
		if tw[0] and bar.value < 100.0:
			tw[0].kill()
			bar.value = 0.0)
	v.add_child(hold)
	v.add_child(btn("Cancel", func(): modal.hide()))
	modal.show()

func _input(e):
	# automatic touch mode follows the last kind of input used
	if g.touch_auto():
		if e is InputEventScreenTouch and e.pressed and not g.touch:
			g.set_touch(true)
		elif e is InputEventKey and e.pressed and not e.echo and g.touch:
			g.set_touch(false)
	if capture != "" and e is InputEventKey and e.pressed:
		if e.physical_keycode != KEY_ESCAPE:
			g.rebind(capture, e.physical_keycode)
		capture = ""
		get_viewport().set_input_as_handled()
		refresh()

func build_achievements():
	var n := 0
	var all: Array = g.db.data.ACHIEVEMENTS
	for a in all:
		if g.S.achievements.get(a.key, false):
			n += 1
	var head := hbox([lbl("%d / %d" % [n, all.size()], 16, C_GOLD), lbl("  UNLOCKED", 8, C_DIM)])
	body.add_child(head)
	var pb := bar(640, 6, C_GOLD)
	pb.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	pb.value = float(n) / maxf(1.0, all.size())
	body.add_child(pb)
	body.add_child(spacer(6))
	var grid := GridContainer.new()
	grid.columns = 2 if g.touch else (4 if root.size.x > 1340 else 3)
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	body.add_child(grid)
	# unlocked first, then the rest in content order
	var order: Array = all.filter(func(a): return g.S.achievements.get(a.key, false)) + all.filter(func(a): return not g.S.achievements.get(a.key, false))
	for a in order:
		var on: bool = g.S.achievements.get(a.key, false)
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", Style.panel(C_GOLD if on else Color(0, 0, 0, 0), 10.0, Color(C_GOLD, 0.9) if on else Color(C_STEEL_LIGHT, 0.6)))
		card.custom_minimum_size = Vector2(300, 62)
		var badge := lbl("★" if on else "◇", 32, C_GOLD if on else Color(C_STEEL_LIGHT, 0.9))
		badge.custom_minimum_size.x = 40
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var nm := lbl(str(a.name).to_upper(), 8, Color.WHITE if on else C_DIM)
		nm.add_theme_font_override("font", ui_caps)
		var info := vbox([nm, wrap_lbl(str(a.desc), 8, C_TEXT if on else Color(C_DIM, 0.8), 230)])
		info.add_theme_constant_override("separation", 1)
		var h := hbox([badge, info])
		h.add_theme_constant_override("separation", 8)
		card.add_child(h)
		grid.add_child(card)

## Drone racing: buy racing drones and launch into the circuit for prize money.
func build_racing():
	var RS = preload("res://src/race_sim.gd")
	var c: Dictionary = RS.career(g.S)
	var R: Dictionary = RS.money(g.S)
	body.add_child(wrap_lbl("Station racing event: you take the controls of a small, nimble remote racing drone through hoops around the rocks of the " + RS.COURSE_NAME + ", against three faction rivals, for prize money. Crash it and the drone is gone, but nobody gets hurt. Your mines, fleets and factories keep working while you race.", 8, C_DIM, 640))
	body.add_child(spacer(6))
	body.add_child(header(RS.COURSE_NAME.to_upper() + "  //  %d LAPS" % RS.LAPS))
	body.add_child(lbl("Entry fee " + g.fmt(R.fee) + " CR   •   Prizes  1st " + g.fmt(R.prizes[0]) + "  2nd " + g.fmt(R.prizes[1]) + "  3rd " + g.fmt(R.prizes[2]) + " CR", 8, C_GOLD))
	body.add_child(lbl("Stakes grow with your corporation's earnings: currently x%.1f of the rookie purse" % float(R.k), 8, C_DIM))
	body.add_child(lbl("Missed hoop: +%.1f s   •   Hoops refill boost   •   Three hard impacts destroy the drone" % RS.MISS_PENALTY, 8, C_DIM))
	body.add_child(spacer(6))
	body.add_child(lbl("Racing drones in your hangar: %d" % int(c.drones), 16, C_TEXT if int(c.drones) > 0 else C_BAD))
	var can_buy: bool = float(g.S.credits) >= float(R.drone)
	var buy := func():
		if RS.buy_drone(g.S):
			g.notify("Racing drone delivered to the paddock", C_GOOD)
		refresh()
	var launch := func():
		var why: String = preload("res://src/race_entry.gd").start(g)
		if why != "":
			g.notify(why, C_BAD)
	body.add_child(hbox([
		btn("Buy racing drone  (" + g.fmt(R.drone) + " CR)", buy, not can_buy, "A racing drone. If it crashes, it's lost."),
		btn("Launch into a race", launch, RS.entry_lock(g.S) != "", RS.entry_lock(g.S)),
	]))
	var lock: String = RS.entry_lock(g.S)
	if lock != "":
		body.add_child(lbl(lock, 8, C_BAD))
	body.add_child(spacer(8))
	body.add_child(header("CAREER"))
	var best := "-" if float(c.best) <= 0.0 else "%d:%05.2f" % [int(c.best) / 60, fmod(float(c.best), 60.0)]
	var best_lap := "-" if float(c.best_lap) <= 0.0 else "%d:%05.2f" % [int(c.best_lap) / 60, fmod(float(c.best_lap), 60.0)]
	body.add_child(lbl("Races %d   •   Wins %d   •   Podiums %d   •   Drones lost %d" % [int(c.races), int(c.wins), int(c.podiums), int(c.lost)], 8))
	body.add_child(lbl("Best race " + best + "   •   Best lap " + best_lap + "   •   Prize money " + g.fmt(float(c.prizes)) + " CR   •   Spent " + g.fmt(float(c.spent)) + " CR", 8, C_DIM))

## "While you were away": a report card with headline stat tiles, then the
## details (ores, belts, raids, trade, galaxy news).
func show_offline(rep: Dictionary):
	for c in modal.get_children():
		c.queue_free()
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(560, 0)
	v.add_theme_constant_override("separation", 6)
	modal.add_child(v)
	var secs := int(rep.seconds)
	var plate := title_lbl("WHILE YOU WERE AWAY", 16, Style.INK)
	plate.add_theme_stylebox_override("normal", Style.title_plate(C_ACC))
	plate.add_theme_color_override("font_shadow_color", Color(1, 1, 1, 0))
	plate.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.add_child(plate)
	v.add_child(lbl("%dh %02dm of autonomous operation%s  •  %s" % [secs / 3600, secs / 60 % 60, " (capped at 8h)" if rep.capped else "", g.version_label()], 8, C_DIM))
	var total := 0
	for i in rep.extracted:
		total += int(rep.extracted[i])
	var tiles := [["CREDITS", g.fmt(float(rep.credits)) + " CR", C_GOLD], ["ORE MINED", g.fmt(float(total)), C_ACC],
		["BATCHES", str(int(rep.processed)), C_CYAN], ["RESEARCH", str(int(rep.rp)) + " RP", C_GOOD]]
	if float(rep.get("colony", 0.0)) > 0.0:
		tiles.append(["COLONY TAX", g.fmt(float(rep.colony)) + " CR", C_GOLD])
	var trd: Dictionary = rep.get("trade", {})
	if int(trd.get("trips", 0)) > 0:
		tiles.append(["TRADE", g.fmt(float(trd.credits)) + " CR", C_GOLD])
	var grid := GridContainer.new()
	grid.columns = 4 if tiles.size() == 4 else mini(tiles.size(), 3)
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	for t in tiles:
		var tile := PanelContainer.new()
		var st := StyleBoxFlat.new()
		st.bg_color = Color(0.04, 0.07, 0.11, 0.9)
		st.border_color = Color(t[2], 0.7)
		st.border_width_top = 2
		st.content_margin_left = 10
		st.content_margin_right = 10
		st.content_margin_top = 5
		st.content_margin_bottom = 6
		tile.add_theme_stylebox_override("panel", st)
		tile.custom_minimum_size.x = 134 if tiles.size() == 4 else 180
		var k := lbl(t[0], 8, C_DIM)
		k.add_theme_font_override("font", ui_caps)
		var val := lbl(t[1], 16, t[2])
		tile.add_child(vbox([k, val]))
		grid.add_child(tile)
	v.add_child(grid)
	var details := VBoxContainer.new()
	details.add_theme_constant_override("separation", 3)
	var parts: Array = []
	for i in rep.extracted:
		parts.append(str(rep.extracted[i]) + " " + g.db.res(int(i)).name)
	if not parts.is_empty():
		details.add_child(wrap_lbl("Ore: " + ", ".join(parts), 8, C_TEXT, 540))
	if not rep.cleared.is_empty():
		details.add_child(wrap_lbl("Belts cleared: " + ", ".join(rep.cleared), 8, C_GOOD, 540))
	var mil: Dictionary = rep.get("military", {})
	if int(mil.get("raids", 0)) > 0:
		details.add_child(wrap_lbl("Raids: %d, %d repelled. Ore lost: %s CR (no ships or territory are lost while away)" % [int(mil.raids), int(mil.repelled), g.fmt(float(mil.lost))], 8, C_BAD if float(mil.lost) > 0.0 else C_GOOD, 540))
	if int(trd.get("trips", 0)) > 0:
		var gp: Array = []
		for f in trd.goods:
			if int(trd.goods[f]) > 0:
				gp.append("%d %s" % [int(trd.goods[f]), g.ftech.GOODS[f].name])
		details.add_child(wrap_lbl("Trade: %d freighter trips sold %d units. " % [int(trd.trips), int(trd.sold)] + ("Brought back " + ", ".join(gp) + ". " if not gp.is_empty() else "") + ("Raiders took %d units (losses stay under a tenth of route sales while you are away)." % int(trd.stolen) if int(trd.stolen) > 0 else "No cargo lost."), 8, C_TEXT, 540))
	var gch: Array = rep.get("galaxy", {}).get("changes", [])
	if not gch.is_empty():
		details.add_child(wrap_lbl("Across the galaxy: " + ", ".join(gch.slice(0, 6)) + (" and %d more" % (gch.size() - 6) if gch.size() > 6 else ""), 8, C_CYAN, 540))
	if details.get_child_count() > 0:
		v.add_child(header("Details"))
		v.add_child(details)
	v.add_child(wrap_lbl("Offline output is limited by your fleet's mining and hauling capacity, the asteroids that remain, storage space and processing capacity. Nothing respawns.", 8, Color(C_DIM, 0.8), 540))
	var go := btn("CONTINUE", func(): modal.hide(), false, "", 16)
	go.add_theme_font_override("font", ui_caps)
	go.custom_minimum_size = Vector2(200, 36)
	go.size_flags_horizontal = Control.SIZE_SHRINK_END
	v.add_child(go)
	modal.show()

func apply_scale(s: float):
	ui_scale = s
	_fit_root()

var ui_scale := 1.0

func _fit_root():
	root.set_anchors_preset(Control.PRESET_TOP_LEFT)
	root.scale = Vector2.ONE * ui_scale
	root.size = get_viewport().get_visible_rect().size / ui_scale

func _notification(what):
	if what == NOTIFICATION_READY:
		get_viewport().size_changed.connect(_fit_root)
