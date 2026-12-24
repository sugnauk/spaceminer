extends RefCounted
## Street depth for the capital cities: what makes a district read as a deep,
## busy place instead of props on a flat plan. Two halves:
##
##   * static, called by city_gen.gd while the map is built: raised terraces
##     (SURF_DAIS) and grated channels (SURF_CHANNEL) in the deck, buildings
##     fronts composed bay by bay on every terrace wall (awnings, balconies,
##     fire escapes, signs, things trailing over the brink), lines of lights
##     over the walkways, service columns by the stairs, planted lounges, the
##     port's gates, masts and container stacks, the showroom's gantries;
##   * one instance per scene (surface.gd `depth`): cast shadows for
##     everything that stands or hangs (one mesh per map chunk, built once)
##     and what moves: air traffic, parcel drones, river barges, holo fish
##     round the fountain, fans, the holo globe, steam.
##
## Models: art/voxel/pipeline/city_depth.py (vx_cd_*).
## A prop is Gen's [model, p, angle, scale, slot, solid], then optionally
## [6] its sort row and [7] how high it hangs above the ground (world units).

const Gen := preload("res://src/planets/surface_gen.gd")
const ShopDepth := preload("res://src/stations/shop_depth.gd")
const T := 24.0
const SHOP_W := 8               # a walk-in shop's width and the rows its stage takes up (tiles)
const SHOP_STAGE := 2
const V := 1.5
const WALL := 36.0              # one terrace level (Gen.LEVEL_H 24 voxels)
const SUN := Vector2(0.32, 0.5)   # shadow offset per unit of height in the streets
const MAX_H := 60.0
const SHADE := 0.4              # how dark a cast shadow is
const SOFT := 5.0               # its soft edge
const CHUNK := 16

# =================================================================== the map

## Raised terraces and channels by district, in tiles.
const DAISES := {
	"port": [[50, 33, 26, 7], [88, 33, 16, 7], [122, 33, 26, 7], [22, 34, 18, 5], [156, 34, 18, 5]],
	"market": [[18, 68, 14, 5], [77, 67, 11, 6], [102, 68, 14, 5], [14, 95, 12, 3], [106, 95, 12, 3]],
	"show": [[52, 28, 24, 8]]}
const CHANNELS := {
	"port": [[18, 28, 156, 1], [18, 42, 156, 1], [6, 67, 142, 1], [6, 89, 142, 1]],
	"market": [[4, 98, 50, 1], [74, 98, 50, 1]],
	"show": [[8, 23, 112, 1], [10, 42, 108, 1], [54, 61, 20, 1], [10, 80, 108, 1]]}
## The showroom's hulls stand on raised terraces of their own: [half width,
## rows north, rows south] round each display, and round the hero.
const SHOW_ISLE := [5, 3, 3]
const SHOW_HERO := [11, 6, 7]

static func plan(m: Dictionary):
	var d := str(m.district)
	for c in CHANNELS.get(d, []):
		_stamp(m, c, Gen.SURF_CHANNEL)
	if d == "market":
		# every terrace walkway has a channel along its front
		for r: Rect2i in m.streets:
			if r.size.x > 6 and r.end.y < int(m.park.position.y) + 5:
				_stamp(m, [r.position.x + 1, r.end.y, r.size.x - 2, 1], Gen.SURF_CHANNEL)
	if d == "show":
		for c in m.show_spots:
			var e: Array = SHOW_HERO if c == m.show_spots[0] else SHOW_ISLE
			_stamp(m, [c.x - e[0], c.y - e[1], e[0] * 2, e[1] + e[2]], Gen.SURF_DAIS)
	for c in shop_corners(d):
		_stamp(m, [c.x, c.y, SHOP_W, SHOP_STAGE], Gen.SURF_DAIS)
	m.daises = []
	for s in DAISES.get(d, []):
		_stamp(m, s, Gen.SURF_DAIS)
		m.daises.append(Rect2i(s[0], s[1], s[2], s[3]))

## The north-west tile of every walk-in shop in district d.
static func shop_corners(d: String) -> Array:
	var City = load("res://src/planets/city_gen.gd")
	var out: Array = []
	if d == "market":
		for lvl in range(City.CANYON_SHOPS.size()):
			for sh in City.CANYON_SHOPS[lvl]:
				out.append(Vector2i(int(sh[1]), City._canyon_top(lvl, City._seg_of(int(sh[1])))))
	elif d == "show":
		for i in range(City.SHOW_SHOPS.size()):
			out.append(Vector2i(8 + 16 * i, 17))
	return out

## The inside of a walk-in shop at r: its trade's floor with the stage at the
## back (plan() raises the ground there to match) and the trench across the
## entrance, and what hangs overhead. The stations' look (shop_depth.gd).
static func shop_room(m: Dictionary, zone: String, r: Rect2, slot: int):
	var tr: String = ShopDepth.trade(zone)
	var c := r.get_center()
	_prop(m, "vx_sd_room_" + tr, c, Vector2.ZERO, 1.0, slot)
	m.props[-1].append(r.position.y + 0.1)
	m.props[-1].append(ShopDepth.TRENCH_LIFT)
	var food: bool = load("res://src/stations/showroom.gd").FOOD_SHOPS.has(zone)
	var row := r.position.y + (112.0 if food else 20.0)
	_prop(m, "vx_sd_hang_" + tr, Vector2(c.x, row), Vector2.ZERO, 1.0, slot)
	m.props[-1].append(row)
	m.props[-1].append(ShopDepth.HANG_LIFT - (0.0 if food else ShopDepth.STAGE_Z))

static func _stamp(m: Dictionary, r: Array, s: int):
	m.stamps.append({"r": Rect2i(r[0], r[1], r[2], r[3]), "lv": 2, "surf": s})

