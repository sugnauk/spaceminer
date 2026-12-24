extends RefCounted
## On-screen side of the Ship Sales Hall (sales_hall.gd):
##  * Overlay: the hall header (credits and your rental), the controls line,
##    a small name-and-price plaque over every ship and hologram near you,
##    the spec card for the one you're standing at (class, role, guns and
##    turrets, shields, cargo cells, agility, speed), the desk and lift signs.
##  * Deal: the panel E opens at a ship: Buy, Rent, Upgrade, Insure and
##    Customise tabs. Buying is purchases.select_hull, insuring
##    purchases.insure, customising refit.gd's paint and mods, renting
##    rentals.gd. Upgrades are fitted on the concourse, so that tab points
##    there.
##  * Desk: the sales desk's catalogue of every hull, by maker, and your
##    rental (return it early here).

const Style := preload("res://src/ui/ui_style.gd")
const CharPanels := preload("res://src/stations/char_panels.gd")
const Refit := preload("res://src/core/refit.gd")
const Ware := preload("res://src/ui/ware_model.gd")
const Kiosk := preload("res://src/ui/kiosk.gd")

## Spec helpers shared by the overlay and the panels.
class Sheet extends RefCounted:
	## Stat sheet of a hull in the units the game uses (as win_ship.hull_stats).
	static func stats(h: Dictionary) -> Dictionary:
		var sh := 60.0 * float(h.get("shield", 1.0))
		return {"hull": 240.0 * float(h.get("hp", 1.0)), "shield": sh, "regen": sh * 0.12 * float(h.get("regen", 1.0)),
			"cargo": int(h.get("cargo", 10)), "agility": float(h.get("turn", 4.0)), "speed": 200.0 * float(h.get("spd", 1.0))}

	static func brand_col(g, i: int) -> Color:
		return Color(str(g.db.hull(i).get("color", "#56d8ff")))

	## The spec lines shared by the card and the deal panel.
	static func spec_lines(g, i: int) -> Array:
		var h: Dictionary = g.db.hull(i)
		var s := stats(h)
		var cls := str(h.get("cls", "S"))
		var cls_name: String = {"S": "Small", "M": "Medium", "L": "Large", "XL": "Extra large", "X": "Capital"}.get(cls, cls)
		return [
			["Class", "%s (%s) · %s" % [cls_name, cls, str(h.get("role", ""))]],
			["Weapons", Refit.loadout_text(h)],
			["Shields", "%d per face · %.1f/s regen" % [int(s.shield), float(s.regen)]],
			["Hull", "%d" % int(s.hull)],
			["Cargo", "%d cells" % int(s.cargo)],
			["Agility", "%.1f" % float(s.agility)],
			["Top speed", "%d" % int(s.speed)],
			["Abilities", ability_names(g, i)],
		]

	## "Seismic Pulse, Swarm Rockets": the hull's built-in abilities.
	static func ability_names(g, i: int) -> String:
		var ab = g.get("abilities")
		if ab == null:
			return ""
		var out: Array = []
		for k in ab.listed(i):
			out.append(str(ab.def(str(k)).get("name", k)))
		return ", ".join(out)

	## What you hold of a hull: "active", "owned", "rented" or "".
	static func status(g, i: int) -> String:
		var rent = g.purchases.rentals
		if rent.is_rented(i):
			return "rented"
		if g.S.hull_owned.has(i):
			return "active" if int(g.S.hull_id) == i else "owned"
		return ""

# ------------------------------------------------------------- overlay

