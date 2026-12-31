extends "res://src/stations/station_deck.gd"
## A station with a tube: five areas, or three on a middling one, far apart inside the station's true
## outline (tube_plans.gd, written by art/voxel/pipeline/tube_plans.py), and a
## ring line that joins them. No floor leads from one to the next: you take the
## train. Your ship's lift comes up at the first stop, with one for every dock.
##
## The line has two tracks. Yours is the outer one, with the platforms; it runs
## whichever way round is shorter, straight past the stop between if there is
## one. Expresses run the other way on the inner track. What lies beside the
## line, stop by stop, is tube_sights.gd's (and tube_sights_own.gd's).

const Tube := preload("res://src/stations/tube_plans.gd")
const Sights := preload("res://src/stations/tube_sights_own.gd")
const Yards := preload("res://src/stations/tube_yards.gd")
const Rooms := preload("res://src/stations/tube_rooms.gd")
const TubeCrowd := preload("res://src/stations/tube_crowd.gd")
const Stores := preload("res://src/stations/station_stores.gd")
const Houses := preload("res://src/art/houses.gd")

## What an area is, by the plan's "kinds". A station with three stops has a "port": the
## hangar stop with the ship shops beside it. Names of its own are in the plan's "names".
const KINDS := {
	"hangar": {"name": "Hangar", "long": "Arrivals hall", "sub": "Your ship · every dock", "col": "#ffd98a", "floor": "vx_int_dp_isle", "lane": "vx_int_floor_walk", "paving": "vx_int_floor_plaza"},
	"port": {"name": "Hangar", "long": "Arrivals hall", "sub": "Your ship · shipworks", "col": "#ffd98a", "floor": "vx_sd_floor_steel", "lane": "vx_int_dp_isle", "paving": "vx_int_floor_plaza"},
	"exchange": {"name": "Exchange", "long": "The Exchange", "sub": "Contracts · ore and cargo", "col": "#6fc0ff", "floor": "vx_sd_floor_works", "lane": "vx_int_dp_isle"},
	"shops": {"name": "Shops", "long": "Shopping arcade", "sub": "Clothes · armour · guns · supplies", "col": "#ff8fc0", "floor": "vx_int_dp_isle", "lane": "vx_sd_floor_timber"},
	"food": {"name": "Food", "long": "Night market", "sub": "Food and drink", "col": "#ffc48a", "floor": "vx_sd_floor_timber", "lane": "vx_sd_floor_tile"},
	"sales": {"name": "Ship sales", "long": "Shipyard floor", "sub": "Ships · fitters · paint", "col": "#6fe0c4", "floor": "vx_sd_floor_steel", "lane": "vx_sd_floor_works"}}
## A block of neon beside the line, by the kind in the plan: models, how deep
## its foot is (tiles), half its width and its height (world units).
const TOWERS := {
	-1: [[], 4.0, 62.0, 220.0],       # a tall house and a low one (houses.gd deals them)
	-2: [[], 3.0, 62.0, 116.0],
	-3: [["vx_cb_spire"], 4.0, 50.0, 236.0],
	-4: [["vx_city_tower_0", "vx_city_tower_1", "vx_city_tower_2", "vx_city_tower_3", "vx_city_tower_4", "vx_city_tower_5", "vx_city_tower_6", "vx_city_tower_7"], 2.5, 40.0, 316.0],
	-5: [["vx_city_arcology"], 3.5, 60.0, 300.0]}
const TRACK := 33.0             # from the middle of the line to the middle of a track
const CAR := 243.0              # from one car of a train to the next
const FAR_OFF := 1500.0         # out of sight along the line
const ONE_STOP := 480.0         # wu/s, a train coming in or leaving without you
const RUN := 1000.0             # carrying you: one speed, so further takes longer
const GATHER := 2.0             # seconds of speeding up, and of slowing down
const STAND := 7.0              # how long a train waits with its doors open
const GAP := 6.0                # and how long until the next
const EXPRESS := 520.0

var areas: Array = []           # what each area is, in the order of the plan's areas and stops, letters "a" to "e" in its rows
var sales := -1                 # the ship sales stop: shut until your first ship is finished (first_ship.gd)
var pts := PackedVector2Array() # the line's points (world units), evenly spaced, closed
var turn := PackedFloat32Array()
var gap := 1.0                  # between two of them
var loop := 1.0                 # once round
var here := 0                   # the stop your platform's train calls at
var way_ := 1.0                 # which way it is going
var mode := "stand"             # "off", "in", "stand", "out"
var trip := {}                  # {from, far (signed), v, T, t}: the ride you are on
var strip: Array = []           # the stops of that ride (transit_hud.gd)
var express: Array = []         # how far along each is
var towers := {}                # cell -> [[model, p, order, half, high]]
var sights
var kept: Array = []            # Rect2s a stop keeps clear of clutter (tube_rooms.gd)
var yards                       # the streets by the line and who is in them, where the plan has them
var rooms
var stores                      # the big stores in it (station_stores.gd)

## The plan a station has, "" for one without a tube.
static func plan_of(g_, wi: int) -> String:
	var key := str(g_.db.systems[g_.db.system_of(wi)].key)
	if not Tube.PLANS.has(key) or wi != g_.db.capital_planet(g_.db.system_of(wi)):
		return ""
	# one that changed hands got another hull: the line doesn't fit in it
	var ex = g_.get("exchange")
	return key if ex == null or ex.shape(wi) == str(Tube.PLANS[key].body) else ""

