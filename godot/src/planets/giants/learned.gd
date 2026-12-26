extends RefCounted
## What makes a giant's fight one you learn (the same rules as a boss's in
## onfoot/duel.gd, for something the size of a hall): it attacks in orders, a
## few moves strung together that it always plays the same way, and each order
## ends in an opening. A roll timed through a blow pays: for a moment
## your shots do more and time holds back (onfoot/rolls.gd). Used by storm_ray.gd and
## great_worm.gd.
##
## The beast owns this, calls step() each step, asks next() what to do and
## tells it done(). SEQS there: a list a phase of {k, moves, end, near, far}:
## end names the opening after it, near and far how far off you must be.
##
## `aims`, for a beast with TARGETS: a list a phase of the parts to break in
## it. They glow (gild()) and take a shot in full whatever it is doing
## (worth()). With the last of them gone it staggers: for STAG_T every shot
## counts for the most, wherever it goes in. For that the beast has broken(),
## phase_n(), OPENS and topple(), which knocks it down where it is, and passes
## how long each opening lasts through long().

const STAG_T := 5.0
const STAG_K := 1.7               # what every shot is worth while it is down
const SHORTEST := 3.5             # s any opening lasts at least
const HEAVY := 0.62               # share of its biggest blow from which one stops the world longer
const FREEZE := [0.05, 0.08]
const GOLD := Color("#ffd27a")

var h                             # giant_hunt.gd
var sc
var seq: Array = []
var si := 0
var k := ""                       # the order it is in
var ending := ""
var recent: Array = []
var told := {}                    # what this move has done already
var landed := {}                  # which of its blows have met you
var dodges := 0
var aims: Array = []
var own := {}                     # targets that are no part of the hunt's: key: health left
var stage := -1
var had := false                  # there was something left to break as this stage began
var paid: Array = []              # stages it has staggered in
var owed := false                 # it goes down at the next opening whatever is left
var down := false
var lit := {}                     # key: when it was last shot
var said := false

func _init(hunt):
	h = hunt
	sc = h.sc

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
			sc.feel.hold = maxf(float(sc.feel.hold), FREEZE[1 if dmg >= HEAVY * h.beast.bite() else 0])
			if push > 0.0:
				h.shove(sc.player, from, push)
	for i in range(sc.allies.size()):
		var a: Dictionary = sc.allies[i]
		if not a.down and not landed.has([id, i]) and inside.call(a.p):
			landed[[id, i]] = true
			sc.hurt_ally(a, dmg * 0.4, from)

func dodged():
	if sc.rolls.clean():
		dodges += 1

## A fight this long takes more than you carried in: your ship drops magazines
## at each new stage of it, and when you are down to nothing.
func mags():
	sc.g.loadout.restock(false)
	sc.g.notify("Your ship dropped you full magazines", Color("#8fe07a"))

## What your shots are worth now.
func bonus() -> float:
	return sc.rolls.bonus()

# ----------------------------------------------------- the parts to break

## Another try: what is broken stays broken, and pays again. A stage with
## nothing left to break has it down at the first opening.
func again():
	stop()
	recent = []
	paid = []
	owed = false
	down = false

## What still glows in this stage.
func left() -> Array:
	var n: int = h.beast.phase_n()
	return aims[n].filter(func(k): return not gone(k)) if n < aims.size() else []

func gone(k: String) -> bool:
	return float(own[k]) <= 0.0 if own.has(k) else bool(h.beast.broken(k))

func tick():
	if aims.is_empty():
		return
	if down and not h.beast.OPENS.has(h.beast.st):
		down = false
	if not h.phase in ["fight", "last"]:
		return
	var n: int = h.beast.phase_n()
	if n != stage:
		stage = n
		had = not left().is_empty()
	if not said and had:
		said = true
		sc.g.notify("What glows on it can be broken. Break it all and it goes down", GOLD)
	if had and not down and due():
		h.beast.topple()

## Nothing left to break here, and it hasn't gone down for it yet.
func due() -> bool:
	return owed or not aims.is_empty() and h.phase in ["fight", "last"] and not paid.has(h.beast.phase_n()) and left().is_empty()

## How long an opening lasts that would last secs; one that is due is a stagger.
func long(secs: float) -> float:
	if not due():
		return maxf(secs, SHORTEST)
	owed = false
	paid.append(h.beast.phase_n())
	down = true
	h.after.drop()
	sc.g.notify("It's down. Shoot it anywhere", GOLD)
	return maxf(secs, STAG_T)

## What a shot there is worth, that would be worth k. Under a tenth it is
## shut away, and stays so.
func worth(key: String, k: float) -> float:
	if aims.is_empty() or k <= 0.1:
		return k
	if down:
		lit[key] = sc.t
		return maxf(k, STAG_K)
	if left().has(key):
		lit[key] = sc.t
		return maxf(k, 1.0)
	return k

func hurt_own(key: String, dmg: float) -> bool:
	if not own.has(key) or gone(key) or not left().has(key):
		return false
	own[key] = float(own[key]) - dmg
	return gone(key)

## How strongly a part glows, 0..1 (voxel.gd put_limb()): white as it is hit.
func glow(key: String) -> float:
	if aims.is_empty() or not h.phase in ["fight", "last"]:
		return 0.0
	if down:
		return 0.30 + 0.08 * sin(float(sc.t) * 9.0)
	if not left().has(key):
		return 0.0
	return maxf(0.58 + 0.14 * sin(float(sc.t) * 6.0), 1.0 - (float(sc.t) - float(lit.get(key, -9.0))) / 0.12)

func glows(keys: Array) -> Dictionary:
	var out := {}
	for k in keys:
		var a := glow(k)
		if a > 0.0:
			out[k] = a
	return out

## Its light on the ground and on the rest of the beast. at: {key: Vector3}
func shine(v, at: Dictionary):
	for k in at:
		var a := glow(k)
		if a > 0.0 and not down:
			v.add_light(Vector2(at[k].x, at[k].y), at[k].z, 90.0, GOLD, 0.75 * a)
