extends RefCounted
## The museum's hall at your home base, west of the common room. home_base.gd
## builds it as a room, module "museum"; what is in it comes from
## careers/museum.gd (g.museum), and grows in front of you. It has four sizes,
## bought one after another (museum.gd STEPS); museum_plans.gd says where
## everything stands in each.
## Models: art/voxel/pipeline/museum.py, the stands, big shelves and outlaws
## pedestals.py, the toy ships museum_ships.py.
## Reading and the curator's desk: museum_ui.gd.
##
##   the middle    a stage in three steps with every giant you beat (giants.gd's
##                 toy figures); an empty stand waits for the rest. In the great
##                 hall those of space stand in a ring, those of planets in a row
##   the sides     an alcove for each outlaw, once you have the wings
##   the top       in the great hall, the captain you beat in the last war
##   north wall    a place for every ship in the game, by maker (Data.shelves())
##   south of it   the long screen: a niche for every story, with what is left
##                 of it once it is over and a lamp for each mission
##   south side    your work by kind with its plaques, raw ore, cases, Broadside
##                 cards and flags of the war
##   the rest      what great stations sell and nobody else, the curator, and
##                 three things from places you have been
##
## Its visitors are robots (service_bots.gd). They keep to the walk round the
## middle and leave it for one of the plan's spots at a time.

const Voxel := preload("res://src/art/voxel.gd")
const Keepsakes := preload("res://src/stations/keepsakes.gd")
const Bots := preload("res://src/stations/service_bots.gd")
const Data := preload("res://src/careers/museum.gd")
const Plans := preload("res://src/stations/museum_plans.gd")
const T := 24.0
const V := 1.5
const AIR := {"day": [Color(0.92, 0.98, 1.08), 1.5], "night": [Color(0.55, 0.62, 0.85), 0.55], "old": [Color(1.0, 0.8, 0.58), 0.95]}      # the light between the lamps
const STEP_Y := [-9.0, -1.0, 7.0]        # museum.py: each step's middle (north) and height
const STEP_Z := [6.0, 12.0, 18.0]
## Sizes ending in _V are voxels. The shelves, front to back: museum.py's, and
## the great hall's own (pedestals.py RACK) with toys nearly twice as long.
const RACK := {"y": [-16.0, -8.0, 0.0, 8.0, 16.0], "z": [5.0, 10.0, 15.0, 20.0, 25.0], "wide": 18.0, "deep": 22.0, "at": 1.5, "model": "rack", "toy": "vx_mu_ship_", "k": 1.0, "crest": [21.0, 27.5, 0.3]}
const BIG_RACK := {"y": [-48.0, -32.0, -16.0, 0.0, 16.0, 32.0, 48.0], "z": [4.0, 8.0, 12.0, 16.0, 20.0, 24.0, 28.0], "wide": 34.0, "deep": 57.0, "at": 3.7, "model": "bigrack", "toy": "vx_mu_big_", "k": 1.85, "crest": [56.0, 33.0, 0.42]}
const END_V := 3.0
const SHIP_FACE := -0.2
const ROW := 3.125                                  # tiles from one step of the stage to the next (museum.py DAIS_D)
const ROW_Z := [27.0, 15.0, 3.0]                     # back to front
const APART := 3.2
const PANEL_V := 20.0
const MAIN_V := 22.0
const POST_V := 4.0
const CASES := ["deep", "relics", "oruun", "thessil"]
const CARDS_V := -25.5
const FLAGS_V := [14.0, 30.0, 46.0]
## The stands: model, its scale, how high its top is (voxels), the figure's scale, what stops you (units), its light: tiles, colour, strength.
const STANDS := {"space": ["vx_pd_space", 1.0, 17.0, 0.95, Vector2(96, 56), 2.4, Color(0.75, 0.88, 1.0), 1.0],
	"planet": ["vx_gb_trophy_stand", 0.95, 22.8, 0.95, Vector2(76, 50), 2.3, Color(1.0, 0.92, 0.8), 0.9],
	"outlaw": ["vx_pd_outlaw", 1.0, 21.0, 1.0, Vector2(36, 32), 1.7, Color(1.0, 0.82, 0.58), 1.1],
	"captain": ["vx_pd_", 1.0, 21.0, 1.0, Vector2(108, 82), 3.4, Color(1.0, 0.95, 0.86), 1.2]}
