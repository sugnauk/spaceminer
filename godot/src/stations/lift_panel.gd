extends "res://src/stations/char_panels.gd".Base
## The panel in a lift: a cutaway of the building with a car in its shaft on
## the left, a key for every floor on the right. Point at a key and the car
## runs to that floor in the cutaway; press it (or its number) and you ride.
##
## The room gives lift_dests() [{to, label, sub, here}], top floor to bottom
## or in any order that reads well, ride_to(to), and lift_here() when you
## aren't on one of those floors. A label like "L2  MARKET" puts 2 on the key.

const Look := preload("res://src/ui/ui_style.gd")
const Keys := preload("res://src/ui/kiosk.gd")
const ROW := 58.0
const KEY_R := 19.0

var rows: Array = []            # [{to, num, name, sub, here}]
var sel := 0
var shown := 0.0                # where the cutaway's car is, in rows
var view: Control
var keys: Array = []

func _init(game, r):
	super(game, r)

func icon_name() -> String:
	return "exchange"

func accent() -> Color:
	return Style.NEON

## Floors in the order they stack: [{to, num, name, sub, here}].
func floors() -> Array:
	var out: Array = []
	if room.has_method("lift_here"):
		out.append({"to": 0, "num": "", "name": str(room.lift_here()).capitalize(), "sub": "You are here", "here": true})
	for d in room.lift_dests():
		var nm := str(d.label)
		var num := ""
		if nm.length() > 2 and nm[0] == "L" and nm.substr(1, nm.find("  ") - 1).is_valid_int():
			num = nm.substr(1, nm.find("  ") - 1)
			nm = nm.substr(nm.find("  ") + 2)
		out.append({"to": int(d.to), "num": num, "name": nm.capitalize(), "sub": str(d.sub), "here": bool(d.get("here", false))})
	# highest first: numbered floors, then the hangar under them all
	var level := func(x: Dictionary) -> int: return int(x.num) if x.num != "" else (-1 if int(x.to) < 0 and not x.here else 0)
	var order := range(out.size())
	order.sort_custom(func(a, b): return level.call(out[a]) > level.call(out[b]) if level.call(out[a]) != level.call(out[b]) else a < b)
	return order.map(func(i): return out[i])

func rebuild():
	clear()
	rows = floors()
	keys = []
	heading("LIFT", "Pick a floor.")
	var at := 0
	sel = -1
	for i in range(rows.size()):
		if rows[i].here:
			at = i
	# the next floor up to begin with, or down from the top
	for i in range(at - 1, -1, -1) + range(at + 1, rows.size()):
		if not rows[i].here:
			sel = i
			break
	shown = float(at)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	view = Control.new()
	view.custom_minimum_size = Vector2(120, rows.size() * ROW)
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.draw.connect(_draw_view)
	h.add_child(view)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	for i in range(rows.size()):
		var k := FloorKey.new(self, i)
		keys.append(k)
		v.add_child(k)
	box.add_child(h)

func layout():
	if frame == null or not is_inside_tree():
		return
	var vs := get_viewport_rect().size
	var w := minf(500.0, vs.x - 16.0)
	var hh := minf(rows.size() * ROW + 132.0, vs.y - 24.0)
	frame.size = Vector2(w, hh)
	# beside you, not over you
	frame.position = Vector2(minf(vs.x * 0.5 + 90.0, vs.x - w - 12.0), (vs.y - hh) * 0.5).round()
	if foot_dev != dev_key():
		build_footer()

func build_footer():
	super()
	for b in footer.get_children():
		if b is Button and b.text == "Leave counter":
			b.text = "Step away"
	if not g.touch and g.controls.shown_device() != "pad":
		footer.add_child(Keys.key_chip(g, Keys.key_for(g, "interact"), Style.WHITE))
		footer.add_child(g.ui.lbl("Ride", 8, g.ui.C_DIM))

func _process(dt: float):
	super(dt)
	if rows.is_empty():
		return
	var want := float(sel if sel >= 0 else 0)
	shown = move_toward(shown, want, dt * (2.0 + 6.0 * absf(want - shown)))
	if view != null and is_instance_valid(view):
		view.queue_redraw()

func choose(i: int):
	if i == sel or i < 0 or i >= rows.size() or rows[i].here:
		return
	sel = i
	g.audio.play("tick", Vector2.ZERO, -10.0)
	for k in keys:
		k.queue_redraw()

func ride(i: int):
	if i < 0 or i >= rows.size() or rows[i].here:
		return
	var r = room
	var to := int(rows[i].to)
	close()
	r.ride_to(to)

func _unhandled_input(e: InputEvent):
	if is_queued_for_deletion():
		return
	if e is InputEventKey and e.pressed and not e.echo:
		var n := -1
		if e.keycode >= KEY_1 and e.keycode <= KEY_9:
			n = e.keycode - KEY_0
		for i in range(rows.size()):
			if n > 0 and rows[i].num == str(n):
				ride(i)
				get_viewport().set_input_as_handled()
				return
		var step := 0
		if e.physical_keycode in [KEY_UP, KEY_W]:
			step = -1
		elif e.physical_keycode in [KEY_DOWN, KEY_S]:
			step = 1
		if step != 0:
			var i := sel + step
			while i >= 0 and i < rows.size() and rows[i].here:
				i += step
			choose(i)
			get_viewport().set_input_as_handled()
			return
		if e.keycode in [KEY_ENTER, KEY_KP_ENTER] or g.controls.hit(e, "interact"):
			get_viewport().set_input_as_handled()
			ride(sel)
			return
	super(e)