static func _prop(m: Dictionary, model: String, p: Vector2, solid := Vector2.ZERO, sc := 1.0, slot := 0):
	Gen._prop(m, model, p, 0.0, sc, solid, slot)

## Something fixed z above the ground; row is what it sorts by.
static func _hang(m: Dictionary, model: String, p: Vector2, z: float, row: float, sc := 1.0):
	Gen._prop(m, model, p, 0.0, sc)
	m.props[-1].append(row)
	m.props[-1].append(z)

static func _free(m: Dictionary, r: Rect2) -> bool:
	for s in m.solids:
		if (s as Rect2).intersects(r):
			return false
	for k in m.kiosks:
		if r.grow(20.0).has_point(k.p + Vector2(0, 14)):
			return false
	for st in m.get("shop_stands", []):
		if r.grow(16.0).has_point(st.p):
			return false
	return true

static func _lv(m: Dictionary, x: int, y: int) -> int:
	return int(m.lv[Gen.idx(x, y)])

static func _flat(m: Dictionary, x: int, y: int) -> bool:
	return m.ramp[Gen.idx(x, y)] == 0

static func near_stair(m: Dictionary, x: int, y: int, pad: int) -> bool:
	for sr in m.stairs:
		if (sr as Rect2i).grow(pad).has_point(Vector2i(x, y)):
			return true
	return false

# --------------------------------------------------------------- the walls

const SIGNS := ["vx_cd_sign_bowl", "vx_cd_sign_planet", "vx_cd_sign_bolt", "vx_cd_sign_cup", "vx_cd_sign_arrow", "vx_cd_sign_eye"]
const DRAPES := ["vx_cd_drape", "vx_cd_drape", "vx_cd_drape_v2", "vx_cd_drape_v3"]

## Compose the building fronts along every terrace wall: runs of wall are
## cut into bays, and each bay is one kind of front.
static func walls(m: Dictionary, rng: RandomNumberGenerator):
	for y in range(Gen.RIDGE + 5, Gen.H - 3):
		var x := 4
		while x < Gen.W - 6:
			var x1 := x
			var drop := _lv(m, x, y - 1) - _lv(m, x, y)
			while x1 < Gen.W - 4 and drop > 0 and _lv(m, x1, y - 1) - _lv(m, x1, y) == drop and _flat(m, x1, y) and _flat(m, x1, y - 1) and not near_stair(m, x1, y, 1):
				x1 += 1
			if x1 - x < 3:
				x = maxi(x1, x + 1)
				continue
			var at := float(x) + rng.randf_range(0.2, 0.8)
			var last := -1
			while at + 3.4 < float(x1):
				var kind := rng.randi() % 5
				if kind == last:
					kind = (kind + 1) % 5
				last = kind
				_bay(m, rng, Vector2(at * T, float(y) * T), drop, kind)
				at += rng.randf_range(4.0, 5.2)
			x = x1

## One bay, 3.4 tiles wide, on a wall `drop` levels high whose foot is at a.y.
static func _bay(m: Dictionary, rng: RandomNumberGenerator, a: Vector2, drop: int, kind: int):
	var top := WALL * drop
	var mid := a.x + 1.7 * T
	if not _free(m, Rect2(a.x, a.y + 1.0, 3.4 * T, 16.0)):
		if _free(m, Rect2(mid - 14.0, a.y - 8.0, 28.0, 6.0)):
			_drape(m, rng, Vector2(mid, a.y), top)
		return
	var tall := drop >= 2
	match kind:
		0:      # a shopfront: door and window display under an awning, its sign above
			_prop(m, "vx_city_door", Vector2(mid - 16.0, a.y + 5.0), Vector2(30, 8))
			_prop(m, "vx_int_vending", Vector2(mid + 20.0, a.y + 9.0), Vector2(20, 12))
			_hang(m, "vx_cd_awning" if rng.randf() < 0.5 else "vx_cd_awning_v2", Vector2(mid, a.y + 12.0), 21.0, a.y + 24.0)
			if tall:
				_sign(m, rng, Vector2(mid, a.y), 46.0)
			m.lamps.append(Vector2(mid, a.y + 22.0))
		1:      # homes: balconies one over the other
			if tall:
				_hang(m, "vx_cd_balcony" if rng.randf() < 0.5 else "vx_cd_balcony_v2", Vector2(mid, a.y + 12.0), 33.0, a.y + 24.0)
				if drop >= 3:
					_hang(m, "vx_cd_balcony_v2", Vector2(mid + 8.0, a.y + 12.0), 76.0, a.y + 24.2)
			else:
				_drape(m, rng, Vector2(mid - 14.0, a.y), top)
			_prop(m, "vx_city_pipes_wall", Vector2(mid, a.y + 4.0), Vector2(60, 8))
		2:      # services: coolers, pipes, bins
			_hang(m, "vx_cd_wallac", Vector2(mid - 14.0, a.y + 7.0), 6.0 if not tall else 34.0, a.y + 14.0)
			_prop(m, "vx_city_pipes_wall" if tall else "vx_int_clut_barrels", Vector2(mid + (0.0 if tall else 24.0), a.y + (4.0 if tall else 10.0)), Vector2(60, 8) if tall else Vector2(20, 16))
			if rng.randf() < 0.6:
				_prop(m, "vx_cd_steamer", Vector2(mid + 4.0, a.y + 1.35 * T), Vector2(36, 22))
		3:      # a fire escape over a back door
			if tall:
				_hang(m, "vx_cd_escape", Vector2(mid, a.y + 10.0), 12.0, a.y + 20.0)
				_prop(m, "vx_int_clut_crates", Vector2(mid + 20.0, a.y + 12.0), Vector2(24, 18))
			else:
				_prop(m, "vx_city_door", Vector2(mid, a.y + 5.0), Vector2(30, 8))
				_drape(m, rng, Vector2(mid + 34.0, a.y), top)
			m.lamps.append(Vector2(mid, a.y + 16.0))
		_:      # signs, one large or two staggered up the wall
			_sign(m, rng, Vector2(mid - (12.0 if tall else 0.0), a.y), 2.0 if not tall else 8.0)
			if tall:
				_sign(m, rng, Vector2(mid + 14.0, a.y), 44.0)
			_prop(m, "vx_int_clut_sacks" if rng.randf() < 0.5 else "vx_int_clut_crates", Vector2(mid + 34.0, a.y + 11.0), Vector2(24, 16))
			m.lamps.append(Vector2(mid, a.y + 18.0))
	if tall and rng.randf() < 0.5:
		_drape(m, rng, Vector2(a.x + 6.0, a.y), top)

