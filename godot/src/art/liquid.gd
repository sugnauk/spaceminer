extends RefCounted
## Water and every other liquid. The look (ripples, foam, sparkle, crusts,
## bubbles) is in shaders/liquid.gdshaderinc; this is what feeds it.
##
## Three ways a liquid is drawn:
##   * in a model (fountain, pond, tank): paint it with a liq_* material
##     (art/voxel/pipeline/voxlib.py LIQUIDS). voxel.gdshader does the rest,
##     and mirrors the model's own reeds and spires in it.
##   * in open ground (rivers, streams, puddles): terrain_gen.gdshader puts
##     material 224 + kind there, the bake marks it (Baked.liquid = 1) and
##     liquid.gdshader draws it live over the picture.
##   * in the baked floors of stations and sites (liq_* materials in a channel
##     model): Baked.liquid = 2; it only runs, in the model's colours.
##
## One instance per ground scene (surface.gd `water`) keeps the mirror layer:
## what stands on the banks, drawn once more at a third of the size, every
## other frame, only while there is water in view. Visual only.

const Voxel := preload("res://src/art/voxel.gd")
const Gen := preload("res://src/planets/surface_gen.gd")
const SHADER := preload("res://shaders/liquid.gdshader")

enum {WATER, RIVER, MURK, ACID, LIT, LAVA, ICE, VIOLET, COOLANT, PUDDLE}
const ROW0 := 224                # palette row of WATER (voxlib.LIQ0)
## What runs in a stream, by the palette row its bed was given in
## planets/wild_depth.gd BED or biomes.gd; any other bed is dry.
const OF_BED := {28: WATER, 43: WATER, 66: MURK, 51: ACID, 53: LIT, 49: LAVA, 83: ICE, 96: VIOLET}
const GLOWS := [ACID, LIT, LAVA, VIOLET]
const SMALL := 3.0               # the mirror layer is this many times smaller than the screen
const FINE := 0.75                # one of the water's own voxels (world units): a pixel of the layer below
const REACH := 4                 # tiles back from the bank that still show in the water
const HEADROOM := 150.0          # world units above the view the layer covers
const FLOW := 12.5               # world units a second the plain stream runs east (liq_sheets)
const RUN := [1.0, 0.7, 0.3, 0.45, 0.7, 0.22, 0.0, 0.35, 1.2, 0.0]     # LIQ_PRM: how fast each kind runs
const WAVES := 28                # wave makers at once (the shader's splash array)
const MOST := 48                 # things mirrored at once

static var _floor: ShaderMaterial

## The one material of every baked floor with a channel in it.
static func floor_material() -> ShaderMaterial:
	if _floor == null:
		_floor = ShaderMaterial.new()
		_floor.shader = SHADER
	return _floor

## The liquid in this map's streams, or -1 when they are dry.
static func stream_kind(map: Dictionary) -> int:
	if not map.has("nat"):
		return -1
	var bed: Array = Gen.wild_depth().BED.get(str(map.get("style", "")), [9]) if not map.get("land", {}).has("bed") else map.land.bed
	return int(OF_BED.get(int(bed[0]), -1))

var sc                           # the ground scene (planets/surface.gd)
var mat: ShaderMaterial          # every ground chunk's
var kind := -1                   # what runs in the streams
var wet := PackedByteArray()     # per tile: 1 = open liquid
var vp: SubViewport
var layer                        # the mirror layer's Voxel
var picks: Array = []            # this frame's draws for it
var deep: SubViewport            # what swims under the surface, a pixel a voxel of the water
var deep_layer                   # its Voxel
var swim: Array = []             # this frame's swimmers (sink)
var seen := false                # water in view
var tick := 0
var stones: Array = []           # in the streams: [pos, radius]
var near: Array = []             # those in view
var count := 0                   # dev stats

func _init(scene):
	sc = scene
	mat = ShaderMaterial.new()
	mat.shader = SHADER
	kind = stream_kind(sc.map)
	var any := false
	wet.resize(Gen.W * Gen.H)
	for i in range(wet.size()):
		if int(sc.map.surf[i]) == 7 or (kind >= 0 and int(sc.map.nat[i]) == Gen.NAT_GULLY):
			wet[i] = 1
			any = true
	var city: bool = str(sc.map.kind) == "city"
	var zen: Color = sc.look.zenith
	var haze: Color = sc.look.haze
	mat.set_shader_parameter("sky", zen.lerp(haze, 0.35 if city else 0.6))
	mat.set_shader_parameter("cloud", haze)
	mat.set_shader_parameter("neon", 0.9 if city else 0.0)
	mat.set_shader_parameter("crust", city)
	mat.set_shader_parameter("bank", (9.0 if city else 5.0) * 1.5 * tan(deg_to_rad(sc.VIEW_DEG)))
	if not any:
		wet = PackedByteArray()
	elif kind >= 0 and kind != ICE and kind != LAVA:
		_find_stones()

