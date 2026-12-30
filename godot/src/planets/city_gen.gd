extends RefCounted
## The districts of the capital cities (v0.94, capitals.gd), all on neon-lit
## metal deck (terrain_gen.gdshader `deck`) under a wall of megatowers. Each is
## laid out here on its own ground; city_form.gd joins the three into one
## walkable city with a shape that fits its world:
##
##   * port     the spaceport, where you land: a bigger map (PORT_W x PORT_H)
##              with a grand terminal hall (departures board, tower desk,
##              service counters, lounge and cafe), eight gates to the apron,
##              12 S/M pads and 2 large pads, taxiways,
##              ships landing and taking off (surface.gd
##              traffic), a cargo yard and the fuel depot;
##   * market   the Market Plaza: every kind of shop as an open walk-in unit
##              (the stations' shop style) in two rows round a park with a
##              holo fountain, monuments, glow trees and food carts;
##   * show     the Grand Ship Showroom: the maker's hulls on lit rings round
##              a hero hull, the ship-upgrade shops along the back, the sales
##              desk and the doors to the Ship Sales Hall.
##
## Each district has a mag-train platform along the back; its kiosks
## (sf_train, "to") ride to the other two (surface.gd _ride). The district is
## site.district; site.joined marks one built as part of the whole city.
## Static, called from surface_gen.gd with the map being built.

const Gen := preload("res://src/planets/surface_gen.gd")
const Boxes := preload("res://src/planets/boxes.gd")
const Depth := preload("res://src/planets/city_depth.gd")      # terraces, channels, walls, lights
const T := 24.0
const PORT_W := 192
const PORT_H := 128
const DISTRICTS := ["port", "market", "show"]
const NAMES := {"port": "Spaceport", "market": "Market Plaza", "show": "Ship Showroom", "food": "Food Street"}

## What a district is called in this city.
static func name_of(m: Dictionary, d: String) -> String:
	return str(m.get("names", {}).get(d, NAMES.get(d, "next stop")))

## Shops by district (shop_items.gd ZONES ids), west to east.
const MARKET_A := ["cafe", "noodles", "grill", "bar", "food2", "rations", "barber", "threads", "helmets"]
const MARKET_B := ["armour", "guns", "pharmacy", "law", "bots", "decor", "modules", "haulers"]
const SHOW_SHOPS := ["outfit", "outfit2", "paint", "systems", "ordnance", "gear", "fleet"]
const SHOP_W := 8
const SHOP_D := 5
const TOWERS := ["vx_city_tower_0", "vx_city_tower_1", "vx_city_tower_2", "vx_city_tower_3", "vx_city_tower_4", "vx_city_tower_5", "vx_city_tower_6", "vx_city_tower_7"]
const FEW := 4                    # of them a city has: its own skyline, and less to load
## Neon posts' light colour comes from the scene look; these are the ad colours.

static func district(site: Dictionary) -> String:
	var d := str(site.get("district", "port"))
	return d if DISTRICTS.has(d) else "port"

static func dims(site: Dictionary) -> Vector2i:
	match district(site):
		"port":
			return Vector2i(PORT_W, PORT_H)
		"market":
			return Vector2i(Gen.MAP_W, CANYON_H)
	return Vector2i(Gen.MAP_W, Gen.MAP_H)

static func plan(m: Dictionary, site: Dictionary):
	var d := district(site)
	m.district = d
	m.keepers = []
	var W: int = Gen.W
	var H: int = Gen.H
	_stamp(m, Rect2i(3, Gen.RIDGE + 2, W - 6, H - Gen.RIDGE - 5), Gen.SURF_GROUND)
	m.platform = Rect2i(W / 2 - 16, 12, 32, 4)
	_stamp(m, m.platform, Gen.SURF_PLAZA)
	match d:
		"port":
			m.hall = Rect2i(14, 17, W - 28, 28)
			m.plaza = m.hall
			m.concourse = m.hall
			_stamp(m, m.hall, Gen.SURF_PLAZA)
			for y in [47, 69, 91]:
				_stamp(m, Rect2i(5, y, 144, 3), Gen.SURF_PATH)
			_stamp(m, Rect2i(148, 47, 3, 56), Gen.SURF_PATH)
			var n := 1
			for row in [51, 73]:
				for i in range(6):
					var r := Rect2i(10 + 22 * i, row, Gen.PAD, Gen.PAD)
					_stamp(m, r, Gen.SURF_PAD)
					m.pads.append({"r": r, "c": Vector2(r.get_center()) * T, "size": Gen.PAD, "n": n, "big": false})
					n += 1
			for row in [48, 75]:
				var rl := Rect2i(154, row, Gen.PAD_L, Gen.PAD_L)
				_stamp(m, rl, Gen.SURF_PAD)
				m.pads.append({"r": rl, "c": Vector2(rl.get_center()) * T, "size": Gen.PAD_L, "n": n, "big": true})
				n += 1
			m.cargo = Rect2i(6, 97, 140, 15)
		"market":
			# the river canyon: five terraces stepping down to a river
			var walks: Array = []
			for lvl in range(6):
				for sg in range(SEGS.size()):
					var top := _canyon_top(lvl, sg)
					walks.append(Rect2i(int(SEGS[sg][0]) + 1, top + SHOP_D, int(SEGS[sg][1]) - int(SEGS[sg][0]) - 2, 4))
			m.streets = walks
			m.park = Rect2i(55, 62, 18, 14)
			m.plaza = m.park
			m.river = Rect2i(0, RIVER_Y, W, RIVER_D)
			m.promenade = Rect2i(2, 96, W - 4, RIVER_Y - 96)
			_stamp(m, m.park, Gen.SURF_PLAZA)
			_stamp(m, m.promenade, Gen.SURF_PLAZA)
			_stamp(m, m.river, SURF_RIVER)
			m.jetty = Rect2i(56, RIVER_Y, 16, 4)
			_stamp(m, m.jetty, Gen.SURF_PLAZA)
		"show":
			m.showroom = Rect2i(6, 24, W - 12, 58)
			m.plaza = m.showroom
			m.show_spots = show_spots()
			_stamp(m, Rect2i(6, 17, W - 12, 7), Gen.SURF_PLAZA)
			_stamp(m, m.showroom, Gen.SURF_FIELD)
	Depth.plan(m)

