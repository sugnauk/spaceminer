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
const SalesUI := preload("res://src/stations/sales_ui.gd")

var g
var room
var card: PanelContainer
var card_box: VBoxContainer
var header: PanelContainer
var credits: Label
var hint: HBoxContainer
var zone_lbls: Array = []
var lift_lbls: Array = []
var lift_arrow: Label
var floor_lbl: Label
var way_lbls: Array = []        # one per wayfinding pylon
var extra_lbls: Array = []      # [label, room point, height, floor]: arcade, sales hall
var banner: Label
var suit                        # the Suit HUD (src/ui/suit_hud.gd, v0.28): place, credits, vitals
var veil: ColorRect
var shown = null
var nope_t := 0.0
var nope_style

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
	hb.add_child(UI.lbl(sub_t, 8, UI.C_DIM))
	floor_lbl = UI.lbl("", 8, Color("#ffcf8a"))
	floor_lbl.add_theme_font_override("font", UI.ui_caps)
	hb.add_child(floor_lbl)
	credits = UI.title_lbl("", 16, UI.C_GOLD)
	hb.add_child(credits)
	add_child(header)
	# controls line with key chips
	hint = HBoxContainer.new()
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.add_theme_constant_override("separation", 6)
	for part in [["move", "walk"], ["interact", "buy or use"], ["LIFTS", "west end of every floor: other floors and the hangar"]]:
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
		var nm: Label = UI.lbl(z.name, 16, zl.lightened(0.45))
		nm.add_theme_font_override("font", UI.ui_caps)
		glow(nm, zl)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_child(nm)
		var sub: Label = UI.lbl(z.sub, 8, UI.C_TEXT)
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_child(sub)
		sign.add_child(l)
		add_child(sign)
		zone_lbls.append(sign)
	# lift signs: where each lift goes (cyan for the hangar, amber between floors)
	for l in room.lifts:
		var hangar: bool = int(l.to) == -1
		var col: Color = Style.NEON if hangar else Color("#ffb347")
		var ls := PanelContainer.new()
		ls.add_theme_stylebox_override("panel", Style.glass(Color(0.02, 0.10, 0.14, 0.8) if hangar else Color(0.12, 0.07, 0.02, 0.8), Color(0.01, 0.05, 0.08, 0.9), col, col, 10, 8.0, 3))
		ls.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ll: Label = UI.lbl(("▼ LIFT TO HANGAR" if hangar else ("▲ " if int(l.to) > int(l.fl) else "▼ ") + str(l.label)), 8, col.lightened(0.5))
		ll.add_theme_font_override("font", UI.ui_caps)
		glow(ll, col, 6)
		ls.add_child(ll)
		add_child(ls)
		lift_lbls.append(ls)
	# wayfinding: every floor and what's on it, this one lit
	for sg in room.signs:
		var wp := PanelContainer.new()
		wp.add_theme_stylebox_override("panel", Style.glass(Color(0.06, 0.05, 0.04, 0.82), Color(0.03, 0.03, 0.03, 0.9), Color("#ffb347"), Color(0, 0, 0, 0), 0, 6.0, 2))
		wp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var wb := VBoxContainer.new()
		wb.add_theme_constant_override("separation", 0)
		for k in range(room.FLOORS.size() - 1, -1, -1):
			var fd: Dictionary = room.FLOORS[k]
			var here: bool = k == int(sg.fl)
			var txt := "L%d  %s%s" % [int(fd.lv), str(fd.name), "  · YOU ARE HERE" if here else ""]
			var wl: Label = UI.lbl(txt, 8, Color("#ffcf8a") if here else UI.C_TEXT)
			if here:
				wl.add_theme_font_override("font", UI.ui_caps)
			wb.add_child(wl)
		wp.add_child(wb)
		add_child(wp)
		way_lbls.append(wp)
	# the sales hall doors and the arcade corner
	add_extra("SHIP SALES HALL", "Every hull · walk in", Color("#1fa89a"), room.gate_point() - Vector2(0, 1.4 * room.T), room.DECK_Z + 70.0 * room.V, 0)
	for f in range(room.FLOORS.size()):
		if room.FLOORS[f].id == "food":
			add_extra("ARCADE", "5 CR a round", Color("#b06aff"), room.at(f, 28.0, room.ROW_S + 3.4), 36.0, f)
	banner = UI.title_lbl("", 16, Color("#ffcf8a"))
	banner.add_theme_font_override("font", UI.ui_caps)
	glow(banner, Color("#ffb347"), 10)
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
	floor_lbl.text = "LEVEL %d · %s · %s" % [int(fd.lv), str(fd.name), str(fd.sub)]
	suit.set_place(str(room.opts.get("label", "TRADE EXCHANGE")), "L%d %s  ·  %s  ·  weapons holstered" % [int(fd.lv), str(fd.name).capitalize(), str(fd.sub)])
	for i in range(zone_lbls.size()):
		var tag: Array = room.zone_tag(i)
		var sp: Vector2 = room.to_screen(tag[0], tag[1])
		var l: Control = zone_lbls[i]
		l.visible = room.zone_floor(i) == f and scr.has_point(sp)
		l.position = sp - Vector2(l.size.x * 0.5, l.size.y)
	var any_lift := false
	var pulse := 0.75 + 0.25 * sin(room.t * 4.0)
	for i in range(lift_lbls.size()):
		var lf: Dictionary = room.lifts[i]
		var lp: Vector2 = lf.p
		var sp2: Vector2 = room.to_screen(lp, room.floor_z(lp) + 64.0)
		var l2: Control = lift_lbls[i]
		l2.visible = int(lf.fl) == f and scr.has_point(sp2)
		l2.modulate.a = pulse if int(lf.to) == -1 else 0.9
		any_lift = any_lift or (l2.visible and Rect2(Vector2.ZERO, vs).has_point(sp2))
		l2.position = sp2 - Vector2(l2.size.x * 0.5, l2.size.y)
	for i in range(way_lbls.size()):
		var sgp: Vector2 = room.signs[i].p
		var sp3: Vector2 = room.to_screen(sgp, room.floor_z(sgp) + 62.0)
		var l3: Control = way_lbls[i]
		l3.visible = int(room.signs[i].fl) == f and sgp.distance_to(room.player.p) < 9.0 * room.T and Rect2(Vector2.ZERO, vs).grow(40).has_point(sp3)
		l3.position = sp3 - Vector2(l3.size.x * 0.5, l3.size.y)
	for e in extra_lbls:
		var sp4: Vector2 = room.to_screen(e[1], e[2])
		var l4: Control = e[0]
		l4.visible = int(e[3]) == f and scr.has_point(sp4)
		l4.position = sp4 - Vector2(l4.size.x * 0.5, l4.size.y)
	var since: float = room.t - float(room.arrived_t)
	banner.visible = since < 2.6
	if banner.visible:
		banner.text = "LEVEL %d · %s" % [int(fd.lv), str(fd.name)]
		banner.modulate.a = clampf(minf(since * 3.0, (2.6 - since) * 1.5), 0.0, 1.0)
		banner.reset_size()
		banner.position = Vector2((vs.x - banner.size.x) * 0.5, 64.0)
	veil.size = vs
	veil.color.a = clampf(float(room.fade), 0.0, 1.0)
	lift_arrow.visible = not any_lift
	if lift_arrow.visible:
		var tgt: Vector2 = room.to_screen(room.nearest_lift(), 0.0)
		var left: bool = tgt.x < vs.x * 0.5
		lift_arrow.text = "◀ LIFTS" if left else "LIFTS ▶"
		lift_arrow.position = Vector2(14.0 if left else vs.x - lift_arrow.size.x - 14.0, clampf(tgt.y, 150.0, vs.y - 60.0))
		lift_arrow.modulate.a = pulse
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
	if n is String or str(n.get("kind", "")) in ["lift", "arcade"]:
		key = "door" + str(n.get("to", "")) + str(n.get("kind", "")) if n is Dictionary else "door"
	else:
		key = str(n.item) + str(n.info) + str(g.S.credits) + (str(g.home.deliver_on()) if g.get("home") != null else "")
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
		card.position = Vector2(vs.x - card.size.x - 12.0, clampf(vs.y * 0.5 - card.size.y * 0.5, 64.0, maxf(64.0, vs.y - card.size.y - 40.0))).round()

