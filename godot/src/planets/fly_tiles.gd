extends RefCounted
## What the blocks of a place are made of close to: every block of a plan
## (ground_places.gd) is cut into 8 x 8 small ones, each with its own height,
## for the flight down to it (planet_fly.gdshader). A tile names one 8 x 8
## pattern on a sheet: roofs with their edges, vents and pitched tiles, trees,
## paving, furrows. Bigger things (pads, parked ships, domes) are pictures
## several tiles across, on the same sheet.
##
## A texel of the sheet: colour, and in alpha the height over the tile in small
## blocks (0 to 127); 128 more means the colour is its own, otherwise it tints
## the plan's (half is as it is). A tile of the map: which pattern (x, y), how
## high it stands and its tallest, both in small blocks.

const Packed := preload("res://src/art/packed_tex.gd")
const DIR := "res://assets/voxel/"
const KIT := "res://assets/fly/"      # small copies of the capitals' own models (art/voxel/pipeline/fly_kit.py)
const POINTS := 16                  # to a tile, in their pictures from the front
const N := 8                        # small blocks to a block
const COLS := 128                   # patterns across the sheet
const ROWS := 64
const OWN := 128                    # in alpha: the texel's own colour

## What a block is, set as the plan is painted (Plan.mark).
enum {GROUND, ROAD, BUILT, TREE, FIELD, APRON, DIRT, ROCK, PANEL, LOAD, WATER, STAIR, PITCH = 16, RED_PITCH = 24, PART = 255}

const WINDOWS := [Color("#ffb868"), Color("#ffd9a0"), Color("#e08ad8")]
const SHIPS := ["vx_ship_harrow", "vx_ship_badger", "vx_ship_albatross"]
const SHIP_LONG := 0.92             # of its pad

static var _base: Image             # the patterns every place shares
static var _at := {}                # name -> its first pattern
static var _high := PackedByteArray()        # tallest small block of each pattern
static var _next := 0
static var _tops := {}              # a ship from above: model -> [w, h, colours with height]

var sheet: Image
var high: PackedByteArray
var map := PackedByteArray()        # four bytes a tile, as above
var most := PackedByteArray()       # the tallest thing in every 8 x 8 tiles, as the plan writes heights
var across := 0                     # how many of those to a row
var y := 0                          # the row it has got to
var _row := 0                       # where the next big picture goes
var _x := 0
var _tall := 0
var fronts: Image                   # what the kits' models look like from the front, packed as they are used
var front_at := PackedFloat32Array()        # for each pattern: where its tile begins there, the ground line, its model's left edge, model's width + 4096 x rows from its back
var _kits: Array = []               # [index, from above, from the front]
var _fx := 0
var _fy := 0
var _ft := 0
var _parts := {}                    # name -> [first column, first row, tiles across, tiles down]
var _looks := {}                    # the kits taken in so far
var stood := 0                      # how many of the plan's parts are up

func _init(plan):
	if _base == null:
		_patterns()
	sheet = _base.duplicate()
	high = _high.duplicate()
	map.resize(plan.w * plan.h * 4)
	across = ceili(plan.w / 8.0)
	most.resize(across * ceili(plan.h / 8.0))
	_row = ceili(_next / float(COLS))

# ------------------------------------------------------------ the patterns

static func _rand(a: int, b: int, c := 0) -> float:
	return float(hash(Vector3i(a, b, c)) % 1000) / 1000.0

## One pattern: f(x, y) -> [colour, height, own colour].
static func _pattern(name: String, f: Callable):
	if not _at.has(name):
		_at[name] = _next
	var o := Vector2i(_next % COLS, _next / COLS) * N
	var top := 0
	for j in N:
		for i in N:
			var t: Array = f.call(i, j)
			_base.set_pixel(o.x + i, o.y + j, _texel(t[0], t[1], t.size() > 2 and t[2]))
			top = maxi(top, int(t[1]))
	_high[_next] = top
	_next += 1

static func _texel(c: Color, h: int, own: bool) -> Color:
	return Color8(clampi(int(c.r * 255.0), 0, 255), clampi(int(c.g * 255.0), 0, 255), clampi(int(c.b * 255.0), 0, 255), clampi(h, 0, 127) + (OWN if own else 0))

