extends Node2D
## Planet landings (v0.29): the descent and ascent, hosted by g.scenes as the
## "landing" mode (src/planets/landing.gd starts it).
##
## Every frame is drawn in the game's HD voxel style: no sprites, no
## upscaled pixels. The perspective stages are a ray-cast planet below a real
## camera (shaders/descent_view.gdshader: lit terrain, sea glint, cloud deck
## and haze, stars, Terra in Selka's sky) with your ship as its voxel model
## lit by the same shader as in flight; the final approach is the site from
## the on-foot 65-degree camera: lit ground (shaders/site_ground.gdshader),
## landing pads, voxel buildings and your ship coming down onto its pad.
##
## Phases (opts.phase):
##   "descent"  entry with plasma and a steerable corridor (Terra) or a
##              retro-burn (airless Selka); the cloud break or a dust flash;
##              then (v0.181) landing.touchdown(flown): the final approach
##              is flown over the real site in the surface scene (pad_fly.gd).
##              The drawn stand-in site below is left for dev renders and
##              the "parked" stand-in only.
##   "ascent"   the climb through the clouds as the sky darkens to stars,
##              then landing.ascent_done(). opts.lifted: the lift-off was
##              already flown in the surface scene; else "lift" from the
##              stand-in pad first.
##   "parked"   stand-in for the surface scene while it is not in the build:
##              your ship on its pad; launch takes off (landing.take_off()).
## Reduced motion (Settings) skips the perspective stages: straight onto the pad.

const Voxel := preload("res://src/art/voxel.gd")
const Style := preload("res://src/ui/ui_style.gd")
const HudKit := preload("res://src/ui/hud_kit.gd")
const Refit := preload("res://src/core/refit.gd")
const Gear := preload("res://src/art/landing_gear.gd")
const SKY_SHADER := preload("res://shaders/descent_view.gdshader")
const CityAir := preload("res://src/planets/city_air.gd")
const GROUND_SHADER := preload("res://shaders/site_ground.gdshader")

const VIEW_DEG := 65.0              # the on-foot camera (exchange, hangar, surface)
const SHIP_TAN := 0.55              # perspective stages: the camera above and behind the ship
const LET_GO := 0.8             # s off the stick before the autopilot has her again
const ENTRY_T := 8.5
const BURN_T := 4.2
const CLOUD_T := 2.6
const DUST_T := 0.9
const SETTLE_T := 1.5
const OUT_T := 0.6
const LIFT_T := 3.2
const CLIMB_T := 6.0
const APPROACH_Z := 150.0           # wu above the ground when the approach starts
const HOVER_Z := 34.0               # wu: the ship holds here until it is over its pad
const PAINT := 54

var g
var opts := {}
var phase := "descent"
var stage := ""
var st_t := 0.0                     # time in the current stage
var clock := 0.0
var airless := false
var site := {}
var pad := 1
var seen := false
var reduced := false
var done := false
var freeze := false                 # dev: the stage holds still for a render

# nodes
var sky: ColorRect
var sky_mat: ShaderMaterial
var world: Node2D
var ground: ColorRect
var ground_mat: ShaderMaterial
var shade: Node2D
var vox
var dust_node: Node2D
var labels: Node2D
var shipview: Node2D
var svox
var fx: Node2D
var hud: Control
var comms
var flash := 0.0                    # white/grey cover fading in or out (cloud break, dust)
var flash_col := Color.WHITE

# the site (world units, +x east, +y south)
var pads: Array = []                # [{p, r, style}]
var props: Array = []               # [model, pos, angle, scale]
var rocks_at: Array = []            # [variant, pos, angle, scale]
var lamps: Array = []               # [pos, height, col]
var apron := Rect2()

# the ship
var model := ""
var mscale := 1.0
var ship_len := 150.0
var paint := Color(0, 0, 0, 1)
var sp := Vector2.ZERO              # approach: ground position
var sz := 0.0                       # approach: height (wu)
var sv := Vector2.ZERO
var heading := -PI * 0.5
var auto := true                    # nobody on the stick: the ship flies itself
var idle_t := 0.0
var cam := Vector2.ZERO
var zoom := 1.6
var puffs: Array = []               # dust: [pos, vel, life, max, size]
var puff_tex: Texture2D
var glow_tex: Texture2D

# perspective stages
var steer := 0.0                    # A/D across the corridor, -1..1
var steer_v := 0.0
var corridor_x := 0.0
var heat := 0.0
var alt_km := 120.0
var spd := 7.8
var travel := Vector2.ZERO
var shake := 0.0

func setup(game, o := {}):
	g = game
	opts = o
	phase = str(o.get("phase", "descent"))
	airless = bool(o.get("airless", false))
	pad = int(o.get("pad", 1))
	seen = bool(o.get("seen", false))
	site = g.landing.site(str(o.get("site", ""))) if g.get("landing") != null else {}
	reduced = bool(g.settings.get("motion", false))
	model = g.landing.pad_model()
	mscale = g.landing.pad_scale()
	if bool(o.get("shuttle", false)):
		model = "vx_unit_shuttle"
		mscale = 2.2
	var c: Color = Refit.paint_color(g.S, int(g.S.hull_id))
	_build()
	if c.a > 0.0 and model.begins_with("vx_ship_"):
		Refit.paint_into(vox, PAINT, g.S, int(g.S.hull_id))
		Refit.paint_into(svox, PAINT, g.S, int(g.S.hull_id))
		paint = Color(float(PAINT) / 255.0, 0, 0, 1)
	var s = vox.sprite(model)
	if s != null:
		ship_len = Voxel.dims(s).x * Voxel.VOXEL * mscale
	_layout()
	_hd_planet()
	_city_below()
	match phase:
		"ascent":
			# v0.181 lifted off in the surface scene (pad_fly.gd): straight to the climb
			_start("climb" if bool(o.get("lifted", false)) else "lift")
		"parked":
			_start("parked")
		_:
			if reduced:
				# reduced motion: straight down onto the pad in the surface scene
				done = true
				g.landing.touchdown.call_deferred(str(site.get("key", "")), pad, false)
			else:
				_start("burn" if airless else "entry")
	if str(o.get("dev_stage", "")) != "":
		dev_stage(str(o.dev_stage), maxf(float(o.get("dev_t", 0.0)), 0.0), float(o.get("dev_t", -1.0)) >= 0.0)
	_process(0.0)

