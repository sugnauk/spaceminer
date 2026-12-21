extends "res://src/stations/bay_exit.gd"
## Flown docking: the launch (bay_exit.gd) the other way round, in the same
## spirit as a planet landing's final approach (planets/descent.gd). The
## space-side autopilot (exchange_dock.dock()) brings you onto the lane; then
## a chase camera behind your ship, looking at the station's face, hands you
## the stick:
##
##   "approach" bay control clears you in; you drift toward your bay's door
##              in the station's face, a touch off line, the lead-in lights
##              chasing toward the opening.
##   "line"     line up with the door with WASD (A/D across, W/S up and down)
##              against the draught off the shield; the box on the shield
##              goes green when you're centred. Off line at the hold mark you
##              hold short outside the door until you are. E (interact)
##              toggles auto-align.
##   "veil"     lined up, you glide in through the door and the atmosphere
##              shield (the ripple, a cyan flash) into the bay.
##   "pad"      the final moment: your pad is marked on the deck. Steer over
##              it with WASD (A/D across, W/S along the bay); the ship holds a
##              hover until it is over the pad, then settles down onto it. E
##              toggles the auto-land; leave the stick long enough and bay
##              control lands you.
##   "settle"   gear down, clamps locked; then the hangar takes over
##              (exchange_dock.dock_done()), its door closing behind you.
##
## Walls only scrape, as on the way out: the hull is never hurt. Reduced
## motion (Settings) skips this scene and docks the old way.

const IN_Z := 12.5              # where the run starts, out in front of the door
const IN_SPEED := 2.0           # units/s toward the door
const PAD_Z := -6.0             # the pad's centre along the bay
const HOVER_Y := -0.05          # ship centre while hovering in the bay
const SETTLE_T := 1.3
const DOCK_OUT_T := 0.5

var hold_z := DOOR_D + 1.6      # off line here, you hold short of the door
var pad_r := 0.5
var vz := 0.0                   # speed along the bay in the pad stage (- = deeper in)
var landed_k := 0.0             # pad stage: 0 hovering .. 1 on the deck

func setup(game, o := {}):
	super.setup(game, o)
	pad_r = half.x * 1.25
	mat.set_shader_parameter("planet_dir", Vector3(-0.62, 0.22, -1.0))

func _start(s: String):
	stage = s
	st_t = 0.0
	match s:
		"roll", "approach":
			stage = "approach"
			sp = Vector3(off0.x, off0.y, IN_Z)
			fwd = IN_SPEED
			g.audio.play("launch", Vector2.ZERO, -6.0)
			_say("BAY CONTROL", "Cleared to bay 0%d. You have the stick: line up with the door and bring her in." % bay_no, 6.0)
		"veil":
			g.audio.play("launch", Vector2.ZERO, -4.0)
			_say("BAY CONTROL", "Clean line. Your pad is lit: set her down.", 3.5)
		"pad":
			vz = -fwd
			auto = false
			idle_t = 0.0
			holding = false
		"settle":
			g.audio.play("clamp", Vector2.ZERO)
			_say("BAY CONTROL", "Clamps locked. Welcome aboard.", 3.0)
		"out":
			pass

func yaw() -> float:
	return PI

func eng_back() -> float:
	return 1.0

func pad_xzr() -> Vector3:
	return Vector3(0.0, PAD_Z, pad_r) if stage in ["veil", "pad", "settle", "out"] else Vector3(0.0, PAD_Z, -1.0)

func pitch() -> float:
	return lerpf(0.16, 0.38, _cam_k()) + 0.07 * _out_k()

## Out in front of the station the camera sits higher and further back, so
## the ship sits low and the door shows above it; it closes in to fit
## through the door behind you.
func _out_k() -> float:
	return clampf((sp.z - DOOR_D) / 2.0, 0.0, 1.0) if stage in ["approach", "line", "veil"] else 0.0

func bank() -> float:
	return sv.x * 0.05 + sin(clock * 31.0) * shake * 0.012

## The camera climbs and tips down toward the pad once you're in the bay.
func _cam_k() -> float:
	match stage:
		"pad", "settle", "out": return 1.0
		"veil": return clampf((SHIELD_Z - sp.z) / 1.5, 0.0, 1.0)
	return 0.0

