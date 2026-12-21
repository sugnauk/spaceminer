extends Node2D
## Hangar launches: the run out through your bay's space door, in the same
## spirit as a planet landing (planets/descent.gd). The hangar (hangar.gd)
## lifts your ship off the deck and opens the door; once the hull starts to
## slide toward it, exchange_dock.gd swaps the hangar for this scene:
##
##   "roll"   a chase camera behind your ship in the bay, a real perspective
##            view (shaders/bay_exit.gdshader): deck guide lights chasing
##            toward the door, the frame's beacons turning. Bay control hands
##            you the stick.
##   "line"   you line up with the door with WASD (A/D across, W/S up and
##            down) while the draught off the shield pushes you about; the
##            target box on the shield goes green when you're centred. Off
##            line at the hold mark, the ship holds short of the door until
##            you are. E (interact) toggles auto-align, as on a planet's
##            final approach.
##   "veil"   lined up, the engines open up and you punch through the door
##            and the atmosphere shield (the ripple, a cyan flash).
##   "out"    open space ahead, stars streaking; then back to flight
##            (exchange_dock.launch_done()).
##
## Brushing a wall only scrapes (sparks and a shake), it never hurts the
## hull. Reduced motion (Settings) skips this scene: the hangar launch plays
## out as it always did.

const Voxel := preload("res://src/art/voxel.gd")
const Style := preload("res://src/ui/ui_style.gd")
const HudKit := preload("res://src/ui/hud_kit.gd")
const Refit := preload("res://src/core/refit.gd")
const ShipLayout := preload("res://src/stations/ship_layout.gd")
const SHADER := preload("res://shaders/bay_exit.gdshader")

const SHIP_TAN := 2.2           # the chase camera's angle onto the voxel hull (low, from behind)
const OPEN := Vector2(1.0, 0.5) # door opening half size (shader units)
const BAY_W := 1.45             # bay half width
const BAY_TOP := 1.0
const BAY_FLOOR := -0.62
const DOOR_D := 0.7             # doorway depth
const SHIELD_Z := 0.35
const START_Z := -15.0
const HOLD_Z := -1.5            # off line here, you hold short of the door
const ROLL_T := 2.2
const CRUISE := 2.3             # units/s along the bay
const OUT_T := 1.6
const CAM_BACK := 2.3
const CAM_UP := 0.56
const FOV := 1.0
const PAINT := 54
## Ship half width and half height in door units, by class: each hangar is
## sized for its class, so the margins in the door feel alike.
const HALF := {"S": Vector2(0.4, 0.12), "M": Vector2(0.48, 0.14), "L": Vector2(0.54, 0.15), "XL": Vector2(0.6, 0.17)}
## Lined up: the ship's centre inside this box on the shield.
const TARGET := Vector2(0.24, 0.17)

var g
var opts := {}
var stage := ""
var st_t := 0.0
var clock := 0.0
var done := false
var freeze := false
var free_later := true

var view: ColorRect
var mat: ShaderMaterial
var shipview: Node2D
var svox
var fx: Node2D
var hud: Control
var comms

var model := ""
var mscale := 1.0
var ship_w := 100.0             # the model's width in voxel units
var paint := Color(0, 0, 0, 1)
var half := Vector2(0.4, 0.12)
var bay_no := 1
var where := ""
var livery := Color("#e0823a")

var sp := Vector3(0, -0.2, START_Z)   # ship centre
var sv := Vector2.ZERO          # lateral velocity
var fwd := 0.0                  # forward speed
var cam := Vector3.ZERO
var auto := false
var idle_t := 0.0
var steer_used := false
var shake := 0.0
var flash := 0.0
var flash_col := Color(0.6, 0.95, 1.0)
var ripple := -1.0
var sparks: Array = []          # [screen pos, vel, life]
var scrape_t := 0.0
var holding := false
var rng := RandomNumberGenerator.new()
var glow_tex: Texture2D
var off0 := Vector2(0.48, -0.26)  # where the lift leaves you, off line

