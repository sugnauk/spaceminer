extends "res://src/stations/sales_hall.gd"
## The grand ship hall: every ship the makers sell, at its real size and open
## to walk into, on the floor of three big trading stations (sales_hall.gd
## GRAND_AT). The ships stand in six areas by what they are for (AREAS), each
## on its maker's floor with its ramp to the south; the four capital ships are
## too big for any roof, so they are docked outside the north windows, each at
## the end of its own gangway.
##
## A parked ship is drawn once into a picture (Shot) and shown from that. Walk
## up to a ramp and the ship opens (ship_layout.gd for the deck, hull_cut.gd
## for the hull round it): one ship at a time, fitted out over a few frames as
## you come near. Floors and pictures are only kept for what is near the view.
##
## Everything else is the Sales Hall's: shoppers, sales staff, the deal panel
## and the sales desk, whose list is by type here and can light a trail over
## the floor to any ship (guide_to()).

const ShipLayout := preload("res://src/stations/ship_layout.gd")
const HullCut := preload("res://src/stations/hull_cut.gd")
const Gear := preload("res://src/art/landing_gear.gd")
const Light := preload("res://src/art/interior_light.gd")

## rows: north to south, by hull key (one that isn't on sale is left out). A hull on sale that isn't named here
## joins the area of its role (area_of()).
const AREAS := [
	{"name": "Mining ships", "sign": "mining_ships", "sub": "Dig, scoop and refine", "col": "#f2c230", "floor": "works", "band": 0, "show": "optimus", "big": ["vx_fs_engine", "vx_fs_plates", "vx_fs_trolley"],
		"rows": [["dreadminer", "forge"], ["lodestar", "wraith"], ["prospector", "cutter"]], "kit": ["vx_int_clut_crates", "vx_int_clut_barrels", "vx_int_crates"]},
	{"name": "Warships", "sign": "war_ships", "sub": "Guns first", "col": "#e0404a", "floor": "ops", "band": 0, "show": "wartech", "big": ["vx_fs_engine", "vx_fs_cradle", "vx_fs_plates"],
		"rows": [["tender", "paragon", "harrow"], ["cormorant", "nocturne", "duskwing"], ["pilgrim", "halberd", "nightjar", "hawkmoth", "strix"]], "kit": ["vx_int_cover_cases", "vx_int_clut_canisters", "vx_int_crates"]},
	{"name": "Cargo ships", "sign": "cargo_ships", "sub": "Big holds", "col": "#7fc268", "floor": "steel", "band": 0, "show": "atlas", "big": ["vx_int_crate_2x2", "vx_fs_trolley", "vx_fs_plates"],
		"rows": [["stevedore"], ["packhorse", "mule"]], "kit": ["vx_int_crates", "vx_int_clut_crates", "vx_int_cargo_box"]},
	{"name": "Explorer ships", "sign": "explorer_ships", "sub": "Long range", "col": "#7fe6ff", "floor": "steel", "band": 1, "show": "helix", "big": ["vx_decor_tree_big", "vx_fs_engine", "vx_decor_tree_big"],
		"rows": [["sojourn", "nomad", "eclipse", "seeker", "blackcap"]], "kit": ["vx_decor_palm", "vx_decor_tree_small", "vx_int_planter_big"]},
	{"name": "Specialist ships", "sign": "specialist_ships", "sub": "Salvage, rescue and quiet work", "col": "#2fc3ae", "floor": "works", "band": 1, "show": "tidewright", "big": ["vx_fs_trolley", "vx_fs_welder", "vx_fs_engine"],
		"rows": [["scrapjaw", "ghostrunner"], ["lifeline", "barnacle"]], "kit": ["vx_int_clut_junk", "vx_int_clut_canisters", "vx_int_planter_big"]},
	{"name": "Fighters", "sign": "fighters", "sub": "Small and fast", "col": "#a67cff", "floor": "ops", "band": 1, "show": "umbra", "big": ["vx_fs_engine", "vx_fs_target", "vx_decor_tree_big"],
		"rows": [["lancer", "gemini", "flint"], ["kestrel", "talon", "hound"], ["vesper", "swift", "sparrow", "starling"]], "kit": ["vx_int_clut_canisters", "vx_int_planter_big", "vx_decor_palm"]},
]
const WIDE := 196               # tiles, or more if the ships need it
const EDGE := 9.0               # tiles between the north wall and the first ships
const CROSS := 9.0              # and between the two bands of areas
const PLAZA := 19.0             # and from the last area to the doors
const LANE := 5.0               # room south of every ramp
const GAP := 5.0                # between ships side by side
const GATE_W := 5               # a gate in the north wall (tiles)
const QUAY := 9.0               # tiles of open space a gangway crosses
const CHUNK := 28               # floor tiles a side per picture
const KEEP := 900.0             # how far out of view a picture is kept (wu)
const OPEN_AT := 4.0            # tiles from a ramp at which its ship opens
const READY_AT := 12.0          # and at which it is fitted out

var areas: Array = []           # Rect2 per area
var ships: Array = []           # the displays, all of kind "ship"
var tubes: Array = []           # the gangways' floors (Rect2)
var shots: Array = []           # every picture: floors and parked ships
var cut                         # HullCut: the ship you are at
var open_d = null               # its display
var ready_step := 0             # how far it is fitted out
var deck_bake = null            # its deck floor
var lmap                        # the hall's light map
var grid := {}                  # solids by 4-tile cell
var grid_n := -1
var crowd_step := false         # shoppers are walking: ships are closed to them
var stub                        # what a ship is furnished for: nobody's cargo
var guide: PackedVector2Array = []
var guide_d = null

## Stands in for the room while a ship on sale is furnished and drawn, so
## your own guns and freight don't turn up aboard.
class Dealer extends RefCounted:
	var hall
	var g = null
	var near = null
	func _init(h):
		hall = weakref(h)
	func visible_at(p: Vector2, r: float, h := 0.0) -> bool:
		return hall.get_ref().visible_at(p, r, h)

## Something still, drawn once and kept while it is near the view.
class Shot extends RefCounted:
	var rect: Rect2
	var bake                     # Voxel.Baked
	var zoom := 0.0              # what it was drawn for; 0 when it isn't
	func _init(b, r: Rect2):
		bake = b
		rect = r
	func drop():
		if zoom > 0.0:
			zoom = 0.0
			bake.vp.size = Vector2i(2, 2)

func new_depth():
	return SalesDepth.new(self, true)

func setup(game, o := {}):
	g = game
	W = WIDE
	DECK_D = 0
	STAIRS = []
	zoom_min = 0.6
	stub = Dealer.new(self)
	super(game, o)
	vox.material.set_shader_parameter("amb_col", Color(0.4, 0.36, 0.34))
	holo_group.visible = false
	cap_group.visible = false

