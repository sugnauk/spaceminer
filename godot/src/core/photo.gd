extends CanvasLayer
## Photo mode (v0.27, issue #108). Reached as g.photo.
##
## Backslash (or "Photo mode" in the quick menu) stops the world where it is, hides
## the HUD and every window, and frees the camera: pan with WASD / the left
## stick / a mouse drag, zoom with the wheel, Q and E or the triggers. A small
## panel (H / Y to hide it) picks a colour filter, a frame, vignette, bloom
## and tilt-shift strength, and hides your own ship or character. Space / A
## saves the picture as a PNG in user://screenshots/ (on the web build the
## browser downloads it instead). Backslash, Esc or B (with the panel hidden) leaves
## and puts the camera, HUD and pause state back exactly as they were.
##
## In space the game's own camera moves (the sim is paused, so nothing else
## touches it). On foot the scene's process is switched off, which freezes it
## (people, the crowd, enemies, its camera), and photo mode moves the scene's
## `world` node itself: every walkable scene draws through a `world` Node2D
## scaled (zoom, zoom * cos VIEW_DEG) and positioned round its camera, so the free
## camera keeps the fixed on-foot look and needs nothing from the scene. Its
## static floors (Voxel.Baked) are baked again at the new zoom once the zoom
## settles.
##
## Camera angles (v0.46): roll (a Dutch angle) works everywhere; in space the
## camera also tilts, from straight down to a low pass over the belt, and the
## sun can be moved round the planet, in front, to the side or right behind it
## for an eclipse. Tilt is the same vertical squash the game's own camera uses
## (g.tilt_sy(), read by every voxel, ring and planet shader), so the art is
## drawn correctly at any angle; it can't swing round sideways (the voxels are
## drawn from one side). Presets frame the usual shots. On foot the camera
## keeps the fixed on-foot angle (its floors are baked for it), so only roll.

const DIR := "user://screenshots/"
const FILTERS := [["none", "None"], ["warm", "Warm"], ["cool", "Cool"], ["noir", "Noir"], ["vintage", "Vintage"], ["contrast", "High contrast"]]
## [id, name, width / height (0 = the whole screen)]
const FRAMES := [["none", "Full screen", 0.0], ["cinema", "Cinematic 2.39:1", 2.39], ["wide", "Widescreen 16:9", 16.0 / 9.0],
	["classic", "Classic 4:3", 4.0 / 3.0], ["square", "Square 1:1", 1.0], ["portrait", "Portrait 4:5", 0.8]]
const PAN_SPEED := 560.0        # screen px per second at full stick
const ZOOM_SPEED := 1.8         # zoom factor per second with a trigger or key held
const WHEEL_STEP := 1.12
const SPACE_REACH := 2600.0     # how far the camera may wander from the ship (world units)
const FOOT_REACH := 1400.0
const SPACE_ZOOM := Vector2(0.25, 3.0)   # relative to the zoom on entry
const FOOT_ZOOM := Vector2(0.5, 2.5)
const ABS_ZOOM := Vector2(0.03, 3.2)     # space zoom never leaves this (0.08 before v0.65)
const REBAKE_AFTER := 0.3       # s without zooming before the floors re-bake
const SETTINGS_KEY := "photo"
const PITCH := Vector2(0.0, 62.0)  # camera tilt in space, degrees from straight down
const ROLL_MAX := 45.0             # degrees either way
const TURN_SPEED := 32.0           # degrees per second with a key or the right stick
const SUN_DEFAULT := Vector3(-0.55, -0.6, 0.58)   # planet_hd.gdshader's own light
## [id, name]; apply_preset() sets each one up.
const PRESETS := [["free", "Free"], ["eclipse", "Eclipse"], ["sunrise", "Sunrise"], ["low", "Low pass"],
	["top", "Top-down"], ["dutch", "Dutch angle"]]

var g
var active := false
var where := ""                 # "space" or "foot"
var saved := {}                 # what enter() changed; exit() puts it all back
var foot: Node = null           # the walkable scene being photographed
var pan := Vector2.ZERO         # camera offset from where it was (world units)
var zoom_k := 1.0               # zoom relative to the zoom on entry
var filter := 0
var frame := 0
var vignette := 0.0
var bloom := 0.0
var tilt := 0.0
var hide_self := false
var panel_on := true
var capturing := false
var dragging := false
var last_path := ""
var rebake_t := -1.0
var rebaked := false
var pitch := 0.0                # camera tilt in space (degrees from straight down)
var roll := 0.0                 # Dutch angle (degrees, + turns the picture clockwise)
var sun_on := false             # false: the sun stays where the game put it
var sun_az := -135.0            # where the sun sits round the planet on screen (degrees, 0 = right, -90 = up)
var sun_h := 0.6                # 1 in front of the planet, 0 beside it, -1 right behind it
var preset := 0
var sy_override := 0.0          # > 0 while photo mode tilts the space camera (g.tilt_sy() returns it)
var sun_drag := false

var fx: ColorRect               # the full-screen filter
var panel: PanelContainer
var hint: Label
var toast: PanelContainer
var toast_lbl: Label
var toast_t := 0.0
var w := {}                     # panel widgets by name

