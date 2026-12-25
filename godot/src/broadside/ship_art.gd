extends RefCounted
## The ships' pictures on Broadside's cards, and the places behind them. They lie
## one after the other in one file (tools/broadside_pack.py) and are read one by
## one: only the pictures asked for are ever in memory, and clear() lets those
## go. A ship with no picture yet is drawn from its model.

const FILE := "res://assets/ui/broadside/pictures.vol"
const CELL := Vector2i(240, 144)
const COLS := 6                  # on the sheets in art/broadside
const PER := 24                  # a sheet

static var _at := {}             # id -> [where it begins, how long it is]
static var _start := 0           # where the pictures begin in the file
static var _pics := {}           # id -> Texture2D
static var _lines := {}          # the same as drawings
static var _gold := {}           # cast in gold
static var _big := {}
static var _used := {}           # id -> the part of the picture with the ship on it

static func pic(g, d: Dictionary) -> Texture2D:
	var id := str(d.id)
	if not _pics.has(id):
		load_all(g, [d])
	return _pics.get(id)

## What there is a picture of: ships by id, places as "@" and their number.
static func index() -> Dictionary:
	if _at.is_empty():
		var f := FileAccess.open(FILE, FileAccess.READ)
		if f != null:
			var n := f.get_32()
			_at = JSON.parse_string(f.get_buffer(n).get_string_from_utf8())
			_start = 4 + n
	return _at

static func read(key: String) -> Image:
	var e = index().get(key)
	if e == null:
		return null
	var f := FileAccess.open(FILE, FileAccess.READ)
	f.seek(_start + int(e[0]))
	var im := Image.new()
	return im if im.load_webp_from_buffer(f.get_buffer(int(e[1]))) == OK else null

static func load_all(g, cards: Array):
	for d in cards:
		var id := str(d.id)
		if _pics.has(id):
			continue
		var im := read(id)
		if im == null:
			_pics[id] = g.vworld.thumb(str(d.model), Vector2i(150, 90), -0.42, Color(0, 0, 0, 1), 0.5, 0.66) if g.vworld != null else null
			continue
		_used[id] = Rect2(im.get_used_rect())
		_pics[id] = ImageTexture.create_from_image(im)

## A picture for a large card: its pixels stay sharp. Only the last one is kept.
static func large(g, d: Dictionary) -> Texture2D:
	if _big.get("id", "") != str(d.id):
		var tex := pic(g, d)
		var im: Image = tex.get_image() if tex != null else null
		if im == null or im.is_empty():
			return tex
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

## The ship as if cast in gold (the Champion edition).
static func cast(g, d: Dictionary) -> Texture2D:
	var id := str(d.id)
	if not _gold.has(id):
		var tex := pic(g, d)
		var im: Image = tex.get_image() if tex != null else null
		if im == null or im.is_empty():
			return tex
		im.convert(Image.FORMAT_RGBA8)
		var ramp := [Color("#1c0f04"), Color("#6b3f0e"), Color("#b57a1f"), Color("#f0bb4a"), Color("#fff3c8")]
		for y in range(im.get_height()):
			for x in range(im.get_width()):
				var q := im.get_pixel(x, y)
				if q.a > 0.02:
					var l := pow(clampf(q.get_luminance() * 0.55 + maxf(q.r, maxf(q.g, q.b)) * 0.45, 0.0, 1.0), 0.8) * 3.999
					im.set_pixel(x, y, Color(ramp[int(l)].lerp(ramp[int(l) + 1], fposmod(l, 1.0)), q.a))
		_gold[id] = ImageTexture.create_from_image(im)
	return _gold[id]

static func clear():
	_gold.clear()
	_pics.clear()
	_lines.clear()
	_big.clear()
