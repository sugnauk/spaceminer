extends MultiMeshInstance2D
## Far rocks: when the camera is zoomed out, rocks that would cover only a few
## pixels are drawn as one batch of soft dots (a single draw call) instead of
## one voxel-shaded quad each. This is what keeps the zoomed-out orbital view
## fast: a full ring is about 1,000 rocks, and every voxel quad used to be its
## own draw call with its own texture.
## Visual only: reads rock state, never changes it.

const FAR_ZOOM := 0.45       # below this zoom, small rocks may turn into dots
const FAR_PX := 7.0          # rocks smaller than this on screen (radius, px) become dots
const STRIDE := 12           # floats per instance: 2D transform (8) + colour (4)

var g
var buf := PackedFloat32Array()
var n := 0
var cap := 0
var tints := {}              # resource index -> dot colour
var off := "--no-far" in OS.get_cmdline_user_args()   # dev: compare against the old drawing

func _init(game):
	g = game
	name = "FarRocks"
	show_behind_parent = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	texture = _dot_texture()
	var mesh := QuadMesh.new()
	mesh.size = Vector2(1, 1)
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_2D
	multimesh.use_colors = true
	multimesh.mesh = mesh
	_grow(256)

static func _dot_texture() -> Texture2D:
	var s := 16
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	var c := Vector2(s, s) / 2.0
	for y in range(s):
		for x in range(s):
			var d := (Vector2(x + 0.5, y + 0.5) - c).length() / (s / 2.0)
			var a := clampf((1.0 - d) * 6.0, 0.0, 1.0)
			# a little top-left light so dots read as lumps, not flat discs
			var lit := clampf(1.05 - (float(x + y) / float(2 * s)) * 0.35, 0.0, 1.0)
			img.set_pixel(x, y, Color(lit, lit, lit, a))
	return ImageTexture.create_from_image(img)

func _grow(want: int):
	cap = maxi(want, cap * 2)
	multimesh.instance_count = cap
	buf.resize(cap * STRIDE)

## True when far-rock drawing is active at the current zoom.
func active() -> bool:
	return g != null and not off and z() < FAR_ZOOM

## The zoom the camera is drawing at this frame (g.zoom is the eased target
## of the simulation, which can run ahead of the camera while paused).
func z() -> float:
	return g.camera.zoom.x if g.camera != null else float(g.zoom)

## Should this rock be a dot this frame? Damaged rocks stay voxel so craters
## and fracture show; formations stay voxel so their layers read.
func wants(r: Dictionary) -> bool:
	if float(r.size) * z() >= FAR_PX:
		return false
	if float(r.hp) < float(r.max) * 0.999 or r.has("layers"):
		return false
	return true

func begin():
	n = 0

func add(p: Vector2, size: float, t: int):
	var col: Color = tints.get(t, Color(0, 0, 0, 0))
	if col.a == 0.0:
		var base := Color(0.36, 0.34, 0.32)
		col = base.lerp(g.res_color(t), 0.35)
		col.a = 1.0
		tints[t] = col
	add_col(p, size * 1.7, col)

## A dot of any colour and diameter (small vehicles use this when zoomed out).
func add_col(p: Vector2, d: float, col: Color):
	if n >= cap:
		_grow(n + 1)
	var o := n * STRIDE
	buf[o] = d
	buf[o + 1] = 0.0
	buf[o + 2] = 0.0
	buf[o + 3] = p.x
	buf[o + 4] = 0.0
	buf[o + 5] = d
	buf[o + 6] = 0.0
	buf[o + 7] = p.y
	buf[o + 8] = col.r
	buf[o + 9] = col.g
	buf[o + 10] = col.b
	buf[o + 11] = col.a
	n += 1

func finish():
	multimesh.buffer = buf
	multimesh.visible_instance_count = n
