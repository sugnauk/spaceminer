extends RefCounted
## The museum's hall at your home base: one great room west of the common room,
## 36 x 30 tiles. home_base.gd builds it as a room, module "museum"; what is in
## it comes from careers/museum.gd (g.museum), and grows in front of you.
## Models: art/voxel/pipeline/museum.py, the toy ships museum_ships.py.
## Reading and the curator's desk: museum_ui.gd.
##
##   the middle    a stage in three steps with every giant you beat
##                 (giants.gd's toy figures); an empty stand waits for the rest
##   north wall    a place for every ship in the game, by maker (Data.shelves())
##   south of it   the long screen: a niche for every story, with what is left
##                 of it once it is over and a lamp for each mission
##   south side    your work by kind with its plaques, raw ore, cases, Broadside
##                 cards and flags of the war
##   west          what great stations sell and nobody else
##   east          the curator, and three things from places you have been
##
## Its visitors are robots (service_bots.gd). They keep to the walk round the
## stage (WALK) and leave it for one of its SPOTS at a time.

const Voxel := preload("res://src/art/voxel.gd")
const Keepsakes := preload("res://src/stations/keepsakes.gd")
const Bots := preload("res://src/stations/service_bots.gd")
const Data := preload("res://src/careers/museum.gd")
const T := 24.0
const V := 1.5
const AIR := {"day": [Color(0.92, 0.98, 1.08), 1.5], "night": [Color(0.55, 0.62, 0.85), 0.55], "old": [Color(1.0, 0.8, 0.58), 0.95]}      # the light between the lamps
const STEP_Y := [-9.0, -1.0, 7.0]        # museum.py: each step's middle (north) and height
const STEP_Z := [6.0, 12.0, 18.0]
## Places are tiles from the hall's corner, inside its walls (the floor is 34 wide and 28 deep); sizes ending in _V are voxels.
const RACK_Y := [-42.5, -25.5, -8.5, 8.5, 25.5, 42.5]      # pedestals.py RACK: the shelves, front to back
const RACK_Z := [4.5, 9.0, 13.5, 18.0, 22.5, 27.0]
const RACK_V := 34.0
const BIG := 1.85                        # its toys against those of the first shelves
const END_V := 3.0
const WALL_Y := 3.4
const RACKS := [[0.0, 4], [58.0, 9]]                # west of the door from its left end, east of it from its right: up to which shelf
const SHIP_FACE := -0.2
const STAGE := Vector2(17, 11.2)
const ROW := 3.125                                  # tiles from one step of the stage to the next (museum.py DAIS_D)
const ROW_Z := [27.0, 15.0, 3.0]                     # back to front
const APART := 3.2
const SCREEN_Y := 41.4
const GROUPS_AT := {"line": 9.05, "war": 16.94, "main": 23.13, "people": 31.2, "kin": 42.4}      # the west end of each group of stories
const PANEL_V := 20.0
const MAIN_V := 22.0
const POST_V := 4.0
const SOUTH := 45.9
const ORE := Vector2(6.4, SOUTH)
const WORK := Vector2(29, SOUTH)
const CASES := [[Vector2(14.5, SOUTH), "deep"], [Vector2(19.5, SOUTH), "relics"], [Vector2(38.5, SOUTH), "oruun"], [Vector2(43.5, SOUTH), "thessil"]]
const BOARD := Vector2(51.6, SOUTH)
const CARDS_V := -25.5
const FLAGS_V := [14.0, 30.0, 46.0]
const DESK := Vector2(50.6, 32.6)
const TREASURES := [Vector2(1.7, 31), Vector2(4.3, 31), Vector2(6.9, 31), Vector2(9.5, 31), Vector2(1.7, 34.6), Vector2(4.3, 34.6), Vector2(6.9, 34.6), Vector2(9.5, 34.6),
	Vector2(56, 29.6), Vector2(56, 32.8), Vector2(56, 36)]      # Data.SPECIALS, then PLACES