static func areas_of(pl: Dictionary) -> Array:
	var out: Array = []
	for i in range(pl.kinds.size()):
		var a: Dictionary = KINDS[pl.kinds[i]].duplicate()
		if not (pl.names as Array).is_empty():
			a.merge({"name": pl.names[i][0], "long": pl.names[i][1], "sub": pl.names[i][2]}, true)
		out.append(a)
	return out

const COUNT := {3: "Three", 4: "Four", 5: "Five"}

static func letter(i: int) -> String:
	return "abcde"[i]

static func grid_of(pl: Dictionary, names := true):
	var gr := Grid.new(int(pl.size[0]), int(pl.size[1]))
	var areas_ := areas_of(pl)
	for i in range(areas_.size()):
		var a: Array = pl.areas[i]
		for y in range(int(a[1]), int(a[1]) + int(a[3])):
			var r := str(pl.rows[y])
			for x in range(int(a[0]), int(a[0]) + int(a[2])):
				var up := r[x] == letter(i)
				gr.put(x, y, WALK_Z if up else 0.0, areas_[i].floor if up else areas_[i].get("paving", "vx_int_floor_walk"), letter(i) if names else str(areas_[i].long))
	if pl.has("foot"):                  # a small station's streets (walk_deck.gd)
		var stone: String = {"hold": "vx_sd_floor_works", "burrows": "vx_int_floor_walk"}.get(str(pl.grown), "vx_rf_pave")
		for y in range(pl.rows.size()):
			var x := str(pl.rows[y]).find("+")
			while x >= 0:
				gr.put(x, y, 0.0, stone, "street" if names else "Streets")
				x = str(pl.rows[y]).find("+", x + 1)
	return gr

## For the map (area_map.gd), as station_deck.gd's chart.
static func tube_chart(key: String, dock: int, closed: Array) -> Dictionary:
	var pl: Dictionary = Tube.PLANS[key]
	var shops := {}
	for id in pl.shops:
		if not closed.has(id):
			shops[id] = [0, int(pl.shops[id][0]), int(pl.shops[id][1])] + pl.shops[id].slice(3)
	for id in pl.stores:
		if not closed.has(id):
			shops[id] = [0] + pl.stores[id]
	var areas_ := areas_of(pl)
	var rooms_: Array = []
	var pois: Array = []
	for i in range(areas_.size()):
		var a: Array = pl.areas[i]
		rooms_.append({"r": Rect2(a[0], a[1], a[2], a[3]), "name": areas_[i].long, "sub": areas_[i].sub})
		if not pl.has("foot"):
			pois.append({"p": stop_point(pl, i), "kind": "train", "name": areas_[i].name + " stop", "sub": "Tube", "icon": "tram", "group": "Getting around"})
	for i in range(pl.lifts.size()):
		var poi := {"p": Vector2(pl.lifts[i][0], pl.lifts[i][1] + 1.4), "kind": "exit" if i == dock else "door", "name": str(DOCK_NAMES[i]).capitalize(), "sub": "Lift to your ship" if i == dock else str(DOCK_SUBS[i])}
		if i == dock:
			poi["to"] = "hangar"
			poi["tag"] = "SHIP"
		else:
			poi["minor"] = true
		pois.append(poi)
	if pl.has("foot"):
		return {"grid": grid_of(pl, false), "shops": shops, "rooms": rooms_, "pois": pois, "blocks": [], "hull": pl.rows, "sub": "Everything on foot"}
	var out: Array = range(areas_.size()).map(func(i): return {"r": rooms_[i].r, "name": areas_[i].name, "stop": stop_point(pl, i)})
	var line := PackedVector2Array()
	for q in pl.line:
		line.append(Vector2(q[0], q[1]))
	line.append(line[0])
	if quarter_at(pl) != Vector2.INF:
		pois.append({"p": quarter_at(pl), "kind": "lift", "to": OruunQuarter.ID, "tag": "UP", "name": "Tower lift", "sub": "Up to the Oruun Quarter"})
	return {"grid": grid_of(pl, false), "shops": shops, "rooms": rooms_, "pois": pois, "blocks": [], "line": line, "hull": pl.rows, "areas": out}

## Where you stand for the lift to the Oruun homes, in tiles, or INF without one.
static func quarter_at(pl: Dictionary) -> Vector2:
	for s in pl.spots:
		if s[0] == "quarter":
			return Vector2(s[1] + s[3] * 0.5, s[2] + 6.7)
	return Vector2.INF

## The middle of a stop's platform, in tiles.
static func stop_point(pl: Dictionary, i: int) -> Vector2:
	var s: Array = pl.stops[i]
	var a := Vector2(pl.line[posmod(roundi(float(s[0]) / 2.0) + 1, pl.line.size())][0], pl.line[posmod(roundi(float(s[0]) / 2.0) + 1, pl.line.size())][1])
	var f := (a - Vector2(s[1], s[2])).normalized()
	return Vector2(s[1], s[2]) + Vector2(-f.y, f.x) * float(s[3]) * (TRACK + PLAT_AT) / T

