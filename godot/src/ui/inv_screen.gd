extends RefCounted
## The inventory screen (UI overhaul stage 1, a gun game's loadout screen):
##
##   ARMOUR    helmet, core, legs and backpack stacked down the left
##   YOU       your character in the middle, wearing all of it, the gun you
##             have drawn in your hands; drag to turn round
##   GUNS      your ready guns as cards down the right: maker and rarity,
##             damage / rate / range / magazine, the key it's on
##   STATS     health, armour, shield, speed and pack space in a strip under
##             them, then the belt (health shots, grenades, food)
##
## Those three columns are one 3D scene (stage3d.gd): every piece and gun is
## its own model, standing in the glow of its rarity (tier()).
##
##   BACKPACK  a grid under all that where bigger things take more room:
##             a spare big gun 4x1, a sidearm 2x1, a core 2x2 ...
##   NEARBY    what's lying on the floor round you (floor_items.gd), or the
##             crate, body or body box you're searching
##
## Drag anything between them: a spare gun onto a gun card draws it, a suit
## piece onto its armour slot wears it, anything onto Nearby drops it (or
## puts it in the crate), anything from Nearby onto the backpack takes it.
## Click for a card or menu of actions; right-click does the first one.
##
## Built by win_inventory.gd (Ship > Inventory) and its LootPanel (crates and
## bodies on foot). build(box, after, width, loot) where loot is {} or the
## LootPanel's {title, sub, items, opts}.

const GunTricks := preload("res://src/onfoot/gun_tricks.gd")
const Style := preload("res://src/ui/ui_style.gd")
const GunMods := preload("res://src/onfoot/gun_mods.gd")
const GunFit := preload("res://src/ui/gun_fit.gd")
const Suits := preload("res://src/onfoot/suits.gd")
const CrateLoot := preload("res://src/onfoot/crate_loot.gd")
const SlotGrid := preload("res://src/ui/slot_grid.gd")
const Stage3D := preload("res://src/ui/stage3d.gd")

const SLOT_NAMES := {"helmet": "Helmet", "torso": "Core", "legs": "Legs", "pack": "Backpack"}
const SLOT_ICON := {"helmet": "helmet", "torso": "armour", "legs": "legs", "pack": "backpack"}
const SLOT_ORDER := ["helmet", "torso", "legs", "pack"]
## Shapes in the backpack grid: slots an item takes as w x h.
const SHAPE := {2: Vector2i(2, 1), 3: Vector2i(3, 1), 4: Vector2i(2, 2)}
const GUN_SHAPE := {"big": Vector2i(4, 1), "side": Vector2i(2, 1)}

var ui
var g
var sel := {}             # slot grid selections, kept across rebuilds
var after := Callable()
var loot := {}
var stage                 # the 3D scene (kept across rebuilds, so it moves smoothly)

var fit = null            # the attachments page, while it is open (gun_fit.gd)

## The attachments page in place of your gear, on this gun.
func open_fit(gd: Dictionary):
	fit = GunFit.new(g, gd, func():
		fit = null
		if after.is_valid():
			after.call_deferred())
	if after.is_valid():
		after.call_deferred()

func _init(owner_ui):
	ui = owner_ui
	g = owner_ui.g

# ------------------------------------------------------------------ build

func build(box: VBoxContainer, after_cb: Callable, width: float, loot_spec := {}):
	after = after_cb
	loot = loot_spec
	var lo = g.loadout
	var p = g.personal
	box.add_theme_constant_override("separation", 6)
	if fit != null:
		fit.build(box, after, width)
		return
	if not loot.is_empty():
		container_strip(box, width)
	if stage == null or not is_instance_valid(stage):
		stage = Stage3D.new(g)
		stage.over = _leads
	stage.begin()
	# ARMOUR | YOU | GUNS
	var big: int = p.big_slots()
	var eq: Array = lo.equipped()
	var nb: int = eq.filter(func(d): return p.gun_cls(lo.gun_key(d)) == "big").size()
	var none := eq.size() == nb                       # no sidearm
	var n := eq.size() + maxi(0, big - nb) + int(none)
	var tall := maxf(348.0 if g.touch else 396.0, 132.0 * n)
	var mid := HBoxContainer.new()
	mid.add_theme_constant_override("separation", 10)
	var side_w := clampf(width * 0.25, 200.0, 310.0)
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(side_w, 0)
	left.add_theme_constant_override("separation", 6)
	left.add_child(_cap("ARMOUR", Suits.CLASS_NAMES[p.suit_class()].to_lower()))
	for sl in SLOT_ORDER:
		left.add_child(armour_slot(sl, side_w, (tall - 18.0) * 0.25))
	mid.add_child(left)
	var you := Control.new()
	you.custom_minimum_size = Vector2(200, tall)
	you.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	you.tooltip_text = "Drag to turn"
	you.set_meta("inv_you", true)
	mid.add_child(you)
	stage.show_item("you", you, "", {"you": true, "lie": "up", "drag": true, "base": true, "stand": true, "room": 0.84, "off": Vector2(0, -8), "yaw": 0.35, "pitch": 0.16, "glow": Color(Style.NEON, 0.55)})
	var gun_w := clampf(width * 0.36, 260.0, 440.0)
	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(gun_w, 0)
	right.add_theme_constant_override("separation", 6)
	right.add_child(_cap("LOADOUT", p.carry_text()))
	var gh := (tall - 6.0 * (n - 1)) / n
	for i in range(eq.size()):
		right.add_child(gun_card(i, eq[i], gun_w, gh))
	for i in range(big - nb):
		right.add_child(empty_card("big", gun_w, gh))
	if none:
		right.add_child(empty_card("side", gun_w, gh))
	mid.add_child(right)
	stage.finish()
	box.add_child(Stage3D.under(stage, mid))
	# STATS and BELT
	stats_block(box, width)
	belt_grid(box, width)
	# BACKPACK | NEARBY
	var bot := HBoxContainer.new()
	bot.add_theme_constant_override("separation", 10)
	var near_w := clampf(width * 0.3, 260.0, 360.0)
	var pack_w := width - near_w - 10.0
	var pv := VBoxContainer.new()
	pv.custom_minimum_size = Vector2(pack_w, 0)
	pack_block(pv, pack_w)
	bot.add_child(pv)
	var nv := VBoxContainer.new()
	nv.custom_minimum_size = Vector2(near_w, 0)
	nv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nearby_block(nv, near_w)
	bot.add_child(nv)
	box.add_child(bot)
	var bt: String = lo.box_text()
	if bt != "":
		box.add_child(ui.lbl(bt + ": go back to that site and open it to get your gear back", 8, ui.C_GOLD))
	box.add_child(_hints())

