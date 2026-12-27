extends RefCounted
## The museum's hall at your home base: one great room west of the common room.
## home_base.gd builds it as a room, module "museum"; what is in it comes from
## careers/museum.gd (g.museum), and grows in front of you. Models:
## art/voxel/pipeline/museum.py. Reading and the curator's desk: museum_ui.gd.
##
##   the stage     the leviathan's skeleton; the bones you still have to find
##                 stand in light
##   north wall    the ships you have flown, as models on steps; Broadside cards;
##                 flags of the war behind the curator's desk
##   west side     the giant beasts (giants.gd's toy figures), those of space
##                 in a second row and behind the stage
##   south side    raw ore on steps, cases with what the giants of space left, relics and gifts
##   stands        what great stations sell and nobody else (between the cases too)
##
## Its visitors are robots (service_bots.gd). They keep to the walk round the
## hall (walk) and leave it for one of its spots at a time.

const Voxel := preload("res://src/art/voxel.gd")
const Keepsakes := preload("res://src/stations/keepsakes.gd")
const Parts := preload("res://src/art/ship_parts.gd")
const Bots := preload("res://src/stations/service_bots.gd")
const Data := preload("res://src/careers/museum.gd")
const T := 24.0
const V := 1.5
const AIR := {"day": [Color(0.92, 0.98, 1.08), 1.5], "night": [Color(0.55, 0.62, 0.85), 0.55], "old": [Color(1.0, 0.8, 0.58), 0.95]}      # the light between the lamps
const STEP_Y := [-9.0, -1.0, 7.0]        # museum.py: each step's middle (north) and height
const STEP_Z := [6.0, 12.0, 18.0]
const SHIPS_X := [6.0, 12.4]
const FRAMES_AT := [Vector2(21.5, 0.15)]
## The bones, far side first, and how much nearer than the stage each counts.
const BONES := ["rods_w", "rods_e", "far_fin", "fluke", "tail", "back", "ribs", "neck", "jaw", "skull", "antlers", "near_fin"]
const GHOST := Color(0.35, 0.85, 1.0)
const FLAGS_AT := [Vector2(28.7, 0.2), Vector2(30.4, 0.2), Vector2(32.1, 0.2)]
const DESK := Vector2(30.2, 2.6)
## Two ways to lay the hall out (tiles from its corner). beasts: the giants of
## planets, then those of space; treasures: Data.SPECIALS, then PLACES; walk:
## the way round it, and spots off it where a visitor stops: [spot, where it
## looks, the point on the way there or null].
const PLANS := {
	"open": {"ring": Rect2i(14, 5, 5, 8), "stage": null, "ore": Vector2(4.9, 15.0),
		"beasts": [Vector2(20.2, 6.6), Vector2(23.4, 6.6), Vector2(26.6, 6.6), Vector2(20.2, 11.4), Vector2(23.4, 11.4), Vector2(26.6, 11.4),
			Vector2(3.2, 6.6), Vector2(6.4, 6.6), Vector2(9.6, 6.6), Vector2(12.8, 6.6), Vector2(3.2, 11.4), Vector2(6.4, 11.4), Vector2(9.6, 11.4), Vector2(12.8, 11.4)],
		"treasures": [Vector2(15.2, 7.0), Vector2(17.8, 7.0), Vector2(15.2, 11.0), Vector2(17.8, 11.0), Vector2(18.9, 1.8), Vector2(24.1, 1.8), Vector2(16.5, 15.0), Vector2(25.8, 15.0), Vector2(31.6, 7.4), Vector2(31.6, 9.6), Vector2(31.6, 11.8)],
		"cases": [[Vector2(10.4, 15.0), "deep"], [Vector2(13.6, 15.0), "relics"], [Vector2(19.4, 15.0), "oruun"], [Vector2(22.6, 15.0), "thessil"]],
		"benches": [], "pillars": [], "plants": [Vector2(1.2, 0.9), Vector2(32.4, 16.4), Vector2(27.2, 0.7), Vector2(1.0, 16.4)],
		"walk": Rect2(1.35, 9.0, 28.15, 4.2),
		"spots": [[Vector2(3.2, 8.7), Vector2(3.2, 6.6), null], [Vector2(6.4, 8.7), Vector2(6.4, 6.6), null], [Vector2(9.6, 8.7), Vector2(9.6, 6.6), null], [Vector2(12.8, 8.7), Vector2(12.8, 6.6), null], [Vector2(20.2, 8.7), Vector2(20.2, 6.6), null], [Vector2(26.6, 8.7), Vector2(26.6, 6.6), null],
			[Vector2(3.2, 13.0), Vector2(3.2, 11.4), null], [Vector2(9.6, 13.0), Vector2(9.6, 11.4), null], [Vector2(25.0, 13.0), Vector2(25.0, 11.4), null],
			[Vector2(5.4, 3.1), Vector2(6.0, 1.0), Vector2(16.5, 3.1)], [Vector2(12.4, 3.1), Vector2(12.4, 1.0), Vector2(16.5, 3.1)], [Vector2(21.5, 3.1), Vector2(21.5, 0.2), Vector2(16.5, 3.1)],
			[Vector2(5.6, 13.4), Vector2(5.6, 15.0), null], [Vector2(13.0, 13.4), Vector2(13.4, 15.0), null], [Vector2(16.5, 13.4), Vector2(16.5, 15.0), null], [Vector2(19.8, 13.4), Vector2(19.4, 15.0), null], [Vector2(22.4, 13.4), Vector2(22.6, 15.0), null],
			[Vector2(30.1, 8.5), Vector2(31.6, 8.5), null], [Vector2(30.1, 10.7), Vector2(31.6, 10.7), null]]},
	"bones": {"ring": Rect2i(11, 6, 15, 7), "stage": Vector2(18.4, 9.4), "ore": Vector2(14.3, 15.0),
		"beasts": [Vector2(2.7, 5.4), Vector2(6.1, 5.4), Vector2(9.5, 5.4), Vector2(2.7, 9.6), Vector2(6.1, 9.6), Vector2(9.5, 9.6),
			Vector2(2.7, 13.8), Vector2(6.1, 13.8), Vector2(9.5, 13.8), Vector2(27.3, 7.6), Vector2(30.7, 7.6), Vector2(27.3, 11.9), Vector2(30.7, 11.9), Vector2(30.7, 16.0)],
		"treasures": [Vector2(25.4, 15.0), Vector2(27.1, 15.0), Vector2(28.8, 15.0)], "shelf": Vector2(21.0, 15.0),
		"cases": [[Vector2(19.2, 2.6), "deep"], [Vector2(21.8, 2.6), "relics"], [Vector2(24.4, 2.6), "oruun"], [Vector2(27.0, 2.6), "thessil"]],
		"benches": [], "pillars": [], "plants": [Vector2(1.2, 0.9), Vector2(1.0, 16.6)],
		"walk": Rect2(11.6, 6.4, 13.5, 6.0),
		"spots": [[Vector2(5.4, 3.0), Vector2(6.0, 1.0), Vector2(11.6, 3.0)], [Vector2(12.4, 3.0), Vector2(12.4, 1.0), null], [Vector2(20.8, 4.2), Vector2(20.8, 2.6), null], [Vector2(23.6, 4.2), Vector2(23.6, 2.6), null],
			[Vector2(14.8, 12.5), Vector2(18.4, 9.4), null], [Vector2(18.2, 12.6), Vector2(18.4, 9.4), null], [Vector2(21.6, 12.5), Vector2(18.4, 9.4), null], [Vector2(16.0, 6.2), Vector2(18.4, 9.4), null], [Vector2(21.0, 6.2), Vector2(18.4, 9.4), null],
			[Vector2(8.0, 7.5), Vector2(8.0, 5.4), null], [Vector2(4.4, 7.5), Vector2(4.4, 5.4), null], [Vector2(8.0, 11.7), Vector2(8.0, 9.6), null], [Vector2(4.4, 11.7), Vector2(4.4, 9.6), null],
			[Vector2(14.3, 13.5), Vector2(14.3, 15.0), null], [Vector2(19.6, 13.5), Vector2(19.6, 15.0), null], [Vector2(22.4, 13.5), Vector2(22.4, 15.0), null], [Vector2(28.9, 9.8), Vector2(28.9, 7.6), null]]}}