func setup(game, o := {}):
	g = game
	opts = o
	rng.seed = int(o.get("seed", 11))
	model = str(o.get("model", ""))
	if model == "" and g.get("db") != null:
		model = "vx_ship_" + str(g.db.hull(int(g.S.hull_id)).key)
	var cls := str(o.get("cls", "S"))
	half = HALF.get(cls, HALF.S)
	bay_no = int(o.get("bay", 0)) + 1
	where = str(o.get("where", ""))
	if o.has("livery"):
		livery = o.livery
	off0 = Vector2(0.48 * (1.0 if rng.randf() < 0.5 else -1.0), -0.26)
	_build()
	if g.get("S") != null and not g.S.is_empty() and model.begins_with("vx_ship_") and model == "vx_ship_" + str(g.db.hull(int(g.S.hull_id)).key):
		if Refit.paint_color(g.S, int(g.S.hull_id)).a > 0.0:
			Refit.paint_into(svox, PAINT, g.S, int(g.S.hull_id))
			paint = Color(float(PAINT) / 255.0, 0, 0, 1)
	var s = svox.sprite(model)
	if s != null:
		ship_w = maxf(float(s.h) * Voxel.VOXEL * mscale, 1.0)
	flash = 0.8
	flash_col = Color(0.02, 0.03, 0.05)
	_start("roll")
	if str(o.get("dev_stage", "")) != "":
		dev_stage(str(o.dev_stage), float(o.get("dev_t", 0.0)), bool(o.get("dev_hold", false)))
	_process(0.0)

func _build():
	var vs := get_viewport_rect().size
	view = ColorRect.new()
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mat = ShaderMaterial.new()
	mat.shader = SHADER
	view.material = mat
	view.size = vs
	add_child(view)
	shipview = Node2D.new()
	add_child(shipview)
	svox = Voxel.new(null)
	svox.draw_fn = _draw_ship
	svox.show_behind_parent = false
	svox.view_tan = SHIP_TAN
	svox.material.set_shader_parameter("bands", 32.0)
	svox.material.set_shader_parameter("grain", 0.06)
	svox.material.set_shader_parameter("sun_dir", Vector3(-0.2, -0.75, 0.62))
	svox.material.set_shader_parameter("sun_power", 1.1)
	svox.material.set_shader_parameter("amb_col", Color(0.22, 0.26, 0.32))
	svox.material.set_shader_parameter("fill_col", Color(0.45, 0.5, 0.6))
	shipview.add_child(svox)
	fx = Node2D.new()
	fx.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	glow_tex = _radial(64, 1.6)
	var addm := CanvasItemMaterial.new()
	addm.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	fx.material = addm
	fx.draw.connect(_draw_fx)
	add_child(fx)
	hud = Control.new()
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.size = vs
	hud.draw.connect(_draw_hud)
	add_child(hud)
	comms = HudKit.Card.new(g.ui, "report", 340.0)
	comms.mouse_filter = Control.MOUSE_FILTER_IGNORE
	comms.visible = false
	if g.ui.get("theme_res") != null:
		comms.theme = g.ui.theme_res
	hud.add_child(comms)
	var pc := Color(0.35, 0.55, 0.8)
	if g.get("db") != null and g.get("S") != null and not g.S.is_empty():
		var pl = g.db.planets[int(g.S.current)] if int(g.S.current) < g.db.planets.size() else null
		if pl is Dictionary and pl.has("color"):
			pc = Color(str(pl.color))
	mat.set_shader_parameter("planet_col", pc)
	mat.set_shader_parameter("seed", float(rng.randi() % 89) * 0.31 + 1.0)
	mat.set_shader_parameter("livery", livery)