func _cap(text: String, sub: String) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	var l: Label = ui.lbl(text, 8, ui.C_CYAN)
	l.add_theme_font_override("font", ui.ui_caps)
	h.add_child(l)
	if sub != "":
		h.add_child(ui.lbl(sub, 8, ui.C_DIM))
	return h

func _hints() -> Control:
	var c = g.controls
	var parts := ["Drag to move, equip or drop", "Right-click: first action", "%s drops the gun in your hands" % c.prompt("drop", "kb"), "%s picks up" % c.prompt("interact", "kb")]
	return ui.lbl("   ·   ".join(parts), 8, ui.C_DIM)

func _redo():
	if after.is_valid():
		after.call_deferred()
	g.ui.refresh()

## A glass panel; hot lights its keyline.
func _card_box(col: Color, hot := false) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.063, 0.161, 0.227, 0.6) if not hot else Color(0.1, 0.24, 0.32, 0.8)
	sb.border_color = Style.ACCENT if hot else Color(Style.NEON.lerp(col, 0.5), 0.55)
	sb.set_border_width_all(1)
	sb.set_content_margin_all(8)
	return sb

func _bar(frac: float, col: Color, w: float, h := 6.0) -> Control:
	var c := ColorRect.new()
	c.color = Color(0, 0, 0, 0.45)
	c.custom_minimum_size = Vector2(w, h)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var f := ColorRect.new()
	f.color = col
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f.anchor_right = clampf(frac, 0.02, 1.0)
	f.anchor_bottom = 1.0
	c.add_child(f)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return c

## A menu of actions under the mouse: [[text, cb, disabled, tip], ...].
func _menu(anchor: Control, acts: Array):
	if acts.is_empty():
		return
	var pm := PopupMenu.new()
	pm.theme = ui.theme_res
	for i in range(acts.size()):
		var a: Array = acts[i]
		var dis: bool = bool(a[2]) if a.size() > 2 else false
		var tip: String = str(a[3]) if a.size() > 3 else ""
		pm.add_item(str(a[0]) + (("  (%s)" % tip) if dis and tip != "" else ""), i)
		pm.set_item_disabled(i, dis)
	pm.id_pressed.connect(func(id: int):
		(acts[id][1] as Callable).call()
		_redo())
	pm.popup_hide.connect(pm.queue_free)
	anchor.add_child(pm)
	pm.popup(Rect2i(Vector2i(anchor.get_global_mouse_position()), Vector2i(10, 10)))

func _first(acts: Array):
	for a in acts:
		if not (bool(a[2]) if a.size() > 2 else false):
			(a[1] as Callable).call()
			_redo()
			return

## Make a control clickable: left opens the menu, right does the first.
func _clicks(c: Control, acts_fn: Callable):
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	c.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and not e.is_echo():
			if e.button_index == MOUSE_BUTTON_LEFT:
				_menu(c, acts_fn.call())
				c.accept_event()
			elif e.button_index == MOUSE_BUTTON_RIGHT:
				_first(acts_fn.call())
				c.accept_event())

# ------------------------------------------------------------------- guns

static var _maxes := {}

## The best value of a stat over every gun (bars are a share of it).
func _max(stat: String) -> float:
	if _maxes.is_empty():
		for k in g.personal.WEAPONS:
			var w: Dictionary = g.personal.WEAPONS[k]
			_maxes["dmg"] = maxf(float(_maxes.get("dmg", 1.0)), float(w.dmg) * float(w.get("pellets", 1)) * 1.55)
			_maxes["rate"] = maxf(float(_maxes.get("rate", 1.0)), float(w.rate))
			_maxes["range"] = maxf(float(_maxes.get("range", 1.0)), float(w.range))
			_maxes["mag"] = maxf(float(_maxes.get("mag", 1.0)), float(w.mag) * 1.3)
	return float(_maxes.get(stat, 1.0))

