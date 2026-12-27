extends RefCounted
## Panels opened from the high street (v0.23):
##  * How you look (barber, clothes and armour shops, wardrobe mirrors) has
##    its own full screen: stations/creator.gd.
##  * Missions: on-foot contracts. The Contract Hub has the legal work
##    (clearing bandits, rescues, bounties); the Back Room has the illegal,
##    high-paying jobs from hidden sources (raids on guarded facilities that
##    put a crimestat on you).
## Both sit on the right of the screen so you can see your character in the
## room while you change, and close with Esc or the close button.
##
## v0.28 (#98): Base is the kiosk frame every on-foot counter shares
## (src/ui/kiosk.gd): a brand-tinted kit plate on the right, a header with the
## brand icon, name and standing, tabs browsed with Q / E (pad LB / RB), the
## list, big action bars (action(): Enter presses the lit one) and a footer
## with "[Esc] leave counter". On touch it fills the right 60% with
## finger-sized bars.

const Style := preload("res://src/ui/ui_style.gd")
const Kiosk := preload("res://src/ui/kiosk.gd")
const Stage3D := preload("res://src/ui/stage3d.gd")

class Base extends Control:
	signal closed
	var g
	var room
	var box: VBoxContainer          # the panel's content (scrolls)
	var panel: PanelContainer       # holds the scroll (child 0); kept for older callers
	var frame: PanelContainer       # v0.28: the kiosk plate (Kiosk.frame, brand tint)
	var scroll: ScrollContainer
	var head_icon: TextureRect
	var head_title: Label
	var head_sub: Label
	var head_stand: Label
	var tab_row: HBoxContainer
	var actions: VBoxContainer      # big action bars under the list (action())
	var footer: HBoxContainer
	var row_stage                   # list_stage(): 3D models over the list's rows (stage3d.gd)
	var want_w := 0.0               # width a subclass asked for (panel min size)
	var foot_dev := ""

	func leave_text() -> String:
		return "Leave counter"

	func _init(game, r):
		g = game
		room = r
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		theme = Kiosk.skin(g, accent())
		add_to_group("pad_surface")    # a pad drives its buttons (controls.gd)
		var tint := accent()
		frame = PanelContainer.new()
		frame.add_theme_stylebox_override("panel", Kiosk.frame(tint))
		add_child(frame)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 6)
		frame.add_child(v)
		# header: brand icon, name, what this counter is, your standing
		var head := HBoxContainer.new()
		head.add_theme_constant_override("separation", 10)
		head_icon = Style.icon_rect(icon_name(), 3, tint)
		head_icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		head.add_child(head_icon)
		var hv := VBoxContainer.new()
		hv.add_theme_constant_override("separation", 0)
		hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head_title = Kiosk.caps(g, "", tint.lightened(0.35), 16)
		head_sub = g.ui.lbl("", 8, g.ui.C_DIM)
		head_stand = g.ui.lbl("", 8, g.ui.C_DIM)
		for l in [head_title, head_sub, head_stand]:
			l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			l.clip_text = true
			hv.add_child(l)
		head.add_child(hv)
		v.add_child(head)
		var rule := Panel.new()
		rule.custom_minimum_size = Vector2(0, 2)
		var rs := StyleBoxFlat.new()
		rs.bg_color = Color(tint.r, tint.g, tint.b, 0.35)
		rule.add_theme_stylebox_override("panel", rs)
		v.add_child(rule)
		tab_row = HBoxContainer.new()
		tab_row.visible = false
		v.add_child(tab_row)
		# the list scrolls inside a bare holder (older code reads panel.get_child(0))
		panel = PanelContainer.new()
		panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
		v.add_child(panel)
		scroll = ScrollContainer.new()
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		panel.add_child(scroll)
		box = VBoxContainer.new()
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_theme_constant_override("separation", 4)
		scroll.add_child(box)
		actions = VBoxContainer.new()
		actions.add_theme_constant_override("separation", 6)
		v.add_child(actions)
		footer = HBoxContainer.new()
		footer.add_theme_constant_override("separation", 6)
		v.add_child(footer)
		rebuild()

	func _ready():
		# a subclass's size request becomes the kiosk's preferred width
		want_w = maxf(panel.custom_minimum_size.x, scroll.custom_minimum_size.x)
		panel.custom_minimum_size = Vector2.ZERO
		scroll.custom_minimum_size = Vector2.ZERO
		layout()

	func accent() -> Color:
		return Style.NEON

	## The 12 px kit icon in the header (ui_style.gd ICONS).
	func icon_name() -> String:
		return "exchange"

	## Your standing line for counters that sell ("" hides it).
	func standing() -> String:
		return ""

	## Tabs browsed with Q / E (pad LB / RB): [[id, label], ...].
	func kiosk_tabs() -> Array:
		return []

	func kiosk_tab() -> String:
		return ""

	func pick_tab(_id: String):
		pass

	func _process(_dt: float):
		layout()

	## Right-hand kiosk: a share of the screen (60% on touch), full height
	## between the place chip and the bottom edge.
	func layout():
		if frame == null or not is_inside_tree():
			return
		var vs := get_viewport_rect().size
		var w := panel_w(vs)
		var top: float
		var bottom: float
		if g.touch:
			top = 8.0
			bottom = 8.0
		else:
			top = 64.0
			bottom = 48.0    # clear of the on-foot Wristlink chip
		frame.size = Vector2(w, maxf(200.0, vs.y - top - bottom))
		frame.position = Vector2(vs.x - w - 10.0, top)
		if foot_dev != dev_key():
			build_footer()

	func panel_w(vs: Vector2) -> float:
		var w: float = vs.x * Kiosk.TOUCH_SHARE if g.touch else \
			clampf(maxf(vs.x * Kiosk.DESK_SHARE, want_w + 30.0), Kiosk.DESK_MIN, maxf(Kiosk.DESK_MIN, maxf(Kiosk.DESK_MAX, minf(want_w + 30.0, vs.x * 0.72))))
		return minf(w, vs.x - 16.0)

	func dev_key() -> String:
		return ("touch" if g.touch else g.controls.shown_device()) + str(kiosk_tabs().size() > 1)

	func _unhandled_input(e: InputEvent):
		if is_queued_for_deletion():
			return
		if e.is_action_pressed("ui_cancel") or g.controls.hit(e, "menu"):
			close()
			get_viewport().set_input_as_handled()
			return
		var tabs := kiosk_tabs()
		if tabs.size() > 1:
			var step := browse_step(e)
			if step != 0:
				var ids: Array = tabs.map(func(t): return str(t[0]))
				var i := ids.find(kiosk_tab())
				pick_tab(str(ids[posmod(i + step, ids.size())]))
				g.audio.play("tick", Vector2.ZERO)
				get_viewport().set_input_as_handled()
				return
		if e is InputEventKey and e.pressed and not e.echo and (e.keycode == KEY_ENTER or e.keycode == KEY_KP_ENTER):
			var b := primary()
			if b != null:
				b.pressed.emit()
				get_viewport().set_input_as_handled()

	## -1 / +1 when the event browses tabs: Q / E (or tab_prev / tab_next
	## once bound), pad LB / RB.
	func browse_step(e: InputEvent) -> int:
		if InputMap.has_action("tab_prev") and e.is_action_pressed("tab_prev"):
			return -1
		if InputMap.has_action("tab_next") and e.is_action_pressed("tab_next"):
			return 1
		if e is InputEventKey and e.pressed and not e.echo:
			if e.physical_keycode == KEY_Q or e.keycode == KEY_Q:
				return -1
			if e.physical_keycode == KEY_E or e.keycode == KEY_E:
				return 1
		if e is InputEventJoypadButton and e.pressed:
			if e.button_index == JOY_BUTTON_LEFT_SHOULDER:
				return -1
			if e.button_index == JOY_BUTTON_RIGHT_SHOULDER:
				return 1
		return 0

	## The first lit, enabled action bar (Enter presses it).
	func primary() -> Button:
		for c in actions.get_children():
			if c is Button and not (c as Button).disabled and bool(c.get_meta("lit", false)) and not c.is_queued_for_deletion():
				return c
		return null

	func close():
		closed.emit()
		queue_free()

	func clear():
		for c in box.get_children():
			box.remove_child(c)
			c.queue_free()
		for c in actions.get_children():
			actions.remove_child(c)
			c.queue_free()
		build_tabs()

	## The stage over the list, for counters with models on their rows: begin()
	## it before the rows, show each thing on it, finish() it after.
	func list_stage():
		if row_stage == null:
			row_stage = Stage3D.new(g)
			scroll.remove_child(box)
			var both := Stage3D.under(row_stage, box, true)
			both.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			scroll.add_child(both)
		return row_stage

	func build_tabs():
		for c in tab_row.get_children():
			tab_row.remove_child(c)
			c.queue_free()
		var tabs := kiosk_tabs()
		tab_row.visible = tabs.size() > 1
		if tab_row.visible:
			tab_row.add_child(Kiosk.tab_strip(g, tabs, kiosk_tab(), accent(), func(id): pick_tab(id)))

	## Footer: how to leave and browse, with live key chips (or a LEAVE bar
	## on touch).
	func build_footer():
		foot_dev = dev_key()
		for c in footer.get_children():
			footer.remove_child(c)
			c.queue_free()
		var tint := accent()
		if g.touch:
			footer.add_child(Kiosk.action_bar(g, leave_text(), close, tint, "", false))
			return
		var pad: bool = g.controls.shown_device() == "pad"
		var leave: Button = g.ui.btn(leave_text(), close, false, "", 8)
		leave.flat = true
		leave.add_theme_color_override("font_color", g.ui.C_DIM)
		footer.add_child(Kiosk.key_chip(g, "B" if pad else "Esc", Style.WHITE))
		footer.add_child(leave)
		if kiosk_tabs().size() > 1:
			footer.add_child(Kiosk.key_chip(g, "LB" if pad else "Q", Style.WHITE))
			footer.add_child(Kiosk.key_chip(g, "RB" if pad else "E", Style.WHITE))
			footer.add_child(g.ui.lbl("Browse", 8, g.ui.C_DIM))

	func heading(text: String, sub: String):
		head_title.text = text
		head_sub.text = sub
		var st := standing()
		head_stand.text = st
		head_stand.visible = st != ""

	func row(children: Array) -> HBoxContainer:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 6)
		for c in children:
			h.add_child(c)
		box.add_child(h)
		return h

	## A titled row of buttons, one of them chosen. names: {key: words};
	## colours: {key: "#hex"} for a swatch on each.
	func choice_row(title: String, names: Dictionary, chosen: String, colours: Dictionary, cb: Callable):
		box.add_child(Kiosk.caps(g, title, accent().lightened(0.35)))
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 6)
		flow.add_theme_constant_override("v_separation", 6)
		for key in names:
			var on := chosen == str(key)
			var b: Button = g.ui.btn(str(names[key]), func(): cb.call(key))
			b.add_theme_stylebox_override("normal", Kiosk.bar("sel" if on else "off", accent()))
			if on:
				b.add_theme_color_override("font_color", Color.WHITE)
			if colours.has(key):
				b.icon = swatch(Color(str(colours[key])))
			if g.touch:
				b.custom_minimum_size.y = 44
			flow.add_child(b)
		box.add_child(flow)

	static func swatch(c: Color) -> Texture2D:
		var img := Image.create(14, 14, false, Image.FORMAT_RGBA8)
		img.fill(c.lightened(0.35))
		img.fill_rect(Rect2i(1, 1, 12, 12), c)
		return ImageTexture.create_from_image(img)

	## A big action bar under the list. The first lit one carries the accept
	## key (Enter); lit false is the outlined secondary bar.
	func action(text: String, cb: Callable, disabled := false, tip := "", lit := true) -> Button:
		var first: bool = lit and not disabled and primary() == null
		var b := Kiosk.action_bar(g, text, cb, accent(), Kiosk.key_for(g, "accept") if first else "", lit, disabled, tip)
		b.set_meta("lit", lit)
		actions.add_child(b)
		if tip != "" and disabled:
			var l: Label = g.ui.wrap_lbl(tip, 8, g.ui.C_BAD, 300)
			actions.add_child(l)
		return b

	## Two bars side by side (a lit one and a secondary).
	func action_pair(a: Button, b: Button):
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 6)
		for x in [a, b]:
			if x.get_parent() != null:
				x.get_parent().remove_child(x)
			h.add_child(x)
		actions.add_child(h)

	## A stat sheet with deltas (Kiosk.stat_sheet rows).
	func stats(rows: Array, title := ""):
		if title != "":
			box.add_child(Kiosk.caps(g, title, accent().lightened(0.35)))
		box.add_child(Kiosk.stat_sheet(g, rows))

	## A wrapped line that fills the kiosk's width (narrow on touch).
	func para(text: String, col: Color) -> Label:
		var l: Label = g.ui.wrap_lbl(text, 8, col, 120.0)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		return l

	## A tinted plate (the shop card's frame) holding a few controls.
	func plate(col: Color, kids: Array) -> PanelContainer:
		var pc := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(col.r, col.g, col.b, 0.12)
		sb.border_color = Color(col.r, col.g, col.b, 0.7)
		sb.border_width_left = 3
		sb.set_content_margin_all(8)
		sb.content_margin_left = 12
		pc.add_theme_stylebox_override("panel", sb)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 2)
		for k in kids:
			v.add_child(k)
		pc.add_child(v)
		return pc

	func rebuild():
		pass

