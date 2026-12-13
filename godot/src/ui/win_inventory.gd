extends RefCounted
## Inventory (v0.24): your body slots, the ship's storage and the cargo
## hold's crate grid, with buttons to move personal items between your body
## and the ship (and goods into and out of a hidden hold on hulls that have
## one). Shown as the Ship window's Inventory tab, and as a side panel when
## you use storage or the cargo bay aboard your docked ship (SidePanel).

const Style := preload("res://src/ui/ui_style.gd")
const Suits := preload("res://src/onfoot/suits.gd")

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

func _btn(text: String, cb: Callable, after: Callable, disabled := false, tip := "") -> Button:
	return ui.btn(text, func():
		cb.call()
		if after.is_valid():
			after.call_deferred(), disabled, tip)

func _row(box: VBoxContainer, label: String, value: String, buttons: Array, col := Color.WHITE):
	var l: Label = ui.lbl(label, 8, ui.C_DIM)
	l.custom_minimum_size = Vector2(110, 0)
	var v: Label = ui.lbl(value, 8, col)
	v.custom_minimum_size = Vector2(170, 0)
	box.add_child(ui.hbox([l, v] + buttons))

func food_name(k: String) -> String:
	return str(g.personal.FOODS.get(k, {}).get("name", k))

# -------------------------------------------------------------------- body

## v0.35: your suit (helmet, core, legs, backpack), weapon loadout and
## stowed weapons, belt and pouch, and the inventory slots your suit gives.
func build_body(box: VBoxContainer, after: Callable, width: float):
	var p = g.personal
	var gr = g.gear
	var lo = g.loadout
	var at_ship: bool = lo.at_ship()
	var cls: int = p.suit_class()
	box.add_child(ui.header("Your suit  //  %s" % Suits.CLASS_NAMES[cls].to_upper()))
	box.add_child(ui.wrap_lbl("Health %d · armour %d%% · shield %d · speed %d%% · %d drawn + %d stowed weapons · %d inventory slots" % [
		int(p.max_hp()), int(round(p.armour_cut() * 100.0)), int(p.max_shield()), int(round(p.suit_speed() * 100.0)),
		p.equip_slots(), p.stow_slots(), lo.capacity()], 8, Color(Suits.CLASS_COL[cls]), width))
	var lk: Dictionary = p.look()
	for pair in [["helmet", "Helmet"], ["torso", "Core"], ["legs", "Legs"], ["pack", "Backpack"]]:
		var sl: String = pair[0]
		var key := str(lk.get(sl, ""))
		var nm := str(p.info(sl, key).get("name", key)) if key != "" else ("Flight suit" if sl == "torso" else "None")
		var col: Color = Color(Suits.CLASS_COL[p.piece_class(sl, key)]) if lo.is_gear(sl, key) else ui.C_TEXT
		var tip := "Into your ship's storage" if at_ship else "Into your inventory"
		_row(box, pair[1], nm, [_btn("Take off", func(): lo.take_off(sl), after, key == "", tip)], col)
	# weapons
	var guns: Array = lo.equipped()
	var stow: Array = lo.stowed()
	box.add_child(ui.lbl("LOADOUT  %d / %d drawn  ·  %d / %d stowed" % [guns.size(), p.equip_slots(), stow.size(), p.stow_slots()], 8, ui.C_CYAN))
	var room_wall: bool = gr.rack().size() < int(gr.capacity().guns)
	for i in range(guns.size()):
		var gi := i
		var sel := i == clampi(int(p.st().gun), 0, guns.size() - 1)
		var bs: Array = [_btn("Stow", func(): lo.stow_equipped(gi), after, guns.size() <= 1 or stow.size() >= p.stow_slots(),
			"One weapon always stays drawn" if guns.size() <= 1 else "")]
		if at_ship:
			bs.append(_btn("Hang on the wall", func(): gr.gun_to_ship(gi), after, guns.size() <= 1 or not room_wall,
				"Your last weapon stays on you" if guns.size() <= 1 else ("" if room_wall else "The weapon wall is full")))
		_row(box, "Weapon %d%s" % [i + 1, " (drawn)" if sel else ""], p.gun_name(guns[i]), bs, Color(p.RARITY_COL[clampi(int(guns[i].get("r", 0)), 0, 3)]))
	for i in range(stow.size()):
		var si := i
		var bs2: Array = [_btn("Draw", func(): lo.draw_stowed(si), after)]
		if at_ship:
			bs2.append(_btn("Hang on the wall", func():
				gr.rack().append(stow[si])
				stow.remove_at(si), after, not room_wall))
		_row(box, "Stowed", p.gun_name(stow[i]), bs2, Color(p.RARITY_COL[clampi(int(stow[i].get("r", 0)), 0, 3)]))
	_row(box, "Medpen belt", "%d / %d" % [int(p.st().medpens), int(p.MEDPEN_MAX)],
		[_btn("Store 1", func(): gr.med_to_ship(1), after, not at_ship or int(p.st().medpens) <= 0 or int(gr.st().medcab) >= int(gr.capacity().meds))])
	var pouch: Dictionary = gr.st().pouch
	if pouch.is_empty():
		_row(box, "Food pouch", "Empty (0 / %d)" % gr.POUCH_MAX, [])
	for k in pouch.keys():
		var fk := str(k)
		_row(box, "Food pouch", "%s x%d" % [food_name(fk), int(pouch[k])],
			[_btn("Eat", func(): gr.eat(fk), after), _btn("To fridge", func(): gr.food_to_ship(fk, 1), after, not at_ship or gr.count(gr.st().fridge) >= int(gr.capacity().food))])
	build_pack(box, after, width)

