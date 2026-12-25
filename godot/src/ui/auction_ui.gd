extends RefCounted
## On the screen at a ship auction (stations/auction_house.gd):
##  * Overlay: the house, what you have, when the next ships come in, and what
##    you can do where you stand.
##  * Lots: the catalogue at a desk. A page per lot (its story, what is special,
##    looking it over, your limit) and one for putting up a ship of your own.
##  * Bidding: the lot under the hammer. It runs careers/auctions.gd step_bid().

const Style := preload("res://src/ui/ui_style.gd")
const Kiosk := preload("res://src/ui/kiosk.gd")
const CharPanels := preload("res://src/stations/char_panels.gd")
const Refit := preload("res://src/core/refit.gd")
const Auctions := preload("res://src/careers/auctions.gd")
const Cast := preload("res://src/onfoot/cast.gd")
const Wristlink := preload("res://src/onfoot/wristlink.gd")

static func who_name(who: String) -> String:
	if who == "you":
		return "You"
	return str(Auctions.RIVALS[who].name) if Auctions.RIVALS.has(who) else ""

## "Kestrel, WarTech Arms", or for a one-off the ship it was made from.
static func made(g, l: Dictionary) -> String:
	var h: Dictionary = g.db.hull(int(l.hull))
	return "%s, built by %s" % [str(h.name), str(h.brand)]

static func story(l: Dictionary) -> String:
	return str(Refit.paint_def(str(l.paint)).get("from", "In its factory colours." if str(l.paint) == "" else "In a colour the paint shops stopped mixing."))

## What has been seen of a lot, a short line each: ["Engines sound",
## "Plating: 19.6K CR to mend"].
static func seen(g, l: Dictionary) -> Array:
	return (l.seen as Array).map(func(p):
		if not l.finds.has(p):
			return Auctions.SOUND[p]
		var v := float(l.finds[p][1])
		return "%s: %s" % [Auctions.PART_NAMES[p], "%s CR to mend" % g.fmt(v) if v > 0.0 else "worth %s CR more" % g.fmt(-v)])

# ---------------------------------------------------------------- overlay

class Overlay extends Control:
	var g
	var room
	var head: PanelContainer
	var sub: Label
	var cash: Label
	var card: PanelContainer
	var what: Label
	var key: Label
	var shown = null

	func _init(game, r):
		g = game
		room = r
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		theme = g.ui.theme_res
		head = PanelContainer.new()
		head.add_theme_stylebox_override("panel", Style.panel(Style.ACCENT, 10.0, Style.NEON))
		head.position = Vector2(16, 14)
		head.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 1)
		head.add_child(v)
		v.add_child(g.ui.title_lbl(str(Auctions.HOUSES[room.house].name).to_upper(), 16, Color.WHITE))
		sub = g.ui.lbl("", 8, g.ui.C_DIM)
		v.add_child(sub)
		cash = g.ui.title_lbl("", 16, g.ui.C_GOLD)
		v.add_child(cash)
		add_child(head)
		card = PanelContainer.new()
		card.add_theme_stylebox_override("panel", Kiosk.frame(Auctions.COL, 10.0))
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		key = Kiosk.key_chip(g, "", Auctions.COL)
		what = g.ui.lbl("", 8, g.ui.C_TEXT)
		card.add_child(g.ui.hbox([key, what]))
		card.visible = false
		add_child(card)

	func refresh():
		visible = room.modal == null
		if not visible:
			return
		cash.text = g.fmt(float(g.S.credits)) + " CR"
		var c: Dictionary = room.sale()
		var left: int = c.lots.filter(func(l): return str(l.to) == "").size()
		sub.text = "%s · new ships in %d min" % ["%d ship%s to go" % [left, "" if left == 1 else "s"] if left > 0 else "All sold", maxi(1, ceili(g.auctions.next_in(room.house) / 60.0))]
		var n = room.near
		card.visible = n != null
		if n == null:
			return
		what.text = "Back to the station" if str(n.kind) == "lift" else "Look over the ships and bid"
		key.text = g.controls.label("interact")
		key.visible = not g.touch
		card.reset_size()
		var p: Vector2 = room.to_screen(n.p, 60.0) - Vector2(card.size.x * 0.5, card.size.y)
		var vs := get_viewport_rect().size
		card.position = p.clamp(Vector2(8, 8), vs - card.size - Vector2(8, 8)).round()

	func _draw():
		var f: Font = g.ui.ui_bold
		var fs: int = g.ui.fs(8)
		var p: Vector2 = room.to_screen(room.OUT, 0.0)
		var text := "▼ TO THE STATION"
		var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(f, p + Vector2(-w * 0.5, 30), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(Style.NEON, 0.75 + 0.25 * sin(room.t * 4.0)))

