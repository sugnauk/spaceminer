extends "res://src/stations/deck_room.gd"
## Inside a great station: one deck, cut to the outline the station has in
## space (station_plans.gd, written by art/voxel/pipeline/station_plans.py from
## the same shapes as the body outside). The hall at the tower's foot is where
## the tower stands; a street with a tram runs to each dock at the bearing it
## has outside; the dry docks, gardens and dishes on the roof are here to walk
## round (station_marks.gd); the shops fill the districts between.
##
## You come and go by the lifts at the dock your ship is berthed at. Each street
## ends in a loading bay with a cargo lift (dock_lift.gd). The other docks are
## busy with someone else's.
##
## Gallows Rock is a hollowed rock, not one of these: it keeps exchange.gd.

const Plans := preload("res://src/stations/station_plans.gd")
const Outline := preload("res://src/stations/station_outline.gd")
const Courts := preload("res://src/stations/deck_courts.gd")
const Corners := preload("res://src/stations/card_corners.gd")
const Marks := preload("res://src/stations/station_marks.gd")
const Wonders := preload("res://src/stations/deck_wonders.gd")
const Carriage := preload("res://src/stations/carriage.gd")
const DayShift := preload("res://src/stations/day_shift.gd")
const TramLines := preload("res://src/stations/tram_lines.gd")
const CardTable := preload("res://src/broadside/table.gd")
const DockLift := preload("res://src/stations/dock_lift.gd")
const Festival := preload("res://src/stations/festival_deck.gd")
const CupDeck := preload("res://src/broadside/cup_deck.gd")

const WALK_Z := 6.0             # the districts stand this far over the streets
const ROOF := 45.0              # height of a storey of housing (vx_sm_house)
const BEHIND := 34.0            # floor a wall that high hides north of it
const FOOT := 6.9               # tiles from the tower's middle to its lift doors
const TRAM := 100               # a tram stop's "to": TRAM + line * 2 + end
const TransitMap := preload("res://src/stations/transit_map.gd")
const TransitHud := preload("res://src/stations/transit_hud.gd")
const TRAM_SPEED := 190.0       # wu/s; carrying you RIDE_SPEED
const RIDE_SPEED := 220.0
const CALL_SPEED := 620.0       # coming when you call it
const CALL_FROM := 760.0        # from no further away than this
const TRAM_L := 117.0           # half a tram's length and width
const TRAM_W := 28.0
const TRAM_NOSE := 7.0         # you stop this far before its ends
const TRAM_WAIT := 5.0
const DOCK_NAMES := ["CAPITAL DOCK", "MAIN HANGAR", "SHUTTLE PADS", "MOORING ARM", "TRAFFIC HANGAR"]
const DOCK_SUBS := ["XL ships", "M and L ships", "S ships", "The Worldbreaker's arm", "Freight and ferries"]
## Each district's name, floor and what stands on its squares, by letter.
const DISTRICTS := {
	"a": {"name": "Civic quarter", "floor": "vx_int_dp_isle", "lane": "vx_int_floor_walk", "dress": [["board", "seats"], ["globe", "terminals"]]},
	"b": {"name": "Consumables market", "floor": "vx_sd_floor_timber", "lane": "vx_sd_floor_tile", "dress": [["dining", "dining"], ["dining", "vending"]]},
	"c": {"name": "Outfitters' row", "floor": "vx_int_dp_isle", "lane": "vx_sd_floor_timber", "dress": [["armour", "seats"], ["seats", "weapons"]]},
	"d": {"name": "Shipworks", "floor": "vx_sd_floor_works", "lane": "vx_int_floor_walk", "dress": [["ship_holo", "seats"], ["crates", "terminals"]]},
	"e": {"name": "Yards", "floor": "vx_sd_floor_steel", "lane": "vx_sd_floor_works", "dress": [["crates", "vending"], ["ship_holo", "crates"]]},
	"q": {"name": "Crew quarters", "floor": "vx_sd_floor_timber", "lane": "vx_int_dp_isle", "dress": [["plants", "seats"], ["seats", "dining"]]}}
## Each style's own names for them.
const NAMES := {
	"clan": {"a": "Moot ground", "b": "Feast row", "c": "Kit row", "d": "Fitters' yard", "e": "The scrapways", "q": "Clan holds"},
	"hive": {"a": "Speaking hollow", "b": "Feeding pools", "c": "Shell terraces", "d": "Growing sheds", "e": "Drone ways", "q": "The burrows"},
	"gilt": {"a": "Exchange court", "b": "Lantern market", "c": "Silk row", "d": "Chandlers' quay", "e": "Free yards", "q": "The lofts"},
	"": {"a": "Town square", "b": "Mess row", "c": "Stores", "d": "Shipworks", "e": "Workshops", "q": "Habs"}}
const SCATTER := {"a": ["planter", "bench", "vend", "tree", "planter", "bench", "tree"], "b": ["planter", "stall", "cart_food", "table", "bench", "vend", "planter"], "c": ["planter", "bench", "plant", "stall"],
	"d": ["cargo", "cart", "barrels", "rack"], "e": ["cargo", "loader", "barrels", "rack", "cases"], "q": ["planter", "bench", "green", "tree", "table"]}

var shape := "colony"
var plan: Dictionary = {}
var marks
var trams: Array = []           # {pts, len, lo, hi (where it halts), at, dir, wait, dock, car (carriage.gd), sides}
var house_fronts: Array = []    # {p: the foot of its front, up: storeys, wide, deep}: where banners hang (station_ads.gd, hall_adverts.gd)
var bigs: Array = []            # add_big: [model, p, angle, z, order, west, east, how far north it covers]
var riding := -1                # the tram you are on, or getting on or off
var coming := false             # you called it and it is on its way
var ride_t := 0.0               # how far along the ride is, 0 to 1
var ride_end := 0
var stop_at_ := [0, 0]          # the line and end you opened the picker at
var thud                         # what you see of the ride (transit_hud.gd)
var stops: Array = []           # {p, line, end, label}
var tower := Vector2.ZERO
var bays: Array = []            # the docks' cargo lifts (dock_lift.gd)
var shaft                       # what of them is under the floor
var desk_at := Vector2.INF      # the rescue desk's own place
var corners                     # the games tables and their people (card_corners.gd)
var court                       # round the station's landmark (deck_courts.gd)
var doorways: Array = []        # kept clear while the deck is dressed: before each lift
var house_at := Vector2.INF      # the doors of the auction house, where there is one
var homes := false              # there is an Oruun quarter up the tower
var place := ""                 # the district you are in
var row_of: PackedStringArray = []
var cup                         # the Broadside cup played here (broadside/cup_deck.gd), or null
var fest                        # the festival being held here (festival_deck.gd), or null

## The plan of the station in this style at planet wi.
static func shape_of(g_, style: String, wi: int) -> String:
	if style in ["concord", "clans", "swarm", "free_port"]:
		return style
	var ex = g_.get("exchange")
	var sh: String = ex.shape(wi) if ex != null else "colony"
	return sh if sh.begins_with("colony") else "colony"

## The dock a hull of this class berths at (exchange_dock.gd DOCKS order).
static func dock_of(cls: String) -> int:
	return {"XL": 0, "M": 1, "L": 1, "S": 2, "X": 3}.get(cls, 1)

## The deck as its map needs it (area_map.gd), without the scene: you can look
## it up from the hangar below.
static func chart(shape_: String, dock: int, closed: Array, kit_ := "", homes_ := false, key := "") -> Dictionary:
	var pl: Dictionary = Courts.apply(shape_, key)
	var gr := Grid.new(int(pl.size[0]), int(pl.size[1]))
	var legend := {"O": {"place": "Tower hall"}, "=": {"z": 0.0}, "-": {"z": 0.0}, "+": {"z": 0.0}, "B": {"z": WALK_Z}, "M": {"z": WALK_Z}}
	for k in DISTRICTS:
		legend[k] = {"z": WALK_Z, "place": NAMES.get(kit_, {}).get(k, DISTRICTS[k].name)}
	gr.from_mask(pl.rows, legend)
	var shops := {}
	for id in pl.shops:
		if not closed.has(id):
			shops[id] = [0, int(pl.shops[id][0]), int(pl.shops[id][1])] + pl.shops[id].slice(3)
	var c := Vector2(pl.tower[0], pl.tower[1])
	var rooms: Array = [{"r": Rect2(c - Vector2(5, 5), Vector2(10, 10)), "name": "Tower hall", "sub": "Contract board"}]
	for m in pl.marks:
		rooms.append({"r": Rect2(m[1], m[2], m[3], m[4]), "name": str(Marks.NAMES[m[0]]).capitalize(), "sub": "Landmark"})
	var pois: Array = []
	for i in range(pl.docks.size()):
		var d: Array = pl.docks[i]
		var p := Vector2(d[0], d[1]) - Vector2.from_angle(deg_to_rad(float(d[2]))) * 7.0
		var poi := {"p": p, "kind": "exit" if i == dock else "door", "name": str(DOCK_NAMES[i]).capitalize(), "sub": "Your ship" if i == dock else str(DOCK_SUBS[i])}
		if i == dock:
			poi["to"] = "hangar"
			poi["tag"] = "SHIP"
		pois.append(poi)
	if homes_:
		pois.append({"p": c + Vector2(0, 3.7), "kind": "lift", "to": OruunQuarter.ID, "tag": "UP", "name": "Tower lift", "sub": "Up to the Oruun Quarter"})
	var blocks: Array = []
	for b in pl.blocks:
		blocks.append(Rect2(b[0], b[1], b[2], b[3]))
	return {"grid": gr, "shops": shops, "rooms": rooms, "pois": pois, "blocks": blocks}

