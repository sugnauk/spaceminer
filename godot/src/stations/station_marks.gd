extends RefCounted
## The landmarks of a station's deck: what the big set pieces on its roof are
## when you walk through them. station_plans.gd says where each stands; the
## models are art/voxel/pipeline/deck_marks.py and station_marks.py (vx_sm_*).
##
## Built through the room's own add_prop / add_static / lamp / glow, so any
## room made on exchange.gd can hold them. Rects are room space (world units).

const ShipLayout := preload("res://src/stations/ship_layout.gd")
const Vary := preload("res://src/art/vx_vary.gd")

const PIT := 27.0               # how deep a dock's floor lies (18 voxels, vx_sm_pit)
const V := 1.5
const NAMES := {"garden": "GARDENS", "drydock": "DRY DOCK", "dish": "LISTENING ARRAY", "court": "THE COURT",
	"breakers": "BREAKER'S YARD", "hatchery": "HATCHERY", "vats": "BREWING VATS", "cradle": "WARSHIP CRADLE"}
## Hulls that come in for work, by the look of the station: mid-size ones, at
## the size they have in your hangar (a dock is 16 tiles by 32).
const HULLS := {"white": ["vx_ship_halberd", "vx_ship_seeker", "vx_ship_nomad"], "clan": ["vx_ship_scrapjaw", "vx_ship_lodestar"],
	"gilt": ["vx_ship_packhorse", "vx_ship_nomad", "vx_ship_halberd"], "": ["vx_ship_lodestar", "vx_ship_packhorse", "vx_ship_seeker"]}
const RAIL_Z := 219.0            # a crane's girder over the quay

var room
var z0 := 0.0
var pits: Array = []            # Rect2 of every sunken floor: no plain floor is laid there
var hoists: Array = []          # {p0, p1, z, at}: crane trolleys that run
var stirs: Array = []           # things that breathe light: [pos, radius, colour, phase]
var laid := {}                  # tiles it has paved
var hulls: Array = []           # [model, pos, angle, lift, order]

func _init(r):
	room = r

## z: the height of the floor it stands on.
func build(kind: String, r: Rect2, salt: int, z := 0.0):
	z0 = z
	call("_" + kind, r, salt)
	# plain deck wherever the landmark left the floor bare
	var T: float = room.T
	for y in range(int(round(r.size.y / T))):
		for x in range(int(round(r.size.x / T))):
			var p := r.position + Vector2(x + 0.5, y + 0.5) * T
			if not laid.has(Vector2i(p / T)) and not pits.any(func(q): return (q as Rect2).has_point(p)):
				_tile("vx_int_dp_isle" if kind == "court" else ("vx_int_floor_hazard" if kind == "drydock" and (x + y) % 9 == 0 else "vx_int_floor_walk"), p)

func _tile(nm: String, p: Vector2):
	laid[Vector2i(p / room.T)] = true
	room.add_static(nm, p, room.HALL_SLOT, 0.0, z0, -9000.0 + p.y)

func _solid(r: Rect2):
	room.solids.append(r)

func _watch(p: Vector2, face: float):
	room.add_spot("watch", p, face, 0)

## A floor sunk below the deck, its far wall and a kerb and rail round it.
func _sink(r: Rect2, floor_nm := "vx_sd_floor_works"):
	var T: float = room.T
	pits.append(r)
	_solid(r.grow(5.0))
	var nx := int(round(r.size.x / T))
	var ny := int(round(r.size.y / T))
	for y in range(ny):
		for x in range(nx):
			var p := r.position + Vector2(x + 0.5, y + 0.5) * T
			var nm := floor_nm if (x + y * 3) % 5 else "vx_sd_floor_steel"
			if y == 0 or y == ny - 1 or x == 0 or x == nx - 1:
				nm = "vx_sd_floor_steel"
			room.add_static(nm, p, room.HALL_SLOT, 0.0, z0 - PIT, -20000.0 + p.y)
	for x in range(nx):
		room.add_static("vx_sm_pit", Vector2(r.position.x + (x + 0.5) * T, r.position.y + 2.0), room.HALL_SLOT, 0.0, z0 - PIT, -15000.0)
		for e in [[r.position.y - 3.0, PI], [r.end.y + 3.0, 0.0]]:
			room.add_prop("vx_int_rail", Vector2(r.position.x + (x + 0.5) * T, e[0]), room.HALL_SLOT, e[1], Vector2.ZERO, z0)
	for y in range(ny):
		for x in [r.position.x - 3.0, r.end.x + 3.0]:
			room.add_prop("vx_int_rail_side", Vector2(x, r.position.y + (y + 0.5) * T), room.HALL_SLOT, 0.0, Vector2.ZERO, z0)