## A capital from the air: its true outline on the ground ahead, straight
## below as you drop into the clouds; behind you as you climb away.
var city_km := Vector2.ZERO
var city_x := 0.0
var city_y := 0.0                   # km ahead of where this flight began

func _city_below():
	if str(site.get("kind", "")) != "city":
		return
	var img := CityAir.paint(site)
	img.generate_mipmaps()
	sky_mat.set_shader_parameter("city_tex", ImageTexture.create_from_image(img))
	city_km = CityAir.size_km(site)
	sky_mat.set_shader_parameter("city_sea", 1.0 if CityAir.at_sea(site) else 0.0)
	if phase == "ascent":
		city_y = 1.6
		return
	# how far the flight down goes (the same sums as the steps below)
	var t := 0.0
	while t < (BURN_T if airless else ENTRY_T):
		var k := t / (BURN_T if airless else ENTRY_T)
		city_y += (lerpf(1.7, 0.08, k) * 3.0 if airless else lerpf(7.8, 0.6, k * k) * 1.4) * 0.05
		t += 0.05
	city_y += 3.0

## Hand the orbital HD planet (the baked atlases the planet view shows) to
## the descent sky, so the far ground and cloud deck are the same world you
## saw from orbit. Only for a planet with an atmosphere that is baked now.
var hd_done := false

func _hd_planet():
	var pv = g.get("planet_view")
	if hd_done or airless or pv == null or pv.get("hd") == null:
		return
	var tx: Array = pv.hd.textures
	if tx.size() < 3:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = int(site.get("seed", 7))
	# the site somewhere in the temperate band, east and north along the surface
	var lat := rng.randf_range(-0.45, 0.45)
	var lon := rng.randf() * TAU
	var up := Vector3(cos(lat) * cos(lon), sin(lat), cos(lat) * sin(lon))
	var east := Vector3(0, 1, 0).cross(up).normalized()
	var north := up.cross(east)
	sky_mat.set_shader_parameter("hd_surf", tx[0])
	sky_mat.set_shader_parameter("hd_misc", tx[2])
	sky_mat.set_shader_parameter("hd_F", float(pv.hd.face))
	sky_mat.set_shader_parameter("hd_G", float(pv.hd.GUTTER))
	sky_mat.set_shader_parameter("hd_basis", Basis(east, north, up))
	sky_mat.set_shader_parameter("hd_on", 1.0)
	hd_done = true

# ------------------------------------------------------------------ nodes

func _build():
	var vs := get_viewport_rect().size
	sky = ColorRect.new()
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = SKY_SHADER
	sky.material = sky_mat
	sky.size = vs
	add_child(sky)
	world = Node2D.new()
	add_child(world)
	ground = ColorRect.new()
	ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ground_mat = ShaderMaterial.new()
	ground_mat.shader = GROUND_SHADER
	ground.material = ground_mat
	world.add_child(ground)
	labels = Node2D.new()
	labels.draw.connect(_draw_labels)
	world.add_child(labels)
	shade = Node2D.new()
	shade.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	shade.draw.connect(_draw_shade)
	world.add_child(shade)
	vox = _voxel(_draw_site)
	world.add_child(vox)
	dust_node = Node2D.new()
	dust_node.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	dust_node.draw.connect(_draw_dust)
	world.add_child(dust_node)
	shipview = Node2D.new()
	add_child(shipview)
	svox = _voxel(_draw_ship_persp)
	svox.view_tan = SHIP_TAN
	shipview.add_child(svox)
	fx = Node2D.new()
	fx.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	fx.material = add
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
	puff_tex = _radial(64, 2.2)
	glow_tex = _radial(64, 1.4)

func _voxel(fn: Callable):
	var v = Voxel.new(null)
	v.draw_fn = fn
	v.show_behind_parent = false        # drawn in tree order, over the ground
	# HD light: fine bands, little grain (the station interiors' settings)
	v.material.set_shader_parameter("bands", 32.0)
	v.material.set_shader_parameter("grain", 0.06)
	if airless:
		v.material.set_shader_parameter("sun_dir", Vector3(-0.42, -0.5, 0.76))
		v.material.set_shader_parameter("sun_power", 1.55)
		v.material.set_shader_parameter("amb_col", Color(0.05, 0.06, 0.09))
		v.material.set_shader_parameter("fill_col", Color(0.22, 0.24, 0.3))
		v.material.set_shader_parameter("rock_tint", Color(0.93, 0.95, 1.0))
	else:
		v.material.set_shader_parameter("sun_dir", Vector3(-0.35, -0.5, 0.79))
		v.material.set_shader_parameter("amb_col", Color(0.2, 0.26, 0.36))
		v.material.set_shader_parameter("fill_col", Color(0.5, 0.55, 0.62))
		v.material.set_shader_parameter("rock_tint", Color(1.0, 0.95, 0.88))
	# boulders: plain rock in the veins, no glowing mineral colours
	v.tints_img.fill(Color(0.42, 0.4, 0.38) if airless else Color(0.5, 0.45, 0.38))
	v.tints_tex.update(v.tints_img)
	return v

static func _radial(n: int, power: float) -> Texture2D:
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in range(n):
		for x in range(n):
			var d := Vector2(x + 0.5 - n * 0.5, y + 0.5 - n * 0.5).length() / (n * 0.5)
			var a := pow(clampf(1.0 - d, 0.0, 1.0), power)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	return ImageTexture.create_from_image(img)

# ----------------------------------------------------------------- layout

