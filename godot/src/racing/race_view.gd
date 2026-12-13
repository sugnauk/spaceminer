extends Control
## Drone racing mode scene: a chase view behind your racing drone that fakes
## 3D in 2D, in the style of classic sprite-scaling racers. The course,
## rocks, hoops and rival drones live in race_sim.gd as 3D points; each frame
## they are projected through a chase camera and drawn far to near, scaled
## by distance. Rocks and drones are the game's own voxel models drawn with
## the voxel shader, so they keep the pixel-voxel look.
##
## Mounted by the scene layer behind the uplink sequence (race_entry.gd) and
## freed on exit; every texture and material it loads is owned by this node
## and released with it.

const RaceSim = preload("res://src/racing/race_sim.gd")
const RaceEntry = preload("res://src/racing/race_entry.gd")
const VOXEL := 1.5
const DRONE_SCALE := 0.6       # racing drones drawn at 60% of their voxel size
const VIEW_TAN := 0.84         # voxel shader camera angle (40 deg from straight down, like the belt)
const FAR := 2600.0
const FAR_BIG := 6000.0
const NEAR := 10.0

var g
var sim
var mat: ShaderMaterial
var tex := {}                  # sprite name -> {tex, w, h, depth, radius}
var slots: Array = []          # pooled canvas items, drawn in child order
var hud: Control
var sky: Control
var stars: Array = []          # unit direction vectors
var dust: Array = []           # camera-local streak points
var cam_pos := Vector3.ZERO
var cam_basis := Basis()
var focal := 500.0
var centre := Vector2.ZERO
var roll := 0.0
var shake := 0.0
var msgs: Array = []           # [text, colour, time left]
var settled := false
var prize := 0.0
var abandon_t := 0.0
var touch_stick := Vector2.ZERO
var touch_id := -1
var touch_origin := Vector2.ZERO
var touch_boost := false
var flash := 0.0
var flash_col := Color.WHITE
var smoke := false
var bot := false               # dev: --race-bot flies the drone for screenshots
var fps_probe := -1            # dev: --fps measures the race frame time
var fps_t0 := 0
var sky_planet := true         # the 2D backdrop draws the planet (the 3D view has a real one)

func setup(game, _opts := {}):
	g = game
	smoke = g.smoke
	var args := OS.get_cmdline_user_args()
	bot = "--race-bot" in args
	if "--fps" in args:
		fps_probe = 0
	build()
	if "--race-crash" in args:
		sim.drone.hull = 1.0
	for i in range(args.size() - 1):
		if args[i] == "--race-ff":
			# dev: fast-forward the race with the autopilot (screenshots)
			var left := float(args[i + 1])
			while left > 0.0 and sim.state in ["countdown", "race"]:
				var ap: Array = sim.autopilot() if not "--race-crash" in args else [0.0, 0.0, false]
				sim.step(1.0 / 60.0, ap[0], ap[1], ap[2], false)
				left -= 1.0 / 60.0

## Build the scene once the game is known (setup runs right after mounting).
func build():
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	sim = RaceSim.new(7)
	var sh: Shader = load("res://shaders/voxel.gdshader")
	mat = ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("palette", load("res://assets/voxel/palette.png"))
	var tints := Image.create(64, 1, false, Image.FORMAT_RGBA8)
	tints.fill(Color(0.9, 0.6, 0.2))
	for i in range(mini(64, int(g.db.res_count))):
		tints.set_pixel(i, 0, Color(g.db.res(i).color))
	mat.set_shader_parameter("tints", ImageTexture.create_from_image(tints))
	mat.set_shader_parameter("view_tan", VIEW_TAN)
	mat.set_shader_parameter("light_count", 0)
	mat.set_shader_parameter("rock_tint", Color(1.0, 0.95, 0.9))
	for k in range(10):
		load_sprite("vx_rock_%02d" % k)
	for n in ["vx_race_drone", "vx_race_rust", "vx_race_vharr", "vx_race_concord"]:
		load_sprite(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	for i in range(260):
		stars.append([Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized(),
			rng.randf_range(0.3, 1.0), rng.randi_range(0, 9)])
	for i in range(70):
		dust.append(Vector3(rng.randf_range(-160, 160), rng.randf_range(-110, 110), rng.randf_range(20, 700)))
	sky = SkyPass.new(self)
	sky.set_anchors_preset(Control.PRESET_FULL_RECT)
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sky)
	for i in range(320):
		var s := Slot.new(self)
		s.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(s)
		slots.append(s)
	hud = Hud.new(self)
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hud)

