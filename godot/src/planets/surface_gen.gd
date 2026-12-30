extends RefCounted
## Seeded planet-site generator (v0.29, issue #110). One landing site is one
## small map (W x H tiles of 24 wu), built from the site's seed in a few
## milliseconds, identical every visit:
##
##  * Terraces. The ground steps down towards the camera in up to six levels
##    (0-5, LEVEL_H voxels each). Each step is a contour line, a smooth
##    seeded curve across the map, so every column of the map only ever
##    steps down as it comes south: nothing high ever stands in front of
##    something low (the fixed 65° camera never loses the player behind a
##    hill) and neighbouring tiles differ by one level at most, except at
##    the back ridge. The back rows are the ridge line against the sky.
##  * Ramps. A breadth-first walk from the landing spot marks every tile you
##    can reach; each terrace you can't reach gets a ramp (three tiles wide)
##    down from one you can, until every terrace is joined up.
##  * The lie of the land (wild_depth.gd): shelves, gullies, outcrops and crags
##    on the open ground, in `nat` (NAT_*), over the terraces.
##  * Prefabs by site kind on flattened ground: the landing-zone plaza and
##    numbered pads, the outpost, the outcast camp, the crash site and
##    the ore field (see SITE_KINDS), then scatter (rocks, trees, grass).
##
## The result is a plain Dictionary (see generate()); src/planets/terrain.gd
## turns its tiles into voxel terrain and src/planets/surface.gd plays it.

const T := 24.0                 # wu per tile (same as the derelict deck)
## Map size in tiles. v0.94: the cyberpunk capital's spaceport is a bigger
## map (CityGen.dims), so the size is set per map by generate(); every other
## site keeps MAP_W x MAP_H. Read W and H only for the map just generated.
const MAP_W := 128
const MAP_H := 96
static var W := MAP_W
static var H := MAP_H
static var LEVEL_H := 10.0      # voxels per terrace level (v0.94: taller in a city, set by generate())
const BASE_H := 4.0             # voxels under level 0
const VOX := 1.5
const MAX_LV := 5
const RIDGE := 7                # rows at the back that are the ridge line
const EDGE := 3                 # blocked tiles along the west, east and south edges

## Surface kinds (tiles texture B channel, terrain_gen.gdshader).
## v0.94 cyberpunk capitals (districts, mag-train): src/planets/city_gen.gd.
static func city_gen():
	return load("res://src/planets/city_gen.gd")

const SURF_GROUND := 0
const SURF_PATH := 1
const SURF_PAD := 2
const SURF_PLAZA := 3
const SURF_SCORCH := 5
const SURF_FIELD := 6
const SURF_CHANNEL := 8          # a sunken channel under a grate you walk on (7: the river)
const SURF_DAIS := 9             # a raised terrace or footing, DAIS_H voxels up (city_depth.gd, claim_depth.gd)
const DAIS_H := 4.0
const DAIS_EDGE := 4.0           # world units over which you step up onto it

## The lie of open ground, on top of its terrace: m.nat holds one per tile.
const NAT_SHELF := 1             # a low step up you can walk
const NAT_GULLY := 2             # a stream, wash or crack you can wade
const NAT_ROCK := 3              # an outcrop: blocked
const NAT_CRAG := 4              # its tall heart: blocked
const NAT_H := [0.0, 5.0, -6.0, 18.0, 36.0]     # voxels
const LEVEL_WILD := 14.0         # terraces outside the cities

static func wild_depth():
	return load("res://src/planets/wild_depth.gd")

static func flora():
	return load("res://src/planets/flora.gd")

static func towns():
	return load("res://src/planets/towns.gd")

## Low cover and yards for the places ground contracts are fought on.
static func ground_rows():
	return load("res://src/planets/ground_rows.gd")

## The hand-drawn plans of the wild sites (wild_plans.gd).
static func wild_plans():
	return load("res://src/planets/wild_plans.gd")

static func flagship():
	return load("res://src/planets/flagship.gd")

static func biomes():
	return load("res://src/planets/biomes.gd")

## The ground of a settlement or convoy contract.
static func field_gen():
	return load("res://src/planets/field_gen.gd")

## The ground of a named boss who has to be learned.
static func lair_gen():
	return load("res://src/planets/lair_gen.gd")

## The ground beside a canyon.
static func canyon_gen():
	return load("res://src/planets/canyon_gen.gd")

## Pad sizes in tiles (ships stand on them at true scale, ship_layout.gd).
const PAD := 15
const PAD_L := 24

static func biome_of(site: Dictionary) -> int:
	return 1 if str(site.get("biome", "")) == "lunar" else 0

## Ground style (capitals.gd GROUND): which ground and scatter a site gets.
static func style_of(site: Dictionary) -> String:
	if site.has("ground"):
		return str(site.ground)
	return "regolith" if biome_of(site) == 1 else "meadow"
## A map laid out before it is needed, for the next generate() of that very
## site: a capital's takes most of a second, which the flight down (descent.gd)
## spends before it sets off.
static var _early := {}

static func early(site: Dictionary):
	var m := generate(site)
	_early = {"of": hash(site), "key": str(site.get("key", "")), "map": m, "w": W, "h": H, "lv": LEVEL_H}

## The map laid out ahead for a site, {} if there is none.
static func early_map(site: Dictionary) -> Dictionary:
	return _early.map if str(_early.get("key", "")) == str(site.get("key", "-")) else {}

## The whole site as data:
## {w, h, lv, ramp, surf, block (PackedByteArray W*H), biome, pads [{c, size, n, big}],
##  props [[model, p, angle, scale, slot, solid]], solids [Rect2], covers [Rect2],
##  kiosks [{kind, p, label}], ore [{p, res, n, max}], salvage [{p, kind, label}],
##  lamps [Vector2], rooms [Rect2i], foes [{p, room}], crates [{p, rare}],
##  npcs [Vector2], landing (Vector2 centre of your landing spot), spawn, focus,
##  survivors [Vector2], boss_p}
static func generate(site: Dictionary) -> Dictionary:
	if not _early.is_empty() and int(_early.of) == hash(site):
		var got := _early
		_early = {}
		W = got.w
		H = got.h
		LEVEL_H = got.lv
		return got.map
	if str(site.get("kind", "")) == "city" and not site.has("district"):
		return load("res://src/planets/city_form.gd").generate(site)      # the whole city
	var dm: Vector2i = city_gen().dims(site) if str(site.get("kind", "")) == "city" else towns().of(site).get("size", Vector2i(MAP_W, MAP_H))
	W = dm.x
	H = dm.y + int(site.get("yard", 0))
	# a city is as tall as the ground can be: terrain heights cap at 250 texels
	# (BASE_H + 5 levels, times RES 2), so 24 is the most a level can take
	LEVEL_H = 24.0 if str(site.get("kind", "")) in ["city", "canyon"] else (LEVEL_WILD if towns().of(site).is_empty() and wild_plans().plan_of(site) == "" else towns().LEVEL)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(site.get("seed", 1))
	var m := {"w": W, "h": H, "district": str(site.get("district", "port")), "joined": bool(site.get("joined", false)), "biome": biome_of(site), "style": style_of(site), "shops": bool(site.get("shops", false)), "kind": str(site.get("kind", "outpost")), "beast": str(site.get("beast", "")), "den_of": str(site.get("den_of", "")), "pads": [], "npc_zones": [], "props": [], "solids": [],
		"covers": [], "kiosks": [], "ore": [], "salvage": [], "lamps": [], "rooms": [], "foes": [], "crates": [], "npcs": [],
		"survivors": [], "boss_p": Vector2.ZERO, "stamps": []}
	m.land = biomes().of(site)
	if str(m.kind) != "city":
		m.style = str(m.land.get("style", m.style))
	var lv := PackedByteArray()
	lv.resize(W * H)
	var ramp := PackedByteArray()
	ramp.resize(W * H)
	var surf := PackedByteArray()
	surf.resize(W * H)
	var block := PackedByteArray()
	block.resize(W * H)
	m.lv = lv
	m.ramp = ramp
	m.surf = surf
	m.block = block
	# 1. where the site's content goes (flat stamps), then terraces round it
	_plan(m, site, rng)
	_terraces(m, site, rng)
	# 2. surfaces and content on the stamps
	_content(m, site, rng)
	# 3. join every terrace up with ramps, then scatter on what's left
	_edges(m)
	if m.has("wild_plan"):
		wild_plans().ramps(m, rng)
	else:
		_ramps(m, rng)
	if str(m.kind) != "city":
		ground_rows().lay(m, site)
		wild_depth().land(m, site)
	_scatter(m, site, rng)
	if str(m.kind) != "city":
		wild_depth().stand(m, site)
		flora().grow(m, site)
	else:
		flora().greens(m, site, city_gen().keep_clear(m))
	if str(m.kind) == "outpost" and bool(m.shops):
		load("res://src/planets/city_adverts.gd").outpost(m, site)
	ground_rows().soften(m)
	return m

