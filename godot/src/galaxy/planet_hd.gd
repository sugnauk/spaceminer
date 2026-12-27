extends Node
## HD planet renderer, shared by the planet under the ring (planet_view.gd),
## the backdrop giant (background.gd) and, later, planet landings.
##
## Usage:
##   var hd := PlanetHD.new()
##   add_child(hd)
##   some_rect.material = hd.material            # draws with planet_hd.gdshader
##   hd.show_planet(PlanetHD.describe(planet_dict))
##
## show_planet() bakes the planet's surface into three cube-sphere atlases
## (albedo + height, normals + specular, clouds / cities / emissive) on the
## GPU, one face per frame (18 frames), copies them into mipmapped textures and frees the
## bake target; drawing then only samples them. Rebaking happens only when the
## planet changes. Detail beyond the atlas fades in procedurally when the
## camera gets close, so the same material works from orbit down to a descent.

const BAKE_INC := "res://shaders/planet_hd_bake.gdshaderinc"
const SHADER := preload("res://shaders/planet_hd.gdshader")
const Packed := preload("res://src/art/packed_tex.gd")
const P = preload("res://src/galaxy/planet_palettes.gd")

## Atlas texels per cube face edge (the atlas is 3F x 2F per layer).
const FACE := 1024
const FACE_WEB := 640
## Gutter texels baked around each face so mip levels don't bleed across seams.
const GUTTER := 8

## Shader kind per planet type (planet_hd_bake.gdshaderinc).
const KINDS := {"temperate": 0, "ocean": 0, "volcanic": 1, "frozen": 2, "gas": 3, "toxic": 9,
	"crystalline": 4, "metallic": 8, "anomalous": 5, "desert": 6, "rogue": 7, "magnetic": 7}

## Gas giants come in several families (tan bands, pale cream, ice blue, rust
## and violet), picked by seed: [bands dark to light, great storm].
const GAS := [
	[["#6b4230", "#a86f45", "#d2a26a", "#ecd0a0", "#fbf0dc"], "#c4502f"],
	[["#8a7350", "#b89c6c", "#d8c292", "#ece0b8", "#fbf6e4"], "#a8763c"],
	[["#173a6e", "#2c66a0", "#4f97c4", "#93cbe0", "#e2f6fa"], "#f0f8ff"],
	[["#4a1f1c", "#8a3b2a", "#c46a3e", "#e6ad74", "#f8e4c4"], "#f4d9a4"],
	[["#2f2350", "#5a4486", "#8f74b4", "#c8b0d6", "#f2e6f2"], "#e88f9c"],
]

const RenderScale := preload("res://src/core/render_scale.gd")

var material := ShaderMaterial.new()
static var detail: NoiseTexture2D   # shared tiling bump noise for close-ups
static var grain: NoiseTexture2D    # shared tiling smooth noise for albedo and cloud detail
static var fine: ImageTexture       # four tiling noises in one, for what the atlas is too coarse to hold
static var bake_shaders := {}       # "layer:kind" -> Shader, compiled on first use
var bake_vp: SubViewport
var bake_rect: ColorRect
var key := ""               # what is baked (or baking) now
var gen := 0                # bumps on every request, so a stale bake stops
var face := FACE
var textures: Array = []    # [surf, nrm, misc, hmax] ImageTextures once baked

signal baked

## The bake program for one layer and planet kind. Both are compile-time
## constants, so each program holds only its own terrain: the all-in-one
## version took minutes to compile on Direct3D (Windows browsers).
static func bake_shader(layer: int, kind: int) -> Shader:
	var k := "%d:%d" % [layer, kind]
	if not bake_shaders.has(k):
		var sh := Shader.new()
		sh.code = "shader_type canvas_item;\nrender_mode blend_disabled;\n#define BAKE_LAYER %d\n#define BAKE_KIND %d\n#include \"%s\"\n" % [layer, kind, BAKE_INC]
		bake_shaders[k] = sh
	return bake_shaders[k]

## face_px: texels per cube face edge; 0 picks the default for this platform.
## Far-off planets (the backdrop giant) can use less.
func _init(face_px := 0):
	material.shader = SHADER
	face = face_px if face_px > 0 else (FACE_WEB if OS.has_feature("web") else FACE)
	if RenderScale.phone():         # 39 MB of pictures at the web size
		face = snappedi(roundi(face * 0.73), 16)
	material.set_shader_parameter("quality", 1 if OS.has_feature("web") else 2)
	if detail == null:
		detail = NoiseTexture2D.new()
		detail.width = 256
		detail.height = 256
		detail.seamless = true
		detail.as_normal_map = true
		detail.bump_strength = 6.0
		detail.generate_mipmaps = true
		var nz := FastNoiseLite.new()
		nz.frequency = 0.04
		nz.fractal_octaves = 4
		detail.noise = nz
	material.set_shader_parameter("detail_tex", detail)
	if grain == null:
		grain = NoiseTexture2D.new()
		grain.width = 256
		grain.height = 256
		grain.seamless = true
		grain.generate_mipmaps = true
		grain.normalize = true
		var gz := FastNoiseLite.new()
		gz.frequency = 0.02
		gz.fractal_octaves = 5
		grain.noise = gz
	material.set_shader_parameter("grain_tex", grain)
	if fine == null and DisplayServer.get_name() != "headless":
		fine = _fine()
	material.set_shader_parameter("fine_tex", fine)

