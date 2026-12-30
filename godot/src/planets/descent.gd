extends Node2D
## Coming down to a planet and leaving it, hosted by g.scenes as the "landing"
## mode (planets/landing.gd starts it). One flight without a cut: the camera
## drops in behind your ship over the world you were orbiting, follows it
## through the fire and the clouds, in over the houses in a bend, and swings up
## overhead as the pad comes under you, where the surface scene's own camera
## takes over (pad_fly.gd). Leaving is the same way back.
##
## The world is planet_fly.gd (the globe's own ground, clouds and city, in
## blocks), the ship art/ship_view.gd. You can steer all the way; the pull
## toward the pad is stronger the nearer it is. Let go and it flies itself.
##
## opts.phase: "descent" ends in landing.touchdown(flown); "ascent" in
## landing.ascent_done(). Reduced motion (Settings) goes straight to the pad.

const Voxel := preload("res://src/art/voxel.gd")
const Style := preload("res://src/ui/ui_style.gd")
const HudKit := preload("res://src/ui/hud_kit.gd")
const Refit := preload("res://src/core/refit.gd")
const Fly := preload("res://src/planets/planet_fly.gd")
const ShipView := preload("res://src/art/ship_view.gd")
const Gen := preload("res://src/planets/surface_gen.gd")
const PadFly := preload("res://src/planets/pad_fly.gd")

const LET_GO := 0.8             # s off the stick before the autopilot has her again
const PAINT := 54
const CRUISE := Vector3(0.5, 0.585, 0.44)     # in flight: where the ship is on the screen, and how long (shares)
const SURFACE_ZOOM := 3.0       # surface.gd SF_ZOOM

var g
var opts := {}
var out := false                    # leaving
var way: Array = Fly.ARRIVE
var t := 0.0
var clock := 0.0
var airless := false
var site := {}
var pad := 1
var seen := false
var done := false
var freeze := false                 # dev: hold still for a render

var fly
var ship
var hud: Control
var model := ""
var near_long := 0.2                # the ship's length as the surface scene draws it

var space_long := 0.2               # ... and as you see it in space
var facing := 0.0                   # its heading in space, clockwise from up

var steer := 0.0                    # across the line, -1..1
var steer_v := 0.0
var auto := true
var idle_t := 0.0
var heat := 0.0
var burn := 0.0
var shake := 0.0

func setup(game, o := {}):
	g = game
	opts = o
	out = str(o.get("phase", "descent")) == "ascent"
	airless = bool(o.get("airless", false))
	pad = int(o.get("pad", 1))
	seen = bool(o.get("seen", false))
	site = g.landing.site(str(o.get("site", "")))
	if not out and str(site.get("kind", "")) == "city":        # now, rather than over the pad
		Gen.early(Gen.wild_plans().as_left(site.duplicate(), g.get("story")))
	hud = Control.new()
	if bool(g.settings.get("motion", false)):
		add_child(hud)
		_finish.call_deferred(false)
		return
	fly = Fly.new()
	add_child(fly)
	g.landing.show_flight(fly, site, pad)
	fly.low_sun = 0.12 if str(site.get("kind", "")) == "city" and not airless else 0.3      # over a capital it is evening
	ship = ShipView.new()
	add_child(ship)
	model = "vx_unit_shuttle" if bool(o.get("shuttle", false)) else g.landing.pad_model()
	ship.model = model
	if model.begins_with("vx_ship_"):
		if Refit.paint_into(ship.vox, PAINT, g.S, int(g.S.hull_id)):
			ship.coat = PAINT
		ship.model = g.damage.marks.of(ship.vox, model)
	near_long = ship.vox.size_of(model).x * g.landing.ground_scale() * SURFACE_ZOOM * PadFly.HIGH_WIDE
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.draw.connect(_draw_hud)
	add_child(hud)
	if g.get("planet_view") != null and g.camera != null:      # from as high as you were
		var high: float = get_viewport_rect().size.y * 0.5 * g.planet_view.FACE_K / maxf(1.0, g.camera.zoom.x * g.planet_view.radius) / Fly.FOV
		var m: Dictionary = g.landing.moon(str(site.get("body", "")))
		if not m.is_empty():
			high *= g.planet_view.radius / g.planet_view.FACE_K / maxf(1.0, g.landing.moon_radius(m))
		way = Fly.from_high(Fly.LEAVE if out else Fly.ARRIVE, clampf(high, 0.12, 1.4))
	else:
		way = Fly.LEAVE if out else Fly.ARRIVE
	space_long = clampf(ship.vox.size_of(model).x * (g.vworld.hull_scale() if g.get("vworld") != null else 1.0) * (g.camera.zoom.x if g.camera != null else 1.0) / maxf(1.0, get_viewport_rect().size.y), 0.05, CRUISE.z)
	facing = wrapf(float(g.S.facing) + PI * 0.5, -PI, PI)
	if o.has("dev_t") and float(o.dev_t) >= 0.0:
		t = float(o.dev_t)
		freeze = true
		heat = fire(t) if not out and not airless else 0.0
		burn = _throttle()
	_process(0.0)

