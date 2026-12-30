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

## Hand-drawn decks (ship_decks.gd): a ship with a row there has its own rooms,
## doors, painted floor, pieces and lamps; `drawn` holds it. Rooms are still
## runs of rows with a bulkhead between them (damage, air, boarding read them
## so), but a hatch can stand anywhere along its bulkhead: door_x().

## v0.240 maker cabins: every deck is built from its hull's own maker's kit
## (art/voxel/pipeline/ship_cabin.py, vx_sc_<maker>_<piece>; mk() names a
## piece). A joint ship has the lead maker's bridge and hold and the partner's
## crew quarters. Lighting: light() paints the cabin's own lamps (LAMPS) into
## a light map of its own, spill() what leaks out round the open hull.

const Vary := preload("res://src/art/vx_vary.gd")
const CargoFx := preload("res://src/art/cargo_fx.gd")
const Armoury := preload("res://src/stations/armoury_wall.gd")
const Decks := preload("res://src/stations/ship_decks.gd")
const Noses := preload("res://src/stations/ship_noses.gd")
const CardTable := preload("res://src/broadside/table.gd")
const T := 24.0
const InteriorLight := preload("res://src/art/interior_light.gd")
const Gangway := preload("res://src/art/gangway.gd")
const Moves := preload("res://src/stations/ship_moves.gd")
const V := 1.5
const CRATE_CELLS := {"2x2": Vector2(2, 2), "1x2": Vector2(1, 2), "1x1": Vector2(1, 1)}
const SLAB := 11                 # rows of a painted deck to a model (ship_decks.py)
const SLAB_Z := 6.75             # they are thin: they lie at the top of the deck
const SUN := Vector2(0.28, 0.5)  # shadow offset per unit of height
const DECK_Z := 9.0              # 6 voxels
## Hull models are drawn this many times flight scale in the hangar, and
## the interior grid follows the scaled model's length and beam.
const SHIP_K := 2.2
## v0.25 true scale: models are built per class at these metres per voxel
## (art/voxel), so a small ship drawn at SHIP_K is to scale with people and
## every bigger class is drawn larger by its m/vox over the small ships'.
const M_PER_VOX := {"S": 0.18, "M": 0.27, "L": 0.45, "XL": 0.72, "X": 1.08}
## Hulls drawn bigger than their class, so the rooms aboard sit inside their
## outline: `k` times the size, the stern running on `aft` tiles past the
## ramp's foot, and the share of the beam left with the wings folded. `wide` is how
## far past the widest room the hull beside the deck is cut down with it,
## `tail` how far (tiles) from the middle line the stern stays when she is open.
const GROWN := {
	"sojourn": {"k": 1.1, "aft": 3.0},
	"stevedore": {"k": 1.05, "aft": 2.0},
	"dragline": {"aft": 1.0},
	"cauldron": {"aft": 3.0},
	"dray": {"aft": 4.0},
	"teamster": {"k": 1.1},
	"dredger": {"aft": 5.0},
	"capstan": {"k": 1.05, "aft": 11.0},
	"leviathan": {"aft": 2.0},
	"bastion": {"aft": 2.0},
	"worldbreaker": {"aft": 2.0},
	"derrick": {"aft": 5.0},
	"clydesdale": {"aft": 4.0},
	"albatross": {"k": 1.1, "aft": 1.0},
	"condor": {"k": 1.04, "aft": 5.0},
	"seneschal": {"aft": 4.0},
	"palatine": {"aft": 2.0},
	"paragon": {"aft": 3.0},
	"warhammer": {"aft": 4.0},
	"bombard": {"k": 1.05, "aft": 3.0},
	"poleaxe": {"aft": 1.0},
	"culverin": {"k": 1.05, "aft": 5.0},
	"nocturne": {"aft": 5.5},
	"cormorant": {"aft": 3.0},
	"forge": {"k": 1.25, "aft": 1.0},
	"tender": {"k": 1.1, "aft": 3.0},
	"harrow": {"k": 1.3, "aft": 1.0},
	"aurelia": {"k": 1.15, "aft": 3.0},
	"blackcap": {"k": 1.35, "aft": 4.0},
	"broadsword": {"k": 1.3, "folded": 0.7},
	"chamberlain": {"k": 1.3},
	"consul": {"k": 1.1},
	"duskwing": {"k": 1.4, "folded": 0.6},
	"heron": {"k": 1.4, "aft": 4.2, "folded": 0.45},
	"lodestar": {"k": 1.45},
	"quarryman": {"k": 1.1},
	"strix": {"k": 1.35, "aft": 1.0, "folded": 0.85},
	"nightjar": {"k": 1.4, "aft": 2.0, "folded": 0.79},
	"cataphract": {"k": 1.15},
	"cutter": {"k": 1.15},
	"eclipse": {"k": 1.35},
	"ghostrunner": {"k": 1.35},
	"halberd": {"k": 1.45},
	"hawkmoth": {"k": 1.4, "folded": 0.83},
	"kestrel": {"k": 1.2},
	"kingfisher": {"k": 1.08, "aft": 1.0},
	"lancer": {"k": 1.35},
	"lifeline": {"k": 1.1},
	"mule": {"k": 1.25},
	"pilgrim": {"k": 1.25},
	"scrapjaw": {"k": 1.15},
	"seeker": {"k": 1.6},
	"sparrow": {"k": 1.35},
	"wraith": {"k": 1.15},
	"talon": {"k": 1.75, "aft": 2.0, "folded": 0.8},
	"swift": {"k": 1.15},
	"vesper": {"k": 1.55},
	"gemini": {"k": 1.2, "aft": 1.0},
	"barnacle": {"k": 1.25},
	"outrider": {"k": 1.4, "aft": 1.0},
	"gaff": {"k": 1.3},
	"starling": {"k": 1.2},
	"flint": {"k": 1.3},
	"tusker": {"k": 1.15},
	"stiletto": {"k": 1.5},
	"partisan": {"k": 1.45, "aft": 1.0},
	"petrel": {"k": 1.05},
	"tern": {"k": 1.1},
	"drover": {"k": 1.05},
	"mistral": {"k": 1.2},
	"samara": {"k": 1.62, "aft": 4.5, "folded": 0.64},
	"cantor": {"k": 1.5, "aft": 2.9, "folded": 0.6, "tail": 2.9},
	"chorale": {"k": 1.25, "aft": 1.0, "tail": 3.7, "wide": 2.2},
	"arbour": {"k": 1.4, "aft": 6.2},
	"merlin": {"k": 1.6, "aft": 0.75},
	"goshawk": {"k": 1.31, "aft": 3.75},
	"gyrfalcon": {"aft": 11.0},
	"buckler": {"k": 1.6, "aft": 1.0},
	"mace": {"k": 1.3, "aft": 3.0},
	"claymore": {"aft": 5.0},
	"margrave": {"k": 0.75, "aft": 10.5, "wide": 9.0},
	"turbot": {"k": 1.4, "aft": 5.1, "wide": 3.0},
	"scythe": {"k": 1.1, "aft": 5.35},
	"sirocco": {"k": 1.47, "aft": 3.0},
	"katar": {"k": 1.5, "aft": 2.05},
	"glaive": {"k": 1.47, "aft": 2.45},
}
## Interior grid clamps: wide enough for a 3-room beam, long enough that a
## capital deck is a real walk without becoming a slog.
const MAX_COLS := 21
const MAX_ROWS := 64

