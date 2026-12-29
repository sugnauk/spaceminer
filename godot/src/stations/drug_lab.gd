extends "res://src/stations/pallet_job.gd"
## A rival crew's drug lab, taken apart room by room (scene mode "druglab"; the
## black market's "Hit the lab", careers/blackmarket.gd). m.lab says which:
##
##   tunnels   moss round a mother plant, in an old mine
##   farm      moss on racks, in the hold of a dead freighter
##   kitchen   star-salt, in a bunker: refined in one hall, packed in the next
##   works     burnrush, in an engine hall: tins, presses and a crucible
##
## Six rooms each, drawn by hand (LABS): the way in, three or so that make
## something, the guards' room with the key in it, and behind the locked door the
## bosses, on their couches with something lit. Nothing is made in their room.
##
##   the bosses    one with a name bar, two to four beside them. They get up when
##                 they see you. Nobody in there hears the rest of the place
##   the way back  with the bosses down your robots can come in (lock_on), more of
##                 the crew turn up at the door, and each room that makes something
##                 has a spot to set it alight from. A room burns down BURN_T s
##                 after it is lit, and what your robots haven't fetched with it.
##                 With all of them lit the job is done
##   prisoners     locked in a cage: open it and they walk out, FREE_PAY more pay
##   the workers   run for the door once it burns
##
## Models: art/voxel/pipeline/lab_rooms.py (vx_lab_*).

const FoeLife := preload("res://src/onfoot/foe_life.gd")
const KEY_T := 1.2
const DOOR_T := 1.0
const LIGHT_T := 2.4
const CAGE_T := 2.0
const BURN_T := 45.0
const OUT_HERE := 4             # guards who always walk their rounds
const FREE_PAY := 0.15
const MORE_T := 14.0             # s from the last boss to the first of the others
const HEAT_R := 20.0
const GLOWS := 6
const HEAT := 7.0                # health a second, standing in it
const HEADS := ["bandana0", "bandana1", "bandana2", "beanie1", "goggle3", "stetson0", "stetson1", "3", "9", "14", "22", "27", "31"]
const DRESS := [["coat", 7], ["bomber", 9], ["jacket", 13], ["coat", 3], ["bomber", 4]]
const GUNS := ["smg", "shotgun", "rifle", "pistol", "carbine"]
const BOSSES := ["Papa Verdigris", "Old Sallow", "Madam Quill", "The Apothecary", "Dorn Kessler", "Auntie Rue", "Slim Tamarind", "Big Osric"]
const UV := Color(0.78, 0.36, 1.0)
const PINK := Color(1.0, 0.38, 0.75)
const ICE := Color(0.5, 0.86, 1.0)
const LIME := Color(0.4, 1.0, 0.6)
const MELT := Color(1.0, 0.6, 0.2)
const WARM := Color(1.0, 0.75, 0.46)
const WHITE := Color(0.88, 0.95, 1.0)