static func _sign(m: Dictionary, rng: RandomNumberGenerator, p: Vector2, z: float):
	# never the same sign twice in a row
	m.sign_i = (int(m.get("sign_i", 0)) + 1 + rng.randi() % (SIGNS.size() - 1)) % SIGNS.size()
	_hang(m, SIGNS[int(m.sign_i)], p + Vector2(0, 4.0), z, p.y + 9.0)

static func _drape(m: Dictionary, rng: RandomNumberGenerator, p: Vector2, top: float):
	_hang(m, DRAPES[rng.randi() % DRAPES.size()], p + Vector2(0, 3.0), top - 37.0, p.y + 6.0)

## Service columns at the foot of the stairs, taller than the wall behind.
static func columns(m: Dictionary):
	var i := 0
	for sr: Rect2i in m.stairs:
		if sr.size.x < 3:
			continue
		i += 1
		var y := float(sr.position.y) * T + 20.0
		for s in ([-1, 1] if i % 3 == 0 else [1 if i % 2 == 0 else -1]):
			var x := (float(sr.position.x) - 1.1 if s < 0 else float(sr.end.x) + 1.1) * T
			var t := Gen.tile_of(Vector2(x, y))
			if not _flat(m, t.x, t.y) or _lv(m, t.x, t.y - 1) <= _lv(m, t.x, t.y) or not _free(m, Rect2(x - 20.0, y - 18.0, 40.0, 36.0)):
				continue
			_prop(m, "vx_cd_column", Vector2(x, y), Vector2(36, 32))
			m.lamps.append(Vector2(x, y + 20.0))

# ------------------------------------------------------------ over the street

const SPAN := 5.0                # tiles between two poles of a line of lights

## A run of poles from x0 to x1 (tiles) along row y with lights strung
## between them. Breaks where a pole can't stand.
static func lights(m: Dictionary, x0: float, x1: float, y: float, kind := 0):
	var x := x0
	var prev := false
	var n := 0
	while x <= x1:
		var p := Vector2(x, y) * T
		var t := Gen.tile_of(p)
		var ok := _flat(m, t.x, t.y) and not near_stair(m, t.x, t.y, 0) and _free(m, Rect2(p - Vector2(9, 9), Vector2(18, 18)))
		if ok:
			_prop(m, "vx_cd_pole", p, Vector2(14, 14))
			if prev and _lv(m, t.x, t.y) == _lv(m, t.x - int(SPAN), t.y):
				_hang(m, "vx_cd_festoon" if (n / 3 + kind) % 2 == 0 else "vx_cd_festoon_v2", p - Vector2(SPAN * T * 0.5, 0), 35.0, p.y + 1.0)
				m.lamps.append(p - Vector2(SPAN * T * 0.5, -6.0))
		prev = ok
		n += 1
		x += SPAN

# --------------------------------------------------------------- the terraces

## Planted lounges on the raised terraces: beds and trees round the edge,
## places to sit in the middle.
static func lounges(m: Dictionary, rng: RandomNumberGenerator):
	for r: Rect2i in m.daises:
		var a := Vector2(r.position) * T
		var sz := Vector2(r.size) * T
		var deep := r.size.y >= 5
		var n := int(sz.x / 108.0)
		for i in range(n):
			var px := a.x + sz.x * (float(i) + 0.5) / float(n)
			_try(m, "vx_cd_planter" if i % 2 == 0 else "vx_cd_planter_v2", Vector2(px, a.y + 18.0), Vector2(72, 24))
			if i > 0 and deep:
				_try(m, "vx_cd_tree" if (i + r.position.x) % 2 == 0 else "vx_cd_tree_v2", Vector2(a.x + sz.x * float(i) / float(n), a.y + 26.0), Vector2(26, 22))
		for sx in [a.x + 16.0, a.x + sz.x - 16.0]:
			if deep:
				_try(m, "vx_cd_tree" if sx > a.x + 20.0 else "vx_cd_tree_v2", Vector2(sx, a.y + 28.0), Vector2(26, 22))
			_try(m, "vx_cd_bollard", Vector2(sx, a.y + sz.y - 12.0), Vector2(8, 8))
			m.lamps.append(Vector2(sx, a.y + sz.y - 12.0))
		if not deep:
			continue
		var rows := maxi(1, int((sz.y - 60.0) / 62.0))
		var cols := int(sz.x / 128.0)
		for j in range(rows):
			for i in range(cols):
				var c := Vector2(a.x + sz.x * (float(i) + 0.5) / float(cols), a.y + 74.0 + 60.0 * j)
				if _try(m, "vx_cd_seats", c, Vector2(82, 26)) and rng.randf() < 0.4:
					_try(m, "vx_cd_trolley" if str(m.district) == "port" else "vx_int_planter_big", c + Vector2(64, 4), Vector2(38, 20))

static func _try(m: Dictionary, model: String, p: Vector2, solid: Vector2) -> bool:
	if not _free(m, Rect2(p - solid * 0.5 - Vector2(3, 3), solid + Vector2(6, 6))):
		return false
	_prop(m, model, p, solid)
	return true