## Terraces: each district steps down towards the camera in straight
## walls (y: the first row of the lower level), with stairs cut through
## them. LEVELS: [[first row, level]...]; STAIRS: [[wall row, x, width]...].
const LEVELS := {"port": [[0, 5], [17, 4], [30, 3], [46, 1], [113, 0]], "market": [[0, 5], [29, 3], [41, 2], [75, 0]], "show": [[0, 5], [24, 3], [41, 2], [84, 0]]}
const STAIRS := {
	"port": [[17, 84, 5], [17, 103, 5], [30, 30, 4], [30, 70, 4], [30, 94, 4], [30, 118, 4], [30, 158, 4], [46, 20, 4], [46, 40, 4], [46, 61, 4], [46, 81, 4], [46, 102, 4], [46, 122, 4], [46, 143, 4], [46, 163, 4], [113, 40, 4], [113, 120, 4]],
	"market": [[29, 16, 4], [29, 43, 4], [29, 81, 4], [29, 108, 4], [41, 30, 4], [41, 62, 4], [41, 94, 4], [75, 30, 4], [75, 62, 4], [75, 94, 4]],
	"show": [[24, 18, 4], [24, 50, 4], [24, 74, 4], [24, 106, 4], [41, 22, 4], [41, 50, 4], [41, 74, 4], [41, 104, 4], [84, 30, 4], [84, 94, 4]]}

## The market canyon (v0.94 river canyon): five terraces stepping down from
## the mag-train to a river, each a run of segments whose walls jog north
## and south so the terraces read as stacked platforms, not one straight
## step. BOUNDS[k][s]: first row of level 4-k in segment s. Stairs are
## [x, y, w, h, dir]: tiles on the low side of a wall that rise towards dir
## (1 north, 2 east, 3 west), so a flight can run straight down a wall or
## sideways along a jog.
const CANYON_H := 118
const SURF_RIVER := 7
const RIVER_Y := 101
const RIVER_D := 10
const SEGS := [[0, 30], [30, 54], [54, 74], [74, 98], [98, 128]]
const BOUNDS := [[28, 31, 29, 31, 28], [44, 46, 43, 46, 44], [60, 61, 57, 61, 60], [76, 76, 78, 76, 76], [90, 91, 92, 91, 90]]
const CANYON_STAIRS := [
	[60, 29, 8, 1, 1], [22, 28, 3, 1, 1], [29, 28, 1, 3, 2], [98, 28, 1, 3, 3],
	[12, 44, 5, 1, 1], [66, 43, 3, 1, 1], [102, 44, 4, 1, 1], [73, 43, 1, 3, 2],
	[59, 57, 10, 1, 1], [86, 61, 3, 1, 1], [24, 60, 4, 1, 1],
	[34, 76, 4, 1, 1], [104, 76, 6, 1, 1], [53, 76, 1, 2, 2], [74, 76, 1, 2, 3],
	[18, 90, 5, 1, 1], [62, 92, 4, 1, 1], [112, 90, 3, 1, 1], [48, 91, 6, 1, 1]]
## Shops by level, top (the train) down to the riverside: [zone, x].
const CANYON_SHOPS := [
	[["threads", 6], ["helmets", 20], ["barber", 102]],
	[["armour", 6], ["guns", 86], ["law", 110]],
	[["bots", 36], ["modules", 80], ["haulers", 114]],
	[["pharmacy", 8], ["decor", 38], ["rations", 110]],
	[["grill", 14], ["food2", 60], ["bar", 84]],
	[["cafe", 34], ["noodles", 82]]]

static func _seg_of(x: int) -> int:
	for i in range(SEGS.size()):
		if x < int(SEGS[i][1]):
			return i
	return SEGS.size() - 1

## First row of level (5 - lvl) in segment sg: the shops' back wall.
static func _canyon_top(lvl: int, sg: int) -> int:
	return 17 if lvl == 0 else int(BOUNDS[lvl - 1][sg])

static func canyon_level(x: int, y: int) -> int:
	var sg := _seg_of(x)
	var l := 5
	for b in BOUNDS:
		if y >= int(b[sg]):
			l -= 1
	return l

static func level_of(d: String, y: int) -> int:
	var lv := 0
	for b in LEVELS.get(d, LEVELS.port):
		if y >= int(b[0]):
			lv = int(b[1])
	return lv

static func levels(m: Dictionary):
	var W: int = Gen.W
	var H: int = Gen.H
	var d := str(m.get("district", "port"))
	m.walls = []
	m.stairs = []
	if d == "market":
		for y in range(H):
			for x in range(W):
				m.lv[y * W + x] = canyon_level(x, y)
		for st in CANYON_STAIRS:
			var dir := int(st[4])
			var step := Vector2i(0, -1) if dir == 1 else (Vector2i(1, 0) if dir == 2 else Vector2i(-1, 0))
			for yy in range(int(st[1]), int(st[1]) + int(st[3])):
				for xx in range(int(st[0]), int(st[0]) + int(st[2])):
					var hi := Vector2i(xx, yy) + step
					if canyon_level(hi.x, hi.y) == canyon_level(xx, yy) + 1:
						m.ramp[yy * W + xx] = dir
					else:
						push_warning("city canyon: stair tile %d,%d has no wall to climb" % [xx, yy])
			m.stairs.append(Rect2i(int(st[0]), int(st[1]), int(st[2]), int(st[3])))
		return
	for y in range(H):
		var l := level_of(d, y)
		for x in range(W):
			m.lv[y * W + x] = l
	for st in STAIRS.get(d, []):
		var yw := int(st[0])
		var hi := level_of(d, yw - 1)
		var lo := level_of(d, yw)
		var drop := hi - lo
		for k in range(drop):
			for x in range(int(st[1]), int(st[1]) + int(st[2])):
				var i := (yw + k) * W + x
				m.lv[i] = hi - 1 - k
				m.ramp[i] = 1
		m.stairs.append(Rect2i(int(st[1]), yw, int(st[2]), drop))
	var rows := {}
	for b in LEVELS.get(d, []):
		if int(b[0]) > 0:
			rows[int(b[0])] = true
	for yw in rows:
		m.walls.append(int(yw))

