extends Control
## Flown final approach and lift-off on a planet (v0.181), in the surface
## scene itself (surface.gd): the same terrain, pads, buildings, lights and
## 65-degree camera you walk around in, so the place you land is the place
## you step out into. Replaces the descent scene's drawn stand-in site.
##
## Landing (mode "in"): the flight down (descent.gd) ends over your pad with the
## camera overhead, and the surface fades in under the same ship. The tower's
## pad call; the autopilot brings you down over your pad (touch the stick, WASD,
## and she is yours; let go and it takes her back); over the pad, it settles
## onto its gear with a dust puff, and you are at the ramp.
## Lift-off (mode "out"): from the ramp, the gear comes up and the hull rises
## off the pad; then the flight up takes over (landing.take_off()).
## Reduced motion (Settings) and tests skip both.

const Style := preload("res://src/ui/ui_style.gd")
const HudKit := preload("res://src/ui/hud_kit.gd")
const Refit := preload("res://src/core/refit.gd")
const ShipSound := preload("res://src/core/ship_sound.gd")
const Gear := preload("res://src/art/landing_gear.gd")
const Parts := preload("res://src/art/ship_parts.gd")
const WINGS_T := 0.9               # folding wings swing in or out
const Thrusters := preload("res://src/art/thrusters.gd")
const PortFx := preload("res://src/art/port_fx.gd")

const LET_GO := 0.8             # s off the stick before the autopilot has her again
const START_Z := 260.0          # wu above the ground where the approach starts
const HOVER_Z := 46.0           # the hull holds this high until it is over its pad
const DROP := 150.0             # wu/s coming down from START_Z
const STEER := 80.0             # wu/s across the ground at full stick
const SETTLE_T := 1.4
const WIDE := 0.5               # the camera pulls back this far while you fly
const HIGH_WIDE := 0.42         # and this far where the flight down or up joins on
const RISE_T := 1.4
const CLIMB_T := 1.1
const NOSE := -PI * 0.5         # parked nose north, as on the pad
const PARK_Z := 3.0
const GEAR_T := 1.6             # the landing gear folding out or away
const DUST_SLOT := 56

var room                        # surface.gd
var g
var mode := "in"
var stage := ""
var st_t := 0.0
var clock := 0.0
var done := false
var freeze := false

var c := Vector2.ZERO           # your pad
var gz := 0.0                   # the pad's ground height
var p := Vector2.ZERO
var z := 0.0                    # height above the pad
var yaw := NOSE
var v := Vector2.ZERO
var pad_r := 10.0
var auto := false
var idle_t := 0.0
var steer_used := false
var hover := HOVER_Z            # HOVER_Z, or higher on a big hull's longer legs
var gear := 0.0                 # landing gear: 0 folded .. 1 down
var wings := 0.0                # folding wings: 0 spread .. 1 folded
var jets := 0.0                 # hover thrusters 0..1
var thrust := 0.0               # main engines 0..1.5
var touched := false            # the feet are on the ground
var wash_t := 0.0
var port                        # dust and gas (art/port_fx.gd)
var comms
var say_t := 0.0
var rng := RandomNumberGenerator.new()

func setup(r, how: String):
	room = r
	g = r.g
	mode = how
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	c = r.ship_pad.c
	gz = r.ground_lift(c)
	pad_r = maxf(8.0, r.ship_len * 0.12)
	hover = maxf(HOVER_Z, PARK_Z + Gear.sink(r.vox, r.ship_model, r.ship_k) * 1.5)
	port = PortFx.new(r.vox, dust_col(r), DUST_SLOT)
	rng.seed = int(r.site.get("seed", 7)) + (3 if how == "in" else 5)
	if g != null and g.get("ui") != null:
		comms = HudKit.Card.new(g.ui, "report", 340.0)
		comms.mouse_filter = Control.MOUSE_FILTER_IGNORE
		comms.visible = false
		if g.ui.get("theme_res") != null:
			comms.theme = g.ui.theme_res
		add_child(comms)
	auto = mode == "in"
	if mode == "in":
		_start("approach")
	else:
		_start("rise")
	step(0.0)

