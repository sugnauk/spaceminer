extends RefCounted
## What your crew do about the place when they aren't at the table
## (crew_life.gd): a turn with the broom, a cloth over the consoles, water for
## the plants, a knee down by the engine, a box from the hold to the galley.
## Whose job it is and what they are like decides which (LIKES, FOR).
##
## A chore is a few stops one after the other: places like crew_life.gd's own,
## with what the arms do there and on the way (`arms`, `hold`). give() hands one
## out, next() is where it goes on, pose() how they look at it. Poses:
## art/voxel/pipeline/folk.py CHORES. At home there are your cat and dog to
## stroke, feed and play with as well (pet_crew.gd, which answers for those).

const Look := preload("res://src/onfoot/crew_look.gd")
const Energy := preload("res://src/art/energy.gd")

const KINDS := ["sweep", "wipe", "water", "mend", "stock"]
## How much likelier than the others: by job, and by what they are like.
const LIKES := {"engineer": "mend", "cook": "stock", "trader": "stock", "medic": "wipe", "gunner": "wipe", "pilot": "wipe", "navigator": "sweep"}
const FOR := {"neat": "sweep", "plants": "water", "quick": "mend"}
const GREEN := ["planter", "_plant", "_herbs", "_fern", "bonsai", "_pots"]     # props that want water
const NOT_GREEN := ["washplant", "airplant"]
const LOW := ["dockhand", "engineer", "medic", "officer", "pilot"]     # clothes with a kneeling pose (folk.py WORK)
const PATCHES := 4               # swept in one go
const STAY := {"sweep": [7.0, 11.0], "wipe": [9.0, 14.0], "water": [6.0, 9.0], "mend": [14.0, 22.0], "stock": [2.0, 3.0]}
const SAY := {
	"sweep": ["Mind the broom.", "Lift your feet, captain.", "Where does all this dust come from? We're in space."],
	"wipe": ["Somebody ate a sandwich over these buttons.", "There. You can see the lights again."],
	"water": ["Just giving the green ones a drink.", "Grow, you stubborn thing."],
	"mend": ["Nothing's wrong. I just like the sound of it better this way.", "Pass me the... never mind. Got it."],
	"stock": ["Coming through. Dinner's in here somewhere.", "Heavy one, this."]}

var life
var friends = null               # pet_crew.gd, where you keep animals

func _init(l):
	life = l

static func _spot(p: Vector2, face: float) -> Dictionary:
	return {"kind": "chore", "p": p, "face": face, "by": p, "seat": false}

func _at(kinds: Array, me: Dictionary) -> Array:
	return life.places.filter(func(q): return str(q.kind) in kinds and not life._taken(q, me))

## Can they do that one in here?
func can(b: Dictionary, kind: String) -> bool:
	if Look.is_bot(b.c) or Look.shell(b.c):       # no hands for a broom
		return kind == "mend" and not _at(["engine"], b).is_empty()
	return not stops(b, kind).is_empty()

func give(b: Dictionary, kind := "") -> bool:
	if kind == "":
		var l: Array = []
		for k in KINDS:
			if can(b, k):
				l.append(k)
				if LIKES.get(str(b.c.job), "") == k:
					l.append_array([k, k])
				for x in b.c.traits:
					if FOR.get(x, "") == k:
						l.append_array([k, k, k])
		if friends != null and friends.life != null:
			for k in friends.KINDS:
				if not friends.stops(b, k).is_empty():
					for i in range(friends.weight(b)):
						l.append(k)
		if l.is_empty():
			return false
		kind = l[life.rng.randi() % l.size()]
	var s := stops(b, kind)
	if s.is_empty():
		return false
	b.chore = {"kind": kind, "stops": s, "said": false, "n": 0}
	return next(b)

## On to the next stop; false when that was the last.
func next(b: Dictionary) -> bool:
	if b.chore.is_empty() or b.chore.stops.is_empty():
		b.chore = {}
		return false
	b.next = b.chore.stops.pop_front()
	b.chore.n += 1
	return true

func about_pets(kind: String) -> bool:
	return friends != null and friends.life != null and kind in friends.KINDS

func stay(b: Dictionary) -> float:
	if about_pets(b.chore.kind):
		return friends.stay(b.chore.kind)
	var r: Array = STAY[b.chore.kind]
	return life.rng.randf_range(r[0], r[1])

