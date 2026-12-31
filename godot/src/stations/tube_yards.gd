extends RefCounted
## The streets among the houses by the tube (tube_deck.gd), which you see from
## the train: paving, lamps and green, the small places people use between the
## houses (a cafe, washing lines, a garden, a stall, a green, a yard to mend
## things in), and a few people in them. Where it all is comes from the plan
## (tube_plans.gd "yards", "street", "road", "walks"). Nobody can walk there, so
## its people are drawn by the clock and are not in the crowd.
## This is Kepler's; another station has a file of its own that extends it, with
## its own `floors`, `roofs`, `streets` and places (WHOSE, by the plan's "grown").

const Folk := preload("res://src/onfoot/folk.gd")
const Routines := preload("res://src/stations/routines.gd")
const Houses := preload("res://src/art/houses.gd")
const Vary := preload("res://src/art/vx_vary.gd")
const FLOOR := {"cafe": "tile", "washing": "stone", "garden": "stone", "stall": "tile", "green": "stone", "work": "decking"}
const MARKET := 26.0            # how far from a stop's area its night market goes, tiles
## Whose streets the plan's "grown" are.
const WHOSE := {"courts": "tube_courts", "hold": "tube_hold", "burrows": "tube_burrows",
	"terraces": "tube_terraces", "snug": "tube_snug", "claims": "tube_claims", "forge": "tube_forge", "broods": "tube_broods", "wards": "tube_wards"}
const PACE := 24.0              # how fast they stroll
const REST := 5.0               # and how long they stand at the end of it
const NEAR := Vector2(760, 520) # who is drawn, from the middle of the screen

## What the station flats have for a roof: its floor ("/x" a sloping one in that
## style's colours, or a tile), and what stands on it from west to east:
## [model, how far along]. The big ones only fit a wide house.
const ROOFS := [
	["/_gilt", []], ["vx_rf_tar", [["vx_rf_solar", 0.25], ["vx_rf_solar", 0.68]]], ["vx_rf_pave", [["vx_rf_garden", 0.28], ["vx_decor_tree_small", 0.62], ["vx_decor_flowers", 0.84]]],
	["/", []], ["vx_rf_metal", [["vx_rf_washing", 0.5]]], ["vx_rf_tar", [["vx_rf_tarp", 0.5]]], ["/_white", []], ["vx_rf_basalt", [["vx_rf_skylight", 0.32], ["vx_rf_dish", 0.8]]],
	["vx_sd_floor_stone", [["vx_rf_coop", 0.26], ["vx_rf_garden", 0.7]]], ["vx_rf_metal", [["vx_rf_tower", 0.3], ["vx_rf_solar", 0.74]]], ["/_clan", []]]
const BIG := ["vx_rf_solar", "vx_rf_tarp", "vx_rf_tower"]        # only on a wide house
const STREETS := {
	"garden": {"many": 9, "front": ["vx_decor_flowers", "vx_cd_planter", "vx_decor_bamboo", "vx_decor_palm", "vx_fl_tub", "vx_city_bench", "vx_decor_flowers"], "string": "vx_int_dp_festoon",
		"lamp": "vx_ob_lamppost", "tree": ["vx_cd_tree", "vx_cd_tree_v2", "vx_fl_birch"], "tub": ["vx_fl_pond", "vx_fl_tub", "vx_cd_planter"]},
	"market": {"neon": true, "busy": true, "many": 6, "front": ["vx_int_vending", "vx_cd_sign_bowl", "vx_cd_steamer", "vx_cd_booth", "vx_cd_sign_cup", "vx_cd_pole", "vx_cd_sign_planet", "vx_city_foodcart", "vx_city_vent"], "string": "vx_cd_festoon",
		"lamp": "vx_city_neonpost", "tree": ["vx_city_glowtree", "vx_cd_tree_v2", "vx_city_sign_v"], "tub": ["vx_int_holo_globe", "vx_cd_planter", "vx_cd_spec"]}}
