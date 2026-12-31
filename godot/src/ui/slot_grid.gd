extends Control
## SlotGrid (v0.86): the one grid inventory every storage screen shares,
## in the spirit of a block-game inventory: a grid of square slots, each
## item an icon with its stack count in the corner, empty slots showing
## what belongs there. Your pack, belt and suit, the ship's lockers, weapon
## wall and fridge, the cargo hold's crates, loot crates and the home
## base's armoury and storage all draw through it, so they look and work
## the same.
##
## Click a slot to select it: its card (name, details, what you can do)
## opens under the grid. Right-click or shift-click does the card's first
## action straight away (the quick move). The grid only shows things; the
## game rules (slots, stacks, units) stay with each store.
##
## add(g, box, sel, id, spec, actions, after, width) is the usual way in:
##   spec: {cols, cells, tiles, ghosts, cell, read_only, accent}
##     cols   grid width in slots (default: as many as fit, max 9)
##     cells  how many slots exist (the rest of the last row is left out)
##     tiles  [{key, name, n, col, icon, tex, w, h, x, y, tip, sub, tier}] (tex: a
##            picture to show instead of the icon; tier: 0..3, how rare it
##            is: it glows): x/y place a
##            tile by hand (cargo crates); without them tiles pack in
##            reading order. w/h: slots a tile spans (default 1).
##     ghosts icon names shown faintly in empty slots, by slot index
##   actions: Callable(tile) -> {sub: String, acts: [[text, cb, disabled, tip]]}
##   sel: a Dictionary the caller keeps across rebuilds (grid id -> key).
##
## Drag and drop (UI overhaul stage 1): spec "drag": Callable(tile) -> data
## (null: not draggable) lets you drag tiles out; "can_drop": Callable(data)
## -> bool and "drop": Callable(data) let things be dropped on the grid.

const Style := preload("res://src/ui/ui_style.gd")
const Loadout := preload("res://src/onfoot/loadout.gd")

const SLOT_DARK := Color("#070a0f")
const SLOT_FILL := Color("#0d131b")
const SLOT_LIT := Color(0.24, 0.91, 1.0, 0.16)
const MAX_COLS := 9

var g
var cols := MAX_COLS
var rows := 1
var cells := MAX_COLS
var cell := 44.0
var tiles: Array = []
var ghosts: Array = []
var selected := ""
var accent: Color = Style.NEON
var on_pick := Callable()
var on_quick := Callable()
var after := Callable()
var on_drag := Callable()
var on_can_drop := Callable()
var on_drop := Callable()

## Icon name (ui_style.gd ICONS) for an item key: pack and container keys
## (loadout.gd), hold ids (hold.gd) and a few plain kinds.
static func icon_for(k: String) -> String:
	var p := k.split(":")
	match p[0]:
		"suit":
			return {"helmet": "helmet", "torso": "armour", "legs": "legs", "pack": "backpack"}.get(p[1] if p.size() > 1 else "", "armour")
		"gun":
			return "gun"
		"medpen", "meds":
			return "medpen"
		"grenade":
			return "grenade"
		"boost":
			return "grenade" if p.size() > 1 and p[1] in preload("res://src/onfoot/boosts.gd").NADES else "medpen"
		"mag":
			return "mag"
		"food":
			return "food"
		"cr":
			return "coin"
		"ore":
			return "ore"
		"cargo":
			return icon_for(k.substr(6))
		"goods", "illicit", "job":
			return "crate"
		"equipment", "module":
			return "module"
		"helmet", "armour", "legs", "backpack", "gem", "crate", "module", "coin":
			return p[0]
	return str(Loadout.LOOT.get(k, {}).get("icon", "gem"))