## plan      as after_hours.gd PLANS; the last room is the bosses', the one before
##           has the key. What is in a room is its number
## burn      the rooms that make something: [room, where you light it, where it burns]
## door      the bosses' door [x, y, standing sideways in a passage]
## lounge    [x, y] of the middle of the couch, how many sit there, couch, rug,
##           hookahs, what is on the table, the wall
const LABS := {
	"tunnels": {"site": "The old mine", "goods": "driftmoss", "called": "picker", "wall": "rock", "floor": "rock", "door": [51.5, 26.6, false], "enter": [11.6, 31.4], "gate": "vx_dw_gate", "key": [56.9, 33.4],
		"plan": {"body": [1, 3, 59, 42], "cut": 0, "open": [], "service": [5, 34],
			"rooms": [["The mine mouth", "cut", 3, 30, 11, 9, "rock", "0", 1], ["The cart tunnel", "cut", 18, 32, 24, 7, "rock", "1", 2], ["The mother's cavern", "oct", 18, 11, 24, 16, "rock", "2", 3],
				["The drying gallery", "cut", 3, 11, 11, 14, "plank", "3", 1], ["The bunk room", "cut", 46, 29, 12, 10, "plank", "guard", 2], ["The bosses' den", "cut", 45, 6, 13, 16, "boards", "prize", 2]],
			"ways": [[14, 33, 4, 3, []], [28, 27, 4, 5, []], [14, 16, 4, 3, []], [42, 33, 4, 3, []], [50, 22, 3, 7, []], [6, 25, 3, 5, []]]},
		"burn": [[2, [30.0, 22.8], [[30.0, 20.4], [20.4, 15.4], [35.8, 15.4], [24.4, 22.0], [39.4, 24.6], [35.6, 22.0], [20.4, 24.6], [39.6, 12.6]]], [3, [10.4, 23.6], [[6.0, 13.8], [10.6, 16.4], [6.0, 19.2], [10.6, 21.8], [8.4, 13.6]]]],
		"stacks": [[28.4, 12.7], [30.4, 12.7], [32.3, 12.7], [35.2, 33.7], [33.4, 33.7], [4.6, 23.6], [30.0, 25.4], [12.8, 12.8]],
		"staff": [[2, 22.6, 16.8, "overalls", -PI * 0.5, false], [2, 36.6, 16.8, "dockhand", -PI * 0.5, false], [2, 22.4, 23.3, "overalls", -PI * 0.5, false], [2, 38.0, 23.3, "dockhand", -PI * 0.5, false], [3, 8.4, 17.6, "overalls", PI, false]],
		"lounge": [51.5, 7.7, 3, "vel", "red", ["green", "green"], "moss", "leaf"], "cages": [[38.2, 34.2]], "hounds": [[25.0, 35.0], [48.2, 17.5]]},
	"farm": {"site": "The dead freighter", "goods": "driftmoss", "called": "trimmer", "wall": "hull", "floor": "hull", "door": [46.5, 22.9, false], "enter": [7.0, 17.4], "gate": "vx_cav_dock", "key": [43.4, 35.8],
		"plan": {"body": [1, 2, 58, 37], "cut": 0, "open": [], "service": [5, 20],
			"rooms": [["The broken airlock", "", 3, 16, 8, 9, "deck", "0", 1], ["The upper racks", "", 13, 4, 24, 10, "deck", "1", 2], ["The lower racks", "", 13, 26, 24, 11, "deck", "2", 2],
				["The trimming hall", "", 13, 17, 24, 6, "white", "3", 1], ["The tank room", "", 41, 24, 11, 13, "deck", "guard", 2], ["The bridge", "", 41, 5, 16, 14, "boards", "prize", 2]],
			"ways": [[11, 19, 2, 3, []], [16, 14, 3, 3, []], [30, 14, 3, 3, []], [16, 23, 3, 3, []], [30, 23, 3, 3, []], [37, 29, 4, 3, []], [45, 19, 3, 5, []]]},
		"burn": [[1, [24.9, 11.4], [[17.0, 5.8], [25.0, 9.6], [33.0, 5.8], [17.0, 9.6], [33.0, 9.6], [25.0, 5.8]]], [3, [25.0, 21.8], [[21.6, 20.4], [28.4, 20.4], [35.2, 19.0]]], [2, [24.9, 35.2], [[17.0, 30.0], [25.0, 33.4], [33.0, 30.0], [17.0, 33.4], [25.0, 30.0]]]],
		"stacks": [[21.0, 12.7], [23.0, 12.7], [27.0, 12.7], [35.4, 12.7], [14.6, 35.9], [16.6, 35.9], [18.6, 35.9], [21.0, 35.9], [29.0, 35.9]],
		"staff": [[3, 19.4, 21.2, "medic", -PI * 0.5, false], [3, 21.2, 21.2, "overalls", -PI * 0.5, false], [3, 23.0, 21.2, "medic", -PI * 0.5, false], [3, 27.2, 21.2, "overalls", -PI * 0.5, false], [3, 29.8, 21.2, "medic", -PI * 0.5, false], [1, 21.2, 7.6, "overalls", PI, false], [2, 29.0, 31.4, "overalls", 0.0, false]],
		"lounge": [49.0, 7.3, 4, "vel", "vel", ["pink", "green"], "moss", "window"], "cages": [[35.0, 35.4]], "hounds": [[18.0, 21.8], [53.6, 15.0]]},
	"kitchen": {"site": "The dry bunker", "goods": "starsalt", "called": "cook", "wall": "clean", "floor": "clean", "door": [42.6, 22.5, true], "enter": [13.0, 29.4], "gate": "vx_cav_dock", "key": [56.7, 20.4],
		"plan": {"body": [1, 0, 59, 40], "cut": 0, "open": [], "service": [5, 33],
			"rooms": [["The loading dock", "", 3, 28, 13, 10, "deck", "0", 2], ["The raw store", "", 3, 14, 12, 11, "deck", "1", 1], ["The refinery", "", 3, 2, 25, 9, "deck", "2", 1],
				["The packing hall", "", 32, 2, 26, 12, "white", "3", 2], ["The guards' room", "", 45, 17, 13, 8, "deck", "guard", 2], ["The bosses' lounge", "", 21, 20, 19, 17, "boards", "prize", 3]],
			"ways": [[6, 25, 3, 3, []], [6, 11, 3, 3, []], [28, 5, 4, 3, []], [50, 14, 3, 3, []], [40, 21, 5, 3, []]]},
		"burn": [[2, [11.0, 8.3], [[12.6, 6.4], [17.4, 4.4], [7.6, 4.4], [17.6, 7.4], [24.0, 10.0], [23.4, 4.0], [19.0, 10.0]]], [3, [39.6, 7.0], [[43.0, 6.0], [49.6, 8.8], [43.4, 11.6], [36.0, 3.6], [49.6, 6.0], [53.0, 3.6]]]],
		"stacks": [[33.4, 12.6], [35.5, 12.6], [56.6, 6.4], [56.6, 9.0], [56.6, 11.6], [4.8, 36.6], [6.9, 36.6], [9.0, 36.6]],
		"staff": [[2, 6.4, 6.8, "medic", -PI * 0.5, false], [2, 15.0, 7.4, "overalls", -PI * 0.5, false], [2, 20.4, 5.0, "medic", -PI * 0.5, false], [2, 22.6, 7.9, "medic", PI * 0.5, false],
			[3, 41.4, 6.9, "medic", -PI * 0.5, false], [3, 43.4, 6.9, "overalls", -PI * 0.5, false], [3, 48.0, 6.9, "medic", -PI * 0.5, false], [3, 51.0, 6.9, "medic", -PI * 0.5, false], [3, 42.4, 9.8, "medic", -PI * 0.5, false],
			[3, 44.8, 9.8, "medic", -PI * 0.5, false], [3, 49.4, 9.8, "overalls", -PI * 0.5, false], [3, 41.0, 12.5, "medic", -PI * 0.5, false], [3, 45.6, 12.5, "medic", -PI * 0.5, false]],
		"lounge": [30.5, 21.7, 5, "ivory", "red", ["blue", "blue"], "salt", "guns"], "cages": [[12.8, 16.4]], "hounds": [[8.0, 21.4], [24.4, 32.4]]},
	"works": {"site": "The engine hall", "goods": "burnrush", "called": "presser", "wall": "works", "floor": "works", "door": [49.5, 22.4, false], "enter": [30.0, 33.4], "gate": "vx_cav_dock", "key": [55.6, 27.6],
		"plan": {"body": [1, 1, 58, 40], "cut": 0, "open": [], "service": [25, 35],
			"rooms": [["The ash yard", "", 23, 32, 15, 8, "deck", "0", 1], ["The press hall", "", 3, 23, 16, 15, "deck", "1", 2], ["The tin line", "", 3, 3, 17, 16, "deck", "2", 2],
				["The crucible hall", "", 23, 6, 16, 20, "deck", "3", 3], ["The guards' cabin", "", 43, 23, 14, 13, "deck", "guard", 2], ["The bosses' gantry", "", 43, 3, 14, 16, "boards", "prize", 2]],
			"ways": [[19, 34, 4, 3, []], [8, 19, 3, 4, []], [20, 11, 3, 3, []], [39, 23, 4, 3, []], [48, 19, 3, 4, []]]},
		"burn": [[3, [31.0, 19.6], [[31.0, 18.0], [26.6, 9.4], [27.4, 14.6], [34.6, 14.6], [36.6, 21.6]]], [2, [11.0, 10.4], [[7.0, 7.0], [14.0, 7.0], [7.0, 15.2], [14.0, 15.2], [10.6, 7.0]]], [1, [10.4, 28.8], [[5.4, 26.2], [13.2, 26.2], [16.9, 26.2], [5.6, 31.2], [15.4, 32.0]]]],
		"stacks": [[5.0, 36.4], [7.1, 36.4], [9.2, 36.4], [11.3, 36.4], [25.4, 38.4], [27.5, 38.4], [4.8, 10.6], [36.8, 8.0]],
		"staff": [[1, 5.4, 27.3, "dockhand", -PI * 0.5, false], [1, 13.2, 27.3, "overalls", -PI * 0.5, false], [1, 16.9, 27.3, "dockhand", -PI * 0.5, false], [2, 5.6, 7.8, "overalls", -PI * 0.5, false], [2, 10.4, 7.8, "dockhand", -PI * 0.5, false],
			[2, 16.0, 7.8, "overalls", -PI * 0.5, false], [2, 10.6, 16.0, "dockhand", -PI * 0.5, false], [2, 16.2, 16.0, "overalls", -PI * 0.5, false], [3, 25.0, 11.2, "overalls", -PI * 0.5, false]],
		"lounge": [50.0, 4.7, 4, "ochre", "red", ["amber", "pink"], "tins", "skull"], "cages": [[54.4, 34.0]], "hounds": [[33.0, 23.4], [46.0, 15.0]]},
}

## They sit until they know about you; behind the shut door they know nothing.
class LabLife extends FoeLife:
	func first(e: Dictionary, dt: float) -> bool:
		if s.shut_off(int(e.room)) and not e.has("dog"):
			e.state = "patrol"
			e.moving = false
			return e.has("street")
		return super(e, dt)

	func draw(v, e: Dictionary, tn: Color, z: float) -> bool:
		if not e.has("street"):
			return super(v, e, tn, z)
		s.draw_boss(v, e, z)
		return true

var lab := {}
var key := false
var open := false
var door_box := Rect2()
var glow := {}                   # lamps' number: [colour, how bright, how far]
var fires: Array = []            # {room, p, at, t0}: what burns
var lit := {}                    # room: when it was set alight
var gone := {}                   # rooms burned down
var cages: Array = []            # {p, who, open, walker}
var mess: Array = []             # the guards' table and their stove
var watch := ""                  # late: half of the off-duty ones are asleep
var tubes: Array = []            # what glows by itself: [p, lift, r, colour, k]

func plan_of() -> Dictionary:
	return lab.plan

## Low things of the sort the place was before they moved in.
func low_kit() -> Dictionary:
	return {"look": {"rock": "cave", "hull": "derelict", "clean": "bunker", "works": "outpost"}.get(str(lab.wall), "store"), "per": 90, "door": "hut" if str(lab.wall) == "rock" else "steel"}