# ------------------------------------------------------------- the catalogue

class Lots extends CharPanels.Base:
	var page := 0                   # a lot's number, or -1 for your own ships
	var own := -1                   # the ship of yours picked to sell

	func _init(game, r):
		page = int(r.lot.get("n", 0)) if not r.lot.is_empty() else 0
		super(game, r)
		add_to_group(Wristlink.FULL)

	func accent() -> Color:
		return Auctions.COL

	func icon_name() -> String:
		return "fleet" if Style.has_icon("fleet") else "exchange"

	func leave_text() -> String:
		return "Step away"

	func kiosk_tabs() -> Array:
		var out: Array = []
		for i in range(lots().size()):
			out.append([str(i), "LOT %d" % (i + 1)])
		out.append(["-1", "SELL"])
		return out

	func kiosk_tab() -> String:
		return str(page)

	func pick_tab(id: String):
		page = int(id)
		if page >= 0:
			room.show_lot(page)
		rebuild()

	func lots() -> Array:
		return room.sale().get("lots", [])

	func layout():
		super()
		if frame != null and is_inside_tree():
			var vs := get_viewport_rect().size
			room.hold(true, (vs.x - frame.position.x) / vs.x)

	func rebuild():
		clear()
		if page >= lots().size():
			page = 0
		if page < 0:
			_sell()
		else:
			_lot(lots()[page])

	func _lot(l: Dictionary):
		var A = g.auctions
		var UI = g.ui
		var rk: int = Auctions.rank(l)
		heading(Auctions.title(l, g.db).to_upper(), preload("res://src/ui/auction_ui.gd").made(g, l))
		if rk > 0:
			box.add_child(Kiosk.caps(g, "One of a kind" if Refit.paint_def(str(l.paint)).has("model") else str(Auctions.RANKS[rk]) + " colours", Color(str(Auctions.RANK_COL[rk]))))
		box.add_child(para(preload("res://src/ui/auction_ui.gd").story(l), UI.C_TEXT))
		var does := str(Refit.paint_def(str(l.paint)).get("does", ""))
		var built: Array = [UI.lbl("Built in, and yours if you win", 8, UI.C_DIM)]
		if does != "":
			built.append(para("Only on this one: " + does, Style.GOOD))
		for w in l.get("works", []):
			built.append(para(Refit.works_line(str(w)), Style.GOOD))
		if built.size() > 1:
			box.add_child(plate(Style.GOOD, built))
		var h: Dictionary = g.db.hull(int(l.hull))
		box.add_child(para("A new %s costs %s CR. The house thinks this one is worth %s CR.%s" % [str(h.name), g.fmt(float(h.price)), g.fmt(float(l.worth)),
			" You own %d already." % g.ownership.copies(int(l.hull)) if g.S.hull_owned.has(int(l.hull)) else ""], UI.C_DIM))
		if str(l.to) != "":
			var who := str(l.to)
			var line := "Nobody wanted it."
			if who == "you":
				line = "Yours for %s CR." % g.fmt(float(l.price))
			elif who != "none" and who != "back":
				line = "%s has it now, for %s CR. You may see it in a hangar." % [preload("res://src/ui/auction_ui.gd").who_name(who), g.fmt(float(l.price))]
			box.add_child(plate(accent(), [Kiosk.caps(g, "Sold" if who not in ["none", "back"] else "Not sold", accent()), para(line, UI.C_TEXT)]))
			return
		if str(l.seller) != "you":
			var left := int(room.sale().looks)
			box.add_child(Kiosk.caps(g, "Look it over", accent().lightened(0.35)))
			box.add_child(para("Time for %d more look%s this sale. Faults are yours to mend if you win." % [left, "" if left == 1 else "s"] if left > 0 else "No time left to look at anything else before the sale.", UI.C_DIM))
			for part in Auctions.PARTS:
				if l.seen.has(part):
					var bad: bool = l.finds.has(part) and float(l.finds[part][1]) > 0.0
					box.add_child(para("%s: %s" % [Auctions.PART_NAMES[part], A.found(l, part)] if l.finds.has(part) else A.found(l, part), Style.BAD if bad else Style.GOOD))
				else:
					box.add_child(Kiosk.action_bar(g, "Look at the " + str(Auctions.PART_NAMES[part]).to_lower(), func():
						A.look(room.house, page, part)
						rebuild(), accent(), "", false, left <= 0))
			var lim := float(l.limit)
			var step: float = A.step_size(l)
			var less := Kiosk.action_bar(g, "−", func():
				A.nudge_limit(l, -1)
				rebuild(), accent(), "", false, lim <= 0.0)
			var more := Kiosk.action_bar(g, "+", func():
				A.nudge_limit(l, 1)
				rebuild(), accent(), "", false, lim + step > float(g.S.credits))
			for b in [less, more]:
				b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
				b.custom_minimum_size.x = 52
			var tx: Label = UI.lbl("Your limit: " + (g.fmt(lim) + " CR" if lim > 0.0 else "none"), 8, UI.C_TEXT)
			tx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tx.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			row([less, tx, more])
		var poor: bool = A.open_price(l) > float(g.S.credits) and str(l.seller) != "you"
		action("Start the sale" if str(l.seller) == "you" else "Bid from %s CR" % g.fmt(A.open_price(l)), func(): room.begin(page), poor, "You have %s CR" % g.fmt(float(g.S.credits)) if poor else "")

	func _sell():
		var A = g.auctions
		var UI = g.ui
		heading("SELL A SHIP", "The house keeps %d%% of what it makes" % roundi(Auctions.FEE * 100.0))
		var can: Array = A.can_sell()
		if can.is_empty():
			box.add_child(para("You have no ship to spare. The one you fly, your first ship, rentals and ships you earned can't be sold here.", UI.C_DIM))
			return
		if not can.has(own):
			own = int(can[0])
		for i in can:
			var hi := int(i)
			var p := Refit.paint_def(A.goes_with(hi))
			box.add_child(Kiosk.list_row(g, str(g.db.hull(hi).name) + (", " + str(p.name) if not p.is_empty() else ""), "Should make about %s CR" % g.fmt(A.own_worth(hi)), UI.C_GOLD, accent(), hi == own, func():
				own = hi
				rebuild()))
		if g.ownership.copies(own) == 1:
			box.add_child(para("Its upgrades, modifications and colours go with it.", UI.C_DIM))
		action("Put up the %s" % str(g.db.hull(own).name), func():
			var n: int = A.put_up(room.house, own)
			if n >= 0:
				page = n
				room.show_lot(n)
				room.begin(n))

