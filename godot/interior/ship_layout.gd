extends RefCounted
## The walkable cutaway interior of a bigger hull, laid out on the deck tile
## grid: a glazed nose and bridge with the pilot seat, a habitation room
## with the crafting bench and a bunk, the cargo bay (crates fill it as the
## hold fills) and the stern ramp down to the hangar floor. Used by the
## hangar deck (docked) and, later, flight (walking aboard in space).
##
## Containers in the cargo bay follow how full the hold is.
##
## Grid: 7 tiles wide (cols 0..6), nose at row 0, deck to row 14, ramp rows
## 15..16. Origin: the ship's centre column, nose edge.

const T := 24.0
const DECK_Z := 9.0              # 6 voxels
const COLS := 7
## Rows: [first col, last col, kind]
const ROWS := [
	[1, 5, "nose"], [1, 5, "nose"],
	[1, 5, "bridge"], [1, 5, "bridge"], [1, 5, "bridge"],
	[0, 6, "hab"], [0, 6, "hab"], [0, 6, "hab"], [0, 6, "hab"],
	[0, 6, "cargo"], [0, 6, "cargo"], [0, 6, "cargo"], [0, 6, "cargo"], [0, 6, "cargo"], [0, 6, "cargo"],
]
const RAMP_C0 := 2
const RAMP_C1 := 4
## Hulls with an interior (tier 2 haulers and industrials, every tier 3+).
const INTERIOR := ["nomad", "packhorse", "forge", "tender", "lodestar", "seeker", "dreadminer", "leviathan",
	"bastion", "monarch", "wraith", "eclipse", "paragon", "worldbreaker"]

var hull := ""
var o := Vector2.ZERO            # top-left corner of the grid (world)
var seat_p := Vector2.ZERO
var bench_p := Vector2.ZERO
var cargo_p := Vector2.ZERO
var helm_p := Vector2.ZERO
var solids: Array = []
var statics: Array = []          # [model, pos, angle, lift, order]
var props: Array = []            # [model, pos, angle, lift, order]
var lamps: Array = []

static func has_interior(key: String) -> bool:
	return INTERIOR.has(key)

func _init(key: String, centre: Vector2):
	hull = key
	o = centre - Vector2(COLS * 0.5 * T, 8.0 * T)

func tile(c: float, r: float) -> Vector2:
	return o + Vector2(c * T, r * T)

func row_span(r: int) -> Array:
	return ROWS[r] if r >= 0 and r < ROWS.size() else []

