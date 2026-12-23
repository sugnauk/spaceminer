extends Control
## On-screen layer of the exchange: neon brand signs over each shop bay, the
## card for the display you're standing at, and a small header. v0.28: the
## display card is a kiosk (src/ui/kiosk.gd): brand header and standing, a
## stat sheet against what you have fitted, and a buy bar you can also click
## or tap. Styled with
## the shared UI kit (src/ui/ui_style.gd); each brand's sign and card glow in its
## own livery, the hall itself in exchange blue. The shop logic lives in
## shop_items.gd.

const Items := preload("res://src/stations/shop_items.gd")
const Style := preload("res://src/ui/ui_style.gd")
const Kiosk := preload("res://src/ui/kiosk.gd")
const Card := preload("res://src/stations/shop_card.gd")
const Terminal := preload("res://src/stations/shop_terminal.gd")

var g
var room
var card: PanelContainer
var term                        # the shop terminal prompt while you are in a shop
var card_box: VBoxContainer
var header: PanelContainer
var credits: Label
var hint: HBoxContainer
var zone_lbls: Array = []
var lift_lbls: Array = []
var lift_arrow: Label
var floor_lbl: Label
var way_lbls: Array = []        # one per wayfinding pylon
var extra_lbls: Array = []      # [label, room point, height, floor]: sales hall
var banner: Label
var suit                        # the Suit HUD (src/ui/suit_hud.gd, v0.28): place, credits, vitals
var veil: ColorRect
var shown = null
var nope_t := 0.0
var nope_style
var tags: Array = []            # v0.85: price tags over the displays near you

