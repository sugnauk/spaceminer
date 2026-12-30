extends RefCounted
## The ships on a sales floor you can walk into: tube_rooms.gd "showfloor", and
## the ship yards of outposts (planets/flagship.gd), on ground of any height.
## Each stands nose north in a berth let into the floor, its ramp down to the
## south. Walk up to a ramp and that ship is fitted out (ship_layout.gd) and its
## hull opens over the deck (hull_cut.gd), one ship at a time, as in the grand
## ship hall (ship_hall.gd). Walk away and its floor picture is let go again.
##
## Where they stand is worked out from the plan alone (places()), as the berths
## are cut into the floor (sink()) before anything is built.

const Voxel := preload("res://src/art/voxel.gd")
const Gear := preload("res://src/art/landing_gear.gd")
const Light := preload("res://src/art/interior_light.gd")
const ShipLayout := preload("res://src/stations/ship_layout.gd")
const Gangway := preload("res://src/art/gangway.gd")
const HullCut := preload("res://src/stations/hull_cut.gd")
const Dealer := preload("res://src/stations/ship_hall.gd").Dealer

const T := 24.0
const V := 1.5
## The small ships on show, by hull key; a plan may name its own ("shown").
const SHOWN := ["kestrel", "prospector", "talon", "sparrow", "vesper", "skiff"]
const WIDE := 10                # a berth, in tiles
const DEEP := 15
const OPEN_AT := 4.0 * T        # from a ramp at which its ship opens
const READY_AT := 12.0 * T      # and at which it is fitted out
const LIFT := 9.0               # a hull on its landing gear

var room
var ships: Array = []           # {key, hull, model, p, k, len, beam, high, ship, deck, foot, order}
var cut                         # HullCut: the ship you are at
var open_d = null
var ready_step := 0             # how far it is fitted out
var deck_bake = null
var hall_map                    # no light of its own: the station's lamps do that
var cabin_map
var was_zoom := 0.0
var stub                        # what a ship is furnished for: nobody's cargo

## Berths for a floor (tiles): [[hull key, Rect2i]]. Two rows, each ship across
## from a gap in the other row, so no hull stands before another's ramp; or one
## row, of the ships short enough, where the floor is shallow.
static func places(s: Array, shown := SHOWN) -> Array:
	var r := Rect2i(int(s[1]), int(s[2]), int(s[3]), int(s[4]))
	var out: Array = []
	if r.size.y >= DEEP * 2:
		for i in range(mini(shown.size(), r.size.x / (WIDE * 2) * 2)):
			var south := i % 2
			out.append([shown[i], Rect2i(r.position.x + i * WIDE, r.end.y - DEEP if south else r.position.y, WIDE, DEEP)])
		return out
	var fit := shown.filter(func(k): return length(k) + 1.0 <= r.size.y)
	var n := mini(fit.size(), r.size.x / (WIDE * 2))
	for i in range(n):
		out.append([fit[i], Rect2i(r.position.x + roundi(r.size.x * (i + 0.5) / n) - WIDE / 2, r.position.y, WIDE, r.size.y)])
	return out

## A small ship's length in tiles.
static func length(key: String) -> float:
	return Voxel.dims_of("vx_ship_" + key).x * V * ShipLayout.hull_k("S", key) / T

## Let the berths into the floor, for tube_deck.gd make_plan().
static func sink(gr, plan: Dictionary):
	for s in plan.spots:
		if str(s[0]) == "showfloor":
			for q in places(s, plan.get("shown", SHOWN)):
				var r: Rect2i = q[1]
				gr.rect(r.position.x, r.position.y, r.end.x, r.end.y, 0.0, "vx_int_floor_plaza")

func _init(rm):
	room = rm
	stub = Dealer.new(rm)

func build(s: Array):
	for q in places(s, room.plan.get("shown", SHOWN)):
		_park(str(q[0]), q[1])

func _park(key: String, berth: Rect2i):
	# the ramp's foot a step short of the berth's south edge
	park(key, room.at(0, berth.position.x + berth.size.x * 0.5, berth.end.y - 1.0))

