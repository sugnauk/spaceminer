extends "res://src/stations/sales_hall.gd"
## The grand ship hall: every ship the makers sell, at its real size and open
## to walk into, on the floor of three big trading stations (sales_hall.gd
## GRAND_AT). The ships stand in six areas by what they are for (AREAS), each
## on its maker's floor with its ramp to the south; the capital ships are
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
const HallDress := preload("res://src/stations/hall_dress.gd")

## rows: north to south, by hull key (one that isn't on sale is left out). A hull on sale that isn't named here
## joins the area of its role (area_of()).
const AREAS := [
	{"name": "Mining ships", "sign": "mining_ships", "sub": "Dig, scoop and refine", "col": "#f2c230", "floor": "works", "band": 0, "show": "optimus", "big": ["vx_gh_drill", "vx_gh_ore", "vx_fs_engine"],
		"rows": [["dreadminer", "forge"], ["dragline", "cauldron"], ["lodestar", "quarryman", "mattock", "wraith"], ["prospector", "cutter", "badger"]], "kit": ["vx_int_clut_crates", "vx_int_clut_barrels", "vx_int_crates"]},
	{"name": "Warships", "sign": "war_ships", "sub": "Guns first", "col": "#e0404a", "floor": "ops", "band": 0, "show": "wartech", "big": ["vx_gh_cannon", "vx_gh_wing", "vx_sh_missiles"],
		"rows": [["tender", "paragon", "harrow", "seneschal", "palatine"], ["warhammer", "culverin", "bombard", "poleaxe"], ["cormorant", "nocturne", "duskwing"], ["pilgrim", "halberd", "broadsword", "cataphract", "consul", "castellan"], ["percheron", "nightjar", "hawkmoth", "strix", "floe"], ["goshawk", "mace"]], "kit": ["vx_int_cover_cases", "vx_int_clut_canisters", "vx_int_crates"]},
	{"name": "Cargo ships", "sign": "cargo_ships", "sub": "Big holds", "col": "#7fc268", "floor": "steel", "band": 0, "show": "atlas", "big": ["vx_gh_net", "vx_gh_lift", "vx_gh_net"],
		"rows": [["stevedore", "dray"], ["teamster", "capstan"], ["packhorse", "bullock", "mule", "drover"]], "kit": ["vx_int_crates", "vx_int_clut_crates", "vx_int_cargo_box"]},
	{"name": "Explorer ships", "sign": "explorer_ships", "sub": "Long range", "col": "#7fe6ff", "floor": "steel", "band": 1, "show": "helix", "big": ["vx_gh_probe", "vx_fs_engine", "vx_gh_swatch"],
		"rows": [["sojourn", "albatross", "condor"], ["nomad", "eclipse", "seeker", "blackcap"], ["cruiser", "heron", "petrel", "aurelia"]], "kit": ["vx_decor_palm", "vx_decor_tree_small", "vx_int_planter_big"]},
	{"name": "Specialist ships", "sign": "specialist_ships", "sub": "Salvage, rescue and quiet work", "col": "#2fc3ae", "floor": "works", "band": 1, "show": "tidewright", "big": ["vx_gh_pod", "vx_fs_welder", "vx_gh_swatch"],
		"rows": [["dredger", "trawler"], ["scrapjaw", "ghostrunner", "turbot", "scythe"], ["lifeline", "kingfisher", "chamberlain"], ["barnacle", "limpet", "cuttle"]], "kit": ["vx_int_clut_junk", "vx_int_clut_canisters", "vx_int_planter_big"]},
	{"name": "Fighters", "sign": "fighters", "sub": "Small and fast", "col": "#a67cff", "floor": "ops", "band": 1, "show": "umbra", "big": ["vx_gh_wing", "vx_gh_cannon", "vx_gh_swatch"],
		"rows": [["lancer", "gemini", "flint", "tusker", "merlin", "buckler", "katar", "glaive"], ["kestrel", "talon", "hound", "partisan", "tern"], ["vesper", "swift", "sparrow", "starling", "stiletto", "halyard", "mistral", "sirocco"]], "kit": ["vx_int_clut_canisters", "vx_int_planter_big", "vx_decor_palm"]},
]
const WIDE := 196               # tiles, or more if the ships need it
const EDGE := 9.0               # tiles between the north wall and the first ships
const CROSS := 9.0              # and between the two bands of areas
const PLAZA := 19.0             # and from the last area to the doors
const LANE := 5.0               # room south of every ramp
const GAP := 4.0                # between ships side by side
const PATH := 4.5               # more of it between two areas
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
var dress                       # crews, gear, pits, light rigs, what glows (hall_dress.gd)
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
	vox.material.set_shader_parameter("amb_col", Color(0.24, 0.23, 0.27))
	vox.material.set_shader_parameter("sun_power", 0.5)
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
	for k in [["min", 0], ["prospect", 0], ["haul", 2], ["freight", 2], ["cargo", 2], ["explor", 3], ["scout", 3], ["fighter", 5], ["intercept", 5], ["war", 1], ["gun", 1], ["escort", 1], ["carrier", 1],
			["cruiser", 1], ["bomb", 1], ["missile", 1], ["siege", 1]]:
		if role.contains(str(k[0])):
			return int(k[1])
	return 4