func _init(game, r):
	g = game
	room = r
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var UI = g.ui
	theme = UI.theme_res
	nope_style = Style.glass(Color(0.18, 0.04, 0.05, 0.9), Color(0.09, 0.02, 0.03, 0.94), Style.BAD, Style.BAD, 10, 10.0)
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
	var cu: Dictionary = room.items.culture()
	var sub_t := str(room.opts.get("sub", "Neutral trade concourse"))
	if not cu.is_empty():
		sub_t = "%s · %s" % [str(cu.name), "CAPITAL SHOPPING DISTRICT" if bool(cu.capital) else "station high street"]
	# task 5.7: the station's regional tagline (faction_style.gd STATIONS)
	if room.get("rs") is Dictionary and str(room.rs.get("sub", "")) != "" and not room.opts.get("home", false) and not room.get("den"):
		sub_t = "%s · %s" % [str(room.rs.sub), "CAPITAL SHOPPING DISTRICT" if not cu.is_empty() and bool(cu.capital) else "station high street"]
	hb.add_child(UI.lbl(sub_t, 8, UI.C_DIM))
	floor_lbl = UI.lbl("", 8, Color("#f6e3a6"))
	floor_lbl.add_theme_font_override("font", UI.ui_caps)
	hb.add_child(floor_lbl)
	credits = UI.title_lbl("", 16, UI.C_GOLD)
	hb.add_child(credits)
	add_child(header)
	# controls line with key chips
	hint = HBoxContainer.new()
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.add_theme_constant_override("separation", 6)
	for part in [["move", "walk"], ["interact", "buy or use"], ["LIFTS", str(room.lift_hint) if "lift_hint" in room else "west end of every floor: other floors and the hangar"]]:
		var kc := key_chip(part[0], Style.NEON)
		if part[0] != "LIFTS":
			kc.set_meta("action", part[0])
			kc.text = g.controls.label(part[0])
		hint.add_child(kc)
		hint.add_child(UI.lbl(part[1] + "   ", 8, UI.C_DIM))
	hint.position = Vector2(18, 0)
	add_child(hint)
	# v0.28: the Suit HUD carries the place, credits and routes instead
	header.visible = false
	hint.visible = false
	suit = preload("res://src/ui/suit_hud.gd").new(g)
	add_child(suit)
	# neon brand signs over each shop bay
	for zi in range(Items.ZONES.size()):
		var z: Dictionary = Items.ZONES[zi]
		var zl: Color = Items.livery(zi)
		var sign := PanelContainer.new()
		sign.add_theme_stylebox_override("panel", Style.glass(Color(0.03, 0.05, 0.08, 0.55), Color(0.02, 0.03, 0.05, 0.7), zl.lightened(0.25), Color(0, 0, 0, 0), 0, 8.0, 3))
		sign.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var l := VBoxContainer.new()
		l.add_theme_constant_override("separation", 0)
		var st: Array = room.shop_sign(zi) if room.has_method("shop_sign") else [z.name, z.sub]
		var nm: Label = UI.lbl(str(st[0]), 16, zl.lightened(0.45))
		nm.add_theme_font_override("font", UI.ui_caps)
		glow(nm, zl)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_child(nm)
		var sub: Label = UI.lbl(str(st[1]), 8, UI.C_TEXT)
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_child(sub)
		sign.add_child(l)
		add_child(sign)
		zone_lbls.append(sign)
	# lift signs: one lift a floor, to every floor (and the hangar from the concourse)
	for l in room.lifts:
		var hangar: bool = -1 in l.get("dests", [l.to])
		var col: Color = Style.NEON
		var ls := PanelContainer.new()
		ls.add_theme_stylebox_override("panel", Style.glass(Color(0.02, 0.10, 0.14, 0.8) if hangar else Color(0.04, 0.1, 0.15, 0.8), Color(0.01, 0.05, 0.08, 0.9), col, col, 10, 8.0, 3))
		ls.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ll: Label = UI.lbl(str(l.get("sign", "▲▼ LIFT · HANGAR + ALL FLOORS" if hangar else "▲▼ LIFT · ALL FLOORS")), 8, col.lightened(0.5))
		ll.add_theme_font_override("font", UI.ui_caps)
		glow(ll, col, 6)
		ls.add_child(ll)
		add_child(ls)
		lift_lbls.append(ls)
	# wayfinding: every floor and what's on it, this one lit
	for sg in room.signs:
		var wp := PanelContainer.new()
		wp.add_theme_stylebox_override("panel", Style.glass(Color(0.043, 0.102, 0.149, 0.85), Color(0.027, 0.067, 0.106, 0.9), Style.NEON, Color(0, 0, 0, 0), 0, 6.0, 2))
		wp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var wb := VBoxContainer.new()
		wb.add_theme_constant_override("separation", 0)
		if room.has_method("way_lines"):
			for wt in room.way_lines(sg.p):
				wb.add_child(UI.lbl(str(wt[0]), 8, Color("#ffcf8a") if wt[1] else UI.C_TEXT))
		for k in range(room.FLOORS.size() - 1, -1, -1) if room.FLOORS.size() > 1 else []:
			var fd: Dictionary = room.FLOORS[k]
			var here: bool = k == int(sg.fl)
			var txt := "L%d  %s%s" % [int(fd.lv), _fname(k), "  · YOU ARE HERE" if here else ""]
			var wl: Label = UI.lbl(txt, 8, Color("#f6e3a6") if here else UI.C_TEXT)
			if here:
				wl.add_theme_font_override("font", UI.ui_caps)
			wb.add_child(wl)
		wp.add_child(wb)
		add_child(wp)
		way_lbls.append(wp)
	# the sales hall doors
	if room.has_hall():
		add_extra("SHIP SALES HALL", "Every hull · walk in", Color("#1fa89a"), room.gate_point() - Vector2(0, 1.4 * room.T), room.DECK_Z + 70.0 * room.V, 0)
	if room.get("quarter") != null:
		for s in room.quarter.signs:
			add_extra(s[0], s[1], s[2], s[3], s[4], room.quarter.f)
	banner = UI.title_lbl("", 16, Color("#f6e3a6"))
	banner.add_theme_font_override("font", UI.ui_caps)
	glow(banner, Color("#f6e3a6"), 10)
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(banner)
	# arrow at the screen edge pointing to the nearest lift when it's off screen
	lift_arrow = UI.lbl("◀ LIFTS", 16, Style.NEON.lightened(0.5))
	lift_arrow.add_theme_font_override("font", UI.ui_caps)
	glow(lift_arrow, Style.NEON, 8)
	lift_arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(lift_arrow)
	card = PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_PASS     # its bars can be clicked or tapped
	card_box = VBoxContainer.new()
	card_box.add_theme_constant_override("separation", 3)
	card.add_child(card_box)
	card.visible = false
	add_child(card)
	term = Terminal.Bar.new(g, func(): room.open_terminal())
	add_child(term)
	veil = ColorRect.new()
	veil.color = Color(0, 0, 0, 0)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(veil)