func _init(game):
	g = game
	name = "PhotoMode"
	layer = 110                 # over the scenes (60) and every HUD layer, under the loading screen
	process_mode = Node.PROCESS_MODE_ALWAYS
	var c = g.controls
	var cat := "Photo mode"
	c.register("photo", "Photo mode on / off", cat, "global", [KEY_BACKSLASH], [], {"pad": "quick"})
	c.register("photo_shot", "Photo: save screenshot", cat, "photo", [KEY_SPACE], [JOY_BUTTON_A])
	c.register("photo_panel", "Photo: show / hide the panel", cat, "photo", [KEY_H], [JOY_BUTTON_Y])
	c.register("photo_hide", "Photo: hide your ship or yourself", cat, "photo", [KEY_X], [JOY_BUTTON_X])
	c.register("photo_filter", "Photo: next filter", cat, "photo", [KEY_F], [JOY_BUTTON_RIGHT_SHOULDER])
	c.register("photo_frame", "Photo: next frame", cat, "photo", [KEY_C], [JOY_BUTTON_LEFT_SHOULDER])
	c.register("photo_zoom_in", "Photo: zoom in", cat, "photo", ["m4", KEY_E], ["a5+"])
	c.register("photo_zoom_out", "Photo: zoom out", cat, "photo", ["m5", KEY_Q], ["a4+"])
	c.register("photo_exit", "Photo: leave photo mode", cat, "photo", [], [JOY_BUTTON_B], {"kb": "menu"})
	# the pad tilts and rolls with the right stick (the aim actions, idle here)
	c.register("photo_tilt_low", "Photo: tilt towards the horizon", cat, "photo", [KEY_T], [], {"pad": "aim_up"})
	c.register("photo_tilt_high", "Photo: tilt towards top-down", cat, "photo", [KEY_G], [], {"pad": "aim_down"})
	c.register("photo_roll_left", "Photo: roll the camera left", cat, "photo", [KEY_COMMA], [], {"pad": "aim_left"})
	c.register("photo_roll_right", "Photo: roll the camera right", cat, "photo", [KEY_PERIOD], [], {"pad": "aim_right"})
	c.register("photo_preset", "Photo: next camera preset", cat, "photo", [KEY_V], [JOY_BUTTON_RIGHT_STICK])
	var st = g.settings.get(SETTINGS_KEY, {})
	if st is Dictionary:
		filter = clampi(int(st.get("filter", 0)), 0, FILTERS.size() - 1)
		frame = clampi(int(st.get("frame", 0)), 0, FRAMES.size() - 1)
		vignette = clampf(float(st.get("vignette", 0.0)), 0.0, 1.0)
		bloom = clampf(float(st.get("bloom", 0.0)), 0.0, 1.0)
		tilt = clampf(float(st.get("tilt", 0.0)), 0.0, 1.0)

# ------------------------------------------------------------ state

## The walkable scene on screen, if any (station, hangar, base, sales hall,
## derelict...).
func foot_scene() -> Node:
	if g.exchange != null and g.exchange.node != null and is_instance_valid(g.exchange.node):
		return g.exchange.node
	if g.scenes != null and g.scenes.mode_node != null and is_instance_valid(g.scenes.mode_node):
		return g.scenes.mode_node
	return null

static func has_world(n: Node) -> bool:
	return n != null and n.get("world") is Node2D

## "" when photo mode can open now, otherwise why not.
func why_not() -> String:
	if active:
		return "Photo mode is already on"
	if g.S.is_empty() or g.ui == null:
		return "Not yet"
	if g.title_up():
		return "Start a game first"
	if g.loading != null and is_instance_valid(g.loading) and g.loading.is_inside_tree() and g.loading.visible:
		return "Still loading"
	if g.ui.blocking():
		return "Close the menu first"
	if (g.scenes != null and g.scenes.busy()) or (g.exchange != null and g.exchange.busy()):
		return "Wait until you've arrived"
	if g.controls.on_foot():
		if not has_world(foot_scene()):
			return "Photo mode isn't available here"
	elif g.camera == null:
		return "Not yet"
	return ""

func toggle():
	if active:
		exit()
	else:
		enter()

func enter() -> bool:
	var why := why_not()
	if why != "":
		if not active:
			g.notify(why, Color("#ffb347"))
		return false
	_build()
	active = true
	pan = Vector2.ZERO
	zoom_k = 1.0
	roll = 0.0
	sun_on = false
	sun_drag = false
	preset = 0
	hide_self = false
	rebaked = false
	rebake_t = -1.0
	dragging = false
	saved = {"paused": g.paused, "layers": []}
	g.paused = true
	# every HUD layer (HUD, notices, reward cards, wristlink, guide...) goes,
	# and stops processing so none of them shows itself again meanwhile
	var keep: Array = [self, g.scenes, g.exchange, g.bg.get_parent() if g.bg != null else null]
	for c in g.get_children():
		if c is CanvasLayer and not c in keep:
			saved.layers.append([c, c.visible, c.process_mode])
			c.visible = false
			c.process_mode = Node.PROCESS_MODE_DISABLED
	# an open window would otherwise keep the pad's stick for its menu
	saved["win"] = g.ui.win != null and g.ui.win.visible
	if saved.win:
		g.ui.win.visible = false
	var n := foot_scene()
	if g.controls.on_foot() and has_world(n):
		where = "foot"
		foot = n
		var wn: Node2D = n.world
		var vs := _view_size()
		saved["proc"] = n.process_mode
		saved["world_pos"] = wn.position
		saved["world_scale"] = wn.scale
		saved["view_rect"] = n.get("view_rect")
		saved["world_rot"] = wn.rotation
		saved["focus"] = (vs * 0.5 - wn.position) / wn.scale
		saved["kids"] = []
		n.process_mode = Node.PROCESS_MODE_DISABLED
		# the scene's own prompts, panels, HUD and open shop windows
		for c in n.get_children():
			if (c is Control or c is CanvasLayer) and c != n.get("bg"):
				saved.kids.append([c, c.visible])
				c.visible = false
	else:
		where = "space"
		foot = null
		saved["cam_pos"] = g.camera.position
		saved["cam_off"] = g.camera.offset
		saved["zoom"] = g.zoom
		saved["zoom_target"] = g.zoom_target
		saved["cam_zoom"] = g.camera.zoom
		saved["cam_rot"] = g.camera.rotation
		saved["cam_ignore_rot"] = g.camera.ignore_rotation
		saved["g_scale"] = g.scale
		saved["lights"] = {}     # material -> its light before photo mode lit it
		pitch = rad_to_deg(acos(clampf(g.tilt_sy(), 0.0, 1.0)))
		saved["pitch"] = pitch
		g.camera.offset = Vector2.ZERO
		g.camera.ignore_rotation = false
	visible = true
	panel_on = true
	apply_view()
	update_fx()
	_refresh_panel()
	_show_panel()
	return true

