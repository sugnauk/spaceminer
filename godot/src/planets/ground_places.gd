extends RefCounted
## The real places of a world, built on its globe as you see it from space:
## the capital in the shape of its streets (city_form.gd), your claim with the
## modules you put on it, outposts, camps, bunkers, wrecks, ore fields and
## caves. Reached as g.planet_view.places.
##
## Each place is a plan of small blocks: a colour, a height and a light per
## block, painted here once per place and packed into two textures.
## planet_hd.gdshader (place_at()) stands the plans up on the ground at the
## landing sites, under the clouds, with their windows lit after dark. The
## spots come from site_beacons.gd on_disc() and nowhere else.

const Form := preload("res://src/planets/city_form.gd")
const Air := preload("res://src/planets/city_air.gd")
const Tiles := preload("res://src/planets/fly_tiles.gd")
const FlyCity := preload("res://src/planets/fly_city.gd")
const Paving := preload("res://src/planets/city_paving.gd")
const Outposts := preload("res://src/planets/outposts.gd")
const MAX := 12                     # as many as the shader holds
const S := 96                       # blocks along a small place's side
const SHEET := 704                  # width of the packed sheet, at least
const GAP := 8                      # empty blocks between plans on the sheet
const CITY_W := 2700.0              # a city's width over the ground, world units ...
const CITY_SHARE := Vector2(0.19, 0.3)       # ... within this share of the globe's radius
const SMALL_W := 640.0
const SMALL_SHARE := Vector2(0.055, 0.1)
const HEIGHT := 6                   # a block of height in the sheet's alpha (0 = no block, 1 = flat ground)

## Bare ground, walls and roofs by what the world is made of.
const LAND := {
	"frozen": ["#9fb4c4", "#dfe9f0", "#7f9db4"], "volcanic": ["#453b38", "#a89c94", "#a8583c"], "desert": ["#a9825a", "#d8bd94", "#8f6a4c"],
	"toxic": ["#5d6440", "#a6a884", "#66734a"], "crystalline": ["#6d6a92", "#cfd0ea", "#7a70b0"], "metallic": ["#6a655f", "#a7a29a", "#7a5a48"],
	"anomalous": ["#5a4a78", "#b6a6d2", "#6e5aa0"], "rogue": ["#3a3f4c", "#8a93a4", "#4e6480"], "magnetic": ["#3a3f4c", "#8a93a4", "#4e6480"]}
const MOON := ["#6b6a6d", "#b8bcc4", "#7c8794"]
const GREEN := ["#8a7c5c", "#d6d2c4", "#7e93a6"]
const WARM := Color("#ffc878")
const COOL := Color("#8fe2ff")
const RED := Color("#ff5a48")

## One plan being painted: a colour with a height, and a light, per block.
class Plan:
	var w: int
	var h: int
	var col := PackedByteArray()
	var lit := PackedByteArray()
	var top := 1                    # the tallest block
	var pads: Array = []            # the middle of each landing pad
	var kind := PackedByteArray()   # what each block is, for the flight down (fly_tiles.gd)
	var parts: Array = []           # and what is bigger than one: ["pad", middle, tiles, ship, height], ["dome", middle, radius, lit]
	var raise := PackedByteArray()  # how high the ground of a block lies, small blocks + 1 (0: as col says)
	var ins := PackedByteArray()    # a capital: which of its tiles are inside it
	var light: Image = null         # its street lamps' light, a texel to 2 x 2 blocks
	var fans := false               # paved in fans, not flags
	var tiles = null                # its fly_tiles.gd, once somebody flies down to it

	func _init(ww: int, hh: int):
		w = ww
		h = hh
		col.resize(w * h * 4)
		lit.resize(w * h * 4)
		kind.resize(w * h)
		raise.resize(w * h)

	func twin() -> Plan:
		var p := Plan.new(w, h)
		p.col = col.duplicate()
		p.lit = lit.duplicate()
		p.kind = kind.duplicate()
		p.top = top
		p.fans = fans
		p.ins = ins
		return p

	## `l`: light in the windows down its walls; with `roof` its top glows too.
	## Flat ground covers the planet's own by `solid`, 0 to 1: a dirt yard is
	## half worn grass, and at 0 only the shadows fall on it.
	func put(x: int, y: int, c: Color, up: int, l := Color.BLACK, roof := false, solid := 0.7):
		if x < 0 or y < 0 or x >= w or y >= h:
			return
		var i := (y * w + x) * 4
		col[i] = c.r8
		col[i + 1] = c.g8
		col[i + 2] = c.b8
		col[i + 3] = up * HEIGHT
		lit[i] = l.r8
		lit[i + 1] = l.g8
		lit[i + 2] = l.b8
		lit[i + 3] = int(solid * 255.0) if up < 2 else (255 if roof else 128)
		kind[y * w + x] = Tiles.BUILT if up > 1 else Tiles.GROUND
		top = maxi(top, up)

	func mark(x: int, y: int, k: int):
		if x >= 0 and y >= 0 and x < w and y < h:
			kind[y * w + x] = k

	func mark_box(r: Rect2i, k: int):
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				mark(x, y, k)

	## Nobody else stands on the pad you come down on.
	func clear_pad(at: Vector2):
		for p in parts:
			if p[0] == "pad" and p[1].distance_to(at) < 1.0:
				tiles.pad(self, p[1], p[2], "", p[4])

	func up_at(x: int, y: int) -> int:
		return 0 if x < 0 or y < 0 or x >= w or y >= h else col[(y * w + x) * 4 + 3] / HEIGHT

	## A box; `win` lights some of its blocks.
	func box(r: Rect2i, c: Color, up: int, win := Color.BLACK, share := 0.0):
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				var k := hash(Vector3i(x, y, up)) % 100
				var rim := x == r.position.x or y == r.position.y or x == r.end.x - 1 or y == r.end.y - 1
				put(x, y, c * (0.93 + 0.0014 * k) * (1.0 if rim else 0.9), up, win if float(k) < share * 100.0 else Color.BLACK)

	func disc(at: Vector2, r: float, c: Color, up: int, l := Color.BLACK):
		for y in range(floori(at.y - r), ceili(at.y + r) + 1):
			for x in range(floori(at.x - r), ceili(at.x + r) + 1):
				if Vector2(x, y).distance_to(at) <= r:
					put(x, y, c, up, l)

	func dome(at: Vector2, r: float, c: Color, l := Color.BLACK):
		parts.append(["dome", at, r, l != Color.BLACK])
		for y in range(floori(at.y - r), ceili(at.y + r) + 1):
			for x in range(floori(at.x - r), ceili(at.x + r) + 1):
				var d := Vector2(x, y).distance_to(at) / r
				if d <= 1.0:
					var rib := (x - int(at.x)) % 3 == 0
					put(x, y, c * (0.82 if rib else 1.0), 2 + int(sqrt(1.0 - d * d) * r * 0.8), l if rib and d > 0.5 else Color.BLACK)

	## A landing pad: a dark square deck, a painted ring and lamps round it.
	func pad(at: Vector2, r: float, lamp: Color, up := 2, ship := ""):
		pads.append(at)
		parts.append(["pad", at, int(r) * 2 + 1 if r < 11.0 else 24, ship, maxi(0, up - 2) * 8])
		var n := int(r) if r < 11.0 else 12
		for y in range(-n, n + 1 if r < 11.0 else n):
			for x in range(-n, n + 1 if r < 11.0 else n):
				var d := Vector2(x, y).length() / r
				var rim := maxi(absi(x), absi(y)) >= n
				var mark_ := absf(d - 0.62) < 0.07 or (d < 0.3 and (x == 0 or y == 0))
				put(floori(at.x) + x, floori(at.y) + y, Color("#8f7a4c") if rim else (Color("#aeb3bc") if mark_ else Color("#4a4d5c")), up, lamp if rim and (x + y) % 3 == 0 else Color.BLACK)

	## Worn ground with a ragged edge under everything that is built.
	func clearing(at: Vector2, r: Vector2, c: Color, rng: RandomNumberGenerator):
		var nz := FastNoiseLite.new()
		nz.seed = rng.randi() % 9999
		nz.frequency = 0.09
		for y in h:
			for x in w:
				var d := ((Vector2(x, y) - at) / r).length() + nz.get_noise_2d(x, y) * 0.45
				if d < 1.3:
					put(x, y, c * (0.9 + 0.002 * (hash(Vector2i(x, y)) % 100)), 1, Color.BLACK, false, clampf((1.0 - d) * 1.5, 0.0, 0.62))
					mark(x, y, Tiles.DIRT)

	## A road or a track, `wide` blocks across, over the ground only.
	func road(a: Vector2, b: Vector2, c: Color, wide := 2, lamp := Color.BLACK):
		var n := maxi(1, int(a.distance_to(b) * 1.5))
		for i in n + 1:
			var p := a.lerp(b, float(i) / n)
			for dx in wide:
				for dy in wide:
					if up_at(int(p.x) + dx, int(p.y) + dy) < 2:
						put(int(p.x) + dx, int(p.y) + dy, c, 1, lamp if i % 9 == 0 and dx + dy == 0 else Color.BLACK)
						mark(int(p.x) + dx, int(p.y) + dy, Tiles.ROAD)