static var P: Dictionary = PLANS[OS.get_environment("MUSEUM_PLAN") if OS.has_environment("MUSEUM_PLAN") else "bones"]
const STAGE_K := 1.0
const SPEED := 1.5                       # tiles a second
const STAY := [5.0, 14.0]

var room                     # home_base.gd
var r: Dictionary
var look := "day"
var ships: Array = []        # hull keys on the steps
var stage_p := Vector2.ZERO
var guests: Array = []       # {kind, p (tiles), face, spot, way: [points], stay, t}
var rng := RandomNumberGenerator.new()

func _init(base, r_: Dictionary):
	room = base
	r = r_
	base.g.museum.look_round()
	look = str(base.g.museum.st().look)
	ships = base.g.museum.mine("ships")
	if ships.size() > Data.SHIP_ROOM:
		ships = ships.slice(ships.size() - Data.SHIP_ROOM)      # the newest hulls have the steps

func has(wing: String, id) -> bool:
	return room.g.museum.has(wing, id)

func nm(piece: String) -> String:
	return "vx_mu_%s_%s" % [look, piece]

func at(x: float, y: float) -> Vector2:
	return room.at(r, x, y)

## The floor tile lx, ly tiles from the room's corner.
func tile(lx: int, ly: int) -> String:
	var ring: Rect2i = P.ring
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
	return nm(["floor", "floor", "floor_v2", "floor", "floor_v3"][posmod(lx * 7 + ly * 13, 5)])

