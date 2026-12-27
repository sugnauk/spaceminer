extends RefCounted
## Graffiti in the walls' own blocks. The pieces (assets/graffiti.json, made by
## tools/blocks.py) are inks a cell, in two layers; no picture is hung. The
## picture goes into a copy of a house's own voxels, on a stretch of blind wall
## that takes the place of the windows there. On a terrace or hall wall there is
## nothing but paint: a skin one cell thick that lies on the wall that is there,
## in and out with its panels and frames. The writing, runs and overspray lie
## over it in cells half as wide. So the paint is as coarse as the wall, follows
## its corners and joints, and takes the light and the shadows of the place.
##
## house() and wall() give what to put where; art/adverts.gd model() comes here
## for the models.

const Packed := preload("res://src/art/packed_tex.gd")
const DIR := "res://assets/voxel/"
const FILE := "res://assets/graffiti.json"
const INK := 192                 # voxlib.py BOOK0
const BOOK := 18                 # voxlib.py BOOK_NO["spray"]
const FINE := 0.5                # blocks of a terrace or hall wall, in voxels
const U := FINE * 1.5            # and in world units
const RIM := Vector2i(4, 4)      # bare wall round a piece
const RELIEF := 4                # blocks a wall may stand out or in under a piece
const LIGHT := 0.53              # a wall paler than this gets dark writing
const PALE := [69, 70, 71, 72, 79, 80, 83, 86, 87, 90, 94, 95]      # tools/blocks.py: letters of the inks too light for that
const STRONG := [76, 88, 91, 85]      # and of red, blue, violet and teal
const FRONT := Vector2(76, 56)     # the room on a house, cells
const ALONG := Vector2(106, 41)    # and on a wall one level high
const FOOT := 4                  # cells between a house's foot and the piece on it
const LEAST := 0.6               # a piece on a house is no smaller than this of a full one
const GROUT := 216               # voxlib.py hn_grout, and what lights a house: not wall
const GLOWS := [217, 218, 219, 220, 221, 41, 43, 45, 46]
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
	if s.is_empty():
		return {}
	var at := Vector2(0, s.piece.y)
	return {"name": nm, "over": [{"name": "vx_ad#hand#%s#%s#2" % [pic, s.piece.fine], "off": at, "lift": s.piece.foot}] + _over(pic, s.piece.fine * 0.5, at.y + 1.0, s.piece.foot)}

## The writing's two halves (one texture can't be wide enough for all of it),
## its cells this fine, so far before the middle and so high.
static func _over(pic: String, fine: float, y: float, lift: float) -> Array:
	var x := size(pic).x * fine * 0.75            # half of a half: it has twice the cells
	return [0, 1].map(func(i): return {"name": "vx_ad#hand#%s#%s#%d" % [pic, fine, i], "off": Vector2((i * 2 - 1) * x, y), "lift": lift})

static var walls := {}           # key -> what a wall is made of behind a piece: [[model, its left, its foot, its middle's depth], ...], from the piece's lower left corner

## The same on a wall that is there: [{name, off, lift, over (drawn after
## the wall)}, ...]. behind: what
## stands there, as in `walls`; none: a flat wall.
static func wall(pic: String, behind := []) -> Array:
	var key := "flat"
	if not behind.is_empty():
		key = str(hash([size(pic), behind]))
		if not walls.has(key):
			walls[key] = _relief(size(pic), behind)
	var on: Dictionary = walls.get(key, {})
	var c := size(pic)
	return range(2, -1, -1).map(func(i):         # the picture, then the writing's halves
		var f := FINE if i == 2 else FINE * 0.5
		var deep: float = float(on.get("y", 0.0)) + (float(on.get("most", 0)) * U + f * 1.5) * 0.5
		return {"name": "vx_ad#skin#%s#%s#%d" % [pic, key, i], "off": Vector2(0.0 if i == 2 else (i * 2 - 1) * c.x * U * 0.25, deep), "lift": U * 2.0, "over": 0.0 if i == 2 else 0.1})