var g
var city = null              # the capital you are flying to or from, as it really stands
var budget := 3000           # microseconds of painting a frame (dev shots raise it)
var made := {}               # what a place looks like -> its Plan (a City until it is painted)
var _on = null               # the spots the globe shows now
var _seen := -1              # and how many of them you know of
var _keys: Array = []        # the sites on the globe now, in the shader's order
var _hot: Array = []         # how brightly each is picked out, 0..1
var _todo: Array = []        # places still to paint for this globe

func _init(game):
	g = game

## Called every frame by planet_view.gd: puts this world's places on its
## globe, and again when one is built, found or moved ashore.
func step():
	var L = g.get("landing")
	if L == null or DisplayServer.get_name() == "headless":
		return
	var m: ShaderMaterial = g.planet_view.hd.material
	var bk := body()
	var spots: Dictionary = L.beacons.on_disc(bk) if bk != "" else {}
	var list: Array = L.sites_on(bk).filter(func(s): return L.beacons.known(s)) if bk != "" else []
	if not is_same(spots, _on) or list.size() != _seen:
		_on = spots
		_seen = list.size()
		_todo = list.slice(0, MAX)
		m.set_shader_parameter("place_n", 0)
		_keys = []
	if _todo.is_empty():
		_light(m)
		return
	for s in _todo:
		var k := look_key(s)
		if not made.has(k):
			made[k] = City.new(s) if str(s.kind) == "city" else paint(s)
		var t0 := Time.get_ticks_usec()
		while made[k] is City:
			var done = made[k].work()
			if done != null:
				made[k] = done
			elif Time.get_ticks_usec() - t0 > budget:
				return
	pack(m, _todo, spots, g.planet_view.look_tilt(0.0), g.planet_view.radius)
	_todo = []

## Paints a site's plan a bit further, for a flight down to it (landing.gd): the
## Plan once it is done, null until then. near: with its small blocks too.
## map: a capital's own, to stand its houses on (fly_city.gd).
func want(s: Dictionary, usec := 12000, near := false, map := {}):
	var k := look_key(s)
	if not made.has(k):
		made[k] = City.new(s) if str(s.kind) == "city" else paint(s)
	var t0 := Time.get_ticks_usec()
	while made[k] is City and Time.get_ticks_usec() - t0 < usec:
		var done = made[k].work()
		if done != null:
			made[k] = done
	if made[k] is City:
		return null
	var plan: Plan = made[k]
	if near and not map.is_empty() and not plan.ins.is_empty():
		if city == null or not is_same(city.map, map):
			city = FlyCity.new(plan, map, s, FlyCity.Air.POOLS)
		while city.work():
			if Time.get_ticks_usec() - t0 > usec:
				return null
		return city.plan
	if near:                         # and what its blocks are made of close to
		if plan.tiles == null:
			plan.tiles = Tiles.new(plan)
		while not plan.tiles.work(plan):
			if Time.get_ticks_usec() - t0 > usec:
				return null
	return plan

## Which way is up at a site, and which way its plan lies, in planet space.
static func stand(m: ShaderMaterial, off: Vector2, tilt: float) -> Array:
	var pose: Basis = m.get_shader_parameter("pose") * Basis(Vector3.RIGHT, -tilt)
	var up: Vector3 = pose * load("res://src/planets/site_beacons.gd").out_of(off)
	var side: Vector3 = pose * Vector3.RIGHT
	return [up, (side - up * side.dot(up)).normalized()]

## The light over a capital's streets after dark, black for anywhere else.
static func glow(s: Dictionary) -> Color:
	if str(s.get("kind", "")) != "city":
		return Color.BLACK
	var two: Array = City.NEON.get(str(Form.of(s).look), City.NEON.neon)
	return (two[0] as Color).lerp(two[1], 0.4)

## The block of a site's plan that pad `n` (1-based) stands on.
static func pad_cell(plan, n: int) -> Vector2:
	return Vector2(plan.w, plan.h) * 0.5 if plan.pads.is_empty() else plan.pads[maxi(0, n - 1) % plan.pads.size()]

