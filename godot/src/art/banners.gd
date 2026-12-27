extends RefCounted
## What hangs on walls that face south, of two sorts, by name:
##
##  * a board: a voxel model built like a shop sign (art/voxel/pipeline/
##    ad_signs.py, vx_as_<name>), "tube_..." a neon drawing on a dark panel for
##    cities, "relief_..." the thing in blocks for everywhere else. Every advert.
##  * a painting (assets/posters, by tools/posters.py and murals.py with its bars
##    and shadow): murals, memorials and what your deeds put up.
##
## Any scene that draws with voxel.gd can hang one: call hang() from its voxel
## draw each frame. One draw call either way.

const DIR := "res://assets/posters/"
const TALL := 1.13                     # hung this much taller than painted: it is seen from above

static var kept := {}
const KEEP := 90                       # shrunk pictures kept
const KEEP_LEAN := 30                  # on a phone
const Packed := preload("res://src/art/packed_tex.gd")

const BOARDS := "res://assets/ad_boards.json"
const VOX := 1.5                       # a voxel, world units
const LEANS := 1.55                    # a board tips back to the camera: it fills this much more wall than it is high
const NONE := Color(0, 0, 0, 1)
static var boards := {}                # name -> [wide, high (voxels), the colour of its tubes]

static func board(nm: String) -> bool:
	if boards.is_empty():
		var f := FileAccess.open(BOARDS, FileAccess.READ)
		boards = JSON.parse_string(f.get_as_text()) if f != null else {"": []}
	return boards.has(nm)

## The board of an advert for a city or for anywhere else, the painting of that
## name if it has none, "" if there is neither.
static func look(nm: String, city: bool) -> String:
	if board(nm):                          # a mural is the same everywhere
		return nm
	var b := ("tube_" if city else "relief_") + nm
	return b if board(b) else (nm if picture(nm) != null else "")

## How wide a board is at the size of the game's own blocks.
static func natural(nm: String) -> float:
	return float(boards[nm][0]) * VOX if board(nm) else 0.0

static var frame_no := -1              # one new picture is made a frame, the rest wait their turn
static var small := {}                 # "name step" -> the picture at about the size it is shown

## The painting. In a browser this is a blank that only knows its size: the
## whole picture never goes on the graphics card, just the smaller one shown.
static func picture(nm: String) -> Texture2D:
	if not kept.has(nm):
		var path := DIR + nm + ".webp"
		var size := Packed.size_of_file(path) if Packed.on else Vector2i.ZERO
		if size.x > 0:
			var blank := PlaceholderTexture2D.new()
			blank.size = size
			kept[nm] = blank
			return blank
		kept[nm] = load(path) if ResourceLoader.exists(path) else null
	return kept[nm]

## The light a neon-framed one throws, black for one without.
static var tubes := {}
static func tube(nm: String) -> Color:
	if board(nm):
		return Color8(int(boards[nm][2]), int(boards[nm][3]), int(boards[nm][4]))
	if tubes.is_empty():
		var f := FileAccess.open(DIR + "tubes.json", FileAccess.READ)
		tubes = JSON.parse_string(f.get_as_text()) if f != null else {"": [0, 0, 0]}
	var c: Array = tubes.get(nm, [0, 0, 0])
	return Color8(int(c[0]), int(c[1]), int(c[2]))

## How tall a banner `wide` across hangs, in world units.
static func height(nm: String, wide: float) -> float:
	if board(nm):
		return wide * LEANS * float(boards[nm][1]) / float(boards[nm][0])
	var t := picture(nm)
	return wide * TALL * t.get_height() / t.get_width() if t != null else 0.0

## foot: the wall's foot under the banner's middle; up: how high above that its
## lower edge hangs; order: as voxel.gd put() (left out, just before the wall);
## turn: the way the wall runs, 0 for straight across the screen. stand: a board
## on its own legs there instead of on a wall.
static func hang(v, nm: String, foot: Vector2, up: float, wide: float, order = null, turn := 0.0, stand := false):
	if board(nm):
		var k := wide / natural(nm)
		if not stand:                      # its face stands this far before its middle
			up += (1.5 + (float(boards[nm][1]) + 2.0) / 4.0) * VOX * k / maxf(float(v.view_tan), 0.1)
		v.put("vx_as_" + nm, foot + Vector2(0, 0.0 if stand else 2.0), turn, k, NONE, up, float(order) if order != null else foot.y + 0.5)
		return
	var t := picture(nm)
	if t == null:
		return
	var tall := height(nm, wide) * float(v.view_tan)
	var r := Rect2(foot.x - wide * 0.5, foot.y - up * float(v.view_tan) - tall, wide, tall)
	_put(v, nm, t, r, float(order) if order != null else foot.y + 0.5, turn)

static func _put(v, nm: String, t: Texture2D, r: Rect2, order: float, turn := 0.0):
	var wide := r.size.x
	# nearest-pixel drawing would tear up a picture shown smaller than it is, so
	# it is shrunk well once for each step of the zoom
	var step := ceilf(log(maxf(v.get_global_transform_with_canvas().get_scale().x * wide, 8.0)) / log(2.0) * 4.0) / 4.0
	var px := roundi(pow(2.0, step))
	var blank := t is PlaceholderTexture2D
	if px < t.get_width() or blank:
		px = mini(px, t.get_width())
		var id := "%s %d" % [nm, px]
		if not small.has(id):
			if frame_no == Engine.get_process_frames():
				if not blank:
					v.put_picture(t, r, Rect2(Vector2.ZERO, t.get_size()), order, false, turn)
				return
			frame_no = Engine.get_process_frames()
			if small.size() >= (KEEP_LEAN if Packed.on and Packed.lean() else KEEP):
				small.erase(small.keys()[0])
			var im := Packed.source(DIR + nm + ".webp") if blank else t.get_image()
			if im == null:                   # headless
				return
			if im.is_compressed():
				im.decompress()
			im.resize(px, maxi(1, roundi(px * r.size.y / wide)), Image.INTERPOLATE_LANCZOS)
			small[id] = ImageTexture.create_from_image(im)
		t = small[id]
	v.put_picture(t, r, Rect2(Vector2.ZERO, t.get_size()), order, false, turn)
