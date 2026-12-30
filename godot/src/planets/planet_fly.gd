extends Control
## The way down to a place on a planet and back up, seen by a camera behind
## your ship (shaders/planet_fly.gdshader): the globe you saw from space, its
## clouds, and the place itself, all of blocks. Used by descent.gd; the ship is
## art/ship_view.gd, drawn over it.
##
##   var fly := PlanetFly.new()
##   fly.show_place(hd, up, east, plan, wide, pad)   # hd: a baked planet_hd.gd
##   fly.look(PlanetFly.on(PlanetFly.ARRIVE, t), roll, side)
##
## The world is drawn into a small picture and laid over the screen: `lines`
## high to begin with, fewer when frames come late (pace()).

const Places := preload("res://src/planets/ground_places.gd")
const RenderScale := preload("res://src/core/render_scale.gd")
const SHADER := preload("res://shaders/planet_fly.gdshader")

## Along a way: [seconds, how far short of the pad (radii), height (radii),
## the camera's dip below the horizon (degrees), how much of the turn is in
## the heading (0..1), how far the nose is up (degrees)]. The last of ARRIVE
## and the first of LEAVE are the surface's own camera, 65 degrees from the
## south, over the pad.
const ARRIVE := [
	[0.0, 0.0, 1.1, 89.0, 0.0, 0.0],
	[2.2, 0.80, 0.60, 53.0, 0.45, -10.0],
	[4.5, 0.56, 0.33, 45.0, 1.0, -16.0],
	[7.0, 0.32, 0.12, 33.0, 1.0, -14.0],
	[8.6, 0.21, 0.060, 24.0, 1.0, -8.0],
	[10.2, 0.120, 0.0255, 16.0, 1.0, -3.0],
	[12.2, 0.036, 0.0130, 27.0, 0.5, -2.0],
	[13.8, 0.0, 0.0050, 65.0, 0.0, 0.0]]
const LEAVE := [
	[0.0, 0.0, 0.0050, 65.0, 0.0, 0.0],
	[1.8, 0.0030, 0.0080, 26.0, 0.0, 6.0],
	[3.6, -0.018, 0.0125, 15.0, 0.0, 14.0],
	[5.6, -0.085, 0.0500, 9.0, 0.0, 24.0],
	[7.4, -0.200, 0.2000, 26.0, 0.0, 18.0],
	[9.8, -0.260, 1.1, 89.0, 0.0, 0.0]]
const FOV := 0.6                            # tan of half the view's height

var mat := ShaderMaterial.new()
var vp: SubViewport
var rect: ColorRect
var pic: TextureRect
var up := Vector3(0, 0, 1)              # planet space
var east := Vector3(1, 0, 0)
var pad := Vector2.ZERO                 # of the place's middle, radii east and north
var near := 1.0                         # a small place is flown closer in
var coarse := 1.0                       # how much bigger its blocks are than a city's: the end is flown higher
var turn := 0.6                         # radians: the way in bends this much round to the pad
var town := Color.BLACK                 # what the streets glow with after dark
var lines := 540.0
var steps := 1.0                        # share of the shader's steps in use
var late := 0.0
var down := false                       # under the clouds
var cam := {}                           # where it looks from now: {p, fwd, rgt, upv, up, sun} in (east, north, up)
var sun := Vector3(0.68, -0.3, 0.36)
var low_sun := 0.36                     # its height at the pad

func _init():
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines = 450.0 if RenderScale.phone() else (540.0 if OS.has_feature("web") else 720.0)
	mat.shader = SHADER
	vp = SubViewport.new()
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(vp)
	rect = ColorRect.new()
	rect.material = mat
	vp.add_child(rect)
	pic = TextureRect.new()
	pic.texture = vp.get_texture()
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(pic)