func display(i: int, a: int) -> Dictionary:
	var h: Dictionary = g.db.hull(i)
	var m := hull_model(i)
	var s = vox.sprite(m)
	var k: float = ShipLayout.hull_k(str(h.cls), str(h.key))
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
		if g.laurels.earned_only(i) or not g.purchases.listed(i) or not vox.has_sprite(hull_model(i)):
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
	var berths := 0.0                # the hall is at least as wide as what docks along it
	for d in outside:
		berths += float(d.beam) + 2.0 * T
	W = maxi(W, ceili(berths / T / 1.12))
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
					d.p = Vector2(xx + (g2 + float(d.beam)) * 0.5, y - float(d.len) * 0.5)
					xx += float(d.beam) + g2
				y += LANE * T
			x += z.w + gap
		y0 += deep + CROSS * T
	_settle(rows)
	# the capital ships, side by side beyond the north wall
	outside.sort_custom(func(x1, y1): return float(x1.beam) < float(y1.beam))
	if outside.size() > 2:           # the widest two either side of the middle
		outside = [outside[0]] + [outside[2]] + ([outside[3]] if outside.size() > 3 else []) + [outside[1]] + outside.slice(4)
	var span := 0.0
	for d in outside:
		span += float(d.beam)
	# (their gangways reach the hall, 6 tiles in from its ends at most; the ships at the ends may stand out past it)
	var over: float = (float(outside[0].beam) + float(outside[-1].beam)) * 0.5 if not outside.is_empty() else 0.0
	var ogap := clampf((minf(W * T * 1.12, (W - 12.0) * T + over) - span) / maxf(1.0, outside.size() - 1.0), 2.0 * T, 14.0 * T)
	var ox := (W * T - span - ogap * (outside.size() - 1) + (float(outside[-1].beam) - float(outside[0].beam)) * 0.5) * 0.5 if not outside.is_empty() else 0.0
	for d in outside:
		var c := Vector2(clampf(ox + float(d.beam) * 0.5, 6.0 * T, (W - 6.0) * T), -QUAY * T)
		c.x = (floorf(c.x / T) + 0.5) * T
		add_parked(d, c)
		# the gangway runs on under the stern to the ramp's foot (GROWN `aft`)
		var top: float = minf(-QUAY * T, (d.deck as Rect2).end.y) - T
		tubes.append(Rect2(c.x - 1.5 * T, top, 3.0 * T, 0.5 * T - top))
		north = minf(north, -QUAY * T - float(d.len))
		ox += float(d.beam) + ogap



## From rows to groups: every ship is nudged off its line, then they jostle
## until each has room round it and a clear way to its ramp, with a wider path
## between one area's ships and the next one's.
func _settle(rows: Array):
	var all: Array = []
	var home: Array = []
	var jit := RandomNumberGenerator.new()
	jit.seed = 41
	for a in range(rows.size()):
		var mid := Vector2.ZERO
		var n := 0
		for k in range(rows[a].size()):
			var row: Array = rows[a][k]
			for i in range(row.size()):
				var d: Dictionary = row[i]
				var off := absf(i - (row.size() - 1) * 0.5)      # an arrowhead, the middle one ahead
				d.p += Vector2(jit.randf_range(-5.0, 5.0) + (3.0 if k % 2 == 1 else -3.0), jit.randf_range(-3.0, 3.0) + off * 6.0) * T
				all.append(d)
				mid += d.p
				n += 1
		home.append(mid / maxf(1.0, n))
	# a small area at the back stands by the windows, not half way down beside a
	# deep one; the one in front of it comes up into the room that leaves
	var foot := {}
	for a in range(AREAS.size()):
		var tall := 0.0
		for row in rows[a]:
			if not row.is_empty():
				tall += LANE * T + float(row.map(func(d): return float(d.len)).max())
		var at := int(AREAS[a].band)
		var col := foot.size() if at == 0 else a - foot.size()
		if at == 0:
			home[a].y = minf(home[a].y, EDGE * T + tall * 0.5)
			foot[col] = home[a].y + tall * 0.5
		else:
			home[a].y = minf(home[a].y - 48.0 * T, lerpf(float(foot.get(col, 0.0)) + CROSS * T + tall * 0.5, home[a].y - 48.0 * T, 0.4))
	# flat arrays: this is a hundred ships, each against each, hundreds of times
	var n_all := all.size()
	var px := PackedFloat64Array()
	var py := PackedFloat64Array()
	var hw := PackedFloat64Array()
	var hl := PackedFloat64Array()
	var ar := PackedInt32Array()
	for d in all:
		px.append(d.p.x)
		py.append(d.p.y)
		hw.append(float(d.beam) * 0.5)
		hl.append(float(d.len) * 0.5)
		ar.append(int(d.area))
	for step in range(500):
		var calm := true
		for i in range(n_all):
			var ai := ar[i]
			var x := px[i]
			var y := py[i]
			if step < 380:
				var k := 0.012 if step < 200 else 0.004
				x += (home[ai].x - x) * k
				y += (home[ai].y - y) * k
			for j in range(i + 1, n_all):
				var gap := (GAP if ai == ar[j] else GAP + PATH) * T
				var qx := px[j] - x
				var ox := hw[i] + hw[j] + gap - absf(qx)
				if ox <= 0.0:
					continue
				var qy := py[j] - y
				var oy := hl[i] + hl[j] + maxf(gap, (LANE + 1.5) * T) - absf(qy)
				if oy <= 0.0:
					continue
				calm = false
				if ox < oy:
					var push := (ox * 0.5 + 0.5) * (1.0 if qx >= 0.0 else -1.0)
					x -= push
					px[j] += push
				else:
					var push := (oy * 0.5 + 0.5) * (1.0 if qy >= 0.0 else -1.0)
					y -= push
					py[j] += push
			px[i] = clampf(x, hw[i] + 4.0 * T, W * T - hw[i] - 4.0 * T)
			py[i] = maxf(y, hl[i] + EDGE * T)
		if calm and step > 380:
			break
	for i in range(n_all):
		all[i].p = Vector2(px[i], py[i])
	var south := 0.0
	for d in all:
		south = maxf(south, float(d.p.y) + float(d.len) * 0.5 + LANE * T)
	H = ceili(south / T + PLAZA)
	for a in range(AREAS.size()):
		var first := true
		for d in all:
			if int(d.area) != a:
				continue
			var b := Rect2(d.p - Vector2(float(d.beam), float(d.len)) * 0.5, Vector2(float(d.beam), float(d.len) + LANE * T)).grow(T)
			areas[a] = b if first else (areas[a] as Rect2).merge(b)
			first = false
	for d in all:
		add_parked(d, d.p + Vector2(0, float(d.len) * 0.5))
	_ground()