func gun_bars(box: Container, gd: Dictionary, w: float):
	var s: Dictionary = g.personal.gun_stats(gd)
	var dmg := float(s.dmg) * float(s.get("pellets", 1))
	var gr := GridContainer.new()
	gr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gr.columns = 3
	gr.add_theme_constant_override("h_separation", 6)
	gr.add_theme_constant_override("v_separation", -1)
	for r in [["Damage", dmg, "dmg", "%d" % int(round(dmg))], ["Rate", float(s.rate), "rate", "%.1f/s" % float(s.rate)],
			["Range", float(s.range), "range", "%d m" % int(float(s.range) / 10.0)], ["Rounds", float(s.mag), "mag", "%d" % int(s.mag)]]:
		gr.add_child(ui.lbl(str(r[0]), 8, ui.C_DIM))
		gr.add_child(_bar(float(r[1]) / _max(str(r[2])), ui.C_CYAN, maxf(20.0, w - 112.0), 4.0))
		var l: Label = ui.lbl(str(r[3]), 8, Color.WHITE)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		gr.add_child(l)
	box.add_child(gr)

## A name, its number and a bar under them.
func _gauge(name: String, val: String, frac: float, col: Color) -> Control:
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_END
	v.add_theme_constant_override("separation", 0)
	v.add_child(ui.lbl(name, 8, ui.C_DIM))
	v.add_child(ui.lbl(val, 8, Color.WHITE))
	v.add_child(_bar(frac, col, 20.0, 4.0))
	return v

## Lines from the armour cards to where each piece sits on you.
func _leads(ci: Control):
	if not stage.items.has("you"):
		return
	for sl in SLOT_ORDER:
		var it = stage.items.get("suit_" + sl)
		if it == null or not it.has("r") or not is_instance_valid(it.card):
			continue
		var p: Vector2 = stage.pin("you", {"helmet": Vector3(4, 5, 10), "torso": Vector3(4, 6, 1), "legs": Vector3(2, 4, -10), "pack": Vector3(-6, 5, 3)}[sl])
		var at = it.card
		var a: Vector2 = ci.get_global_transform().affine_inverse() * (at.global_position + Vector2(at.size.x, at.size.y * 0.5))
		var col := Color(it.glow, 0.55)
		var bend := Vector2(lerpf(a.x, p.x, 0.45), a.y)
		ci.draw_polyline(PackedVector2Array([a, bend, p]), col, 1.2, true)
		ci.draw_circle(p, 2.5, Color(it.glow, 0.9))

## How rare an item is, 0 to 3 (loadout.gd item keys), and its colour.
func tier(k: String) -> int:
	return clampi(CrateLoot.band_of(k), 0, 3)

func tier_col(k: String) -> Color:
	return Color(g.personal.RARITY_COL[tier(k)])

## A card over the 3D scene: clear glass, so the model behind it shows, with
## its edge in the item's colour (the scene draws the glow round it).
func _show_box(col: Color, hot := false) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.border_color = Color(col, 0.95 if hot else 0.55)
	sb.set_border_width_all(2 if hot else 1)
	sb.set_content_margin_all(8)
	return sb

func gun_card(i: int, gd: Dictionary, w: float, h: float) -> Control:
	var p = g.personal
	var lo = g.loadout
	var key: String = lo.gun_key(gd)
	var wp: Dictionary = p.WEAPONS.get(key, p.WEAPONS.pistol)
	var r := tier(GunMods.item_key(gd))
	var col := Color(p.RARITY_COL[r])
	var drawn := i == clampi(int(p.st().gun), 0, maxi(0, lo.equipped().size() - 1))
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", _show_box(col, drawn))
	pc.custom_minimum_size = Vector2(w, h)
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pc.set_meta("inv_gun", i)
	var over := Control.new()
	over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	over.clip_contents = false
	pc.add_child(over)
	var spot := Control.new()               # where its model hangs
	spot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spot.position = Vector2(w * 0.40, 12.0)
	spot.size = Vector2(w * 0.60 - 20.0, h - 44.0)
	over.add_child(spot)
	stage.show_item("gun%d" % i, spot, "vx_gun_" + key + GunMods.tag(gd), {"yaw": -0.42, "pitch": 0.2, "room": 0.98, "glow": col, "card": pc})
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 0)
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var nm: Label = ui.lbl(p.gun_name(gd), 8, Color.WHITE)
	nm.add_theme_font_override("font", ui.ui_bold)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm.clip_text = true
	top.add_child(nm)
	top.add_child(ui.lbl(("IN HAND  " if drawn else "") + "[%d]" % (i + 1), 8, ui.C_ACC if drawn else ui.C_DIM))
	v.add_child(top)
	v.add_child(ui.lbl("%s  ·  %s" % [str(wp.get("maker", "")), str(p.RARITY[r]).capitalize()], 8, col))
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(gap)
	var foot := HBoxContainer.new()
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gun_bars(foot, gd, w * 0.42)
	var push := Control.new()
	push.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	push.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foot.add_child(push)
	if not GunMods.places(key).is_empty():
		var bt: Button = ui.btn("Attachments", func(): open_fit(gd), false, "Sights, barrels and grips", 8)
		bt.size_flags_vertical = Control.SIZE_SHRINK_END
		bt.set_meta("fit", i)
		foot.add_child(bt)
	v.add_child(foot)
	pc.add_child(v)
	var trick := str(GunTricks.TRICKS.get(str(wp.get("trick", "")), ""))
	var names := GunMods.on(gd).map(func(m): return str(GunMods.MODS[m].name))
	pc.tooltip_text = "\n".join([p.gun_name(gd), trick, ", ".join(names), "In your hands" if drawn else ("On your back" if str(wp.get("cls", "big")) == "big" else "In your thigh holster")].filter(func(x): return x != ""))
	_clicks(pc, func(): return ready_acts(i))
	pc.set_drag_forwarding(func(_at): return _drag_preview(pc, {"inv": "ready", "i": i, "k": GunMods.item_key(gd)}, "gun", col),
		func(_at, d): return _accepts("ready", d), func(_at, d): _apply("ready", d, i))
	return pc