const GLASS := Vector2(9.2, 6.4)                    # half the round middle, in tiles (pedestals.py WELL)
const RING := Vector2(12.2, 9.4)                    # where the giants of space stand round it
const SIDE := 4.75                                  # tiles from one planet's giant to the next
const SPEED := 1.5                       # tiles a second
const STAY := [5.0, 14.0]

var room                     # home_base.gd
var r: Dictionary
var look := "day"
var pl: Dictionary           # museum_plans.gd: where everything stands
var rk: Dictionary = RACK    # the shelves it has
var glass := false           # the middle is a window
var places: Array = []       # every hull's cradle: [hull, p, lift, order]
var crests: Array = []       # the makers', over their shelves: [model, p]
var figures: Array = []      # every giant's place on the stage: [kind, p, lift]
var stands: Array = []       # every boss with a stand of its own: [wing, who, p, STANDS key]
var tales: Array = []        # every story's niche: [key, p, half its width (voxels)]
var guests: Array = []       # {kind, p (tiles), face, spot, way: [points], stay, t}
var rng := RandomNumberGenerator.new()

func _init(base, r_: Dictionary):
	room = base
	r = r_
	base.g.museum.look_round()
	look = str(base.g.museum.st().look)
	var n: int = base.g.museum.size()
	pl = Plans.PLANS[n]
	glass = n == Plans.PLANS.size() - 1
	if pl.has("big"):
		rk = BIG_RACK

func has(wing: String, id) -> bool:
	return room.g.museum.has(wing, id)

func nm(piece: String) -> String:
	return "vx_mu_%s_%s" % [look, piece]

func at(x: float, y: float) -> Vector2:
	return room.at(r, x, y)

## The floor tile lx, ly tiles from the room's corner.
func tile(lx: int, ly: int) -> String:
	var plain := nm(["floor", "floor", "floor_v2", "floor", "floor_v3"][posmod(lx * 7 + ly * 13, 5)])
	if not pl.has("ring"):
		var c: Vector2 = pl.middle
		var near := Vector2(clampf(c.x, lx, lx + 1), clampf(c.y, ly, ly + 1))
		return "" if glass and ((near - c) / (GLASS + Vector2(0.15, 0.15))).length() < 1.0 else plain      # none under the glass, nor what its rim covers
	var ring: Rect2i = pl.ring
	var e := ring.end - Vector2i.ONE
	var on_x := lx >= ring.position.x and lx <= e.x
	var on_y := ly >= ring.position.y and ly <= e.y
	var w := lx == ring.position.x
	var ea := lx == e.x
	var n := ly == ring.position.y
	var s := ly == e.y
	if on_x and on_y and (w or ea) and (n or s):
		return nm("inlay_" + ("s" if n else "n") + ("e" if w else "w"))
	if on_x and (n or s):
		return nm("inlay_h")
	if on_y and (w or ea):
		return nm("inlay_v")
	return plain