static func _grey(v: float) -> Color:
	return Color(v * 0.5, v * 0.5, v * 0.5)

static func _patterns():
	_base = Image.create(COLS * N, ROWS * N, false, Image.FORMAT_RGBA8)
	_high.resize(COLS * ROWS)
	_next = 0
	_pattern("plain", func(x, y): return [_grey(0.95 + 0.1 * _rand(x, y)), 0])
	for v in 4:                           # paving: slabs two or four across, their joints
		_pattern("road", func(x, y):
			var joint: bool = y % 4 == 0 or (x + (4 if y >= 4 else 0) + v * 2) % 8 == 0
			return [_grey(0.8 if joint else 0.98 + 0.12 * _rand((x + v * 2) / 4, y / 4, v)), 0])
	for v in 4:                           # turf: tufts and bare spots
		_pattern("turf", func(x, y):
			var r := _rand(x, y, v)
			return [_grey(0.8 + 0.4 * r), 2 if r > 0.9 else (1 if r > 0.6 else 0)])
	for v in 4:                           # trodden dirt: stones
		_pattern("dirt", func(x, y):
			var r := _rand(x, y, v + 9)
			return [_grey(0.88 + 0.16 * _rand(x / 2, y / 2, v) + (0.15 if r > 0.98 else 0.0)), 1 if r > 0.98 else 0])
	for v in 2:                           # a field in furrows
		_pattern("field", func(x, y):
			var up: bool = y % 4 < 2
			return [_grey((1.15 if up else 0.7) + 0.15 * _rand(x, y, v)), (2 if _rand(x, y, v + 3) > 0.3 else 1) if up else 0])
	for v in 6:                           # trees: a round crown, one bigger, one split in two
		_pattern("tree", func(x, y):
			var c := Vector2(3.5 + 0.8 * sin(v * 2.1), 3.5 + 0.8 * cos(v * 1.7))
			var r: float = 3.9 - 0.22 * v
			var d := Vector2(x, y).distance_to(c) / r + 0.22 * _rand(x, y, v)
			if d > 1.0:
				return [_grey(0.62 + 0.2 * _rand(x, y, v)), 0]
			return [_grey(0.75 + 0.55 * (1.0 - d) + 0.25 * _rand(x, y, v + 20)), 5 + v + int(sqrt(1.0 - d * d) * 7.0)])
	for v in 2:                           # water, in ripples
		_pattern("water", func(x, y): return [_grey(1.25 if (y + int(1.6 * sin((x + v * 8) * 0.8))) % 4 == 0 else 0.92 + 0.1 * _rand(x, y, v)), 0])
	for way in 4:                         # stairs up to the next terrace: north, east, west, south
		_pattern("stair", func(x, y):
			var s: int = [7 - y, x, 7 - x, y][way]
			return [_grey(1.2 if s % 2 == 0 else 0.85), 1 + s * 11 / 7])
	for v in 4:                           # rock and crystal: no two corners as high
		_pattern("rock", func(x, y):
			var a := absf(x - 3.5 + v * 0.7 - 1.0) + absf(y - 3.5) * 0.8
			return [_grey(0.8 + 0.4 * _rand((x + v) / 2, y / 2, v)), maxi(0, int(9.0 - a * 1.7 + 2.0 * _rand(x / 2, y / 2, v)))])
	_pattern("panel", func(x, y):         # solar cells in a frame
		var rim: bool = y == 0 or y == 7 or x % 4 == 0
		return [Color("#8fa3bd") if rim else Color("#1d3a78").lerp(Color("#3d6ab0"), 0.12 * ((x + y) % 4)), 1 if rim else 0, true])
	for m in 16:                          # a flat roof: a parapet where the next block is lower (bits: north, east, south, west)
		_pattern("roof", func(x, y):
			var edge := 9
			if m & 1: edge = mini(edge, y)
			if m & 2: edge = mini(edge, 7 - x)
			if m & 4: edge = mini(edge, 7 - y)
			if m & 8: edge = mini(edge, x)
			if edge == 0:
				return [_grey(1.3), 3]
			return [_grey((0.62 if edge == 1 else 0.86) + 0.12 * _rand(x / 4, y / 4, m)), 0])
	for v in 7:                           # what stands on roofs
		_pattern("kit", func(x, y): return _kit(v, x, y))
	for red in 2:                         # eight rows of a pitched roof, then the same with chimneys and dormers
		for extra in 2:
			for row in 8:
				_pattern("pitch" if red == 0 else "red", func(x, y): return _pitch(red == 1, extra == 1, row, x, y))
	for v in 6:                           # freight set down beside the pads
		_pattern("load", func(x, y): return _load(v, x, y))
	for v in 16:                          # a city's own paving: fans, four tiles across
		_pattern("fans", func(x, y): return _fan(v % 4 * N + x, v / 4 * N + y))
	for v in 16:                          # and big flags with worn joints
		_pattern("flags", func(x, y):
			var q := Vector2i(v % 4 * N + x, v / 4 * N + y)
			var row := q.y / 8
			var c := (q.x + row * 6) % 32
			var joint: bool = q.y % 8 == 0 or c % 16 == 0
			return [_grey(0.72 if joint else 0.9 + 0.22 * _rand(c / 16, row, 5) + 0.06 * _rand(q.x, q.y)), 0])