func make_plan() -> Dictionary:
	shape = shape_of(g, region, int(opts.get("wi", g.S.current)))
	ZOOM = 2.6                      # a step back: there is height to see here
	homes = not OruunQuarter.floor_for(g, int(opts.get("wi", g.S.current)), bool(opts.get("home", false))).is_empty()
	plan = Courts.apply(shape, str(g.db.systems[g.db.system_of(int(opts.get("wi", g.S.current)))].key))
	court = Courts.new(self)
	lift_hint = "at your dock: your ship; press M for the map"
	for r in plan.rows:
		row_of.append(r)
	tower = Vector2(plan.tower[0], plan.tower[1])
	var gr := Grid.new(int(plan.size[0]), int(plan.size[1]))
	var legend := {"O": {"tile": "vx_int_floor_walk" if kit == "hive" else "vx_int_floor_plaza", "place": "Tower hall"}, "=": {"tile": "vx_int_floor_walk", "place": "street"},
		"-": {"tile": "vx_int_floor_walk", "place": "street"}, "+": {"tile": "vx_int_floor_hazard", "place": "dock"},
		"B": {"z": WALK_Z, "tile": "vx_sd_floor_steel"}, "x": {"z": WALK_Z, "tile": "vx_sd_floor_steel"}, "M": {"z": WALK_Z, "place": "M"}}
	for k in DISTRICTS:
		legend[k] = {"z": WALK_Z, "tile": _ground(k, "floor"), "place": k}
	gr.from_mask(plan.rows, legend)
	_pave(gr)
	_terrace(gr)
	court.lay(gr, Wonders.foot(self))
	var shops := {}
	for id in plan.shops:
		var s: Array = plan.shops[id]
		if style_open(str(id)):
			shops[id] = [0, int(s[0]), int(s[1])] + s.slice(3)
	return {"floors": [{"id": "deck", "name": str(rs.name) if rs.has("name") else "CONCOURSE", "lv": 1, "crowd": 118, "sub": "Shops · trams · docks", "grid": gr}],
		"shops": shops, "lifts": _ways_out(gr), "outside": {}}

## Paving: a stone edge along the streets, lanes of another floor crossing each
## district, grated channels down the sides of the straight streets.
func _pave(gr):
	for y in range(1, gr.h - 1):
		for x in range(1, gr.w - 1):
			var k := ch(x, y)
			if k == "=":
				for d in [Vector2i(1, 0), Vector2i(0, 1)]:
					var s := Vector2i(d.y, d.x)
					var run := true
					for u in [-1, 0, 1]:
						run = run and ch(x + d.x * u, y + d.y * u) == "="
					if run and ((_raised(x + s.x - d.x, y + s.y - d.y) and _raised(x + s.x + d.x, y + s.y + d.y)) or (_raised(x - s.x - d.x, y - s.y - d.y) and _raised(x - s.x + d.x, y - s.y + d.y))):
						gr.put(x, y, 0.0, "channel" if d.x == 1 else "channel_y")
			elif DISTRICTS.has(k):
				var edge := false
				for d in Grid.DIRS:
					edge = edge or ch(x + d.x, y + d.y) in ["=", "O", "+", "M"]
				if edge:
					gr.put(x, y, WALK_Z, "vx_int_dp_isle")
				elif x % 11 < 2 or y % 9 == 4:
					gr.put(x, y, WALK_Z, _ground(k, "lane"))

## A district's floor, or its lanes'. The Clans' kerb stone is as rusty as
## their timber, so there the two change places where both would meet; the
## colonies keep one of their squares in stone for the same reason.
func _ground(k: String, what: String) -> String:
	if kit == "clan" and k in ["a", "c"] or kit == "" and k == "a":
		what = "lane" if what == "floor" else "floor"
	if kit == "hive":                     # wax is for inside the shops: hide where they trade, ribs where they work
		return ("vx_int_dp_isle" if what == "floor" else "vx_int_floor_walk") if k in ["a", "b", "c", "q"] else ("vx_int_floor_dark" if what == "floor" else "vx_int_dp_isle")
	return DISTRICTS[k][what]

func _raised(x: int, y: int) -> bool:
	return DISTRICTS.has(ch(x, y))

## The tower hall's terraces: raised lawns between the mouths of the streets.
func _terrace(gr):
	for y in range(gr.h):
		for x in range(gr.w):
			if ch(x, y) != "O":
				continue
			var d := Vector2(x + 0.5, y + 0.5) - tower
			var r := hall_ring(d)
			if r < 0.62 or r > 0.855:
				continue
			var clear := absf(d.x) > 5.4 or d.y < 0.0       # the way to the lift doors
			for dk in plan.docks:
				var to := (Vector2(dk[0], dk[1]) - tower).normalized()
				if d.dot(to) > 0.0 and absf(d.dot(to.orthogonal())) < 4.8:
					clear = false
			if clear:
				gr.put(x, y, WALK_Z, "vx_int_dp_isle", "Tower hall")

## How far out in the tower hall d (tiles from its middle) is: 1 at its wall.
## A station's own layout says how wide, deep and square its hall is.
func hall_ring(d: Vector2) -> float:
	var h: Array = plan.get("hall", [20.36, 20.36, 2])
	return pow(pow(absf(d.x) / float(h[0]), float(h[2])) + pow(absf(d.y) / float(h[1]), float(h[2])), 1.0 / float(h[2]))

func ch(x: int, y: int) -> String:
	return " " if y < 0 or y >= row_of.size() or x < 0 or x >= row_of[y].length() else row_of[y][x]

func style_open(id: String) -> bool:
	if id == "hidden":
		return fence
	return not rs.get("closed", []).has(id)

## The dock your ship is at (exchange_dock.gd DOCKS order).
func my_dock() -> int:
	var cls := str(opts.get("dock_cls", ""))
	if cls == "" and g.get("exchange") != null:
		cls = g.exchange.my_class()
	return dock_of(cls)

## A point on the street before dock i, `back` tiles in from the station's edge.
func dock_point(i: int, back: float) -> Vector2:
	var d: Array = plan.docks[i]
	return Vector2(d[0], d[1]) - Vector2.from_angle(deg_to_rad(float(d[2]))) * back

func _ways_out(gr) -> Array:
	var i := my_dock()
	var p := dock_point(i, 2.6)
	var out: Array = []
	for q in lift_spots(i, gr):
		out.append({"id": "lift", "fl": 0, "x": q.x, "y": q.y, "to": -1, "label": "LIFT TO YOUR SHIP", "sign": "▼ LIFT · YOUR SHIP", "car": true})
	if out.is_empty():                 # no room for a lift: you walk out by the bay
		out.append({"id": "dock", "fl": 0, "x": p.x, "y": p.y - 1.2, "to": -1, "label": "YOUR SHIP", "sign": "▼ YOUR SHIP · " + DOCK_NAMES[i]})
	return out

## Where dock i's lifts stand, in tiles: one on each side of its street, or
## both on the far side of a street that runs across the screen (a lift
## always opens toward you). Clear of the gate, the tram and the shops.
func lift_spots(i: int, gr) -> Array:
	for f in [[Vector2i(32, 20), false], [Vector2i(32, 20), true], [Vector2i(64, 36), true]]:      # half tiles back and to the side; closer set, then further off, where a dock is cramped
		var l := _lift_spots(i, gr, f[0], f[1])
		if not l.is_empty():
			return l
	return []

func _lift_spots(i: int, gr, far: Vector2i, tight: bool) -> Array:
	var dk: Array = plan.docks[i]
	var out := Vector2.from_angle(deg_to_rad(float(dk[2])))
	var side := out.orthogonal()
	var across := absf(out.x) > 0.8
	if across and side.y > 0.0:
		side = -side                   # up the screen
	var found := [[], []]
	for b in range(12, far.x):
		for o in range(-far.y, far.y + 1):
			var off := o * 0.5
			var q := dock_point(i, b * 0.5) + side * off
			q = q.snapped(Vector2(0.5, 0.5))
			if absf(off) < 2.0 or across and off < 0.0 or not _lift_fits(q, gr, tight):
				continue
			found[0 if off > 0.0 else 1].append([b * 0.5 + absf(off) * 0.6, q])
	for l in found:
		l.sort_custom(func(m, n): return m[0] < n[0])
	var spots: Array = []
	if across:                         # a pair in line, if there is room for one
		for c in found[0]:
			for e in found[0]:
				if e[1].y == c[1].y and absf(e[1].x - c[1].x) in [3.5, 4.0]:
					return [c[1], e[1]]
		return [found[0][0][1]] if not found[0].is_empty() else []
	for l in found:
		if not l.is_empty():
			spots.append(l[0][1])
	return spots

func _lift_fits(q: Vector2, gr, tight := false) -> bool:
	var z := INF
	for y in range(floori(q.y - 1.7), floori(q.y + (1.7 if tight else 2.4)) + 1):
		for x in range(floori(q.x - 1.6), floori(q.x + 1.6) + 1):
			var c := ch(x, y)
			if gr.at(x, y) != Grid.FLOOR or not (c in ["=", "-", "O", "+"] or DISTRICTS.has(c)):
				return false
			var h: float = gr.height(Vector2(x + 0.5, y + 0.5))
			if z != INF and absf(h - z) > 0.5:
				return false
			z = h
	for id in plan.shops:
		var sh: Array = plan.shops[id]
		var sz := Vector2(sh[3], sh[4]) if sh.size() > 4 else Vector2(SHOP_W, SHOP_D)      # before there is a deck to ask
		if Rect2(float(sh[0]) - 1.0, float(sh[1]) - 1.0, sz.x + 2.0, sz.y + 3.0).intersects(Rect2(q - Vector2(1.6, 1.7), Vector2(3.2, 4.0))):
			return false
	var need := Rect2(q - Vector2(2.0, 1.8 if tight else 2.0), Vector2(4.0, 4.6 if tight else 5.4))      # and room to walk up to it
	for r in plan.marks:
		if Rect2(r[1], r[2], r[3], r[4]).intersects(need):
			return false
	for r in plan.blocks + plan.squares:
		if Rect2(r[0], r[1], r[2], r[3]).intersects(need):
			return false
	if absf(q.distance_to(tower) - 15.0) < 4.0:
		return false
	for pts0 in plan.trams:
		var pts: Array = pts0.map(func(c): return Vector2(c[0], c[1]))
		for k in range(pts.size() - 1):
			if Geometry2D.get_closest_point_to_segment(q + Vector2(0, 0.5), pts[k], pts[k + 1]).distance_to(q + Vector2(0, 0.5)) < 3.4:
				return false
	return true