func build():
	_build_shelves()
	if pl.has("stage"):
		_build_stage()
	else:
		_build_ring()
	if pl.has("outlaws"):
		_build_wings()
	for e in stands:
		_stand(e)
	_build_stories()
	var warm: Color = Color(1.0, 0.86, 0.66) if look != "day" else Color(1.0, 0.95, 0.86)
	for q in [[pl.ore, "ores"], [pl.work, "works"]]:
		room.add_prop(nm("steps"), at(q[0].x, q[0].y), 0, 0.0, Vector2(144, 40))
		_exhibit(q[1], at(q[0].x, q[0].y + 1.15), room.solids[-1])
		room.cosy.append([at(q[0].x, q[0].y), T * 3.0, warm, 1.0])
	for i in range(CASES.size()):
		var c: Vector2 = pl.cases[i]
		room.add_prop(nm("case"), at(c.x, c.y), 0, 0.0, Vector2(50, 26))
		_exhibit(CASES[i], at(c.x, c.y + 1.1), room.solids[-1])
		room.cosy.append([at(c.x, c.y), T * 1.9, warm, 1.0])
	var board := at(pl.board.x, pl.board.y)
	var desk: Vector2 = pl.desk
	room.add_prop(nm("screen"), board, 0, 0.0, Vector2(168, 14))
	room.add_prop(nm("frames"), board + Vector2(CARDS_V * V, 5.0), 0, 0.0, Vector2.ZERO, 14.0)
	_exhibit("cards", board + Vector2(CARDS_V * V, 26.0), room.solids[-1])
	_exhibit("flags", board + Vector2(FLAGS_V[1] * V, 26.0), room.solids[-1])
	room.cosy.append([board, T * 3.2, warm, 0.9])
	room.add_prop(nm("desk"), at(desk.x, desk.y), 0, 0.0, Vector2(74, 22))
	room.add_station("curator", at(desk.x, desk.y + 1.0), r, "%s, the curator" % Data.CURATOR)
	room.add_prop("vx_at_rug", at(desk.x, desk.y + 1.7), room.FLOOR_SLOT, 0.0, Vector2.ZERO, 0.0, -9000.0 + at(0, desk.y + 1.7).y)
	room.npcs.append({"p": at(desk.x, desk.y - 1.1), "bot": "ambrose", "busy": true, "face": PI * 0.5, "t": 0.0})
	room.cosy.append([at(desk.x, desk.y), T * 2.2, Color(1.0, 0.75, 0.45), 1.0])
	for q in pl.benches:
		room.add_prop(nm("bench"), at(q.x, q.y), 0, 0.0, Vector2(52, 16))
	for q in pl.plants:
		room.add_prop("vx_at_plant", at(q.x, q.y), int(r.slot), 0.0, Vector2(14, 12))
	for i in range(pl.treasures.size()):
		var q: Vector2 = pl.treasures[i]
		room.add_prop(nm("stand"), at(q.x, q.y), 0, 0.0, Vector2(28, 22))
		_exhibit("specials" if i < Data.SPECIALS.size() else "places", at(q.x, q.y + 1.0), room.solids[-1])
		room.cosy.append([at(q.x, q.y), T * 1.4, Color(1.0, 0.9, 0.75), 0.9])
	_let_in(room.g.museum.visitors())

## The north wall: a bay for each maker, as many columns wide as it needs.
func _build_shelves():
	var all: Array = room.g.museum.shelves()
	var cols: Array = all.map(func(b): return ceili(b.hulls.size() / float(rk.y.size())))
	var first := 0
	for run in pl.racks:
		var wide := END_V                                 # voxels, uprights and all
		for i in range(first, int(run[1])):
			wide += cols[i] * float(rk.wide) + END_V
		var x: float = at(run[0], 0).x - (wide * V if first > 0 else 0.0)
		var y := at(0, float(rk.at)).y
		room.solids.append(Rect2(x, y - float(rk.deep) * V, wide * V, float(rk.deep) * V * 2.0))
		var solid: Rect2 = room.solids[-1]
		room.add_prop(nm(rk.model + "_end"), Vector2(x + END_V * 0.5 * V, y), 0)
		x += END_V * V
		for i in range(first, int(run[1])):
			for c in range(cols[i]):
				room.add_prop(nm(rk.model), Vector2(x + (c + 0.5) * float(rk.wide) * V, y), 0)
			for k in range(all[i].hulls.size()):
				var step: int = k / int(cols[i])
				places.append([all[i].hulls[k], Vector2(x + (k % int(cols[i]) + 0.5) * float(rk.wide) * V, y - float(rk.y[step]) * V), float(rk.z[step]) * V, y + 0.5 - 0.1 * step])
			var mid: float = x + cols[i] * float(rk.wide) * V * 0.5
			_exhibit("ships:%d" % i, Vector2(mid, y + float(rk.deep) * V + 15.0), Rect2(x, solid.position.y, cols[i] * float(rk.wide) * V, solid.size.y))
			for q in ([-46.0, 40.0] if pl.has("big") else [0.0]):
				room.cosy.append([Vector2(mid, y + q), T * (2.6 if q == 0.0 else 2.6 + 0.5 * cols[i]), Color(1.0, 0.94, 0.84), 1.0])
			if str(Data.SHELVES[i]) != "":
				crests.append(["vx_sl_crest_" + str(Data.SHELVES[i]).get_slice(" ", 0).to_lower(), Vector2(mid, y - float(rk.crest[0]) * V)])
			x += (cols[i] * float(rk.wide) + END_V) * V
			room.add_prop(nm(rk.model + "_end"), Vector2(x - END_V * 0.5 * V, y), 0)
		first = int(run[1])

