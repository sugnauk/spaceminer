extends Control
## Flown docking and launch in the hangar itself (v0.181): the same deck,
## voxel models, lighting and camera you walk around in, pulled back wide.
## Replaces the old chase-camera tunnel scenes (bay_exit.gd, bay_dock.gd):
## you fly your own hull through your bay's real space door, past its pillars
## and atmosphere shield, and set down on the pad you will walk off.
##
## Docking (mode "in", started by hangar.gd when opts.flown):
##   "approach"  out in open space beyond the door, nose in. Bay control
##               clears you and the autopilot lines her up. Touch the
##               stick and she is yours: A/D slide you across against the
##               draught off the shield, the brackets on the door go green
##               when you are centred, and off line at the hold mark you
##               hold short of the door. Let go and the autopilot has her.
##   "veil"      lined up, you glide in through the door and the shield (a
##               ripple across it, a cyan flash).
##   "pad"       over the deck: the ship turns round to park nose out while
##               the autopilot (or you, WASD) brings it over your pad; it holds
##               a hover until it is there and turned, then sets down.
##   "settle"    gear down, clamps locked; the hangar's own landing finishes
##               (its door closes behind you) and you are at the helm.
## Launch (mode "out", started by hangar.gd once the door is open):
##   "lift"      off the pad; the draught pushes you off line.
##   "line"      cruising for the door; line up (A/D) or hold short of it.
##   "veil"      out through the door and the shield,
##   "out"       into open space, the deck falling away behind; then back to
##               flight (exchange_dock.launch_done()).
## Walls only scrape (sparks and a shake), never hurting the hull. Reduced
## motion (Settings) and tests skip this: the hangar's plain animation plays.
##
## While any of the hull is out beyond the door it is drawn in its own voxel
## layer behind the deck (back), so the door's pillars and the wall around it
## hide it the way a real wall would; the room's OutsideMask steps aside and
## stars show through the open door.

const Voxel := preload("res://src/art/voxel.gd")
const Style := preload("res://src/ui/ui_style.gd")
const HudKit := preload("res://src/ui/hud_kit.gd")
const Refit := preload("res://src/core/refit.gd")
const HullFit := preload("res://src/art/hull_fit.gd")
const ShipSound := preload("res://src/core/ship_sound.gd")
const Gear := preload("res://src/art/landing_gear.gd")
const Thrusters := preload("res://src/art/thrusters.gd")

const LET_GO := 0.8             # s off the stick, docking, before the autopilot has her again
const IN_START := 16.0          # tiles beyond the door where the run in starts
const IN_SPEED := 95.0          # wu/s toward the door
const OUT_SPEED := 80.0         # wu/s cruising for the door on the way out
const STEER := 70.0             # wu/s across at full stick
const HOLD := 1.5               # tiles short of the door: off line, you hold here
const FLY_Z := 16.0             # hover height (wu, times the class scale)
# (through the door it flies at the height of the opening's middle: door_z)
const PARK_Z := 1.0             # the hangar's parked height (hangar.gd draw_hull)
const TURN := 1.3               # rad/s turning round over the deck
const LIFT_T := 1.2
const SETTLE_T := 1.1
const WINGS_T := 0.9               # folding wings swing in or out
const OUT_T := 1.8
const GEAR_T := 1.5             # the landing gear folding out or away
const NOSE_IN := PI * 0.5       # nose south, into the hangar
const NOSE_OUT := -PI * 0.5     # nose north, out of the door (parked)

var room                        # hangar.gd
var g
var mode := "in"
var stage := ""
var st_t := 0.0
var clock := 0.0
var done := false
var freeze := false             # dev: hold still for a render

var model := ""
var c := Vector2.ZERO           # your pad's centre
var hl := 40.0                  # hull half length (wu)
var hb := 20.0                  # hull half beam (wu)
var cs := 1.0                   # class scale (heights)
var door_z := 16.0              # height it goes through the door at (hangar.gd door_z())
var door_hw := 120.0            # door opening half width (wu)
var tol := 20.0                 # lined up within this of the door's centre line
var pad_r := 12.0
var bx := Vector2.ZERO          # the bay's walls (x min, x max)

