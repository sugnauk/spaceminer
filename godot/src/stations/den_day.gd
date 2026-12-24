extends "res://src/stations/day_shift.gd"
## The day at Gallows Rock (exchange.gd den; the crowd is den_crowd.gd). The
## outlaw port lives by night: every hour of routines.gd is turned round by
## FLIP, so counters are empty and lamps low by day and the halls fill up in
## the evening. No dock hands here. The halls are stacked, so "another area"
## is another floor and the way there is the lift.

const FLIP := 12.0

var moves: Array = []           # who changed floors this frame

func hour() -> float:
	return fposmod(clock.hour() + FLIP, 24.0)

func people(c):
	super(c)
	_settle_floors()

func settle():
	super()
	_settle_floors()

func step(dt: float):
	super(dt)
	_settle_floors()

## The crowd walks its floors' lists while people change floors, so the lists
## are put right afterwards.
func _settle_floors():
	for n in moves:
		var f := _fl(n.p)
		if f != int(n.fl):
			crowd.floors[int(n.fl)].erase(n)
			crowd.floors[f].append(n)
			n.fl = f
	moves.clear()

func _moved(n: Dictionary):
	moves.append(n)

func _fl(p: Vector2) -> int:
	return room.floor_of(p)

func _town() -> Array:
	return crowd.npcs

func _locals():
	pass                            # den_crowd.gd brings its own, at night

## One or two with a broom on every floor. Nobody in uniform: the Rock's own
## toughs walk the floors instead, rifle in hand.
func _staff():
	for f in range(room.FLOORS.size()):
		for i in range(2):
			_worker("clean", f, 0, i)
		_pair_up(f, 0, 0)

func _outfit(kind: String, seed_: int) -> Dictionary:
	return Folk.make("cleaner", seed_) if kind == "clean" else Folk.armed("bomber" if seed_ % 2 else "racer", seed_, 14)

func _find_doors():
	pass

## Those who only come for the night (den_crowd.gd) are gone all day.
func sleeps(n: Dictionary) -> bool:
	if n.has("rt") or n.has("face_id"):
		return false
	if n.has("owl"):
		return Routines.within(hour(), 18.0 + float(n.owl) * 2.0, 6.0 + float(n.owl) * 2.0)
	return super(n)

func _area(p: Vector2) -> int:
	return _fl(p)

func _hub(p: Vector2) -> Vector2:
	for s in room.spots[_fl(p)]:
		if str(s.kind) == "lift":
			return s.p
	return Vector2.INF