func _add_lift(l: Dictionary):
	bf = 0
	var p := at(0, float(l.x), float(l.y))
	if l.get("car", false):
		add_lift_car(p)
		doorways.append(Rect2(p + Vector2(-44, -8), Vector2(88, 88)))
		lamp(p + Vector2(0, 1.5 * T))
	lifts.append({"p": p, "fl": 0, "to": -1, "dests": [-1], "label": str(l.label), "sign": str(l.sign), "id": str(l.id)})

func lift_front(l: Dictionary) -> Vector2:
	if car_of(l) != null:
		return super(l)
	var d: Array = plan.docks[my_dock()]
	return (l.p as Vector2) + Vector2(0, 1.2 * T) - Vector2.from_angle(deg_to_rad(float(d[2]))) * 1.6 * T

func floor_name(_f: int) -> String:
	return str(rs.get("hall_name", "MAIN DECK"))

## A district's name here.
func place_name(k: String) -> String:
	return NAMES.get(kit, {}).get(k, DISTRICTS[k].name) if DISTRICTS.has(k) else k

# ----------------------------------------------------------------- building

func _lay_floor(f: int):
	super(f)
	bf = f
	var gr = FLOORS[f].grid
	for y in range(gr.h):
		for x in range(gr.w):
			if gr.at(x, y) == Grid.VOID:
				if ch(x, y) == "#" and not DeckSlants.beside(gr, x, y):       # the hull's own rim, outside the walls
					add_static("vx_sm_roof" + ("_v2" if Vary.cell_hash(x, y, 8) % 9 == 0 else ""), at(f, x + 0.5, y + 0.5), HALL_SLOT, 0.0, 0.0, -9900.0 + y * T)
				continue
			if gr.model(x, y).begins_with("channel"):
				add_static("vx_int_dp_channel" + ("_v2" if (x + y) % 2 == 1 else ""), at(f, x + 0.5, y + 0.5), HALL_SLOT, PI * 0.5 if gr.model(x, y) == "channel_y" else 0.0, HallDepth.CHANNEL_LIFT, -9500.0 + y * T)
			var z: float = gr.za[y * gr.w + x]
			for d in range(4):                 # a lit kerb wherever the floor steps down
				var q: Vector2i = Vector2i(x, y) + Grid.DIRS[d]
				if gr.at(q.x, q.y) == Grid.VOID or z - gr.za[q.y * gr.w + q.x] < 3.0:
					continue
				var p := at(f, x + 0.5, y + 0.5) + Vector2(Grid.DIRS[d]) * T * 0.5
				add_static("vx_int_dp_kerb", p, HALL_SLOT, [PI, -PI * 0.5, 0.0, PI * 0.5][d], z - WALK_Z, [-8450.0, -8400.0, -8300.0, -8400.0][d] + y * T)

func pick_region(o: Dictionary, args: Array):
	super(o, args)
	if str(o.get("festival", "")) != "":
		rs = Festival.light(rs, str(o.festival), float(o.get("festival_dim", 1.0)))
	elif bool(o.get("cup", false)):
		rs = CupDeck.light(rs)
	if str(o.get("festival", "")) != "" or bool(o.get("cup", false)):
		lamp_col = Color(str(rs.lamp))
		lamp_k = float(rs.lamp_k)
		pool_col = Color(str(rs.pool))

func furnish(f: int):
	marks = Marks.new(self)
	_tower_hall()
	if str(opts.get("festival", "")) != "":
		fest = Festival.new(self, str(opts.festival))
		fest.claim(Festival.pick(plan))
	elif bool(opts.get("cup", false)):
		cup = CupDeck.new(self)
		cup.claim(Festival.pick(plan))
	var n := 0
	for m in plan.marks:
		n += 1
		marks.build(str(m[0]), Rect2(at(f, m[1], m[2]), Vector2(m[3], m[4]) * T), n + int(opts.get("wi", 0)), WALK_Z)
	for b in plan.blocks:
		_housing(Rect2i(b[0], b[1], b[2], b[3]), int(b[4]))
	n = 0
	for s in plan.squares:
		n += 1
		if (fest != null and n - 1 == fest.square) or (cup != null and n - 1 == cup.square):
			continue
		var k: String = Plans.DISTRICTS_KEYS[int(s[4])] if int(s[4]) < 5 else "q"
		var set_: Array = DISTRICTS[k].dress[n % 2]
		var cx: float = s[0] + s[2] * 0.5
		var half := (float(s[3]) - 1.0) * 0.5
		dress(f, set_[0], cx, s[2] * 0.5 - 0.4, [float(s[1]) + 0.4, s[1] + half])
		dress(f, set_[1], cx, s[2] * 0.5 - 0.4, [s[1] + half + 1.2, float(s[1] + s[3]) - 0.4])
		lamp(at(f, cx, s[1] + half + 0.6))
	for z in range(Items.ZONES.size()):
		if zone_open(z):
			_shell(z)
	_streets()
	_house_place()
	_desk_place()
	wonders = Wonders.new(self)
	wonders.build()
	court.furnish()
	corners = Corners.new(self, court)
	_fill()
	if fest != null:
		fest.build()
	if cup != null:
		cup.build()
	start_day()
	doorways.clear()

## The station's hours (day_shift.gd). The Swarm keeps none.
func start_day():
	if str(rs.get("crowd", {}).get("plate", "")) == "vharr" or g.get("routines") == null:
		return
	day = DayShift.new(self)
	day.build()

func make_crowd(seed_: int):
	return with_day(super(seed_))

func with_day(c):
	if fest != null:
		fest.gather(c)
	if cup != null:
		cup.gather(c)
	if day != null:
		day.people(c)
	return c

## Where ships are loaded: your own dock, then the others.
func dock_sites() -> Array:
	var out: Array = []
	for i in range(plan.docks.size()):
		var q := dock_point((my_dock() + i) % plan.docks.size(), 9.0)
		out.append(at(0, q.x, q.y))
	return out

## Does a tram run here?
func on_track(p: Vector2) -> bool:
	for tr in trams:
		var l: Array = tr.pts
		for k in range(l.size() - 1):
			if Geometry2D.get_closest_point_to_segment(p, l[k], l[k + 1]).distance_to(p) < 62.0:
				return true
	return _on_platform(p)

func wall_bays() -> bool:
	return true

func outline() -> Array:
	return Outline.CORNERS.get(str(plan.get("shape", shape)), [])

## The wall a shop that opens south backs onto; the others have a ledge.
func _shell(z: int):
	if Items.ZONES[z].row != "n":
		return
	var r := shop_rect(z)
	for x in range(shop_size(z).x):
		add_prop(Vary.tile("vx_int_wall_back", int(r.position.x / T) + x, 3, 21), Vector2(r.position.x + (x + 0.5) * T, r.position.y - 4.5), HALL_SLOT, 0.0, Vector2.ZERO, WALK_Z)
	solids.append(Rect2(r.position + Vector2(0, -BEHIND), Vector2(r.size.x, BEHIND)))

## The station's own tower, in three pieces.
func tower_models() -> Array:
	var own := "_" + str(g.db.systems[g.db.system_of(int(opts.get("wi", g.S.current)))].key).replace("_", "")
	if not vox.has_sprite("vx_sm_core_m" + own):                  # its faction's tower
		own = ""
	return ["vx_sm_core_l" + own, "vx_sm_core_m" + own, "vx_sm_core_r" + own]

## The tower's foot, and round it the board, the globe and somewhere to sit.
func _tower_hall():
	var c := at(0, tower.x, tower.y)
	add_big(tower_models(), c, 0.0, 0.0, 176.0, 176.0, c.y + 150.0)
	for q in [[1.0, 0.42], [0.86, 0.74], [0.6, 0.94]]:             # round enough to walk round
		var half := Vector2(q[0], q[1]) * 158.0
		solids.append(Rect2(c - half, half * 2.0))
	solids.append(Rect2(c + Vector2(-72, 0), Vector2(144, FOOT * T - 8.0)))
	depth.shades[0].append([c, Vector2(260, 260), 100.0, 0.0])
	depth.shades[0].append([c, Vector2(170, 170), 180.0, 0.0])
	for x in [-1.0, 1.0]:
		lamp(c + Vector2(x * 1.6 * T, (FOOT + 0.7) * T))
		lamp(c + Vector2(x * 5.0 * T, (FOOT - 0.6) * T))
		add_spot("lift", c + Vector2(x * 0.7 * T, (FOOT + 0.4) * T), -PI * 0.5, 0)
		add_spot("lift", c + Vector2(x * 2.0 * T, (FOOT + 0.4) * T), -PI * 0.5, 0)
	glow(c + Vector2(0, FOOT * T), 130.0, Color(lamp_col.r, lamp_col.g, lamp_col.b, 0.3))
	var ring: Array = []
	for k in range(40):
		var a := k * TAU / 40.0
		var way := Vector2(cos(a), sin(a))
		var q := tower + way * 0.737 / hall_ring(way)
		if FLOORS[0].grid.at(int(q.x), int(q.y)) == Grid.FLOOR and FLOORS[0].grid.height(q) > 1.0:
			ring.append(at(0, q.x, q.y))
	var i := 0
	for p: Vector2 in ring:
		i += 1
		match i % 4:
			0:
				_tree(p)
			1:
				decor("bench", p, 0.0, Vector2(20, 10))
				for s in [-4.5, 4.5]:
					add_spot("sit", p + Vector2(s, 3.0), PI * 0.5, 0)
			2:
				decor("planter", p, 0.0, Vector2(26, 18))
				lamp(p + Vector2(0, 14))
			_:
				add_prop("vx_int_dp_column", p, HALL_SLOT, 0.0, Vector2(20, 14))
				lamp(p + Vector2(0, 12))
	# the big board stands where everyone passes: south of the lift doors
	var bp := c + Vector2(0, (FOOT + 3.2) * T)
	add_prop("vx_int_mission_board", bp, ZONE_SLOT + 5, 0.0, Vector2(64, 10))
	add_display(bp + Vector2(0, T), {"kind": "missions", "key": "legal"}, Items.zone_index("contracts"), "none", 0.0, 0.0, false, Vector2.ZERO)
	lamp(bp + Vector2(0, T))
	for s in [-1.6, 1.6]:
		add_spot("watch", bp + Vector2(s * T, 1.4 * T), -PI * 0.5, 0)
	for s in [-1.0, 1.0]:
		var gp := c + Vector2(s * 9.4 * T, 4.6 * T)
		add_prop("vx_int_holo_globe" if s < 0.0 else "vx_int_platform", gp, HALL_SLOT, 0.0, Vector2(30, 22) if s < 0.0 else Vector2(80, 44))
		if s > 0.0:
			holos.append({"p": gp, "fl": 0, "key": 0})
		glow(gp, 74.0, Color(0.3, 0.9, 1.0, 0.2))
		lamp(gp)
		add_spot("watch", gp + Vector2(-20, 34), -PI * 0.5, 0)
		add_spot("watch", gp + Vector2(20, 34), -PI * 0.5, 0)
	for a in [0.75, 2.4, 3.9, 5.5]:
		_way_sign(c + Vector2(cos(a), sin(a)) * 10.6 * T)