func exit() -> bool:
	if not active:
		return false
	active = false
	dragging = false
	hide_self = false
	if where == "foot" and is_instance_valid(foot):
		var wn: Node2D = foot.world
		wn.position = saved.world_pos
		wn.scale = saved.world_scale
		wn.rotation = saved.world_rot
		if saved.view_rect != null:
			foot.set("view_rect", saved.view_rect)
		if rebaked:
			_rebake(foot, wn.scale)
		for k in saved.kids:
			if is_instance_valid(k[0]):
				k[0].visible = k[1]
		foot.process_mode = saved.proc
		_redraw(foot)
	elif where == "space" and g.camera != null:
		g.camera.position = saved.cam_pos
		g.camera.offset = saved.cam_off
		g.zoom = saved.zoom
		g.zoom_target = saved.zoom_target
		g.camera.zoom = saved.cam_zoom
		g.camera.rotation = saved.cam_rot
		g.camera.ignore_rotation = saved.cam_ignore_rot
		sy_override = 0.0
		g.scale = saved.g_scale
		for m in saved.lights:
			if is_instance_valid(m):
				(m as ShaderMaterial).set_shader_parameter("light_dir", saved.lights[m])
	sy_override = 0.0
	roll = 0.0
	sun_on = false
	sun_drag = false
	for l in saved.layers:
		if is_instance_valid(l[0]):
			l[0].visible = l[1]
			l[0].process_mode = l[2]
	if saved.get("win", false) and g.ui.win != null:
		g.ui.win.visible = true
	g.paused = saved.paused
	foot = null
	where = ""
	saved = {}
	if fx != null:
		fx.visible = false
		toast.visible = false
		toast_t = 0.0
	_show_panel()
	_remember()
	return true

## True while photo mode hides your ship (space) or character (on foot);
## the drawing code asks this.
func hiding_self() -> bool:
	return active and hide_self

func toggle_hide():
	hide_self = not hide_self
	if where == "foot" and is_instance_valid(foot):
		_redraw(foot)
	_refresh_panel()

# ----------------------------------------------------------- camera

func _view_size() -> Vector2:
	if is_inside_tree():
		return get_viewport().get_visible_rect().size
	return Vector2(1280, 720)

## World units per screen pixel now, per axis.
func view_scale() -> Vector2:
	if where == "foot" and is_instance_valid(foot):
		return (foot.world as Node2D).scale
	return Vector2(g.zoom, g.zoom * g.tilt_sy())

## How far the free camera may wander: in space always far enough to frame
## the planet under the belt.
func reach() -> float:
	if where == "foot":
		return FOOT_REACH
	var pv = g.planet_view
	if pv != null and saved.has("cam_pos"):
		return maxf(SPACE_REACH, (pv.ring_c - (saved.cam_pos as Vector2)).length() + 400.0)
	return SPACE_REACH

## True while the picture is turned (culling then covers the corners).
func rolled() -> bool:
	return active and absf(roll) > 0.01

## Move the free camera by a screen-space offset and multiply its zoom.
func move_camera(screen_delta: Vector2, zoom_mul := 1.0):
	if not active:
		return
	var sc := view_scale()
	# a rolled camera's screen-right is turned in the world
	pan += screen_delta.rotated(deg_to_rad(roll)) / Vector2(maxf(sc.x, 0.001), maxf(sc.y, 0.001))
	pan = pan.limit_length(reach())
	if zoom_mul != 1.0:
		var lim := FOOT_ZOOM if where == "foot" else SPACE_ZOOM
		zoom_k = clampf(zoom_k * zoom_mul, lim.x, lim.y)
		if where == "foot":
			rebake_t = REBAKE_AFTER
	apply_view()

func reset_camera():
	pan = Vector2.ZERO
	zoom_k = 1.0
	roll = 0.0
	sun_on = false
	preset = 0
	if where == "space":
		pitch = float(saved.get("pitch", pitch))
	if where == "foot":
		rebake_t = REBAKE_AFTER
	apply_view()

