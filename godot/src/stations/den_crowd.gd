extends "res://src/stations/station_crowd.gd"
## The crowd at Gallows Rock: as in every stacked hall, but with a day of its
## own (den_day.gd). MORE of them come out at night only.

const MORE := 1.6

func _init(r, seed_ := 777):
	super(r, seed_)
	for f in range(floors.size()):
		var k: int = roundi((floors[f] as Array).size() * MORE)
		for i in range(k):
			var n := make_npc(f)
			n["owl"] = float(i) / k
			floors[f].append(n)
			npcs.append(n)
			_start(n)

## The lane to walk along from p.
func _lane(p: Vector2) -> int:
	return 0 if room.is_up(p) else room.near_lane(p)

func path(f: int, from: Vector2, to: Vector2, ofs := 0.0) -> Array:
	var a := _lane(from)
	return pull(f, from, [Vector2(from.x, room.lane_y(f, a) + ofs * 0.5)] + route(f, a, from.x, _lane(to), to.x, ofs * 0.5) + [to])

func _go(n: Dictionary, to: Vector2, tail := []) -> bool:
	var f: int = room.floor_of(n.p)
	if room.floor_of(to) != f:
		return false
	n.path = path(f, n.p, to, float(n.lofs)) + tail
	n.lane = _lane(to)
	n.state = "walk"
	return true

## Somewhere on the floor's lanes.
func _anywhere(f: int) -> Vector2:
	for _i in range(10):
		var p := Vector2(rng.randf_range(5.0, room.floor_w(f) - 3.0) * room.T, room.lane_y(f, 1 + rng.randi() % 3) + rng.randf_range(-12.0, 12.0))
		if not room.blocked(p, 7.0) and room._stair_k(p) < 0.0:
			return p
	return Vector2(room.floor_w(f) * 0.5 * room.T, room.lane_y(f, 1))

func _to_bed(n: Dictionary) -> bool:
	var s := _free_spot(int(n.fl), "lift")
	if s.is_empty() or not _go(n, s.p):
		return false
	n.spot = s
	return true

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
	if room.day != null:
		if n.has("rt"):
			room.day.next(n)
			return
		if n.has("duty"):
			room.day.beat(n)
			return
		if room.day.sleeps(n) and _to_bed(n):
			return
	super(n)
