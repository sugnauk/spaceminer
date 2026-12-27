extends "res://src/stations/den_day.gd"
## The hours of a deck that is no station (deck_room.gd keep_hours()):
##   casino   a handful of people by day, full from the evening to the small hours
##   lair     a criminal base: the same, and its shops keep Gallows Rock's hours
##   line, mother   the crew stands three watches, so a third of them is asleep
##            whenever you come, and the lamps go down at night
## Who works there walks in and out of the lift; nobody lives behind a door.

## The hours a shop keeps are turned round by `flip`; few: how many of the guests
## are left at the quietest hour (none: the three watches); clean: brooms on a
## floor; dusk: does the light sink at night? own: the
## guests have their own amusements (none of station_pastimes.gd)
const KINDS := {
	"casino": {"flip": 0.0, "few": 0.32, "clean": 2, "dusk": false, "own": true},
	"lair": {"flip": 12.0, "few": 0.4, "clean": 0, "dusk": false},
	"line": {"flip": 0.0, "clean": 1, "dusk": true},
	"mother": {"flip": 0.0, "clean": 2, "dusk": true}}
const WATCH := 8.0

var way: Dictionary

func _init(r, kind: String):
	super(r)
	way = KINDS[kind]

func hour() -> float:
	return fposmod(clock.hour() + float(way.flip), 24.0)

## How full a place that lives by night is at hour h: 1 from eight in the evening
## until three, 0 from six until five in the afternoon.
static func busy(h: float) -> float:
	var x := fposmod(h - 17.0, 24.0)
	return clampf(minf(x / 3.0, (13.0 - x) / 3.0), 0.0, 1.0)

## Everyone has a number of their own, so the same ones stay late every night.
func sleeps(n: Dictionary) -> bool:
	if n.has("rt") or n.has("duty") or n.has("face_id") or float(room.get("alarm") if room.get("alarm") != null else 0.0) > 0.0:
		return false
	var h: float = clock.hour()
	if way.has("few"):
		return fposmod(int(n.id) * 0.618, 1.0) > lerpf(float(way.few), 1.0, busy(h))
	var off := (int(n.id) % 3) * WATCH + fposmod(int(n.id) * 0.37, 1.0) * 1.5
	return Routines.within(h, fposmod(22.0 + off, 24.0), fposmod(22.0 + off + WATCH, 24.0))

func _travellers():
	pass

func _staff():
	for f in range(room.FLOORS.size()):
		for i in range(int(way.clean)):
			_worker("clean", f, 0, i)

func step(dt: float):
	super(dt)
	dusk.visible = dusk.visible and bool(way.dusk)
