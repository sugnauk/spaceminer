extends Control
## On-screen layer of the exchange: zone names over each shop bay, the card
## for the display you're standing at, and a small header. Built from the
## game's UI helpers (g.ui.plate / lbl / colours) so the shared UI style can
## restyle it in one place; the shop logic lives in shop_items.gd.

const Items := preload("res://interior/shop_items.gd")

var g
var room
var card: PanelContainer
var card_box: VBoxContainer
var header: PanelContainer
var credits: Label
var hint: Label
var zone_lbls: Array = []
var shown = null
var nope_t := 0.0
var card_style
var nope_style

func _init(game, r):
	g = game
	room = r
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var UI = g.ui
	card_style = UI.plate(Color(0.07, 0.1, 0.13, 0.94), Color(0.04, 0.06, 0.08, 0.94), UI.C_STEEL, UI.C_CYAN, 5, 10.0)
	nope_style = UI.plate(Color(0.14, 0.06, 0.05, 0.94), Color(0.08, 0.04, 0.04, 0.94), UI.C_BAD, UI.C_BAD, 5, 10.0)
	header = PanelContainer.new()
	header.add_theme_stylebox_override("panel", UI.plate(Color(0.07, 0.1, 0.13, 0.9), Color(0.04, 0.06, 0.08, 0.9), UI.C_STEEL, UI.C_GOLD, 5, 10.0))
	header.position = Vector2(16, 14)
	var hb := VBoxContainer.new()
	header.add_child(hb)
	hb.add_child(UI.lbl(str(room.opts.get("label", "TRADE EXCHANGE")).to_upper(), 16, UI.C_GOLD))
	hb.add_child(UI.lbl(str(room.opts.get("sub", "Neutral trade concourse")), 8, UI.C_DIM))
	credits = UI.lbl("", 10, UI.C_TEXT)
	hb.add_child(credits)
	add_child(header)
	hint = UI.lbl("WASD walk  ·  E buy at a display  ·  dock gate (upper deck, west) to leave", 8, UI.C_DIM)
	hint.position = Vector2(18, 0)
	add_child(hint)
	for z in Items.ZONES:
		var l := VBoxContainer.new()
		l.add_child(UI.lbl(z.name, 16, z.livery.lightened(0.35)))
		l.add_child(UI.lbl(z.sub, 8, UI.C_TEXT))
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(l)
		zone_lbls.append(l)
		if room.white:
			outline(l)
	if room.white:
		outline(hint)
	card = PanelContainer.new()
	card.add_theme_stylebox_override("panel", card_style)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_box = VBoxContainer.new()
	card.add_child(card_box)
	card.visible = false
	add_child(card)

## Dark outline so labels read on the bright Concord showroom floor.
func outline(c: Control):
	var ls: Array = [c] if c is Label else c.get_children()
	for x in ls:
		x.add_theme_constant_override("outline_size", 6)
		x.add_theme_color_override("font_outline_color", Color(0.05, 0.07, 0.1, 0.9))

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
	card.add_theme_stylebox_override("panel", nope_style if nope_t > 0.0 else card_style)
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
			card_box.add_child(UI.lbl("SHIP CATALOGUE", 8, UI.C_CYAN))
			if hero != null and not stock.is_empty():
				card_box.add_child(UI.lbl("%d / %d  ·  %s on the pad" % [int(hero.cat) + 1, stock.size(), str(room.items.info(hero.item).name)], 10, UI.C_GOLD))
			card_box.add_child(UI.lbl("[E] Show the next hull", 8, UI.C_TEXT))
		elif n is String:
			card_box.add_child(UI.lbl("DOCK GATE", 10, UI.C_CYAN))
			card_box.add_child(UI.lbl("[E] Return to your ship", 8, UI.C_TEXT))
		else:
			var inf: Dictionary = room.items.info(n.item)
			var z: Dictionary = Items.ZONES[int(n.zone)]
			card_box.add_child(UI.lbl(z.name, 8, z.livery.lightened(0.35)))
			card_box.add_child(UI.lbl(str(inf.name), 10, UI.C_GOLD))
			card_box.add_child(UI.wrap_lbl(str(inf.desc), 8, UI.C_DIM, 230))
			if str(inf.lock) != "":
				card_box.add_child(UI.lbl(str(inf.lock), 8, UI.C_GOOD if inf.owned else UI.C_BAD))
			elif inf.get("short", false):
				card_box.add_child(UI.lbl(g.fmt(float(inf.price)) + " CR  ·  not enough credits", 8, UI.C_BAD))
			else:
				var price: String = "Free" if float(inf.price) <= 0.0 else g.fmt(float(inf.price)) + " CR"
				card_box.add_child(UI.lbl("[E] %s  ·  %s" % [inf.verb, price], 10, UI.C_TEXT))
	var at: Vector2
	if n is String:
		at = room.to_screen(room.door, room.DECK_Z + 30.0)
	else:
		at = room.to_screen(n.p, room.floor_z(n.p) + 26.0)
	card.reset_size()
	card.position = (at - Vector2(card.size.x * 0.5, card.size.y + 10.0)).round()