## The site as seen on the approach: pads, apron and buildings by kind,
## seeded by the site. (The surface scene builds the walkable site; this is
## the view from the air on the way down.)
func _layout():
	var rng := RandomNumberGenerator.new()
	rng.seed = int(site.get("seed", 7))
	var kind := str(site.get("kind", "lz"))
	var city := kind == "city"          # a capital city reads as a big landing zone from the air
	if city:
		kind = "lz"
	var n := clampi(int(site.get("pads", 1)), 1, 8)
	var pr := clampf(ship_len * 0.66, 70.0, 150.0)
	var style := 1 if kind in ["lz", "outpost"] else 2
	var gap := pr * 2.7
	for i in range(n):
		var r := pr * (1.35 if kind == "lz" and i == n - 1 and n > 1 else 1.0)
		var x := (float(i) - float(n - 1) * 0.5) * gap
		if kind == "lz" and i == n - 1 and n > 1:
			x += pr * 0.4
		pads.append({"p": Vector2(x, 0.0), "r": r, "style": style})
	var span := float(n - 1) * gap * 0.5 + pr * 1.8
	if style == 1:
		apron = Rect2(-span, -pr * 1.5, span * 2.0, pr * 3.0)
	var north := -pr * 1.5 - 70.0
	match kind:
		"lz":
			props.append(["vx_struct_terminal", Vector2(-span - 90.0, north + 10.0), 0.0, 1.5])
			var shops := ["vx_struct_depot", "vx_dec_hab", "vx_dec_greenhouse", "vx_struct_tradeport", "vx_dec_hab", "vx_struct_lab"]
			var x0 := -span + 60.0
			var k := 0
			while x0 < span + 40.0 and k < shops.size():
				var m: String = shops[k]
				var sc := 1.25 if m.begins_with("vx_struct") else 1.6
				props.append([m, Vector2(x0, north - 30.0 - rng.randf() * 30.0), 0.0, sc])
				x0 += 150.0 if m.begins_with("vx_struct") else 95.0
				k += 1
			props.append(["vx_dec_tanks", Vector2(span + 90.0, -40.0), 0.0, 1.7])
			props.append(["vx_dec_tanks", Vector2(span + 90.0, 50.0), 0.0, 1.7])
			props.append(["vx_dec_antenna", Vector2(-span - 120.0, 120.0), 0.0, 1.7])
			props.append(["vx_dec_crates", Vector2(span - 40.0, pr * 1.5 + 40.0), 0.0, 1.6])
			props.append(["vx_dec_billboard", Vector2(-span + 30.0, pr * 1.5 + 50.0), 0.0, 1.5])
			if city:
				# the market quarter and the showroom: a second row of towers behind
				var towers := ["vx_struct_tradeport", "vx_struct_lab", "vx_struct_depot", "vx_struct_tradeport", "vx_struct_lab"]
				for j in range(towers.size()):
					props.append([towers[j], Vector2(-span + 40.0 + float(j) * span * 0.48, north - 190.0 - rng.randf() * 40.0), 0.0, 1.5])
		"outpost":
			props.append(["vx_dec_hab", Vector2(-span - 50.0, north), 0.0, 1.8])
			props.append(["vx_dec_hab", Vector2(-span + 70.0, north - 30.0), 0.0, 1.8])
			props.append(["vx_struct_power", Vector2(span + 70.0, north - 20.0), 0.0, 1.2])
			props.append(["vx_dec_tanks", Vector2(span + 110.0, 70.0), 0.0, 1.7])
			props.append(["vx_dec_antenna", Vector2(-span - 110.0, 80.0), 0.0, 1.8])
			props.append(["vx_dec_radiator", Vector2(10.0, north - 40.0), 0.0, 1.7])
			props.append(["vx_dec_crates", Vector2(span - 20.0, pr * 1.6 + 30.0), 0.0, 1.6])
		"camp":
			props.append(["vx_rust_outpost", Vector2(pr * 2.6, -pr * 1.8), 0.0, 1.4])
			props.append(["vx_dec_crates", Vector2(-pr * 1.9, -pr * 1.2), 0.4, 1.7])
			props.append(["vx_dec_crates", Vector2(pr * 1.4, pr * 1.6), -0.3, 1.6])
			props.append(["vx_dec_antenna", Vector2(-pr * 2.4, pr * 0.8), 0.0, 1.6])
		"crash":
			props.append(["vx_wreck_large", Vector2(pr * 2.5, -pr * 1.5), 0.6, 1.5])
			props.append(["vx_wreck_chunk_0", Vector2(pr * 1.2, -pr * 2.4), 1.2, 1.6])
			props.append(["vx_wreck_chunk_1", Vector2(pr * 3.6, -pr * 0.2), 2.0, 1.6])
			props.append(["vx_wreck_chunk_2", Vector2(-pr * 1.6, -pr * 1.9), 0.3, 1.5])
		"ore":
			props.append(["vx_dec_crates", Vector2(-pr * 2.0, -pr * 1.4), 0.2, 1.7])
			props.append(["vx_dec_antenna", Vector2(pr * 2.2, -pr * 1.6), 0.0, 1.6])
	# boulders (and Terra's trees) round the site, never on a pad or the apron
	var tries := 0
	var want := 26 if airless else 34
	while rocks_at.size() < want and tries < 400:
		tries += 1
		var p := Vector2(rng.randf_range(-1100.0, 1100.0), rng.randf_range(-800.0, 800.0))
		if apron.grow(70.0).has_point(p) or _near_pad(p, 100.0) or _near_prop(p, 70.0) or _near_rock(p, 40.0):
			continue
		if not airless and rng.randf() < 0.65:
			# trees grow in loose groves
			var grove := Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0)) * 30.0
			rocks_at.append(["vx_tree_%d" % (rng.randi() % 2), p + grove, 0.0, rng.randf_range(1.5, 2.3)])
		else:
			rocks_at.append(["vx_boulder_%d" % (rng.randi() % 3), p, rng.randf() * TAU, rng.randf_range(0.8, 1.9)])
	# lamps on buildings and the tower
	for pr_ in props:
		lamps.append([pr_[1] + Vector2(0, 10), 40.0, Color(1.0, 0.75, 0.45)])
	var ext := 2600.0
	ground.position = Vector2(-ext, -ext)
	ground.size = Vector2(ext, ext) * 2.0
	ground_mat.set_shader_parameter("origin", Vector2(-ext, -ext))
	ground_mat.set_shader_parameter("biome", 1 if airless else 0)
	ground_mat.set_shader_parameter("seed", float(int(site.get("seed", 7)) % 97) * 0.37)
	ground_mat.set_shader_parameter("haze", 0.0 if airless else 0.28)
	var arr := PackedVector4Array()
	for p in pads:
		arr.append(Vector4(p.p.x, p.p.y, p.r, p.style))
	while arr.size() < 8:
		arr.append(Vector4.ZERO)
	ground_mat.set_shader_parameter("pads", arr)
	ground_mat.set_shader_parameter("pad_count", pads.size())
	ground_mat.set_shader_parameter("pad_hi", clampi(pad - 1, 0, pads.size() - 1))
	ground_mat.set_shader_parameter("apron", Vector4(apron.position.x, apron.position.y, apron.end.x, apron.end.y) if apron.size.x > 0.0 else Vector4.ZERO)

func _near_pad(p: Vector2, m: float) -> bool:
	for q in pads:
		if p.distance_to(q.p) < float(q.r) + m:
			return true
	return false

func _near_rock(p: Vector2, m: float) -> bool:
	for q in rocks_at:
		if p.distance_to(q[1]) < m:
			return true
	return false