func apply_view():
	if not active:
		return
	if where == "foot":
		if not is_instance_valid(foot):
			return
		var wn: Node2D = foot.world
		var vs := _view_size()
		var s: Vector2 = (saved.world_scale as Vector2) * zoom_k
		var r := deg_to_rad(roll)
		wn.scale = s
		# the world turns the other way to a camera rolled by `roll`
		wn.rotation = -r
		wn.position = (vs * 0.5 - (((saved.focus as Vector2) + pan) * s).rotated(-r)).round()
		if saved.view_rect != null:
			# what the turned screen covers, as an upright box in the world
			var box := Rect2((-wn.position).rotated(r) / s, Vector2.ZERO)
			for k in [Vector2(vs.x, 0), Vector2(0, vs.y), vs]:
				box = box.expand(((k as Vector2) - wn.position).rotated(r) / s)
			foot.set("view_rect", box)
		_redraw(foot)
	elif g.camera != null:
		g.zoom = clampf(float(saved.zoom) * zoom_k, ABS_ZOOM.x, ABS_ZOOM.y)
		g.zoom_target = g.zoom
		g.camera.zoom = Vector2.ONE * g.zoom
		g.camera.position = (saved.cam_pos as Vector2) + pan
		pitch = clampf(pitch, PITCH.x, PITCH.y)
		sy_override = cos(deg_to_rad(pitch))
		g.scale = Vector2(1.0, sy_override)
		# Camera2D turns by its global rotation, which the squashed world
		# skews: undo that so the picture turns by exactly `roll`
		var r := deg_to_rad(roll)
		g.camera.rotation = atan2(sin(r) / maxf(sy_override, 0.05), cos(r))
		_apply_sun()
		if g.bg != null:
			g.bg.queue_redraw()
		if g.planet_view != null:
			g.planet_view.step()
		g.queue_redraw()

## Tilt the camera (degrees, space only) and roll it (degrees, anywhere).
func turn_camera(d_pitch: float, d_roll: float):
	if not active:
		return
	if where == "space":
		pitch = clampf(pitch + d_pitch, PITCH.x, PITCH.y)
	roll = clampf(roll + d_roll, -ROLL_MAX, ROLL_MAX)
	apply_view()
	_sync_sliders()

func set_pitch(v: float):
	turn_camera(v - pitch, 0.0)

func set_roll(v: float):
	turn_camera(0.0, v - roll)

## Place the sun: its angle round the planet on screen (degrees) and how far
## in front of (1) or behind (-1) the planet it is.
func set_sun(az: float, h: float):
	sun_on = true
	sun_az = wrapf(az, -180.0, 180.0)
	sun_h = clampf(h, -1.0, 1.0)
	apply_view()
	_sync_sliders()

## The HD planet materials in space: the planet under the belt, the distant
## moon and the giant.
func _planet_mats() -> Array:
	var out: Array = []
	if g.planet_view != null and g.planet_view.planet_rect != null and g.planet_view.planet_rect.material is ShaderMaterial:
		out.append(g.planet_view.planet_rect.material)
	if g.bg != null:
		for n in ["moon_rect", "giant"]:
			var r = g.bg.get(n)
			if r is CanvasItem and (r as CanvasItem).material is ShaderMaterial:
				out.append((r as CanvasItem).material)
	return out

## The light direction the planet shaders take (view space, z towards you).
## The shaders draw in the world, which a rolled camera turns, so the angle
## is measured there.
func sun_dir() -> Vector3:
	var a := deg_to_rad(sun_az + roll)
	var e := asin(clampf(sun_h, -1.0, 1.0)) * 0.94   # never exactly head-on or behind
	return Vector3(cos(a) * cos(e), sin(a) * cos(e), sin(e)).normalized()

func _apply_sun():
	if where != "space":
		return
	var lights: Dictionary = saved.get("lights", {})
	# the planet can change material (HD or classic look): catch each one
	for m in _planet_mats():
		if not lights.has(m):
			if not sun_on:
				continue
			lights[m] = m.get_shader_parameter("light_dir")
		m.set_shader_parameter("light_dir", sun_dir() if sun_on else lights[m])

## The planet the sun is placed against: the one under the belt when it's on
## screen, otherwise the giant in the backdrop. [screen centre, screen radius]
func sun_target() -> Array:
	var vs := _view_size()
	var view := Rect2(Vector2.ZERO, vs)
	var pv = g.planet_view
	if pv != null and pv.planet_rect != null and pv.planet_rect.visible and pv.planet_rect.is_inside_tree():
		var pr: ColorRect = pv.planet_rect
		var c: Vector2 = pr.get_global_transform_with_canvas() * (pr.size * 0.5)
		var rad: float = float(pv.radius) * g.zoom
		if view.grow(rad).has_point(c):
			return [c, rad]
	if g.bg != null and g.bg.get("giant") is Control and (g.bg.giant as Control).visible:
		var gi: Control = g.bg.giant
		return [gi.position + gi.size * 0.5, gi.size.x * 0.5 * 0.9]
	return []

## Where the backdrop draws the sun while photo mode moves it (screen
## pixels), or null to leave it be. Behind the planet it sits just inside the
## limb, so the planet hides the disc and the corona and rays spill round it.
func sun_screen() -> Variant:
	if not active or where != "space" or not sun_on:
		return null
	var t := sun_target()
	if t.is_empty():
		return null
	var d: float = float(t[1]) * (1.0 + 1.6 * maxf(sun_h, 0.0) + 0.08 * minf(sun_h, 0.0))
	return (t[0] as Vector2) + Vector2.from_angle(deg_to_rad(sun_az)) * maxf(d, 0.0)

## Set up one of the PRESETS shots.
func apply_preset(i: int):
	preset = posmod(i, PRESETS.size())
	var id: String = PRESETS[preset][0]
	match id:
		"free":
			pass
		"top":
			pitch = 0.0
			roll = 0.0
			sun_on = false
		"low":
			pitch = PITCH.y
			roll = 0.0
		"dutch":
			roll = 14.0
		"eclipse", "sunrise":
			if where == "space":
				_frame_planet(0.3 if id == "eclipse" else 0.42)
				pitch = 38.0 if id == "eclipse" else 50.0
				roll = 0.0
				if id == "eclipse":
					set_sun(-62.0, -0.8)
				else:
					set_sun(-8.0, 0.02)
	apply_view()
	_sync_sliders()
	_refresh_panel()

