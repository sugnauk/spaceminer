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
## v0.24 role-fitted interiors: each hull gets a plan from its role, size and
## "gear" (plan_for): small fighters a cockpit and a tiny locker, the Hound a
## prisoner cell, stealth hulls a low-key cabin with little storage, miners
## and haulers an industrial fit-out with a big hold, the Lifeline a med bay,
## the Harrow a crew bay with jump seats, everything else quarters, galley,
## armour stands, a weapon wall, fridge, lockers and a med station scaled to
## the hull's class. Storage shows what is in it (drawn live from g.gear):
## guns on the weapon wall, armour on the stands, food in the see-through
## fridge. The cargo bay shows the hold's crates (g.hold) on a half-tile
## grid, one crate cell per 8 voxels, stacked when the bay is full.
##
## v0.25 true scale (#70): the grid follows the hull's real size (hull_k:
## SHIP_K times its class's m/vox over a small ship's), clamped to
## MAX_COLS x MAX_ROWS. Capital decks (30+ rows, 13+ wide) get a 9-wide
## flight deck, a bigger crew deck, then the hold, a shuttle bay with
## small craft parked either side of the aisle, and an engine room.
##
## Grid: COLS tiles wide (cols 0..COLS-1), nose at row 0, deck rows
## 0..deck-1, ramp rows deck..deck+1. Origin: the ship's centre column,
## nose edge. The layout is centred on the given point.

const Vary := preload("res://src/art/vx_vary.gd")
const CargoFx := preload("res://src/art/cargo_fx.gd")
const Armoury := preload("res://src/stations/armoury_wall.gd")
const T := 24.0
const InteriorLight := preload("res://src/art/interior_light.gd")
const V := 1.5
const SUN := Vector2(0.28, 0.5)  # shadow offset per unit of height
const DECK_Z := 9.0              # 6 voxels
## Hull models are drawn this many times flight scale in the hangar, and
## the interior grid follows the scaled model's length and beam.
const SHIP_K := 2.2
## v0.25 true scale: models are built per class at these metres per voxel
## (art/voxel), so a small ship drawn at SHIP_K is to scale with people and
## every bigger class is drawn larger by its m/vox over the small ships'.
const M_PER_VOX := {"S": 0.18, "M": 0.27, "L": 0.45, "XL": 0.72, "X": 1.08}
## Interior grid clamps: wide enough for a 3-room beam, long enough that a
## capital deck is a real walk without becoming a slog.
const MAX_COLS := 21
const MAX_ROWS := 64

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
var plan := "standard"
var cls := "M"
var storage: Array = []          # fittings: {kind, p, w, use, cap, slots}
var crate_props: Array = []      # [model, pos, angle, lift, order, tint]
var crate_solids: Array = []
var crate_sig := ""
var low_key := false
var statics: Array = []          # [model, pos, angle, lift, order, scale]
var props: Array = []            # [model, pos, angle, lift, order]
var lamps: Array = []
var lit := false                 # painted into the room's light map (light())
var big := false                 # a true-scale capital deck (shuttle bay, engine room)
var run_cap := 99                # fittings per side of a row, in tiles
var bay_ships: Array = []        # parked shuttles in a capital deck's bay: [model, pos, len, beam]
## Shuttles a capital deck carries in its aft bay (small hulls, drawn at the
## small ships' scale).
const SHUTTLES := ["vx_ship_sparrow", "vx_ship_hound"]
## v0.47 capitals as mobile bases (flagship.gd): set before build(). A
## carrier's bay shows the ships stowed in its hangar ([hull key, class])
## instead of stock shuttles, and a flight deck console (deck_p) launches
## them in space or stows ships while docked.
var carrier := false
var carried: Array = []
var deck_p := Vector2.ZERO
## v0.191 the deck's own outer walls; off where the real hull stands cut open
## around it (stations/hull_cut.gd) and its plating walls the deck.
var hull_walls := true

## Every hull has an interior now (it used to be the bigger ones only).
static func has_interior(key: String) -> bool:
	return key != ""

## How many times a class's models are drawn over a small ship's, for true
## scale: S 1, M 1.5, L 2.5, XL 4, X 6.
static func class_scale(c: String) -> float:
	return float(M_PER_VOX.get(c, 0.18)) / 0.18

## Hangar draw scale of a hull model of this class (wu per model voxel / V).
static func hull_k(c: String) -> float:
	return SHIP_K * class_scale(c)

## Deck size for a hull: [cols, deck rows], from its model's true-scale
## footprint (dims = [length voxels, beam voxels], drawn at hull_k(cls)).
static func size_for(dims: Vector2, c := "S") -> Vector2i:
	var k := hull_k(c)
	var length := dims.x * V * k / T
	var beam := dims.y * V * k / T
	var cl := clampi(int(floor(beam * 0.85)), 3, MAX_COLS)
	if cl % 2 == 0:
		cl -= 1
	var d := clampi(int(round(length)) - 1, 5, MAX_ROWS)
	return Vector2i(cl, d)