# --------------------------------------------------------------- layout

## The area a hull stands in: where AREAS names it, else by its role. -1: outside.
func area_of(i: int) -> int:
	var h: Dictionary = g.db.hull(i)
	if capital(h):
		return -1
	for a in range(AREAS.size()):
		for row in AREAS[a].rows:
			if row.has(str(h.key)):
				return a
	var role := str(h.get("role", "")).to_lower()
	for k in [["min", 0], ["prospect", 0], ["haul", 2], ["freight", 2], ["cargo", 2], ["explor", 3], ["scout", 3], ["fighter", 5], ["intercept", 5], ["war", 1], ["gun", 1]]:
		if role.contains(str(k[0])):
			return int(k[1])
	return 4

func display(i: int, a: int) -> Dictionary:
	var h: Dictionary = g.db.hull(i)
	var m := hull_model(i)
	var s = vox.sprite(m)
	var k: float = ShipLayout.hull_k(str(h.cls))
	var dims: Vector2 = Voxel.dims(s)
	var mk := 0
	for z in range(ZONES.size()):
		if str(ZONES[z].brand) == main_brand(h):
			mk = z
	return {"kind": "ship", "hull": i, "key": str(h.key), "model": m, "p": Vector2.ZERO, "ang": -PI * 0.5, "sc": k, "lift": 9.0,
		"len": dims.x * V * k, "beam": dims.y * V * k, "high": float(s.get("depth", 32)) * float(s.get("fine", 1.0)) * V * k, "dims": dims,
		"zone": mk, "area": a, "t": -1.0, "tilt": 0.0, "phase": 0.0}

func place():
	var rows: Array = []
	for a in range(AREAS.size()):
		var l: Array = []
		for row in AREAS[a].rows:
			l.append([])
		rows.append(l)
	var outside: Array = []
	for i in range(g.db.data.HULLS.size()):
		if g.laurels.earned_only(i) or not vox.has_sprite(hull_model(i)):
			continue
		var a := area_of(i)
		if a < 0:
			outside.append(display(i, -1))
			continue
		var at: int = AREAS[a].rows.size() - 1
		for r in range(AREAS[a].rows.size()):
			if AREAS[a].rows[r].has(str(g.db.hull(i).key)):
				at = r
		rows[a][at].append(display(i, a))
	for a in range(AREAS.size()):
		for r in range(rows[a].size()):
			var order: Array = AREAS[a].rows[r]
			rows[a][r].sort_custom(func(x, y): return posmod(order.find(x.key), 99) < posmod(order.find(y.key), 99))
	areas.resize(AREAS.size())
	var y0 := EDGE * T
	var bands: Array = []
	for band in [0, 1]:
		var mine: Array = []
		var tw := 0.0
		var deep := 0.0
		for a in range(AREAS.size()):
			if int(AREAS[a].band) != band:
				continue
			var z := {"a": a, "w": 24.0 * T, "h": 5.0 * T, "rows": []}
			for row in rows[a]:
				if row.is_empty():
					continue
				var w := 0.0
				var l := 0.0
				for d in row:
					w += float(d.beam) + GAP * T
					l = maxf(l, float(d.len))
				z.rows.append([row, w, l])
				z.w = maxf(z.w, w)
				z.h += l + LANE * T
			tw += z.w
			deep = maxf(deep, z.h)
			mine.append(z)
		bands.append([mine, tw, deep])
		W = maxi(W, ceili(tw / T + (mine.size() + 1) * 4.0))       # more ships, a wider hall
	for bd in bands:
		var mine: Array = bd[0]
		var tw: float = bd[1]
		var deep: float = bd[2]
		var gap := (W * T - tw) / (mine.size() + 1)
		var x := gap
		for z in mine:
			areas[z.a] = Rect2(x, y0, z.w, deep)
			var y := y0 + 2.5 * T
			var spare: float = (deep - z.h) / z.rows.size()
			for row in z.rows:
				y += float(row[2]) + spare
				var g2: float = (z.w - float(row[1])) / row[0].size() + GAP * T
				var xx: float = x
				for d in row[0]:
					add_parked(d, Vector2(xx + (g2 + float(d.beam)) * 0.5, y))
					xx += float(d.beam) + g2
				y += LANE * T
			x += z.w + gap
		y0 += deep + CROSS * T
	H = ceili(y0 / T - CROSS + PLAZA)
	# the capital ships, side by side beyond the north wall
	outside.sort_custom(func(x1, y1): return float(x1.beam) < float(y1.beam))
	if outside.size() > 2:           # the widest two either side of the middle
		outside = [outside[0]] + [outside[2]] + ([outside[3]] if outside.size() > 3 else []) + [outside[1]] + outside.slice(4)
	var span := 0.0
	for d in outside:
		span += float(d.beam)
	var ogap := clampf((W * T * 1.12 - span) / maxf(1.0, outside.size() - 1.0), 2.0 * T, 14.0 * T)
	var ox := W * T * 0.5 - (span + ogap * (outside.size() - 1)) * 0.5
	for d in outside:
		var c := Vector2(clampf(ox + float(d.beam) * 0.5, 6.0 * T, (W - 6.0) * T), -QUAY * T)
		c.x = (floorf(c.x / T) + 0.5) * T
		add_parked(d, c)
		tubes.append(Rect2(c.x - 1.5 * T, -QUAY * T - T, 3.0 * T, QUAY * T + 1.5 * T))
		north = minf(north, -QUAY * T - float(d.len))
		ox += float(d.beam) + ogap



## Park a display with its stern at `stern`, its deck and ramp under it.
func add_parked(d: Dictionary, stern: Vector2):
	var len: float = d.len
	d.p = stern - Vector2(0, len * 0.5)
	d.rx = float(d.beam) * 0.5
	d.ry = len * 0.5
	var hd: Dictionary = g.db.hull(int(d.hull))
	var rows: int = ShipLayout.size_for(d.dims, str(hd.cls)).y
	# the ramp's foot comes out level with the stern, as in the hangars
	var c: Vector2 = d.p + Vector2(0, maxf(0.0, len / T - float(rows + 2)) * 0.5 * T)
	var sh = ShipLayout.new(str(d.key), c, d.dims, hd)
	sh.hull_walls = false
	d.ship = sh
	d.deck = Rect2(sh.o, Vector2(sh.cols, sh.deck + 2) * T)
	d.foot = Vector2(sh.o.x + sh.cc * T, stern.y)
	d.term = d.foot + Vector2((2.6 if int(d.area) >= 0 else -2.4) * T, (0.8 if int(d.area) >= 0 else QUAY + 1.6) * T)
	displays.append(d)
	ships.append(d)

func area_col(d: Dictionary) -> Color:
	return Color(str(AREAS[int(d.area)].col)) if int(d.area) >= 0 else COOL