## Point the camera at the planet under the belt, sized to `frac` of the
## screen height. (It drifts with the camera at its depth, so aiming at the
## ring's centre lands on it.)
func _frame_planet(frac: float):
	var pv = g.planet_view
	if pv == null or not saved.has("cam_pos"):
		return
	pan = (pv.ring_c - (saved.cam_pos as Vector2)).limit_length(reach())
	var want: float = frac * _view_size().y / maxf(float(pv.radius), 1.0)
	zoom_k = clampf(want, ABS_ZOOM.x, ABS_ZOOM.y) / maxf(float(saved.zoom), 0.001)

## Queue a redraw of every drawn node in a frozen scene (its process, which
## normally does this, is off). Not what a baked floor was drawn from: its
## picture stands, and drawing a station's all again took a tenth of a second.
func _redraw(n: Node):
	if n is CanvasItem:
		(n as CanvasItem).queue_redraw()
	if n.has_method("bake") and n.get("live") != null:
		return
	for c in n.get_children():
		_redraw(c)

## Bake a scene's static voxel floors again at a new world scale.
func _rebake(n: Node, s: Vector2):
	if n.has_method("bake") and n.get("live") != null and n.get("rect") is Rect2:
		n.bake(s, float(n.live.view_tan))
	for c in n.get_children():
		_rebake(c, s)

func _process(dt: float):
	if toast != null and toast_t > 0.0:
		toast_t -= dt
		toast.modulate.a = clampf(toast_t / 0.6, 0.0, 1.0)
		if toast_t <= 0.0:
			toast.visible = false
	if not active or capturing:
		return
	var mv: Vector2 = g.controls.move_vector()
	var zin: float = Input.get_action_strength("photo_zoom_in") - Input.get_action_strength("photo_zoom_out")
	if mv.length() > 0.01 or absf(zin) > 0.01:
		move_camera(mv * PAN_SPEED * dt, pow(ZOOM_SPEED, zin * dt))
	var tp := _axis("photo_tilt_low", "aim_up") - _axis("photo_tilt_high", "aim_down")
	var tr := _axis("photo_roll_right", "aim_right") - _axis("photo_roll_left", "aim_left")
	if absf(tp) > 0.05 or absf(tr) > 0.05:
		turn_camera(tp * TURN_SPEED * dt, tr * TURN_SPEED * dt)
	if rebake_t > 0.0:
		rebake_t -= dt
		if rebake_t <= 0.0 and where == "foot" and is_instance_valid(foot):
			_rebake(foot, (foot.world as Node2D).scale)
			rebaked = true

## A key's strength or, on a pad, the right stick's (the aim actions).
func _axis(action: String, stick: String) -> float:
	var v := Input.get_action_strength(action) if InputMap.has_action(action) else 0.0
	if InputMap.has_action(stick):
		v = maxf(v, Input.get_action_strength(stick))
	return v

# ------------------------------------------------------------ input

func _unhandled_input(e: InputEvent):
	var c = g.controls
	if not active:
		if c.hit(e, "photo"):
			get_viewport().set_input_as_handled()
			enter()
		return
	# photo mode owns every input while it is on
	get_viewport().set_input_as_handled()
	if capturing:
		return
	if c.hit(e, "photo_panel"):
		panel_on = not panel_on
		_show_panel()
	elif c.ui_captures(e):
		# a pad driving the panel: B puts the panel away
		if c.hit(e, "photo_exit"):
			panel_on = false
			_show_panel()
	elif c.hit(e, "photo") or c.hit(e, "menu") or c.hit(e, "photo_exit"):
		exit()
	elif c.hit(e, "photo_shot"):
		capture()
	elif c.hit(e, "photo_hide"):
		toggle_hide()
	elif c.hit(e, "photo_filter"):
		set_filter(filter + 1)
	elif c.hit(e, "photo_frame"):
		set_frame(frame + 1)
	elif c.hit(e, "photo_preset"):
		apply_preset(preset + 1)
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_RIGHT:
		# right-drag places the sun round the planet
		sun_drag = e.pressed and where == "space"
		if sun_drag:
			_drag_sun(e.position)
	elif e is InputEventMouseMotion and sun_drag:
		_drag_sun(e.position)
	elif e is InputEventMouseButton and e.pressed and (c.hit(e, "photo_zoom_in") or c.hit(e, "photo_zoom_out")):
		move_camera(Vector2.ZERO, WHEEL_STEP if c.hit(e, "photo_zoom_in") else 1.0 / WHEEL_STEP)
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		dragging = e.pressed
	elif e is InputEventMouseMotion and dragging:
		move_camera(-e.relative)
	elif e is InputEventScreenDrag:
		move_camera(-e.relative)

func _drag_sun(at: Vector2):
	var t := sun_target()
	if t.is_empty():
		return
	var off: Vector2 = at - (t[0] as Vector2)
	# inside the disc pulls the sun behind the planet, far out puts it in front
	var k: float = off.length() / maxf(float(t[1]), 1.0)
	var h := clampf((k - 1.0) / 1.6, 0.0, 1.0) if k >= 1.0 else clampf((k - 1.0) / 0.35, -1.0, 0.0)
	set_sun(rad_to_deg(off.angle()), h)

# ------------------------------------------------------------ filters