static func globe(m: Dictionary, p: Vector2):
	_prop(m, "vx_cd_globe_base", p, Vector2(66, 58))
	m.globes = m.get("globes", []) + [p]
	m.lamps.append(p + Vector2(0, 30))

## Street stalls with cooking steam, here and there down a walkway.
static func stalls(m: Dictionary, rng: RandomNumberGenerator, spots: Array):
	for s in spots:
		var p := Vector2(s[0], s[1]) * T
		if _try(m, "vx_cd_stall" if rng.randf() < 0.55 else "vx_cd_stall_v2", p, Vector2(66, 26)):
			m.lamps.append(p + Vector2(0, 24))

# --------------------------------------------------------------- by district

static func port(m: Dictionary, rng: RandomNumberGenerator):
	globe(m, Vector2(96.0, 36.4) * T)
	lounges(m, rng)
	lights(m, 21.0, 171.0, 29.2, 1)
	# service columns down the upper hall, clear of the counters
	for dx in [18.0, 25.0, 38.0, 50.0, 62.0, 74.0]:
		for s in [-1.0, 1.0]:
			if _try(m, "vx_cd_column", Vector2(96.0 + s * dx, 26.0) * T, Vector2(36, 32)):
				m.lamps.append(Vector2(96.0 + s * dx, 27.0) * T)
	# the apron: floodlight masts between the pads, trolleys and cones by them
	for y in [59.0, 81.0]:
		for i in range(6):
			var c := Vector2(10.0 + 22.0 * i + 18.5, y) * T
			if _try(m, "vx_cd_mast", c, Vector2(28, 28)):
				m.lamps.append(c + Vector2(0, 34))
			_try(m, "vx_cd_trolley", c + Vector2(rng.randf_range(-20.0, 20.0), 96.0), Vector2(38, 20))
			_try(m, ["vx_cd_steamer", "vx_int_clut_canisters", "vx_int_clut_barrels"][(i + int(y)) % 3], c + Vector2(rng.randf_range(-24.0, 24.0), -92.0), Vector2(36, 24))
	# the cargo yard: three rows of container stacks with lanes between them
	var cy: Rect2i = m.cargo
	for j in range(3):
		for i in range(20):
			if rng.randf() < 0.3:
				continue
			var p := Vector2(float(cy.position.x) + 4.0 + 7.0 * i + 1.6 * float(j % 2), float(cy.position.y) + 2.8 + 4.7 * j) * T
			_try(m, ["vx_cd_stack", "vx_cd_stack_v2", "vx_cd_stack_v3"][rng.randi() % 3], p, Vector2(84, 38))

## A gate out to the apron: an arch with a sign, walked under.
static func gate(m: Dictionary, p: Vector2):
	_prop(m, "vx_cd_gate", p)
	for s in [-51.0, 51.0]:
		m.solids.append(Rect2(p + Vector2(s - 8.0, -8.0), Vector2(16, 16)))
	m.lamps.append(p + Vector2(0, 16))

static func market(m: Dictionary, rng: RandomNumberGenerator):
	lounges(m, rng)
	var i := 0
	for r: Rect2i in m.streets:
		if r.size.x > 14 and r.end.y < 95:      # the riverside has its own
			lights(m, float(r.position.x) + 2.0, float(r.end.x) - 1.0, float(r.end.y) + 1.4, i)
		i += 1
	lights(m, 6.0, 52.0, 99.4, 0)
	lights(m, 77.0, 123.0, 99.4, 1)
	stalls(m, rng, [[22, 38.4], [44, 40.6], [67, 38.4], [100, 38.4], [14, 55], [66, 53], [90, 56], [118, 55], [30, 85], [66, 87], [88, 85], [120, 85], [44, 73.5], [96, 74], [46, 95.6], [74, 95.6]])

static func show(m: Dictionary, rng: RandomNumberGenerator):
	globe(m, Vector2(64.0, 33.6) * T)
	lounges(m, rng)
	for i in range(7):                    # between the shops, never before a door
		lights(m, 17.5 + 16.0 * i, 22.6 + 16.0 * i, 22.0, i)
	for py in [33.0, 47.0, 61.0]:
		for px in [23.0, 37.0, 91.0, 105.0]:
			_try(m, "vx_cd_planter" if int(px + py) % 4 < 2 else "vx_cd_planter_v2", Vector2(px, py) * T, Vector2(72, 24))
			_try(m, "vx_cd_tree" if int(px) % 4 == 1 else "vx_cd_tree_v2", Vector2(px, py + 3.4) * T, Vector2(26, 22))
			m.lamps.append(Vector2(px, py + 1.6) * T)
	for d in m.displays:
		var p: Vector2 = d.p
		var hero := bool(d.get("hero", false))
		var k := 1.75 if hero else 1.0
		if hero or int(d.i) % 2 == 1:
			var q := p + Vector2(0, -104.0 if hero else -52.0)
			_prop(m, "vx_cd_truss", q, Vector2.ZERO, k)
			for s in [-81.0, 81.0]:
				m.solids.append(Rect2(q + Vector2(s * k - 8.0, -8.0), Vector2(16, 16)))
		_try(m, "vx_cd_spec", p + Vector2(84.0 if not hero else 150.0, 34.0 if not hero else 84.0), Vector2(18, 14))
		if not hero:
			for s in [-1.0, 1.0]:
				_prop(m, "vx_cd_rope", p + Vector2(s * 44.0, 47.0), Vector2(50, 6))

## The low undercity along the camera side: vents, ducts and roof fans.
static func undercity(m: Dictionary, rng: RandomNumberGenerator):
	var y := float(Gen.H - 4) * T
	var x := 4.0
	m.fans = []
	var n := 0
	while x < float(Gen.W) - 5.0:
		var p := Vector2(x * T, y + rng.randf_range(-6.0, 6.0))
		match n % 4:
			0, 2:
				_prop(m, "vx_cd_ducts", p, Vector2(108, 40))
				x += 5.0
			1:
				_prop(m, "vx_cd_fan", p, Vector2(66, 60))
				m.fans.append(p)
				x += 3.6
			_:
				_prop(m, "vx_city_vent", p, Vector2(56, 30))
				x += 3.4
		n += 1