static func _kit(v: int, x: int, y: int) -> Array:
	var in_ := func(x0, y0, x1, y1): return x >= x0 and x <= x1 and y >= y0 and y <= y1
	match v:
		0:                                # a cooling unit with its fan
			if in_.call(1, 2, 6, 6):
				var fan: bool = Vector2(x - 3.5, y - 4.0).length() < 1.9
				return [_grey(0.5) if fan else _grey(1.35), 4 if fan else 5]
		1:                                # two vents and a pipe
			if in_.call(1, 1, 2, 2) or in_.call(5, 4, 6, 5):
				return [_grey(1.2), 7]
			if y == 7:
				return [_grey(1.1), 2]
		2:                                # a skylight
			if in_.call(1, 1, 6, 6):
				return [_grey(1.3), 2] if x in [1, 6] or y in [1, 6] or x == 3 else [Color("#6fb4d8"), 1, true]
		3:                                # a water tank on legs
			if Vector2(x - 3.5, y - 3.5).length() < 3.1:
				return [Color("#a87450") if (x + y) % 3 else Color("#8a5c40"), 13 if Vector2(x - 3.5, y - 3.5).length() < 1.6 else 11, true]
		4:                                # a way up
			if in_.call(0, 1, 5, 6):
				return [_grey(1.1 if y < 6 else 0.8), 10]
		5:                                # plants in boxes
			if y % 4 in [1, 2] and x > 0 and x < 7:
				return [Color("#4f8a48").lerp(Color("#86b45c"), _rand(x, y, 3)), 2 + int(_rand(x, y, 4) * 3.0), true]
		6:                                # an aerial
			if x == 3 and y == 3:
				return [_grey(1.4), 30]
			if in_.call(2, 2, 5, 5):
				return [_grey(1.0), 3]
	return [_grey(0.86 + 0.12 * _rand(x / 4, y / 4, v)), 0]

static func _pitch(red: bool, extra: bool, row: int, x: int, y: int) -> Array:
	var s := row * N + y
	var e := mini(s, 63 - s)
	var h := 1 + e / 2
	var v := (0.78 if s % 4 == 3 else 1.0) + 0.16 * _rand(x / 2, s / 4, 7)
	if e == 31:
		v = 1.3
	var c := Color(0.64, 0.36, 0.33) * v if red else _grey(v * 0.92)
	if extra and row == 2 and x in [2, 3] and y in [3, 4, 5]:
		return [Color("#8d6a5c"), 20, true]
	if extra and row == 5 and x > 0 and x < 7 and y < 6:        # a dormer, its window to the south
		return [Color("#ffd89a") if y == 5 and x in [3, 4] else Color(c * 1.1, 1), 13 - absi(x - 4) / 2]
	return [c, h]