var near_ship: PackedFloat32Array = []   # per floor tile: tiles to the nearest ship's ground
var whose: PackedInt32Array = []         # and the area that ship is in
var way: PackedVector2Array = []        # the promenade, from the doors to the north windows
var on_walk := {}                        # its tiles

## Which floor belongs to which area: the ground round its ships, with a
## wandering edge, so no area is a box.
func _ground():
	near_ship.resize(W * H)
	near_ship.fill(99.0)
	whose.resize(W * H)
	whose.fill(-1)
	const REACH_T := 5
	for d in ships:
		var box := Rect2(d.p - Vector2(float(d.beam) * 0.5, float(d.len) * 0.5), Vector2(float(d.beam), float(d.len) + 2.0 * T))
		var a := Vector2i((box.position / T).floor()) - Vector2i.ONE * REACH_T
		var b := Vector2i((box.end / T).ceil()) + Vector2i.ONE * REACH_T
		for y in range(maxi(0, a.y), mini(H, b.y)):
			for x in range(maxi(0, a.x), mini(W, b.x)):
				var p := Vector2(x + 0.5, y + 0.5) * T
				var out := Vector2(maxf(absf(p.x - box.get_center().x) - box.size.x * 0.5, 0.0), maxf(absf(p.y - box.get_center().y) - box.size.y * 0.5, 0.0)).length() / T
				if out < near_ship[y * W + x]:
					near_ship[y * W + x] = out
					whose[y * W + x] = int(d.area)
	_grounds()
	# the way through: it winds between the groups, and keeps off the ships
	const C := 48.0
	var astar := AStarGrid2D.new()
	astar.region = Rect2i(0, 0, int(W * T / C), int(H * T / C))
	astar.cell_size = Vector2(C, C)
	astar.offset = Vector2(C, C) * 0.5
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.update()
	for y in range(astar.region.size.y):
		for x in range(astar.region.size.x):
			var n := near_ship[mini(H - 1, y * 2 + 1) * W + mini(W - 1, x * 2 + 1)]
			if n < 1.0:
				astar.set_point_solid(Vector2i(x, y))
			else:
				astar.set_point_weight_scale(Vector2i(x, y), 1.0 + 12.0 / (n * n) if n < 90.0 else 1.0)
	var pts := astar.get_point_path(Vector2i(int(W / 4.0), int((H - 14.0) / 2.0)), Vector2i(int(W / 4.0), 2), true)
	for _k in range(4):              # round its corners
		for i in range(1, pts.size() - 1):
			pts[i] = pts[i] * 0.5 + (pts[i - 1] + pts[i + 1]) * 0.25
	way = pts
	var strip := Geometry2D.offset_polyline(way, 1.9 * T, Geometry2D.JOIN_ROUND, Geometry2D.END_ROUND)
	if not strip.is_empty():
		way_shape = strip[0]
	for i in range(1, pts.size()):
		for k in range(4):
			var q := pts[i - 1].lerp(pts[i], k / 4.0)
			for y in range(int(q.y / T) - 2, int(q.y / T) + 3):
				for x in range(int(q.x / T) - 2, int(q.x / T) + 3):
					if (Vector2(x + 0.5, y + 0.5) * T).distance_to(q) < 1.9 * T:
						on_walk[Vector2i(x, y)] = true

var grounds: Array = []         # per area: the outlines of its ground
var way_shape: PackedVector2Array = []

## The ground of each area: round all its pads, grown together.
func _grounds():
	grounds.clear()
	whose.fill(-1)
	for a in range(AREAS.size()):
		var shapes: Array = []
		for d in ships:
			if int(d.area) != a:
				continue
			var one: PackedVector2Array = Geometry2D.offset_polygon(pad_line(d).slice(1), 5.0 * T, Geometry2D.JOIN_ROUND)[0]
			var rest: Array = []
			for q in shapes:             # melt into every shape it touches
				var m := Geometry2D.merge_polygons(q, one).filter(func(k): return not Geometry2D.is_polygon_clockwise(k))
				if m.size() == 1:
					one = m[0]
				else:
					rest.append(q)
			rest.append(one)
			shapes = rest
		var out: Array = []
		for q in shapes:
			for k in Geometry2D.offset_polygon(q, -2.4 * T, Geometry2D.JOIN_ROUND):
				if not Geometry2D.is_polygon_clockwise(k):
					out.append(k)
		grounds.append(out)
		for k: PackedVector2Array in out:
			var b := bounds(k)
			for y in range(maxi(0, int(b.position.y / T)), mini(H, int(b.end.y / T) + 1)):
				for x in range(maxi(0, int(b.position.x / T)), mini(W, int(b.end.x / T) + 1)):
					if whose[y * W + x] < 0 and Geometry2D.is_point_in_polygon(Vector2(x + 0.5, y + 0.5) * T, k):
						whose[y * W + x] = a

