extends RefCounted
## Inventory (v0.24, slot grids since v0.86): your body slots, the ship's storage and the cargo
## hold's crate grid, with buttons to move personal items between your body
## and the ship (and goods into and out of a hidden hold on hulls that have
## one). Shown as the Ship window's Inventory tab, and as a side panel when
## you use storage or the cargo bay aboard your docked ship (SidePanel).

const Style := preload("res://src/ui/ui_style.gd")
const Suits := preload("res://src/onfoot/suits.gd")
const SlotGrid := preload("res://src/ui/slot_grid.gd")

var ui
var g

func _init(owner_ui):
	ui = owner_ui
	g = owner_ui.g

## Which section a fitting opens on.
static func focus_for(what: String) -> String:
	match what:
		"cargo", "hold":
			return "hold"
		"tiny_locker", "locker", "wall", "stand", "fridge", "med_station", "galley":
			return "storage"
	return "body"

## Fill a box with the inventory. after: called after any move (the panel
## rebuilds itself; the main window refreshes through ui.btn).
func build(box: VBoxContainer, focus := "", after := Callable(), width := 760.0):
	var order: Array = ["body", "storage", "hold"]
	if focus != "" and order.has(focus):
		order.erase(focus)
		order.push_front(focus)
	for sec in order:
		match sec:
			"body":
				build_body(box, after, width)
			"storage":
				build_storage(box, after, width)
			"hold":
				build_hold(box, after, width)

## Selected slot per grid (grid id -> tile key), kept across rebuilds.
var sel := {}

func _grid(box: VBoxContainer, id: String, spec: Dictionary, actions: Callable, after: Callable, width: float) -> Control:
	return SlotGrid.add(g, box, sel, id, spec, actions, after, minf(width, 520.0))

func _caption(box: VBoxContainer, text: String, col: Color = Color(-1, 0, 0)):
	box.add_child(ui.lbl(text, 8, ui.C_CYAN if col.r < 0.0 else col))

func _rcol(gd: Dictionary) -> Color:
	return Color(g.personal.RARITY_COL[clampi(int(gd.get("r", 0)), 0, 3)])

func food_name(k: String) -> String:
	return str(g.personal.FOODS.get(k, {}).get("name", k))

# -------------------------------------------------------------------- body

