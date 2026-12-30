extends RefCounted
## A capital is one city with a shape of its own. city_gen.gd builds its
## three districts (spaceport, market canyon, showroom) each on its own
## ground; this lays them side by side along the mag-train line, joins them
## with streets, packs housing between and round them, and cuts the whole to
## an outline that fits the world it stands on (FORMS): a river town, a
## furnace city in a crater, heated domes on the ice, a six-sided city among
## crystals, a desert fort, an island harbour, towns on stilts over a marsh.
## The way down (descent.gd), the map (area_map.gd) and the streets all read
## the same plan, so the shape is the same from the air and on foot.
##
## The plan, west to east: margin, district, gap, district, gap, district,
## margin (MARGIN and the gaps are whole terrain chunks, so each district's
## ground look keeps to its own chunks). Streets (tiles you can walk outside
## the districts):
##   * the boulevard, along the mag-train (rows BOUL), on the top level;
##   * the south street (SOUTH), on the lowest, right across the city;
##   * an alley of stairs down every gap, a ring road down each end;
##   * a lane from the showroom and a bridge from the market to the south street.
## Everything else inside the outline is housing you see but can't enter.
##
## Static. Gen.generate() calls generate() for a city site without a
## `district`; with one it builds that district alone (tests, tools).

const Gen := preload("res://src/planets/surface_gen.gd")
const Houses := preload("res://src/art/houses.gd")
const Boxes := preload("res://src/planets/boxes.gd")
const T := 24.0
const H := 176
const MARGIN := 48
const BOUL := Vector2i(12, 17)      # rows of the boulevard: from, to
const SOUTH := Vector2i(129, 135)
const STREET := 4                   # width of an alley, ring road or lane
const RIVER := Vector2i(101, 111)   # the market's river, rows
const HOUSE := 5                    # a housing block's width
const TALL := [74, 95, 116, 137, 158, 176]     # the blocks' heights, voxels (city_blocks.py BLOCKS)
const BIG := 1.7                    # landmarks and the edge's towers are drawn this much larger
const SURF_RIVER := 7
const SURF_WILD := 10               # open country outside the outline

## order: districts west to east; gap: tiles between them; shape: outline();
## look: housing (vx_cb_block_*); edge: what runs round it (vx_cb_rim_*,
## vx_cb_post_* every `every` tiles); liquid: what runs in the river
## (liquid.gd kinds); sea: liquid all round it; moat: a band of it (tiles);
## mark: the landmark [model, solid] and where (tiles from the middle of the
## south street); land: the country round it (biomes.gd), else the site's own.
const FORMS := {
	"river": {"name": "River city", "order": ["show", "port", "market"], "gap": 16, "shape": "strip", "look": "neon", "edge": "bank", "every": 10, "liquid": 1,
		"line": "a strip along the bend of a river"},
	"crater": {"name": "Furnace city", "order": ["market", "port", "show"], "gap": 16, "shape": "round", "look": "rust", "edge": "crater", "every": 11, "liquid": 5, "moat": 9,
		"mark": ["vx_cb_furnace", Vector2(160, 120)], "land": "ashland", "style": "ash", "line": "a round city inside a crater, lava at its foot"},
	"dome": {"name": "Dome city", "order": ["port", "show", "market"], "gap": 32, "shape": "domes", "look": "ice", "edge": "dome", "every": 6, "liquid": 0,
		"land": "snowfield", "style": "snow", "line": "three heated domes on the ice, joined by the train"},
	"spire": {"name": "Spire city", "order": ["market", "show", "port"], "gap": 16, "shape": "hex", "look": "glass", "edge": "crystal", "every": 9, "liquid": 7,
		"mark": ["vx_cb_spire", Vector2(60, 50)], "land": "crystal", "line": "a six-sided city among giant crystals"},
	"fort": {"name": "Walled city", "order": ["show", "port", "market"], "gap": 16, "shape": "fort", "look": "sand", "edge": "fort", "every": 13, "liquid": 0,
		"mark": ["vx_cb_catcher", Vector2(74, 64)], "line": "eight walls against the sand, a canal through the market"},
	"island": {"name": "Harbour city", "order": ["show", "port", "market"], "gap": 16, "shape": "island", "look": "neon", "edge": "quay", "every": 12, "liquid": 0, "sea": true,
		"mark": ["vx_cb_light", Vector2(50, 46)], "line": "an island with its piers out in the sea"},
	"isles": {"name": "Stilt city", "order": ["port", "show", "market"], "gap": 32, "shape": "domes", "look": "hive", "edge": "bank", "every": 9, "liquid": 2, "sea": true,
		"mark": ["vx_cb_still", Vector2(100, 70)], "line": "three islands in the mire, joined by the train"},
	"moon": {"name": "Pressure city", "order": ["market", "port", "show"], "gap": 32, "shape": "domes", "look": "neon", "edge": "dome", "every": 6, "liquid": 4,
		"line": "three domes on bare rock, joined by the train"},
}
const BY_TYPE := {"temperate": "river", "ocean": "island", "desert": "fort", "volcanic": "crater", "metallic": "fort", "toxic": "isles", "frozen": "dome",
	"crystalline": "spire", "anomalous": "spire", "magnetic": "moon", "rogue": "moon"}
## Cities whose shape doesn't follow from their planet's type.
const BY_CITY := {"city_forgeheart": "crater", "city_boreal": "dome", "city_lumen": "spire", "city_mercato": "island",       # Port Mercato
	"city_resinhold": "isles", "city_steadfast": "crater"}          # a Vharr city in its own mire; a mine town

## Capitals whose streets are drawn for them alone: a form (its look and
## country as above) and `own`, the file that lays the city out.
const OWN := {"city_gibbet": {"name": "Pressure city", "gap": 32, "shape": "own", "look": "neon", "edge": "dome", "every": 6, "liquid": 4,
	"own": "res://src/planets/city_lowtown.gd", "line": "a round pit, a ring of pads and a breakers' yard on one train line"}}