static func bounds(k: PackedVector2Array) -> Rect2:
	var b := Rect2(k[0], Vector2.ZERO)
	for q in k:
		b = b.expand(q)
	return b

func area_at(p: Vector2) -> int:
	var x := int(p.x / T)
	var y := int(p.y / T)
	return -1 if p.x < 0.0 or p.y < 0.0 or x >= W or y >= H else whose[y * W + x]

## A parked ship's pad: a rounded shape that follows the hull.
func pad(d: Dictionary) -> Vector2:
	return Vector2(float(d.beam) * 0.5 + 42.0, float(d.len) * 0.5 + 40.0)

func on_pad(d: Dictionary, p: Vector2, less := 0.0) -> bool:
	var h := pad(d) - Vector2.ONE * less
	var q: Vector2 = (p - d.p).abs() / h
	return q.x < 1.0 and q.y < 1.0 and pow(q.x, 2.6) + pow(q.y, 2.6) < 1.0

func pad_line(d: Dictionary, less := 0.0) -> PackedVector2Array:
	var h := pad(d) - Vector2.ONE * less
	var out: PackedVector2Array = []
	for i in range(97):
		var u := TAU * i / 96.0
		out.append(d.p + Vector2(signf(cos(u)) * pow(absf(cos(u)), 0.77) * h.x, signf(sin(u)) * pow(absf(sin(u)), 0.77) * h.y))
	return out

## Park a display with its stern at `stern`, its deck and ramp under it.
func add_parked(d: Dictionary, stern: Vector2):
	var len: float = d.len
	d.p = stern - Vector2(0, len * 0.5)
	d.rx = float(d.beam) * 0.5
	d.ry = len * 0.5
	var hd: Dictionary = g.db.hull(int(d.hull))
	var rows: int = ShipLayout.size_for(d.dims, str(hd.cls), hd).y
	# the ramp's foot comes out level with the stern, as in the hangars
	var c: Vector2 = d.p + Vector2(0, ShipLayout.hull_ahead(str(d.key), len / T, rows) * T)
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
	dress = HallDress.new(self)
	_levels()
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
	dress.big_pieces()
	_aisles()
	dress.crews()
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
		# paint to choose from, and the way about on a screen
		for k in range(3):
			var q := dp + Vector2(sg * (39.0 + k * 13.0) * T, 1.2 * T)
			if q.x > 4.0 * T and q.x < (W - 4.0) * T:
				add_prop(["vx_gh_swatch", "vx_gh_cart", "vx_gh_probe"][k], q, BRAND_SLOT + 4 + k, 0.0, 1.0, Vector2(64, 20))
				add_prop("vx_gh_totem", q + Vector2(sg * 78.0, 8.0), COOL_SLOT, 0.0, 1.0, Vector2(18, 12))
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
	# lit posts and floodlights where the pad's edge curves
	var line := pad_line(d)
	for k in [2, 14, 34, 46, 58, 66, 78, 86]:
		if absf(line[k].x - d.foot.x) > 2.6 * T or line[k].y < d.p.y:
			add_prop("vx_sl_mast" if k in [66, 78] else "vx_sl_post", line[k], slot, 0.0, 1.0 if k in [66, 78] else 1.4, Vector2(12, 8))

## An area: its sign over the way in, its maker's showpiece, and the things
## of its trade where there is room between the ships.
func _area_props(a: int):
	var r: Rect2 = areas[a]
	var ad: Dictionary = AREAS[a]
	# the sign stands on the south edge of its ships, wherever there is room
	var c := Vector2(r.get_center().x, r.end.y)
	var best := INF
	for y in range(int(r.position.y / T) + 6, int(r.end.y / T) + 5):
		for x in range(int(r.position.x / T) + 4, int(r.end.x / T) - 3):
			var q := Vector2(x, y) * T
			if q.y < r.get_center().y:
				continue
			var far := absf(q.x - r.get_center().x) * 0.7 + near_ship[y * W + x] * 60.0 - (q.y - r.position.y) * 0.3
			if far < best and [-150.0, -75.0, 0.0, 75.0, 150.0].all(func(o): return clear_floor(q + Vector2(o, 0), 26.0)) and not on_walk.has(Vector2i(x, y)):
				best = far
				c = q
	add_prop("vx_sg_gantry", c, 0, 0.0, 2.0, Vector2.ZERO, 0.0, c.y)
	add_prop("vx_sg_" + str(ad.sign), c, 0, 0.0, 2.0, Vector2.ZERO, 36.0 * V, c.y + 0.6)
	signs.append(c)
	for sg in [-1.0, 1.0]:
		solids.append(Rect2(c + Vector2(sg * 146.0 - 8.0, -8.0), Vector2(16, 16)))
	var mk: Array = []
	for d in ships:
		if int(d.area) == a and not mk.has(int(d.zone)):
			mk.append(int(d.zone))
	# the big empty stretches first, then the small things of the trade
	var taken: Array = []
	var set_down := func(m: String, need: float, apart: float) -> bool:
		var s = vox.sprite(m)
		if s == null:
			return false
		for _i in range(30):
			var p := Vector2(rng.randf_range(r.position.x + need, r.end.x - need), rng.randf_range(r.position.y + need * 0.7, r.end.y - need * 0.6))
			if area_at(p) == a and clear_floor(p, need) and not taken.any(func(q): return (q as Vector2).distance_to(p) < apart):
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
		if on_pad(d, p, -r) or Rect2(d.foot - Vector2(3.0 * T, 0), Vector2(7.0 * T, LANE * T)).grow(r * 0.6).has_point(p):
			return false
	return not blocked(p, r) and not on_walk.has(Vector2i((p / T).floor()))