func _start(s: String):
	stage = s
	st_t = 0.0
	match s:
		"approach":
			p = c + Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(0.5, 1.5)) * room.T
			z = START_Z
			yaw = NOSE
			_tower_call()
		"settle":
			# weight on: the struts breathe out
			for l in Gear.stand(room.vox, room.ship_model, c, NOSE, room.ship_k):
				port.vent(l[2], gz + 6.0, float(l[1]) + 0.9, 0.35 * room.ship_k, 0.8)
		"rise":
			p = c
			z = PARK_Z
			yaw = NOSE
			if _ship() != null:
				_ship().start()
			_say(_tower() + " TOWER" if _tower() != "" else "NO TOWER", "Clear to lift. Safe flight." if _tower() != "" else "Engines up. Safe flight.", 4.0)
			gear = 1.0
			port.wash(c, gz, room.ship_len * 0.95, 1.7)
		"climb":
			pass

func _tower() -> String:
	var kind := str(room.site.get("kind", ""))
	if kind in ["lz", "outpost", "city"]:
		return str(room.site.get("name", "Tower")).split(" ")[0].to_upper()
	return ""

func _tower_call():
	var call: String = "Shuttle" if room.by_shuttle() else str(g.db.hull(int(g.S.hull_id)).name)
	var n := int(room.ship_pad.get("n", 1))
	if _tower() != "":
		_say(_tower() + " TOWER", "%s, %s Tower: pad %d, clear to land." % [call, _tower().capitalize(), n], 6.0)
	else:
		_say("NO TOWER", "No tower here. Setting down on the marked ground.", 5.0)

## Your ship's own sounds (core/ship_sound.gd), when there is somebody to hear.
func _ship():
	return g.audio.ship if g != null and g.get("audio") != null else null

func _part(what: String, rate := 1.0):
	if _ship() != null:
		_ship().part(what, 0.0, 0.5, "", rate)

func _play(snd: String, db := 0.0):
	if g != null and g.get("audio") != null:
		g.audio.play(snd, Vector2.ZERO, db)

func _say(cap: String, text: String, t: float):
	if comms == null:
		return
	comms.set_text(cap, "", text)
	comms.visible = true
	say_t = t

func over_pad() -> bool:
	return p.distance_to(c) <= pad_r and absf(angle_difference(yaw, NOSE)) < 0.05

## The surface camera's zoom while flying: pulled back wide, easing in to
## the on-foot view as you set down (and out again as you lift).
func zoom_k() -> float:
	match stage:
		"settle":
			return lerpf(WIDE, 1.0, smoothstep(0.0, SETTLE_T, st_t))
		"rise":
			return lerpf(1.0, WIDE, smoothstep(0.0, RISE_T, st_t))
	return lerpf(WIDE, HIGH_WIDE, _high())

## 1 where the flight down hands over or the flight up takes over, 0 near the pad.
func _high() -> float:
	return smoothstep(0.0, CLIMB_T, st_t) if stage == "climb" else smoothstep(120.0, START_Z, z)

## Where the camera looks: the ship, and the pad while it comes in.
func focus() -> Vector2:
	var vt: float = room.vox.view_tan
	var q := p - Vector2(0, (gz + z) * vt)
	return q.lerp(c - Vector2(0, gz * vt), 0.45 * (1.0 - _high()))

func step(dt: float):
	clock += dt
	if freeze:
		dt = 0.0
	st_t += dt
	if mode == "out" and g != null and g.get("landing") != null:
		g.landing.flight_ready()              # the flight up is made ready while you rise
	size = get_viewport_rect().size
	if say_t > 0.0:
		say_t -= dt
		if say_t <= 0.0 and comms != null:
			comms.visible = false
	_step_fx(dt)
	match stage:
		"approach": _step_approach(dt)
		"settle": _step_settle(dt)
		"rise": _step_rise(dt)
		"climb": _step_climb(dt)
	if comms != null and comms.visible and g.get("ui") != null:
		var s: float = g.ui.ui_scale
		comms.scale = Vector2.ONE * s
		comms.reset_size()
		comms.position = Vector2(size.x - (340.0 + 22.0) * s, round(162.0 * s))
	queue_redraw()