## Interior plan for a hull (content.json HULLS entry).
static func plan_for(h: Dictionary) -> String:
	var key := str(h.get("key", ""))
	var role := str(h.get("role", "")).to_lower()
	var gear := str(h.get("gear", "")).to_lower() if h.get("gear") != null else ""
	if key == "lifeline" or gear.contains("med bay"):
		return "med"
	if key == "harrow" or gear.contains("crew bay"):
		return "dropship"
	if key == "hound" or gear.contains("prisoner"):
		return "hound"
	if str(h.get("cls", "M")) == "S" and (role.contains("fighter") or role.contains("interceptor")):
		return "fighter"
	if h.get("stealth") == true:
		return "stealth"
	for w in ["miner", "mining", "ore collector", "hauler", "transport", "salvager"]:
		if role.contains(w):
			return "industrial"
	return "standard"

## Size of a fit-out by hull class: 0 small .. 3 capital.
static func size_rank(c: String) -> int:
	return {"S": 0, "M": 1, "L": 2, "XL": 3, "X": 3}.get(c, 1)

## Fittings wanted, in priority order (the room takes as many as fit).
static func fittings(p: String, c: String) -> Dictionary:
	var k := size_rank(c)
	var stands: Array = []
	for i in range(k + 1):
		stands.append("stand")
	var lockers: Array = []
	for i in range(k + 1):
		lockers.append("locker")
	match p:
		"fighter":
			return {"hall": ["tiny_locker"]}
		"hound":
			return {"cell": ["cell", "tiny_locker"], "hall": []}
		"stealth":
			return {"hab": ["bench", "bunk", "wall", "stand", "fridge", "locker"]}
		"industrial":
			# the armoury comes before the comforts; big work hulls carry more of it
			return {"hab": ["bench", "bunk", "wall", "stand", "galley", "fridge", "med_station"] + (["wall", "stand", "stand"] if k >= 2 else []) + lockers}
		"med":
			return {"med": ["med_bed", "med_bed", "med_station", "med_station", "med_bed"],
				"hab": ["bench", "bunk", "wall", "galley", "fridge", "stand", "locker"]}
		"dropship":
			return {"crew": ["jump_seat", "jump_seat", "jump_seat", "jump_seat", "stand", "stand", "stand", "stand", "wall"],
				"hab": ["bench", "bunk", "galley", "fridge", "med_station", "locker"]}
	var hab: Array = ["bench", "bunk", "wall", "fridge", "stand", "med_station", "galley"] + stands.slice(1) + lockers
	if k >= 2:
		hab += ["bunk", "wall", "fridge"]
	if k >= 3:
		# capital decks: a second crew quarter's worth
		hab += ["bunk", "bunk", "galley", "med_station", "locker", "locker", "wall"]
	# v0.87: runabouts too short for a hab deck (the Skiff) keep a tiny locker in the hall
	return {"hab": hab, "hall": ["tiny_locker"]}

## Footprint in tiles [wide, rows], model, solid depth (wu) per fitting.
const FIT := {
	"bench": [2, 1, "vx_int_craft_bench"], "wall": [2, 1, "vx_arm_wall"], "galley": [2, 1, "vx_int_galley"],
	"fridge": [1, 1, "vx_int_fridge_0"], "locker": [1, 1, "vx_int_locker"], "tiny_locker": [1, 1, "vx_int_locker_tiny"],
	"stand": [1, 1, "vx_arm_pod"], "med_station": [1, 1, "vx_int_med_station"], "bunk": [1, 2, "vx_int_bunk"],
	"med_bed": [1, 2, "vx_int_med_bed"], "jump_seat": [1, 1, "vx_int_jump_seat"], "cell": [2, 2, "vx_int_cell"],
}
## What each fitting stores (gear.gd reads these as the ship's capacity).
const GUNS_PER_WALL := 4
const FOOD_PER_FRIDGE := 12
const MEDS_PER_STATION := 8
const TINY_LOCKER := {"guns": 1, "food": 2, "meds": 2}

