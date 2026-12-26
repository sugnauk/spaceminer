extends "res://src/stations/char_panels.gd".Base
## The map on a tube platform: the ring drawn in the shape it runs round the
## station, a disc for each stop, and beside it a key for every area with how
## long the ride is. Pick one (click, or its number) and the train takes you.
## The room gives tube_dests() [{to, name, sub, col, here, time}],
## ride_tube(to), pts (the line) and stops.

const Look := preload("res://src/ui/ui_style.gd")
const ROW := 56.0

var rows: Array = []
var sel := -1
var view: Control
var keys: Array = []
var run := 0.0

func icon_name() -> String:
	return "exchange"

func accent() -> Color:
	return Style.NEON

func rebuild():
	clear()
	rows = room.tube_dests()
	keys = []
	heading("THE TUBE", "Trains run both ways round. Pick a stop.")
	for r in rows:
		if sel < 0 and not r.here:
			sel = int(r.to)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	view = Control.new()
	view.custom_minimum_size = Vector2(330, rows.size() * ROW)
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.draw.connect(_draw_view)
	h.add_child(view)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	for i in range(rows.size()):
		var k := StopKey.new(self, i)
		keys.append(k)
		v.add_child(k)
	box.add_child(h)

func layout():
	if frame == null or not is_inside_tree():
		return
	var vs := get_viewport_rect().size
	var w := minf(760.0, vs.x - 16.0)
	var hh := minf(rows.size() * ROW + 140.0, vs.y - 24.0)
	frame.size = Vector2(w, hh)
	frame.position = ((vs - frame.size) * 0.5).round()
	if view != null:
		view.visible = w > 620.0
	if foot_dev != dev_key():
		build_footer()

func build_footer():
	super()
	for b in footer.get_children():
		if b is Button and b.text == "Leave counter":
			b.text = "Step away"

func _process(dt: float):
	super(dt)
	run += dt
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
	if i < 0 or i >= rows.size() or rows[i].here or rows[i].get("shut", false):
		return
	var r = room
	close()
	r.ride_tube(int(rows[i].to))

func _unhandled_input(e: InputEvent):
	if is_queued_for_deletion():
		return
	if e is InputEventKey and e.pressed and not e.echo:
		var step := 0
		if e.keycode >= KEY_1 and e.keycode < KEY_1 + rows.size():
			get_viewport().set_input_as_handled()
			ride(e.keycode - KEY_1)
			return
		if e.physical_keycode in [KEY_UP, KEY_W]:
			step = -1
		elif e.physical_keycode in [KEY_DOWN, KEY_S]:
			step = 1
		if step != 0:
			var i := posmod(sel + step, rows.size())
			choose(posmod(i + step, rows.size()) if rows[i].here else i)
			get_viewport().set_input_as_handled()
			return
		if e.keycode in [KEY_ENTER, KEY_KP_ENTER] or g.controls.hit(e, "interact"):
			get_viewport().set_input_as_handled()
			ride(sel)
			return
	super(e)

## The ring, true to the way it runs, and a train on the stretch you'd ride.
func _draw_view():
	var pts: PackedVector2Array = room.pts
	var lo := pts[0]
	var hi := pts[0]
	for p in pts:
		lo = lo.min(p)
		hi = hi.max(p)
	var pad := Vector2(34, 34)
	var k := minf((view.size.x - pad.x * 2.0) / (hi.x - lo.x), (view.size.y - pad.y * 2.0) / (hi.y - lo.y))
	var o := (view.size - (hi - lo) * k) * 0.5 - lo * k
	var line := PackedVector2Array()
	for p in pts:
		line.append(p * k + o)
	line.append(line[0])
	view.draw_polyline(line, Color(Style.GUN_DEEP, 1.0), 11.0, true)
	view.draw_polyline(line, Color(Style.STEEL_LIGHT, 0.55), 4.0, true)
	var at: int = rows.filter(func(r): return r.here)[0].to
	if sel >= 0:
		var far: float = room.between(at, sel)
		var way := PackedVector2Array()
		for i in range(25):
			way.append(room.along(room.stop_at(at) + far * i / 24.0)[0] * k + o)
		view.draw_polyline(way, Style.CYAN, 5.0, true)
		view.draw_circle(room.along(room.stop_at(at) + far * smoothstep(0.0, 1.0, fmod(run * 0.55, 1.0)))[0] * k + o, 5.0, Style.WHITE)
	for i in range(rows.size()):
		var p: Vector2 = room.along(room.stop_at(i))[0] * k + o
		var on: bool = i == sel
		view.draw_circle(p, 15.0, Style.GUN_DEEP)
		view.draw_circle(p, 12.0, rows[i].col if not rows[i].here else Style.WHITE)
		if on:
			view.draw_arc(p, 17.0, 0.0, TAU, 32, Style.CYAN, 2.5, true)
		view.draw_string(g.ui.ui_bold, p + Vector2(-12, 6), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, 24, 16, Style.INK)

## One stop's key: its number on its colour, what is there, how long it takes.
class StopKey extends Button:
	var p
	var i := 0

	func _init(panel_, idx: int):
		p = panel_
		i = idx
		flat = true
		custom_minimum_size = Vector2(0, ROW)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		disabled = p.rows[i].here or p.rows[i].get("shut", false)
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
		var c := Vector2(28.0, size.y * 0.5)
		draw_circle(c, 17.0, Color(d.col, 0.4 if d.here else 1.0))
		draw_string(ui.ui_bold, Vector2(c.x - 17.0, c.y + 7.0), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, 34.0, 20, Look.INK)
		var ink: Color = Look.INK if on else (Look.DIM if d.here else Look.WHITE)
		var w := size.x - 58.0
		draw_string(ui.ui_bold, Vector2(56, c.y - 2.0), d.name, HORIZONTAL_ALIGNMENT_LEFT, w, 18, ink)
		draw_string(ui.ui_bold, Vector2(56, c.y + 16.0), "You are here" if d.here else ("Opens when your Cruiser is finished" if d.get("shut", false) else d.sub), HORIZONTAL_ALIGNMENT_LEFT, w, 13, Look.CYAN if d.here else (Look.INK if on else Look.DIM))
		if not d.here:
			draw_string(ui.ui_bold, Vector2(0, c.y - 2.0), "%d s" % roundi(d.time), HORIZONTAL_ALIGNMENT_RIGHT, size.x - 12.0, 16, ink)