var p := Vector2.ZERO           # hull centre on the deck plane
var z := 1.0                    # height above the deck
var yaw := NOSE_IN
var vx := 0.0                   # sideways speed
var vy := 0.0                   # pad stage: speed along the bay
var fwd := 0.0                  # speed through the door (toward it in, away out)
var off_x := 0.0                # where the lift's draught leaves you
var auto := false
var idle_t := 0.0
var steer_used := false
var holding := false
var crossed := false            # the shield has been crossed
var shake := 0.0
var flash := 0.0
var scrape_t := 0.0
var gear := 0.0                 # landing gear: 0 folded .. 1 down
var wings := 0.0                # folding wings: 0 spread .. 1 folded
var clamp_k := 0.0              # the deck's magnets: 0 off .. 1 holding the feet
var hover := 0.0                # hover thrusters 0..1
var thrust := 0.0               # main engines 0..1.5
var touched := false            # the feet are on the deck
var wash_t := 0.0
var back                        # Voxel layer for the hull beyond the door
var comms
var say_t := 0.0
var rng := RandomNumberGenerator.new()

func setup(r, m: String, how: String):
	room = r
	g = r.g
	mode = how
	model = m
	rng.seed = int(r.t * 100.0) + r.bay * 7 + (1 if how == "in" else 2)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	c = r.bay_centre(r.bay)
	hl = r.hull_len(m) * 0.5
	hb = r.hull_dims(m).y * r.V * r.fit_scale(m) * 0.5 * float(r.ShipLayout.GROWN.get(m.trim_prefix("vx_ship_"), {}).get("folded", 1.0))
	cs = r.ShipLayout.class_scale(r.key_cls(m.trim_prefix("vx_ship_")), m.trim_prefix("vx_ship_"))
	door_z = r.door_z(m, r.bay, cs)
	door_hw = 80.0 * r.V * r.door_scale(r.bay)
	tol = maxf(6.0, (door_hw - hb) * 0.45)
	pad_r = maxf(8.0, minf(hb, hl) * 0.35)
	var by: Dictionary = r.bays[r.bay]
	bx = Vector2(float(by.x0) * r.T + 5.0, (float(by.x0) + float(by.w)) * r.T - 5.0)
	_build()
	auto = mode == "in"             # a docking flies itself; launches are yours
	if mode == "in":
		_start("approach")
	else:
		_start("lift")
	step(0.0)

## Docking seen from outside so far (dock_run.gd): she is over her pad, turned
## round already, and only sets down.
func over_the_pad():
	crossed = true
	p = c
	yaw = NOSE_OUT
	fwd = 0.0
	gear = 0.6
	_start("pad")
	z = FLY_Z * cs
	_say("BAY CONTROL", "Bay 0%d. Your pad is lit." % (room.bay + 1), 4.0)
	step(0.0)

func _build():
	back = Voxel.new(null)
	back.draw_fn = draw_back
	back.material.set_shader_parameter("bands", 14.0)
	back.material.set_shader_parameter("grain", 0.1)
	back.material.set_shader_parameter("sun_dir", Vector3(-0.3, -0.6, 0.75))
	back.material.set_shader_parameter("sun_power", 1.0)
	back.material.set_shader_parameter("amb_col", Color(0.2, 0.24, 0.3))
	back.material.set_shader_parameter("fill_col", Color(0.4, 0.46, 0.56))
	if g != null and g.get("S") != null and not g.S.is_empty():
		Refit.paint_into(back, Refit.PAINT_SLOT, g.S, int(g.S.hull_id))
	room.world.add_child(back)
	room.world.move_child(back, 0)        # behind the deck, the walls and the door
	if g != null and g.get("ui") != null:
		comms = HudKit.Card.new(g.ui, "report", 340.0)
		comms.mouse_filter = Control.MOUSE_FILTER_IGNORE
		comms.visible = false
		if g.ui.get("theme_res") != null:
			comms.theme = g.ui.theme_res
		add_child(comms)

func _exit_tree():
	if back != null and is_instance_valid(back):
		back.queue_free()

