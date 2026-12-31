extends "res://src/stations/exchange.gd"
## A station floor of any shape. Where exchange.gd stacks four halls with the
## same bones, a deck_room walks on grids (deck_grid.gd) cut to the outside of
## the place they are in, with the outside model lying round them. Shops,
## keepers, buying, signs and people are exchange.gd's.
##
## Extend it and give it a plan (called once, before anything is built):
##   func make_plan() -> Dictionary:
##     floors   [{id, name, lv, sub, crowd, grid: DeckGrid}], all in the same tile grid
##     shops    zone id (shop_items.gd ZONES) -> [floor, first column, first row]; a
##              shop stands at the height of the tiles under it; then its width and
##              depth in tiles, if not the usual ones
##     lifts    [{fl, x, y, to: -1 out | a floor, label, sign}], x and y in tiles; the
##              first way out is where you arrive
##     outside  {model, pieces, piece, at: Vector2 (its middle, tiles), lift: [per floor], scale}
##   func furnish(f)    what stands on floor f (add_prop, add_static, lamp, glow, add_spot)
##   func draw_more(v)  whatever moves
##   func map_pois(f)   places to name on the map (onfoot/area_map.gd)
##
## Decks are big, so only the pieces of floor near the camera are baked, props
## and lamps are kept in cells of CELL tiles, and blockers are looked up by tile.

const Grid := preload("res://src/stations/deck_grid.gd")
const DeckCrowd := preload("res://src/stations/deck_crowd.gd")
const DeckShade := preload("res://src/stations/deck_shade.gd")
const Slant := preload("res://src/art/slant.gd")
const DeckSlants := preload("res://src/stations/deck_slants.gd")
const WallBays := preload("res://src/stations/wall_bays.gd")
const DeckDay := preload("res://src/stations/deck_day.gd")
const ShopDress := preload("res://src/stations/shop_dress.gd")
const Discs := preload("res://src/core/discs.gd")

const CELL := 14                # tiles in a baked piece of floor, each way
const KEEP := 700.0             # a baked piece is let go this far outside the view
const UP := 90.0                # room over a piece for what stands on its north edge
const STARS := 170

var dressed := {}                 # shop -> the pieces shop_dress.gd put in it
var lift_hint := "other floors and your ship; press M for the map"
var deck: Dictionary = {}       # make_plan()'s answer
var span := 60                  # tiles from one floor's origin to the next
var edge_of: Array = []         # per floor: its grid's edges
var cuts: Array = []            # and its slanted walls (deck_slants.gd)
var cells := {}                 # Vector3i(floor, column, row) -> [statics, props, lamps]
var shown := {}                 # Vector2i(column, row) -> Voxel.Baked
var bake_at := Vector2.ZERO     # the scale the pieces were baked at
var hit := {}                   # Vector3i(floor, x, y) -> blockers touching that tile
var hits := 0                   # blockers in it so far
var sky: Node2D
var stars: Array = []
var record := {}                # one left lying here (core/discs.gd): {key, p}

func make_plan() -> Dictionary:
	return {}

func furnish(_f: int):
	pass

func draw_more(_v):
	pass

## What else floor f's map should point out: [{p, kind, name}] (area_map.gd).
func map_pois(_f: int) -> Array:
	return []

## Do the makers advertise here?
func adverts() -> bool:
	return true

## Do its back walls get the wide pieces (wall_bays.gd)?
func wall_bays() -> bool:
	return false

## The corners its deck runs between, where that has slanted walls (station_outline.gd).
func outline() -> Array:
	return []

## Where the parcel drones cross floor f.
func flyway(f: int) -> Vector2:
	return at(f, 0.0, FLOORS[f].grid.h * 0.5)

# ------------------------------------------------------------------- setup

func pick_region(o: Dictionary, args: Array):
	super(o, args)
	deck = make_plan()
	FLOORS = deck.floors
	span = 0
	for f in FLOORS:
		f["w"] = f.grid.w
		f["stairs"] = []
		span = maxi(span, int(f.grid.h) + 14)