func _step_approach(dt: float):
	var dir: Vector2 = g.controls.move_vector() if g.get("controls") != null else Vector2.ZERO
	var to := c - p
	var want := Vector2.ZERO
	if dir.length() > 0.1:
		auto = false
		idle_t = 0.0
		steer_used = true
		want = dir.limit_length(1.0) * STEER
	elif auto:
		want = (to * 1.8).limit_length(STEER)
	else:
		idle_t += dt
		auto = idle_t > LET_GO
	var k := minf(1.0, dt * (2.2 if (dir.length() > 0.1 or auto) else 0.9))
	v = v.lerp(want, k)
	p += v * dt
	yaw = move_toward(yaw, NOSE, dt * 0.5)
	var over := over_pad()
	var climb := 30.0 * hover / HOVER_Z
	if z > hover:
		z = maxf(hover, z - DROP * dt * clampf((z - hover) / 120.0 + 0.25, 0.25, 1.0))
	elif over:
		# gently once the feet are down: the hull sinks onto its struts
		z = move_toward(z, PARK_Z, dt * climb * (0.6 if touched else 1.0))
	else:
		z = move_toward(z, hover, dt * climb)
	if over and z <= PARK_Z + 0.01:
		_start("settle")

func _step_settle(dt: float):
	p = p.lerp(c, minf(1.0, dt * 4.0))
	yaw = NOSE
	z = PARK_Z
	v = Vector2.ZERO
	if st_t >= SETTLE_T and not done:
		done = true
		room.pad_fly_done()

func _step_rise(dt: float):
	z = lerpf(PARK_Z, hover * 1.4, smoothstep(0.0, RISE_T, st_t))
	if st_t >= RISE_T:
		_start("climb")

func _step_climb(dt: float):
	var k := clampf(st_t / CLIMB_T, 0.0, 1.0)
	v.y = lerpf(0.0, -160.0, k * k)
	p += v * dt
	z += dt * lerpf(50.0, 260.0, k)
	if st_t >= CLIMB_T and not done:
		done = true
		room.pad_fly_done()

## The ground's own dust: pale on a paved pad, the land's colour off it.
static func dust_col(r) -> Color:
	var land: Color = r.look.get("haze", Color(0.7, 0.65, 0.55))
	return land.lerp(Color(0.62, 0.47, 0.32), 0.45 if r.ship_pad.get("bare", false) else 0.7).darkened(0.08)

## Off the pad and away: the jets hand over to the main engines as it picks up speed.
func climb_burn() -> float:
	return lerpf(Gear.IDLE, 1.5, clampf(st_t / CLIMB_T, 0.0, 1.0))

func climb_jets() -> float:
	return lerpf(1.0, 0.3, clampf(st_t / CLIMB_T, 0.0, 1.0))