const BENCHES := [Vector2(22, 43.8), Vector2(36, 43.8)]
const PLANTS := [Vector2(23.5, 6.2), Vector2(32.6, 6.2), Vector2(9.0, 40.6), Vector2(48.4, 40.6), Vector2(0.8, 27.5), Vector2(57.2, 26.4), Vector2(0.8, 42), Vector2(57.2, 42)]
const RING := Rect2i(14, 9, 32, 21)
const WALK := Rect2(13.2, 7.6, 31.6, 23.0)
## Where a visitor stops: [spot, what it looks at, the point on the way there or null].
const SPOTS := [[Vector2(6, 8.6), Vector2(6, 1.5), null], [Vector2(11, 8.6), Vector2(11, 1.5), null], [Vector2(47, 8.6), Vector2(47, 1.5), null], [Vector2(54, 8.6), Vector2(54, 1.5), null],
	[Vector2(24.6, 8.4), Vector2(29, 5), null], [Vector2(20.4, 16.4), Vector2(29, 20), null], [Vector2(38.4, 24.6), Vector2(29, 20), null], [Vector2(5.0, 16), Vector2(6.8, 12), null], [Vector2(9.4, 25.6), Vector2(10.8, 21.6), null],
	[Vector2(49.4, 15.6), Vector2(47.2, 12), null], [Vector2(53.2, 25.6), Vector2(55.2, 21.6), null], [Vector2(26.6, 39.2), Vector2(24.3, 36), null], [Vector2(36.2, 39.4), Vector2(33.6, 36), null], [Vector2(17.1, 39.0), Vector2(17.1, 36.8), null],
	[Vector2(6.5, 32.8), Vector2(5, 31), null], [Vector2(27, 43.0), Vector2(27, 40.4), null], [Vector2(35, 43.0), Vector2(35, 40.4), null], [Vector2(12.6, 43.0), Vector2(12.6, 40.4), null],
	[Vector2(29, 44.2), Vector2(29, 45.9), null], [Vector2(48, 44.0), Vector2(50, 45.9), null], [Vector2(44.9, 28.4), Vector2(40, 26), null], [Vector2(56, 34.4), Vector2(56, 36), null], [Vector2(8, 44), Vector2(6.4, 45.9), null], [Vector2(41, 44.2), Vector2(38.5, 45.9), null]]
## Draft of the full hall: [kind of pedestal, who, place], ped: model, its scale, its height (voxels), the figure's scale.
const PEDS := {"space": ["vx_mu_ped_space", 1.0, 17.0, 0.95], "planet": ["vx_gb_trophy_stand", 0.95, 22.8, 0.95], "outlaw": ["vx_mu_ped_outlaw", 1.0, 21.0, 1.0], "concord": ["vx_mu_ped_concord", 1.0, 21.0, 1.0]}
const MID := Vector2(29, 20.5)
const GLASS := Vector2(9.2, 6.4)
const ROUND := ["hole", "sun", "RAM", "moon", "nebula", "ring", "wound", "SQUATTER", "grave", "storm"]
const FRONT := ["kraken", "worm", "hill", "ray", "spotted", "crab", "stilt", "STAG"]
const OUTS := ["king", "ivy", "dax", "keeper", "vale", "greenwing", "marshal", "malo", "thorn", "vesna", "warden", "TINMAN"]
const SPEED := 1.5                       # tiles a second
const STAY := [5.0, 14.0]

var room                     # home_base.gd
var r: Dictionary
var look := "day"
var places: Array = []       # every hull's cradle: [hull, p, lift, order]
var crests: Array = []       # the makers', over their shelves: [model, p]
var figures: Array = []      # every giant's stand: [kind, p, lift]
var tales: Array = []        # every story's niche: [key, p, half its width (voxels)]
var guests: Array = []       # {kind, p (tiles), face, spot, way: [points], stay, t}
var rng := RandomNumberGenerator.new()

func _init(base, r_: Dictionary):
	room = base
	r = r_
	base.g.museum.look_round()
	look = str(base.g.museum.st().look)

func has(wing: String, id) -> bool:
	return room.g.museum.has(wing, id)