func build():
	var g = room.g
	if P.stage != null:
		stage_p = at(P.stage.x, P.stage.y)
		for k in range(3):
			var j: Dictionary = room.vox.sprite(nm("stage_%d" % k))
			room.add_prop(nm("stage_%d" % k), stage_p + Vector2(float(j.get("mid", 0.0)) * V * STAGE_K, 0), 0, 0.0, Vector2.ZERO, 0.0, stage_p.y - 70.0, STAGE_K)
		room.solids.append(Rect2(stage_p - Vector2(141, 45), Vector2(282, 90)))
		for x in [-4.0, 4.0]:                # it is long: from either end too
			_exhibit("bones", at(P.stage.x + x, P.stage.y + 2.6), room.solids[-1])
	for x in SHIPS_X:
		room.add_prop(nm("steps"), at(x, 1.0), 0, 0.0, Vector2(144, 40))
		_exhibit("ships", at(x, 2.6), room.solids[-1])
	room.add_prop(nm("steps"), at(P.ore.x, P.ore.y), 0, 0.0, Vector2(144, 40))
	_exhibit("ores", at(P.ore.x, P.ore.y - 1.5), room.solids[-1])
	if P.has("shelf"):
		room.add_prop(nm("steps"), at(P.shelf.x, P.shelf.y), 0, 0.0, Vector2(144, 40))
		_exhibit("specials", at(P.shelf.x, P.shelf.y - 1.5), room.solids[-1])
		room.cosy.append([at(P.shelf.x, P.shelf.y), T * 3.0, Color(1.0, 0.92, 0.8), 1.0])
	for q in FRAMES_AT:
		room.add_prop(nm("frames"), at(q.x, q.y), 0, 0.0, Vector2.ZERO, 16.0)
	_exhibit("cards", at(21.5, 1.6))
	for c in P.cases:
		room.add_prop(nm("case"), at(c[0].x, c[0].y), 0, 0.0, Vector2(50, 26))
		_exhibit(str(c[1]), at(c[0].x, c[0].y + 1.1), room.solids[-1])
	room.add_prop(nm("desk"), at(DESK.x, DESK.y), 0, 0.0, Vector2(74, 22))
	room.add_station("curator", at(DESK.x, DESK.y + 1.0), r, "%s, the curator" % Data.CURATOR)
	_exhibit("flags", at(27.6, 1.4))
	for q in P.pillars:
		room.add_prop(nm("pillar"), at(q.x, q.y), 0, 0.0, Vector2(20, 14))
	for q in P.plants:
		room.add_prop("vx_at_plant", at(q.x, q.y), int(r.slot), 0.0, Vector2(14, 12))
	for i in range(P.treasures.size()):
		var q: Vector2 = P.treasures[i]
		room.add_prop(nm("stand"), at(q.x, q.y), 0, 0.0, Vector2(28, 22))
		_exhibit("specials" if i < Data.SPECIALS.size() and not P.has("shelf") else "places", at(q.x - 1.0, q.y) if q.x > 30.0 else at(q.x, q.y + (1.0 if q.y < 14.0 else -1.0)), room.solids[-1])
		room.cosy.append([at(q.x, q.y), T * 1.4, Color(1.0, 0.9, 0.75), 0.9])
	for q in P.beasts:
		room.solids.append(Rect2(at(q.x, q.y) - Vector2(28, 19), Vector2(56, 38)))
		_exhibit("giants", at(q.x, q.y + (1.2 if q.y < 14.0 else -1.2)), room.solids[-1])
	room.add_prop("vx_at_rug", at(30.2, 4.3), room.FLOOR_SLOT, 0.0, Vector2.ZERO, 0.0, -9000.0 + at(30.2, 4.3).y)
	room.npcs.append({"p": at(DESK.x, 1.5), "bot": "ambrose", "busy": true, "face": PI * 0.5, "t": 0.0})
	_let_in(room.g.museum.visitors())
	# light: a pool on everything shown
	var warm: Color = Color(1.0, 0.86, 0.66) if look != "day" else Color(1.0, 0.95, 0.86)
	for x in [-3.0, 0.0, 3.0] if P.stage != null else []:
		room.cosy.append([at(P.stage.x + x, P.stage.y), T * 3.4, warm, 0.35 if look != "night" else 0.8])
	for x in SHIPS_X + [21.5]:
		room.cosy.append([at(x, 1.4), T * 2.8, warm, 1.0])
	for c in P.cases:
		room.cosy.append([at(c[0].x, c[0].y), T * 1.9, warm, 1.0])
	room.cosy.append([at(P.ore.x, P.ore.y), T * 3.0, warm, 1.0])
	for q in P.beasts:
		room.cosy.append([at(q.x, q.y), T * 1.8, warm, 0.9])
	room.cosy.append([at(30.2, 2.8), T * 2.2, Color(1.0, 0.75, 0.45), 1.0])