## How hot it is on the way in: from the first thin air to the clouds.
static func fire(at: float) -> float:
	return smoothstep(2.4, 4.2, at) * (1.0 - smoothstep(6.0, 7.6, at))

func _throttle() -> float:
	if out:
		return lerpf(0.5, 1.35, smoothstep(0.0, 2.2, t)) * (1.0 - 0.5 * smoothstep(7.0, 9.0, t))
	if airless:                      # nothing to slow you but the engines
		return 0.9 - 0.5 * smoothstep(8.0, 12.0, t)
	return lerpf(0.55, 0.2, smoothstep(1.0, 4.0, t)) + 0.3 * smoothstep(9.0, 11.0, t)

func _process(dt: float):
	if g == null or fly == null:
		return
	fly.pace(dt)
	dt = 0.0 if freeze else minf(dt, 0.05)
	clock += dt
	t += dt
	var end := Fly.length_of(way)
	# yours to steer, until the pad is right there
	var free := 1.0 - smoothstep(end - 3.2, end - 0.6, t) if not out else smoothstep(0.6, 2.0, t) * (1.0 - smoothstep(end - 2.5, end - 0.5, t))
	var dir: Vector2 = g.controls.move_vector() if g.controls != null else Vector2.ZERO
	idle_t = 0.0 if dir.length() > 0.1 else idle_t + dt
	auto = idle_t > LET_GO or (auto and dir.length() <= 0.1)
	var want := dir.x if not auto else clampf(-steer * 1.6, -0.6, 0.6)
	steer_v = lerpf(steer_v, want * free, minf(1.0, dt * 3.0))
	steer = clampf(steer + steer_v * dt * 0.9, -1.0, 1.0)
	heat = move_toward(heat, 0.0 if out or airless else fire(t), dt * 1.5)
	burn = move_toward(burn, _throttle(), dt * 1.2)
	shake = heat * 0.5
	_show(free)
	if g.get("audio") != null and g.audio.get("ship") != null and dt > 0.0:
		g.audio.ship.fly(clampf(burn / 1.4 + heat * 0.3, 0.0, 1.0), false, clampf(0.35 + heat * 0.65, 0.0, 1.0) if not airless else 0.2)
	hud.queue_redraw()
	if t >= end - (0.0 if out else 0.25) and not done:
		_finish(true)

func _show(free: float):
	var vs := get_viewport_rect().size
	for c in [fly, ship, hud]:
		c.size = vs
	var end := Fly.length_of(way)
	var w := Fly.on(way, t)
	# the bend itself leans the ship: how fast the heading turns
	var turn: float = (float(Fly.on(way, t + 0.15)[4]) - float(Fly.on(way, t - 0.15)[4])) / 0.3 * fly.turn
	var bank := clampf(turn * 1.1 + steer_v * 0.55, -0.7, 0.7)
	fly.look(w, bank * 0.3, steer * free * 0.42)
	var home := smoothstep(end - 2.2, end - 0.1, t) if not out else 1.0 - smoothstep(0.1, 2.0, t)
	var long := near_long / maxf(vs.y, 1.0)
	ship.at = Vector2(lerpf(CRUISE.x, 0.5, home) + steer * free * 0.13, lerpf(CRUISE.y, 0.5, home))
	var space := 1.0 - smoothstep(0.0, 1.9, end - t if out else t)
	ship.at = ship.at.lerp(Vector2(0.5, 0.5), space)
	ship.long = exp(lerpf(lerpf(log(CRUISE.z), log(long), home), log(space_long), space))
	if shake > 0.01:
		ship.at += Vector2(sin(clock * 37.0), cos(clock * 29.0)) * shake * 0.0022
	ship.burn = burn
	ship.heat = heat
	ship.clock = clock
	pose_ship(ship, fly, w, bank, facing * space)