## v0.35: your suit (helmet, core, legs, backpack), weapon loadout and
## stowed weapons, belt and pouch, and the inventory slots your suit gives.
## v0.86: each is a slot grid (slot_grid.gd).
func build_body(box: VBoxContainer, after: Callable, width: float):
	var p = g.personal
	var gr = g.gear
	var lo = g.loadout
	var at_ship: bool = lo.at_ship()
	var cls: int = p.suit_class()
	box.add_child(ui.header("Your suit  //  %s" % Suits.CLASS_NAMES[cls].to_upper()))
	box.add_child(ui.wrap_lbl("Health %d · armour %d%% · shield %d · speed %d%% · carries %s · %d inventory slots" % [
		int(p.max_hp()), int(round(p.armour_cut() * 100.0)), int(p.max_shield()), int(round(p.suit_speed() * 100.0)),
		p.carry_text(), lo.capacity()], 8, Color(Suits.CLASS_COL[cls]), width))
	# suit slots: helmet, core, legs, backpack
	var lk: Dictionary = p.look()
	var suit_tiles: Array = []
	var names := {"helmet": "Helmet", "torso": "Core", "legs": "Legs", "pack": "Backpack"}
	var order := ["helmet", "torso", "legs", "pack"]
	for i in range(order.size()):
		var sl: String = order[i]
		var key := str(lk.get(sl, ""))
		if key == "" and sl != "torso":
			continue
		var nm := str(p.info(sl, key).get("name", key)) if key != "" else "Flight suit"
		var col: Color = Color(Suits.CLASS_COL[p.piece_class(sl, key)]) if lo.is_gear(sl, key) else ui.C_TEXT
		suit_tiles.append({"key": "suit:" + sl, "sl": sl, "worn": key, "name": nm, "col": col, "icon": SlotGrid.icon_for("suit:" + sl), "x": i, "y": 0})
	_caption(box, "SUIT")
	_grid(box, "suit", {"cols": 4, "cells": 4, "tiles": suit_tiles, "ghosts": ["helmet", "armour", "legs", "backpack"]}, func(t):
		var sl2: String = t.sl
		return {"sub": "%s slot · %s" % [names[sl2], "Into your ship's storage" if at_ship else "Into your inventory"],
			"acts": [["Take off", func(): lo.take_off(sl2), str(t.worn) == ""]]}, after, width)
	# weapons: ready slots (big guns on your back, then the sidearm), then
	# spare guns riding in your inventory
	var guns: Array = lo.equipped()
	var stow: Array = lo.stowed()
	var ne: int = p.equip_slots()
	var ns: int = stow.size()
	_caption(box, "WEAPONS  %d big + %d sidearm ready of %s  ·  %d spare in your inventory" % [lo.ready_of("big"), lo.ready_of("side"), p.carry_text(), ns])
	var room_wall: bool = gr.rack().size() < int(gr.capacity().guns)
	var drawn := clampi(int(p.st().gun), 0, maxi(0, guns.size() - 1))
	var wt: Array = []
	for i in range(guns.size()):
		var big_i: bool = p.gun_cls(str(guns[i].key)) == "big"
		wt.append({"key": "d%d" % i, "i": i, "stowed": false, "name": p.gun_name(guns[i]), "col": _rcol(guns[i]), "icon": "gun", "x": i, "y": 0,
			"tip": ("In your hands" if i == drawn else ("On your back" if big_i else "In your thigh holster")) + " (key %d)" % (i + 1)})
	for i in range(stow.size()):
		wt.append({"key": "s%d" % i, "i": i, "stowed": true, "name": p.gun_name(stow[i]), "col": _rcol(stow[i]), "icon": "gun", "x": ne + i, "y": 0,
			"tip": "Spare, in your inventory (%d slots)" % lo.gun_slots(str(stow[i].key))})
	var wg: Array = []
	for i in range(ne + ns):
		wg.append("gun")
	_grid(box, "guns", {"cols": maxi(1, ne + ns), "cells": ne + ns, "tiles": wt, "ghosts": wg}, func(t):
		var gi: int = t.i
		var acts: Array = []
		if not t.stowed:
			var room: bool = lo.free_slots() >= lo.gun_slots(str(guns[gi].key))
			acts.append(["Stow", func(): lo.stow_equipped(gi), guns.size() <= 1 or not room,
				"One weapon always stays ready" if guns.size() <= 1 else ("" if room else "No room in your inventory")])
			if at_ship:
				acts.append(["Hang on the wall", func(): gr.gun_to_ship(gi), guns.size() <= 1 or not room_wall,
					"Your last weapon stays on you" if guns.size() <= 1 else ("" if room_wall else "The weapon wall is full")])
		else:
			acts.append(["Draw", func(): lo.draw_stowed(gi), false])
			if at_ship:
				acts.append(["Hang on the wall", func():
					gr.rack().append(stow[gi])
					stow.remove_at(gi), not room_wall])
		return {"sub": t.tip, "acts": acts}, after, width)
	# belt: medpens, then the food pouch, one slot each
	var meds := int(p.st().medpens)
	var pouch: Dictionary = gr.st().pouch
	_caption(box, "MEDPEN BELT  %d / %d  ·  FOOD POUCH  %d / %d" % [meds, int(p.MEDPEN_MAX), gr.count(pouch), gr.POUCH_MAX])
	var bt: Array = []
	var bg: Array = []
	for i in range(int(p.MEDPEN_MAX)):
		bg.append("medpen")
		if i < meds:
			bt.append({"key": "m%d" % i, "kind": "med", "name": "Health shot", "col": Color("#8fe07a"), "icon": "medpen", "x": i, "y": 0})
	var fx := int(p.MEDPEN_MAX)
	for k in pouch.keys():
		for j in range(int(pouch[k])):
			bt.append({"key": "f%s%d" % [str(k), j], "kind": "food", "food": str(k), "name": food_name(str(k)), "col": Color("#ffb347"), "icon": "food", "x": fx, "y": 0})
			fx += 1
	for i in range(gr.POUCH_MAX):
		bg.append("food")
	_grid(box, "belt", {"cols": int(p.MEDPEN_MAX) + gr.POUCH_MAX, "cells": int(p.MEDPEN_MAX) + gr.POUCH_MAX, "tiles": bt, "ghosts": bg}, func(t):
		if t.kind == "med":
			return {"sub": "Medpen belt", "acts": [["Store 1 in the med station", func(): gr.med_to_ship(1), not at_ship or int(gr.st().medcab) >= int(gr.capacity().meds)]]}
		var fk: String = t.food
		return {"sub": "Food pouch", "acts": [["Eat", func(): gr.eat(fk), false], ["To fridge", func(): gr.food_to_ship(fk, 1), not at_ship or gr.count(gr.st().fridge) >= int(gr.capacity().food)]]}, after, width)
	build_pack(box, after, width)