func nm(piece: String) -> String:
	return "vx_mu_%s_%s" % [look, piece]

func at(x: float, y: float) -> Vector2:
	return room.at(r, x, y)

## The floor tile lx, ly tiles from the room's corner.
func tile(lx: int, ly: int) -> String:
	var near := Vector2(clampf(MID.x, lx, lx + 1), clampf(MID.y, ly, ly + 1))
	if ((near - MID) / (GLASS + Vector2(0.15, 0.15))).length() < 1.0:
		return ""                  # the glass, and what its rim covers
	if lx > 0:
		return nm(["floor", "floor", "floor_v2", "floor", "floor_v3"][posmod(lx * 7 + ly * 13, 5)])
	var e := RING.end - Vector2i.ONE
	var on_x := lx >= RING.position.x and lx <= e.x
	var on_y := ly >= RING.position.y and ly <= e.y
	var w := lx == RING.position.x
	var ea := lx == e.x
	var n := ly == RING.position.y
	var s := ly == e.y
	if on_x and on_y and (w or ea) and (n or s):
		return nm("inlay_" + ("s" if n else "n") + ("e" if w else "w"))
	if on_x and (n or s):
		return nm("inlay_h")
	if on_y and (w or ea):
		return nm("inlay_v")
	return nm(["floor", "floor", "floor_v2", "floor", "floor_v3"][posmod(lx * 7 + ly * 13, 5)])

func build():
	_build_shelves()
	_build_stage()
	_build_stories()
	var warm: Color = Color(1.0, 0.86, 0.66) if look != "day" else Color(1.0, 0.95, 0.86)
	for q in [[ORE, "ores"], [WORK, "works"]]:
		room.add_prop(nm("steps"), at(q[0].x, q[0].y), 0, 0.0, Vector2(144, 40))
		_exhibit(q[1], at(q[0].x, q[0].y + 1.15), room.solids[-1])
		room.cosy.append([at(q[0].x, q[0].y), T * 3.0, warm, 1.0])
	for c in CASES:
		room.add_prop(nm("case"), at(c[0].x, c[0].y), 0, 0.0, Vector2(50, 26))
		_exhibit(str(c[1]), at(c[0].x, c[0].y + 1.1), room.solids[-1])
		room.cosy.append([at(c[0].x, c[0].y), T * 1.9, warm, 1.0])
	var board := at(BOARD.x, BOARD.y)
	room.add_prop(nm("screen"), board, 0, 0.0, Vector2(168, 14))
	room.add_prop(nm("frames"), board + Vector2(CARDS_V * V, 5.0), 0, 0.0, Vector2.ZERO, 14.0)
	_exhibit("cards", board + Vector2(CARDS_V * V, 26.0), room.solids[-1])
	_exhibit("flags", board + Vector2(FLAGS_V[1] * V, 26.0), room.solids[-1])
	room.cosy.append([board, T * 3.2, warm, 0.9])
	room.add_prop(nm("desk"), at(DESK.x, DESK.y), 0, 0.0, Vector2(74, 22))
	room.add_station("curator", at(DESK.x, DESK.y + 1.0), r, "%s, the curator" % Data.CURATOR)
	room.add_prop("vx_at_rug", at(DESK.x, DESK.y + 1.7), room.FLOOR_SLOT, 0.0, Vector2.ZERO, 0.0, -9000.0 + at(0, DESK.y + 1.7).y)
	room.npcs.append({"p": at(DESK.x, DESK.y - 1.1), "bot": "ambrose", "busy": true, "face": PI * 0.5, "t": 0.0})
	room.cosy.append([at(DESK.x, DESK.y), T * 2.2, Color(1.0, 0.75, 0.45), 1.0])
	for q in BENCHES:
		room.add_prop(nm("bench"), at(q.x, q.y), 0, 0.0, Vector2(52, 16))
	for q in PLANTS:
		room.add_prop("vx_at_plant", at(q.x, q.y), int(r.slot), 0.0, Vector2(14, 12))
	for i in range(TREASURES.size()):
		var q: Vector2 = TREASURES[i]
		room.add_prop(nm("stand"), at(q.x, q.y), 0, 0.0, Vector2(28, 22))
		_exhibit("specials" if i < Data.SPECIALS.size() else "places", at(q.x, q.y + 1.0), room.solids[-1])
		room.cosy.append([at(q.x, q.y), T * 1.4, Color(1.0, 0.9, 0.75), 0.9])
	if not OS.has_environment("LINEUP"):
		_let_in(room.g.museum.visitors() + 6)