func build(_room, fill := 0.5):
	# deck slabs (baked), the nose model over rows 0..1
	for r in range(ROWS.size()):
		var sp: Array = ROWS[r]
		if sp[2] == "nose":
			continue
		for c in range(sp[0], sp[1] + 1):
			var nm := "vx_int_ship_floor"
			if sp[2] == "cargo":
				nm = "vx_int_ship_cargo"
			elif c == 3 and sp[2] == "hab":
				nm = "vx_int_ship_hall"
			statics.append([nm, tile(c + 0.5, r + 0.5), 0.0, 0.0, -8000.0 + o.y + r * T])
	statics.append(["vx_int_ship_nose", tile(3.5, 1.0), 0.0, 0.0, -8000.0 + o.y])
	statics.append(["vx_int_ship_ramp", tile(3.5, 16.0), 0.0, 0.0, -8000.0 + o.y + 15.0 * T])
	# hull walls: west / east sides of every deck row, the step at row 5,
	# the stern either side of the ramp
	for r in range(2, ROWS.size()):
		var sp2: Array = ROWS[r]
		props.append(["vx_int_hull_ns", tile(sp2[0], r + 0.5), 0.0, 0.0, o.y + (r + 0.5) * T])
		props.append(["vx_int_hull_ns", tile(sp2[1] + 1, r + 0.5), 0.0, 0.0, o.y + (r + 0.5) * T])
		solids.append(Rect2(tile(sp2[0], r) - Vector2(4, 0), Vector2(8, T)))
		solids.append(Rect2(tile(sp2[1] + 1, r) - Vector2(4, 0), Vector2(8, T)))
	for c in [0, 6]:
		props.append(["vx_int_hull_ew", tile(c + 0.5, 5.0), 0.0, 0.0, o.y + 5.0 * T])
		solids.append(Rect2(tile(c, 5.0) - Vector2(0, 4), Vector2(T, 8)))
	for c in range(COLS):
		if c >= RAMP_C0 and c <= RAMP_C1:
			continue
		props.append(["vx_int_hull_ew", tile(c + 0.5, 15.0), 0.0, 0.0, o.y + 15.0 * T])
		solids.append(Rect2(tile(c, 15.0) - Vector2(0, 4), Vector2(T, 8)))
	# nose glass: block its outline
	solids.append(Rect2(tile(1, 0) - Vector2(4, 0), Vector2(8, 2.0 * T)))
	solids.append(Rect2(tile(6, 0) - Vector2(4, 0), Vector2(8, 2.0 * T)))
	solids.append(Rect2(tile(1, 0) - Vector2(0, 4), Vector2(5.0 * T, 14)))
	# bulkheads with open hatches between bridge / hab / cargo
	for r in [5, 9]:
		var sp3: Array = ROWS[r - 1]
		var c0: int = maxi(int(sp3[0]), 1)
		var c1: int = mini(int(sp3[1]), 5)
		for c in range(c0, c1 + 1):
			if c == 3:
				props.append(["vx_int_bulkhead", tile(c + 0.5, r), 0.0, 0.0, o.y + r * T])
				solids.append(Rect2(tile(c, r) - Vector2(0, 3), Vector2(7, 6)))
				solids.append(Rect2(tile(c + 1, r) - Vector2(7, 3), Vector2(7, 6)))
			else:
				props.append(["vx_int_hull_ew", tile(c + 0.5, r), 0.0, 0.0, o.y + r * T])
				solids.append(Rect2(tile(c, r) - Vector2(0, 4), Vector2(T, 8)))
		if r == 9:
			for c in [0, 6]:
				props.append(["vx_int_hull_ew", tile(c + 0.5, r), 0.0, 0.0, o.y + r * T])
				solids.append(Rect2(tile(c, r) - Vector2(0, 4), Vector2(T, 8)))
	# ramp rails
	solids.append(Rect2(tile(RAMP_C0, 15) - Vector2(6, 0), Vector2(6, 2.0 * T)))
	solids.append(Rect2(tile(RAMP_C1 + 1, 15), Vector2(6, 2.0 * T)))
	# engines either side of the ramp
	for ex in [1.0, 6.0]:
		props.append(["vx_int_ship_engine", tile(ex, 15.75), 0.0, 0.0, o.y + 15.75 * T + 18.0])
		solids.append(Rect2(tile(ex, 15.0) - Vector2(18, 0), Vector2(36, 1.6 * T)))
	# bridge: helm, pilot seat, two crew seats
	helm_p = tile(3.5, 2.25)
	props.append(["vx_int_helm", helm_p, 0.0, DECK_Z, helm_p.y])
	solids.append(Rect2(helm_p - Vector2(33, 8), Vector2(66, 14)))
	seat_p = tile(3.5, 3.25)
	props.append(["vx_int_pilot_seat", seat_p, 0.0, DECK_Z, seat_p.y])
	for sx in [1.9, 5.1]:
		var cp := tile(sx, 3.5)
		props.append(["vx_int_crew_seat", cp, 0.0, DECK_Z, cp.y])
		solids.append(Rect2(cp - Vector2(8, 7), Vector2(16, 14)))
	# habitation: crafting bench on the north wall, bunk on the east wall
	bench_p = tile(1.7, 5.6)
	props.append(["vx_int_craft_bench", bench_p, 0.0, DECK_Z, bench_p.y])
	solids.append(Rect2(bench_p - Vector2(24, 9), Vector2(48, 16)))
	var bk := tile(6.45, 7.0)
	props.append(["vx_int_bunk", bk, 0.0, DECK_Z, bk.y + 20.0])
	solids.append(Rect2(bk - Vector2(11, 23), Vector2(22, 46)))
	props.append(["vx_int_plant", tile(0.5, 8.4), 0.0, DECK_Z, o.y + 8.4 * T])
	# cargo bay: containers stacked along both sides
	cargo_p = tile(3.5, 11.5)
	var spots := [Vector2(0.6, 10.0), Vector2(0.6, 11.0), Vector2(0.6, 12.0), Vector2(6.4, 10.0), Vector2(6.4, 11.0),
		Vector2(6.4, 12.0), Vector2(1.5, 10.0), Vector2(5.5, 10.0), Vector2(0.6, 13.2), Vector2(6.4, 13.2)]
	var n := clampi(int(ceil(fill * spots.size())), 0, spots.size())
	for i in range(n):
		var bp := tile(spots[i].x, spots[i].y)
		props.append(["vx_int_cargo_box" if i % 3 != 2 else "vx_int_cargo_box_small", bp, 0.0, DECK_Z, bp.y])
		solids.append(Rect2(bp - Vector2(10, 8), Vector2(20, 16)))
	for r in [3.0, 7.0, 11.5]:
		lamps.append(tile(3.5, r))