## The planet as it was baked for the globe, and one place on it. at_up, at_east:
## planet space, as in ground_places.gd pack(). wide: radii across the plan.
## pad_cell: the block of the plan the ship comes down on. The plan needs its
## small blocks (ground_places.gd want(..., true)).
func show_place(hd, at_up: Vector3, at_east: Vector3, plan, wide: float, pad_cell: Vector2, airless := false):
	up = at_up.normalized()
	east = (at_east - up * at_east.dot(up)).normalized()
	var cell: float = wide / plan.w
	pad = (pad_cell - Vector2(plan.w, plan.h) * 0.5) * cell * Vector2(1, -1)
	near = clampf(wide / 0.17, 0.62, 1.0)
	coarse = clampf(sqrt(cell / 0.000165), 1.0, 2.2)
	turn = 0.75 if pad.x > 0.0 else -0.75          # in over the rest of the town
	for k in ["surf", "nrm", "misc", "hmax", "detail_tex", "grain_tex", "fine_tex", "F", "G", "hi", "cloud", "cloud_amt"]:
		mat.set_shader_parameter(k, hd.material.get_shader_parameter(k))
	mat.set_shader_parameter("site_up", up)
	mat.set_shader_parameter("site_east", east)
	mat.set_shader_parameter("site_size", Vector3(plan.w, plan.h, cell))
	mat.set_shader_parameter("plan_tex", _tex(plan.w, plan.h, plan.col))
	mat.set_shader_parameter("plan_lit", _tex(plan.w, plan.h, plan.lit))
	plan.clear_pad(pad_cell)
	var tiles = plan.tiles
	mat.set_shader_parameter("plan_map", _tex(plan.w, plan.h, tiles.map))
	mat.set_shader_parameter("sheet", ImageTexture.create_from_image(tiles.sheet))
	mat.set_shader_parameter("lamplit", plan.light != null)
	if plan.light != null:
		mat.set_shader_parameter("pools", ImageTexture.create_from_image(plan.light))
	mat.set_shader_parameter("models", tiles.fronts != null)
	if tiles.fronts != null:
		mat.set_shader_parameter("fronts", ImageTexture.create_from_image(tiles.fronts))
		mat.set_shader_parameter("front_at", ImageTexture.create_from_image(Image.create_from_data(tiles.COLS, tiles.ROWS, false, Image.FORMAT_RGBAF, tiles.front_at.to_byte_array())))
	mat.set_shader_parameter("plan_max", ImageTexture.create_from_image(Image.create_from_data(tiles.across, tiles.most.size() / tiles.across, false, Image.FORMAT_R8, tiles.most)))
	mat.set_shader_parameter("plan_top", float(plan.top) + 3.0)
	mat.set_shader_parameter("town", town)
	var rim: Color = hd.material.get_shader_parameter("rim")
	mat.set_shader_parameter("haze", rim.lerp(Color(0.55, 0.72, 0.95), 0.45))
	mat.set_shader_parameter("dusk", Color(1.0, 0.62, 0.38).lerp(rim, 0.12))
	mat.set_shader_parameter("air", 0.0 if airless else clampf(float(hd.material.get_shader_parameter("atmo")), 0.5, 1.0))

static func _tex(w: int, h: int, d: PackedByteArray) -> ImageTexture:
	return ImageTexture.create_from_image(Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, d))

## A way at time t: the keys above, run through smoothly.
static func on(way: Array, t: float) -> Array:
	var n := way.size()
	t = clampf(t, 0.0, way[n - 1][0])
	var i := 0
	while i < n - 2 and t >= way[i + 1][0]:
		i += 1
	var a: Array = way[i]
	var b: Array = way[i + 1]
	var h: float = b[0] - a[0]
	var k: float = (t - a[0]) / h
	var out: Array = [t]
	for c in range(1, a.size()):
		var va := _v(a, c)
		var vb := _v(b, c)
		var ma := _slope(way, i, c) * h
		var mb := _slope(way, i + 1, c) * h
		var k2 := k * k
		var k3 := k2 * k
		var v := (2.0 * k3 - 3.0 * k2 + 1.0) * va + (k3 - 2.0 * k2 + k) * ma + (3.0 * k2 - 2.0 * k3) * vb + (k3 - k2) * mb
		out.append(exp(v) if c == 2 else v)
	return out

static func _v(key: Array, c: int) -> float:
	return log(float(key[c])) if c == 2 else float(key[c])

## The slope through a key: never past its neighbours, so nothing overshoots.
static func _slope(way: Array, i: int, c: int) -> float:
	if i == 0 or i == way.size() - 1:
		return 0.0
	var l: float = (_v(way[i], c) - _v(way[i - 1], c)) / (float(way[i][0]) - float(way[i - 1][0]))
	var r: float = (_v(way[i + 1], c) - _v(way[i], c)) / (float(way[i + 1][0]) - float(way[i][0]))
	return 0.0 if l * r <= 0.0 else 2.0 * l * r / (l + r)