## One noise four times over, each copy moved along, so a single look-up in the
## shader gives four values that have nothing to do with each other.
static func _fine() -> ImageTexture:
	var nz := FastNoiseLite.new()
	nz.frequency = 0.025
	nz.fractal_octaves = 5
	nz.fractal_gain = 0.6
	var one := nz.get_seamless_image(256, 256).get_data()
	var four := PackedByteArray()
	four.resize(256 * 256 * 4)
	var at := [0, 97 * 256 + 31, 171 * 256 + 203, 59 * 256 + 149]
	for i in 65536:
		for k in 4:
			four[i * 4 + k] = one[(i + int(at[k])) & 65535]
	var img := Image.create_from_data(256, 256, false, Image.FORMAT_RGBA8, four)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

## Everything the bake and the shader need for one planet, from its database
## entry: palette, kind, clouds, sea level, lights. Pure data, so landings and
## tools can call it too. `type_override` paints another planet type
## (the backdrop giant).
static func describe(p: Dictionary, type_override := "") -> Dictionary:
	var kind: String = type_override if type_override != "" else str(p.type)
	var pal: Dictionary = P.PLANET_PALETTES.get(kind, P.PLANET_PALETTES["temperate"])
	var tint := Color(p.get("color", "#ffffff")) if type_override == "" else Color.WHITE
	var cols: Array = []
	var hi := Color(pal.get("rim", "#ffffff"))
	var cloud_amt := 0.0
	var sea := 0.5
	var cities := 0.0
	match kind:
		"temperate", "ocean":
			cols = [pal.deep, pal.sea, pal.shore] + pal.land + [pal.ice]
			sea = 0.5 if kind == "temperate" else 0.56
			cloud_amt = 0.36 if kind == "temperate" else 0.44
			cities = 1.0
		"volcanic":
			cols = pal.crust + [pal.lava[0], pal.lava[2]]
			hi = Color(pal.lava[0]).lerp(Color(pal.lava[1]), 0.5)
			cloud_amt = 0.2
			cities = 0.25
		"frozen":
			cols = pal.ice + [pal.crack]
			cloud_amt = 0.25
			cities = 0.35
		"gas":
			var fam: Array = GAS[int(p.get("seed", 0)) % GAS.size()]
			cols = fam[0].duplicate()
			hi = Color(fam[1])
		"toxic":
			cols = pal.bands.duplicate()
			hi = Color(pal.bands[4])
			sea = 0.46
			cloud_amt = 0.4
			cities = 0.3
		"crystalline":
			cols = pal.facets.duplicate()
			hi = Color(pal.glow[0])
			sea = 0.44
			cloud_amt = 0.22
			cities = 0.35
		"metallic":
			cols = pal.plates.duplicate()
			cloud_amt = 0.1
			cities = 0.5
		"anomalous":
			cols = pal.swirl.duplicate()
			hi = Color(pal.glow[0])
		"desert":
			cols = pal.dunes.duplicate()
			cloud_amt = 0.14
			cities = 0.6
		_:
			cols = pal.crust + pal.aurora.slice(0, 2)
			hi = Color(pal.aurora[0])
			cities = 0.3
	var packed := PackedColorArray()
	for c in cols:
		packed.append(Color(c).lerp(tint, 0.12))
	while packed.size() < 8:
		packed.append(packed[packed.size() - 1])
	var seed_v := int(p.get("seed", 0))
	# no two worlds of a type alike: more or less sea and weather each
	var vary := float((seed_v * 37) % 101) / 100.0 - 0.5
	sea += vary * 0.05
	cloud_amt *= 1.0 + vary * 0.3
	return {
		"type": kind,
		"kind": int(KINDS.get(kind, 0)),
		"pal": packed,
		"hi": hi,
		"cloud": Color(pal.get("cloud", "#ffffff")),
		"rim": Color(pal.get("rim", "#9fd0ff")),
		"cloud_amt": cloud_amt,
		"sea": sea,
		"cities": cities,
		"pose": pose_for(seed_v),
		"turning": 1.0 if kind == "gas" else 0.0,
		"seed": float(seed_v % 97) * 1.37,
		"spin": 0.004 + float(seed_v % 5) * 0.001,
		"relief": 0.12 if kind == "gas" else 0.75,
		"atmo": 0.4 if kind == "rogue" else (0.7 if kind in ["metallic", "crystalline"] else 1.0),
		"base_lights": 0.3 if kind in ["temperate", "ocean"] else 0.0,
	}