## Something taller than a house: it is seen from far below it, and what of it
## stands between you and the camera thins out. More than one model: strips of
## one, side by side. half, high: its reach east and west and up, world units.
func add_big(nms: Array, p: Vector2, ang: float, z: float, half: float, high: float, order: float):
	var s = vox.sprite(sk(nms[0]))
	if s == null:
		return
	var w: float = (float(s.w) - 2.0 * float(s.pad)) * Voxel.VOXEL
	for i in range(nms.size()):
		var q := p + Vector2((i - (nms.size() - 1) * 0.5) * w, 0)
		bigs.append([sk(nms[i]), q, ang, z, order, p.x - half, p.x + half, high * 1.5 * vox.view_tan])

func _way_sign(p: Vector2):
	add_prop("vx_int_wayfinder", p, HALL_SLOT, 0.0, Vector2(20, 8))
	signs.append({"p": p, "fl": 0})

## Homes, up to `n` storeys of them: a front to the south, a roof you look down
## on and, behind it, the ground its height hides (part of b). A long one is
## several houses, no two next to each other the same height or make.
func _housing(b: Rect2i, n: int):
	var o := at(0, b.position.x, b.position.y)
	var deep := b.size.y - int(ceil(n * BEHIND / T))
	var x := 0
	var last := 0
	while x < b.size.x:
		var h := Vary.cell_hash(b.position.x + x, b.position.y, 41)
		var w := 3 + h % 5
		if b.size.x - x - w < 3:
			w = b.size.x - x
		var up := maxi(1, n - (h / 7) % 3)
		if up == last:
			up = up - 1 if up > 1 else mini(n, 2)
		_house(Vector2(o.x + x * T, o.y + b.size.y * T), w, deep, up, h)
		last = up
		x += w
	solids.append(Rect2(o, Vector2(b.size) * T))
	for i in range(1, b.size.x, 3):
		if ch(b.position.x + i, b.end.y) in ["a", "b", "c", "d", "e", "q", "=", "O"]:
			lamp(o + Vector2((i + 0.5) * T, (b.size.y + 0.8) * T))
			add_spot("watch", o + Vector2((i + 0.5) * T, (b.size.y + 0.5) * T), PI * 0.5, 0)

## One house: foot is its south-west corner; w, deep in tiles.
func _house(foot: Vector2, w: int, deep: int, n: int, salt: int):
	house_fronts.append({"p": foot + Vector2(w * T * 0.5, 0), "up": n, "wide": w * T, "deep": deep * T})
	var arcade := salt % 3 == 0
	var pipe := (salt / 3) % w                                 # one run of pipes from roof to street
	var sign_at := (salt / 11) % maxi(1, w - 1) if n > 2 and salt % 4 == 1 else -9
	for x in range(w):
		for k in range(n):
			var h := Vary.cell_hash(int(foot.x / T) + x, int(foot.y / T) + k * 7, 17)
			var v := 1 + h % 2 if (salt / 5) % 3 else 1 + (x + salt) % 2
			if k == 0:
				v = 4 if arcade else (0 if x % 3 == 1 else v)
			if x == pipe and not (k == 0 and arcade):
				v = 3
			if (x == sign_at or x == sign_at + 1) and (k == n - 1 or k == n - 2):
				v = 5
			add_static("vx_sm_house" + ["", "_v2", "_v3", "_v4", "_v5", "_v6"][v], foot + Vector2((x + 0.5) * T, -3.0), HALL_SLOT, 0.0, WALK_Z + k * ROOF, -5000.0 + foot.y + k * 0.1)
	_roof(foot, w, deep, WALK_Z + ROOF * n)
	depth.shades[0].append([foot + Vector2(w, -deep) * T * 0.5, Vector2(w, deep) * T, ROOF * n, WALK_Z])

func _roof(foot: Vector2, w: int, deep: int, top: float):
	for y in range(deep):
		for x in range(w):
			var p := foot + Vector2(x + 0.5, y + 0.5 - deep) * T
			var k := Vary.cell_hash(int(p.x / T), int(p.y / T), 23) % 13
			if x == 0 or y == 0 or x == w - 1 or y == deep - 1:
				k += 4                    # nothing big at the edge
			add_static("vx_sm_roof" + str({0: "_v2", 1: "_v3", 2: "_v3", 3: "_v4", 4: "_v5"}.get(k, "")), p, HALL_SLOT, 0.0, top, -4999.0 + foot.y + y * 0.1)
		for e in [0, 1]:
			add_static("vx_sm_parapet", foot + Vector2(2.0 if e == 0 else w * T - 2.0, (y + 0.5 - deep) * T), HALL_SLOT, PI * 0.5 if e == 0 else -PI * 0.5, top + 3.0, -4993.0 + foot.y)
	for x in range(w):
		add_static("vx_sm_parapet", foot + Vector2((x + 0.5) * T, -1.0), HALL_SLOT, 0.0, top + 3.0, -4990.0 + foot.y)
		add_static("vx_sm_parapet", foot + Vector2((x + 0.5) * T, 2.0 - deep * T), HALL_SLOT, 0.0, top + 3.0, -4999.0 + foot.y + 0.05)

## Posts and strings of light along the streets, a gate at the end of each. Three
## of them have a tram (tram_lines.gd); trees and benches stand down the middle
## of the rest.
func _streets():
	var runs: Array = TramLines.kept(shape, tower, plan.docks)
	for pts0 in plan.trams:
		var pts := PackedVector2Array()
		for q in pts0:
			pts.append(Vector2(q[0], q[1]))
		if pts.size() < 2:
			continue
		if pts[0].distance_to(tower) > pts[pts.size() - 1].distance_to(tower):
			pts.reverse()
		var i := _dock_of(pts[pts.size() - 1])
		var knee := pts[1]                  # where the street turns to face the gate
		pts[0] = tower + (knee - tower).normalized() * 25.6
		pts[pts.size() - 1] = dock_point(i, 8.6)
		if (pts[0] - tower).dot(knee - pts[0]) <= 0.0:
			continue
		var tram: bool = runs.has(i) and _add_tram(i, knee)
		for k in range(pts.size() - 1):
			var a := at(0, pts[k].x, pts[k].y)
			var b := at(0, pts[k + 1].x, pts[k + 1].y)
			var L := a.distance_to(b)
			var side := (b - a).normalized().orthogonal()
			for u in range(1, int(L / (7.0 * T)) + 1):
				var p := a.lerp(b, minf(0.96, (u - 0.5) * 7.0 * T / L))
				if court.has(p, 1.5):
					continue
				for s in [-1.0, 1.0]:
					var q: Vector2 = p + side * s * 3.45 * T
					if not blocked(q, 14.0) and place_at(q) == "street" and not _on_platform(q):
						add_prop("vx_int_dp_column", q, HALL_SLOT, 0.0, Vector2(20, 14))
						lamp(q + Vector2(0, 14))
						if str(rs.get("dress", "")) == "banners" and u % 2 == 0:
							add_prop("vx_int_banner", q + Vector2(0, 9), ZONE_SLOT + 6)
				if absf(side.x) > 0.8:
					add_prop("vx_int_dp_festoon", p, HALL_SLOT, 0.0, Vector2.ZERO, 36.0, p.y + 0.5)
				if not tram and k == 0:
					var q: Vector2 = p + (b - a).normalized() * 3.5 * T
					if not blocked(q, 40.0) and place_at(q) == "street" and not court.has(q, 1.5):
						_thing("tree" if u % 2 else "planter", q)
					if not blocked(p, 24.0) and place_at(p) == "street":
						_thing("bench", p)
	for i in range(plan.docks.size()):
		_bay(i)

const BUFFER := 33.0            # from a buffer's middle to where the plain track begins
const HALT := 135.0             # and to the middle of a tram that stands at it
const PLAT_L := 96.0            # half a platform's length
const PLAT_AT := 51.0           # its middle, from the middle of the track