static func _load(v: int, x: int, y: int) -> Array:
	var cols := [Color("#c8783c"), Color("#4a7fa8"), Color("#8a9098"), Color("#5c7a4c"), Color("#b8a060"), Color("#a04a40")]
	var c: Color = cols[v]
	if v % 3 == 2:                        # drums
		var q := Vector2(x % 4 - 1.5, y % 4 - 1.5)
		if q.length() < 1.7 and _rand(x / 4, y / 4, v) > 0.2:
			return [c if q.length() > 0.8 else c.lightened(0.25), 5, true]
	elif x > 0 and y > 0 and (y < 5 or x < 5 - v % 2):       # crates, strapped and stacked
		var up := 10 if x < 4 and y < 5 else 5
		return [c.darkened(0.3) if x % 4 == 0 or y % 4 == 0 else c.lightened(0.05 * ((x + y) % 3)), up, true]
	return [_grey(0.9), 0]

static func _fan(px: int, py: int) -> Array:
	var best := 99.0
	for oy in [0, 16, 32, 48]:            # rows of arcs, each half across from the last
		for ox in [-16, 0, 16, 32, 48]:
			var c := Vector2(ox + (8 if int(oy) % 32 == 16 else 0), oy)
			var d := Vector2(px + 0.5, py + 0.5).distance_to(c)
			if d < 16.0 and py < oy:
				best = d
				break
		if best < 99.0:
			break
	if best > 98.0:
		return [_grey(0.9), 0]
	var ring := int(best) % 4 == 0
	return [_grey(0.7 if ring else 0.94 + 0.2 * _rand(int(best) / 4, px / 3, py / 3)), 0]

# ------------------------------------------------------- pads, ships, domes

## Where w x h more tiles go on the sheet; x under 0 when it is full.
func _room(w: int, h: int) -> Vector2i:
	if _x + w > COLS:
		_x = 0
		_row += _tall
		_tall = 0
	if _row + h > ROWS:
		return Vector2i(-1, -1)
	_x += w
	_tall = maxi(_tall, h)
	return Vector2i(_x - w, _row)

## Room for a picture of w x h tiles; the same name gives the same one.
func _part(name: String, w: int, h: int, f: Callable) -> Array:
	if _parts.has(name):
		return _parts[name]
	var spot := _room(w, h)
	if spot.x < 0:
		return []
	var at := [spot.x, spot.y, w, h]
	_parts[name] = at
	var o := Vector2i(at[0], at[1])
	for j in h * N:
		for i in w * N:
			var t: Array = f.call(i, j)
			sheet.set_pixel(o.x * N + i, o.y * N + j, _texel(t[0], t[1], t.size() > 2 and t[2]))
			var k := (o.y + j / N) * COLS + o.x + i / N
			high[k] = maxi(high[k], int(t[1]))
	return at

func _lay(plan, part: Array, at: Vector2i, up := 0, round_ := false):
	if part.is_empty():
		return
	for j in part[3]:
		for i in part[2]:
			var x: int = at.x + i
			var yy: int = at.y + j
			if x < 0 or yy < 0 or x >= plan.w or yy >= plan.h:
				continue
			var n: int = (part[1] + j) * COLS + part[0] + i
			if round_ and high[n] == 0:
				continue
			_put((yy * plan.w + x) * 4, n, up)
			var b := yy / 8 * across + x / 8
			most[b] = maxi(most[b], mini(255, ((up + high[n]) / N + 2) * 6))

func _put(i: int, n: int, up := 0):
	map[i] = n % COLS
	map[i + 1] = n / COLS
	map[i + 2] = up
	map[i + 3] = high[n]