## A big neon sign over a room point (shown on its floor only).
func add_extra(title: String, sub_t: String, col: Color, p: Vector2, h: float, f: int):
	var UI = g.ui
	var sign := PanelContainer.new()
	sign.add_theme_stylebox_override("panel", Style.glass(Color(0.03, 0.05, 0.08, 0.6), Color(0.02, 0.03, 0.05, 0.75), col.lightened(0.25), Color(0, 0, 0, 0), 0, 8.0, 3))
	sign.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := VBoxContainer.new()
	l.add_theme_constant_override("separation", 0)
	var nm: Label = UI.lbl(title, 16, col.lightened(0.45))
	nm.add_theme_font_override("font", UI.ui_caps)
	glow(nm, col)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_child(nm)
	var sub: Label = UI.lbl(sub_t, 8, UI.C_TEXT)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_child(sub)
	sign.add_child(l)
	add_child(sign)
	extra_lbls.append([sign, p, h, f])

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

func nope(_d):
	nope_t = 0.6
	shown = null

func refresh():
	var UI = g.ui
	var dt := get_process_delta_time()
	nope_t = maxf(0.0, nope_t - dt)
	credits.text = g.fmt(float(g.S.credits)) + " CR"
	hint.position.y = get_viewport_rect().size.y - 30
	hint.visible = not g.touch     # on touch the stick, USE and the bar say it
	# prompts follow the device in use (keyboard or pad)
	if hint.get_meta("dev", "") != g.controls.shown_device():
		hint.set_meta("dev", g.controls.shown_device())
		for kc in hint.get_children():
			if kc.has_meta("action"):
				kc.text = g.controls.label(str(kc.get_meta("action")))
		shown = null
	var vs := get_viewport_rect().size
	var scr := Rect2(Vector2(-200, -100), vs + Vector2(400, 200))
	var f: int = room.fl
	var fd: Dictionary = room.FLOORS[f]
	if room.has_method("place_line"):       # a station's deck: the district you are in
		floor_lbl.text = "%s · %s" % [room.place_line(), str(fd.sub)]
		suit.set_place(str(room.opts.get("label", "TRADE EXCHANGE")), "%s  ·  weapons holstered" % str(room.place_line()).capitalize())
	else:
		floor_lbl.text = "LEVEL %d · %s · %s" % [int(fd.lv), _fname(f), str(fd.sub)]
		suit.set_place(str(room.opts.get("label", "TRADE EXCHANGE")), "L%d %s  ·  %s  ·  weapons holstered" % [int(fd.lv), _fname(f).capitalize(), "Back Room · fixers · no law" if room.get("den") and fd.id == "lobby" else str(fd.sub)])
	for i in range(zone_lbls.size()):
		var tag: Array = room.zone_tag(i)
		var sp: Vector2 = room.to_screen(tag[0], tag[1])
		var l: Control = zone_lbls[i]
		# v0.93: a shuttered shop has no sign
		l.visible = room.zone_floor(i) == f and scr.has_point(sp) and (not room.has_method("zone_open") or room.zone_open(i))
		# shops stage 1: inside a shop its sign would hang over the counter
		if l.visible and room.has_method("shop_rect") and room.shop_rect(i).has_point(room.player.p):
			l.visible = false
		l.position = sp - Vector2(l.size.x * 0.5, l.size.y)
	var any_lift := false
	var pulse := 0.75 + 0.25 * sin(room.t * 4.0)
	for i in range(lift_lbls.size()):
		var lf: Dictionary = room.lifts[i]
		var lp: Vector2 = lf.p
		var sp2: Vector2 = room.to_screen(lp, room.floor_z(lp) + 64.0)
		var l2: Control = lift_lbls[i]
		l2.visible = int(lf.fl) == f and scr.has_point(sp2)
		l2.modulate.a = pulse if -1 in lf.get("dests", [lf.to]) else 0.9
		any_lift = any_lift or (l2.visible and Rect2(Vector2.ZERO, vs).has_point(sp2))
		l2.position = sp2 - Vector2(l2.size.x * 0.5, l2.size.y)
	for i in range(way_lbls.size()):
		var sgp: Vector2 = room.signs[i].p
		var sp3: Vector2 = room.to_screen(sgp, room.floor_z(sgp) + 62.0)
		var l3: Control = way_lbls[i]
		l3.visible = int(room.signs[i].fl) == f and sgp.distance_to(room.player.p) < (9.0 if room.FLOORS.size() > 1 else 5.0) * room.T and Rect2(Vector2.ZERO, vs).grow(40).has_point(sp3)
		l3.position = sp3 - Vector2(l3.size.x * 0.5, l3.size.y)
	for e in extra_lbls:
		var sp4: Vector2 = room.to_screen(e[1], e[2])
		var l4: Control = e[0]
		l4.visible = int(e[3]) == f and scr.has_point(sp4)
		l4.position = sp4 - Vector2(l4.size.x * 0.5, l4.size.y)
	var since: float = room.t - float(room.arrived_t)
	banner.visible = since < 2.6
	if banner.visible:
		banner.text = _fname(f) if room.FLOORS.size() == 1 else "LEVEL %d · %s" % [int(fd.lv), _fname(f)]
		banner.modulate.a = clampf(minf(since * 3.0, (2.6 - since) * 1.5), 0.0, 1.0)
		banner.reset_size()
		banner.position = Vector2((vs.x - banner.size.x) * 0.5, 64.0)
	veil.size = vs
	veil.color.a = clampf(float(room.fade), 0.0, 1.0)
	lift_arrow.visible = not any_lift
	if lift_arrow.visible:
		var tgt: Vector2 = room.to_screen(room.nearest_lift(), 0.0)
		var left: bool = tgt.x < vs.x * 0.5
		var nm: String = room.out_name() if room.has_method("out_name") else ("DOCK" if room.has_method("tower_door") else "LIFTS")
		lift_arrow.text = "◀ " + nm if left else nm + " ▶"
		lift_arrow.position = Vector2(14.0 if left else vs.x - lift_arrow.size.x - 14.0, clampf(tgt.y, 150.0, vs.y - 60.0))
		lift_arrow.modulate.a = pulse
	price_tags(vs)
	var sh: Array = room.shop_here() if room.modal == null and not room.leaving else []
	term.show_for(str(sh[0]) if not sh.is_empty() else "", sh[1] if not sh.is_empty() else Style.EXCHANGE)
	var n = room.near
	if n == null:
		card.visible = false
		shown = null
		return
	card.visible = true
	var tint: Color = Style.EXCHANGE
	if n is Dictionary and n.has("zone"):
		tint = Items.livery(int(n.zone))
	card.add_theme_stylebox_override("panel", nope_style if nope_t > 0.0 else Kiosk.frame(tint, 10.0))
	var key := ""
	if n is String or str(n.get("kind", "")) in ["lift", "tram"]:
		key = "door" + str(n.get("to", "")) + str(n.get("kind", "")) + str(n.get("what", "")) if n is Dictionary else "door"
	else:
		key = str(n.item) + str(n.info) + str(g.S.credits)
	key += "|" + g.controls.shown_device() + str(g.touch)
	if key != str(shown):
		shown = key
		for c in card_box.get_children():
			card_box.remove_child(c)
			c.queue_free()
		if key.begins_with("door"):
			build_door_card(n)
		else:
			build_item_card(n)
	card.reset_size()
	if key.begins_with("door") or g.touch:
		# doors, and every card on touch, float over the thing you're at
		var at: Vector2
		if key.begins_with("door"):
			var dp: Vector2 = n.p if n is Dictionary else room.door
			at = room.to_screen(dp, room.floor_z(dp) + 40.0)
		else:
			at = room.to_screen(n.p, room.floor_z(n.p) + 26.0)
		card.position = (at - Vector2(card.size.x * 0.5, card.size.y + 10.0)).round()
		card.position.x = clampf(card.position.x, 6.0, vs.x - card.size.x - 6.0)
		card.position.y = maxf(card.position.y, 6.0)
	else:
		# v0.28: the display card is a kiosk on the right (world on the left)
		# v0.85: from the top, clear of the minimap in the bottom corner
		card.position = Vector2(vs.x - card.size.x - 12.0, clampf(76.0, 8.0, maxf(8.0, vs.y - card.size.y - 40.0))).round()