func _init(key: String, centre: Vector2, dims := Vector2(72, 40), h := {}):
	hull = key
	plan = plan_for(h) if not h.is_empty() else "standard"
	cls = str(h.get("cls", "M"))
	low_key = plan == "stealth"
	var sz := size_for(dims, cls)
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
	# a story flagship's bridge is an arena (`arena`: rows, site_finale.gd)
	var arena := int(h.get("arena", 0))
	var bridge := arena if arena > 0 else (2 if deck < 9 else 3)
	var rest := deck - nose - bridge
	# rooms aft of the bridge, fore to aft: [kind, rows]
	var rooms: Array = []
	if plan == "fighter" or deck < 9:
		rooms = [["hall", rest - 1], ["cargo", 1]] if rest >= 3 else [["hall", rest]]
	elif plan == "hound":
		rooms = [["cell", 2], ["hall", rest - 3], ["cargo", 1]] if rest >= 5 else [["hall", rest]]
	else:
		var front: Array = []
		if plan == "med":
			front = [["med", 3 if rest >= 9 else 2]]
		elif plan == "dropship":
			front = [["crew", 3 if rest >= 9 else 2]]
		var used := 0
		for f in front:
			used += int(f[1])
		# true-scale decks are long: big hulls get a bigger crew deck
		var hab := clampi(rest / 2, 3, 5) if rest < 20 else clampi(rest / 3, 5, 14)
		if plan == "stealth" or plan == "industrial":
			hab = 3
		hab = clampi(hab, 1, maxi(1, rest - used - 2))
		big = deck >= 30 and cols >= 13
		if big:
			# capital decks: hold, a shuttle bay, an engine room by the ramp
			var eng := 3
			var avail := rest - used - hab - eng
			var cargo := maxi(10, avail - 20) if plan == "industrial" else 10
			cargo = mini(cargo, avail)
			var bay := avail - cargo
			if bay < 14:
				cargo += bay
				bay = 0
			rooms = front + [["hab", hab], ["cargo", cargo]]
			if bay > 0:
				rooms.append(["bay", bay])
			rooms.append(["engine", eng])
			if hab >= 6:
				run_cap = 6
		else:
			rooms = front + [["hab", hab], ["cargo", maxi(0, rest - used - hab)]]
	var kinds: Array = []
	for r in range(nose):
		kinds.append("nose")
	for r in range(bridge):
		kinds.append("bridge")
	for rm in rooms:
		for i in range(maxi(0, int(rm[1]))):
			kinds.append(rm[0])
	while kinds.size() < deck:
		kinds.append("cargo")
	rows.clear()
	# a capital deck's bridge is a 9-wide flight deck up front
	var inset := (1 if cols >= 5 else 0) if cols < 13 else (cols - 9) / 2
	for r in range(deck):
		var kind: String = kinds[r]
		var narrow := kind == "nose" or kind == "bridge"
		var ins := inset if narrow else 0
		if arena > 0 and kind == "bridge":
			ins = maxi(0, (cols - 15) / 2)
		rows.append([ins, cols - 1 - ins, kind])
	o = centre - Vector2(cc * T, (deck + 2) * 0.5 * T)