## Stand a ship with its ramp's foot at a point, on ground z high.
func park(key: String, foot: Vector2, z := 0.0):
	var m := "vx_ship_" + key
	var i: int = room.g.purchases._hull_id(key)
	var sp = room.vox.sprite(m)
	if sp == null or i < 0:
		return
	var h: Dictionary = room.g.db.hull(i)
	var dims: Vector2 = Voxel.dims(sp)
	var k: float = ShipLayout.hull_k(str(h.cls), key)
	var d := {"key": key, "hull": i, "model": m, "k": k, "len": dims.x * V * k, "beam": dims.y * V * k, "high": float(sp.get("depth", 32)) * float(sp.get("fine", 1.0)) * V * k}
	var rows: int = ShipLayout.size_for(dims, str(h.cls), h).y
	d.foot = foot
	d.z = z
	var c: Vector2 = d.foot - Vector2(0, (rows + 2) * 0.5 * T)
	d.p = c - Vector2(0, ShipLayout.hull_ahead(key, float(d.len) / T, rows) * T)
	d.ship = ShipLayout.new(key, c, dims, h)
	d.ship.hull_walls = false
	d.deck = Rect2(d.ship.o, Vector2(d.ship.cols, rows + 2) * T)
	d.order = maxf(float(d.p.y) + float(d.len) * 0.5, d.deck.end.y - 2.0 * T)
	ships.append(d)

# ---------------------------------------------------------- walking about

## How high the deck or ramp is at p; 0 off it.
func floor_z(p: Vector2) -> float:
	for d in ships:
		if (d.deck as Rect2).has_point(p):
			return d.ship.floor_z(p)
	return 0.0

## Is p in the open ship, on its deck or ramp?
func aboard(p: Vector2) -> bool:
	return open_d != null and floor_z(p) > 0.0

## r as in blocked(): 5 and 6 are the crowd's (deck_crowd.gd), who stay out.
func blocked(p: Vector2, r: float) -> bool:
	var box := Rect2(p - Vector2(r, r * 0.6), Vector2(r * 2.0, r * 1.2))
	for d in ships:
		if not (d.deck as Rect2).grow(T).intersects(box):
			continue
		if r > 4.0 and r <= 6.5:
			return true
		# its rooms are only known once it is fitted out
		if not d.has("built"):
			if (d.deck as Rect2).intersects(box):
				return true
		elif d.ship.blocked(box, p) or (d.ship.way != null and d.ship.way.blocks(box)):
			return true
	return false

## Behind a whole hull, or under it?
func hides(p: Vector2) -> bool:
	var vt: float = room.vox.view_tan
	for d in ships:
		if is_same(d, open_d) and cut.k > 0.0:
			continue
		var half := Vector2(float(d.beam), float(d.len)) * 0.5
		if p.y < float(d.order) and Rect2(d.p - half - Vector2(0, float(d.high) * vt), half * 2.0 + Vector2(0, float(d.high) * vt)).has_point(p):
			return true
	return false

func _ramp_dist(d: Dictionary, p: Vector2) -> float:
	if (d.deck as Rect2).has_point(p) and d.ship.on_deck(p):
		return 0.0
	var q: Vector2 = p - d.foot
	return Vector2(q.x, q.y if q.y > 0.0 else q.y * 3.0).length()

# ------------------------------------------------------- the ship you're at