## The inventory slots and what's in them.
func build_pack(box: VBoxContainer, after: Callable, width: float):
	var lo = g.loadout
	var at_ship: bool = lo.at_ship()
	var market: bool = lo.at_market()
	_caption(box, "INVENTORY  %d / %d slots" % [lo.used(), lo.capacity()], ui.C_CYAN if lo.free_slots() >= 0 else ui.C_BAD)
	_grid(box, "pack", {"cells": lo.capacity(), "tiles": SlotGrid.item_tiles(lo, lo.pack())}, func(t):
		var k: String = t.k
		var n: int = t.n
		var acts: Array = []
		if k.begins_with("suit:"):
			var sl := k.split(":")[1]
			acts.append(["Wear", func(): lo.wear_from_pack(k), sl == "pack" and not g.personal.pack_fits(k.split(":")[2]), "Needs a heavier core" if sl == "pack" else ""])
		if at_ship and not k.begins_with("mag:"):
			acts.append(["To lockers", func(): lo.unload(k, n), false])
		if market and lo.value_of(k) > 0.0:
			acts.append(["Sell %s" % g.fmt(lo.value_of(k) * n), func(): lo.sell(k, n, false), false])
		var sz: int = lo.slots_for(k, n)
		return {"sub": "%d slot%s%s" % [sz, "" if sz == 1 else "s", ("  ·  worth %s CR each" % g.fmt(lo.value_of(k))) if lo.value_of(k) > 0.0 else ""], "acts": acts}, after, width)
	if lo.pack().is_empty():
		box.add_child(ui.lbl("Empty. Loot crates and downed enemies on contract sites; armour you find rides here.", 8, ui.C_DIM))
	else:
		box.add_child(ui.lbl("Click a slot for its card; right-click (or shift-click) does its first action.", 8, ui.C_DIM))
		var bs3: Array = []
		if at_ship:
			bs3.append(_btn("Everything to the lockers", func(): lo.unload_all(), after))
		if market and lo.sell_value() > 0.0:
			bs3.append(_btn("Sell all valuables (%s CR)" % g.fmt(lo.sell_value()), func(): lo.sell_all(), after))
		if not bs3.is_empty():
			box.add_child(ui.hbox(bs3))
		elif not at_ship:
			box.add_child(ui.lbl("Put loot in your ship's lockers once you're back aboard, or sell valuables at a station.", 8, ui.C_DIM))
	var bt: String = lo.box_text()
	if bt != "":
		box.add_child(ui.lbl(bt + ": go back to that site and open it to get your gear back", 8, ui.C_GOLD))

func _btn(text: String, cb: Callable, after: Callable, disabled := false, tip := "") -> Button:
	return ui.btn(text, func():
		cb.call()
		if after.is_valid():
			after.call_deferred(), disabled, tip)

# ----------------------------------------------------------------- storage