## The middle: three steps, fewest giants at the back.
func _build_stage():
	var kinds: Array = room.g.museum.ids("giants")
	var n := kinds.size()
	var rows := [n / 3, (n + 1) / 3, (n + 2) / 3]
	var i := n
	for row in range(3):
		var p := at(pl.stage.x, pl.stage.y + (row - 1) * ROW)
		for k in range(3):
			room.add_prop(nm("dais_%d_%s" % [row, "wme"[k]]), p + Vector2((k - 1) * 104.0 * V, 0), 0, 0.0, Vector2.ZERO, 0.0, p.y - 34.0, 1.006)      # a touch over each other: no seam
		i -= int(rows[row])                               # the first of them stand in front
		for k in range(rows[row]):
			figures.append([kinds[i + k], p + Vector2((k - (rows[row] - 1) * 0.5) * APART * T, -2.0), ROW_Z[row] * V])
			room.cosy.append([figures[-1][1], T * 1.8, Color(1.0, 0.92, 0.8), 0.9])
	var c := at(pl.stage.x, pl.stage.y)
	var half := Vector2(156.0, 75.0) * V
	room.solids.append(Rect2(c - half, half * 2.0))
	for q in [Vector2(-0.6, 1.0), Vector2(0.0, 1.0), Vector2(0.6, 1.0), Vector2(-0.5, -1.0), Vector2(0.5, -1.0), Vector2(-1.0, -0.5), Vector2(-1.0, 0.5), Vector2(1.0, -0.5), Vector2(1.0, 0.5)]:
		_exhibit("giants", c + Vector2(q.x * half.x, q.y * half.y) + Vector2(signf(q.x) if absf(q.x) == 1.0 else 0.0, signf(q.y) if absf(q.y) == 1.0 else 0.0) * 15.0, room.solids[-1])

## The great hall's middle: the giants of space round it, those of planets in a row, the captain you beat at the top.
func _build_ring():
	var c := at(pl.middle.x, pl.middle.y)
	r.statics.append([nm("window" if glass else "rose"), c, 0.0, 0, 0.0, -9500.0 + c.y])      # a prop so wide would throw a square shade
	if glass:
		room.obs_views.append(Rect2(c - GLASS * T, GLASS * T * 2.0).grow(T * 1.2))
	var all: Array = room.g.museum.ids("giants")
	var space: Array = all.filter(func(k): return Data.DEEP.has(k))
	for i in range(space.size()):
		var a := (i + 0.5) * TAU / space.size()
		stands.append(["giants", space[i], c + Vector2(sin(a) * RING.x, -cos(a) * RING.y) * T, "space"])
	var rest: Array = all.filter(func(k): return not Data.DEEP.has(k))
	for i in range(rest.size()):
		var u := i - (rest.size() - 1) * 0.5
		stands.append(["giants", rest[i], at(pl.row.x + u * SIDE, pl.row.y - u * u * 0.2), "planet"])
	for k in room.g.museum.mine("captains").slice(0, 1):      # nobody waits for a war you did not fight
		stands.append(["captains", k, at(pl.captain.x, pl.captain.y), "captain"])

