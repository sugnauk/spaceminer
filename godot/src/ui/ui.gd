extends CanvasLayer
## Interface: pixel theme, HUD, notifications, discovery banner, minimap,
## command windows (upgrades, shipyard, fleet, industry, plans, market &
## contracts, galaxy, settings, achievements), pause menu and reports.

const SYMBOLS_FONT := preload("res://assets/fonts/GALSymbols-Bold.ttf")
const Minimap = preload("res://src/ui/minimap.gd")
const Galaxy = preload("res://src/galaxy/galaxy_map.gd")
const Touch = preload("res://src/ui/touch.gd")
const Style = preload("res://src/ui/ui_style.gd")
const Page = preload("res://src/ui/page_kit.gd")
const PageStage = preload("res://src/ui/page_stage.gd")
const Models = preload("res://src/ui/page_model.gd")
const HudPart = preload("res://src/ui/hud.gd")
const ShipWin = preload("res://src/ui/win_ship.gd")
const IndustryWin = preload("res://src/ui/win_industry.gd")
const FactionWin = preload("res://src/ui/win_factions.gd")
const GalaxyWin = preload("res://src/ui/win_galaxy.gd")
const MenuWin = preload("res://src/ui/win_menus.gd")
const CodexWin = preload("res://src/ui/win_codex.gd")
const InventoryWin = preload("res://src/ui/win_inventory.gd")
const Routes = preload("res://src/ui/routes.gd")
const Kit = preload("res://src/ui/ui_kit.gd")
const HudKit := preload("res://src/ui/hud_kit.gd")
const HubWin = preload("res://src/ui/win_hub.gd")
const HubApps = preload("res://src/ui/hub_apps.gd")

var g
var font: FontFile             # smooth symbol fallback (arrows, shapes) for the text fonts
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
var hub    # the Wristlink hub shell (src/ui/win_hub.gd); ui.win is its frame
var finder # search: what it knows and its page (src/ui/finder.gd)
var apps   # the hub's own pages (src/ui/hub_apps.gd)
var note_log: Array = []   # notification history for Home > Log: [time, text, colour]

# Colour language: see the palette in ui_style.gd (ice glass).
# Palette lock (v0.28): every colour is a ui_style.gd token.
const C_TEXT := Style.TEXT
const C_DIM := Style.DIM
const C_ACC := Style.ACCENT
const C_GOLD := Style.GOLD
const C_BAD := Style.BAD
const C_CYAN := Style.CYAN
const C_GOOD := Style.GOOD
const C_STEEL := Style.STEEL
const C_GUN := Style.GUN
const C_PANEL := Style.GLASS_BOT
const C_STEEL_LIGHT := Style.STEEL_LIGHT
## Every Wristlink page as [id, name, app] in rail order (from routes.gd).
## Kept under its old name for the dev tools that walk every window.
var TABS: Array = []

## Flat gauge: a lit fill on a dark teal track.
class Bar extends Control:
	var value := 0.0
	var col := Color.WHITE
	var back := Color("#17394a")
	func _draw():
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, back)
		var w := (size.x - 2.0) * clampf(value, 0.0, 1.0)
		if w > 0.0:
			draw_rect(Rect2(Vector2(-1, -1), Vector2(w + 4.0, size.y + 2.0)), Color(col, 0.14))
			draw_rect(Rect2(Vector2.ZERO, Vector2(w + 2.0, size.y)), col)

func _init(game):
	g = game
	w_hud = HudPart.new(self)
	w_ship = ShipWin.new(self)
	w_industry = IndustryWin.new(self)
	w_factions = FactionWin.new(self)
	w_galaxy = GalaxyWin.new(self)
	w_menus = MenuWin.new(self)
	w_inventory = InventoryWin.new(self)
	apps = HubApps.new(self)
	finder = load("res://src/ui/finder.gd").new(self)
	for p in Routes.pages():
		TABS.append([p, Routes.page_label(p), Routes.app_of(p)])
	layer = 5