func setup(game, o := {}):
	super(game, o)
	sky = Node2D.new()
	sky.draw.connect(_draw_sky)
	add_child(sky)
	move_child(sky, bg.get_index() + 1)
	var r := RandomNumberGenerator.new()
	r.seed = 77
	for i in range(STARS):
		stars.append([Vector2(r.randf(), r.randf()), r.randf_range(0.02, 0.09), r.randf_range(0.25, 0.8), 2.0 if r.randf() < 0.15 else 1.0])

func make_crowd(seed_: int):
	return DeckCrowd.new(self, seed_)

## Give a crowd the hours of this kind of place (deck_day.gd KINDS), from make_crowd().
func keep_hours(c, kind: String):
	if g.get("routines") != null:
		day = DeckDay.new(self, kind)
		day.people(c)
	return c

func make_depth():
	return DeckShade.new(self)

func build():
	Slant.made.clear()
	for f in range(FLOORS.size()):
		cuts.append(DeckSlants.cut(FLOORS[f].grid, outline()) if f == 0 and not outline().is_empty() else [])
		edge_of.append(FLOORS[f].grid.edges())
	depth = make_depth()
	for f in range(FLOORS.size()):
		props.append([])
		statics.append([])
		lamps.append([])
		glows.append([])
		spots.append([])
		queues.append([])
	for f in range(FLOORS.size()):
		bf = f
		_lay_floor(f)
		_raise_walls(f)
		DeckSlants.raise(self, f, cuts[f])
	for l in deck.lifts:
		_add_lift(l)
	for z in range(Items.ZONES.size()):
		if zone_open(z):
			var from: Dictionary = depth.shops.marks(zone_floor(z))
			lent = str(Items.ZONES[z].id) == HiveLook.TRADER
			build_shop(z)
			depth.shops.settle(z, from)
			ShopDress.dress(self, z)
			staff(z, int(from.keepers))
			depth.shops.build(z)
			lent = false
	for f in range(FLOORS.size()):
		bf = f
		furnish(f)
	shop_signs = ShopSigns.new(self)
	shop_signs.build()
	ads = StationAds.new(self)
	ads.build()
	if adverts():
		HallAdverts.new(self).build()
	if wall_bays():
		WallBays.hall(self)
	door = hangar_lift().p
	_sort_cells()

func _add_lift(l: Dictionary):
	bf = int(l.fl)
	var p := at(bf, float(l.x), float(l.y))
	add_lift_car(p)
	lifts.append({"p": p, "fl": bf, "to": int(l.to), "dests": [int(l.to)], "label": str(l.get("label", "LIFT")), "sign": str(l.get("sign", "▲▼ LIFT")), "id": str(l.get("id", ""))})
	lamp(p + Vector2(0, 1.5 * T))
	glow(p + Vector2(0, T), 56.0, Color(0.35, 0.85, 1.0, 0.32))
	for sx in [-0.7, 0.7]:
		add_spot("lift", p + Vector2(sx * T, 1.3 * T), -PI * 0.5, 1)