func load_sprite(name: String):
	var f := FileAccess.open("res://assets/voxel/" + name + ".json", FileAccess.READ)
	if f == null:
		return
	var man: Dictionary = JSON.parse_string(f.get_as_text())
	tex[name] = {"tex": load("res://assets/voxel/" + name + ".png"), "w": float(man.w), "h": float(man.h),
		"depth": float(man.get("depth", 32)), "radius": float(man.get("radius", 0.0))}

func _exit_tree():
	# drop every reference so the textures and the material are freed with us
	for s in slots:
		s.item = {}
	tex.clear()
	mat = null
	sim = null

# ------------------------------------------------------------------- input

func _input(event):
	if event is InputEventScreenTouch:
		if event.pressed:
			if event.position.x < size.x * 0.5 and touch_id < 0:
				touch_id = event.index
				touch_origin = event.position
			elif event.position.x >= size.x * 0.5:
				touch_boost = true
				if sim.state in ["finished", "crashed"]:
					finish_exit()
		else:
			if event.index == touch_id:
				touch_id = -1
				touch_stick = Vector2.ZERO
			else:
				touch_boost = false
	elif event is InputEventScreenDrag and event.index == touch_id:
		touch_stick = ((event.position - touch_origin) / 60.0).limit_length(1.0)
	elif (event is InputEventKey or event is InputEventJoypadButton) and event.pressed and not event.is_echo():
		var c = g.controls
		if sim.state in ["finished", "crashed"]:
			if c.hit(event, "race_again") and sim.state == "finished" and RaceSim.entry_lock(g.S) == "":
				race_again()
			elif event.is_action_pressed("ui_accept") or c.hit(event, "menu") or event.is_action_pressed("ui_cancel"):
				finish_exit()
			get_viewport().set_input_as_handled()
		elif c.hit(event, "menu") or (event is InputEventJoypadButton and event.is_action_pressed("ui_cancel")):
			if abandon_t > 0.0:
				finish_exit()
			else:
				abandon_t = 2.5
				say(("%s AGAIN TO RECALL THE DRONE (FEE IS LOST)" % g.controls.label("menu")).to_upper(), Color("#ffc457"), 2.5)
			get_viewport().set_input_as_handled()

func finish_exit():
	RaceEntry.leave(g, sim.state == "crashed")

func race_again():
	if RaceSim.pay_fee(g.S):
		sim.reset()
		settled = false
		prize = 0.0
		msgs.clear()

# -------------------------------------------------------------------- loop

func _process(dt: float):
	if sim == null:
		return
	dt = minf(dt, 0.05)
	# mounted under a plain node, so follow the viewport size ourselves
	var vs := get_viewport_rect().size
	if size != vs:
		position = Vector2.ZERO
		size = vs
	abandon_t = maxf(0.0, abandon_t - dt)
	var mv: Vector2 = g.controls.move_vector()
	var stick := Vector2(mv.x, -mv.y)
	if touch_stick.length() > 0.05:
		stick = Vector2(touch_stick.x, -touch_stick.y)
	var boost := Input.is_action_pressed("boost") or touch_boost
	var brake := Input.is_action_pressed("mine")
	if bot:
		var ap: Array = sim.autopilot()
		stick = Vector2(ap[0], ap[1])
		boost = ap[2]
	sim.step(dt, stick.x, stick.y, boost, brake)
	for e in sim.events:
		on_event(e)
	if not settled and sim.state in ["finished", "crashed"]:
		settled = true
		prize = sim.settle(g.S)
		if prize > 0.0:
			g.earn(prize)
		# race XP for the corp level (goals.gd), on a finish only
		if sim.state == "finished" and g.get("goals") != null and g.goals.has_method("on_race"):
			g.goals.on_race(sim.place)
		if "--race-auto-exit" in OS.get_cmdline_user_args():
			get_tree().create_timer(1.5).timeout.connect(finish_exit)
	update_camera(dt)
	shake = maxf(0.0, shake - dt * 3.0)
	flash = maxf(0.0, flash - dt * 2.5)
	for m in msgs:
		m[2] = float(m[2]) - dt
	msgs = msgs.filter(func(m): return float(m[2]) > 0.0)
	# dust streams past the camera
	var sp: float = sim.drone.speed
	for i in range(dust.size()):
		var p: Vector3 = dust[i]
		p.z -= sp * dt
		if p.z < 15.0:
			p = Vector3(randf_range(-160, 160), randf_range(-110, 110), randf_range(500, 700))
		dust[i] = p
	build_frame()
	sky.queue_redraw()
	hud.queue_redraw()
	if fps_probe >= 0:
		# dev: --fps prints the race's average frame time (and on the web, to the console)
		fps_probe += 1
		if fps_probe == 60:
			fps_t0 = Time.get_ticks_usec()
		elif fps_probe == 360:
			print("race fps probe: %.2f ms per frame (%s view)" % [(Time.get_ticks_usec() - fps_t0) / 300000.0, "3d" if not sky_planet else "classic"])