static func _stamp(m: Dictionary, r: Rect2i, s: int):
	m.stamps.append({"r": r, "lv": 2, "surf": s})

static func content(m: Dictionary, site: Dictionary, rng: RandomNumberGenerator):
	_skyline(m, rng)
	_platform(m, site)
	match str(m.district):
		"port":
			_port(m, site, rng)
		"market":
			_market(m, site, rng)
		"show":
			_show(m, site, rng)
	if not m.joined:
		Depth.undercity(m, rng)
	_dress_walls(m, rng)
	_fill(m, rng)
	m.focus_city = true

# ------------------------------------------------------------ shared parts

static func _prop(m: Dictionary, model: String, p: Vector2, sc := 1.0, solid := Vector2.ZERO, ang := 0.0, slot := 0):
	Gen._prop(m, model, p, ang, sc, solid, slot)

static func _post(m: Dictionary, p: Vector2):
	_prop(m, "vx_city_neonpost", p, 1.0, Vector2(6, 6))
	m.lamps.append(p)

## The towers this city's skyline is made of.
static func towers(m: Dictionary) -> Array:
	var a := posmod(hash(int(m.get("own", m.get("seed", 1)))), TOWERS.size())
	return range(FEW).map(func(i): return TOWERS[(a + i * 3) % TOWERS.size()])

## One of them, never the one drawn just before it.
static func next_tower(m: Dictionary, rng: RandomNumberGenerator) -> String:
	var t := towers(m)
	m.tower_i = (int(m.get("tower_i", 0)) + 1 + rng.randi() % (t.size() - 1)) % t.size()
	return t[m.tower_i]

## The wall of megatowers along the back (blocked rows), more down the
## sides, and the city's arcology behind the middle.
static func _skyline(m: Dictionary, rng: RandomNumberGenerator):
	var W: int = Gen.W
	var H: int = Gen.H
	var k := 2.0 if m.joined else 1.0            # the whole city: towers at the housing's scale
	var x := 2.0
	var mid := float(W) * 0.5
	while x < float(W) - 2.0:
		if absf(x - mid) < 4.5 * k:
			x = mid + 4.5 * k
			continue
		var tw := next_tower(m, rng)
		_prop(m, tw, Vector2(x * T, rng.randf_range(5.6, 7.6) * T), rng.randf_range(0.9, 1.15) * k, Vector2(64.0 * k, 40))
		x += rng.randf_range(3.2, 4.4) * lerpf(1.0, k, 0.85)
	_prop(m, "vx_city_arcology", Vector2(mid * T, 6.6 * T), k, Vector2(110.0 * k, 60))
	var y := 14.0 if not m.joined else INF       # in the whole city housing stands there (city_form.gd)
	while y < float(H) - 14.0:
		for sx in [1.2, float(W) - 1.2]:
			_prop(m, next_tower(m, rng), Vector2(sx * T, y * T), rng.randf_range(0.8, 1.0), Vector2(48, 40))
		y += rng.randf_range(6.0, 8.0)

const TRAIN_CAR := 193.5          # from the middle of one car of the mag-train to the next

## The mag-train platform: the guideway across the back, a train at the
## platform, canopies, a barrier along the edge and the ride kiosks.
static func _platform(m: Dictionary, site: Dictionary):
	var W: int = Gen.W
	var pr: Rect2i = m.platform
	var ry := 10.4 * T
	var x := 2.0
	while x < float(W) - 1.0:
		_prop(m, "vx_city_rail", Vector2(x * T, ry), 1.0)
		x += 4.0
	m.solids.append(Rect2(0, 9.0 * T, float(W) * T, 2.7 * T))
	m.train = {"p": Vector2(float(W / 2) * T, ry - 2.0), "home": true}
	if not m.joined:                  # the whole city's trains run (surface.gd _trains_draw)
		for q in [["vx_city_train", 0.0, 0.0], ["vx_city_train_nose", TRAIN_CAR, 0.0], ["vx_city_train_nose", -TRAIN_CAR, PI]]:
			_prop(m, q[0], Vector2(float(W / 2) * T + float(q[1]), ry), 1.0, Vector2.ZERO, float(q[2]))
			m.props[-1].append(ry + 25.0)
	for sx in [-7.0, 7.0]:
		_prop(m, "vx_city_canopy", Vector2((float(W / 2) + sx) * T, 13.0 * T), 1.0)
	for i in range(int(pr.size.x / 2)):
		var bx := float(pr.position.x) + 1.0 + 2.0 * i
		if absf(bx - float(W / 2)) < 2.5:
			continue
		_prop(m, "vx_city_barrier", Vector2(bx * T, 11.9 * T), 1.0, Vector2(T, 6))
	var here := district(site)
	var to: Array = DISTRICTS.filter(func(d): return d != here)
	for i in range(to.size()):
		var kp := Vector2((float(W / 2) + (-4.0 if i == 0 else 4.0)) * T, 14.0 * T)
		m.kiosks.append({"kind": "sf_train", "to": str(to[i]), "p": kp, "label": "Mag-train to the " + str(NAMES[to[i]]), "model": "vx_int_kiosk_brand"})
		_prop(m, "vx_int_kiosk_brand", kp, 1.2, Vector2(16, 10))
		m.lamps.append(kp + Vector2(0, 14))
	m.train_p = Vector2(float(W / 2) * T, 15.6 * T)
	m.npc_zones.append(Rect2(Vector2(pr.position) * T + Vector2(T, T), Vector2(pr.size) * T - Vector2(2.0 * T, T)))

