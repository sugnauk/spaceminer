extends RefCounted
## Graffiti in the walls' own blocks. The pieces (assets/graffiti.json, made by
## tools/blocks.py) are inks a cell, in two layers; no picture is hung. The
## picture goes into a copy of a house's own voxels, on a stretch of blind wall
## that takes the place of the windows there, and on a terrace or hall wall
## into a course of painted blockwork. The writing, runs and overspray lie over
## it in cells half as wide, a skin one cell thick with nothing between. So the
## paint is as coarse as the wall, follows its corners and joints, and takes
## the light and the shadows of the place.
##
## house() and wall() give what to put where; art/adverts.gd model() comes here
## for the models.

const DIR := "res://assets/voxel/"
const FILE := "res://assets/graffiti.json"
const INK := 192                 # voxlib.py BOOK0
const BOOK := 14                 # voxlib.py BOOK_NO["spray"]
const FINE := 0.5                # blocks of a terrace or hall wall, in voxels
const RIM := Vector2i(6, 5)      # what a wall's blockwork is wider and taller than its piece
const FRONT := Vector2(76, 56)     # the room on a house, cells
const ALONG := Vector2(106, 41)    # and on a wall one level high
const FOOT := 4                  # cells between a house's foot and the piece on it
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

## Cells across and up, of the wall.
static func size(pic: String) -> Vector2i:
	var p: Array = all().get(pic, [])
	return Vector2i(str(p[0][0]).length(), (p[0] as Array).size()) if not p.is_empty() else Vector2i.ZERO

## The pieces one lot sprays (any, concord, rust, outlaw) that go in a room of
## so many cells, in order.
static func of(who: String, room: Vector2) -> Array:
	var out: Array = []
	while all().has("%s_%d" % [who, out.size()]):
		out.append("%s_%d" % [who, out.size()])
	return out.filter(func(n): return size(n).x <= room.x and size(n).y <= room.y)

## The same lying on the ground.
static func floor_paint(pic: String) -> String:
	return "vx_ad#ground#" + pic

static var fronts := {}          # model name -> a painted house, the ones of the city you are in

## A house (its model) with a piece on its front: {name, over (the writing on
## it: [{name, off, lift}, ...], from the middle of the house)}; {} if it
## can't be.
static func house(host: String, pic: String) -> Dictionary:
	var nm := "vx_ad#house#%s#%s" % [pic, host]
	if not fronts.has(nm):
		fronts[nm] = _house(host, pic)
	var s: Dictionary = fronts[nm]
	return {"name": nm, "over": _over(pic, FINE, (float(s.front) - float(s.h) * 0.5) * 1.5 + 0.8, FOOT * 1.5)} if not s.is_empty() else {}

## The writing's two halves (one texture can't be wide enough for all of it),
## its cells this fine, so far before the middle and so high.
static func _over(pic: String, fine: float, y: float, lift: float) -> Array:
	var x := size(pic).x * fine * 0.75            # half of a half: it has twice the cells
	return [0, 1].map(func(i): return {"name": "vx_ad#hand#%s#%s#%d" % [pic, fine, i], "off": Vector2((i * 2 - 1) * x, y), "lift": lift})

## The same on a stretch of blockwork: [{name, off, lift}, ...].
static func wall(pic: String, of := "stone") -> Array:
	return [{"name": "vx_ad#course#%s#%s" % [pic, of], "off": Vector2.ZERO, "lift": 0.0}] + _over(pic, FINE * 0.5, 2.4, 2.0 * FINE * 1.5)

static func model(nm: String):
	var pic := nm.get_slice("#", 2)
	if size(pic) == Vector2i.ZERO:
		return null
	var s = null
	match nm.get_slice("#", 1):
		"house": s = fronts.get(nm)
		"course": s = _sheet(pic, nm.get_slice("#", 3))
		"ground": s = _flat(pic)
		"hand": s = _hand(pic, float(nm.get_slice("#", 3)), int(nm.get_slice("#", 4)))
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

static func _house(host: String, pic: String) -> Dictionary:
	var f := FileAccess.open(DIR + host + ".json", FileAccess.READ)
	var im: Image = (load(DIR + host + ".png") as Texture2D).get_image() if f != null else null
	if im == null or im.is_empty():      # headless
		return {}
	var from: Dictionary = JSON.parse_string(f.get_as_text())
	im.convert(Image.FORMAT_RGBA8)
	var px := im.get_data()
	var w := int(from.w)
	var h := int(from.h)
	var tw := im.get_width()
	var look := host.get_slice("_", 3)
	var rows: Array = all()[pic][0]
	var n := size(pic)
	var x0 := (w - n.x) / 2
	var z0 := FOOT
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
	from.front = wall + 1
	from.tex = ImageTexture.create_from_image(Image.create_from_data(tw, h, false, Image.FORMAT_RGBA8, px))
	return from

static func _sheet(pic: String, look: String) -> Dictionary:
	var rows: Array = all()[pic][0]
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

## Half of the writing: one cell thick, open between.
static func _hand(pic: String, fine: float, part: int) -> Dictionary:
	var rows: Array = all()[pic][1]
	var n := str(rows[0]).length() / 2
	var w := n + 2
	var h := 3
	var d := rows.size()
	var tw := w * (1 + d)
	var px := PackedByteArray()
	px.resize(tw * h * 4)
	for up in range(d):
		for x in range(1, w - 1):
			var ink := _ink(rows, x - 1 + n * part, up)
			if ink < 0:
				continue
			var i := (tw + x + w * (1 + up)) * 4
			px[i] = ink
			px[i + 3] = 255
			var t := (tw + x) * 4
			px[t] = up + 1
			px[t + 1] = ink
			px[t + 3] = 255
	px[3] = BOOK
	return {"w": w, "h": h, "depth": d, "pad": 1, "fine": fine, "voxel": 1.5, "volume_atlas": true, "clear": true, "anchors": {}, "parts": {},
		"tex": ImageTexture.create_from_image(Image.create_from_data(tw, h, false, Image.FORMAT_RGBA8, px))}

## Both layers flat on the ground, one cell thick.
static func _flat(pic: String) -> Dictionary:
	var p: Array = all()[pic]
	var w := str(p[1][0]).length() + 2
	var h := (p[1] as Array).size() + 2
	var px := PackedByteArray()
	px.resize(w * 2 * h * 4)
	for y in range(h - 2):
		for x in range(w - 2):
			var up := h - 3 - y
			var ink := _ink(p[1], x, up)
			if ink < 0:
				ink = _ink(p[0], x / 2, up / 2)
			if ink < 0 or hash(Vector2i(x, y)) % 9 == 0:      # walked on
				continue
			var t := ((y + 1) * w * 2 + x + 1) * 4
			px[t] = 1
			px[t + 1] = ink
			px[t + 3] = 255
			px[t + w * 4] = ink
			px[t + w * 4 + 3] = 255
	px[3] = BOOK
	return {"w": w, "h": h, "depth": 1, "pad": 1, "fine": FINE, "voxel": 1.5, "volume_atlas": true, "clear": true, "anchors": {}, "parts": {},
		"tex": ImageTexture.create_from_image(Image.create_from_data(w * 2, h, false, Image.FORMAT_RGBA8, px))}