## A thing standing on step k of the steps at p, u voxels east of the middle.
func _on_step(p: Vector2, k: int, u: float) -> Array:
	return [p + Vector2(u, -STEP_Y[k]) * V, STEP_Z[k] * V, p.y + 0.5 - 0.1 * k]

## Something to read about, at p; box: what it stands in or on.
func _exhibit(wing: String, p: Vector2, box = null):
	room.add_station("exhibit", p, r, Data.WINGS[wing])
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
	var free: Array = range(P.spots.size())
	for i in range(mini(n, P.spots.size() - 4)):
		var s: int = free.pop_at(rng.randi() % free.size())
		guests.append({"kind": Bots.VISITORS[i % Bots.VISITORS.size()], "p": P.spots[s][0], "face": (P.spots[s][1] - P.spots[s][0]).angle(), "spot": s, "way": [],
			"stay": rng.randf_range(1.0, STAY[1]), "t": rng.randf() * 9.0})

## The nearest point of the walk to a spot.
static func on_walk(q: Vector2) -> Vector2:
	var walk: Rect2 = P.walk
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
static func along(q: Vector2) -> float:
	var w: Vector2 = P.walk.size
	var d: Vector2 = q - P.walk.position
	if d.y <= 0.01:
		return d.x
	if d.x >= w.x - 0.01:
		return w.x + d.y
	if d.y >= w.y - 0.01:
		return w.x + w.y + (w.x - d.x)
	return 2.0 * w.x + w.y + (w.y - d.y)

