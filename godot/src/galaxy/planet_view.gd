extends Node2D
## The current planet in world space, centred under the asteroid ring.
## It sits below the ring plane: it drifts with the camera at PARALLAX, so
## it moves slower than the rocks and reads as further away. Ring dust is
## drawn in the ring plane itself and thins out as the ring is cleared.
## Draws behind the world (show_behind_parent on the game node).

const P = preload("res://src/galaxy/procgen.gd")
const SpaceSprites = preload("res://src/galaxy/space_sprites.gd")
## HD debris rocks (grey, tinted per planet when drawn), made once and shared.
static var rock_tex: Array = []
const ROCK_PX := 48               # sprite resolution; drawn at 10 to 22 world px
const PlanetHD = preload("res://src/galaxy/planet_hd.gd")
const PLANET_SHADER_CLASSIC := preload("res://shaders/planet_classic.gdshader")
const RING_SHADER := preload("res://shaders/ring.gdshader")
const PX := 2.0
const BODY := 0.88          # planet radius / planet quad half-size
const SIZE := 0.5           # planet radius as a fraction of the ring's centre-line radius
const PARALLAX := 0.15      # fraction of camera motion the planet follows (its depth)
const RING_H := 1.2         # ring plane height above the planet centre, in planet radii
## Depth layers of decorative ring debris between the planet and the play
## plane: [parallax, count, brightness]. Deeper = slower, smaller, hazier.
const LAYERS := [[0.12, 900, 0.42], [0.06, 600, 0.62]]

var g
var planet_rect: ColorRect
var ring_rect: ColorRect
var orbit: Node2D           # habitat / industrial rings around the planet
var debris: Node2D          # deep ring debris (parallax layers)
var debris_items: Array = []   # [layer, radius fraction, angle, tex index, spin]
var debris_tint: Array = []    # per tex index: mineral tint and drawn size
var debris_tex: Array = []
var planet_i := -1
var hd                      # PlanetHD: the HD look (baked atlases, smooth light)
var classic_mat: ShaderMaterial   # the original pixel-art planet, for Classic graphics
var radius := 460.0

## Shader settings per planet type: kind, palette keys, extras.
const KINDS := {"temperate": 0, "ocean": 0, "volcanic": 1, "frozen": 2, "gas": 3, "toxic": 3,
	"crystalline": 4, "metallic": 4, "anomalous": 5, "desert": 6, "rogue": 7, "magnetic": 7}

func _init(game):
	g = game
	show_behind_parent = true
	hd = PlanetHD.new()
	hd.name = "PlanetHD"
	add_child(hd)
	classic_mat = ShaderMaterial.new()
	classic_mat.shader = PLANET_SHADER_CLASSIC
	planet_rect = ColorRect.new()
	planet_rect.material = hd.material
	planet_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(planet_rect)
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
## depth below the ring plane (perspective parallax).
func centre() -> Vector2:
	var cam: Vector2 = g.camera.position if g.camera else Vector2.ZERO
	var f: float = PARALLAX * motion() * (1.0 - g.tilt)
	return ring_c * (1.0 - f) + cam * f

func motion() -> float:
	return 0.5 if g.settings.get("motion", false) else 1.0

## The HD planet is the normal look; the Classic graphics setting keeps the
## original pixel-art planet.
func hd_look() -> bool:
	var v = g.get("voxel")
	if v == null:
		v = g.get("hd2d")
	return v == null or bool(v)