## A hull at p, as big as fits a length and breadth of `fit`.
func _hull(nm: String, p: Vector2, ang: float, lift: float, fit: Vector2, most := 3.0):
	var s = room.vox.sprite(nm)
	if s != null:
		var d: Vector2 = room.Voxel.dims(s) * V
		hulls.append([nm, p, ang, lift, p.y, minf(most, minf(fit.x / d.x, fit.y / d.y))])

## A gantry over a pit: legs either side of it at `along` and a trolley.
func _crane(r: Rect2, upright: bool, along: float):
	var c := r.get_center()
	var ends: Array
	if upright:
		ends = [Vector2(r.position.x - 30.0, along), Vector2(r.end.x + 30.0, along)]
	else:
		ends = [Vector2(along, r.position.y - 32.0), Vector2(along, r.end.y + 32.0)]
	var ang := 0.0 if upright else PI * 0.5
	for e in ends:
		_solid(Rect2(e - (Vector2(24, 35) if upright else Vector2(35, 24)), Vector2(48, 70) if upright else Vector2(70, 48)))
		room.add_big(["vx_sm_leg"], e, ang, z0, 40.0, 150.0, (e as Vector2).y + 24.0)
		room.add_big(["vx_sm_leg_top"], e, ang, z0 + 75.0 * V, 40.0, 150.0, (e as Vector2).y + 24.1)
	var L: float = (ends[0] as Vector2).distance_to(ends[1])
	var n := int(ceil(L / 175.0))
	for i in range(n):
		var u := (i + 0.5) / n
		var p: Vector2 = (ends[0] as Vector2).lerp(ends[1], u)
		room.add_big(["vx_sm_girder"], p, ang, z0 + RAIL_Z, 90.0, RAIL_Z / V + 34.0, maxf(ends[0].y, ends[1].y) if upright else p.y + L / n * 0.5)
	hoists.append({"p0": (ends[0] as Vector2).lerp(ends[1], 0.2), "p1": (ends[0] as Vector2).lerp(ends[1], 0.8), "z": z0 + RAIL_Z - 56.0, "at": c.x * 0.01, "o": 2.0})

## Staging at p, in its two halves (one sheet can't hold it whole).
static func staging(on, p: Vector2, ang: float, z: float):
	for e in [["vx_sm_scaffold_l", -24.0], ["vx_sm_scaffold_r", 24.0]]:
		on.add_prop(e[0], p + Vector2.from_angle(ang) * float(e[1]), on.HALL_SLOT, ang, Vector2.ZERO, z)

func _drydock(r: Rect2, salt: int):
	var T: float = room.T
	var up := r.size.y > r.size.x
	var pit := r.grow_individual(-2.0 * T, -2.0 * T, -2.0 * T, -2.0 * T)
	_sink(pit)
	var c := pit.get_center()
	var set_: Array = HULLS.get(room.kit, HULLS[""])
	var ang := -PI * 0.5 if up else 0.0
	var fwd := Vector2.from_angle(ang)
	_hull(set_[salt % set_.size()], c, ang, z0 - PIT + 16.0, Vector2(maxf(pit.size.x, pit.size.y) * 0.96, minf(pit.size.x, pit.size.y) * 0.96), ShipLayout.hull_k("M"))
	for k in [-2.4, -0.8, 0.8, 2.4]:
		room.add_prop("vx_sm_block", c + fwd * k * 3.0 * T, room.HALL_SLOT, 0.0 if not up else PI * 0.5, Vector2.ZERO, z0 - PIT, c.y - 200.0)
	# staging along both flanks, cranes over it, stores on the quay
	for s in [-1.0, 1.0]:
		for k in [-1.0, 1.0]:
			if up:
				staging(room, Vector2(c.x + s * (pit.size.x * 0.5 - 18.0), c.y + k * 7.0 * T), PI * 0.5, z0 - PIT)
			elif s < 0.0:
				staging(room, Vector2(c.x + k * 7.5 * T, pit.position.y + 18.0), 0.0, z0 - PIT)
	var span := pit.size.y if up else pit.size.x
	for k in [-0.36, 0.3]:
		_crane(pit, up, (c.y if up else c.x) + span * k)
	for q in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(-0.5, 0.5), Vector2(0.5, 0.5)]:
		var p: Vector2 = c + q * (r.size - Vector2(1.7, 1.7) * T)
		room.lamp(p)
		if (salt + int(q.x * 2.0) + int(q.y * 4.0)) % 2 == 0:
			room.add_prop("vx_int_crate_2x2", p, room.HALL_SLOT, 0.0, Vector2(30, 24))
		else:
			room.add_prop("vx_int_clut_barrels", p, room.HALL_SLOT, 0.0, Vector2(20, 14))
	room.lamp(c)
	room.glow(c, 150.0, Color(1.0, 0.7, 0.35, 0.2))
	for k in [-0.18, 0.18]:
		if up:
			_watch(Vector2(r.position.x + 0.8 * T, c.y + r.size.y * k), 0.0)
			_watch(Vector2(r.end.x - 0.8 * T, c.y + r.size.y * k), PI)
		else:
			_watch(Vector2(c.x + r.size.x * k, r.end.y - 0.8 * T), -PI * 0.5)