func _near_prop(p: Vector2, m: float) -> bool:
	for q in props:
		if p.distance_to(q[1]) < m + 60.0 * float(q[3]):
			return true
	return false

func pad_pos() -> Vector2:
	return pads[clampi(pad - 1, 0, pads.size() - 1)].p

func pad_r() -> float:
	return float(pads[clampi(pad - 1, 0, pads.size() - 1)].r)

# ----------------------------------------------------------------- stages

func _start(s: String):
	stage = s
	st_t = 0.0
	match s:
		"approach":
			var rng := RandomNumberGenerator.new()
			rng.seed = int(site.get("seed", 7)) + 3
			sp = pad_pos() + Vector2(rng.randf_range(-160.0, 160.0), 330.0)
			sz = APPROACH_Z
			sv = Vector2(0, -40.0)
			auto = true
			cam = (sp + pad_pos()) * 0.5
			zoom = 1.25
			_tower_call()
		"parked", "lift":
			sp = pad_pos()
			sz = 0.0
			sv = Vector2.ZERO
			cam = sp + Vector2(0, -60.0)
			zoom = 1.7
			if s == "lift":
				g.audio.play("launch", Vector2.ZERO)
				_say("TOWER", "Clear to lift. Safe flight.", 4.0)
		"climb":
			alt_km = 1.2
			flash = 1.0
			flash_col = Color(0.92, 0.95, 1.0) if not airless else Color(0.5, 0.5, 0.5)
		"entry", "burn":
			alt_km = 140.0 if s == "entry" else 46.0
			spd = 7.8 if s == "entry" else 1.7

func _tower_call():
	var kind := str(site.get("kind", ""))
	var call := str(g.db.hull(int(g.S.hull_id)).name)
	if model == "vx_unit_shuttle":
		call = "Shuttle"
	var nm := str(site.get("name", "Tower")).split(" ")[0]
	if kind in ["lz", "outpost", "city"]:
		var f: float = g.landing.fee(site)
		var fee_txt := ("  Landing fee ₢%s." % g.fmt(f)) if f > 0.0 else ""
		_say(nm.to_upper() + " TOWER", "%s, %s Tower: pad %d, clear to land.%s" % [call, nm, pad, fee_txt], 7.0)
	else:
		_say("NO TOWER", "No tower here. Set down on the marked ground.", 6.0)

var say_t := 0.0
func _say(cap: String, text: String, t: float):
	comms.set_text(cap, "", text)
	comms.visible = true
	say_t = t

func _process(dt: float):
	if g == null:
		return
	clock += dt
	if not hd_done and int(clock * 4.0) != int((clock - dt) * 4.0):
		_hd_planet()          # the planet may still be baking on arrival
	if freeze:
		dt = 0.0
	st_t += dt
	var vs := get_viewport_rect().size
	sky.size = vs
	hud.size = vs
	if say_t > 0.0:
		say_t -= dt
		if say_t <= 0.0:
			comms.visible = false
	flash = move_toward(flash, 0.0, dt / 0.9)
	shake = move_toward(shake, 0.0, dt * 2.0)
	match stage:
		"entry": _step_entry(dt)
		"burn": _step_burn(dt)
		"clouds": _step_clouds(dt)
		"dust": _step_dust(dt)
		"approach": _step_approach(dt)
		"settle": _step_settle(dt)
		"out": _step_out(dt)
		"parked": _step_parked(dt)
		"lift": _step_lift(dt)
		"climb": _step_climb(dt)
	var persp: bool = stage in ["entry", "burn", "clouds", "dust", "climb"]
	sky.visible = persp
	shipview.visible = persp
	world.visible = not persp
	if persp:
		_update_persp(vs)
	else:
		_update_world(vs, dt)
	_step_puffs(dt)
	fx.queue_redraw()
	hud.queue_redraw()
	if comms.visible:
		var s: float = g.ui.ui_scale
		comms.scale = Vector2.ONE * s
		comms.reset_size()
		comms.position = Vector2(round(12.0 * s), round(96.0 * s))

# ------------------------------------------------- perspective stages

func _step_entry(dt: float):
	var k := clampf(st_t / ENTRY_T, 0.0, 1.0)
	alt_km = 140.0 * pow(9.0 / 140.0, k)
	spd = lerpf(7.8, 0.6, k * k)
	var dir: Vector2 = g.controls.move_vector()
	idle_t = 0.0 if dir.length() > 0.1 else idle_t + dt
	auto = idle_t > LET_GO or (auto and dir.length() <= 0.1)
	if auto:
		dir.x = clampf((corridor_x - steer) * 6.0, -1.0, 1.0)      # down the smooth line
	steer_v = lerpf(steer_v, dir.x * 1.2, minf(1.0, dt * 3.0))
	steer = clampf(steer + steer_v * dt, -1.0, 1.0)
	corridor_x = sin(clock * 0.55) * 0.45 + sin(clock * 1.35 + 1.0) * 0.2
	var off := absf(steer - corridor_x)
	var bell := pow(sin(k * PI), 0.8)
	heat = clampf(bell * 0.72 + off * 0.45 * bell, 0.0, 1.0)
	shake = maxf(shake, off * 0.6 * bell + bell * 0.08)
	travel += Vector2(steer_v * 2.0, spd * 1.4) * dt
	if st_t >= ENTRY_T:
		_start("clouds")

func _step_burn(dt: float):
	var k := clampf(st_t / BURN_T, 0.0, 1.0)
	alt_km = 46.0 * pow(2.6 / 46.0, k)
	spd = lerpf(1.7, 0.08, k)
	var dir: Vector2 = g.controls.move_vector()
	steer_v = lerpf(steer_v, dir.x * 0.8, minf(1.0, dt * 3.0))
	steer = clampf(steer + steer_v * dt, -1.0, 1.0)
	heat = 0.0
	shake = maxf(shake, 0.12)
	travel += Vector2(steer_v * 0.6, spd * 3.0) * dt
	if st_t >= BURN_T:
		_start("dust")

func _step_clouds(dt: float):
	var k := clampf(st_t / CLOUD_T, 0.0, 1.0)
	alt_km = 9.0 * pow(1.2 / 9.0, k)
	spd = lerpf(0.6, 0.15, k)
	heat = maxf(0.0, heat - dt * 0.8)
	travel += Vector2(0, spd * 2.0) * dt
	if st_t >= CLOUD_T:
		flash = 1.0
		flash_col = Color(0.93, 0.96, 1.0)
		_below()

