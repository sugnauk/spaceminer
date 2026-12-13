extends Control
## Landscape touch controls. One control tracks every finger itself, because
## Godot only turns the first finger into mouse input: you can steer with one
## thumb while holding MINE or BOOST with the other.
##
## Left half:   floating analogue stick (appears where the thumb lands).
## Right side:  MINE, BOOST, DROP (unload) are held; HOME and the small
##              buttons under the minimap are tapped.
## Free area:   tap to set a waypoint, pinch with two fingers to zoom.
##              On foot the pinch and + / - zoom the walking camera instead
##              (src/onfoot/foot_zoom.gd).

const FootZoom := preload("res://src/onfoot/foot_zoom.gd")

var g
var fingers := {}          # index -> {kind, id, start, pos, t}
var stick_origin := Vector2.ZERO
var stick_vec := Vector2.ZERO
var stick_finger := -1
var pinch_dist := 0.0

const STICK_R := 46.0
const DEAD := 0.14
# gunmetal pads with steel rims; orange when held (voxel concept palette)
const C_FILL := Color(0.11, 0.14, 0.18, 0.55)
const C_LINE := Color(0.62, 0.68, 0.76, 0.6)
const C_ON := Color(0.95, 0.6, 0.17, 0.5)
const C_HOT := Color(1.0, 0.77, 0.34, 0.95)
const C_TEXT := Color(0.9, 0.93, 0.96, 0.95)

func _init(game):
	g = game
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

## Button layout for the current screen size: [id, label, centre, radius, hold].
func buttons() -> Array:
	var W := size.x
	var H := size.y
	var top: float = g.ui.minimap_bottom() + 8.0
	var list := [
		["mine", "MINE", Vector2(W - 62, H - 62), 38.0, true],
		["boost", "BOOST", Vector2(W - 146, H - 40), 25.0, true],
		["unload", "DROP", Vector2(W - 140, H - 108), 23.0, true],
		["home", "HOME", Vector2(W - 60, H - 146), 23.0, false],
		["missile", "MSL", Vector2(W - 216, H - 40), 20.0, false],
		["flares", "FLR", Vector2(W - 212, H - 100), 18.0, false],
		["ping", "SCAN", Vector2(W - 128, H - 172), 18.0, false],
	]
	# small square buttons in two columns under the minimap
	var small := [["cmd", "CMD"], ["map", "MAP"], ["menu", "MENU"], ["overlay", "INFO"], ["zoom_in", "+"], ["zoom_out", "-"]]
	if OS.has_feature("web") or OS.has_feature("mobile"):
		small.append(["full", "FULL"])
	for i in range(small.size()):
		var col := i % 2
		var row := i / 2
		list.append([small[i][0], small[i][1], Vector2(W - 48 + col * 26 - 26, top + 13 + row * 28), 12.0, false])
	return list

func hit(pos: Vector2) -> Array:
	for b in buttons():
		var r: float = b[3] + (8.0 if b[3] > 14.0 else 3.0)   # generous finger slop
		if pos.distance_to(b[2]) <= r:
			return b
	return []

func active() -> bool:
	return visible and not g.ui.win.visible and not g.ui.blocking()

func _input(e):
	if not active():
		if not fingers.is_empty():
			release_all()
		return
	if e is InputEventScreenTouch:
		if e.pressed:
			press(e.index, e.position)
		else:
			lift(e.index, e.position)
		get_viewport().set_input_as_handled()
	elif e is InputEventScreenDrag:
		drag(e.index, e.position)
		get_viewport().set_input_as_handled()

func press(i: int, pos: Vector2):
	var b := hit(pos)
	if not b.is_empty():
		fingers[i] = {"kind": "button", "id": b[0], "start": pos, "pos": pos, "t": g.time}
		if b[4]:
			Input.action_press(b[0])
		else:
			tap(b[0])
		g.audio.play("tick", Vector2.ZERO, -8.0)
	elif pos.x < size.x * 0.45 and stick_finger < 0 and not on_minimap(pos):
		fingers[i] = {"kind": "stick", "start": pos, "pos": pos, "t": g.time}
		stick_finger = i
		stick_origin = pos
		stick_vec = Vector2.ZERO
	else:
		fingers[i] = {"kind": "free", "start": pos, "pos": pos, "t": g.time}
		pinch_dist = 0.0
	queue_redraw()

func drag(i: int, pos: Vector2):
	if not fingers.has(i):
		return
	var f: Dictionary = fingers[i]
	f.pos = pos
	if f.kind == "stick":
		var d: Vector2 = (pos - stick_origin) / STICK_R
		if d.length() > 1.0:
			# the base follows a thumb that slides past the rim
			stick_origin = pos - d.normalized() * STICK_R
			d = d.normalized()
		stick_vec = d
		apply_stick()
	elif f.kind == "free":
		var free := free_fingers()
		if free.size() >= 2:
			var dist: float = free[0].pos.distance_to(free[1].pos)
			if pinch_dist > 0.0:
				zoom_by(dist / pinch_dist)
			pinch_dist = dist
	queue_redraw()

