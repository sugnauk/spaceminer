extends CanvasLayer
## Interface: pixel theme, HUD, notifications, discovery banner, minimap,
## command windows (upgrades, shipyard, fleet, industry, research, market &
## contracts, galaxy, settings, achievements), pause menu and reports.

const FontGen = preload("res://src/ui/font.gd")
const Minimap = preload("res://src/ui/minimap.gd")
const Preview = preload("res://src/ui/preview.gd")
const Galaxy = preload("res://src/galaxy/galaxy_map.gd")
const Touch = preload("res://src/ui/touch.gd")
const Style = preload("res://src/ui/ui_style.gd")
const HudPart = preload("res://src/ui/hud.gd")
const ShipWin = preload("res://src/ui/win_ship.gd")
const IndustryWin = preload("res://src/ui/win_industry.gd")
const FactionWin = preload("res://src/ui/win_factions.gd")
const GalaxyWin = preload("res://src/ui/win_galaxy.gd")
const MenuWin = preload("res://src/ui/win_menus.gd")
const CodexWin = preload("res://src/ui/win_codex.gd")
const InventoryWin = preload("res://src/ui/win_inventory.gd")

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
var strand_box: Control
var strand_btn: Button
var claim_box: Control
var claim_lbl: Label
var claim_btn: Button
var pilot_lbl: Label
var law_lbl: Label
var prison_box: Control
var prison_lbl: Label
var prison_btn: Button
var fence_box: Control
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
var w_hud
var w_ship
var w_industry
var w_factions
var w_galaxy
var w_menus
var w_inventory
var front  # title screen and pause card (src/ui/front_menu.gd)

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
	"market": "exchange", "galaxy": "galaxy", "factions": "factions", "military": "fleet", "colonies": "factions", "goals": "galaxy", "guide": "exchange", "racing": "race", "jobs": "industry", "trade": "exchange", "career": "ship", "inventory": "ship", "codex": "records", "achievements": "records"}
const TABS := [["upgrades", "Upgrades", "U"], ["shipyard", "Shipyard", "B"], ["fleet", "Fleet", "N"], ["industry", "Industry", "I"],
	["research", "Research", "T"], ["guide", "Buyer's guide", "K"], ["market", "Market", "K"], ["galaxy", "Galaxy", "G"], ["factions", "Factions", "H"], ["military", "Military", "J"], ["colonies", "Colonies", "C"], ["goals", "Goals", "Y"],
	["racing", "Racing", "L"], ["jobs", "Missions", "Z"], ["trade", "Trade terminal", "K"], ["career", "Pilot record", "U"], ["inventory", "Inventory", "U"],
	["codex", "Codex", "F4"], ["achievements", "Achievements", "F4"]]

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
	w_hud = HudPart.new(self)
	w_ship = ShipWin.new(self)
	w_industry = IndustryWin.new(self)
	w_factions = FactionWin.new(self)
	w_galaxy = GalaxyWin.new(self)
	w_menus = MenuWin.new(self)
	w_inventory = InventoryWin.new(self)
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
	front = preload("res://src/ui/front_menu.gd").new(g, self)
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
	if g.get("controls") != null:
		w_hud.refresh_key_chips()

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
	var gb := btn("Buyer's guide  " + g.controls.hotkey("win_market"), func(): open("guide"), false, "What is worth buying next", 8)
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
	["ship", "Ship", "U", ["upgrades", "shipyard", "career", "inventory"]],
	["fleet", "Fleet", "N", ["fleet", "military"]],
	["industry", "Industry", "I", ["industry", "jobs"]],
	["research", "Research", "T", ["research"]],
	["factions", "Factions", "H", ["factions", "colonies", "goals"]],
	["galaxy", "Galaxy", "G", ["galaxy", "racing"]],
	["exchange", "Exchange", "K", ["guide", "market", "trade"]],
	["records", "Records", "F4", ["codex", "achievements"]],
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
## The old 8-button command bar shows while this is on. The Wristlink hub
## switches it off with set_command_bar(false) (hud.gd command_bar_on()).
var show_command_bar := true
var corp_row: HBoxContainer
var corp_lbl: Label
var corp_bar

func hub_of(t: String) -> String:
	for h in HUBS:
		if t in h[3]:
			return h[0]
	return ""

func hud_card() -> PanelContainer:
	return w_hud.hud_card()
func build_hud():
	return w_hud.build_hud()
func hub_button(id: String, text: String, key: String, cb: Callable) -> Button:
	return w_hud.hub_button(id, text, key, cb)
func update_alerts():
	return w_hud.update_alerts()
func update_tracker():
	return w_hud.update_tracker()
func place_top():
	return w_hud.place_top()

func refresh_hud():
	return w_hud.refresh_hud()
func set_command_bar(on: bool):
	return w_hud.set_command_bar(on)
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
	return w_hud.diagnose(wi)

var note_items: Array = []
## Every notification, newest last (the Wristlink's Home shows this history).
var note_log: Array = []
const NOTE_LOG_MAX := 60