## The north wall: a bay for each maker, as many columns wide as it needs.
func _build_shelves():
	var all: Array = room.g.museum.shelves()
	var cols: Array = all.map(func(b): return ceili(b.hulls.size() / float(RACK_Y.size())))
	var first := 0
	for run in RACKS:
		var wide := END_V                                 # voxels, uprights and all
		for i in range(first, int(run[1])):
			wide += cols[i] * RACK_V + END_V
		var x: float = at(run[0], 0).x - (wide * V if first > 0 else 0.0)
		var y := at(0, WALL_Y).y
		room.solids.append(Rect2(x, y - 80.0, wide * V, 158.0))
		var solid: Rect2 = room.solids[-1]
		room.add_prop("vx_mu_ped_rack_end", Vector2(x + END_V * 0.5 * V, y), 0)
		x += END_V * V
		for i in range(first, int(run[1])):
			for c in range(cols[i]):
				room.add_prop("vx_mu_ped_rack", Vector2(x + (c + 0.5) * RACK_V * V, y), 0)
			for k in range(all[i].hulls.size()):
				var step: int = k / int(cols[i])
				places.append([all[i].hulls[k], Vector2(x + (k % int(cols[i]) + 0.5) * RACK_V * V, y - RACK_Y[step] * V), RACK_Z[step] * V, y + 0.5 - 0.1 * step])
			var mid: float = x + cols[i] * RACK_V * V * 0.5
			_exhibit("ships:%d" % i, Vector2(mid, y + 94.0), Rect2(x, solid.position.y, cols[i] * RACK_V * V, solid.size.y))
			for q in [-46.0, 40.0]:
				room.cosy.append([Vector2(mid, y + q), T * (2.6 + 0.5 * cols[i]), Color(1.0, 0.94, 0.84), 1.0])
			if str(Data.SHELVES[i]) != "":
				crests.append(["vx_sl_crest_" + str(Data.SHELVES[i]).get_slice(" ", 0).to_lower(), Vector2(mid, y - 51.0 * V)])
			x += (cols[i] * RACK_V + END_V) * V
			room.add_prop("vx_mu_ped_rack_end", Vector2(x - END_V * 0.5 * V, y), 0)
		first = int(run[1])

## The middle: the round glass floor, the giants of space about it, those of planets in front, outlaws in the side bays.
func _build_stage():
	var c := at(MID.x, MID.y)
	r.statics.append(["vx_mu_ped_well", c, 0.0, 0, 0.0, -9500.0 + c.y])
	room.obs_views.append(Rect2(c - GLASS * T, GLASS * T * 2.0).grow(T * 1.2))
	for i in range(10):
		var a := (i + 0.5) * TAU / 10.0
		figures.append(["space", ROUND[i], at(MID.x + 12.2 * sin(a), MID.y - 9.4 * cos(a))])
	for i in range(8):
		figures.append(["planet", FRONT[i], at(29 + (i - 3.5) * 4.75, 37.6 - pow(absf(i - 3.5), 2.0) * 0.2)])
	for i in range(12):
		figures.append(["outlaw", OUTS[i], at((3.0 if i < 6 else 46.5) + 4.25 * (i % 3), 13.8 if i % 6 < 3 else 23.2)])
	for x in [3.0, 7.25, 11.5, 46.5, 50.75, 55.0]:
		for y in [12.2, 21.6]:
			room.add_prop("vx_mu_ped_alcove", at(x, y), 0, 0.0, Vector2(102, 14))
	figures.append(["concord", "holt", at(29, 4.6)])
	if OS.has_environment("LINEUP"):
		figures = [["space", "nebula", at(23.0, 36.4)], ["planet", "worm", at(27.2, 36.4)], ["outlaw", "ivy", at(30.0, 36.4)], ["concord", "holt", at(34.0, 36.4)], ["outlaw", "greenwing", at(39.8, 36.4)]]
	for e in figures:
		var hot := {"space": [2.4, Color(0.75, 0.88, 1.0), 1.0], "planet": [2.3, Color(1.0, 0.92, 0.8), 0.9], "outlaw": [1.7, Color(1.0, 0.82, 0.58), 1.1], "concord": [3.4, Color(1.0, 0.95, 0.86), 1.2]}
		room.cosy.append([e[2], T * hot[e[0]][0], hot[e[0]][1], hot[e[0]][2]])
		if e[0] != "outlaw":
			room.add_prop("vx_at_fx_none", e[2], 0, 0.0, Vector2(76, 50))
	for x in [13.4, 44.6]:
		for y in [12.7, 17.4, 22.1, 26.8]:
			room.add_prop(nm("pillar"), at(x, y), 0, 0.0, Vector2(20, 16))
			room.cosy.append([at(x, y + 0.6), T * 1.7, Color(1.0, 0.8, 0.5), 0.9])