func _start(s: String):
	stage = s
	st_t = 0.0
	var bn: int = room.bay + 1
	match s:
		"approach":
			off_x = (1.0 if rng.randf() < 0.5 else -1.0) * minf(tol * 2.4, door_hw * 0.8)
			p = Vector2(c.x + off_x, room.DOOR_Y - hl - IN_START * room.T)
			z = door_z
			yaw = NOSE_IN
			fwd = IN_SPEED
			_say("BAY CONTROL", "Cleared to bay 0%d, door open. Sit back, we have you." % bn, 6.0)
		"veil":
			if mode == "in":
				_say("BAY CONTROL", "Clean line. Your pad is lit.", 4.0)
			else:
				_say("BAY CONTROL", "Clean line. Safe flight.", 3.0)
		"lift":
			off_x = (1.0 if rng.randf() < 0.5 else -1.0) * minf(tol * 2.2, (bx.y - bx.x) * 0.5 - hb - 4.0)
			p = c
			z = maxf(z, room.HOVER_Z * cs)
			yaw = NOSE_OUT
			fwd = 0.0
			if _ship() != null:
				_ship().start()
			_say("BAY CONTROL", "Bay 0%d, door open, shield up. You have the stick: line up and take her out." % bn, 6.0)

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

# ------------------------------------------------------------ geometry

## Half extents of the hull on the deck plane at its current heading.
func ext() -> Vector2:
	return Vector2(absf(cos(yaw)) * hl + absf(sin(yaw)) * hb, absf(sin(yaw)) * hl + absf(cos(yaw)) * hb)

## Lined up with the door: 0 (far off) .. 1 (inside the brackets).
func lined() -> float:
	return clampf(2.0 - absf(p.x - c.x) / tol, 0.0, 1.0)

func is_lined() -> bool:
	return absf(p.x - c.x) <= tol

## How much of the hull is out beyond the door: 0 none .. 1 all of it.
func outside_k() -> float:
	var e := ext()
	return clampf((room.DOOR_Y - (p.y - e.y)) / (2.0 * e.y), 0.0, 1.0)

func over_pad() -> bool:
	return p.distance_to(c) <= pad_r and absf(angle_difference(yaw, NOSE_OUT)) < 0.06

## The shield's draught, sideways wu/s: stronger near the door.
func draught() -> float:
	var near := clampf(1.0 - absf(p.y - room.DOOR_Y) / (10.0 * room.T), 0.25, 1.0)
	return (sin(clock * 0.9 + 0.6) * 22.0 + sin(clock * 2.3 + 1.0) * 9.0) * near

## Where the camera looks: between the ship and its door, so you see both.
func focus() -> Vector2:
	var vt: float = room.vox.view_tan
	var q := p - Vector2(0, z * vt)
	var door := Vector2(c.x, room.DOOR_Y - 40.0 * vt)
	match stage:
		"approach", "line", "lift":
			return q.lerp(door, 0.45)
		"out":
			return q
	return q.lerp(c, 0.3)

# ---------------------------------------------------------------- step

func step(dt: float):
	clock += dt
	if freeze:
		dt = 0.0
	st_t += dt
	if say_t > 0.0:
		say_t -= dt
		if say_t <= 0.0 and comms != null:
			comms.visible = false
	_step_fx(dt)
	flash = move_toward(flash, 0.0, dt / 0.6)
	shake = move_toward(shake, 0.0, dt * 2.0)
	scrape_t = maxf(0.0, scrape_t - dt)
	match stage:
		"approach": _step_approach(dt)
		"veil": _step_veil(dt)
		"pad": _step_pad(dt)
		"settle": _step_settle(dt)
		"lift": _step_lift(dt)
		"line": _step_line(dt)
		"out": _step_out(dt)
	size = get_viewport_rect().size
	if back != null:
		back.view_tan = room.vox.view_tan
		back.queue_redraw()
	if comms != null and comms.visible and g.get("ui") != null:
		var s: float = g.ui.ui_scale
		comms.scale = Vector2.ONE * s
		comms.reset_size()
		comms.position = Vector2(size.x - (340.0 + 22.0) * s, round(162.0 * s))
	queue_redraw()

func _stick() -> Vector2:
	if g == null or g.get("controls") == null:
		return Vector2.ZERO
	return g.controls.move_vector()

