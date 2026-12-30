extends "res://src/stations/char_panels.gd".Base
## The stop picker of every train and tram: a station's tube, its trams and a
## city's mag-train all open this one. On the left the train itself, live in 3D,
## over the line in the shape it really runs; on the right a key for each stop,
## strung on the line: its number and colour, what is there and how long the
## ride is. Pick one (click, tap, or its number) and you walk aboard.
##
## The room gives transit() -> {
##   title, sub       what it is called, and a line under that
##   train            [[model, how far along the train from its middle, turned round], ...]
##   lines            the tracks as points in the room (a loop ends where it begins); yours first
##   stops            [{to, name, sub, col, here, time, p (where it is), shut (why not, "" if open)}]
##   way              Callable(to) -> the points you would ride along
## } and ride_stop(to). What you see on the ride is transit_hud.gd.

const Look := preload("res://src/ui/ui_style.gd")
const Models := preload("res://src/ui/stage3d.gd")
const ROW := 56.0
const SIDE_W := 330.0
const TRAIN_H := 104.0
const LEAST := 250.0            # the least height of the left side
const REST := 136.0             # what the plate takes besides the stops
## The colour of what is at a stop, the same on every line.
const COL := {"ship": Color("#ffd98a"), "trade": Color("#6fc0ff"), "shops": Color("#ff8fc0"), "food": Color("#ffc48a"), "ships": Color("#6fe0c4"), "plain": Color("#b9c8e8")}

var tr := {}
var rows: Array = []
var sel := -1
var side: VBoxContainer
var slot: Control
var view: Control
var stage
var keys: Array = []
var run := 0.0
var row_h := ROW

func icon_name() -> String:
	return "exchange"

func accent() -> Color:
	return Style.NEON

func leave_text() -> String:
	return "Step away"

func rebuild():
	clear()
	tr = room.transit()
	if g.touch and not is_in_group("full_panel"):     # it fills a phone: no Wristlink chip on top (onfoot/wristlink.gd)
		add_to_group("full_panel")
	rows = tr.stops
	keys = []
	heading(str(tr.title), str(tr.sub))
	# a phone is low: closer keys, so that five stops still show at once
	var room_h: float = g.get_viewport().get_visible_rect().size.y - 24.0 - REST
	row_h = clampf(room_h / rows.size(), 44.0, ROW)
	for i in range(rows.size()):
		if sel < 0 and open(i):
			sel = i
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	side = VBoxContainer.new()
	side.add_theme_constant_override("separation", 0)
	side.custom_minimum_size = Vector2(SIDE_W, maxf(minf(LEAST, room_h), rows.size() * row_h))
	side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot = Control.new()
	slot.custom_minimum_size = Vector2(SIDE_W, TRAIN_H)
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	side.add_child(slot)
	view = Control.new()
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.draw.connect(_draw_view)
	side.add_child(view)
	h.add_child(side)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	for i in range(rows.size()):
		var k := StopKey.new(self, i)
		keys.append(k)
		v.add_child(k)
	if stage == null:
		stage = Models.new(g)
	box.add_child(Models.under(stage, h, true))
	_show_train()

## The train as it stands at the platform, coupled together.
func _show_train():
	stage.begin()
	var parts: Array = tr.train
	var extra: Array = []
	for i in range(1, parts.size()):
		extra.append({"model": parts[i][0], "p": Vector3(float(parts[i][1]) - float(parts[0][1]), 0, 0)})
	stage.show_item("train", slot, str(parts[0][0]), {"lie": "up", "yaw": -1.12, "pitch": 0.3, "fit": true, "room": 0.96, "clip": true, "extra": extra})
	stage.finish()

func open(i: int) -> bool:
	return i >= 0 and i < rows.size() and not rows[i].here and str(rows[i].shut) == ""

func layout():
	if frame == null or not is_inside_tree():
		return
	var vs := get_viewport_rect().size
	var w := minf(760.0, vs.x - 16.0)
	var wide := w > 620.0
	var hh := minf(maxf(rows.size() * row_h, LEAST if wide else 0.0) + REST + 4.0, vs.y - 24.0)
	frame.size = Vector2(w, hh)
	frame.position = ((vs - frame.size) * 0.5).round()
	if side != null:
		side.visible = wide
		stage.visible = wide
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
	if i == sel or not open(i):
		return
	sel = i
	g.audio.play("tick", Vector2.ZERO, -10.0)
	for k in keys:
		k.queue_redraw()

func ride(i: int):
	if not open(i):
		return
	var r = room
	var to = rows[i].to
	close()
	r.ride_stop(to)