## h21 of terrain_gen.gdshader, which strews the stones.
static func _h21(p: Vector2, sd: float) -> float:
	var x := fposmod(p.x * 0.1031 + sd * 0.0137, 1.0)
	var y := fposmod(p.y * 0.1031 + sd * 0.0137, 1.0)
	var k := x * (y + 33.33) + y * (x + 33.33) + x * (x + 33.33)
	return fposmod((x + y + 2.0 * k) * (x + k), 1.0)

## Where terrain_gen.gdshader stands stones in the stream (cells of 9 of its
## units, 1.5 world units each).
func _find_stones():
	var sd := float(int(sc.map.get("seed", 1)) % 9973)
	var seen_c := {}
	for i in range(wet.size()):
		if wet[i] == 0:
			continue
		var t := Vector2(i % Gen.W, i / Gen.W) * 16.0
		for cy in range(int(t.y / 9.0), int((t.y + 15.0) / 9.0) + 1):
			for cx in range(int(t.x / 9.0), int((t.x + 15.0) / 9.0) + 1):
				var c := Vector2(cx, cy)
				if seen_c.has(c):
					continue
				seen_c[c] = true
				if _h21(c + Vector2.ONE, sd) >= 0.13:
					continue
				var p := (c + Vector2(0.3, 0.3) + 0.4 * Vector2(_h21(c + Vector2(2, 2), sd), _h21(c + Vector2(6, 6), sd))) * 9.0 * 1.5
				if at(p):
					stones.append([p, (1.4 + 1.8 * _h21(c + Vector2(4, 4), sd)) * 1.5])

## How fast something moving at v goes through water that runs at flow, as a
## share of the waves' speed. It never catches its own waves up: they would
## pile into one line.
static func doppler(v: Vector2, flow: float) -> Vector2:
	var u := v - Vector2(flow, 0)
	return u * 0.85 / (u.length() + 22.0)

## Is p standing in it?
func at(p: Vector2) -> bool:
	if wet.is_empty():
		return false
	var t := Gen.tile_of(p)
	if sc.map.has("span") and sc.map.span.has(t.y * Gen.W + t.x):
		return false              # over it, on a bridge
	return t.x >= 0 and t.y >= 0 and t.x < Gen.W and t.y < Gen.H and wet[t.y * Gen.W + t.x] == 1

## Where the water that mirrors something at p begins (world y), or INF: the
## bank south of it, or for something in the water the bank behind it.
func bank_of(p: Vector2) -> float:
	var t := Gen.tile_of(p)
	if t.x < 0 or t.x >= Gen.W or t.y < 0 or t.y >= Gen.H:
		return INF
	var inset := 8.0 if kind >= 0 else 0.0         # a stream's banks lean in over its outer tiles
	if wet[t.y * Gen.W + t.x] == 1:
		for y in range(t.y, maxi(-1, t.y - 14), -1):
			if wet[y * Gen.W + t.x] == 0:
				return (y + 1) * Gen.T + inset
		return INF
	for y in range(t.y + 1, mini(Gen.H, t.y + REACH + 1)):
		if wet[y * Gen.W + t.x] == 1:
			return y * Gen.T + inset
	return INF

func _in_view() -> bool:
	var a := Gen.tile_of(sc.view_rect.position)
	var b := Gen.tile_of(sc.view_rect.end) + Vector2i(1, 4)
	for y in range(maxi(0, a.y), mini(Gen.H, b.y)):
		for x in range(maxi(0, a.x), mini(Gen.W, b.x)):
			if wet[y * Gen.W + x] == 1:
				return true
	return false

## Draw this under the surface, not on it (the arguments of Voxel.put). Call it
## from the scene's draw.
func sink(name: String, pos: Vector2, angle: float, scale: float, lift: float):
	if wet.is_empty():
		return                        # a dry bed
	swim.append([name, pos, angle, scale, Color(0, 0, 0, 1), lift])

## Once a frame, after the camera moved.
func step(dt: float):
	if wet.is_empty():
		return
	swim = []
	if tick % 8 == 0:
		seen = _in_view()
		if seen and vp == null:
			_build()
	tick += 1
	# the layer is redrawn every other frame; it lies fixed in the world, so
	# the camera can move on between
	var fresh: bool = seen and tick % 2 == 1
	sc.vox.mirrored = _pick if fresh else Callable()
	mat.set_shader_parameter("mirror_k", 1.0 if seen else 0.0)
	mat.set_shader_parameter("dance", 0.7 if seen and kind != ICE and kind != LAVA else 0.0)
	if not seen:
		if vp != null:
			vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		if deep != null:
			deep.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	_wade(dt)
	if not fresh:
		return
	var r: Rect2 = sc.view_rect
	r.position.y -= HEADROOM
	r.size.y += HEADROOM
	var k: Vector2 = sc.world.scale / SMALL
	vp.size = Vector2i((r.size * k).ceil()).max(Vector2i(8, 8))
	layer.scale = k
	layer.position = -r.position * k
	layer.view_tan = sc.vox.view_tan
	mat.set_shader_parameter("mirror_rect", Vector4(r.position.x, r.position.y, float(vp.size.x) / k.x, float(vp.size.y) / k.y))

