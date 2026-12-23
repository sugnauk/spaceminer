extends RefCounted
## Painted advert banners hung on walls: a flat picture (assets/posters, painted
## by tools/posters.py with its bars and shadow) stood up against a wall that
## faces south. Any scene that draws with voxel.gd can hang one: call hang() from
## its voxel draw each frame. One draw call a banner.

const DIR := "res://assets/posters/"
const TALL := 1.13                     # hung this much taller than painted: it is seen from above

static var kept := {}
const KEEP := 90                       # shrunk pictures kept

static var frame_no := -1              # one new picture is made a frame, the rest wait their turn
static var small := {}                 # "name step" -> the picture at about the size it is shown

static func picture(nm: String) -> Texture2D:
	if not kept.has(nm):
		var path := DIR + nm + ".webp"
		kept[nm] = load(path) if ResourceLoader.exists(path) else null
	return kept[nm]

## The light a neon-framed one throws, black for one without.
static var tubes := {}
static func tube(nm: String) -> Color:
	if tubes.is_empty():
		var f := FileAccess.open(DIR + "tubes.json", FileAccess.READ)
		tubes = JSON.parse_string(f.get_as_text()) if f != null else {"": [0, 0, 0]}
	var c: Array = tubes.get(nm, [0, 0, 0])
	return Color8(int(c[0]), int(c[1]), int(c[2]))

## How tall a banner `wide` across hangs, in world units.
static func height(nm: String, wide: float) -> float:
	var t := picture(nm)
	return wide * TALL * t.get_height() / t.get_width() if t != null else 0.0

## foot: the wall's foot under the banner's middle; up: how high above that its
## lower edge hangs; order: as voxel.gd put() (left out, just before the wall);
## turn: the way the wall runs, 0 for straight across the screen.
static func hang(v, nm: String, foot: Vector2, up: float, wide: float, order = null, turn := 0.0):
	var t := picture(nm)
	if t == null:
		return
	var tall := height(nm, wide) * float(v.view_tan)
	var r := Rect2(foot.x - wide * 0.5, foot.y - up * float(v.view_tan) - tall, wide, tall)
	_put(v, nm, t, r, float(order) if order != null else foot.y + 0.5, turn)

## The same laid flat on the ground (paint), its middle at `at`.
static func lay(v, nm: String, at: Vector2, up: float, wide: float, order: float):
	var t := picture(nm)
	if t == null:
		return
	var tall := wide * t.get_height() / t.get_width()
	_put(v, nm, t, Rect2(at.x - wide * 0.5, at.y - up * float(v.view_tan) - tall * 0.5, wide, tall), order)

static func _put(v, nm: String, t: Texture2D, r: Rect2, order: float, turn := 0.0):
	var wide := r.size.x
	# nearest-pixel drawing would tear up a picture shown smaller than it is, so
	# it is shrunk well once for each step of the zoom
	var step := ceilf(log(maxf(v.get_global_transform_with_canvas().get_scale().x * wide, 8.0)) / log(2.0) * 4.0) / 4.0
	var px := roundi(pow(2.0, step))
	if px < t.get_width():
		var id := "%s %d" % [nm, px]
		if not small.has(id):
			if frame_no == Engine.get_process_frames():
				v.put_picture(t, r, Rect2(Vector2.ZERO, t.get_size()), order, false, turn)
				return
			frame_no = Engine.get_process_frames()
			if small.size() >= KEEP:
				small.erase(small.keys()[0])
			var im := t.get_image()
			if im == null:                   # headless
				return
			if im.is_compressed():
				im.decompress()
			im.resize(px, maxi(1, roundi(px * r.size.y / wide)), Image.INTERPOLATE_LANCZOS)
			small[id] = ImageTexture.create_from_image(im)
		t = small[id]
	v.put_picture(t, r, Rect2(Vector2.ZERO, t.get_size()), order, false, turn)
