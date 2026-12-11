extends Node2D
## Voxel presentation layer: draws voxel objects from their top-down data maps
## with shaders/voxel.gdshader. Visual only; it reads the simulation state and
## never changes it. Assets come from the Python/Blender pipeline in
## art/voxel (godot/assets/voxel/<name>.png + .json).

const SHADER := preload("res://shaders/voxel.gdshader")
const VOXEL := 1.5
const DIR := "res://assets/voxel/"
const MAX_LIGHTS := 12

var g                      # game node (may be null in tools)
var sprites := {}          # name -> {tex, w, h, anchors, parts, ...}
var lights: Array = []     # [Vector2 pos, height, radius, Color, intensity]
var draw_fn: Callable      # set by the owner: draws the frame's voxel objects
var tints_img: Image
var tints_tex: ImageTexture

func _init(game = null):
	g = game
	show_behind_parent = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	material = ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("palette", load(DIR + "palette.png"))
	tints_img = Image.create(64, 1, false, Image.FORMAT_RGBA8)
	tints_img.fill(Color(0.9, 0.6, 0.2))
	if g != null and g.db != null:
		for i in range(mini(64, g.db.res_count)):
			tints_img.set_pixel(i, 0, Color(g.db.res(i).color))
	tints_tex = ImageTexture.create_from_image(tints_img)
	material.set_shader_parameter("tints", tints_tex)

func set_tint(i: int, c: Color):
	tints_img.set_pixel(i, 0, c)
	tints_tex.update(tints_img)

func has_sprite(name: String) -> bool:
	return sprite(name) != null

func sprite(name: String):
	if sprites.has(name):
		return sprites[name]
	var s = null
	if ResourceLoader.exists(DIR + name + ".png"):
		var f := FileAccess.open(DIR + name + ".json", FileAccess.READ)
		if f != null:
			s = JSON.parse_string(f.get_as_text())
			s.tex = load(DIR + name + ".png")
	sprites[name] = s
	return s

## World-space size of a sprite.
func size_of(name: String) -> Vector2:
	var s = sprite(name)
	return Vector2(s.w, s.h) * VOXEL if s != null else Vector2.ZERO

## Draw a voxel sprite centred at pos. tint: r/g = mineral tint indices
## (/255), b = heat flash, a = opacity.
func put(name: String, pos: Vector2, angle: float, scale := 1.0, tint := Color(0, 0, 0, 1)):
	var s = sprite(name)
	if s == null:
		return
	put_tex(s.tex, pos, angle, scale, tint)

func put_tex(t: Texture2D, pos: Vector2, angle: float, scale := 1.0, tint := Color(0, 0, 0, 1)):
	var size := t.get_size() * VOXEL * scale
	draw_set_transform(pos, angle)
	draw_texture_rect(t, Rect2(-size / 2.0, size), false, tint)
	draw_set_transform(Vector2.ZERO)

## Anchor points of a sprite in world space.
func anchor(name: String, key: String, pos: Vector2, angle: float, scale := 1.0) -> Array:
	var s = sprite(name)
	var out: Array = []
	if s == null:
		return out
	for a in s.anchors.get(key, []):
		out.append(pos + (Vector2(a[0], a[1]) * scale).rotated(angle))
	return out

func add_light(pos: Vector2, height: float, radius: float, col: Color, intensity := 1.0):
	if lights.size() < MAX_LIGHTS:
		lights.append([pos, height, radius, col, intensity])

func _draw():
	lights.clear()
	if draw_fn.is_valid():
		draw_fn.call(self)
	var lp := PackedVector4Array()
	var lc := PackedVector4Array()
	for l in lights:
		lp.append(Vector4(l[0].x, l[0].y, l[1], l[2]))
		lc.append(Vector4(l[3].r, l[3].g, l[3].b, l[4]))
	while lp.size() < MAX_LIGHTS:
		lp.append(Vector4.ZERO)
		lc.append(Vector4.ZERO)
	material.set_shader_parameter("light_count", lights.size())
	material.set_shader_parameter("light_pos", lp)
	material.set_shader_parameter("light_col", lc)