func thrust() -> float:
	match stage:
		"approach": return 0.35
		"line": return 0.3 if holding else 0.4
		"veil": return 0.45
		"pad": return 0.15 + 0.3 * (1.0 - landed_k)
	return 0.05

func floor_y() -> float:
	return BAY_FLOOR + half.y + 0.015

## Over the pad: within the inner ring, where the ship can set down.
func over_pad() -> bool:
	return Vector2(sp.x, sp.z - PAD_Z).length() < pad_r * 0.45

func pad_off() -> Vector2:
	return Vector2(sp.x, sp.z - PAD_Z)

func _step_stage(dt: float):
	match stage:
		"approach", "line": _step_in(dt)
		"veil": _step_through(dt)
		"pad": _step_pad(dt)
		"settle": _step_settle(dt)
		"out": _step_done(dt)

## Out in front of the station: drift in and line up (A/D across, W/S up
## and down; screen right is the station's -x from out here).
func _step_in(dt: float):
	var dir: Vector2 = g.controls.move_vector() if g.get("controls") != null else Vector2.ZERO
	var want := Vector2.ZERO
	if dir.length() > 0.1:
		auto = false
		idle_t = 0.0
		steer_used = true
		want = Vector2(-dir.x, -dir.y).limit_length(1.0) * 0.95
	elif auto:
		want = (-Vector2(sp.x, sp.y) * 2.4 - draught_in()).limit_length(0.95)
	else:
		idle_t += dt
		if holding and idle_t > 8.0:
			auto = true
			_say("BAY CONTROL", "Bay 0%d, we'll guide you in." % bay_no, 4.0)
	sv = sv.lerp(want, minf(1.0, dt * 3.0))
	var drift := draught_in() * (0.25 if auto else 1.0)
	sp.x = clampf(sp.x + (sv.x + drift.x) * dt, -2.6, 2.6)
	sp.y = clampf(sp.y + (sv.y + drift.y) * dt, -1.6, 1.6)
	if stage == "approach" and sp.z < IN_Z - 2.0:
		stage = "line"
	holding = sp.z <= hold_z + 0.6 and not is_lined()
	var target := 0.0 if holding else IN_SPEED * clampf((sp.z - hold_z) / 3.0 + 0.35, 0.35, 1.0)
	fwd = move_toward(fwd, target, dt * 2.0)
	sp.z = maxf(sp.z - fwd * dt, hold_z)
	if sp.z <= hold_z + 0.6 and is_lined():
		fwd = maxf(fwd, 1.2)
		_start("veil")

## The shield's draught outside the door: like the bay's, strongest near it.
func draught_in() -> Vector2:
	var near := clampf(1.0 - (sp.z - DOOR_D) / 10.0, 0.2, 1.0)
	return Vector2(sin(clock * 0.9 + 0.6) * 0.3 + sin(clock * 2.3 + 1.0) * 0.1, sin(clock * 1.3) * 0.09 + sin(clock * 3.1) * 0.04) * near

## Through the door and the shield, easing off into the bay.
func _step_through(dt: float):
	var was := sp.z
	sp.x = lerpf(sp.x, 0.0, minf(1.0, dt * 2.5))
	sp.y = lerpf(sp.y, HOVER_Y if sp.z < 0.0 else 0.0, minf(1.0, dt * 2.0))
	sv = sv.lerp(Vector2.ZERO, minf(1.0, dt * 3.0))
	fwd = move_toward(fwd, 1.6, dt * 1.5)
	sp.z -= fwd * dt
	if was > SHIELD_Z and sp.z <= SHIELD_Z:
		ripple = 0.0
		flash = 0.8
		flash_col = Color(0.55, 0.9, 1.0)
		shake = 0.45
		g.audio.play("hangar_seal", Vector2.ZERO)
	if sp.z < -1.6:
		_start("pad")

