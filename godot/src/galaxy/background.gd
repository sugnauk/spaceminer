extends Node2D
## Screen-space deep-space backdrop, from far to near: nebula (drawn small a
## few times a second, then stretched over the sky), faint far stars (one
## sheet, made once a system), distant galaxies, a black hole or a comet where
## there is one, the system's star, a far gas giant, a distant moon, far
## traffic, mid stars, bright cross stars and drifting dust. Every layer moves
## with the camera at its own rate. What each system's sky is like is a row of
## skies.gd; what happens in it (flares, eclipses, lightning) space_weather.gd.
## The planet itself lives in the world, under its ring (see planet_view.gd).

const NEBULA_SHADER := preload("res://shaders/nebula.gdshader")
const SKY_SHADER := preload("res://shaders/sky.gdshader")
const SUN_SHADER := preload("res://shaders/sun.gdshader")
const HOLE_SHADER := preload("res://shaders/hole.gdshader")
const PlanetHD = preload("res://src/galaxy/planet_hd.gd")
const SpaceSprites = preload("res://src/galaxy/space_sprites.gd")
const Skies = preload("res://src/galaxy/skies.gd")
const SpaceWeather = preload("res://src/galaxy/space_weather.gd")
const FarLife = preload("res://src/galaxy/far_life.gd")
const NEB_DIV := 3            # the nebula is drawn at a third of the window's size
const NEB_MAX := Vector2i(640, 360)
const NEB_EVERY := 3          # and every third frame
const SHEET := 1024.0         # the star sheet, in view units, and its pixels
const SHEET_PX := 1536
const MOON_R := 34.0

var g
var planet_i := -1
var moon_rect: ColorRect     # the distant moon, drawn with the HD planet renderer
var moon_hd
var moon_dark := false        # lit from behind, over the star
var star_tex: Texture2D      # soft bright-star sprite with diffraction spikes
var galaxy_tex: Array = []
var stars_far: ImageTexture  # the sheet of small stars
var stars_mid: Array = []
var stars_bright: Array = []
var dust: Array = []
var sys_i := -1
var cache := {}
var row: Dictionary = {}     # this system's sky (skies.gd)
var weather
var life                     # far ships and battles (far_life.gd)
var neb_view: SubViewport
var nebula: ColorRect        # in neb_view
var neb_turn := 0
var neb_t := 0.0
var drawn_at := -99          # the last frame it was drawn as a whole
var sky_rect: TextureRect
var hole: ColorRect
var sun_rect: ColorRect      # blazing star
var sun_put = null           # where a room wants it, 0..1 of the picture (art/air.gd), or null
var sun_at := Vector2.ZERO   # where it stands on the screen (view units)
var giant: ColorRect        # a huge banded giant far behind everything
var giant_hd                # PlanetHD renderer for the giant
var front: Node2D            # what passes in front of the giant and the moon

const STAR_TINTS := [Color("#cfe0ff"), Color("#ffffff"), Color("#fff1d0"), Color("#ffd2a0"), Color("#a8c4ff")]

func _init(game):
	g = game
	weather = SpaceWeather.new(game)
	life = FarLife.new(game, self)
	var rng := RandomNumberGenerator.new()
	rng.seed = 881
	for i in range(170):
		stars_mid.append([Vector2(rng.randf() * 1024, rng.randf() * 1024), rng.randf(), STAR_TINTS[rng.randi() % STAR_TINTS.size()]])
	for i in range(22):
		stars_bright.append([Vector2(rng.randf() * 1024, rng.randf() * 1024), rng.randf(), STAR_TINTS[rng.randi() % STAR_TINTS.size()]])
	for i in range(70):
		dust.append(Vector2(rng.randf() * 1024, rng.randf() * 1024))
	neb_view = SubViewport.new()
	neb_view.size = Vector2i(480, 270)
	neb_view.disable_3d = true
	neb_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(neb_view)
	nebula = ColorRect.new()
	nebula.material = ShaderMaterial.new()
	nebula.material.shader = NEBULA_SHADER
	neb_view.add_child(nebula)
	sky_rect = TextureRect.new()
	sky_rect.show_behind_parent = true
	sky_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sky_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sky_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	sky_rect.texture_repeat = CanvasItem.TEXTURE_REPEAT_DISABLED
	sky_rect.material = ShaderMaterial.new()
	sky_rect.material.shader = SKY_SHADER
	add_child(sky_rect)
	hole = ColorRect.new()
	hole.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hole.material = ShaderMaterial.new()
	hole.material.shader = HOLE_SHADER
	hole.visible = false
	add_child(hole)
	sun_rect = ColorRect.new()
	sun_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sun_rect.material = ShaderMaterial.new()
	sun_rect.material.shader = SUN_SHADER
	add_child(sun_rect)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	star_tex = SpaceSprites.star(48)
	giant_hd = PlanetHD.new(384)
	add_child(giant_hd)
	giant = ColorRect.new()
	giant.mouse_filter = Control.MOUSE_FILTER_IGNORE
	giant.material = giant_hd.material
	add_child(giant)
	moon_hd = PlanetHD.new(128)
	add_child(moon_hd)
	moon_rect = ColorRect.new()
	moon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	moon_rect.material = moon_hd.material
	add_child(moon_rect)
	front = Node2D.new()
	front.draw.connect(func(): life.draw(front, get_viewport_rect().size))
	add_child(front)