func _step_dust(dt: float):
	var k := clampf(st_t / DUST_T, 0.0, 1.0)
	alt_km = lerpf(2.6, 0.9, k)
	if st_t >= DUST_T:
		flash = 1.0
		flash_col = Color(0.55, 0.54, 0.52)
		_below()

## v0.181 below the clouds (or through the dust): the final approach is
## flown in the surface scene itself, over the real site (pad_fly.gd).
func _below():
	if done:
		return
	if freeze:
		_start("approach")      # dev renders of the old stand-in approach
		return
	done = true
	g.landing.touchdown(str(site.get("key", "")), pad, true)

func _step_climb(dt: float):
	var k := clampf(st_t / CLIMB_T, 0.0, 1.0)
	var top := 60.0 if airless else 150.0
	alt_km = 1.2 * pow(top / 1.2, k * k * 0.6 + k * 0.4)
	spd = lerpf(0.2, 3.5 if airless else 7.6, k)
	travel += Vector2(0, spd * 1.2) * dt
	if st_t >= CLIMB_T and not done:
		done = true
		g.landing.ascent_done()

func _cloud_fog() -> float:
	if airless:
		return 0.0
	match stage:
		"clouds":
			var k := clampf(st_t / CLOUD_T, 0.0, 1.0)
			return smoothstep(0.0, 0.45, k) * (1.0 - smoothstep(0.75, 1.0, k) * 0.3)
		"climb":
			var k2 := clampf(st_t / CLIMB_T, 0.0, 1.0)
			return clampf(1.0 - absf(k2 - 0.2) / 0.16, 0.0, 1.0)
	return 0.0

func _update_persp(vs: Vector2):
	var m := sky_mat
	m.set_shader_parameter("view_size", vs * (get_viewport().get_final_transform().get_scale().x))
	m.set_shader_parameter("alt", alt_km)
	m.set_shader_parameter("time", clock)
	m.set_shader_parameter("biome", 1 if airless else 0)
	m.set_shader_parameter("atmo", 0.0 if airless else 1.0)
	m.set_shader_parameter("travel", travel + Vector2(float(int(site.get("seed", 7)) % 50) * 40.0, 0.0))
	m.set_shader_parameter("seed", float(int(site.get("seed", 7)) % 89) * 0.31 + 1.0)
	if city_km.x > 0.0:
		if alt_km > 40.0:
			city_x = travel.x       # too far to tell: wherever you steer, it lies ahead
		m.set_shader_parameter("city_at", Vector4(clampf(city_x - travel.x, -3.0, 3.0), city_y - travel.y, city_km.x, city_km.y))
	var pitch := 0.5
	match stage:
		"entry":
			pitch = lerpf(1.0, 0.42, clampf(st_t / ENTRY_T, 0.0, 1.0))
		"burn":
			pitch = lerpf(0.95, 0.4, clampf(st_t / BURN_T, 0.0, 1.0))
		"clouds", "dust":
			pitch = 0.38
		"climb":
			pitch = lerpf(0.35, 1.1, smoothstep(0.0, 1.0, st_t / CLIMB_T))
	m.set_shader_parameter("pitch", pitch)
	m.set_shader_parameter("bank", -steer_v * 0.22 + sin(clock * 23.0) * shake * 0.012)
	m.set_shader_parameter("heat", heat)
	m.set_shader_parameter("cloud_fog", _cloud_fog())
	m.set_shader_parameter("rush", 1.0 if stage == "clouds" else 0.4)
	# the ship: centre, a little low, sliding with the steering
	var jitter := Vector2(sin(clock * 37.0), cos(clock * 29.0)) * shake * 3.0
	var px := vs.x * 0.5 + (steer - corridor_x * 0.0) * vs.x * 0.16
	shipview.position = Vector2(px, vs.y * 0.6) + jitter
	var sc := clampf(vs.y / 540.0, 0.5, 4.0) * (175.0 / maxf(ship_len, 1.0))
	shipview.scale = Vector2(sc, sc * cos(atan(SHIP_TAN)))
	svox.queue_redraw()

func _ship_angle_persp() -> float:
	if stage == "burn" or stage == "dust":
		return PI * 0.5                      # flipped: engines ahead, burning
	return -PI * 0.5 + steer_v * 0.25

## Your hull with the holes in it (art/hull_marks.gd).
func _skin(v) -> String:
	return g.damage.marks.of(v, model) if model.begins_with("vx_ship_") and g != null and g.get("damage") != null else model

func _draw_ship_persp(v):
	var a := _ship_angle_persp()
	v.put(_skin(v), Vector2.ZERO, a, mscale, paint)
	if heat > 0.02:
		v.add_light(Vector2.from_angle(a) * ship_len * 0.7, 20.0, ship_len * 1.1, Color(1.0, 0.5, 0.2), heat * 2.2)
	var thrust := 0.0
	match stage:
		"burn", "dust": thrust = 1.0
		"climb": thrust = 1.0
		"entry", "clouds": thrust = 0.25
	Gear.burn(v, model, Vector2.ZERO, a, mscale, 0.0, 0.0, thrust * 1.3, clock)
	if heat > 0.12:
		_draw_plasma(v, a)

## The burning shell that stands off the nose on entry and streams back past
## the hull, and the chips it throws off (art/voxel/pipeline/docking.py).
func _draw_plasma(v, a: float):
	var hk := clampf((heat - 0.12) * 1.8, 0.0, 1.0)
	var dir := Vector2.from_angle(a)
	var beam: float = v.size_of(model).y * mscale
	var ps := beam * 0.6 / 26.0 * (0.62 + 0.38 * hk)
	var mid := dir * (ship_len * (0.5 + 0.1 * hk) - 49.5 * ps)
	v.put("vx_fx_plasma_%d" % posmod(int(clock * 16.0), 6), mid, a, ps, Color(0, 0, 0, 1), beam * 0.2 - 33.75 * ps, 1.0)
	for i in range(18):
		var h1 := fposmod(sin(i * 12.9898) * 43758.5453, 1.0)
		var h2 := fposmod(sin(i * 78.233) * 12543.123, 1.0)
		var u := fposmod(h1 + clock * (1.1 + h2), 1.0)
		var q := dir * (ship_len * (0.45 - u * 1.9)) + dir.orthogonal() * (h2 - 0.5) * beam * (1.1 + 0.9 * u)
		v.put("vx_fx_spark", q, clock * 9.0 + i, ps * (1.0 - 0.7 * u) * hk, Color(0, 0, 0, 1), beam * 0.2 * h1, 2.0)

