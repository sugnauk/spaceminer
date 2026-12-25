extends Control
## Landscape touch controls. One control tracks every finger itself, because
## Godot only turns the first finger into mouse input: you can steer with one
## thumb while holding MINE or BOOST with the other.
##
## Left half:   floating analogue stick (appears where the thumb lands).
## Right side:  MINE, BOOST, DROP (unload) are held; HOME and the small
##              buttons under the minimap are tapped. A gold USE button
##              (v0.58) appears when there is something to dock at, land
##              on or board: the interact key (src/flight/interact.gd).
## Free area:   tap to set a waypoint, pinch with two fingers to zoom.
##
## v0.28 (#98): on foot (stations, your base, the hangar, the sales hall and
## derelict combat) a second layout takes over, drawn on its own layer
## (Foot, below): move stick on the left, a gold USE button that is the E key,
## and a bottom tab bar that opens the Wristlink. In combat: drag the right
## half to aim (and fire once the drag passes FIRE_AT), FIRE (aim assist picks
## the nearest guard you can see), ROLL, RLD, HEAL and GUN. In flight the CMD
## square became WRIST (the command window is retired in v0.28).
## On foot a two-finger pinch on open floor zooms the walking camera
## (src/onfoot/foot_zoom.gd).

var g
var fingers := {}          # index -> {kind, id, start, pos, t}
var stick_origin := Vector2.ZERO
var stick_vec := Vector2.ZERO
var stick_finger := -1
var pinch_dist := 0.0
var foot                   # the on-foot layout (Foot), on its own layer
var foot_layer: CanvasLayer

const STICK_R := 46.0
const DEAD := 0.14
# dark glass pads with teal rims; ice white when held (ui_style.gd's look)
const C_FILL := Color(0.063, 0.161, 0.227, 0.55)
const C_LINE := Color(0.45, 0.76, 0.83, 0.6)
const C_ON := Color(0.87, 0.95, 0.98, 0.45)
const C_HOT := Color(0.92, 0.97, 1.0, 0.95)
const C_TEXT := Color(0.9, 0.93, 0.96, 0.95)

func _init(game):
	g = game
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# on-foot scenes hide the space UI (this control's layer), so the foot
	# layout lives on a layer of its own over the scene stage (60) and the
	# Wristlink (66)
	foot_layer = CanvasLayer.new()
	foot_layer.name = "FootTouch"
	foot_layer.layer = 67
	foot = Foot.new(game, self)
	foot_layer.add_child(foot)

func _ready():
	# a sibling of the space UI under the game node (the UI hides on foot)
	if foot_layer.get_parent() == null:
		if g.is_inside_tree():
			g.add_child(foot_layer)
		else:
			g.add_child.call_deferred(foot_layer)

## Button layout for the current screen size: [id, label, centre, radius, hold].
func buttons() -> Array:
	var W := size.x
	var H := size.y
	var top: float = g.ui.minimap_bottom() + 8.0
	var list := [
		["mine", "MINE" if g.ship.can_mine() else "FIRE", Vector2(W - 62, H - 62), 38.0, true],
		["boost", "BOOST", Vector2(W - 146, H - 40), 25.0, true],
		["unload", "DROP", Vector2(W - 140, H - 108), 23.0, true],
		["home", "HOME", Vector2(W - 60, H - 146), 23.0, false],
		["missile", "MSL", Vector2(W - 216, H - 40), 20.0, false],
		["flares", "FLR", Vector2(W - 212, H - 100), 18.0, false],
		["ping", "SCAN", Vector2(W - 128, H - 172), 18.0, false],
	]
	if g.get("ults") != null and g.ults.ready():
		list.append(["ult", "ULT", Vector2(W - 262, H - 84), 24.0, false])
	# v0.58: the interact key as a gold USE button, only while there is
	# something to dock, land, board or use (src/flight/interact.gd)
	var it: Dictionary = g.interact.current() if g.get("interact") != null else {}
	if not it.is_empty():
		list.append(["use", str(it.get("short", "USE")), Vector2(W - 214, H - 170), 26.0, false])
	# with a line out there is only winding it in and packing it up
	if g.fishing.fishing():
		list[0][1] = "STRIKE" if g.fishing.phase == "bite" else "REEL"
		list = list.filter(func(b): return b[0] in ["mine", "use"])
	# small square buttons in two columns under the minimap
	var small := [["cmd", "WRIST"], ["map", "MAP"], ["menu", "MENU"], ["quick", "CMD"], ["zoom_in", "+"], ["zoom_out", "-"]]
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
	return visible and is_visible_in_tree() and not g.ui.win.visible and not g.ui.blocking() and not g.controls.on_foot() and g.fishing.phase != "landed"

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
				g.zoom_target = clampf(g.zoom_target * dist / pinch_dist, g.ZOOM_OUT_MAX, 2.4)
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
		"ult": g.ults.use()
		"cmd": open_wristlink()
		"map": g.ui.toggle("win_map")
		"menu": g.ui.escape()
		"quick": g.controls.open_quick()
		"use": g.interact.use()
		"zoom_in": g.zoom_target = clampf(g.zoom_target * 1.25, g.ZOOM_OUT_MAX, 2.4)
		"zoom_out": g.zoom_target = clampf(g.zoom_target / 1.25, g.ZOOM_OUT_MAX, 2.4)
		"full": g.toggle_fullscreen()