## The service channels sunk in the deck under a grate: one down either side
## of the aisle through the hold and the shuttle bay, more of them on a wide
## deck (models in art/voxel/pipeline/ship_depth.py).
func channel_at(c: int, r: int) -> bool:
	if cols < 7 or not str(rows[r][2]) in ["cargo", "bay", "engine"]:
		return false
	var d := absf(c + 0.5 - cc)
	return absf(d - 2.0) < 0.6 if cols < 13 else absf(d - 3.0) < 0.6 or absf(d - 7.0) < 0.6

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
	var ns := float(int(rows[0][1]) - int(rows[0][0]) + 1 + (2 if int(rows[0][0]) > 0 else 0)) / 7.0
	# deck slabs (baked), the nose model over the nose rows
	for r in range(rows.size()):
		var sp: Array = rows[r]
		if sp[2] == "nose":
			continue
		for c in range(sp[0], sp[1] + 1):
			var nm := "vx_int_ship_floor"
			if sp[2] == "cargo" or sp[2] == "bay":
				nm = "vx_int_ship_cargo"
			elif sp[2] != "bridge" and absf(c + 0.5 - cc) < 0.6:
				nm = "vx_int_ship_hall"
			if channel_at(c, r):
				nm = "vx_sd_sh_chan_v2" if r % 4 == 1 else "vx_sd_sh_chan"
			statics.append([Vary.tile(nm, c, r), tile(c + 0.5, r + 0.5), 0.0, 0.0, -8000.0 + o.y + r * T, 1.0])
	var nose_rows := last_row("nose") + 1
	statics.append(["vx_int_ship_nose", tile(cc, nose_rows * 0.5), 0.0, 0.0, -8000.0 + o.y, minf(1.0, ns)])
	statics.append(["vx_int_ship_ramp", tile(cc, deck + 1.0), 0.0, 0.0, -8000.0 + o.y + deck * T, minf(1.0, maxf(0.75, ns))])
	# hull walls: west / east sides of every deck row past the nose
	for r in range(nose_rows, rows.size()):
		var sp2: Array = rows[r]
		props.append(["vx_int_hull_ns", tile(sp2[0], r + 0.5), 0.0, 0.0, o.y + (r + 0.5) * T, true])
		props.append(["vx_int_hull_ns", tile(sp2[1] + 1, r + 0.5), 0.0, 0.0, o.y + (r + 0.5) * T, true])
		solids.append(Rect2(tile(sp2[0], r) - Vector2(4, 0), Vector2(8, T)))
		solids.append(Rect2(tile(sp2[1] + 1, r) - Vector2(4, 0), Vector2(8, T)))
	# the step where the narrow bridge meets the full-width rooms
	var wide0 := last_row("bridge") + 1
	if wide0 < rows.size() and int(rows[wide0 - 1][0]) > 0:
		var ins := int(rows[wide0 - 1][0])
		for c in range(cols):
			if c >= ins and c < cols - ins:
				continue
			props.append([Vary.tile("vx_int_hull_ew", c, wide0, 27), tile(c + 0.5, wide0), 0.0, 0.0, o.y + wide0 * T])
			solids.append(Rect2(tile(c, wide0) - Vector2(0, 4), Vector2(T, 8)))
	# a bridge wider than the nose glass (`arena`): plate either side of it
	if wide0 > 0 and int(rows[wide0 - 1][0]) < int(rows[0][0]):
		for c in range(int(rows[wide0 - 1][0]), int(rows[wide0 - 1][1]) + 1):
			if c >= int(rows[0][0]) and c <= int(rows[0][1]):
				continue
			props.append([Vary.tile("vx_int_hull_ew", c, nose_rows, 27), tile(c + 0.5, nose_rows), 0.0, 0.0, o.y + nose_rows * T])
			solids.append(Rect2(tile(c, nose_rows) - Vector2(0, 4), Vector2(T, 8)))
	# the stern either side of the ramp
	for c in range(cols):
		if c >= ramp_c0 and c <= ramp_c1:
			continue
		props.append(["vx_int_hull_ew", tile(c + 0.5, deck), 0.0, 0.0, o.y + deck * T, true])
		solids.append(Rect2(tile(c, deck) - Vector2(0, 4), Vector2(T, 8)))
	# nose glass: block its outline
	var n0: Array = rows[0]
	solids.append(Rect2(tile(n0[0], 0) - Vector2(4, 0), Vector2(8, nose_rows * T)))
	solids.append(Rect2(tile(n0[1] + 1, 0) - Vector2(4, 0), Vector2(8, nose_rows * T)))
	solids.append(Rect2(tile(n0[0], 0) - Vector2(0, 4), Vector2((n0[1] - n0[0] + 1) * T, 14)))
	# bulkheads with open hatches between bridge / hab / cargo
	for r in range(1, rows.size()):
		var kind: String = rows[r][2]
		var prev: String = rows[r - 1][2]
		if kind == prev or prev == "nose" or kind == "hall" or prev == "hall" or kind == "bridge":
			continue
		var sp3: Array = rows[r - 1]
		var c0: int = maxi(int(sp3[0]), 0)
		var c1: int = mini(int(sp3[1]), cols - 1)
		for c in range(c0, c1 + 1):
			if absf(c + 0.5 - cc) < 0.6:
				props.append(["vx_int_bulkhead", tile(c + 0.5, r), 0.0, 0.0, o.y + r * T])
				solids.append(Rect2(tile(c, r) - Vector2(0, 3), Vector2(4, 6)))
				solids.append(Rect2(tile(c + 1, r) - Vector2(4, 3), Vector2(4, 6)))
			else:
				props.append([Vary.tile("vx_int_hull_ew", c, r, 28), tile(c + 0.5, r), 0.0, 0.0, o.y + r * T])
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
	var bw := int(rows[b0][1]) - int(rows[b0][0]) + 1 + (2 if int(rows[b0][0]) > 0 else 0)
	helm_p = tile(cc, b0 + 0.25)
	props.append(["vx_int_helm", helm_p, 0.0, DECK_Z, helm_p.y])
	solids.append(Rect2(helm_p - Vector2(minf(33.0, (bw - 2) * T * 0.5), 8), Vector2(minf(66.0, (bw - 2) * T), 14)))
	seat_p = tile(cc, b0 + 1.25)
	props.append(["vx_int_pilot_seat", seat_p, 0.0, DECK_Z, seat_p.y])
	if bw >= 7:
		for sx in [cc - 1.6, cc + 1.6]:
			var cp := tile(sx, b0 + 1.5)
			props.append(["vx_int_crew_seat", cp, 0.0, DECK_Z, cp.y])
			solids.append(Rect2(cp - Vector2(8, 7), Vector2(16, 14)))
	lamps.append(tile(cc, b0 + 1.0))
	# rooms: fittings along both sides of the centre aisle (fittings())
	var want: Dictionary = fittings(plan, cls)
	for kind in ["cell", "crew", "med", "hab", "hall"]:
		var r0 := first_row(kind)
		if r0 < 0 or not want.has(kind):
			continue
		furnish(r0, last_row(kind), want[kind], 1 if kind == "crew" or kind == "hall" else 2)
		lamps.append(tile(cc, (r0 + last_row(kind)) * 0.5 + 0.5))
	if not has_bench:
		# small jets: a fold-down bench by the hatch
		var hall := maxi(first_row("hall"), b0 + 2)
		bench_p = tile(cc, mini(hall, deck - 1) + 0.3)
	var h0 := first_row("hab")
	if h0 >= 0 and plan != "industrial" and not low_key:
		var pp := tile(cc - 0.5, last_row("hab") + 0.85)
		if not blocked(Rect2(pp - Vector2(5, 5), Vector2(10, 10)), pp):
			props.append(["vx_int_plant", pp, 0.0, DECK_Z, pp.y])
	if big:
		build_capital()
	if carrier:
		# the flight deck console: at the head of the bay, or by the hold on
		# a deck without one
		var r0 := first_row("bay")
		if r0 < 0:
			r0 = first_row("cargo")
		if r0 < 0:
			r0 = deck - 2
		deck_p = tile(cc + 1.5, r0 + 0.35)
		props.append(["vx_int_bay_console", deck_p, 0.0, DECK_Z, deck_p.y])
		solids.append(Rect2(deck_p - Vector2(6, 5), Vector2(12, 10)))
		lamps.append(deck_p)
	# cargo bay: the hold's crates (refresh_crates), lit down the middle
	var k0 := first_row("cargo")
	cargo_p = tile(cc, deck - 1.0)
	if k0 >= 0:
		cargo_p = tile(cc, (k0 + deck) * 0.5)
		lamps.append(cargo_p)
	if _room != null and _room.get("g") != null and _room.g != null and _room.g.get("hold") != null:
		refresh_crates(_room.g.hold)
	elif k0 >= 0:
		_fill_boxes(k0, fill)

