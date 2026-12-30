extends RefCounted
## The Vharr at work in their own capital (scene.brood_yard, on surface.gd):
## haulers and tenders in its working yards (m.haul, city_plan.gd). The Vharr
## keep no hours, so their city has no city_day.gd: this goes on day and night.
##   - A worker takes a load from a heap or a crate, carries it to a vat, a
##     brood or a bed of fungus, puts it down and goes back for the next.
##   - A tender goes from one growing thing to another and stays a while.
##   - They stop and look at you when you come close, then get on with it.
## Nobody here fights, talks or can be hurt: they aren't in the scene's `npcs`.
## Models: art/voxel/pipeline/vharr_brood.py (vx_vh_worker, vx_vh_tender).

const Gen := preload("res://src/planets/surface_gen.gd")
const T := 24.0
const WORKERS := 5                # on each terrace of a yard
const TENDERS := 2
const SPEED := {"worker": 34.0, "tender": 24.0}
const NEAR := 46.0                # they look up when you are this close
## What there is to take from, and what it goes to.
const FROM := ["vx_vn_crate", "vx_vn_heap", "vx_hh_feeder", "vx_vn_artery"]
const TO := ["vx_vn_vat", "vx_sm_vat", "vx_sm_eggs", "vx_hh_growth", "vx_hh_trough", "vx_hh_md_garden", "vx_om_broodcradle", "vx_fl_shroom"]

var s                             # the scene
var yards: Array = []             # {r (tiles), grid, from: [points], to: [points]}
var folk: Array = []              # {k, p, face, walk, moving, load, t, path, yard, i}
var rng := RandomNumberGenerator.new()

func _init(scene):
	s = scene
	rng.seed = int(s.site.get("seed", 1)) ^ 0x7b2d
	for r: Rect2i in s.map.get("haul", []):
		var levels := {}
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				if s.map.ramp[y * Gen.W + x] == 0 and s.map.block[y * Gen.W + x] == 0:
					levels[int(s.map.lv[y * Gen.W + x])] = true
		for l in levels:
			_yard(r, l)

## A terrace of a yard, if there is something to carry and somewhere to take it.
func _yard(r: Rect2i, level: int):
	var y := {"r": r, "grid": AStarGrid2D.new(), "from": [], "to": []}
	var grid: AStarGrid2D = y.grid
	grid.region = r
	grid.cell_size = Vector2(T, T)
	grid.offset = Vector2(T, T) * 0.5
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	for ty in range(r.position.y, r.end.y):
		for tx in range(r.position.x, r.end.x):
			var c := Gen.centre(Vector2i(tx, ty))
			grid.set_point_solid(Vector2i(tx, ty), s.map.ramp[ty * Gen.W + tx] != 0 or int(s.map.lv[ty * Gen.W + tx]) != level or s.blocked(c, 9.0))
	var box := Rect2(r.position * T, r.size * T)
	for pr in s.props:
		if not box.has_point(pr[1]):
			continue
		var nm := str(pr[0])
		var way := "from" if FROM.any(func(q): return nm.begins_with(q)) else ("to" if TO.any(func(q): return nm.begins_with(q)) else "")
		if way != "":
			var t := _beside(y, Gen.tile_of(pr[1]))
			if t.x >= 0:
				y[way].append([t, pr[1]])
	_joined(y)
	if y.from.is_empty() or y.to.is_empty():
		return
	yards.append(y)
	for i in range(WORKERS + TENDERS):
		_one(y, "worker" if i < WORKERS else "tender")

## The free tile nearest to a thing.
func _beside(y: Dictionary, at: Vector2i) -> Vector2i:
	var best := Vector2i(-1, -1)
	var bd := INF
	for dy in range(-1, 5):
		for dx in range(-3, 4):
			var t := at + Vector2i(dx, dy)
			var d := Vector2(dx, dy - 1.5).length()
			if d < bd and y.grid.is_in_boundsv(t) and not y.grid.is_point_solid(t):
				bd = d
				best = t
	return best

## Only places that can be walked to from most of the others.
func _joined(y: Dictionary):
	var all: Array = y.from + y.to
	var most: Array = []
	for a in all:
		if most.any(func(q): return q[0] == a[0]):
			continue
		var l: Array = all.filter(func(b): return a[0] == b[0] or not y.grid.get_id_path(a[0], b[0]).is_empty())
		if l.size() > most.size():
			most = l
	for k in ["from", "to"]:
		y[k] = y[k].filter(func(a): return most.any(func(b): return is_same(a, b)))

## One of them, somewhere along its way already.
func _one(y: Dictionary, k: String):
	var a: Array = y.to[rng.randi() % y.to.size()]
	var n := {"k": k, "yard": y, "i": folk.size(), "p": Gen.centre(a[0]), "face": PI * 0.5, "walk": rng.randf() * 40.0, "moving": false, "load": false, "t": 0.0, "path": [], "at": a}
	folk.append(n)
	_next(n)
	for _i in range(rng.randi() % maxi(1, n.path.size())):
		n.p = n.path.pop_front()

## Where to now: for a worker a heap, then something that needs it.
func _next(n: Dictionary):
	var y: Dictionary = n.yard
	var l: Array = y.to
	if n.k == "worker":
		n.load = not n.load if n.at in y.from or n.load else false
		l = y.to if n.load else y.from
	var to: Array = l[rng.randi() % l.size()]
	n.path = Array(y.grid.get_point_path(Gen.tile_of(n.p), to[0])).slice(1)
	n.at = to
	n.t = rng.randf_range(0.8, 1.8) if n.k == "worker" else rng.randf_range(4.0, 11.0)

func step(dt: float):
	for n in folk:
		n.moving = false
		var you: Vector2 = s.player.p - n.p
		if you.length() < NEAR:
			n.face = rotate_toward(n.face, you.angle(), dt * 5.0)
			continue
		if n.path.is_empty():
			n.face = rotate_toward(n.face, ((n.at[1] as Vector2) - n.p).angle(), dt * 5.0)
			n.t -= dt
			if n.t <= 0.0:
				_next(n)
			continue
		var d: Vector2 = n.path[0] - n.p
		var go: float = SPEED[n.k] * dt
		if d.length() <= go:
			n.p = n.path.pop_front()
			continue
		n.moving = true
		n.walk += go
		n.face = rotate_toward(n.face, d.angle(), dt * 7.0)
		n.p += d.normalized() * go

func draw(v):
	for n in folk:
		if not s.visible_at(n.p, 50.0):
			continue
		var m: String = "vx_vh_" + n.k
		if n.moving:
			m += ("_cw%d" if n.load else "_w%d") % posmod(int(n.walk / 11.0), 4)
		elif n.load:
			m += "_c"
		v.put(m, n.p, n.face, 1.0, Color(0, 0, 0, 1), s.ground_lift(n.p) + maxf(0.0, 0.5 * sin(s.t * 1.6 + n.i * 2.0)), n.p.y)

func shade():
	for n in folk:
		if s.visible_at(n.p, 50.0):
			s._shadow(n.p, 11.0, 0.6)