## Open the Wristlink, at an app when the hub has one (the v0.28 hub's
## open_app), otherwise today's board, map or records.
func open_wristlink(app := ""):
	var wl = g.get("wristlink")
	if wl == null:
		return
	if wl.has_method("open_app") and app != "" and app != "more":
		wl.open_app(app)
		return
	match app:
		"contracts":
			wl.open("legal")
		"map":
			wl.open_map()
		"records":
			wl.open_records("codex")
		_:
			wl.toggle()

## On-foot fire: the touch FIRE button (or an aim drag) on touch, the fire
## action otherwise. On touch the first finger also reads as the left mouse
## button (bound to fire), so scenes ask here instead of the Input map.
func fire_held() -> bool:
	if g.touch:
		return foot != null and foot.fire_down
	return Input.is_action_pressed("fire")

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
		var held: bool = is_held(b[0])
		var c: Vector2 = b[2]
		var r: float = b[3]
		if b[0] == "use":
			# gold, pulsing: there is something here to use
			var gold := Color("#f6e3a6")
			draw_circle(c, r, Color(gold, 0.35 + 0.15 * sin(g.time * 4.0)))
			draw_arc(c, r, 0, TAU, 40, gold, 2.5)
		elif r > 14.0:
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
		draw_arc(mb[2], float(mb[3]) + 4.0, -PI / 2.0, -PI / 2.0 + TAU * clampf(g.ship.fire_time / 0.25, 0.0, 1.0), 32, Color("#f6e3a6"), 2.0)


# ------------------------------------------------------------- on foot