func _cradle(r: Rect2, salt: int):
	var T: float = room.T
	var pit := r.grow(-1.5 * T)
	_sink(pit, "vx_sd_floor_steel")
	var c := pit.get_center()
	_hull("vx_vharr_cruiser", c, -PI * 0.5, z0 - PIT + 14.0, Vector2(pit.size.y * 0.92, pit.size.x * 0.7))
	for s in [-1.0, 1.0]:
		for k in range(4):
			var p := Vector2(c.x + s * (pit.size.x * 0.5 - 34.0), pit.position.y + (k + 0.6) * pit.size.y / 4.2)
			var ang := 0.0 if s < 0.0 else PI
			room.add_prop("vx_sm_clamp", p, room.HALL_SLOT, ang, Vector2.ZERO, z0 - PIT)
			room.add_prop("vx_sm_clamp_top", p, room.HALL_SLOT, ang, Vector2.ZERO, z0 - PIT + 51.0 * V, p.y + 0.1)
	for k in [-0.3, 0.0, 0.3]:
		var p := c + Vector2(0, pit.size.y * k)
		room.lamp(p)
		stirs.append([p, 130.0, Color(1.0, 0.12, 0.22, 0.3), k * 5.0 + salt])

## What holds the grass in where it meets the floor: field stones along each
## open side of a lawn's tile, a rounded piece on a corner (then true: the tile
## itself is floor).
func _lawn_edge(grass: Callable, x: int, y: int, p: Vector2) -> bool:
	var o: float = -9000.0 + p.y + room.T + 1.0          # over the floor tile south of it
	var open: Array = [Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, 0)].map(func(d): return not grass.call(x + d.x, y + d.y))
	for k in range(4):
		if open[k] and open[(k + 1) % 4]:
			room.add_static("vx_sm_edge_corner", p, room.HALL_SLOT, k * PI * 0.5, z0, o)
			return true
	for k in range(4):
		if open[k]:
			var out := Vector2(0, 1).rotated(k * PI * 0.5)
			room.add_static("vx_sm_edge" + ["", "_v2", "_v3"][Vary.cell_hash(x, y, 13) % 3], p + out * 7.0 * V, room.HALL_SLOT, k * PI * 0.5, z0, o)
	return false