func set_filter(i: int):
	filter = posmod(i, FILTERS.size())
	update_fx()
	_refresh_panel()

func set_frame(i: int):
	frame = posmod(i, FRAMES.size())
	update_fx()
	_refresh_panel()

func set_strength(key: String, v: float):
	set(key, clampf(v, 0.0, 1.0))
	update_fx()
	if panel != null and (w[key] as HSlider).value != float(get(key)):
		(w[key] as HSlider).set_value_no_signal(float(get(key)))

## The part of the screen (in 0..1 UV) a frame keeps; the rest is barred.
static func frame_rect(vs: Vector2, aspect: float) -> Rect2:
	if aspect <= 0.0 or vs.y <= 0.0:
		return Rect2(0, 0, 1, 1)
	var a := vs.x / vs.y
	if a > aspect:
		var fw := aspect / a
		return Rect2((1.0 - fw) * 0.5, 0.0, fw, 1.0)
	var fh := a / aspect
	return Rect2(0.0, (1.0 - fh) * 0.5, 1.0, fh)

## True when any filter, frame or effect would change the picture.
func fx_on() -> bool:
	return filter != 0 or frame != 0 or vignette > 0.001 or bloom > 0.001 or tilt > 0.001

func update_fx():
	_build()
	var m := fx.material as ShaderMaterial
	var r := frame_rect(_view_size(), float(FRAMES[frame][2]))
	m.set_shader_parameter("mode", filter)
	m.set_shader_parameter("vignette", vignette)
	m.set_shader_parameter("bloom", bloom)
	m.set_shader_parameter("tilt", tilt)
	m.set_shader_parameter("frame_uv", Vector4(r.position.x, r.position.y, r.end.x, r.end.y))
	fx.visible = active and fx_on()

# --------------------------------------------------------- screenshot

static func file_name(d: Dictionary) -> String:
	return "contractor_%04d%02d%02d_%02d%02d%02d.png" % [int(d.get("year", 0)), int(d.get("month", 0)), int(d.get("day", 0)),
		int(d.get("hour", 0)), int(d.get("minute", 0)), int(d.get("second", 0))]

static func shot_path(d: Dictionary, dir := DIR) -> String:
	return dir.path_join(file_name(d))

## Save the screen: hide the panel for a frame, grab, save.
func capture():
	if capturing or not active:
		return
	capturing = true
	_show_panel()
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := grab()
	capturing = false
	_show_panel()
	if save_image(img) != "":
		keep(cropped(img))

## The picture on screen now, or null where there is none (headless).
func grab() -> Image:
	if not is_inside_tree() or DisplayServer.get_name() == "headless":
		return null
	var tex := get_viewport().get_texture()
	return tex.get_image() if tex != null else null

## Crop to the frame and write the PNG (a browser download on the web).
## Returns where it went, or "" if it failed.
func save_image(img: Image, dir := DIR, when := {}) -> String:
	if img == null or img.is_empty():
		_toast("Couldn't capture the screen", Color("#ff6b4a"))
		return ""
	var out := cropped(img)
	var fname := file_name(when if not when.is_empty() else Time.get_datetime_dict_from_system())
	if OS.has_feature("web"):
		# user:// lives inside the browser's storage: hand the file over instead
		JavaScriptBridge.download_buffer(out.save_png_to_buffer(), fname, "image/png")
		last_path = fname
		_toast("Saved %s to your downloads" % fname, Color("#8fe07a"))
		return fname
	DirAccess.make_dir_recursive_absolute(dir)
	var path := dir.path_join(fname)
	var n := 2
	while FileAccess.file_exists(path):
		path = dir.path_join(fname.get_basename() + "_%d.png" % n)
		n += 1
	if out.save_png(path) != OK:
		_toast("Couldn't save the screenshot to " + ProjectSettings.globalize_path(dir), Color("#ff6b4a"))
		return ""
	last_path = path
	g.audio.play("tick", Vector2.ZERO)
	_toast("Screenshot saved: " + ProjectSettings.globalize_path(path), Color("#8fe07a"))
	return path

## What the chosen frame leaves of the picture.
func cropped(img: Image) -> Image:
	var aspect := float(FRAMES[frame][2])
	if aspect <= 0.0:
		return img
	var r := frame_rect(Vector2(img.get_width(), img.get_height()), aspect)
	return img.get_region(Rect2i(roundi(r.position.x * img.get_width()), roundi(r.position.y * img.get_height()),
		maxi(1, roundi(r.size.x * img.get_width())), maxi(1, roundi(r.size.y * img.get_height()))))

## A small one goes in your album, to hang at your base (stations/pictures.gd).
func keep(img: Image):
	if g.pictures.add(img) >= 0:
		_toast(toast_lbl.text + "\nIt is in your album too: hang it at your base with Decorate", Color("#8fe07a"))
	else:
		_toast(toast_lbl.text + "\nYour album is full of photos on your walls: take one down to keep more", Color("#ffb347"))

func open_folder():
	DirAccess.make_dir_recursive_absolute(DIR)
	OS.shell_open(ProjectSettings.globalize_path(DIR))

func _remember():
	g.settings[SETTINGS_KEY] = {"filter": filter, "frame": frame, "vignette": vignette, "bloom": bloom, "tilt": tilt}
	if not g.smoke and g.saver != null:
		g.saver.save_settings()

# ---------------------------------------------------------------- UI