func stops(b: Dictionary, kind: String) -> Array:
	if about_pets(kind):
		return friends.stops(b, kind)
	match kind:
		"sweep":
			return _patches(b)
		"wipe":
			var l := _at(["helm", "med", "brew", "gun"], b)
			return [] if l.is_empty() else _two(l)
		"mend":
			var l := _at(["engine"], b)
			return [] if l.is_empty() else [l[life.rng.randi() % l.size()]]
		"water":
			var l := plants()
			return [] if l.is_empty() else _two(l)
		"stock":
			var from := _at(["hold"], b)
			var to := _at(["brew", "med"], b)
			return [] if from.is_empty() or to.is_empty() else [from[life.rng.randi() % from.size()], to[life.rng.randi() % to.size()]]
	return []

func _two(l: Array) -> Array:
	var i: int = life.rng.randi() % l.size()
	return [l[i]] if l.size() == 1 else [l[i], l[(i + 1) % l.size()]]

## Bits of open floor a few steps from each other, each with room for the broom.
func _patches(b: Dictionary) -> Array:
	var out: Array = []
	var at: Vector2i = life.cell(b.p)
	for i in range(PATCHES * 12):
		var c: Vector2i = at + Vector2i(life.rng.randi_range(-4, 4), life.rng.randi_range(-4, 4))
		var way := -1 if life.rng.randf() < 0.5 else 1
		if not life.open(c) or not life.open(c + Vector2i(way, 0)) or not life.open(c + Vector2i(way, 1)):
			continue
		var p: Vector2 = life.mid_of(c)
		if life._seat_near(p) or out.any(func(q): return (q.p as Vector2).distance_to(p) < 20.0):
			continue
		out.append(_spot(p, 0.35 if way > 0 else PI - 0.35))
		at = c
		if out.size() == PATCHES:
			break
	return out if out.size() > 1 else []

## Where to stand to water something green.
func plants() -> Array:
	var room = life.room
	var out: Array = []
	for e in (room.ship.props if life.ship_only else room.props):
		var n := str(e[0])
		if not GREEN.any(func(k): return n.contains(k)) or NOT_GREEN.any(func(k): return n.contains(k)):
			continue
		var at: Vector2 = e[1]
		for d in [Vector2(0, 20), Vector2(-20, 4), Vector2(20, 4)]:
			var c: Vector2i = life.cell(at + d)
			if life.open(c):
				var p: Vector2 = life.mid_of(c)
				out.append(_spot(p, (at - p).angle()))
				break
	return out

## {arms, kneel, work} for crew_look.gd: what they look like at it.
func pose(b: Dictionary, t: float) -> Dictionary:
	var k := str(b.chore.kind)
	var on := bool(b.moving)
	if about_pets(k):
		return friends.pose(b, t)
	match k:
		"sweep":
			return {"arms": "sweep0" if on else "sweep%d" % (int(t * 1.6) % 2)}
		"wipe":
			return {} if on else {"arms": "rub%d" % (int(t * 2.4) % 2)}
		"water":
			return {"arms": "water"}
		"stock":
			return {"arms": "carry"} if on and int(b.chore.n) > 1 else {}
		"mend":
			if on:
				return {}
			if Look.is_bot(b.c) or Look.shell(b.c):
				return {"work": true}
			return {"arms": "work%d" % (int(t * 2.0) % 2), "kneel": true} if str(Look.who(b.c).job) in LOW else {"arms": "rub%d" % (int(t * 2.4) % 2)}
	return {}

## Drops from the can, sparks off the engine.
func fx(v, b: Dictionary, t: float, z: float):
	if bool(b.moving):
		return
	var ax := Vector2.from_angle(float(b.face))
	var p: Vector2 = b.p
	if str(b.chore.kind) == "water":
		for i in range(4):
			var f := fposmod(t * 1.6 + i * 0.25, 1.0)
			Energy.mid(v, "vx_fx_round", p + ax * (11.5 + 2.5 * f) + ax.orthogonal() * (i % 2 - 0.5), z + 8.0 * (1.0 - f * f), PI * 0.5, 0.22, v.energy(Color(0.4, 0.8, 1.0), 0.0, 0.3), p.y + 9.0)
	elif str(b.chore.kind) == "mend" and fmod(t, 3.4) < 0.9:
		var q := p + ax * 10.0
		var f := fmod(t, 3.4) / 0.9
		v.add_light(q, z + 6.0, 46.0, Color(0.6, 0.85, 1.0), 1.4 * (0.5 + 0.5 * sin(t * 47.0)))
		Energy.once(v, "impact", q, z + 6.0, -PI * 0.5, 0.1, fposmod(f * 3.0, 1.0), v.energy(Color(0.7, 0.9, 1.0), 0.2), q.y + 6.0)