# ------------------------------------------------------------------ access

static func idx(x: int, y: int) -> int:
	return clampi(y, 0, H - 1) * W + clampi(x, 0, W - 1)

static func tile_of(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / T), floori(p.y / T))

static func centre(t: Vector2i) -> Vector2:
	return (Vector2(t) + Vector2(0.5, 0.5)) * T

## Terrace level under a point (ramps give a fraction between their ends).
static func elev(m: Dictionary, p: Vector2) -> float:
	var t := tile_of(p)
	if t.x < 0 or t.y < 0 or t.x >= W or t.y >= H:
		return float(MAX_LV) + 1.0
	var i := t.y * W + t.x
	if m.has("span") and m.span.has(i):          # on a bridge (towns/bridges.gd)
		return m.span[i]
	var l := float(m.lv[i])
	var r: int = m.ramp[i]
	if r == 0:
		if m.has("nat"):
			l += nat_rise(m, p)
		return l if m.surf[i] != SURF_DAIS else l + _dais_rise(m, p, t)
	var f := (p - Vector2(t) * T) / T
	var k := 0.0
	match r:
		1:
			k = 1.0 - f.y
		2:
			k = f.x
		3:
			k = 1.0 - f.x
		_:
			k = f.y
	return l + smoothstep(0.05, 0.95, k)

## How far the lie of the land lifts or sinks p, in levels: tile heights
## joined by short banks (terrain_gen.gdshader nat_at() draws the same).
static func nat_rise(m: Dictionary, p: Vector2) -> float:
	var q := p / T
	var x := floori(q.x)
	var y := floori(q.y)
	var kinds := PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0])
	var any := false
	var fx := q.x - x - 0.5
	var fy := q.y - y - 0.5
	var wx := [0.5 * (0.5 - fx) * (0.5 - fx), 0.75 - fx * fx, 0.5 * (0.5 + fx) * (0.5 + fx)]
	var wy := [0.5 * (0.5 - fy) * (0.5 - fy), 0.75 - fy * fy, 0.5 * (0.5 + fy) * (0.5 + fy)]
	for j in range(3):
		for i in range(3):
			var k := int(m.nat[idx(x + i - 1, y + j - 1)])
			if k > 0:
				kinds[k] += wx[i] * wy[j]
				any = true
	if not any:
		return 0.0
	var o := 0.0
	for k in range(1, 5):
		o += smoothstep(0.3, 0.7, kinds[k]) * float(NAT_H[k])
	return o / LEVEL_H

## How far up a raised terrace p is, in levels: a short step at its edges.
static func _dais_rise(m: Dictionary, p: Vector2, t: Vector2i) -> float:
	var d := DAIS_EDGE
	var q := p - Vector2(t) * T
	if m.surf[idx(t.x - 1, t.y)] != SURF_DAIS:
		d = minf(d, q.x)
	if m.surf[idx(t.x + 1, t.y)] != SURF_DAIS:
		d = minf(d, T - q.x)
	if m.surf[idx(t.x, t.y - 1)] != SURF_DAIS:
		d = minf(d, q.y)
	if m.surf[idx(t.x, t.y + 1)] != SURF_DAIS:
		d = minf(d, T - q.y)
	return DAIS_H / LEVEL_H * d / DAIS_EDGE

## Height of the ground above the zero plane in world units (props and
## people stand on it with this lift).
static func lift_at(m: Dictionary, p: Vector2) -> float:
	return (BASE_H + elev(m, p) * LEVEL_H) * VOX

static func blocked_tile(m: Dictionary, t: Vector2i) -> bool:
	if t.x < 0 or t.y < 0 or t.x >= W or t.y >= H:
		return true
	return m.block[t.y * W + t.x] != 0

# ------------------------------------------------------------------ plan

## A flat rectangle of ground at a level, with a surface kind.
static func _stamp(m: Dictionary, r: Rect2i, level: int, s: int):
	m.stamps.append({"r": r, "lv": level, "surf": s})

static func _plan(m: Dictionary, site: Dictionary, rng: RandomNumberGenerator):
	var kind: String = m.kind
	var cx := W / 2
	if wild_plans().plan_of(site) != "":
		wild_plans().begin(m, site)
		return
	match kind:
		"city":
			city_gen().plan(m, site)
		"lz":
			# plaza in the middle, the control tower on its north side,
			# three pads south of it and the large pad to the east
			m.plaza = Rect2i(cx - 24, 34, 48, 12)
			_stamp(m, Rect2i(4, 26, W - 8, 48), 2, SURF_GROUND)
			_stamp(m, m.plaza, 2, SURF_PLAZA)
			var px := [cx - 50, cx - 31, cx - 12]
			for i in range(3):
				var r := Rect2i(px[i], 52, PAD, PAD)
				_stamp(m, r, 2, SURF_PAD)
				m.pads.append({"r": r, "c": Vector2(r.get_center()) * T, "size": PAD, "n": i + 1, "big": false})
			var rl := Rect2i(cx + 12, 50, PAD_L, PAD_L)
			_stamp(m, rl, 2, SURF_PAD)
			m.pads.append({"r": rl, "c": Vector2(rl.get_center()) * T, "size": PAD_L, "n": 4, "big": true})
		"outpost":
			if not towns().of(site).is_empty():
				m.yard = Rect2i()
				towns().begin(m, site)       # its own plan
				return
			m.yard = Rect2i(cx - 20, 21, 40, 18)
			_stamp(m, Rect2i(cx - 26, 19, 52, 44), 2, SURF_GROUND)
			_stamp(m, m.yard, 2, SURF_PATH)
			var r := Rect2i(cx - PAD / 2, 42, PAD, PAD)
			_stamp(m, r, 2, SURF_PAD)
			m.pads.append({"r": r, "c": Vector2(r.get_center()) * T, "size": PAD, "n": 1, "big": false})
			m.field = Rect2i(cx + 28, 24, 26, 22)
			_stamp(m, m.field, 2, SURF_FIELD)
			if m.shops:
				# walk-in flagship stores round the yard and the pad (flagship.gd)
				flagship().plan(m, "arms", Vector2i(cx - 53, 20))
				flagship().plan(m, "yard", Vector2i(cx + 22, 50))
				flagship().plan(m, "suits", Vector2i(cx - 53, 43))
				flagship().plan(m, "food", Vector2i(cx - 19, 65))
		"claim":
			_plan_claim(m, site)
		"camp":
			m.camp = Rect2i(cx - 18 + rng.randi_range(-6, 6), 26, 36, 22)
			_stamp(m, m.camp, 3, SURF_GROUND)
			_landing_patch(m, Rect2i(cx - 12, 64, 24, 22), 1)
		"den":
			# where a giant beast lives: one wide floor under the back cliffs, with
			# the landing patch out of its way to the south (giants/giant_hunt.gd)
			# (yard: rows of the same ground outside a beast's own, giants/old_stand.gd)
			var yard := int(site.get("yard", 0))
			m.field = Rect2i(cx - 50, 21, 100, 40 + yard)
			m.clear = (site.get("clear", []) as Array).map(func(r): return Rect2i(m.field.position + r.position, r.size))
			_stamp(m, m.field, 2, SURF_GROUND)
			_landing_patch(m, Rect2i(cx - 12, 68 + yard, 24, 20), 1)
		"settlement", "gorge", "fortress", "fallen":
			field_gen().plan(m, site, rng)
		"lair":
			lair_gen().plan(m, site)
		"canyon":
			canyon_gen().plan(m, site)
		"cave":
			# v0.57: a rock basin tucked under the back cliffs
			m.cave = Rect2i(cx - 26 + rng.randi_range(-8, 8), 15, 52, 22)
			_stamp(m, m.cave, 3, SURF_FIELD)
			_landing_patch(m, Rect2i(cx - 12, 64, 24, 22), 1)
		"bunker":
			# v0.57: a walled post on a raised concrete apron
			m.bunker = Rect2i(cx - 22 + rng.randi_range(-8, 8), 27, 44, 22)
			_stamp(m, m.bunker, 3, SURF_PLAZA)
			_landing_patch(m, Rect2i(cx - 30, 64, 24, 22), 1)
		"crash":
			m.crash = Rect2i(cx - 30, 34, 60, 22)
			_stamp(m, m.crash, 2, SURF_GROUND)
			_landing_patch(m, Rect2i(cx - 30, 64, 24, 22), 1)
		_:
			# ore field: nodes spread over a wide flat basin and a terrace above it
			m.field = Rect2i(cx - 44, 30, 88, 26)
			_stamp(m, m.field, 2, SURF_FIELD)
			_landing_patch(m, Rect2i(cx - 12, 64, 24, 22), 1)