func _ready():
	font = SYMBOLS_FONT.duplicate()
	font.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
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
	var pl := lbl("ROTATE YOUR DEVICE\n\nInterstellar Contractor is played in landscape.", 16, C_ACC)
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
## keyline, cut top-left and bottom-right corners, optional corner tab.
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
		t.set_color("font_disabled_color", k, Color("#5b7482"))
		t.set_font("font", k, ui_bold)
	t.set_color("font_color", "Label", C_TEXT)
	t.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0.8))
	t.set_constant("shadow_offset_x", "Label", 1)
	t.set_constant("shadow_offset_y", "Label", 1)
	t.set_stylebox("normal", "LineEdit", plate(Style.GUN_DEEP, Style.GUN_DEEP, Style.STEEL, Color(0, 0, 0, 0), 3, 6))
	t.set_stylebox("focus", "LineEdit", plate(Style.GUN_DEEP, Style.GUN_DEEP, C_ACC, Color(0, 0, 0, 0), 3, 6))
	t.set_color("caret_color", "LineEdit", C_ACC)
	t.set_stylebox("panel", "PopupMenu", sb(Color("#0a1a26"), Style.NEON, 1, 6))
	t.set_stylebox("hover", "PopupMenu", sb(Color("#1e4a5e"), C_ACC, 1, 4))
	t.set_color("font_hover_color", "PopupMenu", Color.WHITE)
	t.set_stylebox("panel", "TooltipPanel", sb(Color("#0a1a26"), Style.NEON, 1, 8))
	t.set_font_size("font_size", "TooltipLabel", fs(8))
	t.set_font_size("font_size", "PopupMenu", fs(8))
	t.set_stylebox("slider", "HSlider", sb(Color("#17394a"), Style.STEEL, 1, 2))
	t.set_stylebox("grabber_area", "HSlider", sb(C_ACC.darkened(0.35), C_ACC, 1, 2))
	t.set_stylebox("grabber_area_highlight", "HSlider", sb(C_ACC, Color.WHITE, 1, 2))
	t.set_constant("separation", "VBoxContainer", 4)
	t.set_constant("separation", "HBoxContainer", 6)
	t.set_constant("h_separation", "GridContainer", 4)
	t.set_constant("v_separation", "GridContainer", 4)
	for k in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", k, sb(Color("#0b1c28"), Color("#0b1c28"), 1, 2))
		t.set_stylebox("grabber", k, sb(Style.STEEL, Style.STEEL, 1, 2))
		t.set_stylebox("grabber_highlight", k, sb(C_ACC, C_ACC, 1, 2))
		t.set_stylebox("grabber_pressed", k, sb(Color.WHITE, Color.WHITE, 1, 2))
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
	var gb := btn("Buyer's guide", func(): open("guide"), false, "What is worth buying next", 8)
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
	var grid := Page.grid(self, 330.0, 3)
	body.add_child(grid)
	for i in range(adv.size()):
		var a: Dictionary = adv[i]
		var price := float(a.price)
		var afford := cr >= price
		var b := btn("Route to " + str(a.shop), func(): g.exchange.route_to(str(a.zone)); close(), g.exchange.can_buy(), "", 8)
		b.add_theme_color_override("font_color", C_CYAN)
		grid.add_child(Page.tile(self, Page.cell_w(grid), 150.0, {"title": "%d. %s" % [i + 1, str(a.title)], "tag": "₢" + g.fmt(price), "tag_col": C_GOLD if afford else C_DIM, "sub": str(a.why),
			"lines": [] if afford else [["Need ₢%s more" % g.fmt(price - cr), C_DIM]], "acts": [b]}.merged(Models.advice(g, a))))

func lbl(text: String, size := 8, col := C_TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", fs(size))
	l.set_meta("fs", size)
	if size >= 16:
		l.add_theme_font_override("font", ui_bold)
	l.add_theme_color_override("font_color", Style.cool(col))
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

## Letters are keys on the screen: a phone's browser gives the game no
## keyboard, and a pad has none.
func lettered() -> bool:
	return g.touch or g.controls.device == "pad"

## The Wristlink search's own on-screen letters (finder.KEYS), beside any
## other text box that needs them: map notes, pet and fleet names. Hidden
## unless lettered(); typing goes through the box's own caret so its
## max_length and selection still apply.
func keypad(ed: LineEdit) -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Kit.rail_line())
	p.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	p.visible = lettered()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	p.add_child(v)
	var key := func(text: String, w: float, cb: Callable) -> Button:
		var b := Button.new()
		b.text = text
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(w, Kit.TOUCH_MIN)
		b.add_theme_font_override("font", ui_bold)
		b.add_theme_font_size_override("font_size", fs(8))
		b.set_meta("fs", 8)
		b.pressed.connect(func():
			g.audio.play("tick", Vector2.ZERO)
			cb.call())
		return b
	var insert := func(s: String):
		ed.insert_text_at_caret(s)
		if ed.max_length > 0 and ed.text.length() > ed.max_length:
			var c := ed.caret_column
			ed.text = ed.text.left(ed.max_length)
			ed.caret_column = mini(c, ed.max_length)
	for row in finder.KEYS:
		var h := HBoxContainer.new()
		h.alignment = BoxContainer.ALIGNMENT_CENTER
		h.add_theme_constant_override("separation", 4)
		v.add_child(h)
		for ch: String in row:
			h.add_child(key.call(ch.to_upper(), 36.0, func(): insert.call(ch)))
	var low := HBoxContainer.new()
	low.add_theme_constant_override("separation", 5)
	v.add_child(low)
	low.add_child(key.call("Clear", 80.0, func(): ed.text = ""; ed.caret_column = 0))
	var space: Button = key.call("Space", 120.0, func(): insert.call(" "))
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	low.add_child(space)
	low.add_child(key.call("Delete", 80.0, func():
		var c := ed.caret_column
		if c > 0:
			ed.text = ed.text.substr(0, c - 1) + ed.text.substr(c)
			ed.caret_column = c - 1))
	return p