## A maker's word in content.json `brand` -> its kit.
const MAKERS := {"optimus": "opt", "wartech": "war", "helix": "hlx", "atlas": "atl", "corvane": "crv", "umbra": "umb",
	"tidewright": "tid", "halcyon": "hal", "security": "hlx", "unregistered": "opt",
	"thessil": "ths", "oruun": "oru", "rust": "opt", "vharr": "umb", "concord": "hlx"}   # faction ships: the kit nearest their own look
## Each maker's light: ceiling lamps [colour, strength], the strip under the
## wall lining [colour, strength].
const LAMPS := {
	"opt": [Color(1.0, 0.7, 0.4), 0.95, Color(1.0, 0.55, 0.16), 0.34],
	"war": [Color(1.0, 0.8, 0.6), 0.85, Color(1.0, 0.2, 0.12), 0.36],
	"hlx": [Color(1.0, 0.84, 0.64), 0.56, Color(0.3, 0.82, 1.0), 0.32],
	"atl": [Color(1.0, 0.76, 0.48), 0.9, Color(1.0, 0.7, 0.34), 0.3],
	"crv": [Color(1.0, 0.8, 0.54), 0.95, Color(1.0, 0.72, 0.3), 0.36],
	"umb": [Color(1.0, 0.78, 0.6), 0.75, Color(0.62, 0.3, 1.0), 0.5],
	"tid": [Color(1.0, 0.76, 0.48), 0.92, Color(1.0, 0.62, 0.32), 0.34],
	"hal": [Color(1.0, 0.78, 0.52), 0.92, Color(1.0, 0.74, 0.36), 0.42],
	"ths": [Color(1.0, 0.82, 0.6), 0.85, Color(1.0, 0.5, 0.7), 0.4],
	"oru": [Color(1.0, 0.84, 0.58), 0.85, Color(1.0, 0.8, 0.36), 0.46],
}

var drawn := {}                  # the ship's own plan, drawn by hand (ship_decks.gd)
var wide := true                 # false aboard a ship you board: pressure doors stand in narrow hatches there (site_breach.gd)
var own_nose := true             # false on a flagship whose bridge is a stage for the finale
var bay: Array = []              # a nose of glass ahead of the hull (ship_noses.gd)
var shaped := false              # its rooms are as wide as the hull is there
var crate_over := 0              # units of cargo the hold had no room to show
var walked: Array = []           # walk()
var maker := "opt"               # whose kit the bridge, hold and structure are
var mate := "opt"                # and the crew quarters
var glows: Array = []            # small lights of the fittings: [pos, radius, colour, strength]
var hull := ""
var cols := 7
var deck := 15                   # deck rows (the ramp follows)
var rows: Array = []             # per deck row: [first col, last col, kind]
var ramp_c0 := 2
var ramp_c1 := 4
var cc := 3.5                    # centre line (tile units)
var hx := 3.5                    # the pilot's own line: the same, but for a cockpit out to one side
var hb := 2                      # the first row of the bridge
var o := Vector2.ZERO            # top-left corner of the grid (world)
var seat_p := Vector2.ZERO
var bench_p := Vector2.ZERO
var cargo_p := Vector2.ZERO
var helm_p := Vector2.ZERO
var has_bench := false
var solids: Array = []
var hatches: Array = []          # deck rows with a bulkhead across them (ship_repair.gd shuts the hatch)
var mends = null                 # ship_repair.gd: the holes in the deck
var plan := "standard"
var cls := "M"
var boards: Array = []           # where a games table stands (broadside/table.gd ABOARD)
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
var way                          # the stern door, ramp and inner doors, moving (art/gangway.gd)
var moves                        # cupboards, drawers, fans, machines (ship_moves.gd)

## The kits of a `brand` ("Optimus Heavy Industries x WarTech Arms"): the
## lead's and the partner's (the same one twice for a single maker).
static func kits(brand: String) -> Array:
	var out: Array = []
	for part in brand.to_lower().split(" x "):
		for w in MAKERS:
			if part.contains(w):
				out.append(MAKERS[w])
	if out.is_empty():
		out.append("war")        # nobody's in particular: a warship
	return [out[0], out[-1]]

## The model of a cabin piece, from the kit of the room it stands in.
func mk(piece: String, room := "") -> String:
	return "vx_sc_%s_%s" % [mate if room in ["hab", "crew", "med"] else maker, piece]

## Whether a model is this piece in any maker's kit ("nose", "ramp"...).
static func is_piece(nm: String, piece: String) -> bool:
	return nm.begins_with("vx_sc_") and nm.get_slice("_", 3) == piece

## A length of partition: mostly plain panel, the odd screen or cupboard.
func wall_at(c: int, r: int, room := "") -> String:
	var h := Vary.cell_hash(c, r, 28) % 100
	return mk("wall" if h < 45 else ("wall_v2" if h < 65 else "wall_v3"), room)

## A length of bulkhead, in the manner of the door in it.
func bulk_at(c: int, r: int, prev: String, room: String) -> String:
	var by := mk("x", prev).get_slice("_", 2)
	if wide and Gangway.Parts.WAYS.has(by + "_s"):
		return "vx_gw_%s_wall_%d" % [by, posmod(c + r, 2)]
	return wall_at(c, r, room)

## Every hull has an interior now (it used to be the bigger ones only).
static func has_interior(key: String) -> bool:
	return key != ""

## How many times a class's models are drawn over a small ship's, for true
## scale: S 1, M 1.5, L 2.5, XL 4, X 6.
static func class_scale(c: String, key := "") -> float:
	return float(M_PER_VOX.get(c, 0.18)) / 0.18 * float(GROWN.get(key, {}).get("k", 1.0))

## Hangar draw scale of a hull model of this class (wu per model voxel / V).
static func hull_k(c: String, key := "") -> float:
	return SHIP_K * class_scale(c, key)

## How far (tiles) a hull's middle stands north of its deck's (ramp and
## all), its stern over the ramp's foot; len_t: its length in tiles.
static func hull_ahead(key: String, len_t: float, deck_rows: int) -> float:
	return maxf(0.0, len_t - float(deck_rows + 2)) * 0.5 - float(GROWN.get(key, {}).get("aft", 0.0))