func _unhandled_input(e: InputEvent):
	if is_queued_for_deletion():
		return
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode >= KEY_1 and e.keycode < KEY_1 + rows.size():
			get_viewport().set_input_as_handled()
			ride(e.keycode - KEY_1)
			return
		var step := 0
		if e.physical_keycode in [KEY_UP, KEY_W]:
			step = -1
		elif e.physical_keycode in [KEY_DOWN, KEY_S]:
			step = 1
		if step != 0:
			for n in range(1, rows.size()):
				if open(posmod(sel + step * n, rows.size())):
					choose(posmod(sel + step * n, rows.size()))
					break
			get_viewport().set_input_as_handled()
			return
		if e.keycode in [KEY_ENTER, KEY_KP_ENTER] or g.controls.hit(e, "interact"):
			get_viewport().set_input_as_handled()
			ride(sel)
			return
	super(e)

## The line, true to the way it runs, and a train on the stretch you'd ride.
func _draw_view():
	var lines: Array = tr.lines
	var lo: Vector2 = lines[0][0]
	var hi := lo
	for l in lines:
		for p in l:
			lo = lo.min(p)
			hi = hi.max(p)
	var pad := Vector2(30, 26)
	var far := (hi - lo).max(Vector2(1, 1))
	var k := minf((view.size.x - pad.x * 2.0) / far.x, (view.size.y - pad.y * 2.0) / far.y)
	var o := (view.size - (hi - lo) * k) * 0.5 - lo * k
	for i in range(lines.size() - 1, -1, -1):
		var l := PackedVector2Array()
		for p in lines[i]:
			l.append(p * k + o)
		view.draw_polyline(l, Color(Style.GUN_DEEP, 1.0), 11.0, true)
		view.draw_polyline(l, Color(Style.STEEL_LIGHT, 0.55 if i == 0 else 0.28), 4.0, true)
	if sel >= 0:
		var way := PackedVector2Array()
		for p in tr.way.call(rows[sel].to):
			way.append(p * k + o)
		view.draw_polyline(way, Style.CYAN, 5.0, true)
		view.draw_circle(on_way(way, smoothstep(0.0, 1.0, fmod(run * 0.55, 1.0))), 5.0, Style.WHITE)
	for i in range(rows.size()):
		var p: Vector2 = rows[i].p * k + o
		view.draw_circle(p, 15.0, Style.GUN_DEEP)
		view.draw_circle(p, 12.0, Style.WHITE if rows[i].here else rows[i].col)
		if i == sel:
			view.draw_arc(p, 17.0, 0.0, TAU, 32, Style.CYAN, 2.5, true)
		view.draw_string(g.ui.ui_bold, p + Vector2(-12, 6), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, 24, 16, Style.INK)

static func on_way(l: PackedVector2Array, u: float) -> Vector2:
	var all := 0.0
	for i in range(l.size() - 1):
		all += l[i].distance_to(l[i + 1])
	var left := all * u
	for i in range(l.size() - 1):
		var d := l[i].distance_to(l[i + 1])
		if left <= d and d > 0.0:
			return l[i].lerp(l[i + 1], left / d)
		left -= d
	return l[-1]

## One stop's key: its number on its colour, strung on the line; what is there,
## how long it takes.
class StopKey extends Button:
	var p
	var i := 0

	func _init(panel_, idx: int):
		p = panel_
		i = idx
		flat = true
		custom_minimum_size = Vector2(0, p.row_h)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		disabled = not p.open(i)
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
		if i > 0:
			draw_line(Vector2(c.x, 0), c, Look.STEEL_LIGHT, 4.0)
		if i < p.rows.size() - 1:
			draw_line(c, Vector2(c.x, size.y), Look.STEEL_LIGHT, 4.0)
		draw_circle(c, 20.0, Look.GUN_DEEP)
		draw_circle(c, 17.0, Look.WHITE if d.here else d.col)
		draw_string(ui.ui_bold, Vector2(c.x - 17.0, c.y + 7.0), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, 34.0, 20, Look.INK)
		var ink: Color = Look.INK if on else (Look.DIM if not p.open(i) else Look.WHITE)
		var w := size.x - 58.0
		draw_string(ui.ui_bold, Vector2(58, c.y - 2.0), d.name, HORIZONTAL_ALIGNMENT_LEFT, w - 48.0, 18, ink)
		draw_string(ui.ui_bold, Vector2(58, c.y + 16.0), "You are here" if d.here else (str(d.shut) if str(d.shut) != "" else d.sub), HORIZONTAL_ALIGNMENT_LEFT, w - 8.0, 13, Look.CYAN if d.here else (Look.INK if on else Look.DIM))
		if not d.here:
			draw_string(ui.ui_bold, Vector2(0, c.y - 2.0), "%d s" % roundi(d.time), HORIZONTAL_ALIGNMENT_RIGHT, size.x - 12.0, 16, ink)
