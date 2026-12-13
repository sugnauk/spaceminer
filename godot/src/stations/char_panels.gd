extends RefCounted
## Panels opened from the high street (v0.23):
##  * Wardrobe: full character customisation at a mirror. Head, skin, hair
##    style and colour, helmet, armour or clothes and their colours, from
##    what you own (new styles come from the shops on the Promenade).
##  * Missions: on-foot contracts. The Contract Hub has the legal work
##    (clearing bandits, rescues, bounties); the Back Room has the illegal,
##    high-paying jobs from hidden sources (raids on guarded facilities that
##    put a crimestat on you).
## Both sit on the right of the screen so you can see your character in the
## room while you change, and close with Esc or the close button.

const Style := preload("res://src/ui/ui_style.gd")

class Base extends Control:
	signal closed
	var g
	var room
	var box: VBoxContainer
	var panel: PanelContainer

	func _init(game, r):
		g = game
		room = r
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		theme = g.ui.theme_res
		add_to_group("pad_surface")    # a pad drives its buttons (controls.gd)
		panel = PanelContainer.new()
		panel.add_theme_stylebox_override("panel", Style.panel(accent(), 10.0, accent()))
		panel.custom_minimum_size = Vector2(330, 0)
		add_child(panel)
		var sc := ScrollContainer.new()
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		sc.custom_minimum_size = Vector2(330, 420)
		panel.add_child(sc)
		box = VBoxContainer.new()
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_theme_constant_override("separation", 4)
		sc.add_child(box)
		rebuild()

	func accent() -> Color:
		return Style.NEON

	func _process(_dt: float):
		var vs := get_viewport_rect().size
		panel.position = Vector2(vs.x - panel.size.x - 18.0, 70.0)

	func _unhandled_input(e: InputEvent):
		if e.is_action_pressed("ui_cancel") or g.controls.hit(e, "menu"):
			close()
			get_viewport().set_input_as_handled()

	func close():
		closed.emit()
		queue_free()

	func clear():
		for c in box.get_children():
			box.remove_child(c)
			c.queue_free()

	func heading(text: String, sub: String):
		var h: Label = g.ui.title_lbl(text, 16, Color.WHITE)
		box.add_child(h)
		box.add_child(g.ui.lbl(sub, 8, g.ui.C_DIM))

	func row(children: Array) -> HBoxContainer:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 6)
		for c in children:
			h.add_child(c)
		box.add_child(h)
		return h

	func rebuild():
		pass

## Character customisation at a mirror.
class Wardrobe extends Base:
	const FIELDS := [["head", "Head"], ["skin", "Skin"], ["hair", "Hair"], ["hair_col", "Hair colour"],
		["helmet", "Helmet"], ["helmet_col", "Helmet colour"], ["torso", "Core / clothes"], ["legs", "Legs"], ["pack", "Backpack"],
		["torso_col", "Armour colour"], ["suit_col", "Suit colour"]]

	func accent() -> Color:
		return Color("#d03a8a")

	func value_text(field: String) -> String:
		var p = g.personal
		var lk: Dictionary = p.look()
		var v = lk.get(field, "")
		match field:
			"skin":
				return "Tone %d" % (int(v) + 1)
			"hair_col", "helmet_col", "torso_col", "suit_col":
				return "Colour %d" % (int(v) + 1)
			"hair":
				return str(p.HAIR.get(str(v), {}).get("name", "None")) if str(v) != "" else "None"
			"helmet", "legs", "pack":
				return str(p.info(field, str(v)).get("name", "None")) if str(v) != "" else "None"
			"torso":
				return str(p.info("torso", str(v)).get("name", "Flight suit")) if str(v) != "" else "Flight suit"
		return str(v).capitalize()

	func rebuild():
		clear()
		heading("WARDROBE", "Change your look. New styles come from the Promenade's shops.")
		for f in FIELDS:
			var field: String = f[0]
			var l: Label = g.ui.lbl(f[1], 8, g.ui.C_DIM)
			l.custom_minimum_size = Vector2(110, 0)
			var val: Label = g.ui.lbl(value_text(field), 8, Color.WHITE)
			val.custom_minimum_size = Vector2(120, 0)
			row([l, g.ui.btn("<", func(): change(field, -1)), val, g.ui.btn(">", func(): change(field, 1))])
		var p = g.personal
		box.add_child(HSeparator.new())
		box.add_child(g.ui.lbl("Health %d · Damage cut %d%% · Shield %d · Speed %d%%" % [int(p.max_hp()), int(p.damage_cut() * 100.0), int(p.max_shield()), int(p.speed_mult() * 100.0)], 8, g.ui.C_TEXT))
		box.add_child(g.ui.btn("Done", close))

	func change(field: String, d: int):
		g.personal.cycle(field, d)
		g.personal.apply_tints(room.vox)
		g.audio.play("tick", Vector2.ZERO)
		rebuild()