func _start(s: String):
	stage = s
	st_t = 0.0
	match s:
		"roll":
			sp = Vector3(0.0, -0.18, START_Z)
			fwd = 0.0
			g.audio.play("launch", Vector2.ZERO)
			_say("BAY CONTROL", "Bay 0%d, door open, shield up. You have the stick: line up and take her out." % bay_no, 6.0)
		"line":
			pass
		"veil":
			g.audio.play("launch", Vector2.ZERO)
		"out":
			pass

var say_t := 0.0
func _say(cap: String, text: String, t: float):
	comms.set_text(cap, "", text)
	comms.visible = true
	say_t = t

## Lined up with the door: 0 (far off) .. 1 (inside the box).
func lined() -> float:
	var off := Vector2(absf(sp.x) / TARGET.x, absf(sp.y) / TARGET.y)
	return clampf(2.0 - maxf(off.x, off.y), 0.0, 1.0)

func is_lined() -> bool:
	return absf(sp.x) <= TARGET.x and absf(sp.y) <= TARGET.y

## The shield's draught: pushes the hull about, stronger near the door.
func draught() -> Vector2:
	var near := clampf(1.0 - (-sp.z) / 12.0, 0.2, 1.0)
	return Vector2(sin(clock * 0.9 + 0.6) * 0.32 + sin(clock * 2.3 + 1.0) * 0.12, sin(clock * 1.3) * 0.1 + sin(clock * 3.1) * 0.04) * near

func _process(dt: float):
	if g == null:
		return
	clock += dt
	if freeze:
		dt = 0.0
	st_t += dt
	var vs := get_viewport_rect().size
	view.size = vs
	hud.size = vs
	if say_t > 0.0:
		say_t -= dt
		if say_t <= 0.0:
			comms.visible = false
	flash = move_toward(flash, 0.0, dt / 0.7)
	shake = move_toward(shake, 0.0, dt * 2.0)
	scrape_t = maxf(0.0, scrape_t - dt)
	if ripple >= 0.0:
		ripple += dt / 0.9
		if ripple >= 1.0:
			ripple = -1.0
	_step_stage(dt)
	_step_cam(dt)
	_update_view(vs)
	_step_sparks(dt)
	fx.queue_redraw()
	hud.queue_redraw()
	if comms.visible:
		var s: float = g.ui.ui_scale
		comms.scale = Vector2.ONE * s
		comms.reset_size()
		comms.position = Vector2(round(12.0 * s), round(96.0 * s))

func _step_stage(dt: float):
	match stage:
		"roll": _step_roll(dt)
		"line": _step_line(dt)
		"veil": _step_veil(dt)
		"out": _step_out(dt)

func _step_roll(dt: float):
	fwd = lerpf(0.0, CRUISE, smoothstep(0.0, ROLL_T, st_t))
	sp.z += fwd * dt
	# the lift leaves you a touch off line: something to fix
	sp.x = lerpf(sp.x, off0.x, minf(1.0, dt * 0.8))
	sp.y = lerpf(sp.y, off0.y, minf(1.0, dt * 0.8))
	if st_t >= ROLL_T:
		_start("line")

func _step_line(dt: float):
	var dir: Vector2 = g.controls.move_vector() if g.get("controls") != null else Vector2.ZERO
	var want := Vector2.ZERO
	if dir.length() > 0.1:
		auto = false
		idle_t = 0.0
		steer_used = true
		want = Vector2(dir.x, -dir.y).limit_length(1.0) * 0.95
	elif auto:
		want = (-Vector2(sp.x, sp.y) * 2.4 - draught()).limit_length(0.95)
	else:
		idle_t += dt
		# nobody on the stick for a while at the hold mark: bay control's autopilot steps in
		if holding and idle_t > 8.0:
			auto = true
			_say("BAY CONTROL", "Bay 0%d, we'll guide you out." % bay_no, 4.0)
	sv = sv.lerp(want, minf(1.0, dt * 3.0))
	var drift := draught() * (0.25 if auto else 1.0)
	sp.x += (sv.x + drift.x) * dt
	sp.y += (sv.y + drift.y) * dt
	_clamp_bay()
	holding = sp.z >= HOLD_Z - 0.6 and not is_lined()
	var target := 0.0 if holding else CRUISE
	if sp.z < HOLD_Z - 0.6:
		target = CRUISE
	fwd = move_toward(fwd, target, dt * 2.5)
	sp.z = minf(sp.z + fwd * dt, HOLD_Z)
	if sp.z >= HOLD_Z - 0.6 and is_lined():
		_start("veil")
		_say("BAY CONTROL", "Clean line. Safe flight.", 3.0)

