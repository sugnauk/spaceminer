extends "res://src/stations/deck_room.gd"
## Inside a great station: one deck, cut to the outline the station has in
## space (station_plans.gd, written by art/voxel/pipeline/station_plans.py from
## the same shapes as the body outside). The hall at the tower's foot is where
## the tower stands; a street with a tram runs to each dock at the bearing it
## has outside; the dry docks, gardens and dishes on the roof are here to walk
## round (station_marks.gd); the shops fill the districts between.
##
## You come and go by the dock your ship is berthed at. The other docks are
## busy with someone else's.
##
## Gallows Rock is a hollowed rock, not one of these: it keeps exchange.gd.

const Plans := preload("res://src/stations/station_plans.gd")
const Marks := preload("res://src/stations/station_marks.gd")

const WALK_Z := 6.0             # the districts stand this far over the streets
const ROOF := 45.0              # height of the housing (vx_sm_house)
const BEHIND := 34.0            # floor a housing block hides north of it
const TRAM := 100               # a tram stop's "to": TRAM + line * 2 + end
const TRAM_SPEED := 150.0       # wu/s; carrying you RIDE_SPEED
const RIDE_SPEED := 620.0
const TRAM_WAIT := 5.0
const DOCK_NAMES := ["CAPITAL DOCK", "MAIN HANGAR", "SHUTTLE PADS", "MOORING ARM", "TRAFFIC HANGAR"]
const DOCK_SUBS := ["XL ships", "M and L ships", "S ships", "The Worldbreaker's arm", "Freight and ferries"]
## Each district's name, floor and what stands on its squares, by letter.
const DISTRICTS := {
	"a": {"name": "Civic quarter", "floor": "vx_int_dp_isle", "lane": "vx_int_floor_walk", "dress": [["board", "seats"], ["globe", "terminals"]]},
	"b": {"name": "Food market", "floor": "vx_sd_floor_timber", "lane": "vx_sd_floor_tile", "dress": [["dining", "dining"], ["dining", "vending"]]},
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
var trams: Array = []           # {pts, len, at, dir, wait}
var riding := -1                # the tram you are on
var ride_end := 0
var stops: Array = []           # {p, line, end, label}
var tower := Vector2.ZERO
var homes := false              # there is an Oruun quarter up the tower
var place := ""                 # the district you are in
var row_of: PackedStringArray = []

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
static func chart(shape_: String, dock: int, closed: Array, kit_ := "", homes_ := false) -> Dictionary:
	var pl: Dictionary = Plans.PLANS[shape_]
	var gr := Grid.new(int(pl.size[0]), int(pl.size[1]))
	var legend := {"O": {"place": "Tower hall"}, "=": {}, "-": {}, "+": {}, "B": {"z": WALK_Z}, "M": {"z": WALK_Z}}
	for k in DISTRICTS:
		legend[k] = {"z": WALK_Z, "place": NAMES.get(kit_, {}).get(k, DISTRICTS[k].name)}
	gr.from_mask(pl.rows, legend)
	var shops := {}
	for id in pl.shops:
		if not closed.has(id):
			shops[id] = [0, int(pl.shops[id][0]), int(pl.shops[id][1])]
	var c := Vector2(pl.tower[0], pl.tower[1])
	var rooms: Array = [{"r": Rect2(c - Vector2(5, 5), Vector2(10, 10)), "name": "Tower hall", "sub": "Contract board"}]
	for m in pl.marks:
		rooms.append({"r": Rect2(m[1], m[2], m[3], m[4]), "name": str(Marks.NAMES[m[0]]).capitalize(), "sub": "Landmark"})
	var pois: Array = []
	for i in range(pl.docks.size()):
		var d: Array = pl.docks[i]
		var p := Vector2(d[0], d[1]) - Vector2.from_angle(deg_to_rad(float(d[2]))) * 2.6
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
	homes = not OruunQuarter.floor_for(g, int(opts.get("wi", g.S.current)), bool(opts.get("home", false))).is_empty()
	plan = Plans.PLANS[shape]
	lift_hint = "at your dock: your ship; press M for the map"
	for r in plan.rows:
		row_of.append(r)
	tower = Vector2(plan.tower[0], plan.tower[1])
	var gr := Grid.new(int(plan.size[0]), int(plan.size[1]))
	var legend := {"O": {"tile": "vx_int_floor_walk" if kit == "hive" else "vx_int_floor_plaza", "place": "Tower hall"}, "=": {"tile": "vx_int_floor_walk", "place": "street"},
		"-": {"tile": "vx_int_floor_walk", "place": "street"}, "+": {"tile": "vx_int_floor_hazard", "place": "dock"},
		"B": {"z": WALK_Z}, "M": {"z": WALK_Z, "place": "M"}}
	for k in DISTRICTS:
		legend[k] = {"z": WALK_Z, "tile": _ground(k, "floor"), "place": k}
	gr.from_mask(plan.rows, legend)
	_pave(gr)
	_terrace(gr)
	var shops := {}
	for id in plan.shops:
		var s: Array = plan.shops[id]
		if style_open(str(id)):
			shops[id] = [0, int(s[0]), int(s[1])]
	return {"floors": [{"id": "deck", "name": str(rs.name) if rs.has("name") else "CONCOURSE", "lv": 1, "crowd": 118, "sub": "Shops · trams · docks", "grid": gr}],
		"shops": shops, "lifts": _ways_out(), "outside": {}}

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
			var r := d.length()
			if r < 8.6 or r > 11.9:
				continue
			var clear := absf(d.x) > 1.6 or d.y < 0.0       # the way to the lift doors
			for dk in plan.docks:
				var to := (Vector2(dk[0], dk[1]) - tower).normalized()
				if d.dot(to) > 0.0 and absf(d.dot(to.orthogonal())) < 3.4:
					clear = false
			if clear:
				gr.put(x, y, WALK_Z, "vx_int_dp_isle", "Tower hall")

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

func _ways_out() -> Array:
	var i := my_dock()
	var p := dock_point(i, 2.6)
	return [{"id": "dock", "fl": 0, "x": p.x, "y": p.y - 1.2, "to": -1, "label": "YOUR SHIP", "sign": "▼ YOUR SHIP · " + DOCK_NAMES[i]}]

func _add_lift(l: Dictionary):
	bf = 0
	var p := at(0, float(l.x), float(l.y))
	lifts.append({"p": p, "fl": 0, "to": -1, "dests": [-1], "label": str(l.label), "sign": str(l.sign), "id": str(l.id)})

func lift_front(l: Dictionary) -> Vector2:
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
				if ch(x, y) == "#":       # the hull's own rim, outside the walls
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

func furnish(f: int):
	marks = Marks.new(self)
	_tower_hall()
	var n := 0
	for m in plan.marks:
		n += 1
		marks.build(str(m[0]), Rect2(at(f, m[1], m[2]), Vector2(m[3], m[4]) * T), n + int(opts.get("wi", 0)), WALK_Z)
	for b in plan.blocks:
		_housing(Rect2i(b[0], b[1], b[2], b[3]))
	n = 0
	for s in plan.squares:
		n += 1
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
	_fill()

## The wall a shop that opens south backs onto; the others have a ledge.
func _shell(z: int):
	if Items.ZONES[z].row != "n":
		return
	var r := shop_rect(z)
	for x in range(SHOP_W):
		add_prop(Vary.tile("vx_int_wall_back", int(r.position.x / T) + x, 3, 21), Vector2(r.position.x + (x + 0.5) * T, r.position.y - 4.5), HALL_SLOT, 0.0, Vector2.ZERO, WALK_Z)
	solids.append(Rect2(r.position + Vector2(0, -BEHIND), Vector2(r.size.x, BEHIND)))

## The tower's foot, and round it the board, the globe and somewhere to sit.
func _tower_hall():
	var c := at(0, tower.x, tower.y)
	add_prop("vx_sm_core", c, HALL_SLOT, 0.0, Vector2(120, 118), 0.0, c.y + 58.0)
	for x in [-1.0, 1.0]:
		lamp(c + Vector2(x * 1.2 * T, 3.9 * T))
		add_spot("lift", c + Vector2(x * 0.5 * T, 3.6 * T), -PI * 0.5, 0)
	glow(c + Vector2(0, 3.2 * T), 80.0, Color(lamp_col.r, lamp_col.g, lamp_col.b, 0.3))
	var ring: Array = []
	for k in range(24):
		var a := k * TAU / 24.0
		var q := tower + Vector2(cos(a), sin(a)) * 10.2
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
	var bp := c + Vector2(0, 6.9 * T)
	add_prop("vx_int_mission_board", bp, ZONE_SLOT + 5, 0.0, Vector2(64, 10))
	add_display(bp + Vector2(0, T), {"kind": "missions", "key": "legal"}, Items.zone_index("contracts"), "none", 0.0, 0.0, false, Vector2.ZERO)
	lamp(bp + Vector2(0, T))
	for s in [-1.6, 1.6]:
		add_spot("watch", bp + Vector2(s * T, 1.4 * T), -PI * 0.5, 0)
	for s in [-1.0, 1.0]:
		var gp := c + Vector2(s * 6.6 * T, 0.6 * T)
		add_prop("vx_int_holo_globe" if s < 0.0 else "vx_int_platform", gp, HALL_SLOT, 0.0, Vector2(30, 22) if s < 0.0 else Vector2(80, 44))
		if s > 0.0:
			holos.append({"p": gp, "fl": 0, "key": 0})
		glow(gp, 74.0, Color(0.3, 0.9, 1.0, 0.2))
		lamp(gp)
		add_spot("watch", gp + Vector2(-20, 34), -PI * 0.5, 0)
		add_spot("watch", gp + Vector2(20, 34), -PI * 0.5, 0)
	for a in [0.75, 2.4, 3.9, 5.5]:
		_way_sign(c + Vector2(cos(a), sin(a)) * 7.6 * T)

func _way_sign(p: Vector2):
	add_prop("vx_int_wayfinder", p, HALL_SLOT, 0.0, Vector2(20, 8))
	signs.append({"p": p, "fl": 0})

## Homes: a front to the south, a roof you look down on.
func _housing(b: Rect2i):
	var o := at(0, b.position.x, b.position.y)
	for x in range(b.size.x):
		var h := Vary.cell_hash(b.position.x + x, b.position.y, 17)
		add_static("vx_sm_house" + ["", "_v2", "_v3"][0 if x % 3 == 1 else 1 + h % 2], o + Vector2((x + 0.5) * T, b.size.y * T - 3.0), HALL_SLOT, 0.0, WALK_Z, -5000.0 + o.y)
		for y in range(b.size.y):
			var k := Vary.cell_hash(b.position.x + x, b.position.y + y, 23) % 11
			var nm := "vx_sm_roof" + ("_v2" if k == 0 else ("_v3" if k < 3 else ("_v4" if k == 3 else "")))
			add_static(nm, o + Vector2(x + 0.5, y + 0.5) * T, HALL_SLOT, 0.0, WALK_Z + ROOF, -4900.0 + o.y + y * T)
	solids.append(Rect2(o - Vector2(0, BEHIND), Vector2(b.size) * T + Vector2(0, BEHIND)))
	depth.shades[0].append([o + Vector2(b.size) * T * 0.5, Vector2(b.size) * T, ROOF, WALK_Z])
	for x in range(1, b.size.x, 3):
		lamp(o + Vector2((x + 0.5) * T, (b.size.y + 0.8) * T))
		add_spot("watch", o + Vector2((x + 0.5) * T, (b.size.y + 0.5) * T), PI * 0.5, 0)

## Rails down the streets, posts and strings of light along them, a gate at
## the end of each and a tram between it and the tower.
func _streets():
	var gr = FLOORS[0].grid
	var line := 0
	for pts0 in plan.trams:
		var pts := PackedVector2Array()
		for q in pts0:
			pts.append(Vector2(q[0], q[1]))
		if pts.size() < 2:
			continue
		if pts[0].distance_to(tower) > pts[pts.size() - 1].distance_to(tower):
			pts.reverse()
		var i := _dock_of(pts[pts.size() - 1])
		# from the hall's edge to the gate, only where there is deck all the way
		pts[0] = tower + (pts[1] - tower).normalized() * 14.6
		pts[pts.size() - 1] = dock_point(i, 5.4)
		var ok := true
		for k in range(pts.size() - 1):
			for u in range(0, 21):
				var q := pts[k].lerp(pts[k + 1], u / 20.0)
				ok = ok and gr.at(floori(q.x), floori(q.y)) == Grid.FLOOR
		if not ok:
			continue
		var total := 0.0
		for k in range(pts.size() - 1):
			var a := at(0, pts[k].x, pts[k].y)
			var b := at(0, pts[k + 1].x, pts[k + 1].y)
			var L := a.distance_to(b)
			total += L
			for u in range(int(L / T)):
				var p := a.lerp(b, (u + 0.5) * T / L)
				add_static("vx_sm_rail", p, HALL_SLOT, (b - a).angle(), 0.0, -8600.0 + p.y)
			var side := (b - a).normalized().orthogonal()
			for u in range(1, int(L / (7.0 * T)) + 1):
				var p := a.lerp(b, minf(0.96, (u - 0.5) * 7.0 * T / L))
				for s in [-1.0, 1.0]:
					var q: Vector2 = p + side * s * 2.35 * T
					if not blocked(q, 14.0) and place_at(q) == "street":
						add_prop("vx_int_dp_column", q, HALL_SLOT, 0.0, Vector2(20, 14))
						lamp(q + Vector2(0, 14))
						if str(rs.get("dress", "")) == "banners" and u % 2 == 0:
							add_prop("vx_int_banner", q + Vector2(0, 9), ZONE_SLOT + 6)
				if absf(side.x) > 0.8:
					add_prop("vx_int_dp_festoon", p, HALL_SLOT, 0.0, Vector2.ZERO, 36.0, p.y + 0.5)
		var w := PackedVector2Array()
		for q in pts:
			w.append(at(0, q.x, q.y))
		trams.append({"pts": w, "len": total, "at": fposmod(line * 613.0, total), "dir": 1.0 if line % 2 == 0 else -1.0, "wait": 0.0, "dock": i})
		for e in [0, 1]:
			var sp: Vector2 = w[0] if e == 0 else w[w.size() - 1]
			stops.append({"p": sp, "line": line, "end": e})
		line += 1
	for i in range(plan.docks.size()):
		_gate(i)

func _dock_of(p: Vector2) -> int:
	var best := 0
	for i in range(plan.docks.size()):
		if Vector2(plan.docks[i][0], plan.docks[i][1]).distance_to(p) < Vector2(plan.docks[best][0], plan.docks[best][1]).distance_to(p):
			best = i
	return best

func _gate(i: int):
	var a := deg_to_rad(float(plan.docks[i][2]))
	var q := dock_point(i, 3.6)
	var p := at(0, q.x, q.y)
	var side := Vector2.from_angle(a).orthogonal()
	add_prop("vx_sm_gate", p, HALL_SLOT, wrapf(a - PI * 0.5, -PI * 0.5, PI * 0.5), Vector2.ZERO, 0.0)
	for s in [-1.0, 1.0]:
		solids.append(Rect2(p + side * s * 66.0 - Vector2(10, 10), Vector2(20, 20)))
		lamp(p + side * s * 40.0)
	var o := dock_point(i, 1.4)
	var op := at(0, o.x, o.y)
	glow(op, 90.0, Color(0.35, 0.85, 1.0, 0.4) if i == my_dock() else Color(1.0, 0.7, 0.3, 0.2))
	for s in [-0.8, 0.8]:
		add_spot("lift", op + side * s * T, a, 0)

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
	for z in range(Items.ZONES.size()):
		if zone_open(z):
			doors.append(shop_front(z))
	for y in range(1, gr.h - 1):
		for x in range(1, gr.w - 1):
			var k: String = gr.place(x, y)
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
			if blocked(p, 40.0) or doors.any(func(q): return p.distance_to(q) < 84.0):
				continue
			_thing(SCATTER[k][Vary.cell_hash(x, y, 93) % (SCATTER[k] as Array).size()], p)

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
			add_prop("vx_city_stall" if kind == "stall" else "vx_city_foodcart", p, ZONE_SLOT + int(p.x) % 6, 0.0, Vector2(44, 24))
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
			var q := Vector2(s[0] + SHOP_W * 0.5, s[1] + SHOP_D * 0.5)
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
	for e in [[fx, -1, 0], [1.0 - fx, 1, 0], [fy, 0, -1], [1.0 - fy, 0, 1]]:
		if float(e[0]) < 0.2 and gr.at(floori(q.x) + int(e[1]), floori(q.y) + int(e[2])) != Grid.VOID and gr.height(q + Vector2(e[1], e[2])) < z - 3.0:
			out = minf(out, float(e[0]) / 0.2)
	return z * out

func is_up(_p: Vector2) -> bool:
	return false

# -------------------------------------------------------------------- trams

func tram_at(tr: Dictionary, s: float) -> Array:
	var pts: PackedVector2Array = tr.pts
	for k in range(pts.size() - 1):
		var L := pts[k].distance_to(pts[k + 1])
		if s <= L or k == pts.size() - 2:
			return [pts[k].lerp(pts[k + 1], clampf(s / L, 0.0, 1.0)), (pts[k + 1] - pts[k]).angle()]
		s -= L
	return [pts[0], 0.0]

func _step_trams(dt: float):
	for i in range(trams.size()):
		var tr: Dictionary = trams[i]
		if i == riding:
			var to: float = 0.0 if ride_end == 0 else float(tr.len)
			var left := absf(to - float(tr.at))
			tr.at = move_toward(float(tr.at), to, minf(RIDE_SPEED, 60.0 + left * 2.2) * dt)
			player.p = tram_at(tr, float(tr.at))[0]
			player.moving = false
			if left < 1.0:
				_alight(tr)
			continue
		if float(tr.wait) > 0.0:
			tr.wait = float(tr.wait) - dt
			continue
		var here: Array = tram_at(tr, float(tr.at))
		var fwd := Vector2.from_angle(float(here[1])) * float(tr.dir)
		var d: Vector2 = (player.p as Vector2) - (here[0] as Vector2)
		if d.dot(fwd) > 0.0 and d.dot(fwd) < 110.0 and absf(d.dot(fwd.orthogonal())) < 26.0:
			continue          # it waits for you to step off the rails
		tr.at = float(tr.at) + float(tr.dir) * TRAM_SPEED * dt
		if float(tr.at) <= 0.0 or float(tr.at) >= float(tr.len):
			tr.at = clampf(float(tr.at), 0.0, float(tr.len))
			tr.dir = -float(tr.dir)
			tr.wait = TRAM_WAIT
		_make_way(here[0], fwd)

## People on the rails step aside.
func _make_way(p: Vector2, fwd: Vector2):
	if not visible_at(p, 90.0):
		return
	for n in crowd.floors[0]:
		var d: Vector2 = (n.p as Vector2) - p
		if absf(d.x) < 80.0 and absf(d.y) < 80.0 and d.dot(fwd) > -60.0 and d.dot(fwd) < 80.0:
			var s := d.dot(fwd.orthogonal())
			if absf(s) < 24.0:
				crowd._nudge(n, fwd.orthogonal() * (3.0 if s >= 0.0 else -3.0))

func ride_tram(line: int, from_end: int):
	var tr: Dictionary = trams[line]
	tr.at = 0.0 if from_end == 0 else float(tr.len)
	tr.wait = 0.0
	riding = line
	ride_end = 1 - from_end
	near = null
	if g.get("audio") != null:
		g.audio.play("tick", Vector2.ZERO)

func _alight(tr: Dictionary):
	var a := tram_at(tr, float(tr.at))
	riding = -1
	tr.wait = TRAM_WAIT
	tr.dir = 1.0 if ride_end == 0 else -1.0
	var side := Vector2.from_angle(float(a[1])).orthogonal()
	for s in [34.0, -34.0, 28.0, -28.0]:
		if not blocked((a[0] as Vector2) + side * s, 8.0):
			player.p = (a[0] as Vector2) + side * s
			break
	player.face = side.angle()
	if buddy != null and buddy.has_method("place_near"):
		buddy.place_near()

func walk(dt: float):
	if riding < 0:
		super(dt)

func _process(dt: float):
	if g != null and not leaving:
		_step_trams(dt)
	super(dt)

func blocked(p: Vector2, r: float) -> bool:
	if super(p, r):
		return true
	for tr in trams:
		if riding >= 0:
			break
		var a := tram_at(tr, float(tr.at))
		var d: Vector2 = p - (a[0] as Vector2)
		if absf(d.x) < 70.0 and absf(d.y) < 70.0 and r > 6.5:
			var f := Vector2.from_angle(float(a[1]))
			if absf(d.dot(f)) < 54.0 and absf(d.dot(f.orthogonal())) < 19.0:
				return absf(((player.p as Vector2) - (a[0] as Vector2)).dot(f.orthogonal())) >= 18.0
	return false

## Where you ride up the tower, on a station with Oruun homes in it.
func tower_door() -> Vector2:
	return at(0, tower.x, tower.y) + Vector2(0, 3.7 * T)

func setup(game, o := {}):
	super(game, o)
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
	if near == null and homes and (player.p as Vector2).distance_to(tower_door()) < 34.0:
		near = {"kind": "tram", "p": tower_door(), "up": true, "title": "TOWER LIFT", "what": "Up to the Oruun Quarter"}
	if near == null:
		for s in stops:
			if (player.p as Vector2).distance_to(s.p) < 46.0:
				var i: int = trams[int(s.line)].dock
				near = {"kind": "tram", "p": s.p, "line": s.line, "end": s.end, "title": "TRAM",
					"what": ("To the " + DOCK_NAMES[i].capitalize().to_lower()) if int(s.end) == 0 else "To the tower hall"}
	if near is Dictionary and str(near.get("kind", "")) == "lift" and int(near.get("to", 0)) == -1:
		near["title"] = DOCK_NAMES[my_dock()]
		near["what"] = "To your ship"
	var pl := place_at(player.p)
	if pl != "":
		place = pl

func interact():
	if near is Dictionary and near.get("up", false):
		if g.get("exchange") != null:
			leaving = g.exchange.to_concourse({"quarter": true, "zone": ""})
		return
	if near is Dictionary and str(near.get("kind", "")) == "tram":
		ride_tram(int(near.line), int(near.end))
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
	return at(f, tower.x, tower.y + 16.0)

func draw_more(v):
	marks.draw(v)
	for i in range(trams.size()):
		var a := tram_at(trams[i], float(trams[i].at))
		if visible_at(a[0], 90.0):
			v.put(sk("vx_sm_tram"), a[0], float(a[1]), 1.0, tint(HALL_SLOT), 2.0, (a[0] as Vector2).y + 16.0)
			v.add_light(a[0], 30.0, 90.0, lamp_col, 0.6)