## A smooth voxel thumbnail (g.vworld.thumb) as a control of a fixed size.
func vicon(t: Texture2D, min_size: Vector2) -> TextureRect:
	var r := TextureRect.new()
	r.texture = t
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = min_size
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

func icon(t: Texture2D, scale := 2.0) -> TextureRect:
	var r := TextureRect.new()
	r.texture = t
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(minf(96.0, t.get_width() * scale), minf(48.0, t.get_height() * scale))
	return r

## Section heading: teal caps over a thin rule.
func header(text: String) -> Label:
	var l := lbl(text.to_upper(), 16, C_CYAN)
	l.add_theme_font_override("font", ui_caps)
	l.add_theme_stylebox_override("normal", Style.section_line())
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 0)
	l.add_theme_constant_override("shadow_outline_size", 5)
	return l

## Big display text in the logo's heavy italic face.
func title_lbl(text: String, size := 32, col := Color.WHITE) -> Label:
	var l := lbl(text, size, col)
	l.add_theme_font_override("font", ui_title)
	# neon halo: a soft shadow outline in the glow colour
	l.add_theme_color_override("font_shadow_color", Color(Style.NEON, 0.22) if col == Color.WHITE else Color(col, 0.2))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 0)
	l.add_theme_constant_override("shadow_outline_size", 7)
	return l

## The INTERSTELLAR CONTRACTOR wordmark (assets/brand/logo.png, built by tools/brand.py).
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

var left_col: VBoxContainer
var ledger: PanelContainer
var ship_name: Label
var ship_sub: Label
var tracker: PanelContainer
var tracker_rows: VBoxContainer
var alerts: VBoxContainer
var alert_cards: Array = []

## The Wristlink app a page belongs to ("" for none).
func hub_of(t: String) -> String:
	return Routes.app_of(t)

func hud_card() -> PanelContainer:
	return w_hud.hud_card()
func build_hud():
	return w_hud.build_hud()
func update_alerts():
	return w_hud.update_alerts()
func update_tracker():
	return w_hud.update_tracker()
func place_top():
	return w_hud.place_top()

func refresh_hud():
	return w_hud.refresh_hud()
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
const NOTE_LOG_MAX := 80

func log_note(text: String, col: Color):
	note_log.append([float(g.S.get("play_time", 0.0)) if not g.S.is_empty() else 0.0, text, col])
	if note_log.size() > NOTE_LOG_MAX:
		note_log.pop_front()

## Event toast: a slim glass card with a colour-coded edge, sliding in from
## the left. Repeats of the newest toast stack into "×N" instead of piling up.
func notify(text: String, col := C_TEXT, secs := 6.0):
	col = Style.cool(col)
	var tint: Color = col if col != C_TEXT else C_CYAN
	log_note(text, col)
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
	# v0.202: a coloured mark leads each toast (the colour is its kind)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 7)
	row.add_child(HudKit.Icon.new("", tint, 9.0))
	row.add_child(l)
	card.add_child(row)
	card.set_meta("text", text)
	card.set_meta("tint", tint)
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

## v0.202 (UI overhaul stage 4): only the newest NOTE_SHOW toasts show;
## the rest wait behind a "+N more" chip (the Wristlink log keeps them all).
const NOTE_SHOW := 3
var notes_more: Label

func _stack_notes():
	var n := note_items.size()
	var hidden := 0
	for i in range(n):
		var c: Control = note_items[i][0]
		var on := i >= n - NOTE_SHOW
		if is_instance_valid(c) and c.visible != on:
			c.visible = on
		if not on:
			hidden += 1
	if notes_more != null:
		notes_more.visible = hidden > 0
		if hidden > 0:
			var t := "+%d more" % hidden
			if notes_more.text != t:
				notes_more.text = t
			if notes_more.get_index() != notes.get_child_count() - 1:
				notes.move_child(notes_more, -1)

