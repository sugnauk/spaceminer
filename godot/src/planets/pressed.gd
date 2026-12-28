extends RefCounted
## What big things do to whatever grows: grass and flowers laid flat under a charge, a landing or a
## sweep, that slowly stand up again, and waves of wind that bend them for a moment. It is a small
## picture over the ground, a texel to a square of it: which way (r, g) and when (a) that square was
## last pressed, how hard its length (b is the scene's own: flora.gd turf). The plants' own shader reads it once a plant
## (shaders/pressed.gdshaderinc), so nothing is worked out while nobody presses.
##
## Any scene can have one: new(ground), then press() and gust() from the fight, and give() for each
## material that includes pressed.gdshaderinc (the giant stag's meadow, meadow.gd), or lie() and
## wave() for plants placed one by one (flora.gd, every other planet: that one never makes a texture).

const CELL := 12.0                # ground to a texel
const GUSTS := 6
const GUST_T := 0.9               # s a wave of wind lasts

var ground: Rect2
var img: Image
var tex: ImageTexture             # made when a shader first asks
var stale := false
var gusts: Array = []             # [where, how far it goes, how hard, when]

func _init(over: Rect2):
	ground = over
	img = Image.create_empty(ceili(over.size.x / CELL), ceili(over.size.y / CELL), false, Image.FORMAT_RGBAF)

## How flat something pressed `hard` still lies `age` seconds on. The same sum as the shader's.
static func left(hard: float, age: float) -> float:
	return hard * (1.0 - smoothstep(0.0, 1.0, (age - 4.0 * hard) / (1.5 + 9.0 * hard)))

## ... and when it stands again.
static func lasts(hard: float) -> float:
	return 1.5 + 13.0 * hard

## Lays flat what grows within r of the line from a to b (one place: a twice), hard 0..1. It falls
## along `way`, or away from the line when there is none.
func press(t: float, a: Vector2, b: Vector2, r: float, hard: float, way := Vector2.ZERO):
	var box := Rect2(a, Vector2.ZERO).expand(b).grow(r)
	var lo := Vector2i(((box.position - ground.position) / CELL).floor()).clamp(Vector2i.ZERO, img.get_size() - Vector2i.ONE)
	var hi := Vector2i(((box.end - ground.position) / CELL).floor()).clamp(Vector2i.ZERO, img.get_size() - Vector2i.ONE)
	for j in range(lo.y, hi.y + 1):
		for i in range(lo.x, hi.x + 1):
			var p := ground.position + (Vector2(i, j) + Vector2(0.5, 0.5)) * CELL
			var out := p - Geometry2D.get_closest_point_to_segment(p, a, b)
			var k := hard * clampf(2.2 * (1.0 - out.length() / r), 0.0, 1.0)
			if k <= 0.03:
				continue
			var was := img.get_pixel(i, j)
			if left(Vector2(was.r, was.g).length(), t - was.a) > k:
				continue
			var to := (out.normalized() * (0.75 if way != Vector2.ZERO else 1.0) * minf(1.0, out.length() / CELL) + way.normalized()).normalized()
			if to == Vector2.ZERO:
				to = Vector2.RIGHT
			img.set_pixel(i, j, Color(to.x * k, to.y * k, was.b, t))
			stale = true

## A wave of wind out from p: a landing, a roar, a blast.
func gust(t: float, p: Vector2, r: float, hard: float):
	gusts.append([p, r, hard, t])
	if gusts.size() > GUSTS:
		gusts.pop_front()

## The square of the picture p is in.
func square(p: Vector2) -> Vector2i:
	return Vector2i(((p - ground.position) / CELL).floor())

## Which way what stands in a square leans now, as long as it lies flat (0..1).
func lie(t: float, c: Vector2i) -> Vector2:
	if c.x < 0 or c.y < 0 or c.x >= img.get_width() or c.y >= img.get_height():
		return Vector2.ZERO
	var x := img.get_pixelv(c)
	var way := Vector2(x.r, x.g)
	return way.normalized() * left(way.length(), t - x.a)

## How flat it lies at p now, 0..1.
func flat(t: float, p: Vector2) -> float:
	return lie(t, square(p)).length()

## The waves of wind under way: [where (x, y), how far out by now, how hard still].
func waves(t: float) -> PackedVector4Array:
	var at := PackedVector4Array()
	if gusts.is_empty():
		return at
	gusts = gusts.filter(func(x): return t - float(x[3]) < GUST_T)
	for x in gusts:
		var u: float = (t - float(x[3])) / GUST_T
		at.append(Vector4(x[0].x, x[0].y, float(x[1]) * (1.0 - (1.0 - u) * (1.0 - u)), float(x[2]) * (1.0 - u)))
	return at

## How those bend what stands at p: the shader's sum.
static func wave(at: PackedVector4Array, p: Vector2) -> Vector2:
	var o := Vector2.ZERO
	for x in at:
		var d := p - Vector2(x.x, x.y)
		var far := d.length()
		o += d / maxf(far, 1.0) * x.w * (1.0 - smoothstep(0.0, 70.0, absf(far - x.z)))
	return o

## Once a frame, before the plants are drawn.
func give(t: float, mats: Array):
	if tex == null:
		tex = ImageTexture.create_from_image(img)
	elif stale:
		tex.update(img)
	stale = false
	var at := waves(t)
	for m in mats:
		m.set_shader_parameter("pressed", tex)
		m.set_shader_parameter("pressed_box", Vector4(ground.position.x, ground.position.y, img.get_width() * CELL, img.get_height() * CELL))
		m.set_shader_parameter("pressed_t", t)
		m.set_shader_parameter("gust_n", at.size())
		m.set_shader_parameter("gusts", at)