func lift(i: int, pos: Vector2):
	if not fingers.has(i):
		return
	var f: Dictionary = fingers[i]
	fingers.erase(i)
	match str(f.kind):
		"button":
			if Input.is_action_pressed(str(f.id)) and InputMap.has_action(str(f.id)):
				Input.action_release(str(f.id))
		"stick":
			stick_finger = -1
			stick_vec = Vector2.ZERO
			apply_stick()
		"free":
			# a short, still tap in open space sets a waypoint
			var quick: bool = g.time - float(f.t) < 0.35 and pos.distance_to(f.start) < 14.0
			if quick and free_fingers().is_empty() and pinch_dist == 0.0 and not on_minimap(pos):
				g.set_waypoint(g.to_local(g.get_canvas_transform().affine_inverse() * pos))
			if free_fingers().size() < 2:
				pinch_dist = 0.0
	queue_redraw()

func free_fingers() -> Array:
	var out: Array = []
	for k in fingers:
		if fingers[k].kind == "free":
			out.append(fingers[k])
	return out

func on_minimap(pos: Vector2) -> bool:
	var m: Control = g.ui.minimap
	return Rect2(m.global_position, m.size * g.ui.ui_scale).has_point(pos)

func apply_stick():
	var v := stick_vec if stick_vec.length() > DEAD else Vector2.ZERO
	# rescale so the dead zone does not eat the start of the throw
	if v != Vector2.ZERO:
		v = v.normalized() * inverse_lerp(DEAD, 1.0, v.length())
	set_strength("move_right", maxf(v.x, 0.0))
	set_strength("move_left", maxf(-v.x, 0.0))
	set_strength("move_down", maxf(v.y, 0.0))
	set_strength("move_up", maxf(-v.y, 0.0))

func set_strength(a: String, s: float):
	if s > 0.0:
		Input.action_press(a, s)
	else:
		Input.action_release(a)

func release_all():
	for i in fingers:
		var f: Dictionary = fingers[i]
		if f.kind == "button" and InputMap.has_action(str(f.id)):
			Input.action_release(str(f.id))
	fingers.clear()
	stick_finger = -1
	stick_vec = Vector2.ZERO
	apply_stick()
	pinch_dist = 0.0
	queue_redraw()

func tap(id: String):
	match id:
		"home": g.return_home()
		"missile": g.pilot.fire_missile()
		"flares": g.pilot.drop_flares()
		"ping": g.explore.ping()
		"cmd": g.ui.toggle("command")
		"map": g.ui.toggle("galaxy")
		"menu": g.ui.escape()
		"overlay": g.overlay = not g.overlay
		"zoom_in": zoom_by(1.25)
		"zoom_out": zoom_by(1.0 / 1.25)
		"full": g.toggle_fullscreen()

## Pinch and the + / - buttons: the flight camera, or the walking one on foot.
func zoom_by(f: float):
	if g.controls != null and g.controls.on_foot():
		FootZoom.step(f)
	else:
		g.zoom_target = clampf(g.zoom_target * f, 0.08, 2.4)

func is_held(id: String) -> bool:
	for k in fingers:
		if fingers[k].kind == "button" and fingers[k].id == id:
			return true
	return false

func _process(_dt):
	if visible:
		queue_redraw()

func _draw():
	if not active():
		return
	var font: Font = g.ui.ui_bold
	# stick: ghost where it rests, live where the thumb is
	var base := stick_origin if stick_finger >= 0 else Vector2(84, size.y - 84)
	var a := 1.0 if stick_finger >= 0 else 0.55
	draw_circle(base, STICK_R, Color(C_FILL, C_FILL.a * a))
	draw_arc(base, STICK_R, 0, TAU, 40, Color(C_LINE, C_LINE.a * a), 2.0)
	for k in range(4):
		var dir := Vector2.from_angle(k * PI / 2.0)
		var tip := base + dir * (STICK_R - 7.0)
		draw_colored_polygon(PackedVector2Array([tip + dir * 4.0, tip - dir * 2.0 + dir.orthogonal() * 4.0, tip - dir * 2.0 - dir.orthogonal() * 4.0]), Color(C_LINE, 0.5 * a))
	var knob := base + stick_vec.limit_length(1.0) * STICK_R
	draw_circle(knob, 18.0, Color(0.95, 0.6, 0.17, 0.3 * a + 0.1))
	draw_arc(knob, 18.0, 0, TAU, 24, Color(C_HOT, 0.85 * a), 2.0)
	for b in buttons():
		var held: bool = is_held(b[0]) or (b[0] == "overlay" and g.overlay)
		var c: Vector2 = b[2]
		var r: float = b[3]
		if r > 14.0:
			draw_circle(c, r, C_ON if held else C_FILL)
			draw_arc(c, r, 0, TAU, 40, C_LINE if not held else C_HOT, 2.0)
			draw_arc(c, r - 4.0, -PI * 0.75, -PI * 0.55, 8, Color(0.95, 0.6, 0.17, 0.8), 2.0)
		else:
			var rect := Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0)
			draw_rect(rect, Color(0.07, 0.09, 0.12, 0.8) if not held else C_ON)
			draw_rect(rect, C_LINE if not held else C_HOT, false, 1.0)
			draw_rect(Rect2(rect.position, Vector2(6, 2)), Color(0.95, 0.6, 0.17, 0.9))
		var label: String = b[1]
		var fs: int = 13 if r > 14.0 else 9
		var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, c + Vector2(-w / 2.0, 5.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, C_TEXT)
	# mining state ring on the MINE button
	if g.ship.firing:
		var mb: Array = buttons()[0]
		draw_arc(mb[2], float(mb[3]) + 4.0, -PI / 2.0, -PI / 2.0 + TAU * clampf(g.ship.fire_time / 0.25, 0.0, 1.0), 32, Color("#ffd27a"), 2.0)