var signs: Array = []           # where the areas' signs stand

## Lamps along the promenade, and planting where one area's ground ends.
func _aisles():
	var since := 0.0
	for i in range(1, way.size()):
		since += way[i].distance_to(way[i - 1])
		if since < 7.0 * T:
			continue
		since = 0.0
		var side := (way[i] - way[i - 1]).normalized().orthogonal() * 2.8 * T
		for sg in [-1.0, 1.0]:
			var p: Vector2 = way[i] + side * sg
			if clear_floor(p, 14.0) and not signs.any(func(q): return absf(q.x - p.x) < 180.0 and p.y > q.y and p.y - q.y < 5.0 * T):
				add_prop("vx_sl_post", p, COOL_SLOT, 0.0, 1.8, Vector2(12, 10))
	# where the floor lies open: seats round a few trees, or a maker's showpiece
	var isles: Array = []
	for _i in range(1500):
		var c := Vector2(rng.randf_range(8.0, W - 8.0), rng.randf_range(8.0, H - 18.5)) * T
		if near_ship[int(c.y / T) * W + int(c.x / T)] < 5.0 or isles.any(func(q): return (q as Vector2).distance_to(c) < 14.0 * T) or signs.any(func(q): return (q as Vector2).distance_to(c) < 11.0 * T) or not clear_floor(c, 90.0):
			continue
		isles.append(c)
		match isles.size() % 5:
			0:
				var z := rng.randi() % ZONES.size()
				add_prop("vx_sl_show_" + str(ZONES[z].short).to_lower(), c, BRAND_SLOT + z, 0.0, 1.0, Vector2(74, 46))
				for sg in [-1.0, 1.0]:
					add_prop("vx_sl_post", c + Vector2(sg * 58.0, 26.0), BRAND_SLOT + z, 0.0, 1.4, Vector2(10, 8))
			1:
				_lounge(c)
				add_prop("vx_decor_tree_big", c + Vector2(-8, -40), 0, 0.0, 1.0, Vector2(26, 18))
			3:                       # a piece from one of the trades
				var ad: Dictionary = AREAS[rng.randi() % AREAS.size()]
				var bm: String = ad.big[rng.randi() % ad.big.size()]
				add_prop(bm, c, HALL_SLOT, 0.0, 1.15, (Voxel.dims(vox.sprite(bm)) * V * 0.8).min(Vector2(130, 60)))
				for sg in [-1.0, 1.0]:
					add_prop("vx_gh_rope", c + Vector2(sg * 27.0, 52.0), HALL_SLOT, 0.0, 1.0, Vector2(46, 8))
				add_prop("vx_gh_totem", c + Vector2(-92.0, 34.0), COOL_SLOT, 0.0, 1.0, Vector2(18, 12))
			4:                       # something hot to drink
				add_prop("vx_gh_cart", c, BRAND_SLOT + 3, 0.0, 1.0, Vector2(52, 22))
				for sg in [-1.0, 1.0]:
					add_prop("vx_decor_table_round", c + Vector2(sg * 62.0, 34.0), 0, 0.0, 1.0, Vector2(18, 14))
					for q in [-20.0, 20.0]:
						add_prop("vx_decor_stool", c + Vector2(sg * 62.0 + q, 38.0), 0, 0.0, 1.0, Vector2(10, 8))
			2:                       # a grove
				for k in range(6):
					var q := c + Vector2.from_angle(k * 1.1 + rng.randf() * 0.5) * Vector2(rng.randf_range(24, 78), rng.randf_range(18, 56))
					if not blocked(q, 9.0):
						add_prop(["vx_decor_tree_big", "vx_decor_shrub", "vx_decor_palm", "vx_decor_tree_small", "vx_decor_fern", "vx_decor_flowers"][k], q, 0, 0.0, 1.0, Vector2(20, 14))
	const GREEN := ["vx_int_planter_big", "vx_decor_tree_small", "vx_decor_palm", "vx_decor_shrub", "vx_decor_bamboo", "vx_decor_fern", "vx_decor_tree_big"]
	for y in range(5, H - 16):
		for x in range(2, W - 2):
			var p := Vector2(x + 0.5, y + 0.5) * T
			if area_at(p) >= 0 or (area_at(p + Vector2(T, 0)) < 0 and area_at(p - Vector2(T, 0)) < 0 and area_at(p + Vector2(0, T)) < 0):
				continue
			var h := Vary.cell_hash(x, y, 91)
			# in clumps, with open ground between
			if h % 100 > (34 if sin(x * 0.33) + sin(y * 0.41 + x * 0.12) > 0.5 else 3):
				continue
			var m: String = GREEN[h / 100 % GREEN.size()]
			if vox.sprite(m) != null and clear_floor(p, 20.0) and not signs.any(func(q): return absf(q.x - p.x) < 190.0 and p.y > q.y - 20.0 and p.y - q.y < 5.0 * T):
				add_prop(m, p + Vector2(h % 13 - 6, h % 9 - 4), HALL_SLOT, 0.0, 1.0, Vector2(22, 16))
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
		lm.pool(d.p, maxf(b, 9.0 * T) * 0.85, Light.SOFT, 1.3)
		lm.pool(d.foot + Vector2(0, 40.0), maxf(minf(b, 20.0 * T), 8.0 * T), Light.WARM, 1.5)
		lm.pool(d.p - Vector2(0, l * 0.36), maxf(b, 8.0 * T) * 0.8, Light.SOFT, 1.0)
		lm.strip(d.p - Vector2(0, l * 0.4), d.p + Vector2(0, l * 0.4), maxf(b * 0.62, 7.0 * T), Light.WARM, 0.8)
		if int(d.area) >= 0:
			lm.pool(d.p + Vector2(0, l * 0.2), maxf(b, l) * 0.8, area_col(d), 0.42)
	for q in signs:
		lm.pool(q + Vector2(0, 40.0), 9.0 * T, Light.WARM, 1.1)
	for i in range(0, way.size(), 3):
		if r.grow(8.0 * T).has_point(way[i]):
			lm.pool(way[i], 7.0 * T, Light.WARM, 0.75)
	for y in range(int(H / 13.0)):       # and a low warm light over all of it
		for x in range(int(W / 13.0)):
			var q := Vector2(x + 0.5, y + 0.5) * 13.0 * T
			if r.grow(12.0 * T).has_point(q):
				lm.pool(q, 14.0 * T, Light.WARM, 0.28)
	for k in range(int(W / 9.0)):
		lm.pool(Vector2((k + 0.5) * 9.0, 3.0) * T, 7.0 * T, Light.WARM, 0.8)
		lm.pool(Vector2((k + 0.5) * 9.0, H - 5.0) * T, 9.0 * T, Light.WARM, 0.95)
	for tb: Rect2 in tubes:
		lm.strip(tb.position + Vector2(tb.size.x * 0.5, 0), Vector2(tb.get_center().x, tb.end.y + T), 4.0 * T, Light.CYAN, 0.55)
	lm.pool(DESK_P * T, 14.0 * T, Light.WARM, 0.95)
	dress.paint(lm, r, Light)