## Lift, sales hall doors and the arcade: what it is and the use bar.
func build_door_card(n):
	var UI = g.ui
	var to := int(n.get("to", -1)) if n is Dictionary else -1
	var title := "LIFT TO HANGAR"
	var what := "Return to your ship"
	if n is Dictionary and str(n.get("kind", "")) == "arcade":
		title = "ARCADE · ASTRO BLASTER"
		what = "Play a round (5 CR)"
	elif to == -2:
		title = "SHIP SALES HALL"
		what = "Walk in and browse every hull"
	elif to >= 0:
		var tf: Dictionary = room.FLOORS[to]
		title = "LIFT · LEVEL %d" % int(tf.lv)
		what = "%s: %s" % [str(tf.name).capitalize(), str(tf.sub)]
	card_box.add_child(Kiosk.caps(g, title, Style.EXCHANGE.lightened(0.4)))
	card_box.add_child(UI.lbl(what, 8, UI.C_TEXT))
	card_box.add_child(use_bar(what if g.touch else "Use", Style.EXCHANGE, true))

## The display card (v0.28 kiosk style): brand header and standing, the
## item, a stat sheet against what you have, then the buy bar and the
## send-to-base bar. Both bars can be clicked or tapped.
func build_item_card(n):
	var UI = g.ui
	var inf: Dictionary = room.items.info(n.item)
	var z: Dictionary = Items.ZONES[int(n.zone)]
	var zl2: Color = Items.livery(int(n.zone))
	var col: Color = zl2.lightened(0.15)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	head.add_child(Style.icon_rect(zone_icon(str(z.id)), 2, zl2))
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 0)
	var brand: Label = Kiosk.caps(g, z.name, zl2.lightened(0.45))
	hv.add_child(brand)
	var st: String = Kiosk.standing_text(g)
	hv.add_child(UI.lbl(str(z.sub) + (("  ·  " + st) if st != "" and not g.touch else ""), 8, UI.C_DIM))
	head.add_child(hv)
	card_box.add_child(head)
	card_box.add_child(UI.title_lbl(str(inf.name).to_upper(), 16, Color.WHITE))
	card_box.add_child(UI.wrap_lbl(str(inf.desc), 8, UI.C_DIM, 230.0 if g.touch else 300.0))
	var rows := stat_rows(n.item)
	if not rows.is_empty() and not g.touch:
		var fit := fitted_text(n.item)
		if fit != "":
			card_box.add_child(Kiosk.caps(g, "VS FITTED (%s)" % fit.to_upper(), zl2.lightened(0.35)))
		card_box.add_child(Kiosk.stat_sheet(g, rows))
	if str(inf.lock) != "":
		var lk: Label = UI.lbl(str(inf.lock), 8, UI.C_GOOD if inf.owned else UI.C_BAD)
		lk.add_theme_stylebox_override("normal", Style.chip(UI.C_GOOD if inf.owned else UI.C_BAD))
		card_box.add_child(lk)
		return
	if inf.get("short", false):
		card_box.add_child(Kiosk.action_bar(g, g.fmt(float(inf.price)) + " CR", func(): pass, col, "", true, true))
		card_box.add_child(UI.lbl("Not enough credits", 8, UI.C_BAD))
		return
	var price: String = "Free" if float(inf.price) <= 0.0 else g.fmt(float(inf.price)) + " CR"
	var hm = g.get("home")
	var deliverable: bool = hm != null and hm.deliverable(n.item)
	if deliverable and hm.deliver_on():
		card_box.add_child(use_bar("Deliver to base  ·  %s" % price, col, true))
		card_box.add_child(UI.lbl("Lands in %s" % hm.eta_text(hm.delivery_time(int(g.S.current))), 8, UI.C_DIM))
		card_box.add_child(deliver_bar("Carry it yourself", col))
	else:
		card_box.add_child(use_bar("%s  ·  %s" % [str(inf.verb), price], col, true))
		if deliverable:
			card_box.add_child(deliver_bar("Send to base instead", col))