## Floor height: the deck, the ramp, or the hangar floor.
func floor_z(p: Vector2) -> float:
	var q := (p - o) / T
	if q.x >= RAMP_C0 and q.x <= RAMP_C1 + 1 and q.y >= 15.0 and q.y <= 17.0:
		return DECK_Z * clampf(1.0 - (q.y - 15.0) / 2.0, 0.0, 1.0)
	var r := int(floor(q.y))
	var sp := row_span(r)
	if not sp.is_empty() and q.x >= float(sp[0]) and q.x <= float(sp[1]) + 1.0:
		return DECK_Z
	return 0.0

func on_deck(p: Vector2) -> bool:
	return floor_z(p) > 0.0

func blocked(box: Rect2, p: Vector2) -> bool:
	for s in solids:
		if s.intersects(box):
			return true
	# the deck's side skirts: a body can't straddle the deck edge, except on
	# the ramp, which joins the deck to the hangar floor
	if _ramp_zone(p):
		return false
	var a := on_deck(box.position)
	for c in [box.position + Vector2(box.size.x, 0), box.position + Vector2(0, box.size.y), box.end, p]:
		if on_deck(c) != a:
			return true
	return false

func _ramp_zone(p: Vector2) -> bool:
	var q := (p - o) / T
	return q.x >= RAMP_C0 and q.x <= RAMP_C1 + 1 and q.y >= 14.0 and q.y <= 17.5

func near(p: Vector2, seated: bool):
	if seated:
		return null
	if p.distance_to(seat_p + Vector2(0, 12)) < 18.0:
		return {"kind": "seat", "p": seat_p}
	if p.distance_to(bench_p + Vector2(0, 14)) < 22.0:
		return {"kind": "bench", "p": bench_p}
	if p.distance_to(cargo_p) < 26.0:
		return {"kind": "cargo", "p": cargo_p}
	return null

func draw_statics(v):
	for st in statics:
		v.put(st[0], st[1], st[2], 1.0, Color(56.0 / 255.0, 0, 0, 1), st[3], st[4])
	for l in lamps:
		v.add_light(l, DECK_Z + 30.0, 120.0, Color(0.85, 0.95, 1.0), 0.5)

func draw_live(v, room):
	for pr in props:
		if room.visible_at(pr[1], 80.0, pr[3]):
			v.put(pr[0], pr[1], pr[2], 1.0, Color(56.0 / 255.0, 0, 0, 1), pr[3], pr[4])
	# engine glow and the helm screens
	for ex in [1.0, 6.0]:
		v.add_light(tile(ex, 16.6), 12.0, 70.0, Color(1.0, 0.55, 0.25), 0.9)
	v.add_light(helm_p, DECK_Z + 14.0, 70.0, Color(0.4, 0.9, 1.0), 0.9)
	v.add_light(bench_p, DECK_Z + 16.0, 50.0, Color(0.4, 0.9, 1.0), 0.6)
