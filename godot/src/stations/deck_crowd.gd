extends "res://src/stations/station_crowd.gd"
## The crowd of a deck_room.gd: the same people doing the same things, but
## finding their way over the deck's grid instead of along fixed lanes, so it
## works on a floor of any shape.

const FAR := 1500.0             # people further off than this stand still

var ways := {}                  # floor -> [AStar2D, walkable tile ids]
var fleet := ""

func _init(r, seed_ := 777):
	super(r, seed_)

func way(f: int) -> Array:
	if ways.has(f):
		return ways[f]
	var grid = room.FLOORS[f].grid
	var a := AStar2D.new()
	var ids: Array = []
	for y in range(grid.h):
		for x in range(grid.w):
			if grid.at(x, y) == grid.VOID:
				continue
			var p: Vector2 = room.at(f, x + 0.5, y + 0.5)
			if room.blocked(p, 6.0):
				continue
			a.add_point(y * grid.w + x, p)
			if grid.at(x, y) == grid.FLOOR:
				ids.append(y * grid.w + x)
	for y in range(grid.h):
		for x in range(grid.w):
			var i: int = y * grid.w + x
			if not a.has_point(i):
				continue
			var e: bool = a.has_point(i + 1) and grid.open(x, y, grid.E)
			var s: bool = a.has_point(i + grid.w) and grid.open(x, y, grid.S)
			if e:
				a.connect_points(i, i + 1)
			if s:
				a.connect_points(i, i + grid.w)
			if e and s and a.has_point(i + grid.w + 1) and grid.open(x + 1, y, grid.S) and grid.open(x, y + 1, grid.E):
				a.connect_points(i, i + grid.w + 1)
				a.connect_points(i + 1, i + grid.w)
	ways[f] = [a, _joined(a, ids)]
	return ways[f]

## Without the closed-off corners: whoever started in one would stand there for good.
func _joined(a: AStar2D, ids: Array) -> Array:
	var part := {}
	var sizes: Array = []
	for i in ids:
		if part.has(i):
			continue
		var todo: Array = [i]
		part[i] = sizes.size()
		var n := 0
		while not todo.is_empty():
			n += 1
			for k in a.get_point_connections(todo.pop_back()):
				if not part.has(k):
					part[k] = sizes.size()
					todo.append(k)
		sizes.append(n)
	return ids.filter(func(i): return sizes[part[i]] * 10 >= part.size())

## The walkable tile next to a point, on the same level.
func tile_at(f: int, p: Vector2) -> int:
	var a: AStar2D = way(f)[0]
	var grid = room.FLOORS[f].grid
	var q := Vector2(p.x / room.T, (p.y - room.oy(f)) / room.T)
	var z: float = grid.height(q)
	var best := -1
	var bd := INF
	for y in range(floori(q.y) - 2, floori(q.y) + 3):
		for x in range(floori(q.x) - 2, floori(q.x) + 3):
			var i: int = y * grid.w + x
			if x < 0 or x >= grid.w or not a.has_point(i):
				continue
			var c := Vector2(x + 0.5, y + 0.5)
			var d := c.distance_to(q) + (8.0 if absf(grid.height(c) - z) > grid.STEP else 0.0)
			if d < bd:
				bd = d
				best = i
	return best

## The way from a to b as a few straight stretches ([] when there is none).
func path(f: int, from: Vector2, to: Vector2, ofs := 0.0) -> Array:
	var a: AStar2D = way(f)[0]
	var i := tile_at(f, from)
	var j := tile_at(f, to)
	if i < 0 or j < 0:
		return []
	var pts := a.get_point_path(i, j)
	if pts.is_empty():
		return []
	var out: Array = []
	var here := from
	var k := 0
	while k < pts.size():
		var n := k
		while n + 1 < pts.size() and n - k < 24 and _straight(f, here, pts[n + 1]):
			n += 1
		here = pts[n]
		# spread people over the width of the way, not all on one line
		var side := here + Vector2(ofs * 0.4, ofs * 0.4)
		out.append(side if n + 1 < pts.size() and not room.blocked(side, 6.0) else here)
		k = n + 1
	return out

## Something was put down after people came: nobody stands in it, and the ways go round it.
func make_way(put: Array):
	ways.clear()
	for n in npcs:
		if not n.spot.is_empty() or not n.q.is_empty() or not put.any(func(r): return r.grow(6.0).has_point(n.p)):
			continue
		Circle.leave(n)
		n["there"] = false
		n.path = []
		n.state = "idle"
		n.p = _anywhere(int(n.fl))
		n.bot_p = n.p + Vector2(10, 4)

func _straight(f: int, p: Vector2, q: Vector2) -> bool:
	var a: AStar2D = way(f)[0]
	var grid = room.FLOORS[f].grid
	var o: float = room.oy(f)
	if not grid.sees(Vector2(p.x, p.y - o) / room.T, Vector2(q.x, q.y - o) / room.T):
		return false
	var n := ceili(p.distance_to(q) / 9.0)
	for k in range(1, n):
		var c := p.lerp(q, float(k) / n)
		if not a.has_point(floori((c.y - o) / room.T) * grid.w + floori(c.x / room.T)) or room.blocked(c, 5.0):
			return false
	return true