## v0.35 suit catalogue kiosk (the armour and helmet shops): every suit
## piece by slot and class, bought one at a time or as a whole set, worn
## on the spot. Mix and match across sets freely.
class SuitShop extends Base:
	const Suits := preload("res://src/onfoot/suits.gd")
	const TABS := [["sets", "Sets"], ["helmet", "Helmets"], ["torso", "Cores"], ["legs", "Legs"], ["pack", "Packs"]]
	var tab := "sets"
	var cls := -1

	func _init(game, r, k := "all"):
		tab = "helmet" if k == "helmet" else "sets"
		super(game, r)
		panel.custom_minimum_size = Vector2(470, 0)

	func accent() -> Color:
		return Color("#c8303a")

	func rebuild():
		clear()
		heading("SUIT CATALOGUE", "Light suits are quick, heavy suits carry more and take more. Your core sets your weapons: light 1 + 1, medium 2 + 1, heavy 3 + 2.")
		var tabs: Array = []
		for t in TABS:
			var tk: String = t[0]
			var b: Button = g.ui.btn(t[1], func():
				tab = tk
				rebuild())
			b.disabled = tab == tk
			tabs.append(b)
		row(tabs)
		if tab != "pack":
			var cb: Array = []
			for c in range(-1, 3):
				var cc := c
				var b2: Button = g.ui.btn("All" if c < 0 else Suits.CLASS_NAMES[c], func():
					cls = cc
					rebuild())
				b2.disabled = cls == c
				cb.append(b2)
			row(cb)
		var p = g.personal
		var items = room.items if room != null and room.get("items") != null else null
		if tab == "pack":
			for k in Suits.PACK_ORDER:
				_piece_row("pack", k)
		else:
			for k in Suits.SET_ORDER:
				if cls >= 0 and int(Suits.SETS[k].cls) != cls:
					continue
				if tab == "sets":
					var sd: Dictionary = Suits.SETS[k]
					var price: float = items.set_missing_price(k) * items.markup("suitset") if items != null else Suits.set_price(k)
					var worn: bool = items != null and items.worn_set(k)
					var l: Label = g.ui.lbl("%s  %s %s · %s" % [str(sd.name), Suits.CLASS_NAMES[int(sd.cls)], Suits.TIER_NAMES[int(sd.tier)], str(sd.maker)], 8, Color(Suits.CLASS_COL[int(sd.cls)]))
					l.custom_minimum_size = Vector2(250, 0)
					var kk: String = k
					var b3: Button = g.ui.btn("Wearing" if worn else ("Wear" if price <= 0.0 else "%s CR" % g.fmt(price)), func():
						if items != null and items.buy_set(kk):
							g.audio.play("collect", Vector2.ZERO)
							_retint()
						rebuild(), worn or items == null or float(g.S.credits) < price)
					row([l, b3])
					box.add_child(g.ui.lbl("   " + str(sd.desc) + "  " + Suits.piece_text("torso", k), 7, g.ui.C_DIM))
				else:
					_piece_row(tab, k)
		box.add_child(HSeparator.new())
		box.add_child(g.ui.lbl("Now: health %d · armour %d%% · shield %d · speed %d%% · %d slots · %d + %d weapons" % [int(p.max_hp()), int(round(p.armour_cut() * 100.0)),
			int(p.max_shield()), int(round(p.suit_speed() * 100.0)), p.pack_slots(), p.equip_slots(), p.stow_slots()], 8, g.ui.C_TEXT))
		box.add_child(g.ui.btn("Done", close))

	func _retint():
		if room != null and room.get("vox") != null:
			g.personal.apply_tints(room.vox)

	func _piece_row(slot: String, k: String):
		var p = g.personal
		var pc: Dictionary = Suits.piece(slot, k)
		var owned: bool = p.owns(slot, k)
		var worn: bool = str(p.look().get(slot, "")) == k
		var price: float = float(pc.price)
		var l: Label = g.ui.lbl(str(pc.name), 8, Color(Suits.CLASS_COL[int(pc.cls)]))
		l.custom_minimum_size = Vector2(250, 0)
		var fits: bool = slot != "pack" or p.pack_fits(k)
		var b: Button = g.ui.btn("Wearing" if worn else ("Wear" if owned else "%s CR" % g.fmt(price)), func():
			if p.buy(slot, k):
				g.audio.play("collect", Vector2.ZERO)
				_retint()
			rebuild(), worn or (not owned and float(g.S.credits) < price) or (owned and not fits),
			"" if fits else "Needs a %s or heavier core" % Suits.CLASS_NAMES[int(pc.cls)].to_lower())
		row([l, b])
		box.add_child(g.ui.lbl("   " + Suits.piece_text(slot, k), 7, g.ui.C_DIM))