func _toast_box(tint: Color) -> StyleBoxFlat:
	return Kit.notice_box(tint)

var hud_t := 0.0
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
	_stack_notes()
	live_t += dt
	if live_t > 0.25 and win.visible:
		live_t = 0.0
		win_credits.text = "₢" + g.fmt(float(g.S.credits))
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

func minimap_left() -> float:
	return minimap.global_position.x

func minimap_bottom() -> float:
	return minimap.global_position.y + minimap.size.y * ui_scale

## Switch the HUD between the desktop and the landscape touch layout.
func apply_touch():
	w_hud.apply_touch()
	if hub != null:
		hub.layout()
		if win.visible:
			refresh()

## The Wristlink hub replaces the old command window (v0.28): win_hub.gd
## builds the frame (win, win_title, win_credits, tab_btns, scroll, body)
## on its own canvas layer, so it shows on foot as well as in space. Modal
## cards live on that layer too, above the hub.
func build_window():
	hub = HubWin.new(self)
	hub.build()
	modal = PanelContainer.new()
	modal.add_theme_stylebox_override("panel", Style.panel(C_ACC, 18.0))
	modal.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	modal.grow_horizontal = Control.GROW_DIRECTION_BOTH
	modal.grow_vertical = Control.GROW_DIRECTION_BOTH
	hub.root.add_child(modal)
	modal.hide()
	# game.gd adds the hub's layer next to this one (a child layer would
	# hide with the HUD on foot)

## Open or close: the same id again closes the hub, Tab / "command" /
## "wristlink" close it whatever page it's on.
func toggle(t: String):
	var dest: String = hub.target(t)
	var any: bool = Routes.resolve(t) == "@last" or (not Routes.app_def(t).is_empty() and hub_of(tab) == t)
	if win.visible and (dest == tab or any):
		close()
	else:
		open(t)

## Open a page by any id: page, app, feature, old window id or hotkey action
## (routes.gd). "menu" opens the pause card, "@quick" the quick menu.
func open(t: String):
	var dest: String = hub.target(t)
	if dest == "@pause":
		front.show_pause()
		return
	if dest == "@quick":
		g.controls.open_quick()
		return
	if dest == "":
		push_warning("ui.open: no route for '%s'" % t)
		dest = "home"
	if not g.S.is_empty() and g.opening.page_lock(dest) != "":      # a new pilot's Wristlink opens a step at a time
		g.notify("%s: %s" % [Routes.page_label(dest), g.opening.page_lock(dest).to_lower()], C_GOLD)
		return
	if (dest == "system" or (dest == "galaxy" and tab == "system")) and not g.S.is_empty():
		# the System tab is the galaxy map zoomed into the system you're in
		if gmap.is_empty():
			Galaxy.new(g).free()    # fills the map's view state (and dev flags)
		gmap.level = 1.0 if dest == "system" else 0.0
		if dest == "system":
			gmap.sys = g.db.system_of(int(g.S.current))
			gmap.planet = int(g.S.current)
	if not win.visible:
		g.audio.play("ui_open", Vector2.ZERO, -4.0)
		if not g.settings.get("motion", false) and not g.smoke:
			# a quick wrist-up fade; Reduced motion makes it a cut
			win.modulate.a = 0.0
			win.create_tween().tween_property(win, "modulate:a", 1.0, 0.15)
	tab = dest
	hub.shown(dest)
	win.show()
	refresh()

func close():
	if w_inventory != null and w_inventory.screen != null:
		w_inventory.screen.fit = null
	if win.visible:
		g.audio.play("ui_close", Vector2.ZERO, -4.0)
	win.hide()
	tab = ""
	finder.query = ""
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

## Space for a page's content (the galaxy map sizes itself from this).
func content_size() -> Vector2:
	if scroll != null and scroll.size.x > 100.0:
		return scroll.size
	var vs: Vector2 = root.size if root != null and root.size.x > 100.0 else Vector2(1280, 720)
	return Vector2(vs.x * 0.94 - (40.0 if g.touch else 230.0), vs.y * 0.9 - (190.0 if g.touch else 150.0))

func refresh():
	if not win.visible:
		return
	var keep := scroll.scroll_vertical
	live.clear()
	for c in body.get_children():
		body.remove_child(c)
		c.queue_free()
	late.clear()
	room = FIRST if tab != built and keep == 0 and not g.smoke else WHOLE
	built = tab
	hub.dress(tab)
	build_page(tab)
	room = WHOLE
	_pour()
	await get_tree().process_frame
	scroll.scroll_vertical = keep

