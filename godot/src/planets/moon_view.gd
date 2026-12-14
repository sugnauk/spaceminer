extends Node2D
## Moons in space (v0.29 planet landings): each landable moon of the current
## planet, drawn as a voxel body by the same shader and sun as the ships,
## stations and asteroids (model from art/voxel/pipeline/moons.py). It sits a
## little below the ring plane: it drifts with the camera at PARALLAX, so it
## reads as further away than the rocks, and it draws behind them.
## Visual only; positions come from g.landing (moon_pos).

const Voxel = preload("res://src/art/voxel.gd")
const PARALLAX := 0.05
const MAX_TAN := 0.95        # the moon is tall (172 voxels): keep its rays inside the shader's march

var g
var vox
var shade: Node2D
var rim: Node2D
var stretch := 1.0
static var shade_tex: Texture2D
static var rim_tex: Texture2D
const SUN := Vector3(-0.55, -0.6, 0.58)     # toward the sun, as the voxel shader

func _init(game):
	g = game
	name = "MoonView"
	show_behind_parent = true
	vox = Voxel.new(null)
	vox.draw_fn = draw_moons
	# regolith greys instead of the planet's rock tone, smooth light bands
	vox.material.set_shader_parameter("rock_tint", Color(0.93, 0.95, 1.0))
	vox.material.set_shader_parameter("bands", 28.0)
	vox.material.set_shader_parameter("grain", 0.07)
	vox.material.set_shader_parameter("rim_col", Color(0.75, 0.55, 0.4))
	add_child(vox)
	# v0.56: a sphere-scale terminator and sunlit rim over the voxels, so the
	# moon keeps its round 3D depth when zoomed out and each voxel is smaller
	# than a pixel (the voxel shading alone then averages out to a flat disc)
	shade = Node2D.new()
	shade.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var mul := CanvasItemMaterial.new()
	mul.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
	shade.material = mul
	shade.draw.connect(_draw_shade.bind(false))
	add_child(shade)
	rim = Node2D.new()
	rim.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	rim.material = add
	rim.draw.connect(_draw_shade.bind(true))
	add_child(rim)

func _process(_dt: float):
	if g.S.is_empty() or g.get("landing") == null:
		return
	var any := not moons_here().is_empty()
	visible = any
	if any:
		var sy := clampf(g.tilt_sy(), 0.05, 1.0)
		vox.view_tan = minf(tan(acos(sy)), MAX_TAN)
		# Past MAX_TAN the voxel lift can no longer stand the sphere up and the
		# moon would flatten into an ellipse as the view tilts (zoomed out):
		# stretch it back to round about its centre. A sphere of radius R shows
		# sy * R * sqrt(1 + vt^2) tall on screen, R when vt is the full tilt.
		stretch = 1.0 / (sy * sqrt(1.0 + vox.view_tan * vox.view_tan))
		var cy := 0.0
		var ms := moons_here()
		if not ms.is_empty():
			cy = shown_at(g.landing.moon_pos(g.landing.moon(ms[0].key), int(g.S.current))).y
		for n in [vox, shade, rim]:
			n.scale = Vector2(1.0, stretch)
			n.position = Vector2(0.0, cy * (1.0 - stretch))
		vox.queue_redraw()
		shade.queue_redraw()
		rim.queue_redraw()

func moons_here() -> Array:
	var wi := int(g.S.current)
	return g.landing.bodies(wi).filter(func(b): return b.kind == "moon")

## Where the moon appears: its position pulled toward the camera by its depth.
func shown_at(p: Vector2) -> Vector2:
	var cam: Vector2 = g.camera.position if g.camera else Vector2.ZERO
	var f: float = PARALLAX * (1.0 - float(g.tilt))
	return p * (1.0 - f) + cam * f

func draw_moons(v):
	var wi := int(g.S.current)
	for b in moons_here():
		var m: Dictionary = g.landing.moon(b.key)
		var p: Vector2 = shown_at(g.landing.moon_pos(m, wi))
		var r: float = g.landing.moon_radius(m)
		if not g.drawer.visible(p, r * 1.6):
			continue
		v.put(str(m.get("model", "vx_moon_" + str(m.key))), p, 0.0, float(m.get("scale", 3.2)), Color(0, 0, 0, 1), 0.0, -1.0e9)

## Sphere light over each moon: a multiply pass for the terminator (the night
## side falls off to deep shadow) and an additive sunlit rim. Stronger when
## zoomed out, where the voxels' own relief is too small to read.
func _draw_shade(is_rim: bool):
	if shade_tex == null:
		_make_tex()
	var wi := int(g.S.current)
	var far := clampf((0.6 - float(g.zoom)) / 0.45, 0.0, 1.0)
	var node: Node2D = rim if is_rim else shade
	for b in moons_here():
		var m: Dictionary = g.landing.moon(b.key)
		var p: Vector2 = shown_at(g.landing.moon_pos(m, wi))
		var r: float = g.landing.moon_radius(m) * 0.95
		if not g.drawer.visible(p, r * 1.6):
			continue
		# the sphere's footprint before the squash: taller by the voxel lift
		var ry := r * sqrt(1.0 + vox.view_tan * vox.view_tan)
		var rect := Rect2(p - Vector2(r, ry), Vector2(r, ry) * 2.0)
		if is_rim:
			node.draw_texture_rect(rim_tex, rect, false, Color(1, 1, 1, 0.55 + 0.45 * far))
		else:
			node.draw_texture_rect(shade_tex, rect, false)

static func _make_tex():
	var n := 256
	var a := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var b := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var L := SUN.normalized()
	var L2 := Vector2(L.x, L.y).normalized()
	for y in range(n):
		for x in range(n):
			var q := Vector2((x + 0.5) / n * 2.0 - 1.0, (y + 0.5) / n * 2.0 - 1.0)
			var d := q.length()
			if d >= 1.0:
				a.set_pixel(x, y, Color(1, 1, 1, 1))
				b.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			var nz := sqrt(1.0 - d * d)
			var nrm := Vector3(q.x, q.y, nz)
			var lit := smoothstep(-0.25, 0.6, nrm.dot(L))
			var v := lerpf(0.16, 1.08, lit)
			# soft edge so the multiply never shows a hard circle
			var edge := clampf((1.0 - d) * n * 0.25, 0.0, 1.0)
			v = lerpf(1.0, minf(v, 1.0), edge)
			a.set_pixel(x, y, Color(v, v * 0.99, v * 1.02, 1))
			var rr := pow(1.0 - nz, 3.0) * maxf(q.normalized().dot(L2), 0.0) * edge
			b.set_pixel(x, y, Color(0.75, 0.8, 0.9, 1) * rr * 0.6)
	a.generate_mipmaps()
	b.generate_mipmaps()
	shade_tex = ImageTexture.create_from_image(a)
	rim_tex = ImageTexture.create_from_image(b)