func staff_of() -> Array:
	return lab.staff

func stack_at() -> Array:
	return lab.stacks.map(func(q): return Vector2(q[0], q[1]))

func called(_s: Dictionary) -> String:
	return str(lab.called)

# -------------------------------------------------------------------- build

func generate():
	lab = LABS.get(str(mission.get("lab", "tunnels")), LABS.tunnels)
	mission.seed = int(mission.seed) / 2 * 2         # drawn one way round
	super()
	lock_on = false
	start_room = 0
	objective = {"kind": "warbase", "p": prize_p, "done": false, "taken": false}
	life = LabLife.new(self, int(mission.seed))
	_bosses()
	_off_duty()
	for q in lab.hounds:
		var h: Dictionary = life.hound(Vector2(q[0], q[1]) * T, null)
		h.room = _room_at(h.p)

## Nobody films the bosses.
func setup(game, o := {}):
	super(game, o)
	if not sec.is_empty():
		sec.cams = sec.cams.filter(func(c): return _room_at((c.p as Vector2) + Vector2(0, 14)) != goal_room)

func _room_at(p: Vector2) -> int:
	for i in range(rooms.size()):
		if Rect2(rooms[i]).has_point(p / T):
			return i
	return 0

## No wall is a row of square blocks: long panels under one coloured edge, or
## boulders that lap over each other. Behind them there is nothing to see.
func _wall_art():
	var edges := {}                       # [side, tall, low or on a face] -> the tiles that have one
	for q: Vector2i in mass:
		if not _round(q):
			continue
		var hides: bool = _open(q + Vector2i(0, -1)) or _open(q + Vector2i(0, -2))
		if str(lab.wall) == "rock":
			_crags(q, hides)
		else:
			_panels(q, hides, edges)
	for k in edges:
		_girders(k[0], k[1], edges[k])

func _open(q: Vector2i) -> bool:
	return not mass.has(q) and gr.at(q.x, q.y) != Grid.VOID

## Floor on any side of it, or at a corner.
func _round(q: Vector2i) -> bool:
	for y in range(-1, 2):
		for x in range(-1, 2):
			if _open(q + Vector2i(x, y)):
				return true
	return false