## The ship's nose and wings, as the camera of planet_fly.gd sees them.
static func pose_ship(s, f, w: Array, bank: float, yaw := 0.0):
	var c: Dictionary = f.cam
	var ahead: Vector3 = (c.ahead as Vector3).rotated(c.up, -yaw)
	var up_k := deg_to_rad(float(w[5]))
	var nose: Vector3 = ahead * cos(up_k) + c.up * sin(up_k)
	var top: Vector3 = (c.up * cos(up_k) - ahead * sin(up_k)).rotated(nose, bank)
	s.pose(c.rgt, c.upv, c.fwd, nose, top, c.sun)

func _finish(flown: bool):
	if done:
		return
	done = true
	if out:
		g.landing.ascent_done()
	else:
		g.landing.touchdown(str(site.get("key", "")), pad, flown)

# ------------------------------------------------------------------ HUD

func _txt(p: Vector2, s: String, n: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0):
	hud.draw_string(g.ui.ui_bold if g.ui.get("ui_bold") != null else ThemeDB.fallback_font, p, s, align, w, g.ui.fs(n), col)

func _title() -> String:
	if out:
		return "LIFT-OFF" if t < 2.5 else "CLIMBING OUT"
	if t > 10.6:
		return "FINAL APPROACH"
	if airless:
		return "BRAKING"
	return "COMING IN" if t < 2.6 else ("ENTERING THE AIR" if t < 7.2 else ("THROUGH THE CLOUDS" if t < 9.6 else "BELOW THE CLOUDS"))

func _draw_hud():
	if fly == null or fly.cam.is_empty():
		return
	var vs := hud.size
	var s: float = g.ui.ui_scale
	var tl := Vector2(22, 22) * s
	var nm := str(site.get("name", "")).to_upper() + ("  ·  SHUTTLE" if model == "vx_unit_shuttle" else "")
	HudKit.neon_box(Style.NEON, true, 0.72).draw(hud.get_canvas_item(), Rect2(tl - Vector2(10, 6) * s, Vector2(maxf(250.0, 24.0 + nm.length() * 8.5) * s, 56 * s)))
	_txt(tl + Vector2(0, 20) * s, _title(), 16, Style.NEON)
	_txt(tl + Vector2(0, 42) * s, nm, 8, Style.TEXT)
	var km: float = float(fly.cam.alt) * 210.0
	_txt(Vector2(0, tl.y + 20 * s), "ALT " + ("%.1f km" % km if km < 20.0 else "%d km" % int(km)), 8, Style.TEXT, HORIZONTAL_ALIGNMENT_RIGHT, vs.x - 22 * s)
	if heat > 0.03:
		var bar := Rect2(tl + Vector2(0, 64) * s, Vector2(220, 10) * s)
		var hc := Style.ACCENT.lerp(Style.BAD, smoothstep(0.6, 0.95, heat))
		hud.draw_rect(bar, Color(0.05, 0.07, 0.1, 0.8))
		hud.draw_rect(Rect2(bar.position, Vector2(bar.size.x * heat, bar.size.y)), hc)
		hud.draw_rect(bar, Color(hc, 0.9), false, 1.0)
		_txt(bar.position + Vector2(bar.size.x + 8 * s, 10 * s), "HEAT", 8, hc)
	var y := vs.y - 58 * s
	if auto and not done:
		_txt(Vector2(0, y), "AUTOPILOT  ·  " + g.controls.prompt("move") + " take over", 8, Color(Style.CYAN, 0.8), HORIZONTAL_ALIGNMENT_CENTER, vs.x)
	if seen and not done:
		_txt(Vector2(0, y + 20 * s), g.controls.prompt("use") + " skip", 8, Style.DIM, HORIZONTAL_ALIGNMENT_CENTER, vs.x)

func _unhandled_input(event):
	if g == null or g.controls == null or fly == null:
		return
	if not (g.controls.hit(event, "use") or g.controls.hit(event, "interact")):
		return
	if seen and not done and not g.scenes.busy():
		_finish(true)
	get_viewport().set_input_as_handled()