func on_event(e: Dictionary):
	match str(e.kind):
		"go":
			say("GO!", Color("#8fe07a"), 1.0)
			sfx("launch")
		"hoop":
			say("+ BOOST", Color("#56d8ff"), 0.6)
			sfx("collect")
		"miss":
			say("MISSED HOOP  +1.0 s", Color("#ff6b4a"), 1.2)
		"hit":
			say("IMPACT  -%d%% HULL" % int(e.damage), Color("#ff6b4a"), 1.2)
			shake = 1.0
			flash = 0.6
			flash_col = Color(1.0, 0.5, 0.3)
			sfx("crunch")
		"scrape":
			shake = maxf(shake, 0.3)
		"lap":
			say("LAP %d / %d   %s" % [int(e.lap) + 1, RaceSim.LAPS, fmt_t(float(e.time))], Color.WHITE, 1.6)
		"finish":
			say("FINISH", Color("#ffc457"), 1.5)
			sfx("achievement")
		"crash":
			shake = 2.0
			flash = 1.0
			flash_col = Color(1.0, 0.85, 0.6)
			sfx("explode")

func sfx(name: String):
	if g.audio and not smoke:
		g.audio.play(name, g.S.player)

func say(text: String, col: Color, secs: float):
	msgs.append([text, col, secs])
	if msgs.size() > 3:
		msgs.pop_front()

# ------------------------------------------------------------------ camera

func update_camera(dt: float):
	var d: Dictionary = sim.drone
	var s := float(d.s)
	var u := float(d.u)
	var v := float(d.v)
	var back := 62.0 + float(d.speed) * 0.02
	var c: Vector3 = sim.at(s - back, u * 0.8, v * 0.8) + sim.frame(s - back).y * 15.0
	var look: Vector3 = sim.at(s + 170.0, u * 0.35, v * 0.35)
	var f := (look - c).normalized()
	var up0: Vector3 = sim.frame(s).y
	var r := f.cross(up0).normalized()
	var up := r.cross(f)
	roll = lerpf(roll, -float(d.steer) * 0.16 + float(sim.curv[sim.idx(s)]) * 30.0, minf(1.0, dt * 4.0))
	if sim.state == "crashed":
		roll += dt * 1.5
	var rb := Basis(f, roll)
	cam_basis = Basis(rb * r, rb * up, f)
	cam_pos = c
	if shake > 0.0:
		cam_pos += Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shake * 3.0
	focal = size.y * 0.95 * (1.0 - minf(0.15, float(d.speed) / 3600.0))
	centre = size * Vector2(0.5, 0.45)

## Camera-space position (x right, y up, z forward).
func to_cam(p: Vector3) -> Vector3:
	var d := p - cam_pos
	return Vector3(d.dot(cam_basis.x), d.dot(cam_basis.y), d.dot(cam_basis.z))

func proj(c: Vector3) -> Vector2:
	return centre + Vector2(c.x, -c.y) * focal / c.z

# ------------------------------------------------------------------- frame