# ================================================================= the scene

## Shadow casters that aren't one block on the ground:
## [centre offset, size, height of the underside, thickness] in world units.
const CAST := {
	"vx_cd_gate": [[Vector2(-51, 0), Vector2(14, 14), 0.0, 66.0], [Vector2(51, 0), Vector2(14, 14), 0.0, 66.0], [Vector2.ZERO, Vector2(114, 12), 62.0, 8.0]],
	"vx_cd_truss": [[Vector2(-81, 0), Vector2(10, 10), 0.0, 70.0], [Vector2(81, 0), Vector2(10, 10), 0.0, 70.0]],
	"vx_cd_tree": [[Vector2.ZERO, Vector2(24, 22), 0.0, 6.0], [Vector2.ZERO, Vector2(42, 38), 34.0, 14.0]],
	"vx_cd_tree_v2": [[Vector2.ZERO, Vector2(24, 22), 0.0, 6.0], [Vector2.ZERO, Vector2(38, 34), 30.0, 14.0]],
	"vx_cd_stall": [[Vector2(0, 2), Vector2(66, 34), 4.0, 38.0]],
	"vx_cd_stall_v2": [[Vector2(0, 2), Vector2(66, 34), 4.0, 38.0]],
	"vx_cd_mast": [[Vector2.ZERO, Vector2(27, 27), 0.0, 6.0], [Vector2.ZERO, Vector2(12, 12), 0.0, 120.0]],
	"vx_cd_pole": [[Vector2.ZERO, Vector2(14, 14), 0.0, 6.0], [Vector2.ZERO, Vector2(5, 5), 0.0, 60.0]],
	"vx_city_neonpost": [[Vector2.ZERO, Vector2(5, 5), 0.0, 50.0]],
	"vx_city_sign_v": [[Vector2.ZERO, Vector2(12, 6), 0.0, 60.0]],
	"vx_city_billboard": [[Vector2.ZERO, Vector2(50, 6), 46.0, 14.0], [Vector2.ZERO, Vector2(12, 10), 0.0, 40.0]],
	"vx_city_departures": [[Vector2.ZERO, Vector2(118, 8), 33.0, 26.0]],
	"vx_city_canopy": [[Vector2.ZERO, Vector2(144, 34), 44.0, 6.0]],
	"vx_cd_festoon": [], "vx_cd_festoon_v2": [], "vx_city_shop_shell": [],
	"vx_we_wash_a": [[Vector2.ZERO, Vector2(94, 4), 10.0, 18.0]], "vx_we_wash_b": [[Vector2.ZERO, Vector2(94, 4), 10.0, 18.0]],
	"vx_we_leak": [], "vx_we_spout": [], "vx_we_vent": [], "vx_we_drip": [], "vx_we_puddle": [], "vx_we_puddle_v2": [], "vx_we_rail_a": [], "vx_we_rail_b": [],
	"vx_sd_room_timber": [], "vx_sd_room_tile": [], "vx_sd_room_steel": [], "vx_sd_room_works": [], "vx_sd_room_stone": [], "vx_sd_room_office": [],
	"vx_sd_hang_timber": [], "vx_sd_hang_tile": [], "vx_sd_hang_steel": [], "vx_sd_hang_works": [], "vx_sd_hang_stone": [], "vx_sd_hang_office": [], "vx_city_rail": [], "vx_city_rail_y": [], "vx_city_rail_y_side": [],
	"vx_city_train": [], "vx_city_train_nose": [], "vx_city_railend": [], "vx_int_shopfront_low": [], "vx_cd_drape": [], "vx_cd_drape_v2": [], "vx_cd_drape_v3": []}

const CARS := ["vx_cd_car", "vx_cd_car_v2", "vx_cd_car_v3"]
## Air traffic lanes: [row (tiles), height over the deck, direction, speed].
const LANES := {
	"port": [[27.0, 128.0, 1, 150.0], [44.0, 150.0, -1, 170.0], [94.0, 120.0, 1, 140.0]],
	"market": [[27.0, 118.0, 1, 130.0], [59.0, 140.0, -1, 150.0], [89.0, 120.0, 1, 125.0]],
	"show": [[26.0, 130.0, 1, 140.0], [44.0, 150.0, -1, 160.0], [83.0, 120.0, 1, 130.0]],
	"": [[27.0, 128.0, 1, 150.0], [44.0, 150.0, -1, 170.0], [94.0, 120.0, 1, 140.0], [126.0, 128.0, -1, 155.0]]}     # the whole city
const LANE_CARS := 2
const LANE_CARS_CITY := 6
const DRONES := 3
const DRONES_CITY := 9
const BARGE_ROW := 106.5
const BARGES := 2
const FISH := 3

var sc                            # the surface scene (surface.gd)
var sun := SUN                    # shadow offset per unit of height, here
var node: Node2D                  # holds one CanvasItem per map chunk
var steam: Array = []             # where steam rises: [point, height, strength]
var chans: Array = []             # channels, world rects
var chunks_n := 0

var wear = null                   # the street sweepers (city_wear.gd)
var whole := false                # all three districts at once (city_form.gd)
var cars := LANE_CARS
var drones := DRONES
var fountain: Vector2             # what the holo fish swim round
var fishy := false
var run_x := Vector2.ZERO         # the barges' stretch of river, world units: in from, and turning south at (0: straight through)