## Deck size for a hull: [cols, deck rows], from its model's true-scale
## footprint (dims = [length voxels, beam voxels], drawn at hull_k(cls)).
## h: the content.json entry; its "deck_w" (share of the beam, 0.85 if left
## out) keeps the deck of a wide-winged ship inside its body.
## A deck drawn by hand in its hull's own shape brings its own size (`own`).
static func size_for(dims: Vector2, c := "S", h := {}) -> Vector2i:
	var own := Decks.own_size(str(h.get("key", ""))) if int(h.get("arena", 0)) <= 0 else Vector2i.ZERO
	if own != Vector2i.ZERO:
		return own
	var k := hull_k(c)
	var length := dims.x * V * k / T
	var beam := dims.y * V * k / T
	var cl := clampi(int(floor(beam * float(h.get("deck_w", 0.85)))), 3, MAX_COLS)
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

## Footprint in tiles [wide, rows] per fitting; the models are the maker's
## (mk()), the gun wall and the suit pod the armoury's (armoury_wall.gd).
const FIT := {
	"bench": [2, 1], "wall": [2, 1], "galley": [2, 1], "fridge": [1, 1], "locker": [1, 1], "tiny_locker": [1, 1],
	"stand": [1, 1], "med_station": [1, 1], "bunk": [1, 2], "med_bed": [1, 2], "jump_seat": [1, 1], "cell": [2, 2],
}
## The light a fitting throws: [offset, radius, colour, strength].
const GLOWS := {
	"bench": [Vector2(0, 8), 42.0, Color(1.0, 0.8, 0.55), 0.6], "galley": [Vector2(0, 8), 44.0, Color(1.0, 0.74, 0.42), 0.75],
	"bunk": [Vector2(0, -14), 30.0, Color(1.0, 0.68, 0.36), 0.7], "med_station": [Vector2(0, 8), 30.0, Color(0.5, 1.0, 0.75), 0.4],
	"med_bed": [Vector2(0, -8), 36.0, Color(0.7, 0.95, 1.0), 0.5], "fridge": [Vector2(0, 8), 26.0, Color(0.6, 0.95, 1.0), 0.4],
	"wall": [Vector2(0, 10), 34.0, Color(0.7, 0.9, 1.0), 0.35], "cell": [Vector2(0, 10), 34.0, Color(1.0, 0.25, 0.15), 0.4],
}
## What each fitting stores (gear.gd reads these as the ship's capacity).
const GUNS_PER_WALL := 4
const FOOD_PER_FRIDGE := {"S": 12, "M": 18, "L": 30, "XL": 48}      # by the ship's class: a fair bit, and lots in a big one
const MEDS_PER_STATION := 8
const TINY_LOCKER := {"guns": 1, "food": 2, "meds": 2}

func _init(key: String, centre: Vector2, dims := Vector2(72, 40), h := {}):
	hull = key
	plan = plan_for(h) if not h.is_empty() else "standard"
	cls = str(h.get("cls", "M"))
	low_key = plan == "stealth"
	var kt := kits(str(h.get("brand", h.get("key", ""))))
	maker = kt[0]
	mate = kt[1]
	var sz := size_for(dims, cls, h)
	cols = sz.x
	deck = sz.y
	cc = cols * 0.5
	ramp_c0 = int(cc) - 1
	ramp_c1 = int(cc) + 1
	if cols == 3:
		ramp_c0 = 0
		ramp_c1 = 2
	own_nose = int(h.get("arena", 0)) <= 0
	if own_nose:
		drawn = Decks.plan(key, cols, deck)
	if not drawn.is_empty():
		for rm in drawn.rooms:
			var ins0 := (1 if cols >= 5 else 0) if str(rm[0]) in ["nose", "bridge"] else 0
			var ins1 := ins0
			if rm.size() > 2:        # a deck in the hull's own shape: columns left out either side
				ins0 = int(rm[2])
				ins1 = int(rm[3]) if rm.size() > 3 else ins0
				shaped = true
			for i in range(int(rm[1])):
				rows.append([ins0, cols - 1 - ins1, rm[0]])
		hx = float(drawn.helm[0]) if drawn.has("helm") else cc
		hb = int(drawn.helm[1]) if drawn.has("helm") else first_row("bridge")
		o = centre - Vector2(cc * T, (deck + 2) * 0.5 * T)
		return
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
	hx = cc
	hb = first_row("bridge")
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

## The deck rows with a bulkhead across them: what divides the ship into rooms.
func bulkheads() -> Array:
	var out: Array = []
	if drawn.has("helm"):            # (its rooms lie round the bridge: the plan says where)
		out = drawn.doors.keys()
		out.sort()
		return out
	for r in range(1, rows.size()):
		var kind: String = rows[r][2]
		var prev: String = rows[r - 1][2]
		if not (kind == prev or prev == "nose" or kind == "hall" or prev == "hall" or kind == "bridge"):
			out.append(r)
	return out

## Where along its bulkhead the hatch at this row stands (tile units).
func door_x(r: int) -> float:
	return float(drawn.doors[r]) + 0.5 if not drawn.is_empty() and drawn.doors.has(r) else cc

## Every way through the bulkhead at this row, by column.
func door_cols(r: int) -> Array:
	return [floori(door_x(r))] + drawn.get("ways", {}).get(r, [])

## The wide door that stands at column c of the bulkhead at row r: its maker
## and size (gangway_kits.gd WAYS), or "" where only the old narrow hatch fits.
func way_kind(r: int, c: int) -> String:
	if not wide:
		return ""
	var room := str(rows[r - 1][2])
	var by: String = mk("x", room).get_slice("_", 2)
	var span := bulk_span(r)
	for size in ["b", "s"] if cls in ["L", "XL", "X"] else ["s"]:
		var kind := "%s_%s" % [by, size]
		if not Gangway.Parts.WAYS.has(kind):
			continue
		var n: int = Gangway.SIDE[size]
		var fits := c - n >= int(span[0]) and c + n <= int(span[1])
		for i in range(c - n, c + n + 1):
			fits = fits and not nose_at(i, r)
		for o in door_cols(r):
			fits = fits and (o == c or absi(o - c) > n * 2)
		if fits:
			return kind
	return ""

## The columns a bulkhead reaches across: the wider of the two rooms.
func bulk_span(r: int) -> Array:
	var c0: int = maxi(int(rows[r - 1][0]), 0)
	var c1: int = mini(int(rows[r - 1][1]), cols - 1)
	if shaped and str(rows[r - 1][2]) != "bridge":
		c0 = mini(c0, int(rows[r][0]))
		c1 = maxi(c1, int(rows[r][1]))
	return [c0, c1]