## A capital deck's aft sections: shuttles parked in the bay either side of
## the aisle and a row of drive units in the engine room.
func build_capital():
	var run := side_run()
	var b0 := first_row("bay")
	if b0 >= 0:
		var b1 := last_row("bay")
		var list: Array = []
		if carrier:
			for c in carried:
				list.append(["vx_ship_" + str(c[0]), str(c[1])])
		else:
			for m in SHUTTLES:
				list.append([m, "S"])
		# ships park either side of the aisle, nose forward, in pairs down
		# the bay; what doesn't fit the floor is still aboard, just not drawn
		var y := float(b0) + 0.4
		var side := 0
		var pair_len := 0.0
		for it in list:
			var m: String = it[0]
			var kk := hull_k(str(it[1])) * V / T
			var d := shuttle_dims(m)
			var ln := d.x * kk
			var bm := d.y * kk
			if bm > float(run) - 0.6:
				continue
			if y + ln > float(b1) + 0.6:
				break
			var cx := float(run) * 0.5 if side == 0 else float(cols) - float(run) * 0.5
			var p := tile(cx, y + ln * 0.5)
			bay_ships.append([m, p, ln * T, bm * T, hull_k(str(it[1]))])
			solids.append(Rect2(p - Vector2(bm, ln) * T * 0.42, Vector2(bm, ln) * T * 0.84))
			pair_len = maxf(pair_len, ln)
			side += 1
			if side > 1:
				side = 0
				y += pair_len + 0.5
				pair_len = 0.0
		lamps.append(tile(cc, (b0 + b1) * 0.5))
	var e0 := first_row("engine")
	if e0 >= 0:
		var x := 1.0
		while x < cols - 0.5:
			if absf(x - cc) > 2.0:
				var p := tile(x, e0 + 1.4)
				props.append(["vx_int_ship_engine", p, 0.0, DECK_Z, p.y + 18.0])
				solids.append(Rect2(p - Vector2(16, 14), Vector2(32, 26)))
			x += 2.5
		lamps.append(tile(cc, e0 + 1.0))

## A shuttle's model footprint in voxels (from its .json; a guess without).
static func shuttle_dims(m: String) -> Vector2:
	var f := FileAccess.open("res://assets/voxel/%s.json" % m, FileAccess.READ)
	if f == null:
		return Vector2(70, 50)
	var d = JSON.parse_string(f.get_as_text())
	f.close()
	if d is Dictionary:
		return Vector2(float(d.get("w", 70)), float(d.get("h", 50))) * float(d.get("fine", 1.0))
	return Vector2(70, 50)

## Rows of the cargo bay crates may use (ends a row short of the stern).
func cargo_rows(k0: int) -> int:
	var k1 := last_row("cargo")
	return maxi(1, (k1 - k0) if k1 == deck - 1 else (k1 - k0 + 1))

## Without the hold module (previews): plain containers by fill.
func _fill_boxes(k0: int, fill: float):
	var spots: Array = []
	for r in range(k0, k0 + cargo_rows(k0)):
		spots.append(Vector2(0.6, r + 0.6))
		spots.append(Vector2(cols - 0.6, r + 0.6))
	var n := clampi(int(ceil(fill * spots.size())), 0, spots.size())
	for i in range(n):
		var bp := tile(spots[i].x, spots[i].y)
		crate_props.append(["vx_int_crate_2x2", bp, 0.0, DECK_Z, bp.y, Color(56.0 / 255.0, 0, 0, 1)])

## Tiles of floor each side of the centre aisle.
func side_run() -> int:
	return maxi(1, int(floor(cc - 0.5)))

