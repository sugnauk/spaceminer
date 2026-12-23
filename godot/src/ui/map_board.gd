extends Control
## The sheet every close-up map lies on (Map > Area and Map > Local): wheel to
## zoom about the pointer, drag to move, pinch on a touch screen, and pins
## that stand on the ground, thin out when they crowd and show their names as
## you come closer. What lies under the pins is drawn by the owner:
##   var b = Board.new(ui)
##   b.span(rect, squash)          # the world it shows and how the camera squashes it
##   b.under = func(ci, b): ...    # the ground, in the board's own pixels (b.px(p), b.k)
##   b.over = func(ci, b): ...     # routes and rings, over the ground, under the pins
##   b.pins = [{p, name, icon, col, z, pri, big, ref}]
##   b.on_pick = func(pin, p): ... # a pin (or {}) and the spot of the world under it

const Style := preload("res://src/ui/ui_style.gd")
const EASE := 14.0

var ui
var g
var rect := Rect2(0, 0, 100, 100)
var sy := 1.0                   # the camera's squash: a step south is this long on the map
var at := Vector2.ZERO          # the world point in the middle
var k := 1.0                    # pixels a world unit
var to_at := Vector2.ZERO
var to_k := 1.0
var k_min := 0.01
var k_max := 1.0
var pin_side := 25.0            # side of a pin's plate
var lv_top := 4                 # how fine a picture under it may get (ui/map_photo.gd)
var pace := 0                   # and frames to rest between two pieces of it
var stem := 13.0                # how far over its spot it stands
var under := Callable()
var over := Callable()
var on_pick := Callable()
var pins: Array = []
var dim := Callable()           # (pin) -> true for one the filter leaves out
var hot = null                  # the pin under the pointer
var mark = null                 # the pin picked out in a list beside the map
var name_k := 0.0               # every pin shows its name from this zoom on
var moved := false              # you have moved the map yourself
var t := 0.0
var _ground: Control
var _pins: Control
var _drag := false
var _from := Vector2.ZERO
var _far := 0.0
var _fit := true
var _touch := {}

func _init(owner_ui):
	ui = owner_ui
	g = ui.g
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_ground = _layer(_draw_ground)
	_pins = _layer(_draw_pins)

func _layer(fn: Callable) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.draw.connect(fn)
	add_child(c)
	return c

func span(r: Rect2, squash := 1.0):
	rect = r
	sy = squash
	_fit = true

## The zoom that shows all of it.
func whole() -> float:
	return minf(size.x / rect.size.x, size.y / (rect.size.y * sy))

func fit():
	k_min = whole() * 0.96
	to_at = rect.get_center()
	to_k = whole()
	at = to_at
	k = to_k
	_fit = false

func look(p: Vector2, zoom_: float, now := false):
	if _fit and size.x > 1.0:
		fit()
	to_k = clampf(zoom_, k_min, k_max)
	to_at = _held(p, to_k)
	if now:
		at = to_at
		k = to_k

func px(p: Vector2, z := 0.0) -> Vector2:
	return size * 0.5 + Vector2((p.x - at.x) * k, (p.y - at.y) * k * sy - z * k)

func world(q: Vector2) -> Vector2:
	var d := (q - size * 0.5) / k
	return at + Vector2(d.x, d.y / sy)

## The part of the world in view.
func seen() -> Rect2:
	return Rect2(world(Vector2.ZERO), Vector2(size.x / k, size.y / (k * sy)))

func zoom(q: Vector2, f: float):
	var was := world(q)
	to_k = clampf(to_k * f, k_min, k_max)
	var d := (q - size * 0.5) / to_k
	to_at = _held(was - Vector2(d.x, d.y / sy), to_k)
	moved = true

## Keeps the map in its frame: what is smaller than the view stays centred.
func _held(p: Vector2, z: float) -> Vector2:
	var half := Vector2(size.x, size.y / sy) / z * 0.5
	var c := rect.get_center()
	var room := (rect.size * 0.5 - half * 0.82).max(Vector2.ZERO)
	return p.clamp(c - room, c + room)

func _process(dt: float):
	t += dt
	if size.x < 2.0:
		return
	if _fit:
		fit()
	var e := 1.0 - exp(-EASE * dt)
	at = at.lerp(to_at, e)
	k = lerpf(k, to_k, e)
	_ground.queue_redraw()
	_pins.queue_redraw()