## A landing pad as on foot (terrain_gen.gdshader): a slab with a striped
## edge, lamps, a painted ring and cross. `ship`: what stands on it, or "".
func pad(plan, at: Vector2, tiles: int, ship := "", up := 0):
	var top: Array = ship_top(ship, int(tiles * N * SHIP_LONG)) if ship != "" else []
	var n := tiles * N
	var part := _part("pad%d%s" % [tiles, ship], tiles, tiles, func(x, y):
		if not top.is_empty():
			var sx: int = x - (n - top[0]) / 2
			var sy: int = y - (n - top[1]) / 2
			if sx >= 0 and sy >= 0 and sx < top[0] and sy < top[1]:
				var c: Color = top[2][sy * int(top[0]) + sx]
				if c.a > 0.0:
					return [Color(c.lightened(0.12), 1), 2 + int(c.a * 255.0), true]
		var d := Vector2(absf(x + 0.5 - n * 0.5), absf(y + 0.5 - n * 0.5))
		var edge := n * 0.5 - maxf(d.x, d.y)
		var r := d.length() / (n * 0.5)
		if edge < 2.6:
			if edge < 0.8:
				return [Color("#6c6f7a"), 2, true]
			var lamp: bool = (x % 16 == 8 or y % 16 == 8) and edge < 1.8
			return [Color(1, 0.82, 0.5) if lamp else (Color("#d8a23c") if (x + y) / 3 % 2 else Color("#26262c")), 2 if lamp else 1, true]
		if absf(r - 0.62) < 0.035 or (d.x < 1.0 and d.y < n * 0.15) or (d.y < 1.0 and d.x < n * 0.15):
			return [Color("#f4f6f8"), 1, true]
		var slab: bool = x % 11 == 0 or y % 11 == 0
		return [Color("#363845") if slab else Color("#4a4d5c").lightened(0.05 * _rand(x / 11, y / 11, 3) + 0.03 * _rand(x, y)), 1, true])
	if ship != "" and not part.is_empty():
		_sides("%s@%d" % [ship, tiles], part)
	_lay(plan, part, Vector2i((at - Vector2(tiles, tiles) * 0.5 + Vector2(0.5, 0.5)).floor()), up)

## What a ship parked on a pad looks like from behind and from its side, if the
## kits have it (fly_kit.py ship_sides()).
func _sides(name: String, part: Array):
	for k in _kits:
		if k[0].has(name) and not _parts.has(name):
			_parts[name] = part
			var e: Array = k[0][name].map(func(v): return int(v))
			_front(k[2], e, Vector2i(part[0], part[1]), part[2], part[3], part[2])

## A dome, round to the last small block, with ribs and lit panes.
func dome(plan, at: Vector2, r: float, lit: bool):
	var n := int(r) * 2 + 1
	var k := r * N
	var part := _part("dome%.1f%s" % [r, lit], n, n, func(x, y):
		var q := Vector2(x + 0.5 - n * N * 0.5, y + 0.5 - n * N * 0.5)
		var d := q.length() / k
		if d > 1.0:
			return [_grey(0.55), 0]
		if d > 0.93:
			return [_grey(0.72), 4]
		var a := fposmod(q.angle() / TAU * 16.0, 1.0)
		var hgt := 6 + int(sqrt(1.0 - d * d) * k * 0.8)
		var band := int(d * 7.0)
		var rib: bool = a < 0.14 or fposmod(d * 7.0, 1.0) < 0.12
		if d < 0.16:
			return [_grey(1.3), hgt + 3]
		if rib:
			return [_grey(0.7), hgt + 1]
		if lit and band in [4, 5] and _rand(int(fposmod(q.angle() / TAU, 1.0) * 16.0), band) > 0.45:
			return [Color(1, 0.82, 0.5), hgt, true]
		return [_grey(1.0 + 0.08 * _rand(x / 3, y / 3)), hgt])
	_lay(plan, part, Vector2i(at.floor()) - Vector2i.ONE * int(r), 0, true)

## A ship from above, nose up the page, `long` small blocks long: [w, h,
## colours, their height in alpha], from the voxels of its model.
static func ship_top(model: String, long: int) -> Array:
	var key := "%s%d" % [model, long]
	if _tops.has(key):
		return _tops[key]
	_tops[key] = []
	if not ResourceLoader.exists(DIR + model + ".png"):
		return []
	var s = JSON.parse_string(FileAccess.get_file_as_string(DIR + model + ".json"))
	var im: Image = Packed.read_file(DIR + model + ".png")
	if im == null:
		im = (load(DIR + model + ".png") as Texture2D).get_image()
	var pal: Image = (load(DIR + "palette.png") as Texture2D).get_image()
	for p in [im, pal]:
		if p.is_compressed():
			p.decompress()
	var w := int(s.w)
	var h := int(s.h)
	var deep := int(s.depth)
	var k := float(w) / long
	var across := int(h / k)
	var out: Array = []
	for y in long:
		var vx := w - 1 - int((y + 0.5) * k)
		for x in across:
			var vy := int((x + 0.5) * k)
			var c := Color(0, 0, 0, 0)
			var z := deep - 1
			while z >= 0:
				var p := im.get_pixel(w * (z + 1) + vx, vy)
				if p.a > 0.5 and p.r8 != 238 and p.r8 != 239:
					c = pal.get_pixel(p.r8, 0)
					c.a = float(maxi(1, int(z / k))) / 255.0
					break
				z -= 2
			out.append(c)
	_tops[key] = [across, long, out]
	return _tops[key]