## The long screen: every story has its niche.
func _build_stories():
	var y := at(0, SCREEN_Y).y
	for k in GROUPS_AT:
		var keys: Array = Data.STORY_GROUPS[k].keys
		var w := MAIN_V if k == "main" else PANEL_V
		var x: float = at(GROUPS_AT[k], 0).x
		var box := Rect2(x, y - 8.0, (POST_V * 2.0 + w * keys.size()) * V, 16.0)
		room.solids.append(box)
		room.add_prop(nm("post"), Vector2(x + POST_V * 0.5 * V, y), 0, 0.0, Vector2.ZERO, 0.0, y + 0.3)
		x += POST_V * V
		for key in keys:
			var p := Vector2(x + w * 0.5 * V, y)
			room.add_prop(nm("story_main" if k == "main" else "story"), p, 0)
			tales.append([key, p, w * 0.5])
			x += w * V
		room.add_prop(nm("post"), Vector2(x + POST_V * 0.5 * V, y), 0, 0.0, Vector2.ZERO, 0.0, y + 0.3)
		_exhibit("stories:" + k, box.get_center() + Vector2(0, 26.0), box)
		room.cosy.append([box.get_center() + Vector2(0, 10.0), T * (3.6 if keys.size() > 3 else 2.2), Color(1.0, 0.9, 0.72), 1.0])

## A thing standing on step k of the steps at p, u voxels east of the middle.
func _on_step(p: Vector2, k: int, u: float) -> Array:
	return [p + Vector2(u, -STEP_Y[k]) * V, STEP_Z[k] * V, p.y + 0.5 - 0.1 * k]

## Something to read about, at p; box: what it stands in or on.
func _exhibit(wing: String, p: Vector2, box = null):
	room.add_station("exhibit", p, r, room.g.museum.title(wing))
	room.stations[-1].merge({"wing": wing, "box": box})      # base_reach.gd: the furniture it belongs to

## The hall in another of its looks: every piece has a twin (museum.py STYLES).
func wear(k: String):
	var old := "vx_mu_%s_" % look
	look = k
	for list in [r.statics, room.props, room.wwalls]:
		for e in list:
			if str(e[0]).begins_with(old):
				e[0] = nm(str(e[0]).trim_prefix(old))
	room.relight(room.g.home.theme())
	room.baked_scale = Vector2.ZERO

# ------------------------------------------------------------- its visitors

func _let_in(n: int):
	rng.seed = hash([room.g.museum.st().got.size(), int(Time.get_unix_time_from_system()) / 600])
	var free: Array = range(SPOTS.size())
	for i in range(mini(n, SPOTS.size() - 4)):
		var s: int = free.pop_at(rng.randi() % free.size())
		guests.append({"kind": Bots.VISITORS[i % Bots.VISITORS.size()], "p": SPOTS[s][0], "face": (SPOTS[s][1] - SPOTS[s][0]).angle(), "spot": s, "way": [],
			"stay": rng.randf_range(1.0, STAY[1]), "t": rng.randf() * 9.0})

