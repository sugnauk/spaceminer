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
		["helmet", "Helmet"], ["helmet_col", "Helmet colour"], ["torso", "Armour / clothes"], ["torso_col", "Armour colour"], ["suit_col", "Suit colour"]]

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
			"helmet":
				return str(p.HELMETS.get(str(v), {}).get("name", "None")) if str(v) != "" else "None"
			"torso":
				return str(p.TORSO.get(str(v), {}).get("name", "Flight suit")) if str(v) != "" else "Flight suit"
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