# -------------------------------------------------- a capital's own models

func kits(names: Array):
	for n in names:
		_looks[n] = true
		var idx = JSON.parse_string(FileAccess.get_file_as_string(KIT + n + ".json"))
		if idx is Dictionary:
			_kits.append([idx, Packed.source(KIT + n + "_top.png"), Packed.source(KIT + n + "_front.png")])
	if fronts != null:
		return
	fronts = Image.create(1024, 1024, false, Image.FORMAT_RGBA8)
	front_at.resize(COLS * ROWS * 4)

## A model of the kits on the sheet: [column, row, tiles across, tiles down, its
## own colour], or [] for one that isn't in them.
func kit(name: String) -> Array:
	if _parts.has(name):
		return _parts[name]
	_parts[name] = []
	if name.begins_with("vx_ho_") and not _looks.has(name.get_slice("_", 2)):
		kits([name.get_slice("_", 2)])      # a guest from another city's builders
	for k in _kits:
		if not k[0].has(name):
			continue
		var e: Array = k[0][name].map(func(v): return int(v))
		var at := _room(e[2], e[3])
		if at.x < 0:
			return []
		var pic: Image = k[1].get_region(Rect2i(e[0] * N, e[1] * N, e[2] * N, e[3] * N))
		sheet.blit_rect(pic, Rect2i(0, 0, e[2] * N, e[3] * N), at * N)
		var px := pic.get_data()
		var sum := Vector3.ZERO
		var cnt := 0
		for j in e[3] * N:
			for i in e[2] * N:
				var q: int = (j * e[2] * N + i) * 4
				var h := px[q + 3] % 128
				if h > 0:
					var n: int = (at.y + j / N) * COLS + at.x + i / N
					if h > high[n]:
						high[n] = h
					if (i + j) % 5 == 0:
						sum += Vector3(px[q], px[q + 1], px[q + 2])
						cnt += 1
		_front(k[2], e, at, e[2], e[3])
		sum /= maxf(1.0, cnt) * 255.0
		_parts[name] = [at.x, at.y, e[2], e[3], Color(sum.x, sum.y, sum.z)]
		return _parts[name]
	return []

## Packs a kit's front picture in and tells its w x h patterns from `at` where
## to find it. `turn`: tiles into it that the picture of its side begins.
func _front(from: Image, e: Array, at: Vector2i, w: int, h: int, turn := 0):
	if _fx + e[6] > fronts.get_width():
		_fx = 0
		_fy += _ft
		_ft = 0
	if _fy + e[7] > fronts.get_height():
		var more := Image.create(fronts.get_width(), _fy + e[7] + 256, false, Image.FORMAT_RGBA8)
		more.blit_rect(fronts, Rect2i(Vector2i.ZERO, fronts.get_size()), Vector2i.ZERO)
		fronts = more
	fronts.blit_rect(from, Rect2i(e[4], e[5], e[6], e[7]), Vector2i(_fx, _fy))
	for j in h:
		for i in w:
			var n: int = ((at.y + j) * COLS + at.x + i) * 4
			front_at[n] = _fx + i * POINTS
			front_at[n + 1] = _fy + e[7]
			front_at[n + 2] = _fx
			front_at[n + 3] = e[6] + 4096 * (int(j) + turn)
	_fx += e[6]
	_ft = maxi(_ft, e[7])