## The nearest point of the walk to a spot.
static func on_walk(q: Vector2) -> Vector2:
	var a := WALK.position
	var b := WALK.end
	var c := q.clamp(a, b)
	if not WALK.has_point(q) and c != q:
		return c
	var best := Vector2(a.x, q.y)
	for e in [Vector2(b.x, q.y), Vector2(q.x, a.y), Vector2(q.x, b.y)]:
		if q.distance_squared_to(e) < q.distance_squared_to(best):
			best = e
	return best

## How far along the walk a point on it lies, clockwise from its corner.
static func along(q: Vector2) -> float:
	var w: Vector2 = WALK.size
	var d: Vector2 = q - WALK.position
	if d.y <= 0.01:
		return d.x
	if d.x >= w.x - 0.01:
		return w.x + d.y
	if d.y >= w.y - 0.01:
		return w.x + w.y + (w.x - d.x)
	return 2.0 * w.x + w.y + (w.y - d.y)

## From spot a to spot b: out to the walk, the shorter way round it, and off again.
static func way(a: int, b: int) -> Array:
	var from: Vector2 = SPOTS[a][2] if SPOTS[a][2] != null else SPOTS[a][0]
	var to: Vector2 = SPOTS[b][2] if SPOTS[b][2] != null else SPOTS[b][0]
	var p := on_walk(from)
	var q := on_walk(to)
	var w: Vector2 = WALK.size
	var full := 2.0 * (w.x + w.y)
	var s0 := along(p)
	var ahead := fposmod(along(q) - s0, full)
	var out: Array = [from, p]
	var turns := [[0.0, WALK.position], [w.x, Vector2(WALK.end.x, WALK.position.y)], [w.x + w.y, WALK.end], [2.0 * w.x + w.y, Vector2(WALK.position.x, WALK.end.y)]]
	var mid: Array = []
	for c in turns:
		var d := fposmod(float(c[0]) - s0, full)
		if ahead <= full * 0.5 and d > 0.0 and d < ahead:
			mid.append([d, c[1]])
		elif ahead > full * 0.5 and d > ahead:
			mid.append([full - d, c[1]])
	mid.sort_custom(func(x, y): return x[0] < y[0])
	for c in mid:
		out.append(c[1])
	out.append_array([q, to, SPOTS[b][0]])
	return out

func step(dt: float):
	for n in guests:
		n.t += dt
		if (n.way as Array).is_empty():
			n.stay -= dt
			n.face = rotate_toward(float(n.face), (SPOTS[n.spot][1] - n.p).angle(), dt * 3.0)
			if n.stay <= 0.0:
				var taken: Array = guests.map(func(o): return o.spot)
				var open: Array = range(SPOTS.size()).filter(func(i): return not taken.has(i))
				var to: int = open[rng.randi() % open.size()]
				n.way = way(int(n.spot), to)
				n.spot = to
				n.stay = rng.randf_range(STAY[0], STAY[1])
			continue
		var d: Vector2 = n.way[0] - n.p
		if d.length() < 0.06:
			n.way.pop_front()
			continue
		n.face = rotate_toward(float(n.face), d.angle(), dt * 5.0)
		if absf(angle_difference(float(n.face), d.angle())) > 0.6:
			continue
		# it waits for you, and for whoever is right in front
		var next: Vector2 = n.p + d.normalized() * 0.9
		if at(next.x, next.y).distance_to(room.player.p) < 20.0 and at(n.p.x, n.p.y).distance_to(room.player.p) > 14.0:
			continue
		n.p = (n.p as Vector2).move_toward(n.way[0], SPEED * dt)

const INK := Color(0, 0, 0, 1)