func _gui_input(e: InputEvent):
	if e is InputEventMouseButton:
		if e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom(e.position, 1.25)
			accept_event()
		elif e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom(e.position, 0.8)
			accept_event()
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				_drag = true
				_from = e.position
				_far = 0.0
			elif _drag:
				_drag = false
				if _far < 6.0 and on_pick.is_valid():
					var pin = pin_at(e.position)
					on_pick.call(pin if pin != null else {}, world(e.position))
			accept_event()
	elif e is InputEventMouseMotion:
		if _drag:
			_far += e.relative.length()
			if _far >= 6.0:
				_slide(e.relative)
		else:
			hot = pin_at(e.position)
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if hot != null else Control.CURSOR_ARROW
	elif e is InputEventMagnifyGesture:
		zoom(e.position, e.factor)
		accept_event()
	elif e is InputEventScreenTouch:
		if e.pressed:
			_touch[e.index] = e.position
		else:
			_touch.erase(e.index)
	elif e is InputEventScreenDrag and _touch.size() == 2 and _touch.has(e.index):
		var other: Vector2 = _touch.values()[0] if _touch.keys()[1] == e.index else _touch.values()[1]
		var was: float = (_touch[e.index] as Vector2).distance_to(other)
		_touch[e.index] = e.position
		_far = 99.0
		if was > 8.0:
			zoom((e.position + other) * 0.5, e.position.distance_to(other) / was)
		accept_event()

func _slide(d: Vector2):
	to_at = _held(to_at - Vector2(d.x, d.y / sy) / to_k, to_k)
	at = to_at
	moved = true

# ------------------------------------------------------------------ drawing

func _draw():
	draw_rect(Rect2(Vector2.ZERO, size), Color("#050b12"))

func _draw_ground():
	if size.x < 2.0 or _fit:
		return
	if under.is_valid():
		under.call(_ground, self)
	if over.is_valid():
		over.call(_ground, self)

func _off(pin: Dictionary) -> bool:
	return dim.is_valid() and dim.call(pin)

func _spot(pin: Dictionary) -> Vector2:
	return px(pin.p, float(pin.get("z", 0.0)))

func pin_at(q: Vector2):
	var best = null
	var bd := 18.0
	for pin in pins:
		if not pin.get("up", false):
			continue
		var d := (_spot(pin) - Vector2(0, stem + pin_side * 0.5)).distance_to(q)
		if d < bd:
			bd = d
			best = pin
	return best

func _draw_pins():
	if _fit:
		return
	var order := pins.duplicate()
	# the one you point at first, then by weight: first come keeps its place
	order.sort_custom(func(a, b): return _weight(a) > _weight(b))
	var taken: Array = []
	var shown: Array = []
	var room := Rect2(Vector2.ZERO, size).grow(-2.0)
	for pin in order:
		pin.up = false
		var c := _spot(pin)
		if _off(pin) and pin != hot or not room.grow(-4.0).has_point(c):
			continue
		var box := Rect2(c - Vector2(pin_side * 0.5, stem + pin_side), Vector2(pin_side, pin_side))
		if not room.encloses(box):
			box.position = box.position.clamp(room.position, room.end - box.size)
		var clash := false
		for q in taken:
			clash = clash or (q as Rect2).intersects(box.grow(-3.0))
		if clash:
			_ground_dot(c, pin.col)
			continue
		taken.append(box)
		pin.up = true
		shown.append([pin, c, box])
	for i in range(shown.size() - 1, -1, -1):
		_plate(shown[i][0], shown[i][1], shown[i][2])
	for s in shown:
		var pin: Dictionary = s[0]
		if pin == hot or pin == mark or pin.get("big", false) or (name_k > 0.0 and k >= name_k):
			_name(pin, s[2], taken, pin == hot or pin == mark)

func _weight(pin: Dictionary) -> float:
	return float(pin.get("pri", 0.0)) + (100.0 if pin == hot else 0.0) + (50.0 if pin == mark else 0.0)

func _ground_dot(c: Vector2, col: Color):
	_pins.draw_circle(c, 3.6, Color(0.01, 0.03, 0.05, 0.85), true, -1.0, true)
	_pins.draw_circle(c, 2.4, col, true, -1.0, true)

func _plate(pin: Dictionary, c: Vector2, box: Rect2):
	var col: Color = pin.col
	var lit: bool = pin == hot or pin == mark
	_pins.draw_line(Vector2(c.x, box.end.y), c, Color(col, 0.9), 2.0, true)
	_pins.draw_circle(c, 3.0, col, true, -1.0, true)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.025, 0.07, 0.105, 0.95) if not lit else col.lerp(Color.WHITE, 0.35)
	st.border_color = col if not lit else Color.WHITE
	st.set_border_width_all(2)
	st.set_corner_radius_all(6)
	st.shadow_color = Color(0, 0, 0, 0.5)
	st.shadow_size = 4
	_pins.draw_style_box(st, box)
	var icon := Style.icon(str(pin.get("icon", "map")), col, 2)
	_pins.draw_texture_rect(icon, box.grow(-3.0), false)