func make_plan() -> Dictionary:
	shape = plan_of(g, int(opts.get("wi", g.S.current)))
	if shape == "":
		shape = Tube.PLANS.keys()[0]
	ZOOM = 2.6
	plan = Tube.PLANS[shape].duplicate()
	if plan.has("court"):
		plan.court = Vector2(plan.court[0], plan.court[1])
	homes = quarter_at(plan) != Vector2.INF and not OruunQuarter.floor_for(g, int(opts.get("wi", g.S.current)), bool(opts.get("home", false))).is_empty()
	areas = areas_of(plan)
	sales = plan.kinds.find("sales")
	lift_hint = "at the %s stop: your ship" % str(areas[0].name)
	court = Courts.new(self)
	if plan.has("tower"):
		tower = Vector2(plan.tower[0], plan.tower[1])
	for r in plan.rows:
		row_of.append(r)
	for q in plan.line:
		pts.append(Vector2(q[0], q[1]) * T)
	loop = float(plan.loop) * T
	gap = loop / maxi(1, pts.size())
	for i in range(pts.size()):
		turn.append((pts[(i + 1) % pts.size()] - pts[posmod(i - 1, pts.size())]).angle())
	var gr = grid_of(plan)
	_lanes(gr)
	Rooms.Show.sink(gr, plan)
	court.lay(gr, Wonders.foot(self))
	var shops := {}
	for id in plan.shops:
		if style_open(str(id)):
			shops[id] = [0, int(plan.shops[id][0]), int(plan.shops[id][1])] + plan.shops[id].slice(3)
	for id in plan.stores:
		if style_open(str(id)):
			shops[id] = [0] + plan.stores[id]
	return {"floors": [{"id": "deck", "name": "CONCOURSE", "lv": 1, "crowd": 220, "sub": "%s areas on the tube" % COUNT.get(areas.size(), ""), "grid": gr}],
		"shops": shops, "lifts": _ways_out(gr), "outside": {}}

func setup(game, o := {}):
	var hall := bool(o.get("from_hall", false))
	o.erase("from_hall")
	super(game, o)
	vox.material.set_shader_parameter("livery_from", int(Houses.SLOTS[0]))
	Houses.paint(vox, str(plan.look), int(plan.seed))
	if hall:                          # out of the hall of big ships, through its gate
		player.p = gate_point() + Vector2(0, 1.6 * T)
		player.face = PI * 0.5
		cam = player.p

func big_store(z: int) -> bool:
	return plan.stores.has(str(Items.ZONES[z].id)) and zone_open(z)

func shop_rect(z: int) -> Rect2:
	if not big_store(z):
		return super(z)
	var s: Array = plan.stores[str(Items.ZONES[z].id)]
	return Rect2(at(0, s[0], s[1]), Vector2(s[2], s[3]) * T)

func build_shop(z: int):
	if not big_store(z):
		super(z)
		return
	bf = 0
	if stores == null:
		stores = Stores.new(self)
	stores.build(z)

func floor_name(_f: int) -> String:
	return str(areas[maxi(0, area_here())].long).to_upper() if player != null else "ARRIVALS HALL"

func make_crowd(seed_: int):
	return with_day(TubeCrowd.new(self, seed_))

## The arrivals hall, then the yard of the Exchange.
func dock_sites() -> Array:
	return [area_rect(0).get_center(), area_rect(1).get_center(), area_rect(0).get_center() + Vector2(0, 200)]

## You get to every area, by train.
func on_foot() -> Dictionary:
	var out := {}
	for s in stops:
		var q := _tiles(s.p)
		out.merge(FLOORS[0].grid.reach(floori(q.x), floori(q.y)))
	return out

## The area a point (in tiles) is in, or -1.
func area_of(q: Vector2) -> int:
	for i in range(plan.areas.size()):
		var a: Array = plan.areas[i]
		if q.x >= a[0] and q.y >= a[1] and q.x < a[0] + a[2] and q.y < a[1] + a[3]:
			return i
	return -1

func area_here() -> int:
	return area_of(_tiles(player.p))

func area_rect(i: int) -> Rect2:
	var a: Array = plan.areas[i]
	return Rect2(a[0] * T, a[1] * T, a[2] * T, a[3] * T)

## Kerb stone round each raised floor, lanes of another floor across it.
func _lanes(gr):
	for i in range(areas.size()):
		var a: Array = plan.areas[i]
		var k := letter(i)
		for y in range(int(a[1]), int(a[1]) + int(a[3])):
			for x in range(int(a[0]), int(a[0]) + int(a[2])):
				if ch(x, y) == "P":
					gr.put(x, y, 0.0, "vx_int_floor_hazard")
				if ch(x, y) != k:
					continue
				if Grid.DIRS.any(func(d): return ch(x + d.x, y + d.y) != k):
					gr.put(x, y, WALK_Z, "vx_int_dp_isle")
				elif x % 11 < 2 or y % 9 == 4:
					gr.put(x, y, WALK_Z, areas[i].lane)

func _ways_out(_gr) -> Array:
	var l: Array = plan.lifts[my_dock()]
	return [{"id": "lift", "fl": 0, "x": float(l[0]), "y": float(l[1]), "to": -1, "label": "LIFT TO YOUR SHIP", "sign": "▼ YOUR SHIP · " + DOCK_NAMES[my_dock()], "car": true}]