func _step_veil(dt: float):
	fwd = minf(fwd + dt * 9.0, 14.0)
	var was := sp.z
	# hold the line through the door
	sp.x = lerpf(sp.x, 0.0, minf(1.0, dt * 2.0))
	sp.y = lerpf(sp.y, 0.0, minf(1.0, dt * 2.0))
	sp.z += fwd * dt
	if was < SHIELD_Z and sp.z >= SHIELD_Z:
		ripple = 0.0
		flash = 1.0
		flash_col = Color(0.55, 0.9, 1.0)
		shake = 0.6
		g.audio.play("hangar_seal", Vector2.ZERO)
	if sp.z > DOOR_D + 6.0:
		_start("out")

func _step_out(dt: float):
	fwd = minf(fwd + dt * 6.0, 22.0)
	sp.z += fwd * dt
	if st_t >= OUT_T and not done:
		done = true
		var host = g.get("exchange")
		if host != null and host.has_method("launch_done"):
			host.launch_done()

## Walls only scrape: the hull stops at them with sparks and a shake.
func _clamp_bay():
	var lim := Vector2(BAY_W - half.x - 0.05, 0.0)
	var lo := BAY_FLOOR + half.y + 0.08
	var hi := BAY_TOP - half.y - 0.06
	if sp.z > -0.2:
		lim.x = OPEN.x - half.x - 0.02
		lo = -OPEN.y + half.y + 0.02
		hi = OPEN.y - half.y - 0.02
	var hit := false
	if absf(sp.x) > lim.x:
		sp.x = signf(sp.x) * lim.x
		sv.x = -sv.x * 0.3
		hit = true
	if sp.y < lo or sp.y > hi:
		sp.y = clampf(sp.y, lo, hi)
		sv.y = -sv.y * 0.3
		hit = true
	if hit:
		shake = maxf(shake, 0.35)
		if scrape_t <= 0.0:
			scrape_t = 0.25
			g.audio.play("tick", Vector2.ZERO)
		var p := project(Vector3(sp.x + signf(sp.x) * half.x, sp.y, sp.z))
		for i in range(3):
			sparks.append([p, Vector2(rng.randf_range(-160, 160), rng.randf_range(-220, -40)), 0.5])

func _step_cam(dt: float):
	var k := minf(1.0, dt * 4.0) if dt > 0.0 else 1.0
	var want := Vector3(sp.x * 0.7, sp.y * 0.5 + CAM_UP, sp.z - CAM_BACK)
	if stage == "out":
		want.z = sp.z - CAM_BACK - minf(st_t * 2.5, 3.0)    # the ship pulls away
	cam.x = lerpf(cam.x, want.x, k)
	cam.y = lerpf(cam.y, want.y, k)
	cam.z = want.z
	# the camera follows through the doorway too: keep it inside the opening there
	if cam.z > -0.3 and cam.z < DOOR_D + 0.3:
		cam.x = clampf(cam.x, -OPEN.x + 0.05, OPEN.x - 0.05)
		cam.y = clampf(cam.y, -OPEN.y + 0.05, OPEN.y - 0.05)
	elif cam.z <= -0.3:
		cam.x = clampf(cam.x, -BAY_W + 0.05, BAY_W - 0.05)
		cam.y = clampf(cam.y, BAY_FLOOR + 0.05, BAY_TOP - 0.05)