const NEON := [Color(1.0, 0.35, 0.7), Color(0.3, 0.85, 1.0), Color(1.0, 0.65, 0.25), Color(0.6, 0.45, 1.0)]

var floors := FLOOR              # what a place is laid with
var roofs := ROOFS
var streets := STREETS
## What stands close by the rails, by turns, and the light round it.
var posts := [["vx_city_sign_v", Color(1.0, 0.3, 0.75)], ["vx_city_neonpost", Color(0.25, 0.85, 1.0)], ["vx_city_glowtree", Color(0.6, 0.45, 1.0)], ["vx_city_sign_v", Color(0.35, 1.0, 0.75)]]
var between := "garden"          # the streets far from any stop
var last_roof := -1
var room
var T := 24.0
var doors := {}                 # Vector2i(x, y of the street side) -> true: a house's wall is there
var folk: Array = []            # {who, p, face, act, legs}, and {to} for who walks

func _init(r):
	room = r
	T = r.T
	for b in room.plan.blocks:
		if int(b[4]) > 0:
			for x in range(int(b[2])):
				doors[Vector2i(b[0] + x, b[1] + b[3])] = true

static func of(r):
	return load("res://src/stations/%s.gd" % WHOSE.get(str(r.plan.get("grown", "")), "tube_yards")).new(r)

## A night market round the stops, garden lanes on the way between them; or
## what the plan's "quarters" make of each stop, and `between` elsewhere.
func look(x: float, y: float) -> String:
	for i in range(room.plan.areas.size()):
		var a: Array = room.plan.areas[i]
		if Rect2(a[0], a[1], a[2], a[3]).grow(MARKET).has_point(Vector2(x, y)):
			return room.plan.quarters[i] if room.plan.has("quarters") else "market"
	return between

## The houses among them (houses.gd).
func homes():
	return Houses.deal(str(room.plan.look), int(room.plan.seed))

## Never the one next door has.
func roof(foot: Vector2, w: int, deep: int, top: float):
	var k := Vary.cell_hash(int(foot.x / T), int(foot.y / T), 29) % roofs.size()
	while k == last_roof or w < 5 and (roofs[k][1] as Array).any(func(q): return q[0] in BIG):
		k = (k + 1) % roofs.size()
	last_roof = k
	var r: Array = roofs[k]
	if str(r[0]).begins_with("/"):
		_sheet(foot, w, deep, top, true, str(r[0]).substr(1))
		return
	_sheet(foot, w, deep, top, false)
	for y in range(deep):
		for x in range(w):
			room.add_static(r[0], foot + Vector2(x + 0.5, y + 0.5 - deep) * T, room.HALL_SLOT, 0.0, top + 1.5, -4998.0 + foot.y + y * 0.1)
	for q in r[1]:
		var p := foot + Vector2(w * T * float(q[1]), -T * (deep * 0.5 - 0.1))
		room.add_prop(q[0], p, room.HALL_SLOT, 0.0, Vector2.ZERO, top + 3.0)