func _show_panel():
	if panel == null:
		return
	var on := active and not capturing
	panel.visible = on and panel_on
	hint.visible = on and not panel_on
	if toast != null and capturing:
		toast.visible = false
	if hint.visible:
		var c = g.controls
		hint.text = "PHOTO MODE   %s panel   %s save   %s leave" % [c.prompt("photo_panel"), c.prompt("photo_shot"), c.prompt("photo_exit")]
		hint.reset_size()

func _toast(text: String, col: Color):
	if toast == null:
		return
	toast_lbl.text = text
	toast_lbl.add_theme_color_override("font_color", col)
	toast.visible = true
	toast.modulate.a = 1.0
	toast_t = 6.0
	toast.reset_size()

func _build():
	if fx != null:
		return
	fx = ColorRect.new()
	fx.name = "PhotoFilter"
	fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = SHADER
	var m := ShaderMaterial.new()
	m.shader = sh
	fx.material = m
	fx.visible = false
	add_child(fx)
	var ui = g.ui
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = ui.theme_res
	add_child(root)
	panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", ui.sb(ui.C_PANEL, ui.C_STEEL, 2, 10))
	panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	panel.position = Vector2(-16, 16)
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	panel.add_to_group("pad_surface")
	panel.visible = false
	root.add_child(panel)
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(290, 0)
	v.add_theme_constant_override("separation", 6)
	panel.add_child(v)
	v.add_child(ui.header("Photo mode"))
	w.help = ui.wrap_lbl("", 8, ui.C_DIM, 290)
	v.add_child(w.help)
	w.preset = _cycler(v, "Camera", func(s): apply_preset(preset + s))
	w.pitch = _slider(v, "Tilt", PITCH.x, PITCH.y, 1.0, set_pitch)
	w.roll = _slider(v, "Roll", -ROLL_MAX, ROLL_MAX, 1.0, set_roll)
	w.sun_az = _slider(v, "Sun angle", -180.0, 180.0, 1.0, func(x): set_sun(x, sun_h))
	w.sun_h = _slider(v, "Sun behind / front", -1.0, 1.0, 0.02, func(x): set_sun(sun_az, x))
	w.filter = _cycler(v, "Filter", func(s): set_filter(filter + s))
	w.frame = _cycler(v, "Frame", func(s): set_frame(frame + s))
	for s in [["vignette", "Vignette"], ["bloom", "Bloom"], ["tilt", "Tilt-shift blur"]]:
		var key: String = s[0]
		w[key] = _slider(v, s[1], 0.0, 1.0, 0.05, func(x): set_strength(key, x))
		(w[key] as HSlider).set_value_no_signal(float(get(key)))
	w.hide = _btn(v, "", toggle_hide)
	w.reset = _btn(v, "Reset camera", reset_camera)
	w.shot = _btn(v, "", capture)
	if not OS.has_feature("web"):
		w.folder = _btn(v, "Open screenshots folder", open_folder)
	w.exit = _btn(v, "", exit)
	hint = ui.lbl("", 8, ui.C_DIM)
	hint.position = Vector2(16, 12)
	hint.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	hint.visible = false
	root.add_child(hint)
	toast = PanelContainer.new()
	toast.add_theme_stylebox_override("panel", ui.sb(ui.C_PANEL, ui.C_STEEL, 2, 10))
	toast.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	toast.grow_vertical = Control.GROW_DIRECTION_BEGIN
	toast.position.y = -24
	toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast.visible = false
	toast_lbl = ui.lbl("", 8, ui.C_GOOD)
	toast.add_child(toast_lbl)
	root.add_child(toast)
	g.controls.device_changed.connect(func(_d): _refresh_panel())
	g.controls.bindings_changed.connect(_refresh_panel)
	get_viewport().size_changed.connect(update_fx)

