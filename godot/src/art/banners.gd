extends RefCounted
## What hangs on walls that face south, by name: a voxel model built like a
## shop sign (vx_as_<name>). "tube_..." is a neon drawing on a dark panel for
## cities, "relief_..." the thing in blocks for everywhere else: every advert
## (art/voxel/pipeline/ad_signs.py). Murals, memorials and what your deeds put
## up look the same everywhere (mural_boards.py).
##
## Any scene that draws with voxel.gd can hang one: call hang() from its voxel
## draw each frame. One draw call.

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

## The board of an advert for a city or for anywhere else, "" if it has none.
static func look(nm: String, city: bool) -> String:
	if board(nm):                          # a mural is the same everywhere
		return nm
	var b := ("tube_" if city else "relief_") + nm
	return b if board(b) else ""

## How wide a board is at the size of the game's own blocks.
static func natural(nm: String) -> float:
	return float(boards[nm][0]) * VOX if board(nm) else 0.0

## The light a neon-framed one throws, black for one without.
static func tube(nm: String) -> Color:
	return Color8(int(boards[nm][2]), int(boards[nm][3]), int(boards[nm][4])) if board(nm) else Color.BLACK

## How tall a board `wide` across hangs, in world units.
static func height(nm: String, wide: float) -> float:
	return wide * LEANS * float(boards[nm][1]) / float(boards[nm][0]) if board(nm) else 0.0

## Somebody who stands in a board, put there by the game: name -> their picture,
## a pixel for each half block, feet on the words (aftermath.gd, you).
static var who := {}
const FACE := [41.0, 38.0]             # of such a board's half blocks: where their feet are, and how far before its middle the front of the picture is

## foot: the wall's foot under the banner's middle; up: how high above that its
## lower edge hangs; order: as voxel.gd put() (left out, just before the wall);
## turn: the way the wall runs, 0 for straight across the screen. stand: a board
## on its own legs there instead of on a wall.
static func hang(v, nm: String, foot: Vector2, up: float, wide: float, order = null, turn := 0.0, stand := false):
	if not board(nm):
		return
	var k := wide / natural(nm)
	if not stand:                          # its face stands this far before its middle
		up += (1.5 + (float(boards[nm][1]) + 2.0) / 4.0) * VOX * k / maxf(float(v.view_tan), 0.1)
	var o: float = float(order) if order != null else foot.y + 0.5
	foot.y += 0.0 if stand else 2.0
	v.put("vx_as_" + nm, foot, turn, k, NONE, up, o)
	var t: Texture2D = who.get(nm)
	if t == null:
		return
	var c := VOX * 0.5 * k                 # half a block; each row stands one up and half a one further back
	var rise := c * (float(v.view_tan) + 0.5)
	var size := Vector2(t.get_width() * c, t.get_height() * rise)
	var raised: float = v.rise.call(foot) if v.rise.is_valid() else 0.0      # put() does that by itself
	var low := foot.y - (up + raised) * float(v.view_tan) + float(FACE[1]) * c - float(FACE[0]) * rise
	v.put_picture(t, Rect2(Vector2(foot.x - size.x * 0.5, low - size.y), size), Rect2(Vector2.ZERO, t.get_size()), o + 0.02, false, turn)