# ---------------------------------------------------- approach and ground

func _step_approach(dt: float):
	var dir: Vector2 = g.controls.move_vector()
	var target := pad_pos()
	if dir.length() > 0.1:
		auto = false
		idle_t = 0.0
		sv = sv.lerp(dir.normalized() * 120.0, minf(1.0, dt * 2.2))
	elif auto:
		var to := target - sp
		sv = sv.lerp(to.limit_length(150.0) * 1.4, minf(1.0, dt * 1.8))
	else:
		idle_t += dt
		auto = idle_t > LET_GO
		sv = sv.lerp(Vector2.ZERO, minf(1.0, dt * 1.2))
	sp += sv * dt
	var over := sp.distance_to(target) < pad_r() * 0.45
	var rate := 26.0 if auto else 20.0
	var floor_z := 0.0 if over else HOVER_Z
	sz = move_toward(sz, floor_z, rate * dt * (0.6 + 0.8 * clampf(sz / APPROACH_Z, 0.0, 1.0)))
	heading = lerp_angle(heading, -PI * 0.5 + clampf(sv.x * 0.0015, -0.25, 0.25), minf(1.0, dt * 3.0))
	if sz < 90.0:
		_spawn_dust(sp, sz, dt)
	if sz <= 0.01 and over:
		sp = sp.lerp(target, 0.5)
		_start("settle")
		g.audio.play("clamp", Vector2.ZERO)

func _step_settle(dt: float):
	sp = sp.lerp(pad_pos(), minf(1.0, dt * 4.0))
	sz = 0.0
	if st_t < 0.5:
		_spawn_dust(sp, 0.0, dt * 2.0)
	if st_t >= SETTLE_T:
		_start("out")

func _step_out(_dt: float):
	if st_t >= OUT_T and not done:
		done = true
		g.landing.touchdown(str(site.get("key", "")), pad)

func _step_parked(_dt: float):
	sp = pad_pos()
	sz = 0.0

func _step_lift(dt: float):
	var k := clampf(st_t / LIFT_T, 0.0, 1.0)
	sz = 260.0 * k * k
	sp = pad_pos() + Vector2(0, -k * k * 120.0)
	if sz < 90.0:
		_spawn_dust(sp, sz, dt)
	if st_t >= LIFT_T:
		_start("climb")

func _spawn_dust(p: Vector2, z: float, dt: float):
	if reduced:
		return
	var n := int(ceil(dt * 60.0 * clampf(1.0 - z / 90.0, 0.0, 1.0)))
	for i in range(mini(n, 6)):
		var a := randf() * TAU
		var r := ship_len * randf_range(0.2, 0.45)
		puffs.append([p + Vector2.from_angle(a) * r, Vector2.from_angle(a) * randf_range(60.0, 150.0), 0.0, randf_range(0.9, 1.6), randf_range(26.0, 50.0)])
	if puffs.size() > 260:
		puffs = puffs.slice(puffs.size() - 260)

func _step_puffs(dt: float):
	for q in puffs:
		q[2] += dt
		q[0] += q[1] * dt
		q[1] *= 1.0 - minf(1.0, dt * 1.6)
	puffs = puffs.filter(func(q): return float(q[2]) < float(q[3]))
	dust_node.queue_redraw()

func _update_world(vs: Vector2, dt: float):
	var sy := cos(deg_to_rad(VIEW_DEG))
	var vt := tan(deg_to_rad(VIEW_DEG))
	var lift := Vector2(0, sz * vt)
	var focus := (sp - lift * 0.55 + pad_pos()) * 0.5 + Vector2(0, -70.0)
	var zt := 1.25
	if stage in ["settle", "out", "parked"]:
		focus = pad_pos() + Vector2(0, -60.0)
		zt = 1.7
	elif stage == "lift":
		focus = pad_pos() - lift * 0.4
		zt = lerpf(1.7, 1.3, clampf(st_t / LIFT_T, 0.0, 1.0))
	elif stage == "approach":
		zt = lerpf(1.7, 1.25, clampf(sz / APPROACH_Z, 0.0, 1.0))
	cam = cam.lerp(focus, minf(1.0, dt * 2.5)) if dt > 0.0 else focus
	zoom = lerpf(zoom, zt, minf(1.0, dt * 1.5)) if dt > 0.0 else zt
	var k := zoom * clampf(vs.y / 540.0, 0.5, 4.0)
	var jitter := Vector2(sin(clock * 41.0), cos(clock * 33.0)) * shake * 2.0
	world.scale = Vector2(k, k * sy)
	world.position = (vs * 0.5 - cam * world.scale + jitter).round()
	vox.view_tan = vt
	ground_mat.set_shader_parameter("time", clock)
	ground_mat.set_shader_parameter("sun_dir", vox.material.get_shader_parameter("sun_dir"))
	var air := sz > 0.5 or stage in ["approach", "lift"]
	ground_mat.set_shader_parameter("spot", Vector4(sp.x, sp.y, 120.0 + sz * 0.6, 0.5 * clampf(1.0 - sz / 260.0, 0.0, 1.0)) if air else Vector4.ZERO)
	ground_mat.set_shader_parameter("engine", Vector4(sp.x, sp.y, ship_len * 0.9, 0.6 * clampf(1.0 - sz / 120.0, 0.0, 1.0)) if air else Vector4.ZERO)
	ground_mat.set_shader_parameter("dust", clampf(1.0 - sz / 120.0, 0.0, 1.0) if air else 0.0)
	ground_mat.set_shader_parameter("dust_at", sp)
	vox.queue_redraw()
	shade.queue_redraw()
	labels.queue_redraw()

func _draw_site(v):
	for pr_ in props:
		v.put(str(pr_[0]), pr_[1], float(pr_[2]), float(pr_[3]))
	for r in rocks_at:
		v.put(str(r[0]), r[1], float(r[2]), float(r[3]))
	for l in lamps:
		v.add_light(l[0], l[1], 120.0, l[2], 0.6)
	# the pad's lamps light the ship from below on the way in
	var hi: Vector2 = pad_pos()
	v.add_light(hi, 6.0, pad_r() * 1.4, Color(0.35, 1.0, 0.6) if stage == "approach" else Color(1.0, 0.8, 0.5), 0.7)
	if world.visible:
		var order := sp.y + ship_len * 0.5 + (2000.0 if sz > 30.0 else 0.0)
		var sc := mscale * (1.0 + sz / 420.0)
		v.put(_skin(v), sp, heading, sc, paint, sz, order)
		var th := 1.0 if stage in ["approach", "lift"] else (0.4 if stage == "settle" else 0.0)
		if th > 0.0:
			for e in v.anchor(model, "engine", sp, heading, sc):
				v.add_light(e, sz + 6.0, 90.0, Color(0.35, 0.65, 1.0), th * 1.2)
			v.add_light(sp, sz * 0.5 + 10.0, 160.0, Color(1.0, 0.95, 0.85), 0.6 * th)

