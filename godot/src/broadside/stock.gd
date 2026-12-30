extends RefCounted
## The card a Broadside ship is printed on: the deck's own stock (card.gd), in the
## dark blue and gold of its backs, laid out like a jack, queen or king. The size of the
## ship stands where a card has its number, its special move where it has its
## suit, and the gold stripes below count the size once more. Theirs are dark red (THEIRS). Drawn pixel by pixel
## like tools/broadside_cards.py, once for every size it is asked in, and kept.

const BODY := Color8(30, 40, 62)
const LITE := Color8(84, 108, 136)
const SIDE := Color8(18, 24, 40)
const LOW := Color8(8, 12, 22)
const FIELD := Color8(24, 32, 54)
const WEAVE := Color8(36, 48, 76)
const WORDS := Color8(14, 19, 36)
const RING := Color8(34, 46, 76)
const DIM := Color8(58, 76, 112)
## Theirs: the same card in dark red, so nobody has to look twice whose ship it is.
const THEIRS := {BODY: Color8(70, 22, 30), LITE: Color8(150, 78, 78), SIDE: Color8(42, 12, 20), LOW: Color8(20, 6, 10), FIELD: Color8(58, 18, 28), WEAVE: Color8(80, 28, 40),
	WORDS: Color8(38, 11, 19), RING: Color8(86, 28, 42), DIM: Color8(124, 58, 68)}
const GOLD := Color8(232, 166, 66)
const BRONZE := Color8(128, 84, 28)
const INK := Color("#f6c472")
const TALL := 3                  # its edge, below the face
const FINE := 4                  # every pixel is this many wide, to stay sharp
const RANK := {"S": 1, "M": 2, "L": 3, "XL": 4}
const FONT := {
	"S": ["01111", "11000", "11000", "01110", "00011", "00011", "11110"],
	"M": ["1000001", "1100011", "1110111", "1111111", "1101011", "1100011", "1100011"],
	"L": ["11000", "11000", "11000", "11000", "11000", "11000", "11111"],
	"XL": ["1010100", "1010100", "1010100", "0100100", "1010100", "1010100", "1010111"]}
const MOST := 48                 # kept at once

static var _made := {}

static func letter_w(cls: String) -> int:
	return str(FONT[cls][0]).length()

## One of the colours above, for your card or theirs.
static func hue(c: Color, foe: bool) -> Color:
	return THEIRS[c] if foe else c

## A card of `n` pixels (its edge included) with `panel` framed in it; ring: the
## middle of the circle behind the ship and how wide that is, 0 for none; at: the letter
## and the size of its dots; stripes: down the left side; box: a dark one for words.
static func card(cls: String, n: Vector2i, panel: Rect2i, ring: Vector3i, at: Vector3i, stripes := false, edge := GOLD, faint := false, box := Rect2i(), foe := false) -> Texture2D:
	var key := hash([cls, n, panel, ring, at, stripes, edge, faint, box, foe])
	if _made.has(key):
		return _made[key]
	if _made.size() >= MOST:
		_made.erase(_made.keys()[0])
	var im := Image.create(n.x, n.y, false, Image.FORMAT_RGBA8)
	var h := n.y - TALL
	_slab(im, Rect2i(0, TALL, n.x, h), hue(SIDE, foe))
	im.fill_rect(Rect2i(4, n.y - 1, n.x - 8, 1), hue(LOW, foe))
	_slab(im, Rect2i(0, 0, n.x, h), hue(LITE, foe))
	_slab(im, Rect2i(1, 1, n.x - 1, h - 1), hue(BODY, foe))
	var dim := hue(DIM, foe)
	var ring_ := hue(RING, foe)
	var weave := hue(WEAVE, foe)
	im.fill_rect(panel, edge)
	im.fill_rect(panel.grow(-1), hue(FIELD, foe))
	var r := panel.grow(-1)
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var d := Vector2(x + 0.5 - ring.x, y + 0.5 - ring.y).length()
			if d < ring.z - 0.5:
				im.set_pixel(x, y, dim if absf(d - ring.z + 4.0) < 0.5 else ring_)
			elif d < ring.z + 0.5:
				im.set_pixel(x, y, edge.darkened(0.15))
			elif (x + y) % 8 == 0 or posmod(x - y, 8) == 0:
				im.set_pixel(x, y, weave)
	if box.has_area():
		im.fill_rect(box, edge)
		im.fill_rect(box.grow(-1), hue(WORDS, foe))
	var foot := h if not box.has_area() else box.position.y + 6
	var rows: Array = FONT[cls]
	for y in range(rows.size()):
		for x in range(rows[y].length()):
			if rows[y][x] == "1":
				im.fill_rect(Rect2i(at.x + x * at.z, at.y + y * at.z, at.z, at.z), GOLD if not faint else dim)
	for i in range(int(RANK[cls]) if stripes else 0):
		im.fill_rect(Rect2i(4, foot - 9 - i * 4, 10, 2), GOLD)
		im.fill_rect(Rect2i(4, foot - 7 - i * 4, 10, 1), BRONZE)
	im.resize(n.x * FINE, n.y * FINE, Image.INTERPOLATE_NEAREST)
	_made[key] = ImageTexture.create_from_image(im)
	return _made[key]