## Long pages of cards (every ship, every achievement) open with their first
## screens and get the rest over the next frames: later(box, make) in place of
## box.add_child(make.call()). Pressing something on the page builds it whole.
const FIRST := 24
const WHOLE := 1 << 30
const POUR_MS := 8.0
var room := WHOLE                # cards that may still be made at once
var late: Array = []             # [box, make] still to come, in order
var built := ""                  # the page that was built last
var pours := 0

func later(box: Container, make: Callable):
	if room > 0:
		room -= 1
		box.add_child(make.call())
	else:
		late.append([box, make])

func _pour():
	pours += 1
	var mine := pours
	var n := 0
	while not late.is_empty():
		await get_tree().process_frame
		if mine != pours:
			return
		var until := Time.get_ticks_usec() + int(POUR_MS * 1000.0)
		while not late.is_empty() and Time.get_ticks_usec() < until:
			var x: Array = late.pop_front()
			if is_instance_valid(x[0]):
				x[0].add_child(x[1].call())
		n += 1
		if late.is_empty() or n % 15 == 0:
			for c in body.get_children():
				if c is PageStage:
					c.gather()          # their 3D pictures

## Fill body with one page. Today's builders first, then the hub's own.
func build_page(t: String):
	if t in STAGED:
		var whole := body
		body = PageStage.page(self, body)
		_build_page(t)
		body = whole
	else:
		_build_page(t)

## Pages made of cards with 3D pictures (page_stage.gd). Home, the hangar, the
## ship market and the Codex put themselves on one.
const STAGED := ["upgrades", "fleet", "industry", "market", "factions", "colonies", "goals", "guide", "trade", "career", "achievements",
	"craft", "insurance", "base", "crew", "people", "outposts", "c_trade"]

func _build_page(t: String):
	match t:
		"upgrades": build_upgrades()
		"shipyard": build_shipyard()
		"fleet":
			load("res://src/ui/win_guards.gd").new(self).build()
			build_fleet_tab()
		"industry": build_industry()
		"market": build_market()
		"galaxy", "system": build_galaxy()
		"factions": build_factions()
		"colonies": build_colonies()
		"goals": build_goals()
		"guide": build_guide()
		"settings": build_settings()
		"achievements": build_achievements()
		"codex": build_codex()
		"trade": g.career_ui.build_trade(body)
		"career": g.career_ui.build_career(body)
		"inventory": w_inventory.build(body)
		"search": finder.build(body)
		"c_trade": preload("res://src/ui/trade_board.gd").build(g, body)
		_:
			if t.begins_with("c_"):
				g.contracts_app.build(body, t)
			else:
				apps.build(t, body)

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
var dip_ui

func dip_page(p: String):
	return w_factions.dip_page(p)

func build_factions():
	return w_factions.build_factions()


## Goals page: the goal list, the war arc and relic sites.
func build_goals():
	return w_industry.build_goals()
func build_colonies():
	return w_factions.build_colonies()

func check_btn(text: String, on: bool, cb: Callable) -> Button:
	return w_industry.check_btn(text, on, cb)

func build_plans():
	return w_industry.build_plans()

func build_market():
	return w_industry.build_market()

func job_reward_text(o: Dictionary, rep := false) -> String:
	return w_industry.job_reward_text(o, rep)

func job_chip(o: Dictionary) -> Label:
	return w_industry.job_chip(o)

var gmap := {}

func build_galaxy():
	return w_galaxy.build_galaxy()

func fill_galaxy_side(side: VBoxContainer):
	return w_galaxy.fill_galaxy_side(side)

var settings_page := "audio"
const SETTINGS_PAGES := [["audio", "Audio"], ["display", "Display"], ["access", "Accessibility"], ["controls", "Controls"], ["game", "Game"], ["dev", "Developer"]]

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
	return CodexWin.new(g).build(body, "achievements", content_size().x - 20.0)
func build_codex():
	return CodexWin.new(g).build(body, "codex", content_size().x - 20.0)

func apply_scale(s: float):
	ui_scale = s
	_fit_root()

var ui_scale := 1.0

func _fit_root():
	root.set_anchors_preset(Control.PRESET_TOP_LEFT)
	root.scale = Vector2.ONE * ui_scale
	root.size = get_viewport().get_visible_rect().size / ui_scale
	if hub != null:
		hub.fit(ui_scale)

func _notification(what):
	if what == NOTIFICATION_READY:
		get_viewport().size_changed.connect(_fit_root)