## The inventory slots and what's in them.
func build_pack(box: VBoxContainer, after: Callable, width: float):
	var lo = g.loadout
	var at_ship: bool = lo.at_ship()
	var market: bool = lo.at_market()
	box.add_child(ui.lbl("INVENTORY  %d / %d slots" % [lo.used(), lo.capacity()], 8, ui.C_CYAN if lo.free_slots() >= 0 else ui.C_BAD))
	box.add_child(SlotBar.new(lo.used(), lo.capacity(), minf(width, 520.0)))
	if lo.pack().is_empty():
		box.add_child(ui.lbl("Empty. Loot crates and downed enemies on contract sites; armour you find rides here.", 8, ui.C_DIM))
	for it in lo.pack():
		var k := str(it.k)
		var n := int(it.n)
		var bs: Array = []
		if k.begins_with("suit:"):
			var sl := k.split(":")[1]
			bs.append(_btn("Wear", func(): lo.wear_from_pack(k), after, sl == "pack" and not g.personal.pack_fits(k.split(":")[2]),
				"Needs a heavier core" if sl == "pack" else ""))
		if at_ship:
			bs.append(_btn("To lockers", func(): lo.unload(k, n), after))
		if market and lo.value_of(k) > 0.0:
			bs.append(_btn("Sell %s" % g.fmt(lo.value_of(k) * n), func(): lo.sell(k, n, false), after))
		_row(box, "%d slot%s" % [lo.slots_for(k, n), "" if lo.slots_for(k, n) == 1 else "s"], "%s%s" % [lo.item_name(k), (" x%d" % n) if n > 1 else ""], bs, lo.item_col(k))
	if not lo.pack().is_empty():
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

# ----------------------------------------------------------------- storage