func _init(scene):
	sc = scene
	whole = bool(sc.map.get("whole", false))
	if whole:
		wear = load("res://src/planets/city_wear.gd").new(sc)
	fishy = sc.map.has("fountain")
	if fishy:
		fountain = sc.map.fountain
	if whole:
		cars = LANE_CARS_CITY
		drones = DRONES_CITY
		var ar: Array = sc.map.areas
		for i in range(3):
			if str(ar[i].d) == "market":
				var r: Rect2i = ar[i].r
				run_x = Vector2(0.0, float(r.end.x + 4) * T) if i == 0 else Vector2(Gen.W * T, float(r.position.x - 4) * T)
	node = Node2D.new()

## Build the fixed shadows once the scene's props are placed.
func build():
	var by := {}
	for pr in sc.props:
		_cast_prop(by, pr)
		if pr[0] == "vx_cd_steamer":
			steam.append([pr[1], 14.0, 1.0])
		elif pr[0] == "vx_cd_stall":
			steam.append([pr[1] + Vector2(-20, 8), 26.0, 0.55])
		elif pr[0] == "vx_city_vent":
			steam.append([pr[1], 16.0, 0.8])
		elif pr[0] == "vx_city_foodcart":
			steam.append([pr[1] + Vector2(-7, 0), 24.0, 0.5])
	steam.append_array(sc.map.get("steam", []))
	for st in sc.stands:
		_cast(by, st.p, (st.solid as Rect2).size, 0.0, 22.0)
	_cast_walls(by)
	if sc.flora != null:
		sc.flora.cast(self, by)
	for c in by:
		var ci := Node2D.new()
		var b: Array = by[c]
		ci.draw.connect(func(): RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), b[2], b[0], b[1]))
		node.add_child(ci)
		chunks_n += 1
	for s in sc.map.stamps:
		if int(s.surf) == Gen.SURF_CHANNEL:
			chans.append(Rect2(Vector2(s.r.position) * T, Vector2(s.r.size) * T))

func _cast_prop(by: Dictionary, pr: Array):
	var nm: String = pr[0]
	var z: float = pr[7] if pr.size() > 7 else 0.0
	var k: float = pr[3]
	if load("res://src/planets/flora.gd").shade_of(self, by, nm, pr[1], k, z):
		return
	if CAST.has(nm):
		for c in CAST[nm]:
			_cast(by, pr[1] + (c[0] as Vector2) * k, (c[1] as Vector2) * k, z + float(c[2]) * k, float(c[3]) * k)
		return
	var s = sc.vox.sprite(nm)
	if s == null or s.get("clear", false) or nm.begins_with("vx_ad#poster") or nm.begins_with("vx_we_lit"):      # paint and paper throw none
		return
	var foot := Vector2(float(s.w) - 2.0, float(s.h) - 2.0) * V * k * float(s.get("fine", 1.0)) * 0.86
	if pr[5] != Vector2.ZERO:
		foot = foot.min((pr[5] as Vector2) * 1.1)
	_cast(by, pr[1], foot, z, float(s.get("depth", 16)) * V * k * float(s.get("fine", 1.0)) * 0.9)

const SQUARE: PackedVector2Array = [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]

## A block of this size, z0 over the ground at p and h tall, throws a soft
## shadow down-right on the ground it stands on (cut short at a brink).
## leafy: a crown or trunk, round where a building's is square.
func _cast(by: Dictionary, p: Vector2, size: Vector2, z0: float, h: float, leafy := false):
	var a: Vector2 = sun * minf(z0, MAX_H)
	var b: Vector2 = sun * minf(z0 + h, MAX_H)
	var half := size * 0.5
	var lv: float = floorf(sc.elev(p) + 0.01)
	for k in range(6):
		var q := p + b + Vector2(0, half.y)
		if absf(sc.elev(q) - lv) < 0.3:
			break
		b = a.lerp(b, 0.8 - 0.1 * k)
	if z0 <= 0.0:
		a = Vector2.ZERO
	var pts := PackedVector2Array()
	var foot := SQUARE
	if leafy:
		foot = PackedVector2Array()
		for i in range(12):                  # a little out of true, no two alike
			foot.append(Vector2.from_angle(TAU * i / 12.0) * (1.08 + 0.1 * sin(i * 2.4 + p.x * 0.7 + p.y)))
	for c in foot:
		pts.append(half * c + a)
		pts.append(half * c * 0.92 + b)
	var hull := Geometry2D.convex_hull(pts)
	hull.remove_at(hull.size() - 1)
	_poly(by, p - Vector2(0, sc.ground_lift(p) * sc.vox.view_tan), hull, SHADE * (0.7 if z0 > 0.0 else 1.0))

## A convex shape with a soft edge, into its chunk's mesh.
func _poly(by: Dictionary, at: Vector2, hull: PackedVector2Array, dark: float):
	var n := hull.size()
	if n < 3:
		return
	var b := _bucket(by, at)
	var i0: int = b[0].size()
	var mid := Vector2.ZERO
	for q in hull:
		mid += q / float(n)
	for i in range(n):
		var out := (hull[i] - mid).normalized() * SOFT
		b[0].append(at + hull[i] - out * 0.4)
		b[1].append(Color(0.01, 0.0, 0.03, dark))
		b[0].append(at + hull[i] + out)
		b[1].append(Color(0.01, 0.0, 0.03, 0.0))
	for i in range(n):
		var j := (i + 1) % n
		if i >= 2:
			b[2].append_array(PackedInt32Array([i0, i0 + (i - 1) * 2, i0 + i * 2]))
		b[2].append_array(PackedInt32Array([i0 + i * 2, i0 + i * 2 + 1, i0 + j * 2 + 1, i0 + i * 2, i0 + j * 2 + 1, i0 + j * 2]))

func _bucket(by: Dictionary, at: Vector2) -> Array:
	var c := Vector2i(floori(at.x / (CHUNK * T)), floori(at.y / (CHUNK * T)))
	if not by.has(c):
		by[c] = [PackedVector2Array(), PackedColorArray(), PackedInt32Array()]
	return by[c]