## On-foot contracts: legal (Contract Hub) or illegal (Back Room).
class Missions extends Base:
	func icon_name() -> String:
		return "jobs"

	func standing() -> String:
		return Kiosk.standing_text(g)

	var key := "legal"

	func _init(game, r, k := "legal"):
		key = k
		super(game, r)

	func accent() -> Color:
		return Color("#8a4ad0") if key == "illegal" else Color("#3a8fd8")

	func rebuild():
		clear()
		var gr = g.get("ground")
		if key == "illegal":
			heading("BLACK MARKET CONTRACTS", "Big pay, and a crimestat if you're seen.")
		else:
			heading("CONTRACT HUB", "Legal on-foot work: bandits, rescues, bounties.")
		if gr == null:
			box.add_child(g.ui.lbl("No contracts today.", 8, g.ui.C_DIM))
			box.add_child(g.ui.btn("Close", close))
			return
		var act: Dictionary = gr.active()
		if not act.is_empty():
			box.add_child(g.ui.lbl("ACTIVE CONTRACT", 8, accent().lightened(0.4)))
			box.add_child(g.ui.title_lbl(str(act.name).to_upper(), 16, Color.WHITE))
			box.add_child(g.ui.wrap_lbl(gr.where_text(act), 8, g.ui.C_TEXT, 300))
			box.add_child(g.ui.btn("Abandon contract", func():
				gr.abandon()
				rebuild()))
			box.add_child(HSeparator.new())
		for m in gr.offers(key):
			var mm: Dictionary = m
			box.add_child(g.ui.title_lbl(str(mm.name).to_upper(), 16, Color("#ffcf4a") if bool(mm.illegal) else Color.WHITE))
			box.add_child(g.ui.wrap_lbl(str(mm.desc), 8, g.ui.C_DIM, 300))
			box.add_child(g.ui.lbl("₢%s · %s · threat %s" % [g.fmt(float(mm.reward)), gr.place_name(mm), "■".repeat(int(mm.tier))], 8, g.ui.C_GOLD))
			box.add_child(g.ui.btn("Accept", func():
				if gr.accept(str(mm.id)):
					g.notify("Contract accepted: " + str(mm.name), Color("#8fe07a"))
				rebuild(), not act.is_empty()))
			box.add_child(HSeparator.new())
		box.add_child(g.ui.btn("Close", close))