## Flat ground big enough to set a ship down on (no pad markings).
static func _landing_patch(m: Dictionary, r: Rect2i, level: int):
	_stamp(m, r, level, SURF_GROUND)
	var inner := Rect2i(r.position + Vector2i(3, 2), Vector2i(PAD, PAD))
	m.pads.append({"r": inner, "c": Vector2(inner.get_center()) * T, "size": PAD, "n": 1, "big": false, "bare": true})

# -------------------------------------------------------------- terraces

## Contour lines, one per level step, each a smooth curve y_k(x). A tile's
## level is the number of contours south of it, so every column steps down
## towards the camera. Stamps push contours out of their rectangles.
static func _terraces(m: Dictionary, site: Dictionary, rng: RandomNumberGenerator):
	if str(m.kind) == "city":
		# v0.94: the cyberpunk capital stands on straight terraces joined by
		# stairs (city_gen.gd levels)
		city_gen().levels(m)
		return
	if m.has("place"):
		(wild_plans() if m.has("wild_plan") else towns()).land(m, site)
		return
	if str(m.kind) in ["settlement", "gorge", "fortress", "fallen"]:
		field_gen().levels(m, rng)
		return
	if str(m.kind) == "canyon":
		canyon_gen().levels(m, site)
		return
	var lunar: bool = m.biome == 1
	var nz := FastNoiseLite.new()
	nz.seed = rng.randi()
	nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	nz.frequency = 0.03
	var contours: Array = []     # contours[k][x] = y (tile rows north of it are higher)
	# contour 0 is the back ridge line; the others are spread down the map
	var ys := [RIDGE + 1, 16, 24, 70, 82]
	if lunar:
		ys = [RIDGE + 1, 15, 22, 76, 88]
	for k in range(MAX_LV):
		var row := PackedFloat32Array()
		row.resize(W)
		var amp := 2.0 if k == 0 else (5.0 if k < 3 else 7.0)
		for x in range(W):
			row[x] = float(ys[k]) + nz.get_noise_2d(float(x), float(k) * 61.0) * amp * 1.8
		contours.append(row)
	# stamps: contours 0..(4-L) north of the rectangle, the rest south of it
	for it in range(3):
		for st in m.stamps:
			var r: Rect2i = st.r
			var L: int = st.lv
			for k in range(MAX_LV):
				var row: PackedFloat32Array = contours[k]
				var north: bool = k < MAX_LV - L
				for x in range(maxi(0, r.position.x - 2), mini(W, r.end.x + 2)):
					if north:
						row[x] = minf(row[x], float(r.position.y) - 0.5)
					else:
						row[x] = maxf(row[x], float(r.end.y) + 0.5)
		# smooth: neighbouring columns move by at most 2 rows, contours stay 3 apart
		for k in range(MAX_LV):
			var row: PackedFloat32Array = contours[k]
			for x in range(1, W):
				row[x] = clampf(row[x], row[x - 1] - 2.0, row[x - 1] + 2.0) if not _pinned(m, k, x) else row[x]
			for x in range(W - 2, -1, -1):
				row[x] = clampf(row[x], row[x + 1] - 2.0, row[x + 1] + 2.0) if not _pinned(m, k, x) else row[x]
		for k in range(1, MAX_LV):
			var a: PackedFloat32Array = contours[k - 1]
			var b: PackedFloat32Array = contours[k]
			for x in range(W):
				if b[x] < a[x] + 3.0:
					if _pinned(m, k, x):
						a[x] = b[x] - 3.0
					else:
						b[x] = a[x] + 3.0
	for y in range(H):
		for x in range(W):
			var l := 0
			for k in range(MAX_LV):
				if float(y) + 0.5 < contours[k][x]:
					l += 1
			m.lv[y * W + x] = clampi(l, 0, MAX_LV)
	# whatever the curves did, stamps end up flat at their level
	for st in m.stamps:
		var r: Rect2i = st.r
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				m.lv[idx(x, y)] = int(st.lv)

static func _pinned(m: Dictionary, _k: int, x: int) -> bool:
	for st in m.stamps:
		var r: Rect2i = st.r
		if x >= r.position.x - 2 and x < r.end.x + 2:
			return true
	return false

# --------------------------------------------------------------- content

## A road across a giant's field (m.field): `line` is places on it, 0..1.
static func _road(m: Dictionary, line: Array):
	var f := Rect2(m.field)
	for y in range(m.field.position.y, m.field.end.y):
		for x in range(m.field.position.x, m.field.end.x):
			var p := Vector2(x, y) + Vector2(0.5, 0.5)
			for k in range(line.size() - 1):
				var a := f.position + f.size * Vector2(line[k][0], line[k][1])
				var b := f.position + f.size * Vector2(line[k + 1][0], line[k + 1][1])
				if Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p) < 1.25 and m.surf[idx(x, y)] == SURF_GROUND:
					m.surf[idx(x, y)] = SURF_PATH
					m.road.append(Vector2i(x, y))

static func _fill_surf(m: Dictionary, r: Rect2i, s: int):
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if x >= 0 and y >= 0 and x < W and y < H:
				m.surf[y * W + x] = s

## A static prop. solid (Vector2 size in wu, or ZERO) blocks walking and shots.
static func _prop(m: Dictionary, model: String, p: Vector2, ang := 0.0, sc := 1.0, solid := Vector2.ZERO, slot := 0, cover := false):
	m.props.append([model, p, ang, sc, slot, solid])
	if solid != Vector2.ZERO:
		var rr := Rect2(p - solid * 0.5, solid)
		if cover:
			m.covers.append(rr)
		else:
			m.solids.append(rr)

static func _path(m: Dictionary, a: Vector2i, b: Vector2i, w := 2):
	var x0 := mini(a.x, b.x)
	var x1 := maxi(a.x, b.x)
	for x in range(x0, x1 + 1):
		for k in range(w):
			_path_tile(m, Vector2i(x, a.y + k))
	var y0 := mini(a.y, b.y)
	var y1 := maxi(a.y, b.y)
	for y in range(y0, y1 + 1):
		for k in range(w):
			_path_tile(m, Vector2i(b.x + k, y))

static func _path_tile(m: Dictionary, t: Vector2i):
	if t.x < 0 or t.y < 0 or t.x >= W or t.y >= H:
		return
	var i := t.y * W + t.x
	if m.surf[i] == SURF_GROUND:
		m.surf[i] = SURF_PATH

## Footings, trenches and tall things for the working sites (loaded late:
## claim_depth.gd builds on this file).
static func site_depth():
	return load("res://src/planets/claim_depth.gd")

static func _content(m: Dictionary, site: Dictionary, rng: RandomNumberGenerator):
	for st in m.stamps:
		if int(st.surf) != SURF_GROUND:
			_fill_surf(m, st.r, int(st.surf))
	var cx := W / 2
	match str(m.kind) if not m.has("wild_plan") else "wild_plan":
		"wild_plan":
			wild_plans().town(m, site)
		"city":
			city_gen().content(m, site, rng)
		"lz":
			_lz(m, rng)
			site_depth().landing_zone(m, rng)
		"outpost":
			if m.has("place"):
				towns().town(m, site)
			else:
				_outpost(m, site, rng)
				site_depth().outpost(m, rng)
		"claim":
			_claim(m, site, rng)
			site_depth().claim(m, site, CLAIM_MODELS)
			site_depth().claim_edge(m, rng)
		"camp":
			_camp(m, rng, str(site.get("house", "vx_rust_outpost")))
			wild_depth().camp(m, rng)
			_story_props(m, site, Vector2((m.camp as Rect2i).get_center()) * T)
		"den":
			m.road = []
			for l in site.get("roads", []):
				_road(m, l)
		"settlement", "gorge", "fortress", "fallen":
			field_gen().content(m, site, rng)
		"lair":
			lair_gen().content(m, rng)
		"canyon":
			canyon_gen().content(m, site, rng)
		"cave":
			_cave(m, site, rng)
			wild_depth().cave(m, rng)
		"bunker":
			_bunker(m, rng)
			wild_depth().bunker(m, rng)
		"crash":
			_crash(m, rng)
			wild_depth().crash(m, rng)
			_story_props(m, site, Vector2((m.crash as Rect2i).get_center()) * T)
		_:
			_orefield(m, site, rng)
			wild_depth().ore(m, rng)
	# lamps along the pads
	for pd in m.pads:
		if pd.get("bare", false):
			continue
		var r: Rect2i = pd.r
		for c in [r.position, Vector2i(r.end.x - 1, r.position.y), Vector2i(r.position.x, r.end.y - 1), r.end - Vector2i.ONE]:
			m.lamps.append(centre(c))
	if str(m.kind) in ["lz", "outpost", "claim"]:
		_dress_pads(m, site)
	# where you stand on arrival: beside your ship's pad (set by the scene)
	if m.pads.is_empty():
		# v0.94 city districts without pads: you arrive by mag-train
		m.landing = m.train_p
		m.spawn = m.train_p
		m.focus = m.train_p
		return
	var p0: Dictionary = m.pads[0]
	m.landing = p0.c
	m.spawn = p0.c + Vector2(float(p0.size) * T * 0.5 + 30.0, 0)
	m.focus = Vector2(cx, 40) * T
	if m.has("place"):
		m.focus = m.place.focus
	if m.has("lair"):
		m.focus = Vector2(m.camp.get_center()) * T
	if m.has("train_p"):
		m.focus = m.train_p