## The floor itself: a shop's own floor in the shops, else the tile the plan
## asked for.
func _lay_floor(f: int):
	var gr = FLOORS[f].grid
	var shop := {}
	for z in range(Items.ZONES.size()):
		if zone_open(z) and zone_floor(z) == f and not big_store(z):
			var s: Array = deck.shops[str(Items.ZONES[z].id)]
			var sz := shop_size(z)
			for y in range(sz.y):
				for x in range(sz.x):
					shop[Vector2i(int(s[1]) + x, int(s[2]) + y)] = z
	for y in range(gr.h):
		for x in range(gr.w):
			var k: int = gr.at(x, y)
			if k == Grid.VOID:
				continue
			var z: float = gr.za[y * gr.w + x]
			var ord := -9000.0 + z * 10.0 + y * T
			if shop.has(Vector2i(x, y)):
				lent = str(Items.ZONES[int(shop[Vector2i(x, y)])].id) == HiveLook.TRADER
				depth.shops.floor_tile(int(shop[Vector2i(x, y)]), f, x, y, z, ord)
				lent = false
			elif k == Grid.STAIR:
				# a flight is two tiles wide and two deep, drawn from its north-west tile
				if gr.at(x, y - 1) != Grid.STAIR and _stair_col(gr, x, y) % 2 == 0:
					add_prop(stair_model(), at(f, x + 1.0, y + 1.0), HALL_SLOT, 0.0, Vector2.ZERO, gr.zb[(y + 1) * gr.w + x], oy(f) + (y + 2) * T - 1.0)
			else:
				var nm := str(gr.model(x, y))
				if nm != "":
					add_static(Vary.tile(nm, x, y, f), at(f, x + 0.5, y + 0.5), HALL_SLOT, 0.0, z, ord)
					if gr.slant.has(Vector2i(x, y)):
						var st: Array = statics[f].back()
						st[0] = DeckSlants.tile(gr, x, y, st[0])

func _stair_col(gr, x: int, y: int) -> int:
	var n := 0
	while gr.at(x - n - 1, y) == Grid.STAIR:
		n += 1
	return n

func floor_edges(f: int) -> Array:
	return edge_of[f]

## Models for the edges of a floor; a place with its own walls overrides it.
## what: "back", "front", "side" (nothing beyond), "drop", "rail", "rail_side".
func wall_model(what: String, x: int, y: int) -> String:
	match what:
		"back":
			return "vx_int_wall_back_window" if x % 4 == 1 else Vary.tile("vx_int_wall_back", x, y, 21)
		"drop":
			return Vary.tile("vx_int_deck_front", x, y, 25)
	return {"front": "vx_int_wall_front", "side": "vx_int_wall_side", "rail": "vx_int_rail", "rail_side": "vx_int_rail_side"}.get(what, "")

func stair_model() -> String:
	return "vx_int_stairs_wide"

func _raise_walls(f: int):
	for e in edge_of[f]:
		var x: int = e[0]
		var y: int = e[1]
		var z: float = e[3]
		var c := at(f, x + 0.5, y + 0.5)
		var out: bool = float(e[4]) == INF
		if not out and float(e[4]) < 0.0:
			continue          # the upper side builds the edge
		match int(e[2]):
			Grid.N:
				if out:
					_wall("back", x, y, c + Vector2(0, -T * 0.5 - 4.5), z)
				else:
					_wall("rail", x, y, c + Vector2(0, -T * 0.5 + 2.0), z)
			Grid.S:
				if out:
					_wall("front", x, y, c + Vector2(0, T * 0.5 + 3.0), z)
				else:
					var p := c + Vector2(0, T * 0.5 + 3.0)
					_wall("drop", x, y, p, z - float(e[4]))
					_wall("rail", x, y, c + Vector2(0, T * 0.5 - 2.0), z)
			_:
				var s := 1.0 if int(e[2]) == Grid.E else -1.0
				if FLOORS[f].grid.at(x, y) == Grid.STAIR:
					continue
				if out:
					_wall("side", x, y, c + Vector2(s * (T * 0.5 + 3.0), 0), z)
				else:
					_wall("rail_side", x, y, c + Vector2(s * (T * 0.5 - 2.0), 0), z)
	for r: Rect2 in FLOORS[f].grid.blockers():
		solids.append(Rect2(r.position * T + Vector2(0, oy(f)), r.size * T))

func _wall(what: String, x: int, y: int, p: Vector2, z: float):
	var nm := wall_model(what, x, y)
	if nm != "":
		add_prop(nm, p, HALL_SLOT, 0.0, Vector2.ZERO, z)

# ---------------------------------------------------------------- geometry

func oy(f: int) -> float:
	return float(f * span) * T

func floor_of(p: Vector2) -> int:
	return clampi(int(floor((p.y + 7.0 * T) / (span * T))), 0, FLOORS.size() - 1)