## v0.85: a small price tag floats over each display near you (gold
## price, green when it's yours, red when something's in the way), so a
## shop reads at a glance before you walk up to every pedestal.
func price_tags(vs: Vector2):
	var shown_n := 0
	var reach: float = 7.0 * room.T
	for d in room.displays:
		if shown_n >= 12:
			break
		if int(d.fl) != room.fl or d.get("gone", false) or (d.info as Dictionary).is_empty() or str(d.item.kind) == "missions":
			continue
		if (d.p as Vector2).distance_to(room.player.p) > reach or (room.near is Dictionary and is_same(room.near, d)):
			continue
		var sp: Vector2 = room.to_screen(d.p, room.floor_z(d.p) + float(d.h) * room.V + 30.0)
		if not Rect2(Vector2.ZERO, vs).has_point(sp):
			continue
		var l: Label = tag_label(shown_n)
		var tt: Array = Card.tag_text(g, d.info)
		l.text = str(tt[0])
		l.add_theme_color_override("font_color", tt[1])
		l.visible = true
		l.reset_size()
		l.position = (sp - Vector2(l.size.x * 0.5, l.size.y)).round()
		shown_n += 1
	for i in range(shown_n, tags.size()):
		tags[i].visible = false

func tag_label(i: int) -> Label:
	while tags.size() <= i:
		var l: Label = g.ui.lbl("", 8, Style.GOLD)
		l.add_theme_font_override("font", g.ui.ui_bold)
		var s := StyleBoxFlat.new()
		s.bg_color = Color(0.02, 0.03, 0.05, 0.78)
		s.border_color = Color(1, 1, 1, 0.18)
		s.border_width_bottom = 1
		s.content_margin_left = 5
		s.content_margin_right = 5
		s.content_margin_top = 1
		s.content_margin_bottom = 1
		l.add_theme_stylebox_override("normal", s)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(l)
		move_child(l, card.get_index())
		tags.append(l)
	return tags[i]