## A way from (or back to) as high up as you were over the globe.
static func from_high(way: Array, high: float) -> Array:
	var out := way.duplicate(true)
	out[0 if float(way[0][2]) > 1.0 else out.size() - 1][2] = high
	return out

static func length_of(way: Array) -> float:
	return way[way.size() - 1][0]

## Look from there: `w` from on(), roll in radians, side: how far off the line
## you have steered (in heights).
func look(w: Array, roll := 0.0, side := 0.0):
	var low := 1.0 - smoothstep(0.03, 0.25, float(w[2]))
	var k := lerpf(1.0, near, low) * lerpf(1.0, coarse, 1.0 - smoothstep(0.007, 0.028, float(w[2])))
	var alt: float = float(w[2]) * k
	var yaw: float = turn * float(w[4])
	var h := Vector2(sin(yaw), cos(yaw))
	var q := pad - h * float(w[1]) * k + Vector2(h.y, -h.x) * side * alt
	var u := Vector3(q.x, q.y, 1.0).normalized()
	var ahead := Vector3(h.x, h.y, 0.0)
	ahead = (ahead - u * ahead.dot(u)).normalized()
	var dip := deg_to_rad(float(w[3]))
	var fwd := ahead * cos(dip) - u * sin(dip)
	var rgt := (ahead.cross(u)).normalized()
	var top := rgt.cross(fwd)
	var r2 := rgt * cos(roll) + top * sin(roll)
	top = top * cos(roll) - rgt * sin(roll)
	rgt = r2
	var s := Vector3(sun.x, sun.y, lerpf(sun.z, low_sun, low)).normalized()
	cam = {"p": u * (1.0 + alt), "alt": alt, "fwd": fwd, "rgt": rgt, "upv": top, "up": u, "ahead": ahead, "sun": s}
	for k2 in {"cam": "p", "fwd": "fwd", "rgt": "rgt", "upv": "upv", "sun": "sun"}:
		mat.set_shader_parameter(k2, out_there(cam[{"cam": "p"}.get(k2, k2)]))
	mat.set_shader_parameter("fov_k", FOV)
	mat.set_shader_parameter("fog_k", lerpf(1.0, 0.7, low))
	mat.set_shader_parameter("lamps", lerpf(1.6, 0.9, smoothstep(0.05, 0.4, s.z)))
	down = low > 0.5
	_fit()

## (east, north, up) at the place to planet space, whose y runs down the page.
func out_there(v: Vector3) -> Vector3:
	return east * v.x - up.cross(east) * v.y + up * v.z

func _fit():
	var n := lines * (0.82 if down and lines < 500.0 else 1.0)      # a phone: the blocks are big down there, and there are more of them to walk past
	var px := Vector2i(maxi(16, roundi(n * size.x / maxf(size.y, 1.0))), maxi(16, roundi(n)))
	if vp.size != px:
		vp.size = px
		mat.set_shader_parameter("px_size", Vector2(px))
	rect.size = Vector2(px)
	pic.size = size

## Frames that come late make the picture smaller, a step at a time.
func pace(dt: float):
	late = lerpf(late, 1.0 if dt > 1.0 / 26.0 else 0.0, 0.08)
	if late > 0.6 and lines > 240.0:
		lines = maxf(240.0, lines * 0.82)
		late = 0.0
		mat.set_shader_parameter("cloud_steps", 34)

## A moon without air has no globe of its own to borrow: a small grey one.
static func moon_look(m: Dictionary) -> Dictionary:
	var d: Dictionary = load("res://src/galaxy/planet_hd.gd").describe({"seed": int(m.get("seed", 5))}, "rogue")
	var pal := PackedColorArray()
	for c in ["#4a4a50", "#5e5e63", "#76757a", "#8d8b8c", "#a8a5a2", "#c4c0ba", "#c4c0ba", "#c4c0ba"]:
		pal.append(Color(c))
	d.pal = pal
	d.hi = Color.BLACK
	d.cloud_amt = 0.0
	d.rim = Color("#8a8f9c")
	return d