func _tiles(p: Vector2) -> Vector2:
	return Vector2(p.x, p.y - oy(floor_of(p))) / T

## Only a great station has local shops (station_deck.gd).
func local_key() -> String:
	return ""

func zone_open(z: int) -> bool:
	return (deck.shops as Dictionary).has(str(Items.ZONES[z].id))

func zone_floor(z: int) -> int:
	return int(deck.shops[str(Items.ZONES[z].id)][0]) if zone_open(z) else -1

## A shop is as big as the plan says, after its place: [floor, column, row, wide, deep].
func shop_size(z: int) -> Vector2i:
	var s: Array = deck.shops.get(str(Items.ZONES[z].id), [])
	return Vector2i(int(s[3]), int(s[4])) if s.size() > 4 else super(z)

func shop_rect(z: int) -> Rect2:
	if not zone_open(z):
		return Rect2(-1e6, -1e6, SHOP_W * T, SHOP_D * T)
	var s: Array = deck.shops[str(Items.ZONES[z].id)]
	return Rect2(at(int(s[0]), float(s[1]), float(s[2])), Vector2(shop_size(z)) * T)

func shop_z(z: int) -> float:
	return base_z(shop_rect(z).get_center()) if zone_open(z) else 0.0

func base_z(p: Vector2) -> float:
	return FLOORS[floor_of(p)].grid.height(_tiles(p))

func is_up(p: Vector2) -> bool:
	return base_z(p) > Grid.STEP

func floor_z(p: Vector2) -> float:
	var f := floor_of(p)
	return base_z(p) + (depth.shops.rise(f, p) if depth != null and depth.shops != null else 0.0)

func _stair_k(p: Vector2) -> float:
	var q := _tiles(p)
	var gr = FLOORS[floor_of(p)].grid
	var x := floori(q.x)
	var y := floori(q.y)
	if gr.at(x, y) != Grid.STAIR:
		return -1.0
	return clampf(1.0 - (q.y - y + (1.0 if gr.at(x, y - 1) == Grid.STAIR else 0.0)) * 0.5, 0.0, 1.0)

func on_stairs(p: Vector2) -> bool:
	return _stair_k(p) >= 0.0

## Someone on a flight, or at the rail of an upper deck, is drawn over what
## stands below it.
func char_order(p: Vector2) -> float:
	var q := _tiles(p)
	var gr = FLOORS[floor_of(p)].grid
	var x := floori(q.x)
	var y := floori(q.y)
	if gr.at(x, y) == Grid.STAIR:
		return oy(floor_of(p)) + (y + (1.0 if gr.at(x, y - 1) == Grid.STAIR else 2.0)) * T + 0.5
	if q.y - y > 0.6 and (gr.at(x, y + 1) == Grid.STAIR or (gr.at(x, y) == Grid.FLOOR and gr.at(x, y + 1) != Grid.VOID and gr.drop(x, y, Grid.S) > Grid.STEP)):
		return oy(floor_of(p)) + (y + 3) * T + 0.5
	return p.y + 0.1

## Blockers by tile, brought up to date with whatever was added since.
func _index_solids():
	while hits < solids.size():
		var r: Rect2 = solids[hits]
		hits += 1
		var f := floor_of(r.get_center())
		var o := oy(f)
		for y in range(floori((r.position.y - o) / T), floori((r.end.y - o) / T) + 1):
			for x in range(floori(r.position.x / T), floori(r.end.x / T) + 1):
				var k := Vector3i(f, x, y)
				if hit.has(k):
					hit[k].append(r)
				else:
					hit[k] = [r]