## The floor of a parked ship's bay, in whole blocks of its maker's floor.
func bay(d: Dictionary) -> Rect2:
	var n := ((Vector2(float(d.beam), float(d.len)) + Vector2(44, 40)) / 72.0).ceil() * 72.0
	return Rect2(d.p - n * 0.5, n)

func build():
	place()
	LIFT_P = Vector2(W * 0.5, H - 1.4)
	DESK_P = Vector2(W * 0.5, H - 10.0)
	STAGE_LIFTS = [Vector2(W * 0.5 - 13.0, H - 11.0), Vector2(W * 0.5 + 13.0, H - 11.0)]
	var rw := W * T
	var rh := H * T
	solids.append(Rect2(-40, 0, 40, rh))
	solids.append(Rect2(rw, 0, 40, rh))
	solids.append(Rect2(-40, rh, rw + 80, 40))
	_north_wall()
	for x in range(W):
		add_prop("vx_int_wall_front", Vector2((x + 0.5) * T, rh + 3.0), HALL_SLOT, 0.0, 1.0, Vector2.ZERO, 0.0, rh + 3.0)
	for y in range(H):
		for wx in [-3.0, rw + 3.0]:
			add_prop("vx_int_wall_side", Vector2(wx, (y + 0.5) * T), HALL_SLOT, 0.0, 1.0, Vector2.ZERO, 0.0, (y + 0.5) * T)
	_plaza()
	for d in ships:
		_bay_props(d)
	for a in range(AREAS.size()):
		_area_props(a)
	_aisles()
	for k in range(70):
		var n := {"p": rand_spot(false), "up": false, "wait": rng.randf_range(0.0, 4.0), "model": "crew" if k % 3 != 0 else "pilot",
			"slot": BRAND_SLOT + rng.randi() % ZONES.size(), "speed": rng.randf_range(36.0, 58.0), "face": rng.randf() * TAU, "walk": rng.randf() * 10.0,
			"v": Vector2.ZERO, "mv": false, "gaze": rng.randf() * 3.0, "pace": rng.randf() * TAU}
		n["to"] = near_spot(n.p)
		npcs.append(n)
	light_hall()

func _north_wall():
	var gates := {}
	for tb: Rect2 in tubes:
		var gx := int(tb.get_center().x / T)
		for x in range(gx - 2, gx + 3):
			gates[x] = true
		for sg in [-1.0, 1.0]:
			add_prop("vx_int_dp_column", Vector2(tb.get_center().x + sg * 3.2 * T, 10.0), COOL_SLOT, 0.0, 1.5, Vector2(24, 18))
			solids.append(Rect2(tb.position.x - (8.0 if sg < 0 else -tb.size.x), tb.position.y + 1.2 * T, 8.0, tb.size.y - 1.2 * T))
		add_prop("vx_int_dp_festoon", Vector2(tb.get_center().x, 11.0), COOL_SLOT, 0.0, 1.0, Vector2.ZERO, 62.0, 11.5)
		var y := tb.position.y + 0.5 * T
		while y < tb.end.y:
			for sx in [tb.position.x - 3.0, tb.end.x + 3.0]:
				add_prop("vx_int_rail", Vector2(sx, y), COOL_SLOT, PI * 0.5, 1.0, Vector2.ZERO, 0.0, y)
			y += T
	for x in range(W):
		if gates.has(x):
			continue
		solids.append(Rect2(x * T, -30, T, 34))
		add_prop("vx_int_wall_back_window" if x % 3 != 0 else "vx_int_wall_back", Vector2((x + 0.5) * T, -4.5), HALL_SLOT, 0.0, 1.0, Vector2.ZERO, 0.0, -4.5)

## The doors, the sales desk and the lifts.
func _plaza():
	var lp := LIFT_P * T
	add_prop("vx_int_platform", lp + Vector2(0, -0.6 * T), COOL_SLOT, 0.0, 1.0)
	for sg in [-1.0, 1.0]:
		add_prop("vx_sl_post", lp + Vector2(sg * 2.3 * T, -0.6 * T), COOL_SLOT, 0.0, 1.4, Vector2(10, 8))
		for k in range(3):
			add_prop("vx_int_planter_big", lp + Vector2(sg * (4.4 + k * 9.0) * T, -0.8 * T), HALL_SLOT, 0.0, 1.0, Vector2(28, 20))
	var dp := DESK_P * T
	for k in [-1.0, 0.0, 1.0]:
		add_prop("vx_int_counter", dp + Vector2(k * 51.0, 0), HALL_SLOT, 0.0, 1.0, Vector2.ZERO)
	solids.append(Rect2(dp + Vector2(-78, -9), Vector2(156, 18)))
	for sg in [-1.0, 1.0]:
		add_prop("vx_int_terminal", dp + Vector2(sg * 34, -4), COOL_SLOT, 0.0, 1.0)
		add_prop("vx_int_kiosk_brand", dp + Vector2(sg * 4.2 * T, 0), HALL_SLOT, 0.0, 1.3, Vector2(16, 12))
		add_prop("vx_int_planter_big", dp + Vector2(sg * 5.8 * T, -0.4 * T), HALL_SLOT, 0.0, 1.0, Vector2(28, 20))
		# somewhere to sit and think it over
		for k in range(2):
			var c := dp + Vector2(sg * (22.0 + k * 11.0) * T, 2.0 * T)
			_lounge(c)
	add_prop("vx_sg_ship_sales_hall", dp + Vector2(0, -2.6 * T), 0, 0.0, 1.5, Vector2(270, 14), 20.0 * V)
	add_prop("vx_sg_gantry", dp + Vector2(0, -2.6 * T), 0, 0.0, 1.5, Vector2.ZERO, 0.0, dp.y - 2.6 * T - 0.5)
	reps.append({"p": dp + Vector2(0, -1.1 * T), "zone": -1, "face": PI * 0.5, "rest": PI * 0.5, "state": "idle", "st": 0.0, "desk": true})
	solids.append(Rect2(dp + Vector2(-80, -1.6 * T), Vector2(160, 0.9 * T)))
	for lt in STAGE_LIFTS:
		var p: Vector2 = lt * T
		solids.append(bank.add(p + Vector2(0, 14), 0.0).solid())
		for sg in [-1.0, 1.0]:
			add_prop("vx_int_lamp", p + Vector2(sg * 1.5 * T, 0.9 * T), COOL_SLOT, 0.0, 1.6, Vector2(10, 8))

func _lounge(c: Vector2):
	add_prop("vx_decor_rug", c + Vector2(0, 6), 0, 0.0, 1.4, Vector2.ZERO, 0.0, c.y - 60.0)
	for sg in [-1.0, 1.0]:
		add_prop("vx_decor_sofa", c + Vector2(sg * 44.0, 6), 0, 0.0, 1.0, Vector2(44, 16))
	add_prop("vx_decor_table_round", c + Vector2(0, 8), 0, 0.0, 1.0, Vector2(18, 14))
	add_prop("vx_decor_lamp_floor", c + Vector2(76.0, -2), 0, 0.0, 1.0, Vector2(8, 8))

