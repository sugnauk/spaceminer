extends Control
## What you see from your seat: a corner of the hall in perspective, all of it
## before one eye. Models stand where you put them (put), flat pictures lie or
## stand among them (plane): the cloth of a table with its cards, the glass of a
## machine. Everything is in world units: x to the right, y towards you, z up.
## at() says where a point is on the screen, on_plane() what a tap has touched.
## Drawn by shaders/voxel_free.gdshader and seat_plane.gdshader.

const Stage3D := preload("res://src/ui/stage3d.gd")
const Voxel := preload("res://src/art/voxel.gd")
const Folk := preload("res://src/onfoot/folk.gd")
const FREE := preload("res://shaders/voxel_free.gdshader")
const PLANE := preload("res://shaders/seat_plane.gdshader")

var g
var lib                          # stage3d.gd, for its models and its people
var eye := Vector3(0, 26, 54)
var pitch := 0.54                # how far you look down
var wide := 0.9                  # focal length, in heights of the screen
var things := {}                 # key -> what stands there
var sky := false                 # the great window at the end of the hall

## One model or picture: a rectangle of the screen, and the shader does the rest.
class Bit extends Node2D:
	var r := Rect2()
	func _draw():
		if r.has_area():
			draw_rect(r, Color.WHITE)

func _init(game, lib_ = null):
	g = game
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	lib = lib_
	if lib != null:
		return
	lib = Stage3D.new(g)
	lib.visible = false
	add_child(lib)
	if g.get("personal") != null:
		g.personal.apply_tints(lib.vox)

## The end of the hall: a dark wall, and in it the window with the star.
func _draw():
	if not sky:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color("#14080d"))
	var y := -430.0
	var box := func(x0: float, z0: float, x1: float, z1: float, col: Color):
		draw_colored_polygon(PackedVector2Array([at(Vector3(x0, y, z0)), at(Vector3(x1, y, z0)), at(Vector3(x1, y, z1)), at(Vector3(x0, y, z1))]), col)
	box.call(-700.0, 0.0, 700.0, 240.0, Color("#171126"))
	box.call(-262.0, 16.0, 262.0, 240.0, Color("#06050c"))
	var r := RandomNumberGenerator.new()
	r.seed = 4
	for i in range(150):
		draw_circle(at(Vector3(r.randf_range(-258, 258), y, r.randf_range(20, 200))), r.randf_range(0.5, 1.4) * size.y / 900.0, Color(1.0, 0.92, 0.84, r.randf_range(0.2, 0.9)), true, -1.0, true)
	var c := at(Vector3(-70, y, 62))
	var u := scale_at(Vector3(-70, y, 62))
	for i in range(12):
		draw_circle(c, u * (118.0 - i * 8.0), Color(1.0, 0.45 + i * 0.03, 0.16 + i * 0.03, 0.045), true, -1.0, true)
	draw_circle(c, u * 25.0, Color("#ffb04e"), true, -1.0, true)
	draw_circle(c, u * 22.0, Color("#ffdf9c"), true, -1.0, true)
	draw_circle(c, u * 17.0, Color("#fff6dc"), true, -1.0, true)
	for i in range(9):
		var x := -264.0 + i * 66.0
		box.call(x - 2.4, 0.0, x + 2.4, 240.0, Color("#5a3a1c"))
		box.call(x - 2.4, 0.0, x - 1.2, 240.0, Color("#c08a44"))
	for z in [14.0, 96.0]:
		box.call(-264.0, z, 264.0, z + 3.0, Color("#a87638"))

func focal() -> float:
	return minf(size.y, size.x * 0.5625) * wide

## From world to the eye: right, up, towards you.
func way() -> Basis:
	var c := cos(pitch)
	var s := sin(pitch)
	return Basis(Vector3(1, 0, 0), Vector3(0, -s, c), Vector3(0, c, s))

func at(p: Vector3) -> Vector2:
	var q := way() * (p - eye)
	return size * 0.5 + Vector2(q.x, -q.y) * focal() / maxf(-q.z, 0.5)

## How large a world unit is there, on the screen.
func scale_at(p: Vector3) -> float:
	return focal() / maxf(-(way() * (p - eye)).z, 0.5)

## Where on a plane (0..1 each way) a point of the screen is, or INF.
func on_plane(key: String, s: Vector2) -> Vector2:
	var e: Dictionary = things.get(key, {})
	if e.is_empty():
		return Vector2.INF
	var v := s - size * 0.5
	var d := way().transposed() * Vector3(v.x / focal(), -v.y / focal(), -1.0)
	var n: Vector3 = e.u.cross(e.w)
	var t: float = (e.p - eye).dot(n) / d.dot(n)
	if t <= 0.0:
		return Vector2.INF
	var q: Vector3 = eye + d * t - e.p
	return Vector2(q.dot(e.u) / e.u.length_squared(), q.dot(e.w) / e.w.length_squared())

func drop(key: String):
	if things.has(key):
		things[key].bit.queue_free()
		things.erase(key)

func _thing(key: String, shader: Shader) -> Dictionary:
	if not things.has(key):
		var b := Bit.new()
		b.material = ShaderMaterial.new()
		b.material.shader = shader
		add_child(b)
		things[key] = {"bit": b}
	return things[key]