func build_storage(box: VBoxContainer, after: Callable, width: float):
	var p = g.personal
	var gr = g.gear
	var lo = g.loadout
	var cap: Dictionary = gr.capacity()
	var h: Dictionary = g.db.hull(int(g.S.hull_id))
	var at_ship: bool = lo.at_ship()
	var aboard := "" if at_ship else "Only aboard your ship"
	box.add_child(ui.header("Ship storage  //  " + str(h.name)))
	var gear_txt := str(h.get("gear", "")) if h.get("gear") != null else ""
	box.add_child(ui.wrap_lbl("%s. Weapon wall %d, fridge %d, med station %d, armour stands %d, lockers %d.%s" % [str(h.get("role", "")), int(cap.guns), int(cap.food), int(cap.meds), int(cap.stands), int(cap.lockers), ("  " + gear_txt + ".") if gear_txt != "" else ""], 8, ui.C_DIM, width))
	# weapon wall
	var rk: Array = gr.rack()
	_caption(box, "WEAPON WALL  %d / %d" % [rk.size(), int(cap.guns)])
	var rt: Array = []
	var rg: Array = []
	for i in range(rk.size()):
		rt.append({"key": "w%d" % i, "i": i, "name": p.gun_name(rk[i]), "col": _rcol(rk[i]), "icon": "gun"})
	for i in range(int(cap.guns)):
		rg.append("gun")
	_grid(box, "wall", {"cells": maxi(1, int(cap.guns)), "tiles": rt, "ghosts": rg}, func(t):
		var ri: int = t.i
		var full_body: bool = not lo.can_carry(str(rk[ri].get("key", "pistol")))
		return {"sub": "On the weapon wall", "acts": [["Take", func(): gr.gun_to_body(ri), full_body or not at_ship,
			("You carry %s, and your inventory has no room for a spare" % p.carry_text()) if full_body else aboard]]}, after, width)
	# armour stands and lockers
	var pieces: Array = gr.stored_pieces()
	_caption(box, "ARMOUR STANDS AND LOCKERS")
	var pt: Array = []
	var stand := 0
	for i in range(pieces.size()):
		var sl: String = pieces[i][0]
		var k: String = pieces[i][1]
		var where: String = {"helmet": "Helmet shelf"}.get(sl, "Locker")
		if sl == "torso" and lo.is_gear(sl, k):
			stand += 1
			where = "Stand %d" % stand if stand <= int(cap.stands) else "Locker"
		var col: Color = Color(Suits.CLASS_COL[p.piece_class(sl, k)]) if lo.is_gear(sl, k) else ui.C_TEXT
		pt.append({"key": "a%s:%s" % [sl, k], "sl": sl, "k": k, "where": where, "name": str(p.info(sl, k).get("name", k)), "col": col, "icon": SlotGrid.icon_for("suit:" + sl)})
	_grid(box, "stands", {"cells": maxi(int(cap.stands) + int(cap.lockers), pieces.size()), "tiles": pt, "ghosts": _repeat("armour", int(cap.stands))}, func(t):
		var sl3: String = t.sl
		var k3: String = t.k
		return {"sub": str(t.where), "acts": [["Wear", func(): gr.wear_stored(sl3, k3), not at_ship, aboard]]}, after, width)
	if pieces.is_empty():
		box.add_child(ui.lbl("Nothing stored. Suit pieces, clothes and helmets you take off are kept here.", 8, ui.C_DIM))
	# valuables locker
	var lk2: Dictionary = lo.locker()
	_caption(box, "VALUABLES LOCKER  %d / %d" % [lo.locker_used(), lo.locker_cap()])
	var li: Array = []
	for k in lk2.keys():
		li.append({"k": str(k), "n": int(lk2[k])})
	var lt: Array = SlotGrid.item_tiles(lo, li, "lk:")
	_grid(box, "locker", {"cells": _row_cells(lt.size(), width), "tiles": lt}, func(t):
		var vk: String = t.k
		var vn: int = t.n
		var acts: Array = [["Take", func(): lo.from_locker(vk, vn), not at_ship or lo.room_for(vk) <= 0, aboard if not at_ship else ("No room in your inventory" if lo.room_for(vk) <= 0 else "")]]
		if lo.at_market():
			acts.append(["Sell", func(): lo.sell(vk, vn), false])
		return {"sub": "In the valuables locker", "acts": acts}, after, width)
	# fridge, one slot a pack
	var fr: Dictionary = gr.st().fridge
	_caption(box, "FRIDGE  %d / %d" % [gr.count(fr), int(cap.food)])
	if int(cap.food) <= 0:
		box.add_child(ui.lbl("No fridge aboard this hull.", 8, ui.C_DIM))
	else:
		var ft: Array = []
		for k in fr.keys():
			for j in range(int(fr[k])):
				ft.append({"key": "fr%s%d" % [str(k), j], "food": str(k), "name": food_name(str(k)), "col": Color("#ffb347"), "icon": "food"})
		_grid(box, "fridge", {"cells": int(cap.food), "tiles": ft, "ghosts": _repeat("food", int(cap.food))}, func(t):
			var fk: String = t.food
			return {"sub": "In the fridge", "acts": [["Eat", func(): gr.eat(fk), false], ["Take", func(): gr.food_to_body(fk, 1), gr.count(gr.st().pouch) >= gr.POUCH_MAX, "Your food pouch is full" if gr.count(gr.st().pouch) >= gr.POUCH_MAX else ""]]}, after, width)
	# med station
	var mc := int(gr.st().medcab)
	_caption(box, "MED STATION  %d / %d" % [mc, int(cap.meds)])
	if int(cap.meds) > 0:
		var mt: Array = []
		for i in range(mc):
			mt.append({"key": "mc%d" % i, "name": "Health shot", "col": Color("#8fe07a"), "icon": "medpen"})
		_grid(box, "medcab", {"cells": maxi(int(cap.meds), mc), "tiles": mt, "ghosts": _repeat("medpen", int(cap.meds))}, func(_t):
			return {"sub": "In the med station", "acts": [["Take 1", func(): gr.med_to_body(1), int(p.st().medpens) >= int(p.MEDPEN_MAX), "Your medpen belt is full" if int(p.st().medpens) >= int(p.MEDPEN_MAX) else ""]]}, after, width)