## Where light from a side window stops: every wall across or along her
## decks, with what each hides of the floor behind it (`up` world units).
var _light_walls: Array = []
var _light_up := -1.0
func light_walls(up: float) -> Array:
	if is_equal_approx(up, _light_up):
		return _light_walls
	_light_up = up
	_light_walls = []
	for w in drawn.get("parts", []):
		_light_walls.append(Rect2(tile(w[0], w[1]) - Vector2(5, up), Vector2(10, (float(w[2]) - float(w[1])) * T + up)))
	var shut := bulkheads()
	for r in range(1, deck):
		var a: Array = rows[r - 1]
		var b: Array = rows[r]
		for c in range(mini(a[0], b[0]), maxi(a[1], b[1]) + 1):
			var above := c >= int(a[0]) and c <= int(a[1])
			var below := c >= int(b[0]) and c <= int(b[1])
			var wall := above != below
			if r in shut:
				var span := bulk_span(r)
				wall = wall or (c >= int(span[0]) and c <= int(span[1]) and not nose_at(c, r))
			if wall:
				_light_walls.append(Rect2(tile(c, r) - Vector2(0, up + 3.0), Vector2(T, up + 6.0)))
	return _light_walls

## The first and last column of the bridge.
func bridge_span() -> Array:
	return drawn.helm.slice(2) if drawn.has("helm") else rows[hb].slice(0, 2)

## Whether the nose ahead of the screens reaches a bulkhead here (a bridge
## with rooms ahead of it).
func nose_at(c: int, r: int) -> bool:
	if not drawn.has("helm") or r > hb or r < hb - 3:
		return false
	var s := bridge_span()
	return c >= int(s[0]) and c <= int(s[1])

## Whether that nose lies inside the rooms ahead of it, not beside them.
func nose_in() -> bool:
	return hb > 0 and int(bridge_span()[1]) <= int(rows[hb - 1][1])

## The hull's own side wherever such a deck widens or narrows from one row to
## the next, but where a bulkhead already stands.
func _steps():
	var shut := bulkheads()
	for r in range(1, deck):
		if r in shut:
			continue
		var a: Array = rows[r - 1]
		var b: Array = rows[r]
		for c in range(mini(a[0], b[0]), maxi(a[1], b[1]) + 1):
			if (c >= int(a[0]) and c <= int(a[1])) == (c >= int(b[0]) and c <= int(b[1])):
				continue
			props.append([wall_at(c, r), tile(c + 0.5, r), 0.0, 0.0, o.y + r * T])
			solids.append(Rect2(tile(c, r) - Vector2(0, 4), Vector2(T, 8)))

## Open space between two prongs of the hull (`gap` in the plan): walls down
## both its sides, and the door her cargo used to come in by across the end.
func _gap():
	var x0 := int(drawn.gap[0])
	var n := int(drawn.gap[1])
	var x1 := int(drawn.gap[2])
	for r in range(n):
		var room := str(rows[r][2])
		props.append([mk("side_e", room), tile(x0, r + 0.5), 0.0, 0.0, o.y + (r + 0.5) * T])
		props.append([mk("side", room), tile(x1, r + 0.5), 0.0, 0.0, o.y + (r + 0.5) * T])
	props.append(["vx_sk_%s_gate" % hull, tile((x0 + x1) * 0.5, n), 0.0, 0.0, o.y + n * T])
	solids.append(Rect2(tile(x0, 0) - Vector2(0, 4), Vector2((x1 - x0) * T, n * T + 8.0)))      # (no wider: the points are one tile across)

