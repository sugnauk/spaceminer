extends Node2D
## Screen-space deep-space backdrop, from far to near: nebula (shader, two
## layers), faint far stars, distant galaxies, the system's star, a distant
## moon, mid stars, bright cross stars and drifting dust. Every layer moves
## with the camera at its own rate. The planet itself lives in the world,
## under its ring (see planet_view.gd).

const P = preload("res://src/galaxy/procgen.gd")
const NEBULA_SHADER := preload("res://shaders/nebula.gdshader")
const SUN_SHADER := preload("res://shaders/sun.gdshader")
const PlanetHD = preload("res://src/galaxy/planet_hd.gd")
const SpaceSprites = preload("res://src/galaxy/space_sprites.gd")

var g
var planet_i := -1
var moon_rect: ColorRect     # the distant moon, drawn with the HD planet renderer
var moon_hd
var star_tex: Texture2D      # soft bright-star sprite with diffraction spikes
var galaxy_tex: Array = []
var stars_far: Array = []
var stars_mid: Array = []
var stars_bright: Array = []
var dust: Array = []
var sys_i := -1
var cache := {}
var nebula: ColorRect
var sun_rect: ColorRect      # blazing star (voxel look); classic draws a soft glow
var giant: ColorRect        # a huge banded giant far behind everything (voxel look)
var giant_hd                # PlanetHD renderer for the giant

const STAR_TINTS := [Color("#cfe0ff"), Color("#ffffff"), Color("#fff1d0"), Color("#ffd2a0"), Color("#a8c4ff")]

func _init(game):
	g = game
	var rng := RandomNumberGenerator.new()
	rng.seed = 881
	for i in range(460):
		stars_far.append([Vector2(rng.randf() * 1024, rng.randf() * 1024), rng.randf(), STAR_TINTS[rng.randi() % STAR_TINTS.size()]])
	for i in range(170):
		stars_mid.append([Vector2(rng.randf() * 1024, rng.randf() * 1024), rng.randf(), STAR_TINTS[rng.randi() % STAR_TINTS.size()]])
	for i in range(22):
		stars_bright.append([Vector2(rng.randf() * 1024, rng.randf() * 1024), rng.randf(), STAR_TINTS[rng.randi() % STAR_TINTS.size()]])
	for i in range(70):
		dust.append(Vector2(rng.randf() * 1024, rng.randf() * 1024))
	nebula = ColorRect.new()
	nebula.show_behind_parent = true
	nebula.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nebula.material = ShaderMaterial.new()
	nebula.material.shader = NEBULA_SHADER
	add_child(nebula)
	sun_rect = ColorRect.new()
	sun_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sun_rect.material = ShaderMaterial.new()
	sun_rect.material.shader = SUN_SHADER
	add_child(sun_rect)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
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

func _ready():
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
		sys_i = si
		var s: Dictionary = g.db.systems[si]
		var m: ShaderMaterial = nebula.material
		var cols: Array = s.nebula
		m.set_shader_parameter("base", Color(cols[0]).darkened(0.86))
		m.set_shader_parameter("c0", Color(cols[0]).darkened(0.25))
		m.set_shader_parameter("c1", Color(cols[1 % cols.size()]).darkened(0.2))
		m.set_shader_parameter("c2", Color(cols[2 % cols.size()]).lightened(0.1))
		m.set_shader_parameter("seed", float(si) * 3.1 + 1.0)
		bake_giant(si, p)
		galaxy_tex.clear()
		for k in range(3):
			galaxy_tex.append(SpaceSprites.galaxy(si * 10 + k, 128, Color(s.star)))

## The backdrop giant: banded, with a great storm, tilted so its bands run
## across the screen. A ringed gas giant if the world itself is not one,
## otherwise a sickly toxic giant, so it never mirrors the planet underfoot.
func bake_giant(si: int, p: Dictionary):
	var kind := "toxic" if str(p.type) == "gas" else "gas"
	var d: Dictionary = PlanetHD.describe({"seed": si * 31 + 7}, kind)
	d.cloud_amt = 0.0
	d.spin = 0.002
	d.atmo = 0.8
	d.base_lights = 0.0
	giant_hd.show_planet(d)
	var m: ShaderMaterial = giant_hd.material
	m.set_shader_parameter("lights", 0.0)
	m.set_shader_parameter("ring_in", 50.0)
	m.set_shader_parameter("ring_out", 51.0)
	m.set_shader_parameter("tilt", 1.25)
	m.set_shader_parameter("body", 0.9)
	m.set_shader_parameter("fade", 0.82)   # a little nebula haze in front: reads as far away

func wrap_pos(p: Vector2, off: Vector2, size: Vector2) -> Vector2:
	return Vector2(fposmod(p.x - off.x, size.x), fposmod(p.y - off.y, size.y))