## Round one ship: its terminal and salesperson by the ramp, lit posts down
## the edge of its bay and a floodlight at the back.
func _bay_props(d: Dictionary):
	var tp: Vector2 = d.term
	var slot := BRAND_SLOT + int(d.zone)
	add_prop("vx_sl_term", tp, slot, 0.0, 1.0, Vector2(20, 12))
	var rp := tp + Vector2(24.0 if int(d.area) >= 0 else -24.0, 8.0)
	reps.append({"p": rp, "zone": int(d.zone), "face": -PI * 0.5, "rest": PI * 0.5, "state": "idle", "st": 0.0, "d": d})
	solids.append(Rect2(rp - Vector2(8, 5), Vector2(16, 10)))
	if int(d.area) < 0:
		return
	var b := bay(d)
	for q in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 0.5), Vector2(1, 0.5), Vector2(0, 1), Vector2(1, 1)]:
		add_prop("vx_sl_post", b.position + b.size * q, slot, 0.0, 1.4, Vector2(10, 8))
	add_prop("vx_sl_mast", Vector2(b.position.x + 26.0, b.position.y + 8.0), slot, 0.0, 1.0, Vector2(18, 12))
	add_prop("vx_sl_mast", Vector2(b.end.x - 26.0, b.position.y + 8.0), slot, 0.0, 1.0, Vector2(18, 12))

## An area: its sign over the way in, its maker's showpiece, and the things
## of its trade where there is room between the ships.
func _area_props(a: int):
	var r: Rect2 = areas[a]
	var ad: Dictionary = AREAS[a]
	var y := r.end.y + 1.6 * T
	var c := Vector2(r.get_center().x, y)
	add_prop("vx_sg_gantry", c, 0, 0.0, 2.0, Vector2.ZERO, 0.0, y)
	add_prop("vx_sg_" + str(ad.sign), c, 0, 0.0, 2.0, Vector2.ZERO, 36.0 * V, y + 0.6)
	for sg in [-1.0, 1.0]:
		solids.append(Rect2(c + Vector2(sg * 146.0 - 8.0, -8.0), Vector2(16, 16)))
	add_prop("vx_sl_show_" + str(ad.show), c + Vector2(-r.size.x * 0.5 + 60.0, -6.0), BRAND_SLOT + maker_slot(str(ad.show)), 0.0, 1.0, Vector2(74, 46))
	add_prop("vx_int_planter_big", c + Vector2(r.size.x * 0.5 - 30.0, -4.0), HALL_SLOT, 0.0, 1.0, Vector2(28, 20))
	# walls behind the area, a panel of each maker who has ships in it
	var mk: Array = []
	for d in ships:
		if int(d.area) == a and not mk.has(int(d.zone)):
			mk.append(int(d.zone))
	var n := int(r.size.x / 72.0)
	for k in range(n):
		if k % 5 == 4:
			continue             # a way through
		var z: int = mk[int(k / 5) % mk.size()]
		add_prop("vx_sl_wall_" + str(ZONES[z].short).to_lower(), Vector2(r.position.x + (r.size.x - n * 72.0) * 0.5 + (k + 0.5) * 72.0, r.position.y - 6.0), BRAND_SLOT + z, 0.0, 1.0, Vector2(72, 8))
	# the big empty stretches first, then the small things of the trade
	var taken: Array = []
	var set_down := func(m: String, need: float, apart: float) -> bool:
		var s = vox.sprite(m)
		if s == null:
			return false
		for _i in range(30):
			var p := Vector2(rng.randf_range(r.position.x + need, r.end.x - need), rng.randf_range(r.position.y + need * 0.7, r.end.y - need * 0.6))
			if clear_floor(p, need) and not taken.any(func(q): return (q as Vector2).distance_to(p) < apart):
				taken.append(p)
				if m == "vx_decor_sofa":
					_lounge(p)
				else:
					var sz: Vector2 = Voxel.dims(s) * V
					add_prop(m, p, HALL_SLOT if not m.begins_with("vx_sl_show_") else BRAND_SLOT + maker_slot(m.trim_prefix("vx_sl_show_")), 0.0, 1.0, (sz * 0.72).min(Vector2(130, 60)))
				return true
		return false
	var big: Array = []
	for z in mk:
		big.append("vx_sl_show_" + str(ZONES[z].short).to_lower())
	big.append_array(ad.big)
	var room_for := int(r.get_area() / (T * T) / 700.0)
	for k in range(room_for):
		set_down.call(big[k % big.size()], 84.0, 330.0)
	for k in range(ceili(room_for * 0.4)):
		set_down.call("vx_decor_sofa", 80.0, 300.0)
	# in little heaps, the way goods get put down
	for k in range(room_for * 2):
		if not set_down.call(str(ad.kit[k % ad.kit.size()]), 62.0, 190.0):
			continue
		var c0: Vector2 = taken.back()
		for j in range(1 + rng.randi() % 3):
			var q := c0 + Vector2.from_angle(rng.randf() * TAU) * Vector2(rng.randf_range(34, 46), rng.randf_range(24, 34))
			if not blocked(q, 12.0):
				var m2: String = ad.kit[(k + j) % ad.kit.size()]
				add_prop(m2, q, HALL_SLOT, 0.0, 1.0, (Voxel.dims(vox.sprite(m2)) * V * 0.7).min(Vector2(50, 30)))

func maker_slot(who: String) -> int:
	for z in range(ZONES.size()):
		if str(ZONES[z].short).to_lower() == who:
			return z
	return 0

## Nothing parked or about to be walked through within r of p.
func clear_floor(p: Vector2, r: float) -> bool:
	for d in ships:
		if int(d.area) < 0:
			continue
		if bay(d).grow(r).has_point(p) or Rect2(d.foot - Vector2(3.0 * T, 0), Vector2(7.0 * T, LANE * T)).grow(r * 0.6).has_point(p):
			return false
	return not blocked(p, r)

