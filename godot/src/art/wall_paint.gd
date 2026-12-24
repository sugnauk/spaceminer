extends RefCounted
## Graffiti in the walls' own blocks. The pieces (assets/graffiti.json, made by
## tools/blocks.py) are inks a cell, no picture is hung: a house front gets
## them into a copy of its own voxels, on a stretch of blind wall that takes
## the place of the windows there, and a terrace or hall wall gets a course of
## painted blockwork. So the paint is as coarse as the wall, follows its
## corners and joints, and takes the light and the shadows of the place.
##
## on_house() and on_wall() give model names for voxel.gd put(); art/adverts.gd
## model() comes here to have them built.

const DIR := "res://assets/voxel/"
const FILE := "res://assets/graffiti.json"
const INK := 192                 # voxlib.py BOOK0
const BOOK := 12                 # voxlib.py BOOK_NO["prints"]: the matt inks
const FINE := 0.5                # blocks of a terrace or hall wall, in voxels
const RIM := Vector2i(6, 5)      # what a wall's blockwork is wider and taller than its piece
const JOINT := 7                 # cells between the joints of a blind wall
# wall and joint of the housing in each look (city_blocks.py LOOKS), and of the
# blockwork on other walls
const WALLS := {"neon": [6, 94], "rust": [76, 135], "sand": [149, 140], "ice": [7, 2], "glass": [179, 177], "stone": [129, 8]}

static var pieces := {}

static func all() -> Dictionary:
	if pieces.is_empty():
		var f := FileAccess.open(FILE, FileAccess.READ)
		if f != null:
			pieces = JSON.parse_string(f.get_as_text())
	return pieces

## Cells across and up.
static func size(pic: String) -> Vector2i:
	var rows: Array = all().get(pic, [])
	return Vector2i(str(rows[0]).length(), rows.size()) if not rows.is_empty() else Vector2i.ZERO

static func on_house(host: String, pic: String, dx := 0) -> String:
	return "vx_ad#house#%s#%s#%d" % [pic, host, dx]

static func on_wall(pic: String, look := "stone") -> String:
	return "vx_ad#wall#%s#%s" % [pic, look]

static func model(v, nm: String):
	var pic := nm.get_slice("#", 2)
	if size(pic) == Vector2i.ZERO:
		return null
	var s = _house(v, nm.get_slice("#", 3), pic, int(nm.get_slice("#", 4))) if nm.get_slice("#", 1) == "house" else _sheet(pic, nm.get_slice("#", 3))
	if s != null:
		s.name = nm
	return s

static func _ink(rows: Array, x: int, up: int) -> int:
	var y := rows.size() - 1 - up
	if y < 0 or up < 0 or x < 0 or x >= str(rows[y]).length():
		return -1
	var c := str(rows[y]).unicode_at(x)
	return INK + c - 65 if c != 46 else -1

## A bare cell of blind wall: courses of long blocks, each course shifted.
static func _brick(look: String, x: int, z: int) -> int:
	var c: Array = WALLS.get(look, WALLS.stone)
	return c[1] if z % JOINT == 0 or (x + (z / JOINT % 2) * 9) % 18 == 0 else c[0]

static func _most(count: Dictionary) -> int:
	return count.keys().reduce(func(a, b): return a if count[a] > count[b] else b, count.keys()[0]) if not count.is_empty() else 0

static func _house(v, host: String, pic: String, dx: int):
	var from = v.sprite(host)
	if from == null:
		return null
	var im: Image = (load(DIR + host + ".png") as Texture2D).get_image()
	if im == null or im.is_empty():
		return from
	im.convert(Image.FORMAT_RGBA8)
	var px := im.get_data()
	var w := int(from.w)
	var h := int(from.h)
	var tw := im.get_width()
	var look := host.get_slice("_", 3)
	var rows: Array = all()[pic]
	var n := size(pic)
	var x0 := (w - n.x) / 2 + dx
	var z0 := 4
	# how far out the wall stands: what most of the stretch does, and a corner
	# or a setback of a few cells is followed
	var most := {}
	var stands := {}
	for x in range(maxi(1, x0 - 2), mini(w - 1, x0 + n.x + 2)):
		var seen := {}
		for z in range(z0, z0 + n.y, 2):
			for y in range(h - 1, -1, -1):
				if px[(y * tw + x + w * (1 + z)) * 4 + 3] > 127:
					seen[y] = int(seen.get(y, 0)) + 1
					break
		if not seen.is_empty():
			stands[x] = _most(seen)
			most[stands[x]] = int(most.get(stands[x], 0)) + 1
	var wall := _most(most)            # a front in two halves is brought out to the nearer one
	for y in most:
		if y > wall and int(most[y]) * 4 > stands.size():
			wall = y
	for x in range(maxi(1, x0 - 2), mini(w - 1, x0 + n.x + 2)):
		var out: int = stands.get(x, -99)
		if absi(out - wall) > 2:
			out = wall
		for z in range(z0, mini(z0 + n.y + 2, int(from.depth) - 1)):
			var ink := _ink(rows, x - x0, z - z0)
			for y in range(out - 2, h):
				var i := (y * tw + x + w * (1 + z)) * 4
				px[i + 1] = 0
				px[i + 2] = 0
				px[i] = 0 if y > out else (ink if ink >= 0 else _brick(look, x, z))
				px[i + 3] = 0 if y > out else 255
		for y in range(out - 2, h):                     # the map from above
			var t := (y * tw + x) * 4
			for z in range(int(from.depth) - 1, -1, -1):
				var i := (y * tw + x + w * (1 + z)) * 4
				if px[i + 3] > 127:
					px[t] = z + 1
					px[t + 1] = px[i]
					break
				if z == 0:
					px[t] = 0
					px[t + 3] = 0
	px[3] = BOOK
	var s: Dictionary = (from as Dictionary).duplicate()
	s.tex = ImageTexture.create_from_image(Image.create_from_data(tw, h, false, Image.FORMAT_RGBA8, px))
	return s

static func _sheet(pic: String, look: String) -> Dictionary:
	var rows: Array = all()[pic]
	var n := size(pic)
	var w := n.x + RIM.x
	var h := 5
	var d := n.y + RIM.y
	var tw := w * (1 + d)
	var px := PackedByteArray()
	px.resize(tw * h * 4)
	for x in range(1, w - 1):
		var edge: bool = x == 1 or x == w - 2
		for y in range(1, 4):
			for z in range(d):
				var rim: bool = edge or z == 0 or z >= d - 1
				if y == 3 and not rim:
					continue
				var ink := _ink(rows, x - 3, z - 2) if not rim else -1
				var i := (y * tw + x + w * (1 + z)) * 4
				px[i] = ink if ink >= 0 else (WALLS.get(look, WALLS.stone)[1] if rim else _brick(look, x, z))
				px[i + 3] = 255
			var t := (y * tw + x) * 4
			px[t] = d
			px[t + 1] = WALLS.get(look, WALLS.stone)[1]
			px[t + 3] = 255
	px[3] = BOOK
	return {"w": w, "h": h, "depth": d, "pad": 1, "fine": FINE, "voxel": 1.5, "volume_atlas": true, "anchors": {}, "parts": {},
		"tex": ImageTexture.create_from_image(Image.create_from_data(tw, h, false, Image.FORMAT_RGBA8, px))}