## Place tiles without x/y in reading order: the first run of free slots
## in a row wide enough for each (w x h). Rows grow past `cells` when
## things don't fit (drawn as overflow).
static func pack_tiles(list: Array, cols_n: int, cells_n: int) -> int:
	var occ := {}
	for t in list:
		t.w = maxi(1, int(t.get("w", 1)))
		t.h = maxi(1, int(t.get("h", 1)))
		if t.has("x") and int(t.x) >= 0:
			for yy in range(int(t.y), int(t.y) + int(t.get("h", 1))):
				for xx in range(int(t.x), int(t.x) + int(t.get("w", 1))):
					occ[yy * cols_n + xx] = true
	var last := maxi(0, cells_n - 1)
	for t in list:
		if t.has("x") and int(t.x) >= 0:
			last = maxi(last, (int(t.y) + int(t.get("h", 1)) - 1) * cols_n + int(t.x) + int(t.get("w", 1)) - 1)
			continue
		var w := clampi(int(t.get("w", 1)), 1, cols_n)
		var h := maxi(1, int(t.get("h", 1)))
		var i := 0
		while true:
			var x := i % cols_n
			var y := i / cols_n
			var free := x + w <= cols_n
			if free:
				for yy in range(y, y + h):
					for xx in range(x, x + w):
						if occ.has(yy * cols_n + xx):
							free = false
			if free:
				t.x = x
				t.y = y
				t.w = w
				t.h = h
				for yy in range(y, y + h):
					for xx in range(x, x + w):
						occ[yy * cols_n + xx] = true
				last = maxi(last, (y + h - 1) * cols_n + x + w - 1)
				break
			i += 1
	return last + 1

static func make(game, spec: Dictionary, width := 420.0) -> Control:
	var s = load("res://src/ui/slot_grid.gd").new()
	s.setup(game, spec, width)
	return s

func setup(game, spec: Dictionary, width: float):
	g = game
	tiles = spec.get("tiles", [])
	ghosts = spec.get("ghosts", [])
	cells = maxi(1, int(spec.get("cells", tiles.size())))
	var want_cell := float(spec.get("cell", 44.0))
	var fit := maxi(1, int(floor(width / want_cell)))
	cols = maxi(1, int(spec.get("cols", mini(MAX_COLS, mini(fit, cells)))))
	cell = clampf(floor(width / float(cols)), 14.0, want_cell)
	var used := pack_tiles(tiles, cols, cells)
	rows = maxi(1, int(ceil(float(maxi(cells, used)) / float(cols))))
	selected = str(spec.get("selected", ""))
	accent = spec.get("accent", Style.NEON)
	on_pick = spec.get("pick", Callable())
	on_quick = spec.get("quick", Callable())
	after = spec.get("after", Callable())
	on_drag = spec.get("drag", Callable())
	on_can_drop = spec.get("can_drop", Callable())
	on_drop = spec.get("drop", Callable())
	custom_minimum_size = Vector2(cell * cols + 2.0, cell * rows + 2.0)
	mouse_filter = Control.MOUSE_FILTER_PASS
	var read_only: bool = spec.get("read_only", false)
	for t in tiles:
		add_child(_tile(t, read_only))

func _rect(x: int, y: int, w := 1, h := 1) -> Rect2:
	return Rect2(Vector2(1 + x * cell, 1 + y * cell), Vector2(w * cell, h * cell))