## Nothing stands between a platform and its train.
func wall_model(what: String, x: int, y: int) -> String:
	return "" if ch(x, y) == "P" else super(what, x, y)

# ----------------------------------------------------------------- building

func furnish(f: int):
	bf = f
	marks = Marks.new(self)
	sights = make_sights()
	rooms = Rooms.new(self)
	if plan.has("squares"):
		if str(opts.get("festival", "")) != "":
			fest = Festival.new(self, str(opts.festival))
			fest.claim(0)
		elif bool(opts.get("cup", false)):
			cup = CupDeck.new(self)
			cup.claim(0)
	_line()
	_between()
	for i in range(areas.size()):
		_stop(i)
	rooms.build()
	sights.build()
	for z in range(Items.ZONES.size()):
		if zone_open(z) and not big_store(z):
			_shell(z)
	wonders = Wonders.new(self)
	wonders.build()
	if fest == null and cup == null:
		_square()
	court.furnish()
	corners = Corners.new(self, court)
	_fill()
	if fest != null:
		fest.build()
	if cup != null:
		cup.build()
	for i in range(4 if loop > 0.0 else 0):
		express.append(loop * (i + 0.35) / 4.0)
	start_day()
	doorways.clear()

func make_sights():
	return Sights.new(self)

## The open square of a station that holds festivals and cups: tables and green
## round the edge of it, on the days there is none.
func _square():
	for s in plan.get("squares", []):
		var r := Rect2(s[0], s[1], s[2], s[3])
		for x in [r.position.x + 1.5, r.get_center().x - 4.0, r.get_center().x + 4.0, r.end.x - 1.5]:
			for y in [r.position.y + 1.2, r.end.y - 1.2]:
				_thing("tree" if x in [r.position.x + 1.5, r.end.x - 1.5] else "bench", at(0, x, y))
		for i in range(15):
			_thing("table" if i % 4 else ("cart_food" if i % 8 else "stall"), at(0, r.position.x + 4.4 + (i % 5) * 3.9, r.position.y + 3.8 + (i / 5) * 3.3))
		for x in [r.position.x + 6.0, r.end.x - 6.0]:
			add_prop("vx_int_dp_festoon", at(0, x, r.get_center().y), HALL_SLOT, 0.0, Vector2.ZERO, 60.0, at(0, 0, r.get_center().y).y + 60.0)
			lamp(at(0, x, r.get_center().y))

## A point along the line, off to its right, and which way it runs there.
func along(s: float, off := 0.0) -> Array:
	var u := fposmod(s, loop) / gap
	var i := mini(int(u), pts.size() - 1)
	var j := (i + 1) % pts.size()
	var a := lerp_angle(turn[i], turn[j], u - i)
	return [pts[i].lerp(pts[j], u - i) + Vector2(-sin(a), cos(a)) * off, a]

func stop_at(i: int) -> float:
	return float(plan.stops[i][0]) * T

func stop_side(i: int) -> float:
	return float(plan.stops[i][3])

## Two tracks side by side on their bed, lamps along them and the
## rings of the tube over both.
func _line():
	for y in range(row_of.size()):
		var x := row_of[y].find("r")
		while x >= 0:
			add_static("vx_sd_floor_steel", at(0, x + 0.5, y + 0.5), HALL_SLOT, 0.0, 0.0, -9800.0 + y * T)
			x = row_of[y].find("r", x + 1)
	var n := ceili(loop / 23.0)
	for i in range(n):
		for off in [-TRACK, TRACK]:
			var q := along(i * loop / n, off)
			add_static("vx_sm_rail", q[0], HALL_SLOT, q[1], 0.0, -8600.0 + q[0].y)
	var every := loop / roundf(loop / (4.0 * T))
	for i in range(roundi(loop / every)):
		var s := i * every
		if range(areas.size()).any(func(k): return absf(wrapf(s - stop_at(k), -loop * 0.5, loop * 0.5)) < 300.0):
			continue
		var q := along(s)
		var side := Vector2.from_angle(float(q[1]) + PI * 0.5)
		lamp(q[0] + side * (88.0 if i % 2 else -88.0))
		add_prop("vx_sm_arch", q[0], HALL_SLOT, q[1], Vector2.ZERO, 0.0, q[0].y + 130.0)

## Roofs that differ from house to house (tube_yards.gd ROOFS), not the plain
## ones of the other stations.
func _roof(foot: Vector2, w: int, deep: int, top: float):
	if yards == null or kit == "hive":
		super(foot, w, deep, top)
	else:
		yards.roof(foot, w, deep, top)

func _between_floor(x: int, y: int) -> String:
	if yards != null:
		return yards.ground(x, y)
	return "vx_sm_roof" + str({0: "_v2", 1: "_v3", 2: "_v4", 3: "_v5"}.get(Vary.cell_hash(x, y, 8) % 23, ""))