## Ground crew gear round each marked pad: floodlight masts at the corners and
## a few loads of freight, drums, hoses and cables along the east and west
## sides, so a pad reads as a working place. It has its own random numbers, so
## the rest of the site is laid out as it always was. The north side (the way
## to the site) and the south side (the camera) stay open.
const PAD_LOADS := [["vx_int_clut_barrels", Vector2(22, 14)], ["vx_int_crates", Vector2(24, 16)], ["vx_int_clut_canisters", Vector2(20, 12)],
	["vx_int_cargo_box", Vector2(26, 16)], ["vx_int_clut_cables", Vector2.ZERO], ["vx_int_fuel_cart", Vector2(26, 16)], ["vx_int_clut_pipes", Vector2(46, 14)]]
static func _dress_pads(m: Dictionary, site: Dictionary):
	var rng := RandomNumberGenerator.new()
	rng.seed = int(site.get("seed", 1)) + 4021
	for pd in m.pads:
		if pd.get("bare", false):
			continue
		var r := Rect2(Vector2(pd.r.position) * T, Vector2(pd.r.size) * T)
		for c in [r.position + Vector2(-14, -8), Vector2(r.end.x + 14, r.position.y - 8), Vector2(r.position.x - 14, r.end.y + 10), r.end + Vector2(14, 10)]:
			_pad_prop(m, "vx_ter_lamp", c, Vector2(6, 6))
		for side in [-1.0, 1.0]:
			var x: float = r.position.x - 34.0 if side < 0.0 else r.end.x + 34.0
			var y: float = r.position.y + rng.randf_range(30.0, 60.0)
			var last := -1
			while y < r.end.y - 30.0:
				# two or three things set down together, then a gap to walk through
				for k in range(rng.randi_range(2, 3)):
					last = (last + rng.randi_range(1, PAD_LOADS.size() - 1)) % PAD_LOADS.size()
					var ld: Array = PAD_LOADS[last]
					_pad_prop(m, str(ld[0]), Vector2(x + rng.randf_range(-8.0, 8.0), y), ld[1])
					y += rng.randf_range(26.0, 34.0)
				y += rng.randf_range(70.0, 130.0)

## Set a prop down on open, level ground only, clear of everything placed.
static func _pad_prop(m: Dictionary, model: String, p: Vector2, solid: Vector2):
	var t := tile_of(p)
	if t.x < EDGE + 1 or t.y < RIDGE + 2 or t.x >= W - EDGE - 1 or t.y >= H - EDGE - 1:
		return
	var i := idx(t.x, t.y)
	if m.surf[i] != SURF_GROUND or m.ramp[i] != 0:
		return
	var box := Rect2(p - solid * 0.5, solid).grow(6.0)
	for s in m.solids:
		if s.intersects(box):
			return
	for k in m.kiosks:
		if (k.p as Vector2).distance_to(p) < 60.0:
			return
	_prop(m, model, p, 0.0, 1.0, solid)

static func _kiosk(m: Dictionary, kind: String, p: Vector2, label: String, model: String, solid := Vector2(16, 10)):
	m.kiosks.append({"kind": kind, "p": p, "label": label, "model": model})
	_prop(m, model, p, 0.0, 1.0, solid)
	m.lamps.append(p + Vector2(0, 14))

static func _lz(m: Dictionary, rng: RandomNumberGenerator):
	var pz: Rect2i = m.plaza
	var top := float(pz.position.y) * T
	var cx := float(pz.get_center().x) * T
	# the control tower behind the middle of the plaza
	_prop(m, "vx_struct_terminal", Vector2(cx, top - 34.0), 0.0, 1.0, Vector2(92, 40))
	m.tower = Vector2(cx, top - 34.0)
	_kiosk(m, "sf_tower", Vector2(cx, top + 16.0), "Greenfall Tower desk", "vx_int_terminal")
	# shop fronts along the north side, each with its counter on the plaza
	var shops := [["sf_contracts", "Contract board", "vx_int_mission_board", Vector2(60, 10)], ["sf_med", "Med bay", "vx_int_med_station", Vector2(26, 12)],
		["sf_trade", "Ore & salvage buyer", "vx_int_terminal", Vector2(14, 12)], ["sf_fab", "Fabricator", "vx_int_craft_bench", Vector2(26, 14)],
		["sf_galley", "Galley", "vx_int_galley", Vector2(30, 14)], ["sf_outfit", "Outfitter", "vx_int_kiosk_brand", Vector2(14, 12)]]
	var xs := [-19.0, -12.5, -6.0, 6.0, 12.5, 19.0]
	for i in range(shops.size()):
		var sx: float = cx + float(xs[i]) * T
		var bld := "vx_ter_shop" if i in [0, 2, 3, 5] else "vx_ter_hab"
		_prop(m, bld, Vector2(sx, top - 20.0), 0.0, 1.0, Vector2(120, 50))
		var s: Array = shops[i]
		_kiosk(m, s[0], Vector2(sx, top + 26.0), s[1], s[2], s[3])
	# fuel and repair beside the pads
	_kiosk(m, "sf_fuel", Vector2(float(m.pads[1].r.position.x + PAD / 2) * T, float(m.pads[1].r.position.y) * T - 26.0), "Fuel & repair", "vx_int_fuel_cart", Vector2(26, 16))
	# planters, benches and lamp posts down the plaza
	for i in range(5):
		var p := Vector2(cx + (-16.0 + 8.0 * i) * T, float(pz.position.y + 7) * T)
		if i == 2:
			continue
		_prop(m, "vx_int_planter_big", p, 0.0, 1.0, Vector2(30, 14))
		_prop(m, "vx_int_bench", p + Vector2(0, 30), 0.0, 1.0, Vector2(26, 8))
	for i in range(6):
		var lp := Vector2(cx + (-20.0 + 8.0 * i) * T, float(pz.end.y) * T - 10.0)
		_prop(m, "vx_ter_lamp", lp, 0.0, 1.0, Vector2(6, 6))
		m.lamps.append(lp)
	for i in range(5):
		m.npcs.append(Vector2(cx + rng.randf_range(-18, 18) * T, (float(pz.position.y) + rng.randf_range(3, 10)) * T))
	# tracks from the plaza down to each pad
	for pd in m.pads:
		var r: Rect2i = pd.r
		_path(m, Vector2i(r.get_center().x - 1, pz.end.y), Vector2i(r.get_center().x - 1, r.position.y), 3)
	# the working edge of town: greenhouses, tanks, a mast and solar
	_prop(m, "vx_lm_greenhouse", Vector2(cx - 34.0 * T, top + 1.0 * T), 0.0, 1.0, Vector2(140, 100))
	_prop(m, "vx_ter_tanks", Vector2(cx + 31.0 * T, top - 1.0 * T), 0.0, 1.0, Vector2(60, 40))
	_prop(m, "vx_ter_mast", Vector2(cx + 36.0 * T, top + 3.0 * T), 0.0, 1.0, Vector2(26, 26))
	_prop(m, "vx_ter_solar", Vector2(cx + 31.0 * T, top + 5.0 * T), 0.0, 1.0, Vector2(80, 30))
	for i in range(4):
		_prop(m, "vx_int_crates", Vector2(cx + (26.0 + 2.5 * i) * T, top + 9.0 * T), 0.0, 1.0, Vector2(24, 16))