func add_lights(_v, _n: int):
	pass                          # the light map has them all

# ---------------------------------------------------------- walking about

func floor_z(p: Vector2) -> float:
	var ground := (_level(p + Vector2(-7, -7)) + _level(p + Vector2(7, -7)) + _level(p + Vector2(-7, 7)) + _level(p + Vector2(7, 7))) * 0.25
	for d in ships:
		if (d.deck as Rect2).grow(T).has_point(p):
			return maxf(d.ship.floor_z(p), ground) if ground < 0.0 else d.ship.floor_z(p)
	return ground

## The floor steps down twice: from a pad to its area's ground, and from that
## to the hall. The pads are the zero the ships' decks are measured from.
const STEP := 5.0
var level: PackedByteArray = []

func _levels():
	level.resize(W * H)
	for i in range(level.size()):
		level[i] = 1 if whose[i] >= 0 else 2
	for d in ships:
		if int(d.area) < 0:
			continue
		var h := pad(d)
		for y in range(maxi(0, int((d.p.y - h.y) / T)), mini(H, int((d.p.y + h.y) / T) + 1)):
			for x in range(maxi(0, int((d.p.x - h.x) / T)), mini(W, int((d.p.x + h.x) / T) + 1)):
				if on_pad(d, Vector2(x + 0.5, y + 0.5) * T):
					level[y * W + x] = 0

func _level(p: Vector2) -> float:
	var x := int(p.x / T)
	var y := int(p.y / T)
	return 0.0 if p.x < 0.0 or p.y < 0.0 or x >= W or y >= H or level.is_empty() else -STEP * level[y * W + x]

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
		if d.ship.blocked(box, p) or (d.ship.way != null and d.ship.way.blocks(box)):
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
	if grid_n < 0 or grid_n > solids.size():
		grid.clear()
		grid_n = 0
	var fresh := solids.slice(grid_n)
	grid_n = solids.size()
	for s: Rect2 in fresh:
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
	var way = open_d.ship.way
	if way != null and ready_step >= 3:
		way.step(dt, [player.p], [player.p], true, g.smoke, g.audio.ship.ramp.bind(str(way.ship.maker)), func(snd, db): g.audio.play(snd, Vector2.ZERO, db))
		open_d.ship.moves.still = bool(g.settings.get("motion", false))
		open_d.ship.moves.step(dt, [player.p], false, g.smoke, func(snd, db): g.audio.play(snd, Vector2.ZERO, db))
	cut.step(dt, ready_step >= 3 and ((at_it and is_same(best, open_d)) or (way != null and way.busy())))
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
			b.visible = false
			world.add_child(b)
			var sh := Shot.new(b, r)
			shots.append(sh)
			# a little inside the picture: its outermost pixels are half covered
			var i := r.grow(-1.5)
			var pts := PackedVector2Array([i.position, Vector2(i.end.x, i.position.y), i.end, Vector2(i.position.x, i.end.y)])
			var uv: PackedVector2Array = []
			for q in pts:
				uv.append((q - r.position) / r.size)
			laid.append({"shot": sh, "polys": [[pts, uv]], "level": 3})
	for tb: Rect2 in tubes:
		var r2 := tb.grow(2.0)
		var b2 = Voxel.Baked.new(vox, r2, func(v): _draw_tube(v, tb))
		b2.calm = true
		world.add_child(b2)
		world.move_child(b2, at)
		at += 1
		shots.append(Shot.new(b2, r2))
	# floors laid to a shape: the areas' ground, the promenade, the ships' pads
	for a in range(AREAS.size()):
		for k in grounds[a]:
			_lay(k, 1, func(v, r): _tiles_in(v, r, "vx_sd_floor_" + str(AREAS[a].floor), HALL_SLOT))
	if way_shape.size() > 2:
		_lay(way_shape, 2, func(v, r): _tiles_in(v, r, "vx_sl_plate", HALL_SLOT))
	for d in ships:
		if int(d.area) >= 0:
			var disp2: Dictionary = d
			_lay(pad_line(d).slice(1), 0, func(v, r): _pad_floor(v, disp2, r))
	marks_layer = Node2D.new()
	world.add_child(marks_layer)
	world.move_child(marks_layer, at)
	_marks()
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
	for st in dress.stills:
		var b4 = Voxel.Baked.new(vox, st.rect, func(v): dress.draw_still(v, st))
		b4.visible = false
		world.add_child(b4)
		st["shot"] = Shot.new(b4, st.rect)
		shots.append(st.shot)
	cut = HullCut.new(vox, world)
	cut.fold = 0.0