## The sheet of a roof with its edge: sloping to its sides in a style's colours
## ("_gilt", "" for the station's own), or bare with a low lip.
func _sheet(foot: Vector2, w: int, deep: int, top: float, slope: bool, sheet := ""):
	var slot: int = room.HALL_SLOT
	for y in range(deep):
		for x in range(w):
			var p := foot + Vector2(x + 0.5, y + 0.5 - deep) * T
			var order := -4999.0 + foot.y + y * 0.1
			var side := -1 if x == 0 else (1 if x == w - 1 else 0)
			var end := -1 if y == 0 else (1 if y == deep - 1 else 0)
			if slope and side != 0 and end != 0:
				room.add_static("vx_sm_eavecorner" + sheet, p, slot, {Vector2i(-1, 1): 0.0, Vector2i(-1, -1): PI * 0.5, Vector2i(1, -1): PI, Vector2i(1, 1): -PI * 0.5}[Vector2i(side, end)], top, order)
			elif slope and (side != 0 or end != 0):
				room.add_static("vx_sm_eave" + sheet, p, slot, 0.0 if end > 0 else (PI if end < 0 else -side * PI * 0.5), top, order)
			elif slope:
				# one thing to a roof, in the same place on every one
				var kit := "_v%d" % (2 + Vary.cell_hash(int(foot.x / T), int(foot.y / T), 23) % 4) if x == w / 2 and y == (deep - 1) / 2 else ""
				room.add_static("vx_sm_top" + kit + sheet, p, slot, 0.0, top + 6.75, order)
	if slope:
		return
	for y in range(deep):
		for e in [0, 1]:
			room.add_static("vx_sm_lip", foot + Vector2(2.0 if e == 0 else w * T - 2.0, (y + 0.5 - deep) * T), slot, PI * 0.5 if e == 0 else -PI * 0.5, top + 3.0, -4993.0 + foot.y)
	for x in range(w):
		room.add_static("vx_sm_lip", foot + Vector2((x + 0.5) * T, -1.0), slot, 0.0, top + 3.0, -4990.0 + foot.y)
		room.add_static("vx_sm_lip", foot + Vector2((x + 0.5) * T, 2.0 - deep * T), slot, PI, top + 3.0, -4999.0 + foot.y + 0.05)

func build():
	for q in room.plan.road:
		var kind := look(q[0] + q[2] * 0.5, q[1])
		for i in range(int(q[2])):
			for j in range(2):
				_pave(kind, q[0] + i, q[1] + j)
		_front(q, kind)
	for q in room.plan.street:
		var p: Vector2 = room.at(0, q[0], q[1])
		var h := Vary.cell_hash(q[0], q[1], 13)
		var kind := int(q[2])
		var st: Dictionary = streets[look(q[0], q[1])]
		_put([st.lamp, st.tub[h % 3], st.tree[h % 3], st.tub[(h / 3) % 3], "vx_city_bench"][kind], p)
		if kind == 0:
			room.lamp(p + Vector2(0, 14))
			if st.has("neon"):
				room.glow(p, 100.0, Color(NEON[h % 4], 0.2))
		elif kind == 4 and int(q[0]) % 2 == 0:
			_who("town", p + Vector2(6, 1), PI * 0.5, "sit", int(q[0]) * 11 + int(q[1]), "sit")
	for q in room.plan.yards:
		for y in range(int(q[4])):
			for x in range(int(q[3])):
				_tile(floors[q[0]], q[1] + x, q[2] + y)
		var foot: Vector2 = room.at(0, q[1] + q[3] * 0.5, q[2] + q[4])       # the middle of its street side
		room.lamp(foot - Vector2(0, 50))
		call("_" + str(q[0]), foot, q[3] * T * 0.5, folk.size() * 31 + int(q[1]))
	for q in room.plan.walks:
		var a: Vector2 = room.at(0, q[0], q[2] - 0.7)
		_who("town", a, 0.0, "", int(q[0]) * 7 + int(q[2]) * 13)
		folk[-1]["to"] = room.at(0, q[1], q[2] - 0.7)
		if streets[look((q[0] + q[1]) * 0.5, q[2])].has("busy"):           # company, and somebody the other way
			_who("town", room.at(0, q[1], q[2] - 1.1), PI, "", int(q[0]) * 5 + int(q[2]) * 3)
			folk[-1]["to"] = room.at(0, q[0], q[2] - 1.1)

## Slabs the size of the path's own; here and there something grows between them.
func ground(x: int, y: int) -> String:
	var k := Vary.cell_hash(x, y, 8) % 40
	return "vx_rf_pave" + ("_v2" if k == 0 else "_v3" if k < 4 else "")

func _pave(kind: String, x: int, y: int):
	if kind == "market":
		_lay("vx_rf_basalt" + ["", "", "", "_v2", "_v3"][Vary.cell_hash(x, y, 5) % 5], x, y)
	else:
		_tile("tile", x, y)