## A/D across the door's line, with the draught; auto-align fights the draught.
func _steer_across(dt: float, msg: String):
	var dir := _stick()
	var want := 0.0
	if absf(dir.x) > 0.1:
		auto = false
		idle_t = 0.0
		steer_used = true
		want = dir.x * STEER
	elif auto:
		want = clampf(-(p.x - c.x) * 2.4 - draught(), -STEER, STEER)
	else:
		idle_t += dt
		# nobody on the stick for a while at the hold mark: bay control steps in
		if mode == "in" and idle_t > LET_GO:
			auto = true
		elif holding and idle_t > 8.0:
			auto = true
			_say("BAY CONTROL", msg % (room.bay + 1), 4.0)
	vx = lerpf(vx, want, minf(1.0, dt * 3.0))
	p.x += (vx + draught() * (0.25 if auto else 1.0)) * dt
	_clamp_x(bx.x, bx.y)

func _clamp_x(lo: float, hi: float):
	var e := ext()
	if p.x - e.x < lo or p.x + e.x > hi:
		p.x = clampf(p.x, lo + e.x, maxf(lo + e.x, hi - e.x))
		vx = -vx * 0.3
		_scrape(Vector2(p.x + (e.x if p.x > c.x else -e.x), p.y))

func _scrape(at: Vector2):
	shake = maxf(shake, 0.35)
	if scrape_t <= 0.0:
		scrape_t = 0.25
		_play("tick")
	room.port.sparks(at, z + 8.0 * cs, 8)

## Gear, thrusters and the gas they push about, from what the ship is doing.
func _step_fx(dt: float):
	var sc: float = room.fit_scale(model)
	var down: bool = stage in ["pad", "settle", "lift"] or (stage == "veil" and mode == "in" and crossed)
	var was := gear
	gear = move_toward(gear, 1.0 if down else 0.0, dt / GEAR_T)
	if (was <= 0.0 and gear > 0.0) or (was >= 1.0 and gear < 1.0):
		_part("gear", ShipSound.GEAR_LOCK / GEAR_T)
	var spread := wings
	wings = move_toward(wings, 1.0 if stage == "settle" or (stage == "pad" and touched) or (stage == "lift" and st_t < LIFT_T * 0.4) else 0.0, dt / WINGS_T)
	if (spread <= 0.0 and wings > 0.0) or (spread >= 1.0 and wings < 1.0):
		if HullFit.Parts.has_wings(room.vox, model):
			_part("wings")
	clamp_k = move_toward(clamp_k, 1.0 if stage == "settle" and st_t > 0.15 else 0.0, dt / 0.5)
	hover = move_toward(hover, 1.0 if stage in ["pad", "lift", "line"] else 0.0, dt / (0.5 if stage != "settle" else 0.7))
	var want := {"approach": 0.45, "veil": 0.5 if mode == "in" else 1.1, "line": 0.55, "out": 1.4}.get(stage, 0.0) as float
	if holding and stage in ["approach", "line"]:
		want = 0.1
	thrust = move_toward(thrust, want, dt * 1.6)
	if _ship() != null and dt > 0.0:
		if stage == "settle":
			if st_t > 0.3:
				_ship().stop()
		else:
			_ship().fly(minf(1.0, thrust / 1.4 + hover * 0.25), false, clampf(fwd / 520.0, 0.0, 1.0))
	# the hover jets roll vapour out over the deck; the feet land in a ring of it
	wash_t -= dt
	if hover > 0.5 and wash_t <= 0.0 and dt > 0.0 and outside_k() <= 0.0:
		wash_t = 0.55
		room.port.wash(p, 0.0, hl * 1.5, 1.3, 0.55)
	var touch: bool = z - PARK_Z * cs <= Gear.sink(room.vox, model, sc) + 0.01
	if stage == "pad" and touch and not touched and over_pad():
		shake = maxf(shake, 0.3)
		_part("clamps")
		room.port.wash(c, 0.0, hl * 1.7, 1.6, 0.4)
	if stage == "settle" and touched and st_t < dt * 1.5:
		# weight on: the struts breathe out
		for l in Gear.stand(room.vox, model, c, yaw, sc):
			room.port.vent(l[2], 7.0 * cs, float(l[1]) + 0.9, 0.6 * cs, 0.8)
	touched = touch

