extends RefCounted
## The light of the hour on open ground: warm in the morning and the evening,
## blue at night, the pools of the lamps on the ground. Outposts use it with
## their people's day (town_day.gd); in wild country (`scene.hours` on
## surface.gd) it is one of these. There is none on a contract, which keeps the
## light it is staged in: hour_at() says what time that would be, for the
## animals (homes.gd).

const Gen := preload("res://src/planets/surface_gen.gd")
const NightOps := preload("res://src/planets/night_ops.gd")
const T := 24.0
const DARK := Color(0.33, 0.39, 0.6)         # the ground at night
const DUSK := Color(1.1, 0.86, 0.7)          # ... and with the sun low
const GLOW := 1.5
const MOON := 0.16                           # out where no lamps are it never gets quite as dark
## What hour the light of a mission looks like (surface.gd MISSION_LOOKS).
const STAGED := {"fortress": 19.6, "settlement": 19.6, "camp": 20.0, "den": 18.8, "crash": 19.2, "bunker": 23.0}

var s
var sun := -1.0                   # 1 by day, 0 at night
var low := 0.0                    # the sun near the ground
var tick := 0.0

func _init(scene):
	s = scene
	pools(s)
	light()

## Wild country with nothing going on.
static func fits(scene) -> bool:
	return (scene.contract.is_empty() and scene.giant == null or at_home(scene)) and scene.street == null and scene.day == null and not scene.outpost_day \
		and not str(scene.map.kind) in ["city", "lair"] and str(scene.site.get("kind", "")) != "claim" and not scene.opts.has("site") and scene.g.get("routines") != null

func step(dt: float):
	tick -= dt
	if tick <= 0.0:
		tick = 0.25
		light()

func light():
	var k := lerpf(MOON, 1.0, sun_at(s.g.routines.hour()))
	if not moved(sun, k):
		return
	sun = k
	low = low_at(s.g.routines.hour())
	apply(s, sun, low)

static func moved(was: float, k: float) -> bool:
	return k != was and (absf(k - was) >= 0.008 or k <= MOON or k >= 1.0)

## Up at six, down at eight in the evening, warm for an hour or so on either side.
static func sun_at(h: float) -> float:
	return smoothstep(5.0, 7.5, h) * (1.0 - smoothstep(18.5, 21.0, h))

static func low_at(h: float) -> float:
	return 1.0 - absf(sun_at(h) * 2.0 - 1.0)

## A boss's home (careers/haunts.gd) has the real hour, whoever sent you.
static func at_home(scene) -> bool:
	return scene.get("contract") != null and scene.contract.get("hunt") is Dictionary and scene.contract.hunt.has("home")

static func hour_at(scene) -> float:
	if at_home(scene) and scene.g.get("routines") != null:
		return scene.g.routines.hour()
	if scene.get("contract") == null or (scene.contract as Dictionary).is_empty():
		# the animals ask before the scene has its `hours` or `day`
		return scene.g.routines.hour() if scene.site.get("wild", false) or scene.site.get("shops", false) else 10.0
	return 23.0 if NightOps.is_night(scene) else 6.4 if bool(scene.contract.get("dawn", false)) else float(STAGED.get(str(scene.map.kind), 10.0))

static func apply(s, k: float, low: float):
	var lk: Dictionary = s.look
	var airless := int(s.map.biome) == 1
	var night: Dictionary = NightOps.NIGHT
	var m: ShaderMaterial = s.vox.material
	m.set_shader_parameter("sun_power", lerpf(minf(0.36, float(lk.sun_power)), float(lk.sun_power), k))
	m.set_shader_parameter("sun_col", (night.sun_col as Color).lerp(lk.sun_col, k).lerp(Color(1.0, 0.62, 0.36), low * 0.6))
	m.set_shader_parameter("amb_col", dim((night.amb_col as Color) * 1.9, lk.amb_col).lerp(lk.amb_col, k))
	m.set_shader_parameter("fill_col", dim(night.fill_col, lk.fill_col).lerp(lk.fill_col, k))
	var c := DARK.lerp(Color.WHITE, k) * Color.WHITE.lerp(DUSK, low * 0.9)
	var tone := Vector3(c.r, c.g, c.b) if k < 1.0 else Vector3.ONE
	m.set_shader_parameter("picture_tone", tone)      # the plants (flora.gd)
	if s.tracks != null:
		s.tracks.material.set_shader_parameter("tone", tone)
	var ground: ShaderMaterial = s.terrain.liquid
	ground.set_shader_parameter("tone", tone)
	ground.set_shader_parameter("pools_k", (1.0 - k) * GLOW)
	var kd: Dictionary = s.Weather.info(str(s.wx.kind))
	if not kd.is_empty() and s.veil != null:      # a storm is as dark as the hour
		s.veil.material.set_shader_parameter("col", (kd.col as Color) * Color.WHITE.lerp(Color(0.24, 0.28, 0.42), 1.0 - k))
	if not airless:
		var sky: ShaderMaterial = s.sky.material
		sky.set_shader_parameter("zenith", dim(night.zenith, lk.zenith).lerp(lk.zenith, k))
		sky.set_shader_parameter("haze", dim(night.haze, lk.haze).lerp(lk.haze, k).lerp(Color(0.95, 0.5, 0.3), low * 0.45))
		sky.set_shader_parameter("range_col", dim(night.ranges, lk.ranges).lerp(lk.ranges, k))

## What is lit once and kept (the plants' sheet, the low plants in the ground) is
## lit for the day, and toned down with the ground.
static func full(m: ShaderMaterial, look: Dictionary):
	for k in ["sun_power", "sun_col", "amb_col", "fill_col"]:
		if look.has(k):
			m.set_shader_parameter(k, look[k])

## Night is never lighter than the place's own day.
static func dim(a: Color, b: Color) -> Color:
	return Color(minf(a.r, b.r), minf(a.g, b.g), minf(a.b, b.b), b.a)

## The pools of light on the ground, a texel a tile: made once, and the ground's
## shader (shaders/liquid.gdshader) turns them up as it gets dark.
static func pools(s):
	var img := Image.create(Gen.W, Gen.H, false, Image.FORMAT_RGB8)
	for l in s.map.lamps:
		_pour(s, img, l, 125.0, s.look.lamp)
	for q in s.map.get("marks", []):
		if q.has("light") and not q.has("sweep"):
			_pour(s, img, q.p, float(q.get("r", 160.0)), Color(str(q.light)))
	s.terrain.liquid.set_shader_parameter("pools", ImageTexture.create_from_image(img))
	s.terrain.liquid.set_shader_parameter("pools_size", Vector2(Gen.W, Gen.H) * T)

static func _pour(s, img: Image, p: Vector2, r: float, c: Color):
	p.y -= s.ground_lift(p) * s.vox.view_tan        # where the ground is drawn
	var a := Gen.tile_of(p - Vector2(r, r)).clamp(Vector2i.ZERO, Vector2i(Gen.W - 1, Gen.H - 1))
	var b := Gen.tile_of(p + Vector2(r, r)).clamp(Vector2i.ZERO, Vector2i(Gen.W - 1, Gen.H - 1))
	for y in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			var k := 1.0 - Vector2((x + 0.5) * T, (y + 0.5) * T).distance_to(p) / r
			if k > 0.0:
				var o := img.get_pixel(x, y)
				img.set_pixel(x, y, Color(maxf(o.r, c.r * k * k), maxf(o.g, c.g * k * k), maxf(o.b, c.b * k * k)))
