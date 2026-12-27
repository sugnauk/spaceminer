extends Node2D
## The current planet in world space, centred under the asteroid ring.
## It sits below the ring plane: it drifts with the camera at PARALLAX, so
## it moves slower than the rocks and reads as further away. Ring dust is
## drawn in the ring plane itself and thins out as the ring is cleared.
## Draws behind the world (show_behind_parent on the game node).

const P = preload("res://src/galaxy/planet_palettes.gd")
const SpaceSprites = preload("res://src/galaxy/space_sprites.gd")
## HD debris rocks (grey, tinted per planet when drawn), made once and shared.
static var rock_tex: Array = []
const ROCK_PX := 48               # sprite resolution; drawn at 10 to 22 world px
const PlanetHD = preload("res://src/galaxy/planet_hd.gd")
const GroundPlaces = preload("res://src/planets/ground_places.gd")
const RING_SHADER := preload("res://shaders/ring.gdshader")
const AURORA_SHADER := preload("res://shaders/aurora.gdshader")
## Lights over the pole, per kind of planet: how strong on a quiet day, the
## colour of their foot and of their top.
const AURORAS := {
	"magnetic": [1.0, Color("#7ac8ff"), Color("#d07aff")], "rogue": [0.85, Color("#58ffc4"), Color("#5a8aff")],
	"anomalous": [0.75, Color("#ff7ae0"), Color("#7ae0ff")], "gas": [0.7, Color("#7affd8"), Color("#8a6aff")],
	"crystalline": [0.6, Color("#ffb0f0"), Color("#9a8aff")], "frozen": [0.55, Color("#6affb0"), Color("#7a8aff")],
	"toxic": [0.4, Color("#d8ff6a"), Color("#4affb0")], "temperate": [0.38, Color("#5affa0"), Color("#b06aff")],
	"ocean": [0.38, Color("#5affc8"), Color("#8a6aff")], "volcanic": [0.3, Color("#ffb05a"), Color("#ff5a6a")],
	"metallic": [0.25, Color("#ffe0a0"), Color("#8ad0ff")], "desert": [0.16, Color("#ff9a7a"), Color("#c86aff")]}
const AURORA_QUAD := 1.24         # its quad, in planet radii
const PX := 2.0
const BODY := 0.88          # planet radius / planet quad half-size
const SIZE := 0.5           # planet radius as a fraction of the ring's centre-line radius
const PARALLAX := 0.15      # fraction of camera motion the planet follows (its depth)
const PLAY_SY := 0.8829     # cos(28 deg): the world's squash at the default play zoom
## How much of the globe the disc shows in flight (planet_hd.gdshader face_k): its
## middle, out to this share of its radius. By a station you only ever see the
## edge of the disc, and at the true limb everything there is a streak.
const FACE_K := 0.8
const RING_H := 1.2         # ring plane height above the planet centre, in planet radii
## Depth layers of decorative ring debris between the planet and the play
## plane: [parallax, count, brightness]. Deeper = slower, smaller, hazier.
const LAYERS := [[0.12, 900, 0.42], [0.06, 600, 0.62]]

var g
var planet_rect: ColorRect
var aurora: ColorRect
var ring_rect: ColorRect
var orbit: Node2D           # habitat / industrial rings around the planet
var debris: Node2D          # deep ring debris (parallax layers)
var debris_items: Array = []   # [layer, radius fraction, angle, tex index, spin]
var debris_tint: Array = []    # per tex index: mineral tint and drawn size
var debris_tex: Array = []
var planet_i := -1
var hd                      # PlanetHD: the HD look (baked atlases, smooth light)
var places                  # GroundPlaces: cities, bases and camps on the globe
var radius := 460.0