func blocked(p: Vector2, r: float) -> bool:
	if hits != solids.size():
		_index_solids()
	var f := floor_of(p)
	var o := oy(f)
	var box := Rect2(p - Vector2(r, r * 0.6), Vector2(r * 2.0, r * 1.2))
	for y in range(floori((box.position.y - o) / T), floori((box.end.y - o) / T) + 1):
		for x in range(floori(box.position.x / T), floori(box.end.x / T) + 1):
			var there = hit.get(Vector3i(f, x, y))
			if there == null:
				continue
			for s: Rect2 in there:
				if s.intersects(box):
					return true
	return not FLOORS[f].grid.slant.is_empty() and _slant_at(p, r) != null

## Walking into a slanted wall takes you along it.
func slide(p: Vector2, step: Vector2) -> Vector2:
	var s = _slant_at(p + step, 7.0)
	if s == null:
		return step
	var on := step.project(Vector2(1.0, float(s.slope)).normalized())
	return step if blocked(p + on, 7.0) else on

## The slanted wall that is in the way there, or null.
func _slant_at(p: Vector2, r: float):
	var f := floor_of(p)
	var gr = FLOORS[f].grid
	if gr.slant.is_empty():
		return null
	var box := Rect2((p - Vector2(r, r * 0.6) - Vector2(0, oy(f))) / T, Vector2(r * 2.0, r * 1.2) / T)
	for y in range(floori(box.position.y), floori(box.end.y) + 1):
		for x in range(floori(box.position.x), floori(box.end.x) + 1):
			var s = gr.slant.get(Vector2i(x, y))
			if s != null and DeckSlants.hits(s, box):
				return s
	return null

func rand_spot(_up, f := -1) -> Vector2:
	return crowd._anywhere(fl if f < 0 else f)

# ------------------------------------------------------------------- lifts

func hangar_lift() -> Dictionary:
	for l in lifts:
		if int(l.to) == -1:
			return l
	return lifts[0]

func lift_on(f: int, _k := 0) -> Dictionary:
	for l in lifts:
		if int(l.fl) == f and int(l.to) >= 0:
			return l
	return hangar_lift()

func update_near():
	super()
	if near is Dictionary and str(near.get("kind", "")) == "lift":
		for l in lifts:
			if l.p == near.p:
				near.to = l.to
	if near == null and Discs.close_to(record, player.p) and floor_of(record.p) == fl:
		near = {"kind": "tram", "p": record.p, "record": record, "title": "A RECORD", "what": "Take it home with you"}

func interact():
	if near is Dictionary and near.has("record"):
		g.discs.take(near.record)
		near = null
		return
	super()

func lift_dests() -> Array:
	var out: Array = []
	for l in lifts:
		if int(l.fl) == fl:
			out.append({"to": int(l.to), "label": str(l.label), "sub": "", "here": false})
	return out

func leave():
	if near is Dictionary and near.has("p"):
		for l in lifts:
			if l.p == near.p and int(l.to) == -1:
				opts["exit"] = str(l.id)
	super()

# ----------------------------------------------------------------- drawing

func clamp_cam(hw: float, hh: float):
	# the view may run out over the hull, but you stay well inside it
	var o := oy(fl)
	var m := 6.0 * T
	cam.x = clampf(cam.x, minf(hw - m, floor_w(fl) * T * 0.5), maxf(floor_w(fl) * T - hw + m, floor_w(fl) * T * 0.5))
	cam.y = clampf(cam.y, o + hh - m, maxf(o + FLOORS[fl].grid.h * T - hh + m, o + hh - m))

func _cell(f: int, p: Vector2) -> Vector3i:
	return Vector3i(f, floori(p.x / (CELL * T)), floori((p.y - oy(f)) / (CELL * T)))

func _cell_at(k: Vector3i) -> Array:
	if not cells.has(k):
		cells[k] = [[], [], []]
	return cells[k]

func _sort_cells():
	cells.clear()
	for f in range(FLOORS.size()):
		for s in statics[f]:
			_cell_at(_cell(f, s[1]))[0].append(s)
		for s in props[f]:
			_cell_at(_cell(f, s[1]))[1].append(s)
		for l in lamps[f]:
			_cell_at(_cell(f, l))[2].append(l)