func _tile(t: Dictionary, read_only: bool) -> Control:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	var r := _rect(int(t.x), int(t.y), int(t.w), int(t.h)).grow(-2.0)
	b.position = r.position
	b.size = r.size
	b.custom_minimum_size = r.size
	b.tooltip_text = str(t.get("name", "")) + (("\n" + str(t.tip)) if str(t.get("tip", "")) != "" else "")
	b.set_meta("slot_key", str(t.get("key", "")))
	var col: Color = t.get("col", Color.WHITE)
	var sel := str(t.get("key", "")) == selected and selected != ""
	var over := int(t.y) * cols + int(t.x) >= cells
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(col.r, col.g, col.b, 0.2 if st != "hover" else 0.3)
		sb.border_color = Color.WHITE if sel else (Style.BAD if over else Color(col.r, col.g, col.b, 0.8 if st == "hover" else 0.6))
		sb.set_border_width_all(2 if sel else 1)
		sb.set_corner_radius_all(3)
		if t.has("tier"):            # it glows in the colour of its rarity
			sb.shadow_color = Color(col, 0.22 + 0.07 * int(t.tier))
			sb.shadow_size = 3 + int(t.tier)
		b.add_theme_stylebox_override(st, sb)
	var ic := TextureRect.new()
	# a tile may bring its own picture (a gun's model in the backpack)
	ic.texture = t.tex if t.get("tex") is Texture2D else Style.icon(str(t.get("icon", icon_for(str(t.get("key", ""))))), col, 3)
	ic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var pad := clampf(cell * 0.12, 2.0, 6.0)
	ic.position = Vector2(pad, pad)
	ic.size = r.size - Vector2(pad, pad) * 2.0
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(ic)
	var n := int(t.get("n", 1))
	if n > 1 and cell >= 22.0:
		var l: Label = g.ui.lbl(g.fmt(float(n)) if n >= 10000 else str(n), 8, Color.WHITE)
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		l.add_theme_constant_override("outline_size", 4)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		l.position = Vector2.ZERO
		l.size = r.size - Vector2(3, 0)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(l)
	if t.get("kept", false) and cell >= 22.0:    # "Sell all" leaves it
		var chip := ColorRect.new()
		chip.color = Color(0, 0, 0, 0.8)
		chip.position = Vector2(2, 2)
		chip.size = Vector2(16, 16)
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var keep := Style.icon_rect("shield", 1, Style.GOLD)
		keep.position = Vector2(2, 2)
		keep.self_modulate = Style.GOLD
		keep.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.add_child(keep)
		b.add_child(chip)
	if read_only:
		b.mouse_filter = Control.MOUSE_FILTER_PASS
		b.mouse_default_cursor_shape = Control.CURSOR_ARROW
		return b
	if on_drag.is_valid() or on_drop.is_valid():
		b.set_drag_forwarding(func(_at): return _drag_out(t, b), _can_drop_data, _drop_data)
	b.pressed.connect(func():
		if Input.is_key_pressed(KEY_SHIFT) and on_quick.is_valid():
			_fire(on_quick, t)
		elif on_pick.is_valid():
			_fire(on_pick, t))
	b.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT and on_quick.is_valid():
			b.accept_event()
			_fire(on_quick, t))
	return b

func _drag_out(t: Dictionary, b: Control):
	if not on_drag.is_valid():
		return null
	var data = on_drag.call(t)
	if data == null:
		return null
	var pv := TextureRect.new()
	pv.texture = Style.icon(str(t.get("icon", icon_for(str(t.get("key", ""))))), t.get("col", Color.WHITE), 3)
	pv.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pv.size = b.size
	pv.modulate = Color(1, 1, 1, 0.85)
	b.set_drag_preview(pv)
	return data

func _can_drop_data(_at: Vector2, data) -> bool:
	return on_can_drop.is_valid() and data is Dictionary and bool(on_can_drop.call(data))

func _drop_data(_at: Vector2, data):
	if not on_drop.is_valid():
		return
	on_drop.call(data)
	if g.get("audio") != null:
		g.audio.play("tick", Vector2.ZERO)
	if after.is_valid():
		after.call_deferred()
	g.ui.refresh()

func _fire(cb: Callable, t: Dictionary):
	cb.call(t)
	if g.get("audio") != null:
		g.audio.play("tick", Vector2.ZERO)
	if after.is_valid():
		after.call_deferred()
	g.ui.refresh()

func _draw():
	for i in range(rows * cols):
		var x := i % cols
		var y := i / cols
		if i >= cells:
			continue
		var r := _rect(x, y).grow(-1.0)
		draw_rect(r, SLOT_FILL)
		# inset bevel: dark top-left, lit bottom-right
		draw_line(r.position, Vector2(r.end.x, r.position.y), SLOT_DARK, 2.0)
		draw_line(r.position, Vector2(r.position.x, r.end.y), SLOT_DARK, 2.0)
		draw_line(Vector2(r.position.x, r.end.y), r.end, SLOT_LIT, 1.0)
		draw_line(Vector2(r.end.x, r.position.y), r.end, SLOT_LIT, 1.0)
		if i < ghosts.size() and str(ghosts[i]) != "" and cell >= 22.0:
			var gt: Texture2D = Style.icon(str(ghosts[i]), Style.STEEL_LIGHT, 3)
			draw_texture_rect(gt, r.grow(-cell * 0.18), false, Color(1, 1, 1, 0.22))
	# overflow rows (more than fits): a red wash
	if rows * cols > cells:
		for i in range(cells, rows * cols):
			var occupied := false
			for t in tiles:
				var tx := int(t.x)
				var ty := int(t.y)
				if i % cols >= tx and i % cols < tx + int(t.w) and i / cols >= ty and i / cols < ty + int(t.h):
					occupied = true
			if occupied:
				draw_rect(_rect(i % cols, i / cols).grow(-1.0), Color(1, 0.3, 0.2, 0.18))