func _init(game):
	g = game
	show_behind_parent = true
	hd = PlanetHD.new()
	hd.name = "PlanetHD"
	add_child(hd)
	places = GroundPlaces.new(game)
	planet_rect = ColorRect.new()
	planet_rect.material = hd.material
	planet_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(planet_rect)
	aurora = ColorRect.new()
	aurora.material = ShaderMaterial.new()
	aurora.material.shader = AURORA_SHADER
	aurora.material.set_shader_parameter("shells", 7 if OS.has_feature("web") else 11)
	aurora.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(aurora)
	orbit = Node2D.new()
	orbit.name = "Orbit"
	orbit.draw.connect(_draw_orbit)
	add_child(orbit)
	debris = Node2D.new()
	debris.name = "RingDebris"
	debris.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	debris.draw.connect(_draw_debris)
	add_child(debris)
	ring_rect = ColorRect.new()
	ring_rect.material = ShaderMaterial.new()
	ring_rect.material.shader = RING_SHADER
	ring_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ring_rect)

var ring_c := Vector2.ZERO

## Where the planet appears: its true centre pulled toward the camera by its
## depth below the ring plane (perspective parallax). In play the camera
## steepens as you zoom in, which squashes the world's height but not the
## round planet, so the planet used to slide down over your ship; its
## on-screen distance from the camera is kept at the default view's instead.
## The orbital view (tilt 1) and photo mode use the true squash.
func centre() -> Vector2:
	var cam: Vector2 = g.camera.position if g.camera else Vector2.ZERO
	var f: float = PARALLAX * motion() * (1.0 - g.tilt)
	var c: Vector2 = ring_c * (1.0 - f) + cam * f
	var sy: float = g.tilt_sy()
	if g.photo != null and g.photo.sy_override > 0.0:
		return c
	var ref: float = lerpf(PLAY_SY if g.voxel else 1.0, sy, g.tilt)
	c.y = cam.y + (c.y - cam.y) * ref / maxf(sy, 0.01)
	return c

## How far the globe is tilted toward you (radians) at orbital tilt t. It
## holds still while you zoom in play, so its lands stay under the landing
## sites (planets/site_beacons.gd).
func look_tilt(t := -1.0) -> float:
	if t < 0.0:
		if g.photo != null and g.photo.sy_override > 0.0:
			return acos(clampf(g.photo.sy_override, 0.0, 1.0))
		t = g.tilt
	return acos(lerpf(PLAY_SY if g.voxel else 1.0, g.TILT_K, t))

## face_k at orbital tilt t: seen whole from orbit, the globe has its true limb.
func face_k(t := -1.0) -> float:
	return lerpf(FACE_K, 1.0, smoothstep(0.0, 1.0, g.tilt if t < 0.0 else t))

func motion() -> float:
	return 0.5 if g.settings.get("motion", false) else 1.0

func set_planet(i: int):
	planet_i = i
	var p: Dictionary = g.db.planets[i]
	var rg: Dictionary = g.rocks.ring(i)
	ring_c = rg.c
	var R := float(p.radius)
	radius = roundf(float(rg.r) * SIZE / PX) * PX
	var half := roundf(radius / BODY / PX) * PX
	planet_rect.size = Vector2(half, half) * 2.0
	var look: Dictionary = PlanetHD.describe(p)
	hd.show_planet(look)
	var am: ShaderMaterial = aurora.material
	aurora.size = Vector2(radius, radius) * 2.0 * AURORA_QUAD
	am.set_shader_parameter("body", 1.0 / AURORA_QUAD)
	am.set_shader_parameter("pose", look.pose)
	var al: Array = AURORAS.get(str(p.type), AURORAS.temperate)
	am.set_shader_parameter("low", al[1])
	am.set_shader_parameter("high", al[2])
	var hm: ShaderMaterial = hd.material
	hm.set_shader_parameter("body", radius / half)
	hm.set_shader_parameter("ring_in", float(rg["in"]) / radius)
	hm.set_shader_parameter("ring_out", float(rg.out) / radius)
	hm.set_shader_parameter("ring_h", RING_H)
	hm.set_shader_parameter("ring_seed", float(int(p.seed) % 61))
	build_debris(p, i)
	# ring dust: tinted by the planet's dominant mineral tones
	var rh := roundf((float(rg.out) + 120.0) / PX) * PX
	ring_rect.size = Vector2(rh, rh) * 2.0
	ring_rect.position = rg.c - Vector2(rh, rh)
	var rm: ShaderMaterial = ring_rect.material
	rm.set_shader_parameter("r_in", float(rg["in"]))
	rm.set_shader_parameter("r_out", float(rg.out))
	rm.set_shader_parameter("half_size", rh)
	rm.set_shader_parameter("seed", float(int(p.seed) % 61))
	var dust := Color("#b9aa94")
	var res: Array = p.get("resources", [])
	if not res.is_empty():
		dust = Color(g.db.res(int(res[0])).color).lerp(Color("#c8bca8"), 0.55)
	rm.set_shader_parameter("tint", dust)