func in_gap(p: Vector2) -> bool:
	if not drawn.has("gap"):
		return false
	var q := (p - o) / T
	return q.x > float(drawn.gap[0]) and q.x < float(drawn.gap[2]) and q.y < float(drawn.gap[1])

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
		if sp[2] == "nose" or not drawn.is_empty():
			continue
		for c in range(sp[0], sp[1] + 1):
			var kind := str(sp[2])
			var nm := mk("floor", kind)
			if kind in ["cargo", "bay", "engine"]:
				nm = mk("hold")
			elif kind != "bridge" and absf(c + 0.5 - cc) < 0.6:
				nm = mk("hall", kind)
			if not nm.ends_with("_hall") and Vary.cell_hash(c, r) % 100 < 7:
				nm += "_v2"
			if channel_at(c, r):
				nm = "vx_sd_sh_chan_v2" if r % 4 == 1 else "vx_sd_sh_chan"
			statics.append([nm, tile(c + 0.5, r + 0.5), 0.0, 0.0, -8000.0 + o.y + r * T, 1.0])
	if not drawn.is_empty():
		for r in range(0, deck, SLAB):       # one painting, in slabs
			var n := mini(SLAB, deck - r)
			statics.append(["vx_sk_%s_deck_%d" % [hull, r / SLAB], tile(cc, r + n * 0.5), 0.0, SLAB_Z, -8001.0 + o.y + r * T, 1.0, Vector2i(cols, n)])
	var nose_rows := last_row("nose") + 1
	if not Noses.build(self):
		statics.append([mk("nose"), tile(cc, nose_rows * 0.5), 0.0, 0.0, -8000.0 + o.y, minf(1.0, ns)])
	# hull walls: west / east sides of every deck row past the nose
	for r in range(nose_rows, rows.size()):
		var sp2: Array = rows[r]
		props.append([mk("side", str(sp2[2])), tile(sp2[0], r + 0.5), 0.0, 0.0, o.y + (r + 0.5) * T])
		props.append([mk("side_e", str(sp2[2])), tile(sp2[1] + 1, r + 0.5), 0.0, 0.0, o.y + (r + 0.5) * T])
		solids.append(Rect2(tile(sp2[0], r) - Vector2(4, 0), Vector2(8, T)))
		solids.append(Rect2(tile(sp2[1] + 1, r) - Vector2(4, 0), Vector2(8, T)))
	if drawn.has("gap"):
		_gap()
	if drawn.has("helm"):
		_steps()
	else:
		# the step where the narrow bridge meets the full-width rooms
		var wide0 := last_row("bridge") + 1
		if wide0 < rows.size() and int(rows[wide0 - 1][0]) > 0:
			var ins := int(rows[wide0 - 1][0])
			for c in range(int(rows[wide0][0]), int(rows[wide0][1]) + 1):
				if c >= ins and c < cols - ins:
					continue
				props.append([wall_at(c, wide0), tile(c + 0.5, wide0), 0.0, 0.0, o.y + wide0 * T])
				solids.append(Rect2(tile(c, wide0) - Vector2(0, 4), Vector2(T, 8)))
		# and wherever else a deck in its hull's shape narrows or widens without a
		# bulkhead (a gangway between two holds)
		if shaped:
			var shut := bulkheads()
			for r in range(wide0 + 1, deck):
				var i0 := int(rows[r - 1][0])
				var i1 := int(rows[r][0])
				if i0 == i1 or r in shut:
					continue
				for c in range(mini(i0, i1), cols - mini(i0, i1)):
					if c >= maxi(i0, i1) and c < cols - maxi(i0, i1):
						continue
					props.append([wall_at(c, r), tile(c + 0.5, r), 0.0, 0.0, o.y + r * T])
					solids.append(Rect2(tile(c, r) - Vector2(0, 4), Vector2(T, 8)))
		# a bridge wider than the nose glass (`arena`): plate either side of it
		if wide0 > 0 and int(rows[wide0 - 1][0]) < int(rows[0][0]):
			for c in range(int(rows[wide0 - 1][0]), int(rows[wide0 - 1][1]) + 1):
				if c >= int(rows[0][0]) and c <= int(rows[0][1]):
					continue
				props.append([wall_at(c, nose_rows), tile(c + 0.5, nose_rows), 0.0, 0.0, o.y + nose_rows * T])
				solids.append(Rect2(tile(c, nose_rows) - Vector2(0, 4), Vector2(T, 8)))
	# the stern either side of the ramp
	for c in range(int(rows[deck - 1][0]), int(rows[deck - 1][1]) + 1):
		if c >= ramp_c0 and c <= ramp_c1:
			continue
		props.append([mk("wall"), tile(c + 0.5, deck), 0.0, 0.0, o.y + deck * T, true])
		solids.append(Rect2(tile(c, deck) - Vector2(0, 4), Vector2(T, 8)))
	# nose glass: block its outline
	var n0: Array = rows[0]
	solids.append(Rect2(tile(n0[0], 0) - Vector2(4, 0), Vector2(8, nose_rows * T)))
	solids.append(Rect2(tile(n0[1] + 1, 0) - Vector2(4, 0), Vector2(8, nose_rows * T)))
	solids.append(Rect2(tile(n0[0], 0) - Vector2(0, 4), Vector2((n0[1] - n0[0] + 1) * T, 14)))
	if nose_rows == 0:               # rooms ahead of the bridge: a wall across the bow
		for c in range(int(n0[0]), int(n0[1]) + 1):
			if not in_gap(tile(c + 0.5, 0.5)):
				props.append([wall_at(c, 0), tile(c + 0.5, 0), 0.0, 0.0, o.y])
	# bulkheads with open hatches between bridge / hab / cargo
	hatches = bulkheads()
	if way == null:
		way = Gangway.new(self)
	way.lay()
	if drawn.has("porch"):           # a bright frame round every door, and its light on the floor
		for d in way.doors:
			if d.kind == "":
				props.append(["vx_sk_%s_porch" % hull, d.p, 0.0, 0.0, d.p.y + 1.0])
			glows.append([d.p + Vector2(0, 14), T * 1.5, drawn.porch, 1.1])
			glows.append([d.p - Vector2(0, 16), T * 1.3, drawn.porch, 0.8])
	for r in hatches:
		var kind: String = rows[r][2]
		var prev: String = rows[r - 1][2]
		var span := bulk_span(r)
		var taken := {}                       # columns a wide frame stands in
		for d in way.doors:
			if int(d.r) != r or d.kind == "":
				continue
			var side: int = Gangway.SIDE[str(d.kind).get_slice("_", 1)]
			for c in range(int(d.c) - side, int(d.c) + side + 1):
				taken[c] = true
			props.append(["vx_gw_%s_frame" % d.kind, d.p, 0.0, 0.0, o.y + r * T])
			var w := (side + 0.5) * T - float(d.half)
			solids.append(Rect2(d.p + Vector2(-float(d.half) - w, -4), Vector2(w, 8)))
			solids.append(Rect2(d.p + Vector2(float(d.half), -4), Vector2(w, 8)))
		for c in range(int(span[0]), int(span[1]) + 1):
			if nose_at(c, r) or taken.has(c):
				continue             # (the cockpit's own front stands there)
			if c in door_cols(r):
				props.append([mk("hatch", prev), tile(c + 0.5, r), 0.0, 0.0, o.y + r * T])
				solids.append(Rect2(tile(c, r) - Vector2(0, 3), Vector2(4, 6)))
				solids.append(Rect2(tile(c + 1, r) - Vector2(4, 3), Vector2(4, 6)))
			else:
				props.append([bulk_at(c, r, prev, kind), tile(c + 0.5, r), 0.0, 0.0, o.y + r * T])
				solids.append(Rect2(tile(c, r) - Vector2(0, 4), Vector2(T, 8)))
	# ramp rails
	solids.append(Rect2(tile(ramp_c0, deck) - Vector2(6, 0), Vector2(6, 2.0 * T)))
	solids.append(Rect2(tile(ramp_c1 + 1, deck), Vector2(6, 2.0 * T)))
	# engines either side of the ramp
	for ex in engine_cols():
		props.append([mk("engine"), tile(ex, deck + 0.75), 0.0, 0.0, o.y + (deck + 0.75) * T + 18.0])
		solids.append(Rect2(tile(ex, deck) - Vector2(18, 0), Vector2(36, 1.6 * T)))
	# bridge: helm, pilot seat, crew seats when there is room
	var b0 := hb
	var bs := bridge_span()
	var bw := int(bs[1]) - int(bs[0]) + 1 + (2 if int(rows[b0][0]) > 0 or drawn.has("helm") else 0)
	helm_p = tile(hx, b0 + 0.25)
	props.append([mk("helm"), helm_p, 0.0, DECK_Z, helm_p.y])
	solids.append(Rect2(helm_p - Vector2(minf(33.0, (bw - 2) * T * 0.5), 8), Vector2(minf(66.0, (bw - 2) * T), 14)))
	seat_p = tile(hx, b0 + 1.25)
	props.append([mk("seat"), seat_p, 0.0, DECK_Z, seat_p.y])
	if bw >= 7:
		for sx in [hx - 1.6, hx + 1.6]:
			var cp := tile(sx, b0 + 1.5)
			props.append([mk("crew_seat"), cp, 0.0, DECK_Z, cp.y])
			solids.append(Rect2(cp - Vector2(8, 7), Vector2(16, 14)))
	lamps.append(tile(hx, b0 + 1.0))
	# rooms: fittings along both sides of the centre aisle (fittings())
	var want: Dictionary = fittings(plan, cls)
	if not drawn.is_empty():
		want = {}
		_build_drawn()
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
	if h0 >= 0 and drawn.is_empty() and plan != "industrial" and not low_key:
		var pp := tile(cc - 0.5, last_row("hab") + 0.85)
		if not blocked(Rect2(pp - Vector2(5, 5), Vector2(10, 10)), pp):
			props.append([mk("plant", "hab"), pp, 0.0, DECK_Z, pp.y])
	if h0 >= 0 and drawn.is_empty():
		mess(h0, last_row("hab"))
	big = big or (not drawn.is_empty() and first_row("bay") >= 0)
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
		props.append([mk("console"), deck_p, 0.0, DECK_Z, deck_p.y])
		solids.append(Rect2(deck_p - Vector2(6, 5), Vector2(12, 10)))
		lamps.append(deck_p)
	if _room != null and cols >= 7:
		posts()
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
	if moves == null:
		moves = Moves.new(self)
	moves.lay()