func _panels(q: Vector2i, hides: bool, edges: Dictionary):
	var c := (Vector2(q) + Vector2(0.5, 0.5)) * T
	var how := "_low" if hides else ""
	if _open(q + Vector2i(0, 1)) and not hides:
		props.append(["vx_lab_face_%s_%d" % [lab.wall, posmod(q.x, 3)], c, 0.0, RUST_SLOT, 0.0, c.y + T * 0.4])
	for d in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]:
		if _open(q + d):
			edges.get_or_add([d, how], {})[q] = true
	for d in [Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
		if _open(q + d) and not _open(q + Vector2i(d.x, 0)) and not _open(q + Vector2i(0, d.y)):
			var p := c + Vector2(d) * 7.5
			props.append(["vx_lab_beam_%s_c%s" % [lab.wall, how], p, 0.0, RUST_SLOT, 0.0, p.y + 4.6])

## One side of the walls, in as few lengths as will do.
func _girders(d: Vector2i, how: String, at: Dictionary):
	var along := Vector2i(1, 0) if d.x == 0 else Vector2i(0, 1)
	for q: Vector2i in at:
		if at.has(q - along):
			continue
		var n := 0
		while at.has(q + along * n):
			n += 1
		var i := 0
		while i < n:
			var w := 4 if n - i >= 4 else 2 if n - i >= 2 else 1
			var p := (Vector2(q) + Vector2(0.5, 0.5) + Vector2(along) * (i + (w - 1) * 0.5)) * T + Vector2(d) * 7.5
			var nm := "vx_lab_beam_%s_" % str(lab.wall) + ("h%d" % w if d.x == 0 else "v%d%s" % [w, how])
			props.append([nm, p, 0.0, RUST_SLOT, WALL_HI - 9.0 if d.x == 0 and how == "" else 0.0, p.y + (4.6 if d.x == 0 else w * T * 0.5 + 0.1)])
			i += w

## Pushed back a little into the wall, and never in a straight line.
func _crags(q: Vector2i, hides: bool):
	var h := absi(hash(q))
	var c := (Vector2(q) + Vector2(0.5, 0.5)) * T + Vector2(h % 7 - 3, h / 7 % 5 - 2)
	var kind := "low_" if hides else "" if _open(q + Vector2i(0, 1)) else "side_"
	props.append(["vx_lab_crag_%s%d" % [kind, h / 35 % 4], c - Vector2(0, 3), 0.0, RUST_SLOT, 0.0, (q.y + 0.9) * T + float(h % 5) * 0.1])

func lay_floors(_kinds: Dictionary):
	for q: Vector2i in tiles:
		var nm: String = gr.model(q.x, q.y)
		var k := absi(hash(q)) % 2 if str(lab.floor) == "rock" else (q.x + q.y) % 2
		match nm:
			"plank":
				nm = "vx_dw_plank"
			"boards":
				nm = "vx_lab_boards"
			"white":
				nm = "vx_lab_floor_white_%d" % k
			_:
				nm = "vx_dw_rock" if str(lab.floor) == "rock" else "vx_lab_floor_%s_%d" % [lab.floor, k]
		statics.append([nm, (Vector2(q) + Vector2(0.5, 0.5)) * T, 0.0, RUST_SLOT, -1.5, -10000.0 + q.y * T])

func _ways():
	shut_way = {"k": "in", "p": Vector2(lab.enter[0], lab.enter[1]) * T, "name": "the way you came in", "go": "Leave", "model": str(lab.gate)}
	way_out = [shut_way]
	exit_p = shut_way.p
	player.p = exit_p + Vector2(0, 26)
	player.face = PI * 0.5

func dock() -> Dictionary:
	return way_out[0]

## A lamp with a colour of its own.
func _lit(x: float, y: float, c: Color, k := 1.0, r := 4.4):
	glow[lamps.size()] = [c, k, r]
	lamps.append(Vector2(x, y) * T)

## A model cut in n strips, w tiles across in all.
func strip(nm: String, n: int, x: float, y: float, w: float, sz := Vector2.ZERO, tall := true, z := 0.0, order := 0.0):
	for i in range(n):
		var p := Vector2(x + (i - (n - 1) * 0.5) * w / n, y) * T
		props.append(["%s_%d" % [nm, i], p, 0.0, RUST_SLOT, z, p.y + sz.y * 0.5 - 3.0 + order])
	if sz != Vector2.ZERO:
		(solids if tall else covers).append(Rect2(Vector2(x, y) * T - sz * 0.5, sz))

## On a wall's face: y is the first row of the room under it.
func _on_wall(nm: String, x: float, y: float, z: float):
	stand(nm, Vector2(x, y) * T - Vector2(0, 2), z, y * T + 1.0)

func _tube(x: float, y: float, z := 46.0):
	stand("vx_lab_tube", Vector2(x, y) * T, z, y * T + 24.0)
	tubes.append([Vector2(x, y) * T, z - 4.0, 60.0, UV, 0.7])

func _furnish(i: int, what: String):
	match what:
		"prize":
			_lounge()
		_:
			call("_" + str(mission.get("lab", "tunnels")) if LABS.has(str(mission.get("lab", ""))) else "_tunnels", i)
	for b in lab.burn:
		if int(b[0]) == i:
			goal("burn", str(pd.rooms[i][0]).to_lower(), b[1][0], b[1][1], LIGHT_T, "Set %s alight" % str(pd.rooms[i][0]).to_lower(), "Setting it alight", {"shut": true, "room": i})
	if what == "guard":
		goal("key", "the key to the bosses' door", lab.key[0], lab.key[1], KEY_T, "Take the key to the bosses' door", "Lifting it off the hook")
	for c in lab.cages:
		var p := Vector2(c[0], c[1]) * T
		if _room_at(p) == i:
			covers.append(Rect2(p - Vector2(33, 24), Vector2(66, 46)))
			var who := Folk.make("inmate", int(mission.seed) + cages.size() * 31)
			cages.append({"p": p, "who": who, "open": false, "walker": {}})
			goal("free", "the cage", c[0], c[1] + 1.4, CAGE_T, "Let the prisoner out", "Working the lock", {"cage": cages.size() - 1})
			_lit(c[0], c[1] + 1.0, WARM, 0.8, 2.6)

func _tunnels(i: int):
	match i:
		0:
			fix("vx_dw_cart_full", 5.4, 32.6, Vector2(34, 22), false)
			fix("vx_int_crates", 5.0, 37.0, Vector2(26, 22), false)
			fix("vx_sto_jack", 9.4, 37.2, Vector2(44, 20), false)
			_lit(8.0, 34.0, WARM)
		1:
			for x in range(18, 42):
				statics.append(["vx_dw_rail_ew", Vector2(x + 0.5, 37.2) * T, 0.0, RUST_SLOT, 0.4, -9500.0])
			for x in [20.4, 23.5, 26.6]:
				fix("vx_lab_cart", x, 37.0, Vector2(56, 28), false)
			for x in [21.0, 26.0, 33.6, 40.0]:
				_lit(x, 34.6, WARM, 0.95)
		2:
			strip("vx_lab_mother", 3, 30.0, 18.6, 6.75, Vector2(112, 104), true, 0.0, 6.0)
			for q in [[20.4, 12.3], [24.7, 12.3], [35.4, 12.3], [39.7, 12.3]]:
				fix("vx_lab_terrace", q[0], q[1], Vector2(100, 40))
				_tube(q[0], q[1] - 0.2, 80.0)
				_lit(q[0], q[1] + 1.4, UV, 0.9, 3.4)
			for q in [[20.4, 15.2], [24.6, 15.2], [35.6, 15.2], [39.8, 15.2], [20.4, 22.0], [24.6, 22.0], [35.6, 22.0], [39.6, 22.0], [21.6, 24.8], [38.6, 24.8]]:
				fix("vx_lab_bed", q[0], q[1], Vector2(96, 32), false)
				_tube(q[0], q[1] - 0.3)
				_lit(q[0], q[1] + 1.0, UV, 0.85, 3.2)
			for a in range(4):
				var c := Vector2(30.0, 18.8) + Vector2.from_angle(a * PI * 0.5 + 0.8) * Vector2(3.6, 3.4)
				_lit(c.x, c.y, LIME, 0.9, 3.6)
			tubes.append([Vector2(30.0, 21.4) * T, 30.0, 110.0, Color(0.5, 1.0, 0.72), 0.9])
		3:
			for y in [13.5, 16.2, 18.9, 21.6]:
				for x in [5.9, 10.4]:
					if y < 21.0 or x < 9.0:
						fix("vx_lab_hang", x, y, Vector2(96, 14), false)
			for y in [14.8, 20.2]:
				_lit(8.4, y, WARM, 1.0, 5.0)
		4:
			_quarters([[47.7, 30.7], [55.4, 30.7]], [51.4, 36.2], [47.4, 35.0])
			_lit(52.0, 33.4, WARM, 1.1, 5.0)

func _farm(i: int):
	match i:
		0:
			for q in [["vx_int_crates", 4.2, 18.6], ["vx_int_cargo_box", 4.0, 23.6], ["vx_int_clut_barrels", 9.8, 23.8]]:
				fix(q[0], q[1], q[2], Vector2(26, 22), false)
			_lit(7.0, 20.6, ICE, 0.8)
		1, 2:
			for y in ([5.4, 9.2] if i == 1 else [29.8, 33.2]):
				for x in [17.0, 25.0, 33.0]:
					if i == 1 or y < 32.0 or x < 30.0:
						strip("vx_lab_rack", 2, x, y, 5.75, Vector2(132, 26))
						_lit(x - 1.4, y + 1.2, PINK, 0.95, 3.4)
						_lit(x + 1.4, y + 1.2, UV, 0.85, 3.4)
						for z in [30.0, 62.0, 94.0]:
							tubes.append([Vector2(x, y + 0.7) * T, z, 74.0, PINK if z != 62.0 else UV, 0.55])
			for x in [21.0, 29.0]:
				_lit(x, 12.6 if i == 1 else 35.4, WHITE, 0.6)
		3:
			for x in [21.6, 28.4]:
				fix("vx_lab_trim", x, 20.0, Vector2(144, 26), false)
				_tube(x - 1.4, 19.7)
				_tube(x + 1.6, 19.7)
				_lit(x, 20.8, Color(1.0, 0.82, 0.94), 1.2, 4.8)
			fix("vx_lab_column", 35.4, 18.9, Vector2(52, 50))
			_lit(35.2, 20.6, LIME, 1.0, 3.2)
			fix("vx_lab_hang", 15.6, 18.0, Vector2(96, 14), false)
		4:
			for q in [[43.0, 26.4], [50.2, 26.4], [50.2, 33.6]]:
				fix("vx_lab_column", q[0], q[1], Vector2(52, 50))
				_lit(q[0], q[1] + 1.6, LIME, 1.1, 3.8)
				tubes.append([Vector2(q[0], q[1] + 1.0) * T, 40.0, 80.0, LIME, 0.9])
			for q in [[43.0, 33.4], [45.4, 34.6]]:
				fix("vx_lab_tank", q[0], q[1], Vector2(38, 34))
				_lit(q[0], q[1] + 1.0, ICE, 0.8, 2.8)
			for q in [[47.6, 36.2], [48.7, 36.4], [51.4, 36.3]]:
				fix("vx_lab_feed", q[0], q[1], Vector2(20, 16), false)
			_lit(46.6, 29.6, WHITE, 0.7, 5.0)

func _kitchen(i: int):
	match i:
		0:
			fix("vx_sto_jack", 5.4, 30.6, Vector2(44, 20), false)
			fix("vx_sto_truck", 13.6, 35.6, Vector2(56, 34), false)
			for q in [[10.6, 29.2], [11.6, 28.9]]:
				fix("vx_lab_feed", q[0], q[1], Vector2(20, 16), false)
			_lit(6.0, 33.0, WHITE, 0.9, 5.0)
			_lit(12.6, 32.4, WHITE, 0.9, 5.0)
		1:
			for q in [[4.6, 15.4], [4.6, 17.6], [4.6, 23.6], [12.6, 23.6], [10.0, 23.6]]:
				fix("vx_sto_sacks", q[0], q[1], Vector2(44, 28), false)
			for q in [[13.8, 19.4], [12.9, 19.9], [13.9, 20.5]]:
				fix("vx_lab_feed", q[0], q[1], Vector2(20, 16), false)
			_lit(7.6, 17.0, WHITE, 0.8, 4.6)
			_lit(9.6, 21.8, WHITE, 0.8, 4.6)
		2:
			fix("vx_lab_hopper", 4.5, 3.9, Vector2(48, 60))
			fix("vx_lab_tank", 7.4, 3.2, Vector2(38, 34))
			fix("vx_lab_tank", 9.3, 3.9, Vector2(38, 34))
			strip("vx_lab_reactor", 2, 12.7, 4.6, 4.13, Vector2(84, 78))
			strip("vx_lab_still", 2, 17.5, 3.1, 4.4, Vector2(98, 28))
			stand("vx_lab_over", Vector2(14.2, 3.6) * T, 106.0, 8.0 * T)
			fix("vx_lab_coil", 20.4, 3.0, Vector2(26, 24))
			fix("vx_lab_filter", 23.8, 3.0, Vector2(90, 28))
			strip("vx_lab_spin", 2, 17.9, 6.5, 4.63, Vector2(104, 32), false)
			strip("vx_lab_line", 4, 21.9, 9.7, 12.0, Vector2(286, 28), false)
			for q in [[8.4, 5.4, ICE, 0.9], [12.7, 7.6, ICE, 1.4], [16.4, 4.6, PINK, 0.9], [17.6, 4.8, ICE, 0.8], [19.0, 4.6, LIME, 0.8], [17.9, 8.0, ICE, 0.8], [17.7, 10.6, MELT, 1.0], [25.4, 7.0, WHITE, 0.9], [24.6, 8.6, WHITE, 0.6], [5.0, 8.0, WHITE, 0.9]]:
				_lit(q[0], q[1], q[2], q[3], 4.0)
			tubes.append([Vector2(12.7, 6.6) * T, 60.0, 130.0, ICE, 1.2])
			tubes.append([Vector2(17.7, 10.4) * T, 22.0, 60.0, MELT, 0.9])
		3:
			for x in [36.0, 39.4, 42.8, 46.2, 49.6, 53.0]:
				fix("vx_lab_bricks", x, 2.8, Vector2(74, 22))
			for x in [43.0, 49.7]:
				fix("vx_lab_sort", x, 5.9, Vector2(146, 28), false)
				fix("vx_lab_weigh", x, 8.7, Vector2(146, 28), false)
				_lit(x, 7.4, WHITE, 1.15, 5.2)
				_lit(x, 4.6, WHITE, 0.7, 4.0)
			for x in [40.6, 43.8, 47.0]:
				fix("vx_hr_table_salt", x, 11.5, Vector2(74, 28), false)
			for x in range(33, 39):
				var p := Vector2(x - 0.5, 9.7) * T
				props.append(["vx_lab_belt_salt", p, 0.0, RUST_SLOT, 0.0, p.y + 12.0])
			covers.append(Rect2(32 * T, 9.1 * T, 6 * T, 1.2 * T))
			_lit(43.6, 12.4, WHITE, 1.0, 5.0)
			_lit(35.2, 7.6, WHITE, 1.0, 5.0)
			_lit(54.8, 9.6, WHITE, 0.9, 5.0)
		4:
			_quarters([[46.9, 18.7], [55.6, 18.5]], [54.0, 22.8], [49.0, 23.4])
			_lit(51.4, 20.4, WARM, 1.1, 5.4)

func _works(i: int):
	match i:
		0:
			fix("vx_hr_ash", 35.4, 34.2, Vector2(54, 34), false)
			fix("vx_hr_ash", 25.0, 33.6, Vector2(54, 30), false)
			fix("vx_ld_fire", 33.4, 38.2, Vector2(18, 16), false)
			_lit(33.4, 37.2, MELT, 1.2)
			_lit(28.0, 35.6, WARM, 0.9, 5.0)
		1:
			for x in [5.4, 13.2, 16.9]:
				fix("vx_lab_press", x, 24.9, Vector2(78, 48))
				_lit(x, 26.6, MELT, 1.0, 3.6)
				tubes.append([Vector2(x, 25.8) * T, 20.0, 60.0, MELT, 1.0])
			fix("vx_lab_heap", 5.2, 31.4, Vector2(62, 44), false)
			fix("vx_lab_heap", 16.4, 31.8, Vector2(62, 44), false)
			for x in range(4, 9):
				_tins(x + 0.5, 34.0)
			covers.append(Rect2(4 * T, 33.4 * T, 5 * T, 1.2 * T))
			fix("vx_sto_jack", 14.2, 36.4, Vector2(44, 20), false)
			_lit(10.8, 31.6, WARM, 1.0, 5.4)
			_lit(8.0, 35.4, WARM, 0.8, 4.4)
		2:
			for y in [6.4, 14.6]:
				for x in range(4, 18):
					_tins(x + 0.5, y)
				covers.append(Rect2(4 * T, (y - 0.6) * T, 14 * T, 1.2 * T))
				for x in [7.8, 13.4]:
					stand("vx_lab_filler", Vector2(x, y) * T, 0.0, y * T + 14.0)
					solids.append(Rect2(Vector2(x, y) * T - Vector2(20, 16), Vector2(40, 32)))
					_lit(x, y + 1.4, MELT, 1.0, 3.6)
					tubes.append([Vector2(x, y + 0.9) * T, 32.0, 44.0, MELT, 0.8])
				_lit(10.6, y + 1.6, WARM, 0.8, 4.6)
			for q in [[16.0, 10.6], [6.8, 10.6]]:
				_lit(q[0], q[1], WARM, 0.8, 4.6)
			fix("vx_int_clut_barrels", 18.6, 4.4, Vector2(26, 22), false)
		3:
			strip("vx_lab_crucible", 2, 31.0, 14.4, 6.63, Vector2(148, 140))
			tubes.append([Vector2(31.0, 14.4) * T, 84.0, 230.0, Color(1.0, 0.68, 0.24), 1.7])
			for a in range(6):
				var c := Vector2(31.0, 14.6) + Vector2.from_angle(a * TAU / 6.0) * Vector2(4.2, 4.4)
				_lit(c.x, c.y, MELT, 1.2, 4.6)
			strip("vx_lab_powder", 2, 26.7, 8.3, 6.5, Vector2(136, 60), false)
			_lit(27.0, 10.6, MELT, 0.7, 4.0)
			for q in [[37.4, 20.2], [36.6, 21.4], [37.6, 22.2]]:
				fix("vx_int_clut_barrels", q[0], q[1], Vector2(22, 18), false)
			fix("vx_ld_fire", 24.4, 22.6, Vector2(18, 16), false)
			_lit(24.6, 21.8, MELT, 1.0)
			for x in [32.6, 36.0]:
				_on_wall("vx_lab_skull_red", x, 6.0, 4.0)
				tubes.append([Vector2(x, 6.2) * T, 22.0, 70.0, Color(1.0, 0.2, 0.26), 0.9])
			_lit(31.0, 23.4, WARM, 0.8, 5.0)
		4:
			_quarters([[45.2, 24.6], [54.4, 24.4]], [46.4, 30.6], [45.0, 34.4])
			_lit(50.0, 28.6, WARM, 1.1, 5.4)

func _tins(x: float, y: float):
	props.append(["vx_lab_belt_tins", Vector2(x, y) * T, 0.0, RUST_SLOT, 0.0, y * T + 12.0])

## Where the guards sleep: bunks, a table, lockers.
func _quarters(bunks: Array, table: Array, stove: Array):
	for q in bunks:
		fix("vx_dw_bunks", q[0], q[1], Vector2(60, 32), false)
	fix("vx_pt_table", table[0], table[1], Vector2(18, 16), false)
	mess = [Vector2(table[0], table[1]) * T, Vector2(stove[0], stove[1]) * T]
	fix("vx_dw_stove", stove[0], stove[1], Vector2(26, 22), false)

## The bosses' room: couches on a rug, what they smoke, cash, gold and guns.
func _lounge():
	var l: Array = lab.lounge
	var x := float(l[0])
	var y := float(l[1])
	prize_p = Vector2(x, y + 1.0) * T
	statics.append(["vx_lab_rug_" + str(l[4]), Vector2(x, y + 2.9) * T, 0.0, RUST_SLOT, 0.3, -9000.0])
	for s in [-1.0, 1.0]:
		_seat("vx_lab_couch_" + str(l[3]), x + s * 3.25, y, 92.0)
		var h: String = l[5][0 if s < 0.0 else 1]
		fix("vx_lab_hookah_" + h, x + s * 2.6, y + 2.2, Vector2(18, 14), false)
		var c: Color = {"green": LIME, "blue": ICE, "amber": MELT, "pink": PINK}[h]
		_lit(x + s * 2.6, y + 2.6, c, 0.9, 2.8)
		tubes.append([Vector2(x + s * 2.6, y + 2.4) * T, 12.0, 46.0, c, 0.9])
		var out := 5.6 if float(pd.rooms[goal_room][4]) > 12.0 else 5.2
		fix("vx_ld_stack_%d" % (0 if s < 0.0 else 1), x + s * out, y + 0.1, Vector2(32, 26))
	_seat("vx_lab_throne", x, y - 0.1, 52.0)
	fix("vx_lab_spread_" + str(l[6]), x, y + 3.5, Vector2(92, 28), false)
	fix("vx_cav_cash", x - 3.9, y + 4.4, Vector2(72, 30), false)
	fix("vx_cav_gold", x + 3.9, y + 4.4, Vector2(72, 30), false)
	_lit(x, y + 2.0, WARM, 0.8, 6.0)
	_lit(x - 3.6, y + 5.6, WARM, 0.55, 5.0)
	_lit(x + 3.6, y + 5.6, WARM, 0.55, 5.0)
	var top := float(pd.rooms[goal_room][3])
	match str(l[7]):
		"window":
			strip("vx_lab_window", 4, x, top - 0.08, 12.0, Vector2.ZERO, false, 1.0, 4.0)
			_lit(x, top + 1.0, Color(0.6, 0.66, 1.0), 0.5, 5.0)
		"leaf":
			_on_wall("vx_lab_leaf", x, top, 16.0)
			for s in [-1.0, 1.0]:
				_on_wall("vx_lab_skull_pink", x + s * 2.6, top, 16.0)
				tubes.append([Vector2(x + s * 2.6, top + 0.3) * T, 36.0, 60.0, PINK, 0.8])
			tubes.append([Vector2(x, top + 0.3) * T, 22.0, 70.0, LIME, 0.9])
		"skull":
			for s in [-1.0, 1.0]:
				_on_wall("vx_lab_skull_red", x + s * 3.4, top, 16.0)
				tubes.append([Vector2(x + s * 3.4, top + 0.3) * T, 22.0, 70.0, Color(1.0, 0.2, 0.26), 0.9])
			_on_wall("vx_lab_guns", x, top, 16.0)
		_:
			for s in [-1.0, 1.0]:
				_on_wall("vx_lab_guns", x + s * 3.4, top, 16.0)
			_on_wall("vx_lab_skull_pink", x, top, 16.0)
			tubes.append([Vector2(x, top + 0.3) * T, 36.0, 60.0, PINK, 0.8])
	var d: Array = lab.door
	door_box = Rect2(Vector2(d[0], d[1]) * T - (Vector2(6, 36) if d[2] else Vector2(36, 6)), Vector2(12, 72) if d[2] else Vector2(72, 12))
	solids.append(door_box)
	var by := door_box.get_center() + (Vector2(24, 0) if d[2] else Vector2(0, 24))
	goal("door", "the bosses' door", by.x / T, by.y / T, DOOR_T, "Unlock the bosses' door", "Turning the key", {"shut": true})

## Only its back half is in anybody's way: they sit on the front of it.
func _seat(nm: String, x: float, y: float, w: float):
	var p := Vector2(x, y) * T
	props.append([nm, p, 0.0, RUST_SLOT, 0.0, p.y + 2.0])
	covers.append(Rect2(p + Vector2(-w * 0.5, -20), Vector2(w, 22)))

# --------------------------------------------------------------- the bosses

func _bosses():
	var l: Array = lab.lounge
	var n := int(l[2])
	var at: Array = [[0.0, 0.0], [-4.1, 0.0], [4.1, 0.0], [2.4, 0.0], [-2.4, 0.0]]
	var seats: Array = at.slice(0, n).map(func(q): return [Vector2(float(q[0]) * T, 10.0), PI * 0.5, "sit", 5.0])
	var nk: Dictionary = life.nook("couch", Vector2(l[0], l[1]) * T, seats)
	var who := absi(hash(int(mission.seed)))
	for k in range(n):
		var e := spawn_enemy(nk.seats[k].p, goal_room, "")
		var d: Array = DRESS[(who + k) % DRESS.size()]
		var f := Folk.make(str(d[0]), who % 1000 + k * 17, int(d[1]))
		f.head = HEADS[(who / 7 + k * 5) % HEADS.size()]
		f.gun = GUNS[(who / 3 + k) % GUNS.size()]
		f.size = 1.3 if k == 0 else 1.15
		e.merge({"street": f, "gun": f.gun, "lead": true, "cast": "", "brood": "", "bot": "", "wr": "", "co": "", "smoke": ["cigar", "pipe", "pipe", "cigar", "cigar"][k]}, true)
		if k == 0:
			e.boss = true
			e.name = BOSSES[who % BOSSES.size()]
			e.dmg = float(e.dmg) * 1.25
		e.hp = float(e.hp) * (3.4 if k == 0 else 1.7)
		e.max_hp = e.hp
		life.settle(e, nk.seats[k])

## Guards with nothing to do until they notice you: cards, the stove, a cot, and
## two who talk among the workers. Late in the watch most of them sleep.
func _off_duty():
	watch = str(mission.get("watch", ["late", "idle"][life.rng.randi() % 2]))
	var i := rooms.size() - 2
	var want: Array = []
	if not mess.is_empty():
		var seats: Array = [[Vector2(-20, 0), 0.0, "cards"], [Vector2(20, 0), PI, "cards"]]
		for q in seats:
			props.append(["vx_pt_stool", mess[0] + (q[0] as Vector2), 0.0, RUST_SLOT, 0.0, (mess[0] as Vector2).y - 0.3])
		want.append(life.nook("cards", mess[0], seats))
		want.append(life.nook("fire", mess[1], [[Vector2(28, 6), PI, "warm"]]))
	if watch == "late":
		for k in range(2):
			var c := _bare(i, Vector2(24, 13))
			if c != Vector2.INF:
				props.append(["vx_cl_cot", c, 0.0, RUST_SLOT, 0.0, c.y - 2.0])
				covers.append(Rect2(c - Vector2(18, 7), Vector2(36, 14)))
				want.push_front(life.nook("cots", c, [[Vector2.ZERO, 0.0, "sleep", 4.6]]))
	for k in [2] if not mess.is_empty() else [2, i]:
		var c := _bare(k, Vector2(26, 14))
		if c != Vector2.INF:
			var n: Dictionary = life.nook("talk", c, [[Vector2(-13, 0), 0.0, "talk"], [Vector2(13, 0), PI, "talk"]])
			n.seats[0].nr = 0
			n.seats[1].nr = 1
			want.append(n)
	build_nav()
	for n in want:
		var room := _room_at(n.p)
		for seat in n.seats:
			var l: Array = enemies.filter(func(e): return not e.has("life") and int(e.room) != goal_room and life.fits(e))
			if l.size() <= OUT_HERE:             # the rest walk their rounds
				return
			l.sort_custom(func(a, b): return a.p.distance_to(seat.p) < b.p.distance_to(seat.p))
			life.settle(l[0], seat)
			l[0].room = room

## Open floor in a room, clear of what stands there and of where you have to be.
func _bare(i: int, half: Vector2) -> Vector2:
	var r: Rect2 = Rect2(Vector2(rooms[i].position) * T, Vector2(rooms[i].size) * T).grow(-14.0)
	var best := Vector2.INF
	var far := 0.0
	for y in range(int(r.position.y + half.y), int(r.end.y - half.y), 12):
		for x in range(int(r.position.x + half.x), int(r.end.x - half.x), 12):
			var p := Vector2(x, y)
			var ok := true
			for d in [Vector2.ZERO, half, -half, Vector2(half.x, -half.y), Vector2(-half.x, half.y), Vector2(half.x, 0), Vector2(-half.x, 0)]:
				ok = ok and not blocked(p + d, 7.0)
			if not ok:
				continue
			var near := 90.0
			for o in goals + staff + cargo + cages:
				near = minf(near, p.distance_to(o.p))
			for n in life.nooks:
				near = minf(near, p.distance_to(n.p))
			if near > 34.0 and near > far:
				far = near
				best = p
	return best

func bosses_left() -> int:
	return enemies.filter(func(e): return e.get("lead", false) and not e.dead and not e.get("surrendered", false)).size()

func draw_boss(v, e: Dictionary, z: float):
	var f: Dictionary = e.street
	var p: Vector2 = (e.p as Vector2) + (e.get("flinch", Vector2.ZERO) as Vector2)
	var o: float = (e.p as Vector2).y + 3.0
	var sat: bool = e.has("life") and (str(e.state) == "patrol" or float(e.life.up) > 0.2)
	var down: bool = e.get("surrendered", false)
	var gun := str(e.gun)
	f.gun = "" if down or sat else gun
	v.begin_group()
	if sat:
		Folk.draw(v, f, p, float(e.face), z + 5.0, o, 0.0, false, "", "sit", 0.0, 0.6 * float(e.hit))
	else:
		Folk.draw(v, f, p, float(e.face), z, o, float(e.walk), bool(e.moving) and not down, "up" if down else "", "kneel" if down else "", 0.0, 0.6 * float(e.hit))
	v.end_group()
	if sat:
		v.add_light(p + Vector2(4, 6), z + 20.0, 16.0, Color(1.0, 0.45, 0.15), 0.6 + 0.4 * maxf(0.0, sin(t * 0.9 + float(e.n) * 2.0)))
	f.gun = gun

# ------------------------------------------------------------------ the job

func shut_off(room: int) -> bool:
	return room == goal_room and not open

func help() -> Array:
	return [exit_p + Vector2(0, 26), start_room, "The rest of the crew"]

func opened(q: Dictionary):
	match str(q.k):
		"key":
			key = true
			for o in goals:
				if str(o.k) == "door":
					o.shut = false
			g.audio.play("discover", Vector2.ZERO, -4.0)
			g.notify("You have the key to the bosses' door", Color("#8fe07a"))
		"door":
			open = true
			solids.erase(door_box)
			build_nav()
			relight()
			g.audio.play("hangar_door", Vector2.ZERO)
		"free":
			_free(cages[int(q.cage)])
		"burn":
			_light(int(q.room))

func _free(c: Dictionary):
	c.open = true
	c.walker = {"p": (c.p as Vector2) + Vector2(0, 30), "face": PI * 0.5, "walk": 0.0, "moving": false}
	mission.freed = int(mission.get("freed", 0)) + 1
	var eyes: bool = not sec.is_empty() and not sec.cams.is_empty() and not sec.get("cut", false) and not alarm
	if eyes:
		sec.cut = true
	mission.reward = g.pay.tidy(float(mission.reward) * (1.0 + FREE_PAY))
	g.notify(("\"Thank you. I had a wire of their cameras in here: they're blind now.\"" if eyes else "\"Thank you. I know the way out.\"") + " ₢%s for the job now" % g.fmt(mission.reward), Color("#8fe07a"))

## The bosses are beaten: robots in, the rest of the crew behind them.
func _beaten():
	lock_on = true
	for q in goals:
		if str(q.k) == "burn":
			q.shut = false
	if not alarm:
		raise_alarm()
	police_t = MORE_T
	waves = 0
	g.audio.play("contract", Vector2.ZERO)
	g.combat.alert("The bosses are beaten. Tag what your robots should take, and burn the lab on your way out. The rest of the crew are coming", Color("#8fe07a"), true, "The lab is yours")

func _light(room: int):
	lit[room] = t
	var b: Array = lab.burn.filter(func(x): return int(x[0]) == room)[0]
	for i in range(b[2].size()):
		fires.append({"room": room, "p": Vector2(b[2][i][0], b[2][i][1]) * T, "t0": t + i * 1.6})
	for s in staff:
		if str(s.st) != "out":
			s.st = "out"
			s.sit = false
	g.audio.play("explode", Vector2.ZERO, -12.0)
	relight()
	var left := to_burn()
	if left > 0:
		g.notify("%s is burning. %d more to go" % [str(pd.rooms[room][0]), left], Color("#ffb347"))
		return
	objective.done = true
	objective.taken = true
	got = true
	mission.took = true
	g.audio.play("contract", Vector2.ZERO)
	g.notify("All of it is burning. Get out, with what your robots can still carry", Color("#8fe07a"))

func to_burn() -> int:
	return goals.filter(func(q): return str(q.k) == "burn" and not q.done).size()

func _judge():
	pass                             # the fire is the job, the goods are yours

func raise_alarm():
	if alarm:
		return
	alarm = true
	touched = true
	police_t = HELP_T
	near = null
	for e in enemies:
		if not e.dead and not shut_off(int(e.room)):
			e.state = "fight"
			e.hunt = true
	g.audio.play("alert", Vector2.ZERO)
	g.combat.alert("The whole lab knows you're here", Color("#ff6b4a"), true, "Alarm")
	relight()

func step_mission(dt: float):
	super(dt)
	if dead or leaving:
		return
	life.step(dt)
	if open and not lock_on and bosses_left() == 0:
		_beaten()
	for c in cages:
		if not (c.walker as Dictionary).is_empty():
			stride(c.walker, exit_p + Vector2(0, 8), 62.0, dt)
			if (c.walker.p as Vector2).distance_to(exit_p) < 26.0:
				c.walker = {}
	_burn(dt)

func _step_staff(s: Dictionary, dt: float):
	if str(s.st) != "out":
		super(s, dt)
		return
	stride(s, exit_p + Vector2(0, 8), 96.0, dt)
	if (s.p as Vector2).distance_to(exit_p) < 30.0:
		s.st = "gone"

func _burn(dt: float):
	staff = staff.filter(func(s): return str(s.st) != "gone")
	for f in fires:
		if t > float(f.t0) + 1.0 and (player.p as Vector2).distance_to(f.p) < HEAT_R and int(t * 2.0) != int((t - dt) * 2.0):
			hurt_player(HEAT * 0.5, f.p, true)
	for r in lit:
		if gone.has(r) or t < float(lit[r]) + BURN_T:
			continue
		gone[r] = true
		var n := 0
		for c in cargo:
			if c.has("stash") and not c.gone and not c.tagged and _room_at(c.p) == int(r):
				c.gone = true
				n += int(c.n)
				mission.stash[c.stash] = int(mission.stash[c.stash]) - int(c.n)
				covers = covers.filter(func(q): return not (q as Rect2).has_point(c.p))
		mission.burned = int(mission.get("burned", 0)) + n
		if n > 0:
			g.notify("%d units went up with %s" % [n, str(pd.rooms[int(r)][0]).to_lower()], Color("#ff8a4a"))

# --------------------------------------------------------------- what it says

func tag_cargo(cg: Dictionary) -> bool:
	if not lock_on:
		g.notify("Your robots won't come in while the bosses are standing", Color("#ff8a4a"))
		return false
	return super(cg)

func update_near():
	super()
	if near is Dictionary and str(near.kind) == "cargo" and not lock_on:
		prompt = "%d %s: beat the bosses, then your robots can fetch it" % [int(near.cg.n), g.loadout.item_name(str(near.cg.k)).trim_suffix(" (cargo)")]

func exit_prompt() -> String:
	var busy := hauling()
	return "%s Leave%s%s" % [g.controls.prompt("interact"), " with %d units" % haul() if haul() > 0 else "",
		" (the lab still stands: you would have to start again)" if not objective.done else "" if busy == 0 else "  ·  %d load%s still on the way" % [busy, "" if busy == 1 else "s"]]

func _far(p: Vector2) -> int:
	return int(p.distance_to(player.p) / 10.0)

func objective_text() -> String:
	if not open:
		for q in goals:
			if str(q.k) == ("door" if key else "key"):
				return ("Unlock the bosses' door, %d m" if key else "Find the key to the bosses' door in " + str(pd.rooms[4][0]).to_lower() + ", %d m") % _far(q.p)
	if not lock_on:
		var n := bosses_left()
		return "Beat the bosses: %d left" % n
	var ab := "%d units aboard" % haul()
	if objective.done:
		return "Get out by %s. %s" % [_open_names(), ab]
	var best := {}
	for q in goals:
		if str(q.k) == "burn" and not q.done and (best.is_empty() or _far(q.p) < _far(best.p)):
			best = q
	return "Burn the lab: %d of %d rooms. Next: %s, %d m. %s" % [lab.burn.size() - to_burn(), lab.burn.size(), best.name, _far(best.p), ab]

## Walk out before it burns and it is all still here next time.
func lost() -> bool:
	return false

# -------------------------------------------------------------------- light

func light_mood() -> String:
	return "store"

func lamp_light(i: int, p: Vector2) -> Array:
	var r := _room_at(p)
	if gone.has(r):
		return [Color(1.0, 0.36, 0.14), 0.5, 3.4]
	if lit.has(r):
		return [Color(1.0, 0.5, 0.18), 1.3, 4.6]
	if i < lamps.size() and (lamps[i] as Vector2) == p and glow.has(i):
		return glow[i]
	return [InteriorLight.RED, 0.8, 3.4] if alarm else [WARM, 0.7, 4.0] if str(lab.wall) != "clean" else [WHITE, 0.6, 4.0]

func paint_light(lm):
	if not open:
		lm.pool(door_box.get_center() + (Vector2(16, 0) if lab.door[2] else Vector2(0, 16)), T * 2.0, Color(0.5, 1.0, 0.7) if key else Color(1.0, 0.36, 0.3), 0.8)
	if not key:
		lm.pool(Vector2(lab.key[0], lab.key[1]) * T, T * 1.6, Color(0.5, 1.0, 0.7), 0.7)
	paint_ways(lm)

# --------------------------------------------------------------------- draw

func draw_prize(v):
	super(v)
	var z0 := Color(0, 0, 0, 1)
	var d := door_box.get_center()
	if not open and visible_at(d, 90.0):
		v.put("vx_lab_door_side" if lab.door[2] else "vx_lab_door", d, 0.0, 1.0, z0, 0.0, d.y + (30.0 if lab.door[2] else 3.0))
	for c in cages:
		var p: Vector2 = c.p
		if visible_at(p, 90.0):
			v.put("vx_lab_cage_back", p, 0.0, 1.0, z0, 0.0, p.y - 20.0)
			v.put("vx_lab_cage_open" if c.open else "vx_lab_cage", p, 0.0, 1.0, z0, 0.0, p.y + 20.0)
			if not c.open:
				Folk.draw(v, c.who, p + Vector2(0, 5), PI * 0.5, 3.0, p.y + 6.0, 0.0, false, "idle")
		var w: Dictionary = c.walker
		if not w.is_empty() and visible_at(w.p, 60.0):
			Folk.draw(v, c.who, w.p, float(w.face), 0.0, (w.p as Vector2).y + 0.1, float(w.walk), bool(w.moving))
	for f in fires:
		if t < float(f.t0) or not visible_at(f.p, 160.0):
			continue
		var u: float = clampf((t - float(f.t0)) / 9.0, 0.1, 1.0) * (0.45 if gone.has(f.room) else 1.0)
		var o: float = (f.p as Vector2).y + 26.0
		v.put("vx_hr_burnt_%d" % (int(f.room) % 3), f.p, 0.0, u * 1.1, z0, 0.6, -8000.0)
		for k in range(4):                         # a tall one behind, lower ones round it
			v.put("vx_hr_fire_%d" % (int(t * 7.0 + k * 1.7 + float(f.p.x)) % 3), (f.p as Vector2) + Vector2([0.0, -17.0, 16.0, -3.0][k], [-4.0, 0.0, 2.0, 6.0][k]) * u, 0.0, u * [1.15, 0.7, 0.8, 0.55][k], z0, 2.0, o + k)
		v.add_light(f.p, 40.0, 190.0 * u, Color(1.0, 0.5, 0.16), (1.3 + 0.3 * sin(t * 11.0 + float(f.p.x))) * u)
	# there is room for a dozen lights: the nearest few of what glows
	var by: Array = tubes.filter(func(q): return visible_at(q[0], 120.0) and not lit.has(_room_at(q[0])))
	by.sort_custom(func(a, b): return (a[0] as Vector2).distance_squared_to(cam) < (b[0] as Vector2).distance_squared_to(cam))
	for q in by.slice(0, GLOWS):
		v.add_light(q[0], q[1], q[2], q[3], q[4])

## Smoke: off the bosses, out of the hookahs, over the fires.
func draw_fx():
	super()
	for e in enemies:
		if e.get("lead", false) and e.has("life") and not e.dead and visible_at(e.p, 80.0):
			_smoke((e.p as Vector2) + Vector2(5, 4 - 26.0 * vox.view_tan), 7, 5.0, 9.0, 34.0, Color(0.86, 0.84, 0.92, 0.2), float(e.n))
	if visible_at(prize_p, 200.0):
		for s in [-1.0, 1.0]:
			_smoke(Vector2(float(lab.lounge[0]) + s * 2.6, float(lab.lounge[1]) + 2.2) * T - Vector2(0, 58.0 * vox.view_tan), 4, 3.0, 6.0, 22.0, Color(0.9, 0.88, 0.96, 0.16), s)
	for f in fires:
		if t > float(f.t0) + 1.0 and visible_at(f.p, 160.0):
			_smoke((f.p as Vector2) - Vector2(0, 44), 6, 12.0, 26.0, 90.0, Color(0.1, 0.09, 0.09, 0.3), float(f.p.x))

func _smoke(p: Vector2, n: int, r0: float, r1: float, up: float, c: Color, ph: float):
	for i in range(n):
		var u := fmod(t * 0.17 + float(i) / n + ph * 0.37, 1.0)
		var q := p + Vector2(sin(u * 5.0 + ph + i) * 5.0 + u * 9.0, -u * up)
		fx_node.draw_circle(q, lerpf(r0, r1, u), Color(c, c.a * sin(PI * u)))