## Gather everything in view, sort far to near and hand it to the slots.
func build_frame():
	var items: Array = []
	var ds := float(sim.drone.s)
	for r in sim.rocks:
		var c := to_cam(r.p)
		var far := FAR_BIG if float(r.r) > 120.0 else FAR
		if c.z < NEAR or c.z > far:
			continue
		var sr := float(r.r) * focal / c.z
		var sp := proj(c)
		if sp.x < -sr * 2.0 or sp.x > size.x + sr * 2.0 or sp.y < -sr * 2.0 or sp.y > size.y + sr * 2.0:
			continue
		items.append({"z": c.z, "kind": "rock", "r": r, "c": c})
	for i in range(sim.hoops.size()):
		var h: Dictionary = sim.hoops[i]
		for lap_off in [0.0, sim.length]:
			var hs: float = float(h.s) + lap_off
			var ahead: float = hs - fposmod(ds, sim.length)
			if ahead < -40.0 or ahead > FAR:
				continue
			var c := to_cam(sim.at(hs, float(h.u), float(h.v)))
			if c.z < NEAR * 2.0:
				continue
			items.append({"z": c.z, "kind": "hoop", "h": h, "s": hs})
	# the start / finish gate
	for lap_off in [0.0, sim.length]:
		var ahead: float = lap_off - fposmod(ds, sim.length)
		if ahead > -40.0 and ahead < FAR:
			var c := to_cam(sim.at(lap_off, 0.0, 0.0))
			if c.z > NEAR * 2.0:
				items.append({"z": c.z, "kind": "gate", "s": lap_off})
	for rv in sim.rivals:
		var c := to_cam(sim.at(float(rv.s), float(rv.u), float(rv.v)))
		if c.z > 30.0 and c.z < FAR:
			items.append({"z": c.z, "kind": "drone", "who": rv, "c": c})
	if sim.state != "crashed":
		var dc := to_cam(sim.at(float(sim.drone.s), float(sim.drone.u), float(sim.drone.v)))
		items.append({"z": dc.z, "kind": "drone", "who": sim.drone, "c": dc, "you": true})
	items.sort_custom(func(a, b): return float(a.z) > float(b.z))
	var n := mini(items.size(), slots.size())
	var start := slots.size() - n
	for i in range(slots.size()):
		var s: Slot = slots[i]
		var it: Dictionary = items[i - start] if i >= start else {}
		s.item = it
		s.queue_redraw()
		# rocks and drone bodies use the voxel shader; hoops and gates draw plain
		var kind := str(s.item.get("kind", ""))
		var vox := kind == "rock" or kind == "drone"
		if vox and s.material != mat:
			s.material = mat
		elif not vox and s.material != null:
			s.material = null

# ---------------------------------------------------------------- drawing

func draw_voxel(ci: CanvasItem, name: String, pos: Vector2, angle: float, scale: float, tint := 0):
	var sp: Dictionary = tex.get(name, {})
	if sp.is_empty():
		return
	var t: Texture2D = sp.tex
	var zmax := minf(float(sp.depth), 255.0)
	var m := ceilf(zmax * VIEW_TAN) + 1.0
	var ts := Vector2(float(sp.w), float(sp.h))
	var sz := (ts + Vector2(m, m) * 2.0) * VOXEL * scale
	if sz.x < 2.0:
		return
	var squash := 1.0 / sqrt(1.0 + VIEW_TAN * VIEW_TAN)
	var xf := Transform2D(0.0, Vector2(1.0, squash), 0.0, pos) * Transform2D(angle, Vector2.ZERO)
	ci.draw_set_transform_matrix(xf)
	ci.draw_texture_rect_region(t, Rect2(-sz / 2.0, sz), Rect2(-m, -m, ts.x + 2.0 * m, ts.y + 2.0 * m),
		Color(float(tint) / 255.0, 1.0, zmax / 255.0, 1.0))
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)

func draw_item(ci: CanvasItem, it: Dictionary):
	match str(it.kind):
		"rock":
			var r: Dictionary = it.r
			var c: Vector3 = it.c
			var name := "vx_rock_%02d" % int(r.k)
			var sp: Dictionary = tex.get(name, {})
			if sp.is_empty():
				return
			var world_r := float(sp.radius) * VOXEL
			var sc := float(r.r) / world_r * focal / c.z
			draw_voxel(ci, name, proj(c), float(r.a0) + float(r.spin) * sim.t, sc, int(r.k) % 6)
		"drone":
			var who: Dictionary = it.who
			var c: Vector3 = it.c
			var you: bool = it.get("you", false)
			var name := "vx_race_drone" if you else str(who.sprite)
			# heading relative to the camera: the drone's course direction in view
			var fw: Vector3 = sim.frame(float(who.s)).z
			var yaw := atan2(fw.dot(cam_basis.x), fw.dot(cam_basis.z))
			yaw += float(who.get("steer", 0.0)) * 0.3
			var sc := DRONE_SCALE * focal / c.z
			it.ang = -PI / 2.0 + yaw
			it.sc = sc
			draw_voxel(ci, name, proj(c), it.ang, sc)
		"hoop":
			draw_hoop(ci, it)
		"gate":
			draw_gate(ci, it)