## One open walk-in shop (the stations' shop style): the unit's walls and
## lit floor, the shop's sign frame over its open front in its sector's
## livery, the counter at the back, the shop's wares along the back wall and
## four display stands inside (showroom.gd draws them).
static func _shop(m: Dictionary, zone: String, x0: float, y0: float):
	var Items = load("res://src/stations/shop_items.gd")
	var zi: int = Items.zone_index(zone)
	if zi < 0:
		return
	var z: Dictionary = Items.ZONES[zi]
	var slot := Gen.sector_slot(int(z.sector))
	var r := Rect2(x0 * T, y0 * T, SHOP_W * T, SHOP_D * T)
	_prop(m, "vx_city_shop_shell", r.get_center(), 1.0)
	m.props[-1].append(r.position.y)      # sorted by its back wall: the inside draws over it
	Depth.shop_room(m, zone, r, slot)
	m.solids.append(Rect2(r.position, Vector2(r.size.x, 10.0)))
	m.solids.append(Rect2(r.position, Vector2(7.0, r.size.y - 6.0)))
	m.solids.append(Rect2(r.end.x - 7.0, r.position.y, 7.0, r.size.y - 6.0))
	var front := Vector2(r.get_center().x, r.end.y)
	# shops stage 5: a low open front, so the showroom inside is in view
	_prop(m, "vx_int_shopfront_low", front, 1.0, Vector2.ZERO, 0.0, slot)
	for sgn in [-1.0, 1.0]:
		m.solids.append(Rect2(front + Vector2(sgn * 3.6 * T - 5.0, -5.0), Vector2(10, 10)))
	var Show = load("res://src/stations/showroom.gd")
	# food is all at one long counter, its till at the end (showroom.gd _food())
	var food: bool = Show.FOOD_SHOPS.has(zone)
	var ctr := "vx_sh_deli" if food else ("vx_sh_till" if Show.FITTED.has(zone) else "vx_int_counter")
	var cw: float = {"vx_sh_deli": 112.0, "vx_sh_till": 30.0}.get(ctr, 50.0)
	var till := Vector2(r.get_center().x, r.position.y + (2.2 if food else 1.3) * T)
	m.kiosks.append({"kind": "sf_shop", "zone": zone, "p": till + Vector2(Show.DELI_TILL * Show.V if food else 0.0, 0), "label": str(z.name).capitalize() + " · " + str(z.sub), "model": ctr, "room": r})
	_prop(m, ctr, till, 1.0, Vector2(cw, 14), 0.0, slot)
	if food:
		_prop(m, "vx_sh_deli_lid", till, 1.0, Vector2.ZERO, 0.0, slot)
		m.props[-1].append(till.y + 0.4)
	m.keepers.append({"p": till + Vector2(0, -16), "zone": zone, "room": r})
	m.lamps.append(r.get_center())
	m.shop_lamps = m.get("shop_lamps", []) + [r.get_center()]
	if not m.has("shop_stands"):
		m.shop_stands = []
	# four stands, a clear way up the middle to the counter
	for n in range(0 if zone == "law" else (2 if zone == "barber" else 4)):      # the law sells nothing
		if food:
			m.shop_stands.append({"p": till + Vector2(float(Show.DELI_BAYS[n]) * Show.V, 0), "zone": zone, "n": n, "base": "deli"})
			continue
		if zone == "barber":      # a chair before each mirror
			m.shop_stands.append({"p": Vector2(r.get_center().x + (-2.65 if n == 0 else 2.65) * T, r.position.y + 1.75 * T), "zone": zone, "n": n})
			continue
		m.shop_stands.append({"p": Vector2(r.get_center().x + (-1.0 if n % 2 == 0 else 1.0) * (1.75 if n < 2 else 2.8) * T, r.position.y + (2.55 if n < 2 else 4.05) * T), "zone": zone, "n": n})
	# the shop's wares along the back wall, either side of the counter
	if food:
		_prop(m, "vx_sh_kitchen_" + str(Show.KITCHENS[zone]), Vector2(r.get_center().x, r.position.y + 17.0), 1.0, Vector2(114, 14), 0.0, slot)
	var walls: Array = Show.city_walls(zone)
	for n in range(2):
		if str(walls[n]) != "":
			_prop(m, str(walls[n]), Vector2(r.get_center().x + (-2.65 if n == 0 else 2.65) * T, r.position.y + 16.0), 1.0, Vector2(44, 10), 0.0, slot)
	if zone == "law":
		_prop(m, "vx_int_cell", Vector2(r.get_center().x - 2.4 * T, r.position.y + 3.2 * T), 1.0, Vector2(56, 34), 0.0, slot)
		_prop(m, "vx_decor_bench", Vector2(r.get_center().x + 2.4 * T, r.position.y + 3.2 * T), 1.0, Vector2(44, 12))

static func _shops_row(m: Dictionary, zones: Array, y0: float, x_from: float, step: float):
	for i in range(zones.size()):
		_shop(m, str(zones[i]), x_from + step * i, y0)

static func _billboard(m: Dictionary, p: Vector2):
	_prop(m, "vx_city_billboard", p, 1.0, Vector2(14, 10))
	m.lamps.append(p)