## Columns and lights strung along the two long aisles.
func _aisles():
	for y in [areas[3].position.y - 1.6 * T, areas[3].end.y + 5.2 * T]:
		var x := 7.0
		while x < W - 4.0:
			var clear := not blocked(Vector2(x * T, y), 26.0)
			for pr in props:             # nor in front of a sign or a showpiece
				if (str(pr[0]).begins_with("vx_sl_show_") or str(pr[0]).begins_with("vx_sg_")) and pr[1].y < y and pr[1].y > y - 6.0 * T and absf(pr[1].x - x * T) < (170.0 if str(pr[0]).begins_with("vx_sg_") else 60.0):
					clear = false
			if clear:
				add_prop("vx_int_dp_column", Vector2(x * T, y), HALL_SLOT, 0.0, 2.0, Vector2(32, 22))
			x += 14.0
	var py := 4.4 * T
	for k in range(int(W / 12)):
		var p := Vector2((8.0 + k * 12.0) * T, py)
		if tubes.any(func(tb): return absf(p.x - tb.get_center().x) < 5.0 * T):
			continue
		add_prop("vx_int_bench" if k % 2 == 0 else "vx_int_planter_big", p, HALL_SLOT, 0.0, 1.0, Vector2(30, 14))

## The hall's lamps, painted once: warm over the ships and their ramps, each
## area washed with a little of its own colour, cool lights at the gates.
func light_hall():
	var x0 := -40.0
	var x1 := W * T + 40.0
	for d in ships:
		x0 = minf(x0, float(d.p.x) - float(d.rx) - 60.0)
		x1 = maxf(x1, float(d.p.x) + float(d.rx) + 60.0)
	lmap = Light.Map.new(Rect2(x0, north - 60.0, x1 - x0, H * T - north + 120.0), 26.0)
	paint(lmap, lmap.rect)
	lmap.apply(vox.material)

func paint(lm, r: Rect2):
	for d in ships:
		if not r.intersects(bay(d).grow(12.0 * T)):
			continue
		var b: float = d.beam
		var l: float = d.len
		lm.pool(d.p, maxf(b, 9.0 * T) * 0.95, Light.SOFT, 0.75)
		lm.pool(d.foot + Vector2(0, 40.0), maxf(minf(b, 20.0 * T), 8.0 * T), Light.WARM, 1.05)
		lm.pool(d.p - Vector2(0, l * 0.36), maxf(b, 8.0 * T) * 0.8, Light.SOFT, 0.6)
	for a in range(areas.size()):
		var ar: Rect2 = areas[a]
		if not r.intersects(ar.grow(12.0 * T)):
			continue
		var col := Color(str(AREAS[a].col))
		lm.strip(ar.position, Vector2(ar.end.x, ar.position.y), 5.0 * T, col, 0.35)
		lm.pool(Vector2(ar.get_center().x, ar.end.y + 2.0 * T), 11.0 * T, col, 0.5)
		for x in range(int(ar.size.x / (9.0 * T))):
			lm.pool(Vector2(ar.position.x + (x + 0.5) * 9.0 * T, ar.end.y + 4.5 * T), 8.0 * T, Light.WARM, 0.85)
	for k in range(int(W / 9.0)):
		lm.pool(Vector2((k + 0.5) * 9.0, 3.0) * T, 7.0 * T, Light.WARM, 0.8)
		lm.pool(Vector2((k + 0.5) * 9.0, H - 5.0) * T, 9.0 * T, Light.WARM, 0.95)
	for tb: Rect2 in tubes:
		lm.strip(tb.position + Vector2(tb.size.x * 0.5, 0), Vector2(tb.get_center().x, tb.end.y + T), 4.0 * T, Light.CYAN, 0.55)
	lm.pool(DESK_P * T, 14.0 * T, Light.WARM, 0.95)

func add_lights(_v, _n: int):
	pass                          # the light map has them all

# ---------------------------------------------------------- walking about

func floor_z(p: Vector2) -> float:
	for d in ships:
		if (d.deck as Rect2).grow(T).has_point(p):
			return d.ship.floor_z(p)
	return 0.0

func rand_spot(_up: bool) -> Vector2:
	for _i in range(60):
		var p := Vector2(rng.randf_range(2.0, W - 2.0) * T, rng.randf_range(2.0, H - 2.0) * T)
		if _npc_ok(p, 10.0):
			return p
	return DESK_P * T + Vector2(0, 3.0 * T)

## Somewhere to stroll to that is not across the whole hall.
func near_spot(p: Vector2) -> Vector2:
	for _i in range(20):
		var q := p + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(4.0, 16.0) * T
		if q.x > 2.0 * T and q.y > 2.0 * T and q.x < (W - 2.0) * T and q.y < (H - 2.0) * T and _npc_ok(q, 10.0):
			return q
	return p

func _npc_ok(p: Vector2, r: float) -> bool:
	crowd_step = true
	var ok := not blocked(p, r)
	crowd_step = false
	return ok

func blocked(p: Vector2, r: float) -> bool:
	var box := Rect2(p - Vector2(r, r * 0.6), Vector2(r * 2.0, r * 1.2))
	if grid_n != solids.size():
		_file_solids()
	var a := Vector2i((box.position / (4.0 * T)).floor())
	var b := Vector2i((box.end / (4.0 * T)).floor())
	for y in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			for s: Rect2 in grid.get(Vector2i(x, y), []):
				if s.intersects(box):
					return true
	for d in ships:
		var dk: Rect2 = d.deck
		if not dk.grow(T).intersects(box):
			continue
		if crowd_step:
			return true
		if d.ship.blocked(box, p):
			return true
	if p.y < 0.0 or box.position.y < -6.0:
		# past the north wall only the gangways and the decks hold you up
		for q in [box.position, box.position + Vector2(box.size.x, 0), box.position + Vector2(0, box.size.y), box.end]:
			if q.y < 0.0 and not footing(q):
				return true
	return false

func footing(q: Vector2) -> bool:
	for tb: Rect2 in tubes:
		if tb.has_point(q):
			return true
	for d in ships:
		if int(d.area) < 0 and (d.ship.on_deck(q) or d.ship._ramp_zone(q)):
			return true
	return false

func _file_solids():
	grid.clear()
	grid_n = solids.size()
	for s: Rect2 in solids:
		var a := Vector2i((s.position / (4.0 * T)).floor())
		var b := Vector2i((s.end / (4.0 * T)).floor())
		for y in range(a.y, b.y + 1):
			for x in range(a.x, b.x + 1):
				var c := Vector2i(x, y)
				if not grid.has(c):
					grid[c] = []
				grid[c].append(s)

## Only the shoppers you might see walk about.
func step_npcs(dt: float):
	var all := npcs
	npcs = all.filter(func(n): return view_rect.grow(300.0).has_point(n.p) or g.smoke)
	crowd_step = true
	super(dt)
	crowd_step = false
	npcs = all

func step_npc(n: Dictionary, dt: float, sep := Vector2.ZERO):
	var to: Vector2 = n.to
	super(n, dt, sep)
	if n.to != to:
		crowd_step = false
		n.to = near_spot(n.p)
		crowd_step = true

func stand_spot(d: Dictionary) -> Vector2:
	return (d.term as Vector2) + Vector2(0, 24)