## The final moment: over the pad and down. A/D across, W/S along the bay.
func _step_pad(dt: float):
	var dir: Vector2 = g.controls.move_vector() if g.get("controls") != null else Vector2.ZERO
	var off := pad_off()
	var want := Vector2.ZERO          # x across, y along the bay (z)
	if dir.length() > 0.1:
		auto = false
		idle_t = 0.0
		steer_used = true
		want = Vector2(-dir.x, dir.y).limit_length(1.0) * 0.8
	elif auto:
		want = (-off * 1.8).limit_length(0.9)
	else:
		idle_t += dt
		if idle_t > 6.0 and not over_pad():
			auto = true
			_say("BAY CONTROL", "Bay 0%d, auto-land engaged." % bay_no, 3.5)
	var k := minf(1.0, dt * 2.2)
	sv.x = lerpf(sv.x, want.x, k)
	vz = lerpf(vz, want.y, k if (dir.length() > 0.1 or auto) else minf(1.0, dt * 0.9))
	sp.x += sv.x * dt
	sp.z += vz * dt
	if sp.z < -bay_len_lim() or sp.z > -0.5:
		sp.z = clampf(sp.z, -bay_len_lim(), -0.5)
		vz = -vz * 0.3
		_scrape()
	var lim := BAY_W - half.x - 0.05
	if absf(sp.x) > lim:
		sp.x = signf(sp.x) * lim
		sv.x = -sv.x * 0.3
		_scrape()
		var p := project(Vector3(sp.x + signf(sp.x) * half.x, sp.y, sp.z))
		for i in range(3):
			sparks.append([p, Vector2(rng.randf_range(-160, 160), rng.randf_range(-220, -40)), 0.5])
	# the ship holds a hover until it is over the pad, then settles onto it
	var over := over_pad()
	var to := floor_y() if over else HOVER_Y
	sp.y = move_toward(sp.y, to, dt * (0.34 if over else 0.5))
	landed_k = clampf((HOVER_Y - sp.y) / (HOVER_Y - floor_y()), 0.0, 1.0)
	holding = not over
	if over and sp.y <= floor_y() + 0.002:
		_start("settle")

func bay_len_lim() -> float:
	return 12.0

func _scrape():
	shake = maxf(shake, 0.35)
	if scrape_t <= 0.0:
		scrape_t = 0.25
		g.audio.play("tick", Vector2.ZERO)

func _step_settle(dt: float):
	sp.x = lerpf(sp.x, 0.0, minf(1.0, dt * 3.0))
	sp.z = lerpf(sp.z, PAD_Z, minf(1.0, dt * 3.0))
	sp.y = floor_y()
	sv = Vector2.ZERO
	vz = 0.0
	landed_k = 1.0
	if st_t < 0.15:
		shake = maxf(shake, 0.2)
	if st_t >= SETTLE_T:
		_start("out")

func _step_done(_dt: float):
	if st_t >= DOCK_OUT_T and not done:
		done = true
		var host = g.get("exchange")
		if host != null and host.has_method("dock_done"):
			host.dock_done()

func _step_cam(dt: float):
	var k := minf(1.0, dt * 4.0) if dt > 0.0 else 1.0
	var ck := _cam_k()
	var ok := _out_k()
	var want := Vector3(sp.x * 0.7, sp.y * 0.5 + lerpf(CAM_UP, 0.95, ck) + 0.5 * ok, sp.z + lerpf(CAM_BACK, 2.7, ck) + 1.0 * ok)
	cam.x = lerpf(cam.x, want.x, k)
	cam.y = lerpf(cam.y, want.y, k)
	cam.z = want.z
	if cam.z > -0.3 and cam.z < DOOR_D + 0.3:
		cam.x = clampf(cam.x, -OPEN.x + 0.05, OPEN.x - 0.05)
		cam.y = clampf(cam.y, -OPEN.y + 0.05, OPEN.y - 0.05)
	elif cam.z <= -0.3:
		cam.x = clampf(cam.x, -BAY_W + 0.05, BAY_W - 0.05)
		cam.y = clampf(cam.y, BAY_FLOOR + 0.05, BAY_TOP - 0.05)

func _update_view(vs: Vector2):
	super._update_view(vs)
	mat.set_shader_parameter("show_target", 1.0 if stage in ["approach", "line"] else 0.0)
	mat.set_shader_parameter("rush", 0.0)
	var inside := stage in ["pad", "settle", "out"]
	mat.set_shader_parameter("chase", -1.0 if inside else 1.0)
	mat.set_shader_parameter("lined", (1.0 if over_pad() else 0.0) if inside else lined())
	# the hull leans the way it slides (screen right is -x from out here)
	shipview.rotation = bank() * 0.6 - sv.x * 0.08