## What people have put out before their doors, and strings of light over the way.
func _front(q: Array, kind: String):
	var st: Dictionary = streets[kind]
	var x := 1.0
	var n := int(q[0]) + int(q[1])
	var posts: Array = room.plan.street.filter(func(s): return int(s[2]) == 0 and s[1] == q[1])
	while x < float(q[2]) - 1.0:
		if posts.any(func(s): return absf(s[0] - q[0] - x) < 1.6):       # a lamp has the spot
			x += 1.5
			continue
		var h := Vary.cell_hash(int(q[0]) + int(x), q[1], 19)
		if h % 5 < 3:
			var nm: String = st.front[(n + h / 7) % st.front.size()]
			var p: Vector2 = room.at(0, q[0] + x, q[1] - 0.35)
			var hung := nm.begins_with("vx_cd_sign")
			if hung and not (doors.has(Vector2i(q[0] + int(x) - 1, q[1] - 1)) and doors.has(Vector2i(q[0] + int(x) + 1, q[1] - 1))):
				nm = "vx_cd_planter"           # a sign needs a wall to hang on
				hung = false
			room.add_prop(nm, p - Vector2(0, 6 if hung else 0), room.ZONE_SLOT + h % 6, 0.0, Vector2.ZERO, 26.0 if hung else 0.0)
			if st.has("neon"):
				room.glow(p + Vector2(0, 12), 70.0, Color(NEON[h % 4], 0.15))
		n += 1
		x += 2.5 + float(h % 4)
	var many := int(q[2]) / int(st.many)
	for i in range(many):
		var p: Vector2 = room.at(0, q[0] + (i + 0.5) * q[2] / float(many), q[1] + 1.2)
		room.add_prop(st.string, p, room.HALL_SLOT, 0.0, Vector2.ZERO, 34.0, p.y + 20.0)
		if i % 2:
			room.lamp(p)

func _tile(kind: String, x: int, y: int):
	_lay("vx_sd_floor_" + kind + ("_v2" if posmod(x * 7 + y * 5, 3) == 0 else ""), x, y)

func _lay(nm: String, x: int, y: int):
	room.add_static(nm, room.at(0, x + 0.5, y + 0.5), room.HALL_SLOT, 0.0, 0.0, -9700.0 + y * T)

func _put(nm: String, p: Vector2, ang := 0.0, slot := -1):
	room.add_prop(nm, p, room.HALL_SLOT if slot < 0 else slot, ang, Vector2.ZERO, 0.0)

func _who(job: String, p: Vector2, face: float, act: String, seed_: int, legs := ""):
	folk.append({"who": Folk.child(seed_, seed_ % 3) if job == "kid" else Folk.make(job, seed_), "p": p, "face": face, "act": act, "legs": legs})

# ------------------------------------------------------------------ places

## Tables under a string of lamps, before a counter.
func _cafe(p: Vector2, half: float, k: int):
	_put("vx_cd_stall", p + Vector2(-half + 42, -74))
	_put("vx_ob_lampstring", p + Vector2(18, -92))
	for i in range(3):
		var q := p + Vector2([-52, 2, 54][i], [-22, -36, -20][i])
		_put("vx_decor_table_round", q)
		for s in [-1.0, 1.0]:
			_put("vx_decor_chair_cafe", q + Vector2(s * 15.0, 0), 0.0 if s < 0.0 else PI)
			if (k + i * 2 + int(s)) % 3 != 0:
				_who("town", q + Vector2(s * 14.0, 0.5), 0.0 if s < 0.0 else PI, "eat", k + i * 5 + int(s), "sit")
	_who("chef", p + Vector2(half - 22, -58), PI * 0.5, "watch", k)

func _washing(p: Vector2, half: float, k: int):
	_put("vx_ob_clothline_%d" % (k % 2), p + Vector2(-4, -88))
	_put("vx_ob_clothline_%d" % ((k + 1) % 2), p + Vector2(6, -38))
	_put("vx_fl_tub", p + Vector2(-half + 16, -14))
	_who("town", p + Vector2(20, -24), -PI * 0.5, "work", k)