## The terrace walls: a yellow railing along every brink, rails down the
## sides of each stair, and building fronts on the walls (city_depth.gd).
static func _dress_walls(m: Dictionary, rng: RandomNumberGenerator):
	var W: int = Gen.W
	var H: int = Gen.H
	var lv: PackedByteArray = m.lv
	var ramp: PackedByteArray = m.ramp
	for y in range(Gen.RIDGE + 3, H - 1):
		for x in range(1, W - 1):
			var i := y * W + x
			var l := lv[i]
			var r := ramp[i]
			if r == 0:
				if lv[i - W] <= l and lv[i - 1] <= l and lv[i + 1] <= l:
					continue             # level ground
				# a brink: railing along the top edge of the wall
				if lv[i - W] > l and ramp[i - W] == 0:
					_prop(m, "vx_city_rail_y", Vector2((float(x) + 0.5) * T, float(y) * T - 5.0), 1.5)
				# a jog: railing down the side of the higher terrace
				for dx in [-1, 1]:
					var j: int = i + dx
					if lv[j] > l and ramp[j] == 0:
						_prop(m, "vx_city_rail_y_side", Vector2((float(x) + 0.5 + 0.5 * dx) * T, (float(y) + 0.5) * T), 1.5)
			else:
				# a stair: rails along both sides of the flight
				var up := Vector2i(0, -1) if r == 1 else (Vector2i(1, 0) if r == 2 else Vector2i(-1, 0))
				for sd in [Vector2i(up.y, up.x), Vector2i(-up.y, -up.x)]:
					var j2: int = i + sd.y * W + sd.x
					if ramp[j2] == r:
						continue
					if sd.x != 0:
						_prop(m, "vx_city_rail_y_side", Vector2((float(x) + 0.5 + 0.5 * sd.x) * T, (float(y) + 0.5) * T), 1.5)
					else:
						_prop(m, "vx_city_rail_y", Vector2((float(x) + 0.5) * T, (float(y) + (1.0 if sd.y > 0 else 0.0)) * T - 5.0), 1.5)
	# the walls themselves: building fronts, bay by bay
	Depth.walls(m, rng)
	Depth.columns(m)

## Density: islands of street furniture and clutter over every open
## stretch of deck, clear of counters, stairs, pads and walkways' middles.
const FILL := [["vx_int_planter_big", Vector2(30, 14), 1.0], ["vx_city_bench", Vector2(40, 10), 1.0], ["vx_cd_booth", Vector2(28, 24), 1.0],
	["vx_int_clut_crates", Vector2(24, 18), 1.0], ["vx_int_clut_barrels", Vector2(20, 16), 1.0], ["vx_int_clut_canisters", Vector2(16, 12), 1.0],
	["vx_cd_planter", Vector2(72, 26), 1.0], ["vx_cd_steamer", Vector2(38, 26), 1.0], ["vx_cd_tree", Vector2(26, 24), 1.0], ["vx_cd_tree_v2", Vector2(26, 24), 1.0],
	["vx_int_clut_sacks", Vector2(18, 14), 1.0], ["vx_int_clut_junk", Vector2.ZERO, 1.0], ["vx_cd_trolley", Vector2(40, 22), 1.0],
	["vx_int_clut_cables", Vector2.ZERO, 1.0], ["vx_int_plant", Vector2(14, 12), 1.0]]
## The apron and the cargo yard: working clutter, nothing planted.
const FILL_APRON := [["vx_int_clut_crates", Vector2(24, 18), 1.0], ["vx_int_clut_barrels", Vector2(20, 16), 1.0], ["vx_int_clut_canisters", Vector2(16, 12), 1.0],
	["vx_cd_trolley", Vector2(40, 22), 1.0], ["vx_cd_steamer", Vector2(38, 26), 1.0], ["vx_int_clut_cables", Vector2.ZERO, 1.0], ["vx_city_barrier", Vector2(24, 6), 1.0],
	["vx_city_crawler", Vector2(50, 26), 1.0], ["vx_int_clut_junk", Vector2.ZERO, 1.0]]
## Rects nothing may stand in: counters, stairs, pads, shop fronts, lanes,
## the train, the show floor and the raised terraces.
static func keep_clear(m: Dictionary) -> Array:
	var W: int = Gen.W
	var avoid: Array = (m.get("keep", []) as Array).duplicate()
	for k in m.kiosks:
		avoid.append(Rect2((k.p as Vector2) - Vector2(44, 30), Vector2(88, 80)))
	for sr in m.get("stairs", []):
		var r: Rect2i = sr
		avoid.append(Rect2(Vector2(r.position - Vector2i(1, 2)) * T, Vector2(r.size + Vector2i(2, 4)) * T))
	for pd in m.pads:
		var r2: Rect2i = pd.r
		avoid.append(Rect2(Vector2(r2.position - Vector2i(2, 2)) * T, Vector2(r2.size + Vector2i(4, 4)) * T))
	for sl in m.get("shop_lamps", []):       # inside a shop and just before its door
		avoid.append(Rect2((sl as Vector2) - Vector2(4.2, 2.6) * T, Vector2(8.4, 7.0) * T))
	for st in m.get("shop_stands", []):
		avoid.append(Rect2((st.p as Vector2) - Vector2(30, 30), Vector2(60, 60)))
	if m.has("lanes"):
		for ly in m.lanes:
			avoid.append(Rect2(0, float(ly) - 40.0, float(W) * T, 80.0))
	if m.has("train_p"):
		avoid.append(Rect2(m.train_p - Vector2(8.0 * T, 3.0 * T), Vector2(16.0 * T, 6.0 * T)))
	if m.has("showroom"):
		var sr: Rect2i = m.showroom
		avoid.append(Rect2(Vector2(sr.position + Vector2i(4, 1)) * T, Vector2(sr.size - Vector2i(8, 2)) * T))
	for ds: Rect2i in m.get("daises", []):          # the raised terraces are already laid out
		avoid.append(Rect2(Vector2(ds.position) * T, Vector2(ds.size) * T).grow(18.0))
	return avoid

static func _fill(m: Dictionary, rng: RandomNumberGenerator):
	var W: int = Gen.W
	var H: int = Gen.H
	var avoid := keep_clear(m)
	var regions: Array = [[Rect2(5.0 * T, (float(Gen.RIDGE) + 6.0) * T, float(W - 10) * T, float(H - Gen.RIDGE - 11) * T), int(float(W * H) / 55.0)]]
	if m.has("hall"):
		var hr: Rect2i = m.hall
		regions.append([Rect2(Vector2(hr.position) * T, Vector2(hr.size) * T), 110])
	if m.has("streets"):
		for st in m.streets:
			regions.append([Rect2(Vector2((st as Rect2i).position) * T, Vector2((st as Rect2i).size) * T), 16])
	for rg in regions:
		var rr: Rect2 = rg[0]
		for i in range(int(rg[1])):
			_fill_one(m, rng, avoid, rr.position + Vector2(rng.randf() * rr.size.x, rng.randf() * rr.size.y))

