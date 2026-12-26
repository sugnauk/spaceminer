extends RefCounted
## Pictures built of little lit blocks: what the old machines have on their
## screens, and their lettering. A picture is a list of rows, a letter a block
## (its colour from a table, "." nothing). Each is drawn once into a small
## texture and kept while a machine is on (clear()).

const PX := 6                    # texture pixels a block
const COLS := {"g": Color("#5fe08a"), "G": Color("#2f9a5a"), "p": Color("#ff6fb5"), "P": Color("#a83a78"), "v": Color("#a07cff"), "V": Color("#5b3fb0"),
	"c": Color("#6fe3f2"), "C": Color("#2f8fa8"), "w": Color("#f4f1e6"), "W": Color("#a9b2c2"), "d": Color("#7b859b"), "D": Color("#565f75"), "r": Color("#f2604f"), "R": Color("#9c2f2c"),
	"y": Color("#ffce5c"), "Y": Color("#b98226"), "k": Color("#1c2030"), "b": Color("#4c7cf0"), "B": Color("#27418f")}
const FONT := {
	"A": ".x.x.xxxxx.xx.x", "B": "xx.x.xxx.x.xxx.", "C": ".xxx..x..x...xx", "D": "xx.x.xx.xx.xxx.", "E": "xxxx..xx.x..xxx", "F": "xxxx..xx.x..x..", "G": ".xxx..x.xx.x.xx",
	"H": "x.xx.xxxxx.xx.x", "I": "xxx.x..x..x.xxx", "J": "..x..x..xx.x.x.", "K": "x.xx.xxx.x.xx.x", "L": "x..x..x..x..xxx", "O": "xxxx.xx.xx.xxxx", "P": "xx.x.xxx.x..x..",
	"R": "xx.x.xxx.x.xx.x", "S": ".xxx...x...xxx.", "T": "xxx.x..x..x..x.", "U": "x.xx.xx.xx.xxxx", "V": "x.xx.xx.xx.x.x.", "X": "x.xx.x.x.x.xx.x", "Y": "x.xx.x.x..x..x.",
	"Z": "xxx..x.x.x..xxx", "0": "xxxx.xx.xx.xxxx", "1": ".x.xx..x..x.xxx", "2": "xx...x.x.x..xxx", "3": "xx...x.x...xxx.", "4": "x.xx.xxxx..x..x", "5": "xxxx..xx...xxx.",
	"6": ".xxx..xxxx.xxxx", "7": "xxx..x.x..x..x.", "8": "xxxx.xxxxx.xxxx", "9": "xxxx.xxxx..xxx.", "-": "......xxx......", ".": ".............x.", ":": "....x.....x....", "!": ".x..x..x.....x.", "+": "....x.xxx.x....", "'": ".x..x.........."}
const WIDE := {"M": ["x...x", "xx.xx", "x.x.x", "x...x", "x...x"], "N": ["x..x", "xx.x", "x.xx", "x..x", "x..x"], "W": ["x...x", "x...x", "x.x.x", "xx.xx", "x...x"], "Q": ["xxx.", "x.x.", "x.x.", "xxx.", "..xx"]}

static var _made := {}

static func clear():
	_made.clear()

## The texture of a picture. tint paints every "x"; lit is white all over, for a hit.
static func tex(rows: Array, tint := Color.WHITE, lit := false) -> ImageTexture:
	var key := "%s|%s|%s" % ["/".join(rows), tint.to_html(), lit]
	if not _made.has(key):
		var w := 0
		for r in rows:
			w = maxi(w, (r as String).length())
		var img := Image.create(w * PX, rows.size() * PX, false, Image.FORMAT_RGBA8)
		for y in range(rows.size()):
			for x in range((rows[y] as String).length()):
				var ch: String = rows[y][x]
				if ch == "." or ch == " ":
					continue
				var c: Color = Color.WHITE if lit else COLS.get(ch, tint)
				var at := Vector2i(x, y) * PX
				img.fill_rect(Rect2i(at, Vector2i(PX, PX)), c.darkened(0.38))           # the side in shade
				img.fill_rect(Rect2i(at, Vector2i(PX - 1, PX - 1)), c)
				img.fill_rect(Rect2i(at, Vector2i(PX - 1, 1)), c.lightened(0.45))      # the lit top edge
				img.fill_rect(Rect2i(at, Vector2i(1, PX - 1)), c.lightened(0.2))
		_made[key] = ImageTexture.create_from_image(img)
	return _made[key]

## A picture with its middle at p, a block u wide.
static func put(ci: CanvasItem, rows: Array, p: Vector2, u: float, tint := Color.WHITE, lit := false, fade := 1.0):
	var t := tex(rows, tint, lit)
	var s := Vector2(t.get_size()) / PX * u
	ci.draw_texture_rect(t, Rect2(p - s * 0.5, s), false, Color(1, 1, 1, fade))

static func _letter(ch: String) -> Array:
	if WIDE.has(ch):
		return WIDE[ch]
	var f: String = FONT.get(ch, "")
	return [] if f == "" else [f.substr(0, 3), f.substr(3, 3), f.substr(6, 3), f.substr(9, 3), f.substr(12, 3)]

static func width(text: String, u: float) -> float:
	var w := 0.0
	for ch in text.to_upper():
		var l := _letter(ch)
		w += (2.0 if l.is_empty() else float((l[0] as String).length()) + 1.0) * u
	return maxf(0.0, w - u)

## Lettering five blocks high, its top at p.y. align: 0 from p, 1 round it, 2 up to it.
static func text(ci: CanvasItem, words: String, p: Vector2, u: float, tint: Color, align := 0, fade := 1.0):
	var x := p.x - width(words, u) * 0.5 * align
	for ch in words.to_upper():
		var l := _letter(ch)
		if l.is_empty():
			x += 2.0 * u
			continue
		var w := float((l[0] as String).length())
		ci.draw_texture_rect(tex(l, tint), Rect2(x, p.y, w * u, 5.0 * u), false, Color(1, 1, 1, fade))
		x += (w + 1.0) * u