## Picks places out in their light's own colour: the one you are over or
## heading for in full, those with a contract at half. The rest stay dark.
func _light(m: ShaderMaterial):
	if _keys.is_empty():
		return
	var B = g.landing.beacons
	var at: String = B.here()
	var to: String = B.aim()
	var job: Array = B.jobs()
	var hot := PackedVector4Array()
	for i in MAX:
		if i >= _keys.size():
			hot.append(Vector4.ZERO)
			continue
		var k := str(_keys[i][0])
		var want := 1.0 if k in [at, to] else (0.5 if k in job else 0.0)
		if g.landing.landed():
			want = 0.0
		_hot[i] = lerpf(_hot[i], want, 0.08)
		var c: Color = B.MISSION if k in job else B.COLS.get(str(_keys[i][1]), COOL)
		hot.append(Vector4(c.r, c.g, c.b, _hot[i]))
	m.set_shader_parameter("place_hot", hot)

## True once a site's place is drawn on the globe (its light needs no mark).
func shows(key: String) -> bool:
	return _keys.any(func(k): return k[0] == key)

## The planet below you, "" for one without ground to build on.
func body() -> String:
	for b in g.landing.bodies(int(g.planet_view.planet_i)):
		if b.kind != "moon":
			return str(b.key)
	return ""

## What makes a place look as it does: a claim changes with its modules.
static func look_key(s: Dictionary) -> String:
	return "%s:%d" % [s.key, hash(s.get("modules", []))]

## Packs the plans on one sheet and hands the globe their spots: `tilt` is
## the look the spots are measured at, `radius` the globe's in world units.
func pack(m: ShaderMaterial, list: Array, spots: Dictionary, tilt: float, radius: float):
	var rects: Array = []
	var x := 0
	var y := 0
	var row := 0
	var across := SHEET                  # a wide city (city_plans.gd `w`) needs more
	for s in list:
		across = maxi(across, made[look_key(s)].w)
	for s in list:
		var p: Plan = made[look_key(s)]
		if x + p.w > across:
			x = 0
			y += row + GAP
			row = 0
		rects.append(Rect2i(x, y, p.w, p.h))
		x += p.w + GAP
		row = maxi(row, p.h)
	var size := Vector2i(across, y + row)
	var col := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	var lit := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	var at := PackedVector4Array()
	var east := PackedVector4Array()
	var part := PackedVector4Array()
	var city := PackedFloat32Array()
	for i in list.size():
		var p: Plan = made[look_key(list[i])]
		var r: Rect2i = rects[i]
		var whole := Rect2i(0, 0, p.w, p.h)
		col.blit_rect(Image.create_from_data(p.w, p.h, false, Image.FORMAT_RGBA8, p.col), whole, r.position)
		lit.blit_rect(Image.create_from_data(p.w, p.h, false, Image.FORMAT_RGBA8, p.lit), whole, r.position)
		# up at the site, and which way its plan lies: as you look at it
		var off: Vector2 = spots.get(str(list[i].key), Vector2.ZERO)
		var way := stand(m, off, tilt)
		var up: Vector3 = way[0]
		var side: Vector3 = way[1]
		at.append(Vector4(up.x, up.y, up.z, width(list[i], radius) / p.w * g.planet_view.FACE_K))
		east.append(Vector4(side.x, side.y, side.z, p.top))
		part.append(Vector4(r.position.x, r.position.y, p.w, p.h))
		city.append(1.0 if str(list[i].kind) == "city" else 0.0)
	while at.size() < MAX:
		at.append(Vector4.ZERO)
		east.append(Vector4.ZERO)
		part.append(Vector4.ZERO)
		city.append(0.0)
	# where each place is, blurred: its outline when it is picked out
	var halo := Image.create(ceili(size.x / 4.0), ceili(size.y / 4.0), false, Image.FORMAT_L8)
	for i in list.size():
		halo.blit_rect(_halo(made[look_key(list[i])]), Rect2i(0, 0, rects[i].size.x / 4, rects[i].size.y / 4), rects[i].position / 4)
	m.set_shader_parameter("place_halo", ImageTexture.create_from_image(halo))
	_keys = list.map(func(s): return [str(s.key), str(s.kind)])
	_hot = []
	_hot.resize(list.size())
	_hot.fill(0.0)
	col.generate_mipmaps()
	lit.generate_mipmaps()
	m.set_shader_parameter("place_tex", ImageTexture.create_from_image(col))
	m.set_shader_parameter("place_lit", ImageTexture.create_from_image(lit))
	m.set_shader_parameter("place_at", at)
	m.set_shader_parameter("place_east", east)
	m.set_shader_parameter("place_part", part)
	m.set_shader_parameter("place_city", city)
	m.set_shader_parameter("place_n", list.size())

## How built-up a plan is round each point, a quarter its size.
static func _halo(p: Plan) -> Image:
	var w := p.w / 4
	var h := p.h / 4
	var on := PackedByteArray()
	on.resize(w * h)
	for y in h:
		for x in w:
			var i := ((y * 4 + 2) * p.w + x * 4 + 2) * 4
			if p.col[i + 3] > HEIGHT or p.lit[i + 3] > 90:
				on[y * w + x] = 255
	var img := Image.create_from_data(w, h, false, Image.FORMAT_L8, on)
	# halved with every texel counted, then back up smoothly
	var k := 8 if p.w > S else 4
	img.generate_mipmaps()
	img.resize(maxi(3, w / k), maxi(3, h / k), Image.INTERPOLATE_TRILINEAR)
	img.resize(w, h, Image.INTERPOLATE_CUBIC)
	img.clear_mipmaps()
	return img

## How wide a place's plan lies on the globe, in globe radii.
static func width(s: Dictionary, radius: float) -> float:
	if str(s.kind) == "city":
		return clampf(CITY_W / radius, CITY_SHARE.x, CITY_SHARE.y)
	return clampf(SMALL_W / radius, SMALL_SHARE.x, SMALL_SHARE.y)

# --------------------------------------------------------- the small places

static func paint(s: Dictionary) -> Plan:
	var p := Plan.new(S, S)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(s.get("seed", 1)) * 31 + 5
	var land: Array = MOON if str(s.get("biome", "")) == "lunar" and str(s.get("ptype", "")) == "" else LAND.get(str(s.get("ptype", "")), GREEN)
	var dirt := Color(land[0])
	var wall := Color(land[1])
	var roof := Color(land[2])
	var mid := Vector2(S, S) * 0.5
	match str(s.kind):
		"lz": _port(p, rng, dirt, wall, roof, mid)
		"claim": _claim(p, rng, s, dirt, mid)
		"camp": _camp(p, rng, dirt, mid)
		"bunker": _bunker(p, rng, dirt, wall, mid)
		"crash": _crash(p, rng, dirt, mid)
		"ore": _ore(p, rng, s, dirt, mid)
		"cave": _cave(p, rng, dirt, mid)
		_: _outpost(p, rng, dirt, wall, roof, mid)
	return p