func build_storage(box: VBoxContainer, after: Callable, width: float):
	var p = g.personal
	var gr = g.gear
	var cap: Dictionary = gr.capacity()
	var h: Dictionary = g.db.hull(int(g.S.hull_id))
	box.add_child(ui.header("Ship storage  //  " + str(h.name)))
	var gear_txt := str(h.get("gear", "")) if h.get("gear") != null else ""
	box.add_child(ui.wrap_lbl("%s. Weapon wall %d, fridge %d, med station %d, armour stands %d, lockers %d.%s" % [str(h.get("role", "")), int(cap.guns), int(cap.food), int(cap.meds), int(cap.stands), int(cap.lockers), ("  " + gear_txt + ".") if gear_txt != "" else ""], 8, ui.C_DIM, width))
	var rk: Array = gr.rack()
	box.add_child(ui.lbl("WEAPON WALL  %d / %d" % [rk.size(), int(cap.guns)], 8, ui.C_CYAN))
	var full_body: bool = not g.loadout.can_carry_gun()
	var at_ship: bool = g.loadout.at_ship()
	for i in range(rk.size()):
		var ri := i
		_row(box, "Slot %d" % (i + 1), p.gun_name(rk[i]),
			[_btn("Take", func(): gr.gun_to_body(ri), after, full_body or not at_ship, ("Your %s core carries %d + %d weapons" % [Suits.CLASS_NAMES[p.suit_class()].to_lower(), p.equip_slots(), p.stow_slots()]) if full_body else ("Only aboard your ship" if not at_ship else ""))],
			Color(p.RARITY_COL[clampi(int(rk[i].get("r", 0)), 0, 3)]))
	var pieces: Array = gr.stored_pieces()
	box.add_child(ui.lbl("ARMOUR STANDS AND LOCKERS", 8, ui.C_CYAN))
	if pieces.is_empty():
		box.add_child(ui.lbl("Nothing stored. Suit pieces, clothes and helmets you take off are kept here.", 8, ui.C_DIM))
	var stand := 0
	for pair in pieces:
		var sl: String = pair[0]
		var k: String = pair[1]
		var where: String = {"helmet": "Helmet shelf", "legs": "Locker", "pack": "Locker"}.get(sl, "Locker")
		if sl == "torso" and g.loadout.is_gear(sl, k):
			stand += 1
			where = "Stand %d" % stand if stand <= int(cap.stands) else "Locker"
		var col: Color = Color(Suits.CLASS_COL[p.piece_class(sl, k)]) if g.loadout.is_gear(sl, k) else ui.C_TEXT
		_row(box, where, str(p.info(sl, k).get("name", k)), [_btn("Wear", func(): gr.wear_stored(sl, k), after, not at_ship, "Only aboard your ship" if not at_ship else "")], col)
	var lk2: Dictionary = g.loadout.locker()
	box.add_child(ui.lbl("VALUABLES LOCKER  %d / %d" % [g.loadout.locker_used(), g.loadout.locker_cap()], 8, ui.C_CYAN))
	for k in lk2.keys():
		var vk := str(k)
		var bsv: Array = [_btn("Take", func(): g.loadout.from_locker(vk, int(lk2.get(vk, 0))), after, not at_ship or g.loadout.room_for(vk) <= 0)]
		if g.loadout.at_market():
			bsv.append(_btn("Sell", func(): g.loadout.sell(vk, int(lk2.get(vk, 0))), after))
		_row(box, "Shelf", "%s x%d" % [g.loadout.item_name(vk), int(lk2[k])], bsv, g.loadout.item_col(vk))
	var fr: Dictionary = gr.st().fridge
	box.add_child(ui.lbl("FRIDGE  %d / %d" % [gr.count(fr), int(cap.food)], 8, ui.C_CYAN))
	if int(cap.food) <= 0:
		box.add_child(ui.lbl("No fridge aboard this hull.", 8, ui.C_DIM))
	for k in fr.keys():
		var fk := str(k)
		_row(box, "Shelf", "%s x%d" % [food_name(fk), int(fr[k])],
			[_btn("Eat", func(): gr.eat(fk), after), _btn("Take", func(): gr.food_to_body(fk, 1), after, gr.count(gr.st().pouch) >= gr.POUCH_MAX)])
	box.add_child(ui.lbl("MED STATION  %d / %d" % [int(gr.st().medcab), int(cap.meds)], 8, ui.C_CYAN))
	if int(gr.st().medcab) > 0:
		_row(box, "Medpens", str(int(gr.st().medcab)), [_btn("Take 1", func(): gr.med_to_body(1), after, int(p.st().medpens) >= int(p.MEDPEN_MAX))])

# -------------------------------------------------------------------- hold

func build_hold(box: VBoxContainer, after: Callable, width: float):
	var ho = g.hold
	ho.settle()
	var lay: Dictionary = ho.layout()
	box.add_child(ui.header("Cargo hold  //  %d cells" % int(lay.cells)))
	box.add_child(ui.wrap_lbl("Each cell holds %d units. Goods ride in 1x1, 1x2 and 2x2 crates; loader robots carry them on and off when you dock." % ho.cell_units(), 8, ui.C_DIM, width))
	var grid := CrateGrid.new(lay, minf(width, 520.0))
	box.add_child(grid)
	var used := int(lay.used)
	box.add_child(ui.lbl("%d of %d cells in use%s" % [used, int(lay.cells), ("  ·  %d crates stacked on top" % lay.overflow.size()) if not lay.overflow.is_empty() else ""], 8, ui.C_TEXT))
	var lots: Array = ho.lots()
	var hidden_cap: int = ho.hidden_cap()
	for lot in lots:
		var info: Dictionary = ho.item_info(str(lot.id))
		var id := str(lot.id)
		var buttons: Array = []
		if hidden_cap > 0 and ho.can_hide(id):
			buttons.append(_btn("Hide %d" % mini(int(lot.units), ho.cell_units()), func(): ho.to_hidden(id, ho.cell_units()), after, ho.hidden_units() >= hidden_cap))
		_row(box, str(info.name), "%d units · %s" % [int(lot.units), _crates_text(ho.crates_for(int(lot.units)))], buttons, info.col)
	if lots.is_empty():
		box.add_child(ui.lbl("The hold is empty.", 8, ui.C_DIM))
	if hidden_cap > 0:
		box.add_child(ui.lbl("HIDDEN HOLD  %d / %d units  ·  police scans can't see it" % [ho.hidden_units(), hidden_cap], 8, Color("#c08cff")))
		box.add_child(CrateGrid.new(ho.hidden_layout(), minf(width, 260.0)))
		for lot in ho.hidden_lots():
			var info2: Dictionary = ho.item_info(str(lot.id))
			var id2 := str(lot.id)
			_row(box, str(info2.name), "%d units hidden" % int(lot.units), [_btn("Unhide %d" % mini(int(lot.units), ho.cell_units()), func(): ho.from_hidden(id2, ho.cell_units()), after, ho.open_room(id2) <= 0)], info2.col)