func _draw_fx():
	super._draw_fx()
	if stage in ["pad", "settle"]:
		# the ship's shadow on the deck, sharpening as it comes down
		var p := project(Vector3(sp.x, BAY_FLOOR, sp.z))
		var r := scale_at(Vector3(sp.x, BAY_FLOOR, sp.z)) * half.x * (1.3 - 0.3 * landed_k)
		fx.draw_texture_rect(glow_tex, Rect2(p - Vector2(r, r * 0.35), Vector2(r * 2.0, r * 0.7)), false, Color(0.3, 0.6, 1.0, 0.12 + 0.2 * landed_k))

func _draw_hud():
	var vs := hud.size
	var s: float = g.ui.ui_scale
	if flash > 0.0:
		hud.draw_rect(Rect2(Vector2.ZERO, vs), Color(flash_col, smoothstep(0.0, 1.0, flash) * 0.85))
	if stage == "out":
		var kf := clampf(st_t / DOCK_OUT_T, 0.0, 1.0)
		hud.draw_rect(Rect2(Vector2.ZERO, vs), Color(0.012, 0.018, 0.035, kf))
	var title := "DOCKING"
	match stage:
		"veil": title = "THROUGH THE SHIELD"
		"pad": title = "SET DOWN ON THE PAD"
		"settle", "out": title = "CLAMPS LOCKED"
	var tl := Vector2(22, 22) * s
	var nm := ("BAY 0%d" % bay_no) + (("  ·  " + where.to_upper()) if where != "" else "")
	_box(Rect2(tl - Vector2(10, 6) * s, Vector2(maxf(250.0, 12.0 + nm.length() * 8.5) * s, 56 * s)), Style.NEON)
	_txt(tl + Vector2(0, 20 * s), title, 16, Style.NEON)
	_txt(tl + Vector2(0, 42 * s), nm, 8, Style.TEXT)
	var w := 300.0 * s
	var tr := Vector2(vs.x - 22 * s, 22 * s)
	var r := Rect2(Vector2(tr.x - w, tr.y), Vector2(w, 86 * s))
	var mode_txt: String = ("AUTO-LAND ENGAGED" if stage == "pad" else "AUTO-ALIGN ENGAGED") if auto else g.controls.prompt("use") + (" auto-land" if stage == "pad" else " auto-align") + "  ·  " + g.controls.prompt("move") + (" steer" if stage == "pad" else " line up")
	var mc: Color
	if stage == "approach" or stage == "line":
		var ok := is_lined()
		mc = Style.GOOD if ok else Style.GOLD
		_box(r, mc)
		_txt(r.position + Vector2(12, 22) * s, "BAY 0%d  ·  DOOR %d m" % [bay_no, int(maxf(0.0, sp.z - DOOR_D) * 12.0)], 8, Color.WHITE)
		# from out here the station's +x is on your left
		var lr := "CENTRED" if absf(sp.x) <= TARGET.x else ("%.1f m %s" % [absf(sp.x) * 12.0, "RIGHT" if sp.x < 0.0 else "LEFT"])
		var ud := "LEVEL" if absf(sp.y) <= TARGET.y else ("%.1f m %s" % [absf(sp.y) * 12.0, "LOW" if sp.y < 0.0 else "HIGH"])
		_txt(r.position + Vector2(12, 44) * s, lr + "  ·  " + ud, 8, mc)
		_txt(r.position + Vector2(12, 66) * s, mode_txt, 8, Style.DIM)
		var c := project(Vector3(sp.x, sp.y, SHIELD_Z))
		_cross(c, Color(mc, 0.9), 9.0 * s, s)
		if stage == "line" and holding and not comms.visible:
			_txt(Vector2(0, vs.y - 90 * s), "HOLDING SHORT OF THE DOOR: LINE UP IN THE BOX", 8, Style.GOLD, HORIZONTAL_ALIGNMENT_CENTER, vs.x)
		elif not steer_used and not auto and not comms.visible:
			_txt(Vector2(0, vs.y - 90 * s), "LINE UP WITH THE DOOR  ·  " + g.controls.prompt("move"), 8, Color(Style.CYAN, 0.85), HORIZONTAL_ALIGNMENT_CENTER, vs.x)
	elif stage == "pad" or stage == "settle":
		var ok := over_pad()
		mc = Style.GOOD if ok else Style.GOLD
		_box(r, mc)
		var off := pad_off()
		_txt(r.position + Vector2(12, 22) * s, "PAD  ·  %.1f m  ·  ALT %.1f m" % [off.length() * 12.0, maxf(0.0, sp.y - floor_y()) * 12.0], 8, Color.WHITE)
		var across := "ACROSS OK"
		if absf(off.x) > pad_r * 0.3:
			across = "%.1f m %s" % [absf(off.x) * 12.0, "RIGHT" if off.x < 0.0 else "LEFT"]
		var along := "ALONG OK"
		if absf(off.y) > pad_r * 0.3:
			along = "%.1f m %s" % [absf(off.y) * 12.0, "SHORT" if off.y > 0.0 else "LONG"]
		var st := "OVER THE PAD: SETTLING" if ok else across + "  ·  " + along
		if stage == "settle":
			st = "GEAR DOWN  ·  CLAMPS LOCKED"
		_txt(r.position + Vector2(12, 44) * s, st, 8, mc)
		if stage == "pad":
			_txt(r.position + Vector2(12, 66) * s, mode_txt, 8, Style.DIM)
			# where you'd touch down now
			_cross(project(Vector3(sp.x, BAY_FLOOR, sp.z)), Color(mc, 0.9), 10.0 * s, s)
			if not steer_used and not auto and not comms.visible:
				_txt(Vector2(0, vs.y - 90 * s), "STEER OVER THE PAD TO SET DOWN  ·  " + g.controls.prompt("move"), 8, Color(Style.CYAN, 0.85), HORIZONTAL_ALIGNMENT_CENTER, vs.x)