## A landing zone: four pads under the tower, a terminal, sheds and houses.
static func _port(p: Plan, rng: RandomNumberGenerator, dirt: Color, wall: Color, roof: Color, mid: Vector2):
	var tar := Color("#6b6e76")
	p.clearing(mid, Vector2(46, 42), dirt, rng)
	var worn := FastNoiseLite.new()
	worn.seed = rng.randi() % 9999
	worn.frequency = 0.08
	for y in range(36, 78):
		for x in range(9, 88):         # the apron, its edges lost in the dirt
			var rim := minf(minf(x - 9, 88 - x), minf(y - 36, 78 - y)) * 0.13 + worn.get_noise_2d(x, y) * 0.7
			if rim > 0.0:
				p.put(x, y, tar.lerp(dirt, 0.25), 1, Color.BLACK, false, minf(rim, 0.78))
				p.mark(x, y, Tiles.APRON)
	p.road(mid + Vector2(0, 20), Vector2(50, 95), tar, 3, WARM)
	p.road(Vector2(16, 40), Vector2(0, 18), tar, 2, WARM)
	for i in 4:
		p.pad(Vector2(24 + i * 16, 60 if i % 2 == 0 else 56), 6.5 if i < 3 else 8.0, COOL)
	p.box(Rect2i(26, 31, 34, 9), wall, 6, WARM, 0.3)
	p.box(Rect2i(30, 33, 26, 5), roof, 8, WARM, 0.12)
	p.box(Rect2i(64, 28, 6, 6), wall, 17)
	p.box(Rect2i(62, 26, 10, 10), roof, 20, COOL, 0.6)
	p.box(Rect2i(65, 29, 4, 4), wall, 22, RED, 0.3)
	for i in 14:
		var at := Vector2i(16 + rng.randi() % 58, 12 + rng.randi() % 13)
		p.box(Rect2i(at, Vector2i(rng.randi_range(4, 7), rng.randi_range(4, 6))), roof if i % 3 == 0 else wall, rng.randi_range(4, 9), WARM, 0.25)
	for i in 5:
		p.box(Rect2i(14 + i * 14, 78, 10, 6), roof, 5, WARM, 0.08)

## An outpost: domes joined by tubes, a pad, sheds, panels and a mast.
static func _outpost(p: Plan, rng: RandomNumberGenerator, dirt: Color, wall: Color, roof: Color, mid: Vector2):
	p.clearing(mid, Vector2(40, 34), dirt, rng)
	var road := dirt * 0.72
	var flip := rng.randf() < 0.5
	var fx := func(x: float) -> float: return S - x if flip else x
	p.road(mid, Vector2(fx.call(94.0), 70), Color(road, 1), 2, WARM)
	p.road(mid, Vector2(fx.call(6.0), 26), Color(road, 1), 2)
	var domes := [Vector2(fx.call(38.0), 40), Vector2(fx.call(53.0), 32), Vector2(fx.call(30.0), 55)]
	p.road(domes[0], domes[1], wall * 0.8, 3)
	p.road(domes[0], domes[2], wall * 0.8, 3)
	p.dome(domes[0], 9.0, wall, WARM)
	p.dome(domes[1], 6.5, wall, COOL)
	p.dome(domes[2], 6.0, roof, WARM)
	p.pad(Vector2(fx.call(64.0), 57), 8.5, COOL)
	for i in 3:
		p.box(Rect2i(int(fx.call(46.0)) - 3, 52 + i * 8, 8, 5), roof if i != 1 else wall, 5 + i, WARM, 0.2)
	for i in 5:
		var q := Rect2i(int(fx.call(70.0 + (i % 3) * 7.0)) - 2, 30 + (i / 3) * 7, 5, 4)
		p.box(q, Color("#27406e"), 3)
		p.mark_box(q, Tiles.PANEL)
	p.box(Rect2i(int(fx.call(28.0)), 26, 2, 2), wall, 17, RED, 1.0)

## Your claim, module by module where you put them (outposts.gd, 10 x 10).
static func _claim(p: Plan, rng: RandomNumberGenerator, s: Dictionary, dirt: Color, mid: Vector2):
	const CELL := 7
	p.clearing(mid, Vector2(44, 44), dirt, rng)
	var o := Vector2i(13, 13)
	p.box(Rect2i(o, Vector2i(70, 70)), Color(dirt * 0.86, 1), 1)
	for i in 71:                           # the fence line and its lamps
		if i % 5 > 1:
			continue
		for q in [Vector2i(i, 0), Vector2i(i, 70), Vector2i(0, i), Vector2i(70, i)]:
			p.put(o.x + q.x, o.y + q.y, Color("#aab4c0"), 2, WARM if i % 10 == 0 else Color.BLACK)
	p.road(mid + Vector2(0, 34), Vector2(48, 95), Color(dirt * 0.7, 1), 3, WARM)
	for m in s.get("modules", []):
		var def: Dictionary = Outposts.MODULES.get(str(m.key), {})
		if def.is_empty():
			continue
		var size := Vector2i(int(def.size[0]), int(def.size[1])) * CELL
		var r := Rect2i(o + Vector2i(int(m.x), int(m.y)) * CELL + Vector2i.ONE, size - Vector2i.ONE)
		var c := Color(str(def.col))
		var hull := Color("#c8ced6")
		var glow := WARM if m.get("on", true) else Color.BLACK
		var c0 := Vector2(r.position) + Vector2(r.size) * 0.5
		match str(m.key):
			"pad_m", "pad_l":
				p.pad(c0, r.size.x * 0.48, COOL)
			"solar":
				p.box(r, Color("#27406e"), 3)
				p.mark_box(r, Tiles.PANEL)
			"hab", "lifesup":
				p.dome(c0, 3.4, hull.lerp(c, 0.35), glow)
			"silo", "geo":
				p.disc(c0, 3.0, hull, 9)
				p.disc(c0, 1.6, c, 10, glow)
			"drill", "uplink", "turret":
				p.box(r, hull * 0.7, 3)
				p.box(Rect2i(Vector2i(c0) - Vector2i.ONE, Vector2i(3, 3)), c, 12 if str(m.key) != "turret" else 6, glow, 0.5)
			_:
				p.box(r, hull, 6, glow, 0.2)
				p.box(r.grow(-2), c, 7)