# ------------------------------------------------------------- capital city

## The cyberpunk capital itself (v0.94) is built by src/planets/city_gen.gd.
## Tint slots for the shop sectors' liveries (voxel tints 48..53 and 55).
static func sector_slot(sector: int) -> int:
	return 48 + sector if sector < 6 else 55

## An outpost's shops: its flagship stores, a paved way from the pad to each.
static func _trading_post(m: Dictionary, site: Dictionary):
	flagship().build(m, site)
	var pad: Rect2i = m.pads[0].r
	var cx := pad.get_center().x
	for s in m.stores:
		var sr := Rect2i(s.o, flagship().size(str(s.kind)))
		match str(s.kind):
			"arms":
				_path(m, Vector2i(sr.position.x + 12, sr.end.y + 2), Vector2i(m.yard.position.x + 1, m.yard.end.y - 2), 3)
			"suits":
				var door := Vector2i(sr.position.x + 15, sr.end.y + 2)
				_path(m, door, Vector2i(sr.end.x + 2, door.y), 3)
				_path(m, Vector2i(sr.end.x + 3, door.y), Vector2i(sr.end.x + 3, pad.get_center().y), 3)
				_path(m, Vector2i(sr.end.x + 3, pad.get_center().y), Vector2i(pad.position.x - 1, pad.get_center().y), 3)
				_path(m, Vector2i(sr.end.x + 3, pad.get_center().y), Vector2i(sr.end.x + 3, m.yard.end.y - 1), 3)
			"food":
				# round both sides to its gates and its front
				for x in [sr.position.x - 2, sr.end.x + 1]:
					_path(m, Vector2i(x, sr.position.y - 4), Vector2i(x, sr.end.y + 1), 3)
				_path(m, Vector2i(sr.position.x - 2, sr.position.y - 4), Vector2i(sr.end.x + 1, sr.position.y - 4), 3)
				_path(m, Vector2i(cx, pad.end.y), Vector2i(cx, sr.position.y - 4), 3)
			"yard":
				_path(m, Vector2i(pad.end.x, sr.position.y + 18), Vector2i(sr.position.x, sr.position.y + 18), 3)

static func _outpost(m: Dictionary, site: Dictionary, rng: RandomNumberGenerator):
	var y: Rect2i = m.yard
	var c := Vector2(y.get_center()) * T
	var top := float(y.position.y) * T
	_prop(m, "vx_ter_hab", Vector2(c.x - 9.0 * T, top + 30.0), 0.0, 1.0, Vector2(130, 44))
	_prop(m, "vx_ter_hab", Vector2(c.x + 8.0 * T, top + 30.0), 0.0, 1.0, Vector2(130, 44))
	_prop(m, "vx_ter_tanks", Vector2(c.x + 17.0 * T, top + 5.0 * T), 0.0, 1.0, Vector2(60, 40))
	_prop(m, "vx_ter_mast", Vector2(c.x - 17.0 * T, top + 3.0 * T), 0.0, 1.0, Vector2(20, 20))
	_prop(m, "vx_ter_solar", Vector2(c.x - 16.0 * T, top + 10.0 * T), 0.0, 1.0, Vector2(80, 30))
	_kiosk(m, "sf_contracts", Vector2(c.x - 9.0 * T, top + 80.0), "Outpost terminal", "vx_int_terminal", Vector2(14, 12))
	_kiosk(m, "sf_trade", Vector2(c.x + 8.0 * T, top + 80.0), "Ore buyer", "vx_int_terminal", Vector2(14, 12))
	_kiosk(m, "sf_fuel", Vector2(c.x + 12.0 * T, float(m.pads[0].r.position.y) * T - 24.0), "Fuel pump", "vx_int_fuel_cart", Vector2(26, 16))
	for i in range(3):
		_prop(m, "vx_int_crates", Vector2(c.x + (-3.0 + 3.0 * i) * T, top + 7.0 * T), 0.0, 1.0, Vector2(24, 16))
	for i in range(2):
		m.npcs.append(c + Vector2(rng.randf_range(-12, 12) * T, rng.randf_range(2, 6) * T))
	_path(m, Vector2i(y.get_center().x, y.end.y), Vector2i(y.get_center().x, m.pads[0].r.position.y), 3)
	_ore_nodes(m, m.field, 6, rng, int(site.get("ore", 5)) if m.shops else 5)
	m.rooms.append(m.field)
	if m.shops:
		_trading_post(m, site)

# ------------------------------------------------------- your outpost (v0.83)

## Your land claim (src/planets/outposts.gd): a flat plot of GW x GH build
## cells (CELL_T tiles each) north of a bare landing patch. Pad modules
## stamp real pads; every other module stands as a voxel building in its
## cell, with its counter. Seams without a drill are ore nodes you can
## hand-mine.
const Outposts := preload("res://src/planets/outposts.gd")
const CLAIM_CELL := Outposts.CELL_T
const CLAIM_GRID := Vector2i(Outposts.GW, Outposts.GH)
const CLAIM_ORIGIN := Vector2i(MAP_W / 2 - Outposts.GW * Outposts.CELL_T / 2, 20)
## Module -> [model, scale, solid size (wu), kiosk kind, kiosk label].
const CLAIM_MODELS := {
	"terminal": ["vx_hs_terminal", 1.0, Vector2(70, 40), "sf_claim", "Claim terminal"],
	"drill": ["vx_hs_drill", 1.0, Vector2(70, 50), "", ""],
	"silo": ["vx_hs_silo", 1.0, Vector2(60, 50), "sf_silo", "Silo"],
	"refinery": ["vx_hs_refinery", 1.0, Vector2(220, 60), "sf_silo", "Ground refinery"],
	"solar": ["vx_ter_solar", 1.0, Vector2(80, 30), "", ""],
	"geo": ["vx_hs_geo", 1.0, Vector2(70, 50), "", ""],
	"hab": ["vx_ter_hab", 1.0, Vector2(126, 44), "sf_bunk", "Hab"],
	"lifesup": ["vx_hs_lifesup", 1.0, Vector2(60, 40), "", ""],
	"garage": ["vx_hs_garage", 1.0, Vector2(240, 70), "sf_garage", "Vehicle garage"],
	"turret": ["vx_hs_turret", 1.0, Vector2(40, 40), "", ""],
	"uplink": ["vx_hs_uplink", 1.0, Vector2(50, 50), "", ""],
	"lab": ["vx_hs_lab", 1.0, Vector2(220, 60), "", ""],
}

static func claim_cell_rect(x: int, y: int, sz: Vector2i) -> Rect2i:
	return Rect2i(CLAIM_ORIGIN + Vector2i(x, y) * CLAIM_CELL, sz * CLAIM_CELL)

static func _claim_size(key: String) -> Vector2i:
	return Outposts.size_of(key) if Outposts.MODULES.has(key) else Vector2i.ONE

static func _plan_claim(m: Dictionary, site: Dictionary):
	var plot := Rect2i(CLAIM_ORIGIN, CLAIM_GRID * CLAIM_CELL)
	m.plot = plot
	_stamp(m, plot.grow(2), 2, SURF_GROUND)
	_landing_patch(m, Rect2i(W / 2 - 12, plot.end.y + 4, 24, 22), 2)
	var n := 1
	for md in site.get("modules", []):
		var key := str(md.key)
		if not key in ["pad_m", "pad_l"]:
			continue
		var r := claim_cell_rect(int(md.x), int(md.y), _claim_size(key))
		var big := key == "pad_l"
		var sz := PAD_L if big else PAD
		var pr := Rect2i(r.position + (r.size - Vector2i(sz, sz)) / 2, Vector2i(sz, sz))
		_stamp(m, pr, 2, SURF_PAD)
		n += 1
		m.pads.append({"r": pr, "c": Vector2(pr.get_center()) * T, "size": sz, "n": n, "big": big, "on": bool(md.get("on", true))})