func draw_glow(ci: CanvasItem, it: Dictionary):
	# engine flames behind a drone (plain pass, drawn after its body)
	var who: Dictionary = it.who
	var c: Vector3 = it.c
	var you: bool = it.get("you", false)
	var col: Color = Color(0.45, 0.75, 1.0) if you else who.glow
	var boosting: bool = who.get("boosting", false)
	if not it.has("sc") or c.z < NEAR:
		return
	var sc: float = it.sc
	var ang: float = it.ang
	var squash := 1.0 / sqrt(1.0 + VIEW_TAN * VIEW_TAN)
	var base := proj(c)
	var back := Vector2.from_angle(ang + PI)
	for sd in [-1.0, 1.0]:
		# the thruster bells sit on the rear face of each engine pod
		var local := Vector2(-21.0, 8.4 * sd) * VOXEL / 1.5
		var off := local.rotated(ang) * sc
		var pp := base + Vector2(off.x, off.y * squash) + Vector2(0, -3.0 * sc * squash)
		var rr := (2.0 + (1.2 if boosting else 0.0) + randf() * 0.5) * sc
		ci.draw_circle(pp, rr * 1.8, Color(col, 0.22))
		ci.draw_circle(pp, rr, Color(col.lightened(0.5), 0.9))
		if boosting:
			var tail := back * Vector2(1.0, squash) * sc * (14.0 + randf() * 6.0)
			ci.draw_line(pp, pp + tail, Color(col, 0.45), maxf(1.0, rr * 1.1))

func draw_hoop(ci: CanvasItem, it: Dictionary):
	var h: Dictionary = it.h
	var hs := float(it.s)
	var fr: Basis = sim.frame(hs)
	var c3: Vector3 = sim.at(hs, float(h.u), float(h.v))
	var next: bool = sim.state == "race" and not h.get("passed", false) and not h.get("missed", false) and is_next_hoop(h)
	var col := Color("#f39a2b")
	if h.get("passed", false):
		col = Color("#8fe07a")
	elif h.get("missed", false):
		col = Color("#ff6b4a")
	elif next:
		col = Color("#56d8ff")
	var pts := PackedVector2Array()
	var zsum := 0.0
	for i in range(25):
		var a := float(i) / 24.0 * TAU
		var p := c3 + (fr.x * cos(a) + fr.y * sin(a)) * float(h.r)
		var pc := to_cam(p)
		if pc.z < NEAR * 0.5:
			return
		zsum += pc.z
		pts.append(proj(pc))
	var w := maxf(1.0, 3.0 * focal / (zsum / 25.0))
	var pulse := 0.75 + 0.25 * sin(sim.t * 8.0) if next else 1.0
	ci.draw_polyline(pts, Color(col, 0.25), w * 3.0)
	ci.draw_polyline(pts, Color(col.lightened(0.3), pulse), w)
	# beacon lamps at the four quarters
	for i in [0, 6, 12, 18]:
		ci.draw_circle(pts[i], w * 1.1, Color(1, 1, 1, pulse))

func is_next_hoop(h: Dictionary) -> bool:
	var s := fposmod(float(sim.drone.s), sim.length)
	var best := 1e9
	var hit = null
	for q in sim.hoops:
		if q.get("passed", false) or q.get("missed", false):
			continue
		var ahead := fposmod(float(q.s) - s, sim.length)
		if ahead < best:
			best = ahead
			hit = q
	return hit == h

func draw_gate(ci: CanvasItem, it: Dictionary):
	var gs := float(it.s)
	var fr: Basis = sim.frame(gs)
	var c3: Vector3 = sim.at(gs, 0.0, 0.0)
	var R := RaceSim.CORRIDOR + 6.0
	var prev = null
	for i in range(41):
		var a := float(i) / 40.0 * TAU
		var pc := to_cam(c3 + (fr.x * cos(a) + fr.y * sin(a)) * R)
		if pc.z < NEAR * 0.5:
			prev = null
			continue
		var pp := proj(pc)
		if prev != null:
			var w := maxf(1.5, 7.0 * focal / pc.z)
			ci.draw_line(prev, pp, Color.WHITE if i % 2 else Color(0.08, 0.08, 0.1), w)
		prev = pp
	# countdown lights across the top of the gate
	var top := to_cam(c3 + fr.y * (R + 14.0))
	if top.z > NEAR:
		var tp := proj(top)
		var lr := maxf(2.0, 7.0 * focal / top.z)
		var lit := int(sim.t) if sim.state == "countdown" else 4
		for i in range(4):
			var on: bool = i < lit if i < 3 else sim.state != "countdown"
			var lc := Color("#8fe07a") if i == 3 else Color("#ff4a3d")
			ci.draw_circle(tp + Vector2((i - 1.5) * lr * 2.6, 0), lr, lc if on else Color(0.15, 0.12, 0.12))