## The market canyon's levels each have their own street furniture, top
## (clean skyline deck) to bottom (wet riverside), index = level.
const FILL_TIER := [
	[["vx_int_clut_crates", Vector2(24, 18), 1.0], ["vx_int_clut_barrels", Vector2(20, 16), 1.0], ["vx_city_bench", Vector2(40, 10), 1.0], ["vx_int_clut_cables", Vector2.ZERO, 1.0], ["vx_city_neonpost", Vector2(6, 6), 1.0], ["vx_city_barrier", Vector2(24, 6), 1.0]],
	[["vx_city_stall", Vector2(40, 22), 1.0], ["vx_int_clut_sacks", Vector2(18, 14), 1.0], ["vx_int_clut_junk", Vector2.ZERO, 1.0], ["vx_city_sign_v", Vector2(12, 8), 1.0], ["vx_city_foodcart", Vector2(44, 22), 1.0], ["vx_int_clut_crates", Vector2(24, 18), 1.0]],
	[["vx_cd_tree_v2", Vector2(26, 24), 1.0], ["vx_city_bench", Vector2(40, 10), 1.0], ["vx_city_neonpost", Vector2(6, 6), 1.0], ["vx_cd_planter", Vector2(72, 26), 1.0], ["vx_city_sign_v", Vector2(12, 8), 1.0]],
	[["vx_int_vending", Vector2(20, 12), 1.0], ["vx_cd_booth", Vector2(28, 24), 1.0], ["vx_cd_steamer", Vector2(38, 26), 1.0], ["vx_city_sign_v", Vector2(12, 8), 1.0], ["vx_int_clut_cables", Vector2.ZERO, 1.0]],
	[["vx_int_clut_crates", Vector2(24, 18), 1.0], ["vx_int_clut_barrels", Vector2(20, 16), 1.0], ["vx_int_clut_canisters", Vector2(16, 12), 1.0], ["vx_city_crawler", Vector2(40, 24), 1.0], ["vx_cd_steamer", Vector2(38, 26), 1.0], ["vx_int_clut_cables", Vector2.ZERO, 1.0]],
	[["vx_int_planter_big", Vector2(30, 14), 1.0], ["vx_int_plant", Vector2(14, 12), 1.0], ["vx_city_bench", Vector2(40, 10), 1.0], ["vx_cd_planter_v2", Vector2(72, 26), 1.0], ["vx_cd_tree", Vector2(26, 24), 1.0]]]

static func _fill_one(m: Dictionary, rng: RandomNumberGenerator, avoid: Array, p: Vector2):
	var pool: Array = FILL
	if str(m.get("district", "")) == "port" and p.y > 46.0 * T:
		pool = FILL_APRON
	if str(m.get("district", "")) == "market":
		var pt := Gen.tile_of(p)
		pool = FILL_TIER[clampi(int(m.lv[Gen.idx(clampi(pt.x, 0, Gen.W - 1), clampi(pt.y, 0, Gen.H - 1))]), 0, 5)]
	var pick: Array = pool[rng.randi() % pool.size()]
	var sz: Vector2 = pick[1]
	var box := Rect2(p - sz * 0.5 - Vector2(14, 14), sz + Vector2(28, 28))
	if Boxes.hit(avoid, box) or Boxes.hit(m.solids, box):
		return
	# never on a wall's brink or foot
	var t := Gen.tile_of(p)
	var lv0 := int(m.lv[Gen.idx(t.x, t.y)])
	if int(m.lv[Gen.idx(t.x, t.y + 1)]) != lv0 or int(m.lv[Gen.idx(t.x, t.y - 1)]) != lv0 or int(m.lv[Gen.idx(t.x, t.y + 2)]) != lv0:
		return
	_prop(m, str(pick[0]), p, rng.randf_range(0.9, 1.15), sz)
	if str(pick[0]) in ["vx_city_billboard", "vx_city_stall", "vx_int_vending", "vx_city_sign_v", "vx_city_neonpost", "vx_cd_booth", "vx_cd_tree", "vx_cd_tree_v2", "vx_city_foodcart"]:
		m.lamps.append(p + Vector2(0, 12))

static func _crowd(m: Dictionary, zone: Rect2, n: int, rng: RandomNumberGenerator):
	m.npc_zones.append(zone)
	for i in range(n):
		m.npcs.append(zone.position + Vector2(rng.randf() * zone.size.x, rng.randf() * zone.size.y))

# ------------------------------------------------------------ the spaceport

