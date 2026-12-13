extends RefCounted
## The walkable cutaway interior of a hull, laid out on the deck tile grid
## and sized to the hull itself (v0.23: every ship has one, drawn to the
## same scale as the hull model in the hangar, SHIP_K):
##  * small jets: a cockpit with the pilot seat, a short aisle and the stern
##    hatch ramp down to the hangar floor;
##  * mid hulls add a habitation room (crafting bench, bunk) and a cargo bay;
##  * big hulls stretch the cargo bay and widen every room.
## Containers in the cargo bay follow how full the hold is.
##
## Grid: COLS tiles wide (cols 0..COLS-1), nose at row 0, deck rows
## 0..deck-1, ramp rows deck..deck+1. Origin: the ship's centre column,
## nose edge. The layout is centred on the given point.

const T := 24.0
const V := 1.5
const DECK_Z := 9.0              # 6 voxels
## Hull models are drawn this many times flight scale in the hangar, and
## the interior grid follows the scaled model's length and beam.
const SHIP_K := 2.2

var hull := ""
var cols := 7
var deck := 15                   # deck rows (the ramp follows)
var rows: Array = []             # per deck row: [first col, last col, kind]
var ramp_c0 := 2
var ramp_c1 := 4
var cc := 3.5                    # centre line (tile units)
var o := Vector2.ZERO            # top-left corner of the grid (world)
var seat_p := Vector2.ZERO
var bench_p := Vector2.ZERO
var cargo_p := Vector2.ZERO
var helm_p := Vector2.ZERO
var has_bench := false
var solids: Array = []
var statics: Array = []          # [model, pos, angle, lift, order, scale]
var props: Array = []            # [model, pos, angle, lift, order]
var lamps: Array = []

## Every hull has an interior now (it used to be the bigger ones only).
static func has_interior(key: String) -> bool:
	return key != ""

## Deck size for a hull: [cols, deck rows], from its model's footprint at
## SHIP_K (dims = [length voxels, beam voxels]).
static func size_for(dims: Vector2) -> Vector2i:
	var length := dims.x * V * SHIP_K / T
	var beam := dims.y * V * SHIP_K / T
	var c := clampi(int(floor(beam * 0.85)), 3, 9)
	if c % 2 == 0:
		c -= 1
	var d := clampi(int(round(length)) - 1, 5, 24)
	return Vector2i(c, d)

func _init(key: String, centre: Vector2, dims := Vector2(72, 40)):
	hull = key
	var sz := size_for(dims)
	cols = sz.x
	deck = sz.y
	cc = cols * 0.5
	ramp_c0 = int(cc) - 1
	ramp_c1 = int(cc) + 1
	if cols == 3:
		ramp_c0 = 0
		ramp_c1 = 2
	# sections: nose, bridge, then a hall (small jets) or hab + cargo
	var nose := 1 if deck < 9 else 2
	var bridge := 2 if deck < 9 else 3
	var rest := deck - nose - bridge
	var hab := 0
	if deck >= 9:
		hab = clampi(rest / 3 + 1, 2, 4)
	rows.clear()
	var inset := 1 if cols >= 5 else 0
	for r in range(deck):
		var kind := "cargo"
		if r < nose:
			kind = "nose"
		elif r < nose + bridge:
			kind = "bridge"
		elif hab == 0:
			kind = "hall"
		elif r < nose + bridge + hab:
			kind = "hab"
		var narrow := kind == "nose" or kind == "bridge"
		rows.append([inset if narrow else 0, cols - 1 - (inset if narrow else 0), kind])
	o = centre - Vector2(cc * T, (deck + 2) * 0.5 * T)

func tile(c: float, r: float) -> Vector2:
	return o + Vector2(c * T, r * T)

func row_span(r: int) -> Array:
	return rows[r] if r >= 0 and r < rows.size() else []

func first_row(kind: String) -> int:
	for r in range(rows.size()):
		if rows[r][2] == kind:
			return r
	return -1

func last_row(kind: String) -> int:
	var out := -1
	for r in range(rows.size()):
		if rows[r][2] == kind:
			out = r
	return out

## Where the ramp meets the hangar floor.
func ramp_foot() -> Vector2:
	return tile(cc, deck + 1.9)

func length_px() -> float:
	return (deck + 2) * T

