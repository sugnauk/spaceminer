extends RefCounted
## A place inside a rock you fly through (galaxy/deep/deep.gd): its picture,
## the lamps that move in it, and how far every place is from its walls. Made
## by art/voxel/pipeline/moon_hollow.py. Everything here counts from the
## middle of the hollow, world units, y down; heights from the ships' plane.

const DIR := "res://assets/deep/"
const LAMPS := 24
const EDGE := 26.0               # how near a hull's middle comes to the rock

## Down here there is no sun: a thin cold light from above, and the lamps.
var shine := {"room_lights": true, "sun_power": 1.0, "sun_col": Color(0.62, 0.74, 1.0), "rim_col": Color(0.35, 0.5, 1.0), "amb_col": Color(0.13, 0.17, 0.33), "fill_col": Color(0.40, 0.45, 0.64)}
var night := Color(0.012, 0.016, 0.035)     # what is past the edge of its picture

var d: Dictionary = {}
var rect := Rect2()
var view := Rect2()              # as far as the camera may see
var holes: Array = []            # [[mouth, way in], ...], round the hall
var hall := Vector2(800, 610)
var way := PackedVector2Array()  # the middle of the way in, a point every WAY
var wide := PackedFloat32Array()
const WAY := 30.0
var map := PackedByteArray()
var mw := 0
var mh := 0
var at := Vector2.ZERO           # where in the world its middle is
var made: Array = []             # the nodes its picture is drawn by
var lamps: Array = []            # [Vector3, reach, Color, strength], asked for this frame
var t := 0.0
var dim := 1.0

func _init(name: String, o: Vector2):
	at = o
	d = JSON.parse_string(FileAccess.get_file_as_string(DIR + name + ".json"))
	rect = Rect2(d.rect[0], d.rect[1], d.rect[2], d.rect[3])
	view = rect
	hall = Vector2(d.hall[0], d.hall[1])
	for h in d.holes:
		holes.append([Vector2(h[0], h[1]), Vector2(h[2], h[3]).normalized()])
	var s: Dictionary = d.sdf
	map = Marshalls.base64_to_raw(s.d)
	mw = int(s.w)
	mh = int(s.h)
	_way()

func _way():
	var c := Curve2D.new()
	var pts: Array = d.way
	for i in range(pts.size()):
		var a := Vector2(pts[maxi(i - 1, 0)][0], pts[maxi(i - 1, 0)][1])
		var b := Vector2(pts[mini(i + 1, pts.size() - 1)][0], pts[mini(i + 1, pts.size() - 1)][1])
		c.add_point(Vector2(pts[i][0], pts[i][1]), (a - b) / 6.0, (b - a) / 6.0)
	c.bake_interval = 10.0
	var l := c.get_baked_length()
	var x := 0.0
	while x <= l:
		way.append(c.sample_baked(x))
		x += WAY

## The pictures, for the game's node to draw: low lies under what goes down its
## tunnels, mid over that and under the ships, top over everything.
func nodes(name: String) -> Dictionary:
	made = [_picture(name, false), _picture(name, true)]
	return {"low": [made[0]], "mid": [made[1]], "top": []}

func _picture(name: String, lid: bool, o := {}) -> Node2D:
	var tex: Texture2D = load(DIR + name + "_lit.webp")
	var n := _sheet(preload("res://shaders/hollow.gdshader"), func(q): q.draw_texture_rect(tex, rect, false))
	var m: ShaderMaterial = n.material
	m.set_shader_parameter("geo", load(DIR + name + "_geo.webp"))
	m.set_shader_parameter("rect", Vector4(rect.position.x, rect.position.y, rect.size.x, rect.size.y))
	m.set_shader_parameter("tall", float(d.tall))
	m.set_shader_parameter("z0", float(d.z0))
	m.set_shader_parameter("lid", lid)
	for k in o:
		m.set_shader_parameter(k, o[k])
	return n

func _sheet(shader: Shader, paint: Callable) -> Node2D:
	var n := Node2D.new()
	n.show_behind_parent = true
	n.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	n.position = at
	var m := ShaderMaterial.new()
	m.shader = shader
	m.set_shader_parameter("view_tan", tan(deg_to_rad(float(d.tilt))))
	n.material = m
	n.draw.connect(paint.bind(n))
	return n

## Which way up the lamps come: called once a frame, after all have asked.
func light():
	var a := PackedVector4Array()
	var c := PackedVector4Array()
	for l in lamps.slice(0, LAMPS):
		var p: Vector3 = l[0]
		a.append(Vector4(p.x, p.y, p.z, float(l[1])))
		var q: Color = l[2]
		c.append(Vector4(q.r, q.g, q.b, float(l[3])))
	var n := a.size()
	while a.size() < LAMPS:
		a.append(Vector4.ZERO)
		c.append(Vector4.ZERO)
	for node in made:
		node.material.set_shader_parameter("lamp", a)
		node.material.set_shader_parameter("lamp_col", c)
		node.material.set_shader_parameter("lamps", n)
		node.material.set_shader_parameter("t", t)
		node.material.set_shader_parameter("dim", dim)
		node.queue_redraw()
	lamps.clear()

func lamp(p: Vector3, reach: float, col: Color, k := 1.0):
	if k > 0.01 and lamps.size() < 40:
		lamps.append([p, reach, col, k])

## How deep in the rock p is at the ships' height: under 0 in the open.
func rock(p: Vector2) -> float:
	var s: Dictionary = d.sdf
	var u := (p.x - float(s.x)) / float(s.step) - 0.5
	var v := (p.y - float(s.y)) / float(s.step) - 0.5
	var i := clampi(int(floorf(u)), 0, mw - 2)
	var j := clampi(int(floorf(v)), 0, mh - 2)
	var fx := clampf(u - i, 0.0, 1.0)
	var fy := clampf(v - j, 0.0, 1.0)
	var a := lerpf(map[j * mw + i], map[j * mw + i + 1], fx)
	var b := lerpf(map[(j + 1) * mw + i], map[(j + 1) * mw + i + 1], fx)
	return (lerpf(a, b, fy) - 128.0) * 4.0

## The way out of the nearest rock.
func off(p: Vector2) -> Vector2:
	var e := 14.0
	var n := Vector2(rock(p - Vector2(e, 0)) - rock(p + Vector2(e, 0)), rock(p - Vector2(0, e)) - rock(p + Vector2(0, e)))
	return n.normalized() if n.length() > 0.01 else Vector2.ZERO

## p moved out of the rock, and the wall's own direction (ZERO: it was clear).
func clear(p: Vector2, r := EDGE) -> Array:
	var n := Vector2.ZERO
	for i in range(3):
		var k := rock(p) + r
		if k <= 0.0:
			break
		n = off(p)
		p += n * minf(k, 60.0)
	return [p, n]

## How far from p along dir the rock is (from open ground), up to `far`.
func reach(p: Vector2, dir: Vector2, far := 2000.0) -> float:
	var x := 0.0
	while x < far:
		var k := -rock(p + dir * x)
		if k < 6.0:
			return x
		x += clampf(k * 0.7, 10.0, 80.0)
	return far

## How far along the way in p is: [units, how far to the side].
func along(p: Vector2) -> Array:
	var best := INF
	var b := 0
	for i in range(way.size()):
		var q := way[i].distance_squared_to(p)
		if q < best:
			best = q
			b = i
	return [b * WAY, sqrt(best)]