## A line from the tower hall to where the street of dock i turns: one straight
## track with a buffer at each end, and a platform beside each stop. False if
## there is no deck for it all the way.
func _add_tram(i: int, knee: Vector2) -> bool:
	var gr = FLOORS[0].grid
	var dir := (knee - tower).normalized()
	var a0 := tower + dir * 21.6
	var b0 := knee + dir * 0.5
	if a0.distance_to(b0) * T < HALT * 2.0 + 240.0:
		return false
	for u in range(0, 41):
		var q := a0.lerp(b0, u / 40.0)
		if gr.at(floori(q.x), floori(q.y)) != Grid.FLOOR:
			return false
	var w := PackedVector2Array([at(0, a0.x, a0.y), at(0, b0.x, b0.y)])
	var L := w[0].distance_to(w[1])
	var n := ceili((L - BUFFER * 2.0) / T)
	for u in range(n):              # laid a touch closer than a tile, so no gap is left over
		var p := w[0] + dir * lerpf(BUFFER + 11.0, L - BUFFER - 11.0, u / float(n - 1))
		add_static(sk("vx_sm_rail"), p, HALL_SLOT, dir.angle(), 0.0, -8600.0 + p.y)
	for e in [0, 1]:
		add_prop(sk("vx_sm_railend"), w[e], HALL_SLOT, dir.angle() + (PI if e == 0 else 0.0), Vector2.ZERO, 0.0, w[e].y - 2.0)
		solids.append(Rect2(w[e] - Vector2(16, 16), Vector2(32, 32)))
	var line := trams.size()
	var car := Carriage.new("tram", sk("vx_sm_tram_l"), sk("vx_sm_tramdoor"), line * 3 + i)
	var ends := [_halt(w[0], dir, 1.0), _halt(w[1], dir, -1.0)]
	trams.append({"pts": w, "len": L, "lo": ends[0].s, "hi": L - float(ends[1].s), "at": 0.0, "dir": 1.0 if line % 2 == 0 else -1.0, "wait": 0.0, "dock": i,
		"car": car, "sides": [ends[0].side, ends[1].side]})
	var tr: Dictionary = trams[line]
	tr.at = lerpf(tr.lo, tr.hi, fposmod(line * 0.37 + 0.2, 1.0))
	for e in [0, 1]:
		_platform(tr, e, line)
	return true

## Where a tram halts at the end of the track at p (into: which way along dir
## the line runs from there), and the side its platform is on: the side toward
## you unless something stands there, further in if both are taken.
func _halt(p: Vector2, dir: Vector2, into: float) -> Dictionary:
	var best := {}
	var least := INF
	for m in range(0, 7):
		var s := HALT + m * T
		for side in [1.0, -1.0]:
			var n := Vector2(-dir.y, dir.x) * float(side)
			var cost := m * 1.5 + (12.0 if n.y < -0.35 else 0.0)
			for u in range(-4, 5):
				for off in [38.0, 52.0, 68.0]:
					var q: Vector2 = p + dir * into * s + dir * u * PLAT_L * 0.25 + n * off
					if blocked(q, 9.0) or not (place_at(q) in ["street", "Tower hall", "dock"]) or base_z(q) > 1.0:
						cost += 1.0
			if cost < least:
				least = cost
				best = {"s": s, "side": side}
	return best

## The platform by a stop: paving, its sign, a lamp at each end.
func _platform(tr: Dictionary, e: int, line: int):
	var pose := tram_at(tr, tr.lo if e == 0 else tr.hi)
	var c: Vector2 = pose[0]
	var f := Vector2.from_angle(float(pose[1]))
	var side: float = tr.sides[e]
	var n := Vector2(-f.y, f.x) * side
	var ang := f.angle() if side > 0.0 else f.angle() + PI
	var g2 := Vector2.from_angle(ang)
	for u in range(8):
		var p := c + n * PLAT_AT + g2 * (u - 3.5) * T
		add_static(sk("vx_sm_stopendw" if u == 0 else ("vx_sm_stopend" if u == 7 else "vx_sm_stop")), p, HALL_SLOT, ang, 0.0, -8580.0 + p.y)
	for s in [-1.0, 1.0]:
		var q: Vector2 = c + n * (PLAT_AT + 13.0) + f * s * (PLAT_L - 14.0)
		lamp(q)
		if s > 0.0:
			add_prop(sk("vx_sm_stoppost"), q, HALL_SLOT, 0.0, Vector2(12, 8))
		elif not blocked(q, 12.0):
			decor("bench", q, ang if absf(sin(ang)) > 0.5 else 0.0, Vector2(20, 10))
	stops.append({"p": c + n * PLAT_AT, "line": line, "end": e, "f": f})

func _on_platform(p: Vector2) -> bool:
	return stops.any(func(s):
		var d: Vector2 = p - s.p
		return absf(d.dot(s.f)) < PLAT_L + 14.0 and absf(d.dot((s.f as Vector2).orthogonal())) < 48.0)

func _dock_of(p: Vector2) -> int:
	var best := 0
	for i in range(plan.docks.size()):
		if Vector2(plan.docks[i][0], plan.docks[i][1]).distance_to(p) < Vector2(plan.docks[best][0], plan.docks[best][1]).distance_to(p):
			best = i
	return best

## Where dock i's cargo lift goes, in tiles: at the end of its street, level
## ground all round it and room to work in front.
func bay_spot(i: int) -> Rect2i:
	var c := dock_point(i, 3.3)
	var best := Rect2i()
	var bd := 7.0
	for y in range(floori(c.y) - 7, floori(c.y) + 6):
		for x in range(floori(c.x) - 8, floori(c.x) + 6):
			var q := Rect2i(Vector2i(x, y), DockLift.SIZE)
			var d := (Vector2(q.position) + Vector2(q.size) * 0.5).distance_to(c)
			if d < bd and _bay_fits(q):
				bd = d
				best = q
	return best

func _bay_fits(q: Rect2i) -> bool:
	for y in range(q.position.y, q.end.y + 2):
		for x in range(q.position.x, q.end.x):
			if not (ch(x, y) in ["+", "=", "-"]):
				return false
	var box := Rect2(Vector2(q.position) * T, Vector2(q.size) * T)
	for l in bank.cars:
		if box.grow(10.0).intersects(l.solid()) or box.grow(4.0).has_point(l.front()):
			return false
	for tr in trams:
		for k in range(tr.pts.size() - 1):
			for e in [box.position, box.end, Vector2(box.position.x, box.end.y), Vector2(box.end.x, box.position.y), box.get_center()]:
				if Geometry2D.get_closest_point_to_segment(e, tr.pts[k], tr.pts[k + 1]).distance_to(e) < 50.0:
					return false
	return true

## A dock's loading bay: its cargo lift, and where people come and go beside it.
func _bay(i: int):
	var a := deg_to_rad(float(plan.docks[i][2]))
	var side := Vector2.from_angle(a).orthogonal()
	var o := dock_point(i, 1.6)
	var spot := bay_spot(i) if i != my_dock() or not bank.cars.is_empty() else Rect2i()
	if spot.size != Vector2i.ZERO:
		var b := DockLift.new(self, i, spot)
		bays.append(b)
		var clear: Rect2 = b.r.grow_individual(8.0, 8.0, 26.0, 40.0)      # the street's columns and benches make way
		props[0] = props[0].filter(func(q): return not clear.has_point(q[1]))
		solids.assign(solids.filter(func(q): return not clear.has_point((q as Rect2).get_center())))
		solids.append(b.r.grow_individual(3.0, 3.0, 3.0, 1.0))
		doorways.append(Rect2(b.r.position.x - 6.0, b.r.end.y, b.r.size.x + 24.0, 44.0))
		depth.shades[0].append([b.r.get_center() - Vector2(0, b.r.size.y * 0.5), Vector2(b.r.size.x, 8.0), 14.0, 0.0])
		lamp(b.r.get_center() + Vector2(0, 20))
		if i == my_dock():
			add_prop("vx_lf_%s_post" % b.kit, b.post(), HALL_SLOT, 0.0, Vector2(14, 10))
		var put := 0                      # freight standing by, at the side where there is room
		for c in [[1.0, "cases", -34.0], [1.0, "cart", 22.0], [-1.0, "cases", -34.0], [-1.0, "cart", 22.0]]:
			var q: Vector2 = b.r.get_center() + Vector2(float(c[0]) * (b.r.size.x * 0.5 + 34.0), float(c[2]))
			var tl := _tiles(q)
			if put < 2 and ch(floori(tl.x), floori(tl.y)) in ["+", "=", "-"] and not blocked(q, 22.0) and not on_track(q):
				_thing(str(c[1]), q)
				put += 1
	else:
		lamp(at(0, o.x, o.y))
	for s in [-3.6, -2.4, -0.8, 0.8, 2.4, 3.6]:
		var q: Vector2 = o + side * s
		if bays.all(func(b): return not b.r.grow(12.0).has_point(at(0, q.x, q.y))):
			add_spot("lift", at(0, q.x, q.y), a, 0)

## The bay of the dock at p (day_shift.gd), or null.
func bay_near(p: Vector2):
	for b in bays:
		if b.r.get_center().distance_to(p) < 15.0 * T:
			return b
	return null

func my_bay():
	for b in bays:
		if b.dock == my_dock():
			return b
	return null

## The rescue desk's place: in line with your lifts and as near them as there
## is room for a stand of its own, chosen before the deck is dressed.
## The auction house (exchange.gd house()) is behind the widest front that faces
## an open street near the tower.
func _house_place():
	house_at = Vector2.INF
	if house() == "":
		return
	var tower := Vector2(plan.tower[0], plan.tower[1])
	var best := INF
	for b in plan.blocks:
		if int(b[2]) < 6:
			continue
		for x in range(2, int(b[2]) - 1):
			var q := Vector2(float(b[0]) + x + 0.5, float(b[1] + b[3]) + 0.4)
			var cost := q.distance_to(tower)
			if cost >= best:
				continue
			var clear := true
			for y in range(0, 4):
				for dx in range(-2, 3):
					clear = clear and DISTRICTS.has(ch(floori(q.x) + dx, floori(q.y) + y)) and not blocked(at(0, q.x + dx, q.y + y + 0.4), 8.0)
			if clear:
				best = cost
				house_at = at(0, q.x, q.y)
	if house_at == Vector2.INF:
		return
	bf = 0
	add_house_door(0, house_at, WALK_Z)
	doorways.append(Rect2(house_at - Vector2(48, 8), Vector2(96, 96)))

func has_hall() -> bool:
	return house_at != Vector2.INF

func gate_point() -> Vector2:
	return house_at + Vector2(0, 1.5 * T) if has_hall() else Vector2(-1e6, 0)