## How the planet leans: view directions to planet directions. Its axis points
## up the screen and a little toward you, so you see one pole, the equator and
## every climate between rather than looking straight down on an ice cap.
static func pose_for(seed_v: int) -> Basis:
	var lean := float((seed_v * 53) % 97) / 96.0 - 0.5
	var z := Vector3(lean * 0.9, -0.78, 0.5).normalized()
	var x := z.cross(Vector3(0, 0, 1)).normalized()
	var turned := Basis(x, z.cross(x), z).transposed()
	return Basis(Vector3(0, 0, 1), float(seed_v % 89) / 89.0 * TAU) * turned

var last := {}              # what it shows, for after a rest
var resting := false

## A phone on foot: let the pictures go, and bake them again on the way back.
func rest(on: bool):
	if on == resting or (on and not Packed.lean()):
		return
	resting = on
	if not on:
		if not last.is_empty():
			show_planet(last)
		return
	key = ""
	gen += 1
	textures = []
	material.set_shader_parameter("ready", 0.0)
	for k in ["surf", "nrm", "misc", "hmax"]:
		material.set_shader_parameter(k, null)
	if bake_vp != null:
		bake_vp.size = Vector2i(2, 2)

## Point the material at this planet and bake its atlases if they changed.
func show_planet(d: Dictionary):
	last = d
	if resting:
		return
	var m := material
	for k in ["kind", "hi", "cloud", "rim", "cloud_amt", "spin", "atmo", "base_lights", "pose", "turning"]:
		m.set_shader_parameter(k, d[k])
	var want := "%s|%s|%s|%s|%s" % [d.type, d.seed, d.pal, d.sea, d.cloud_amt]
	if want == key:
		return
	key = want
	gen += 1
	_bake(d, gen)

func _bake(d: Dictionary, my_gen: int):
	var m := material
	m.set_shader_parameter("ready", 0.0)
	m.set_shader_parameter("F", float(face))
	m.set_shader_parameter("G", float(GUTTER))
	if DisplayServer.get_name() == "headless":
		return   # nothing is drawn; skip the GPU work (smoke tests)
	if bake_vp == null:
		bake_vp = SubViewport.new()
		bake_vp.transparent_bg = true
		bake_vp.disable_3d = true
		bake_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		# one face is drawn per frame and the others must survive
		bake_vp.render_target_clear_mode = SubViewport.CLEAR_MODE_NEVER
		bake_rect = ColorRect.new()
		bake_rect.material = ShaderMaterial.new()
		bake_vp.add_child(bake_rect)
		add_child(bake_vp)
	var cs := face + GUTTER * 2
	bake_vp.size = Vector2i(cs * 3, cs * 2)
	bake_rect.size = Vector2(cs, cs)
	var b: ShaderMaterial = bake_rect.material
	# each layer is its own program, so set the parameters after every switch
	var use := func(layer: int):
		b.shader = bake_shader(layer, int(d.kind))
		b.set_shader_parameter("F", float(face))
		b.set_shader_parameter("G", float(GUTTER))
		for k in ["pal", "hi", "cloud_amt", "sea", "seed", "relief", "cities"]:
			b.set_shader_parameter(k, d[k])
	var out: Array = []
	# 3 layers x 6 faces, one face per frame, so no single frame stalls the
	# GPU (a long stall can reset the browser's WebGL context)
	for layer in range(3):
		use.call(layer)
		for f in range(6):
			b.set_shader_parameter("face_i", float(f))
			bake_rect.position = Vector2((f % 3) * cs, (f / 3) * cs)
			bake_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
			await RenderingServer.frame_post_draw
			if my_gen != gen or not is_inside_tree():
				return
		var img: Image = bake_vp.get_texture().get_image()
		if img == null or img.is_empty():
			return
		if layer == 0:
			img.convert(Image.FORMAT_RGB8)   # normals keep specular, misc keeps the voxel height
		img.generate_mipmaps()
		out.append(ImageTexture.create_from_image(img))
	# a coarse max-height grid over the misc atlas: lets the voxel march skip
	# empty space in big strides
	var hc := Vector2i(ceili(cs * 3 / 16.0), ceili(cs * 2 / 16.0))
	bake_vp.size = hc
	bake_rect.position = Vector2.ZERO
	bake_rect.size = Vector2(hc)
	use.call(3)
	b.set_shader_parameter("src", out[2])
	bake_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	if my_gen != gen or not is_inside_tree():
		return
	var himg: Image = bake_vp.get_texture().get_image()
	if himg == null or himg.is_empty():
		return
	himg.convert(Image.FORMAT_L8)
	out.append(ImageTexture.create_from_image(himg))
	b.set_shader_parameter("src", null)
	if my_gen != gen:
		return
	# the bake target is only needed again for the next planet
	bake_vp.size = Vector2i(2, 2)
	textures = out
	m.set_shader_parameter("surf", out[0])
	m.set_shader_parameter("nrm", out[1])
	m.set_shader_parameter("misc", out[2])
	m.set_shader_parameter("hmax", out[3])
	m.set_shader_parameter("ready", 1.0)
	baked.emit()