func _step_approach(dt: float):
	_steer_across(dt, "Bay 0%d, we'll guide you in.")
	var e := ext()
	var hold_y: float = room.DOOR_Y - HOLD * room.T - e.y
	holding = p.y >= hold_y - 2.0 and not is_lined()
	var target := 0.0 if holding else IN_SPEED * clampf((hold_y - p.y) / (6.0 * room.T) + 0.35, 0.35, 1.0)
	fwd = move_toward(fwd, target, dt * 120.0)
	p.y = minf(p.y + fwd * dt, hold_y)
	if p.y >= hold_y - 2.0 and is_lined():
		fwd = maxf(fwd, 40.0)
		_start("veil")

func _step_veil(dt: float):
	var e := ext()
	p.x = lerpf(p.x, c.x, minf(1.0, dt * 2.5))
	vx = 0.0
	var front: float = p.y - e.y if mode == "out" else p.y + e.y
	if mode == "in":
		fwd = move_toward(fwd, 55.0, dt * 60.0)
		p.y += fwd * dt
		if not crossed and p.y + e.y > room.DOOR_Y:
			_cross()
		if p.y - e.y > room.DOOR_Y + 0.6 * room.T:
			vy = fwd
			_start("pad")
	else:
		fwd = minf(fwd + dt * 160.0, 260.0)
		p.y -= fwd * dt
		if not crossed and front < room.DOOR_Y:
			_cross()
		if p.y + e.y < room.DOOR_Y - 0.5 * room.T:
			_start("out")

func _cross():
	crossed = true
	flash = 0.7
	shake = maxf(shake, 0.45)
	if room.bay < room.doors.size():
		room.doors[room.bay].pulse(0.5 + (p.x - c.x) / (2.0 * door_hw))
	_play("hangar_seal")

## Over the deck: turn round, steer over the pad and set down.
func _step_pad(dt: float):
	var dir := _stick()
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
	vx = lerpf(vx, want.x, k)
	vy = lerpf(vy, want.y, k)
	p += Vector2(vx, vy) * dt
	# turn round to park nose out once clear of the door
	if p.y - ext().y > room.DOOR_Y + 0.8 * room.T:
		yaw = move_toward(yaw, NOSE_OUT, TURN * dt)
	_clamp_x(bx.x, bx.y)
	var e := ext()
	var lo: float = room.DOOR_Y + e.y + 2.0
	var hi: float = (room.BAY_D - 1.2) * room.T - e.y
	if p.y < lo or p.y > hi:
		p.y = clampf(p.y, lo, maxf(lo, hi))
		vy = -vy * 0.3
		_scrape(Vector2(p.x, p.y + (e.y if p.y > c.y else -e.y)))
	var over := over_pad()
	# gently once the feet are down: the hull sinks onto its struts
	if z > FLY_Z * cs:
		# down from the door's height, once the tail is clear of it
		if p.y - e.y > room.DOOR_Y:
			z = maxf(FLY_Z * cs, z - dt * (door_z - FLY_Z * cs) / 1.3)
	else:
		z = move_toward(z, PARK_Z * cs if over else FLY_Z * cs, dt * (FLY_Z * cs / 1.4) * ((0.6 if touched else 1.0) if over else 0.8))
	holding = not over
	if over and z <= PARK_Z * cs + 0.01:
		_start("settle")
		shake = maxf(shake, 0.2)

func _step_settle(dt: float):
	p = p.lerp(c, minf(1.0, dt * 4.0))
	yaw = NOSE_OUT
	z = PARK_Z * cs
	vx = 0.0
	vy = 0.0
	if st_t >= SETTLE_T and not done:
		done = true
		room.fly_done()

func _step_lift(dt: float):
	z = move_toward(z, FLY_Z * cs, dt * FLY_Z * cs / LIFT_T)
	# the draught takes you off line as you come up
	p.x = lerpf(p.x, c.x + off_x, minf(1.0, dt * 1.2))
	if st_t >= LIFT_T:
		if g != null and g.get("exchange") != null and g.exchange.run.able():
			if not done:
				done = true
				room.fly_done()          # the way out is seen from outside (dock_run.gd)
		else:
			_start("line")