func _desk_place():
	if bank.cars.is_empty() or str(rs.get("crowd", {}).get("plate", "")) == "vharr":
		return
	var gr = FLOORS[0].grid
	var best := INF
	for l in bank.cars:
		var c: Vector2 = _tiles(l.p)
		for dx in range(-26, 27):
			for dy in range(-18, 19):
				var q := c + Vector2(dx, dy) * 0.5
				var cost := absf(dx) * 0.5 + absf(dy) * 1.5 + (0.0 if DISTRICTS.has(ch(floori(q.x), floori(q.y))) else 8.0)      # not out in the street
				if absf(dx) < 6 or cost >= best or not _desk_fits(q, gr):
					continue
				var p := at(0, q.x, q.y)
				var box := Rect2(p - Vector2(40, 34), Vector2(80, 82))
				if bank.cars.any(func(o): return box.intersects(o.solid()) or box.has_point(o.front())) or bays.any(func(b): return box.intersects(b.r.grow_individual(24.0, 8.0, 24.0, 100.0))):
					continue
				if blocked(p, 34.0) or blocked(p + Vector2(0, 26), 24.0):
					continue
				best = cost
				desk_at = p
	if desk_at != Vector2.INF:
		solids.append(Rect2(desk_at - Vector2(36, 30), Vector2(72, 12)))
		doorways.append(Rect2(desk_at - Vector2(38, 30), Vector2(76, 78)))

func _desk_fits(q: Vector2, gr) -> bool:
	var z := INF
	for y in range(floori(q.y - 1.4), floori(q.y + 2.0) + 1):
		for x in range(floori(q.x - 1.6), floori(q.x + 1.6) + 1):
			var c := ch(x, y)
			var h: float = gr.height(Vector2(x + 0.5, y + 0.5))
			if gr.at(x, y) != Grid.FLOOR or not (c in ["=", "-", "+"] or DISTRICTS.has(c)) or z != INF and absf(h - z) > 0.5:
				return false
			z = h
	var p := at(0, q.x, q.y)
	if bigs.any(func(b): return p.x > b[5] - 36.0 and p.x < b[6] + 36.0 and p.y < b[4] and p.y > b[4] - 330.0 - float(b[7])):
		return false                  # behind a crane or the tower
	for n in range(Items.ZONES.size()):
		if zone_open(n) and shop_rect(n).grow(40.0).intersects(Rect2(p - Vector2(38, 32), Vector2(76, 74))):
			return false
	return not on_track(p) and not on_track(p + Vector2(0, 30))

func desk_place() -> Vector2:
	return desk_at

## Nobody is sent to stand where the deck has ended.
func add_spot(kind: String, p: Vector2, face: float, lane: int, dx := INF, via: Array = []) -> Dictionary:
	var q := _tiles(p)
	if FLOORS[0].grid.at(floori(q.x), floori(q.y)) == Grid.VOID:
		return {"kind": kind, "p": p, "face": face, "lane": lane, "dx": p.x, "via": via, "taken": null}
	return super(kind, p, face, lane, dx, via)

func place_at(p: Vector2) -> String:
	var q := _tiles(p)
	return FLOORS[0].grid.place(floori(q.x), floori(q.y))

## What stands along the walls of each district, and light everywhere.
func _fill():
	var gr = FLOORS[0].grid
	var doors: Array = []           # shop fronts stay clear
	var floors_: Array = []         # and their floors
	for z in range(Items.ZONES.size()):
		if zone_open(z):
			doors.append(shop_front(z))
			floors_.append(shop_rect(z).grow(8.0))
	for y in range(1, gr.h - 1):
		for x in range(1, gr.w - 1):
			var k: String = gr.place(x, y)
			if ch(x, y) == "x":           # a yard behind the houses: seen, not walked
				solids.append(Rect2(at(0, x, y), Vector2(T, T)))
				if Vary.cell_hash(x, y, 95) % 3 == 0:
					add_prop(["vx_int_clut_barrels", "vx_int_crate_2x2"][Vary.cell_hash(x, y, 96) % 2], at(0, x + 0.5, y + 0.5), HALL_SLOT)
				if Vary.cell_hash(x, y, 97) % 5 == 0:
					lamp(at(0, x + 0.5, y + 0.5))
				continue
			if k == "" or gr.at(x, y) == Grid.VOID:
				continue
			var p := at(0, x + 0.5, y + 0.5)
			if x % 6 == (3 if (y / 5) % 2 else 0) and y % 5 == 2 and not blocked(p, 4.0):
				lamp(p)
			if not SCATTER.has(k) or Vary.cell_hash(x, y, 91) % 100 > 34:
				continue
			var wall := false
			for d in Grid.DIRS:
				if ch(x + d.x, y + d.y) in ["#", " "]:
					wall = true
			if not wall and Vary.cell_hash(x, y, 92) % 100 > 42:
				continue
			if blocked(p, 40.0) or floors_.any(func(q): return q.has_point(p)) or doors.any(func(q): return p.distance_to(q) < 84.0):
				continue
			if doors.any(func(q): return absf(p.x - q.x) < 112.0 and p.y > q.y and p.y < q.y + 62.0):
				continue              # nor on or before the shop's name in the floor
			var kind := str(SCATTER[k][Vary.cell_hash(x, y, 93) % (SCATTER[k] as Array).size()])
			if kind == "tree" and doors.any(func(q): return absf(p.x - q.x) < 120.0 and p.y > q.y and p.y < q.y + 170.0):
				continue              # a crown there would hide the shop
			_thing(kind, p)
	_beside_shops(gr, doors, floors_)

## A shop with more floor took the place of what stood before it: one thing
## goes back beside each, where there is room.
const BESIDE := {"town": ["stall", "bench", "tree", "bench", "cart_food", "planter"], "dock": ["barrels", "cart", "rack", "cargo", "cases", "loader"]}

func _beside_shops(gr, doors: Array, floors_: Array):
	for z in range(Items.ZONES.size()):
		if not zone_open(z) or big_store(z) or shop_size(z).x * shop_size(z).y <= SHOP_W * SHOP_D:
			continue
		var q := shop_front(z)
		var out := 1.0 if str(Items.ZONES[z].row) == "n" else -1.0
		var side := 1.0 if Vary.cell_hash(int(q.x), int(q.y), 94) % 2 else -1.0
		var put := false
		for dy in [40.0, 64.0, 88.0, 112.0]:
			for dx in [124.0, 148.0, 172.0, 100.0]:
				for s in [side, -side]:
					var p := q + Vector2(dx * s, dy * out)
					var c := _tiles(p).floor()
					var k: String = gr.place(int(c.x), int(c.y))
					if put or not SCATTER.has(k) or blocked(p, 30.0) or floors_.any(func(r): return r.has_point(p)) or doors.any(func(d): return p.distance_to(d) < 84.0 or absf(p.x - d.x) < 112.0 and p.y > d.y and p.y < d.y + 62.0):
						continue
					var set_: Array = BESIDE["dock" if k in ["d", "e"] else "town"]
					var kind: String = set_[(z + int(opts.get("wi", 0))) % set_.size()]
					if kind == "tree" and doors.any(func(d): return absf(p.x - d.x) < 120.0 and p.y > d.y and p.y < d.y + 170.0):
						kind = "bench"
					_thing(kind, p)
					put = true

## Its own shops (local_shops.gd); the Swarm's have names of their own.
func local_key() -> String:
	return great_key()

## Something grown: a tree, or what the station grows instead.
func _tree(p: Vector2):
	match kit:
		"hive":
			add_prop("vx_sm_eggs" + ("_v2" if int(p.x) % 2 else ""), p, HALL_SLOT, 0.0, Vector2(60, 46))
		"clan":
			add_prop("vx_sm_scrap" + ("_v2" if int(p.x) % 2 else ""), p, HALL_SLOT, 0.0, Vector2(74, 50))
		_:
			add_prop("vx_decor_tree_big", p, HALL_SLOT, 0.0, Vector2(26, 20))

func _thing(kind: String, p: Vector2):
	match kind:
		"planter":
			decor("planter", p, 0.0, Vector2(26, 18))
		"plant":
			decor("plant", p, 0.0, Vector2(12, 10))
		"bench":
			decor("bench", p, 0.0, Vector2(20, 10))
			for s in [-4.5, 4.5]:
				add_spot("sit", p + Vector2(s, 3.0), PI * 0.5, 0)
		"vend":
			add_prop("vx_int_vending", p, ZONE_SLOT + 2, 0.0, Vector2(18, 10))
			add_spot("watch", p + Vector2(0, 14), -PI * 0.5, 0)
		"tree":
			_tree(p)
		"stall", "cart_food":
			add_prop(LocalShops.stall(local_key()) if kind == "stall" else "vx_city_foodcart", p, ZONE_SLOT + int(p.x) % 6, 0.0, Vector2(44, 24))
			lamp(p + Vector2(0, 16))
			for s in [-10.0, 12.0]:
				add_spot("watch", p + Vector2(s, 24), -PI * 0.5, 0)
		"table":
			decor("table", p, 0.0, Vector2(30, 12))
			for s in [-8.25, 8.25]:
				add_spot("sit", p + Vector2(s, 0), 0.0 if s < 0.0 else PI, 0)
		"rack":
			add_prop("vx_int_rack", p, HALL_SLOT, 0.0, Vector2(26, 12))
		"cases":
			add_prop("vx_int_cover_cases", p, HALL_SLOT, 0.0, Vector2(32, 22))
		"cart":
			add_prop("vx_int_fuel_cart", p, HALL_SLOT, 0.0, Vector2(26, 16))
		"loader":
			add_prop("vx_int_loader_bot", p, HALL_SLOT, 0.0, Vector2(20, 16))
		"barrels":
			add_prop("vx_int_clut_barrels", p, HALL_SLOT, 0.0, Vector2(20, 14))
		"green":
			Clutter.pile(_clut_add, "green", p, 1)
		_:
			Clutter.pile(_clut_add, "cargo", p, 2, Vector2.RIGHT, 22.0)