## The capitals whose streets are a row of city_plans.gd: the look, country and
## landmark of their shape, laid out by city_plan.gd ("file#city").
const PLAN := "res://src/planets/city_plan.gd"
static var _kits := {}

## A city's form: its own, or its shape's.
static func of(site: Dictionary) -> Dictionary:
	var key := str(site.get("key", ""))
	if OWN.has(key):
		return OWN[key]
	var f: Dictionary = FORMS[form_of(site)]
	if load("res://src/planets/city_plans.gd").PLANS.has(key):
		f = f.duplicate()
		f.shape = "own"
		f.own = PLAN + "#" + key
	return f

## Who lays out a city with streets of its own, from its form's `own`: AREAS, W,
## LINE, DOCKS, PADS, outline(), ground(), wealth() and generate().
static func kit(own: String):
	if not "#" in own:
		return load(own)
	if not _kits.has(own):
		_kits[own] = load(own.get_slice("#", 0)).new(own.get_slice("#", 1))
	return _kits[own]

static func form_of(site: Dictionary) -> String:
	return BY_CITY.get(str(site.get("key", "")), BY_TYPE.get(str(site.get("ptype", "")), "river"))

static func title(site: Dictionary) -> String:
	return str(of(site).name)

static func city():
	return load("res://src/planets/city_gen.gd")

static func _size(d: String) -> Vector2i:
	return city().dims({"district": d})

## Where each district stands: [{d, r}] west to east, rects in tiles.
static func areas(form: Dictionary) -> Array:
	if form.has("own"):
		return kit(str(form.own)).AREAS.duplicate(true)
	var out: Array = []
	var x := MARGIN
	for d in form.order:
		var s := _size(d)
		out.append({"d": d, "r": Rect2i(x, 0, s.x, s.y)})
		x += s.x + int(form.gap)
	return out

static func width(form: Dictionary) -> int:
	if form.has("own"):
		return kit(str(form.own)).W
	var w := MARGIN * 2 + int(form.gap) * 2
	for d in form.order:
		w += _size(d).x
	return w

## The district a point (world units) of a whole city's map is in: inside
## one, or the nearest along the line.
static func area_at(m: Dictionary, p: Vector2) -> Dictionary:
	var best: Dictionary = {}
	var bd := INF
	for a in m.get("areas", []):
		var x: float = p.x / T
		var d := maxf(maxf(float(a.r.position.x) - x, x - float(a.r.end.x)), 0.0)
		if d < bd:
			bd = d
			best = a
	return best

# ------------------------------------------------------------- the outline

## The city's outline as polygons (tiles): one, or one for each island.
static func outline(form: Dictionary) -> Array:
	if str(form.shape) == "own":
		return form.outline if form.has("outline") else kit(str(form.own)).outline()
	var ar := areas(form)
	var x0 := float(ar[0].r.position.x)
	var x1 := float(ar[2].r.end.x)
	var cx := (x0 + x1) * 0.5
	match str(form.shape):
		"strip":
			return [PackedVector2Array([Vector2(x0 - 16, -9), Vector2(x1 + 30, -9), Vector2(x1 + 36, 30), Vector2(x1 + 30, 74), Vector2(x1 + 15, 112), Vector2(x1 + 13, 126), Vector2(x1 - 20, 144),
				Vector2(x1 - 90, 150), Vector2(cx + 40, 158), Vector2(cx - 40, 167), Vector2(x0 + 100, 166), Vector2(x0 + 30, 156), Vector2(x0 - 12, 142), Vector2(x0 - 30, 112), Vector2(x0 - 38, 70), Vector2(x0 - 30, 26)])]
		"round":
			var pts := PackedVector2Array()
			for i in range(64):
				var a := TAU * i / 64.0
				var c := Vector2(cos(a), sin(a))
				pts.append(Vector2(cx + signf(c.x) * pow(absf(c.x), 0.62) * ((x1 - x0) * 0.5 + 30.0), 34.0 + signf(c.y) * pow(absf(c.y), 0.62) * 124.0))
			return [pts]
		"hex":
			return [PackedVector2Array([Vector2(x0 - 42, 72), Vector2(x0 - 4, -9), Vector2(x1 + 4, -9), Vector2(x1 + 42, 72), Vector2(x1 - 34, 163), Vector2(x0 + 34, 163)])]
		"fort":
			var pts2 := PackedVector2Array([Vector2(x0 - 16, -9), Vector2(x1 + 16, -9)])
			# a star fort: a bastion at each corner and in the middle of the long wall
			for b in [[x1 + 32.0, 30.0, 0], [x1 + 32.0, 112.0, 0], [x1 - 14.0, 156.0, 1], [cx, 156.0, 1], [x0 + 14.0, 156.0, 1], [x0 - 32.0, 112.0, 2], [x0 - 32.0, 30.0, 2]]:
				var p := Vector2(b[0], b[1])
				match int(b[2]):
					0:
						pts2.append_array([p + Vector2(-6, -9), p + Vector2(8, -6), p + Vector2(8, 6), p + Vector2(-6, 9)])
					1:
						pts2.append_array([p + Vector2(13, -4), p + Vector2(8, 11), p + Vector2(-8, 11), p + Vector2(-13, -4)])
					2:
						pts2.append_array([p + Vector2(6, 9), p + Vector2(-8, 6), p + Vector2(-8, -6), p + Vector2(6, -9)])
			return [pts2]
		"domes":
			var out: Array = []
			for a in ar:
				var r := Rect2(a.r)
				out.append(_round_rect(Rect2(r.position.x - 11.0, -30.0, r.size.x + 22.0, 180.0), 34.0))
			return out
	# island: a rounded block with piers standing out of its south side
	var p2 := PackedVector2Array([Vector2(x0 - 12, -9), Vector2(x1 + 12, -9), Vector2(x1 + 28, 20), Vector2(x1 + 30, 100), Vector2(x1 + 14, 138), Vector2(x1 - 12, 150)])
	for px in piers(ar):
		p2.append_array([Vector2(px + 7, 150), Vector2(px + 7, 168), Vector2(px - 7, 168), Vector2(px - 7, 150)])
	p2.append_array([Vector2(x0 + 14, 150), Vector2(x0 - 12, 138), Vector2(x0 - 29, 100), Vector2(x0 - 27, 20)])
	return [p2]