## From spot a to spot b: out to the walk, the shorter way round it, and off again.
static func way(a: int, b: int) -> Array:
	var from: Vector2 = P.spots[a][2] if P.spots[a][2] != null else P.spots[a][0]
	var to: Vector2 = P.spots[b][2] if P.spots[b][2] != null else P.spots[b][0]
	var p := on_walk(from)
	var q := on_walk(to)
	var w: Vector2 = P.walk.size
	var full := 2.0 * (w.x + w.y)
	var s0 := along(p)
	var ahead := fposmod(along(q) - s0, full)
	var out: Array = [from, p]
	var turns := [[0.0, P.walk.position], [w.x, Vector2(P.walk.end.x, P.walk.position.y)], [w.x + w.y, P.walk.end], [2.0 * w.x + w.y, Vector2(P.walk.position.x, P.walk.end.y)]]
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
	out.append_array([q, to, P.spots[b][0]])
	return out

func step(dt: float):
	for n in guests:
		n.t += dt
		if (n.way as Array).is_empty():
			n.stay -= dt
			n.face = rotate_toward(float(n.face), (P.spots[n.spot][1] - n.p).angle(), dt * 3.0)
			if n.stay <= 0.0:
				var taken: Array = guests.map(func(o): return o.spot)
				var open: Array = range(P.spots.size()).filter(func(i): return not taken.has(i))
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