## The ship's own partitions, fittings and pieces, where its plan puts them.
func _build_drawn():
	for w in drawn.parts:
		var y := float(w[1])
		while y < float(w[2]) - 0.05:
			var at := tile(w[0], minf(y + 0.5, float(w[2]) - 0.5))
			props.append(["vx_sk_%s_part" % hull, at, 0.0, DECK_Z, at.y + 11.0])
			y += 1.0
		solids.append(Rect2(tile(w[0], w[1]) - Vector2(4, 0), Vector2(8, (float(w[2]) - float(w[1])) * T)))
	for f in drawn.fit:
		_fit(str(f[0]), tile(f[1], f[2]), str(rows[int(f[2])][2]), "vx_sk_%s_%s" % [hull, f[3]] if f.size() > 3 else "")
	for e in drawn.set:
		var p := tile(e[1], e[2])
		var row: float = drawn.get("floor", {}).get(e[0], e[2])
		if str(CardTable.ABOARD.get(hull, "")) == str(e[0]):
			boards.append(p)
		props.append([("vx_sk_" + str(e[0])) if str(e[0]).begins_with("large_") else "vx_sk_%s_%s" % [hull, e[0]], p, 0.0, DECK_Z, tile(0, row).y])
		for b in e.slice(3):
			solids.append(Rect2(tile(b[0], b[1]), Vector2(float(b[2]) - float(b[0]), float(b[3]) - float(b[1])) * T))
	for q in drawn.get("seats", []):
		var p := tile(q[0], q[1])
		props.append([mk("jump_seat"), p, 0.0, DECK_Z, p.y])
		solids.append(Rect2(p - Vector2(7, 6), Vector2(14, 12)))

## A big crew deck's mess: a table with its stools on a rug either side of
## the aisle, where the fittings along the walls leave room.
func mess(r0: int, r1: int):
	var run := (cols - 1) * 0.5
	if r1 - r0 < 4 or run < 3.0:
		return
	for side in [-1.0, 1.0]:
		var p := tile(cc + side * (0.7 + run * 0.5), r1 - 0.6)
		var sz := Vector2(46, 26)
		var foot := Rect2(p - sz * 0.5, sz)
		if solids.any(func(b): return (b as Rect2).grow(14.0).intersects(foot)):
			continue
		statics.append([mk("rug", "hab"), p, 0.0, DECK_Z, -7000.0 + p.y, 1.0])
		props.append([mk("table" if side < 0.0 else "table_v2", "hab"), p, 0.0, DECK_Z, p.y])
		solids.append(foot)
		glows.append([p, T * 2.2, LAMPS[mate][0], 0.6])

## Hull frames along the hold, the bay and the engine room, each with a work
## lamp on its arm. They stand in the wall lining, over the crates.
func posts():
	var r := first_row("cargo")
	while r >= 0 and r < deck:
		if r > 0 and str(rows[r][2]) == str(rows[r - 1][2]):
			var y := o.y + r * T
			props.append([mk("post"), tile(rows[r][0], r) + Vector2(7.5, 0), 0.0, DECK_Z, y + 0.4])
			props.append([mk("post_e"), tile(rows[r][1] + 1, r) - Vector2(7.5, 0), 0.0, DECK_Z, y + 0.4])
			for p in [tile(rows[r][0], r) + Vector2(20, 6), tile(rows[r][1] + 1, r) + Vector2(-20, 6)]:
				glows.append([p, T * 2.7, LAMPS[maker][0], 0.75])
		r += 3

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
				props.append([mk("engine"), p, 0.0, DECK_Z, p.y + 18.0])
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
	_fit(kind, tile(cx, r + (0.4 if rr == 1 else rr * 0.5)), str(rows[r][2]))

## Stand a fitting at p: its model (the maker's, or the ship's own), what of
## it is solid, where you use it and its light.
func _fit(kind: String, p: Vector2, room: String, own := ""):
	var w: int = FIT[kind][0]
	var rr: int = FIT[kind][1]
	var ang := 0.0
	var model := own if own != "" else mk(kind, room)
	var half := Vector2(w * T * 0.42, 8.0) if rr == 1 else Vector2(w * T * 0.3, rr * T * 0.47)
	var order := p.y
	if own != "" and kind == "bunk":
		var s0 := Decks.berth(own)
		half = s0 * T if s0 != Vector2.ZERO else half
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
			order = p.y + (20.0 if own == "" else 0.0)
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
	e.model = model
	storage.append(e)
	var g0: Array = GLOWS.get(kind, [])
	if not g0.is_empty():
		glows.append([p + g0[0], g0[1], g0[2], g0[3]])

## Food packs one of its fridges holds.
func per_fridge() -> int:
	return int(FOOD_PER_FRIDGE.get(cls, FOOD_PER_FRIDGE.XL))

## Gear capacity of this fit-out: {guns, food, meds, stands}.
func capacity() -> Dictionary:
	var out := {"guns": 0, "food": 0, "meds": 0, "stands": 0, "lockers": 0}
	for e in storage:
		match str(e.kind):
			"wall":
				out.guns += GUNS_PER_WALL
			"fridge":
				out.food += per_fridge()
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
	var run := side_run()
	var bays: Array = drawn.get("bays", [[0, k0, run, cargo_rows(k0)], [cols - run, k0, run, cargo_rows(k0)]])
	# lots take the bays in turn (either side of the aisle, or where a drawn
	# deck has them); what overflows one tries the next, then the next layer up
	var queues: Array = bays.map(func(_b): return [])
	for i in range(lots.size()):
		queues[i % bays.size()].append(lots[i])
	for layer in range(3):
		for side in range(bays.size()):
			var left: Array = queues[side]
			var w := int(bays[side][2]) * 2
			queues[side] = []
			if left.is_empty():
				continue
			var pk: Dictionary = hold.pack(left, w * int(bays[side][3]) * 2, w)
			for c in pk.crates:
				var cxy := Vector2(float(bays[side][0]) + (float(c.x) + float(c.w) * 0.5) * 0.5, float(bays[side][1]) + (float(c.y) + float(c.h) * 0.5) * 0.5)
				var bp := tile(cxy.x, cxy.y)
				var ang := PI * 0.5 if str(c.size) == "1x2" and int(c.w) == 2 else 0.0
				var lift := DECK_Z + layer * 15.0
				crate_props.append([CargoFx.hold_crate(str(c.id), str(c.size)), bp, ang, lift, bp.y + layer * 0.5, Color(float(c.slot) / 255.0, 0, 0, 1)])
				if layer == 0:
					var hs := Vector2(float(c.w), float(c.h)) * T * 0.25
					crate_solids.append(Rect2(bp - hs, hs * 2.0))
			var next: Array = queues[(side + 1) % bays.size()]
			for c in pk.overflow:
				if not next.is_empty() and str(next[-1].id) == str(c.id):
					next[-1] = {"id": c.id, "units": int(next[-1].units) + int(c.units)}      # in one lot, so in big crates
				else:
					next.append({"id": c.id, "units": c.units})
	crate_over = 0
	for q in queues:
		for lot in q:
			crate_over += int(lot.units)
	if not drawn.is_empty():
		_strap(bays)