func _quad(by: Dictionary, pts: Array, cols: Array):
	var b := _bucket(by, pts[0])
	var i0: int = b[0].size()
	for i in range(4):
		b[0].append(pts[i])
		b[1].append(Color(0.01, 0.0, 0.03, cols[i]))
	b[2].append_array(PackedInt32Array([i0, i0 + 1, i0 + 2, i0, i0 + 2, i0 + 3]))

## Every terrace wall and raised edge shades the ground at its foot.
func _cast_walls(by: Dictionary):
	var m: Dictionary = sc.map
	var vt: float = sc.vox.view_tan
	for y in range(Gen.RIDGE + 3, Gen.H - 1):
		for x in range(1, Gen.W - 1):
			var i: int = y * Gen.W + x
			if m.ramp[i] != 0:
				continue
			var l := int(m.lv[i])
			var o := Vector2(x, y) * T - Vector2(0, sc.ground_lift((Vector2(x, y) + Vector2(0.5, 0.5)) * T) * vt)
			var up := int(m.lv[i - Gen.W]) - l
			if up > 0 and m.ramp[i - Gen.W] == 0:
				var d := 13.0 + 8.0 * mini(up, 3)
				_quad(by, [o, o + Vector2(T, 0), o + Vector2(T, d), o + Vector2(0, d)], [0.5, 0.5, 0.0, 0.0])
			elif m.surf[i - Gen.W] == Gen.SURF_DAIS and m.surf[i] != Gen.SURF_DAIS and up == 0:
				_quad(by, [o, o + Vector2(T, 0), o + Vector2(T, 9), o + Vector2(0, 9)], [0.45, 0.45, 0.0, 0.0])
			var left := int(m.lv[i - 1]) - l
			if left > 0 and m.ramp[i - 1] == 0:
				var w := 10.0 + 5.0 * mini(left, 3)
				_quad(by, [o, o + Vector2(w, 0), o + Vector2(w, T), o + Vector2(0, T)], [0.42, 0.0, 0.0, 0.42])

# ----------------------------------------------------------------- moving

func _lane_pos(li: int, k: int) -> Array:
	var ln: Array = LANES[str(sc.map.get("district", ""))][li]
	var run: float = Gen.W * T + 900.0
	var u := fposmod(sc.t * float(ln[3]) + (float(k) + 0.37 * li) * run / cars + sin(sc.t * 0.21 + k * 2.0) * 30.0, run) - 450.0
	return [Vector2(u if int(ln[2]) > 0 else Gen.W * T - u, float(ln[0]) * T), float(ln[1]) + sin(sc.t * 0.9 + k * 1.7 + li) * 3.0, int(ln[2])]

func _drone_pos(i: int) -> Array:
	var w: float = Gen.W * T
	var h: float = Gen.H * T
	var tt: float = sc.t * 0.035 + i * 2.1
	var p := Vector2(w * (0.5 + 0.42 * sin(tt * 1.3 + i)), h * (0.55 + 0.3 * sin(tt * 2.1 + i * 1.7)))
	var v := Vector2(w * 0.42 * 1.3 * cos(tt * 1.3 + i), h * 0.3 * 2.1 * cos(tt * 2.1 + i * 1.7))
	return [p, 96.0 + sin(sc.t * 1.6 + i * 2.0) * 3.0, v.angle()]

func _barge_pos(i: int) -> Vector2:
	if whole:                 # in from the country, along the promenade, then south out of the city
		var a: float = absf(run_x.y - run_x.x)
		var b: float = Gen.H * T - BARGE_ROW * T
		var u := fposmod(sc.t * 17.0 + i * (a + b) / BARGES + a * 0.55, a + b)
		return Vector2(move_toward(run_x.x, run_x.y, u), BARGE_ROW * T) if u < a else Vector2(run_x.y, BARGE_ROW * T + u - a)
	var run: float = Gen.W * T + 700.0
	return Vector2(fposmod(sc.t * 17.0 + i * run / BARGES + 900.0, run) - 350.0, BARGE_ROW * T)

func _barge_yaw(b: Vector2) -> float:
	if not whole:
		return 0.0
	return PI * 0.5 if b.y > BARGE_ROW * T else (0.0 if run_x.y > run_x.x else PI)

## Nothing sails on ice or lava, nor under the bridges' decks.
func _afloat(b: Vector2) -> bool:
	if whole and not sc.map.has("river"):
		return false
	return not whole or (int(sc.map.get("liquid", 1)) != 5 and int(sc.map.surf[Gen.idx(int(b.x / T), int(b.y / T))]) == 7)

func _fish_pos(i: int) -> Array:
	var a: float = sc.t * 0.42 + i * TAU / FISH
	var r := 84.0 + 14.0 * sin(sc.t * 0.7 + i * 2.0)
	var p: Vector2 = fountain + Vector2(cos(a) * r, sin(a) * r * 0.8)
	return [p, 62.0 + 9.0 * sin(sc.t * 0.8 + i * 2.4), atan2(cos(a) * 0.8, -sin(a))]

## Height over the zero plane the traffic keeps: it doesn't follow the steps.
func _deck_z(row: float) -> float:
	return sc.ground_lift(Vector2(Gen.W * T * 0.5, row * T))