## Stand a model there on its feet. o: yaw, k (size), li, order (drawn that much
## nearer), air (the light it stands in), way (its own axes, in place of yaw).
func put(key: String, model, p: Vector3, o := {}):
	var v: Dictionary = model if model is Dictionary else lib.volume(model)
	if v.is_empty():
		return
	var fresh := not things.has(key)
	var e := _thing(key, FREE)
	e.merge({"vol": v, "p": p, "yaw": float(o.get("yaw", 0.0)), "k": float(o.get("k", 1.0)), "order": float(o.get("order", 0.0))}, true)
	var m: ShaderMaterial = e.bit.material
	if fresh or e.get("tex") != v.tex:
		e.tex = v.tex
		m.set_shader_parameter("palette", load(Voxel.DIR + "palette.png"))
		m.set_shader_parameter("coats", load(Voxel.DIR + "coats.png"))
		m.set_shader_parameter("tints", lib.vox.tints_tex)
		m.set_shader_parameter("atlas", v.tex)
		m.set_shader_parameter("mixed", v.who != null)
		if v.who != null:
			m.set_shader_parameter("who", v.who)
		m.set_shader_parameter("size", v.size)
		m.set_shader_parameter("cols", v.cols)
		m.set_shader_parameter("first", v.first)
		m.set_shader_parameter("key_col", Vector3(1.35, 1.16, 0.9))
		m.set_shader_parameter("fill_col", Vector3(0.34, 0.27, 0.27))
		m.set_shader_parameter("rim_col", Vector3(0.55, 0.32, 0.18))
		m.set_shader_parameter("key_dir", Vector3(-0.3, 0.85, 0.5))
	m.set_shader_parameter("li", int(o.get("li", 0)))
	m.set_shader_parameter("flash", float(o.get("flash", 0.0)))
	var a: Vector3 = o.get("air", Vector3.ONE)
	m.set_shader_parameter("air", a)
	if o.has("way"):
		e.way = o.way
	_seat_thing(e)

func _seat_thing(e: Dictionary):
	var v: Dictionary = e.vol
	var turn: Basis = e.get("way", Basis(Vector3(0, 0, 1), e.yaw))
	var w := way()
	var u: float = float(v.unit) * e.k
	var n := Vector3(v.size)
	var mid := Vector3(n.x * 0.5, n.y * 0.5, 0.0)
	var box := Rect2()
	var hid := false
	for a in range(8):
		var c: Vector3 = e.p + turn * ((Vector3(n.x * (a & 1), n.y * ((a >> 1) & 1), n.z * ((a >> 2) & 1)) - mid) * u)
		if -(w * (c - eye)).z < 1.0:
			hid = true
		var s := at(c) - size * 0.5
		box = Rect2(s, Vector2.ZERO) if a == 0 else box.expand(s)
	if hid:                          # part of it is behind you
		box = Rect2(-size * 0.5, size)
	_show(e, box.grow(1.0))
	var m: ShaderMaterial = e.bit.material
	m.set_shader_parameter("way", w * turn)
	m.set_shader_parameter("mid", mid)
	m.set_shader_parameter("focal", focal())
	m.set_shader_parameter("stand", (w * (eye - e.p)) / u)
	_order(e, e.p + Vector3(0, 0, n.z * u * 0.3))

func _show(e: Dictionary, box: Rect2):
	var b: Bit = e.bit
	b.position = size * 0.5
	box = box.intersection(Rect2(-size * 0.5, size))
	if b.r != box:
		b.r = box
		b.queue_redraw()

func _order(e: Dictionary, p: Vector3):
	e.bit.z_index = clampi(1500 - int((-(way() * (p - eye)).z - float(e.order)) * 4.0), 0, 1500)

## A picture with its top left corner at p, u across and w down.
func plane(key: String, pic, p: Vector3, u: Vector3, w: Vector3, o := {}):
	var e := _thing(key, PLANE)
	e.merge({"p": p, "u": u, "w": w, "order": float(o.get("order", 0.0)), "flat": true}, true)
	var m: ShaderMaterial = e.bit.material
	if pic is Texture2D:
		m.set_shader_parameter("pic", pic)
	m.set_shader_parameter("kind", int(o.get("kind", 0)))
	m.set_shader_parameter("far_at", float(o.get("far", 1e6)))
	m.set_shader_parameter("edge", float(o.get("edge", 0.0)))
	_lay_plane(e)

func _lay_plane(e: Dictionary):
	var b := way()
	var box := Rect2()
	var hid := false
	for a in range(4):
		var c: Vector3 = e.p + e.u * (a & 1) + e.w * (a >> 1)
		hid = hid or -(b * (c - eye)).z < 1.0
		var s := at(c) - size * 0.5
		box = Rect2(s, Vector2.ZERO) if a == 0 else box.expand(s)
	_show(e, Rect2(-size * 0.5, size) if hid else box.grow(1.0))
	var m: ShaderMaterial = e.bit.material
	m.set_shader_parameter("org", b * (e.p - eye))
	m.set_shader_parameter("across", b * e.u)
	m.set_shader_parameter("down", b * e.w)
	m.set_shader_parameter("focal", focal())
	_order(e, e.p + e.u * 0.5 + e.w * 0.5)

## The screen or the eye has changed.
func again():
	for k in things:
		var e: Dictionary = things[k]
		if e.get("flat", false):
			_lay_plane(e)
		else:
			_seat_thing(e)

## Someone, facing yaw (0 to the right, PI / 2 towards you).
func person(key: String, who: Dictionary, p: Vector3, yaw: float, pose := "", legs := "", o := {}):
	var v: Dictionary = lib._lay(JSON.stringify([who, pose, legs]), func(x): Folk.draw(x, who, Vector2.ZERO, 0.0, 0.0, 0.0, 0.0, false, pose, legs))
	o.yaw = yaw
	put(key, v, p, o)
