extends Control
## On-screen layer of the exchange: neon brand signs over each shop bay, the
## card for the display you're standing at, and a small header. Styled with
## the shared UI kit (src/ui_style.gd); each brand's sign and card glow in its
## own livery, the hall itself in exchange blue. The shop logic lives in
## shop_items.gd.

const Items := preload("res://interior/shop_items.gd")
const Style := preload("res://src/ui_style.gd")

var g
var room
var card: PanelContainer
var card_box: VBoxContainer
var header: PanelContainer
var credits: Label
var hint: HBoxContainer
var zone_lbls: Array = []
var shown = null
var nope_t := 0.0
var card_styles := {}
var nope_style
var gate_style

func _init(game, r):
	g = game
	room = r
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var UI = g.ui
	theme = UI.theme_res
	nope_style = Style.glass(Color(0.18, 0.04, 0.05, 0.9), Color(0.09, 0.02, 0.03, 0.94), Style.BAD, Style.BAD, 10, 10.0)
	gate_style = Style.glass(Color(0.05, 0.08, 0.12, 0.97), Color(0.02, 0.03, 0.05, 0.98), Style.EXCHANGE, Style.EXCHANGE, 13, 10.0)
	# hall header: exchange name, brand line and your credits
	header = PanelContainer.new()
	header.add_theme_stylebox_override("panel", Style.panel(Style.EXCHANGE, 10.0, Style.EXCHANGE))
	header.position = Vector2(16, 14)
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hb := VBoxContainer.new()
	hb.add_theme_constant_override("separation", 1)
	header.add_child(hb)
	var top := HBoxContainer.new()
	top.add_child(Style.icon_rect("exchange", 2, Style.EXCHANGE))
	top.add_child(UI.title_lbl(str(room.opts.get("label", "TRADE EXCHANGE")).to_upper(), 16, Color.WHITE))
	hb.add_child(top)
	hb.add_child(UI.lbl(str(room.opts.get("sub", "Neutral trade concourse")), 8, UI.C_DIM))
	credits = UI.title_lbl("", 16, UI.C_GOLD)
	hb.add_child(credits)
	add_child(header)
	# controls line with key chips
	hint = HBoxContainer.new()
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.add_theme_constant_override("separation", 6)
	for part in [["WASD", "walk"], ["E", "buy at a display"], ["Gate", "upper deck, west, to leave"]]:
		hint.add_child(key_chip(part[0], Style.NEON))
		hint.add_child(UI.lbl(part[1] + "   ", 8, UI.C_DIM))
	hint.position = Vector2(18, 0)
	add_child(hint)
	# neon brand signs over each shop bay
	for z in Items.ZONES:
		var sign := PanelContainer.new()
		sign.add_theme_stylebox_override("panel", Style.glass(Color(0.03, 0.05, 0.08, 0.55), Color(0.02, 0.03, 0.05, 0.7), z.livery.lightened(0.25), Color(0, 0, 0, 0), 0, 8.0, 3))
		sign.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var l := VBoxContainer.new()
		l.add_theme_constant_override("separation", 0)
		var nm: Label = UI.lbl(z.name, 16, z.livery.lightened(0.45))
		nm.add_theme_font_override("font", UI.ui_caps)
		glow(nm, z.livery)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_child(nm)
		var sub: Label = UI.lbl(z.sub, 8, UI.C_TEXT)
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_child(sub)
		sign.add_child(l)
		add_child(sign)
		zone_lbls.append(sign)
	card = PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_box = VBoxContainer.new()
	card_box.add_theme_constant_override("separation", 3)
	card.add_child(card_box)
	card.visible = false
	add_child(card)

## Soft neon halo on a label in the given colour.
func glow(l: Label, col: Color, size := 6):
	l.add_theme_color_override("font_shadow_color", Color(col.r, col.g, col.b, 0.55))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 0)
	l.add_theme_constant_override("shadow_outline_size", size)

## A key in a glowing chip, e.g. [E].
func key_chip(k: String, col: Color) -> Label:
	var l: Label = g.ui.lbl(k, 8, col.lightened(0.5))
	l.add_theme_font_override("font", g.ui.ui_bold)
	l.add_theme_stylebox_override("normal", Style.chip(col))
	return l

## The card for a brand, tinted in its livery (cached per zone).
func zone_style(z: int) -> StyleBox:
	if not card_styles.has(z):
		var c: Color = Items.ZONES[z].livery
		card_styles[z] = Style.glass(Color(0.05, 0.08, 0.12, 0.97), Color(0.02, 0.03, 0.05, 0.98), c.lightened(0.15), c.lightened(0.2), 13, 10.0)
	return card_styles[z]