## Straps over the stacks of a drawn deck's hold: one to a tile, on every
## other row, where four cells stand equally high.
func _strap(bays: Array):
	var high := {}                   # half tile: layers
	for c in crate_props:
		var layer := roundi((float(c[3]) - DECK_Z) / 15.0) + 1
		var sz: Vector2 = CRATE_CELLS[str(c[0]).right(3)]
		if float(c[2]) != 0.0:
			sz = Vector2(sz.y, sz.x)
		var q: Vector2 = ((c[1] - o) / T * 2.0 - sz * 0.5).round()
		for y in range(int(sz.y)):
			for x in range(int(sz.x)):
				high[Vector2i(q) + Vector2i(x, y)] = layer
	for b in bays:
		for r in range(int(b[1]), int(b[1]) + int(b[3]), 2):
			for x in range(int(b[0]), int(b[0]) + int(b[2])):
				var n: int = high.get(Vector2i(x, r) * 2, 0)
				if n > 0 and [Vector2i(1, 0), Vector2i(0, 1), Vector2i.ONE].all(func(d): return high.get(Vector2i(x, r) * 2 + d, 0) == n):
					var p := tile(x + 0.5, r + 0.5)
					crate_props.append(["vx_sk_strap_%d" % n, p, 0.0, DECK_Z, p.y + 13.0 + n * 0.5, Color(0, 0, 0, 1)])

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
	var racks: Array = Armoury.split(guns.size(), maxi(1, count("wall")))
	var wi := 0
	var gi := 0
	var si := 0
	for e in storage:
		var vis: bool = room.visible_at(e.p, 80.0, DECK_Z)
		match str(e.kind):
			"wall":
				var n: int = racks[wi]
				if vis:
					Armoury.draw_wall(v, e.p, guns.slice(gi, gi + n), tint, DECK_Z, e.order, lit_i - gi if lit_kind == "gun_bay" else -1)
				gi += n
				wi += 1
			"stand":
				if vis:
					Armoury.draw_pod(v, e.p, pods[si] if si < pods.size() else {}, tint, DECK_Z, e.order, lit_kind == "pod" and lit_i == si)
					if room.get("pod_flash") is Array and int(room.pod_flash[0]) == si:
						Armoury.draw_flash(v, e.p, DECK_Z, float(room.pod_flash[1]))
				si += 1
			"fridge":
				var here := mini(food, per_fridge())
				food -= here
				if vis:
					var shelves := int(ceil(float(here) * 4.0 / float(per_fridge())))
					v.put(moves.skin(str(e.model)) if moves != null else str(e.model), e.p, 0.0, 1.0, tint, DECK_Z, e.order)
					if shelves > 0:
						v.put("vx_sc_food_%d" % mini(shelves, 4), e.p, 0.0, 1.0, tint, DECK_Z, float(e.order) + 0.05)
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
	if not sp.is_empty() and q.x >= float(sp[0]) and q.x <= float(sp[1]) + 1.0 and not in_gap(p):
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

## The nearest place to p where a body can stand and be walked to: on a deck
## drawn by hand something may stand in the middle of the ship.
func clear_near(p: Vector2) -> Vector2:
	if drawn.is_empty():
		return p
	var best := p
	var bd := INF
	for q in walk():
		var d: float = (q as Vector2).distance_squared_to(p)
		if d < bd:
			bd = d
			best = q
	return best

## Every place on a drawn deck you can walk to from the pilot's seat, a third
## of a tile apart (built once; the hold's crates don't count).
func walk() -> Array:
	if not walked.is_empty():
		return walked
	var st := T / 3.0
	var from := seat_p + Vector2(0, 20)
	var seen := {Vector2i.ZERO: true}
	var todo: Array = [Vector2i.ZERO]
	while not todo.is_empty():
		var n: Vector2i = todo.pop_back()
		var p := from + Vector2(n) * st
		walked.append(p)
		for d in [Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN]:
			var m: Vector2i = n + d
			var q := from + Vector2(m) * st
			if seen.has(m) or not on_deck(q) or q.y > tile(0, deck).y - 6.0:
				continue
			seen[m] = true
			var box := Rect2(q - Vector2(6, 4), Vector2(12, 8))
			if not solids.any(func(s): return (s as Rect2).intersects(box)):
				todo.append(m)
	return walked

## Whether everywhere on a drawn deck can still be walked to with these boxes
## set down on it (your own furniture, decor_mode.gd).
func leaves_way(boxes: Array) -> bool:
	var st := T / 3.0
	var from := seat_p + Vector2(0, 20)
	var free := {}
	for p in walk():
		var box := Rect2((p as Vector2) - Vector2(6, 4), Vector2(12, 8))
		if not boxes.any(func(b): return (b as Rect2).intersects(box)):
			free[Vector2i(((p - from) / st).round())] = true
	if not free.has(Vector2i.ZERO):
		return false
	var seen := {Vector2i.ZERO: true}
	var todo: Array = [Vector2i.ZERO]
	while not todo.is_empty():
		var n: Vector2i = todo.pop_back()
		for d in [Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN]:
			if free.has(n + d) and not seen.has(n + d):
				seen[n + d] = true
				todo.append(n + d)
	return free.size() - seen.size() < 4         # a nook behind a plant is no loss

## Where the crew sit, sleep and stand, from the ship's plan:
## [{kind, p, face, by}]. kind is seat (at the mess table), brew (by the
## galley), bunk, helm, gun, engine, med or hold; p the place itself, face the
## way they look there (radians), by the nearest floor to walk to before they
## sit or lie down. [] on a deck not drawn by hand.
func spots() -> Array:
	var out: Array = []
	for q in drawn.get("spots", []):
		var p := tile(q[1], q[2])
		out.append({"kind": str(q[0]), "p": p, "face": deg_to_rad(float(q[3])), "by": clear_near(p)})
		if q.size() > 4:             # a seat inside one big piece: the row they are drawn at, over it
			out[-1]["over"] = tile(0, q[4]).y
	return out

func _ramp_zone(p: Vector2) -> bool:
	var q := (p - o) / T
	return q.x >= ramp_c0 and q.x <= ramp_c1 + 1 and q.y >= deck - 1.0 and q.y <= deck + 2.5