## On-foot contracts: legal (Contract Hub) or illegal (Back Room).
class Missions extends Base:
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
			heading("BACK ROOM", "Hidden sources. Big pay, and a crimestat if you take it.")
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
			box.add_child(g.ui.lbl("%s CR · %s · threat %s" % [g.fmt(float(mm.reward)), gr.place_name(mm), "■".repeat(int(mm.tier))], 8, g.ui.C_GOLD))
			box.add_child(g.ui.btn("Accept", func():
				if gr.accept(str(mm.id)):
					g.notify("Contract accepted: " + str(mm.name), Color("#8fe07a"))
				rebuild(), not act.is_empty()))
			box.add_child(HSeparator.new())
		box.add_child(g.ui.btn("Close", close))

## Security office on the concourse (v0.26): pay fines and settle warrants
## below prison level, turn yourself in, and see where you stand with every
## faction (law.gd, reputation.gd).
class LawDesk extends Base:
	func accent() -> Color:
		return Color("#3a8fd8")

	func rebuild():
		clear()
		var lw = g.law
		var rp = g.reputation
		var si: int = lw.here()
		heading("SECURITY OFFICE", "%s · %s space" % [str(g.universe.station_name(si)), str(g.universe.security_name(si))])
		if not lw.desk_here():
			box.add_child(g.ui.wrap_lbl("The desk is empty. Outer Rim freeports keep no records and take no fines: pay them at a lawful station.", 8, g.ui.C_DIM, 300))
		else:
			var owed: Array = lw.owed_systems()
			if owed.is_empty() and lw.max_wanted() < lw.PRISON_LEVEL:
				box.add_child(g.ui.lbl("Your record is clean.", 8, g.ui.C_GOOD))
			for s2 in owed:
				var k := int(s2)
				var parts: Array = []
				if lw.fines(k) > 0.0:
					parts.append("fines %s CR" % g.fmt(lw.fines(k)))
				if lw.wanted(k) > 0 and lw.wanted(k) < lw.PRISON_LEVEL:
					parts.append("warrant level %d: %s CR" % [lw.wanted(k), g.fmt(lw.settle_fee() * lw.wanted(k))])
				box.add_child(g.ui.lbl("%s: %s" % [str(g.galaxy.sys(k).name), ", ".join(parts)], 8, g.ui.C_TEXT))
			if not owed.is_empty():
				var lk: String = lw.pay_lock()
				box.add_child(g.ui.btn("Pay everything: %s CR" % g.fmt(lw.record_total()), func():
					lw.pay_record()
					rebuild(), lk != "", lk, 8))
		if lw.max_wanted() >= lw.PRISON_LEVEL:
			box.add_child(HSeparator.new())
			box.add_child(g.ui.lbl("WARRANT FOR ARREST · wanted %d" % lw.max_wanted(), 8, g.ui.C_BAD))
			box.add_child(g.ui.wrap_lbl("Prison-level crimes can't be paid off. Turn yourself in for a sentence cut by a quarter, or keep running: hunters are on your trail.", 8, g.ui.C_DIM, 300))
			box.add_child(g.ui.btn("Turn yourself in", func():
				if lw.surrender():
					close(), lw.surrender_lock() != "", lw.surrender_lock(), 8))
		box.add_child(HSeparator.new())
		box.add_child(g.ui.lbl("YOUR STANDING", 8, accent().lightened(0.4)))
		for k in rp.keys():
			var r: int = rp.rank(k)
			box.add_child(g.ui.lbl("%s: %s%s" % [rp.name_of(k), rp.RANKS[r], "  (crime stat caps it)" if rp.capped(k) else ""], 8, Color(rp.RANK_COL[r])))
		var dc: float = rp.discount()
		if dc > 0.0:
			box.add_child(g.ui.lbl("%d%% off at this station's shops and ship sales" % int(round(dc * 100.0)), 8, g.ui.C_GOOD))
		box.add_child(g.ui.btn("Close", close))
