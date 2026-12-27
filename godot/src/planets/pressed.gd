extends RefCounted
## What big things do to whatever grows: grass and flowers laid flat under a charge, a landing or a
## sweep, that slowly stand up again, and waves of wind that bend them for a moment. It is a small
## picture over the ground, a texel to a square of it: which way (r, g) and when (a) that square was
## last pressed, how hard its length. The plants' own shader reads it once a plant
## (shaders/pressed.gdshaderinc), so nothing is worked out while nobody presses.
##
## Any scene can have one: new(ground), then press() and gust() from the fight, and give() for each
## material that includes pressed.gdshaderinc. The first is the giant stag's meadow (meadow.gd).

const CELL := 12.0                # ground to a texel
const GUSTS := 6
const GUST_T := 0.9               # s a wave of wind lasts

var ground: Rect2
var img: Image
var tex: ImageTexture
var stale := false
var gusts: Array = []             # [where, how far it goes, how hard, when]

func _init(over: Rect2):
	ground = over
	img = Image.create_empty(ceili(over.size.x / CELL), ceili(over.size.y / CELL), false, Image.FORMAT_RGBAF)
	tex = ImageTexture.create_from_image(img)

## How flat something pressed `hard` still lies `age` seconds on. The same sum as the shader's.
static func left(hard: float, age: float) -> float:
	return hard * (1.0 - smoothstep(0.0, 1.0, (age - 4.0 * hard) / (1.5 + 9.0 * hard)))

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
			img.set_pixel(i, j, Color(to.x * k, to.y * k, 0.0, t))
			stale = true

## A wave of wind out from p: a landing, a roar, a blast.
func gust(t: float, p: Vector2, r: float, hard: float):
	gusts.append([p, r, hard, t])
	if gusts.size() > GUSTS:
		gusts.pop_front()

## How flat it lies at p now, 0..1.
func flat(t: float, p: Vector2) -> float:
	var c := Vector2i(((p - ground.position) / CELL).floor())
	if not Rect2i(Vector2i.ZERO, img.get_size()).has_point(c):
		return 0.0
	var x := img.get_pixelv(c)
	return left(Vector2(x.r, x.g).length(), t - x.a)

## Once a frame, before the plants are drawn.
func give(t: float, mats: Array):
	if stale:
		stale = false
		tex.update(img)
	gusts = gusts.filter(func(x): return t - float(x[3]) < GUST_T)
	var at := PackedVector4Array()
	for x in gusts:
		var u: float = (t - float(x[3])) / GUST_T
		at.append(Vector4(x[0].x, x[0].y, float(x[1]) * (1.0 - (1.0 - u) * (1.0 - u)), float(x[2]) * (1.0 - u)))
	for m in mats:
		m.set_shader_parameter("pressed", tex)
		m.set_shader_parameter("pressed_box", Vector4(ground.position.x, ground.position.y, img.get_width() * CELL, img.get_height() * CELL))
		m.set_shader_parameter("pressed_t", t)
		m.set_shader_parameter("gust_n", at.size())
		m.set_shader_parameter("gusts", at)
