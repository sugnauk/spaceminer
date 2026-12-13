extends RefCounted
## Inventory (v0.24): your body slots, the ship's storage and the cargo
## hold's crate grid, with buttons to move personal items between your body
## and the ship (and goods into and out of a hidden hold on hulls that have
## one). Shown as the Ship window's Inventory tab, and as a side panel when
## you use storage or the cargo bay aboard your docked ship (SidePanel).

const Style := preload("res://src/ui/ui_style.gd")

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

func build_body(box: VBoxContainer, after: Callable, _width: float):
	var p = g.personal
	var gr = g.gear
	box.add_child(ui.header("On your body"))
	var lk: Dictionary = p.look()
	var hel := str(lk.get("helmet", ""))
	_row(box, "Head", str(p.HELMETS.get(hel, {}).get("name", "None")) if hel != "" else "None",
		[_btn("Store", func(): gr.store_worn("helmet"), after, hel == "")])
	var tor := str(lk.get("torso", ""))
	_row(box, "Torso", str(p.TORSO.get(tor, p.TORSO[""]).name),
		[_btn("Store", func(): gr.store_worn("torso"), after, tor == "")])
	var guns: Array = gr.body_guns()
	var room_wall: bool = gr.rack().size() < int(gr.capacity().guns)
	for i in range(guns.size()):
		var gi := i
		var sel := i == clampi(int(p.st().gun), 0, guns.size() - 1)
		_row(box, "Weapon %d%s" % [i + 1, " (drawn)" if sel else ""], p.gun_name(guns[i]),
			[_btn("Hang on the wall", func(): gr.gun_to_ship(gi), after, guns.size() <= 1 or not room_wall,
				"Your last weapon stays on you" if guns.size() <= 1 else ("" if room_wall else "The weapon wall is full"))],
			Color(p.RARITY_COL[clampi(int(guns[i].get("r", 0)), 0, 3)]))
	_row(box, "Medpen belt", "%d / %d" % [int(p.st().medpens), int(p.MEDPEN_MAX)],
		[_btn("Store 1", func(): gr.med_to_ship(1), after, int(p.st().medpens) <= 0 or int(gr.st().medcab) >= int(gr.capacity().meds))])
	var pouch: Dictionary = gr.st().pouch
	if pouch.is_empty():
		_row(box, "Food pouch", "Empty (0 / %d)" % gr.POUCH_MAX, [])
	for k in pouch.keys():
		var fk := str(k)
		_row(box, "Food pouch", "%s x%d" % [food_name(fk), int(pouch[k])],
			[_btn("Eat", func(): gr.eat(fk), after), _btn("To fridge", func(): gr.food_to_ship(fk, 1), after, gr.count(gr.st().fridge) >= int(gr.capacity().food))])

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
	var full_body: bool = gr.body_guns().size() >= gr.BODY_GUNS
	for i in range(rk.size()):
		var ri := i
		_row(box, "Slot %d" % (i + 1), p.gun_name(rk[i]),
			[_btn("Take", func(): gr.gun_to_body(ri), after, full_body, "You carry %d weapons at most" % gr.BODY_GUNS if full_body else "")],
			Color(p.RARITY_COL[clampi(int(rk[i].get("r", 0)), 0, 3)]))
	var arm: Array = gr.stored_armour()
	var clo: Array = gr.stored_clothes()
	var hel: Array = gr.stored_helmets()
	box.add_child(ui.lbl("ARMOUR STANDS AND LOCKERS", 8, ui.C_CYAN))
	if arm.is_empty() and clo.is_empty() and hel.is_empty():
		box.add_child(ui.lbl("Nothing stored. Armour, clothes and helmets you take off are kept here.", 8, ui.C_DIM))
	for i in range(arm.size()):
		var k := str(arm[i])
		_row(box, "Stand %d" % (i + 1) if i < int(cap.stands) else "Locker", str(p.TORSO[k].name), [_btn("Wear", func(): gr.wear_stored("torso", k), after)])
	for k in clo:
		var ck := str(k)
		_row(box, "Locker", str(p.TORSO[ck].name), [_btn("Wear", func(): gr.wear_stored("torso", ck), after)])
	for k in hel:
		var hk := str(k)
		_row(box, "Helmet shelf", str(p.HELMETS.get(hk, {}).get("name", hk)), [_btn("Wear", func(): gr.wear_stored("helmet", hk), after)])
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