## What a street sign says: the ways it points, and what lies there.
func way_lines(p: Vector2) -> Array:
	var out: Array = []
	var seen := {}
	if homes:
		out.append(["↑  Oruun Quarter · tower lift", false])
	for i in range(plan.docks.size()):
		var d := Vector2(plan.docks[i][0], plan.docks[i][1]) - tower
		out.append([_arrow(d) + "  " + DOCK_NAMES[i].capitalize() + ("  · YOUR SHIP" if i == my_dock() else ""), i == my_dock()])
	for z in range(Items.ZONES.size()):
		if zone_open(z):
			var s: Array = plan.shops[str(Items.ZONES[z].id)]
			var q := Vector2(s[0], s[1]) + Vector2(shop_size(z)) * 0.5
			var k: String = FLOORS[0].grid.place(int(s[0]), int(s[1]))
			if not seen.has(k):
				seen[k] = true
				out.append([_arrow(q - tower) + "  " + place_name(k), false])
	return out

func _arrow(d: Vector2) -> String:
	return ["→", "↘", "↓", "↙", "←", "↖", "↑", "↗"][posmod(roundi(d.angle() / (PI * 0.25)), 8)]

# ------------------------------------------------------------------- height

## Kerbs are walked up, not jumped: the height eases over the last bit of a step.
func base_z(p: Vector2) -> float:
	var q := _tiles(p)
	var gr = FLOORS[0].grid
	var z: float = gr.height(q)
	if z < 1.0:
		return z
	var fx := q.x - floorf(q.x)
	var fy := q.y - floorf(q.y)
	var out := 1.0
	if fx < 0.2:
		out = _kerb(gr, q, -1, 0, z, fx, out)
	elif 1.0 - fx < 0.2:
		out = _kerb(gr, q, 1, 0, z, 1.0 - fx, out)
	if fy < 0.2:
		out = _kerb(gr, q, 0, -1, z, fy, out)
	elif 1.0 - fy < 0.2:
		out = _kerb(gr, q, 0, 1, z, 1.0 - fy, out)
	return z * out

func _kerb(gr, q: Vector2, dx: int, dy: int, z: float, k: float, out: float) -> float:
	if gr.at(floori(q.x) + dx, floori(q.y) + dy) != Grid.VOID and gr.height(q + Vector2(dx, dy)) < z - 3.0:
		return minf(out, k / 0.2)
	return out

func is_up(_p: Vector2) -> bool:
	return false

# -------------------------------------------------------------------- trams

func tram_at(tr: Dictionary, s: float) -> Array:
	var w: PackedVector2Array = tr.pts
	return [w[0].lerp(w[1], clampf(s / float(tr.len), 0.0, 1.0)), (w[1] - w[0]).angle()]

func _step_trams(dt: float):
	for i in range(trams.size()):
		var tr: Dictionary = trams[i]
		var car: Carriage = tr.car
		if i == riding:
			_step_ride(tr, car, dt)
		else:
			_step_idle(tr, car, dt)
		_place_tram(tr)
		if i == riding and car.riding():
			car.carry(player)
		if car.sound != "" and g.get("audio") != null and car.p.distance_to(player.p) < 260.0:
			g.audio.play(car.sound, Vector2.ZERO, -8.0)

func _place_tram(tr: Dictionary):
	var a := tram_at(tr, float(tr.at))
	tr.car.p = a[0]
	tr.car.a = float(a[1])

## Back and forth by itself: it slows into its stops and stands there with its
## doors open.
func _step_idle(tr: Dictionary, car: Carriage, dt: float):
	if float(tr.wait) > 0.0:
		car.side = float(tr.sides[0 if float(tr.at) < float(tr.len) * 0.5 else 1])
		# it won't leave under your nose
		if float(tr.wait) > 1.0 or not (near is Dictionary and near.get("line", -1) == trams.find(tr)) or not _at_stop(tr, int(near.end)):
			tr.wait = float(tr.wait) - dt
		car.step(dt, player, float(tr.wait) > 0.8)
		return
	car.step(dt, player)
	if car.k > 0.0:
		return
	var fwd := Vector2.from_angle(car.a) * float(tr.dir)
	var d: Vector2 = (player.p as Vector2) - car.p
	if d.dot(fwd) > 0.0 and d.dot(fwd) < TRAM_L + 60.0 and absf(d.dot(fwd.orthogonal())) < TRAM_W + 8.0:
		return                # it waits for you to step off the rails
	var room := minf(float(tr.at) - float(tr.lo), float(tr.hi) - float(tr.at))
	tr.at = float(tr.at) + float(tr.dir) * minf(TRAM_SPEED, 22.0 + maxf(room, 0.0) * 1.4) * dt
	if float(tr.at) <= float(tr.lo) and float(tr.dir) < 0.0 or float(tr.at) >= float(tr.hi) and float(tr.dir) > 0.0:
		tr.at = clampf(float(tr.at), float(tr.lo), float(tr.hi))
		tr.dir = -float(tr.dir)
		tr.wait = TRAM_WAIT
	_make_way(car.p, fwd)

func _at_stop(tr: Dictionary, e: int) -> bool:
	return absf(float(tr.at) - float(tr.lo if e == 0 else tr.hi)) < 2.0

## Your trip: it pulls in while you walk to its door, you get on, it runs to the
## other end, you get off. Hold the use key and the run is quicker.
func _step_ride(tr: Dictionary, car: Carriage, dt: float):
	var from := float(tr.hi if ride_end == 0 else tr.lo)
	var to := float(tr.lo if ride_end == 0 else tr.hi)
	if car.riding():
		ride_t += dt * (2.5 if ride_t > 0.6 and Input.is_action_pressed("interact") else 1.0) / _ride_secs(tr)
		tr.at = lerpf(from, to, smoothstep(0.0, 1.0, ride_t))
		_make_way(car.p, Vector2.from_angle(car.a) * signf(to - from))
		if ride_t >= 1.0:
			car.side = float(tr.sides[ride_end])
			car.arrive()
			if g.get("audio") != null:
				g.audio.play("clamp", Vector2.ZERO, -10.0)
		car.step(dt, player)
		return
	if car.stage == "":
		if coming:
			var left := from - float(tr.at)
			tr.at = move_toward(float(tr.at), from, minf(CALL_SPEED, 40.0 + absf(left) * 2.4) * dt)
			_make_way(car.p, Vector2.from_angle(car.a) * signf(left))
			car.door = car.near_door(player.p + (tram_at(tr, float(tr.at))[0] - tram_at(tr, from)[0]))
			var home: Vector2 = tram_at(tr, from)[0]
			Carriage.walk(player, home + car.front(car.door) - car.p, dt)
			car.step(dt, player)
			if absf(left) < 0.5 and car.k <= 0.0:
				coming = false
				car.side = float(tr.sides[1 - ride_end])
				car.board(player.p)
			return
		_alight(tr)
		return
	car.step(dt, player)
	if car.riding():
		ride_t = 0.0
		if g.get("audio") != null:
			g.audio.play("launch", Vector2.ZERO, -12.0)

## People on the rails step aside.
func _make_way(p: Vector2, fwd: Vector2):
	if not visible_at(p, 150.0):
		return
	for n in crowd.floors[0]:
		var d: Vector2 = (n.p as Vector2) - p
		if absf(d.x) < 150.0 and absf(d.y) < 150.0 and d.dot(fwd) > -TRAM_L and d.dot(fwd) < TRAM_L + 28.0:
			var s := d.dot(fwd.orthogonal())
			if absf(s) < TRAM_W + 6.0:
				crowd._nudge(n, fwd.orthogonal() * (3.0 if s >= 0.0 else -3.0))

## The stop picker (transit_map.gd), as on a tube and a city's mag-train.
func open_transit():
	if riding < 0 and near is Dictionary and near.has("line"):
		stop_at_ = [int(near.line), int(near.get("end", 0))]
		open_modal(TransitMap.new(g, self))

## What it shows: every line of the station, yours lit, and its two stops.
func transit() -> Dictionary:
	var tr: Dictionary = trams[stop_at_[0]]
	var lines: Array = [_track(tr)]
	for o in trams:
		if not is_same(o, tr):
			lines.append(_track(o))
	var mine: bool = int(tr.dock) == my_dock()
	var rows: Array = [{"name": "Tower hall", "sub": "The middle of the station", "col": TransitMap.COL.trade},
		{"name": str(DOCK_NAMES[int(tr.dock)]).capitalize(), "sub": "Your ship" if mine else str(DOCK_SUBS[int(tr.dock)]), "col": TransitMap.COL.ship if mine else TransitMap.COL.plain}]
	for i in range(2):
		rows[i].merge({"to": i, "here": i == int(stop_at_[1]), "shut": "", "time": _ride_secs(tr), "p": lines[0][i]})
	return {"title": "TRAM", "sub": "Runs back and forth. Pick a stop.", "train": tram_train(), "lines": lines, "stops": rows,
		"way": func(to): return PackedVector2Array([lines[0][1 - int(to)], lines[0][int(to)]])}

## A car of the train, for the picker.
func tram_train() -> Array:
	return [[sk("vx_sm_tram_l"), -Carriage.HALF_AT], [sk("vx_sm_tram_r"), Carriage.HALF_AT]]

func _track(tr: Dictionary) -> PackedVector2Array:
	return PackedVector2Array([tram_at(tr, float(tr.lo))[0], tram_at(tr, float(tr.hi))[0]])

func _ride_secs(tr: Dictionary) -> float:
	return clampf((float(tr.hi) - float(tr.lo)) / RIDE_SPEED, 2.4, 10.0)   # a longer line, a longer ride

func ride_stop(to):
	ride_tram(int(stop_at_[0]), 1 - int(to))

## The ride you are on, for the strip at the top (transit_hud.gd).
func transit_ride() -> Dictionary:
	if riding < 0:
		return {}
	var tr: Dictionary = trams[riding]
	stop_at_ = [riding, 1 - ride_end]
	var rows: Array = transit().stops
	var on: bool = tr.car.riding()
	var u := smoothstep(0.0, 1.0, ride_t) if on else (1.0 if ride_stage(tr.car) == "off" else 0.0)
	return {"title": "TRAM", "u": u, "left": _ride_secs(tr) * (1.0 - (ride_t if on else 0.0)), "stage": ride_stage(tr.car),
		"stops": [{"name": rows[1 - ride_end].name, "col": rows[1 - ride_end].col, "u": 0.0}, {"name": rows[ride_end].name, "col": rows[ride_end].col, "u": 1.0}]}