## Beds in rows, and whoever minds them.
func _garden(p: Vector2, half: float, k: int):
	for y in [-92, -56, -20]:
		for x in [-0.5, 0.5]:
			_put("vx_int_dp_trough", p + Vector2(x * half * 1.02, y))
	_put("vx_decor_tree_small", p + Vector2(half - 10, -104))
	_who("overalls", p + Vector2(-26, -38), -PI * 0.5, "work", k)
	if k % 2:
		_who("town", p + Vector2(22, -40), PI * 0.8, "talk", k + 1)

func _stall(p: Vector2, half: float, k: int):
	_put("vx_city_stall", p + Vector2(-34, -60), 0.0, room.ZONE_SLOT + k % 6)
	_put("vx_city_foodcart", p + Vector2(36, -66), 0.0, room.ZONE_SLOT + (k + 2) % 6)
	_put("vx_cd_trolley", p + Vector2(half - 16, -20))
	_who("vendor", p + Vector2(-2, -58), PI * 0.5, "serve", k)
	_who("town", p + Vector2(-38, -30), -PI * 0.5, "browse", k + 1)
	_who("town", p + Vector2(34, -34), -PI * 0.5, "queue", k + 2)

## A tree to sit under.
func _green(p: Vector2, _half: float, k: int):
	_put("vx_city_fountain" if k % 2 else "vx_decor_tree_big", p + Vector2(0, -78))
	_put("vx_city_bench", p + Vector2(-42, -24))
	_put("vx_fl_tub", p + Vector2(54, -92))
	_who("town", p + Vector2(-48, -23), PI * 0.5, "sit", k, "sit")
	if k % 3:
		_who("town", p + Vector2(-34, -23), PI * 0.5, "sit", k + 1, "sit")
	for i in range(2):
		_who("kid", p + Vector2(30 + i * 20, -22), PI * i, "talk", k + i)

func _work(p: Vector2, half: float, k: int):
	_put("vx_ob_barrels_0", p + Vector2(-half + 36, -86))
	_put("vx_ob_barrow_0", p + Vector2(half - 32, -28))
	_put("vx_cd_trolley", p + Vector2(half - 28, -90))
	_who("engineer", p + Vector2(4, -56), -PI * 0.2, "work", k)
	_who("dockhand", p + Vector2(-34, -30), 0.0, "talk", k + 1)

# ------------------------------------------------------------------- drawing

func draw(v):
	var t: float = room.t
	var late: bool = room.day != null and Routines.night(room.day.hour()) > 0.5
	for i in range(folk.size()):
		var n: Dictionary = folk[i]
		if late and i % 3:                  # most are in bed
			continue
		var p: Vector2 = n.p
		if absf(p.y - room.cam.y) > NEAR.y or absf(p.x - room.cam.x) > NEAR.x and not n.has("to"):
			continue
		var face: float = n.face
		var gone := 0.0
		var going := false
		if n.has("to"):
			var L: float = (n.to as Vector2).distance_to(p)
			var leg := L / PACE + REST
			var u := fmod(t + float(n.who.seed % 997), leg * 2.0)
			var back := u >= leg
			gone = minf(fmod(u, leg) * PACE, L)
			going = gone < L
			p = (n.to as Vector2).move_toward(p, gone) if back else p.move_toward(n.to, gone)
			face = (float(n.face) + (PI if back else 0.0)) if going else PI * 0.5
			if absf(p.x - room.cam.x) > NEAR.x:
				continue
		_person(v, n, p, face, gone, going, "" if going else Folk.doing(n.who, str(n.act) if n.act != "" else "idle", t), 0.0 if going else Folk.glance(n.who, t))

func _person(v, n: Dictionary, p: Vector2, face: float, gone: float, going: bool, arms: String, turn: float):
	Folk.draw(v, n.who, p, face, float(n.get("z", 0.0)), p.y, gone, going, arms, n.legs, turn)
