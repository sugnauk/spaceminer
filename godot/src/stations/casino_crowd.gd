extends "res://src/stations/deck_crowd.gd"
## The guests of the Perihelion (casino_deck.gd): they sit down at a machine or a
## table for a good while, stand round the wheel, go to the bar and on to the next
## game, and leave by the lift. Places at a game are spots with `play`.

const PLAN := {"sit": 0.5, "watch": 0.34, "queue": 0.06, "lift": 0.04, "wander": 0.06}
const LONG := {"sit": [50.0, 150.0], "watch": [30.0, 90.0]}

func _pick(n: Dictionary) -> String:
	if n.has("errand") or str(n.style) == "guard":
		return super(n)
	var roll := rng.randf()
	for k in PLAN:
		roll -= float(PLAN[k])
		if roll <= 0.0:
			return k
	return "wander"

func _stay(kind: String) -> float:
	return rng.randf_range(LONG[kind][0], LONG[kind][1]) if LONG.has(kind) else super(kind)

## There are many of them, so only those you see keep out of each other's way.
func _bump(list: Array):
	super(list.filter(func(n): return n.vis))