## A model made to fit wide x tall voxels, standing at p.
func _small(v, m: String, p: Vector2, wide: float, tall: float, lift: float, order: float):
	var s = v.sprite(m)
	if s == null:
		return
	var d := Voxel.dims(s)
	var high: float = float(s.get("depth", 16)) * float(s.get("fine", 1.0))
	v.put(m, p, 0.0, minf(minf(wide / maxf(d.x, d.y), tall / high), 1.0), INK, lift, order)

func draw(v):
	var g = room.g
	var t: float = room.t
	# a toy of every ship you have flown, and a cradle for the rest
	for e in places:
		if room.visible_at(e[1], 60.0, 80.0):
			v.put("vx_mu_cradle", e[1], 0.0, BIG, INK, e[2], e[3])
			if has("ships", e[0]):
				v.put("vx_mu_big_" + e[0], e[1], SHIP_FACE, 1.0, INK, e[2] + 1.5 * BIG, e[3] + 0.02)
	for e in crests:
		if room.visible_at(e[1], 60.0, 60.0):
			v.put(e[0], e[1], 0.0, 0.42, INK, 33.0 * V, e[1].y + 0.5)
	# raw ore, a specimen of each
	for n in range(Data.RAW):
		if not has("ores", n):
			continue
		var a := _on_step(at(ORE.x, ORE.y), n / 11, -43.0 + 8.6 * (n % 11))
		if room.visible_at(a[0], 40.0, 30.0):
			v.put("vx_mu_ore_%d" % n, a[0], 0.0, 1.0, INK, a[1], a[2])
	# your work by kind, a plaque in front of each
	var kinds_of: Array = Data.WORKS.keys()
	for n in range(kinds_of.size()):
		var a := _on_step(at(WORK.x, WORK.y), n / 4, -34.5 + 23.0 * (n % 4))
		if not room.visible_at(a[0], 40.0, 30.0):
			continue
		var rank: int = g.museum.plaque(kinds_of[n])
		v.put("vx_mu_medal_%d" % rank, a[0] + Vector2(6.0, 2.5) * V, 0.0, 1.0, INK, a[1], a[2] + 0.04)
		if rank > 0:
			_small(v, str(Data.WORKS[kinds_of[n]].model), a[0] + Vector2(-4.5, -0.5) * V, 11.0, 10.0, a[1], a[2] + 0.02)
	# the stories: what is left of each, and a lamp a mission
	for e in tales:
		if not room.visible_at(e[1], 50.0, 60.0):
			continue
		var c: Array = g.museum.chapters(e[0])
		for i in range(c[1]):
			v.put("vx_mu_lamp_" + ("on" if i < c[0] else "off"), e[1] + Vector2((i - (c[1] - 1) * 0.5) * minf(3.6, (e[2] * 2.0 - 3.0) / c[1]) * V, 7.4), 0.0, 1.0, INK, 7.8 * V, e[1].y + 0.3)
		if has("stories", e[0]):
			_small(v, str(Data.STORY_MODEL[e[0]]), e[1] + Vector2(0, 1.0), e[2] * 2.0 - 7.0, 12.0, 10.0 * V, e[1].y + 0.2)
		if c[0] > 0:
			v.add_light(e[1] + Vector2(0, 12), 26.0, 46.0, Color(1.0, 0.8, 0.5), 0.35 + 0.55 * c[0] / c[1])
	for c in CASES:
		var p := at(c[0].x, c[0].y)
		if not room.visible_at(p, 60.0, 30.0):
			continue
		var list: Array = g.museum.ids(str(c[1]))
		for i in range(list.size()):
			if not has(str(c[1]), list[i]):
				continue
			var m := str(g.museum.about(str(c[1]), str(list[i])).model)
			var s = v.sprite(m)
			if s == null:
				continue
			var d := Voxel.dims(s)
			var top: float = float(s.get("depth", 16)) * float(s.get("fine", 1.0))
			var k := minf(minf(9.0 / maxf(d.x, d.y), 11.0 / top), 1.0)
			var on := p + Vector2((i - 1) * 10.0 * V, 0)
			var back := true
			if list.size() > 3:                             # two rows of small things
				var wide := maxi(4, ceili(list.size() / 2.0))
				k *= 0.72 * 4.0 / wide
				back = i < wide
				on = p + Vector2(((i % wide) - (wide - 1) * 0.5) * 30.4 / wide, -3.0 if back else 3.6) * V
			v.put(m, on, PI * 0.5 if m.begins_with("vx_bot") else 0.0, k, Color(0, 0, 0.05, 1), 10.5 * V, p.y + 0.3 + (0.0 if back else 0.1))
		v.add_light(p + Vector2(0, 14), 34.0, 70.0, Color(1.0, 0.92, 0.8), 0.8)
	# treasures of the stations and of three places, on stands
	var all: Array = Data.SPECIALS + Data.PLACES.keys()
	for i in range(all.size()):
		var own := i < Data.SPECIALS.size()
		var q := at(TREASURES[i].x, TREASURES[i].y)
		if not has("specials" if own else "places", all[i]) or not room.visible_at(q, 50.0, 40.0):
			continue
		var m: String = Keepsakes.MODEL + str(all[i]) if own else str(Data.PLACES[all[i]].model)
		var s = v.sprite(m)
		if s == null:
			continue
		var d := Voxel.dims(s)
		var k := minf(26.0 / maxf(d.x, d.y), 1.0)
		v.put(m, q, 0.0, k, INK, 9.0 * V, q.y + 0.3)
		if own:
			Keepsakes.put_part(v, m, q, 0.0, k, INK, 9.0 * V, q.y + 0.3, t)
	for e in figures:
		var d: Array = PEDS[e[0]]
		var p: Vector2 = e[2]
		v.put(d[0], p, 0.0, d[1], INK, 0.0, p.y)
		var top: float = float(d[2]) * V
		if e[1] == e[1].to_upper():
			continue
		var trophy: bool = e[0] in ["space", "planet"]
		v.put(("vx_gb_trophy_" if trophy else "vx_mu_out_") + e[1], p, 0.0, d[3], INK, top, p.y + 0.02)
		v.add_light(p + Vector2(0, 30), top + 40.0, 110.0 if trophy else 84.0, Color(1.0, 0.92, 0.8), 1.0)
		if trophy:
			g.giants._figure_air(v, p, top, V * float(d[3]), e[1], p.y, t)
	for x in [25.4, 32.4]:
		var p := at(x, 1.1)
		v.put("vx_mu_flag_concord", p, 0.0, 2.0, INK, 8.0, p.y)
		v.add_light(p + Vector2(0, 20), 40.0, 70.0, Color(1.0, 0.9, 0.75), 1.0)
	# cards you won, and the flags
	var board := at(BOARD.x, BOARD.y)
	if room.visible_at(board, 100.0, 60.0):
		var who: Array = g.museum.ids("cards")
		for i in range(who.size()):
			if has("cards", who[i]):
				v.put("vx_mu_card_" + str(who[i]), board + Vector2((CARDS_V - 24.0 + 8.0 * i) * V, 6.0), 0.0, 1.0, INK, 14.0 + 4.0 * V, board.y + 5.3)
		var fl: Array = Data.FLAGS.keys()
		for i in range(fl.size()):
			if has("flags", fl[i]):
				v.put("vx_mu_flag_" + str(fl[i]), board + Vector2(FLAGS_V[i] * V, 6.0), 0.0, 0.85, INK, 12.0, board.y + 5.0)
	for n in guests:
		var p := at(n.p.x, n.p.y)
		if not room.visible_at(p, 30.0, 40.0):
			continue
		var there: Vector2 = SPOTS[n.spot][1] - n.p if (n.way as Array).is_empty() else Vector2.from_angle(float(n.face))
		var close: bool = room.player.p.distance_to(p) < 44.0
		var head: float = (room.player.p - p).angle() if close else there.angle() + (0.35 * sin(float(n.t) * 0.7) if (n.way as Array).is_empty() else 0.0)
		Bots.draw(v, str(n.kind), p, float(n.face), head, float(n.t), room.floor_z(p), p.y + 0.1, false, float(n.t) * 0.1)