func update_near():
	near = null
	var p: Vector2 = player.p
	var best := 46.0
	for d in ships:
		var q: float = p.distance_to(d.term)
		if q < best:
			best = q
			near = d
		elif (d.deck as Rect2).has_point(p) and ready_step >= 2 and is_same(d, open_d) and p.distance_to(d.ship.seat_p + Vector2(0, 12)) < 20.0:
			near = d                 # in the pilot's seat you can buy it too
			return
	var dp := DESK_P * T
	if p.y > dp.y and absf(p.x - dp.x) < 90.0 and p.y - dp.y < 44.0:
		near = {"kind": "desk", "p": dp}
	if p.distance_to(LIFT_P * T + Vector2(0, -0.6 * T)) < 52.0:
		near = {"kind": "lift", "p": LIFT_P * T}
	for k in range(STAGE_LIFTS.size()):
		if p.distance_to(stage_lift_front(k)) < 34.0:
			near = {"kind": "stage_lift", "p": (STAGE_LIFTS[k] as Vector2) * T, "k": k}

# ------------------------------------------------------- the ship you're at

## How far p is from walking in: 0 on the deck, else from the ramp's foot.
func ramp_dist(d: Dictionary, p: Vector2) -> float:
	if (d.deck as Rect2).has_point(p) and d.ship.on_deck(p):
		return 0.0
	var q: Vector2 = p - d.foot
	return Vector2(q.x, q.y if q.y > 0.0 else q.y * 3.0).length()

func _process(dt: float):
	if g == null:
		return
	super(dt)
	step_ship(dt)
	step_shots()
	var under := false
	for d in ships:
		if not (is_same(d, open_d) and cut.k > 0.0) and Rect2(d.p - Vector2(d.rx, d.ry + float(d.high) * vt), Vector2(float(d.beam), float(d.len) + float(d.high) * vt)).has_point(player.p):
			under = player.p.y < float(d.p.y) + float(d.ry)
			if under:
				break
	vox.xray_k = FootZoom.xray(vox.xray_k, under, dt)
	vox.xray_p = player.p
	step_guide()

func step_ship(dt: float):
	var best = null
	var bd := READY_AT * T
	for d in ships:
		var q := ramp_dist(d, player.p)
		if q < bd:
			bd = q
			best = d
	var at_it: bool = best != null and bd < OPEN_AT * T
	if not is_same(best, open_d) and best != null and (open_d == null or cut.k <= 0.0 or at_it):
		open_d = best
		ready_step = 0
		cut.k = 0.0
	if open_d == null:
		return
	if ready_step < 3 and best != null:
		fit_out()
		while (at_it or dt <= 0.0) and ready_step < 3:
			fit_out()
	cut.step(dt, at_it and is_same(best, open_d) and ready_step >= 3)
	if deck_bake != null:
		deck_bake.visible = cut.k > 0.0 and ready_step >= 3

var cabin_map
## One step of getting a ship ready to walk into: its rooms, its light, its floor.
func fit_out():
	var d: Dictionary = open_d
	var sh = d.ship
	match ready_step:
		0:
			if not d.has("built"):
				sh.build(stub, 0.35)
				d.built = true
		1:
			var r: Rect2 = (d.deck as Rect2).grow(20.0 * T)
			cabin_map = Light.Map.new(r, 14.0)
			paint(cabin_map, cabin_map.rect)
			sh.spill(cabin_map)
			sh.light(cabin_map)
			cabin_map.texture()
		2:
			if deck_bake != null:
				deck_bake.queue_free()
			var r2: Rect2 = (d.deck as Rect2).grow(10.0)
			r2.position.y -= 40.0
			r2.size.y += 40.0
			deck_bake = Voxel.Baked.new(vox, r2, sh.draw_statics)
			deck_bake.calm = true
			var cm = cabin_map
			deck_bake.tune = func(m): cm.apply(m, 1.0)
			deck_bake.visible = false
			world.add_child(deck_bake)
			world.move_child(deck_bake, cut.shade.get_index())
			deck_bake.bake(world.scale, vt)
			deck_bake.set_meta("zoom", zoom)
			cut.inside = false
			cut.light(lmap, cabin_map)
			cut.landed = int(d.area) >= 0
			cut.set_hull(d.model, d.p, -PI * 0.5, d.sc, d.lift, vox.engines(paint_of(d), vox.ENGINES_OFF), sh, float(d.p.y) + float(d.ry))
	ready_step += 1

func paint_of(d: Dictionary) -> Color:
	return tint(int(paint_slot.get(int(d.hull), 0)))

func refresh_paints():
	super()
	for d in ships:
		if d.has("shot"):
			d.shot.drop()
	ready_step = mini(ready_step, 2)

# ---------------------------------------------------------------- pictures

func build_tiles():
	var at := floor_layer.get_index() + 1
	for y in range(0, H, CHUNK):
		for x in range(0, W, CHUNK):
			var c := Rect2i(x, y, mini(CHUNK, W - x), mini(CHUNK, H - y))
			var r := Rect2(Vector2(c.position) * T, Vector2(c.size) * T).grow(3.0)      # overlapping, so no seam shows
			var b = Voxel.Baked.new(vox, r, func(v): _draw_cells(v, c, r))
			b.calm = true
			world.add_child(b)
			world.move_child(b, at)
			at += 1
			shots.append(Shot.new(b, r))
	for tb: Rect2 in tubes:
		var r2 := tb.grow(2.0)
		var b2 = Voxel.Baked.new(vox, r2, func(v): _draw_tube(v, tb))
		b2.calm = true
		world.add_child(b2)
		world.move_child(b2, at)
		at += 1
		shots.append(Shot.new(b2, r2))
	marks_layer = Layer.new(self, "draw_marks")
	world.add_child(marks_layer)
	world.move_child(marks_layer, at)
	shade_layer = Node2D.new()
	shade_layer.draw.connect(_draw_shade)
	world.add_child(shade_layer)
	world.move_child(shade_layer, at + 1)
	for d in ships:
		var up: float = (float(d.high) + float(d.lift)) * vt
		var r3 := Rect2(d.p.x - float(d.rx) - 30.0, d.p.y - float(d.ry) - 30.0 - up, float(d.beam) + 60.0, float(d.len) + 60.0 + up)
		var disp: Dictionary = d
		var b3 = Voxel.Baked.new(vox, r3, func(v): _draw_parked(v, disp))
		b3.visible = false           # shown through vox.put_picture, among everything else that stands
		world.add_child(b3)
		d.shot = Shot.new(b3, r3)
		shots.append(d.shot)
	cut = HullCut.new(vox, world)

func bake_tiles():
	pass