func set_planet(i: int):
	planet_i = i
	var use_hd: bool = hd_look()
	var want: ShaderMaterial = hd.material if use_hd else classic_mat
	if planet_rect.material != want:
		planet_rect.material = want
	var p: Dictionary = g.db.planets[i]
	var rg: Dictionary = g.rocks.ring(i)
	ring_c = rg.c
	var R := float(p.radius)
	radius = roundf(float(rg.r) * SIZE / PX) * PX
	var half := roundf(radius / BODY / PX) * PX
	planet_rect.size = Vector2(half, half) * 2.0
	if use_hd:
		hd.show_planet(PlanetHD.describe(p))
		var hm: ShaderMaterial = hd.material
		hm.set_shader_parameter("body", radius / half)
		hm.set_shader_parameter("ring_in", float(rg["in"]) / radius)
		hm.set_shader_parameter("ring_out", float(rg.out) / radius)
		hm.set_shader_parameter("ring_h", RING_H)
		hm.set_shader_parameter("ring_seed", float(int(p.seed) % 61))
	var m: ShaderMaterial = classic_mat
	m.set_shader_parameter("res", half * 2.0 / PX)
	m.set_shader_parameter("body", radius / half)
	m.set_shader_parameter("seed", float(int(p.seed) % 97) * 1.37)
	m.set_shader_parameter("spin", 0.004 + float(int(p.seed) % 5) * 0.001)
	var kind: String = p.type
	var pal: Dictionary = P.PLANET_PALETTES.get(kind, P.PLANET_PALETTES["temperate"])
	var tint := Color(p.color)
	var cols: Array = []
	var hi := Color(pal.get("rim", "#ffffff"))
	var cloud := Color(pal.get("cloud", "#ffffff"))
	var cloud_amt := 0.0
	var sea := 0.5
	var edge := 0.0
	match kind:
		"temperate", "ocean":
			cols = [pal.deep, pal.sea, pal.shore] + pal.land + [pal.ice]
			sea = 0.5 if kind == "temperate" else 0.57
			cloud_amt = 0.42
		"volcanic":
			cols = pal.crust + [pal.lava[0], pal.lava[2]]
			hi = Color(pal.lava[1])
			cloud_amt = 0.18
		"frozen":
			cols = pal.ice + [pal.crack]
			cloud_amt = 0.2
		"gas":
			cols = pal.bands.duplicate()
			hi = Color(pal.storm)
		"toxic":
			cols = pal.bands.duplicate()
			hi = Color(pal.bands[4])
			cloud_amt = 0.3
		"crystalline":
			cols = pal.facets.duplicate()
			hi = Color(pal.glow[0])
			edge = 1.0
		"metallic":
			cols = pal.plates.duplicate()
		"anomalous":
			cols = pal.swirl.duplicate()
			hi = Color(pal.glow[1])
		"desert":
			cols = pal.dunes.duplicate()
			cloud_amt = 0.12
		_:
			cols = pal.crust + pal.aurora.slice(0, 2)
			hi = Color(pal.aurora[0])
	var packed := PackedColorArray()
	for c in cols:
		packed.append(Color(c).lerp(tint, 0.12))
	while packed.size() < 8:
		packed.append(packed[packed.size() - 1])
	m.set_shader_parameter("pal", packed)
	m.set_shader_parameter("kind", int(KINDS.get(kind, 0)))
	m.set_shader_parameter("hi", hi)
	m.set_shader_parameter("cloud", cloud)
	m.set_shader_parameter("rim", Color(pal.get("rim", "#9fd0ff")))
	m.set_shader_parameter("cloud_amt", cloud_amt)
	m.set_shader_parameter("sea", sea)
	m.set_shader_parameter("edge_glow", edge)
	m.set_shader_parameter("ring_in", float(rg["in"]) / radius)
	m.set_shader_parameter("ring_out", float(rg.out) / radius)
	m.set_shader_parameter("ring_h", RING_H)
	m.set_shader_parameter("ring_seed", float(int(p.seed) % 61))
	m.set_shader_parameter("relief", 0.25 if kind in ["gas", "toxic"] else 0.7)
	m.set_shader_parameter("base_lights", 0.35 if kind in ["temperate", "ocean"] else 0.0)
	m.set_shader_parameter("atmo", 0.35 if kind in ["rogue", "metallic", "crystalline"] else 1.0)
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
	if wi != planet_i or hd_look() != (planet_rect.material == hd.material):
		set_planet(wi)
	var c := centre().round()
	# the world is squashed in the orbital view; the planet stays round
	var sy: float = g.tilt_sy()
	planet_rect.scale = Vector2(1.0, 1.0 / sy)
	planet_rect.position = Vector2(c.x - planet_rect.size.x / 2.0, c.y - planet_rect.size.y / 2.0 / sy)
	var pm0: ShaderMaterial = planet_rect.material
	pm0.set_shader_parameter("tilt", acos(clampf(sy, 0.0, 1.0)))
	var rm0: ShaderMaterial = ring_rect.material
	rm0.set_shader_parameter("sy", sy)
	rm0.set_shader_parameter("occ_r", radius)
	var clear: float = g.rocks.clearance(wi)
	var pm: ShaderMaterial = planet_rect.material
	pm.set_shader_parameter("lights", clampf((clear - 0.05) * 1.25, 0.0, 1.0))
	ring_rect.material.set_shader_parameter("clear", clear)
	pm.set_shader_parameter("clear", clear)
	orbit.queue_redraw()
	debris.queue_redraw()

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
	var ring: Dictionary = g.S.mega.get("industrial_ring", {})
	if not ring.is_empty() and int(ring.planet) == wi:
		var stages: int = g.db.mega_by_key["industrial_ring"].stages.size()
		var frac := float(ring.stage) / stages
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

func _draw_debris():
	if debris_items.is_empty() or g.camera == null:
		return
	var rg: Dictionary = g.rocks.ring(planet_i)
	var cam: Vector2 = g.camera.position
	var vs: Vector2 = get_viewport_rect().size / g.zoom / Vector2(1.0, g.tilt_sy())
	var view := Rect2(cam - vs / 2.0, vs).grow(40)
	var t: float = g.time
	var fade: float = (1.0 - g.rocks.clearance(planet_i) * 0.7) * (1.0 - g.tilt)
	if fade <= 0.02:
		return
	var mo: float = motion()
	for it in debris_items:
		var L: Array = LAYERS[it[0]]
		var f: float = L[0] * mo
		if it.size() < 7:
			# ring radius and orbit rate never change for a planet: worked out once
			var dd: float = lerpf(float(rg["in"]), float(rg.out), float(it[1]))
			it.append(dd)
			it.append(18.0 * sqrt(1150.0 / dd) / dd)
		var d: float = it[5]
		var om: float = it[6]
		var pr: Vector2 = rg.c + Vector2.from_angle(float(it[2]) + t * om) * d
		var pos := (pr * (1.0 - f) + cam * f).round()
		if not view.has_point(pos):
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