## A camp: a rough wall with a gap, shacks, a watchtower, fires.
static func _camp(p: Plan, rng: RandomNumberGenerator, dirt: Color, mid: Vector2):
	p.clearing(mid, Vector2(38, 34), Color(dirt * 0.8, 1), rng)
	var gate := rng.randf() * TAU
	for i in 220:
		var a := TAU * i / 220.0
		if absf(angle_difference(a, gate)) < 0.22:
			continue
		var q := mid + Vector2.from_angle(a) * (27.0 + 2.5 * sin(a * 5.0 + gate))
		p.box(Rect2i(Vector2i(q), Vector2i(2, 2)), Color("#6b5344") if i % 7 else Color("#8d8577"), 4 + i % 3)
	p.road(mid, mid + Vector2.from_angle(gate) * 46.0, Color(dirt * 0.6, 1), 3)
	for i in 9:
		var q := mid + Vector2.from_angle(gate + PI + (i - 4) * 0.55) * rng.randf_range(12.0, 19.0)
		p.box(Rect2i(Vector2i(q) - Vector2i(3, 2), Vector2i(rng.randi_range(5, 8), rng.randi_range(4, 6))), [Color("#8a4f36"), Color("#6d6a66"), Color("#a07a4a")][i % 3], rng.randi_range(4, 7), RED, 0.12)
	p.disc(mid, 2.5, Color("#ffb060"), 1, Color("#ff9a40"))
	var tw := mid + Vector2.from_angle(gate + 0.55) * 21.0
	p.box(Rect2i(Vector2i(tw), Vector2i(4, 4)), Color("#7a5a44"), 14, RED, 0.5)

## A bunker: a low six-sided slab with a lit door, guns and a mast.
static func _bunker(p: Plan, rng: RandomNumberGenerator, dirt: Color, wall: Color, mid: Vector2):
	p.clearing(mid, Vector2(33, 28), dirt, rng)
	var slab := wall.lerp(Color("#7d8288"), 0.65)
	for k in 3:
		for y in S:
			for x in S:
				var d := (Vector2(x, y) - mid).abs()
				if maxf(d.y, d.x * 0.866 + d.y * 0.5) < 19.0 - k * 5.0:
					p.put(x, y, slab * (1.0 - 0.07 * float(k)) * (0.94 + 0.001 * (hash(Vector2i(x, y)) % 100)), 3 + k * 2)
	p.box(Rect2i(43, 62, 11, 6), Color("#3c4148"), 4, Color("#ffb45a"), 0.4)
	p.road(Vector2(47, 68), Vector2(44, 95), Color(dirt * 0.65, 1), 3)
	for q in [Vector2i(24, 34), Vector2i(68, 34), Vector2i(68, 60), Vector2i(24, 60)]:
		p.box(Rect2i(q, Vector2i(4, 4)), Color("#565c64"), 7, RED, 0.2)
	p.box(Rect2i(50, 42, 2, 2), wall, 16, RED, 1.0)

## A wreck: the furrow it ploughed, burnt ground and the hull in pieces.
static func _crash(p: Plan, rng: RandomNumberGenerator, dirt: Color, mid: Vector2):
	var a := rng.randf_range(-0.6, 0.6) + (PI if rng.randf() < 0.5 else 0.0)
	var go := Vector2.from_angle(a)
	var n := go.orthogonal()
	p.clearing(mid + go * 10.0, Vector2(24, 20), Color(dirt * 0.45, 1), rng)
	for i in 60:
		var q := mid + go * (i - 48.0)
		var w := 2 + i / 11
		for k in range(-w, w + 1):
			var v := Vector2i(q + n * k)
			p.put(v.x, v.y, Color(dirt * (0.3 if absi(k) < w else 0.95), 1), 1 if absi(k) < w else 3)
	for i in 5:                            # the hull, broken off section by section
		var q := mid + go * (i * 7.0 - 8.0) + n * rng.randf_range(-2.0, 2.0)
		var r := [3.0, 4.5, 6.0, 5.5, 3.5][i] as float
		var skin := Color("#98a1ac") if i % 2 == 0 else Color("#7a6455")
		p.disc(q, r, skin, 3 + int(r * 0.6))
		p.disc(q, r * 0.6, Color(skin * 1.12, 1), 4 + int(r))
		if i in [1, 3]:                    # torn open: ribs and dark between
			for k in range(-3, 4):
				p.box(Rect2i(Vector2i(q + go.rotated(0.3) * k) - Vector2i(0, 2), Vector2i(1, 5)), Color("#23262c") if k % 2 else skin, 3 if k % 2 else 6, RED if k == 1 else Color.BLACK, 0.5)
	for i in 16:
		var q := Vector2i(mid + go * rng.randf_range(-20.0, 34.0) + n * rng.randf_range(-22.0, 22.0))
		p.box(Rect2i(q, Vector2i(rng.randi_range(1, 3), rng.randi_range(1, 3))), Color("#9aa2ac"), 2 + rng.randi() % 2)
	p.disc(mid + go * 24.0, 1.8, Color("#ff9a50"), 5, Color("#ff7a30"))

## An ore field: stepped diggings and crystals in the ore's own colour.
static func _ore(p: Plan, rng: RandomNumberGenerator, s: Dictionary, dirt: Color, mid: Vector2):
	p.clearing(mid, Vector2(42, 36), Color(dirt * 0.9, 1), rng)
	var vein := Color.from_hsv(float((int(s.get("ore", 0)) * 47) % 100) / 100.0, 0.5, 0.95)
	for i in 3:
		var q := mid + Vector2.from_angle(TAU * i / 3.0 + rng.randf()) * 18.0
		for k in 4:
			p.disc(q, 13.0 - k * 3.0, Color(dirt * (0.85 - 0.17 * k), 1), 5 - k)
	for i in 34:
		var q := mid + Vector2.from_angle(rng.randf() * TAU) * 34.0 * sqrt(rng.randf())
		var r := rng.randf_range(0.8, 2.6)
		p.disc(q, r, Color(vein * rng.randf_range(0.75, 1.0), 1), 4 + int(r * 2.6), Color(vein * 0.55, 1))

## A cave: a ring of rock round a black hole.
static func _cave(p: Plan, rng: RandomNumberGenerator, dirt: Color, mid: Vector2):
	p.clearing(mid, Vector2(27, 23), dirt, rng)
	for i in 60:
		var a := rng.randf() * TAU
		var q := mid + Vector2.from_angle(a) * rng.randf_range(11.0, 19.0)
		p.disc(q, rng.randf_range(1.5, 4.0), Color(dirt * rng.randf_range(0.65, 0.95), 1), rng.randi_range(3, 8))
	p.disc(mid + Vector2(0, 1), 10.0, Color("#0c0b10"), 1)
	p.road(mid + Vector2(0, 10), mid + Vector2(-6, 40), Color(dirt * 0.7, 1), 2)

# ------------------------------------------------------------- the capital