func pitch() -> float:
	return 0.16

## The camera's heading: 0 looks out of the bay (+z), PI in from space (docking).
func yaw() -> float:
	return 0.0

## The side the engines sit on (z sign from the ship's centre).
func eng_back() -> float:
	return -1.0

## Landing pad on the deck (x, z, radius); radius < 0: none.
func pad_xzr() -> Vector3:
	return Vector3(0.0, 0.0, -1.0)

func bank() -> float:
	return -sv.x * 0.05 + sin(clock * 31.0) * shake * 0.012

## World point to screen, with the shader's camera.
func project(p: Vector3) -> Vector2:
	var vs := get_viewport_rect().size
	var r := _unyaw(p - cam)
	var cp := cos(pitch())
	var spn := sin(pitch())
	# undo the pitch (the shader turns view rays by +pitch about x)
	var y := r.y * cp + r.z * spn
	var z := -r.y * spn + r.z * cp
	var cb := cos(bank())
	var sb := sin(bank())
	var x := r.x * cb + y * sb
	y = -r.x * sb + y * cb
	z = maxf(z, 0.05)
	var f := vs.y * 0.5 / tan(FOV * 0.5)
	return vs * 0.5 + Vector2(x / z, -y / z) * f

## World offset into the camera's heading (the shader turns rays by +yaw about y).
func _unyaw(r: Vector3) -> Vector3:
	var y := yaw()
	if y == 0.0:
		return r
	var cy := cos(y)
	var sy := sin(y)
	return Vector3(r.x * cy - r.z * sy, r.y, r.x * sy + r.z * cy)

## Pixels per world unit at the depth of p.
func scale_at(p: Vector3) -> float:
	var vs := get_viewport_rect().size
	var r := _unyaw(p - cam)
	var z := maxf(-r.y * sin(pitch()) + r.z * cos(pitch()), 0.05)
	return vs.y * 0.5 / tan(FOV * 0.5) / z

func thrust() -> float:
	match stage:
		"roll": return 0.5
		"line": return 0.45 if holding else 0.6
		"veil", "out": return 1.0
	return 0.5

func _update_view(vs: Vector2):
	mat.set_shader_parameter("view_size", vs * get_viewport().get_final_transform().get_scale().x)
	mat.set_shader_parameter("cam", cam)
	mat.set_shader_parameter("pitch", pitch())
	mat.set_shader_parameter("bank", bank())
	mat.set_shader_parameter("yaw", yaw())
	mat.set_shader_parameter("eng_back", eng_back())
	mat.set_shader_parameter("pad", pad_xzr())
	mat.set_shader_parameter("fov", FOV)
	mat.set_shader_parameter("time", clock)
	mat.set_shader_parameter("bay_hi", Vector3(BAY_W, BAY_TOP, 0.0))
	mat.set_shader_parameter("bay_floor", BAY_FLOOR)
	mat.set_shader_parameter("open_half", OPEN)
	mat.set_shader_parameter("door_d", DOOR_D)
	mat.set_shader_parameter("shield_z", SHIELD_Z)
	mat.set_shader_parameter("ripple", ripple)
	mat.set_shader_parameter("ship_p", sp)
	mat.set_shader_parameter("thrust", thrust())
	mat.set_shader_parameter("target_half", TARGET)
	mat.set_shader_parameter("lined", lined())
	mat.set_shader_parameter("show_target", 1.0 if stage in ["roll", "line"] else 0.0)
	mat.set_shader_parameter("rush", clampf(st_t / OUT_T, 0.0, 1.0) * 0.6 if stage == "out" else 0.0)
	# the ship: projected from its place in the bay, sized to its width there
	var jitter := Vector2(sin(clock * 37.0), cos(clock * 29.0)) * shake * 4.0
	shipview.position = project(sp) + jitter
	shipview.rotation = bank() * 0.6 + sv.x * 0.08
	var sc := scale_at(sp) * half.x * 2.0 / ship_w
	shipview.scale = Vector2(sc, sc * cos(atan(SHIP_TAN)))
	svox.queue_redraw()