## The lit bar that does what E does here.
func use_bar(text: String, col: Color, lit: bool) -> Button:
	var b := Kiosk.action_bar(g, text, func(): room.interact(), col, Kiosk.key_for(g, "interact"), lit)
	b.set_meta("use_bar", true)
	return b

## The secondary bar that switches delivery to your base (B).
func deliver_bar(text: String, col: Color) -> Button:
	return Kiosk.action_bar(g, text, func():
		var on: bool = g.home.toggle_deliver()
		g.notify("Deliver to base: " + ("ON (armour, guns, equipment)" if on else "OFF"), Color("#7fd3ff"))
		shown = null, col, Kiosk.key_for(g, "deliver"), false)

## Stat sheet rows against what you have now ([] when there's nothing to
## compare).
func stat_rows(item: Dictionary) -> Array:
	match str(item.kind):
		"equipment":
			var slot := str(item.key)
			return Kiosk.equipment_rows(g, slot, room.items.gear_index(slot))
		"gun":
			return Kiosk.gun_rows(g, str(item.key))
		"hull":
			var i := int(item.key)
			var Sheet = SalesUI.Sheet
			return Kiosk.hull_rows(Sheet.stats(g.db.hull(i)), Sheet.stats(g.db.hull(int(g.S.hull_id))), i == int(g.S.hull_id))
		"upgrade":
			var lvl := int(g.S.upgrades.get(str(item.key), 0))
			return [["Level", "%d" % (lvl + 1), "+1", true]]
	return []

func fitted_text(item: Dictionary) -> String:
	match str(item.kind):
		"equipment":
			return Kiosk.fitted_name(g, str(item.key))
		"gun":
			var p = g.get("personal")
			return str(p.WEAPONS.get(str(p.gun().get("key", "")), {}).get("name", "")) if p != null else ""
		"hull":
			return str(g.db.hull(int(g.S.hull_id)).name)
		"upgrade":
			return "Lv %d" % int(g.S.upgrades.get(str(item.key), 0))
	return ""

## A kit icon for a shop.
func zone_icon(id: String) -> String:
	match id:
		"contracts", "hidden":
			return "jobs"
		"yard", "fleet", "haulers", "outfit", "outfit2", "gear", "systems", "ordnance":
			return "ship"
		"law":
			return "factions"
		"modules", "bots":
			return "industry"
	return "exchange"

func hbox_of(children: Array) -> HBoxContainer:
	var h := HBoxContainer.new()
	for c in children:
		h.add_child(c)
	return h