static func _port(m: Dictionary, site: Dictionary, rng: RandomNumberGenerator):
	var W: int = Gen.W
	var cx := float(W / 2) * T
	var hall: Rect2i = m.hall
	# the terminal blocks either side of the platform, the control tower west
	_prop(m, "vx_city_terminal", Vector2(cx - 30.0 * T, 14.4 * T), 1.0, Vector2(300, 50))
	_prop(m, "vx_city_terminal", Vector2(cx + 30.0 * T, 14.4 * T), 1.0, Vector2(300, 50))
	_prop(m, "vx_city_ctower", Vector2(5.0 * T, 15.0 * T), 1.0, Vector2(50, 50))
	m.tower = Vector2(5.0 * T, 15.0 * T)
	# the grand hall: departures board, tower desk, service counters
	var htop := float(hall.position.y) * T
	_prop(m, "vx_city_departures", Vector2(cx, htop + 3.5 * T), 1.0, Vector2(110, 10))
	m.lamps.append(Vector2(cx, htop + 4.0 * T))
	Gen._kiosk(m, "sf_tower", Vector2(cx, htop + 7.5 * T), str(site.get("name", "City")) + " Tower desk", "vx_int_terminal")
	_prop(m, "vx_int_counter", Vector2(cx, htop + 7.0 * T), 1.4, Vector2.ZERO)
	var port := [["sf_contracts", "Contract board", "vx_int_mission_board", Vector2(60, 10), -56.0], ["sf_med", "Med bay", "vx_int_med_station", Vector2(26, 12), -44.0],
		["sf_trade", "Ore & salvage buyer", "vx_int_terminal", Vector2(14, 12), -32.0], ["sf_fab", "Fabricator", "vx_int_craft_bench", Vector2(26, 14), 32.0],
		["sf_galley", "Galley", "vx_int_galley", Vector2(30, 14), 44.0], ["sf_outfit", "Outfitter", "vx_int_kiosk_brand", Vector2(14, 12), 56.0]]
	for k in port:
		Gen._kiosk(m, str(k[0]), Vector2(cx + float(k[4]) * T, htop + 5.0 * T), str(k[1]), str(k[2]), k[3])
	# lounge seating west, cafe tables east, glow trees and adverts
	for i in range(3):
		for row in range(1):
			var tp := Vector2(cx + (30.0 + 8.0 * i) * T, htop + (20.4 + 4.0 * row) * T)
			_prop(m, "vx_decor_table_round", tp, 1.0, Vector2(20, 16))
	for i in range(6):
		_prop(m, "vx_cd_tree" if i % 2 == 0 else "vx_cd_tree_v2", Vector2(cx + (-60.0 + 24.0 * i) * T, htop + 26.4 * T), 1.0, Vector2(26, 22))
	for i in range(4):
		_billboard(m, Vector2(cx + (-36.0 + 24.0 * i) * T, htop + 10.0 * T))
	for i in range(2):
		_prop(m, "vx_int_vending", Vector2(cx + (-16.0 + 32.0 * i) * T, htop + 14.5 * T), 1.0, Vector2(20, 12))
	_crowd(m, Rect2(Vector2(hall.position) * T + Vector2(2.0 * T, 8.0 * T), Vector2(hall.size) * T - Vector2(4.0 * T, 12.0 * T)), 46, rng)
	# the hall's south edge: a barrier with eight gates out to the apron
	var gy := float(hall.end.y) * T + 6.0
	var gates: Array = []
	for i in range(8):
		gates.append(22.0 + 20.5 * i)
	for gx in gates:
		Depth.gate(m, Vector2(float(gx) * T, gy - 8.0))
	m.gates = gates
	# the apron: lamps down the taxiways, the fuel depot by the large pads
	m.lanes = []
	for y in [47, 69, 91]:
		m.lanes.append((float(y) + 1.5) * T)
		for i in range(9):
			m.lamps.append(Vector2((8.0 + 17.0 * i) * T, (float(y) + 0.2) * T))
	Gen._kiosk(m, "sf_fuel", Vector2(158.0 * T, 104.0 * T), "Fuel & repair", "vx_int_fuel_cart", Vector2(26, 16))
	_prop(m, "vx_ter_tanks", Vector2(170.0 * T, 104.0 * T), 1.2, Vector2(60, 30))
	_prop(m, "vx_city_fueltruck", Vector2(152.0 * T, 107.0 * T), 1.0, Vector2(50, 22))
	# the cargo yard: low container stacks, loaders, crawlers parked
	var cy: Rect2i = m.cargo
	for i in range(4):
		_prop(m, "vx_city_crawler", Vector2((float(cy.position.x) + 12.0 + 32.0 * i) * T, (float(cy.end.y) - 2.0) * T), 1.0, Vector2(50, 26))
	for i in range(6):
		_post(m, Vector2((10.0 + 27.0 * i) * T, (float(cy.position.y) - 1.0) * T))
	_crowd(m, Rect2(Vector2(5, 47) * T, Vector2(144, 3) * T), 6, rng)
	Depth.port(m, rng)

# --------------------------------------------------------- the market plaza

