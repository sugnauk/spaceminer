extends "res://src/onfoot/pastimes.gd"
## What people do with their time on a station's decks (onfoot/pastimes.gd): a
## few scenes a floor by its size, on open deck away from doors, lifts, seats
## and queues, and the crowd finds its way round them. A mothership and a
## criminal base have cards and repairs alone. None with the Swarm.

const PLANS := ["ease", "music", "cards", "photo", "fix", "paint", "cards", "fix"]
const ROUGH := ["cards", "fix"]          # where nobody is on holiday
const TOWN := ["cards", "music", "fix"]  # and Gallows Rock
const DeckDay := preload("res://src/stations/deck_day.gd")
const TILES := 700                       # floor a scene has to itself
const MOST := 14

var grid := false                # the crowd finds its way over tiles; at Gallows Rock it keeps to lanes

func _init(room, seed_: int):
	super(room)
	rng.seed = seed_ ^ 0x51d3
	mix = room.crowd.mix
	if not room.crowd.has_method("path"):
		return
	var plan: Array = TOWN if room.den else (PLANS if room.day != null else ROUGH)
	if room.day is DeckDay:
		plan = ROUGH if not room.day.way.has("own") else []
	if plan.is_empty():
		return
	grid = room.crowd.has_method("way")
	for f in range(room.FLOORS.size()):
		if room.crowd.floors[f].size() < 6:
			continue
		var many := clampi(roundi(room.crowd.way(f)[1].size() / float(TILES)), 1, MOST) if grid else 2
		for i in range(many):
			var kind: String = plan[(i + f * 2) % plan.size()]
			for _try in range(600):
				var p := _somewhere(f)
				if _room(f, p, KINDS[kind][2]):
					_place(f, kind, p)
					break

func _somewhere(f: int) -> Vector2:
	if not grid:
		return s.crowd._anywhere(f) + Vector2(0, rng.randf_range(-90.0, 90.0))
	var ids: Array = s.crowd.way(f)[1]
	return (s.crowd.way(f)[0] as AStar2D).get_point_position(ids[rng.randi() % ids.size()])

func _place(f: int, kind: String, p: Vector2):
	var e := add(kind, p)
	e["fl"] = f
	if bool(KINDS[kind][3]):
		s.solids.append_array(solids(e))
	# the crowd walks round it: there is a way on every side (_room)
	var way: Array = s.crowd.way(f) if grid else [null, []]
	var r := _rect(p, KINDS[kind][2])
	for id in way[1].duplicate():
		if r.has_point((way[0] as AStar2D).get_point_position(id)):
			(way[0] as AStar2D).remove_point(id)
			way[1].erase(id)
	for n in s.crowd.floors[f]:           # whoever was in the way starts somewhere else
		if r.grow(6.0).has_point(n.p):
			s.crowd._leave(n)
			n.p = _somewhere(f)
			n.home = n.p
			n.bot_p = n.p
			n.moving = false
			n.state = "idle"
			n.t = rng.randf_range(0.0, 2.0)

static func _rect(p: Vector2, size: Vector2) -> Rect2:
	return Rect2(p - size * 0.5, size)

func _room(f: int, p: Vector2, size: Vector2) -> bool:
	var r := _rect(p, size)
	var wide := r.grow(s.T * 0.9)
	# the corners and the middle first: most places fail there
	for q in [p, wide.position, wide.end, Vector2(wide.position.x, wide.end.y), Vector2(wide.end.x, wide.position.y)]:
		if s.blocked(q, 5.0):
			return false
	for e in list:
		if int(e.fl) == f and (e.p as Vector2).distance_to(p) < 260.0:
			return false
	for l in s.lifts:
		if int(l.fl) == f and (l.p as Vector2).distance_to(p) < 120.0:
			return false
	for q in s.spots[f]:
		if r.grow(10.0).has_point(q.p):
			return false
	for q in s.queues[f]:
		for at in q.slots:
			if r.grow(12.0).has_point(at):
				return false
	for k in s.keepers:
		if int(k.fl) == f and (k.room as Rect2).intersects(wide):
			return false
	for d in s.displays:
		if int(d.fl) == f and wide.has_point(d.p):
			return false
	if s.get("trams") != null and not _clear_deck(p, size):
		return false
	var z: float = s.floor_z(p)
	var step := 12.0
	var y := wide.position.y
	while y <= wide.end.y:
		var x := wide.position.x
		while x <= wide.end.x:
			var q := Vector2(x, y)
			if s.floor_of(q) != f or s.blocked(q, 5.0) or absf(s.floor_z(q) - z) > 0.5:
				return false
			x += step
		y += step
	if not grid and range(s.LANES.size()).any(func(k): return absf(s.lane_y(f, k) - p.y) < size.y * 0.5 + 16.0):
		return false
	# nothing tall stands before it
	return not s.props[f].any(func(pr): return absf((pr[1] as Vector2).x - p.x) < size.x * 0.5 + 24.0 and (pr[1] as Vector2).y > p.y and (pr[1] as Vector2).y - p.y < size.y * 0.5 + 60.0)

## On a deck with trams: off the rails and platforms, and out from under the
## landmarks (a dish reaches far over the floor you can walk on).
func _clear_deck(p: Vector2, size: Vector2) -> bool:
	if not s.plan.has("marks"):      # the tube: no room for it there; in the streets of a small station there is
		return s.plan.has("foot")
	for tr in s.trams:
		for k in range(tr.pts.size() - 1):
			if Geometry2D.get_closest_point_to_segment(p, tr.pts[k], tr.pts[k + 1]).distance_to(p) < size.length() * 0.5 + 100.0:
				return false
	for m in s.plan.marks:
		if not str(m[0]) in ["garden", "court"] and Rect2(s.at(0, m[1], m[2]), Vector2(m[3], m[4]) * s.T).grow(20.0).intersects(_rect(p, size)):
			return false
	return true

func lift(p: Vector2) -> float:
	return s.floor_z(p)

func order(p: Vector2) -> float:
	return s.char_order(p)

func seen(e: Dictionary, r: float) -> bool:
	return int(e.fl) == s.fl and s.visible_at(e.p, r, s.floor_z(e.p))