## Draw what has come near the view, drop what is far from it. Everything on
## screen is drawn at once; what is only near, one a frame.
func step_shots():
	var still := absf(zoom - zoom_to) < 0.001
	var spare := 1
	for s: Shot in shots:
		if not s.rect.intersects(view_rect.grow(KEEP)):
			s.drop()
			continue
		var stale := s.zoom <= 0.0 or absf(zoom - s.zoom) > s.zoom * 0.12 or (still and absf(zoom - s.zoom) > 0.002)
		if not stale:
			continue
		if not s.rect.intersects(view_rect):
			if spare <= 0:
				continue
			spare -= 1
		s.zoom = zoom
		s.bake.bake(world.scale, vt)
	if deck_bake != null and ready_step >= 3 and absf(float(deck_bake.get_meta("zoom")) - zoom) > (0.002 if still else 0.2):
		deck_bake.set_meta("zoom", zoom)
		deck_bake.bake(world.scale, vt)

func _draw_parked(v, d: Dictionary):
	var o: float = d.p.y + float(d.ry)
	v.put(d.model, d.p, -PI * 0.5, d.sc, v.engines(paint_of(d), v.ENGINES_OFF), d.lift, o)
	if int(d.area) >= 0:             # the ones outside float at their gangways, legs folded
		Gear.draw(v, d.model, d.p, -PI * 0.5, d.sc, 1.0, 0.0, 0.0, o, Color(0, 0, 0, 1))

func area_at(p: Vector2) -> int:
	for a in range(areas.size()):
		if (areas[a] as Rect2).has_point(p):
			return a
	return -1

func _draw_cells(v, c: Rect2i, r: Rect2):
	var bays: Array = []
	for d in ships:
		if int(d.area) >= 0 and bay(d).intersects(r):
			bays.append([d, bay(d)])
	var mid := int(W / 2)
	var aisle := int(areas[3].position.y / T - CROSS * 0.5)
	for y in range(maxi(0, c.position.y - 1), mini(H, c.end.y + 1)):
		for x in range(maxi(0, c.position.x - 1), mini(W, c.end.x + 1)):
			var p := Vector2((x + 0.5) * T, (y + 0.5) * T)
			if bays.any(func(b): return (b[1] as Rect2).has_point(p)):
				continue
			var a := area_at(p)
			var nm := SalesDepth.stone(x, y)
			var ang := 0.0
			var z := 0.0
			if a >= 0:
				nm = "vx_sd_floor_" + str(AREAS[a].floor)
			elif absi(y - aisle) <= 1 or (absi(x - mid) <= 1 and y > H - 9):
				nm = "vx_sl_runner" + ("_v2" if (x + y) % 2 == 0 else "")
			elif (y == 2 or y == H - 15) and x > 2 and x < W - 3:
				nm = "vx_sd_trench_works" + ("_v2" if x % 2 == 1 else "")
				z = SalesDepth.CHANNEL_LIFT
			v.put(nm, p, ang, 1.0, tint(HALL_SLOT), z, -10000.0 + p.y)
	for b in bays:
		var d: Dictionary = b[0]
		var br: Rect2 = b[1]
		var who := str(ZONES[int(d.zone)].short).to_lower()
		for i in range(roundi(br.size.x / 72.0)):
			for j in range(roundi(br.size.y / 72.0)):
				var q := br.position + Vector2(i + 0.5, j + 0.5) * 72.0
				if r.grow(40.0).has_point(q):
					v.put("vx_sl_floor_" + who + ("_v2" if Vary.cell_hash(i, j, 71) % 9 == 0 else ""), q, 0.0, 1.0, tint(BRAND_SLOT + int(d.zone)), 0.0, -8500.0 + q.y)

func _draw_tube(v, tb: Rect2):
	for y in range(roundi(tb.size.y / T)):
		for x in range(roundi(tb.size.x / T)):
			var p := tb.position + Vector2(x + 0.5, y + 0.5) * T
			v.put("vx_int_floor_grate" if x == 1 else "vx_int_floor_hazard", p, 0.0 if x == 1 else PI * 0.5, 1.0, tint(COOL_SLOT), 0.0, p.y)

# ------------------------------------------------------------------- draw

func draw_room(v):
	bank.draw(v, view_rect)
	bank.light(v, player.p)
	for pr in props:
		if visible_at(pr[1], 150.0 * float(pr[3]), pr[5]):
			v.put(pr[0], pr[1], pr[2], pr[3], tint(pr[4]), pr[5], pr[6])
	for d in ships:
		if is_same(d, open_d) and cut.k > 0.0 and ready_step >= 3:
			if cut.k > 0.35:
				d.ship.draw_live(v, stub)
			continue
		var s: Shot = d.shot
		if s.zoom > 0.0 and s.rect.intersects(view_rect):
			var o: float = d.p.y + float(d.ry)
			var tex: Texture2D = s.bake.vp.get_texture()
			v.put_picture(tex, s.rect, Rect2(Vector2.ZERO, Vector2(s.bake.vp.size)), o, player.p.y < o)
	for r in reps:
		if visible_at(r.p, 30.0):
			if not r.has("folk"):
				r["folk"] = Folk.make("clerk", int(r.zone) * 13 + int(r.p.x), Folk.near(zone_col(int(r.zone)))) if int(r.zone) >= 0 else Folk.make("clerk", 19)
			Folk.keeper(v, r, 0.0, r.p.y + 0.1, t, player.p)
	for n in npcs:
		if not visible_at(n.p, 30.0):
			continue
		var who := Folk.of(n, "pilot" if n.model == "pilot" else "town", int(n.slot) * 1000 + int(n.speed * 100.0))
		var mv := bool(n.get("mv", false))
		var look := Folk.glance(who, t) * (0.5 if mv else 1.0)
		if n.p.distance_to(player.p) < 44.0 and Folk.dice(who, 2) < 0.7:
			look = Folk.toward(n.p, float(n.face), player.p)
		Folk.draw(v, who, n.p, n.face, 0.0, n.p.y + 0.1, float(n.walk), mv, "" if mv else Folk.doing(who, "browse", t), "", look)
	if buddy != null:
		buddy.draw(v)
	var pose := "idle" if not player.moving else Gait.pose(float(player.walk), true)
	g.personal.draw(v, player.p, player.face, floor_z(player.p) + bounce(player.walk, player.moving), player.p.y + 0.1, pose)
	if near is Dictionary:
		v.add_light(near.get("term", near.p), 40.0, 140.0, HOLO, 0.6 + flash)

func draw_holo(_v):
	pass

func draw_cap(_v):
	pass

## Ships passing far off, beyond the capital ships.
func draw_out(v):
	if view_rect.position.y > 0.0:
		return
	super(v)