func _ready():
	sky_rect.texture = neb_view.get_texture()
	hole.material.set_shader_parameter("sky", neb_view.get_texture())
	set_planet(int(g.S.current))

func set_planet(i: int):
	if i == planet_i:
		return
	planet_i = i
	var p: Dictionary = g.db.planets[i]
	var md: Dictionary = PlanetHD.describe({"seed": int(p.seed) + 7}, "rogue" if i % 2 == 0 else "frozen")
	md.cloud_amt = 0.0
	md.base_lights = 0.0
	md.atmo = 0.25
	md.spin = 0.003
	md.turning = 1.0
	moon_hd.show_planet(md)
	var mm: ShaderMaterial = moon_hd.material
	mm.set_shader_parameter("lights", 0.0)
	mm.set_shader_parameter("ring_in", 50.0)
	mm.set_shader_parameter("ring_out", 51.0)
	mm.set_shader_parameter("tilt", 0.6)
	mm.set_shader_parameter("body", 0.8)
	mm.set_shader_parameter("fade", 0.9)
	var si: int = int(p.system)
	if si != sys_i:
		enter_system(si, p)

## A new sky.
func enter_system(si: int, p: Dictionary):
	sys_i = si
	var s: Dictionary = g.db.systems[si]
	row = Skies.of(str(s.key))
	var m: ShaderMaterial = nebula.material
	var cols: Array = row.cols
	m.set_shader_parameter("base", Color(cols[0]).darkened(0.86))
	m.set_shader_parameter("c0", Color(cols[0]).lightened(0.04))
	m.set_shader_parameter("c1", Color(cols[1]).lightened(0.04))
	m.set_shader_parameter("c2", Color(cols[2]))
	m.set_shader_parameter("seed", float(si) * 3.1 + 1.0)
	for k in ["cover", "threads", "dust", "glow", "size", "lean", "swirl", "eye", "band", "shell"]:
		m.set_shader_parameter(k, row[k])
	m.set_shader_parameter("bolt_col", row.storm_col)
	neb_turn = 0
	hole.visible = row.hole.z > 0.0
	hole.material.set_shader_parameter("hot", Color(cols[2]))
	giant.visible = not (row.giant as Array).is_empty()
	if giant.visible:
		bake_giant(si, p)
	stars_far = star_sheet(si, float(row.stars))
	hole.material.set_shader_parameter("stars", stars_far)
	galaxy_tex.clear()
	for k in range(int(row.galaxies)):
		galaxy_tex.append(SpaceSprites.galaxy(si * 10 + k, 128, Color(s.star)))
	if row.big:
		galaxy_tex.append(SpaceSprites.galaxy(si * 10 + 9, 256, Color(1.0, 0.86, 0.7)))
	weather.enter(row, si)
	life.enter(row, si)