func build(_room, fill := 0.5):
	var ns := float(cols) / 7.0
	# deck slabs (baked), the nose model over the nose rows
	for r in range(rows.size()):
		var sp: Array = rows[r]
		if sp[2] == "nose":
			continue
		for c in range(sp[0], sp[1] + 1):
			var nm := "vx_int_ship_floor"
			if sp[2] == "cargo":
				nm = "vx_int_ship_cargo"
			elif (sp[2] == "hab" or sp[2] == "hall") and absf(c + 0.5 - cc) < 0.6:
				nm = "vx_int_ship_hall"
			statics.append([nm, tile(c + 0.5, r + 0.5), 0.0, 0.0, -8000.0 + o.y + r * T, 1.0])
	var nose_rows := last_row("nose") + 1
	statics.append(["vx_int_ship_nose", tile(cc, nose_rows * 0.5), 0.0, 0.0, -8000.0 + o.y, minf(1.0, ns)])
	statics.append(["vx_int_ship_ramp", tile(cc, deck + 1.0), 0.0, 0.0, -8000.0 + o.y + deck * T, minf(1.0, maxf(0.75, ns))])
	# hull walls: west / east sides of every deck row past the nose
	for r in range(nose_rows, rows.size()):
		var sp2: Array = rows[r]
		props.append(["vx_int_hull_ns", tile(sp2[0], r + 0.5), 0.0, 0.0, o.y + (r + 0.5) * T])
		props.append(["vx_int_hull_ns", tile(sp2[1] + 1, r + 0.5), 0.0, 0.0, o.y + (r + 0.5) * T])
		solids.append(Rect2(tile(sp2[0], r) - Vector2(4, 0), Vector2(8, T)))
		solids.append(Rect2(tile(sp2[1] + 1, r) - Vector2(4, 0), Vector2(8, T)))
	# the step where the narrow bridge meets the full-width rooms
	var wide0 := last_row("bridge") + 1
	if wide0 < rows.size() and int(rows[wide0 - 1][0]) > 0:
		for c in [0, cols - 1]:
			props.append(["vx_int_hull_ew", tile(c + 0.5, wide0), 0.0, 0.0, o.y + wide0 * T])
			solids.append(Rect2(tile(c, wide0) - Vector2(0, 4), Vector2(T, 8)))
	# the stern either side of the ramp
	for c in range(cols):
		if c >= ramp_c0 and c <= ramp_c1:
			continue
		props.append(["vx_int_hull_ew", tile(c + 0.5, deck), 0.0, 0.0, o.y + deck * T])
		solids.append(Rect2(tile(c, deck) - Vector2(0, 4), Vector2(T, 8)))
	# nose glass: block its outline
	var n0: Array = rows[0]
	solids.append(Rect2(tile(n0[0], 0) - Vector2(4, 0), Vector2(8, nose_rows * T)))
	solids.append(Rect2(tile(n0[1] + 1, 0) - Vector2(4, 0), Vector2(8, nose_rows * T)))
	solids.append(Rect2(tile(n0[0], 0) - Vector2(0, 4), Vector2((n0[1] - n0[0] + 1) * T, 14)))
	# bulkheads with open hatches between bridge / hab / cargo
	for kind in ["hab", "cargo"]:
		var r: int = first_row(kind)
		if r <= 0 or rows[r - 1][2] == kind:
			continue
		var sp3: Array = rows[r - 1]
		var c0: int = maxi(int(sp3[0]), 0)
		var c1: int = mini(int(sp3[1]), cols - 1)
		for c in range(c0, c1 + 1):
			if absf(c + 0.5 - cc) < 0.6:
				props.append(["vx_int_bulkhead", tile(c + 0.5, r), 0.0, 0.0, o.y + r * T])
				solids.append(Rect2(tile(c, r) - Vector2(0, 3), Vector2(7, 6)))
				solids.append(Rect2(tile(c + 1, r) - Vector2(7, 3), Vector2(7, 6)))
			else:
				props.append(["vx_int_hull_ew", tile(c + 0.5, r), 0.0, 0.0, o.y + r * T])
				solids.append(Rect2(tile(c, r) - Vector2(0, 4), Vector2(T, 8)))
	# ramp rails
	solids.append(Rect2(tile(ramp_c0, deck) - Vector2(6, 0), Vector2(6, 2.0 * T)))
	solids.append(Rect2(tile(ramp_c1 + 1, deck), Vector2(6, 2.0 * T)))
	# engines either side of the ramp
	for ex in engine_cols():
		props.append(["vx_int_ship_engine", tile(ex, deck + 0.75), 0.0, 0.0, o.y + (deck + 0.75) * T + 18.0])
		solids.append(Rect2(tile(ex, deck) - Vector2(18, 0), Vector2(36, 1.6 * T)))
	# bridge: helm, pilot seat, crew seats when there is room
	var b0 := first_row("bridge")
	helm_p = tile(cc, b0 + 0.25)
	props.append(["vx_int_helm", helm_p, 0.0, DECK_Z, helm_p.y])
	solids.append(Rect2(helm_p - Vector2(minf(33.0, (cols - 2) * T * 0.5), 8), Vector2(minf(66.0, (cols - 2) * T), 14)))
	seat_p = tile(cc, b0 + 1.25)
	props.append(["vx_int_pilot_seat", seat_p, 0.0, DECK_Z, seat_p.y])
	if cols >= 7:
		for sx in [cc - 1.6, cc + 1.6]:
			var cp := tile(sx, b0 + 1.5)
			props.append(["vx_int_crew_seat", cp, 0.0, DECK_Z, cp.y])
			solids.append(Rect2(cp - Vector2(8, 7), Vector2(16, 14)))
	lamps.append(tile(cc, b0 + 1.0))
	# habitation: crafting bench on the north wall, bunk on the east wall
	var h0 := first_row("hab")
	if h0 >= 0:
		has_bench = true
		bench_p = tile(1.7 if cols >= 5 else cc, h0 + 0.6)
		props.append(["vx_int_craft_bench", bench_p, 0.0, DECK_Z, bench_p.y])
		solids.append(Rect2(bench_p - Vector2(24, 9), Vector2(48, 16)))
		if cols >= 5 and last_row("hab") - h0 >= 2:
			var bk := tile(cols - 0.55, h0 + 2.0)
			props.append(["vx_int_bunk", bk, 0.0, DECK_Z, bk.y + 20.0])
			solids.append(Rect2(bk - Vector2(11, 23), Vector2(22, 46)))
		props.append(["vx_int_plant", tile(0.5, last_row("hab") + 0.4), 0.0, DECK_Z, o.y + (last_row("hab") + 0.4) * T])
		lamps.append(tile(cc, h0 + 2.0))
	else:
		# small jets: a fold-down bench by the hatch
		var hall := maxi(first_row("hall"), b0 + 2)
		bench_p = tile(cc, mini(hall, deck - 1) + 0.3)
		has_bench = false
	# cargo bay: containers stacked along both sides
	var k0 := first_row("cargo")
	cargo_p = tile(cc, deck - 1.0)
	if k0 >= 0:
		cargo_p = tile(cc, (k0 + deck) * 0.5)
		var spots: Array = []
		for r in range(k0, deck - 1):
			spots.append(Vector2(0.6, r + 0.6))
			spots.append(Vector2(cols - 0.6, r + 0.6))
			if cols >= 7:
				spots.append(Vector2(1.5, r + 0.6))
				spots.append(Vector2(cols - 1.5, r + 0.6))
		var n := clampi(int(ceil(fill * spots.size())), 0, spots.size())
		for i in range(n):
			var bp := tile(spots[i].x, spots[i].y)
			props.append(["vx_int_cargo_box" if i % 3 != 2 else "vx_int_cargo_box_small", bp, 0.0, DECK_Z, bp.y])
			solids.append(Rect2(bp - Vector2(10, 8), Vector2(20, 16)))
		lamps.append(cargo_p)

