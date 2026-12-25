extends RefCounted
## The way in and out of a ship, in moving parts: the stern door, the ramp or
## stairs behind it, and the doors between her rooms, each maker's own
## (models art/voxel/pipeline/gangways.py, which has the table of who opens how).
##
## ShipLayout keeps one as `ship.way`: it draws and blocks with the deck. The
## scene calls step() every frame with everybody who is about; the stern opens
## when somebody comes near the ramp and shuts behind the last of them, a door
## between rooms opens for whoever walks up to it. Never stepped, all of it
## stands open. outside() draws only the ramp or stairs under a hull that is
## whole (a ship on a landing pad, a neighbour in the hangar).
##
## A kit is a list of parts, moved by one number k, 0 shut to 1 open:
##   m     the model, vx_gw_<maker>_<m> (none: only a joint to hang others on)
##   at    where it hangs, from the sill (or from the part it hangs `on`):
##         fine voxels, x east, y aft, z up from the ground
##   pv    the point of the model that is held there (from its middle and foot)
##   keys  [k, pitch, yaw, roll, dx, dy, dz]...: degrees and voxels, eased between
##   run   its model lies fore and aft (+x forward) instead of across
##   side  -1: mirrored, for the west half of a pair
##   clip  "sill": nothing of it shows forward of the sill (it comes out from
##         under the deck); "pocket": nor past `w` out from the middle (it slides
##         into the wall); "sink": nor under z `w` (it goes down into the sill)
##   door  part of the door: left out by outside(), and drawn standing up
##   aboard  stands on her own deck's edge: left out by outside() too
##   tall  drawn in front of the ramp, this much nearer than the sill
##   from  not drawn before this k
##   ram   [x, y, z] on the part it hangs `on`: a rod from `at` to there

const Parts := preload("res://src/art/gangway_kits.gd")
const PortFx := preload("res://src/art/port_fx.gd")
const Voxel := preload("res://src/art/voxel.gd")
const T := 24.0
const U := Voxel.VOXEL * 0.5     # world units to a fine voxel
const DECK := 12.0               # the deck's height in them
const REACH := 4.2 * T           # the stern opens for somebody this near the ramp
const STAY := 0.5                # and waits this long before it shuts
const WALK_K := 0.8              # out far enough to walk on
const IN_REACH := 38.0           # a door between rooms
const IN_T := 0.3

var ship                         # ShipLayout
var kit: Dictionary
var k := 1.0                     # the stern: 0 shut, 1 open
var want := true
var stay := 0.0
var hold := -1.0                 # dev: the stern stays at this (tools/way_shot.gd)
var fresh := true                # not stepped yet: the first step sets it at once
var doors: Array = []            # {p, k, want, maker}
var fx                           # PortFx: gas from the seals
var t := 0.0

func _init(on):
	ship = on
	kit = Parts.KITS[ship.maker]

## The doors of the deck as it is laid out now.
func lay():
	doors.clear()
	for r in ship.hatches:
		var room := str(ship.rows[r - 1][2])
		for x in [ship.door_x(r)] + ship.drawn.get("ways", {}).get(r, []).map(func(c): return c + 0.5):
			doors.append({"p": ship.tile(x, r), "k": 1.0, "want": true, "maker": ship.mk("x", room).split("_")[2]})
	fresh = true

func sill() -> Vector2:
	return ship.tile(ship.cc, ship.deck)

func ramp_rect() -> Rect2:
	return Rect2(ship.tile(ship.ramp_c0, ship.deck), Vector2((ship.ramp_c1 - ship.ramp_c0 + 1) * T, 2.0 * T))

## comers: who is on the way in or out (world points: they open the stern);
## people: everybody about, for the inner doors; may: whether the stern may open
## at all (never in space). at_once: no waiting (tests). play: a sound by name.
func step(dt: float, comers: Array, people: Array, may := true, at_once := false, play := Callable()):
	t += dt
	var ramp := ramp_rect()
	var near := false
	for p in comers:
		var q: Vector2 = p.clamp(ramp.position, ramp.end)
		near = near or p.distance_to(q) < REACH
	stay = STAY if near else maxf(0.0, stay - dt)
	var was := want
	want = may and (near or (stay > 0.0 and want))
	at_once = at_once or fresh
	var k0 := k
	k = hold if hold >= 0.0 else (1.0 if want else 0.0) if at_once else move_toward(k, 1.0 if want else 0.0, dt / float(kit.time))
	if not at_once:
		if want != was and play.is_valid():
			play.call("hangar_seal", -14.0)
		if want and k0 < 0.02 and k >= 0.02:
			_gas(0.55)
		var hit := float(kit.get("hit", 0.94))
		if want and k0 < hit and k >= hit:
			if play.is_valid():
				play.call("clamp", float(kit.get("loud", -10.0)))
			_gas(0.35, 1.7 * T)
		if not want and k0 > 0.0 and k <= 0.0 and play.is_valid():
			play.call("clamp", -12.0)
	for d in doors:
		d.want = people.any(func(p): return absf(p.y - d.p.y) < IN_REACH and absf(p.x - d.p.x) < T * 1.3)
		d.k = (1.0 if d.want else 0.0) if at_once else move_toward(d.k, 1.0 if d.want else 0.0, dt / IN_T)
	fresh = false
	if fx != null:
		fx.step(dt)