## Beds under glass, paths between them and a pond in the middle.
func _garden(r: Rect2, salt: int):
	var T: float = room.T
	var nx := int(round(r.size.x / T))
	var ny := int(round(r.size.y / T))
	var grass := func(x: int, y: int) -> bool:
		return str(room.kit) != "hive" and absi(2 * x + 1 - nx) >= 4 and absi(2 * y + 1 - ny) >= 4 and mini(mini(x, y), mini(nx - 1 - x, ny - 1 - y)) >= 1
	for y in range(ny):
		for x in range(nx):
			var p := r.position + Vector2(x + 0.5, y + 0.5) * T
			var green: bool = grass.call(x, y)
			if green and _lawn_edge(grass, x, y, p):
				green = false                   # a rounded corner lies on the floor
			_tile(("vx_sm_lawn" + ["", "", "_v2", "_v3"][Vary.cell_hash(x, y, 7) % 4]) if green else "vx_int_dp_isle" + ["", "_v2", "_v3"][Vary.cell_hash(x, y, 7) % 3], p)
			# grass grows up to the path in tufts
			if green and Vary.cell_hash(x, y, 9) % 7 == 0:
				room.add_prop("vx_int_clut_grass", p + Vector2(Vary.cell_hash(x, y, 10) % 13 - 6, Vary.cell_hash(x, y, 11) % 13 - 6), room.HALL_SLOT, 0.0, Vector2.ZERO, z0)
	for q in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(-0.5, 0.5), Vector2(0.5, 0.5), Vector2(-0.13, -0.5), Vector2(0.13, -0.5), Vector2(-0.13, 0.5), Vector2(0.13, 0.5)]:
		var tp: Vector2 = r.get_center() + q * (r.size - Vector2(4.4, 4.4) * T)
		room._tree(tp)
	# glazed walls north and at the sides, a gap in each for the path
	for x in range(0, nx - 1, 2):
		if absi(x + 1 - nx / 2) <= 1:
			continue
		var wx := r.position.x + (x + 1.0) * T
		room.add_prop("vx_sm_pane", Vector2(wx, r.position.y + 4.0), room.HALL_SLOT, 0.0, Vector2(48, 8), z0)
	for y in range(0, ny - 1, 2):
		if absi(y + 1 - ny / 2) <= 1:
			continue
		for s in [0, 1]:
			room.add_prop("vx_sm_pane", Vector2(r.position.x + 4.0 if s == 0 else r.end.x - 4.0, r.position.y + (y + 1.0) * T), room.HALL_SLOT, PI * 0.5 if s == 0 else -PI * 0.5, Vector2(8, 48), z0)
	for x in [0.02, 0.27, 0.73, 0.98]:
		room.add_prop("vx_sm_rib", Vector2(lerpf(r.position.x, r.end.x, x), r.position.y + 12.0), room.HALL_SLOT, 0.0, Vector2(16, 18), z0)
	for y in [0.3, 0.72, 0.97]:
		room.add_prop("vx_sm_rib", Vector2(r.position.x + 12.0, lerpf(r.position.y, r.end.y, y)), room.HALL_SLOT, -PI * 0.5, Vector2(18, 16), z0)
		room.add_prop("vx_sm_rib", Vector2(r.end.x - 12.0, lerpf(r.position.y, r.end.y, y)), room.HALL_SLOT, PI * 0.5, Vector2(18, 16), z0)
	var c := r.get_center()
	room.add_prop("vx_sm_pond", c, room.HALL_SLOT, 0.0, Vector2(84, 58), z0, c.y - 20.0)
	room.lamp(c + Vector2(0, 40))
	stirs.append([c, 70.0, Color(0.3, 0.85, 1.0, 0.2), 0.0])
	var gx := 5.4 * T
	var gy := 4.0 * T
	var n := salt
	for j in range(-3, 4):
		for i in range(-2, 3):
			var p := c + Vector2(i * gx, j * gy)
			if i == 0 or (j == 0 and absi(i) != 1) or absf(p.y - c.y) > r.size.y * 0.5 - 1.8 * T or absf(p.x - c.x) > r.size.x * 0.5 - 2.0 * T:
				continue
			n += 1
			room.add_prop("vx_sm_bed" + ["", "_v2", "_v3", "_v4"][n % 4], p, room.HALL_SLOT, 0.0, Vector2(78, 42), z0)
			if (i + j) % 2 == 0:
				room.lamp(p + Vector2(0, 30))
	for s in [-1.0, 1.0]:
		var b := c + Vector2(s * 1.6 * T, 2.4 * T)
		room.add_prop("vx_decor_bench", b, room.HALL_SLOT, 0.0, Vector2(20, 10))
		room.add_spot("sit", b + Vector2(4.5, 3.0), PI * 0.5, 0)
		_watch(c + Vector2(s * 2.1 * T, 0), PI if s > 0.0 else 0.0)