## Open space past the north wall, and the station's hull along it.
func draw_space(ci: CanvasItem):
	var srng := RandomNumberGenerator.new()
	srng.seed = 9
	var x0: float = lmap.rect.position.x - 1200.0
	var w: float = lmap.rect.size.x + 2400.0
	ci.draw_rect(Rect2(x0, north - 1400.0, w, 1400.0 - north), Color("#050a18"))
	for i in range(1600):
		var p := Vector2(x0 + srng.randf() * w, north - 1400.0 + srng.randf() * (1400.0 - north))
		var b := srng.randf_range(0.3, 1.0)
		ci.draw_rect(Rect2(p, Vector2(3.0, 3.0 / sy) * (1.6 if b > 0.93 else 0.8)), Color(0.75 + 0.25 * b, 0.85, 1.0, b))
	for i in range(9):
		var np := Vector2(x0 + w * (0.1 + 0.1 * i), north * (0.25 + 0.09 * (i % 5)))
		ci.draw_texture_rect(pool_tex(), Rect2(np - Vector2(1500, 1700), Vector2(3000, 3400)), false, Color(0.2, 0.16, 0.42, 0.16) if i % 2 == 0 else Color(0.08, 0.24, 0.42, 0.16))
	# the hull the hall stands on
	ci.draw_rect(Rect2(-60.0, -34.0, W * T + 120.0, 40.0), Color("#1a212c"))
	for k in range(int(W / 6)):
		ci.draw_rect(Rect2((k * 6.0 + 2.0) * T, -30.0, 30.0, 5.0), Color(1.0, 0.76, 0.42, 0.8))

func draw_frame(_ci: CanvasItem):
	pass

func draw_floor(ci: CanvasItem):
	ci.draw_rect(Rect2(0, 0, W * T, H * T), Color("#0b0e14"))

func draw_marks(ci: CanvasItem):
	for a in range(areas.size()):
		var c := Color(str(AREAS[a].col))
		var r: Rect2 = areas[a]
		ci.draw_rect(r, Color(c, 0.05))
		ci.draw_rect(r, Color(c, 0.75), false, 5.0)
		ci.draw_rect(r.grow(7.0), Color(c, 0.18), false, 9.0)
	for d in ships:
		if int(d.area) >= 0:
			var c2 := zone_col(int(d.zone))
			ci.draw_rect(bay(d), Color(c2, 0.8), false, 3.0)
			ci.draw_rect(bay(d).grow(5.0), Color(c2, 0.2), false, 6.0)
			# the way in
			for k in range(3):
				var y: float = d.foot.y + 62.0 - k * 18.0
				ci.draw_polyline(PackedVector2Array([Vector2(d.foot.x - 22.0, y), Vector2(d.foot.x, y - 14.0), Vector2(d.foot.x + 22.0, y)]), Color(c2, 0.75), 5.0)
			ci.draw_texture_rect(pool_tex(), Rect2(d.p - Vector2(d.rx * 1.35, d.ry * 1.25) + Vector2(14, 18), Vector2(d.rx * 2.7, d.ry * 2.5)), false, Color(0, 0, 0, 0.85))
	depth.draw_fixed(ci)

func _draw_shade():
	depth.draw_live(shade_layer)
	if guide.size() > 1:
		var run := fposmod(t * 60.0, 34.0)
		var gone := 0.0
		for i in range(1, guide.size()):
			var a := guide[i - 1]
			var b := guide[i]
			var l := a.distance_to(b)
			var dir := (b - a) / maxf(l, 0.01)
			while run < gone + l:
				var p := a + dir * (run - gone)
				if visible_at(p, 30.0):
					var sd := dir.orthogonal() * 7.0
					shade_layer.draw_colored_polygon(PackedVector2Array([p + dir * 9.0, p + sd - dir * 5.0, p - dir * 1.0, p - sd - dir * 5.0]), Color(HOLO, 0.9))
				run += 34.0
			gone += l

func draw_pools(_ci: CanvasItem):
	pass

## Shafts of light down onto the ships.
func draw_fx(ci: CanvasItem):
	for d in ships:
		if int(d.area) < 0 or not visible_at(d.p, 700.0, 200.0) or (is_same(d, open_d) and cut.k > 0.0):
			continue
		var col := area_col(d)
		var w0: float = minf(float(d.rx), 220.0) * 0.8
		var gp: Vector2 = d.p
		var tp := gp - Vector2(0, 520.0 * vt)
		ci.draw_polygon(PackedVector2Array([tp + Vector2(-w0 * 0.25, 0), tp + Vector2(w0 * 0.25, 0), gp + Vector2(w0, 0), gp + Vector2(-w0, 0)]),
			PackedColorArray([Color(col, 0.0), Color(col, 0.0), Color(col, 0.07), Color(col, 0.07)]))

# ------------------------------------------------------- finding a ship

func desk_groups() -> Array:
	var out: Array = []
	for a in range(AREAS.size()):
		out.append({"name": str(AREAS[a].name), "col": Color(str(AREAS[a].col)), "hulls": ships.filter(func(d): return int(d.area) == a).map(func(d): return int(d.hull))})
	out.append({"name": "Capital ships", "col": COOL, "hulls": ships.filter(func(d): return int(d.area) < 0).map(func(d): return int(d.hull))})
	return out

func map_rooms() -> Array:
	var out: Array = []
	for a in range(areas.size()):
		out.append({"r": areas[a], "name": str(AREAS[a].name), "sub": str(AREAS[a].sub), "col": Color(str(AREAS[a].col))})
	return out

func can_guide(d: Dictionary) -> bool:
	return d.has("foot") and player.p.distance_to(d.term) > 8.0 * T

## Light a trail over the floor to a ship's terminal.
func guide_to(d: Dictionary) -> bool:
	const C := 36.0
	var astar := AStarGrid2D.new()
	astar.region = Rect2i(0, 0, int(W * T / C), int(H * T / C))
	astar.cell_size = Vector2(C, C)
	astar.offset = Vector2(C, C) * 0.5
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.update()
	crowd_step = true
	for y in range(astar.region.size.y):
		for x in range(astar.region.size.x):
			if blocked(Vector2(x + 0.5, y + 0.5) * C, 11.0):
				astar.set_point_solid(Vector2i(x, y))
	crowd_step = false
	var last := astar.region.size - Vector2i.ONE
	var a := Vector2i((player.p / C).floor()).clamp(Vector2i.ZERO, last)
	var b := Vector2i((stand_spot(d) / C).floor()).clamp(Vector2i.ZERO, last)
	astar.set_point_solid(a, false)
	astar.set_point_solid(b, false)
	guide = astar.get_point_path(a, b, true)
	guide_d = d if guide.size() > 1 else null
	return guide_d != null

func step_guide():
	if guide_d == null:
		return
	if player.p.distance_to(stand_spot(guide_d)) < 3.0 * T:
		guide_d = null
		guide = PackedVector2Array()
		return
	# the trail behind you goes out
	while guide.size() > 2 and player.p.distance_to(guide[1]) < player.p.distance_to(guide[0]) + 4.0:
		guide = guide.slice(1)