var laid: Array = []            # {shot, polys: [[points, uvs]]}

## A floor cut to an outline: drawn in blocks like the rest of the floor, each
## shown through a polygon (draw_marks), so its edge is a clean curve.
func _lay(k: PackedVector2Array, lvl: int, paint_fn: Callable):
	var b := bounds(k)
	var step := CHUNK * T
	var ny := maxi(1, ceili(b.size.y / step))
	var nx := maxi(1, ceili(b.size.x / step))
	var one := b.size / Vector2(nx, ny)
	for j in range(ny):
		for i in range(nx):
			var r := Rect2(b.position + Vector2(i, j) * one, one)
			var polys: Array = []
			for q in Geometry2D.intersect_polygons(k, PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])):
				var uv: PackedVector2Array = []
				for pt in q:
					uv.append((pt - r.position) / r.size)
				if not Geometry2D.triangulate_polygon(q).is_empty():
					polys.append([q, uv])
			if polys.is_empty():
				continue
			var bk = Voxel.Baked.new(vox, r, func(v): paint_fn.call(v, r))
			bk.calm = true
			bk.visible = false
			world.add_child(bk)
			var sh := Shot.new(bk, r)
			shots.append(sh)
			laid.append({"shot": sh, "polys": polys, "level": lvl})

func _tiles_in(v, r: Rect2, nm: String, slot: int):
	for y in range(int(r.position.y / T) - 1, int(r.end.y / T) + 2):
		for x in range(int(r.position.x / T) - 1, int(r.end.x / T) + 2):
			var p := Vector2(x + 0.5, y + 0.5) * T
			v.put(nm + ("_v2" if nm == "vx_sl_plate" and (x + y) % 2 == 0 else ""), p, 0.0, 1.0, tint(slot), -6.0 if nm == "vx_sl_plate" else 0.0, -10000.0 + p.y)

func _pad_floor(v, d: Dictionary, r: Rect2):
	var who := str(ZONES[int(d.zone)].short).to_lower()
	var h := pad(d)
	for j in range(-ceili(h.y / 72.0), ceili(h.y / 72.0) + 1):
		for i in range(-ceili(h.x / 72.0), ceili(h.x / 72.0) + 1):
			var c: Vector2 = d.p + Vector2(i, j) * 72.0
			if r.grow(50.0).has_point(c):
				v.put("vx_sl_floor_" + who + ("_v2" if Vary.cell_hash(i, j, 71) % 9 == 0 else ""), c, 0.0, 1.0, tint(BRAND_SLOT + int(d.zone)), 0.0, -8500.0 + c.y)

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

func _draw_cells(v, c: Rect2i, r: Rect2):
	for y in range(maxi(0, c.position.y - 1), mini(H, c.end.y + 1)):
		for x in range(maxi(0, c.position.x - 1), mini(W, c.end.x + 1)):
			var p := Vector2((x + 0.5) * T, (y + 0.5) * T)
			var nm := SalesDepth.stone(x, y)
			var z := 0.0
			if (y == 2 or y == H - 15) and x > 2 and x < W - 3:
				nm = "vx_sd_trench_works" + ("_v2" if x % 2 == 1 else "")
				z = SalesDepth.CHANNEL_LIFT
			v.put(nm, p, 0.0, 1.0, tint(HALL_SLOT), z, -10000.0 + p.y)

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
	for st in dress.stills:
		var s: Shot = st.shot
		if s.zoom > 0.0 and s.rect.intersects(view_rect):
			v.put_picture(s.bake.vp.get_texture(), s.rect, Rect2(Vector2.ZERO, Vector2(s.bake.vp.size)), float(st.order), player.p.y < float(st.order))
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
	dress.draw_live(v)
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

## One bit of the painted floor. Each is a node, so what is off screen costs
## nothing: the whole floor in one node is drawn whole every frame.
class Mark extends Node2D:
	var fn: Callable
	func _init(f: Callable):
		fn = f
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	func _draw():
		fn.call(self)

func _mark(fn: Callable):
	marks_layer.add_child(Mark.new(fn))