class Overlay extends Control:
	var g
	var room
	var header: PanelContainer
	var credits: Label
	var rental: Label
	var hint: HBoxContainer
	var card: PanelContainer
	var card_box: VBoxContainer
	var shown := ""

	func _init(game, r):
		g = game
		room = r
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		theme = g.ui.theme_res
		header = PanelContainer.new()
		header.add_theme_stylebox_override("panel", Style.panel(Style.ACCENT, 10.0, Style.NEON))
		header.position = Vector2(16, 14)
		header.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var hb := VBoxContainer.new()
		hb.add_theme_constant_override("separation", 1)
		header.add_child(hb)
		hb.add_child(g.ui.title_lbl("SHIP SALES HALL", 16, Color.WHITE))
		var lab := str(room.opts.get("label", ""))
		hb.add_child(g.ui.lbl((lab.capitalize() + " · " if lab != "" and lab != "SHIP SALES HALL" else "") + ("every ship, open to walk into" if grand() else "all eight makers · full-size displays"), 8, g.ui.C_DIM))
		credits = g.ui.title_lbl("", 16, g.ui.C_GOLD)
		hb.add_child(credits)
		rental = g.ui.lbl("", 8, Style.GOLD)
		hb.add_child(rental)
		add_child(header)
		hint = HBoxContainer.new()
		hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hint.add_theme_constant_override("separation", 6)
		for part in [["move", "walk"], ["interact", "deal: buy, rent, insure, customise"], ["shop_terminal", "find a ship" if grand() else "every ship for sale"], ["zoom_in", "zoom"], ["LIFT", "by the desk: any floor · by the doors: concourse" if grand() else "by the grand stair: any floor · by the doors: concourse"]]:
			var kc := chip(part[0], Style.NEON)
			if part[0] != "LIFT":
				kc.set_meta("action", part[0])
				kc.text = "WHEEL" if part[0] == "zoom_in" else g.controls.label(part[0])
			hint.add_child(kc)
			hint.add_child(g.ui.lbl(part[1] + "   ", 8, g.ui.C_DIM))
		hint.position = Vector2(18, 0)
		add_child(hint)
		card = PanelContainer.new()
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card_box = VBoxContainer.new()
		card_box.add_theme_constant_override("separation", 2)
		card.add_child(card_box)
		card.visible = false
		add_child(card)

	## The hall where the ships stand open (ship_hall.gd).
	func grand() -> bool:
		return room.has_method("guide_to")

	func chip(k: String, col: Color) -> Label:
		var l: Label = g.ui.lbl(k, 8, col.lightened(0.5))
		l.add_theme_font_override("font", g.ui.ui_bold)
		l.add_theme_stylebox_override("normal", Style.chip(col))
		return l

	func refresh():
		credits.text = g.fmt(float(g.S.credits)) + " CR"
		var rent = g.purchases.rentals
		if rent.has_active():
			var a: Dictionary = rent.active()
			rental.text = "Renting the %s · %s" % [g.db.hull(int(a.hull)).name, ("%dh left" % rent.hours_left()) if not rent.expired() else "time up: returns when you dock"]
		else:
			rental.text = ""
		var vs := get_viewport_rect().size
		hint.position.y = vs.y - 30
		hint.visible = not g.touch     # on touch the stick, USE and the bar say it
		# prompts follow the device in use (keyboard or pad)
		if hint.get_meta("dev", "") != g.controls.shown_device():
			hint.set_meta("dev", g.controls.shown_device())
			for kc in hint.get_children():
				if kc.has_meta("action"):
					var act := str(kc.get_meta("action"))
					kc.text = (g.controls.label("zoom_in") + "/" + g.controls.label("zoom_out") if g.controls.shown_device() == "pad" else "WHEEL") if act == "zoom_in" else g.controls.label(act)
			shown = ""
		var n = room.near
		if n == null or room.modal != null:
			card.visible = false
			shown = ""
			return
		var d: Dictionary = n
		var key := str(d.kind) + ":" + str(d.get("hull", "")) + ":" + str(g.S.credits) + Sheet.status(g, int(d.get("hull", -1)))
		if key != shown:
			shown = key
			for c in card_box.get_children():
				card_box.remove_child(c)
				c.queue_free()
			build_card(d)
		card.visible = true
		card.reset_size()
		card.position = Vector2(vs.x - card.size.x - 18.0, 90.0).round()

	func build_card(d: Dictionary):
		var UI = g.ui
		match str(d.kind):
			"lift":
				card.add_theme_stylebox_override("panel", Kiosk.frame(Style.NEON, 10.0))
				card_box.add_child(UI.title_lbl("LIFT", 16, Color.WHITE))
				card_box.add_child(UI.hbox([chip(g.controls.label("interact"), Style.NEON), UI.lbl("Back to the concourse", 8, UI.C_TEXT)]))
				return
			"stage_lift":
				card.add_theme_stylebox_override("panel", Style.glass(Color(0.04, 0.1, 0.14, 0.95), Color(0.02, 0.04, 0.07, 0.97), Style.NEON, Style.NEON, 12, 10.0))
				card_box.add_child(UI.title_lbl("LIFT", 16, Color.WHITE))
				card_box.add_child(UI.wrap_lbl("Goes to every floor of the station.", 8, UI.C_DIM, 220))
				card_box.add_child(UI.hbox([chip(g.controls.label("interact"), Style.NEON), UI.lbl("Pick a floor", 8, UI.C_TEXT)]))
				return
			"desk":
				card.add_theme_stylebox_override("panel", Kiosk.frame(Style.ACCENT, 10.0))
				card_box.add_child(UI.title_lbl("SHIP SALES", 16, Color.WHITE))
				card_box.add_child(UI.wrap_lbl("Browse every hull from all eight makers, and hand back a rental.", 8, UI.C_DIM, 240))
				card_box.add_child(UI.hbox([chip(g.controls.label("interact"), Style.ACCENT), UI.lbl("Talk to the salesperson", 8, UI.C_TEXT)]))
				return
		var i := int(d.hull)
		var h: Dictionary = g.db.hull(i)
		var col := Sheet.brand_col(g, i)
		card.add_theme_stylebox_override("panel", Kiosk.frame(col, 10.0))
		var tag := ("OPEN: WALK UP THE RAMP" if grand() else "FULL-SIZE DISPLAY") if str(d.kind) == "ship" else ("CAPITAL HOLOGRAM" if str(d.kind) == "capital" else "HOLOGRAM")
		var b: Label = UI.lbl(str(h.get("brand", "")).to_upper() + "  ·  " + tag, 8, col.lightened(0.45))
		b.add_theme_font_override("font", UI.ui_caps)
		card_box.add_child(b)
		card_box.add_child(UI.title_lbl(str(h.name).to_upper(), 16, Color.WHITE))
		for ln in Sheet.spec_lines(g, i):
			var k: Label = UI.lbl(str(ln[0]), 8, UI.C_DIM)
			k.custom_minimum_size.x = 70
			var v: Label = UI.wrap_lbl(str(ln[1]), 8, UI.C_CYAN if str(ln[0]) == "Abilities" else UI.C_TEXT, 170)
			card_box.add_child(UI.hbox([k, v]))
		var st := Sheet.status(g, i)
		var price: String = g.fmt(g.hull_cost(i)) + " CR"
		var line := ""
		match st:
			"active":
				line = "Your active ship"
			"owned":
				line = "You own this ship"
			"rented":
				line = "Rented · %dh left" % g.purchases.rentals.hours_left()
			_:
				line = "%s  ·  rent %s CR/h" % [price, g.fmt(g.purchases.rentals.fee(i, 1))]
		card_box.add_child(UI.lbl(line, 8, UI.C_GOLD))
		var strip := PanelContainer.new()
		strip.add_theme_stylebox_override("panel", Style.button("pressed", col, 6.0))
		var sl: Label = UI.lbl(g.controls.prompt("interact") + "  BUY · RENT · UPGRADE · INSURE · CUSTOMISE", 8, Style.INK)
		sl.add_theme_font_override("font", UI.ui_caps)
		sl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
		strip.add_child(sl)
		card_box.add_child(strip)

	## Plaques over the displays near you, the desk and lift signs.
	func _draw():
		var f: Font = g.ui.ui_bold
		var fs: int = g.ui.fs(8)
		var vs := get_viewport_rect().size
		var scr := Rect2(Vector2(-60, -40), vs + Vector2(120, 80))
		for d in room.displays:
			var tp: Vector2 = d.get("term", d.p)
			if tp.distance_to(room.player.p) > 520.0:
				continue
			var h := 34.0 if str(d.kind) != "holo" else 30.0
			var sp: Vector2 = room.to_screen(tp, h)
			if not scr.has_point(sp):
				continue
			var i := int(d.hull)
			var col := Sheet.brand_col(g, i)
			var nm := str(g.db.hull(i).name).to_upper()
			var st := Sheet.status(g, i)
			var sub: String = ("YOURS" if st in ["active", "owned"] else ("RENTED" if st == "rented" else g.fmt(g.hull_cost(i)) + " CR"))
			var w := maxf(f.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x, f.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x) + 16.0
			var r := Rect2(sp - Vector2(w * 0.5, 30), Vector2(w, 28))
			var lit: bool = room.near is Dictionary and room.near == d
			draw_rect(r, Color(0.02, 0.04, 0.07, 0.82 if lit else 0.66))
			draw_rect(Rect2(r.position, Vector2(3, r.size.y)), col)
			draw_rect(r, Color(col, 0.9 if lit else 0.45), false, 1.0)
			draw_string(f, r.position + Vector2(8, 12), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
			draw_string(f, r.position + Vector2(8, 24), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Style.GOLD if st == "" else Style.GOOD)
		var pulse := 0.75 + 0.25 * sin(room.t * 4.0)
		var dsp: Vector2 = room.to_screen(room.DESK_P * room.T, 100.0)
		if scr.has_point(dsp) and not grand():      # a real sign hangs there
			draw_sign(dsp, "SHIP SALES", Style.ACCENT, 1.0)
		var lsp: Vector2 = room.to_screen(room.LIFT_P * room.T, 96.0)
		if scr.has_point(lsp):
			draw_sign(lsp, "▼ LIFT TO CONCOURSE", Style.NEON, pulse)
		for k in range(room.STAGE_LIFTS.size()):
			var ssp: Vector2 = room.to_screen((room.STAGE_LIFTS[k] as Vector2) * room.T, 120.0)
			if scr.has_point(ssp):
				draw_sign(ssp, "LIFT · ALL FLOORS", Style.NEON, pulse)

	func draw_sign(at: Vector2, text: String, col: Color, a: float):
		var f: Font = g.ui.ui_caps
		var fs: int = g.ui.fs(16)
		var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 28.0
		var r := Rect2(at - Vector2(w * 0.5, 34), Vector2(w, 32))
		draw_rect(r, Color(0.02, 0.04, 0.07, 0.75 * a))
		draw_rect(r, Color(col, 0.8 * a), false, 2.0)
		draw_rect(Rect2(r.position + Vector2(0, r.size.y - 3), Vector2(w, 3)), Color(col, a))
		draw_string(f, r.position + Vector2(14, 23), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(col.lightened(0.5), a))

# --------------------------------------------------------------- deal

## The deal panel for one display: Buy, Rent, Upgrade, Insure, Customise.
## v0.28: a kiosk (CharPanels.Base frame) in the maker's colour: the hull,
## its stat sheet against the ship you fly, the tabs (Q / E), then the big
## action bar for the tab.
class Deal extends CharPanels.Base:
	var d: Dictionary
	var tab := "buy"
	var hours := 4
	var ship_stage             # the hull, in 3D (ware_model.gd)
	const TABS := [["buy", "BUY"], ["rent", "RENT"], ["upgrade", "UPGRADE"], ["insure", "INSURE"], ["custom", "CUSTOMISE"]]

	func _init(game, r, disp: Dictionary, start := "buy"):
		d = disp
		tab = start
		super(game, r)
		panel.custom_minimum_size = Vector2(420, 0)

	func hull() -> int:
		return int(d.hull)

	func accent() -> Color:
		return Sheet.brand_col(g, hull())

	func icon_name() -> String:
		return "ship"

	func standing() -> String:
		return Kiosk.standing_text(g)

	func kiosk_tabs() -> Array:
		return TABS

	func kiosk_tab() -> String:
		return tab

	func pick_tab(id: String):
		tab = id
		rebuild()

	func rebuild():
		clear()
		var i := hull()
		var h: Dictionary = g.db.hull(i)
		var UI = g.ui
		var where := ("Open to walk into" if room.has_method("guide_to") else "Full-size display") if str(d.get("kind", "")) == "ship" else ("Capital hologram" if str(d.get("kind", "")) == "capital" else "Hologram")
		heading(str(h.get("brand", "SHIP SALES")).to_upper(), "%s · %s" % [where, "Ship Sales Hall"])
		if str(d.kind) == "capital":
			row([UI.btn("◀ Previous", func(): cycle(-1)), UI.lbl("%d / %d capital ships" % [int(d.cur) + 1, d.list.size()], 8, UI.C_DIM), UI.btn("Next ▶", func(): cycle(1))])
		if not g.touch:
			ship_stage = Ware.stage_of(g, ship_stage)
			box.add_child(Ware.plate(g, ship_stage, {"kind": "hull", "key": i}, {"name": str(h.name), "model": "vx_ship_" + str(h.key)}, Vector2(0, 230), accent()))
		var tag: Label = Kiosk.caps(g, "CLASS %s  ·  %s" % [str(h.get("cls", "S")), str(h.get("role", "")).to_upper()], accent().lightened(0.35))
		box.add_child(tag)
		box.add_child(UI.title_lbl(str(h.name).to_upper(), 16, Color.WHITE))
		box.add_child(UI.wrap_lbl(str(h.get("desc", "")), 8, UI.C_DIM, 370))
		var st := Sheet.status(g, i)
		var st_text: String = {"active": "Your active ship", "owned": "You own this ship", "rented": "Rented: %dh left" % g.purchases.rentals.hours_left()}.get(st, "List price %s CR" % g.fmt(g.hull_cost(i)))
		if st in ["active", "owned"]:
			var n: int = g.ownership.copies(i)
			st_text += (" · %d owned" % n if n > 1 else "") + " · insured"
		box.add_child(UI.lbl(st_text, 8, UI.C_GOLD))
		if room.has_method("guide_to") and room.can_guide(d):
			var r = room
			var disp := d
			row([UI.btn("Show me the way", func():
				close()
				r.guide_to(disp)), UI.lbl("Lights on the floor lead you to it", 8, UI.C_DIM)])
		var cur := int(g.S.hull_id)
		stats(Kiosk.hull_rows(Sheet.stats(h), Sheet.stats(g.db.hull(cur)), cur == i), "VS YOUR %s" % str(g.db.hull(cur).name).to_upper() if cur != i else "STATS")
		for ln in Sheet.spec_lines(g, i).slice(0, 2):
			var k: Label = UI.lbl(str(ln[0]), 8, UI.C_DIM)
			k.custom_minimum_size.x = 80
			row([k, UI.wrap_lbl(str(ln[1]), 8, UI.C_TEXT, 280)])
		var abx: Control = Kiosk.ability_box(g, i, 370.0)
		if abx != null:
			box.add_child(abx)
		box.add_child(HSeparator.new())
		match tab:
			"buy":
				build_buy(i, st)
			"rent":
				build_rent(i, st)
			"upgrade":
				build_upgrade(i, st)
			"insure":
				build_insure(i, st)
			"custom":
				build_custom(i, st)

	func cycle(step: int):
		room.cycle_capital(d, step)
		rebuild()

	func note(text: String, col := Color(0, 0, 0, 0)):
		box.add_child(g.ui.wrap_lbl(text, 8, g.ui.C_DIM if col.a == 0.0 else col, 370))

	func done(msg: String):
		g.notify(msg, Color("#8fe07a"))
		room.on_deal(d)
		rebuild()

	func build_buy(i: int, st: String):
		var UI = g.ui
		var cost: float = g.hull_cost(i)
		match st:
			"active":
				note("You're flying this one. It waits in your hangar bay.")
			"owned":
				note("It's yours: make it your active ship and it will be waiting in your bay.")
				action("Fly this ship", func():
					if g.select_hull(i):
						done("%s is now your active ship" % g.db.hull(i).name))
			"rented":
				note("Like it? Buy it outright and the rental ends. No refund on the hire fee.")
				action("Buy outright · %s CR" % g.fmt(cost), func():
					if g.purchases.rentals.buy_out(i):
						done("%s bought: it's yours now" % g.db.hull(i).name), not g.industry.can_pay(cost, {}))
			_:
				var hrs := float(g.db.hull(i).get("hours", 0.0))
				note("Pay once and it's yours for good, delivered to your bay as your active ship. %sEvery ship you own is insured: lose it and a claim brings it back for a tenth of its price." % (("A long-term goal: about %s hours of play at the rank you'd buy it. " % str(hrs)) if hrs > 0.0 else ""))
				var bay: float = g.purchases.bay_fee(i)
				if bay > 0.0:
					# v0.177 every ship you buy gets its own bay in your base's hangar
					note("Your base's hangar builds it a bay: %s CR more, in the price below." % g.fmt(bay))
					cost += bay
				box.add_child(UI.lbl("Insurance claim if lost: %s CR, %s wait" % [g.fmt(g.purchases.insure_fee(i)), g.ownership.clock(g.ownership.wait_of(i))], 8, UI.C_DIM))
				var can: bool = g.industry.can_pay(cost, {})
				action("Buy · %s CR" % g.fmt(cost), func():
					if g.select_hull(i):
						done("%s purchased: it's waiting in your bay" % g.db.hull(i).name), not can, "" if can else g.industry.missing_text(cost, {}))
				action("Rent instead · from %s CR/h" % g.fmt(g.purchases.rentals.fee(i, 1)), func(): pick_tab("rent"), false, "", false)
		if st in ["active", "owned"]:
			build_spare(i)

	func build_rent(i: int, st: String):
		var UI = g.ui
		var rent = g.purchases.rentals
		if st in ["active", "owned"]:
			note("You own this ship: nothing to rent.")
			return
		if st == "rented":
			note("Rented: %dh left. Extend it, or hand it back early here (no refund)." % rent.hours_left(), UI.C_GOLD)
		note("%d%% of the price per in-game hour (%d minutes of play), 1 to 24 hours. The ship goes back on its own when the time is up: at once if you're docked, otherwise when you next dock (you get a warning and can fly home first). Rented ships can't be sold, insured or customised. Losing one costs half its price (%s CR)." % [int(rent.SHARE * 100.0), int(rent.HOUR_S / 60.0), g.fmt(rent.penalty(i))])
		row([UI.btn("−", func():
				hours = maxi(rent.MIN_HOURS, hours - 1)
				rebuild()),
			UI.lbl("%2d h" % hours, 16, Color.WHITE),
			UI.btn("+", func():
				hours = mini(rent.MAX_HOURS, hours + 1)
				rebuild()),
			UI.btn("1h", func():
				hours = 1
				rebuild()),
			UI.btn("8h", func():
				hours = 8
				rebuild()),
			UI.btn("24h", func():
				hours = 24
				rebuild())])
		var lk: String = rent.lock(i, hours)
		var label := ("Extend %dh" if st == "rented" else "Rent for %dh") % hours
		action("%s · %s CR" % [label, g.fmt(rent.fee(i, hours))], func():
			if rent.rent(i, hours):
				room.on_deal(d)
				rebuild(), lk != "", lk)
		if st == "rented":
			action("Hand it back now", func():
				rent.give_back()
				rebuild(), false, "", false)

	func build_upgrade(i: int, st: String):
		var UI = g.ui
		note("Upgrades and equipment are fitted on the concourse: the OUTFITTER shops on Industrial Row (the lower street) for flight and mining upgrades, RUSTBANNER WORKS and SYSTEMS for tools, engines and holds. Your Wristlink's Ship app lists them too.", UI.C_TEXT)
		if st == "rented":
			note("Rented ships can't be upgraded. Your company upgrades (sales, drones, fleet power) still count.")
		elif st == "":
			note("A new ship starts with no marks: its upgrades are bought and kept per ship.")
		else:
			var parts: Array = []
			for u in g.db.data.UP:
				if u.has("ship"):
					parts.append("%s %d/%d" % [str(u.name), g.ups.level(u.key, i), int(u.max)])
			note("Fitted to this ship: " + ", ".join(parts))

	## v0.196: another copy of a small or medium ship you own.
	func build_spare(i: int):
		var ow = g.ownership
		if not ow.multi(i):
			note("Large ships and capitals: one of each.")
			return
		var sc: float = ow.spare_cost(i)
		var lk: String = ow.spare_lock(i)
		note("You own %d. Buy more to fly as spares or deck out a capital's hangar: they launch as your wingmen in a fight." % ow.copies(i))
		action("Buy another · %s CR" % g.fmt(sc), func():
			if ow.buy_spare(i):
				room.on_deal(d)
				rebuild(), lk != "" or not g.industry.can_pay(sc, {}), lk)

	func build_insure(i: int, st: String):
		var UI = g.ui
		var ow = g.ownership
		var fee: float = g.purchases.insure_fee(i)
		note("Every ship you own is insured. If one is destroyed a claim opens: %s CR (a tenth of its price) and it is back at your base in %s of play. A rush at twice the fee halves the wait." % [g.fmt(fee), ow.clock(ow.wait_of(i))])
		match st:
			"rented":
				note("Rented ships are covered by the hire firm. Lose one and you pay half its price.", UI.C_BAD)
			"":
				note("Buy it and it's covered at once.", UI.C_GOLD)
			_:
				for c in ow.claims_of(i):
					var cc: Dictionary = c
					if not bool(cc.paid):
						action("Pay claim · %s CR" % g.fmt(float(cc.fee)), func():
							if ow.pay(cc):
								rebuild(), float(g.S.credits) < float(cc.fee), "Not enough credits" if float(g.S.credits) < float(cc.fee) else "")
					else:
						note("In a claim: back in %s" % ow.clock(float(cc.left)), UI.C_GOLD)
						var lk: String = ow.rush_lock(cc)
						action("Rush · %s CR" % g.fmt(ow.rush_fee(cc)), func():
							if ow.rush(cc):
								rebuild(), lk != "", lk)
				if ow.claims_of(i).is_empty():
					note("Insured: you're covered.", UI.C_GOOD)

	func build_custom(i: int, st: String):
		var UI = g.ui
		var rf = g.purchases.refit
		if st == "rented":
			note("Rented ships stay in the hire firm's colours: no paint.", UI.C_BAD)
			return
		if st == "":
			note("Buy it first, then paint it here.", UI.C_GOLD)
			return
		box.add_child(UI.lbl("PAINT", 8, accent().lightened(0.4)))
		var cur: String = rf.paint_of(g.S, i)
		var grid := GridContainer.new()
		grid.columns = 2
		box.add_child(grid)
		grid.add_child(paint_btn(i, "", "Factory finish", {"col": "#808080"}, cur == "", 0.0))
		for p in rf.paints_for(i):
			var key := str(p.key)
			var price: float = 0.0 if rf.paints_owned(i).has(key) else rf.paint_price(i, key)
			grid.add_child(paint_btn(i, key, str(p.name), p, cur == key, price))
		var kept: Array = rf.mods_of(g.S, i).map(func(k): return "%s (%s)" % [rf.mod_def(str(k)).name, rf.mod_def(str(k)).desc])
		if not kept.is_empty():
			note("Mods fitted: " + ", ".join(kept))

	func paint_btn(i: int, key: String, nm: String, p: Dictionary, on: bool, price: float) -> Control:
		var UI = g.ui
		var rf = g.purchases.refit
		var sw: Control = rf.swatch(p, Vector2(12, 18))
		var why: String = rf.paint_lock(i, key)
		var txt: String = ("● " if on else "") + nm + ("" if price <= 0.0 else " · " + g.fmt(price))
		var b: Button = UI.btn(txt, func():
			if rf.apply_paint(i, key):
				done("%s painted %s" % [g.db.hull(i).name, nm]), on or why != "" or float(g.S.credits) < price, why)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size.x = 170
		Ware.try_on(b, func(): return ship_stage, key, rf.paint_of(g.S, i))
		return UI.hbox([sw, b])

# --------------------------------------------------------------- desk

## The sales desk: your rental and the catalogue of every hull, by maker.
## v0.28: a kiosk with one tab per maker (Q / E) and your rental on top.
class Desk extends CharPanels.Base:
	var maker := ""

	func _init(game, r):
		super(game, r)
		panel.custom_minimum_size = Vector2(420, 0)

	func accent() -> Color:
		return Style.ACCENT

	func icon_name() -> String:
		return "ship"

	func standing() -> String:
		return Kiosk.standing_text(g)

	func kiosk_tabs() -> Array:
		var out: Array = [["", "ALL"]]
		for gr in room.desk_groups():
			out.append([str(gr.name), str(gr.name).to_upper()])
		return out

	func kiosk_tab() -> String:
		return maker

	func pick_tab(id: String):
		maker = id
		rebuild()

	func rebuild():
		clear()
		var UI = g.ui
		heading("SHIP SALES", "Every ship for sale, by what it is for. Pick one for its price and the way to it." if room.has_method("guide_to") else "Every hull from all eight makers. Pick one for the deal sheet.")
		var cur := int(g.S.hull_id)
		var rent = g.purchases.rentals
		if rent.has_active():
			var a: Dictionary = rent.active()
			box.add_child(UI.lbl("YOUR RENTAL", 8, Style.GOLD))
			box.add_child(UI.lbl("%s · %s" % [g.db.hull(int(a.hull)).name, ("%dh left" % rent.hours_left()) if not rent.expired() else "time up"], 8, UI.C_TEXT))
			action("Hand it back now", func():
				rent.give_back()
				room.on_deal({})
				rebuild(), false, "", false)
			box.add_child(HSeparator.new())
		if not g.touch:
			list_stage().begin()
		for gr in room.desk_groups():
			if maker != "" and str(gr.name) != maker:
				continue
			var rows: Array = gr.hulls
			if rows.is_empty():
				continue
			rows.sort_custom(func(x, y): return float(g.db.hull(x).price) < float(g.db.hull(y).price))
			var zc: Color = gr.col
			box.add_child(Kiosk.caps(g, str(gr.name).to_upper(), zc.lightened(0.3)))
			for i in rows:
				var h: Dictionary = g.db.hull(i)
				var st := Sheet.status(g, i)
				var tag: String = {"active": "ACTIVE", "owned": "owned", "rented": "rented"}.get(st, g.fmt(g.hull_cost(i)) + " CR")
				var b: Button = Kiosk.list_row(g, "%s  ·  %s %s  ·  %s" % [str(h.name), str(h.get("cls", "S")), str(h.get("role", "")), tag], "", Style.GOLD, zc, i == cur, func(): pick(i))
				if g.touch:
					box.add_child(b)
					continue
				# the ship itself beside its line
				var pic := Control.new()
				pic.custom_minimum_size = Vector2(76, 42)
				pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
				row([pic, b])
				Ware.show(g, row_stage, "hull%d" % i, pic, {"kind": "unit", "key": i}, {"model": "vx_ship_" + str(h.key)}, zc, true)
		if row_stage != null:
			row_stage.finish()

	func pick(i: int):
		var d: Dictionary = room.display_of(i)
		if d.is_empty():
			d = {"kind": "holo", "hull": i, "p": room.DESK_P * room.T, "t": -1.0}
		var r = room
		var gg = g
		close()
		r.open_modal(Deal.new(gg, r, d))