## The buy strip: a lit bar in the brand colour with the key and price.
func buy_strip(text: String, col: Color, lit: bool) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Style.button("pressed" if lit else "hover", col, 8.0))
	var l: Label = g.ui.lbl(text, 16, Style.INK if lit else g.ui.C_TEXT)
	l.add_theme_font_override("font", g.ui.ui_caps)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	return p

func nope(_d):
	nope_t = 0.6
	shown = null

func refresh():
	var UI = g.ui
	var dt := get_process_delta_time()
	nope_t = maxf(0.0, nope_t - dt)
	credits.text = g.fmt(float(g.S.credits)) + " CR"
	hint.position.y = get_viewport_rect().size.y - 30
	for i in range(zone_lbls.size()):
		var tag: Array = room.zone_tag(i)
		var sp: Vector2 = room.to_screen(tag[0], tag[1])
		var l: Control = zone_lbls[i]
		l.position = sp - Vector2(l.size.x * 0.5, l.size.y)
	var n = room.near
	if n == null:
		card.visible = false
		shown = null
		return
	card.visible = true
	var style: StyleBox = gate_style
	if nope_t > 0.0:
		style = nope_style
	elif n is Dictionary and n.has("zone"):
		style = zone_style(int(n.zone))
	card.add_theme_stylebox_override("panel", style)
	var key := ""
	if n is String:
		key = "door"
	else:
		key = str(n.item) + str(n.info) + str(g.S.credits) + (str(room.hero.cat) if room.hero != null else "")
	if key != str(shown):
		shown = key
		for c in card_box.get_children():
			c.queue_free()
		if n is Dictionary and n.get("browse", false):
			var hero = room.hero
			var stock: Array = room.items.stock("yard")
			var cz: Color = Items.ZONES[2].livery
			var h: Label = UI.lbl("SHIP CATALOGUE", 8, cz.lightened(0.45))
			h.add_theme_font_override("font", UI.ui_caps)
			card_box.add_child(h)
			if hero != null and not stock.is_empty():
				card_box.add_child(UI.title_lbl(str(room.items.info(hero.item).name).to_upper(), 16, Color.WHITE))
				card_box.add_child(UI.lbl("%d of %d on the pad" % [int(hero.cat) + 1, stock.size()], 8, UI.C_DIM))
			card_box.add_child(hbox_of([key_chip("E", cz), UI.lbl("Show the next hull", 8, UI.C_TEXT)]))
		elif n is String:
			var h2: Label = UI.lbl("DOCK GATE", 8, Style.EXCHANGE.lightened(0.4))
			h2.add_theme_font_override("font", UI.ui_caps)
			card_box.add_child(h2)
			card_box.add_child(hbox_of([key_chip("E", Style.EXCHANGE), UI.lbl("Return to your ship", 8, UI.C_TEXT)]))
		else:
			var inf: Dictionary = room.items.info(n.item)
			var z: Dictionary = Items.ZONES[int(n.zone)]
			var col: Color = z.livery.lightened(0.15)
			var brand: Label = UI.lbl(z.name, 8, z.livery.lightened(0.45))
			brand.add_theme_font_override("font", UI.ui_caps)
			glow(brand, z.livery, 4)
			card_box.add_child(brand)
			card_box.add_child(UI.title_lbl(str(inf.name).to_upper(), 16, Color.WHITE))
			card_box.add_child(UI.wrap_lbl(str(inf.desc), 8, UI.C_DIM, 250))
			if str(inf.lock) != "":
				var lk: Label = UI.lbl(str(inf.lock), 8, UI.C_GOOD if inf.owned else UI.C_BAD)
				lk.add_theme_stylebox_override("normal", Style.chip(UI.C_GOOD if inf.owned else UI.C_BAD))
				card_box.add_child(lk)
			elif inf.get("short", false):
				card_box.add_child(buy_strip(g.fmt(float(inf.price)) + " CR", col, false))
				card_box.add_child(UI.lbl("Not enough credits", 8, UI.C_BAD))
			else:
				var price: String = "Free" if float(inf.price) <= 0.0 else g.fmt(float(inf.price)) + " CR"
				card_box.add_child(buy_strip("[E]  %s  ·  %s" % [str(inf.verb).to_upper(), price], col, true))
	var at: Vector2
	if n is String:
		at = room.to_screen(room.door, room.DECK_Z + 30.0)
	else:
		at = room.to_screen(n.p, room.floor_z(n.p) + 26.0)
	card.reset_size()
	card.position = (at - Vector2(card.size.x * 0.5, card.size.y + 10.0)).round()

func hbox_of(children: Array) -> HBoxContainer:
	var h := HBoxContainer.new()
	for c in children:
		h.add_child(c)
	return h