func empty_card(cls: String, w: float, h: float) -> Control:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", _show_box(ui.C_STEEL_LIGHT))
	pc.custom_minimum_size = Vector2(w, h)
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var ic := Style.icon_rect("gun", 4, ui.C_STEEL_LIGHT)
	ic.modulate = Color(1, 1, 1, 0.35)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(ic)
	var l: Label = ui.lbl("Empty %s slot" % ("big-gun" if cls == "big" else "sidearm"), 8, ui.C_DIM)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	pc.add_child(v)
	pc.set_drag_forwarding(Callable(), func(_at, d): return _accepts("ready", d), func(_at, d): _apply("ready", d, -1))
	return pc

func ready_acts(i: int) -> Array:
	var lo = g.loadout
	var p = g.personal
	var gr = g.gear
	var eq: Array = lo.equipped()
	if i >= eq.size():
		return []
	var gd: Dictionary = eq[i]
	var acts: Array = [["Take in hand", func(): p.st().gun = i, i == int(p.st().gun)]]
	var room: bool = lo.free_slots() >= lo.gun_slots(lo.gun_key(gd))
	acts.append(["Stow in backpack", func(): lo.stow_equipped(i), eq.size() <= 1 or not room,
		"one weapon always stays ready" if eq.size() <= 1 else ("" if room else "no room")])
	if lo.at_ship():
		var wall: bool = gr.rack().size() < int(gr.capacity().guns)
		acts.append(["Hang on the weapon wall", func(): gr.gun_to_ship(i), eq.size() <= 1 or not wall, "" if wall else "the wall is full"])
	var dl: String = g.dropped.drop_lock()
	acts.append(["Drop", func(): g.dropped.drop("gun:x", 1, {"from": "ready", "i": i}), eq.size() <= 1 or dl != "", "your last weapon" if eq.size() <= 1 else dl])
	return acts

# ----------------------------------------------------------------- armour

func armour_slot(sl: String, w: float, tall: float) -> Control:
	var p = g.personal
	var lo = g.loadout
	var key := str(p.look().get(sl, ""))
	var gear: bool = lo.is_gear(sl, key)
	var col: Color = tier_col("suit:%s:%s" % [sl, key]) if gear else ui.C_STEEL_LIGHT
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", _show_box(col))
	pc.custom_minimum_size = Vector2(w, tall)
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 8)
	var spot := Control.new()
	spot.custom_minimum_size = Vector2(tall * 0.95, 0)
	spot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(spot)
	if key != "":
		stage.show_item("suit_" + sl, spot, "%s:%s" % [sl, key], {"lie": "worn", "yaw": 0.45 if sl != "pack" else PI + 0.5, "pitch": 0.18, "room": 1.02, "glow": col, "card": pc})
	else:
		var ic := Style.icon_rect(SLOT_ICON[sl], 4, ui.C_STEEL_LIGHT)
		ic.modulate = Color(1, 1, 1, 0.35)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ic.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		spot.add_child(ic)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var nm: String = str(p.info(sl, key).get("name", key)) if key != "" else ("Flight suit" if sl == "torso" else "Empty")
	v.add_child(ui.lbl(SLOT_NAMES[sl].to_upper() + ("  ·  " + str(p.RARITY[tier("suit:%s:%s" % [sl, key])]).capitalize() if gear else ""), 8, col if gear else ui.C_DIM))
	var nl: Label = ui.lbl(nm, 8, Color.WHITE if key != "" else ui.C_DIM)
	nl.clip_text = true
	v.add_child(nl)
	v.add_child(ui.wrap_lbl(piece_line(sl, key), 8, ui.C_TEXT, w - tall * 0.95 - 28.0))
	h.add_child(v)
	pc.add_child(h)
	pc.set_meta("inv_slot", sl)
	_clicks(pc, func(): return armour_acts(sl))
	pc.set_drag_forwarding(func(_at): return _drag_preview(pc, {"inv": "armour", "sl": sl, "k": "suit:%s:%s" % [sl, key]}, SLOT_ICON[sl], col) if gear else null,
		func(_at, d): return _accepts("armour:" + sl, d), func(_at, d): _apply("armour:" + sl, d))
	return pc

func piece_line(sl: String, key: String) -> String:
	var p = g.personal
	if key == "":
		return {"helmet": "no shield", "pack": "no extra slots", "legs": "no pockets"}.get(sl, "no armour")
	var it: Dictionary = p.info(sl, key)
	var bits: Array = []
	if float(it.get("hp", 0.0)) > 0.0:
		bits.append("+%d health" % int(it.hp))
	if float(it.get("cut", 0.0)) > 0.0:
		bits.append("%d%% armour" % int(round(float(it.cut) * 100.0)))
	if float(it.get("shield", 0.0)) > 0.0:
		bits.append("shield %d" % int(it.shield))
	if sl == "pack" and Suits.is_pack(key):
		var pk: Dictionary = Suits.PACKS[key]
		bits.append("%d slots, %d big gun%s" % [int(pk.get("slots", 0)), int(pk.get("guns", 1)), "" if int(pk.get("guns", 1)) == 1 else "s"])
	if sl == "torso" and Suits.is_set(key):
		bits.append(str(Suits.perk_of(key).name))
	return ", ".join(bits) if not bits.is_empty() else "cosmetic"