static func _claim(m: Dictionary, site: Dictionary, rng: RandomNumberGenerator):
	var plot: Rect2i = m.plot
	var drilled := {}
	for md in site.get("modules", []):
		var key := str(md.key)
		var r := claim_cell_rect(int(md.x), int(md.y), _claim_size(key))
		var c := Vector2(r.get_center()) * T
		var on := bool(md.get("on", true))
		if key == "drill":
			drilled[Vector2i(int(md.x), int(md.y))] = true
		if key == "pad_m" and on:
			_kiosk(m, "sf_fuel", Vector2(float(r.end.x) * T - 20.0, float(r.position.y) * T + 14.0), "Fuel pump", "vx_int_fuel_cart", Vector2(26, 16))
			continue
		if not CLAIM_MODELS.has(key):
			continue
		var cm: Array = CLAIM_MODELS[key]
		if key == "solar":
			_prop(m, "vx_ter_solar", c + Vector2(0, -26), 0.0, 1.0, Vector2(80, 26))
			_prop(m, "vx_ter_solar", c + Vector2(0, 26), 0.0, 1.0, Vector2(80, 26))
		else:
			_prop(m, str(cm[0]), c, 0.0, float(cm[1]), cm[2])
		if not on:
			# knocked offline by raiders: scorched and sparking until repaired
			_prop(m, "vx_ter_debris_%d" % (int(md.get("id", 0)) % 3), c + Vector2(30, 40), 0.0, 0.7)
			m.kiosks.append({"kind": "sf_claim", "p": c + Vector2(0, (cm[2] as Vector2).y * 0.5 + 18.0), "label": str(cm[4]) + " (offline: repair at the claim terminal)" if str(cm[4]) != "" else "Offline: repair at the claim terminal", "model": ""})
			continue
		if str(cm[3]) != "":
			var kp := c + Vector2(0, (cm[2] as Vector2).y * 0.5 + 18.0)
			m.kiosks.append({"kind": str(cm[3]), "p": kp, "label": str(cm[4]), "model": "vx_int_terminal"})
			_prop(m, "vx_int_terminal", kp, 0.0, 1.0, Vector2(14, 12))
		m.lamps.append(c + Vector2(0, 30))
	# seams: a drill stands on its seam, the rest are ore you can hand-mine
	for sm in site.get("seams", []):
		var q := Vector2i(int(sm.x), int(sm.y))
		if drilled.has(q):
			continue
		var r2 := claim_cell_rect(q.x, q.y, Vector2i.ONE)
		var p := Vector2(r2.get_center()) * T
		m.ore.append({"p": p, "res": int(sm.res), "n": 40, "max": 40, "big": true, "v": (q.x + q.y) % 2})
		m.solids.append(Rect2(p - Vector2(34, 22) * 0.5, Vector2(34, 22)))
	# fence posts round the plot and a claim beacon by the landing patch
	for i in range(0, plot.size.x + 1, 8):
		for yy in [plot.position.y - 1, plot.end.y + 1]:
			var lp := Vector2(float(plot.position.x + i) * T, float(yy) * T)
			_prop(m, "vx_ter_lamp", lp, 0.0, 1.0, Vector2(6, 6))
			m.lamps.append(lp)
	var pd: Rect2i = m.pads[0].r
	_prop(m, "vx_struct_beacon", Vector2(float(pd.end.x + 3) * T, float(pd.position.y + 3) * T), 0.0, 1.0, Vector2(26, 26))
	_path(m, Vector2i(pd.get_center().x - 1, plot.end.y), Vector2i(pd.get_center().x - 1, pd.position.y), 3)
	m.rooms.append(plot)
	# raiders on the plot (outposts.gd raid): the turrets have thinned them
	var n := int(site.get("raiders", 0))
	for i in range(n):
		m.foes.append({"p": Vector2((float(plot.position.x) + rng.randf_range(2.0, float(plot.size.x) - 2.0)) * T, (float(plot.position.y) + rng.randf_range(1.0, float(plot.size.y) * 0.6)) * T), "room": 0})
	m.boss_p = Vector2(plot.get_center()) * T

## What a story's own site has besides (`props` in SITES): [model, tiles from
## the middle, scale, half its solid size].
static func _story_props(m: Dictionary, site: Dictionary, c: Vector2):
	for q in site.get("props", []):
		_prop(m, str(q[0]), c + Vector2(q[1], q[2]) * T, 0.0, float(q[3]), Vector2(q[4], q[5]))

static func _camp(m: Dictionary, rng: RandomNumberGenerator, house := "vx_rust_outpost"):
	var r: Rect2i = m.camp
	var c := Vector2(r.get_center()) * T
	_prop(m, house, c + Vector2(0, -2.0 * T), 0.0, 1.0, Vector2(100, 70))
	m.rooms.append(r)
	# barricades and crates as cover in a loose ring
	for i in range(10):
		var a := TAU * float(i) / 10.0 + rng.randf_range(-0.2, 0.2)
		var p := c + Vector2(cos(a) * 12.0 * T, sin(a) * 7.0 * T)
		var crate := rng.randf() < 0.3
		_prop(m, "vx_ter_scrap_crate" if crate else "vx_ter_scrapwall", p, 0.0 if not crate else rng.randf_range(-0.3, 0.3), 1.0, Vector2(22, 18) if crate else Vector2(34, 12), 0, true)
	for i in range(3):
		var p := c + Vector2(rng.randf_range(-14, 14) * T, rng.randf_range(-6, 6) * T)
		if p.distance_to(c) > 4.0 * T:
			m.crates.append({"p": p, "rare": false})
	m.crates.append({"p": c + Vector2(4.0 * T, 3.0 * T), "rare": true})
	for i in range(5):
		m.foes.append({"p": c + Vector2(rng.randf_range(-12, 12) * T, rng.randf_range(-6, 6) * T), "room": 0})
	m.boss_p = c + Vector2(0, 2.0 * T)
	m.lamps.append(c)
	m.lamps.append(c + Vector2(-10.0 * T, 4.0 * T))
	_path(m, Vector2i(r.get_center().x, r.end.y), Vector2i(m.pads[0].r.get_center().x, m.pads[0].r.position.y), 2)

## v0.57 caves: a dark mouth along the back of the basin, boulders heaped
## round it, crystal seams of the planet's ore, and a nest in the dark.
static func _cave(m: Dictionary, site: Dictionary, rng: RandomNumberGenerator):
	var r: Rect2i = m.cave
	var c := Vector2(r.get_center()) * T
	var lunar: bool = m.biome == 1
	# the mouth: scorched dark rock along the back rows
	_fill_surf(m, Rect2i(r.position.x + 6, r.position.y, r.size.x - 12, 5), SURF_SCORCH)
	var big := "vx_ter_rock_l0" if lunar else "vx_ter_boulder_0"
	var small := "vx_ter_rock_l1" if lunar else "vx_ter_boulder_1"
	for i in range(14):
		var x := float(r.position.x) + 1.0 + float(r.size.x - 2) * float(i) / 13.0
		var edge := i < 3 or i > 10
		var p := Vector2(x * T, (float(r.position.y) + (rng.randf_range(4.0, 7.0) if edge else rng.randf_range(0.6, 1.6))) * T)
		var sc := rng.randf_range(1.8, 2.6) if edge else rng.randf_range(1.2, 1.7)
		_prop(m, big if i % 2 == 0 else small, p, rng.randf() * TAU, sc, Vector2(30, 20) * sc * 0.8, 0, true)
	# boulders down the sides of the basin as cover
	for i in range(8):
		var side := -1.0 if i % 2 == 0 else 1.0
		var p2 := c + Vector2(side * rng.randf_range(15.0, 22.0) * T, rng.randf_range(-2.0, 8.0) * T)
		_prop(m, small, p2, rng.randf() * TAU, rng.randf_range(1.0, 1.5), Vector2(24, 16), 0, true)
	var inner := Rect2i(r.position.x + 8, r.position.y + 5, r.size.x - 16, r.size.y - 7)
	_ore_nodes(m, inner, 12, rng, int(site.get("ore", 5)))
	m.rooms.append(r)
	for i in range(5):
		m.foes.append({"p": c + Vector2(rng.randf_range(-18, 18) * T, rng.randf_range(-7, 2) * T), "room": 0})
	m.boss_p = Vector2(c.x, (float(r.position.y) + 3.0) * T)
	m.crates.append({"p": m.boss_p + Vector2(3.0 * T, 0), "rare": true})
	m.crates.append({"p": c + Vector2(-12.0 * T, 4.0 * T), "rare": false})
	for i in range(3):
		m.lamps.append(Vector2((float(r.position.x) + 12.0 + 14.0 * i) * T, (float(r.position.y) + 3.0) * T))
	_path(m, Vector2i(m.pads[0].r.get_center().x, r.end.y), Vector2i(m.pads[0].r.get_center().x, m.pads[0].r.position.y), 2)