## Place fittings along both sides of rows r0..r1, `every` rows apart; what
## doesn't fit is left out. Returns the fittings left over.
func furnish(r0: int, r1: int, items: Array, every := 2) -> Array:
	var queue: Array = items.duplicate()
	var run := mini(side_run(), run_cap)
	var r := r0
	while r <= r1 and not queue.is_empty():
		var hgt := mini(every if every > 1 else 1, r1 - r + 1)
		for side in [0, 1]:
			var x := 0
			var i := 0
			while i < queue.size():
				var f: Array = FIT[queue[i]]
				var w: int = f[0]
				var rr: int = f[1]
				# deep fittings stand against the hull so they never wall off
				# the walkway in front of the others
				if x + w <= run and rr <= maxi(hgt, 1) and r + rr - 1 <= r1 and (rr == 1 or x == 0):
					place(str(queue[i]), side, x, r)
					x += w
					queue.remove_at(i)
				else:
					i += 1
		r += maxi(1, every)
	return queue

func place(kind: String, side: int, x: int, r: int):
	var f: Array = FIT[kind]
	var w: int = f[0]
	var rr: int = f[1]
	var cx := (x + w * 0.5) if side == 0 else (cols - x - w * 0.5)
	var p := tile(cx, r + (0.4 if rr == 1 else rr * 0.5))
	var ang := 0.0
	var model: String = f[2]
	var half := Vector2(w * T * 0.42, 8.0) if rr == 1 else Vector2(w * T * 0.3, rr * T * 0.47)
	var order := p.y
	match kind:
		"stand", "jump_seat":
			ang = PI * 0.5 if kind == "stand" else 0.0
			half = Vector2(7, 6)
		"cell":
			half = Vector2(w * T * 0.46, rr * T * 0.45)
			# the cell is walk-in: only its back and sides are solid
			solids.append(Rect2(p + Vector2(-half.x, -half.y), Vector2(half.x * 2.0, 6)))
			solids.append(Rect2(p + Vector2(-half.x, -half.y), Vector2(4, half.y * 2.0)))
			solids.append(Rect2(p + Vector2(half.x - 4, -half.y), Vector2(4, half.y * 2.0)))
		"bench":
			has_bench = true
			bench_p = p
		"bunk", "med_bed":
			order = p.y + 20.0
	if kind != "cell":
		solids.append(Rect2(p - half, half * 2.0))
	if not kind in ["stand", "fridge", "wall"]:
		props.append([model, p, ang, DECK_Z, order])
	var e := {"kind": kind, "p": p, "w": w, "use": p + Vector2(0, half.y + 9.0), "ang": ang, "order": order}
	match kind:
		"wall":
			var slots: Array = []
			for i in range(GUNS_PER_WALL):
				slots.append(p + Vector2((-12 + i * 8) * V, 3.0))
			e.slots = slots
		"cell", "med_bed", "bunk":
			e.use = p + Vector2(0, half.y + 9.0) if kind != "cell" else p + Vector2(0, half.y * 0.2)
	storage.append(e)

## Gear capacity of this fit-out: {guns, food, meds, stands}.
func capacity() -> Dictionary:
	var out := {"guns": 0, "food": 0, "meds": 0, "stands": 0, "lockers": 0}
	for e in storage:
		match str(e.kind):
			"wall":
				out.guns += GUNS_PER_WALL
			"fridge":
				out.food += FOOD_PER_FRIDGE
			"med_station":
				out.meds += MEDS_PER_STATION
			"stand":
				out.stands += 1
			"locker":
				out.lockers += 1
			"tiny_locker":
				out.guns += int(TINY_LOCKER.guns)
				out.food += int(TINY_LOCKER.food)
				out.meds += int(TINY_LOCKER.meds)
				out.lockers += 1
	return out

func count(kind: String) -> int:
	var n := 0
	for e in storage:
		if str(e.kind) == kind:
			n += 1
	return n

## Lay the hold's open crates out on the cargo bay floor: one crate cell is
## half a tile; each side of the aisle is its own grid; what doesn't fit is
## stacked a layer up (three layers at most). Only redone when the crates
## change.
func refresh_crates(hold):
	var k0 := first_row("cargo")
	var lots: Array = hold.lots()
	var sig := str(lots)
	if sig == crate_sig:
		return
	crate_sig = sig
	crate_props.clear()
	crate_solids.clear()
	if k0 < 0 or lots.is_empty():
		return
	var depth := cargo_rows(k0) * 2
	var run := side_run()
	var w := run * 2
	# lots alternate sides of the aisle; what overflows one side tries the
	# other, then the next layer up
	var queues: Array = [[], []]
	for i in range(lots.size()):
		queues[i % 2].append(lots[i])
	for layer in range(3):
		for side in [0, 1]:
			var left: Array = queues[side]
			queues[side] = []
			if left.is_empty():
				continue
			var pk: Dictionary = hold.pack(left, w * depth, w)
			var x0 := 0.0 if side == 0 else float(cols - run)
			for c in pk.crates:
				var cxy := Vector2(x0 + (float(c.x) + float(c.w) * 0.5) * 0.5, k0 + (float(c.y) + float(c.h) * 0.5) * 0.5)
				var bp := tile(cxy.x, cxy.y)
				var ang := PI * 0.5 if str(c.size) == "1x2" and int(c.w) == 2 else 0.0
				var lift := DECK_Z + layer * 15.0
				crate_props.append([CargoFx.hold_crate(str(c.id), str(c.size)), bp, ang, lift, bp.y + layer * 0.5, Color(float(c.slot) / 255.0, 0, 0, 1)])
				if layer == 0:
					var hs := Vector2(float(c.w), float(c.h)) * T * 0.25
					crate_solids.append(Rect2(bp - hs, hs * 2.0))
			for c in pk.overflow:
				(queues[1] if side == 0 else queues[0]).append({"id": c.id, "units": c.units})