func _dish(r: Rect2, _salt: int):
	var T: float = room.T
	var c := r.get_center()
	var nx := int(round(r.size.x / T))
	var ny := int(round(r.size.y / T))
	for y in range(ny):
		for x in range(nx):
			var p := r.position + Vector2(x + 0.5, y + 0.5) * T
			var d := ((p - c) / T).length()
			_tile("vx_sd_floor_works" if d < 9.4 else ("vx_int_floor_hazard" if d < 10.4 else "vx_int_floor_walk"), p)
	_solid(Rect2(c - Vector2(108, 75), Vector2(216, 150)))
	room.add_big(["vx_sm_dish_l", "vx_sm_dish_r"], c, 0.0, z0, 156.0, 118.0, c.y + 96.0)
	_solid(Rect2(c - Vector2(72, 104), Vector2(144, 208)))
	room.lamp(c + Vector2(0, 150))
	stirs.append([c + Vector2(0, 10), 230.0, Color(0.2, 0.8, 1.0, 0.24), 1.0])
	# the listeners' desks, racks and spare parts round it
	for i in range(8):
		var a := i * TAU / 8.0 + PI / 8.0
		var p := c + Vector2(cos(a) * (r.size.x * 0.5 - 1.4 * T), sin(a) * (r.size.y * 0.5 - 1.4 * T))
		if i % 2 == 0:
			room.add_prop("vx_int_rack" if i % 4 == 0 else "vx_int_hangar_terminal", p, room.HALL_SLOT, 0.0, Vector2(26, 12))
		else:
			room.add_prop("vx_int_terminal", p, room.HALL_SLOT, 0.0, Vector2(14, 8))
			_watch(p + Vector2(0, 16), -PI * 0.5)
		if i % 2 == 0:
			room.lamp(p)

## The court under the dome: a round terrace, trees and a fountain.
func _court(r: Rect2, _salt: int):
	var T: float = room.T
	var c := r.get_center()
	var h := r.size * 0.5
	var nx := int(round(r.size.x / T))
	var ny := int(round(r.size.y / T))
	for y in range(ny):
		for x in range(nx):
			var p := r.position + Vector2(x + 0.5, y + 0.5) * T
			var e := ((p - c) / (h - Vector2(T, T))).length()
			if e < 1.0:
				_tile("vx_int_floor_plaza" if e < 0.55 else "vx_int_dp_isle" + ["", "_v2", "_v3", "_v4"][Vary.cell_hash(x, y, 7) % 4], p)
	room.add_prop("vx_int_dp_centre", c, room.HALL_SLOT, 0.0, Vector2(46, 40))
	room.lamp(c + Vector2(0, T))
	stirs.append([c, 90.0, Color(0.3, 0.9, 1.0, 0.24), 0.0])
	for i in range(20):                                      # the dome's ribs, open to the streets
		var a := i * TAU / 20.0 + PI / 20.0
		var p := c + Vector2(cos(a), sin(a)) * (h - Vector2(0.8, 0.8) * T)
		if i % 5 != 2:
			room.add_prop("vx_sm_rib", p, room.HALL_SLOT, a + PI * 0.5, Vector2(16, 16), z0)
		if i % 3 == 0:
			room.lamp(c + Vector2(cos(a), sin(a)) * h * 0.66)
	for i in range(24):
		var a := i * TAU / (8.0 if i < 8 else 16.0)
		var p := c + Vector2(cos(a), sin(a)) * h * (0.4 if i < 8 else 0.74)
		if i % 2 == 0:
			room.add_prop("vx_decor_tree_big" if i % 4 == 0 else "vx_int_planter_big", p, room.HALL_SLOT, 0.0, Vector2(30, 22))
		else:
			room.add_prop("vx_decor_bench", p, room.HALL_SLOT, 0.0, Vector2(20, 10))
			room.add_spot("sit", p + Vector2(4.5, 3.0), PI * 0.5, 0)
			room.add_spot("sit", p + Vector2(-4.5, 3.0), PI * 0.5, 0)

func _breakers(r: Rect2, salt: int):
	var T: float = room.T
	var c := r.get_center()
	_grime(r, "vx_sd_floor_steel", "vx_sd_floor_works")
	# a beaten Vharr warship, cut in two, and what has come off it
	for w in [["vx_vharr_capital_brk_0", Vector2(-0.12, -0.24), 0.35], ["vx_vharr_capital_brk_2", Vector2(0.1, 0.12), 2.5]]:
		var p: Vector2 = c + (w[1] as Vector2) * r.size
		_hull(w[0], p, w[2], z0, Vector2(330, 330), 5.0)
		_solid(Rect2(p - Vector2(110, 106), Vector2(220, 212)))
	var n := salt
	for q in [Vector2(-0.34, -0.42), Vector2(0.34, -0.38), Vector2(-0.34, 0.1), Vector2(0.36, 0.42), Vector2(-0.3, 0.4)]:
		n += 1
		room.add_prop("vx_sm_scrap" + ("_v2" if n % 2 else ""), c + q * r.size, room.HALL_SLOT, 0.0, Vector2(74, 50), z0)
	for q in [Vector2(0.36, -0.1), Vector2(-0.05, 0.42)]:
		var p: Vector2 = c + q * r.size
		room.add_prop("vx_sm_claw", p, room.HALL_SLOT, PI if q.x > 0.0 else 0.0, Vector2(50, 34), z0)
		room.lamp(p)
		_watch(p + Vector2(0, 40), -PI * 0.5)
	stirs.append([c + Vector2(-0.12, -0.05) * r.size, 80.0, Color(1.0, 0.5, 0.15, 0.4), 2.0])
	stirs.append([c + Vector2(0.12, 0.27) * r.size, 70.0, Color(1.0, 0.5, 0.15, 0.4), 4.0])
	room.lamp(c)