## The layer of what swims: only there once something does.
func _dive():
	mat.set_shader_parameter("deep_k", 0.0 if swim.is_empty() else 1.0)
	if swim.is_empty():
		return
	if deep == null:
		deep = SubViewport.new()
		deep.transparent_bg = true
		deep.disable_3d = true
		sc.add_child(deep)
		deep_layer = Voxel.new(null)
		deep_layer.show_behind_parent = false
		deep_layer.sprites = sc.vox.sprites
		deep_layer.material = sc.vox.material.duplicate()
		deep_layer.material.set_shader_parameter("xray_k", 0.0)
		deep_layer.draw_fn = func(v):
			for s in swim:
				v.put(s[0], s[1], s[2], s[3], s[4], s[5])
		deep.add_child(deep_layer)
		mat.set_shader_parameter("deep", deep.get_texture())
	var r: Rect2 = sc.view_rect.grow(12.0)
	r.position = (r.position / FINE).floor() * FINE       # texels lie on the water's own voxels
	deep.size = Vector2i((r.size / FINE).ceil()).max(Vector2i(8, 8))
	deep_layer.scale = Vector2.ONE / FINE
	deep_layer.position = -r.position / FINE
	deep_layer.view_tan = sc.vox.view_tan
	mat.set_shader_parameter("deep_rect", Vector4(r.position.x, r.position.y, deep.size.x * FINE, deep.size.y * FINE))
	deep.render_target_update_mode = SubViewport.UPDATE_ONCE
	deep_layer.queue_redraw()

func _build():
	vp = SubViewport.new()
	vp.transparent_bg = true
	vp.disable_3d = true
	sc.add_child(vp)
	layer = Voxel.new(null)
	layer.show_behind_parent = false
	layer.sprites = sc.vox.sprites
	layer.material = sc.vox.material.duplicate()
	layer.material.set_shader_parameter("xray_k", 0.0)
	layer.draw_fn = func(v):
		v.lights = sc.vox.lights.duplicate()
		v.queue = picks
		picks = []
	vp.add_child(layer)
	mat.set_shader_parameter("mirror", vp.get_texture())

## The scene's draws this frame: keep what stands by the water, moved to
## where the shader looks for it. It folds the picture over at the bank, so
## something further back is that much lower in the water.
func _pick(queue: Array):
	_dive()
	picks = []
	for q in queue:
		var pic: bool = q[2] is Rect2
		var at_p := Vector2(q[2].get_center().x if pic else q[2].x, q[0])
		if not sc.view_rect.grow(130.0).has_point(at_p):
			continue
		if not pic and float(q[6]) * Voxel.VOXEL * float(q[4]) < 20.0 and at(at_p):
			continue                  # lilies lie flat on it
		var edge := bank_of(at_p)
		if edge == INF:
			continue
		var e: Array = q.duplicate()
		var by := Vector2(0, 2.0 * (edge - at_p.y))
		if pic:
			e[2] = Rect2(q[2].position + by, q[2].size)
		else:
			e[2] = q[2] + by
		picks.append(e)
		if picks.size() >= MOST:
			break
	count = picks.size()
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	layer.queue_redraw()

## Rings round whoever wades through it, and round the stones a stream runs
## past: closer together ahead of who walks (or upstream), wider behind.
func _wade(dt: float):
	var out := PackedVector4Array()
	var ms := PackedVector2Array()
	if kind != ICE:
		var who: Array = [sc.player]
		who.append_array(sc.enemies)
		who.append_array(sc.npcs)
		who.append_array(sc.allies)
		for e in who:
			if out.size() >= 8:
				break
			if e.get("dead", false) or not at(e.p):
				e.erase("wet_p")
				continue
			var step_v: Vector2 = (e.p - e.get("wet_p", e.p)) / maxf(dt, 0.001)
			var k: float = e.get("wet_k", 0.0)
			k = move_toward(k, 1.0 if step_v.length() > 3.0 else 0.12, dt * 3.0)
			var v: Vector2 = (e.get("wet_v", Vector2.ZERO) as Vector2).lerp(step_v.limit_length(90.0), 1.0 - exp(-dt * 6.0))
			e.wet_p = e.p
			e.wet_k = k
			e.wet_v = v
			_wave(out, ms, e.p, k, 3.0, v)
	if tick % 8 == 1:
		near = stones.filter(func(s): return sc.view_rect.grow(40.0).has_point(s[0]))
		var c: Vector2 = sc.view_rect.get_center()
		near.sort_custom(func(a, b): return a[0].distance_squared_to(c) < b[0].distance_squared_to(c))
	for s in near:
		if out.size() >= WAVES:
			break
		_wave(out, ms, s[0], 0.5, s[1], Vector2.ZERO)
	mat.set_shader_parameter("splash_n", out.size())
	out.resize(WAVES)
	ms.resize(WAVES)
	mat.set_shader_parameter("splash", out)
	mat.set_shader_parameter("splash_m", ms)

func _wave(out: PackedVector4Array, ms: PackedVector2Array, p: Vector2, k: float, r: float, v: Vector2):
	out.append(Vector4(p.x, p.y - sc.ground_lift(p) * sc.vox.view_tan, k, r))
	ms.append(doppler(v, FLOW * float(RUN[kind if kind >= 0 else RIVER])))