## v0.57 bunkers: a blockhouse inside a wall with one gate to the south,
## turret mounts at the corners, crates for cover and a guarded cache.
static func _bunker(m: Dictionary, rng: RandomNumberGenerator):
	var r: Rect2i = m.bunker
	var c := Vector2(r.get_center()) * T
	_prop(m, "vx_struct_outpost", c + Vector2(0, -3.0 * T), 0.0, 1.2, Vector2(110, 60))
	# the wall: segments round the apron's edge, a gate in the south side
	var x0 := float(r.position.x) + 1.0
	var x1 := float(r.end.x) - 1.0
	var y0 := float(r.position.y) + 1.0
	var y1 := float(r.end.y) - 1.0
	var n := 10
	for i in range(n + 1):
		var x := lerpf(x0, x1, float(i) / float(n))
		_prop(m, "vx_ter_scrapwall", Vector2(x * T, y0 * T), 0.0, 1.0, Vector2(34, 12), 0, true)
		if absf(x - (x0 + x1) * 0.5) > 4.0:
			_prop(m, "vx_ter_scrapwall", Vector2(x * T, y1 * T), 0.0, 1.0, Vector2(34, 12), 0, true)
	for i in range(1, 6):
		var y := lerpf(y0, y1, float(i) / 6.0)
		_prop(m, "vx_ter_scrapwall", Vector2(x0 * T, y * T), PI * 0.5, 1.0, Vector2(12, 34), 0, true)
		_prop(m, "vx_ter_scrapwall", Vector2(x1 * T, y * T), PI * 0.5, 1.0, Vector2(12, 34), 0, true)
	for cn in [Vector2(x0 + 2.0, y0 + 2.0), Vector2(x1 - 2.0, y0 + 2.0), Vector2(x0 + 2.0, y1 - 2.0), Vector2(x1 - 2.0, y1 - 2.0)]:
		_prop(m, "vx_dec_pdturret_base", cn * T, 0.0, 1.0, Vector2(30, 24))
		m.lamps.append(cn * T)
	for i in range(6):
		var p := c + Vector2(rng.randf_range(-15, 15) * T, rng.randf_range(1, 7) * T)
		if p.distance_to(c) > 5.0 * T:
			_prop(m, "vx_ter_scrap_crate" if i % 2 == 0 else "vx_int_crates", p, rng.randf_range(-0.3, 0.3), 1.0, Vector2(22, 18), 0, true)
	m.rooms.append(r)
	for i in range(6):
		m.foes.append({"p": c + Vector2(rng.randf_range(-16, 16) * T, rng.randf_range(-4, 7) * T), "room": 0})
	m.boss_p = c + Vector2(0, 1.0 * T)
	m.crates.append({"p": c + Vector2(6.0 * T, -1.0 * T), "rare": true})
	m.crates.append({"p": c + Vector2(-8.0 * T, 3.0 * T), "rare": false})
	m.crates.append({"p": c + Vector2(10.0 * T, 5.0 * T), "rare": false})
	_path(m, Vector2i(r.get_center().x, r.end.y), Vector2i(m.pads[0].r.get_center().x, m.pads[0].r.position.y), 2)

static func _crash(m: Dictionary, rng: RandomNumberGenerator):
	var r: Rect2i = m.crash
	var c := Vector2(r.get_center()) * T
	var ang := rng.randf_range(-0.35, 0.35)
	_prop(m, "vx_wreck_large", c, ang, 1.5, Vector2(180, 60))
	_prop(m, "vx_wreck_medium", c + Vector2(-150, 30).rotated(ang), ang + 0.5, 1.3, Vector2(80, 36))
	m.wreck = {"p": c, "a": ang}
	# a scorched furrow ploughed behind the wreck, debris thrown along it
	for i in range(16):
		var p := c + Vector2(-float(i) * 2.2 * T - 3.0 * T, 0).rotated(ang)
		var wdt := (3 if i < 10 else 2) + rng.randi_range(-1, 1)
		_fill_surf(m, Rect2i(tile_of(p) - Vector2i(1, 1) + Vector2i(0, rng.randi_range(-1, 1)), Vector2i(3, maxi(1, wdt))), SURF_SCORCH)
	_fill_surf(m, Rect2i(tile_of(c) - Vector2i(5, 2), Vector2i(10, 4)), SURF_SCORCH)
	for i in range(9):
		var p := c + Vector2(rng.randf_range(-26, 22) * T, rng.randf_range(-8, 8) * T)
		if p.distance_to(c) < 6.0 * T:
			continue
		var nm := "vx_ter_debris_%d" % (i % 3) if i % 2 == 0 else "vx_wreck_chunk_%d" % (i % 3)
		_prop(m, nm, p, rng.randf() * TAU, 1.0 if i % 2 == 0 else 1.2, Vector2(30, 20))
	# salvage points along the hull
	var labels := ["Engine housing", "Reactor bay", "Weapon mount", "Cargo spine"]
	for i in range(4):
		var p := c + Vector2(-75.0 + 50.0 * i, 44.0).rotated(ang)
		m.salvage.append({"p": p, "kind": "part", "label": labels[i]})
	m.salvage.append({"p": c + Vector2(100.0, 10.0).rotated(ang) + Vector2(0, 40), "kind": "box", "label": "Black box"})
	for i in range(3):
		m.survivors.append(c + Vector2(-40.0 + 40.0 * i, 80.0).rotated(ang))
	m.rooms.append(Rect2i(r.position - Vector2i(4, 2), r.size + Vector2i(8, 4)))
	for i in range(3):
		m.foes.append({"p": c + Vector2(rng.randf_range(-20, 20) * T, rng.randf_range(-6, 6) * T), "room": 0})
	m.lamps.append(c + Vector2(40, 30))
	m.boss_p = c + Vector2(-6.0 * T, 3.0 * T)
	_path(m, Vector2i(m.pads[0].r.get_center().x, r.end.y), Vector2i(m.pads[0].r.get_center().x, m.pads[0].r.position.y), 2)

static func _orefield(m: Dictionary, site: Dictionary, rng: RandomNumberGenerator):
	var f: Rect2i = m.field
	_ore_nodes(m, f, 22, rng, int(site.get("ore", 5)))
	m.rooms.append(f)
	_prop(m, "vx_struct_beacon", Vector2(f.get_center()) * T + Vector2(0, -8.0 * T), 0.0, 1.0, Vector2(26, 26))
	m.lamps.append(Vector2(f.get_center()) * T + Vector2(0, -8.0 * T))
	for i in range(2):
		m.foes.append({"p": Vector2(f.get_center()) * T + Vector2(rng.randf_range(-30, 30) * T, rng.randf_range(-6, 6) * T), "room": 0})
	m.boss_p = Vector2(f.get_center()) * T
	_path(m, Vector2i(m.pads[0].r.get_center().x, f.end.y), Vector2i(m.pads[0].r.get_center().x, m.pads[0].r.position.y), 2)

## Ore nodes spread over a rectangle: each holds a few loads of one ore.
static func _ore_nodes(m: Dictionary, r: Rect2i, n: int, rng: RandomNumberGenerator, res: int):
	var placed: Array = []
	var tries := 0
	while placed.size() < n and tries < n * 30:
		tries += 1
		var p := Vector2((float(r.position.x) + rng.randf_range(2.0, float(r.size.x) - 2.0)) * T, (float(r.position.y) + rng.randf_range(2.0, float(r.size.y) - 2.0)) * T)
		var ok := true
		for q in placed:
			if q.distance_to(p) < 3.2 * T:
				ok = false
				break
		if not ok:
			continue
		placed.append(p)
		var big := rng.randf() < 0.35
		var units := 40 if big else 24
		m.ore.append({"p": p, "res": res, "n": units, "max": units, "big": big, "v": rng.randi_range(0, 1)})
		var sz := Vector2(34, 22) if big else Vector2(24, 16)
		m.solids.append(Rect2(p - sz * 0.5, sz))

# ----------------------------------------------------------------- edges

static func _edges(m: Dictionary):
	for y in range(H):
		for x in range(W):
			if x < EDGE or x >= W - EDGE or y >= H - EDGE or y < RIDGE + 2:
				m.block[y * W + x] = 1

# ----------------------------------------------------------------- ramps