# ---------------------------------------------------------------- the bidding

## Laid out on a page 780 high and as wide as the screen's shape makes it.
class Bidding extends Control:
	signal closed
	var g
	var room
	var k := 1.0                    # screen pixels to one of the page's
	var w := 1688.0                 # the page's width
	var built := Vector2.ZERO
	var L := {}                     # labels by name
	var B := {}                     # buttons by name
	var seats: Array = []           # per rival: {panel, pic, state, tell}
	var said := ""                  # how it ended
	var limit_back: Panel

	func _init(game, r):
		g = game
		room = r
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		theme = Kiosk.skin(g, Auctions.COL)
		add_to_group("pad_surface")
		add_to_group(Wristlink.FULL)

	func _ready():
		room.hold(true)
		build()

	func txt(name: String, t: String, r: Rect2, px: float, c: Color, al := HORIZONTAL_ALIGNMENT_LEFT, bold := false, wrap := false) -> Label:
		var l := Label.new()
		l.text = t
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.add_theme_font_override("font", g.ui.ui_bold if bold else g.ui.ui_font)
		l.add_theme_font_size_override("font_size", maxi(8, roundi(px * k)))
		l.add_theme_color_override("font_color", c)
		l.add_theme_constant_override("line_spacing", roundi(-4.0 * k))
		l.horizontal_alignment = al
		if wrap:
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		else:
			l.clip_text = true
			l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		add_child(l)
		l.position = r.position * k
		l.size = r.size * k
		if name != "":
			L[name] = l
		return l

	## A line of the lot's card, under the one before it.
	func line(v: VBoxContainer, name: String, t: String, px: float, c: Color, bold := false):
		var l := txt(name, t, Rect2(0, 0, 372, 0), px, c, HORIZONTAL_ALIGNMENT_LEFT, bold, true)
		l.custom_minimum_size.x = 372.0 * k
		l.reparent(v)

	func gap(v: VBoxContainer):
		var c := Control.new()
		c.custom_minimum_size.y = 8.0 * k
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(c)

	func plate(r: Rect2, sb: StyleBox) -> Panel:
		var p := Panel.new()
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_theme_stylebox_override("panel", sb)
		add_child(p)
		p.position = r.position * k
		p.size = r.size * k
		return p

	func key(name: String, r: Rect2, cb: Callable, lit := false) -> Button:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(cb)
		for st in ["normal", "hover", "pressed", "disabled", "focus"]:
			b.add_theme_stylebox_override(st, Style.button("pressed" if (lit and st != "disabled") or st == "pressed" else "hover" if st == "hover" else "disabled" if st == "disabled" else "normal"))
		add_child(b)
		b.position = r.position * k
		b.size = r.size * k
		b.set_meta("lit", lit)
		B[name] = b
		return b

	## A big button: what it does over a line on what that means.
	func big(name: String, r: Rect2, cb: Callable, lit := false):
		key(name, r, cb, lit)
		var c: Color = Style.INK if lit else Style.WHITE
		txt(name, "", Rect2(r.position + Vector2(8, 10), Vector2(r.size.x - 16, 50)), 38, c, HORIZONTAL_ALIGNMENT_CENTER, true)
		txt(name + "_sub", "", Rect2(r.position + Vector2(8, 58), Vector2(r.size.x - 16, 30)), 22, Color(c, 0.75), HORIZONTAL_ALIGNMENT_CENTER)

	func build():
		for c in get_children():
			remove_child(c)
			c.queue_free()
		L.clear()
		B.clear()
		seats.clear()
		var vs := get_viewport_rect().size
		built = vs
		k = vs.y / 780.0 * (1.0 if g.touch else 0.86)
		w = vs.x / k
		var hh := vs.y / k
		var A = g.auctions
		var l: Dictionary = A.bid.lot
		var me := preload("res://src/ui/auction_ui.gd")
		# the lot
		var back := plate(Rect2(36, 28, 420, 500), Style.panel())
		var d := Refit.paint_def(str(l.paint))
		var v := VBoxContainer.new()
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_theme_constant_override("separation", roundi(2.0 * k))
		add_child(v)
		v.position = Vector2(60, 42) * k
		v.custom_minimum_size.x = 372.0 * k
		v.size = Vector2(372.0 * k, 0)
		v.resized.connect(func(): back.size.y = v.size.y + 32.0 * k)
		line(v, "", "LOT %d OF %d" % [int(A.bid.n) + 1, room.sale().lots.size()], 22, Style.CYAN)
		var nm := Auctions.title(l, g.db)
		var big_px := 42.0
		while big_px > 26.0 and g.ui.ui_bold.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(big_px * k)).x > 368.0 * k:
			big_px -= 1.0
		line(v, "", nm, big_px, Style.WHITE, true)
		line(v, "", me.made(g, l), 23, Style.DIM)
		line(v, "", "One of a kind" if d.has("model") else str(["Colours no longer mixed", "Rare colours", "Epic colours", "Legendary colours"][Auctions.rank(l)]), 23, Color(str(Auctions.RANK_COL[Auctions.rank(l)])), true)
		gap(v)
		if d.has("does") or not l.get("works", []).is_empty():
			line(v, "", "BUILT IN", 20, Style.CYAN)
			if d.has("does"):
				line(v, "", str(d.does), 21, Style.GOOD)
			for q in l.get("works", []):
				line(v, "", Refit.works_line(str(q)), 21, Style.GOOD)
			gap(v)
		line(v, "seen_head", "", 20, Style.CYAN)
		line(v, "seen", "", 21, Style.TEXT)
		gap(v)
		line(v, "", "A new %s costs %s CR" % [str(g.db.hull(int(l.hull)).name), g.fmt(float(g.db.hull(int(l.hull)).price))], 21, Style.DIM)
		# the price, between the lot and what you have
		var x0 := 480.0
		var x1 := w - 468.0
		var pw := clampf(x1 - x0, 300.0, 568.0)
		var px := (x0 + x1 - pw) * 0.5
		plate(Rect2(px, 28, pw, 126), Style.panel())
		txt("call", "", Rect2(px, 34, pw, 30), 24, Style.WARN, HORIZONTAL_ALIGNMENT_CENTER, true)
		txt("price", "", Rect2(px, 54, pw, 72), 60 if pw > 400.0 else 50, Style.GOLD, HORIZONTAL_ALIGNMENT_CENTER, true)
		txt("lead", "", Rect2(px, 118, pw, 30), 22, Style.CYAN, HORIZONTAL_ALIGNMENT_CENTER)
		# the rivals, along the bottom
		var right := w - 444.0
		var cw := clampf((right - 36.0 - 24.0 - 24.0) / 3.0, 210.0, 372.0)
		var face := Vector2(112, 138) if cw > 330.0 else Vector2(78, 96)
		for i in range(A.bid.seats.size()):
			var s: Dictionary = A.bid.seats[i]
			var r := Rect2(36 + i * (cw + 12.0), hh - 206.0, cw, 178)
			var pl := plate(r, Style.panel(Style.ACCENT, 8.0, Style.NEON))
			var pic := TextureRect.new()
			pic.texture = Cast.portrait(str(s.who))
			pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			pic.clip_contents = true
			pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(pic)
			pic.position = (r.position + Vector2(14, 18)) * k
			pic.size = face * k
			var tx := r.position.x + face.x + 28.0
			var tw := r.end.x - tx - 12.0
			var called := txt("", me.who_name(str(s.who)), Rect2(tx, r.position.y + 14, tw, 34), 27 if cw > 330.0 else 24, Style.WHITE, HORIZONTAL_ALIGNMENT_LEFT, true)
			seats.append({"plate": pl, "pic": pic, "name": called, "state": txt("", "", Rect2(tx, r.position.y + 46, tw, 30), 23 if cw > 330.0 else 21, Style.TEXT),
				"tell": txt("", "", Rect2(tx, r.position.y + 78, tw, 96), 21 if cw > 330.0 else 20, Style.DIM, HORIZONTAL_ALIGNMENT_LEFT, false, true), "lead": false})
		# what you can do
		right = w - 444.0
		plate(Rect2(right, 28, 408, 84), Style.panel())
		txt("", "You have", Rect2(right + 24, 50, 160, 40), 24, Style.DIM)
		txt("cash", "", Rect2(right + 130, 40, 256, 50), 36, Style.GOLD, HORIZONTAL_ALIGNMENT_RIGHT, true)
		var y := hh - 460.0
		big("bid", Rect2(right, y, 408, 104), _bid, true)
		big("jump", Rect2(right, y + 118, 408, 104), _jump)
		limit_back = plate(Rect2(right, y + 234, 408, 74), Style.panel())
		txt("limit", "", Rect2(right + 74, y + 240, 260, 34), 24, Style.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
		txt("limit_sub", "", Rect2(right + 74, y + 270, 260, 28), 19, Style.DIM, HORIZONTAL_ALIGNMENT_CENTER)
		for q in [["less", "−", 8.0, -1], ["more", "+", 338.0, 1]]:
			var by: int = q[3]
			var b := key(q[0], Rect2(right + q[2], y + 240, 62, 62), func(): g.auctions.nudge_limit(g.auctions.bid.lot, by))
			b.text = q[1]
			b.add_theme_font_size_override("font_size", roundi(34 * k))
		big("go", Rect2(right, y + 320, 408, 104), _go)
		sync()

	func _bid():
		if g.auctions.bid.over:
			_next()
		elif g.auctions.bid_up():
			room.react("bid")

	func _jump():
		if not g.auctions.bid.over and g.auctions.bid_up(Auctions.JUMP):
			room.react("bid")

	func _go():
		if g.auctions.bid.over:
			_done()
		elif not g.auctions.you_in():
			_ended(g.auctions.skip())
		elif str(g.auctions.bid.lead) != "you":
			g.auctions.let_go()

	func _done():
		g.auctions.finish()
		closed.emit()
		queue_free()

	## The next ship still to go, or -1.
	func next_lot() -> int:
		var l: Array = room.sale().lots
		for i in range(l.size()):
			if str(l[i].to) == "":
				return i
		return -1

	func _next():
		var n := next_lot()
		_done()
		if n >= 0:
			room.show_lot(n)
			room.open_modal(Lots.new(g, room))

	func _ended(what: String):
		if what not in ["sold", "unsold"]:
			return
		room.react(what)
		var l: Dictionary = g.auctions.bid.lot
		var who := str(l.to)
		if str(l.seller) == "you":
			said = "It made %s CR after the house's share." % g.fmt(roundf(float(l.price) * (1.0 - Auctions.FEE))) if what == "sold" else "Nobody bid. You keep it."
		elif who == "you":
			var m := float(l.get("mend", 0.0))
			said = "It's yours, and waiting in your hangar." + (" Mending it cost %s CR." % g.fmt(m) if m > 0.0 else " What you found in it was worth %s CR." % g.fmt(-m) if m < 0.0 else "")
			g.audio.play("achievement", Vector2.ZERO, -4.0)
		elif what == "sold":
			said = "%s takes it. You may see it in a hangar." % preload("res://src/ui/auction_ui.gd").who_name(who)
		else:
			said = "Nobody wanted it."

	func _process(dt: float):
		if g.auctions.bid.is_empty() or is_queued_for_deletion():
			return
		if get_viewport_rect().size != built:
			build()
		var what: String = g.auctions.step_bid(dt)
		if what in ["sold", "unsold"]:
			_ended(what)
		elif what != "":
			room.react(what)
		sync()

	func sync():
		var A = g.auctions
		var b: Dictionary = A.bid
		var l: Dictionary = b.lot
		var me := preload("res://src/ui/auction_ui.gd")
		var over: bool = b.over
		var lead := str(b.lead)
		L.call.text = ("SOLD" if lead != "" else "NOT SOLD") if over else ["BIDS PLEASE" if lead == "" else "", "GOING ONCE", "GOING TWICE", ""][int(b.going)]
		L.price.text = g.fmt(float(b.price)) + " CR"
		L.lead.text = "" if lead == "" else ("to " if over else "with ") + ("you" if lead == "you" else me.who_name(lead))
		L.lead.add_theme_color_override("font_color", Style.GOOD if lead == "you" else Style.CYAN)
		L.cash.text = g.fmt(float(g.S.credits)) + " CR"
		if over:
			L.seen_head.text = "SOLD" if lead != "" else "NOT SOLD"
			L.seen.text = said
		elif str(l.seller) == "you":
			L.seen_head.text = "YOUR SHIP"
			L.seen.text = "Watch what they make of it."
		else:
			var s: Array = me.seen(g, l)
			L.seen_head.text = "YOU LOOKED IT OVER" if not s.is_empty() else "NOT LOOKED OVER"
			L.seen.text = "\n".join(s) if not s.is_empty() else "You don't know what is wrong with it."
		for i in range(seats.size()):
			var s: Dictionary = b.seats[i]
			var c: Dictionary = seats[i]
			var on: bool = lead == str(s.who)
			c.state.text = A.state_of(s)
			c.state.add_theme_color_override("font_color", Style.GOLD if on else Style.DIM if s.out else Style.TEXT)
			c.tell.text = A.tell(s)
			c.name.add_theme_color_override("font_color", Style.DIM if s.out else Style.WHITE)
			c.pic.modulate = Color(0.45, 0.5, 0.55) if s.out else Color.WHITE
			if on != bool(c.lead):
				c.lead = on
				c.plate.add_theme_stylebox_override("panel", Style.panel(Style.ACCENT, 8.0, Style.GOLD if on else Style.NEON))
		var yours: bool = A.you_in()
		if over:
			var n := next_lot()
			_label("bid", "NEXT LOT" if n >= 0 else "THAT WAS THE LAST", "Look at lot %d" % (n + 1) if n >= 0 else "New ships in %d min" % maxi(1, ceili(A.next_in(room.house) / 60.0)), n < 0)
			_label("go", "DONE", "Back to the room", false)
		else:
			var why: String = A.bid_lock()
			_label("bid", "BID " + g.fmt(A.ask()), why if why != "" else "One step up" if lead != "" else "The opening price", why != "")
			var why2: String = A.bid_lock(Auctions.JUMP)
			_label("jump", "JUMP TO " + g.fmt(A.ask(Auctions.JUMP)), why2 if why2 != "" else "May scare off the careful ones", why2 != "")
			if yours:
				_label("go", "LET IT GO", "Sit this lot out" if lead != "you" else "Not while you have the bid", lead == "you")
			else:
				_label("go", "SKIP", "See who gets it", false)
		for q in ["jump", "less", "more"]:
			B[q].visible = not over
			if L.has(q):
				L[q].visible = not over
				L[q + "_sub"].visible = not over
		limit_back.visible = not over
		var lim := float(l.limit)
		L.limit.text = "" if over else "Your limit: " + g.fmt(lim) if lim > 0.0 else "No limit set"
		L.limit_sub.text = "" if over else "You can't bid past it" if lim > 0.0 else "Set one to stay sensible"
		B.less.disabled = lim <= 0.0 or not yours
		B.more.disabled = not yours

	func _label(name: String, a: String, b: String, off: bool):
		L[name].text = a
		L[name + "_sub"].text = b
		if B[name].disabled != off:
			B[name].disabled = off
		var c: Color = Style.DIM if off else Style.INK if bool(B[name].get_meta("lit")) else Style.WHITE
		L[name].add_theme_color_override("font_color", c)
		L[name + "_sub"].add_theme_color_override("font_color", Color(c, 0.8))

	func _unhandled_input(e: InputEvent):
		if is_queued_for_deletion() or g.auctions.bid.is_empty():
			return
		if e.is_action_pressed("ui_cancel") or g.controls.hit(e, "menu"):
			if g.auctions.bid.over or g.auctions.you_in():
				_go()
		elif g.controls.hit(e, "interact") or (e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_ENTER, KEY_KP_ENTER]):
			if not B.bid.disabled:
				_bid()
		else:
			return
		get_viewport().set_input_as_handled()
