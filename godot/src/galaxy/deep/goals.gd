extends RefCounted
## The swollen bands to shoot out in each stage of a fight in the deep, for
## moon_worm.gd, leviathan.gd, ring_eel.gd, nautilus.gd, sun_moth.gd, ship_eater.gd, moon_drinker.gd and chain.gd. Those of the stage it is in glow
## gold and take a shot in full whatever it is doing. With the last of them gone
## it staggers: if it lies open it stays down for STAG_T, and if not the move
## that leaves it open (`fall`) comes next. Down, every shot counts for the most.

const STAG_T := 5.0
const STAG_K := 2.2
const SHORTEST := 3.5             # s any opening lasts at least

var w                             # the beast
var sets: Array = []              # a list a stage of numbers in its CLUSTERS
var fall := ""
var paid: Array = []
var owed := false
var down := false

func _init(beast, bands: Array, by: String):
	w = beast
	sets = bands
	fall = by

## The bands that glow now.
func now() -> Array:
	if w.stage != "fight" or int(w.p) >= sets.size():
		return []
	return sets[int(w.p)].filter(func(c): return c < w.pools.size() and float(w.pools[c]) > 0.0)

## What a shot on band c is worth that would be worth k.
func worth(c: int, k: float) -> float:
	return STAG_K if down else maxf(k, 1.0) if now().has(c) else k

## A band is gone.
func broke(c: int):
	var n := int(w.p)
	if n >= sets.size() or paid.has(n) or not sets[n].has(c) or not now().is_empty():
		return
	paid.append(n)
	owed = true
	if w.open_t > 0.4:
		w.open_t = open(w.open_t)

## How long an opening lasts that would last secs.
func open(secs: float) -> float:
	if not owed:
		return maxf(secs, SHORTEST)
	owed = false
	down = true
	w.d.title("IT IS DOWN")
	w.d.sub_s = "Shoot it anywhere"
	return maxf(secs, STAG_T)

func up():
	down = false

## How strongly each length of it glows, 0..1.
func gild() -> Dictionary:
	var out := {}
	for c in range(w.CLUSTERS.size()) if down else now():
		if float(w.pools[c]) > 0.0:
			for i in [int(w.CLUSTERS[c]), int(w.CLUSTERS[c]) + 1]:
				out[i] = 0.34 + 0.08 * sin(w.t * 9.0) if down else maxf(0.58 + 0.14 * sin(w.t * 6.0), float(w.hot.get(i, 0.0)))
	return out