static func _walk_step(m: Dictionary, a: Vector2i, b: Vector2i) -> bool:
	if blocked_tile(m, b):
		return false
	var ia := a.y * W + a.x
	var ib := b.y * W + b.x
	if m.has("span") and (m.span.has(ia) or m.span.has(ib)):
		if m.span.has(ia) and m.span.has(ib):
			return true
		var on := ia if m.span.has(ia) else ib         # off its end, not over its side
		var off := ib if on == ia else ia
		return int(m.lv[off]) == floori(m.span[on]) and int(m.get("nat", m.nat_pre)[off]) < NAT_GULLY and m.ramp[off] == 0
	var la := int(m.lv[ia])
	var lb := int(m.lv[ib])
	if la == lb and m.ramp[ia] == 0 and m.ramp[ib] == 0:
		return true
	# a ramp joins its low end (level l) to its high end (l + 1)
	var d := b - a
	if m.ramp[ia] != 0:
		var hi := _ramp_dir(int(m.ramp[ia]))
		if d == hi and lb == la + 1:
			return true
		if d == -hi and lb == la:
			return true
		if lb == la and d != hi and d != -hi and m.ramp[ib] == m.ramp[ia]:
			return true
	if m.ramp[ib] != 0:
		var hi2 := _ramp_dir(int(m.ramp[ib]))
		if -d == hi2 and la == lb + 1:
			return true
		if d == hi2 and la == lb:
			return true
	return false

static func _ramp_dir(r: int) -> Vector2i:
	match r:
		1:
			return Vector2i(0, -1)
		2:
			return Vector2i(1, 0)
		3:
			return Vector2i(-1, 0)
	return Vector2i(0, 1)

static func reach(m: Dictionary, from: Vector2i) -> PackedByteArray:
	var seen := PackedByteArray()
	seen.resize(W * H)
	if blocked_tile(m, from):
		return seen
	var q: Array = [from]
	var lv: PackedByteArray = m.lv
	var ramp: PackedByteArray = m.ramp
	var block: PackedByteArray = m.block
	var plain := not m.has("span")
	seen[from.y * W + from.x] = 1
	var head := 0
	while head < q.size():
		var a: Vector2i = q[head]
		var ia := a.y * W + a.x
		head += 1
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var b: Vector2i = a + d
			if b.x < 0 or b.y < 0 or b.x >= W or b.y >= H:
				continue
			var ib := b.y * W + b.x
			if seen[ib] != 0 or block[ib] != 0:
				continue
			if (lv[ia] == lv[ib]) if plain and ramp[ia] == 0 and ramp[ib] == 0 else _walk_step(m, a, b):
				seen[ib] = 1
				q.append(b)
	return seen

## Join every terrace to the landing spot: each round, find the edges
## between reached and unreached ground one level apart, and turn a run of
## three tiles on the low side into a ramp (rising north where it can, as
## those read best from the camera).
static func _ramps(m: Dictionary, rng: RandomNumberGenerator, from := Vector2.ZERO):
	var start := tile_of(from if from != Vector2.ZERO else m.spawn)
	for round_i in range(40 if from == Vector2.ZERO else 90):
		var seen := reach(m, start)
		var cands: Array = []
		for y in range(1, H - 1):
			for x in range(1, W - 1):
				var i := y * W + x
				if m.block[i] != 0 or m.ramp[i] != 0 or m.surf[i] == SURF_PAD or m.surf[i] == SURF_PLAZA:
					continue
				for d in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1)]:
					var j: int = (y + d.y) * W + (x + d.x)
					if m.block[j] != 0 or int(m.lv[j]) != int(m.lv[i]) + 1 or m.ramp[j] != 0:
						continue
					# the ramp's foot must be walkable ground at its own level
					var f: int = (y - d.y) * W + (x - d.x)
					if m.block[f] != 0 or int(m.lv[f]) != int(m.lv[i]) or m.ramp[f] != 0:
						continue
					if (seen[i] == 1) != (seen[j] == 1):
						cands.append([Vector2i(x, y), d, 0 if d.y == -1 else 1])
		if cands.is_empty():
			break
		# prefer north-rising ramps, then any; pick one at random among them
		var best: Array = cands.filter(func(c): return c[2] == 0)
		if best.is_empty():
			best = cands
		var pick: Array = best[rng.randi() % best.size()]
		var t: Vector2i = pick[0]
		var d: Vector2i = pick[1]
		var side := Vector2i(d.y, d.x) if d.x == 0 else Vector2i(0, 1)
		if d.x == 0:
			side = Vector2i(1, 0)
		var code := 1 if d == Vector2i(0, -1) else (2 if d == Vector2i(1, 0) else (3 if d == Vector2i(-1, 0) else 4))
		for k in [-1, 0, 1]:
			var tt: Vector2i = t + side * k
			var ii: int = tt.y * W + tt.x
			var jj: int = (tt.y + d.y) * W + (tt.x + d.x)
			if tt.x < 1 or tt.y < 1 or tt.x >= W - 1 or tt.y >= H - 1:
				continue
			if m.block[ii] != 0 or int(m.lv[ii]) != int(m.lv[t.y * W + t.x]) or int(m.lv[jj]) != int(m.lv[ii]) + 1:
				continue
			m.ramp[ii] = code
			if m.surf[ii] == SURF_GROUND:
				m.surf[ii] = SURF_PATH

# --------------------------------------------------------------- scatter

static func _free(m: Dictionary, p: Vector2, r: float) -> bool:
	var t := tile_of(p)
	if blocked_tile(m, t) and t.y >= RIDGE + 2:
		return false
	var i := idx(t.x, t.y)
	if m.ramp[i] != 0 or m.surf[i] != SURF_GROUND or not level_nat(m, t):
		return false
	for st in m.stamps:
		if Rect2(Vector2(st.r.position) * T, Vector2(st.r.size) * T).grow(r).has_point(p):
			return false
	var box := Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0)
	for s in m.solids + m.get("keep_off", []):
		if s.intersects(box):
			return false
	# keep clear of cliff edges and ramps so nothing hangs over a drop
	var l := int(m.lv[i])
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var j: int = idx(t.x + d.x, t.y + d.y)
		if int(m.lv[j]) != l or m.ramp[j] != 0:
			return false
	return true

## Is a tile clear of the banks of a shelf, gully or outcrop?
static func level_nat(m: Dictionary, t: Vector2i) -> bool:
	if not m.has("nat"):
		return true
	var k: int = m.nat[idx(t.x, t.y)]
	for d in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if m.nat[idx(t.x + d.x, t.y + d.y)] != k or k > NAT_SHELF:
			return false
	return true

static func _scatter(m: Dictionary, site: Dictionary, rng: RandomNumberGenerator):
	if str(m.kind) == "city":
		return              # the city dresses itself (city_gen.gd): no rocks or trees
	var lunar: bool = m.biome == 1
	var kinds: Array
	var style := str(m.get("style", "meadow"))
	if lunar:
		kinds = [["vx_ter_rock_l0", 26.0, 0.30], ["vx_ter_rock_l1", 18.0, 0.35], ["vx_ter_rock_l2", 12.0, 0.35]]
	elif style != "meadow":
		# deserts, ash and ice: boulders and scree, no trees or grass
		kinds = [["vx_ter_boulder_0", 22.0, 0.3], ["vx_ter_boulder_1", 14.0, 0.3], ["vx_ter_rock_l1", 18.0, 0.2], ["vx_ter_rock_l2", 12.0, 0.2]]
	else:
		kinds = [["vx_ter_tree_0", 18.0, 0.18], ["vx_ter_tree_1", 16.0, 0.12], ["vx_ter_boulder_0", 22.0, 0.14], ["vx_ter_boulder_1", 14.0, 0.14],
			["vx_ter_bush", 10.0, 0.2], ["vx_ter_grass", 0.0, 0.22]]
	var n := 260 if not lunar else 150
	var nz := FastNoiseLite.new()
	nz.seed = int(site.get("seed", 1)) + 7
	nz.frequency = 0.05
	for i in range(n):
		var p := Vector2(rng.randf_range(EDGE + 1, W - EDGE - 1) * T, rng.randf_range(2, H - EDGE - 1) * T)
		# clumps: trees and rocks gather where the noise is high
		if nz.get_noise_2d(p.x / T, p.y / T) < -0.1 and rng.randf() < 0.7:
			continue
		var roll := rng.randf()
		var acc := 0.0
		var pick: Array = kinds[0]
		for k in kinds:
			acc += float(k[2])
			if roll <= acc:
				pick = k
				break
		var r := maxf(float(pick[1]) * 0.5, 6.0)
		if not _free(m, p, r + 6.0):
			continue
		var sc := rng.randf_range(0.85, 1.25)
		var solid := Vector2(pick[1], float(pick[1]) * 0.7) * sc if float(pick[1]) > 0.0 else Vector2.ZERO
		_prop(m, str(pick[0]), p, rng.randf() * TAU if not str(pick[0]).begins_with("vx_ter_tree") else rng.randf_range(-0.3, 0.3), sc, solid)
