extends Node2D
## The light and air of a system while you fly (reached as `g.space_air`; what
## art/air.gd is to a room). Over the finished picture, under the HUD:
##   * hot exhaust behind engines makes what is behind it swim
##     (air_heat.gdshader; strikes.gd plume() says where);
##   * one pass (shaders/space_air.gdshader): glow, the star's light in shafts
##     past rocks and hulls, the sky's colour in the shadows, lightning and
##     eclipses on everything.
## It also colours the light on every hull and rock by the system's star and
## sky (skies.gd), less of it in an eclipse. Settings > Display > Atmosphere
## rules it as it does rooms: light leaves out shafts and exhaust.

const HEAT := preload("res://shaders/air_heat.gdshader")
const POST := preload("res://shaders/space_air.gdshader")
const Air = preload("res://src/art/air.gd")
const SUN := Color("#fff1d6")            # the voxel light's own sun and shade
const SHADE := Color("#1a2a4d")
const MAX_HOT := 14                      # exhausts that swim at once

var g
var hot: Array = []                      # [p, back, length, width, how hard], given by engines as they draw
var swim: Node2D
var post: Node2D
var sun := SUN                           # what hulls and rocks are lit with here
var shade := SHADE
var power := 1.35
var was := []
var clear := 1.0                         # 0..1: nothing big in front of the star
var slow := 0.0

func _init(game):
	g = game
	var copy := BackBufferCopy.new()
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	add_child(copy)
	swim = _layer(HEAT, _draw_swim)
	post = _layer(POST, _draw_post)

func _layer(sh: Shader, fn: Callable) -> Node2D:
	var n := Node2D.new()
	n.material = ShaderMaterial.new()
	n.material.shader = sh
	n.draw.connect(fn)
	add_child(n)
	return n

func level() -> String:
	return Air.level_of(g)

## An engine burns at p, its exhaust going out along `back` for len.
func exhaust(p: Vector2, back: Vector2, len: float, wide: float, k: float):
	if hot.size() < MAX_HOT and k > 0.05:
		hot.append([p, back, len, wide, k])

func _process(dt: float):
	var lv := level()
	visible = lv != "off"
	if not g.visible or g.bg == null or g.bg.row.is_empty():
		hot.clear()
		return
	if g.bg.visible:                 # a place of its own (deep/deep.gd) has its own light
		_light()
	if not visible:
		hot.clear()
		return
	if OS.has_feature("web") and lv == "full" and dt < 0.25:
		slow = slow + dt if dt * 1000.0 > Air.SLOW_MS else maxf(0.0, slow - dt * 2.0)
		if slow > 4.0:
			g.settings["air"] = "light"
	clear = move_toward(clear, 0.0 if _covered() else 1.0, dt * 2.5)
	swim.queue_redraw()
	post.queue_redraw()

## The planet stands between you and the star.
func _covered() -> bool:
	var pv = g.planet_view
	if pv == null or not pv.visible:
		return false
	var at: Vector2 = get_global_transform_with_canvas().affine_inverse() * g.bg.sun_at
	var d: Vector2 = at - pv.centre()
	return Vector2(d.x, d.y * g.tilt_sy()).length() < float(pv.radius)

## The star's own colour on everything out here, and the sky's in the shade.
func _light():
	var row: Dictionary = g.bg.row
	var s: Dictionary = g.db.systems[g.bg.sys_i]
	var d: float = g.bg.weather.dim()
	sun = SUN.lerp(Color(str(s.star)), 0.42)
	sun = sun.lerp(Color(0.62, 0.74, 1.0), d * 0.6)
	power = 1.35 * (1.0 - 0.62 * d) * (1.0 + 0.12 * g.bg.weather.flare())
	var c := Color(row.cols[0]).lerp(Color(row.cols[1]), 0.5)
	var v: float = maxf(0.05, maxf(c.r, maxf(c.g, c.b)))
	c = Color(c.r / v, c.g / v, c.b / v) * SHADE.b
	shade = SHADE.lerp(Color(c.r, c.g, c.b), 0.4)
	if g.vworld == null or g.dens.gloom() > 0.0:
		return                           # a den has its own murk (dens.gd)
	var now := [sun, shade, snappedf(power, 0.01)]
	if now != was:
		was = now
		var m: ShaderMaterial = g.vworld.layer.material
		m.set_shader_parameter("sun_col", sun)
		m.set_shader_parameter("sun_power", power)
		m.set_shader_parameter("amb_col", shade)

func _draw_swim():
	if level() == "full" and not g.settings.get("motion", false):
		swim.material.set_shader_parameter("clock", float(g.time))
		for h in hot:
			var x: Vector2 = (h[1] as Vector2).orthogonal() * h[3]
			var a: Vector2 = h[0]
			var b: Vector2 = a + h[1] * h[2]
			var c := Color(1, 1, 1, clampf(h[4], 0.0, 1.0) * clampf(g.camera.zoom.x * 1.4, 0.3, 1.5) * 0.66)
			swim.draw_primitive(PackedVector2Array([b - x * 1.5, b + x * 1.5, a + x, a - x]), PackedColorArray([c, c, c, c]),
				PackedVector2Array([Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]))
	hot.clear()

func _draw_post():
	var vs := get_viewport_rect().size
	var m: ShaderMaterial = post.material
	var row: Dictionary = g.bg.row
	var w = g.bg.weather
	var open: bool = g.bg.visible
	m.set_shader_parameter("fine", 1 if level() == "full" else 0)
	m.set_shader_parameter("sun", g.bg.sun_at / vs)
	m.set_shader_parameter("sun_r", float(row.sun) / vs.y)
	m.set_shader_parameter("sun_col", sun)
	m.set_shader_parameter("shafts", 0.0 if not open else clear * (1.0 - w.cover) * (1.0 + 0.5 * w.flare()) if str(row.kind) != "pulsar" else 0.3 * clear)
	m.set_shader_parameter("sky_col", Color(row.cols[1]))
	m.set_shader_parameter("tint", 0.35 if open else 0.0)
	m.set_shader_parameter("dim", w.dim() if open else 0.0)
	m.set_shader_parameter("clock", float(g.time))
	var bolts: Array = []
	for b in w.bolts:
		bolts.append(Vector4(b.p.x, b.p.y, b.r, w.bolt(b) if open else 0.0))
	while bolts.size() < 3:
		bolts.append(Vector4())
	m.set_shader_parameter("bolts", bolts)
	m.set_shader_parameter("bolt_col", row.storm_col)
	var inv := get_global_transform_with_canvas().affine_inverse()       # the world is squashed as well
	post.draw_set_transform_matrix(inv)
	post.draw_rect(Rect2(Vector2.ZERO, vs).grow(vs.x), Color.WHITE)      # well over the edges: the camera moves on before this is shown