func _draw_ship(v):
	var a := -PI * 0.5
	v.put(model, Vector2.ZERO, a, mscale, Voxel.engines(paint, Voxel.ENGINES_RUN))
	var th := thrust()
	for e in v.anchor(model, "engine", Vector2.ZERO, a, mscale):
		v.add_light(e - Vector2.from_angle(a) * 10.0, 8.0, 70.0, Color(0.35, 0.65, 1.0), th * 1.4)

func _step_sparks(dt: float):
	for s in sparks:
		s[0] += s[1] * dt
		s[1].y += 500.0 * dt
		s[2] -= dt
	sparks = sparks.filter(func(s): return s[2] > 0.0)

func _draw_fx():
	# engine glow behind the hull
	var e := project(sp + Vector3(0, 0, 0.45 * eng_back()))
	var r := scale_at(sp) * half.x * (0.7 + 0.7 * thrust())
	fx.draw_texture_rect(glow_tex, Rect2(e - Vector2(r, r * 0.7), Vector2(r * 2.0, r * 1.4)), false, Color(0.35, 0.6, 1.0, 0.35 * thrust()))
	for s in sparks:
		var a := clampf(float(s[2]) / 0.5, 0.0, 1.0)
		fx.draw_line(s[0], s[0] - (s[1] as Vector2) * 0.03, Color(1.0, 0.75, 0.3, a), 2.0)

static func _radial(n: int, power: float) -> Texture2D:
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in range(n):
		for x in range(n):
			var d := Vector2(x + 0.5 - n * 0.5, y + 0.5 - n * 0.5).length() / (n * 0.5)
			img.set_pixel(x, y, Color(1, 1, 1, pow(clampf(1.0 - d, 0.0, 1.0), power)))
	return ImageTexture.create_from_image(img)

func _font() -> Font:
	return g.ui.ui_bold if g.ui.get("ui_bold") != null else ThemeDB.fallback_font

func _txt(p: Vector2, s: String, size: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0):
	hud.draw_string(_font(), p, s, align, w, g.ui.fs(size) if size <= 32 else size, col)

func _box(r: Rect2, col: Color):
	HudKit.neon_box(col, true, 0.72).draw(hud.get_canvas_item(), r)