## A capital painted some rows at a time: its true outline, streets, river
## and districts (city_form.gd), one block of the plan per tile, with suburbs
## thinning out into the country round it.
class City:
	const M := 44                   # country round the city, tiles
	const ROOFS := {"neon": Color("#7f8aa6"), "rust": Color("#a06c50"), "hive": Color("#8a4a5a"), "ice": Color("#d2e1ec"), "glass": Color("#a99fd6"), "sand": Color("#d3ad7b")}
	## The glow of the market's streets, then the showroom quarter's.
	const NEON := {"neon": [Color("#ff5ab4"), Color("#4cc4f0")], "hive": [Color("#ffb25a"), Color("#b99cff")], "rust": [Color("#ff7a3a"), Color("#ffc65a")], "ice": [Color("#ff9ad0"), Color("#8fe4ff")],
		"glass": [Color("#e07cff"), Color("#6ff0e0")], "sand": [Color("#5ad8e0"), Color("#ffb84a")]}
	var form: Dictionary
	var plan: Plan
	var ins: PackedByteArray
	var street: PackedByteArray
	var near: Image                 # how near the city a tile is, 0..1
	var rough := FastNoiseLite.new()        # frays every edge of it
	var ar: Array
	var y := -1
	var wide: int
	var roof: Color
	var lit: Array
	var liq: Color
	var land: Color
	var trees: Color
	var own := {}                   # the ground of a city with streets of its own
	var fans := false
	var open := true                # houses may spread past the outline

	func _init(s: Dictionary):
		fans = Paving.of(s) in [Paving.FANS, Paving.SCALES, Paving.WAVES]
		form = Form.of(s)
		wide = Form.width(form)
		land = Color((LAND.get(str(s.get("ptype", "")), GREEN) as Array)[0])
		trees = Color("#3f7a3c") if str(s.get("ptype", "")) in ["temperate", "ocean", ""] else land.lerp(Color("#4f8a74"), 0.45)
		open = str(form.shape) != "domes" and str(form.edge) != "fort" and int(form.get("moat", 0)) == 0
		rough.seed = int(s.get("seed", 1)) % 9973
		rough.frequency = 0.03
		rough.fractal_octaves = 2

	## Paints a bit more: the Plan when it is done, null until then.
	func work() -> Plan:
		if y < 0:
			ar = Form.areas(form)
			ins = Form.mask(form, wide)
			own = Air._own(form)
			street = own.open if not own.is_empty() else Form._streets(form, ar, ins, wide)
			plan = Plan.new(wide + M * 2, Form.H + M * 2)
			plan.fans = fans
			plan.ins = ins
			roof = ROOFS[str(form.look)].lerp(land, 0.25)
			lit = Air.LIT[str(form.look)]
			liq = Air.LIQ.get(int(form.liquid), Air.LIQ[0])
			var small := Image.create_from_data(wide, Form.H, false, Image.FORMAT_L8, Air._white(ins))
			near = Image.create(plan.w, plan.h, false, Image.FORMAT_L8)
			near.blit_rect(small, Rect2i(0, 0, wide, Form.H), Vector2i(M, M))
			near.resize(plan.w / 44, plan.h / 44, Image.INTERPOLATE_BILINEAR)
			near.resize(plan.w, plan.h, Image.INTERPOLATE_CUBIC)
			y = 0
		elif y < plan.h:
			for k in 4:
				if y < plan.h:
					_row(y - M)
				y += 1
		else:
			_finish()
			return plan
		return null

	func put(x: int, yy: int, c: Color, up: int, l := Color.BLACK, roof_too := false, solid := 0.7):
		plan.put(x + M, yy + M, c, up, l, roof_too, solid)

	## How much of a town stands here: 1 in the middle, thinning out in tongues
	## and gaps toward the country, never along a line.
	func dense(x: int, yy: int) -> float:
		var k := near.get_pixel(clampi(x + M, 0, plan.w - 1), clampi(yy + M, 0, plan.h - 1)).r
		return clampf(k * 1.5 - 0.42 + rough.get_noise_2d(x, yy) * 0.75, 0.0, 1.0)

	## The same for a whole plot, worked out once.
	var _plots := {}
	func plot_dense(p: Vector2i, w: int, h: int, from := 0) -> float:
		var key := Vector3i(p.x + from * 1000, p.y, w)
		if not _plots.has(key):
			_plots[key] = dense(from + p.x * w + w / 2, p.y * h + h / 2)
		return _plots[key]

	func _row(yy: int):
		for x in range(-M, wide + M):
			var on := inside(x, yy)
			var k := near.get_pixel(x + M, yy + M).r
			if k > 0.03 or on:             # the land itself, for shadows to fall on
				put(x, yy, land, 1, Color.BLACK, false, 0.0)
			if yy >= 0 and yy < Form.H and x >= 0 and x < wide and street[yy * wide + x] == 1:
				_road(x, yy)
			elif on and _rim(x, yy):
				pass
			elif on or open:
				var p := Vector2i(floori(x / 12.0), floori(yy / 9.0))
				var d := plot_dense(p, 12, 9)
				_house(x, yy, x - p.x * 12, yy - p.y * 9, hash(p), d if open else maxf(d, 0.55))
			elif int(form.get("moat", 0)) > 0 and k > 0.3 + rough.get_noise_2d(x * 2, yy * 2) * 0.35:
				var crust := absf(rough.get_noise_2d(x * 2.2 + 300.0, yy * 2.2)) > 0.09     # cooled, but for a few streams
				put(x, yy, Color(land * 0.6, 1) if crust else Color(liq * 0.85, 1), 1, Color(liq * 0.9, 1) if int(form.liquid) == 5 and not crust else Color.BLACK, true, 0.45 if crust else 0.85)

	func inside(x: int, yy: int) -> bool:
		return yy >= 0 and yy < Form.H and x >= 0 and x < wide and ins[yy * wide + x] == 1

	## What runs round the city, by its kind: a fort's wall, a crater's rock
	## lip, the foot of a heated dome, crystals, a quay. False inside it.
	func _rim(x: int, yy: int) -> bool:
		var t := 3
		if inside(x - t, yy) and inside(x + t, yy) and inside(x, yy - t) and inside(x, yy + t):
			return false
		var h := hash(Vector2i(x / 3, yy / 3))
		if h % 3 == 0 and str(form.edge) in ["crater", "crystal"]:
			return false                   # rocks and crystals stand in clumps
		match str(form.edge):
			"fort":
				put(x, yy, Color(Color("#c79f6c").lerp(land, 0.4) * (0.92 + 0.02 * (h % 5)), 1), 11 if (x + yy) % 6 < 3 else 13, lit[0] if (x + yy) % 12 == 0 else Color.BLACK)
			"crater":
				put(x, yy, Color(land.lerp(Color("#6a4a3c"), 0.5) * (0.75 + 0.05 * (h % 8)), 1), 6 + h % 7)
			"dome":
				var rib := (x + yy) % 11 < 2
				put(x, yy, land.lerp(Color("#e2eaf0"), 0.6) if rib else land.lerp(Color("#8fc6de"), 0.4), 8 if rib else 5, COOL if not rib else Color.BLACK)
			"crystal":
				put(x, yy, Color(land.lerp(Color("#b48cf0"), 0.12 * (h % 6)), 1), 5 + h % 15, Color(Color("#8a5cd8") * 0.7, 1), h % 3 == 0)
			_:
				return false
		return true

	func _road(x: int, yy: int):
		var lamp := x % 6 == 0 and yy % 5 == 0
		put(x, yy, Color("#8d8a86").lerp(land, 0.35), 1, Color("#ffc987") if lamp else Color("#6b4620"), true, 0.75)
		mark(x, yy, Tiles.ROAD)

	func mark(x: int, yy: int, k: int):
		plan.mark(x + M, yy + M, k)

	## A plot of 12 x 9 tiles: one or two houses with a lane round them, or a
	## park. `k` under 1 is the edge of town: fewer, lower, with fields and
	## open country between.
	func _house(x: int, yy: int, lx: int, ly: int, h: int, k: float):
		if float(h % 97) / 97.0 > k * 1.05:
			if k > 0.02 and h % 3 == 0 and lx < 11 and ly < 8:        # a field, in furrows
				put(x, yy, trees.lerp(land, 0.2 * (h % 5)), 1, Color.BLACK, false, 0.32 if ly % 2 else 0.2)
				mark(x, yy, Tiles.FIELD)
			return
		var town := k > 0.6
		if lx >= 11 or ly >= 8:
			put(x, yy, land.lerp(Color("#77777c"), 0.4), 1, Color("#3a2814") if town else Color.BLACK, true, 0.55 if town else 0.25)
			mark(x, yy, Tiles.ROAD)
			return
		if h % 9 == 0:
			_park(x, yy)
			return
		var split := 5 + h % 3 if h % 2 == 0 else 12
		var right := lx >= split
		var hh := (h / 13 if right else h / 5) % 10
		if lx == split or (not town and (lx in [0, 10] or ly in [0, 7])):
			put(x, yy, land.lerp(Color("#77777c"), 0.35), 1, Color.BLACK, false, 0.4 if town else 0.1)
			mark(x, yy, Tiles.ROAD)
			return
		var up := 4 + hh / 2
		if town and yy < 12:
			up += 7 + hh
		elif town and h % 11 == 1:
			up += 9
		if not town:
			up = 2 + hh / 4
		_wall(x, yy, Color(roof.lerp(land, 0.5 if h % 4 == 1 else 0.15) * (0.82 + 0.03 * hh), 1), up, h)
		if up < 9 and hh % 4 != 3 and str(form.look) not in ["sand", "hive"]:      # a pitched roof, its ridge along the street
			mark(x, yy, (Tiles.RED_PITCH if hh % 3 == 0 and str(form.look) != "ice" else Tiles.PITCH) + ly)

	func _park(x: int, yy: int):
		var t := hash(Vector2i(x / 2, yy / 2)) % 10
		put(x, yy, Color(trees * (0.7 + 0.05 * t), 1), 2 + t / 4 if t > 3 else 1, Color.BLACK, false, 0.2)
		if t > 3:
			mark(x, yy, Tiles.TREE)

	## One block of a building: a calm roof, windows down its walls.
	func _wall(x: int, yy: int, c: Color, up: int, h: int, share := 45):
		put(x, yy, c, up, lit[(h / 7) % 3] if hash(Vector2i(x, yy)) % 100 < share else Color.BLACK)

	## A city with streets of its own (city_form.gd OWN): its rings, ledges and
	## stairs a step up each level, its water, its pads and its line.
	func _own_streets():
		var glow := {"market": NEON[str(form.look)][0], "port": Color("#8fd8ff"), "show": NEON[str(form.look)][1], "food": Color("#ffb45a")}
		for yy in Form.H:
			for x in wide:
				var i := yy * wide + x
				if int(own.surf[i]) == Form.SURF_RIVER:
					_river(x, yy)
				if own.open[i] == 0 or ins[i] == 0:
					continue
				var d := "market"
				for a in ar:
					if x >= a.r.position.x:
						d = str(a.d)
				var l := int(own.lv[i])
				var edge: bool = int(own.lv[i - wide]) != l or own.ramp[i] != 0
				var g: Color = glow[d]
				put(x, yy, Color(Color("#5c6070").lerp(g, 0.06 + 0.03 * l).lerp(land, 0.25), 1), 1 + l * 2, Color(g * 0.9, 1) if edge or hash(Vector2i(x / 2, yy / 2)) % 23 == 0 else Color.BLACK, true, 0.8)
				if not edge:
					mark(x, yy, Tiles.APRON)
		var kit = Form.kit(str(form.own))
		for i in kit.PADS.size():
			var c: Vector2 = kit.DOCKS + Vector2(kit.PADS[i][0], kit.PADS[i][1]) + Vector2(M, M)
			plan.pad(c, 7.0 if i < 12 else 11.0, COOL, maxi(2, plan.up_at(int(c.x), int(c.y))), Tiles.SHIPS[i / 3 % 3] if i % 3 == 1 else "")
			if i % 3 == 1:
				plan.box(Rect2i(Vector2i(c) - Vector2i(1, 4), Vector2i(3, 9)), Color("#dfe4ea"), 9)
				plan.box(Rect2i(Vector2i(c) - Vector2i(4, 0), Vector2i(9, 3)), [Color("#c85a3c"), Color("#4a86b8")][i % 2], 8)
		for x in range(17, wide - 17):
			put(x, int(kit.LINE), Color("#c9d4de"), 4, Color("#8fd8ff") if x % 6 == 0 else Color.BLACK, true)

	func _finish():
		if not own.is_empty():
			_own_streets()
			return
		for r: Rect2i in Form._river(form, ar, wide):
			for yy in range(maxi(0, r.position.y), mini(Form.H, r.end.y)):
				for x in range(maxi(0, r.position.x), mini(wide, r.end.x)):
					if ins[yy * wide + x] == 1 and street[yy * wide + x] == 0:
						_river(x, yy)
		for a in ar:
			match str(a.d):
				"port": _port(a.r)
				"market": _quarter(a.r, NEON[str(form.look)][0], 9, 8, 5, 9)
				"show": _quarter(a.r, NEON[str(form.look)][1], 15, 12, 9, 17)
		for a in ar:
			if str(a.d) == "market":
				for yy in range(Form.RIVER.x, Form.RIVER.y):
					for x in range(a.r.position.x, a.r.end.x):
						_river(x, yy)
		for x in wide:                     # the mag-train line along the back
			if ins[11 * wide + x] == 1:
				for k in 2:
					put(x, 10 + k, Color("#c9d4de").lerp(land, 0.3), 3, Color("#8fd8ff") if x % 6 == 0 else Color.BLACK, true)
		if open:                           # roads out into the country
			for yy in [Form.BOUL.x + 1, Form.SOUTH.x + 2]:
				for q in [[-M, ar[0].r.position.x], [ar[2].r.end.x, wide + M]]:
					for x in range(q[0], q[1]):
						for k in 3:
							if yy < 0 or x < 0 or x >= wide or ins[yy * wide + x] == 0:
								_road(x, yy + k)
		if form.has("mark"):
			# the landmark, south of the south street as you find it on foot
			var at := Vector2(ar[1].r.get_center().x + (34.0 if str(form.shape) != "fort" else 0.0), Form.SOUTH.y + 9.0) + Vector2(M, M)
			for k in 5:
				plan.disc(at, 10.0 - k * 2.0, Color(roof.lerp(Color.WHITE, 0.15 * k), 1), 14 + k * 5, lit[k % 3] if k % 2 else Color.BLACK)

	func _river(x: int, yy: int):
		var hot := int(form.liquid) == 5
		put(x, yy, Color(liq * (1.25 if hash(Vector2i(x / 5, yy)) % 5 == 0 else 1.05), 1), 1, Color(liq * 0.8, 1) if hot else Color(liq * 0.35, 1), true)

	## A district of towers in its own neon: plots of pw x ph tiles, streets
	## glowing between them, setbacks and signs on the roofs.
	func _quarter(r: Rect2i, glow: Color, pw: int, ph: int, low: int, more: int):
		for yy in range(14, r.end.y - 2):
			for x in range(r.position.x + 2, r.end.x - 2):
				var lx := x - r.position.x
				var h := hash(Vector2i(lx / pw + pw, yy / ph))
				if float(h % 89) / 89.0 > plot_dense(Vector2i(lx / pw, yy / ph), pw, ph, r.position.x) * 1.6 + 0.12:
					continue
				var ix := lx % pw
				var iy := yy % ph
				if ix >= pw - 2 or iy >= ph - 2:
					put(x, yy, land.lerp(Color("#5c5c66"), 0.6).lerp(glow, 0.12), 1, Color(glow * (0.95 if (lx + yy) % 4 == 0 else 0.4), 1), true, 0.8)
					mark(x, yy, Tiles.ROAD)
					continue
				if h % 14 == 0:
					_park(x, yy)
					continue
				var up := low + h % more
				var c := Color(roof.lerp(glow, 0.04 + 0.015 * (h % 6)) * (0.8 + 0.004 * (h % 90)), 1)
				var edge := mini(mini(ix, pw - 3 - ix), mini(iy, ph - 3 - iy))
				if edge >= 2 and h % 3 != 0:
					up += 4
					c = Color(c.lerp(Color.WHITE, 0.16), 1)
				if edge == 0 and h % 9 == 0:          # a neon rim round the roof
					put(x, yy, roof.lerp(glow, 0.45), up, glow, true)
					continue
				_wall(x, yy, c, up, h, 60)

	## The spaceport: the same fourteen pads as on foot (city_gen.gd), taxi
	## lanes, the terminal, the tower and sheds along the south side.
	func _port(r: Rect2i):
		var o := r.position + Vector2i(M, M)
		for yy in range(14, r.end.y - 2):
			for x in range(r.position.x + 2, r.end.x - 2):
				var lx := x - r.position.x
				var n := hash(Vector2i(lx / 11, yy / 11)) % 8
				# grass and dirt creep in from the sides and between the slabs
				var rim := float(mini(mini(lx, r.end.x - x), mini(yy - 12, r.end.y - yy)))
				var worn := rim * 0.09 + rough.get_noise_2d(x * 2.5, yy * 2.5) * 1.1
				var lane := yy in [46, 47, 91, 92] or lx in [5, 6, 146, 147]
				put(x, yy, Color("#a39a72") if lane else Color(Color("#666b76").lerp(land, 0.4) * (0.97 + 0.012 * n), 1), 1, Color("#4aa8ff") if lane and (lx + yy) % 6 == 0 else Color.BLACK, true, clampf(worn, 0.12, 0.8))
				mark(x, yy, Tiles.ROAD if lane else Tiles.APRON)
		for i in 14:
			var c := Vector2(17.5 + 22.0 * (i % 6), 58.5 + 22.0 * (i / 6)) if i < 12 else Vector2(166.0, 60.0 + 27.0 * (i - 12))
			plan.disc(c + Vector2(o), 9.0 if i < 12 else 13.0, Color("#5a5e69"), 1, Color("#20303c"))
			plan.pad(c + Vector2(o), 7.0 if i < 12 else 11.0, COOL, 2, Tiles.SHIPS[i / 3 % 3] if i % 3 == 1 else "")
			for k in 16:                   # freight down both sides of it
				if hash(Vector2i(i, k)) % 5 < 2:
					plan.mark(int(c.x) + o.x + (-10 if k % 2 else 9), int(c.y) + o.y - 6 + k * 3 / 4, Tiles.LOAD)
			if i % 3 == 1:                 # a ship standing on it
				var q := Vector2i(c) + o
				plan.box(Rect2i(q - Vector2i(1, 4), Vector2i(3, 9)), Color("#dfe4ea"), 5)
				plan.box(Rect2i(q - Vector2i(4, 0), Vector2i(9, 3)), [Color("#c85a3c"), Color("#4a86b8"), Color("#8a94a4")][i % 3 if i < 7 else (i / 3) % 3], 4)
		plan.box(Rect2i(o + Vector2i(14, 20), Vector2i(r.size.x - 48, 15)), Color("#bfc5ce"), 8, WARM, 0.5)
		for k in (r.size.x - 60) / 14:
			plan.box(Rect2i(o + Vector2i(18 + k * 14, 23), Vector2i(10, 9)), Color("#8f99a8") if k % 2 else Color("#a4adba"), 11 + k % 3, WARM, 0.4)
		plan.box(Rect2i(o + Vector2i(r.size.x - 25, 21), Vector2i(8, 8)), Color("#c8ced6"), 25)
		plan.box(Rect2i(o + Vector2i(r.size.x - 27, 19), Vector2i(12, 12)), Color("#8f99a8"), 29, COOL, 0.8)
		for k in 7:
			plan.box(Rect2i(o + Vector2i(12 + k * 19, 101), Vector2i(15, 14)), Color("#7f8894") if k % 3 else Color("#a86a48"), 6 + k % 2 * 2, WARM, 0.3)