func armour_acts(sl: String) -> Array:
	var p = g.personal
	var lo = g.loadout
	var key := str(p.look().get(sl, ""))
	if key == "" or (sl == "torso" and not lo.is_gear(sl, key) and key == ""):
		return []
	var acts: Array = [["Take off", func(): lo.take_off(sl), false]]
	if lo.is_gear(sl, key) and not lo.at_ship():
		var dl: String = g.dropped.drop_lock()
		acts.append(["Drop", func():
			if lo.take_off(sl):
				g.dropped.drop("suit:%s:%s" % [sl, key], 1), dl != "", dl])
	return acts

# ------------------------------------------------------------------ stats

func stats_block(v: VBoxContainer, w: float):
	var p = g.personal
	var lo = g.loadout
	var rows := [["Health", "%d" % int(p.max_hp()), p.max_hp() / 250.0, ui.C_GOOD],
		["Armour", "%d%%" % int(round(p.armour_cut() * 100.0)), p.armour_cut() / 0.6, Color("#4aa8ff")],
		["Shield", "%d" % int(p.max_shield()), p.max_shield() / 100.0, ui.C_CYAN],
		["Speed", "%d%%" % int(round(p.suit_speed() * 100.0)), p.suit_speed() / 1.2, ui.C_ACC],
		["Backpack", "%d / %d" % [lo.used(), lo.capacity()], float(lo.used()) / float(maxi(1, lo.capacity())), ui.C_DIM if lo.free_slots() >= 0 else ui.C_BAD]]
	var strip := HBoxContainer.new()
	strip.custom_minimum_size = Vector2(w, 0)
	strip.add_theme_constant_override("separation", 18)
	for r in rows:
		strip.add_child(_gauge(str(r[0]), str(r[1]), float(r[2]), r[3]))
	v.add_child(strip)

func belt_grid(v: VBoxContainer, w: float):
	var p = g.personal
	var gr = g.gear
	var at_ship: bool = g.loadout.at_ship()
	var meds := int(p.st().medpens)
	var nades := int(p.st().get("grenades", 0))
	var pouch: Dictionary = gr.st().pouch
	var tiles: Array = []
	var ghosts: Array = []
	for i in range(int(p.MEDPEN_MAX)):
		ghosts.append("medpen")
		if i < meds:
			tiles.append({"key": "m%d" % i, "kind": "med", "k": "medpen", "name": "Health shot", "col": Color("#8fe07a"), "icon": "medpen"})
	for i in range(int(p.grenade_max())):
		ghosts.append("grenade")
		if i < nades:
			tiles.append({"key": "g%d" % i, "kind": "nade", "k": "grenade", "name": "Frag grenade", "col": Color("#f6e3a6"), "icon": "grenade", "x": int(p.MEDPEN_MAX) + i, "y": 0})
	var fx := int(p.MEDPEN_MAX) + int(p.grenade_max())
	for k in pouch.keys():
		for j in range(int(pouch[k])):
			tiles.append({"key": "f%s%d" % [str(k), j], "kind": "food", "k": "food:" + str(k), "food": str(k), "name": str(p.FOODS.get(str(k), {}).get("name", k)), "col": Color("#f6e3a6"), "icon": "food", "tex": p.food_tex(str(k)), "x": fx, "y": 0})
			fx += 1
	for i in range(gr.POUCH_MAX):
		ghosts.append("food")
	var n := int(p.MEDPEN_MAX) + int(p.grenade_max()) + int(gr.POUCH_MAX)
	# stims, throwables and shield cells (boosts.gd) after them
	var bo = g.boosts
	var bx := n
	var gear: Array = bo.SUPPLIES + bo.local_nades()
	n += int(bo.STIM_MAX) + int(bo.EACH_MAX) * gear.size()
	for i in range(n - bx):
		ghosts.append("medpen" if i < int(bo.STIM_MAX) else "grenade")
	for k in bo.STIMS + bo.LOCAL_STIMS + bo.COOKED + gear:
		if k == bo.SUPPLIES[0]:
			bx = n - int(bo.EACH_MAX) * gear.size()
		for j in range(bo.count(k)):
			tiles.append({"key": "b%s%d" % [k, j], "kind": "boost", "k": "boost:" + k, "boost": k, "name": g.loadout.item_name("boost:" + k), "col": Color(str(bo.ITEMS[k].col)), "icon": "medpen", "tex": bo.tex(k), "x": bx, "y": 0})
			bx += 1
	# the medpens keep their own slots: place them by hand too
	for i in range(tiles.size()):
		if str(tiles[i].kind) == "med":
			tiles[i].x = i
			tiles[i].y = 0
	var cols := clampi(int(floor(w / 34.0)), 4, n)
	for t in tiles:
		var idx := int(t.x)
		t.x = idx % cols
		t.y = idx / cols
	SlotGrid.add(g, v, sel, "belt", {"cols": cols, "cells": n, "cell": 34.0, "tiles": tiles, "ghosts": ghosts,
		"drag": func(t): return {"inv": "belt", "k": str(t.k), "n": 1},
		"can_drop": func(d): return _accepts("belt", d), "drop": func(d): _apply("belt", d)}, func(t):
		var dl: String = g.dropped.drop_lock()
		var kk: String = t.k
		var acts: Array = []
		match str(t.kind):
			"med":
				acts.append(["Store 1 in the med station", func(): gr.med_to_ship(1), not at_ship or int(gr.st().medcab) >= int(gr.capacity().meds)])
			"boost":
				var bk: String = t.boost
				if g.boosts.is_stim(bk):
					var set_it: bool = g.boosts.ready_stim() == bk
					acts.append(["Ready for " + g.controls.label("stim"), func(): p.st()["stim"] = bk, set_it])
				elif bk != "cell":
					acts.append(["Ready to throw", func(): p.st()["nade"] = bk, g.boosts.nade() == bk])
			"food":
				var fk: String = t.food
				acts.append(["Eat", func(): gr.eat(fk), false])
				acts.append(["To fridge", func(): gr.food_to_ship(fk, 1), not at_ship or gr.count(gr.st().fridge) >= int(gr.capacity().food)])
		acts.append(["Drop", func(): g.dropped.drop(kk, 1), dl != "", dl])
		return {"sub": g.boosts.text(t.boost) if t.has("boost") else str(t.name), "acts": acts}, after, w)

