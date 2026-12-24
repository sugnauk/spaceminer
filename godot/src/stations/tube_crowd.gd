extends "res://src/stations/deck_crowd.gd"
## The crowd of a station with a tube: people keep to the area they are in, as
## no floor joins one to the next.

var tiles_of := []              # per area: walkable tile ids
var spots_of := []              # per area: {kind: its spots}
var now := 0                    # the area being filled or walked in

func _ready_lists(f: int):
	if not tiles_of.is_empty():
		return
	var w: int = room.FLOORS[f].grid.w
	for i in range(room.AREAS.size()):
		tiles_of.append([])
		spots_of.append({})
	for id in way(f)[1]:
		var a: int = room.area_of(Vector2(id % w + 0.5, id / w + 0.5))
		if a >= 0:
			tiles_of[a].append(id)
	for s in room.spots[f]:
		var a: int = room.area_of(s.p / room.T)
		if a >= 0:
			spots_of[a].get_or_add(str(s.kind), []).append(s)

func _anywhere(f: int) -> Vector2:
	_ready_lists(f)
	var ids: Array = tiles_of[now]
	return room.player.p if ids.is_empty() else (way(f)[0] as AStar2D).get_point_position(ids[rng.randi() % ids.size()])

func _free_spot(f: int, kind: String, who := "") -> Dictionary:
	_ready_lists(f)
	var list: Array = spots_of[now].get(kind, [])
	if kind == "sit" and not list.is_empty() and or_rng.randf() < SHARE_TABLE:
		var c := _company(list, who)
		if not c.is_empty():
			return c
	for _try in range(mini(8, list.size())):
		var s: Dictionary = list[rng.randi() % list.size()]
		if s.taken == null or kind == "lift":
			return s
	return {}

func _start(n: Dictionary):
	now = (now + 1) % room.AREAS.size()
	super(n)

func choose(n: Dictionary):
	now = maxi(0, room.area_of(n.p / room.T))
	super(n)

## Queues are few: only ones in this area.
func _join_queue(n: Dictionary, stand: bool) -> bool:
	var f := int(n.fl)
	var all: Array = room.queues[f]
	room.queues[f] = all.filter(func(q): return room.area_of(q.slots[0] / room.T) == now)
	var ok: bool = not room.queues[f].is_empty() and super(n, stand)
	room.queues[f] = all
	return ok