## What fills the ground by the line: houses, and blocks of neon.
func _between():
	if plan.has("yards"):
		yards = Yards.of(self)
	for y in range(row_of.size()):
		for x in range(row_of[y].length()):
			if row_of[y][x] == ":":
				add_static(_between_floor(x, y), at(0, x + 0.5, y + 0.5), HALL_SLOT, 0.0, 0.0, -9900.0 + y * T)
	if yards != null:
		yards.build()
	var deal = Houses.deal(str(plan.look), int(plan.seed)) if yards == null else yards.homes()
	for b in plan.blocks:
		var kind := int(b[4])
		var salt := Vary.cell_hash(b[0], b[1], 41)
		var foot := at(0, b[0], b[1] + b[3])
		if kind > 0:
			_house(foot, b[2], int(b[3]) - ceili(kind * BEHIND / T), kind, salt)
			continue
		var w: Array = TOWERS[kind]
		var h: Array = deal.next(Vector2(b[0], b[1]), 99.0, kind == -2) if (w[0] as Array).is_empty() else [w[0][salt % (w[0] as Array).size()], 0]
		var p := foot + Vector2(b[2] * T * 0.5, -float(w[1]) * T * 0.5)
		for y in range(int(b[3])):         # its yard
			for x in range(int(b[2])):
				add_static("vx_sm_roof" if yards == null else yards.ground(b[0] + x, b[1] + y), at(0, b[0] + x + 0.5, b[1] + y + 0.5), HALL_SLOT, 0.0, 0.0, -9900.0 + (b[1] + y) * T)
		var r := Rect2(p.x - w[2], p.y - w[3] - 60.0, w[2] * 2.0, w[3] + 120.0)
		for cy in range(floori(r.position.y / (CELL * T)), floori(r.end.y / (CELL * T)) + 1):
			for cx in range(floori(r.position.x / (CELL * T)), floori(r.end.x / (CELL * T)) + 1):
				towers.get_or_add(Vector2i(cx, cy), []).append([h[0], p, -5000.0 + foot.y, h[1]])

func draw_statics_chunk(v, f: int, r: Rect2, pool := false):
	super(v, f, r, pool)
	if stores != null:
		stores.draw_fixed(v, r)
	for q in towers.get(Vector2i(floori(r.get_center().x / (CELL * T)), floori(r.get_center().y / (CELL * T))), []):
		v.put(q[0], q[1], 0.0, 1.0, Color(float(q[3]) / 255.0, 0, 0, 1), 0.0, q[2])

## A platform the length of a car's doors, on the area's own floor.
func _stop(i: int):
	var tr := {"side": stop_side(i)}
	var q := along(stop_at(i), TRACK * stop_side(i))
	var f := Vector2.from_angle(q[1])
	var n := Vector2(-f.y, f.x) * float(tr.side)
	var ang := f.angle() if float(tr.side) > 0.0 else f.angle() + PI
	var g2 := Vector2.from_angle(ang)
	for u in range(-12, 12):
		var p: Vector2 = q[0] + n * PLAT_AT + g2 * (u + 0.5) * T
		add_static("vx_sm_stopendw" if u == -12 else ("vx_sm_stopend" if u == 11 else "vx_sm_stop"), p, HALL_SLOT, ang, 0.0, -8580.0 + p.y)
	for s in [-1.0, 1.0]:
		var p: Vector2 = q[0] + n * (PLAT_AT + 16.0) + f * s * 150.0
		lamp(p)
		glow(p, 80.0, Color(Color(str(areas[i].col)), 0.3))
		add_prop("vx_sm_stoppost", p, HALL_SLOT, 0.0, Vector2(12, 8))
		if str(rs.get("dress", "")) == "banners":
			for u in [44.0, 210.0]:
				add_prop("vx_int_banner", p + f * s * u + n * 14.0, ZONE_SLOT + 6, 0.0, Vector2(10, 6))
		decor("bench", p + f * s * 60.0, ang if absf(sin(ang)) > 0.5 else 0.0, Vector2(20, 10))
		for k in range(3):
			add_spot("watch", q[0] + n * (PLAT_AT + 6.0) + f * s * (84.0 + k * 26.0), (-n).angle(), 0)
	stops.append({"p": q[0] + n * PLAT_AT, "line": 0, "end": i, "f": f, "name": str(areas[i].name) + " stop"})
	if i == 0:
		var car := Carriage.new("tram", sk("vx_sm_tram_l"), sk("vx_sm_tramdoor"), 5)
		car.side = float(tr.side)
		trams.append({"len": loop, "at": stop_at(0), "car": car, "wait": STAND, "sides": [float(tr.side)], "pts": pts, "dock": my_dock()})

## The hull is far off: no slanted walls round these floors.
func outline() -> Array:
	return []

const ROAD := ["planter", "bench", "vend", "planter", "tree", "stall"]
const GREEN := {"port": "d", "hangar": "a", "exchange": "a", "shops": "c", "food": "b", "sales": "d"}      # station_deck.gd SCATTER