## Gear, thrusters and the dust they raise, from what the ship is doing.
func _step_fx(dt: float):
	port.step(dt)
	var was := gear
	var down: bool = (stage == "approach" and z < 210.0) or stage == "settle" or (stage == "rise" and st_t < RISE_T * 0.55)
	gear = move_toward(gear, 1.0 if down else 0.0, dt / GEAR_T)
	if (was <= 0.0 and gear > 0.0) or (was >= 1.0 and gear < 1.0):
		_part("gear", ShipSound.GEAR_LOCK / GEAR_T)
	var spread := wings
	wings = move_toward(wings, 1.0 if stage == "settle" or (stage == "rise" and st_t < 0.35) else 0.0, dt / WINGS_T)
	if (spread <= 0.0 and wings > 0.0) or (spread >= 1.0 and wings < 1.0):
		if Parts.has_wings(room.vox, room.ship_model):
			_part("wings")
	jets = move_toward(jets, {"approach": 1.0, "rise": 1.0, "climb": climb_jets()}.get(stage, 0.0) as float, dt * 1.8)
	thrust = move_toward(thrust, {"approach": Gear.IDLE, "rise": Gear.IDLE, "climb": climb_burn()}.get(stage, 0.0) as float, dt * 1.6)
	if _ship() != null and dt > 0.0:
		if stage == "settle":
			if st_t > 0.3:
				_ship().stop()
		else:
			_ship().fly(minf(1.0, thrust / 1.5 + jets * 0.3), false, clampf(absf(v.y) / 420.0, 0.0, 1.0))
	if dt <= 0.0:
		return
	var sc: float = room.ship_k
	var up := z - PARK_Z
	# the jets blow dust out from under it, harder the lower it is
	wash_t -= dt
	if jets > 0.5 and up < hover * 1.5 and wash_t <= 0.0:
		wash_t = 0.5
		port.wash(p, gz, room.ship_len * lerpf(0.95, 0.7, clampf(up / hover, 0.0, 1.0)), 1.5, lerpf(0.25, 0.5, clampf(up / hover, 0.0, 1.0)))
	var touch: bool = up <= Gear.sink(room.vox, room.ship_model, sc) + 0.01
	if stage == "approach" and touch and not touched:
		_part("clamps")
		port.wash(p, gz, room.ship_len * 1.05, 1.7, 0.1)
	touched = touch

# ---------------------------------------------------------------- draw

## The hull in the surface's voxel layer, with its engine glow on the ground.
func draw_ship(vx):
	var paint: Color = room.ship_paint()
	Parts.put_hull(vx, room.ship_model, p, yaw, room.ship_k, vx.engines(paint, Gear.bells(thrust)), gz + z, p.y + room.ship_len * 0.45, g.vworld.fit.parts.parked(wings) if g != null and g.get("vworld") != null and not g.S.is_empty() else Parts.state(wings))
	var order: float = p.y + room.ship_len * 0.45
	Gear.draw(vx, room.ship_model, p, yaw, room.ship_k, gear, z - PARK_Z, gz, order, paint)
	Gear.jets(vx, room.ship_model, p, yaw, room.ship_k, z - PARK_Z, gz, order, jets, clock)
	Gear.burn(vx, room.ship_model, p, yaw, room.ship_k, gz + z, order, thrust, clock)
	Thrusters.work(vx, "pad", room.ship_model, p, yaw, room.ship_k, gz + z, order, clock, 26.0, 1.0, 0.7)
	port.draw(vx)
	var a := clampf(1.0 - z / 260.0, 0.15, 1.0)
	vx.add_light(p, gz + 6.0, room.ship_len * 0.9, Color(1.0, 0.6, 0.3), 1.2 * a)
	vx.add_light(c, gz + 6.0, pad_r * 3.0, Color(0.35, 1.0, 0.6) if stage == "approach" else Color(1.0, 0.8, 0.5), 0.6)

## The hull's shadow on the ground, shrinking and fading with height.
func draw_shadow():
	var k := clampf(1.0 - z / 500.0, 0.0, 1.0)
	if k > 0.0:
		room._shadow(p, room.ship_len * 0.42 * lerpf(0.6, 1.0, k), 0.9 * k)

func _font() -> Font:
	return g.ui.ui_bold if g != null and g.get("ui") != null and g.ui.get("ui_bold") != null else ThemeDB.fallback_font

func _txt(at: Vector2, s: String, n: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0):
	draw_string(_font(), at, s, align, w, g.ui.fs(n), col)

func _cross_at(q: Vector2, col: Color, m: float, w: float):
	draw_line(q - Vector2(m, 0), q - Vector2(m * 0.35, 0), col, w)
	draw_line(q + Vector2(m, 0), q + Vector2(m * 0.35, 0), col, w)
	draw_line(q - Vector2(0, m), q - Vector2(0, m * 0.35), col, w)
	draw_line(q + Vector2(0, m), q + Vector2(0, m * 0.35), col, w)