func _draw_shade():
	# the ship's shadow: crisp near the ground, wide and faint high up
	var a := 0.7 * clampf(1.0 - sz / 320.0, 0.2, 1.0)
	var w := ship_len * (0.85 + sz / 300.0)
	var h := w * 0.6
	shade.draw_texture_rect(puff_tex, Rect2(sp - Vector2(w, h) * 0.5 + Vector2(-sz * 0.18, sz * 0.1), Vector2(w, h)), false, Color(0, 0, 0, a))

func _draw_labels():
	var f: Font = g.ui.ui_bold if g.ui.get("ui_bold") != null else ThemeDB.fallback_font
	for i in range(pads.size()):
		var p: Dictionary = pads[i]
		if int(p.style) != 1:
			continue
		var fs := int(float(p.r) * 0.62)
		var txt := str(i + 1)
		var col := Color(0.95, 0.75, 0.2, 0.9) if i != pad - 1 else Color(0.55, 1.0, 0.7, 0.95)
		labels.draw_string(f, Vector2(p.p.x - float(p.r) * 0.6, p.p.y + float(fs) * 0.32), txt, HORIZONTAL_ALIGNMENT_CENTER, float(p.r) * 1.2, fs, col)

func _draw_dust():
	var col := Color(0.62, 0.6, 0.57) if airless else Color(0.62, 0.55, 0.42)
	for q in puffs:
		var k: float = float(q[2]) / float(q[3])
		var s: float = float(q[4]) * (0.6 + k * 1.6)
		dust_node.draw_texture_rect(puff_tex, Rect2(q[0] - Vector2(s, s * 0.6) * 0.5, Vector2(s, s * 0.6)), false, Color(col, 0.5 * (1.0 - k) * minf(1.0, k * 6.0)))

# ------------------------------------------------------------------- fx

func _draw_fx():
	var vs := get_viewport_rect().size
	if shipview.visible:
		var c := shipview.position
		var sc: float = shipview.scale.x
		var a := _ship_angle_persp()
		var nose := c + Vector2.from_angle(a) * ship_len * 0.5 * sc * Vector2(1.0, cos(atan(SHIP_TAN)))
		if heat > 0.02:
			# the air round the bow shock glows; the fire itself is voxels (_draw_plasma)
			var hk := clampf(heat * 1.6, 0.0, 1.0)
			var wide := ship_len * sc * 1.9
			fx.draw_texture_rect(glow_tex, Rect2(nose - Vector2(wide, wide * 0.8) * 0.5, Vector2(wide, wide * 0.8)), false, Color(1.0, 0.45, 0.15, 0.28 * hk))
	elif world.visible and stage in ["approach", "lift", "settle"]:
		# engine wash under the ship, seen through the world's transform
		var th := 1.0 if stage != "settle" else clampf(1.0 - st_t / SETTLE_T, 0.0, 1.0)
		var vt := tan(deg_to_rad(VIEW_DEG))
		for e in vox.anchor(model, "engine", sp, heading, mscale):
			var p3: Vector2 = world.position + (e - Vector2(0, sz * vt)) * world.scale
			var s4 := 30.0 * world.scale.x * th
			fx.draw_texture_rect(glow_tex, Rect2(p3 - Vector2(s4, s4) * 0.5, Vector2(s4, s4)), false, Color(0.45, 0.75, 1.0, 0.7 * th))
	if stage == "dust":
		var k := clampf(st_t / DUST_T, 0.0, 1.0)
		fx.draw_rect(Rect2(Vector2.ZERO, vs), Color(0.35, 0.34, 0.32, smoothstep(0.2, 1.0, k) * 0.9))

# ------------------------------------------------------------------ HUD

func _font() -> Font:
	return g.ui.ui_bold if g.ui.get("ui_bold") != null else ThemeDB.fallback_font

func _txt(p: Vector2, s: String, size: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0):
	hud.draw_string(_font(), p, s, align, w, g.ui.fs(size) if size <= 32 else size, col)

func _box(r: Rect2, col: Color):
	HudKit.neon_box(col, true, 0.72).draw(hud.get_canvas_item(), r)