## Is this point of the screen on the tram you stand by?
func on_train(s: Vector2) -> bool:
	return by_train() and trams[int(near.line)].car.struck((s - world.position) / world.scale, vox.view_tan, train_long())

func by_train() -> bool:
	return riding < 0 and modal == null and near is Dictionary and near.has("line") and str(near.get("verb", "")) == "Get on"

func train_long() -> float:
	return TRAM_L

func ride_stage(car: Carriage) -> String:
	return "coming" if coming else {"ride": "ride", "open": "off", "out": "off", "": "off"}.get(car.stage, "aboard")

func ride_tram(line: int, from_end: int):
	var tr: Dictionary = trams[line]
	var car: Carriage = tr.car
	riding = line
	ride_end = 1 - from_end
	tr.wait = 0.0
	near = null
	if _at_stop(tr, from_end):
		tr.at = float(tr.lo if from_end == 0 else tr.hi)
		_place_tram(tr)
		car.side = float(tr.sides[from_end])
		car.board(player.p)
		return
	# it is elsewhere on the line: it comes in from just out of sight
	coming = true
	car.side = float(tr.sides[from_end])
	if from_end == 0:
		tr.at = minf(float(tr.at), minf(float(tr.lo) + CALL_FROM, float(tr.hi)))
	else:
		tr.at = maxf(float(tr.at), maxf(float(tr.hi) - CALL_FROM, float(tr.lo)))
	_place_tram(tr)
	if g.get("audio") != null:
		g.audio.play("tick", Vector2.ZERO)

func _alight(tr: Dictionary):
	riding = -1
	tr.wait = TRAM_WAIT
	tr.dir = 1.0 if ride_end == 0 else -1.0
	if buddy != null and buddy.has_method("place_near"):
		buddy.place_near()

## Aboard, you stand on the tram's floor and are drawn over its cut side.
func floor_z(p: Vector2) -> float:
	return trams[riding].car.lift(p) if riding >= 0 and p == player.p else super(p)

func char_order(p: Vector2) -> float:
	return trams[riding].car.your_order(p) if riding >= 0 and p == player.p else super(p)

func walk(dt: float):
	if riding < 0:
		super(dt)

func _process(dt: float):
	if g != null and not leaving:
		_step_trams(dt)
		for b in bays:
			b.step(dt)
		if fest != null:
			fest.play.step(dt)
	if thud == null and (riding >= 0 or near is Dictionary and near.has("line")) and panel != null:
		thud = TransitHud.new(g, panel.suit, interact, on_train)
		panel.add_child(thud)
	if thud != null:
		thud.show_ride(transit_ride())
	cam_rate = move_toward(cam_rate, 16.0 if riding >= 0 and trams[riding].car.riding() else 5.0, dt * 14.0)
	super(dt)

## The tower, a dish or a tram line hides people behind it too.
func hidden_at(p: Vector2) -> bool:
	return super(p) or bigs.any(func(b): return p.x > b[5] and p.x < b[6] and p.y < b[4] and p.y > b[4] - 330.0 - float(b[7]))

func blocked(p: Vector2, r: float) -> bool:
	for d: Rect2 in doorways:
		if d.grow(r).has_point(p):
			return true
	if super(p, r):
		return true
	if riding >= 0 or r <= 6.5:
		return false
	for tr in trams:
		# no deeper than you are already: if one has you inside it, you can walk out
		if _tram_depth(tr, p) > maxf(0.0, _tram_depth(tr, player.p)) + 0.001:
			return true
	return false

## How far inside a tram a point is, from its nearest side or end; 0 or less outside.
func _tram_depth(tr: Dictionary, p: Vector2) -> float:
	var a := tram_at(tr, float(tr.at))
	var d := (p - (a[0] as Vector2)).rotated(-float(a[1]))
	return minf(TRAM_L + TRAM_NOSE - absf(d.x), TRAM_W - absf(d.y))

## Off the streets and clear of shops, stops, lifts and seats, by the bar if there is one.
func _games():
	var bar: Array = plan.shops.get("bar", plan.shops.get("cafe", plan.shops.values()[0]))
	var taken := func(p: Vector2) -> bool:
		return place_at(p) in ["dock", ""] or on_track(p) or (corners != null and corners.groups.any(func(q): return p.distance_to(q.at) < 110.0))
	seat_games(str(g.db.systems[g.db.system_of(int(opts.get("wi", g.S.current)))].key), at(0, bar[0] + 4.0, bar[1] + 9.0), taken, at(0, bar[0], bar[1]))

## Where you ride up the tower, on a station with Oruun homes in it.
func tower_door() -> Vector2:
	return at(0, tower.x, tower.y) + Vector2(0, (FOOT + 0.7) * T)

func setup(game, o := {}):
	super(game, o)
	_games()
	if not bays.is_empty():
		shaft = DockLift.Shaft.new(self)
		world.add_child(shaft)
		world.move_child(shaft, vox.get_index())
	if o.get("from_auction", false) and has_hall():
		player.p = gate_point() + Vector2(0, 0.8 * T)
		player.face = PI * 0.5
		cam = player.p
	o.erase("from_auction")
	if o.get("from_quarter", false):
		o.erase("from_quarter")
		player.p = tower_door()
		player.face = PI * 0.5
		cam = player.p
		if buddy != null and buddy.has_method("place_near"):
			buddy.place_near()

func update_near():
	if riding >= 0:
		near = null
		return
	super()
	var mine = my_bay()
	if near == null and mine != null and g.get("cbay") != null and (player.p as Vector2).distance_to(mine.post_front()) < 26.0:
		near = {"kind": "tram", "p": mine.post(), "cargo": true, "title": "CARGO LIFT", "what": "Move cargo between your ship and the station"}
	if near == null and homes and (player.p as Vector2).distance_to(tower_door()) < 44.0:
		near = {"kind": "tram", "p": tower_door(), "up": true, "title": "TOWER LIFT", "what": "Up to the Oruun Quarter"}
	if near == null and corners != null:
		near = corners.near(player.p)
	if near == null and fest != null:
		near = fest.play.near(player.p)
	if near == null and cup != null:
		near = cup.near(player.p)
	if near == null:
		for s in stops:
			if (player.p as Vector2).distance_to(s.p) < 84.0:
				near = {"kind": "tram", "p": s.p, "line": s.line, "end": s.end, "title": "TRAM", "what": "Pick a stop", "verb": "Call it"}
				if _at_stop(trams[int(s.line)], int(s.end)):      # you press the tram itself
					near.merge({"p": trams[int(s.line)].car.p, "verb": "Get on"}, true)
	if near is Dictionary and str(near.get("kind", "")) == "lift" and int(near.get("to", 0)) == -1:
		near["title"] = "LIFT" if car_of(near) != null else DOCK_NAMES[my_dock()]
		near["what"] = "To your ship"
	var pl := place_at(player.p)
	if pl != "":
		place = pl

func interact():
	if riding >= 0:
		return
	if near is Dictionary and near.get("cargo", false):
		my_bay().open(g)
		return
	if near is Dictionary and near.get("cards", false):
		open_modal(CardTable.Board.new(g, self, near.who[0], near.who))
		return
	if near is Dictionary and near.get("cup", false):
		var b = CardTable.Board.new(g, self, "")
		b.at_cup = true
		open_modal(b)
		return
	if near is Dictionary and near.has("fest"):
		fest.play.use(str(near.fest))
		return
	if near is Dictionary and near.get("up", false):
		if g.get("exchange") != null:
			leaving = g.exchange.to_concourse({"quarter": true, "zone": ""})
		return
	if near is Dictionary and near.has("line"):
		open_transit()
		return
	super()

## Where you are, for the strip at the top.
func place_line() -> String:
	match place:
		"street", "":
			return "THE STREETS"
		"dock":
			return DOCK_NAMES[_dock_of(_tiles(player.p))]
		"M":
			var q := _tiles(player.p)
			for m in plan.marks:
				if Rect2(m[1], m[2], m[3], m[4]).has_point(q):
					return str(Marks.NAMES[m[0]])
	return place_name(place).to_upper()

# ------------------------------------------------------------------ drawing

func flyway(f: int) -> Vector2:
	return at(f, tower.x, tower.y + 22.0)

func draw_more(v):
	if day != null:
		day.draw(v)
	marks.draw(v)
	if wonders != null:
		wonders.draw(v)
	if fest != null:
		fest.draw(v)
	if cup != null:
		cup.draw(v)
	if corners != null:
		corners.draw(v)
	for b in bigs:
		var q: Vector2 = b[1]
		if view_rect.position.x < b[6] + 40.0 and view_rect.end.x > b[5] - 40.0 and view_rect.position.y < q.y + 190.0 and view_rect.end.y > q.y - 190.0 - float(b[7]):
			v.put(b[0], q, b[2], 1.0, tint(HALL_SLOT), b[3], b[4])
	for b in bays:
		b.draw(v)
	if desk_p == desk_at and desk_at != Vector2.INF and visible_at(desk_at, 90.0):
		v.put("vx_lf_%s_rescue" % LiftCar.kit_for(opts), desk_at - Vector2(0, 26), 0.0, 1.0, Color(0, 0, 0, 1), floor_z(desk_at), desk_at.y - 26.0)
		v.add_light(desk_at - Vector2(0, 14), floor_z(desk_at) + 52.0, 70.0, Color(0.6, 1.0, 0.7), 0.5)
	for tr in trams:
		var car: Carriage = tr.car
		if visible_at(car.p, 180.0):
			var look := tint(HALL_SLOT)
			if by_train() and is_same(tr, trams[int(near.line)]):
				look.b = 0.14                  # yours to press
			car.draw(v, look)
			car.light(v, Color(0.45, 0.95, 1.0))
			v.add_light(car.p, 44.0, 150.0, lamp_col, 0.6)