func _scr(q: Vector2, h: float) -> Vector2:
	return room.world.position + (q - Vector2(0, h * room.vox.view_tan)) * room.world.scale

func _draw():
	if g == null or g.get("ui") == null:
		return
	var vs := size
	var s: float = g.ui.ui_scale
	var title := "FINAL APPROACH" if mode == "in" else "LIFT-OFF"
	if stage == "settle":
		title = "TOUCHDOWN"
	var w := 300.0 * s
	var r := Rect2(Vector2(vs.x - 22.0 * s - w, 64.0 * s), Vector2(w, 86.0 * s))
	var ok := over_pad()
	var mc: Color = Style.GOOD if ok else Style.GOLD
	if mode == "out":
		mc = Style.NEON
	HudKit.neon_box(mc, true, 0.72).draw(get_canvas_item(), r)
	_txt(r.position + Vector2(12, 22) * s, title, 10, Color.WHITE)
	if mode == "in":
		var off := c - p
		var st := "OVER THE PAD: SETTLING" if ok else "PAD %d  ·  %.0f m  ·  ALT %.0f m" % [int(room.ship_pad.get("n", 1)), off.length() / room.T * 2.0, z / room.T * 2.0]
		if stage == "settle":
			st = "GEAR DOWN  ·  ENGINES IDLE"
		_txt(r.position + Vector2(12, 44) * s, st, 8, mc)
		if stage == "approach":
			var mode_txt: String = "AUTOPILOT  ·  " + g.controls.prompt("move") + " take over" if auto else "YOU HAVE THE STICK  ·  let go for autopilot"
			_txt(r.position + Vector2(12, 66) * s, mode_txt, 8, Style.DIM)
			var pc: Vector2 = _scr(c, gz)
			draw_arc(pc, pad_r * room.world.scale.x * 1.6, 0.0, TAU, 40, Color(mc, 0.85), 2.0 * s)
			_cross_at(_scr(p, gz), Color(mc, 0.95), 10.0 * s, 2.0 * s)
			if not steer_used and not auto and z <= hover + 1.0 and (comms == null or not comms.visible):
				_txt(Vector2(0, vs.y - 150.0 * s), "STEER OVER THE PAD TO SET DOWN  ·  " + g.controls.prompt("move"), 8, Color(Style.CYAN, 0.85), HORIZONTAL_ALIGNMENT_CENTER, vs.x)
	else:
		_txt(r.position + Vector2(12, 44) * s, "ALT %.0f m  ·  CLIMBING" % (z / room.T * 2.0), 8, mc)

func _unhandled_input(event):
	if g == null or g.get("controls") == null or done or stage != "approach":
		return
	if g.controls.hit(event, "use") or g.controls.hit(event, "interact"):
		auto = true
		idle_t = 0.0
		_play("tick")
		get_viewport().set_input_as_handled()

## Dev: jump to a stage at time t (render checks); hold freezes it there.
func dev_stage(s: String, t := 0.0, hold := false):
	match s:
		"approach", "high":
			_start("approach")
			z = lerpf(START_Z, hover, clampf(t / 3.0, 0.0, 1.0))
		"hover":
			_start("approach")
			z = hover
			p = c + Vector2(1.5, 1.2) * room.T * clampf(1.0 - t / 3.0, 0.0, 1.0)
			yaw = NOSE
		"settle":
			_start("settle")
		"rise":
			_start("rise")
			st_t = t
			z = lerpf(PARK_Z, hover * 1.4, smoothstep(0.0, RISE_T, t))
		"climb":
			_start("climb")
			st_t = t
			z = hover * 1.4 + t * 200.0
			p = c + Vector2(0, -t * 180.0)
	gear = 1.0 if z < 210.0 and s != "climb" else 0.0
	jets = climb_jets() if s == "climb" else 1.0
	wings = 1.0 if s in ["settle", "rise"] else 0.0
	thrust = climb_burn() if s == "climb" else Gear.IDLE
	freeze = hold
	if comms != null:
		comms.visible = s in ["approach", "high", "rise"]
	step(0.0)