func _draw_hud():
	var vs := hud.size
	var s: float = g.ui.ui_scale
	# cover for the cloud break / dust flash (drawn under the text)
	if flash > 0.0:
		hud.draw_rect(Rect2(Vector2.ZERO, vs), Color(flash_col, smoothstep(0.0, 1.0, flash)))
	if stage == "out":
		hud.draw_rect(Rect2(Vector2.ZERO, vs), Color(0.012, 0.018, 0.035, clampf(st_t / OUT_T, 0.0, 1.0)))
	if stage == "climb":
		var k := clampf((st_t - CLIMB_T + 0.7) / 0.7, 0.0, 1.0)
		hud.draw_rect(Rect2(Vector2.ZERO, vs), Color(0.012, 0.018, 0.035, k))
	var title := ""
	match stage:
		"entry": title = "ATMOSPHERIC ENTRY"
		"burn": title = "RETRO BURN"
		"clouds": title = "CLOUD BREAK"
		"dust": title = "DUST"
		"approach", "settle": title = "FINAL APPROACH"
		"out": title = "TOUCHDOWN"
		"parked": title = "LANDED"
		"lift", "climb": title = "ASCENT"
	var nm := str(site.get("name", "")).to_upper()
	var tl := Vector2(22, 22) * s
	if title != "":
		_box(Rect2(tl - Vector2(10, 6) * s, Vector2(maxf(250.0, 12.0 + nm.length() * 8.5) * s, 56 * s)), Style.NEON)
	_txt(tl + Vector2(0, 20 * s), title, 16, Style.NEON)
	_txt(tl + Vector2(0, 42 * s), nm + ("  ·  SHUTTLE" if model == "vx_unit_shuttle" else ""), 8, Style.TEXT)
	var tr := Vector2(vs.x - 22 * s, 22 * s)
	var cyan := Style.CYAN
	match stage:
		"entry", "clouds", "burn", "dust", "climb":
			_txt(Vector2(0, tr.y + 20 * s), "ALT %s km  ·  SPD %.1f km/s" % [("%.1f" % alt_km) if alt_km < 20.0 else str(int(alt_km)), spd], 8, Style.TEXT, HORIZONTAL_ALIGNMENT_RIGHT, tr.x)
			if stage == "entry" or stage == "clouds":
				var bar := Rect2(tl + Vector2(0, 64 * s), Vector2(220, 10) * s)
				hud.draw_rect(bar, Color(0.05, 0.07, 0.1, 0.8))
				var hc := Style.ACCENT.lerp(Style.BAD, smoothstep(0.6, 0.95, heat))
				hud.draw_rect(Rect2(bar.position, Vector2(bar.size.x * heat, bar.size.y)), hc)
				hud.draw_rect(bar, Color(hc, 0.9), false, 1.0)
				_txt(bar.position + Vector2(bar.size.x + 8 * s, 10 * s), "HEAT", 8, hc)
			if stage == "entry" and auto:
				_txt(Vector2(0, vs.y * 0.6 + 120 * s), "AUTOPILOT  ·  " + g.controls.prompt("move") + " take over", 8, Color(cyan, 0.8), HORIZONTAL_ALIGNMENT_CENTER, vs.x)
			elif stage == "entry":
				# corridor chevrons: where the smooth line is
				var d := corridor_x - steer
				var cy := vs.y * 0.6
				var side := 1.0 if d > 0.0 else -1.0
				var strength := clampf(absf(d) * 3.0, 0.0, 1.0)
				for i in range(3):
					var x := vs.x * 0.5 + side * (vs.x * 0.24 + i * 18.0 * s)
					var col := Color(cyan, 0.25 + 0.6 * strength * (0.5 + 0.5 * sin(clock * 6.0 - i)))
					hud.draw_polyline(PackedVector2Array([Vector2(x - side * 8 * s, cy - 14 * s), Vector2(x, cy), Vector2(x - side * 8 * s, cy + 14 * s)]), col, 2.0 * s)
				var hint := "IN THE CORRIDOR" if absf(d) < 0.12 else "STEER %s" % ("RIGHT" if d > 0.0 else "LEFT")
				_txt(Vector2(0, vs.y * 0.6 + 120 * s), hint + "  ·  " + g.controls.prompt("move_left") + " " + g.controls.prompt("move_right"), 8, Color(cyan, 0.8), HORIZONTAL_ALIGNMENT_CENTER, vs.x)
			if stage == "burn":
				_txt(Vector2(0, vs.y * 0.6 + 120 * s), "AIRLESS: NO CLOUDS, NO HEAT  ·  KILLING ORBITAL SPEED", 8, Color(cyan, 0.8), HORIZONTAL_ALIGNMENT_CENTER, vs.x)
		"approach", "settle", "out":
			var w := 280.0 * s
			var r := Rect2(Vector2(tr.x - w, tr.y), Vector2(w, 86 * s))
			_box(r, Style.GOOD)
			var dist := sp.distance_to(pad_pos())
			_txt(r.position + Vector2(12, 22) * s, "FINAL APPROACH  ·  PAD %d" % pad, 8, Color.WHITE)
			_txt(r.position + Vector2(12, 44) * s, "ALT %d m  ·  %s" % [int(sz * 0.25), "OVER PAD" if dist < pad_r() * 0.45 else "%d m TO PAD" % int(dist * 0.25)], 8, Style.GOOD)
			var mode_txt: String = "AUTOPILOT  ·  " + g.controls.prompt("move") + " take over" if auto else "YOU HAVE THE STICK  ·  let go for autopilot"
			_txt(r.position + Vector2(12, 66) * s, mode_txt, 8, Style.DIM)
			if stage == "approach" and not auto and sz <= HOVER_Z + 1.0 and dist >= pad_r() * 0.45 and not comms.visible:
				_txt(Vector2(0, vs.y - 90 * s), "HOLDING HOVER: LINE UP WITH PAD %d" % pad, 8, Style.GOLD, HORIZONTAL_ALIGNMENT_CENTER, vs.x)
		"parked":
			var w2 := 300.0 * s
			var r2 := Rect2(Vector2(tr.x - w2, tr.y), Vector2(w2, 64 * s))
			_box(r2, Style.CYAN)
			_txt(r2.position + Vector2(12, 22) * s, "ON PAD %d  ·  ENGINES SAFE" % pad, 8, Color.WHITE)
			_txt(r2.position + Vector2(12, 46) * s, g.controls.prompt("use") + " take off", 8, Style.CYAN)
	# skip prompt (entry and burn, after the first time)
	if (stage == "entry" or stage == "burn") and seen:
		_txt(Vector2(0, vs.y - 40 * s), g.controls.prompt("use") + " skip to the final approach", 8, Style.DIM, HORIZONTAL_ALIGNMENT_CENTER, vs.x)

# ----------------------------------------------------------------- input

func _unhandled_input(event):
	if g == null or g.controls == null:
		return
	# v0.58: the interact key (E / A) drives the descent; a pad's A counts
	# through "interact" because the descent is a scene, not flight
	if not (g.controls.hit(event, "use") or g.controls.hit(event, "interact")):
		return
	match stage:
		"entry", "burn", "clouds", "dust":
			if seen:
				flash = 1.0
				flash_col = Color(0.93, 0.96, 1.0) if not airless else Color(0.55, 0.54, 0.52)
				_start("approach")
		"approach":
			auto = true
			g.audio.play("tick", Vector2.ZERO)
		"parked":
			if g.get("landing") != null:
				g.landing.take_off()
	get_viewport().set_input_as_handled()

## Dev: jump to a stage at time t (render checks, --land <site> <stage> <t>);
## hold freezes it there.
func dev_stage(s: String, t := 0.0, hold := false):
	_start(s)
	if city_km.x > 0.0 and s in ["entry", "burn", "climb"]:       # as far along as that moment
		var step := 0.0
		while step < t:
			st_t = step
			call("_step_" + s, 0.05)
			step += 0.05
	st_t = t
	freeze = hold
	flash = 0.0
	if s == "approach" and t > 0.0:
		sz = maxf(HOVER_Z, APPROACH_Z - t * 20.0)
		sp = sp.lerp(pad_pos(), clampf(t / 8.0, 0.0, 1.0))
	_process(0.0)