## The small stars of a sky, on one sheet that repeats.
func star_sheet(si: int, much: float) -> ImageTexture:
	var img := Image.create(SHEET_PX, SHEET_PX, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = si * 41 + 881
	var clump := FastNoiseLite.new()
	clump.seed = si
	clump.frequency = 0.004
	for i in range(int(900.0 * much)):
		var q := Vector2(rng.randf(), rng.randf()) * SHEET_PX
		if clump.get_noise_2d(q.x, q.y) < rng.randf_range(-0.5, 0.25):
			continue                                 # they lie in drifts, not evenly
		var c: Color = STAR_TINTS[rng.randi() % STAR_TINTS.size()]
		var k := 0.18 + 0.5 * pow(rng.randf(), 2.0)
		for o in [[0, 0, 1.0], [1, 0, 0.45], [-1, 0, 0.45], [0, 1, 0.45], [0, -1, 0.45]]:
			img.set_pixel(posmod(int(q.x) + o[0], SHEET_PX), posmod(int(q.y) + o[1], SHEET_PX), Color(c, k * o[2]))
	return ImageTexture.create_from_image(img)

## The backdrop giant: banded, with a great storm, its bands running across
## the screen.
func bake_giant(si: int, p: Dictionary):
	# a gas giant of another family than the world underfoot
	var sd := si * 31 + 7
	if str(p.type) == "gas" and (sd - int(p.seed)) % PlanetHD.GAS.size() == 0:
		sd += 1
	var d: Dictionary = PlanetHD.describe({"seed": sd}, "gas")
	d.cloud_amt = 0.0
	d.spin = 0.002
	d.turning = 1.0
	d.atmo = 0.8
	d.base_lights = 0.0
	giant_hd.show_planet(d)
	var m: ShaderMaterial = giant_hd.material
	m.set_shader_parameter("lights", 0.0)
	m.set_shader_parameter("ring_in", 50.0)
	m.set_shader_parameter("ring_out", 51.0)
	m.set_shader_parameter("tilt", 0.0)
	m.set_shader_parameter("voxel_on", 0.0)   # far off: no blocks to see, and much cheaper to draw
	m.set_shader_parameter("body", 0.9)
	m.set_shader_parameter("fade", 0.82)   # a little nebula haze in front: reads as far away

func wrap_pos(p: Vector2, off: Vector2, size: Vector2) -> Vector2:
	return Vector2(fposmod(p.x - off.x, size.x), fposmod(p.y - off.y, size.y))

## The nebula, now and then: it hardly moves, but lightning does.
func step_nebula(vs: Vector2, cam: Vector2, sun: Vector2, dt: float):
	neb_t += dt
	neb_turn -= 1
	if neb_turn > 0:
		return
	neb_turn = NEB_EVERY
	var win := Vector2(get_window().size)
	var px := Vector2i((win / NEB_DIV).ceil())
	if px.x > NEB_MAX.x:
		px = Vector2i(NEB_MAX.x, int(ceil(NEB_MAX.x * win.y / win.x)))
	px = px.max(Vector2i(16, 9))
	if neb_view.size != px:
		neb_view.size = px
	nebula.size = px
	var m: ShaderMaterial = nebula.material
	m.set_shader_parameter("cam", cam)
	m.set_shader_parameter("aspect", vs.x / vs.y)
	m.set_shader_parameter("clock", neb_t * float(row.churn) * (0.25 if g.settings.get("motion", false) else 1.0) + 40.0)
	m.set_shader_parameter("sun", sun / vs.y)
	var bolts: Array = []
	for b in weather.bolts:
		bolts.append(Vector4(b.p.x, b.p.y, b.r, weather.bolt(b)))
	while bolts.size() < 3:
		bolts.append(Vector4())
	m.set_shader_parameter("bolts", bolts)
	neb_view.render_target_update_mode = SubViewport.UPDATE_ONCE

func _draw():
	drawn_at = Engine.get_process_frames()
	if planet_i != int(g.S.current):
		set_planet(int(g.S.current))         # another game loaded, or moved by hand
	if g.camera == null or row.is_empty():
		return
	var vs := get_viewport_rect().size
	var cam: Vector2 = g.camera.position
	var motion := 0.4 if g.settings.get("motion", false) else 1.0
	var dt := get_process_delta_time() if not g.paused else 0.0
	weather.step(dt)
	life.step(dt, vs)
	var win := Vector2(get_window().size)
	var k := maxf(1.0, win.y / maxf(1.0, vs.y))
	# the system's star: a soft glow in the upper left
	var s: Dictionary = g.db.systems[sys_i]
	var sun := (Vector2(vs.x * 0.2, vs.y * 0.24) - cam * 0.004 * motion).floor()
	var photo_sun = g.photo.sun_screen() if g.get("photo") != null else null
	if sun_put != null and photo_sun == null:
		sun = vs * (sun_put as Vector2)
	if photo_sun != null:
		sun = photo_sun      # photo mode places the sun (behind the planet for an eclipse)
	sun_at = sun
	step_nebula(vs, cam * motion, sun, dt)
	sky_rect.size = vs
	var ecl: float = weather.dim()
	var far := cam * 0.02 * motion
	draw_texture_rect_region(stars_far, Rect2(Vector2.ZERO, vs), Rect2(far * SHEET_PX / SHEET, vs * SHEET_PX / SHEET), Color(1, 1, 1, minf(1.0, 0.85 + ecl)))
	for i in range(galaxy_tex.size()):
		if row.big and i == galaxy_tex.size() - 1:
			# one near neighbour, seen edge on, all there is out here
			draw_set_transform(vs * Vector2(0.66, 0.34) - cam * 0.008 * motion, -0.42, Vector2(1.0, 0.62))
			draw_texture_rect(galaxy_tex[i], Rect2(-Vector2(1, 1) * vs.y * 0.56, Vector2(2, 2) * vs.y * 0.56), false, Color(1, 1, 1, 0.8))
			draw_set_transform(Vector2.ZERO)
			continue
		var gp = wrap_pos(Vector2(180 + i * 420, 120 + i * 260), cam * 0.012 * motion, Vector2(1400, 900))
		draw_texture_rect(galaxy_tex[i], Rect2(gp, Vector2(80, 80)), false, Color(1, 1, 1, 0.55))
	hole.visible = row.hole.z > 0.0 and not g.dhomes.by_hole()      # (there you are beside it)
	if hole.visible:
		var hr: float = row.hole.z * vs.y
		var hc := vs * Vector2(row.hole.x, row.hole.y) - cam * 0.005 * motion
		hole.position = hc - Vector2(hr, hr) * 6.0
		hole.size = Vector2(hr, hr) * 12.0
		var hm: ShaderMaterial = hole.material
		hm.set_shader_parameter("place", Vector4(hc.x / vs.x, hc.y / vs.y, hr / vs.x, hr / vs.y))
		hm.set_shader_parameter("star_at", Vector4(far.x / SHEET, far.y / SHEET, vs.x / SHEET, vs.y / SHEET))
		hm.set_shader_parameter("clock", neb_t)
	if row.comet:
		life.comet(self, vs * Vector2(0.62, 0.2) - cam * 0.007 * motion, sun, neb_t)
	# huge and far, barely drifts
	if giant.visible:
		var gr: float = vs.y * float(row.giant[2])
		var half := gr / 0.9
		var gc := (vs * Vector2(row.giant[0], row.giant[1]) - cam * 0.006 * motion).floor()
		giant.position = gc - Vector2(half, half)
		giant.size = Vector2(half, half) * 2.0
	# distant moon (HD planet renderer), drifting slowly across the sky, and
	# now and then right over the star
	var ma = g.time * 0.01 + planet_i
	var mp := (Vector2(vs.x * (0.2 + 0.6 * fposmod(ma * 0.05, 1.0)), vs.y * 0.18) - cam * 0.035 * motion)
	mp = Vector2(fposmod(mp.x, vs.x + 140) - 70, fposmod(mp.y, vs.y + 140) - 70)
	var off: float = weather.off()
	var mm: ShaderMaterial = moon_hd.material
	var near_sun := 0.0
	if off < INF and photo_sun == null:
		near_sun = 1.0 - smoothstep(100.0, 190.0, absf(off))
		mp = sun + Vector2(off, off * -0.38)
		moon_rect.modulate.a = near_sun
	else:
		# somewhere else in the sky, and gone while it makes its way over
		moon_rect.modulate.a = move_toward(moon_rect.modulate.a, 1.0, dt * 0.2)
	if near_sun > 0.0:
		mm.set_shader_parameter("light_dir", Vector3(-0.55, -0.6, 0.58).lerp(Vector3(-0.1, -0.1, -1.0), near_sun).normalized())
		moon_dark = true
	elif moon_dark:
		moon_dark = false
		if photo_sun == null:                       # photo mode lights it itself
			mm.set_shader_parameter("light_dir", null)
	var sr := float(row.sun)
	weather.cover = 1.0 - smoothstep(maxf(0.0, MOON_R - sr), MOON_R + sr, absf(off) * 1.07) if off < INF else 0.0
	if sr > MOON_R:
		weather.cover *= pow(MOON_R / sr, 2.0)       # too big to cover: a ring of fire
	var mh := MOON_R / 0.8
	moon_rect.position = mp - Vector2(mh, mh)
	moon_rect.size = Vector2(mh, mh) * 2.0
	sun_rect.size = vs
	var sm: ShaderMaterial = sun_rect.material
	sm.set_shader_parameter("centre", sun * k)
	sm.set_shader_parameter("radius", sr * k)
	sm.set_shader_parameter("block", 2.0 * k)
	sm.set_shader_parameter("tint", Color(s.star).lerp(Color("#ffd9a0"), 0.35 if str(row.kind) != "pulsar" else 0.0))
	sm.set_shader_parameter("hidden", weather.cover)
	sm.set_shader_parameter("moon", MOON_R * 0.97 * k)
	sm.set_shader_parameter("flare", weather.flare())
	sm.set_shader_parameter("flare_at", weather.flare_at)
	sm.set_shader_parameter("pulsar", fposmod(neb_t * 0.55 * motion, TAU) + 0.001 if str(row.kind) == "pulsar" else 0.0)
	sm.set_shader_parameter("mate", Vector3(sr * 3.4, sr * 1.5, sr * 0.42) * k if str(row.kind) == "twin" else Vector3())
	var thin := clampf(float(row.stars), 0.12, 1.0)      # a sky with few stars has few bright ones too
	var mid := cam * 0.07 * motion
	for i in range(int(stars_mid.size() * thin)):
		var st: Array = stars_mid[i]
		var p: Vector2 = bend(wrap_pos(st[0], mid, Vector2(1024, 1024)))
		if p.x < vs.x and p.y < vs.y:
			var tw := 0.5 + 0.5 * sin(g.time * (0.7 + float(st[1]) * 1.6) + float(st[1]) * 20.0)
			var sz := 7.0 if float(st[1]) > 0.7 else 4.5
			draw_texture_rect(star_tex, Rect2(p - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), false, Color(st[2], 0.45 + 0.5 * tw))
	# bright stars: soft cores with thin diffraction spikes that twinkle
	var near := cam * 0.12 * motion
	for i in range(int(ceil(stars_bright.size() * thin))):
		var st: Array = stars_bright[i]
		var p: Vector2 = bend(wrap_pos(st[0], near, Vector2(1024, 1024)))
		if p.x < vs.x and p.y < vs.y:
			var tw := 0.55 + 0.45 * sin(g.time * (0.5 + float(st[1])) + float(st[1]) * 40.0)
			var c: Color = st[2]
			var sz := 14.0 + tw * 8.0
			draw_texture_rect(star_tex, Rect2(p - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), false, Color(c.lightened(0.2), 0.75 + 0.25 * tw))
	var dp := cam * 0.3 * motion
	for d in dust:
		var p: Vector2 = wrap_pos(d, dp, Vector2(1024, 1024))
		if p.x < vs.x and p.y < vs.y:
			draw_rect(Rect2(p, Vector2(1, 1)), Color(0.7, 0.65, 0.6, 0.22))
	front.queue_redraw()

## The same sky small, in a window: rc on anything that draws (a glass floor, a
## porthole). Nothing else steps it while you are in a room.
func look_out(ci: CanvasItem, rc: Rect2, drift: Vector2, dt: float):
	if planet_i != int(g.S.current):
		set_planet(int(g.S.current))
	if row.is_empty():
		return
	if not is_visible_in_tree() or Engine.get_process_frames() - drawn_at > 4:
		weather.step(dt)
		step_nebula(Vector2(960, 540), Vector2(g.camera.position) + drift, Vector2(190, 130), dt)
	var tex := neb_view.get_texture()
	var full := tex.get_size()
	var part := Vector2(full.x, full.x * rc.size.y / rc.size.x)
	if part.y > full.y:
		part = Vector2(full.y * rc.size.x / rc.size.y, full.y)
	ci.draw_texture_rect_region(tex, rc, Rect2((full - part) * 0.5, part), Color(0.62, 0.62, 0.62))
	ci.draw_texture_rect_region(stars_far, rc, Rect2(Vector2(200, 200) + drift, rc.size * 1.4), Color(1, 1, 1, 0.95))
	# the star, as much of it as an eclipse leaves
	var c := rc.position + rc.size * Vector2(0.2, 0.26)
	var on: float = 1.0 - weather.dim() * 0.6
	var col := Color(g.db.systems[sys_i].star)
	for q in [[0.30, 0.55], [0.13, 1.0]]:
		var r: float = minf(rc.size.y * q[0] * (1.0 + 0.35 * weather.flare()), rc.size.y * 0.26)
		ci.draw_texture_rect(star_tex, Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(col.lightened(0.55), q[1] * on))
	if weather.cover > 0.02:
		ci.draw_circle(c, rc.size.y * 0.035 * weather.cover, Color(0.02, 0.02, 0.04))

## A star near the black hole is seen pushed outwards from it.
func bend(p: Vector2) -> Vector2:
	if not hole.visible:
		return p
	var c := hole.position + hole.size * 0.5
	var r := hole.size.x / 12.0
	var d := p - c
	var l := maxf(d.length(), 0.5)
	return c + d / l * (l * 0.5 + sqrt(l * l * 0.25 + r * r * 3.4))
