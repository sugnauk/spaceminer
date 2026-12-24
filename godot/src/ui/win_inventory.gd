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
func build(box: VBoxContainer, focus := "", after := Callable(), width := -1.0):
	if width <= 0.0:
		width = clampf(ui.content_size().x - 30.0, 700.0, 1180.0)
	var order: Array = ["body", "storage", "hold"]
	if focus != "" and order.has(focus):
		order.erase(focus)
		order.push_front(focus)
	if screen != null and screen.fit != null:
		order = ["body"]             # the attachments page has the window to itself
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

## v0.193 (UI overhaul stage 1): your gear is the paper-doll inventory
## screen (inv_screen.gd): guns as cards on top, armour down the left,
## you in the middle, the backpack grid and what's on the floor below.
var screen

func build_body(box: VBoxContainer, after: Callable, width: float):
	if screen == null:
		screen = load("res://src/ui/inv_screen.gd").new(ui)
	screen.build(box, after, maxf(width, 700.0))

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
	var loss = g.losses
	var at_ship: bool = lo.at_ship()
	var aboard := "" if at_ship else "Only aboard your ship"
	box.add_child(ui.header("Ship storage  //  " + str(h.name)))
	var gear_txt := str(h.get("gear", "")) if h.get("gear") != null else ""
	box.add_child(ui.wrap_lbl("%s. Weapon wall %d, fridge %d, med station %d, armour stands %d, lockers %d.%s" % [str(h.get("role", "")), int(cap.guns), int(cap.food), int(cap.meds), int(cap.stands), int(cap.lockers), ("  " + gear_txt + ".") if gear_txt != "" else ""], 8, ui.C_DIM, width))
	box.add_child(ui.wrap_lbl("If this ship is destroyed, everything stored aboard is lost with it. Your base's armoury and safe are never lost.", 8, ui.C_GOLD, width))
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
		return {"sub": str(t.where) if not lo.is_gear(sl3, k3) else "Aboard: lost if the ship is lost" if loss.aboard(sl3, k3) else "In your base's armoury: safe", "acts": [["Wear", func(): gr.wear_stored(sl3, k3), not at_ship, aboard]]}, after, width)
	if pieces.is_empty():
		box.add_child(ui.lbl("Nothing stored. Suit pieces, clothes and helmets you take off are kept here.", 8, ui.C_DIM))
	# your base's safe: what a lost ship can't take with it
	var home: bool = loss.at_base()
	if home:
		_caption(box, "BASE SAFE  %d / %d" % [loss.safe_used(), loss.SAFE_CAP])
		var si: Array = []
		for k in loss.safe().keys():
			si.append({"k": str(k), "n": int(loss.safe()[k])})
		var sf: Array = SlotGrid.item_tiles(lo, si, "sf:")
		_grid(box, "safe", {"cells": _row_cells(sf.size(), width), "tiles": sf}, func(t):
			var sk: String = t.k
			var sn: int = t.n
			var full: bool = lo.room_for(sk) <= 0
			return {"sub": "In your base's safe: never lost", "acts": [["Take", func(): loss.from_safe(sk, sn), full, "No room in your inventory" if full else ""]]}, after, width)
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
		if home:
			acts.append(["To the base safe", func(): loss.locker_to_safe(vk, vn), loss.safe_room() <= 0, "The safe is full" if loss.safe_room() <= 0 else ""])
		if lo.at_market():
			acts.append(["Sell", func(): lo.sell(vk, vn), false])
		if g.odd.showable(vk):
			acts.append(["Put on show", func(): g.odd.show_off(vk, true), not at_ship, aboard if not at_ship else ""])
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
				ft.append({"key": "fr%s%d" % [str(k), j], "food": str(k), "name": food_name(str(k)), "col": Color("#f6e3a6"), "icon": "food", "tex": g.personal.food_tex(str(k))})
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
	var pw := 1000.0

	func _init(game, f := ""):
		g = game
		focus = f
		builder = load("res://src/ui/win_inventory.gd").new(g.ui)
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		theme = g.ui.theme_res
		add_to_group("pad_surface")    # a pad drives its buttons (controls.gd)
		var vs0: Vector2 = g.ui.root.size if g.ui.root != null and g.ui.root.size.x > 100.0 else Vector2(1600, 900)
		pw = clampf(vs0.x * 0.78, 760.0, 1240.0)
		panel = PanelContainer.new()
		panel.add_theme_stylebox_override("panel", Style.panel(Style.NEON, 10.0, Style.NEON))
		panel.custom_minimum_size = Vector2(pw, 0)
		add_child(panel)
		var sc := ScrollContainer.new()
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		sc.custom_minimum_size = Vector2(pw, clampf(vs0.y * 0.82, 520.0, 900.0))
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
		builder.build(box, focus, rebuild, pw - 40.0)
		box.add_child(g.ui.btn("Close", close))

## v0.35 loot panel, v0.193 (UI overhaul stage 1) the full inventory
## screen (inv_screen.gd) with the crate, body or body box as its right-hand
## panel: drag things across, Take, Take all, and drag your own things into
## it. Bulk cargo can only be tagged for your loader robots
## (opts.on_tag(entry) -> bool). Opened by the site scene; closes with Esc,
## the interact key or the close button.
class LootPanel extends Control:
	signal closed
	var g
	var title := ""
	var sub := ""
	var items: Array
	var opts := {}
	var box: VBoxContainer
	var panel: PanelContainer
	var screen
	var age := 0.0
	var pw := 1100.0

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
		screen = load("res://src/ui/inv_screen.gd").new(g.ui)
		var vs0: Vector2 = g.ui.root.size if g.ui.root != null and g.ui.root.size.x > 100.0 else Vector2(1600, 900)
		pw = clampf(vs0.x * 0.86, 760.0, 1240.0)
		var dim := ColorRect.new()
		dim.color = Color(0.01, 0.02, 0.04, 0.72)
		dim.set_anchors_preset(Control.PRESET_FULL_RECT)
		dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(dim)
		panel = PanelContainer.new()
		var psb := Style.panel(Style.NEON, 12.0)
		panel.add_theme_stylebox_override("panel", psb)
		panel.custom_minimum_size = Vector2(pw, 0)
		add_child(panel)
		var sc := ScrollContainer.new()
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		sc.custom_minimum_size = Vector2(pw, clampf(vs0.y * 0.86, 520.0, 900.0))
		panel.add_child(sc)
		box = VBoxContainer.new()
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_theme_constant_override("separation", 4)
		sc.add_child(box)
		rebuild()

	func _process(dt: float):
		age += dt
		var vs := get_viewport_rect().size
		panel.position = ((vs - panel.size) * 0.5).round()

	func _unhandled_input(e: InputEvent):
		if age < 0.2:
			return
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
		var head := HBoxContainer.new()
		var tl: Label = g.ui.title_lbl(title, 16, Color.WHITE)
		tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(tl)
		head.add_child(g.ui.btn("Close", close))
		box.add_child(head)
		screen.build(box, rebuild, pw - 40.0, {"title": title, "sub": sub, "items": items, "opts": opts})