func fmt_t(x: float) -> String:
	return "%d:%05.2f" % [int(x) / 60, fmod(x, 60.0)]

# ------------------------------------------------------------ draw passes

## One pooled canvas item: draws a single object (voxel or plain).
class Slot extends Control:
	var view
	var item := {}
	func _init(v):
		view = v
		set_anchors_preset(Control.PRESET_FULL_RECT)
	func _draw():
		if item.is_empty():
			return
		view.draw_item(self, item)

## Space backdrop: gradient, stars and a distant planet, rotated with the camera.
class SkyPass extends Control:
	var view
	func _init(v):
		view = v
	func _draw():
		var sz := size
		draw_rect(Rect2(Vector2.ZERO, sz), Color(0.02, 0.03, 0.07))
		# soft band of the galaxy behind the course
		var cb: Basis = view.cam_basis
		for st in view.stars:
			var d: Vector3 = st[0]
			var z: float = d.dot(cb.z)
			if z < 0.1:
				continue
			var p: Vector2 = view.centre + Vector2(d.dot(cb.x), -d.dot(cb.y)) * view.focal / z
			if p.x < 0 or p.y < 0 or p.x > sz.x or p.y > sz.y:
				continue
			var b: float = st[1]
			var col := Color(0.75, 0.85, 1.0, b) if int(st[2]) < 7 else Color(1.0, 0.8, 0.6, b)
			draw_rect(Rect2(p.floor(), Vector2.ONE * (2.0 if b > 0.85 else 1.0)), col)
		# the planet the circuit orbits, low on the horizon
		var pd := Vector3(0.55, -0.12, 1.0).normalized()
		var pz := pd.dot(cb.z)
		if pz > 0.05 and view.sky_planet:
			var pp: Vector2 = view.centre + Vector2(pd.dot(cb.x), -pd.dot(cb.y)) * view.focal / pz
			var pr: float = view.focal * 0.3
			var lit := Vector2(-1, -0.6).normalized()     # toward the sun
			draw_circle(pp, pr * 1.06, Color(0.4, 0.6, 1.0, 0.07))
			draw_circle(pp, pr, Color(0.06, 0.08, 0.13))
			# lit crescent: the sunward limb closed by an elliptical terminator
			for band in [[0.55, Color(0.17, 0.24, 0.34)], [0.2, Color(0.27, 0.36, 0.47)]]:
				var poly := PackedVector2Array()
				var base := lit.angle()
				for i in range(25):
					var a := base - PI / 2.0 + PI * float(i) / 24.0
					poly.append(pp + Vector2.from_angle(a) * pr)
				for i in range(1, 24):
					var a := base + PI / 2.0 - PI * float(i) / 24.0
					var e := Vector2.from_angle(a - base)
					poly.append(pp + Vector2(e.x * pr * float(band[0]), e.y * pr).rotated(base))
				draw_colored_polygon(poly, band[1])
			var ring := PackedVector2Array()
			for i in range(49):
				var a := float(i) / 48.0 * TAU
				ring.append(pp + Vector2(cos(a), sin(a) * 0.22).rotated(-0.25) * pr * 1.9)
			draw_polyline(ring, Color(0.8, 0.7, 0.55, 0.3), maxf(2.0, pr * 0.06))
		# dust streaks for a sense of speed
		var sp: float = view.sim.drone.speed
		for p in view.dust:
			var q: Vector3 = p
			var a2: Vector2 = Vector2(q.x, -q.y) * view.focal / q.z + view.centre
			var b2: Vector2 = Vector2(q.x, -q.y) * view.focal / (q.z + sp * 0.05 + 4.0) + view.centre
			draw_line(a2, b2, Color(0.7, 0.8, 1.0, clampf(0.5 - q.z / 1400.0, 0.0, 0.5)), 1.0)