## Security office on the concourse (v0.26): pay fines and settle warrants
## below prison level, turn yourself in, and see where you stand with every
## faction (law.gd, reputation.gd).
##
## v0.91.2: reads like the station shops (city_shop.gd, shop_card.gd). Two
## tabs browsed with Q / E: RECORD is your sheet (law_kit.gd: booking photo,
## status, a badge per wanted level, what is at stake), then one picture-style
## row per system you owe in; the picked row gets a bill (stat sheet and the
## shop's price strip) and the pay bar. STANDING lists every faction with its
## rank, a progress bar to the next rank and this station's discount.
class LawDesk extends Base:
	const Card := preload("res://src/stations/shop_card.gd")
	const Law := preload("res://src/ui/law_kit.gd")
	var built_w := Kiosk.DESK_MIN
	var tab := "record"
	var sel := 0

	func icon_name() -> String:
		return "badge"

	## The cards are cut to the panel's width, so they are built again when
	## it changes.
	func layout():
		if frame != null and is_inside_tree():
			var w := panel_w(get_viewport_rect().size)
			if absf(w - built_w) > 1.0:
				built_w = w
				rebuild()
		super.layout()

	func standing() -> String:
		return Kiosk.standing_text(g)

	func accent() -> Color:
		return Color("#3a8fd8")

	func kiosk_tabs() -> Array:
		return [["record", "RECORD"], ["standing", "STANDING"]]

	func kiosk_tab() -> String:
		return tab

	func pick_tab(id: String):
		tab = id
		rebuild()

	func rebuild():
		clear()
		var lw = g.law
		var si: int = lw.here()
		heading("SECURITY OFFICE", "%s · %s space" % [str(g.universe.station_name(si)), str(g.universe.security_name(si))])
		if tab == "standing":
			_standing()
		else:
			_record()

	func _record():
		var lw = g.law
		if not lw.desk_here():
			box.add_child(plate(g.ui.C_DIM, [Kiosk.caps(g, "DESK UNMANNED", Style.WHITE, 16),
				para("Lawless ports keep no records and take no fines: pay them at a lawful station.", g.ui.C_DIM)]))
			return
		var owed: Array = lw.owed_systems()
		var wanted: int = lw.max_wanted()
		var arrest: bool = wanted >= lw.PRISON_LEVEL
		box.add_child(Law.sheet(g, maxf(140.0, built_w - 44.0)))
		if not owed.is_empty():
			box.add_child(Kiosk.caps(g, "ON FILE", accent().lightened(0.35)))
			sel = clampi(sel, 0, owed.size() - 1)
			for i in range(owed.size()):
				var idx := i
				box.add_child(record_row(int(owed[i]), i == sel, func():
					sel = idx
					rebuild()))
			_bill(int(owed[sel]), owed.size() > 1)
		if arrest:
			action("Turn yourself in", func():
				if lw.surrender():
					close(), lw.surrender_lock() != "", lw.surrender_lock(), owed.is_empty())

	## One system's record as a shop row: name over what's on file, the
	## amount in gold on the right.
	func record_row(si: int, selected: bool, cb: Callable) -> Button:
		var lw = g.law
		var tint := accent()
		var b: Button = g.ui.btn("", cb, false, "", 8)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = Kiosk.TOUCH_ROW_H + 14.0 if g.touch else 48.0
		b.add_theme_stylebox_override("normal", Kiosk.bar("sel" if selected else "line", tint))
		b.add_theme_stylebox_override("hover", Kiosk.bar("sel", tint))
		b.add_theme_stylebox_override("pressed", Kiosk.bar("sel", tint))
		var h := HBoxContainer.new()
		h.set_anchors_preset(Control.PRESET_FULL_RECT)
		h.offset_left = 8
		h.offset_right = -10
		h.add_theme_constant_override("separation", 8)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var lvl: int = lw.wanted(si)
		var ic := Style.icon_rect("coin" if lvl <= 0 else "law", 2, Law.col(lvl, true))
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(ic)
		var nv := VBoxContainer.new()
		nv.add_theme_constant_override("separation", 0)
		nv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nv.alignment = BoxContainer.ALIGNMENT_CENTER
		var nm: Label = g.ui.lbl(str(g.galaxy.sys(si).name) + ("  (here)" if si == lw.here() else ""), 8, Style.WHITE)
		nm.add_theme_font_override("font", g.ui.ui_bold)
		nv.add_child(nm)
		var parts: Array = []
		for e in Law.charges(g, si, 2):
			parts.append(str(lw.CRIME_NAMES.get(str(e.kind), "")))
		if parts.is_empty():
			parts.append("Fines" if lw.fines(si) > 0.0 else "Warrant")
		var pt: Label = g.ui.lbl(", ".join(parts), 8, g.ui.C_DIM)
		pt.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		pt.clip_text = true
		nv.add_child(pt)
		h.add_child(nv)
		if lvl > 0:
			var bd := Law.badges(lvl, 1)
			bd.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			h.add_child(bd)
		var pl: Label = g.ui.lbl("₢" + g.fmt(lw.record_cost(si)), 8, Style.GOLD)
		pl.add_theme_font_override("font", g.ui.ui_bold)
		pl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(pl)
		for c in h.get_children() + nv.get_children():
			c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		nv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(h)
		return b

	## The bill for the picked system, the price strip and the pay bars.
	func _bill(si: int, many: bool):
		var lw = g.law
		var rows: Array = []
		if lw.fines(si) > 0.0:
			rows.append(["Fines", "₢" + g.fmt(lw.fines(si)), ""])
		var w: int = lw.wanted(si)
		if w > 0 and w < lw.PRISON_LEVEL:
			rows.append(["Warrant level %d settled" % w, "₢" + g.fmt(lw.settle_fee() * w), ""])
		var cost: float = lw.record_cost(si)
		actions.add_child(Kiosk.caps(g, "BILL · " + str(g.galaxy.sys(si).name).to_upper(), accent().lightened(0.35)))
		actions.add_child(Kiosk.stat_sheet(g, rows))
		actions.add_child(Card.price_strip(g, {"price": cost}))
		var lk: String = lw.pay_lock(si)
		action("Pay %s: ₢%s" % [str(g.galaxy.sys(si).name), g.fmt(cost)], func():
			if lw.pay_record(si):
				g.audio.play("collect", Vector2.ZERO)
			rebuild(), lk != "", lk)
		if many:
			var lk2: String = lw.pay_lock()
			action("Pay everything: ₢%s" % g.fmt(lw.record_total()), func():
				if lw.pay_record():
					g.audio.play("collect", Vector2.ZERO)
				rebuild(), lk2 != "", lk2, false)

	func _standing():
		var rp = g.reputation
		box.add_child(Kiosk.caps(g, "YOUR STANDING", accent().lightened(0.35)))
		for k in rp.keys():
			box.add_child(faction_row(str(k)))
		var dc: float = rp.discount()
		box.add_child(plate(Style.GOOD if dc > 0.0 else g.ui.C_DIM, [Kiosk.caps(g, "THIS STATION", Style.WHITE),
			para(("%d%% off at this station's shops and ship sales." % int(round(dc * 100.0))) if dc > 0.0 else "No discount here yet: Friendly standing with the station's faction takes money off its shops and ship sales.", g.ui.C_TEXT)]))

	## A faction's rank in its colour, a bar through the rank and what the
	## next one needs.
	func faction_row(k: String) -> PanelContainer:
		var rp = g.reputation
		var r: int = rp.rank(k)
		var rc := Color(rp.RANK_COL[r])
		var pc := PanelContainer.new()
		pc.add_theme_stylebox_override("panel", Kiosk.bar("line", accent()))
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 2)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		var sw := ColorRect.new()
		sw.custom_minimum_size = Vector2(4, 14)
		sw.color = rp.color(k)
		h.add_child(sw)
		var nm: Label = g.ui.lbl(rp.name_of(k), 8, Style.WHITE)
		nm.add_theme_font_override("font", g.ui.ui_bold)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		nm.clip_text = true
		h.add_child(nm)
		h.add_child(Kiosk.caps(g, str(rp.RANKS[r]).to_upper(), rc))
		v.add_child(h)
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, 4)
		bar.min_value = 0.0
		bar.max_value = 1.0
		bar.value = rp.progress(k)
		var fill := StyleBoxFlat.new()
		fill.bg_color = rc
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(Style.STEEL.r, Style.STEEL.g, Style.STEEL.b, 0.5)
		bar.add_theme_stylebox_override("fill", fill)
		bar.add_theme_stylebox_override("background", bg)
		v.add_child(bar)
		var note: String = "Capped by your crime stat" if rp.capped(k) else str(rp.next_text(k))
		v.add_child(g.ui.lbl(note, 7, Style.BAD if rp.capped(k) else g.ui.C_DIM))
		pc.add_child(v)
		return pc