func step():
	var wi := int(g.S.current)
	if wi != planet_i:
		set_planet(wi)
	var c := centre().round()
	# the world is squashed in the orbital view; the planet stays round
	var sy: float = g.tilt_sy()
	planet_rect.scale = Vector2(1.0, 1.0 / sy)
	planet_rect.position = Vector2(c.x - planet_rect.size.x / 2.0, c.y - planet_rect.size.y / 2.0 / sy)
	var pm0: ShaderMaterial = planet_rect.material
	pm0.set_shader_parameter("tilt", look_tilt())
	pm0.set_shader_parameter("face_k", face_k())
	step_aurora(c, sy)
	var rm0: ShaderMaterial = ring_rect.material
	rm0.set_shader_parameter("sy", sy)
	rm0.set_shader_parameter("occ_r", radius)
	# a planet's look is its fixed default (v0.71), not how much is mined
	var dev: float = g.rocks.development(wi)
	var pm: ShaderMaterial = planet_rect.material
	pm.set_shader_parameter("lights", clampf((dev - 0.05) * 1.25, 0.0, 1.0))
	ring_rect.material.set_shader_parameter("clear", 0.0)
	pm.set_shader_parameter("clear", dev)
	places.step()
	orbit.queue_redraw()
	debris.queue_redraw()

## The lights over the pole: faint on a quiet day, and up to a storm when a
## flare of the star gets here (space_weather.gd).
func step_aurora(c: Vector2, sy: float):
	var sky: Dictionary = g.bg.row if g.get("bg") != null else {}
	var storm: float = g.bg.weather.aurora() if not sky.is_empty() else 0.0
	var al: Array = AURORAS.get(str(g.db.planets[planet_i].type), AURORAS.temperate)
	var k: float = al[0] * float(sky.get("lights", 1.0))
	k = k * (0.55 + 0.12 * sin(g.time * 0.21)) + storm * (0.45 + 0.75 * k)
	aurora.visible = k > 0.03 and planet_rect.visible
	if not aurora.visible:
		return
	aurora.scale = Vector2(1.0, 1.0 / sy)
	aurora.position = Vector2(c.x - aurora.size.x / 2.0, c.y - aurora.size.y / 2.0 / sy)
	var am: ShaderMaterial = aurora.material
	am.set_shader_parameter("power", k)
	am.set_shader_parameter("storm", storm)
	am.set_shader_parameter("clock", g.time if not g.settings.get("motion", false) else g.time * 0.2)
	am.set_shader_parameter("tilt", look_tilt())
	am.set_shader_parameter("face_k", face_k())
	am.set_shader_parameter("light_dir", hd.material.get_shader_parameter("light_dir") if hd.material.get_shader_parameter("light_dir") != null else Vector3(-0.55, -0.6, 0.58))

## Orbital habitat ring (planet cleared) and the industrial ring megastructure,
## both circling the planet at its depth.
func _draw_orbit():
	var c := centre().round()
	var wi := planet_i
	if wi < 0:
		return
	if g.S.worlds[wi].done:
		var n := 48
		var rr := radius * 1.16
		orbit.draw_arc(c, rr, 0, TAU, 96, Color(0.62, 0.7, 0.8, 0.35), 2.0)
		for k in range(n):
			var a: float = k * TAU / n + g.time * 0.015
			var q := (c + Vector2.from_angle(a) * rr).round()
			orbit.draw_rect(Rect2(q - Vector2(3, 3), Vector2(6, 6)), Color("#9fb3c8"))
			orbit.draw_rect(Rect2(q - Vector2(3, 3), Vector2(6, 2)), Color("#d6e6ee"))
			if (k + int(g.time * 2)) % 6 == 0:
				orbit.draw_rect(Rect2(q - Vector2(1, 1), Vector2(2, 2)), Color("#ffe08a"))
	if g.colonies.crowned(wi, "industrial_ring"):
		var frac := 1.0
		var segs := 64
		var rr2 := radius * 1.28
		for k in range(int(segs * frac)):
			var a := k * TAU / segs
			var q := (c + Vector2.from_angle(a) * rr2).round()
			orbit.draw_rect(Rect2(q - Vector2(4, 4), Vector2(8, 8)), Color("#8a7a5a"))
			orbit.draw_rect(Rect2(q - Vector2(4, 4), Vector2(8, 3)), Color("#d0b080"))