func _step_line(dt: float):
	_steer_across(dt, "Bay 0%d, we'll guide you out.")
	var e := ext()
	var hold_y: float = room.DOOR_Y + HOLD * room.T + e.y
	holding = p.y <= hold_y + 2.0 and not is_lined()
	var target := 0.0 if holding else OUT_SPEED
	fwd = move_toward(fwd, target, dt * 90.0)
	p.y = maxf(p.y - fwd * dt, hold_y)
	# climbing to the middle of the door on the way there
	z = maxf(z, lerpf(FLY_Z * cs, door_z, smoothstep(c.y, hold_y, p.y)))
	if p.y <= hold_y + 2.0 and is_lined():
		_start("veil")

func _step_out(dt: float):
	fwd = minf(fwd + dt * 220.0, 520.0)
	p.y -= fwd * dt
	z += dt * 20.0 * cs
	if st_t >= OUT_T and not done:
		done = true
		room.fly_done()

# ---------------------------------------------------------------- draw

func _paint() -> Color:
	return room.paint_tint()

func _put(v, order: float):
	var paint := _paint()
	HullFit.Parts.put_hull(v, model, p, yaw, room.fit_scale(model), v.engines(paint, Gear.bells(thrust)), z, order, g.vworld.fit.parts.parked(wings) if g != null and g.get("vworld") != null and not g.S.is_empty() else HullFit.Parts.state(wings))
	if g != null and g.get("S") != null and not g.S.is_empty() and model == "vx_ship_" + str(g.db.hull(int(g.S.hull_id)).key):
		HullFit.draw_on(v, g.S, g.db.hull(int(g.S.hull_id)), model, p, yaw, room.fit_scale(model), z, order, paint, [], [], 0.0, room.t)
	var sc: float = room.fit_scale(model)
	var up := z - PARK_Z * cs
	Gear.draw(v, model, p, yaw, sc, gear, up, 0.0, order, paint)
	Gear.jets(v, model, p, yaw, sc, up, 0.0, order, hover, clock)
	Gear.burn(v, model, p, yaw, sc, z, order, thrust, clock)
	Thrusters.work(v, "bay", model, p, yaw, sc, z, order, clock, 26.0, 1.0, 0.7)
	v.add_light(p, z + 30.0 * cs, 90.0 * cs, Color(0.6, 0.8, 1.0), 0.5)

## In the room's voxel layer: the hull once any of it is inside the door.
## Half through, it sorts behind the door frame so the pillars and header
## stay in front of it.
func draw_front(v):
	var k := outside_k()
	if k >= 1.0:
		return
	var e := ext()
	_put(v, room.DOOR_Y - 6.0 if k > 0.0 else p.y + e.y)
	if stage in ["pad", "settle"]:
		v.add_light(c, 4.0, 160.0, Color(1.0, 0.75, 0.3), 0.6 + 0.4 * sin(room.t * 6.0))

## Over the shield (hangar.gd draw_through()): the part that is through it.
func draw_through(v):
	var e := ext()
	if (mode == "out" or outside_k() < 1.0) and room.in_doorway(p, e.y, z, cs):
		v.front_lift = z
		_put(v, p.y + e.y)

## Behind the deck: the hull while all of it is out beyond the door.
func draw_back(v):
	if outside_k() < 1.0:
		return
	_put(v, p.y)

func _font() -> Font:
	return g.ui.ui_bold if g != null and g.get("ui") != null and g.ui.get("ui_bold") != null else ThemeDB.fallback_font

func _fs(n: int) -> int:
	return g.ui.fs(n) if g != null and g.get("ui") != null else n

func _txt(at: Vector2, s: String, n: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0):
	draw_string(_font(), at, s, align, w, _fs(n), col)

func _bracket(a: Vector2, b: Vector2, col: Color, w: float):
	var r := Rect2(a, b - a).abs()
	var m := minf(r.size.x, r.size.y) * 0.25
	for cn in [[r.position, Vector2(1, 1)], [Vector2(r.end.x, r.position.y), Vector2(-1, 1)], [Vector2(r.position.x, r.end.y), Vector2(1, -1)], [r.end, Vector2(-1, -1)]]:
		var q: Vector2 = cn[0]
		var d: Vector2 = cn[1]
		draw_line(q, q + Vector2(d.x * m, 0), col, w)
		draw_line(q, q + Vector2(0, d.y * m), col, w)