static func _repeat(v: String, n: int) -> Array:
	var out: Array = []
	for i in range(maxi(0, n)):
		out.append(v)
	return out

## Slots to show for a store counted in units, not slots: what's there,
## rounded up to whole rows (at least one row).
static func _row_cells(n: int, width: float) -> int:
	var cols := clampi(int(floor(minf(width, 520.0) / 44.0)), 1, SlotGrid.MAX_COLS)
	return maxi(cols, int(ceil(float(n) / float(cols))) * cols)

# -------------------------------------------------------------------- hold

func _crate_tiles(lay: Dictionary, prefix: String) -> Array:
	var out: Array = []
	var i := 0
	for c in lay.crates:
		out.append({"key": "%s%d" % [prefix, i], "id": str(c.id), "name": str(c.name), "n": int(c.units), "col": c.col,
			"icon": SlotGrid.icon_for(str(c.id)), "x": int(c.x), "y": int(c.y), "w": int(c.w), "h": int(c.h), "tip": "%s crate · %d units" % [str(c.size), int(c.units)]})
		i += 1
	return out

func build_hold(box: VBoxContainer, after: Callable, width: float):
	var ho = g.hold
	ho.settle()
	var lay: Dictionary = ho.layout()
	box.add_child(ui.header("Cargo hold  //  %d cells" % int(lay.cells)))
	box.add_child(ui.wrap_lbl("Each cell holds %d units. Goods ride in 1x1, 1x2 and 2x2 crates; loader robots carry them on and off when you dock." % ho.cell_units(), 8, ui.C_DIM, width))
	var hidden_cap: int = ho.hidden_cap()
	var gw := minf(width, 520.0)
	_grid(box, "hold", {"cols": int(lay.w), "cells": int(lay.cells), "tiles": _crate_tiles(lay, "c"), "cell": clampf(floor(gw / float(maxi(1, int(lay.w)))), 14.0, 44.0)}, func(t):
		var id: String = t.id
		var total: int = ho.open_units(id)
		var acts: Array = []
		if hidden_cap > 0 and ho.can_hide(id):
			acts.append(["Hide %d" % mini(total, ho.cell_units()), func(): ho.to_hidden(id, ho.cell_units()), ho.hidden_units() >= hidden_cap, "The hidden hold is full" if ho.hidden_units() >= hidden_cap else ""])
		return {"sub": "%d units in this crate · %d aboard in all (%s)" % [int(t.n), total, _crates_text(ho.crates_for(total))], "acts": acts}, after, width)
	var used := int(lay.used)
	box.add_child(ui.lbl("%d of %d cells in use%s" % [used, int(lay.cells), ("  ·  %d crates stacked on top" % lay.overflow.size()) if not lay.overflow.is_empty() else ""], 8, ui.C_TEXT))
	if ho.lots().is_empty():
		box.add_child(ui.lbl("The hold is empty.", 8, ui.C_DIM))
	if hidden_cap > 0:
		var hl: Dictionary = ho.hidden_layout()
		_caption(box, "HIDDEN HOLD  %d / %d units  ·  police scans can't see it" % [ho.hidden_units(), hidden_cap], Color("#c08cff"))
		_grid(box, "hidden", {"cols": int(hl.w), "cells": int(hl.cells), "tiles": _crate_tiles(hl, "h"), "accent": Color("#c08cff")}, func(t):
			var id2: String = t.id
			return {"sub": "Hidden from police scans", "acts": [["Unhide %d" % mini(int(t.n), ho.cell_units()), func(): ho.from_hidden(id2, ho.cell_units()), ho.open_room(id2) <= 0, "No room in the open hold" if ho.open_room(id2) <= 0 else ""]]}, after, minf(width, 260.0))