# --------------------------------------------------------------- backpack

func pack_tiles() -> Array:
	var lo = g.loadout
	var p = g.personal
	var out: Array = []
	var sw: Array = lo.stowed()
	for i in range(sw.size()):
		var gd: Dictionary = sw[i]
		var key: String = lo.gun_key(gd)
		var sh: Vector2i = GUN_SHAPE.get(p.gun_cls(key), Vector2i(2, 1))
		out.append({"key": "s%d" % i, "i": i, "k": GunMods.item_key(gd), "spare": true, "name": p.gun_name(gd), "col": tier_col(GunMods.item_key(gd)), "tier": tier(GunMods.item_key(gd)),
			"icon": "gun", "tex": Style.gun_view(g, gd), "w": sh.x, "h": sh.y, "tip": "Spare gun · %d slots" % lo.gun_slots(key)})
	for t in SlotGrid.item_tiles(lo, lo.pack()):
		var sz: int = int(t.w)
		var sh2: Vector2i = SHAPE.get(sz, Vector2i(sz, 1))
		t.w = sh2.x
		t.h = sh2.y
		if str(t.k).get_slice(":", 0) in ["suit", "boost"] or lo.LOOT.has(str(t.k)):
			t.tier = tier(str(t.k))
			t.col = tier_col(str(t.k))
		out.append(t)
	# biggest first, so the grid packs tidily
	out.sort_custom(func(a, b): return int(a.w) * int(a.h) > int(b.w) * int(b.h))
	return out

func pack_block(v: VBoxContainer, w: float):
	var lo = g.loadout
	var p = g.personal
	var at_ship: bool = lo.at_ship()
	var market: bool = lo.at_market()
	var pk := str(p.look().get("pack", ""))
	v.add_child(_cap("BACKPACK", "%s  ·  %d / %d slots" % [str(p.info("pack", pk).get("name", "pockets only")) if pk != "" else "pockets only", lo.used(), lo.capacity()]))
	var cap := maxi(1, lo.capacity())
	var cols := clampi(int(floor(w / 46.0)), 4, 12)
	cols = mini(cols, maxi(4, cap))
	SlotGrid.add(g, v, sel, "pack", {"cols": cols, "cells": cap, "cell": 46.0, "tiles": pack_tiles(),
		"drag": func(t): return {"inv": "spare", "i": int(t.i), "k": str(t.k)} if t.get("spare", false) else {"inv": "pack", "k": str(t.k), "n": int(t.n)},
		"can_drop": func(d): return _accepts("pack", d), "drop": func(d): _apply("pack", d)}, func(t):
		var dl: String = g.dropped.drop_lock()
		if t.get("spare", false):
			var gi: int = t.i
			var acts: Array = [["Draw", func(): lo.draw_stowed(gi), false]]
			if at_ship:
				acts.append(["Hang on the weapon wall", func():
					g.gear.rack().append(lo.stowed()[gi])
					lo.stowed().remove_at(gi), g.gear.rack().size() >= int(g.gear.capacity().guns)])
			acts.append(["Drop", func(): g.dropped.drop("gun:x", 1, {"from": "stowed", "i": gi}), dl != "", dl])
			if not loot.is_empty():
				acts.append(["Put in the container", func():
					var gd: Dictionary = lo.stowed()[gi]
					lo.stowed().remove_at(gi)
					(loot.items as Array).append({"k": GunMods.item_key(gd), "n": 1}), false])
			return {"sub": str(t.tip), "acts": acts}
		var k: String = t.k
		var n: int = t.n
		var acts2: Array = []
		if k.begins_with("suit:"):
			var sl := k.split(":")[1]
			acts2.append(["Wear", func(): lo.wear_from_pack(k), sl == "pack" and not p.pack_fits(k.split(":")[2]), "Needs a heavier core" if sl == "pack" else ""])
		if at_ship and not k.begins_with("mag:"):
			acts2.append(["To lockers", func(): lo.unload(k, n), false])
		if market and lo.value_of(k) > 0.0:
			acts2.append(["Sell %s" % g.fmt(lo.value_of(k) * n), func(): lo.sell(k, n, false), false])
		acts2.append(["Drop", func(): g.dropped.drop(k, n), dl != "", dl])
		if not loot.is_empty():
			acts2.append(["Put in the container", func(): lo.drop_into(loot.items, k, n), false])
		var sz: int = lo.slots_for(k, n)
		return {"sub": "%d slot%s%s" % [sz, "" if sz == 1 else "s", ("  ·  worth %s CR each" % g.fmt(lo.value_of(k))) if lo.value_of(k) > 0.0 else ""], "acts": acts2}, after, w)
	var row: Array = []
	if at_ship and not lo.pack().is_empty():
		row.append(_btn("Everything to the lockers", func(): lo.unload_all()))
	if market and lo.sell_value() > 0.0:
		row.append(_btn("Sell all valuables (%s CR)" % g.fmt(lo.sell_value()), func(): lo.sell_all()))
	if not row.is_empty():
		v.add_child(ui.hbox(row))
	elif lo.pack().is_empty() and lo.stowed().is_empty():
		v.add_child(ui.lbl("Empty. Loot crates and downed enemies; spare guns and armour ride here.", 8, ui.C_DIM))