## The outlaws' alcoves, six each side, and the pillars before them.
func _build_wings():
	var w: Dictionary = pl.outlaws
	var all: Array = room.g.museum.ids("outlaws")
	for i in range(all.size()):
		var row := 0 if i % 6 < 3 else 1
		var x: float = w.x[(0 if i < 6 else 3) + i % 3]
		room.add_prop(nm("alcove"), at(x, w.wall[row]), 0, 0.0, Vector2(102, 14))
		stands.append(["outlaws", all[i], at(x, w.y[row]), "outlaw"])
	for x in pl.pillars[0]:
		for y in pl.pillars[1]:
			room.add_prop(nm("pillar"), at(x, y), 0, 0.0, Vector2(20, 16))
			room.cosy.append([at(x, y + 0.6), T * 1.7, Color(1.0, 0.8, 0.5), 0.9])

func _stand(e: Array):
	var d: Array = STANDS[e[3]]
	room.add_prop(str(d[0]) + (str(Data.CAPTAINS[e[1]].fac) if e[3] == "captain" else ""), e[2], 0, 0.0, d[4], 0.0, null, d[1])
	room.cosy.append([e[2], T * float(d[5]), d[6], d[7]])
	_exhibit("%s:%s" % [e[0], e[1]], e[2] + Vector2(0, float(d[4].y) * 0.5 + 15.0), room.solids[-1])

## The long screen: every story has its niche.
func _build_stories():
	var y := at(0, float(pl.screen)).y
	for k in pl.groups:
		var keys: Array = Data.STORY_GROUPS[k].keys
		var w := MAIN_V if k == "main" else PANEL_V
		var x: float = at(pl.groups[k], 0).x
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
	var free: Array = range(pl.spots.size())
	for i in range(mini(n, pl.spots.size() - 4)):
		var s: int = free.pop_at(rng.randi() % free.size())
		guests.append({"kind": Bots.VISITORS[i % Bots.VISITORS.size()], "p": pl.spots[s][0], "face": (pl.spots[s][1] - pl.spots[s][0]).angle(), "spot": s, "way": [],
			"stay": rng.randf_range(1.0, STAY[1]), "t": rng.randf() * 9.0})

## The nearest point of the walk to a spot.
func on_walk(q: Vector2) -> Vector2:
	var walk: Rect2 = pl.walk
	var a := walk.position
	var b := walk.end
	var c := q.clamp(a, b)
	if not walk.has_point(q) and c != q:
		return c
	var best := Vector2(a.x, q.y)
	for e in [Vector2(b.x, q.y), Vector2(q.x, a.y), Vector2(q.x, b.y)]:
		if q.distance_squared_to(e) < q.distance_squared_to(best):
			best = e
	return best

## How far along the walk a point on it lies, clockwise from its corner.
func along(q: Vector2) -> float:
	var walk: Rect2 = pl.walk
	var w: Vector2 = walk.size
	var d: Vector2 = q - walk.position
	if d.y <= 0.01:
		return d.x
	if d.x >= w.x - 0.01:
		return w.x + d.y
	if d.y >= w.y - 0.01:
		return w.x + w.y + (w.x - d.x)
	return 2.0 * w.x + w.y + (w.y - d.y)

## From spot a to spot b: out to the walk, the shorter way round it, and off again.
func way(a: int, b: int) -> Array:
	var walk: Rect2 = pl.walk
	var from: Array = [pl.spots[a][0]] + pl.spots[a][2]
	var to: Array = [pl.spots[b][0]] + pl.spots[b][2]
	to.reverse()
	var p := on_walk(from[-1])
	var q := on_walk(to[0])
	var w: Vector2 = walk.size
	var full := 2.0 * (w.x + w.y)
	var s0 := along(p)
	var ahead := fposmod(along(q) - s0, full)
	var out: Array = from.slice(1) + [p]
	var turns := [[0.0, walk.position], [w.x, Vector2(walk.end.x, walk.position.y)], [w.x + w.y, walk.end], [2.0 * w.x + w.y, Vector2(walk.position.x, walk.end.y)]]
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
	out.append_array([q] + to)
	return out