func engine_cols() -> Array:
	return [maxf(0.5, ramp_c0 - 1.0), minf(cols - 0.5, ramp_c1 + 2.0)] if cols >= 5 else [-0.3, cols + 0.3]

## Floor height: the deck, the ramp, or the hangar floor.
func floor_z(p: Vector2) -> float:
	var q := (p - o) / T
	if q.x >= ramp_c0 and q.x <= ramp_c1 + 1 and q.y >= deck and q.y <= deck + 2.0:
		return DECK_Z * clampf(1.0 - (q.y - deck) / 2.0, 0.0, 1.0)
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
	return q.x >= ramp_c0 and q.x <= ramp_c1 + 1 and q.y >= deck - 1.0 and q.y <= deck + 2.5

func near(p: Vector2, seated: bool):
	if seated:
		return null
	if p.distance_to(seat_p + Vector2(0, 12)) < 18.0:
		return {"kind": "seat", "p": seat_p}
	if has_bench and p.distance_to(bench_p + Vector2(0, 14)) < 22.0:
		return {"kind": "bench", "p": bench_p}
	if p.distance_to(cargo_p) < 26.0:
		return {"kind": "cargo", "p": cargo_p}
	return null

func draw_statics(v):
	for st in statics:
		v.put(st[0], st[1], st[2], float(st[5]), Color(56.0 / 255.0, 0, 0, 1), st[3], st[4])
	for l in lamps:
		v.add_light(l, DECK_Z + 30.0, 120.0, Color(0.85, 0.95, 1.0), 0.5)

func draw_live(v, room):
	for pr in props:
		if room.visible_at(pr[1], 80.0, pr[3]):
			v.put(pr[0], pr[1], pr[2], 1.0, Color(56.0 / 255.0, 0, 0, 1), pr[3], pr[4])
	# engine glow and the helm screens
	for ex in engine_cols():
		v.add_light(tile(ex, deck + 1.6), 12.0, 70.0, Color(1.0, 0.55, 0.25), 0.9)
	v.add_light(helm_p, DECK_Z + 14.0, 70.0, Color(0.4, 0.9, 1.0), 0.9)
	if has_bench:
		v.add_light(bench_p, DECK_Z + 16.0, 50.0, Color(0.4, 0.9, 1.0), 0.6)