## Event toast: a slim glass card with a colour-coded edge, sliding in from
## the left. Repeats of the newest toast stack into "×N" instead of piling up.
func notify(text: String, col := C_TEXT, secs := 6.0):
	var tint: Color = col if col != C_TEXT else C_CYAN
	# history for the Wristlink's Home (newest last, capped)
	note_log.append({"text": text, "col": col, "t": g.time if g != null else 0.0})
	if note_log.size() > NOTE_LOG_MAX:
		note_log.pop_front()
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
	card.size_flags_horizontal = Control.SIZE_SHRINK_END if not g.touch else Control.SIZE_SHRINK_BEGIN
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
	while note_items.size() > (4 if g.touch else 6):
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
	w_hud.frame(dt)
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
	return w_hud.apply_touch()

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
	top.add_child(btn("X", func(): close(), false, "Close [Esc / B]", 16))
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
	scroll.follow_focus = true    # a pad's focus scrolls into view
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
		"research": "Technology", "market": "Market", "jobs": "Missions", "galaxy": "Galaxy map", "factions": "Factions & standing", "military": "Military command", "colonies": "Colonies", "goals": "Goals and victory", "racing": "Drone racing", "guide": "Buyer's guide", "settings": "Settings", "achievements": "Achievements", "trade": "Trade terminal", "career": "Pilot record", "inventory": "Inventory", "codex": "Codex"}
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
		"codex": build_codex()
		"trade": g.career_ui.build_trade(body)
		"career": g.career_ui.build_career(body)
		"inventory": w_inventory.build(body)
	await get_tree().process_frame
	scroll.scroll_vertical = keep

# ---------------------------------------------------------- upgrades tab

func build_upgrades():
	return w_ship.build_upgrades()

func stat_line(name: String, a: float, b: float, fmt := "%d") -> HBoxContainer:
	return w_ship.stat_line(name, a, b, fmt)

func hull_stats(i: int) -> Dictionary:
	return w_ship.hull_stats(i)

func build_shipyard():
	return w_ship.build_shipyard()

func eq_summary(slot: String, e: Dictionary) -> String:
	return w_ship.eq_summary(slot, e)

func eq_delta(slot: String, a: Dictionary, b: Dictionary) -> String:
	return w_ship.eq_delta(slot, a, b)

func build_fleet_tab():
	return w_ship.build_fleet_tab()

func build_industry():
	return w_industry.build_industry()
func build_sectors(wi: int):
	return w_industry.build_sectors(wi)
var dip_ui

func dip_page(p: String):
	return w_factions.dip_page(p)

func build_factions():
	return w_factions.build_factions()

var war_fleet := 0

## Goals window: galaxy share, victory paths, milestones and the war arc.
func build_goals():
	return w_industry.build_goals()
func build_colonies():
	return w_factions.build_colonies()
func build_military():
	return w_factions.build_military()

func check_btn(text: String, on: bool, cb: Callable) -> Button:
	return w_industry.check_btn(text, on, cb)

func build_research():
	return w_industry.build_research()

func build_market():
	return w_industry.build_market()

var jobs_filter := "all"

func job_reward_text(o: Dictionary, rep := false) -> String:
	return w_industry.job_reward_text(o, rep)

func job_chip(o: Dictionary) -> Label:
	return w_industry.job_chip(o)

func build_jobs():
	return w_industry.build_jobs()
var gmap := {}

func build_galaxy():
	return w_galaxy.build_galaxy()

func galaxy_share_line() -> String:
	return w_galaxy.galaxy_share_line()

func fill_galaxy_side(side: VBoxContainer):
	return w_galaxy.fill_galaxy_side(side)

var settings_page := "audio"
const SETTINGS_PAGES := [["audio", "Audio"], ["display", "Display"], ["access", "Accessibility"], ["controls", "Controls"], ["game", "Game"]]

## One settings row: name and a dim explanation on the left, the control on
## the right, on a faint glass strip.
func setting_row(name: String, desc: String, ctrl: Control) -> PanelContainer:
	return w_menus.setting_row(name, desc, ctrl)
func switch(on: bool, cb: Callable) -> Button:
	return w_menus.switch(on, cb)

func slider(name: String, key: String, lo: float, hi: float, desc := "") -> Control:
	return w_menus.slider(name, key, lo, hi, desc)

func check(name: String, key: String, tip := "", default := false) -> Control:
	return w_menus.check(name, key, tip, default)

func build_settings():
	return w_menus.build_settings()
func choose_base():
	return w_menus.choose_base()
func confirm_reset():
	return w_menus.confirm_reset()
func confirm_fresh():
	return w_menus.confirm_fresh()

func _input(e):
	# automatic touch mode follows the last kind of input used
	if g.touch_auto():
		if e is InputEventScreenTouch and e.pressed and not g.touch:
			g.set_touch(true)
		elif e is InputEventKey and e.pressed and not e.echo and g.touch:
			g.set_touch(false)
	# rebinding (capture) is handled by g.controls

## Records hub (v0.27): achievements and the codex (src/ui/win_codex.gd).
func build_achievements():
	return CodexWin.new(g).build(body, "achievements", root.size.x * 0.94 - 40.0)
func build_codex():
	return CodexWin.new(g).build(body, "codex", root.size.x * 0.94 - 40.0)
func build_racing():
	return w_menus.build_racing()
func show_offline(rep: Dictionary):
	return w_menus.show_offline(rep)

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