func _crates_text(sizes: Array) -> String:
	var c := {}
	for s in sizes:
		c[s] = int(c.get(s, 0)) + 1
	var parts: Array = []
	for s in ["2x2", "1x2", "1x1"]:
		if c.has(s):
			parts.append("%d x %s" % [int(c[s]), s])
	return ", ".join(parts) if not parts.is_empty() else "no crates"

## Inventory slots as a bar of cells.
class SlotBar extends Control:
	var used := 0
	var cap := 0

	func _init(u: int, c: int, max_w: float):
		used = u
		cap = maxi(1, c)
		custom_minimum_size = Vector2(minf(max_w, cap * 16.0), 12)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw():
		var w := size.x / float(cap)
		for i in range(cap):
			var r := Rect2(Vector2(i * w + 1, 1), Vector2(w - 2, 10))
			draw_rect(r, Color("#ffc457") if i < used else Color("#0a0e14"))
			draw_rect(r, Color(0.24, 0.91, 1.0, 0.25), false, 1.0)
		if used > cap:
			draw_rect(Rect2(Vector2.ZERO, size), Color(1, 0.3, 0.2, 0.3))

## The hold drawn as a grid of cells with its crates.
class CrateGrid extends Control:
	var lay: Dictionary
	var cell := 16.0

	func _init(l: Dictionary, max_w: float):
		lay = l
		var w := maxi(1, int(lay.w))
		cell = clampf(floor(max_w / float(w)), 6.0, 22.0)
		custom_minimum_size = Vector2(cell * w + 2.0, cell * maxi(1, int(lay.h)) + 2.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw():
		var w := int(lay.w)
		var h := int(lay.h)
		var n := int(lay.cells)
		for y in range(h):
			for x in range(w):
				var r := Rect2(Vector2(1 + x * cell, 1 + y * cell), Vector2(cell, cell))
				if y * w + x >= n:
					continue
				draw_rect(r, Color("#0a0e14"))
				draw_rect(r, Color(0.24, 0.91, 1.0, 0.18), false, 1.0)
		for c in lay.crates:
			var r2 := Rect2(Vector2(1 + int(c.x) * cell, 1 + int(c.y) * cell), Vector2(int(c.w) * cell, int(c.h) * cell)).grow(-1.5)
			var col: Color = c.col
			draw_rect(r2, col.darkened(0.35))
			draw_rect(Rect2(r2.position, Vector2(r2.size.x, maxf(2.0, r2.size.y * 0.3))), col)
			draw_rect(r2, col.lightened(0.3), false, 1.0)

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
		for e in items:
			var k := str(e.k)
			var n := int(e.n)
			var nm := "%s%s" % [lo.item_name(k), (" x%d" % n) if n > 1 else ""] if k != "cr" else "%d CR" % n
			var b: Button
			if lo.kind_of(k) == "cargo":
				var is_tagged: bool = tagged.has(e)
				var cb: Callable = opts.get("on_tag", func(_x): pass)
				b = _b("Tagged" if is_tagged else "Tag for robots", func(): cb.call(e), is_tagged or not opts.has("on_tag"),
					"Your loader robots will carry it into the hold")
			else:
				var why: String = lo.take_lock(k, 1)
				b = _b("Take", func():
					lo.take(e)
					g.audio.play("collect", Vector2.ZERO, -6.0), why != "", why)
			var l: Label = ui.lbl(nm, 8, lo.item_col(k))
			l.custom_minimum_size = Vector2(250, 0)
			box.add_child(ui.hbox([l, b]))
		var row: Array = []
		if opts.has("box"):
			row.append(_b("Put it all back on", _recover))
		row.append(_b("Take all", _take_all, items.is_empty()))
		row.append(g.ui.btn("Close", close))
		box.add_child(ui.hbox(row))
		box.add_child(HSeparator.new())
		var p = g.personal
		box.add_child(ui.lbl("YOUR INVENTORY  %d / %d slots  ·  weapons %d + %d of %d + %d" % [lo.used(), lo.capacity(), lo.equipped().size(), lo.stowed().size(), p.equip_slots(), p.stow_slots()], 8, ui.C_CYAN))
		box.add_child(SlotBar.new(lo.used(), lo.capacity(), 400.0))
		for it in lo.pack():
			box.add_child(ui.lbl("%s%s" % [lo.item_name(str(it.k)), (" x%d" % int(it.n)) if int(it.n) > 1 else ""], 8, lo.item_col(str(it.k))))