func _gas(sc: float, aft := 4.0):
	if fx == null:
		return
	var r := ramp_rect()
	fx.vent(Vector2(r.position.x + 4.0, r.position.y + aft), 6.0, PI, sc)
	fx.vent(Vector2(r.end.x - 4.0, r.position.y + aft), 6.0, 0.0, sc)

## Still moving, or open: the hull stays cut open to show it (hull_cut.gd).
func busy() -> bool:
	return k > 0.0 and not want

func blocks(box: Rect2) -> bool:
	if k < WALK_K and ramp_rect().grow_individual(0, 2, 0, 0).intersects(box):
		return true
	for d in doors:
		if d.k < 0.5 and Rect2(d.p - Vector2(12, 4), Vector2(24, 8)).intersects(box):
			return true
	return false

func draw(v):
	if fx == null:
		fx = PortFx.new(v, null)
	put(v, kit.parts, ship.maker, sill(), k)
	for d in doors:
		put(v, Parts.IN[d.maker], d.maker, d.p, d.k)
	var lamp: Color = kit.light
	var out: float = k * k
	v.add_light(sill() + Vector2(0, 10.0 + 26.0 * out), 16.0, 60.0 + 30.0 * out, lamp, 0.25 + 0.55 * out)
	if k > 0.0 and k < 1.0:                       # the warning lamps turn while it moves
		for x in [-34.0, 34.0]:
			v.add_light(sill() + Vector2(x, 6.0), 26.0, 46.0, Color(1.0, 0.55, 0.15), 0.4 + 1.2 * maxf(0.0, sin(t * 11.0 + x)))
	fx.draw(v)

## Which maker's a hull model has ("" for one nobody walks into).
static func maker_of(db, model: String) -> String:
	if not made.has(model):
		made[model] = ""
		for h in db.data.HULLS:
			if "vx_ship_" + str(h.key) == model:
				made[model] = load("res://src/stations/ship_layout.gd").kits(str(h.get("brand", h.key)))[0]
	return made[model]
static var made := {}

## The ramp or stairs under a hull drawn whole, its sill at `at` on ground z.
static func outside(v, maker: String, at: Vector2, k: float, z := 0.0, order = null):
	if k > 0.0:
		put(v, Parts.KITS[maker].parts, maker, at, k, z, true, order)

## Every part of a kit where k puts it. order: of its sill.
static func put(v, parts: Array, maker: String, at: Vector2, k: float, z := 0.0, bare := false, order = null):
	var y: float = at.y if order == null else float(order)
	var ps: Array = []            # where each part's joint is, and its axes, for those that hang on it
	var i := 0
	for q in parts:
		i += 1
		var on: Array = ps[int(q.on)] if q.has("on") else [Vector3.ZERO, Basis.IDENTITY]
		var s := sample(q.get("keys", []), k)
		var off: Vector3 = q.at + Vector3(s[3], s[4], s[5])
		var p: Vector3 = on[0] + on[1] * off
		var b: Basis = on[1] * turned(s[0], s[1], s[2])
		ps.append([p, b])
		var door := bool(q.get("door", false))
		if not q.has("m") or ((door or q.has("aboard")) and bare) or k < float(q.get("from", 0.0)):
			continue
		var way := b
		if q.get("run", false):
			way = b * Basis(Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1))
		elif int(q.get("side", 1)) < 0:
			way = b * Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1))
		var pv: Vector3 = q.get("pv", Vector3.ZERO)
		if q.has("ram"):                       # a rod: its aft end on the part, pointing back at the post
			var to: Vector3 = on[0] + on[1] * (q.ram as Vector3)
			var d := (to - q.at as Vector3).normalized()
			way = Basis(Vector3(1, 0, 0), d, Vector3(1, 0, 0).cross(d))
			p = to
		var upto := INF
		var ground := z
		match str(q.get("clip", "")):
			"sill":
				upto = (pv.x + off.y) * 0.5
			"pocket":
				upto = (float(q.w) - absf(p.x)) * 0.5
			"sink":
				ground = z + float(q.w) * U
		var o := y - 6.0 + i * 0.05
		if door:
			o = y + float(q.at.y) * U + 0.3 + i * 0.01 + (0.0 if is_zero_approx(s[1]) else 9.0)
		elif q.has("tall"):
			o = y + float(q.tall)
		elif b.y.z > 0.6:
			o = y + 0.4 + i * 0.05                # a hinged ramp, standing
		v.put_limb("vx_gw_%s_%s" % [maker, q.m], Vector3(at.x + p.x * U, at.y + p.y * U, z + p.z * U), way, pv * 0.5, 1.0, 0.0, o, ground, upto)

static func turned(pitch: float, yaw: float, roll: float) -> Basis:
	return Basis(Vector3(0, 0, 1), deg_to_rad(yaw)) * Basis(Vector3(1, 0, 0), deg_to_rad(pitch)) * Basis(Vector3(0, 1, 0), deg_to_rad(roll))

## [pitch, yaw, roll, dx, dy, dz] at k, eased from key to key.
static func sample(keys: Array, k: float) -> Array:
	if keys.is_empty():
		return [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	var a: Array = keys[0]
	for b in keys:
		if k < float(b[0]):
			var u := smoothstep(float(a[0]), float(b[0]), k)
			return range(1, 7).map(func(i): return lerpf(_at(a, i), _at(b, i), u))
		a = b
	return range(1, 7).map(func(i): return _at(a, i))

static func _at(key: Array, i: int) -> float:
	return float(key[i]) if i < key.size() else 0.0