func _cross_at(q: Vector2, col: Color, m: float, w: float):
	draw_line(q - Vector2(m, 0), q - Vector2(m * 0.35, 0), col, w)
	draw_line(q + Vector2(m, 0), q + Vector2(m * 0.35, 0), col, w)
	draw_line(q - Vector2(0, m), q - Vector2(0, m * 0.35), col, w)
	draw_line(q + Vector2(0, m), q + Vector2(0, m * 0.35), col, w)

func _draw():
	if g == null or g.get("ui") == null:
		return
	var vs := size
	var s: float = g.ui.ui_scale
	if flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, vs), Color(0.55, 0.9, 1.0, smoothstep(0.0, 1.0, flash) * 0.55))
	if stage == "out":
		draw_rect(Rect2(Vector2.ZERO, vs), Color(0.012, 0.018, 0.035, clampf((st_t - OUT_T + 0.6) / 0.6, 0.0, 1.0)))
	var title := "DOCKING" if mode == "in" else "LAUNCH"
	match stage:
		"veil": title = "THROUGH THE SHIELD"
		"pad": title = "SET DOWN ON THE PAD"
		"settle": title = "CLAMPS LOCKED"
		"out": title = "CLEAR OF THE STATION"
	var w := 300.0 * s
	var r := Rect2(Vector2(vs.x - 22.0 * s - w, 64.0 * s), Vector2(w, 86.0 * s))
	var steer_stage := stage in ["approach", "line", "lift"]
	var ok := is_lined() if steer_stage else over_pad()
	var mc := Style.GOOD if ok else Style.GOLD
	if stage in ["veil", "out"]:
		mc = Style.NEON
	HudKit.neon_box(mc, true, 0.72).draw(get_canvas_item(), r)
	_txt(r.position + Vector2(12, 22) * s, title, 10, Color.WHITE)
	var vt: float = room.vox.view_tan
	var ds: float = room.door_scale(room.bay)
	if steer_stage:
		var dist: float = absf((p.y + (ext().y if mode == "in" else -ext().y)) - room.DOOR_Y) / room.T * 2.0
		var lr := "CENTRED" if is_lined() else ("%.1f m %s" % [absf(p.x - c.x) / room.T * 2.0, "LEFT" if p.x < c.x else "RIGHT"])
		_txt(r.position + Vector2(12, 44) * s, "BAY 0%d DOOR  ·  %d m  ·  %s" % [room.bay + 1, int(dist), lr], 8, mc)
		var mode_txt: String = _who() if mode == "in" else "AUTO-ALIGN ENGAGED" if auto else g.controls.prompt("use") + " auto-align  ·  " + g.controls.prompt("move") + " line up"
		_txt(r.position + Vector2(12, 66) * s, mode_txt, 8, Style.DIM)
		# brackets on the open door: the lane you must be in, and your hull's mark
		var y0: float = room.DOOR_Y
		var hz := (z + 10.0 * cs)
		var a: Vector2 = room.to_screen(Vector2(c.x - tol - hb, y0), hz + 30.0 * ds)
		var b: Vector2 = room.to_screen(Vector2(c.x + tol + hb, y0), maxf(0.0, hz - 30.0 * ds))
		_bracket(a, b, Color(mc, 0.85), 2.0 * s)
		_cross_at(room.to_screen(Vector2(p.x, y0), hz), Color(mc, 0.95), 10.0 * s, 2.0 * s)
		if holding and (comms == null or not comms.visible):
			_txt(Vector2(0, vs.y - 150.0 * s), "HOLDING SHORT OF THE DOOR: LINE UP IN THE BRACKETS", 8, Style.GOLD, HORIZONTAL_ALIGNMENT_CENTER, vs.x)
		elif not steer_used and not auto and (comms == null or not comms.visible):
			_txt(Vector2(0, vs.y - 150.0 * s), "LINE UP WITH THE DOOR  ·  " + g.controls.prompt("move"), 8, Color(Style.CYAN, 0.85), HORIZONTAL_ALIGNMENT_CENTER, vs.x)
	elif stage == "pad" or stage == "settle":
		var off := c - p
		var st := "OVER THE PAD: SETTLING" if ok else "PAD %.1f m  ·  ALT %.1f m" % [off.length() / room.T * 2.0, maxf(0.0, z - PARK_Z * cs) / room.T * 2.0]
		if absf(angle_difference(yaw, NOSE_OUT)) >= 0.06:
			st = "TURNING ROUND  ·  " + st
		if stage == "settle":
			st = "GEAR DOWN  ·  CLAMPS LOCKED"
		_txt(r.position + Vector2(12, 44) * s, st, 8, mc)
		if stage == "pad":
			_txt(r.position + Vector2(12, 66) * s, _who(), 8, Style.DIM)
			# the pad ring and where you would touch down now
			var pc: Vector2 = room.to_screen(c, 0.0)
			var rr: float = pad_r * room.world.scale.x
			draw_arc(pc, rr, 0.0, TAU, 40, Color(mc, 0.8), 2.0 * s)
			_cross_at(room.to_screen(p, 0.0), Color(mc, 0.95), 10.0 * s, 2.0 * s)
			if not steer_used and not auto and (comms == null or not comms.visible):
				_txt(Vector2(0, vs.y - 150.0 * s), "STEER OVER THE PAD TO SET DOWN  ·  " + g.controls.prompt("move"), 8, Color(Style.CYAN, 0.85), HORIZONTAL_ALIGNMENT_CENTER, vs.x)