func _crates_text(sizes: Array) -> String:
	var c := {}
	for s in sizes:
		c[s] = int(c.get(s, 0)) + 1
	var parts: Array = []
	for s in ["2x2", "1x2", "1x1"]:
		if c.has(s):
			parts.append("%d x %s" % [int(c[s]), s])
	return ", ".join(parts) if not parts.is_empty() else "no crates"

## Side panel (SidePanel) opened from storage aboard your docked ship (hangar).
class SidePanel extends Control:
	signal closed
	var g
	var focus := ""
	var box: VBoxContainer
	var panel: PanelContainer
	var builder

	func _init(game, f := ""):
		g = game
		focus = f
		builder = load("res://src/ui/win_inventory.gd").new(g.ui)
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		theme = g.ui.theme_res
		add_to_group("pad_surface")    # a pad drives its buttons (controls.gd)
		panel = PanelContainer.new()
		panel.add_theme_stylebox_override("panel", Style.panel(Style.NEON, 10.0, Style.NEON))
		panel.custom_minimum_size = Vector2(560, 0)
		add_child(panel)
		var sc := ScrollContainer.new()
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		sc.custom_minimum_size = Vector2(560, 560)
		panel.add_child(sc)
		box = VBoxContainer.new()
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_theme_constant_override("separation", 4)
		sc.add_child(box)
		rebuild()

	func _process(_dt: float):
		var vs := get_viewport_rect().size
		panel.position = Vector2(vs.x - panel.size.x - 18.0, 60.0)

	func _unhandled_input(e: InputEvent):
		if e.is_action_pressed("ui_cancel") or g.controls.hit(e, "menu") or g.controls.hit(e, "interact"):
			close()
			get_viewport().set_input_as_handled()

	func close():
		closed.emit()
		queue_free()

	func rebuild():
		for c in box.get_children():
			box.remove_child(c)
			c.queue_free()
		box.add_child(g.ui.title_lbl("INVENTORY", 16, Color.WHITE))
		builder.build(box, focus, rebuild, 520.0)
		box.add_child(g.ui.btn("Close", close))