## Green, seats and stalls on the raised floors between one shop and the next.
func _scatter():
	var off: Array = kept.duplicate()
	var tall: Array = []
	for z in range(Items.ZONES.size()):
		if zone_open(z):
			off.append(shop_rect(z).grow(20.0))
			tall.append(shop_rect(z).grow_individual(40.0, 0.0, 40.0, 170.0))
			off.append(Rect2(shop_front(z) - Vector2(100, 84), Vector2(200, 168)))
	for s in plan.spots.filter(func(q): return not q[0] in ["market", "trade", "service"]) + plan.get("squares", []).map(func(q): return ["", q[0], q[1], q[2], q[3]]):
		off.append(Rect2(at(0, s[1], s[2]), Vector2(s[3], s[4]) * T).grow(16.0))
	var stalls: Array = []
	for s in plan.spots:
		var r := Rect2(at(0, s[1], s[2]), Vector2(s[3], s[4]) * T)
		if s[0] == "trade":           # the ring of screens stays open, and nothing tall before it
			off.append(Rect2(r.get_center() - Vector2(10.5, 8.8) * T, Vector2(21.0, 17.6) * T))
			tall.append(r)
		elif s[0] == "market":
			stalls.append(r)
	for i in range(areas.size()):
		var a: Array = plan.areas[i]
		var kinds: Array = SCATTER[GREEN[plan.kinds[i]]]
		for y in range(int(a[1]) + 1, int(a[1]) + int(a[3]) - 1):
			for x in range(int(a[0]) + 1, int(a[0]) + int(a[2]) - 1):
				var h := Vary.cell_hash(x, y, 93)
				var p := at(0, x + 0.5, y + 0.5)
				var road := ch(x, y) == "="           # the walks round them: fewer things, out of the way of the trains
				if h % (16 if road else 5) != 0 or [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(0, -1)].any(func(d): return ch(x + d.x, y + d.y) != (ch(x, y) if road else letter(i))):
					continue
				if blocked(p, 44.0 if road else 32.0) or off.any(func(r): return r.has_point(p)) or road and (on_track(p) or court.has(p)):
					continue
				var kind: String = ROAD[(h / 16) % ROAD.size()] if road else str(kinds[(h / 5) % kinds.size()])
				if not road and stalls.any(func(r): return r.has_point(p)):
					kind = str(SCATTER.b[(h / 5) % SCATTER.b.size()])
				if kind == "tree" and tall.any(func(r): return r.has_point(p)):
					kind = "planter"          # a crown there would hide the shop
				_thing(kind, p)

## Light on every floor, and what stands along the walls.
func _fill():
	if plan.has("court"):
		_scatter()
	for i in range(areas.size()):
		var a := area_rect(i)
		for y in range(int(plan.areas[i][3])):
			for x in range(int(plan.areas[i][2])):
				if x % 6 != (4 if (y / 5) % 2 else 1) or y % 5 != 2:
					continue
				var p := a.position + Vector2(x + 0.5, y + 0.5) * T
				if not blocked(p, 4.0) and (stores == null or not stores.has(p)):
					lamp(p)

## What the arrow at the edge of the screen points to: your lift, or the way to it.
func nearest_lift() -> Vector2:
	var a := area_here()
	return super() if a <= 0 else (stops[a].p as Vector2)

func out_name() -> String:
	return "LIFT" if area_here() <= 0 else "TUBE"

## Where to walk to get to p, and what it is called: your platform when p is
## in another area, nothing while you ride there (the tutorial's guide).
func way_to(p: Vector2, what: String) -> Array:
	var a := area_here()
	var b := area_of(_tiles(p))
	if riding >= 0:
		return []
	if a < 0 or b < 0 or a == b:
		return [p, what]
	return [stops[a].p, "TUBE: " + str(areas[b].name).to_upper()]

func way_lines(_p: Vector2) -> Array:
	var out: Array = [["◎  Tube · every area", true], ["▼  Lift to your ship · " + str(areas[0].name), false]]
	for i in range(1, areas.size()):
		out.append([str(areas[i].name) + ": " + str(areas[i].sub).to_lower(), false])
	if homes:
		out.append(["↑  Oruun Quarter · tower lift, " + str(areas[area_of(quarter_at(plan))].name), false])
	return out

func tower_door() -> Vector2:
	var q := quarter_at(plan)
	return at(0, q.x, q.y) if q != Vector2.INF else super()

func place_name(k: String) -> String:
	var i := "abcde".find(k)
	return str(areas[i].long) if i >= 0 else k

func place_line() -> String:
	if riding >= 0 and not trip.is_empty():
		return "NEXT STOP · " + str(areas[ride_end].name).to_upper()
	return place_name(place).to_upper()

func flyway(_f: int) -> Vector2:
	return area_rect(maxi(0, area_here())).get_center() if player != null else area_rect(0).get_center()

## Where the hall of big ships is entered (exchange.gd showroom()).
func has_hall() -> bool:
	return house_at != Vector2.INF or (rooms != null and rooms.gate.x > -1e5 and g.has_method("sales_hall_enter"))

func gate_point() -> Vector2:
	return house_at + Vector2(0, 1.5 * T) if house_at != Vector2.INF else rooms.gate if rooms != null else Vector2(-1e6, 0)

# -------------------------------------------------------------------- trains

func tram_at(_tr: Dictionary, s: float) -> Array:
	return along(s, TRACK * stop_side(0))

func _place_tram(tr: Dictionary):
	var a := tram_at(tr, float(tr.at))
	tr.car.p = a[0]
	tr.car.a = float(a[1])

func _process(dt: float):
	if stores != null and g != null and not leaving:
		stores.step(dt)
	super(dt)
	if rooms != null and g != null and not leaving:
		rooms.show.step(dt)

## The ships on the sales floor are decks of their own.
func floor_z(p: Vector2) -> float:
	var z: float = rooms.show.floor_z(p) if rooms != null and riding < 0 else 0.0
	return z if z > 0.0 else super(p)