func _go(n: Dictionary, to: Vector2, tail := []) -> bool:
	var p := path(int(n.fl), n.p, to, float(n.lofs))
	if p.is_empty():
		return false
	n.path = p + tail
	n.state = "walk"
	return true

func _walk_up(n: Dictionary, to: Vector2, _lane: int) -> bool:
	return _go(n, to, [to])

func _anywhere(f: int) -> Vector2:
	var ids: Array = way(f)[1]
	if ids.is_empty():
		return room.player.p
	return (way(f)[0] as AStar2D).get_point_position(ids[rng.randi() % ids.size()])

func _start(n: Dictionary):
	var f: int = n.fl
	var want := _pick(n)
	if want == "queue" and _join_queue(n, true):
		return
	n.p = _anywhere(f)
	n.state = "idle"
	n.t = rng.randf_range(0.0, 3.0)
	if rng.randf() < 0.85 and want in ["sit", "browse", "lean", "watch"]:
		var s := _free_spot(f, want, people(n))
		if not s.is_empty():
			s.taken = n
			n.spot = s
			n.p = s.p
			n.home = s.p
			n.face = float(s.face)
			n.state = "act"
			n.t = rng.randf_range(0.5, _stay(str(s.kind)))
	n.bot_p = n.p + Vector2(10, 4)

func step(dt: float, f: int):
	super(dt, f)

## How high the floor is only matters for those not already off to one side.
func _in_view(p: Vector2) -> bool:
	var v: Rect2 = room.view_rect
	return p.x >= v.position.x - 40.0 and p.x < v.end.x + 40.0 and super(p)

func step_npc(n: Dictionary, dt: float):
	if not n.vis and (n.p as Vector2).distance_squared_to(room.player.p) > FAR * FAR:
		return
	super(n, dt)

func _leave(n: Dictionary):
	Circle.leave(n)
	if not n.q.is_empty():
		var q: Dictionary = n.q
		if int(n.qi) >= 0 and is_same(q.occ[int(n.qi)], n):
			q.occ[int(n.qi)] = null
		n.q = {}
		n.qi = -1
	elif not n.spot.is_empty() and is_same(n.spot.taken, n):
		n.spot.taken = null
	n.spot = {}
	n.path = []

func _join_queue(n: Dictionary, stand: bool) -> bool:
	var qs: Array = room.queues[int(n.fl)] if not n.has("errand") else room.regulars.counters(n)
	for _try in range(mini(4, qs.size() * 2)):
		var q: Dictionary = qs[rng.randi() % qs.size()]
		var free: int = q.occ.find(null)
		if free < 0:
			continue
		if not stand and not _go(n, q.slots[free], [q.slots[free]]):
			continue
		q.occ[free] = n
		n.q = q
		n.qi = free
		n.spot = {}
		if stand:
			n.p = q.slots[free]
			n.home = n.p
			n.face = float(q.face)
			n.state = "act"
			n.t = _stay("queue")
			n.bot_p = n.p
		return true
	return false

## Home to bed, or out of the picture by a lift.
func _to_bed(n: Dictionary) -> bool:
	var l: Array = room.day.doors.filter(func(p): return (p as Vector2).distance_squared_to(n.p) < 490000.0)
	if not l.is_empty():
		var p: Vector2 = l[int(n.id) % l.size()]
		if room.day._area(p) == room.day._area(n.p) and _go(n, p, [p]):
			n.spot = {"kind": "lift", "p": p, "face": PI * 0.5, "taken": null}
			return true
	var s := _free_spot(int(n.fl), "lift")
	if not s.is_empty() and _go(n, s.p, [s.p]):
		n.spot = s
		return true
	return false

func _reappear(n: Dictionary):
	if room.day != null:
		if n.has("rt"):
			room.day.next(n)
			return
		if room.day.sleeps(n):
			n.t = rng.randf_range(5.0, 15.0)
			return
	super(n)

func choose(n: Dictionary):
	var f: int = n.fl
	if room.day != null:
		if n.has("rt"):
			room.day.next(n)
			return
		if n.has("duty"):
			room.day.beat(n)
			return
		if room.day.sleeps(n) and _to_bed(n):
			return
	if or_rng.randf() < CHAT and _chat(n):
		return
	var want := _pick(n)
	if want == "queue":
		if _join_queue(n, false):
			return
		want = "browse"
	if want != "wander":
		var s := _spot_for(n, want)
		if not s.is_empty() and _go(n, s.p, s.get("via", []) + [s.p]):
			s.taken = n
			n.spot = s
			return
	n.spot = {}
	if not _go(n, _anywhere(f)):
		n.state = "idle"
		n.t = 2.0