## v0.35 loot panel: what's in a crate, a downed enemy or your body box,
## beside your own inventory. Take items one by one or all at once (as far
## as your slots allow); bulk cargo can only be tagged for your loader
## robots (opts.on_tag(entry) -> bool). Opened by the site scene; closes
## with Esc, the interact key or the close button.
class LootPanel extends Control:
	signal closed
	var g
	var sel := {}
	var title := ""
	var sub := ""
	var items: Array
	var opts := {}
	var box: VBoxContainer
	var panel: PanelContainer
	var age := 0.0

	func _init(game, t: String, s: String, its: Array, o := {}):
		g = game
		title = t
		sub = s
		items = its
		opts = o
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		theme = g.ui.theme_res
		add_to_group("pad_surface")
		panel = PanelContainer.new()
		panel.add_theme_stylebox_override("panel", Style.panel(Color("#ffc457"), 10.0, Color("#ffc457")))
		panel.custom_minimum_size = Vector2(430, 0)
		add_child(panel)
		var sc := ScrollContainer.new()
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		sc.custom_minimum_size = Vector2(430, 420)
		panel.add_child(sc)
		box = VBoxContainer.new()
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_theme_constant_override("separation", 4)
		sc.add_child(box)
		rebuild()

	func _process(dt: float):
		age += dt
		var vs := get_viewport_rect().size
		panel.position = Vector2(vs.x - panel.size.x - 18.0, 60.0)

	func _unhandled_input(e: InputEvent):
		if age < 0.2:
			return
		if e.is_action_pressed("ui_cancel") or g.controls.hit(e, "menu") or g.controls.hit(e, "interact"):
			close()
			get_viewport().set_input_as_handled()

	func close():
		closed.emit()
		queue_free()

	func _b(text: String, cb: Callable, disabled := false, tip := "") -> Button:
		return g.ui.btn(text, func():
			cb.call()
			rebuild.call_deferred(), disabled, tip)

	func _recover():
		var got: Array = g.loadout.recover(opts.box)
		if not got.is_empty():
			g.notify("Recovered: " + ", ".join(got.slice(0, 5)), Color("#8fe07a"))

	func _take_all():
		var got: Array = g.loadout.take_all(items)
		if not got.is_empty():
			g.audio.play("collect", Vector2.ZERO)
			g.notify("Took: " + ", ".join(got.slice(0, 5)), Color("#ffcf4a"))

	func rebuild():
		for c in box.get_children():
			box.remove_child(c)
			c.queue_free()
		var lo = g.loadout
		var ui = g.ui
		box.add_child(ui.title_lbl(title, 16, Color.WHITE))
		if sub != "":
			box.add_child(ui.wrap_lbl(sub, 8, ui.C_DIM, 400.0))
		lo.tidy(items)
		if items.is_empty():
			box.add_child(ui.lbl("Empty.", 8, ui.C_DIM))
		var tagged: Array = opts.get("tagged", [])
		# what's in it, one tile per entry (bulk cargo shows as a crate)
		var tl: Array = []
		for i in range(items.size()):
			var e: Dictionary = items[i]
			var k := str(e.k)
			tl.append({"key": "i%d" % i, "e": e, "k": k, "name": lo.item_name(k) if k != "cr" else "Credits", "n": int(e.n), "col": lo.item_col(k),
				"icon": SlotGrid.icon_for(k), "w": 1})
		if not items.is_empty():
			SlotGrid.add(g, box, sel, "loot", {"cells": SlotGrid.MAX_COLS * maxi(1, int(ceil(float(tl.size()) / float(SlotGrid.MAX_COLS)))), "tiles": tl}, func(t):
				var e2: Dictionary = t.e
				var k2: String = t.k
				if lo.kind_of(k2) == "cargo":
					var is_tagged: bool = tagged.has(e2)
					var cb: Callable = opts.get("on_tag", func(_x): pass)
					return {"sub": "Bulk cargo: your loader robots carry it into the hold", "acts": [["Tagged" if is_tagged else "Tag for robots", func(): cb.call(e2), is_tagged or not opts.has("on_tag")]]}
				var why: String = lo.take_lock(k2, 1)
				return {"sub": "", "acts": [["Take", func():
					lo.take(e2)
					g.audio.play("collect", Vector2.ZERO, -6.0), why != "", why]]}, rebuild, 400.0)
			box.add_child(ui.lbl("Click a slot to see it; right-click takes it.", 8, ui.C_DIM))
		var row: Array = []
		if opts.has("box"):
			row.append(_b("Put it all back on", _recover))
		row.append(_b("Take all", _take_all, items.is_empty()))
		row.append(g.ui.btn("Close", close))
		box.add_child(ui.hbox(row))
		box.add_child(HSeparator.new())
		var p = g.personal
		box.add_child(ui.lbl("YOUR INVENTORY  %d / %d slots  ·  weapons %d ready of %d, %d spare" % [lo.used(), lo.capacity(), lo.equipped().size(), p.equip_slots(), lo.stowed().size()], 8, ui.C_CYAN))
		SlotGrid.add(g, box, sel, "pack", {"cells": lo.capacity(), "tiles": SlotGrid.item_tiles(lo, lo.pack())}, Callable(), rebuild, 400.0)