## A block with its corners taken off, a step at a time.
static func _slab(im: Image, r: Rect2i, c: Color):
	for q in [[0, 3], [1, 2], [2, 1], [3, 0]]:
		im.fill_rect(Rect2i(r.position.x + q[1], r.position.y + q[0], r.size.x - 2 * q[1], r.size.y - 2 * q[0]), c)

## The layout of a playing card, w units wide and as tall as asked: {tex, p: units
## in a pixel, panel: where the ship stands, icon: the middle of its move's sign}.
## foot: units for a box of words right across the card, where the ship's own frame is too
## narrow for them; 0: they go inside that.
static func upright(cls: String, size: Vector2, edge := GOLD, foot := 0.0, foe := false) -> Dictionary:
	var p := size.x / 64.0
	var n := Vector2i(64, roundi(size.y / p) + TALL)
	var panel := Rect2i(17, 4, 43, n.y - TALL - 9)
	var box := Rect2i()
	if foot > 0.0:
		var f := roundi(foot / p)
		box = Rect2i(3, panel.end.y - f, 58, f)
		panel.size.y -= f + 2
	var up := roundi((panel.size.y - (26 if foot <= 0.0 else -4)) * 0.5)
	return {"tex": card(cls, n, panel, Vector3i(38, 4 + up, mini(18, up)), Vector3i({"M": 2, "XL": 2}.get(cls, 4), 5, 2), true, edge, false, box, foe), "box": Rect2(Vector2(box.position) * p, Vector2(box.size) * p),
		"p": p, "size": Vector2(n) * p, "panel": Rect2(Vector2(panel.position) * p, Vector2(panel.size) * p).grow(-p), "icon": Vector2(9, 28) * p}

## Lying: its head along the top, the picture under it. mid: where the ship is, of
## the picture.
static func lying(cls: String, size: Vector2, head: float, foot := 4.0, mid := Vector2(0.5, 0.5), edge := GOLD, faint := false, foe := false) -> Dictionary:
	var p := size.x / 112.0
	var n := Vector2i(112, roundi(size.y / p) + TALL)
	var top := roundi(head / p)
	var panel := Rect2i(3, top, 106, roundi((size.y - foot) / p) - top)
	return {"tex": card(cls, n, panel, Vector3i(3 + roundi(106 * mid.x), top + roundi(panel.size.y * mid.y), mini(roundi(panel.size.y * mid.y) - 4, 26)), Vector3i(5, maxi(2, (top - 6) / 2), 1), false, edge, faint, Rect2i(), foe),
		"p": p, "size": Vector2(n) * p, "panel": Rect2(Vector2(panel.position) * p, Vector2(panel.size) * p).grow(-p), "name": (5.0 + letter_w(cls) + 3.0) * p}
