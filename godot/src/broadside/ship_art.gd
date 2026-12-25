extends RefCounted
## The ships' pictures on Broadside's cards. They lie on sheets (tools/
## broadside_ships.gd) that are read when needed: only the pictures asked for
## stay in memory, and clear() lets those go. A ship with no picture yet is
## drawn from its model.

const DIR := "res://assets/ui/broadside/"
const CELL := Vector2i(240, 144)
const COLS := 6
const PER := 24                  # a sheet

static var _at := {}             # id -> its number
static var _pics := {}           # id -> Texture2D
static var _lines := {}          # the same as drawings
static var _big := {}
static var _stick := {}          # with a white edge, like a sticker
static var _used := {}           # id -> the part of the picture with the ship on it

static func pic(g, d: Dictionary) -> Texture2D:
	var id := str(d.id)
	if not _pics.has(id):
		load_all(g, [d])
	return _pics.get(id)

## Read several at once, each sheet a single time.
static func load_all(g, cards: Array):
	if _at.is_empty():
		var l = JSON.parse_string(FileAccess.get_file_as_string(DIR + "ships.json"))
		if l is Array:
			for i in range(l.size()):
				_at[str(l[i])] = i
	var by := {}
	for d in cards:
		var id := str(d.id)
		if _pics.has(id):
			continue
		if _at.has(id) and ResourceLoader.exists(DIR + "ships_%d.png" % (_at[id] / PER)):
			by.get_or_add(_at[id] / PER, []).append(id)
		else:
			_pics[id] = g.vworld.thumb(str(d.model), Vector2i(150, 90), -0.42, Color(0, 0, 0, 1), 0.5, 0.66) if g.vworld != null else null
	for sheet in by:
		var tex: Texture2D = ResourceLoader.load(DIR + "ships_%d.png" % sheet, "", ResourceLoader.CACHE_MODE_IGNORE)
		var im: Image = tex.get_image() if tex != null else null
		if im == null or im.is_empty():
			for id in by[sheet]:
				_pics[id] = null
			continue
		for id in by[sheet]:
			var i: int = _at[id] % PER
			var one := im.get_region(Rect2i(Vector2i(i % COLS, i / COLS) * CELL, CELL))
			_used[id] = Rect2(one.get_used_rect())
			_pics[id] = ImageTexture.create_from_image(one)

## The picture cut out as a sticker, with a white edge round the ship.
static func sticker(g, d: Dictionary) -> Texture2D:
	var id := str(d.id)
	if not _stick.has(id):
		var tex := pic(g, d)
		var im: Image = tex.get_image() if tex != null else null
		if im == null or im.is_empty():
			return tex
		if im.is_compressed():
			im.decompress()
		im.convert(Image.FORMAT_RGBA8)
		var all := Rect2i(Vector2i.ZERO, im.get_size())
		var white := Image.create(all.size.x, all.size.y, false, Image.FORMAT_RGBA8)
		white.fill(Color.WHITE)
		var out := Image.create(all.size.x, all.size.y, false, Image.FORMAT_RGBA8)
		for i in range(20):
			out.blit_rect_mask(white, im, all, Vector2i((Vector2.from_angle(TAU * i / 12.0) * (3.4 if i < 12 else 1.7)).round()))
		out.blend_rect(im, all, Vector2i.ZERO)
		out.generate_mipmaps()
		_stick[id] = ImageTexture.create_from_image(out)
	return _stick[id]

## A picture for a large card: its pixels stay sharp. Only the last one is kept.
static func large(g, d: Dictionary) -> Texture2D:
	if _big.get("id", "") != str(d.id):
		var tex := sticker(g, d)
		var im: Image = tex.get_image() if tex != null else null
		if im == null or im.is_empty():
			return tex
		im.clear_mipmaps()
		im.resize(im.get_width() * 3, im.get_height() * 3, Image.INTERPOLATE_NEAREST)
		_big = {"id": str(d.id), "tex": ImageTexture.create_from_image(im)}
	return _big.tex

## The part of a ship's picture to show: small ones a little nearer, and with
## `near` every ship as large as it goes.
static func view(d: Dictionary, near := false) -> Rect2:
	var all := Rect2(Vector2.ZERO, CELL)
	var u: Rect2 = _used.get(str(d.id), Rect2())
	if not u.has_area():
		return all
	var w := maxf(u.size.x, u.size.y * CELL.x / CELL.y)
	w = clampf(w * 0.92 if near else maxf(w * 1.08, CELL.x * 0.8), 40.0, CELL.x)
	var s := Vector2(w, w * CELL.y / CELL.x)
	return Rect2((u.get_center() - s * 0.5).clamp(Vector2.ZERO, all.size - s), s)

## The ship as the yard drew it: pale lines on nothing (the Blueprint edition).
static func drawn(g, d: Dictionary) -> Texture2D:
	var id := str(d.id)
	if not _lines.has(id):
		var tex := pic(g, d)
		var im: Image = tex.get_image() if tex != null else null
		if im == null or im.is_empty():
			return tex
		im.convert(Image.FORMAT_LA8)
		var out := Image.create(im.get_width(), im.get_height(), false, Image.FORMAT_RGBA8)
		for y in range(1, im.get_height() - 1):
			for x in range(1, im.get_width() - 1):
				var c := im.get_pixel(x, y)
				if c.a < 0.3:
					continue
				var a := im.get_pixel(x + 1, y)
				var b := im.get_pixel(x, y + 1)
				var line := absf(c.r - a.r) + absf(c.r - b.r)
				if a.a < 0.3 or b.a < 0.3 or im.get_pixel(x - 1, y).a < 0.3 or im.get_pixel(x, y - 1).a < 0.3:
					line = 1.0
				out.set_pixel(x, y, Color(0.72, 0.88, 1.0, clampf(0.14 + line * 1.5, 0.0, 1.0)))
		_lines[id] = ImageTexture.create_from_image(out)
	return _lines[id]

static func clear():
	_pics.clear()
	_lines.clear()
	_big.clear()
	_stick.clear()