## How far each place of a wall stands out, in blocks: {out (a byte a cell, rows
## from the foot up), y (of nought, world units), most, light (a pale
## wall)}; {} if it can't be read
## (headless).
static func _relief(n: Vector2i, behind: Array) -> Dictionary:
	var far := PackedFloat32Array()
	far.resize(n.x * n.y)
	far.fill(-999.0)
	var made := {}
	var all_ := 0
	var tones: Image = null
	for b in behind:
		var f := FileAccess.open(DIR + str(b[0]) + ".json", FileAccess.READ)
		var im: Image = Packed.source(DIR + str(b[0]) + ".png") if f != null else null
		if im == null or im.is_empty():
			return {}
		var man: Dictionary = JSON.parse_string(f.get_as_text())
		im.convert(Image.FORMAT_RGBA8)
		var px := im.get_data()
		var w := int(man.w)
		var h := int(man.h)
		var tw := im.get_width()
		var u := 1.5 * float(man.get("fine", 1.0))
		for x in range(n.x):
			var cx := floori(((x + 0.5) * U - float(b[1])) / u + w * 0.5)
			if cx < 0 or cx >= w:
				continue
			for up in range(n.y):
				var cz := floori(((up + 0.5) * U - float(b[2])) / u)
				if cz < 0 or cz >= int(man.depth):
					continue
				for y in range(h - 1, -1, -1):
					if px[(y * tw + cx + w * (1 + cz)) * 4 + 3] > 127:
						made[px[(y * tw + cx + w * (1 + cz)) * 4]] = int(made.get(px[(y * tw + cx + w * (1 + cz)) * 4], 0)) + 1
						far[up * n.x + x] = maxf(far[up * n.x + x], float(b[3]) + (y + 1 - h * 0.5) * u)
						break
		if tones == null:
			tones = Packed.source(DIR + "palette.png").get_region(Rect2i(0, 0, 256, 1))
	var count := {}
	var light := 0.0
	for i in made:
		light += tones.get_pixel(i, 0).get_luminance() * int(made[i])
		all_ += int(made[i])
	for v in far:
		if v > -900.0:
			count[v] = int(count.get(v, 0)) + 1
	if count.is_empty():
		return {}
	var face: float = _most_of(count)
	var out := PackedByteArray()
	out.resize(far.size())
	for i in range(far.size()):
		out[i] = clampi(roundi((far[i] - face) / U), -RELIEF, RELIEF) + RELIEF if far[i] > -900.0 else RELIEF
	return {"out": out, "y": face - RELIEF * U, "most": RELIEF * 2, "light": light / maxi(all_, 1) > LIGHT}

static func _most_of(count: Dictionary) -> float:
	return count.keys().reduce(func(a, b): return a if count[a] > count[b] else b, count.keys()[0])

static func model(nm: String):
	var pic := nm.get_slice("#", 2)
	if size(pic) == Vector2i.ZERO:
		return null
	var s = null
	match nm.get_slice("#", 1):
		"house": s = fronts.get(nm)
		"skin": s = _hand(pic, FINE if nm.ends_with("#2") else FINE * 0.5, int(nm.get_slice("#", 4)), walls.get(nm.get_slice("#", 3), {}))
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

static func _most(count: Dictionary) -> int:
	return count.keys().reduce(func(a, b): return a if count[a] > count[b] else b, count.keys()[0]) if not count.is_empty() else 0