func draw(v):
	var g = room.g
	var t: float = room.t
	# the beast on its stage
	if P.stage != null and room.visible_at(stage_p, 260.0, 90.0):
		var ghost: Color = v.energy(GHOST.darkened((0.6 if look == "day" else 0.68) + 0.06 * sin(t * 1.6)))
		for i in range(BONES.size()):
			var b: String = BONES[i]
			var j = v.sprite("vx_mu_bone_" + b)
			if j == null:
				continue
			var mid: Array = j.get("mid", [0.0, 0.0])
			v.put("vx_mu_bone_" + b, stage_p + Vector2(float(mid[0]), -float(mid[1])) * V * STAGE_K, 0.0, STAGE_K, Color(0, 0, 0, 1) if b.begins_with("rods") or has("bones", b) else ghost,
				5.0 * V * STAGE_K, stage_p.y + 30.0 + i * 0.02)
		v.add_light(stage_p + Vector2(-90, 60), 90.0, 220.0, Color(1.0, 0.94, 0.86), 0.28)
		v.add_light(stage_p + Vector2(90, 60), 90.0, 220.0, Color(1.0, 0.94, 0.86), 0.28)
	# the ships you have flown, as models
	for n in range(ships.size()):
		var a := _on_step(at(SHIPS_X[n / 15], 1.0), (n % 15) / 5, -38.0 + 19.0 * (n % 5))
		if not room.visible_at(a[0], 40.0, 30.0):
			continue
		var key := "vx_ship_" + str(ships[n])
		var s = v.sprite(key)
		if s == null:
			continue
		var d := Voxel.dims(s)
		Parts.put_hull(v, key, a[0], -0.42, minf(17.0 / d.x, 13.0 / d.y), Color(0, 0, 0, 1), a[1] + 2.0, a[2], Parts.state())
	# raw ore, a specimen of each
	for n in range(Data.RAW):
		if not has("ores", n):
			continue
		var a := _on_step(at(P.ore.x, P.ore.y), n / 11, -43.0 + 8.6 * (n % 11))
		if room.visible_at(a[0], 40.0, 30.0):
			v.put("vx_mu_ore_%d" % n, a[0], 0.0, 1.0, Color(0, 0, 0, 1), a[1], a[2])
	for c in P.cases:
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
			if list.size() > 3:                             # two rows of small things
				k *= 0.72
				on = p + Vector2(((i % 4) - 1.5) * 7.6, -3.0 if i < 4 else 3.6) * V
			v.put(m, on, PI * 0.5 if m.begins_with("vx_bot") else 0.0, k, Color(0, 0, 0.05, 1), 10.5 * V, p.y + 0.3 + (0.1 if i >= 4 else 0.0))
		v.add_light(p + Vector2(0, 14), 34.0, 70.0, Color(1.0, 0.92, 0.8), 0.8)
	# treasures of the stations and of three places, on stands or on steps of their own
	var all: Array = Data.SPECIALS + Data.PLACES.keys()
	for i in range(all.size()):
		var own := i < Data.SPECIALS.size()
		if not has("specials" if own else "places", all[i]):
			continue
		var a: Array
		var wide := 26.0
		if P.has("shelf") and own:
			a = _on_step(at(P.shelf.x, P.shelf.y), 0 if i < 4 else 2, -34.0 + 22.6 * (i % 4))
			wide = 14.0
		else:
			var q := at(P.treasures[i - (8 if P.has("shelf") else 0)].x, P.treasures[i - (8 if P.has("shelf") else 0)].y)
			a = [q, 9.0 * V, q.y + 0.3]
		if not room.visible_at(a[0], 50.0, 40.0):
			continue
		var m: String = Keepsakes.MODEL + str(all[i]) if own else str(Data.PLACES[all[i]].model)
		var s = v.sprite(m)
		if s == null:
			continue
		var d := Voxel.dims(s)
		var k := minf(wide / maxf(d.x, d.y), 1.0)
		v.put(m, a[0], 0.0, k, Color(0, 0, 0, 1), a[1], a[2])
		if own:
			Keepsakes.put_part(v, m, a[0], 0.0, k, Color(0, 0, 0, 1), a[1], a[2], t)
	var kinds: Array = g.museum.ids("giants")
	var spots: Array = P.beasts
	for n in range(mini(kinds.size(), spots.size())):
		var p := at(spots[n].x, spots[n].y)
		if room.visible_at(p, 90.0, 90.0):
			if has("giants", kinds[n]):
				g.giants.draw_figure(v, p, 0.0, str(kinds[n]), p.y, false, false, t)
			else:
				v.put(g.giants.TROPHY + "stand", p, 0.0, g.giants.TROPHY_K, Color(0, 0, 0, 1), 0.0, p.y)      # it waits
	# cards you won, and the flags
	var who: Array = g.museum.ids("cards")
	for i in range(who.size()):
		var p := at(FRAMES_AT[0].x, FRAMES_AT[0].y) + Vector2((-24.0 + 8.0 * i) * V, 1.0)
		if has("cards", who[i]) and room.visible_at(p, 30.0, 60.0):
			v.put("vx_mu_card_" + str(who[i]), p, 0.0, 1.0, Color(0, 0, 0, 1), 16.0 + 4.0 * V, p.y + 0.2)
	var fl: Array = Data.FLAGS.keys()
	for i in range(fl.size()):
		if has("flags", fl[i]):
			var p := at(FLAGS_AT[i].x, FLAGS_AT[i].y)
			v.put("vx_mu_flag_" + str(fl[i]), p, 0.0, 1.0, Color(0, 0, 0, 1), 12.0, p.y)
	for n in guests:
		var p := at(n.p.x, n.p.y)
		if not room.visible_at(p, 30.0, 40.0):
			continue
		var there: Vector2 = P.spots[n.spot][1] - n.p if (n.way as Array).is_empty() else Vector2.from_angle(float(n.face))
		var close: bool = room.player.p.distance_to(p) < 44.0
		var head: float = (room.player.p - p).angle() if close else there.angle() + (0.35 * sin(float(n.t) * 0.7) if (n.way as Array).is_empty() else 0.0)
		Bots.draw(v, str(n.kind), p, float(n.face), head, float(n.t), room.floor_z(p), p.y + 0.1, false, float(n.t) * 0.1)