func _grime(r: Rect2, a: String, b: String):
	var T: float = room.T
	for y in range(int(round(r.size.y / T))):
		for x in range(int(round(r.size.x / T))):
			var p := r.position + Vector2(x + 0.5, y + 0.5) * T
			_tile(Vary.tile(a if Vary.cell_hash(x, y, 3) % 6 else b, x, y, 5), p)

func _hatchery(r: Rect2, salt: int):
	var T: float = room.T
	_grime(r, "vx_int_floor_walk", "vx_int_floor_walk")
	for j in range(int(r.size.y / (3.6 * T))):
		for i in range(int(r.size.x / (4.4 * T))):
			var p := r.position + Vector2((i + 0.5) * 4.6 + 0.4 + (j % 2) * 0.7, (j + 0.5) * 3.6) * T
			room.add_prop("vx_sm_eggs" + ("_v2" if (i + j + salt) % 2 else ""), p, room.HALL_SLOT, 0.0, Vector2(60, 46), z0)
			stirs.append([p, 72.0, Color(1.0, 0.12, 0.22, 0.32), (i * 1.7 + j * 2.3)])
			if (i + j) % 2 == 0:
				room.lamp(p + Vector2(0, 30))

func _vats(r: Rect2, salt: int):
	var T: float = room.T
	_grime(r, "vx_sd_floor_steel", "vx_sd_floor_works")
	var n := salt
	for q in [Vector2(-0.27, -0.27), Vector2(0.27, -0.27), Vector2(-0.27, 0.27), Vector2(0.27, 0.27)]:
		n += 1
		var p: Vector2 = r.get_center() + q * r.size
		for e in [["_l", -30.75, 0.0], ["_r", 31.5, 0.1]]:
			room.add_prop("vx_sm_vat" + ("_v2" if n % 3 == 0 else "") + str(e[0]), p + Vector2(e[1], 0), room.HALL_SLOT, 0.0, Vector2(56, 98), z0, p.y + float(e[2]))
		stirs.append([p, 140.0, Color(0.25, 1.0, 0.5, 0.26) if n % 3 == 0 else Color(1.0, 0.12, 0.22, 0.3), n * 1.3])
		room.lamp(p + Vector2(0, 74))
		_watch(p + Vector2(0, 76), -PI * 0.5)

# ----------------------------------------------------------------- moving

func draw(v):
	for h in hulls:
		if room.visible_at(h[1], 480.0):
			v.put(h[0], h[1], h[2], float(h[5]), v.engines(Color(0, 0, 0, 1), v.ENGINES_OFF), h[3], h[4])
	for h in hoists:
		var u := 0.5 - 0.5 * cos(room.t * 0.22 + float(h.at))
		var p: Vector2 = (h.p0 as Vector2).lerp(h.p1, u)
		if room.visible_at(p, 130.0, 200.0):
			v.put("vx_sm_hoist", p, 0.0, 1.0, room.tint(room.HALL_SLOT), float(h.z) + sin(room.t * 0.5 + float(h.at)) * 5.0, p.y + float(h.o))

func draw_flow(ci: CanvasItem):
	for s in stirs:
		if not room.visible_at(s[0], float(s[1])):
			continue
		var k := 0.7 + 0.3 * sin(room.t * 1.6 + float(s[3]))
		var c: Color = s[2]
		var r: float = s[1]
		ci.draw_texture_rect(room.pool_tex, Rect2((s[0] as Vector2) - Vector2(r, r * 0.8), Vector2(r * 2.0, r * 1.6)), false, Color(c.r, c.g, c.b, c.a * k))