func _btn(text: String, cb: Callable, disabled := false, tip := "") -> Button:
	return ui.btn(text, func():
		cb.call()
		_redo(), disabled, tip)

# ----------------------------------------------------------------- nearby

func _row(it_name: String, col: Color, icon: String, right: Control, data, tip := "") -> Control:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(col.r, col.g, col.b, 0.1)
	sb.border_color = Color(col.r, col.g, col.b, 0.45)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(3)
	sb.set_content_margin_all(4)
	pc.add_theme_stylebox_override("panel", sb)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	var ic := Style.icon_rect(icon, 2, col)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(ic)
	var l: Label = ui.lbl(it_name, 8, Color.WHITE)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.clip_text = true
	h.add_child(l)
	if right != null:
		h.add_child(right)
	pc.add_child(h)
	pc.tooltip_text = tip
	pc.mouse_filter = Control.MOUSE_FILTER_STOP
	if data != null:
		pc.set_drag_forwarding(func(_at): return _drag_preview(pc, data, icon, col), Callable(), Callable())
	return pc

## A drop zone: a panel that takes what you drag onto it.
func _zone(target: String, w: float, accent: Color) -> PanelContainer:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.05, 0.09, 0.85)
	sb.border_color = Color(accent.r, accent.g, accent.b, 0.55)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.set_content_margin_all(8)
	pc.add_theme_stylebox_override("panel", sb)
	pc.custom_minimum_size = Vector2(w, 120)
	pc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pc.set_drag_forwarding(Callable(), func(_at, d): return _accepts(target, d), func(_at, d): _apply(target, d))
	return pc

func nearby_block(v: VBoxContainer, w: float):
	var fl = g.dropped
	var dl: String = fl.drop_lock()
	v.add_child(_cap("NEARBY", "on the floor" if dl == "" else ""))
	var zone := _zone("floor", w, ui.C_CYAN)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 3)
	zone.add_child(list)
	v.add_child(zone)
	if dl != "":
		list.add_child(ui.wrap_lbl(dl + ".", 8, ui.C_DIM, w - 20.0))
		return
	var items: Array = fl.around()
	for it in items:
		var why: String = fl.take_lock(it)
		var k := str(it.k)
		var b: Button = ui.btn("Take", func():
			fl.take(it)
			_redo(), why != "", why)
		list.add_child(_row(fl.name_of(it), g.loadout.item_col(k), SlotGrid.icon_for(k), b, {"inv": "floor", "it": it, "k": k}, why))
	if items.is_empty():
		list.add_child(ui.wrap_lbl("Nothing on the floor here. Drag anything onto this panel to drop it; it stays until you leave (for good on your ship and at your base).", 8, ui.C_DIM, w - 20.0))

## The crate, body or body box you're searching, across the top: a card
## per item with its Take button; drag them down onto your gear, or your
## things up into it.
func container_strip(v: VBoxContainer, w: float):
	var lo = g.loadout
	var items: Array = loot.get("items", [])
	var opts: Dictionary = loot.get("opts", {})
	lo.tidy(items)
	var accent := Color("#f6e3a6")
	v.add_child(_cap(str(loot.get("title", "CONTAINER")), str(loot.get("sub", ""))))
	var zone := _zone("loot", w, accent)
	zone.custom_minimum_size = Vector2(w, 0)
	zone.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	zone.add_child(col)
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 6)
	flow.add_theme_constant_override("v_separation", 6)
	col.add_child(flow)
	var tagged: Array = opts.get("tagged", [])
	for e in items:
		var k := str(e.k)
		var n := int(e.n)
		var ic: Color = lo.item_col(k)
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _card_box(ic, true))
		card.custom_minimum_size = Vector2(180, 0)
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 2)
		var art := TextureRect.new()
		art.custom_minimum_size = Vector2(160, 56)
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var gt: Texture2D = Style.gun_view(g, GunMods.from_item(k)) if lo.kind_of(k) == "gun" else null
		art.texture = gt if gt != null else Style.icon(SlotGrid.icon_for(k), ic, 4)
		cv.add_child(art)
		var nm: String = ("%d CR" % n) if k == "cr" else lo.item_name(k) + (" x%d" % n if n > 1 else "")
		var nl: Label = ui.lbl(nm, 8, Color.WHITE)
		nl.clip_text = true
		cv.add_child(nl)
		var bn := CrateLoot.band_of(k)
		var worth: float = lo.value_of(k) * n
		if not lo.kind_of(k) in ["cr", "cargo"]:
			cv.add_child(ui.lbl(str(g.personal.RARITY[bn]).capitalize() + (" · sells for %s CR" % g.fmt(worth) if worth > 0.0 else ""), 8, Color(g.personal.RARITY_COL[bn])))
		var b: Button
		if lo.kind_of(k) == "cargo":
			var is_tagged: bool = tagged.has(e)
			var cb: Callable = opts.get("on_tag", func(_x): pass)
			b = ui.btn("Tagged" if is_tagged else "Tag for robots", func():
				cb.call(e)
				_redo(), is_tagged or not opts.has("on_tag"))
		else:
			var why: String = lo.take_lock(k, 1)
			b = ui.btn("Take", func():
				lo.take(e)
				g.audio.play("collect", Vector2.ZERO, -6.0)
				_redo(), why != "", why)
			card.tooltip_text = why
			card.mouse_filter = Control.MOUSE_FILTER_STOP
			card.set_drag_forwarding(func(_at): return _drag_preview(card, {"inv": "loot", "e": e, "k": k}, SlotGrid.icon_for(k), ic), Callable(), Callable())
		cv.add_child(b)
		card.add_child(cv)
		flow.add_child(card)
	if items.is_empty():
		flow.add_child(ui.lbl("Empty. Drag your own things here to leave them.", 8, ui.C_DIM))
	var row: Array = []
	if opts.has("box"):
		row.append(_btn("Put it all back on", func():
			var got: Array = lo.recover(opts.box)
			if not got.is_empty():
				g.notify("Recovered: " + ", ".join(got.slice(0, 5)), Color("#8fe07a"))))
	row.append(_btn("Take all", func():
		var got: Array = lo.take_all(items)
		if not got.is_empty():
			g.audio.play("collect", Vector2.ZERO)
			g.notify("Took: " + ", ".join(got.slice(0, 5)), Color("#f6e3a6")), items.is_empty()))
	col.add_child(ui.hbox(row))
	v.add_child(zone)