func _near(part: int, r: Rect2, f := -1) -> Array:
	f = fl if f < 0 else f
	var out: Array = []
	var a := _cell(f, r.position)
	var b := _cell(f, r.end)
	for y in range(a.z, b.z + 1):
		for x in range(a.y, b.y + 1):
			var k := Vector3i(f, x, y)
			if cells.has(k):
				out.append_array(cells[k][part])
	return out

func near_props() -> Array:
	return _near(1, view_rect.grow(140.0))

func near_lamps(p: Vector2) -> Array:
	var l := _near(2, Rect2(p - Vector2(330, 330), Vector2(660, 660)))
	var dark: Array = day.dark_shops() if day != null else []
	return l if dark.is_empty() else l.filter(func(q): return not dark.any(func(r): return r.has_point(q)))

func lay_record(a: Dictionary):
	record = a
	if not a.is_empty():
		solids.append(Discs.solid(a))

## The tiles of floor 0 you can walk to.
func on_foot() -> Dictionary:
	var from: Vector2 = lift_front(hangar_lift())
	return FLOORS[0].grid.reach(floori(from.x / T), floori((from.y - oy(0)) / T))

## Put down the machines and pool tables this place has (arcade/spots.gd AT), and
## its animal shelter (pet_shelter.gd) and fish tank (fish_tank.gd):
## on floor 0, clear of shops, lifts, seats and whatever `off`(point) says is
## taken, as near `by` as there is room.
func seat_games(place: String, by := Vector2.ZERO, off := Callable(), corner := Vector2.ZERO):
	games = Spots.new(g, place)
	games.level = floor_z
	if not Spots.AT.has(place) and not place in Shelter.AT and not FishTank.TANKS.has(place):
		return
	var ground := on_foot()
	var open: Array = range(Items.ZONES.size()).filter(func(z): return zone_open(z) and zone_floor(z) == 0)
	var shops: Array = open.map(func(z): return shop_rect(z).grow(T))
	var fronts: Array = open.map(func(z): return shop_front(z))
	var free := func(p: Vector2, r: float) -> bool:
		return ground.has(Vector2i(floori(p.x / T), floori((p.y - oy(0)) / T))) and not blocked(p, r) and not (off.is_valid() and off.call(p)) \
			and not shops.any(func(q): return q.has_point(p)) and not fronts.any(func(q): return p.distance_to(q) < 84.0) and not lifts.any(func(l): return p.distance_to(l.p) < 90.0) \
			and not spots[0].any(func(q): return p.distance_to(q.p) < 16.0)
	if by != Vector2.ZERO:
		games.at_z = floor_z(by)       # the bar's
	var l: Array = lamps[0].duplicate()
	l.sort_custom(func(a, b): return a.distance_squared_to(by) < b.distance_squared_to(by))
	var put: Array = games.seat(l, free, corner)
	solids.append_array(put)
	shelter = Shelter.seat(self, place, free)
	tank = FishTank.seat(self, place, by, free)
	if tank != null:
		put.append(Rect2(tank.p - FishTank.SIZE * 0.5, FishTank.SIZE))
	if crowd is DeckCrowd:
		crowd.make_way(put)

func rebake_floor():
	for k in shown:
		shown[k].queue_free()
	shown.clear()
	bakes.clear()
	baked_floor = fl
	pools.queue_redraw()