func _cross(c: Vector2, col: Color, m: float, s: float):
	hud.draw_line(c - Vector2(m, 0), c - Vector2(m * 0.35, 0), col, 2.0 * s)
	hud.draw_line(c + Vector2(m, 0), c + Vector2(m * 0.35, 0), col, 2.0 * s)
	hud.draw_line(c - Vector2(0, m), c - Vector2(0, m * 0.35), col, 2.0 * s)
	hud.draw_line(c + Vector2(0, m), c + Vector2(0, m * 0.35), col, 2.0 * s)

func _unhandled_input(event):
	if g == null or g.get("controls") == null:
		return
	if not (g.controls.hit(event, "use") or g.controls.hit(event, "interact")):
		return
	if stage in ["approach", "line", "pad"]:
		auto = not auto
		idle_t = 0.0
		g.audio.play("tick", Vector2.ZERO)
		get_viewport().set_input_as_handled()

## Dev: jump to a stage at time t (render checks); hold freezes it there.
func dev_stage(s: String, t := 0.0, hold := false):
	_start(s)
	match s:
		"line":
			stage = "line"
			sp = Vector3(0.32, -0.08, lerpf(IN_Z - 2.0, hold_z, clampf(t / 5.0, 0.0, 1.0)))
		"veil":
			sp = Vector3(0.0, 0.0, lerpf(hold_z, -1.5, clampf(t / 1.5, 0.0, 1.0)))
			fwd = 1.6
			if sp.z <= SHIELD_Z:
				ripple = clampf((SHIELD_Z - sp.z) / 2.0, 0.0, 0.9)
		"pad":
			var k := clampf(t / 4.0, 0.0, 1.0)
			sp = Vector3(lerpf(0.35, 0.05, k), lerpf(HOVER_Y, floor_y() + 0.06, k), lerpf(-2.2, PAD_Z + 0.2, k))
		"settle", "out":
			sp = Vector3(0.0, floor_y(), PAD_Z)
		_:
			sp.z = IN_Z - t * IN_SPEED * 0.5
	st_t = t
	freeze = hold
	flash = 0.0
	comms.visible = s in ["roll", "approach"]
	cam = Vector3(sp.x * 0.7, sp.y * 0.5 + CAM_UP, sp.z + CAM_BACK)
	_step_cam(0.0)