static func _market(m: Dictionary, site: Dictionary, rng: RandomNumberGenerator):
	var W: int = Gen.W
	# two or three open shops at the back of every terrace, top to river
	for lvl in range(CANYON_SHOPS.size()):
		for sh in CANYON_SHOPS[lvl]:
			var sx := int(sh[1])
			_shop(m, str(sh[0]), float(sx), float(_canyon_top(lvl, _seg_of(sx))))
	# every terrace walkway: neon posts along the brink and a crowd
	for st in m.streets:
		var r: Rect2i = st
		if r.size.x < 6:
			continue
		var lx := float(r.position.x) + 2.0
		while lx < float(r.end.x) - 1.0:
			var lt := Vector2i(int(lx), r.end.y)
			if canyon_level(lt.x, lt.y) == canyon_level(lt.x, r.position.y) and Gen.idx(lt.x, lt.y + 1) < m.lv.size() and int(m.lv[Gen.idx(lt.x, lt.y + 1)]) < canyon_level(lt.x, r.position.y):
				_post(m, Vector2(lx * T, (float(r.end.y) + 0.3) * T))
			lx += rng.randf_range(7.0, 10.0)
		_crowd(m, Rect2(Vector2(r.position) * T + Vector2(T, 0), Vector2(r.size) * T - Vector2(2.0 * T, 0)), 3, rng)
	# the fountain plaza on the wide middle terrace, monuments either side
	var pk: Rect2i = m.park
	var c := Vector2(pk.get_center()) * T + Vector2(0, 1.0 * T)
	_prop(m, "vx_city_fountain", c, 1.0, Vector2(130, 96))
	m.lamps.append(c)
	m.fountain = c
	for mx in [-7.5, 7.5]:
		_prop(m, "vx_city_monument", c + Vector2(mx, -3.5) * T, 1.0, Vector2(44, 36))
		m.lamps.append(c + Vector2(mx, -2.5) * T)
	for i in range(8):
		var a2 := TAU * (float(i) + 0.5) / 8.0
		_prop(m, "vx_cd_tree" if i % 2 == 0 else "vx_cd_tree_v2", c + Vector2(cos(a2) * 6.5, sin(a2) * 4.6) * T, rng.randf_range(0.9, 1.15), Vector2(26, 22))
	_crowd(m, Rect2(Vector2(pk.position) * T, Vector2(pk.size) * T), 10, rng)
	Gen._kiosk(m, "sf_contracts", Vector2(44.0, 72.0) * T, "Contract board", "vx_int_mission_board", Vector2(60, 10))
	Gen._kiosk(m, "sf_fab", Vector2(92.0, 70.0) * T, "Fabricator", "vx_int_craft_bench", Vector2(26, 14))
	# the riverside: a promenade along the water, a railing on the bank,
	# a jetty to stand on over the river, food carts, benches and monuments
	var rv: Rect2i = m.river
	var jt: Rect2i = m.jetty
	var bank := float(rv.position.y) * T
	m.solids.append(Rect2(0, bank, float(jt.position.x) * T, float(rv.size.y) * T))
	m.solids.append(Rect2(float(jt.end.x) * T, bank, float(W - jt.end.x) * T, float(rv.size.y) * T))
	if not m.joined:
		m.solids.append(Rect2(float(jt.position.x) * T, float(jt.end.y) * T, float(jt.size.x) * T, float(rv.end.y - jt.end.y) * T))
	var x := 1
	while x < W - 1:
		var on_jetty: bool = x >= jt.position.x and x < jt.end.x
		if not on_jetty:
			_prop(m, "vx_city_rail_y", Vector2((float(x) + 0.5) * T, bank - 3.0), 1.5)
		x += 1
	for k in range(jt.size.x):
		if m.joined and k >= 6 and k < 10:
			continue                 # the bridge to the far bank (city_form.gd)
		_prop(m, "vx_city_rail_y", Vector2((float(jt.position.x + k) + 0.5) * T, float(jt.end.y) * T - 3.0), 1.5)
	for k2 in range(jt.size.y):
		for ex in [float(jt.position.x), float(jt.end.x)]:
			_prop(m, "vx_city_rail_y_side", Vector2(ex * T, (float(jt.position.y + k2) + 0.5) * T), 1.5)
	var jc := Vector2(jt.get_center()) * T
	_prop(m, "vx_city_monument", jc + Vector2(-5.0 * T if m.joined else 0.0, -0.6 * T), 0.8, Vector2(36, 28))
	m.lamps.append(jc)
	for bx in [-5.0, 5.0]:
		_prop(m, "vx_city_bench", jc + Vector2(bx * T, 0.6 * T), 1.0, Vector2(40, 10))
	var pr: Rect2i = m.promenade
	for fx in [10.0, 26.0, 50.0, 76.0, 100.0, 118.0]:
		_prop(m, "vx_city_foodcart", Vector2(fx, float(pr.position.y) + 2.2) * T, 1.0, Vector2(44, 22))
		m.lamps.append(Vector2(fx, float(pr.position.y) + 3.0) * T)
	var px := 4.0
	while px < float(W) - 3.0:
		if px < float(jt.position.x) - 1.0 or px > float(jt.end.x) + 1.0:
			_post(m, Vector2(px * T, bank - 8.0))
		px += 9.0
	_crowd(m, Rect2(Vector2(pr.position) * T, Vector2(pr.size) * T - Vector2(0, 0.5 * T)), 18, rng)
	_crowd(m, Rect2(Vector2(jt.position + Vector2i(1, 1)) * T, Vector2(jt.size - Vector2i(2, 2)) * T), 4, rng)
	Depth.market(m, rng)

# ------------------------------------------------------- the ship showroom

const SHOW_HERO := Vector2i(64, 52)

## Where the hulls stand (tiles): the hero, then the rows round it.
static func show_spots() -> Array:
	var out: Array = [SHOW_HERO]
	for y in [34, 48, 62]:
		for x in [16, 30, 44, 84, 98, 112]:
			if y != 62 or not x in [44, 84]:
				out.append(Vector2i(x, y))
	return out

static func _show(m: Dictionary, site: Dictionary, rng: RandomNumberGenerator):
	var W: int = Gen.W
	_shops_row(m, SHOW_SHOPS, 17.0, 8.0, 16.0)
	var sr: Rect2i = m.showroom
	var c := Vector2(SHOW_HERO) * T
	m.displays = []
	_prop(m, "vx_int_platform_hero", c, 1.7, Vector2(150, 110))
	m.displays.append({"p": c, "i": 0, "hero": true})
	m.lamps.append(c + Vector2(0, 90))
	var i := 1
	for spot in show_spots():
		if spot == SHOW_HERO:
			continue
		var dp := Vector2(spot) * T
		_prop(m, "vx_int_platform_hero", dp, 0.85, Vector2(110, 64))
		m.displays.append({"p": dp, "i": i})
		m.lamps.append(dp + Vector2(0, 50))
		i += 1
	var desk := Vector2(float(W / 2), 74.0) * T
	m.kiosks.append({"kind": "sf_showroom", "zone": "yard", "p": desk, "label": str(site.get("maker", "Ship")) + " showroom · every hull for sale", "model": "vx_int_kiosk_brand", "room": Rect2(Vector2(sr.position) * T, Vector2(sr.size) * T)})
	_prop(m, "vx_int_counter", desk, 1.6, Vector2(54, 12))
	_prop(m, "vx_int_holo_globe", desk + Vector2(-4.0 * T, 0), 1.0, Vector2(20, 14))
	m.kiosks.append({"kind": "sf_hall", "p": desk + Vector2(6.0 * T, 0), "label": "Ship Sales Hall · walk in among every hull", "model": "vx_int_kiosk_brand"})
	_prop(m, "vx_int_kiosk_brand", desk + Vector2(6.0 * T, 0), 1.4, Vector2(16, 10))
	m.lamps.append(desk + Vector2(0, 14))
	for x in range(4):
		_billboard(m, Vector2((10.0 + 36.0 * x) * T, 25.5 * T))
	for y in [30.0, 44.0, 58.0, 72.0]:
		_post(m, Vector2(8.0 * T, y * T))
		_post(m, Vector2((float(W) - 8.0) * T, y * T))
	_crowd(m, Rect2(Vector2(sr.position) * T + Vector2(2.0 * T, 2.0 * T), Vector2(sr.size) * T - Vector2(4.0 * T, 6.0 * T)), 26, rng)
	_crowd(m, Rect2(Vector2(6, 22) * T, Vector2(W - 12, 2) * T), 8, rng)
	Depth.show(m, rng)