func _draw():
	if g.camera == null:
		return
	var vs := get_viewport_rect().size
	var cam: Vector2 = g.camera.position
	var motion := 0.4 if g.settings.get("motion", false) else 1.0
	# nebula shader: sized to the view, blocks match the pixel scale
	nebula.size = vs
	var win := Vector2(get_window().size)
	var k := maxf(1.0, win.y / maxf(1.0, vs.y))
	var m: ShaderMaterial = nebula.material
	m.set_shader_parameter("cam", cam * motion)
	m.set_shader_parameter("vs", win)
	m.set_shader_parameter("block", 3.0 * k)
	var tile := Vector2(1024, 1024)
	var far := cam * 0.02 * motion
	for s in stars_far:
		var p: Vector2 = wrap_pos(s[0], far, tile)
		if p.x < vs.x and p.y < vs.y:
			draw_rect(Rect2(p.floor(), Vector2.ONE), Color(s[2], 0.22 + 0.3 * float(s[1])))
	for i in range(galaxy_tex.size()):
		var gp = wrap_pos(Vector2(180 + i * 420, 120 + i * 260), cam * 0.012 * motion, Vector2(1400, 900))
		draw_texture_rect(galaxy_tex[i], Rect2(gp, Vector2(80, 80)), false, Color(1, 1, 1, 0.55))
	# the system's star: a soft stepped glow in the upper left
	var s: Dictionary = g.db.systems[sys_i]
	var sun := (Vector2(vs.x * 0.2, vs.y * 0.24) - cam * 0.004 * motion).floor()
	var photo_sun = g.photo.sun_screen() if g.get("photo") != null else null
	if photo_sun != null:
		sun = photo_sun      # photo mode places the sun (behind the planet for an eclipse)
	var v = g.get("voxel")
	if v == null:
		v = g.get("hd2d")
	var epic: bool = v == null or bool(v)
	sun_rect.visible = epic
	giant.visible = epic
	if epic:
		# huge and far: hangs off the upper right, barely drifts
		var gr := vs.y * 0.5
		var half := gr / 0.9
		var gc := (Vector2(vs.x * 1.0, vs.y * -0.08) - cam * 0.006 * motion).floor()
		giant.position = gc - Vector2(half, half)
		giant.size = Vector2(half, half) * 2.0
	if epic:
		sun_rect.size = vs
		var sm: ShaderMaterial = sun_rect.material
		sm.set_shader_parameter("centre", sun * k)
		sm.set_shader_parameter("radius", 24.0 * k)
		sm.set_shader_parameter("block", 2.0 * k)
		sm.set_shader_parameter("tint", Color(s.star).lerp(Color("#ffd9a0"), 0.35))
	else:
		for ring in [[26.0, 0.05], [16.0, 0.09], [9.0, 0.18]]:
			draw_circle(sun, ring[0], Color(Color(s.star), ring[1]))
		draw_circle(sun, 3.0, Color(s.star).lightened(0.6))
	# distant moon (HD planet renderer), drifting slowly across the sky
	moon_rect.visible = epic
	if epic:
		var ma = g.time * 0.01 + planet_i
		var mp := (Vector2(vs.x * (0.2 + 0.6 * fposmod(ma * 0.05, 1.0)), vs.y * 0.18) - cam * 0.035 * motion)
		mp = Vector2(fposmod(mp.x, vs.x + 140) - 70, fposmod(mp.y, vs.y + 140) - 70)
		var mh := 34.0 / 0.8
		moon_rect.position = mp - Vector2(mh, mh)
		moon_rect.size = Vector2(mh, mh) * 2.0
	var mid := cam * 0.07 * motion
	for st in stars_mid:
		var p: Vector2 = wrap_pos(st[0], mid, tile)
		if p.x < vs.x and p.y < vs.y:
			var tw := 0.5 + 0.5 * sin(g.time * (0.7 + float(st[1]) * 1.6) + float(st[1]) * 20.0)
			var sz := 7.0 if float(st[1]) > 0.7 else 4.5
			draw_texture_rect(star_tex, Rect2(p - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), false, Color(st[2], 0.45 + 0.5 * tw))
	# bright stars: soft cores with thin diffraction spikes that twinkle
	var near := cam * 0.12 * motion
	for st in stars_bright:
		var p: Vector2 = wrap_pos(st[0], near, tile)
		if p.x < vs.x and p.y < vs.y:
			var tw := 0.55 + 0.45 * sin(g.time * (0.5 + float(st[1])) + float(st[1]) * 40.0)
			var c: Color = st[2]
			var sz := 14.0 + tw * 8.0
			draw_texture_rect(star_tex, Rect2(p - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), false, Color(c.lightened(0.2), 0.75 + 0.25 * tw))
	var dp := cam * 0.3 * motion
	for d in dust:
		var p: Vector2 = wrap_pos(d, dp, tile)
		if p.x < vs.x and p.y < vs.y:
			draw_rect(Rect2(p, Vector2(1, 1)), Color(0.7, 0.65, 0.6, 0.22))