func _name(pin: Dictionary, box: Rect2, taken: Array, force: bool):
	var font: Font = ui.ui_bold
	var fs: int = ui.fs(8) - 1
	var s := str(pin.name)
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	for way in [Vector2(box.end.x + 3.0, box.position.y + 3.0), Vector2(box.position.x - w - 15.0, box.position.y + 3.0), Vector2(box.get_center().x - w * 0.5 - 6.0, box.position.y - fs - 9.0)]:
		var r := Rect2(way, Vector2(w + 12.0, fs + 6.0))
		if not Rect2(Vector2.ZERO, size).encloses(r):
			continue
		var clash := false
		for q in taken:
			clash = clash or (q as Rect2).intersects(r)
		if clash and not force:
			continue
		taken.append(r)
		var st := StyleBoxFlat.new()
		st.bg_color = Color(0.02, 0.05, 0.08, 0.88)
		st.set_corner_radius_all(4)
		_pins.draw_style_box(st, r)
		_pins.draw_string(font, Vector2(r.position.x + 6.0, r.position.y + fs + 1.0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE if force else (pin.col as Color).lerp(Color.WHITE, 0.55))
		return

## A caption written on the ground itself, wide and quiet: a district, a field.
func caption(ci: CanvasItem, p: Vector2, s: String, col: Color, big := 1.0, sub := ""):
	var font: Font = ui.ui_bold
	var fs := int(ui.fs(8) * big)
	var c := px(p)
	var wide := s.to_upper()
	var w := font.get_string_size(wide, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	for o in [Vector2(1.5, 1.5), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		ci.draw_string(font, c + Vector2(-w * 0.5, 0) + o, wide, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0, 0.02, 0.04, 0.8 * col.a))
	ci.draw_string(font, c + Vector2(-w * 0.5, 0), wide, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
	if sub != "":
		var f2 := int(ui.fs(8) - 2)
		var w2 := font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, f2).x
		ci.draw_string(font, c + Vector2(-w2 * 0.5 + 1, f2 + 5), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, f2, Color(0, 0.02, 0.04, 0.9 * col.a))
		ci.draw_string(font, c + Vector2(-w2 * 0.5, f2 + 4), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, f2, Color(1, 1, 1, 0.75 * col.a))

## A line along world points, dashes running toward its end.
func run(ci: CanvasItem, pts: PackedVector2Array, col: Color, w := 3.0):
	if pts.size() < 2:
		return
	var q := PackedVector2Array()
	for p in pts:
		q.append(px(p))
	ci.draw_polyline(q, Color(0.0, 0.03, 0.05, 0.75), w + 3.0, true)
	ci.draw_polyline(q, Color(col, 0.45), w, true)
	var step := 14.0
	var s := fmod(t * 26.0, step)
	for i in range(q.size() - 1):
		var d := q[i].distance_to(q[i + 1])
		var dir := (q[i + 1] - q[i]) / maxf(d, 0.001)
		while s < d:
			ci.draw_line(q[i] + dir * s, q[i] + dir * minf(d, s + 7.0), Color.WHITE.lerp(col, 0.25), w, true)
			s += step
		s -= d

## You: a bright arrow in a ring.
func you(ci: CanvasItem, p: Vector2, face: float):
	var c := px(p)
	var beat := fmod(t * 0.7, 1.0)
	var z := pin_side / 25.0
	ci.draw_arc(c, (10.0 + beat * 16.0) * z, 0, TAU, 40, Color(Style.CYAN, 0.7 * (1.0 - beat)), 2.0, true)
	ci.draw_circle(c, 12.0 * z, Color(0.02, 0.07, 0.1, 0.85), true, -1.0, true)
	ci.draw_arc(c, 12.0 * z, 0, TAU, 32, Style.CYAN, 2.0 * z, true)
	var f := Vector2.from_angle(face)
	f = Vector2(f.x, f.y * sy).normalized()
	var s := f.orthogonal()
	ci.draw_colored_polygon(PackedVector2Array([c + f * 9.0 * z, c + (s - f) * 6.0 * z, c - f * 3.0 * z, c - (s + f) * 6.0 * z]), Color.WHITE)