## Decorative debris: small rocks in the planet's tones, deeper in the ring
## than the play plane. Purely visual; it holds no ore and never changes.
func build_debris(p: Dictionary, wi: int):
	debris_tex.clear()
	debris_tint.clear()
	debris_items.clear()
	if rock_tex.is_empty():
		for k in range(6):
			rock_tex.append(SpaceSprites.rock(4100 + k * 13, ROCK_PX, Color(0.62, 0.6, 0.58), Color(0.85, 0.85, 0.9)))
	var rng := RandomNumberGenerator.new()
	rng.seed = int(p.seed) + 515
	var res: Array = p.get("resources", [0])
	for k in range(10):
		var t := int(res[k % res.size()])
		var rd: Dictionary = g.db.res(t)
		debris_tex.append(rock_tex[k % rock_tex.size()])
		debris_tint.append([Color(rd.color).lerp(Color(0.8, 0.78, 0.75), 0.55), float(P.ROCK_SIZES[k % 4])])
	for li in range(LAYERS.size()):
		for k in range(int(LAYERS[li][1])):
			var rf := rng.randf()
			debris_items.append([li, rf, rng.randf() * TAU, rng.randi() % debris_tex.size(), rng.randf() * TAU])
	# grouped by layer, then texture: same-texture quads in a row batch into
	# one draw call (their order inside a layer cannot be seen)
	debris_items.sort_custom(func(a, b): return a[0] < b[0] or (a[0] == b[0] and a[3] < b[3]))

var debris_turn := 0

func _draw_debris():
	if debris_items.is_empty() or g.camera == null:
		return
	var rg: Dictionary = g.rocks.ring(planet_i)
	var cam: Vector2 = g.camera.position
	var vs: Vector2 = g.view_world()
	var view := Rect2(cam - vs / 2.0, vs).grow(40)
	var t: float = g.time
	var fade: float = 1.0 - g.tilt
	if fade <= 0.02:
		return
	var mo: float = motion()
	# the specks crawl round the ring (under 10 units a second): each works out
	# where it is every 4th frame, and only the camera's part every frame
	debris_turn = (debris_turn + 1) % 4
	var turn := debris_turn
	for it in debris_items:
		turn += 1
		var L: Array = LAYERS[it[0]]
		var f: float = L[0] * mo
		if it.size() < 7:
			# ring radius and orbit rate never change for a planet: worked out once
			var dd: float = lerpf(float(rg["in"]), float(rg.out), float(it[1]))
			it.append(dd)
			it.append(18.0 * sqrt(1150.0 / dd) / dd)
			it.append(rg.c + Vector2.from_angle(float(it[2]) + t * float(it[6])) * dd)
		elif turn & 3 == 0:
			it[7] = rg.c + Vector2.from_angle(float(it[2]) + t * float(it[6])) * float(it[5])
		var pr: Vector2 = it[7]
		if not view.has_point(pr * (1.0 - f) + cam * f):
			continue
		var tx: Texture2D = debris_tex[it[3]]
		var ti: Array = debris_tint[it[3]]
		var b: float = L[2]
		var tc: Color = ti[0]
		var haze := Color(tc.r * b * 0.92, tc.g * b * 0.95, tc.b * b * 1.1, fade)
		var sz: float = ti[1]
		debris.draw_set_transform(pr * (1.0 - f) + cam * f, float(it[4]) + t * 0.1, Vector2.ONE)
		debris.draw_texture_rect(tx, Rect2(-sz * 0.5, -sz * 0.5, sz, sz), false, haze)
	debris.draw_set_transform(Vector2.ZERO)
