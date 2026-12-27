extends RefCounted
## Parts of the giant beasts (planets/giants/): one model a joint, turned any
## way in space and drawn where the pose puts it, so a body bends, coils and
## strikes without a frame drawn for each move. voxel.gd put_limb() is how to
## draw one; the turns go to the shader in a small table, a row a part
## (voxel.gdshader limb_vox).

const ROWS := 340                 # parts on screen at once
const WIDE := 8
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

## Writes one part's row. size: the model's voxels; pivot: from its middle and
## its foot. Returns [row, the box it covers about its pivot, how far the
## pivot stands above the foot of that box, the box's height], or [] when the
## table is full, or none of it is above the ground (given from the
## pivot). upto: nothing of the model past this x, from its middle, is drawn.
## bent: [its row, low corner, high corner] of one that art/bent.gd bends: the
## box it fits in then, from the model's middle and foot. on: [corner, scale,
## box] of the painted hull this is a wing of, so that its pattern runs on over
## the wing (shaders/ship_pattern.gdshaderinc), all in the hull's voxels.
## part: [low corner, high corner], from the model's middle and foot: only this
## much of it is drawn (a joint cut out of a standing person, onfoot/rig.gd).
static func keep(size: Vector3, way: Basis, pivot: Vector3, ground := -INF, upto := INF, bent := [], on := [], part := []) -> Array:
	table()
	var now := Engine.get_process_frames()
	if now != frame:
		frame = now
		n = 0
	if n >= ROWS:
		return []
	var lo := Vector3(-size.x * 0.5, -size.y * 0.5, 0.0) if bent.is_empty() else bent[1] as Vector3
	var hi := Vector3(size.x * 0.5, size.y * 0.5, size.z) if bent.is_empty() else bent[2] as Vector3
	if not part.is_empty():
		lo = part[0]
		hi = part[1]
	var big := hi - lo
	var mid := way * ((lo + hi) * 0.5 - pivot)                  # the model's middle, from the pivot
	var half := way.x.abs() * big.x * 0.5 + way.y.abs() * big.y * 0.5 + way.z.abs() * big.z * 0.5 + Vector3.ONE
	var foot := ceilf(half.z - mid.z)                          # pivot this far above the box's foot
	var tall := ceilf(foot + mid.z + half.z)
	# box voxel -> model voxel: turn back, then to the model's own corner. The
	# shader counts the box's x, y from the model's own texel corner.
	var back := way.inverse()
	var o := Vector3(size.x * 0.5, size.y * 0.5, foot)
	var to := pivot + Vector3(size.x * 0.5, size.y * 0.5, 0.0) - back * o
	var cut := maxf(0.0, foot + ground)
	if cut >= tall:
		return []
	var e := n * WIDE * 4
	data[e] = tall
	data[e + 1] = size.z + (0.0 if bent.is_empty() else 1000.0 * (int(bent[0]) + 1))
	data[e + 2] = cut
	data[e + 3] = clampf(size.x * 0.5 + upto, 0.0, size.x)
	for i in range(3):
		var r := Vector3(back.x[i], back.y[i], back.z[i])
		data[e + 4 + i * 4] = r.x
		data[e + 5 + i * 4] = r.y
		data[e + 6 + i * 4] = r.z
		data[e + 7 + i * 4] = to[i]
	var c: Vector3 = on[0] if not on.is_empty() else Vector3.ZERO
	var b: Vector3 = on[2] if not on.is_empty() else Vector3.ZERO
	for i in range(3):
		data[e + 16 + i] = c[i]
		data[e + 20 + i] = b[i]
	for i in range(3):
		data[e + 24 + i] = lo[i] + (size[i] * 0.5 if i < 2 else 0.0) if not part.is_empty() else 0.0
		data[e + 28 + i] = hi[i] + (size[i] * 0.5 if i < 2 else 0.0) if not part.is_empty() else 0.0
	data[e + 19] = float(on[1]) if not on.is_empty() else 0.0
	dirty = true
	n += 1
	return [n - 1, Rect2((Vector2(mid.x - half.x, mid.y - half.y)).floor(), (Vector2(half.x, half.y) * 2.0).ceil() + Vector2.ONE), foot, tall]

## Axes for a part that points along d (its own x), with its back (its own z)
## as near to up as that leaves.
static func aim(d: Vector3, up := Vector3(0, 0, 1)) -> Basis:
	var x := d.normalized()
	var y := up.cross(x)
	if y.length_squared() < 1e-6:
		y = Vector3(0, 1, 0).cross(x)
	y = y.normalized()
	return Basis(x, y, x.cross(y))

## How strongly the part called n glows, out of {the start of a name: how
## strongly} (onfoot/duel.gd glows()).
static func gold_of(all: Dictionary, n: String) -> float:
	for k: String in all:
		if n.begins_with(k):
			return all[k]
	return 0.0