## Bake the pieces that came into view, let go of those long gone. When you
## have just arrived all of them at once, else one a frame.
func _tend_floor():
	var c := CELL * T
	var o := oy(fl)
	var see := view_rect.grow(40.0)
	var a := Vector2i(floori(see.position.x / c), floori((see.position.y - o) / c))
	# what stands high reaches up into the view from below it
	var b := Vector2i(floori(see.end.x / c), floori((see.end.y - o + 60.0) / c))
	var ahead := view_rect.grow(150.0)
	var next := []                  # just out of sight: one a frame, after all that is in it
	for y in range(a.y - 1, b.y + 2):
		for x in range(a.x - 1, b.x + 2):
			var k := Vector2i(x, y)
			if shown.has(k):
				continue
			var r := Rect2(x * c, o + y * c, c, c)
			if x >= a.x and x <= b.x and y >= a.y and y <= b.y:
				_bake_piece(k, r)
			elif next.is_empty() and ahead.intersects(r):
				next = [k, r]
	if not next.is_empty():
		_bake_piece(next[0], next[1])
	for k in shown.keys():
		if not view_rect.grow(KEEP).intersects(Rect2(k.x * c, o + k.y * c, c, c)):
			shown[k].queue_free()
			bakes.erase(shown[k])
			shown.erase(k)

func _bake_piece(k: Vector2i, r: Rect2):
	var f := fl
	var b = Voxel.Baked.new(vox, r, func(v): draw_statics_chunk(v, f, r))
	b.calm = true
	b.thin = true
	var sd := Node2D.new()
	sd.draw.connect(func(): depth.draw_fixed(sd, f, r))
	b.holder.add_child(sd)
	world.add_child(b)
	world.move_child(b, pools.get_index())
	b.bake(world.scale, vox.view_tan)
	shown[k] = b
	bakes.append(b)

## One piece of floor with the hull under it, and the lamps round it.
func draw_statics_chunk(v, f: int, r: Rect2, _pool := false):
	var vt: float = v.view_tan
	_draw_outside(v, f, r)
	# a tile at height z is drawn z * vt further up
	for st in _near(0, Rect2(r.position - Vector2(40, 40), r.size + Vector2(80, 300)), f):
		if r.grow(34.0).has_point((st[1] as Vector2) - Vector2(0, float(st[4]) * vt)):
			v.put(st[0], st[1], st[2], 1.0, tint(st[3]), st[4], st[5])
	var c := r.get_center()
	var ls := _near(2, r.grow(lamp_r - 30.0), f)
	ls.sort_custom(func(p, q): return p.distance_squared_to(c) < q.distance_squared_to(c))
	for i in range(mini(12, ls.size())):
		v.add_light(ls[i], floor_z(ls[i]) + 40.0, lamp_r, lamp_col, lamp_k * lamp_share(ls[i]))

func _draw_outside(v, f: int, r: Rect2):
	var o: Dictionary = deck.get("outside", {})
	if o.is_empty():
		return
	var n := int(o.pieces)
	var w := float(o.piece) * float(o.scale)
	var c := at(f, o.at.x, o.at.y)
	for k in range(n):
		var p := c + Vector2((k - (n - 1) * 0.5) * w, 0.0)
		if absf(p.x - r.get_center().x) < w * 0.5 + r.size.x * 0.5 + 8.0:
			v.put("%s_%d" % [o.model, k], p, 0.0, float(o.scale), Color(0, 0, 0, 1), float(o.lift[f]), -1e6 + k)

func _process(dt: float):
	super(dt)
	if g == null or not is_inside_tree():
		return
	_tend_floor()
	if sky != null:
		sky.queue_redraw()

func air_sky() -> Dictionary:
	return {"dark": 0.3, "hide": [sky]}

func _draw_sky():
	var vs := get_viewport_rect().size
	for s in stars:
		var p: Vector2 = (s[0] as Vector2) * (vs + Vector2(40, 40)) - cam * world.scale * float(s[1])
		p = Vector2(fposmod(p.x, vs.x + 40.0) - 20.0, fposmod(p.y, vs.y + 40.0) - 20.0)
		sky.draw_rect(Rect2(p.round(), Vector2.ONE * float(s[3]) * 2.0), Color(0.85, 0.9, 1.0, float(s[2])))

func draw_room(v):
	super(v)
	if day is DeckDay:
		day.draw(v)
	if not record.is_empty() and floor_of(record.p) == fl and view_rect.grow(60.0).has_point(record.p):
		Discs.draw(v, record, floor_z(record.p), t)
	draw_more(v)