## What you're beside on the deck. guns: how many are in the ship's rack.
func near(p: Vector2, seated: bool, guns := 0):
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
	var racks: Array = Armoury.split(guns, maxi(1, count("wall")))
	var wi := 0
	var gi := 0
	var si := 0
	for e in storage:
		# the gun wall's bays and the suit pods are used one by one
		if str(e.kind) == "wall":
			var n: int = racks[wi]
			var dx: float = p.x - float(e.p.x)
			var dy: float = p.y - float(e.p.y)
			if absf(dx) < 26.0 and dy > 0.0 and dy < 30.0:
				var k: int = Armoury.bay_at(dx, n)
				if k < n:
					return {"kind": "gun_bay", "i": gi + k, "p": Armoury.bay_pos(e.p, k, n)}
				return {"kind": "gun_bay", "i": guns, "p": e.p + Vector2(Armoury.HANG_X * V, 3.0)}
			gi += n
			wi += 1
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
	for q in boards:
		if absf(p.x - q.x) < 48.0 and absf(p.y - q.y) < 34.0:
			return {"kind": "cards", "p": q}
	return null

func draw_statics(v):
	for st in statics:
		v.put(st[0] if mends == null or mends.tiles.is_empty() else mends.floor_name(v, st), st[1], st[2], float(st[5]), Color(56.0 / 255.0, 0, 0, 1), st[3], st[4])
	if not lit:
		for l in lamps:
			v.add_light(l, DECK_Z + 30.0, 120.0, Color(0.85, 0.95, 1.0), 0.5)

## v0.153 cosy interiors (src/art/interior_light.gd), v0.240 by maker: the
## cabin's own light over the deck, in a map the baked deck wears always and
## the live layer once the hull is open (hull_cut.gd). The hall's lamps hardly
## reach in; each room has its ceiling lamps, the lining a strip of the
## maker's light, the fittings their own small ones.
func light(lm):
	lit = true
	for r in range(rows.size()):
		lm.dim(Rect2(tile(rows[r][0], r), Vector2(int(rows[r][1]) - int(rows[r][0]) + 1, 1) * T), 0.22)
	var r0 := 0
	for r in range(1, rows.size() + 1):
		if r < rows.size() and str(rows[r][2]) == str(rows[r0][2]):
			continue
		room_light(lm, r0, r)
		r0 = r
	for l in drawn.get("lights", []):
		lm.pool(tile(l[0], l[1]), float(l[2]) * T, l[3], l[4])
	Noses.light(self, lm)
	lm.pool(helm_p + Vector2(0, 10), T * 1.9, InteriorLight.CYAN, 0.5)
	for gl in glows:
		lm.pool(gl[0], gl[1], gl[2], gl[3])
	if carrier:
		lm.pool(deck_p, T * 1.6, InteriorLight.CYAN, 0.5)

## One room (rows r0 to r1 - 1): lamps evenly over it, strips down its sides.
func room_light(lm, r0: int, r1: int):
	var kind := str(rows[r0][2])
	var lamp: Array = LAMPS[mate if kind in ["hab", "crew", "med"] else maker]
	if not drawn.is_empty():     # its own lamps, one by one (light()), over an even wash in a big room
		if not drawn.get("wash", {}).has(kind):
			return
		lamp = [drawn.wash[kind][0], float(drawn.wash[kind][1]), lamp[2], lamp[3]]
	var c0 := float(rows[r0][0])
	var c1 := float(rows[r0][1]) + 1.0
	# the hold is a work space: fewer, wider pools, the frames light its sides
	var every := 3.6 if kind in ["hab", "crew", "med", "bridge", "hall"] else 5.0
	var nx := maxi(1, roundi((c1 - c0) / every))
	var ny := maxi(1, roundi((r1 - r0) / every))
	var k: float = lamp[1] * (0.6 if kind == "nose" else (0.8 if kind in ["cargo", "bay"] else 1.0))
	var col: Color = InteriorLight.SODIUM if kind == "engine" else lamp[0]
	for i in range(nx):
		for j in range(ny):
			lm.pool(tile(lerpf(c0, c1, (i + 0.5) / nx), lerpf(r0, r1, (j + 0.5) / ny)), T * every * 0.78, col, k * 1.1)
	for x in [c0 + 0.2, c1 - 0.2]:
		lm.strip(tile(x, r0 + 0.2), tile(x, r1 - 0.2), T * 0.75, lamp[2], lamp[3])

## What gets out: warm light round the open deck, the drives' embers.
func spill(lm):
	var lamp: Array = LAMPS[maker]
	for x in [-0.6, cols + 0.6]:
		lm.strip(tile(x, 1.0), tile(x, deck - 1.0), T * 2.0, lamp[0], 0.2)
	lm.pool(tile(cc, deck + 1.2), T * 2.4, lamp[0], 0.45)
	for ex in engine_cols():
		lm.pool(tile(ex, deck + 1.2), T * 2.2, InteriorLight.SODIUM, 0.5)

## What the fittings, bulkheads and freight throw on the deck: a mesh of
## [points, colours, indices], drawn over the baked floor (hull_cut.gd).
func shadows(vox) -> Array:
	var b: Array = [PackedVector2Array(), PackedColorArray(), PackedInt32Array()]
	var up := Vector2(0, DECK_Z * vox.view_tan)
	for pr in props + crate_props:
		if is_piece(str(pr[0]), "side") or is_piece(str(pr[0]), "post"):
			continue             # the lining is lit from below; its strip would drown in shade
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
	if not bay.is_empty():
		v.put(bay[0], bay[1], 0.0, 1.0, Color(56.0 / 255.0, 0, 0, 1), bay[3], bay[4])
	for pr in props:
		if pr.size() > 5 and not hull_walls:
			continue              # the cut-open hull walls the deck itself (hull_cut.gd)
		if room.visible_at(pr[1], 80.0, pr[3]):
			# the ship is parked: its stern engines idle on a pilot light
			v.put(moves.skin(pr[0]) if moves != null else pr[0], pr[1], pr[2], 1.0, v.engines(Color(56.0 / 255.0, 0, 0, 1), v.ENGINES_IDLE), pr[3], pr[4])
	for cp in crate_props:
		if room.visible_at(cp[1], 60.0, cp[3]):
			v.put(cp[0], cp[1], cp[2], 1.0, cp[5], cp[3], cp[4])
	for bs in bay_ships:
		if room.visible_at(bs[1], float(bs[2]), DECK_Z):
			v.put(bs[0], bs[1], -PI * 0.5, float(bs[4]) if bs.size() > 4 else hull_k("S"), v.engines(Color(0, 0, 0, 1), v.ENGINES_IDLE), DECK_Z, bs[1].y + float(bs[2]) * 0.5)
	draw_storage(v, room)
	if way != null:
		way.draw(v)
	if moves != null:
		moves.draw(v, room)
	# engine glow and the helm screens
	for ex in engine_cols():
		v.add_light(tile(ex, deck + 1.6), 12.0, 70.0, Color(1.0, 0.55, 0.25), 0.9)
	v.add_light(helm_p, DECK_Z + 14.0, 70.0, Color(0.4, 0.9, 1.0), 0.9)
	if has_bench:
		v.add_light(bench_p, DECK_Z + 16.0, 50.0, Color(0.4, 0.9, 1.0), 0.6)