## Storage drawn with what is in it: a gun in each filled bay of the gun
## walls, a suit standing in each filled pod (stations/armoury_wall.gd),
## the fridge's shelves filled to how much food it holds.
func draw_storage(v, room):
	var guns: Array = []
	var pods: Array = []
	var food := 0
	var gg = room.get("g") if room != null else null
	if gg != null and gg.get("gear") != null:
		var show: Dictionary = gg.gear.display()
		guns = show.guns
		food = int(show.food)
		pods = Armoury.suits(gg)
	var nr = room.get("near") if room != null else null
	var lit_kind := str(nr.get("kind", "")) if nr is Dictionary else ""
	var lit_i := int(nr.get("i", -1)) if nr is Dictionary else -1
	var tint := Color(56.0 / 255.0, 0, 0, 1)
	var gi := 0
	var si := 0
	for e in storage:
		var vis: bool = room.visible_at(e.p, 80.0, DECK_Z)
		match str(e.kind):
			"wall":
				if vis:
					var lit := lit_i - gi if lit_kind == "gun_bay" and lit_i >= gi and lit_i < gi + Armoury.BAYS else -1
					Armoury.draw_wall(v, e.p, guns, gi, tint, DECK_Z, e.order, lit)
				gi += e.slots.size()
			"stand":
				if vis:
					Armoury.draw_pod(v, e.p, pods[si] if si < pods.size() else {}, tint, DECK_Z, e.order, lit_kind == "pod" and lit_i == si)
					if room.get("pod_flash") is Array and int(room.pod_flash[0]) == si:
						Armoury.draw_flash(v, e.p, DECK_Z, float(room.pod_flash[1]))
				si += 1
			"fridge":
				var here := mini(food, FOOD_PER_FRIDGE)
				food -= here
				if vis:
					var shelves := int(ceil(float(here) * 4.0 / float(FOOD_PER_FRIDGE)))
					v.put("vx_int_fridge_%d" % clampi(shelves, 0, 4), e.p, 0.0, 1.0, tint, DECK_Z, e.order)
					v.add_light(e.p + Vector2(0, 4), DECK_Z + 20.0, 30.0, Color(0.6, 0.95, 1.0), 0.5)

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
	for s in crate_solids:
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
	if carrier:
		if p.distance_to(deck_p + Vector2(0, 12)) < 24.0:
			return {"kind": "flight_deck", "p": deck_p}
		for bs in bay_ships:
			if p.distance_to(bs[1]) < float(bs[2]) * 0.5 + 10.0:
				return {"kind": "flight_deck", "p": bs[1]}
	var gi := 0
	var si := 0
	for e in storage:
		# the gun wall's bays and the suit pods are used one by one
		if str(e.kind) == "wall":
			var dx: float = p.x - float(e.p.x)
			var dy: float = p.y - float(e.p.y)
			if absf(dx) < 26.0 and dy > 0.0 and dy < 30.0:
				var k := clampi(int(floor(dx / (8.0 * V) + 2.0)), 0, Armoury.BAYS - 1)
				return {"kind": "gun_bay", "i": gi + k, "p": Armoury.bay_pos(e.p, k)}
			gi += e.slots.size()
			continue
		if str(e.kind) == "stand":
			if p.distance_to(e.use) < 16.0 or p.distance_to(e.p) < 20.0:
				return {"kind": "pod", "i": si, "p": e.p}
			si += 1
			continue
		if str(e.kind) != "bench" and (p.distance_to(e.use) < 18.0 or p.distance_to(e.p) < 28.0):
			# v0.47: bunks rest you and med beds heal you (and set where you wake)
			if str(e.kind) == "bunk" or str(e.kind) == "med_bed":
				return {"kind": str(e.kind), "p": e.p}
			return {"kind": "storage", "what": str(e.kind), "p": e.p}
	if p.distance_to(cargo_p) < 26.0:
		return {"kind": "cargo", "p": cargo_p}
	return null