## The on-foot touch layout (#98 decision 10).
class Foot extends Control:
	const Style := preload("res://src/ui/ui_style.gd")
	const STICK_R := 46.0
	const AIM_R := 44.0
	const DEAD := 0.14
	const FIRE_AT := 0.55        # an aim drag this far out also fires
	const ASSIST_CONE := 0.28    # rad: aim snaps to a guard this close to the drag
	const ASSIST_PULL := 0.7     # how far the snap turns your aim (0..1)
	const EMULATED := -1         # InputEvent.DEVICE_ID_EMULATION (touch as mouse)
	const FootZoom := preload("res://src/onfoot/foot_zoom.gd")
	## Wristlink apps on the bottom bar: [app, label, icon].
	const APPS := [["home", "HOME", "menu"], ["contracts", "JOBS", "jobs"], ["map", "MAP", "galaxy"],
		["inventory", "INV", "exchange"], ["ship", "SHIP", "ship"], ["more", "MORE", "overlay"]]
	## The buttons' own names for the actions they send.
	const WORDS := {"interact": "USE", "reload": "RLD", "roll": "ROLL", "medpen": "HEAL", "grenade": "NADE", "melee": "HIT", "gun_next": "GUN"}
	const C_FILL := Color(0.11, 0.14, 0.18, 0.6)
	const C_LINE := Color(0.62, 0.68, 0.76, 0.65)
	const C_ON := Color(0.87, 0.95, 0.98, 0.45)
	const C_HOT := Color(0.92, 0.97, 1.0, 0.95)
	const C_TEXT := Color(0.9, 0.93, 0.96, 0.95)

	var g
	var host
	var fingers := {}          # index -> {kind, id, start, pos, t}
	var stick_finger := -1
	var stick_origin := Vector2.ZERO
	var stick_vec := Vector2.ZERO
	var aim_finger := -1
	var pinch_d := 0.0           # finger gap of a two-finger pinch on open floor
	var aim_origin := Vector2.ZERO
	var aim_vec := Vector2.ZERO
	var fire_down := false      # read by the scenes through host.fire_held()
	var target = null           # the guard aim assist is on (dictionary) or null
	var was_active := false
	var showed_pause := false   # we lit the (hidden) space UI layer for the pause card
	var hid: Array = []         # space HUD parts hidden meanwhile

	func _init(game, h):
		g = game
		host = h
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		process_priority = 10    # after the Wristlink, so its chip stays hidden

	## The scene you're walking in, or null.
	func scene():
		if g.get("scenes") != null and g.scenes.in_mode():
			return g.scenes.mode_node
		if g.get("exchange") != null and g.exchange.node != null:
			return g.exchange.node
		return null

	## In a fight: derelict combat, or at your base's firing range.
	func combat() -> bool:
		var r = scene()
		if r == null:
			return false
		if "enemies" in r and "player" in r and r.has_method("shoot_at"):
			return r.get("dead") != true and r.get("leaving") != true and not chamber()
		return r.has_method("in_range") and r.in_range()

	func active() -> bool:
		if not g.touch or g.S.is_empty() or g.get("scenes") == null or g.ui == null:
			return false
		if not g.controls.on_foot() or g.scenes.busy():
			return false
		if g.ui.blocking():
			return false
		var r = scene()
		if r == null or r.get("leaving") == true or r.get("dead") == true:
			return false
		if g.controls.active_surface() != null:
			return false    # a kiosk, the Wristlink, a map or the pause menu is up
		var wl = g.get("wristlink")
		if wl != null and wl.is_open():
			return false
		return true

	## A Beam Relay chamber (stations/site_beam.gd): no fight, cubes to turn.
	func chamber() -> bool:
		var r = scene()
		return r != null and r.get("beam_st") is Dictionary and not r.beam_st.is_empty()

	## What the button for an action says, for prompts.
	func word(action: String) -> String:
		if action == "reload" and chamber():
			return "TURN"
		return str(WORDS.get(action, ""))

	## Buttons for the current screen: [id, label, centre, radius, hold, colour].
	func buttons() -> Array:
		var W := size.x
		var H := size.y
		var list: Array = []
		var r = scene()
		if combat():
			list.append(["fire", "FIRE", Vector2(W - 62, H - 62), 38.0, true, C_LINE])
			list.append(["roll", "ROLL", Vector2(W - 146, H - 38), 24.0, false, C_LINE])
			list.append(["reload", "RLD", Vector2(W - 140, H - 108), 22.0, false, C_LINE])
			list.append(["medpen", "HEAL", Vector2(W - 64, H - 148), 22.0, false, Style.GOOD])
			list.append(["grenade", "NADE", Vector2(W - 140, H - 180), 20.0, false, Color("#f6e3a6")])
			list.append(["melee", "HIT", Vector2(W - 212, H - 158), 20.0, false, C_LINE])
			list.append(["use", "USE", Vector2(W - 212, H - 92), 22.0, false, Style.GOLD])
			if g.personal.st().guns.size() > 1:
				list.append(["gun", "GUN", Vector2(W - 214, H - 36), 18.0, false, C_LINE])
			list.append(["wrist", "WRIST", Vector2(W - 30, 84), 15.0, false, Style.CYAN])
		else:
			list.append(["use", "USE", Vector2(W - 64, H - 64), 34.0, false, Style.GOLD])
			if chamber():
				list.append(["reload", "TURN", Vector2(W - 150, H - 52), 28.0, false, Style.CYAN])
				list.append(["wrist", "WRIST", Vector2(W - 30, 84), 15.0, false, Style.CYAN])
			if r != null and "player" in r and r.player is Dictionary and bool(r.player.get("seated", false)):
				list.append(["launch", "LAUNCH", Vector2(W - 150, H - 52), 26.0, false, Style.ACCENT])
		if r != null and r.has_method("shop_here") and not r.shop_here().is_empty():
			list.append(["shop", "BASE" if r.has_method("shop_word") else "SHOP", Vector2(W - 284, H - 130) if combat() else Vector2(W - 146, H - 52), 24.0, false, Style.GOLD])
		list.append(["menu", "MENU", Vector2(W - 30, 46), 15.0, false, C_LINE])
		return list

	## The Wristlink bar along the bottom (not in a fight): [app, label, icon, rect].
	func bar() -> Array:
		if combat() or chamber():
			return []
		var bw := 46.0
		var gap := 4.0
		var total := APPS.size() * bw + (APPS.size() - 1) * gap
		var x0 := (size.x - total) * 0.5
		var y0 := size.y - 44.0
		var out: Array = []
		for i in range(APPS.size()):
			var a: Array = APPS[i]
			out.append([a[0], a[1], a[2], Rect2(x0 + i * (bw + gap), y0, bw, 40.0)])
		return out

	func hit(pos: Vector2) -> Array:
		for b in buttons():
			var rr: float = b[3] + (8.0 if b[3] > 14.0 else 5.0)   # finger slop
			if pos.distance_to(b[2]) <= rr:
				return b
		return []

	func bar_hit(pos: Vector2) -> Array:
		for b in bar():
			if (b[3] as Rect2).grow(2.0).has_point(pos):
				return b
		return []

	func in_stick_zone(pos: Vector2) -> bool:
		return pos.x < size.x * 0.45 and pos.y > size.y * 0.22

	func in_aim_zone(pos: Vector2) -> bool:
		return combat() and pos.x > size.x * 0.5 and pos.y > size.y * 0.18

	## Whether a press here belongs to the touch layout (so the copy of it
	## the engine sends as a mouse click must not reach the scene or GUI).
	func claims(pos: Vector2) -> bool:
		return not hit(pos).is_empty() or not bar_hit(pos).is_empty() or in_stick_zone(pos) or in_aim_zone(pos)

	func _input(e: InputEvent):
		if not active():
			if not fingers.is_empty() or fire_down:
				release_all()
			return
		if e is InputEventScreenTouch:
			var used := false
			if e.pressed:
				used = press(e.index, e.position)
			else:
				used = lift(e.index, e.position)
			if used:
				get_viewport().set_input_as_handled()
		elif e is InputEventScreenDrag:
			if drag(e.index, e.position):
				get_viewport().set_input_as_handled()
		elif e is InputEventMouseButton and e.device == EMULATED and claims(e.position):
			get_viewport().set_input_as_handled()

	func press(i: int, pos: Vector2) -> bool:
		var b := hit(pos)
		if not b.is_empty():
			fingers[i] = {"kind": "button", "id": b[0], "start": pos, "pos": pos, "t": g.time}
			if not b[4]:
				run(str(b[0]))
			elif str(b[0]) == "fire":
				step_aim()
			g.audio.play("tick", Vector2.ZERO, -8.0)
			queue_redraw()
			return true
		var a := bar_hit(pos)
		if not a.is_empty():
			fingers[i] = {"kind": "app", "id": a[0], "start": pos, "pos": pos, "t": g.time}
			queue_redraw()
			return true
		if in_stick_zone(pos) and stick_finger < 0:
			fingers[i] = {"kind": "stick", "start": pos, "pos": pos, "t": g.time}
			stick_finger = i
			stick_origin = pos
			stick_vec = Vector2.ZERO
			queue_redraw()
			return true
		if in_aim_zone(pos) and aim_finger < 0:
			fingers[i] = {"kind": "aim", "start": pos, "pos": pos, "t": g.time}
			aim_finger = i
			aim_origin = pos
			aim_vec = Vector2.ZERO
			queue_redraw()
			return true
		# open floor: watched for a pinch, but a single tap still reaches the scene
		fingers[i] = {"kind": "free", "start": pos, "pos": pos, "t": g.time}
		pinch_d = 0.0
		return false

	func free_fingers() -> Array:
		var out: Array = []
		for k in fingers:
			if fingers[k].kind == "free":
				out.append(fingers[k])
		return out

	func drag(i: int, pos: Vector2) -> bool:
		if not fingers.has(i):
			return false
		var f: Dictionary = fingers[i]
		f.pos = pos
		if f.kind == "free":
			var free := free_fingers()
			if free.size() < 2:
				return false
			var dist: float = (free[0].pos as Vector2).distance_to(free[1].pos)
			if pinch_d > 0.0 and dist > 0.0:
				FootZoom.step(dist / pinch_d)
			pinch_d = dist
			return true
		if f.kind == "stick":
			var d: Vector2 = (pos - stick_origin) / STICK_R
			if d.length() > 1.0:
				stick_origin = pos - d.normalized() * STICK_R
				d = d.normalized()
			stick_vec = d
			apply_stick()
		elif f.kind == "aim":
			var d2: Vector2 = (pos - aim_origin) / AIM_R
			if d2.length() > 1.0:
				aim_origin = pos - d2.normalized() * AIM_R
				d2 = d2.normalized()
			aim_vec = d2
			step_aim()
		queue_redraw()
		return true

	func lift(i: int, pos: Vector2) -> bool:
		if not fingers.has(i):
			return false
		var f: Dictionary = fingers[i]
		fingers.erase(i)
		match str(f.kind):
			"free":
				if free_fingers().size() < 2:
					pinch_d = 0.0
				return false
			"stick":
				stick_finger = -1
				stick_vec = Vector2.ZERO
				apply_stick()
			"aim":
				aim_finger = -1
				aim_vec = Vector2.ZERO
				step_aim()
			"app":
				# a tap (not a slide off) opens the app
				var a := bar_hit(pos)
				if not a.is_empty() and str(a[0]) == str(f.id):
					host.open_wristlink(str(f.id))
					g.audio.play("tick", Vector2.ZERO, -8.0)
			"button":
				if str(f.id) == "fire":
					step_aim()
		queue_redraw()
		return true

	## A tapped button: what the key would do.
	func run(id: String):
		match id:
			"use":
				send("interact")
			"launch":
				send("launch")
			"shop":
				send("shop_terminal")
			"roll", "reload", "medpen", "grenade", "melee":
				send(id)
			"gun":
				send("gun_next")
			"wrist":
				host.open_wristlink()
			"menu":
				send("menu")

	## Press and release an input action, as its key would.
	func send(action: String):
		if not InputMap.has_action(action):
			return
		for down in [true, false]:
			var ev := InputEventAction.new()
			ev.action = action
			ev.pressed = down
			ev.strength = 1.0 if down else 0.0
			if g.smoke:
				get_viewport().push_input(ev)
			else:
				get_viewport().push_input.call_deferred(ev)

	func apply_stick():
		var v := stick_vec if stick_vec.length() > DEAD else Vector2.ZERO
		if v != Vector2.ZERO:
			v = v.normalized() * inverse_lerp(DEAD, 1.0, v.length())
		strength("move_right", maxf(v.x, 0.0))
		strength("move_left", maxf(-v.x, 0.0))
		strength("move_down", maxf(v.y, 0.0))
		strength("move_up", maxf(-v.y, 0.0))

	func strength(a: String, v: float):
		if v > 0.0:
			Input.action_press(a, v)
		else:
			Input.action_release(a)

	## Aim and fire from the aim drag or the FIRE button, with aim assist:
	## a drag snaps toward the guard nearest its line (ASSIST_CONE); FIRE
	## with no drag turns to the nearest guard you can see.
	func step_aim():
		var aimv := Vector2.ZERO
		var firing := false
		target = null
		var r = scene()
		var holding_fire := is_held("fire")
		if aim_finger >= 0 and aim_vec.length() > 0.2:
			aimv = aim_vec.normalized()
			var t = assist(r, aimv, ASSIST_CONE)
			if t != null:
				target = t
				aimv = aimv.slerp(((t.p as Vector2) - (r.player.p as Vector2)).normalized(), ASSIST_PULL).normalized()
			firing = aim_vec.length() >= FIRE_AT or holding_fire
		elif holding_fire:
			var t2 = assist(r, Vector2.ZERO, PI)
			if t2 != null:
				target = t2
				aimv = ((t2.p as Vector2) - (r.player.p as Vector2)).normalized()
			firing = true
		strength("aim_right", maxf(aimv.x, 0.0))
		strength("aim_left", maxf(-aimv.x, 0.0))
		strength("aim_down", maxf(aimv.y, 0.0))
		strength("aim_up", maxf(-aimv.y, 0.0))
		fire_down = firing

	## The guard to help aim at: in gun range, in sight, within cone of dir
	## (any direction when dir is zero), nearest the line first, then nearest.
	func assist(r, dir: Vector2, cone: float):
		if r == null or not ("enemies" in r) or not r.has_method("los"):
			return null
		var p: Vector2 = r.player.p
		var reach := 260.0
		if r.has_method("stats"):
			reach = float(r.stats().get("range", reach))
		var best = null
		var best_s := INF
		for e in r.enemies:
			if bool(e.get("dead", false)):
				continue
			var to: Vector2 = (e.p as Vector2) - p
			var dist := to.length()
			if dist > reach or dist < 1.0 or not r.los(p, e.p):
				continue
			var ang := 0.0 if dir == Vector2.ZERO else absf(dir.angle_to(to))
			if ang > cone:
				continue
			var sc := dist * (1.0 + ang * 3.0)
			if sc < best_s:
				best_s = sc
				best = e
		return best

	func is_held(id: String) -> bool:
		for k in fingers:
			if fingers[k].kind == "button" and fingers[k].id == id:
				return true
		return false

	func release_all():
		fingers.clear()
		stick_finger = -1
		stick_vec = Vector2.ZERO
		aim_finger = -1
		aim_vec = Vector2.ZERO
		apply_stick()
		step_aim()
		fire_down = false
		target = null
		queue_redraw()

	func _process(_dt: float):
		keep_pause_visible()
		var on := active()
		if on != was_active:
			was_active = on
			if not on:
				release_all()
		if on:
			# FIRE and the aim drag follow moving guards every frame
			if aim_finger >= 0 or is_held("fire") or fire_down:
				step_aim()
			# the Wristlink's on-foot chip sits where USE is: the bar opens it
			var wl = g.get("wristlink")
			if wl != null and wl.get("chip") is Control:
				wl.chip.visible = false
			queue_redraw()
		elif not fingers.is_empty():
			release_all()
		visible = on

	## On foot the scene hides the space UI layer, and the pause card lives
	## on it: light the layer while the pause menu is open (MENU on touch,
	## Esc or Start otherwise), and hide it again after.
	func keep_pause_visible():
		if g.ui == null or g.get("controls") == null or g.S.is_empty():
			return
		var fr = g.ui.front
		var paused: bool = fr != null and ((bool(g.ui.menu) and str(fr.mode) == "pause") or (str(fr.back) == "pause" and g.ui.win.visible))
		if paused and not g.ui.visible and g.controls.on_foot():
			g.ui.visible = true
			showed_pause = true
			hid.clear()
			for c in g.ui.root.get_children():
				if c != g.ui.front and c != g.ui.win and c != g.ui.modal and c is CanvasItem and c.visible:
					hid.append(c)
					c.visible = false
		elif showed_pause and not paused:
			showed_pause = false
			for c in hid:
				if is_instance_valid(c):
					c.visible = true
			hid.clear()
			if g.controls.on_foot():
				g.ui.visible = false

	func _draw():
		if not active():
			return
		var font: Font = g.ui.ui_bold
		# move stick: ghost where it rests, live under the thumb
		var base := stick_origin if stick_finger >= 0 else Vector2(84, size.y - 84)
		var a := 1.0 if stick_finger >= 0 else 0.5
		draw_circle(base, STICK_R, Color(C_FILL, C_FILL.a * a))
		draw_arc(base, STICK_R, 0, TAU, 40, Color(C_LINE, C_LINE.a * a), 2.0)
		var knob := base + stick_vec.limit_length(1.0) * STICK_R
		draw_circle(knob, 18.0, Color(0.95, 0.6, 0.17, 0.3 * a + 0.1))
		draw_arc(knob, 18.0, 0, TAU, 24, Color(C_HOT, 0.85 * a), 2.0)
		label(font, base + Vector2(0, STICK_R + 14.0), "MOVE", 9, Color(C_TEXT, 0.6 * a))
		# aim pad (combat): where the right thumb landed
		if aim_finger >= 0:
			draw_arc(aim_origin, AIM_R, 0, TAU, 40, Color(Style.CYAN, 0.7), 2.0)
			draw_arc(aim_origin, AIM_R * FIRE_AT, 0, TAU, 32, Color(Style.BAD, 0.35), 1.0)
			var ak := aim_origin + aim_vec.limit_length(1.0) * AIM_R
			draw_circle(ak, 14.0, Color(Style.CYAN, 0.3))
			draw_arc(ak, 14.0, 0, TAU, 20, Color(Style.CYAN, 0.9), 2.0)
		elif combat():
			label(font, Vector2(size.x * 0.72, size.y * 0.42), "DRAG TO AIM" + ("  ·  ASSIST" if target == null else "  ·  LOCKED"), 9, Color(C_TEXT, 0.35))
		var r = scene()
		var near_on: bool = r != null and r.get("near") != null
		for b in buttons():
			var id: String = b[0]
			var c: Vector2 = b[2]
			var rad: float = b[3]
			var col: Color = b[5]
			var held: bool = is_held(id) or (id == "fire" and fire_down)
			if rad > 16.0:
				var fill := C_ON if held else C_FILL
				if id == "use" and near_on and not held:
					fill = Color(col.r, col.g, col.b, 0.28 + 0.12 * sin(float(g.time) * 5.0))
				draw_circle(c, rad, fill)
				draw_arc(c, rad, 0, TAU, 40, C_HOT if held else col, 2.0)
				draw_arc(c, rad - 4.0, -PI * 0.75, -PI * 0.55, 8, Color(col, 0.8), 2.0)
			else:
				var rect := Rect2(c - Vector2(rad, rad), Vector2(rad, rad) * 2.0)
				draw_rect(rect, C_ON if held else Color(0.07, 0.09, 0.12, 0.8))
				draw_rect(rect, C_HOT if held else col, false, 1.0)
				draw_rect(Rect2(rect.position, Vector2(6, 2)), Color(0.95, 0.6, 0.17, 0.9))
			label(font, c + Vector2(0, 5.0), str(b[1]), 13 if rad > 30.0 else (10 if rad > 16.0 else 8), C_TEXT)
		if combat() and r != null and "player" in r:
			# ammo ring on FIRE: how much of the magazine is left
			var fb: Array = buttons()[0]
			var mag := float(r.stats().get("mag", 1)) if r.has_method("stats") else 1.0
			var ammo := float(r.player.get("ammo", mag))
			draw_arc(fb[2], float(fb[3]) + 4.0, -PI / 2.0, -PI / 2.0 + TAU * clampf(ammo / maxf(mag, 1.0), 0.0, 1.0), 32, Color("#f6e3a6"), 2.0)
		# Wristlink bar
		var bars := bar()
		if not bars.is_empty():
			var all := Rect2(bars[0][3].position, Vector2(bars[-1][3].end.x - bars[0][3].position.x, 40)).grow(3.0)
			draw_rect(all, Color(0.04, 0.06, 0.09, 0.75))
			draw_rect(all, Color(Style.CYAN, 0.35), false, 1.0)
			for b in bars:
				var rr: Rect2 = b[3]
				var held2 := false
				for k in fingers:
					if fingers[k].kind == "app" and fingers[k].id == b[0]:
						held2 = true
				if held2:
					draw_rect(rr, C_ON)
				var tex: Texture2D = Style.icon(str(b[2]), Style.ACCENT)
				draw_texture_rect(tex, Rect2(rr.position + Vector2(rr.size.x * 0.5 - 9.0, 4.0), Vector2(18, 18)), false)
				label(font, rr.position + Vector2(rr.size.x * 0.5, 35.0), str(b[1]), 8, C_TEXT)

	func label(font: Font, at: Vector2, text: String, fs: int, col: Color):
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, at - Vector2(w * 0.5, 0.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