func _btn(parent: Control, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", g.ui.fs(8))
	b.set_meta("fs", 8)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.pressed.connect(func():
		cb.call()
		g.audio.play("tick", Vector2.ZERO))
	parent.add_child(b)
	return b

## "Roll  ----o----": a labelled slider; returns the slider.
func _slider(parent: Control, title: String, lo: float, hi: float, step: float, cb: Callable) -> HSlider:
	var h := HBoxContainer.new()
	var l: Label = g.ui.lbl(title, 8)
	l.custom_minimum_size.x = 110
	h.add_child(l)
	var sl := HSlider.new()
	sl.min_value = lo
	sl.max_value = hi
	sl.step = step
	sl.focus_mode = Control.FOCUS_NONE
	sl.custom_minimum_size = Vector2(170, 20)
	sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sl.value_changed.connect(func(x): cb.call(x))
	h.add_child(sl)
	parent.add_child(h)
	return sl

## Put the camera sliders where the camera is, without setting it again.
func _sync_sliders():
	if panel == null:
		return
	for k in [["pitch", pitch], ["roll", roll], ["sun_az", sun_az], ["sun_h", sun_h]]:
		var sl: HSlider = w[k[0]]
		sl.set_value_no_signal(float(k[1]))
		# tilt and the sun belong to space; on foot the camera only rolls
		sl.get_parent().visible = where != "foot"
	(w.roll as HSlider).get_parent().visible = true

## "Filter   <  Warm  >": the label in the middle names the choice.
func _cycler(parent: Control, title: String, step: Callable) -> Label:
	var ui = g.ui
	var h := HBoxContainer.new()
	var l: Label = ui.lbl(title, 8)
	l.custom_minimum_size.x = 110
	h.add_child(l)
	var prev := _btn(h, " < ", func(): step.call(-1))
	prev.alignment = HORIZONTAL_ALIGNMENT_CENTER
	var val: Label = ui.lbl("", 8, ui.C_ACC)
	val.custom_minimum_size.x = 120
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.add_child(val)
	var nxt := _btn(h, " > ", func(): step.call(1))
	nxt.alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(h)
	return val

func _refresh_panel():
	if panel == null:
		return
	var c = g.controls
	w.preset.text = str(PRESETS[preset][1]) + "  " + c.prompt("photo_preset")
	w.preset.get_parent().visible = where != "foot"
	w.filter.text = str(FILTERS[filter][1]) + "  " + c.prompt("photo_filter")
	w.frame.text = str(FRAMES[frame][1]) + "  " + c.prompt("photo_frame")
	var me := "yourself" if where == "foot" else "your ship"
	w.hide.text = ("Show " if hide_self else "Hide ") + me + "  " + c.prompt("photo_hide")
	w.shot.text = "Save screenshot  " + c.prompt("photo_shot")
	w.exit.text = "Leave photo mode  " + (c.prompt("photo") if c.shown_device() == "kb" else c.prompt("photo_exit"))
	var zoom_keys := "%s / %s" % [c.prompt("photo_zoom_in"), c.prompt("photo_zoom_out")]
	if c.shown_device() == "kb":
		zoom_keys = "%s / %s or the wheel" % [_key_only("photo_zoom_in"), _key_only("photo_zoom_out")]
	var turn_keys := "the right stick"
	if c.shown_device() == "kb":
		turn_keys = "%s / %s" % [_key_only("photo_tilt_low"), _key_only("photo_tilt_high")] if where != "foot" else ""
		turn_keys += ("%s%s / %s to roll" % [" to tilt, " if turn_keys != "" else "", _key_only("photo_roll_left"), _key_only("photo_roll_right")])
	elif where == "foot":
		turn_keys += " to roll"
	else:
		turn_keys += " to tilt and roll"
	var sun := " Right-drag to move the sun." if where == "space" and c.shown_device() == "kb" else ""
	w.help.text = "%s or drag to move, %s to zoom, %s.%s %s hides this panel. The world is paused." % [c.prompt("move"), zoom_keys, turn_keys, sun, c.prompt("photo_panel")]
	for k in ["vignette", "bloom", "tilt"]:
		(w[k] as HSlider).set_value_no_signal(float(get(k)))
	_sync_sliders()
	_show_panel()

## "[E]": an action's first keyboard key, skipping mouse buttons.
func _key_only(action: String) -> String:
	for b in g.controls.bindings(action, "kb"):
		if str(b).begins_with("k"):
			return "[" + g.controls.spec_label(str(b)) + "]"
	return g.controls.prompt(action, "kb")

const SHADER := """
shader_type canvas_item;
render_mode unshaded;
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;
uniform int mode = 0;
uniform float vignette = 0.0;
uniform float bloom = 0.0;
uniform float tilt = 0.0;
uniform vec4 frame_uv = vec4(0.0, 0.0, 1.0, 1.0);

void fragment() {
	vec2 uv = SCREEN_UV;
	if (uv.x < frame_uv.x || uv.y < frame_uv.y || uv.x > frame_uv.z || uv.y > frame_uv.w) {
		COLOR = vec4(0.0, 0.0, 0.0, 1.0);
	} else {
		vec3 c = textureLod(screen_tex, uv, 0.0).rgb;
		if (bloom > 0.001 || tilt > 0.001) {
			// one cheap 16-tap ring blur feeds both the glow and the tilt-shift
			vec3 acc = vec3(0.0);
			vec3 glow = vec3(0.0);
			for (int i = 0; i < 16; i++) {
				float a = float(i) * 0.3927;
				float r = mod(float(i), 2.0) < 0.5 ? 3.0 : 7.0;
				vec3 s = textureLod(screen_tex, uv + vec2(cos(a), sin(a)) * r * SCREEN_PIXEL_SIZE, 0.0).rgb;
				acc += s;
				glow += max(s - vec3(0.55), vec3(0.0));
			}
			acc /= 16.0;
			glow /= 16.0;
			float band = smoothstep(0.12, 0.42, abs(uv.y - 0.5)) * tilt;
			c = mix(c, acc, band);
			c += glow * bloom * 3.0;
		}
		if (mode == 1) {
			c = c * vec3(1.12, 1.0, 0.82) + vec3(0.03, 0.01, 0.0);
		} else if (mode == 2) {
			c = c * vec3(0.84, 0.98, 1.16) + vec3(0.0, 0.01, 0.03);
		} else if (mode == 3) {
			float l = dot(c, vec3(0.299, 0.587, 0.114));
			c = vec3(smoothstep(0.04, 0.92, l));
		} else if (mode == 4) {
			float l = dot(c, vec3(0.299, 0.587, 0.114));
			vec3 sepia = vec3(l * 1.07, l * 0.88, l * 0.66);
			c = mix(c, sepia, 0.7) * 0.86 + vec3(0.07, 0.05, 0.03);
			c *= 0.94 + 0.06 * sin(FRAGCOORD.y * 1.7);
		} else if (mode == 5) {
			float l = dot(c, vec3(0.299, 0.587, 0.114));
			c = mix(vec3(l), c, 1.3);
			c = (c - 0.5) * 1.45 + 0.5;
		}
		vec2 fc = (uv - frame_uv.xy) / max(frame_uv.zw - frame_uv.xy, vec2(0.001)) - 0.5;
		float d = length(fc) * 1.41421;
		c *= 1.0 - vignette * smoothstep(0.3, 1.05, d);
		COLOR = vec4(clamp(c, 0.0, 1.0), 1.0);
	}
}
"""
