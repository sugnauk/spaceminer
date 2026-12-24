extends RefCounted
## What makes a giant's fight one you learn (the same rules as a boss's in
## onfoot/duel.gd, for something the size of a hall): it attacks in orders, a
## few moves strung together that it always plays the same way, and each order
## ends in an opening. A roll timed through a blow pays: for EDGE_T seconds
## your shots do more, and time holds back a moment. Used by storm_ray.gd and
## great_worm.gd.
##
## The beast owns this, calls step() each step, asks next() what to do and
## tells it done(). SEQS there: a list a phase of {k, moves, end, near, far}:
## end names the opening after it, near and far how far off you must be.

const EDGE_T := 2.0
const EDGE_K := 1.35
const SLOW_T := 0.28
const SLOW_K := 0.35
const KEEP := 0.25                # a roll asked for this much too early still comes

var h                             # giant_hunt.gd
var sc
var seq: Array = []
var si := 0
var k := ""                       # the order it is in
var ending := ""
var recent: Array = []
var told := {}                    # what this move has done already
var landed := {}                  # which of its blows have met you
var edge := 0.0
var slow_t := 0.0
var dodges := 0

func _init(hunt):
	h = hunt
	sc = h.sc

func step(dt: float):
	edge = maxf(0.0, edge - dt)
	if float(sc.duel.keep_roll) > 0.0:
		sc.duel.keep_roll = maxf(0.0, float(sc.duel.keep_roll) - dt)
		if float(sc.player.roll) <= 0.0 and float(sc.player.roll_cd) <= 0.0:
			sc.duel.keep_roll = 0.0
			sc.roll()

## Time holds back for a moment after a close dodge.
func slow(dt: float) -> float:
	if slow_t <= 0.0:
		return dt
	slow_t -= dt
	if sc.g.smoke or sc.bot != null or sc.g.settings.get("motion", false):
		return dt
	return dt * SLOW_K

func stop():
	seq = []
	si = 0
	ending = ""
	fresh()

func fresh():
	told = {}
	landed = {}

## True the first time it is asked in this move.
func once(id) -> bool:
	if told.has(id):
		return false
	told[id] = true
	return true

## The next move of the order it is in, a new order's first, or "end:<opening>".
func next(list: Array, far: float, rng: RandomNumberGenerator) -> String:
	fresh()
	if si < seq.size():
		si += 1
		return str(seq[si - 1])
	if ending != "":
		var e := ending
		ending = ""
		return "end:" + e
	var fit: Array = list.filter(func(q): return not recent.has(str(q.k)) and far < float(q.get("far", 9999.0)) and far >= float(q.get("near", 0.0)))
	if fit.is_empty():
		fit = list.filter(func(q): return str(q.k) != k)
	if fit.is_empty():
		fit = list
	var q: Dictionary = fit[rng.randi() % fit.size()]
	k = str(q.k)
	recent.append(k)
	if recent.size() > mini(2, list.size() - 2):
		recent.pop_front()
	seq = q.moves
	si = 1
	ending = str(q.get("end", ""))
	return str(seq[0])

## A blow, over the ground inside() says: once for everyone in it.
func land(id, inside: Callable, dmg: float, from: Vector2, push := 30.0):
	if not sc.dead and not h.hold() and not landed.has(id) and inside.call(sc.player.p):
		landed[id] = true
		if float(sc.player.roll) > 0.0:
			dodged()
		else:
			sc.hurt_player(dmg, from, true)
			if push > 0.0:
				h.shove(sc.player, from, push)
	for i in range(sc.allies.size()):
		var a: Dictionary = sc.allies[i]
		if not a.down and not landed.has([id, i]) and inside.call(a.p):
			landed[[id, i]] = true
			sc.hurt_ally(a, dmg * 0.4, from)

func dodged():
	if edge > EDGE_T - 0.3:
		return
	dodges += 1
	edge = EDGE_T
	slow_t = SLOW_T
	sc.g.audio.play("foot_whizz", Vector2.ZERO, -2.0)
	sc.acts.glitter(sc.player.p, "spark", 6, 12.0)

## A fight this long takes more than you carried in: your ship drops magazines
## at each new stage of it, and when you are down to nothing.
func mags():
	sc.g.loadout.restock(false)
	sc.g.notify("Your ship dropped you full magazines", Color("#8fe07a"))

## What your shots are worth now.
func bonus() -> float:
	return EDGE_K if edge > 0.0 else 1.0