## The island's piers: the middle of each, east to west (tiles).
static func piers(ar: Array) -> Array:
	var x0 := float(ar[0].r.position.x)
	var x1 := float(ar[2].r.end.x)
	return [x1 - 60.0, (x0 + x1) * 0.5 + 60.0, (x0 + x1) * 0.5 - 40.0, x0 + 70.0]

static func _round_rect(r: Rect2, k: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for c in [[Vector2(r.end.x - k, r.position.y + k), -PI * 0.5], [Vector2(r.end.x - k, r.end.y - k), 0.0], [Vector2(r.position.x + k, r.end.y - k), PI * 0.5], [Vector2(r.position.x + k, r.position.y + k), PI]]:
		for i in range(9):
			out.append(c[0] + Vector2.from_angle(float(c[1]) + PI * 0.5 * i / 8.0) * k)
	return out

## 1 for every tile inside the outline, by scan line.
static func mask(form: Dictionary, w: int) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(w * H)
	for poly: PackedVector2Array in outline(form):
		var n := poly.size()
		var y0 := INF
		var y1 := -INF
		for p in poly:
			y0 = minf(y0, p.y)
			y1 = maxf(y1, p.y)
		for y in range(maxi(0, floori(y0) - 1), mini(H, ceili(y1) + 1)):
			var yy := float(y) + 0.5
			var xs: Array = []
			for i in range(n):
				var a := poly[i]
				var b := poly[(i + 1) % n]
				if (a.y > yy) != (b.y > yy):
					xs.append(a.x + (b.x - a.x) * (yy - a.y) / (b.y - a.y))
			xs.sort()
			for k in range(0, xs.size() - 1, 2):
				for x in range(maxi(0, ceili(float(xs[k]) - 0.5)), mini(w, ceili(float(xs[k + 1]) - 0.5))):
					out[y * w + x] = 1
	return out

# ---------------------------------------------------------------- building it

static func generate(site: Dictionary) -> Dictionary:
	var fk := form_of(site)
	var form: Dictionary = of(site)
	if form.has("own"):
		Boxes.start()
		var own: Dictionary = kit(str(form.own)).generate(site, form, fk)
		Boxes.stop()
		return own
	var ar := areas(form)
	var parts: Array = []
	for a in ar:
		var s := site.duplicate()
		s.district = str(a.d)
		s.joined = true
		parts.append(Gen.generate(s))
	var W := width(form)
	Gen.W = W
	Gen.H = H
	var pi: int = (form.order as Array).find("port")
	var m: Dictionary = (parts[pi] as Dictionary).duplicate()
	m.w = W
	m.h = H
	m.form = fk
	m.own = int(site.get("seed", 1))         # tells its houses from another city's
	m.whole = true
	m.district = ""
	m.areas = ar
	m.calm = true                    # kept clearer (city_wear.gd)
	m.stops = {}
	m.liquid = int(form.liquid)
	if form.has("style"):
		m.style = str(form.style)
	if form.has("land"):
		m.land = Gen.biomes().LANDS[str(form.land)]
	for k in ["props", "solids", "covers", "kiosks", "lamps", "npcs", "npc_zones", "shop_lamps", "shop_stands", "keepers", "displays", "stamps", "stairs", "daises", "globes", "fans", "beds", "pads"]:
		m[k] = []
	for i in range(3):
		_place(m, parts[i], ar[i].r.position, str(ar[i].d), i == pi)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(site.get("seed", 1)) ^ 0x51f0
	var ins := mask(form, W)
	var street := _streets(form, ar, ins, W)
	_ground(m, form, parts, ar, ins, street, W)
	_steps(m, form, ar, street, W)
	_reach(m, street, W)
	_rail(m, ar, ins, W, rng)
	_edge(m, form, ins, street, W, rng)
	_mark(m, form, ar, ins, street, W)
	_housing(m, form, ar, ins, street, W, rng)
	_dress(m, form, ar, street, W, rng)
	_country(m, form, ins, W, rng)
	load("res://src/planets/city_adverts.gd").city(m, form, ar, street, W, site)
	load("res://src/planets/city_wonders.gd").city(m, ar, W, site)
	m.paving = load("res://src/planets/city_paving.gd").of(site)
	load("res://src/planets/city_wear.gd").city(m, form, street, W, site)
	return m

## A district's map moved to its place in the city.
static func _place(m: Dictionary, part: Dictionary, at: Vector2i, d: String, port: bool):
	var off := Vector2(at) * T
	for k in part:
		if k in ["lv", "ramp", "surf", "block", "land", "w", "h", "district", "style", "joined"]:
			continue
		var v = part[k]
		if k == "props":
			for pr: Array in v:
				var q := pr.duplicate()
				q[1] = (q[1] as Vector2) + off
				m.props.append(q)
		elif m.has(k) and v is Array and k != "areas" and k != "walls" and k != "lanes" and k != "gates":
			(m[k] as Array).append_array(_shift(v, off, at))
		elif k == "lanes" or k == "gates" or k == "walls":
			continue
		elif k == "train_p":
			m.stops[d] = (v as Vector2) + off
			if port:
				m[k] = m.stops[d]
		elif not m.has(k) or port:
			m[k] = _shift(v, off, at)

static func _shift(v, off: Vector2, at: Vector2i):
	if v is Vector2:
		return v + off
	if v is Vector2i:
		return v + at
	if v is Rect2:
		return Rect2(v.position + off, v.size)
	if v is Rect2i:
		return Rect2i(v.position + at, v.size)
	if v is Array:
		var a: Array = []
		for e in v:
			a.append(_shift(e, off, at))
		return a
	if v is Dictionary:
		var d := {}
		for k in v:
			d[k] = _shift(v[k], off, at)
		return d
	return v

## Tiles outside the districts you can walk, 1 each.
static func _streets(form: Dictionary, ar: Array, ins: PackedByteArray, W: int) -> PackedByteArray:
	var st := PackedByteArray()
	st.resize(W * H)
	var x0: int = ar[0].r.position.x
	var x1: int = ar[2].r.end.x
	var domes := str(form.shape) == "domes"
	var cut: Array = [Rect2i(x0 - 14, BOUL.x, x1 - x0 + 28, BOUL.y - BOUL.x), Rect2i(x0 - 10, SOUTH.x, x1 - x0 + 20, SOUTH.y - SOUTH.x)]
	for i in range(2):                       # the alleys
		if not domes:
			cut.append(Rect2i(alley_x(form, ar, i), BOUL.x, STREET, SOUTH.y - BOUL.x))
	for x in [x0 - 9, x1 + 5]:               # the ring roads
		cut.append(Rect2i(x, BOUL.x, STREET, SOUTH.y - BOUL.x))
	for a in ar:
		var r: Rect2i = a.r
		match str(a.d):
			"market":                        # the bridge from the jetty
				cut.append(Rect2i(r.position.x + 62, 104, STREET, SOUTH.x - 104))
			"show":                          # two lanes down to the south street, one across
				for x in [30, 94]:
					cut.append(Rect2i(r.position.x + x, 92, STREET, SOUTH.x - 92))
				cut.append(Rect2i(r.position.x + 6, 110, 116, STREET))
			"port":                          # the taxiway's service gates, both sides
				cut.append(Rect2i(r.position.x + 20, 122, STREET, SOUTH.x - 122))
				cut.append(Rect2i(r.position.x + 160, 122, STREET, SOUTH.x - 122))
				if not domes:
					cut.append(Rect2i(r.position.x - 9, 47, 12, 3))
					cut.append(Rect2i(r.end.x - 3, 47, 12, 3))
	if str(form.shape) == "island":          # out along the piers
		for px in piers(ar):
			cut.append(Rect2i(int(px) - 3, SOUTH.x, 6, 37))
	for c: Rect2i in cut:
		for y in range(c.position.y, c.end.y):
			for x in range(maxi(3, c.position.x), mini(W - 3, c.end.x)):
				# the train's own tunnels join domes and islands
				var tube := domes and x > x0 and x < x1 and (y < BOUL.y or y >= SOUTH.x)
				if tube or (ins[y * W + x] == 1 and ins[y * W + maxi(0, x - 2)] == 1 and ins[y * W + mini(W - 1, x + 2)] == 1 and ins[mini(H - 1, y + 2) * W + x] == 1):
					st[y * W + x] = 1
	return st

## West column of the alley in gap i: beside the river where it turns south
## down the market's gap, else in the middle.
static func alley_x(form: Dictionary, ar: Array, i: int) -> int:
	var gx: int = ar[i].r.end.x
	if str(ar[i].d) == "market":
		return gx + 10
	if str(ar[i + 1].d) == "market":
		return gx + 2
	return gx + 6

## Where the river runs outside the market: out to the map's edge on its
## open side, and south through the gap on the other.
static func _river(form: Dictionary, ar: Array, W: int) -> Array:
	var i: int = (form.order as Array).find("market")
	var r: Rect2i = ar[i].r
	var ry := RIVER.y - RIVER.x
	if i == 0:
		return [Rect2i(0, RIVER.x, r.position.x, ry), Rect2i(r.end.x, RIVER.x, 8, ry), Rect2i(r.end.x, RIVER.y, 8, H - RIVER.y)]
	return [Rect2i(r.end.x, RIVER.x, W - r.end.x, ry), Rect2i(r.position.x - 8, RIVER.x, 8, ry), Rect2i(r.position.x - 8, RIVER.y, 8, H - RIVER.y)]

## Terrace level outside the districts, by row: the spaceport's steps.
static func _row_level(y: int) -> int:
	return city().level_of("port", y)

static func _ground(m: Dictionary, form: Dictionary, parts: Array, ar: Array, ins: PackedByteArray, street: PackedByteArray, W: int):
	var lv := PackedByteArray()
	var ramp := PackedByteArray()
	var surf := PackedByteArray()
	var block := PackedByteArray()
	var sea := bool(form.get("sea", false))
	var moat := int(form.get("moat", 0))
	var nz := FastNoiseLite.new()
	nz.seed = int(m.get("seed", 5)) + 11
	nz.frequency = 0.035
	for y in range(H):
		var rl := PackedByteArray()
		var rr := PackedByteArray()
		var rs := PackedByteArray()
		var rb := PackedByteArray()
		rl.resize(W)
		rr.resize(W)
		rs.resize(W)
		rb.resize(W)
		rb.fill(1)
		var base := _row_level(y)
		for x in range(W):
			var i := y * W + x
			if ins[i] == 1:
				rl[x] = base
				if street[i] == 1:
					rs[x] = Gen.SURF_PLAZA if y < BOUL.y else Gen.SURF_PATH
					rb[x] = 0
			elif sea:
				rs[x] = SURF_RIVER
				if street[i] == 1:
					rl[x] = base
					rs[x] = Gen.SURF_PATH
					rb[x] = 0
			else:
				# open country falls away to the south in easy steps
				rl[x] = clampi(5 - int((float(y) + nz.get_noise_2d(float(x), float(y)) * 16.0 - 4.0) / 26.0), 0, 5) if y > 8 else 5
				rs[x] = SURF_WILD
				if street[i] == 1:
					rl[x] = base
					rs[x] = Gen.SURF_PATH
					rb[x] = 0
		for i in range(3):
			var r: Rect2i = ar[i].r
			if y >= r.size.y:
				# under a district the ground is as low as its last step
				for x in range(r.position.x, r.end.x):
					if ins[y * W + x] == 1:
						rl[x] = mini(rl[x], int((parts[i].lv as PackedByteArray)[(r.size.y - 1) * r.size.x + x - r.position.x]))
				continue
			var a := y * r.size.x
			var b := a + r.size.x
			var pb: PackedByteArray = (parts[i].block as PackedByteArray).slice(a, b)
			if y >= Gen.RIDGE + 2:
				for e in [0, 1, 2, r.size.x - 3, r.size.x - 2, r.size.x - 1]:
					pb[e] = 0                # joined sides: the housing next door is the edge
			if y >= r.size.y - 3:
				pb.fill(0)
			rl = rl.slice(0, r.position.x) + (parts[i].lv as PackedByteArray).slice(a, b) + rl.slice(r.end.x)
			rr = rr.slice(0, r.position.x) + (parts[i].ramp as PackedByteArray).slice(a, b) + rr.slice(r.end.x)
			rs = rs.slice(0, r.position.x) + (parts[i].surf as PackedByteArray).slice(a, b) + rs.slice(r.end.x)
			rb = rb.slice(0, r.position.x) + pb + rb.slice(r.end.x)
		lv.append_array(rl)
		ramp.append_array(rr)
		surf.append_array(rs)
		block.append_array(rb)
	if not sea or str(form.shape) != "domes":
		for r: Rect2i in _river(form, ar, W):
			for y in range(r.position.y, r.end.y):
				for x in range(maxi(0, r.position.x), mini(W, r.end.x)):
					var i := y * W + x
					if street[i] == 0:
						lv[i] = 0
						surf[i] = SURF_RIVER
						block[i] = 1
	if moat > 0:
		_moat(lv, surf, ins, moat, W)
	# the bridge from the market's jetty over its river
	for a in ar:
		if str(a.d) == "market":
			for y in range(105, RIVER.y):
				for x in range(a.r.position.x + 62, a.r.position.x + 62 + STREET):
					surf[y * W + x] = Gen.SURF_PATH
					block[y * W + x] = 0
	for y in range(H):
		for x in range(W):
			if x < Gen.EDGE or x >= W - Gen.EDGE or y >= H - Gen.EDGE:
				block[y * W + x] = 1
	m.lv = lv
	m.ramp = ramp
	m.surf = surf
	m.block = block

## A band of liquid lying in the ground right round the outline.
static func _moat(lv: PackedByteArray, surf: PackedByteArray, ins: PackedByteArray, wide: int, W: int):
	var front := PackedInt32Array()
	var seen := ins.duplicate()
	for y in range(1, H - 1):
		for x in range(1, W - 1):
			var i := y * W + x
			if ins[i] == 1 and (ins[i - 1] == 0 or ins[i + 1] == 0 or ins[i - W] == 0 or ins[i + W] == 0):
				front.append(i)
	for k in range(wide):
		var next := PackedInt32Array()
		for i in front:
			for d in [-1, 1, -W, W]:
				var j: int = i + d
				if j < 0 or j >= W * H or seen[j] == 1 or absi(j % W - i % W) > 1:
					continue
				seen[j] = 1
				next.append(j)
				if j / W < 9:
					continue
				lv[j] = 0
				if k > 0:
					surf[j] = SURF_RIVER
		front = next

## Stairs wherever a street comes to a terrace wall.
static func _steps(m: Dictionary, form: Dictionary, ar: Array, street: PackedByteArray, W: int):
	var lv: PackedByteArray = m.lv
	var ramp: PackedByteArray = m.ramp
	for wall in city().LEVELS.port:
		var yw := int(wall[0])
		if yw < BOUL.y:
			continue
		var x := 1
		while x < W - 1:
			if street[yw * W + x] == 0 or street[(yw - 1) * W + x] == 0 or _in_area(ar, x, yw):
				x += 1
				continue
			var x1 := x
			while x1 < W - 1 and street[yw * W + x1] == 1 and street[(yw - 1) * W + x1] == 1:
				x1 += 1
			var hi := int(lv[(yw - 1) * W + x])
			var drop := hi - int(lv[yw * W + x])
			for k in range(drop):
				for q in range(x, x1):
					var i := (yw + k) * W + q
					lv[i] = hi - 1 - k
					ramp[i] = 1
			if drop > 0:
				m.stairs.append(Rect2i(x, yw, x1 - x, drop))
			x = x1
	m.lv = lv
	m.ramp = ramp

static func _in_area(ar: Array, x: int, y: int) -> bool:
	for a in ar:
		var r: Rect2i = a.r
		if y < r.end.y and x >= r.position.x and x < r.end.x:
			return true
	return false

## Street ends nobody can walk to are shut.
static func _reach(m: Dictionary, street: PackedByteArray, W: int):
	var seen: PackedByteArray = Gen.reach(m, Gen.tile_of(m.spawn))
	for i in range(W * H):
		if street[i] == 1 and seen[i] == 0:
			m.block[i] = 1
			street[i] = 0
	m.reached = seen

# ------------------------------------------------------------ what stands there

static func _prop(m: Dictionary, model: String, p: Vector2, solid := Vector2.ZERO, sc := 1.0):
	Gen._prop(m, model, p, 0.0, sc, solid)

## The mag-train line from one side of the city to the other, a buffer at each
## end just inside the outline, and skyline towers behind the gaps.
static func _rail(m: Dictionary, ar: Array, ins: PackedByteArray, W: int, rng: RandomNumberGenerator):
	var x0: int = ar[0].r.position.x
	var x1: int = ar[2].r.end.x
	for e in [[x0 - 6, PI], [x1 + 6, 0.0]]:
		Gen._prop(m, "vx_city_railend", Vector2(float(e[0]) * T, 10.4 * T), float(e[1]))
		m.lamps.append(Vector2(float(e[0]) * T, 12.4 * T))
	var x := x0 - 2
	while x < x1 + 4:
		if not _in_area(ar, x, 5):
			_prop(m, "vx_city_rail", Vector2(float(x) * T, 10.4 * T))
		x += 4
	m.solids.append(Rect2(0, 9.0 * T, float(W) * T, 2.7 * T))
	x = 3
	while x < W - 3:
		if not _in_area(ar, x - 2, 5) and not _in_area(ar, x + 2, 5) and ins[10 * W + x - 2] == 1 and ins[10 * W + x + 2] == 1:
			_prop(m, city().next_tower(m, rng), Vector2(float(x) * T, rng.randf_range(5.6, 7.4) * T), Vector2(128, 40), rng.randf_range(1.7, 2.2))
			x += 7
		else:
			x += 1

## The wall, quay or hedge round the city.
static func _edge(m: Dictionary, form: Dictionary, ins: PackedByteArray, street: PackedByteArray, W: int, rng: RandomNumberGenerator):
	var rim := "vx_cb_rim_" + str(form.edge)
	var post := "vx_cb_post_" + str(form.edge)
	var last := Vector2(-999, -999)
	m.rim = []
	for y in range(12, H - 1):
		for x in range(1, W - 1):
			var i := y * W + x
			if ins[i] == 0 or street[i] == 1 or int(m.surf[i]) == SURF_RIVER:
				continue
			if ins[i - 1] == 1 and ins[i + 1] == 1 and ins[i + W] == 1 and ins[i - W] == 1:
				continue
			if _in_area(m.areas, x, y):
				continue
			var p := (Vector2(x, y) + Vector2(0.5, 0.5)) * T
			_prop(m, rim + ("_v2" if rng.randf() < 0.3 else ""), p)
			m.rim.append(Vector2i(x, y))
	# posts evenly along it
	var step := float(form.every)
	for t: Vector2i in m.rim:
		var clear := true
		for q in m.get("posts", []):
			if Vector2(t).distance_to(q) < step:
				clear = false
				break
		if clear:
			m["posts"] = m.get("posts", []) + [Vector2(t)]
			var p := (Vector2(t) + Vector2(0.5, 0.5)) * T
			_prop(m, post, p + Vector2(0, 1.0), Vector2(36, 28), 1.25 if str(form.edge) == "dome" else 1.6)
			m.lamps.append(p + Vector2(0, 8))

## Rects of tiles already built on, so nothing overlaps.
static func _mark(m: Dictionary, form: Dictionary, ar: Array, ins: PackedByteArray, street: PackedByteArray, W: int):
	m.built = []
	if not form.has("mark"):
		return
	var model: String = form.mark[0]
	var solid: Vector2 = (form.mark[1] as Vector2) * BIG
	# south of the south street, off the middle: seen from far along it
	var c := Vector2(float(ar[1].r.get_center().x) + (34.0 if str(form.shape) != "fort" else 0.0), float(SOUTH.y) + 4.0 + solid.y / T * 0.5)
	var s := Vector2i((solid / T).ceil()) + Vector2i(2, 2)
	var r := Rect2i(Vector2i(c) - s / 2, s + Vector2i(0, 3))        # a garden at its foot
	_prop(m, model, c * T, solid, BIG)
	for x in range(r.position.x + 1, r.end.x - 1, 2):
		var p := Vector2(float(x) + 0.9, float(r.end.y) - 1.2) * T
		_prop(m, ["vx_cd_tree", "vx_cd_planter", "vx_cd_tree_v2"][(x / 2) % 3], p, Vector2(26, 20))
	m.built.append(r)
	m.landmark = c * T
	for dx in [-0.6, 0.0, 0.6]:
		m.lamps.append(c * T + Vector2(dx * solid.x, solid.y * 0.6))

## Housing packed over every free tile inside the outline: tall blocks, a
## low row wherever a street or a district lies just behind (north of) it.
static func _housing(m: Dictionary, form: Dictionary, ar: Array, ins: PackedByteArray, street: PackedByteArray, W: int, rng: RandomNumberGenerator, from := BOUL.y, near: Array = []):
	var used := PackedByteArray()
	used.resize(W * H)
	for r: Rect2i in m.built:
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				used[y * W + x] = 1
	for t: Vector2i in m.rim:
		used[t.y * W + t.x] = 1
	for y in range(H):                       # what can't be built on
		for x in range(W):
			var i := y * W + x
			if ins[i] == 0 or street[i] == 1 or int(m.surf[i]) == SURF_RIVER or _in_area(ar, x, y):
				used[i] = 1
	var look := str(form.look)
	var deal = Houses.deal(look, int(m.own)) if Houses.has(look) else null
	var lv: PackedByteArray = m.lv
	m.houses = []
	var keep: Array = ar + (m.built as Array).map(func(b): return {"d": "mark", "r": b})     # in sight: districts, the landmark
	var behind := _behind(keep, street, W)
	var plots: Array = []                # for the dealt houses: [tile, clear rows, low, seen from a street, middle]
	for y in range(from, H - 5):
		var x := 2
		while x < W - 7:
			if used[y * W + x] == 1 or not _open(lv, used, W, x, y, 3):
				x += 1
				continue
			# as tall as it can be without hiding the street or district behind it
			var clear := 12
			for xx in range(x, x + HOUSE):
				clear = mini(clear, y - behind[y * W + xx] - 1)
			var most := -1
			while most < TALL.size() - 1 and TALL[most + 1] * 0.056 <= float(clear):
				most += 1
			var d := 4 if most >= 0 and _open(lv, used, W, x, y, 4) else 3
			for yy in range(y, y + d):
				for xx in range(x, x + HOUSE):
					used[yy * W + xx] = 1
			var c := Vector2(float(x) + HOUSE * 0.5, float(y) + float(d) * 0.5) * T
			var v := rng.randi()
			if d == 3 and v % 9 == 5:            # a pocket garden between the houses
				_garden(m, c, rng)
				x += HOUSE
				continue
			if deal != null:
				plots.append([Vector2(x, y), float(clear), d == 3, _on(lv, street, W, x, y, y + d, y + d + 1), c])
			elif d == 4:
				var k := most - (v / 7) % 3 if most > 1 else (v / 7) % (most + 1)
				_prop(m, "vx_cb_block_" + look + ("_v%d" % (k + 1) if k > 0 else ""), c, Vector2(118, 92))
			else:
				_prop(m, "vx_cb_low_" + look + ["", "_v2"][v % 2], c, Vector2(118, 66))
			m.houses.append(Rect2i(x, y, HOUSE, d))
			if v % 2 == 0:
				m.lamps.append(c + Vector2(0, float(d) * 0.5 * T + 8.0))
			x += HOUSE
	if deal == null:
		return
	deal.gardens = true
	_quarters(m, deal, look, plots, ar if near.is_empty() else near)
	var plain: Array = Houses.models(look) + Houses.models(look, true)
	m.shows = {}                         # where feature buildings stand: nothing hangs in front of them
	for p in plots:
		var h: Array = deal.next(p[0], p[1], p[2], p[3])
		if h.is_empty():
			_garden(m, p[4], rng)
			m.houses.erase(Rect2i(Vector2i(p[0]), Vector2i(HOUSE, 3)))
			continue
		if h[0] not in plain:
			m.shows[Vector2i(p[0])] = true
		Gen._prop(m, h[0], p[4], 0.0, 1.0, Vector2(118, 66 if p[2] else 92), h[1])
	_quarter_lights(m, street, W)

## A pocket garden on a house's plot, about c.
static func _garden(m: Dictionary, c: Vector2, rng: RandomNumberGenerator):
	for q in [Vector2(-38, -10), Vector2(34, 4), Vector2(-4, 18)]:
		_prop(m, "vx_cd_tree" if q.x > 0.0 else "vx_cd_tree_v2", c + q, Vector2(24, 20), rng.randf_range(0.95, 1.25))
	_prop(m, "vx_cd_planter", c + Vector2(-2, -24), Vector2(72, 20))
	m.lamps.append(c)

## Where a city's quarters (houses.gd QUARTERS) lie: one high street for each
## of its areas, on the stretch near it with the most houses facing the street.
static func _quarters(m: Dictionary, deal, look: String, plots: Array, areas: Array):
	var fronts: Array = plots.filter(func(p): return p[3])
	var spots: Array = []                # [middle, how many fronts it has]
	var from := 0
	for p in fronts:
		var n := 0.0
		while fronts[from][0].y < p[0].y - Houses.WIDE.y:      # they come row by row
			from += 1
		for i in range(from, fronts.size()):
			var q: Array = fronts[i]
			if q[0].y > p[0].y + Houses.WIDE.y:
				break
			if ((q[0] - p[0]) / Houses.WIDE).length_squared() < 1.0:
				n += 1.0 if q[2] else 1.5        # room for a tall one
		spots.append([p[0] + Vector2(HOUSE * 0.5, 2.0), n])
	m.quarters = []
	for q in Houses.quarters(look, int(m.own), areas.size()):
		var r := Rect2(areas[m.quarters.size()].r)
		var best: Array = []
		for s in spots:
			var far: float = (s[0] as Vector2).distance_to((s[0] as Vector2).clamp(r.position, r.end))
			var v: float = float(s[1]) * 6.0 - far - 40.0 * maxf(0.0, 6.0 - s[1])      # too few houses for a high street
			if (best.is_empty() or v > best[0]) and not deal.parts.any(func(o): return (o[0] as Vector2).distance_to(s[0]) < Houses.WIDE.x * 3.5):
				best = [v, s[0]]
		if best.is_empty():
			break
		deal.parts.append([best[1]] + q)
		m.quarters.append([best[1], q[0]])

## Is there street in rows y0 to y1, on the level of the house at x, y and along it?
static func _on(lv: PackedByteArray, street: PackedByteArray, W: int, x: int, at: int, y0: int, y1: int) -> bool:
	for y in range(maxi(y0, 0), mini(y1, H - 1) + 1):
		if street[y * W + x + 1] == 1 and street[y * W + x + HOUSE - 2] == 1 and lv[y * W + x + 2] == lv[at * W + x + 2]:
			return true
	return false

## The lights over the street of every quarter, once the houses stand.
static func _quarter_lights(m: Dictionary, street: PackedByteArray, W: int):
	for q in m.get("quarters", []):
		var x := int(q[0].x)
		var y := int(q[0].y)
		while y < H - 2 and street[y * W + x] == 0:
			y += 1
		load("res://src/planets/city_depth.gd").lights(m, x - 17.5, x + 17.5, float(y) + 0.7, y)

static func _open(lv: PackedByteArray, used: PackedByteArray, W: int, x: int, y: int, d: int) -> bool:
	var l := lv[y * W + x]
	for yy in range(y, y + d):
		for i in range(yy * W + x, yy * W + x + HOUSE):
			if used[i] == 1 or lv[i] != l:
				return false
	return true

## For every tile, the nearest row north of it with ground you walk on: what
## _clear() looks for, worked out once for a whole city. Far off the map if none.
static func _behind(ar: Array, street: PackedByteArray, W: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(W * H)
	var south := PackedInt32Array()      # by column, the last row of any area in it
	south.resize(W)
	south.fill(-99)
	for a in ar:
		var r: Rect2i = a.r
		for x in range(maxi(0, r.position.x), mini(W, r.end.x)):
			south[x] = maxi(south[x], r.end.y - 1)
	for x in range(W):
		var last := -99
		var i := x
		for y in range(H):
			out[i] = last
			if street[i] == 1 or y <= south[x]:
				last = y
			i += W
	return out

## How many rows north of here before there is ground you walk on (12 at most).
static func _clear(ar: Array, street: PackedByteArray, W: int, x: int, y: int) -> int:
	for n in range(1, 13):
		var yy := y - n
		if yy < 0:
			return 12
		for xx in range(x, x + HOUSE):
			if street[yy * W + xx] == 1 or _in_area(ar, xx, yy):
				return n - 1
	return 12

## Lamps, trees, benches, cables and people along the streets, rails on the
## bridges.
static func _dress(m: Dictionary, form: Dictionary, ar: Array, street: PackedByteArray, W: int, rng: RandomNumberGenerator):
	var x0: int = ar[0].r.position.x
	var x1: int = ar[2].r.end.x
	var furn := ["vx_city_bench", "vx_cd_tree", "vx_cd_planter", "vx_cd_booth", "vx_cd_tree_v2", "vx_int_vending", "vx_city_foodcart", "vx_cd_planter_v2", "vx_int_clut_crates"]
	for y in [BOUL.x, SOUTH.x, SOUTH.y - 1]:
		var x := x0 - 6
		var k := 0
		while x < x1 + 8:
			var i: int = y * W + x
			if street[i] == 1 and int(m.ramp[i]) == 0 and not _in_area(ar, x, y) and _wide(street, W, x, y):
				var p := (Vector2(x, y) + Vector2(0.5, 0.35 if y != SOUTH.y - 1 else 0.7)) * T
				if k % 2 == 0:
					city()._post(m, p)
				else:
					var f: String = furn[rng.randi() % furn.size()]
					var sz: Vector2 = {"vx_cd_planter": Vector2(72, 20), "vx_cd_planter_v2": Vector2(72, 20), "vx_city_bench": Vector2(40, 10), "vx_city_foodcart": Vector2(44, 18)}.get(f, Vector2(24, 16))
					_prop(m, f, p, sz)
				k += 1
			x += 5
	# rails where a street runs over water, and round every drop beside it
	for y in range(BOUL.x, H - 1):
		for x in range(1, W - 1):
			var i := y * W + x
			if street[i] == 0 or (_in_area(ar, x, y) and int(m.surf[i]) != Gen.SURF_PATH):
				continue
			for d in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var j: int = i + d.y * W + d.x
				if m.block[j] == 0 or (int(m.surf[j]) != SURF_RIVER and int(m.surf[j]) != SURF_WILD):
					continue
				if d.x != 0:
					_prop(m, "vx_city_rail_y_side", Vector2((float(x) + 0.5 + 0.5 * d.x) * T, (float(y) + 0.5) * T), Vector2.ZERO, 1.5)
				else:
					_prop(m, "vx_city_rail_y", Vector2((float(x) + 0.5) * T, (float(y) + (1.0 if d.y > 0 else 0.0)) * T - 2.0), Vector2.ZERO, 1.5)
	# the big arch rails over the river, from the market and on the ring road
	for a in ar:
		if str(a.d) == "market":
			for sx in [61.7, 66.3]:
				_prop(m, "vx_cb_span", Vector2((float(a.r.position.x) + sx) * T, 107.5 * T), Vector2.ZERO, 0.62)
	# people about
	var C = city()
	for a in ar:
		var r: Rect2i = a.r
		C._crowd(m, Rect2(Vector2(r.position.x + 4, SOUTH.x + 1) * T, Vector2(r.size.x - 8, 4) * T), 9, rng)
	for i in range(2):
		var gx: int = ar[i].r.end.x
		C._crowd(m, Rect2(Vector2(gx, BOUL.x + 1) * T, Vector2(int(form.gap), 3) * T), 3, rng)
	# cables and lanterns over the alleys
	for y in range(20, SOUTH.x - 2, 7):
		for i in range(2):
			var ax := alley_x(form, ar, i)
			if street[y * W + ax] == 1 and int(m.ramp[y * W + ax]) == 0:
				load("res://src/planets/city_depth.gd").lights(m, float(ax) - 0.4, float(ax + STREET) + 0.4, float(y), y / 7)
				m.lamps.append(Vector2(float(ax) + 2.0, float(y)) * T)

static func _wide(street: PackedByteArray, W: int, x: int, y: int) -> bool:
	return street[y * W + x - 1] == 1 and street[y * W + x + 1] == 1

## The country outside: the biome's own trees and rocks, thicker away from
## the wall, giant crystals and boulders by kind of city.
static func _country(m: Dictionary, form: Dictionary, ins: PackedByteArray, W: int, rng: RandomNumberGenerator):
	if bool(form.get("sea", false)):
		return
	var Biomes = Gen.biomes()
	var land: Dictionary = m.land
	var trees: Array = land.trees
	var under: Array = land.under
	var n := 0
	m.flora = []
	for k in range(1900):
		var x := rng.randi_range(2, W - 3)
		var y := rng.randi_range(12, H - 3)
		var i := y * W + x
		if int(m.surf[i]) != SURF_WILD or int(m.surf[i + 1]) != SURF_WILD or int(m.surf[i - 1]) != SURF_WILD or ins[mini(H - 1, y + 2) * W + x] == 1:
			continue
		var p := Vector2(float(x) + rng.randf(), float(y) + rng.randf()) * T
		var u := rng.randf()
		if u < 0.4 and not trees.is_empty():
			_plant(m, str(Biomes.pick(trees, rng.randf())[0]), p, rng)
		elif u < 0.44 and str(form.shape) == "hex":
			_prop(m, "vx_cb_spire" + ["", "_v2", "_v3"][rng.randi() % 3], p, Vector2.ZERO, rng.randf_range(0.6, 1.1))
		elif u < 0.85:
			_plant(m, Biomes.model(str(Biomes.pick(under, rng.randf())[0])), p, rng)
		else:
			_prop(m, ["vx_ter_boulder_0", "vx_ter_boulder_1"][rng.randi() % 2], p, Vector2.ZERO, rng.randf_range(0.8, 1.6))
		n += 1
		if n > 900:
			break

## A plant for flora.gd to draw: [model, place, scale, cut].
static func _plant(m: Dictionary, nm: String, p: Vector2, rng: RandomNumberGenerator):
	var cut := rng.randi() % 3
	m.flora.append([nm, p, Gen.flora().cut_of(nm, cut)[0], cut])

## The look a map is built in; the older districts have no form.
static func look(m: Dictionary) -> String:
	return str(FORMS[str(m.form)].look) if m.has("form") else "neon"