func step(dt: float):
	if ships.is_empty():
		return
	if cut == null:
		cut = HullCut.new(room.vox, room.world)
		cut.landed = true
	var p: Vector2 = room.player.p
	var best = null
	var bd := READY_AT
	for d in ships:
		var q := _ramp_dist(d, p)
		if q < bd:
			bd = q
			best = d
	var at_it := best != null and bd < OPEN_AT
	if best != null and not is_same(best, open_d) and (open_d == null or cut.k <= 0.0 or at_it):
		_let_go()
		open_d = best
	if open_d == null:
		return
	if best == null and cut.k <= 0.0:
		_let_go()
		return
	if ready_step < 3 and best != null:
		_fit_out()
		while (at_it or dt <= 0.0) and ready_step < 3:
			_fit_out()
	var way = open_d.ship.way
	if way != null and ready_step >= 3:
		var play := func(snd, db): room.g.audio.play(snd, Vector2.ZERO, db)
		way.hold = 1.0               # on show: the ramp stays down
		way.step(dt, [p], [p], true, room.g.smoke, Callable(), play)
		open_d.ship.moves.still = bool(room.g.settings.get("motion", false))
		open_d.ship.moves.step(dt, [p], false, room.g.smoke, play)
	cut.step(dt, ready_step >= 3 and at_it and is_same(best, open_d))
	if deck_bake != null:
		deck_bake.visible = cut.k > 0.0
		# (while the view zooms it is stretched, and drawn again now and then)
		var zoom: float = room.world.scale.x
		var still: bool = zoom == was_zoom if room.get("baked_scale") == null else room.baked_scale == room.world.scale
		was_zoom = zoom
		if absf(float(deck_bake.get_meta("zoom")) - zoom) > (0.002 if still else 0.2):
			_bake()
	# what is drawn apart from the scene goes up with the ground
	var up := Vector2(0, -float(open_d.z) * room.vox.view_tan)
	for n in [cut.layer, cut.parts, cut.shade, deck_bake]:
		if n != null:
			n.position = up

func _let_go():
	if cut.k > 0.0:
		cut.k = 0.0
		cut.step(0.0, false)
	if deck_bake != null:
		deck_bake.queue_free()
		deck_bake = null
	# the station's lamps alone again
	room.vox.material.set_shader_parameter("lightmap_k", 0.0)
	room.vox.material.set_shader_parameter("room_lights", false)
	open_d = null
	ready_step = 0

func _bake():
	deck_bake.set_meta("zoom", room.world.scale.x)
	deck_bake.bake(room.world.scale, room.vox.view_tan)

## One step of getting a ship ready to walk into: its rooms, its light, its floor.
func _fit_out():
	var d: Dictionary = open_d
	var sh = d.ship
	match ready_step:
		0:
			if not d.has("built"):
				sh.build(stub, 0.35)
				d.built = true
		1:
			var r: Rect2 = (d.deck as Rect2).grow(6.0 * T)
			hall_map = Light.Map.new(Rect2(r.position, Vector2(16, 16)))
			cabin_map = Light.Map.new(r, 14.0)
			sh.spill(cabin_map)
			sh.light(cabin_map)
			cabin_map.texture()
		2:
			var r2: Rect2 = (d.deck as Rect2).grow_individual(10.0, 50.0, 10.0, 10.0)
			deck_bake = Voxel.Baked.new(room.vox, r2, sh.draw_statics)
			deck_bake.calm = true
			deck_bake.thin = true
			var cm = cabin_map
			deck_bake.tune = func(m): cm.apply(m, 1.0)
			deck_bake.visible = false
			room.world.add_child(deck_bake)
			room.world.move_child(deck_bake, cut.shade.get_index())
			_bake()
			cut.inside = false
			cut.light(hall_map, cabin_map)
			cut.set_hull(d.model, d.p, -PI * 0.5, d.k, LIFT, _paint(room.vox), sh, d.order)
	ready_step += 1

func _paint(v) -> Color:
	return v.engines(Color(0, 0, 0, 1), v.ENGINES_OFF)

func draw(v):
	for d in ships:
		if is_same(d, open_d) and cut.k > 0.0:
			if cut.k > 0.35:
				var z: float = d.z
				if z != 0.0:
					v.rise = func(_p): return z
					v.up = z
				d.ship.draw_live(v, stub)
				if z != 0.0:
					v.rise = Callable()
					v.up = 0.0
			continue
		if room.visible_at(d.p, 420.0):
			v.put(d.model, d.p, -PI * 0.5, d.k, _paint(v), LIFT + float(d.z), d.order)
			Gear.draw(v, d.model, d.p, -PI * 0.5, d.k, 1.0, 0.0, float(d.z), d.order, Color(0, 0, 0, 1))
			Gangway.outside(v, d.ship.maker, d.ship.tile(d.ship.cc, d.ship.deck), 1.0, float(d.z), d.order)