## Everything painted on the floor, from the bottom up.
func _marks():
	_mark_laid(3)
	_mark_laid(2)
	if way_shape.size() > 2:
		var edge := way_shape.duplicate()
		edge.append(way_shape[0])
		_mark(func(ci):
			ci.draw_polyline(edge, Color(0.05, 0.06, 0.08, 0.9), 6.0)
			ci.draw_polyline(edge, Color(1.0, 0.76, 0.42, 0.55), 2.0))
	for a in range(grounds.size()):
		for k: PackedVector2Array in grounds[a]:
			_mark(func(ci): _skirt(ci, k, Color(str(AREAS[a].col)), 9.0))
	_mark_laid(1)
	for a in range(grounds.size()):
		for k: PackedVector2Array in grounds[a]:
			var line := k.duplicate()
			line.append(k[0])
			_mark(func(ci):
				ci.draw_polyline(line, Color(0.05, 0.06, 0.08, 0.9), 7.0)
				ci.draw_polyline(line, Color(Color(str(AREAS[a].col)), 0.55), 2.5))
	dress.wear_marks(_mark)
	_mark(dress.draw_lines)
	var on_pads: Array = ships.filter(func(d): return int(d.area) >= 0)
	for d in on_pads:
		_mark(func(ci): _skirt(ci, pad_line(d).slice(1), zone_col(int(d.zone)), 12.0))
	_mark_laid(0)
	for d in on_pads:
		_mark(func(ci): _pad_marks(ci, d))
	for pt in dress.pits:
		_mark(func(ci): dress.draw_pit(ci, pt))
	for c in dress.cables:
		_mark(func(ci): dress.draw_cable(ci, c))
	_mark(depth.draw_fixed)
	var cells := {}
	for sh in depth.shades:
		var c := Vector2i(((sh[0] as Vector2) / (18.0 * T)).floor())
		if not cells.has(c):
			cells[c] = []
		cells[c].append(sh)
	for l in cells.values():
		_mark(func(ci): depth.draw_shades(ci, l))

func _pad_marks(ci: CanvasItem, d: Dictionary):
	var c2 := zone_col(int(d.zone))
	ci.draw_polyline(pad_line(d, 1.0), Color(0.08, 0.09, 0.11), 9.0)
	ci.draw_polyline(pad_line(d, 0.0), Color(c2, 0.9), 3.0)
	ci.draw_polyline(pad_line(d, -8.0), Color(c2, 0.16), 9.0)
	for k in range(3):               # the way in
		var y: float = d.foot.y + 62.0 - k * 18.0
		ci.draw_polyline(PackedVector2Array([Vector2(d.foot.x - 22.0, y), Vector2(d.foot.x, y - 14.0), Vector2(d.foot.x + 22.0, y)]), Color(c2, 0.75), 5.0)
	ci.draw_texture_rect(pool_tex(), Rect2(d.p - Vector2(d.rx * 1.35, d.ry * 1.25) + Vector2(14, 18), Vector2(d.rx * 2.7, d.ry * 2.5)), false, Color(0, 0, 0, 0.85))

func _mark_laid(lvl: int):
	for l in laid:
		if int(l.level) == lvl:
			_mark(func(ci):
				for q in l.polys:
					ci.draw_polygon(q[0], PackedColorArray([Color.WHITE]), q[1], l.shot.bake.vp.get_texture()))

## The front of a raised floor: its shadow, its face, and a strip of light
## under its lip. Only what shows past the floor's own edge is painted, since
## these are the largest shapes in the hall.
func _skirt(ci: CanvasItem, k: PackedVector2Array, col: Color, up: float):
	var band := func(o: Vector2, c: Color):
		var moved: PackedVector2Array = []
		for q in k:
			moved.append(q + o)
		for part in Geometry2D.clip_polygons(moved, k):
			if not Geometry2D.triangulate_polygon(part).is_empty():
				ci.draw_colored_polygon(part, c)
	for i in range(3):
		band.call(Vector2(4.0 + i * 4.0, up + 4.0 + i * 6.0), Color(0, 0, 0, 0.22))
	band.call(Vector2(0, up), Color("#12161d"))
	band.call(Vector2(0, up - 2.5), Color(col.r * 0.32 + 0.05, col.g * 0.32 + 0.05, col.b * 0.32 + 0.05))
	band.call(Vector2(0, up * 0.55), col.lightened(0.25))
	band.call(Vector2(0, up * 0.55 - 2.0), Color("#20252e"))

func _draw_shade():
	depth.draw_live(shade_layer)
	dress.draw_shadows(shade_layer)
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
	dress.draw_glow(ci)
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
	guide = walk_path(walk_grid(), player.p, stand_spot(d))
	guide_d = d if guide.size() > 1 else null
	return guide_d != null

const PATH_CELL := 36.0

var walks: AStarGrid2D = null
var walks_n := -1                # how many solids it was made with

## The floor as a grid of where there is room to walk (ships are shut). Kept
## until something new stands on the floor.
func walk_grid() -> AStarGrid2D:
	const C := PATH_CELL
	if walks != null and walks_n == solids.size():
		return walks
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
	walks = astar
	walks_n = solids.size()
	return astar

func walk_path(astar: AStarGrid2D, from: Vector2, to: Vector2) -> PackedVector2Array:
	var last := astar.region.size - Vector2i.ONE
	var a := Vector2i((from / PATH_CELL).floor()).clamp(Vector2i.ZERO, last)
	var b := Vector2i((to / PATH_CELL).floor()).clamp(Vector2i.ZERO, last)
	var was := [astar.is_point_solid(a), astar.is_point_solid(b)]
	astar.set_point_solid(a, false)
	astar.set_point_solid(b, false)
	var path := astar.get_point_path(a, b, true)
	astar.set_point_solid(a, was[0])
	astar.set_point_solid(b, was[1])
	return path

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