# ------------------------------------------------------------ drag and drop

func _drag_preview(c: Control, data: Dictionary, icon: String, col: Color):
	var pv := TextureRect.new()
	pv.texture = Style.icon(icon, col, 3)
	pv.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pv.size = Vector2(48, 48)
	pv.modulate = Color(1, 1, 1, 0.85)
	c.set_drag_preview(pv)
	return data

## Whether target takes what's being dragged. Targets: "ready" (a gun card),
## "armour:<slot>", "pack", "belt", "floor" (Nearby), "loot" (the container).
func _accepts(target: String, d) -> bool:
	if not d is Dictionary or not d.has("inv"):
		return false
	var src := str(d.inv)
	var k := str(d.get("k", ""))
	var kind: String = g.loadout.kind_of(k)
	if target == src and target != "armour":
		return target == "ready" or false
	match target:
		"ready":
			return kind == "gun" and src in ["spare", "floor", "loot", "ready"]
		"pack":
			return src in ["ready", "armour", "floor", "loot"]
		"belt":
			return src in ["floor", "loot"] and kind in ["medpen", "grenade", "food", "boost"]
		"floor":
			return src in ["ready", "spare", "pack", "belt", "armour"] and g.dropped.drop_lock() == "" and not (src == "armour" and g.loadout.at_ship())
		"loot":
			return src in ["pack", "spare"] and not loot.is_empty()
	if target.begins_with("armour:"):
		var sl := target.substr(7)
		return kind == "suit" and k.split(":").size() > 2 and k.split(":")[1] == sl and src in ["pack", "floor", "loot"]
	return false

func _take_in(d: Dictionary) -> int:
	match str(d.inv):
		"floor":
			return g.dropped.take(d.it)
		"loot":
			var got: int = g.loadout.take(d.e)
			g.loadout.tidy(loot.get("items", []))
			return got
	return 0

func _apply(target: String, d: Dictionary, slot := -1):
	var lo = g.loadout
	var src := str(d.inv)
	var k := str(d.get("k", ""))
	match target:
		"ready":
			if src == "spare":
				lo.draw_stowed(int(d.i))
			elif src == "ready":
				# swap two ready guns' places (keys)
				var eq: Array = lo.equipped()
				var a := int(d.i)
				if slot >= 0 and a != slot and a < eq.size() and slot < eq.size():
					var t = eq[a]
					eq[a] = eq[slot]
					eq[slot] = t
					lo.sort_ready()
			else:
				_take_in(d)
		"pack":
			match src:
				"ready":
					lo.stow_equipped(int(d.i))
				"armour":
					lo.take_off(str(d.sl))
				_:
					_take_in(d)
		"belt":
			_take_in(d)
		"floor":
			match src:
				"ready":
					g.dropped.drop("gun:x", 1, {"from": "ready", "i": int(d.i)})
				"spare":
					g.dropped.drop("gun:x", 1, {"from": "stowed", "i": int(d.i)})
				"armour":
					if lo.take_off(str(d.sl)):
						g.dropped.drop(k, 1)
				_:
					g.dropped.drop(k, int(d.get("n", 1)))
		"loot":
			if src == "spare":
				var gd: Dictionary = lo.stowed()[int(d.i)]
				lo.stowed().remove_at(int(d.i))
				(loot.items as Array).append({"k": GunMods.item_key(gd), "n": 1})
			else:
				lo.drop_into(loot.items, k, int(d.get("n", 1)))
	if target.begins_with("armour:"):
		if src == "pack":
			lo.wear_from_pack(k)
		elif _take_in(d) > 0:
			lo.wear_from_pack(k)
	_redo()