## HUD, engine glows and messages, drawn over the scene.
class Hud extends Control:
	var view
	func _init(v):
		view = v
	func _draw():
		var g = view.g
		var sim = view.sim
		if sim == null:
			return
		# engine glows over the drones (cheap, and keeps the voxel pass pure)
		for s in view.slots:
			if str(s.item.get("kind", "")) == "drone":
				view.draw_glow(self, s.item)
		var sz := size
		var f: Font = g.ui.ui_bold
		var fs: int = g.ui.fs(8)
		var big: int = g.ui.fs(24)
		var white := Color(0.93, 0.95, 0.98)
		var dim := Color(0.55, 0.62, 0.7)
		var gold := Color("#ffc457")
		var cyan := Color("#56d8ff")
		var bad := Color("#ff6b4a")
		var d: Dictionary = sim.drone
		if view.flash > 0.0:
			draw_rect(Rect2(Vector2.ZERO, sz), Color(view.flash_col, view.flash * 0.5))
		# top left: lap and times
		var lap := mini(int(d.lap) + 1, sim.LAPS)
		draw_string(f, Vector2(16, 26), "LAP %d / %d" % [lap, sim.LAPS], HORIZONTAL_ALIGNMENT_LEFT, -1, g.ui.fs(16), white)
		draw_string(f, Vector2(16, 44), "TIME " + view.fmt_t(sim.race_t + float(d.penalty)), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, white)
		if float(d.penalty) > 0.0:
			draw_string(f, Vector2(16, 58), "PENALTY +%.1f s" % float(d.penalty), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, bad)
		if float(d.best_lap) > 0.0:
			draw_string(f, Vector2(16, 72), "BEST LAP " + view.fmt_t(float(d.best_lap)), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, dim)
		# top right: place
		var place: int = sim.live_place() if sim.state != "finished" else sim.place
		var ords := ["1ST", "2ND", "3RD", "4TH"]
		draw_string(f, Vector2(sz.x - 16 - 120, 30), ords[place - 1], HORIZONTAL_ALIGNMENT_RIGHT, 120, g.ui.fs(24), gold if place == 1 else white)
		draw_string(f, Vector2(sz.x - 16 - 120, 46), "OF 4 DRONES", HORIZONTAL_ALIGNMENT_RIGHT, 120, fs, dim)
		# minimap of the course (top-down)
		var mm := Rect2(sz.x - 16 - 120, 60, 120, 90)
		draw_rect(mm, Color(0.03, 0.05, 0.09, 0.6))
		var pts := PackedVector2Array()
		var step := maxi(1, sim.pts.size() / 80)
		for i in range(0, sim.pts.size(), step):
			pts.append(mini_pt(mm, sim.pts[i]))
		pts.append(pts[0])
		draw_polyline(pts, Color(0.5, 0.6, 0.75, 0.6), 1.5)
		for r in sim.rivals:
			draw_circle(mini_pt(mm, sim.centre(float(r.s))), 2.5, r.glow)
		draw_circle(mini_pt(mm, sim.centre(float(d.s))), 3.5, Color("#f39a2b"))
		# bottom: speed, boost, hull
		var by := sz.y - 22.0
		bar(Vector2(16, by - 30), 150, float(d.speed) / sim.BOOST, Color(0.85, 0.9, 1.0), "SPEED %d" % int(float(d.speed)), f, fs)
		bar(Vector2(16, by - 12), 150, float(d.boost), cyan, "BOOST", f, fs)
		bar(Vector2(16, by + 6), 150, float(d.hull) / float(sim.RULES.hull), Color("#8fe07a") if float(d.hull) > 40.0 else bad, "DRONE HULL", f, fs)
		var c = g.controls
		var keys := "A/D STEER  W/S CLIMB  SHIFT BOOST  SPACE AIRBRAKE  ESC RECALL"
		if c.shown_device() == "pad" or c.customised("boost", "kb") or c.customised("mine", "kb") or c.customised("menu", "kb"):
			keys = ("%s STEER AND CLIMB  %s BOOST  %s AIRBRAKE  %s RECALL" % [c.label("move"), c.label("boost"), c.label("mine"), c.label("menu")]).to_upper()
		if g.touch:
			keys = "LEFT THUMB STEER  •  HOLD RIGHT SIDE TO BOOST"
		draw_string(f, Vector2(0, sz.y - 8), keys, HORIZONTAL_ALIGNMENT_CENTER, sz.x, fs, Color(dim, 0.7))
		# countdown
		if sim.state == "countdown":
			var n := int(ceil(sim.COUNTDOWN - sim.t))
			draw_string(f, Vector2(0, sz.y * 0.3), str(n), HORIZONTAL_ALIGNMENT_CENTER, sz.x, g.ui.fs(32), white)
			draw_string(f, Vector2(0, sz.y * 0.3 + 26), sim.COURSE_NAME.to_upper() + "  •  %d LAPS  •  FLY THROUGH THE HOOPS" % sim.LAPS, HORIZONTAL_ALIGNMENT_CENTER, sz.x, fs, dim)
		# messages
		var my := sz.y * 0.22
		for m in view.msgs:
			var a := clampf(float(m[2]) * 3.0, 0.0, 1.0)
			draw_string(f, Vector2(0, my), str(m[0]), HORIZONTAL_ALIGNMENT_CENTER, sz.x, g.ui.fs(16), Color(m[1], a))
			my += 22.0
		if sim.state == "finished" or sim.state == "crashed":
			results(sz, f, fs, big)

	func mini_pt(mm: Rect2, p: Vector3) -> Vector2:
		return mm.get_center() + Vector2(p.x, p.z) * (mm.size.y * 0.9 / 2600.0)

	func bar(p: Vector2, w: float, k: float, col: Color, label: String, f: Font, fs: int):
		draw_rect(Rect2(p, Vector2(w, 8)), Color(0.05, 0.07, 0.1, 0.8))
		draw_rect(Rect2(p, Vector2(w * clampf(k, 0.0, 1.0), 8)), col)
		draw_string(f, p + Vector2(w + 8, 8), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.8, 0.85, 0.9))

	func results(sz: Vector2, f: Font, fs: int, big: int):
		var g = view.g
		var sim = view.sim
		var box := Rect2(sz.x * 0.5 - 200, sz.y * 0.5 - 110, 400, 220)
		draw_rect(box, Color(0.03, 0.05, 0.09, 0.9))
		draw_rect(box, Color(0.95, 0.6, 0.17, 0.8), false, 2.0)
		var x := box.position.x + 18
		var y := box.position.y + 34
		var c: Dictionary = sim.career(g.S)
		if sim.state == "crashed":
			draw_string(f, Vector2(x, y), "DRONE DESTROYED", HORIZONTAL_ALIGNMENT_LEFT, -1, big, Color("#ff6b4a"))
			y += 24
			draw_string(f, Vector2(x, y), "The feed cut out. Nobody was aboard: it was a remote drone.", HORIZONTAL_ALIGNMENT_LEFT, 364, fs, Color(0.85, 0.88, 0.92))
			y += 16
			draw_string(f, Vector2(x, y), "Lost: one racing drone (%s CR to replace) and the %s CR entry fee." % [g.fmt(float(sim.money(g.S).drone)), g.fmt(float(sim.money(g.S, float(c.get("stake", 1.0))).fee))], HORIZONTAL_ALIGNMENT_LEFT, 364, fs, Color(0.85, 0.88, 0.92))
			y += 16
			draw_string(f, Vector2(x, y), "Racing drones left: %d" % int(c.drones), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.55, 0.62, 0.7))
		else:
			var ords := ["1ST", "2ND", "3RD", "4TH"]
			draw_string(f, Vector2(x, y), "FINISHED " + ords[sim.place - 1], HORIZONTAL_ALIGNMENT_LEFT, -1, big, Color("#ffc457"))
			y += 22
			for i in range(sim.results.size()):
				var r: Dictionary = sim.results[i]
				var col := Color("#f39a2b") if r.you else Color(0.85, 0.88, 0.92)
				draw_string(f, Vector2(x, y), "%d.  %s" % [i + 1, r.name], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
				draw_string(f, Vector2(x + 250, y), view.fmt_t(float(r.time)), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
				y += 14
			y += 6
			draw_string(f, Vector2(x, y), "Prize  +%s CR   (entry fee %s CR)" % [g.fmt(view.prize), g.fmt(float(sim.money(g.S, float(c.get("stake", 1.0))).fee))], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("#ffc457"))
			y += 14
			draw_string(f, Vector2(x, y), "Hoops %d hit, %d missed  •  %d impacts" % [int(sim.drone.hoops_hit), int(sim.drone.hoops_missed), int(sim.drone.hits)], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.55, 0.62, 0.7))
		var again: bool = sim.state == "finished" and sim.entry_lock(g.S) == ""
		var pad: bool = g.controls.shown_device() == "pad"
		var hint := ("%s  RACE AGAIN (%s CR)    •    " % [g.controls.label("race_again").to_upper(), g.fmt(float(sim.money(g.S).fee))] if again else "") + ("A" if pad else "ENTER") + "  RETURN TO THE BELT"
		if g.touch:
			hint = "TAP THE RIGHT SIDE TO RETURN"
		draw_string(f, Vector2(box.position.x, box.end.y - 12), hint, HORIZONTAL_ALIGNMENT_CENTER, box.size.x, fs, Color(0.56, 0.86, 1.0))