## The building cut open: a slab and lit windows a floor, the shaft up the
## side of it and the car running to the floor you point at.
func _draw_view():
	var w := view.size.x
	var n := rows.size()
	var hull := Rect2(4.0, 4.0, w - 8.0, n * ROW - 8.0)
	view.draw_rect(hull, Color(Style.GUN_DEEP, 0.75))
	view.draw_rect(hull, Color(Style.NEON, 0.55), false, 1.5)
	var sx := hull.end.x - 34.0
	for i in range(n):
		var y := i * ROW
		var on: bool = i == sel
		var top := y + 8.0
		var c: Color = Style.CYAN if on else (Style.STEEL_LIGHT if rows[i].here else Style.STEEL)
		var room_r := Rect2(hull.position.x + 6.0, top, sx - hull.position.x - 12.0, ROW - 16.0)
		view.draw_rect(room_r, Color(c, 0.28 if on else 0.13))
		for k in range(4):                             # what's on the floor, as lit blocks
			var bh := 8.0 + float((i * 7 + k * 5) % 4) * 6.0
			view.draw_rect(Rect2(room_r.position.x + 5.0 + k * 15.0, room_r.end.y - bh, 10.0, bh), Color(c, 0.85 if on else 0.45))
		view.draw_line(Vector2(hull.position.x, y + ROW - 5.0), Vector2(sx - 2.0, y + ROW - 5.0), Color(c, 0.9), 2.0)
	# shaft and car
	view.draw_rect(Rect2(sx, 8.0, 26.0, n * ROW - 16.0), Color(0, 0, 0, 0.5))
	for x in [sx + 4.0, sx + 22.0]:
		view.draw_line(Vector2(x, 8.0), Vector2(x, n * ROW - 8.0), Color(Style.STEEL_LIGHT, 0.5), 1.0)
	var cy := shown * ROW + 12.0
	view.draw_line(Vector2(sx + 13.0, 8.0), Vector2(sx + 13.0, cy), Color(Style.DIM, 0.8), 1.0)
	view.draw_rect(Rect2(sx + 1.0, cy - 3.0, 24.0, ROW - 18.0), Color(Style.CYAN, 0.2))
	view.draw_rect(Rect2(sx + 4.0, cy, 18.0, ROW - 24.0), Style.ACCENT)
	view.draw_line(Vector2(sx + 13.0, cy + 3.0), Vector2(sx + 13.0, cy + ROW - 27.0), Style.GUN, 2.0)

## One floor's key: a round lit button with its number, the floor and what's
## on it.
class FloorKey extends Button:
	var p
	var i := 0

	func _init(panel_, idx: int):
		p = panel_
		i = idx
		flat = true
		custom_minimum_size = Vector2(0, ROW)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		disabled = p.rows[i].here
		text = ""
		tooltip_text = ""
		for st in ["normal", "hover", "pressed", "disabled", "focus"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())
		mouse_entered.connect(func(): p.choose(i))
		focus_entered.connect(func(): p.choose(i))
		pressed.connect(func(): p.ride(i))

	func _draw():
		var d: Dictionary = p.rows[i]
		var on: bool = i == p.sel
		var ui = p.g.ui
		if on:
			draw_style_box(Look.tab_line(Look.NEON, true), Rect2(Vector2(0, 3), size - Vector2(0, 6)))
		var c := Vector2(30.0, size.y * 0.5)
		draw_circle(c, KEY_R + 3.0, Color(Look.STEEL_LIGHT, 0.35))
		draw_circle(c, KEY_R, Look.ACCENT if on else Look.GUN)
		draw_arc(c, KEY_R, 0.0, TAU, 40, Look.CYAN if on else Look.STEEL_LIGHT, 2.0, true)
		var ink: Color = Look.INK if on else (Look.DIM if d.here else Look.WHITE)
		if d.num != "":
			draw_string(ui.ui_bold, Vector2(c.x - KEY_R, c.y + 7.0), d.num, HORIZONTAL_ALIGNMENT_CENTER, KEY_R * 2.0, 20, ink)
		elif d.here:
			draw_circle(c, 5.0, Look.CYAN)
		else:                                          # the way down to a ship
			draw_colored_polygon(PackedVector2Array([c + Vector2(-8, -5), c + Vector2(8, -5), c + Vector2(0, 8)]), ink)
		var x := 62.0
		draw_string(ui.ui_bold, Vector2(x, c.y - 2.0), d.name, HORIZONTAL_ALIGNMENT_LEFT, size.x - x - 6.0, 18, ink)
		draw_string(ui.ui_font if ui.get("ui_font") != null else ui.ui_bold, Vector2(x, c.y + 16.0), "You are here" if d.here else d.sub, HORIZONTAL_ALIGNMENT_LEFT, size.x - x - 6.0, 14, Look.CYAN if d.here else (Look.INK if on else Look.DIM))