func blocked(p: Vector2, r: float) -> bool:
	return super(p, r) or (rooms != null and rooms.show.blocked(p, r))

func hidden_at(p: Vector2) -> bool:
	return rooms.show.hides(p) or (not rooms.show.aboard(p) and super(p))

func _step_trams(dt: float):
	var tr: Dictionary = trams[0]
	var car: Carriage = tr.car
	if riding >= 0:
		_step_ride(tr, car, dt)
	else:
		_step_service(tr, car, dt)
	_place_tram(tr)
	if riding >= 0 and car.riding():
		car.carry(player)
	if car.sound != "" and g.get("audio") != null and car.p.distance_to(player.p) < 260.0:
		g.audio.play(car.sound, Vector2.ZERO, -8.0)
	for i in range(express.size()):
		express[i] = float(express[i]) + EXPRESS * dt * (1.0 if i % 2 else -1.0)

## The train at the platform of the area you are in: it comes, waits with its
## doors open and goes on, now one way round and now the other.
func _step_service(tr: Dictionary, car: Carriage, dt: float):
	var a := area_here()
	if a >= 0 and a != here:
		here = a
		mode = "off"
		tr.wait = 1.5
	var home := stop_at(here)
	match mode:
		"off":
			tr.at = home - way_ * FAR_OFF
			car.step(dt, player)
			tr.wait = float(tr.wait) - dt
			if float(tr.wait) <= 0.0:
				mode = "in"
		"in":
			car.step(dt, player)
			if _pull_in(tr, home, ONE_STOP, dt):
				mode = "stand"
				tr.wait = STAND
		"stand":
			tr.at = home
			car.side = stop_side(here)
			# it won't leave under your nose
			if float(tr.wait) > 1.0 or not (near is Dictionary and near.has("line")):
				tr.wait = float(tr.wait) - dt
			car.step(dt, player, float(tr.wait) > 0.8)
			if float(tr.wait) <= 0.0 and car.k <= 0.0:
				mode = "out"
		"out":
			car.step(dt, player)
			var gone := absf(wrapf(float(tr.at) - home, -loop * 0.5, loop * 0.5))
			tr.at = float(tr.at) + way_ * minf(ONE_STOP, 30.0 + gone * 1.2) * dt
			if gone > FAR_OFF:
				mode = "off"
				way_ = -way_
				tr.wait = GAP

func _pull_in(tr: Dictionary, home: float, top: float, dt: float) -> bool:
	var left := wrapf(home - float(tr.at), -loop * 0.5, loop * 0.5)
	tr.at = float(tr.at) + signf(left) * minf(absf(left), minf(top, 40.0 + absf(left) * 1.8) * dt)
	return absf(left) < 0.5

## How far it is from stop to stop the short way round, minus: against the line.
func between(from: int, to: int) -> float:
	return wrapf(stop_at(to) - stop_at(from), -loop * 0.5, loop * 0.5)

## Seconds a ride takes: by how far it is and nothing else.
func ride_time(from: int, to: int) -> float:
	return absf(between(from, to)) / RUN + GATHER

func ride_tube(to: int) -> bool:
	if to == sales and g.first_ship.shut():
		return false
	if riding >= 0 or to < 0 or to >= areas.size() or area_here() < 0:
		return false
	var tr: Dictionary = trams[0]
	var car: Carriage = tr.car
	here = area_here()
	if to == here:
		return false
	riding = 0
	ride_end = to
	near = null
	trip = {}
	var home := stop_at(here)
	way_ = signf(between(here, to))
	car.side = stop_side(here)
	coming = mode != "stand"
	if not coming:
		tr.at = home
		_place_tram(tr)
		car.board(player.p)
		return true
	if absf(wrapf(float(tr.at) - home, -loop * 0.5, loop * 0.5)) > CALL_FROM or mode == "off":
		tr.at = home - way_ * CALL_FROM
	if g.get("audio") != null:
		g.audio.play("tick", Vector2.ZERO)
	return true

## Speeding up, running, slowing down: how far along at t of T seconds.
static func eased(t: float, T_: float, v: float) -> float:
	if t < GATHER:
		return v * t * t / (2.0 * GATHER)
	if t > T_ - GATHER:
		return v * (T_ - GATHER) - v * (T_ - t) * (T_ - t) / (2.0 * GATHER)
	return v * (t - GATHER * 0.5)