func draw(v):
	if wear != null:
		wear.draw(v)
	for li in range((LANES[str(sc.map.get("district", ""))] as Array).size()):
		var gz := _deck_z(float(LANES[str(sc.map.get("district", ""))][li][0]))
		for k in range(cars):
			var c := _lane_pos(li, k)
			var z: float = gz + float(c[1])
			var at: Vector2 = c[0] - Vector2(0, z * v.view_tan)
			if sc.visible_at(at, 50.0):
				v.put(CARS[(li + k) % 3], c[0], 0.0 if int(c[2]) > 0 else PI, 1.5, Color(0, 0, 0, 1), z, c[0].y + 160.0)
	for i in range(drones):
		var d := _drone_pos(i)
		var gl: float = _deck_z(0.45 * Gen.H)
		if sc.visible_at(d[0] - Vector2(0, (gl + d[1]) * v.view_tan), 40.0):
			v.put("vx_cd_drone", d[0], d[2], 0.9, Color(0, 0, 0, 1), gl + d[1], d[0].y + 110.0)
	for p in sc.map.get("fans", []):
		if sc.visible_at(p, 50.0):
			v.put("vx_cd_fan_blades", p, fposmod(sc.t * 2.6 + p.x, TAU), 1.0, Color(0, 0, 0, 1), sc.ground_lift(p) + 5.0, p.y + 0.5)
	for p in sc.map.get("globes", []):
		if sc.visible_at(p, 90.0):
			v.put("vx_cd_globe", p, fposmod(sc.t * 0.35, TAU), 1.0, Color(0, 0, 0, 1), sc.ground_lift(p) + 26.0 + sin(sc.t * 0.8) * 1.5, p.y + 0.5)
	if fishy:
		for i in range(BARGES):
			var b := _barge_pos(i)
			if sc.visible_at(b, 120.0) and _afloat(b):
				v.put("vx_cd_barge", b, _barge_yaw(b), 1.25, Color(0, 0, 0, 1), 1.0 + sin(sc.t * 0.9 + i) * 0.6, b.y)
		for i in range(FISH):
			var f := _fish_pos(i)
			if sc.visible_at(f[0], 70.0):
				v.put("vx_cd_koi_" + str(int(sc.t * 5.0 + i) % 4), f[0], f[2], 0.9, Color(0, 0, 0, 1), sc.ground_lift(f[0]) + f[1], f[0].y + 34.0)

## Under the voxels: moving shadows, light sliding along the channels, wakes.
func shade(ci: CanvasItem):
	var vt: float = sc.vox.view_tan
	var tex: Texture2D = sc.blob()
	for li in range((LANES[str(sc.map.get("district", ""))] as Array).size()):
		for k in range(cars):
			_drop(ci, tex, _lane_pos(li, k)[0] + sun * 70.0, Vector2(38, 20), 0.95)
	for i in range(drones):
		_drop(ci, tex, _drone_pos(i)[0] + sun * 50.0, Vector2(20, 14), 0.8)
	for i in range(chans.size()):
		var r: Rect2 = chans[i]
		var col := Color(0.35, 0.95, 1.0) if i % 2 == 0 else Color(1.0, 0.45, 0.85)
		var n := maxi(1, int(r.size.x / 700.0))
		for k in range(n):
			var u := fposmod(sc.t * 40.0 / r.size.x + float(k) / n, 1.0)
			var p := Vector2(r.position.x + r.size.x * u, r.get_center().y)
			if sc.visible_at(p, 70.0):
				p.y -= sc.ground_lift(p) * vt
				ci.draw_texture_rect(_glow(), Rect2(p - Vector2(56, 13), Vector2(112, 26)), false, Color(col.r, col.g, col.b, 0.3 * sin(u * PI)))
	if not fishy:
		return
	for i in range(BARGES):
		var b := _barge_pos(i)
		if sc.visible_at(b, 200.0) and _afloat(b) and _barge_yaw(b) == 0.0:
			ci.draw_texture_rect(tex, Rect2(b - Vector2(100, 24), Vector2(214, 72)), false, Color(1, 1, 1, 1))
			for s in [-1.0, 1.0]:
				for k in range(3):
					var x0: float = b.x - 60.0 - k * 34.0
					ci.draw_line(Vector2(x0, b.y + s * (24.0 + k * 7.0)), Vector2(x0 - 30.0, b.y + s * (30.0 + k * 7.0)), Color(0.6, 0.85, 1.0, 0.3 - k * 0.08), 1.6)

func _drop(ci: CanvasItem, tex: Texture2D, p: Vector2, r: Vector2, a: float):
	if sc.visible_at(p, 60.0):
		var c := p - Vector2(0, sc.ground_lift(p) * sc.vox.view_tan)
		ci.draw_texture_rect(tex, Rect2(c - r, r * 2.0), false, Color(1, 1, 1, a))

## A soft white spot, tinted by whoever draws it.
var _glow_tex: GradientTexture2D
func _glow() -> Texture2D:
	if _glow_tex == null:
		_glow_tex = GradientTexture2D.new()
		_glow_tex.fill = GradientTexture2D.FILL_RADIAL
		_glow_tex.fill_from = Vector2(0.5, 0.5)
		_glow_tex.fill_to = Vector2(1.0, 0.5)
		_glow_tex.width = 64
		_glow_tex.height = 64
		var gr := Gradient.new()
		gr.set_color(0, Color(1, 1, 1, 1))
		gr.set_color(1, Color(1, 1, 1, 0))
		_glow_tex.gradient = gr
	return _glow_tex

## Over the voxels: steam from the street vents, split pipes and the cooking
## stalls: [where, height, how thick, colour if not steam's own].
func fx(ci: CanvasItem, vt: float):
	for s in steam:
		var p: Vector2 = s[0]
		if not sc.visible_at(p, 60.0):
			continue
		var gz: float = sc.ground_lift(p) + float(s[1])
		for k in range(5):
			var u := fposmod(sc.t * 0.22 + k * 0.2 + p.x * 0.013, 1.0)
			var r := (7.0 + 20.0 * u) * (0.6 + 0.4 * float(s[2]))
			var q := p + Vector2(sin(u * 4.0 + k * 1.9 + p.y) * 7.0 + u * 9.0, -(gz + u * 58.0) * vt)
			ci.draw_texture_rect(_glow(), Rect2(q - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(s[3] if s.size() > 3 else Color(0.78, 0.74, 0.88), 0.2 * float(s[2]) * sin(u * PI)))