# ---------------------------------------------------------------- helpers

## A grid plus the card of its selected tile, added to box. Returns the grid.
static func add(game, box: Container, sel: Dictionary, id: String, spec: Dictionary, actions: Callable, after_cb := Callable(), width := 420.0) -> Control:
	var cur_key := str(sel.get(id, ""))
	spec.selected = cur_key
	spec.after = after_cb
	spec.pick = func(t):
		if str(sel.get(id, "")) == str(t.key):
			sel.erase(id)
		else:
			sel[id] = str(t.key)
	spec.quick = func(t):
		if not actions.is_valid():
			return
		var info: Dictionary = actions.call(t)
		for a in info.get("acts", []):
			if not bool(a[2] if a.size() > 2 else false):
				(a[1] as Callable).call()
				sel.erase(id)
				return
	if not actions.is_valid():
		spec.read_only = true
	var grid := make(game, spec, width)
	box.add_child(grid)
	if cur_key == "" or not actions.is_valid():
		return grid
	for t in spec.get("tiles", []):
		if str(t.key) == cur_key:
			box.add_child(card(game, t, actions.call(t), sel, id, after_cb, width))
			return grid
	sel.erase(id)
	return grid

## The selected item's card: big icon, name, details and action buttons.
static func card(game, t: Dictionary, info: Dictionary, sel: Dictionary, id: String, after_cb: Callable, width: float) -> Control:
	var ui = game.ui
	var col: Color = t.get("col", Color.WHITE)
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.035, 0.06, 0.9)
	sb.border_color = Color(col.r, col.g, col.b, 0.6)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.set_content_margin_all(6)
	pc.add_theme_stylebox_override("panel", sb)
	pc.custom_minimum_size = Vector2(minf(width, 520.0), 0)
	pc.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	pc.set_meta("slot_card", str(t.get("key", "")))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	var ic := Style.icon_rect(str(t.get("icon", icon_for(str(t.get("key", ""))))), 4, col)
	ic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	h.add_child(ic)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var n := int(t.get("n", 1))
	v.add_child(ui.lbl("%s%s" % [str(t.get("name", "")), (" x%d" % n) if n > 1 else ""], 8, col.lightened(0.2)))
	var sub := str(info.get("sub", t.get("sub", "")))
	if sub != "":
		v.add_child(ui.wrap_lbl(sub, 8, ui.C_DIM, maxf(120.0, minf(width, 520.0) - 80.0)))
	var row := HFlowContainer.new()
	for a in info.get("acts", []):
		var cb: Callable = a[1]
		row.add_child(ui.btn(str(a[0]), func():
			cb.call()
			sel.erase(id)
			if after_cb.is_valid():
				after_cb.call_deferred(), bool(a[2]) if a.size() > 2 else false, str(a[3]) if a.size() > 3 else ""))
	if row.get_child_count() > 0:
		v.add_child(row)
	h.add_child(v)
	pc.add_child(h)
	return pc

## Pack-style tiles for [{k, n}] items (loadout.gd keys): each LOOT stack
## is its own tile (size slots wide), each suit piece is PIECE_SIZE wide.
static func item_tiles(lo, items: Array, prefix := "") -> Array:
	var out: Array = []
	var idx := 0
	for it in items:
		var k := str(it.k)
		var n := int(it.n)
		var stacks: Array = []
		var w := 1
		if lo.LOOT.has(k):
			var st := maxi(1, int(lo.LOOT[k].stack))
			w = maxi(1, int(lo.LOOT[k].size))
			var left := n
			while left > 0:
				stacks.append(mini(st, left))
				left -= st
		elif k.begins_with("mag:"):
			var ms := maxi(1, int(lo.p().MAG_STACK))
			var lm := n
			while lm > 0:
				stacks.append(mini(ms, lm))
				lm -= ms
		elif k.begins_with("suit:"):
			w = int(lo.PIECE_SIZE.get(k.split(":")[1], 3))
			for i in range(n):
				stacks.append(1)
		else:
			stacks.append(n)
		for s in stacks:
			out.append({"key": "%s%s#%d" % [prefix, k, idx], "k": k, "name": lo.item_name(k) if k != "cr" else "Credits",
				"n": s, "col": lo.item_col(k), "icon": icon_for(k), "w": w})
			idx += 1
	return out