func _step_ride(tr: Dictionary, car: Carriage, dt: float):
	var home := stop_at(here)
	if coming:
		var there := _pull_in(tr, home, CALL_SPEED, dt)
		var at_home := along(home, TRACK * stop_side(here))
		car.door = car.near_door(player.p + (along(float(tr.at), TRACK * stop_side(here))[0] as Vector2) - (at_home[0] as Vector2))
		Carriage.walk(player, (at_home[0] as Vector2) + car.front(car.door) - car.p, dt)
		car.step(dt, player)
		if there and car.k <= 0.0:
			coming = false
			_place_tram(tr)
			car.board(player.p)
		return
	if not trip.is_empty() and car.riding():
		trip.t = minf(float(trip.T), float(trip.t) + dt * (2.5 if float(trip.t) > 0.8 and Input.is_action_pressed("interact") else 1.0))
		tr.at = float(trip.from) + signf(float(trip.far)) * eased(trip.t, trip.T, trip.v)
		if float(trip.t) >= float(trip.T):
			tr.at = stop_at(ride_end)
			car.side = stop_side(ride_end)
			here = ride_end
			trip = {}
			car.arrive()
			if g.get("audio") != null:
				g.audio.play("clamp", Vector2.ZERO, -10.0)
		car.step(dt, player)
		return
	if car.stage == "":
		_alight(tr)
		return
	car.step(dt, player)
	if car.riding() and trip.is_empty() and here != ride_end:
		var far := between(here, ride_end)
		trip = {"from": home, "far": far, "v": RUN, "T": ride_time(here, ride_end), "t": 0.0}
		if g.get("audio") != null:
			g.audio.play("launch", Vector2.ZERO, -12.0)

func _alight(tr: Dictionary):
	riding = -1
	mode = "stand"
	tr.wait = STAND
	if buddy != null and buddy.has_method("place_near"):
		buddy.place_near()

func transit() -> Dictionary:
	here = maxi(0, area_here()) if riding < 0 else here
	var ring := PackedVector2Array(pts)
	ring.append(pts[0])
	var rows: Array = range(areas.size()).map(func(i): return {"to": i, "name": str(areas[i].name), "sub": str(areas[i].sub), "col": Color(str(areas[i].col)), "here": i == here,
		"time": ride_time(here, i) if i != here else 0.0, "shut": "Opens when your Cruiser is finished" if i == sales and not g.first_ship.complete() else "", "p": along(stop_at(i))[0]})
	return {"title": "THE TUBE", "sub": "Trains run both ways round. Pick a stop.", "train": tram_train(), "lines": [ring], "stops": rows, "way": _way_round}

## The stretch of the ring you'd ride to a stop.
func _way_round(to) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(25):
		out.append(along(stop_at(here) + between(here, int(to)) * i / 24.0)[0])
	return out

func open_transit():
	if riding < 0:
		open_modal(TransitMap.new(g, self))

func ride_stop(to):
	ride_tube(int(to))

func transit_ride() -> Dictionary:
	if riding < 0:
		return {}
	var car: Carriage = trams[0].car
	if ride_stage(car) == "off":
		return {"title": "THE TUBE", "u": 1.0, "left": 0.0, "stage": "off", "stops": strip}
	if trip.is_empty():
		strip = _passed(here, ride_end)
		return {"title": "THE TUBE", "u": 0.0, "left": ride_time(here, ride_end), "stage": ride_stage(car), "stops": strip}
	return {"title": "THE TUBE", "u": eased(trip.t, trip.T, trip.v) / absf(trip.far), "left": float(trip.T) - float(trip.t), "stage": "ride", "stops": strip}

## The stops from one to another the short way round, and how far along each is.
func _passed(from: int, to: int) -> Array:
	var far := between(from, to)
	var out: Array = []
	for i in range(areas.size()):
		var u := fposmod((stop_at(i) - stop_at(from)) * signf(far), loop) / absf(far)
		if i == to or u < 0.999:
			out.append({"name": str(areas[i].name), "col": Color(str(areas[i].col)), "u": 1.0 if i == to else u})
	out.sort_custom(func(p, q): return p.u < q.u)
	return out

func _at_stop(_tr: Dictionary, _e: int) -> bool:
	return mode == "stand"

func train_long() -> float:
	return CAR + TRAM_L

func update_near():
	super()
	if near is Dictionary and near.has("line"):
		near.title = "THE TUBE"
	if near == null and rooms != null and riding < 0:
		near = rooms.near(player.p)

func interact():
	if riding < 0 and near is Dictionary and near.has("market"):
		rooms.open_market()
		return
	super()

func draw_more(v):
	super(v)
	sights.draw(v)
	if yards != null:
		yards.draw(v)
	rooms.draw(v)
	if stores != null:
		stores.draw(v)
	if trams.is_empty():
		return
	var tr: Dictionary = trams[0]
	for e in [-1.0, 1.0]:
		_draw_car(v, float(tr.at) + e * CAR, TRACK * stop_side(0))
	for i in range(express.size()):
		for e in [-1.0, 0.0, 1.0]:
			_draw_car(v, float(express[i]) + e * CAR, -TRACK * stop_side(0))

## A car nobody gets into.
func _draw_car(v, s: float, off: float):
	var q := along(s, off)
	if not visible_at(q[0], 180.0):
		return
	var o: float = (q[0] as Vector2).y + 25.0
	Carriage.put_car(v, sk("vx_sm_tram_l"), q[0], q[1], tint(HALL_SLOT), 0.0, o)
	var f := Vector2.from_angle(q[1])
	for sd in [-1.0, 1.0]:
		var n: Vector2 = f.orthogonal() * -sd
		for x in [-36.0, 36.0]:
			for e in [-4.25, 4.25]:
				v.put(sk("vx_sm_tramdoor"), (q[0] as Vector2) + f * (x + e) * 1.5 + n * 17.8 * 1.5, q[1], 1.0, tint(HALL_SLOT), 9.0, o + (0.9 if n.y > -0.2 else -0.9))
	v.add_light(q[0], 44.0, 130.0, lamp_col, 0.5)
