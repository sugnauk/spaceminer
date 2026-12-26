extends RefCounted
## Wings and body in one piece: a flat model that is bent along its y while it
## is drawn (voxel.gdshader skin_at), so a wingbeat runs through it without a
## joint. It is a limb in every other way (art/limbs.gd): voxel.gd put_limb()
## with what bend() gives draws it. Used by planets/giants/ray_body.gd.
##
## Its shape is given as it goes out from the middle, a side at a time; the
## shader asks the other way round (which part of the model is over here?), so
## bend() lays it out again in even steps across.

const ROWS := 24                  # such things on screen at once
const KNOTS := 33
const HEAD := 7
const WIDE := HEAD + KNOTS
static var data := PackedFloat32Array()
static var tex: ImageTexture
static var n := 0
static var frame := -1
static var dirty := false

static func table() -> ImageTexture:
	if tex == null:
		data.resize(ROWS * WIDE * 4)
		tex = ImageTexture.create_from_image(_image())
	return tex

static func _image() -> Image:
	return Image.create_from_data(WIDE, ROWS, false, Image.FORMAT_RGBAF, data.to_byte_array())

static func commit():
	if dirty:
		dirty = false
		tex.update(_image())

## size: the model in its own cells; mid: the height of its middle line.
## sides: [left, right], each a list from the middle out of [how far along the
## model, how far across it reaches now, how high it is there, height gained
## per cell forward, how far it is swept back (under 0)], all in cells.
## lit: {veins: [[3 a side], ...], beat: phase, charge, gold: [left, right],
## 0..1, how far the veins alight on that side have turned gold, mark: 0..1, the same for a
## patch of material 203 on it, veil: [how far its hind part ripples, the time in
## that ripple, how far it is blown to its right, how far up], in cells}.
## Gives what put_limb() wants: [row, the low and the high corner it fits in].
static func bend(size: Vector3, mid: float, sides: Array, lit: Dictionary) -> Array:
	table()
	var now := Engine.get_process_frames()
	if now != frame:
		frame = now
		n = 0
	var row := mini(n, ROWS - 1)
	n += 1
	var all: Array = []                                         # from the left tip to the right one
	for i in range(sides[0].size() - 1, 0, -1):
		var q: Array = sides[0][i]
		all.append([-float(q[0]), -float(q[1]), q[2], q[3], q[4]])
	for q in sides[1]:
		all.append(q)
	var a: float = all[0][1]
	var b: float = all[-1][1]
	var step := (b - a) / (KNOTS - 1)
	var e := row * WIDE * 4
	var lo := Vector3(-size.x * 0.5, a, 0.0)
	var hi := Vector3(size.x * 0.5, b, size.z)
	var j := 0
	var veil: Array = lit.get("veil", [0.0, 0.0, 0.0, 0.0])
	for i in range(KNOTS):
		var y := a + step * i
		while j < all.size() - 2 and float(all[j + 1][1]) < y:
			j += 1
		var p: Array = all[j]
		var q: Array = all[j + 1]
		var k := clampf((y - float(p[1])) / maxf(1e-4, float(q[1]) - float(p[1])), 0.0, 1.0)
		var v := [lerpf(p[0], q[0], k), lerpf(p[2], q[2], k), lerpf(p[3], q[3], k), lerpf(p[4], q[4], k)]
		var o := e + (HEAD + i) * 4
		data[o] = v[0] + size.y * 0.5
		data[o + 1] = v[1]
		data[o + 2] = v[2]
		data[o + 3] = v[3]
		var tw := absf(v[2]) * size.x * 0.5
		var steep := maxf(1.0, absf(float(q[0]) - float(p[0])) / maxf(1e-4, float(q[1]) - float(p[1])))
		var fat := minf(steep, 5.0) * size.z * 0.5 * clampf(1.2 - absf(v[0]) / (size.y * 0.5), 0.25, 1.0)
		lo.z = minf(lo.z, mid + v[1] - tw - fat)
		hi.z = maxf(hi.z, mid + v[1] + tw + fat)
		lo.x = minf(lo.x, v[3] - size.x * 0.5)
		hi.x = maxf(hi.x, v[3] + size.x * 0.5)
	lo -= Vector3(0, absf(veil[2]) + float(veil[0]) * 0.6, absf(veil[3]) + float(veil[0]) * 1.5)
	hi += Vector3(0, absf(veil[2]) + float(veil[0]) * 0.6, absf(veil[3]) + float(veil[0]) * 1.5)
	var put := func(at: int, q: Array):
		for i in range(4):
			data[e + at * 4 + i] = q[i]
	var ve: Array = lit.veins
	put.call(0, [a + size.y * 0.5, 1.0 / step, float(KNOTS), size.x * 0.5])
	for s in range(2):
		put.call(1 + s, [ve[s][0], ve[s][1], ve[s][2], fposmod(float(lit.get("beat", 0.0)), TAU)])
	put.call(3, [float(lit.get("charge", 0.0)), mid, float(lit.get("live", 0.0)), float(lit.get("mark", 0.0))])
	put.call(4, [lo.x + size.x * 0.5, a + size.y * 0.5, lo.z, float((lit.get("gold", [0.0, 0.0]) as Array)[0])])
	put.call(5, [hi.x + size.x * 0.5, b + size.y * 0.5, hi.z, float((lit.get("gold", [0.0, 0.0]) as Array)[1])])
	put.call(6, veil)
	dirty = true
	return [row, lo, hi]