func step(dt: float):
	for n in guests:
		n.t += dt
		if (n.way as Array).is_empty():
			n.stay -= dt
			n.face = rotate_toward(float(n.face), (pl.spots[n.spot][1] - n.p).angle(), dt * 3.0)
			if n.stay <= 0.0:
				var taken: Array = guests.map(func(o): return o.spot)
				var open: Array = range(pl.spots.size()).filter(func(i): return not taken.has(i))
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
			v.put("vx_mu_cradle", e[1], 0.0, rk.k, INK, e[2], e[3])
			if has("ships", e[0]):
				v.put(rk.toy + e[0], e[1], SHIP_FACE, 1.0, INK, e[2] + 1.5 * float(rk.k), e[3] + 0.02)
	for e in crests:
		if room.visible_at(e[1], 60.0, 60.0):
			v.put(e[0], e[1], 0.0, rk.crest[2], INK, float(rk.crest[1]) * V, e[1].y + 0.5)
	# raw ore, a specimen of each
	for n in range(Data.RAW):
		if not has("ores", n):
			continue
		var a := _on_step(at(pl.ore.x, pl.ore.y), n / 11, -43.0 + 8.6 * (n % 11))
		if room.visible_at(a[0], 40.0, 30.0):
			v.put("vx_mu_ore_%d" % n, a[0], 0.0, 1.0, INK, a[1], a[2])
	# your work by kind, a plaque in front of each
	var kinds_of: Array = Data.WORKS.keys()
	for n in range(kinds_of.size()):
		var a := _on_step(at(pl.work.x, pl.work.y), n / 4, -34.5 + 23.0 * (n % 4))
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
	for n in range(CASES.size()):
		var c: String = CASES[n]
		var p := at(pl.cases[n].x, pl.cases[n].y)
		if not room.visible_at(p, 60.0, 30.0):
			continue
		var list: Array = g.museum.ids(c)
		for i in range(list.size()):
			if not has(c, list[i]):
				continue
			var m := str(g.museum.about(c, str(list[i])).model)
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
		var q := at(pl.treasures[i].x, pl.treasures[i].y)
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
		if room.visible_at(e[1], 90.0, 110.0):
			if has("giants", e[0]):
				g.giants.draw_figure(v, e[1], e[2], str(e[0]), e[1].y, false, false, t)
			else:
				v.put(g.giants.TROPHY + "stand", e[1], 0.0, g.giants.TROPHY_K, INK, e[2], e[1].y)      # it waits
	for e in stands:
		if has(e[0], e[1]) and room.visible_at(e[2], 120.0, 50.0):
			var d: Array = STANDS[e[3]]
			var top: float = float(d[2]) * V
			v.put((g.giants.TROPHY if e[0] == "giants" else "vx_pd_boss_") + str(e[1]), e[2], 0.0, d[3], INK, top, e[2].y + 0.02)
			v.add_light(e[2] + Vector2(0, 30), top + 40.0, 110.0 if e[0] == "giants" else 84.0, Color(1.0, 0.92, 0.8), 1.0)
			if e[0] == "giants":
				g.giants._figure_air(v, e[2], top, V * float(d[3]), str(e[1]), e[2].y, t)
	# cards you won, and the flags
	var board := at(pl.board.x, pl.board.y)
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
		var there: Vector2 = pl.spots[n.spot][1] - n.p if (n.way as Array).is_empty() else Vector2.from_angle(float(n.face))
		var close: bool = room.player.p.distance_to(p) < 44.0
		var head: float = (room.player.p - p).angle() if close else there.angle() + (0.35 * sin(float(n.t) * 0.7) if (n.way as Array).is_empty() else 0.0)
		Bots.draw(v, str(n.kind), p, float(n.face), head, float(n.t), room.floor_z(p), p.y + 0.1, false, float(n.t) * 0.1)