func draw_statics(v):
	for st in statics:
		v.put(st[0], st[1], st[2], float(st[5]), Color(56.0 / 255.0, 0, 0, 1), st[3], st[4])
	if not lit:
		for l in lamps:
			v.add_light(l, DECK_Z + 30.0, 120.0, Color(0.85, 0.95, 1.0), 0.5)

## v0.153 cosy interiors (src/art/interior_light.gd): paint the cabin into
## the room's light map: a warm pool under each ceiling lamp, a faint cyan
## strip along both walls of every row, cyan at the helm and bench and an
## amber glow at the engines. The live cabin lamps then stop.
func light(lm):
	lit = true
	for l in lamps:
		lm.pool(l, T * (4.2 if big else 3.0), InteriorLight.WARM, 0.85)
	for r in range(rows.size()):
		var sp: Array = rows[r]
		if sp.size() < 2:
			continue
		for c in [float(sp[0]) + 0.15, float(sp[1]) + 0.85]:
			lm.strip(tile(c, r), tile(c, r + 1), T * 0.6, InteriorLight.CYAN, 0.22)
	lm.pool(helm_p, T * 2.0, InteriorLight.CYAN, 0.6)
	if has_bench:
		lm.pool(bench_p, T * 1.6, InteriorLight.CYAN, 0.45)
	for ex in engine_cols():
		lm.pool(tile(ex, deck + 1.2), T * 2.2, InteriorLight.SODIUM, 0.5)

## What the fittings, bulkheads and freight throw on the deck: a mesh of
## [points, colours, indices], drawn over the baked floor (hull_cut.gd).
func shadows(vox) -> Array:
	var b: Array = [PackedVector2Array(), PackedColorArray(), PackedInt32Array()]
	var up := Vector2(0, DECK_Z * vox.view_tan)
	for pr in props + crate_props:
		var s = vox.sprite(str(pr[0]))
		if s == null or (pr.size() > 5 and pr[5] is bool and not hull_walls) or not on_deck(pr[1]):
			continue
		var f: float = V * float(s.get("fine", 1.0))
		var half := Vector2(float(s.w) - 2.0, float(s.h) - 2.0) * f * 0.44
		if absf(sin(float(pr[2]))) > 0.7:
			half = Vector2(half.y, half.x)
		var off := SUN * minf(float(s.depth) * f, 42.0)
		var pts := PackedVector2Array()
		for k in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			pts.append(half * k)
			pts.append(half * k * 0.92 + off)
		var hull := Geometry2D.convex_hull(pts)
		hull.remove_at(hull.size() - 1)
		var mid := half * 0.0
		for q in hull:
			mid += q / float(hull.size())
		var i0: int = b[0].size()
		var n := hull.size()
		for q in hull:
			var out := (q - mid).normalized() * 4.0
			b[0].append(pr[1] - up + q - out * 0.4)
			b[1].append(Color(0.01, 0.01, 0.02, 0.4))
			b[0].append(pr[1] - up + q + out)
			b[1].append(Color(0.01, 0.01, 0.02, 0.0))
		for i in range(n):
			var j := (i + 1) % n
			if i >= 2:
				b[2].append_array(PackedInt32Array([i0, i0 + (i - 1) * 2, i0 + i * 2]))
			b[2].append_array(PackedInt32Array([i0 + i * 2, i0 + i * 2 + 1, i0 + j * 2 + 1, i0 + i * 2, i0 + j * 2 + 1, i0 + j * 2]))
	return b

func draw_live(v, room):
	for pr in props:
		if pr.size() > 5 and not hull_walls:
			continue              # the cut-open hull walls the deck itself (hull_cut.gd)
		if room.visible_at(pr[1], 80.0, pr[3]):
			# the ship is parked: its stern engines idle on a pilot light
			v.put(pr[0], pr[1], pr[2], 1.0, v.engines(Color(56.0 / 255.0, 0, 0, 1), v.ENGINES_IDLE), pr[3], pr[4])
	for cp in crate_props:
		if room.visible_at(cp[1], 60.0, cp[3]):
			v.put(cp[0], cp[1], cp[2], 1.0, cp[5], cp[3], cp[4])
	for bs in bay_ships:
		if room.visible_at(bs[1], float(bs[2]), DECK_Z):
			v.put(bs[0], bs[1], -PI * 0.5, float(bs[4]) if bs.size() > 4 else hull_k("S"), v.engines(Color(0, 0, 0, 1), v.ENGINES_IDLE), DECK_Z, bs[1].y + float(bs[2]) * 0.5)
	draw_storage(v, room)
	# engine glow and the helm screens
	for ex in engine_cols():
		v.add_light(tile(ex, deck + 1.6), 12.0, 70.0, Color(1.0, 0.55, 0.25), 0.9)
	v.add_light(helm_p, DECK_Z + 14.0, 70.0, Color(0.4, 0.9, 1.0), 0.9)
	if has_bench:
		v.add_light(bench_p, DECK_Z + 16.0, 50.0, Color(0.4, 0.9, 1.0), 0.6)