func _draw_hud():
	var vs := hud.size
	var s: float = g.ui.ui_scale
	if flash > 0.0:
		hud.draw_rect(Rect2(Vector2.ZERO, vs), Color(flash_col, smoothstep(0.0, 1.0, flash) * 0.85))
	if stage == "out":
		var k := clampf((st_t - OUT_T + 0.5) / 0.5, 0.0, 1.0)
		hud.draw_rect(Rect2(Vector2.ZERO, vs), Color(0.012, 0.018, 0.035, k))
	var title := "LAUNCH"
	match stage:
		"veil": title = "THROUGH THE SHIELD"
		"out": title = "CLEAR OF THE STATION"
	var tl := Vector2(22, 22) * s
	var nm := ("BAY 0%d" % bay_no) + (("  ·  " + where.to_upper()) if where != "" else "")
	_box(Rect2(tl - Vector2(10, 6) * s, Vector2(maxf(250.0, 12.0 + nm.length() * 8.5) * s, 56 * s)), Style.NEON)
	_txt(tl + Vector2(0, 20 * s), title, 16, Style.NEON)
	_txt(tl + Vector2(0, 42 * s), nm, 8, Style.TEXT)
	if stage == "roll" or stage == "line":
		var w := 300.0 * s
		var tr := Vector2(vs.x - 22 * s, 22 * s)
		var r := Rect2(Vector2(tr.x - w, tr.y), Vector2(w, 86 * s))
		var ok := is_lined()
		_box(r, Style.GOOD if ok else Style.GOLD)
		var dist := maxf(0.0, -sp.z) * 12.0
		_txt(r.position + Vector2(12, 22) * s, "BAY EXIT  ·  DOOR %d m" % int(dist), 8, Color.WHITE)
		var lr := "CENTRED" if absf(sp.x) <= TARGET.x else ("%.1f m %s" % [absf(sp.x) * 12.0, "LEFT" if sp.x < 0.0 else "RIGHT"])
		var ud := "LEVEL" if absf(sp.y) <= TARGET.y else ("%.1f m %s" % [absf(sp.y) * 12.0, "LOW" if sp.y < 0.0 else "HIGH"])
		_txt(r.position + Vector2(12, 44) * s, lr + "  ·  " + ud, 8, Style.GOOD if ok else Style.GOLD)
		var mode_txt: String = "AUTO-ALIGN ENGAGED" if auto else g.controls.prompt("use") + " auto-align  ·  " + g.controls.prompt("move") + " line up"
		_txt(r.position + Vector2(12, 66) * s, mode_txt, 8, Style.DIM)
		# the nose marker on the shield: where you'd cross it now
		var c := project(Vector3(sp.x, sp.y, SHIELD_Z))
		var mc := Color(Style.GOOD if ok else Style.GOLD, 0.9)
		var m := 9.0 * s
		hud.draw_line(c - Vector2(m, 0), c - Vector2(m * 0.35, 0), mc, 2.0 * s)
		hud.draw_line(c + Vector2(m, 0), c + Vector2(m * 0.35, 0), mc, 2.0 * s)
		hud.draw_line(c - Vector2(0, m), c - Vector2(0, m * 0.35), mc, 2.0 * s)
		hud.draw_line(c + Vector2(0, m), c + Vector2(0, m * 0.35), mc, 2.0 * s)
		if stage == "line" and holding and not comms.visible:
			_txt(Vector2(0, vs.y - 90 * s), "HOLDING SHORT OF THE DOOR: LINE UP IN THE BOX", 8, Style.GOLD, HORIZONTAL_ALIGNMENT_CENTER, vs.x)
		elif stage == "line" and not steer_used and not auto and not comms.visible:
			_txt(Vector2(0, vs.y - 90 * s), "LINE UP WITH THE DOOR  ·  " + g.controls.prompt("move"), 8, Color(Style.CYAN, 0.85), HORIZONTAL_ALIGNMENT_CENTER, vs.x)

func _unhandled_input(event):
	if g == null or g.get("controls") == null:
		return
	if not (g.controls.hit(event, "use") or g.controls.hit(event, "interact")):
		return
	if stage == "line" or stage == "roll":
		auto = not auto
		idle_t = 0.0
		g.audio.play("tick", Vector2.ZERO)
		get_viewport().set_input_as_handled()

## Dev: jump to a stage at time t (render checks); hold freezes it there.
func dev_stage(s: String, t := 0.0, hold := false):
	_start(s)
	match s:
		"line":
			sp = Vector3(0.3, -0.05, lerpf(START_Z + 3.0, HOLD_Z, clampf(t / 5.0, 0.0, 1.0)))
			fwd = CRUISE
		"veil":
			sp = Vector3(0.0, 0.0, lerpf(HOLD_Z, DOOR_D + 2.0, clampf(t / 0.8, 0.0, 1.0)))
			fwd = 8.0
			if sp.z >= SHIELD_Z:
				ripple = clampf((sp.z - SHIELD_Z) / 4.0, 0.0, 0.9)
		"out":
			sp = Vector3(0.0, 0.0, DOOR_D + 6.0 + t * 10.0)
			fwd = 18.0
		_:
			sp.z = START_Z + t * CRUISE * 0.5
	st_t = t
	freeze = hold
	flash = 0.0
	comms.visible = s == "roll"
	cam = Vector3(sp.x * 0.7, sp.y * 0.5 + CAM_UP, sp.z - CAM_BACK)
	_step_cam(0.0)