## Who flies her in, and how to change that.
func _who() -> String:
	return "AUTOPILOT  ·  " + g.controls.prompt("move") + " take over" if auto else "YOU HAVE THE STICK  ·  let go for autopilot"

func _unhandled_input(event):
	if g == null or g.get("controls") == null or done:
		return
	if not (g.controls.hit(event, "use") or g.controls.hit(event, "interact")):
		return
	if stage in ["approach", "line", "lift", "pad"]:
		auto = mode == "in" or not auto
		idle_t = 0.0
		_play("tick")
		get_viewport().set_input_as_handled()

## Dev: jump to a stage at time t (render checks); hold freezes it there.
func dev_stage(s: String, t := 0.0, hold := false):
	var e := ext()
	match s:
		"approach":
			_start("approach")
			p.y = lerpf(p.y, room.DOOR_Y - HOLD * room.T - e.y, clampf(t / 5.0, 0.0, 1.0))
		"line":
			_start("lift")
			_start("line")
			p.x = c.x + off_x * 0.8
			p.y = lerpf(c.y, room.DOOR_Y + HOLD * room.T + e.y, clampf(t / 3.0, 0.0, 1.0))
			z = lerpf(FLY_Z * cs, door_z, clampf(t / 3.0, 0.0, 1.0))
		"veil":
			stage = "veil"
			st_t = 0.0
			p.x = c.x
			z = door_z
			if mode == "in":
				yaw = NOSE_IN
				p.y = room.DOOR_Y - e.y + clampf(t, 0.0, 1.0) * 2.0 * e.y * 0.6
			else:
				yaw = NOSE_OUT
				p.y = room.DOOR_Y + e.y - clampf(t, 0.0, 1.0) * 2.0 * e.y * 0.6
			crossed = true
			if room.bay < room.doors.size():
				room.doors[room.bay].ripple = 0.3
		"pad":
			stage = "pad"
			st_t = 0.0
			var k := clampf(t / 3.0, 0.0, 1.0)
			yaw = lerpf(NOSE_IN, NOSE_OUT, k)
			p = Vector2(c.x + lerpf(hb * 0.6, 4.0, k), lerpf(room.DOOR_Y + 2.0 * room.T + hl, c.y - 6.0, k))
			z = lerpf(FLY_Z, PARK_Z + 3.0, k * k) * cs
		"out":
			stage = "out"
			st_t = 0.0
			yaw = NOSE_OUT
			p.x = c.x
			p.y = room.DOOR_Y - hl - 2.0 * room.T - t * 260.0
			z = door_z + t * 20.0 * cs
		_:
			_start(s)
	gear = 1.0 if s in ["pad", "settle", "lift"] else 0.0
	hover = 1.0 if s in ["pad", "lift", "line"] else 0.0
	thrust = {"approach": 0.45, "veil": 0.8, "line": 0.55, "out": 1.4}.get(s, 0.0)
	clamp_k = 1.0 if s == "settle" else 0.0
	wings = 1.0 if s in ["settle", "lift"] else 0.0
	freeze = hold
	flash = 0.0
	if comms != null:
		comms.visible = s in ["approach", "lift"]
	step(0.0)