## Stands it there, `up` small blocks above the ground, over anything lower.
func stand(plan, part: Array, at: Vector2i, up: int, c: Color):
	if c == Color.BLACK:
		c = part[4]
	for j in part[3]:
		for i in part[2]:
			var x: int = at.x + i
			var yy: int = at.y + j
			var n: int = (part[1] + j) * COLS + part[0] + i
			if x < 0 or yy < 0 or x >= plan.w or yy >= plan.h or high[n] == 0:
				continue
			var q: int = (yy * plan.w + x) * 4
			if map[q + 2] + map[q + 3] > up + high[n]:
				continue
			var ground: int = plan.raise[q / 4]
			_put(q, n, maxi(up, ground - 1))
			plan.kind[q / 4] = PART
			plan.col[q] = c.r8
			plan.col[q + 1] = c.g8
			plan.col[q + 2] = c.b8
			plan.col[q + 3] = mini(42, 1 + (up + high[n]) / N) * 6
			var lamp: Color = WINDOWS[(x / 5 * 7 + yy / 4 * 3) % 3] if high[n] > 20 else Color.BLACK      # seen from far off
			plan.lit[q] = lamp.r8
			plan.lit[q + 1] = lamp.g8
			plan.lit[q + 2] = lamp.b8
			var b := yy / 8 * across + x / 8
			most[b] = maxi(most[b], mini(255, ((up + high[n]) / N + 2) * 6))

# --------------------------------------------------------------- the map

## Works out a few more rows of tiles; true once all of it is done.
func work(plan, rows := 4) -> bool:
	if y >= plan.h:                      # then what stands on it, one at a time
		if stood < plan.parts.size():
			var p: Array = plan.parts[stood]
			if p[0] == "pad":
				pad(plan, p[1], p[2], p[3], p[4])
			else:
				dome(plan, p[1], p[2], p[3])
			stood += 1
		return stood >= plan.parts.size()
	var w: int = plan.w
	var kind: PackedByteArray = plan.kind
	var col: PackedByteArray = plan.col
	var end := mini(y + rows, plan.h)
	var fans: int = _at.fans if plan.fans else _at.flags
	while y < end:
		for x in w:
			var c := y * w + x
			var k := kind[c]
			if k == PART:
				continue
			var i := c * 4
			var r := hash(c)
			var up := col[i + 3]
			var at: int = plan.raise[c] - 1 if plan.raise[c] > 0 else maxi(0, up / 6 - 1) * N
			var b := y / 8 * across + x / 8
			if k == TREE or k == LOAD:
				up = 24
			if most[b] < up + 12:            # room for what stands on a roof
				most[b] = mini(255, up + 12)
			match k:
				BUILT:
					var m := 0
					if y > 0 and col[i - w * 4 + 3] < up: m = 1
					if x < w - 1 and col[i + 7] < up: m |= 2
					if y < plan.h - 1 and col[i + w * 4 + 3] < up: m |= 4
					if x > 0 and col[i - 1] < up: m |= 8
					_put(i, _at.kit + r / 7 % 7 if m == 0 and r % 3 == 0 else _at.roof + m, at)
				GROUND: _put(i, _at.turf + r % 4, at)
				ROAD: _put(i, _at.road + r % 4, at)
				APRON: _put(i, fans + y % 4 * 4 + x % 4, at)
				DIRT: _put(i, _at.dirt + r % 4)
				TREE: _put(i, _at.tree + r % 6 if r % 5 else _at.turf)
				FIELD: _put(i, _at.field + r % 2)
				ROCK: _put(i, _at.rock + r % 4, at)
				WATER: _put(i, _at.water + r % 2, at)
				PANEL: _put(i, _at.panel, at)
				LOAD: _put(i, _at.load + r % 6)
				_:
					if k >= STAIR and k < PITCH:
						_put(i, _at.stair + k - STAIR, at)
					elif k >= RED_PITCH:
						_put(i, _at.red + k - RED_PITCH + (8 if r % 5 == 0 else 0), at)
					elif k >= PITCH:
						_put(i, _at.pitch + k - PITCH + (8 if r % 5 == 0 else 0), at)
		y += 1
	return y >= plan.h and plan.parts.is_empty()