## A copy of a house with a stretch of its front made blind wall, and how big
## the piece on it is (fine) and where it goes (at, from the house's middle, and
## foot). {} for one whose front has no room, and headless.
static func _house(host: String, pic: String) -> Dictionary:
	var f := FileAccess.open(DIR + host + ".json", FileAccess.READ)
	var im: Image = Packed.source(DIR + host + ".png") if f != null else null
	if im == null or im.is_empty():
		return {}
	var from: Dictionary = JSON.parse_string(f.get_as_text())
	im.convert(Image.FORMAT_RGBA8)
	var px := im.get_data()
	var w := int(from.w)
	var h := int(from.h)
	var d := int(from.depth)
	var tw := im.get_width()
	var u := 1.5 * float(from.get("fine", 1.0))
	var z0 := roundi(FOOT * 1.5 / u)
	# what one sees of it from the street: how far out each place stands, and
	# what most of it is made of
	var fronts_ := PackedInt32Array()
	fronts_.resize(w * d)
	fronts_.fill(-99)
	var count := {}
	var made := {}
	for x in range(4, w - 4):
		for z in range(z0, d):
			for y in range(h - 1, -1, -1):
				var i := (y * tw + x + w * (1 + z)) * 4
				if px[i + 3] > 127:
					fronts_[z * w + x] = y
					if z < z0 + 45:
						count[y] = int(count.get(y, 0)) + 1
						if not GLOWS.has(px[i]):
							made[px[i]] = int(made.get(px[i], 0)) + 1
					break
	if count.is_empty() or made.is_empty():
		return {}
	var wall := _most(count)           # a front in two halves is brought out to the nearer one
	for y in count:
		if y > wall and int(count[y]) * 5 > (w - 8) * 45:
			wall = y
	var tops: Array = []
	for x in range(6, w - 6):
		var z := d - 1
		while z > 0 and fronts_[z * w + x] < wall - 5:
			z -= 1
		tops.append(z)
	tops.sort()
	var n := size(pic)
	var fine := snappedf(minf(minf((w - 10) * u / (n.x * 1.5), (int(tops[tops.size() / 10]) - z0 - 1) * u / (n.y * 1.5)), 1.0), 0.01)
	if fine < LEAST:
		return {}
	var cols: Array = WALLS.get(host.get_slice("_", 3), WALLS.stone) if host.begins_with("vx_cb_") else [_most(made), GROUT]
	var course := roundi(JOINT * 1.5 / u)
	var wide := mini(ceili(n.x * 1.5 * fine / u) + 4, w - 4)
	var x0 := (w - wide) / 2
	for x in range(x0, x0 + wide):
		for z in range(z0, mini(z0 + ceili(n.y * 1.5 * fine / u) + 1, d - 1)):
			var out: int = fronts_[z * w + x]
			if absi(out - wall) > 1:            # a cell of relief may stay
				out = wall
			var joint: bool = z % course == 0 or (x + (z / course % 2) * course) % (course * 2) == 0
			for y in range(maxi(out - 2, 0), h):
				var i := (y * tw + x + w * (1 + z)) * 4
				px[i + 1] = 0
				px[i + 2] = 0
				px[i] = 0 if y > out else (cols[1] if joint else cols[0])
				px[i + 3] = 0 if y > out else 255
		for y in range(maxi(wall - 3, 0), h):   # the map from above
			var t := (y * tw + x) * 4
			for z in range(d - 1, -1, -1):
				var i := (y * tw + x + w * (1 + z)) * 4
				if px[i + 3] > 127:
					px[t] = z + 1
					px[t + 1] = px[i]
					px[t + 3] = 255
					break
				if z == 0:
					px[t] = 0
					px[t + 3] = 0
	var cut: Array = from.cuts[0] if from.has("cuts") else ["", 0.0, 0.0, 0]
	from.piece = {"fine": fine, "y": float(cut[2]) + (wall + 2 - h * 0.5) * u, "foot": z0 * u}
	from.tex = Packed.of(Image.create_from_data(tw, h, false, Image.FORMAT_RGBA8, px), w, h, d)
	return from

## One layer as a skin a cell thick, open between: part 0 or 1 is half of the
## writing, 2 the picture. on: the wall it follows (_relief()).
static func _hand(pic: String, fine: float, part: int, on := {}) -> Dictionary:
	var rows: Array = all()[pic][1 if part < 2 else 0]
	if part < 2 and on.get("light", false):
		rows = _dark(rows, all()[pic][0])
	var k := 2 if part < 2 else 1       # its cells to one of the wall's
	var n := str(rows[0]).length() / k
	var across := size(pic).x
	var from := n * (part % 2)
	var w := n + 2
	var h := 3 + int(on.get("most", 0)) * k
	var d := rows.size()
	var tw := w * (1 + d)
	var px := PackedByteArray()
	px.resize(tw * h * 4)
	for up in range(d):
		for x in range(1, w - 1):
			var ink := _ink(rows, x - 1 + from, up)
			if ink < 0:
				continue
			var c := (up / k) * across + (x - 1 + from) / k
			var y0 := 1 + (int(on.out[c]) * k if not on.is_empty() else 0)
			var y1 := y0
			if not on.is_empty() and up % k == 0 and up > 0:      # and on top of a ledge below it
				y1 = maxi(y0, int(on.out[c - across]) * k)
			for y in range(y0, y1 + 1):
				var i := (y * tw + x + w * (1 + up)) * 4
				px[i] = ink
				px[i + 3] = 255
				var t := (y * tw + x) * 4
				px[t] = up + 1
				px[t + 1] = ink
				px[t + 3] = 255
	px[3] = BOOK
	return {"w": w, "h": h, "depth": d, "pad": 1, "fine": fine, "voxel": 1.5, "volume_atlas": true, "clear": true, "anchors": {}, "parts": {},
		"tex": Packed.of(Image.create_from_data(tw, h, false, Image.FORMAT_RGBA8, px), w, h, d)}

## Writing for a pale wall: what is too light to read on it is in a strong
## colour, the one the piece has least of.
static func _dark(rows: Array, picture: Array) -> Array:
	var all_ := "".join(picture) + "".join(rows)
	var ink: int = STRONG.reduce(func(a, b): return b if all_.count(String.chr(b)) < all_.count(String.chr(a)) else a)
	return rows.map(func(r):
		var row: PackedByteArray = str(r).to_ascii_buffer()
		for x in range(row.size()):
			if PALE.has(row[x]):
				row[x] = ink
		return row.get_string_from_ascii())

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