## Lift and sales hall doors: what it is and the use bar.
func build_door_card(n):
	var UI = g.ui
	var to := int(n.get("to", -1)) if n is Dictionary else -1
	var title := "LIFT TO HANGAR"
	var what := "Return to your ship"
	if to == room.LIFT_ANY:
		title = "LIFT"
		what = "Hangar and every floor" if room.fl == 0 else "Every floor of the exchange"
	elif to == -2:
		title = "SHIP SALES HALL"
		what = "Walk in and browse every hull"
	elif to >= 0:
		var tf: Dictionary = room.FLOORS[to]
		title = "LIFT · LEVEL %d" % int(tf.lv)
		what = "%s: %s" % [_fname(to).capitalize(), str(tf.sub)]
	if n is Dictionary and n.has("title"):
		title = str(n.title)
		what = str(n.what)
	card_box.add_child(Kiosk.caps(g, title, Style.EXCHANGE.lightened(0.4)))
	card_box.add_child(UI.lbl(what, 8, UI.C_TEXT))
	card_box.add_child(use_bar(what if g.touch else "Use", Style.EXCHANGE, true))

## The display card (v0.28 kiosk style; v0.85 the shared shop card,
## shop_card.gd, so city and outpost shops show the same): brand header and
## standing, a picture, the item, a stat sheet against what you have, then
## the price strip and the buy bar (clickable or tappable).
func build_item_card(n):
	# UI overhaul stage 3: guns and armour show their picture
	var pic: bool = str(n.item.get("kind", "")) in ["gun", "helmet", "torso", "legs", "pack", "suitset"]
	Card.build(g, card_box, n.item, room.items.info(n.item), int(n.zone), func(text, col): return use_bar(text, col, true), {"preview": pic, "width": 340.0})

## The lit bar that does what E does here.
func use_bar(text: String, col: Color, lit: bool) -> Button:
	var b := Kiosk.action_bar(g, text, func(): room.interact(), col, Kiosk.key_for(g, "interact"), lit)
	b.set_meta("use_bar", true)
	return b

## Stat sheet rows against what you have now (shop_card.gd).
func stat_rows(item: Dictionary) -> Array:
	return Card.stat_rows(g, item)

func fitted_text(item: Dictionary) -> String:
	return Card.fitted_text(g, item)

func zone_icon(id: String) -> String:
	return Card.zone_icon(id)

func hbox_of(children: Array) -> HBoxContainer:
	var h := HBoxContainer.new()
	for c in children:
		h.add_child(c)
	return h

## A floor's name as this station signs it (task 5.7: exchange.floor_name).
func _fname(f: int) -> String:
	return str(room.floor_name(f)) if room.has_method("floor_name") else str(room.FLOORS[f].name)
