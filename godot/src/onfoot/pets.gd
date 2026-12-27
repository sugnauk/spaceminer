extends RefCounted
## Animals that live with people: cats that sleep on counters and crates, dogs
## at their owner's heel, pack oxen behind whoever leads them, hens in a yard,
## goats up on the crates, pigs and their young, a station's ferrets and
## tortoises. You can stop and pet any but the hens. Nothing blocks your way,
## nothing is saved, and they have their own dice. Where weapons are free they
## can be shot like any animal (planets/hunting.gd arm_kept).
##
## This file is the animals; where they live is the place's own business:
## stations/station_pets.gd and planets/town_pets.gd fill `list` and say how
## to walk there (`way`, `open`, `lift`, `order`, `seen`).
##
## Models: the ox and the hens are art/voxel/pipeline/pets.py (vx_pet_<name>);
## cats and dogs are own_pets.py, dressed as they are drawn (art/pet_coats.gd):
## "short@ginger.bell.navy" is a breed, its coat, and a collar if it wears one.
## Endings: _w0.._w3 walking, _s sitting, _g washing, _l lying, _z asleep, _t
## stretching, _e head down. The goat, pig, ferret and tortoise are
## small_animals.py (vx_an_*).

const Lively := preload("res://src/art/lively.gd")
const Acts := preload("res://src/onfoot/acts.gd")
## walk and run (world units a second), units a walk frame, how far behind its
## owner, shadow radius, how near you must be to pet it, what it is, size
const KINDS := {
	"cat": [24.0, 78.0, 2.4, 13.0, 4.5, 21.0, "cat", 0.62], "dog": [30.0, 105.0, 4.2, 15.0, 7.0, 23.0, "dog", 0.78], "terrier": [30.0, 100.0, 2.8, 12.0, 5.0, 21.0, "terrier", 0.72],
	"ox": [21.0, 60.0, 7.0, 36.0, 17.0, 34.0, "pack ox", 0.9], "hen": [12.0, 62.0, 1.6, 0.0, 4.0, 0.0, "hen", 0.7],
	"goat": [20.0, 90.0, 5.0, 0.0, 11.0, 28.0, "goat", 0.8], "pig": [13.0, 58.0, 4.0, 0.0, 11.0, 28.0, "pig", 0.85], "piglet": [18.0, 70.0, 2.4, 0.0, 6.0, 23.0, "piglet", 0.5],
	"ferret": [27.0, 96.0, 3.0, 0.0, 5.0, 21.0, "ferret", 0.65], "tortoise": [4.0, 4.0, 2.2, 0.0, 8.0, 24.0, "tortoise", 0.8]}
const SITS := ["cat", "dog", "terrier", "ferret"]             # up on their haunches (_s)
const YARD := ["hen", "piglet"]                               # these keep round one spot
const NIGHT := {"ox": "_l", "pig": "_l", "piglet": "_l", "goat": ""}      # asleep, where that isn't _z
const FLEE := 3.5                # s one runs that was hurt or heard it happen
## Every breed there is, and which of KINDS it moves like.
const BREEDS := {"short": "cat", "long": "cat", "slim": "cat", "shep": "dog", "retr": "dog", "husk": "dog", "hound": "dog", "mast": "dog", "terr": "terrier"}
## Those that live out in the world. A place has two sorts of cat and three of dog.
const CATS := ["short@ginger", "short@silver", "slim@black", "short@calico", "long@tuxedo", "long@brown", "slim@points", "short@blue", "long@white.bell.navy"]
const DOGS := ["terr@tanpatch.band.red", "terr@piebald", "shep@saddle.band.teal", "retr@golden", "retr@choc.kerchief.green", "husk@wolf", "hound@brindle.band.navy", "terr@red.kerchief.rust", "husk@red"]
const GUARDS := ["shep@saddle.studs.black", "mast@fawn.studs.black", "mast@brindle.studs.black"]      # at the heel of a guard
## What each does with its time where it is: pose, how likely, seconds.
const REST := {
	"cat": [["_l", 3.0, 14.0, 40.0], ["_z", 3.0, 30.0, 90.0], ["_s", 2.0, 6.0, 16.0], ["_g", 1.6, 5.0, 11.0], ["_t", 0.5, 1.6, 2.2]],
	"dog": [["_l", 3.0, 14.0, 40.0], ["_z", 2.0, 30.0, 80.0], ["_s", 2.0, 6.0, 16.0], ["_e", 1.0, 2.0, 4.0], ["", 0.6, 2.0, 4.0]],
	"ox": [["_l", 3.0, 30.0, 80.0], ["_e", 2.0, 5.0, 12.0], ["", 1.6, 5.0, 12.0]],
	"goat": [["_e", 3.0, 3.0, 9.0], ["", 3.0, 4.0, 14.0]],
	"pig": [["_l", 4.0, 25.0, 70.0], ["_e", 2.0, 4.0, 10.0], ["", 1.0, 3.0, 8.0]],
	"piglet": [["_e", 3.0, 0.8, 2.6], ["", 2.0, 0.6, 2.0], ["_l", 1.0, 8.0, 24.0]],
	"ferret": [["_s", 3.0, 4.0, 10.0], ["_z", 2.0, 20.0, 60.0], ["", 1.5, 1.0, 3.0]],
	"tortoise": [["_e", 3.0, 6.0, 16.0], ["", 2.0, 4.0, 10.0], ["_z", 1.0, 15.0, 40.0]],
	"hen": [["_e", 3.0, 0.7, 1.8], ["", 2.0, 0.6, 2.0], ["_z", 0.3, 8.0, 20.0]]}
const SETTLED := [[1.4, "_s"], [9.0, "_l"], [45.0, "_z"]]      # at a standing owner's feet, after so long
const NAMES := ["Biscuit", "Bolt", "Rivet", "Mags", "Toffee", "Sprocket", "Ash", "Pickle", "Gasket", "Juno", "Tumble", "Moss", "Shim", "Dot", "Bramble", "Fuse", "Pepper", "Otto", "Washer", "Clove", "Nib", "Tinder", "Hopper", "Solder"]
const HOP := 0.36                # s to jump up on something or down again
const PET := 2.6                 # s
const CRUMB := 6.0               # world units between the footsteps a follower walks in

var s                            # the scene
var g
var rng := RandomNumberGenerator.new()
var list: Array = []
var coats: Array = []            # the two sorts of cat here: every sort is graphics memory
var packs: Array = []            # and the three of dog
var hand := {}                   # who you are petting: {a, t}
static var told := false         # that you could have one: once is enough

func _init(scene):
	s = scene
	g = s.g

# ------------------------------------------------------ what a place answers

func way(_a: Dictionary, _to: Vector2) -> Array:
	return []

func open(_p: Vector2, _r: float) -> bool:
	return true

func lift(_p: Vector2) -> float:
	return 0.0

func order(p: Vector2) -> float:
	return p.y + 0.1

func seen(_a: Dictionary, _r: float) -> bool:
	return true

## Does it get on with its life now? Far from the camera nobody would know.
func awake(a: Dictionary) -> bool:
	return seen(a, 160.0)

## Is the owner about (not gone up in a lift, or home in bed)?
func about(_n: Dictionary) -> bool:
	return true

## Is it time to be asleep?
func night() -> bool:
	return false

# -------------------------------------------------------------- who there is

func pick_coats():
	var i := rng.randi() % CATS.size()
	coats = [CATS[i], CATS[(i + 1 + rng.randi() % (CATS.size() - 1)) % CATS.size()]]
	var all := DOGS.duplicate()
	packs = range(3).map(func(_i): return all.pop_at(rng.randi() % all.size()))

func a_dog() -> String:
	return packs[rng.randi() % packs.size()]

static func kind_of(nm: String) -> String:
	return BREEDS.get(nm.get_slice("@", 0), nm)

## nm: "breed@coat.collar.colour", or a model of pets.py (kind: which of KINDS).
## places: where it goes when left alone, each {p, z, foot, face}: z above the
## floor and the foot it jumps up from, for a place on top of something.
func add(nm: String, kind: String, p: Vector2, o := {}) -> Dictionary:
	var breed := nm.get_slice("@", 0)
	var a := {"nm": ("vx_own_" if BREEDS.has(breed) else "vx_pet_") + breed, "wear": nm.trim_prefix(breed), "kind": kind if kind != "" else kind_of(nm), "p": p, "z": 0.0, "face": rng.randf() * TAU, "walk": rng.randf() * 4.0, "pose": "", "t": rng.randf_range(0.0, 6.0), "going": false,
		"path": [], "places": [], "at": {}, "owner": null, "trail": [], "still": 0.0, "hop": {}, "petted": 0.0, "moved": false, "k": rng.randf_range(0.95, 1.05), "name": NAMES[rng.randi() % NAMES.size()], "whose": "", "in": true}
	a.merge(o, true)
	if a.owner != null:
		a.p = _side(a.owner.p, float(KINDS[a.kind][3]))
		a.still = rng.randf() * 60.0
	elif not a.places.is_empty():
		_sit_at(a, a.places[rng.randi() % a.places.size()])
	list.append(a)
	return a

func _sit_at(a: Dictionary, q: Dictionary):
	a.at = q
	a.p = q.p
	a.z = float(q.get("z", 0.0))
	a.face = float(q.get("face", a.face))
	_rest(a)
	a.t *= rng.randf()

func _rest(a: Dictionary):
	var l: Array = REST["dog" if a.kind == "terrier" else a.kind]
	if night() and a.kind != "cat":          # cats keep their own hours
		a.pose = NIGHT.get(a.kind, "_z")
		a.t = rng.randf_range(20.0, 60.0)
		return
	var sum := 0.0
	for q in l:
		sum += float(q[1])
	var roll := rng.randf() * sum
	for q in l:
		roll -= float(q[1])
		if roll <= 0.0:
			if str(q[0]) == "_t" and float(a.z) > 0.0:       # no room to stretch up there
				continue
			a.pose = q[0]
			a.t = rng.randf_range(float(q[2]), float(q[3]))
			return
	a.pose = l[0][0]
	a.t = float(l[0][2])

# ------------------------------------------------------------------- moving

func step(dt: float):
	if dt <= 0.0:
		return
	dt = minf(dt, 0.1)
	if not hand.is_empty():
		hand.t = float(hand.t) - dt
		if float(hand.t) <= 0.0 or bool(s.player.get("moving", false)):
			hand = {}
	var fauna = s.get("fauna")
	for a in list.duplicate():
		var was: Vector2 = a.p
		a.going = false
		if fauna != null and fauna.hunt != null and not a.has("hp"):
			fauna.hunt.arm_kept(a)
		a["flash"] = maxf(0.0, float(a.get("flash", 0.0)) - dt * 5.0)
		if float(a.get("flee", 0.0)) > 0.0:
			_flee(a, dt)
		elif a.owner != null:
			_heel(a, dt)
		elif awake(a):
			_alone(a, dt)
		if a.going:
			a.walk = float(a.walk) + was.distance_to(a.p) / float(KINDS[a.kind][2])
		a.petted = maxf(0.0, float(a.petted) - dt)

func _turn(a: Dictionary, to: float, dt: float, rate := 8.0):
	a.face = rotate_toward(float(a.face), to, dt * rate)

## Hurt from there: it is off, and so are the others that heard. It doesn't
## walk at heel again.
func bolt(a: Dictionary, from: Vector2):
	for b in list:
		if is_same(a, b) or (b.p as Vector2).distance_to(a.p) < 150.0:
			if float(b.z) > 0.0:
				b.p = b.at.get("foot", b.p)
			b.erase("next")
			b.merge({"owner": null, "path": [], "hop": {}, "z": 0.0, "at": {}, "petted": 0.0, "flee": FLEE * rng.randf_range(0.7, 1.2), "dir": ((b.p as Vector2) - from).normalized().rotated(rng.randf_range(-0.5, 0.5))}, true)

## It is dead.
func gone(a: Dictionary):
	list = list.filter(func(b): return not is_same(a, b))
	if not hand.is_empty() and is_same(hand.a, a):
		hand = {}
	bolt(a, s.player.p)

func _flee(a: Dictionary, dt: float):
	a.flee = float(a.flee) - dt
	var to: Vector2 = a.p + (a.dir as Vector2) * float(KINDS[a.kind][1]) * dt
	if open(to, 4.0):
		a.p = to
		a.going = true
		_turn(a, (a.dir as Vector2).angle(), dt, 12.0)
	else:
		a.dir = (a.dir as Vector2).rotated(rng.randf_range(0.6, 2.4))
	if a.flee <= 0.0:
		a.pose = ""
		a.t = 2.0

## Along the path; true at its end.
func _along(a: Dictionary, pace: float, dt: float) -> bool:
	if a.path.is_empty():
		return true
	var d: Vector2 = a.path[0] - a.p
	var far := d.length()
	if far <= pace * dt + 0.5:
		a.p = a.path.pop_front()
		a.going = true
		return a.path.is_empty()
	a.p += d / far * pace * dt
	a.going = true
	_turn(a, d.angle(), dt)
	return false

func _alone(a: Dictionary, dt: float):
	if not a.hop.is_empty():
		_hop(a, dt)
		return
	if float(a.petted) > 0.0:
		_greet(a, dt)
		return
	var k: Array = KINDS[a.kind]
	var you: Vector2 = a.p - s.player.p
	var on := float(a.z) > 0.0
	var stirred := bool(s.player.get("moving", false))
	if not on and (stirred or a.path.is_empty()) and you.length() < (26.0 if a.kind == "hen" and stirred else 9.0) and not a.kind in ["ox", "tortoise"]:       # out from under your feet
		var to: Vector2 = a.p + (you.normalized() if you != Vector2.ZERO else Vector2.RIGHT) * float(k[1]) * 0.8 * dt
		a.pose = "" if a.kind == "hen" else str(a.pose)
		if open(to, 4.0):
			a.p = to
			a.going = true
			_turn(a, you.angle(), dt, 12.0)
			return
	if not a.path.is_empty():
		if _along(a, float(k[0]), dt):
			_arrived(a)
		return
	a.t = float(a.t) - dt
	if str(a.pose) in ["_s", ""] and a.kind != "hen" and you.length() < 70.0:          # watches you go by
		_turn(a, (-you).angle(), dt, 2.5)
	if float(a.t) > 0.0:
		return
	if a.kind in YARD:
		if rng.randf() < 0.6 and not a.places.is_empty():
			var home: Vector2 = a.mother.p if a.has("mother") else a.places[0].p
			var to: Vector2 = home + Vector2.from_angle(rng.randf() * TAU) * rng.randf() * 60.0
			if (a.p as Vector2).distance_to(home) < 90.0:
				to = (to + a.p * 2.0) / 3.0
			if _straight(a.p, to):
				a.path = [to]
				return
	elif a.places.size() > 1 and rng.randf() < (0.4 if a.kind == "cat" or not night() else 0.05):
		var q: Dictionary = a.places[rng.randi() % a.places.size()]
		if q != a.at and _set_off(a, q):
			return
	_rest(a)

func _straight(p: Vector2, q: Vector2, r := 4.0) -> bool:
	var n := ceili(p.distance_to(q) / 5.0)
	for i in range(1, n + 1):
		if not open(p.lerp(q, float(i) / n), r):
			return false
	return true

func _set_off(a: Dictionary, q: Dictionary) -> bool:
	var on := float(a.z) > 0.0
	var from: Vector2 = a.at.get("foot", a.p) if on else a.p
	var was: Vector2 = a.p
	a.p = from
	var to: Array = way(a, q.get("foot", q.p))
	a.p = was
	if to.is_empty():
		return false
	a["next"] = q
	a.path = to
	if on:
		a.hop = {"t": 0.0, "a": was, "b": from, "za": a.z, "zb": 0.0}
	return true

func _arrived(a: Dictionary):
	if not a.has("next"):
		_rest(a)
		return
	var q: Dictionary = a.next
	a.erase("next")
	if float(q.get("z", 0.0)) > 0.0:
		a.at = q
		a.hop = {"t": 0.0, "a": a.p, "b": q.p, "za": 0.0, "zb": q.z}
		return
	a.at = q
	a.pose = "_s" if a.kind in SITS else ""
	a.t = rng.randf_range(2.0, 5.0)

func _hop(a: Dictionary, dt: float):
	var h: Dictionary = a.hop
	h.t = minf(1.0, float(h.t) + dt / HOP)
	var u := float(h.t)
	a.p = (h.a as Vector2).lerp(h.b, u)
	a.z = lerpf(h.za, h.zb, smoothstep(0.0, 1.0, u)) + sin(u * PI) * 6.0
	if (h.b as Vector2).distance_to(h.a) > 1.0:
		_turn(a, ((h.b as Vector2) - h.a).angle(), dt, 16.0)
	a.pose = "_w1"
	if u >= 1.0:
		a.z = float(h.zb)
		a.hop = {}
		a.pose = "_s" if a.kind in SITS else ""
		a.t = rng.randf_range(2.0, 5.0)

## Behind its owner, in their footsteps; at their feet when they stop.
func _heel(a: Dictionary, dt: float):
	var n: Dictionary = a.owner
	var k: Array = KINDS[a.kind]
	var here := about(n)
	if not here or not bool(a.in) or (a.p as Vector2).distance_to(n.p) > 260.0:
		a.in = here
		a.p = _side(n.p, float(a.get("gap", k[3])))
		a.trail = [n.p]
		return
	if float(a.petted) > 0.0:
		_greet(a, dt)
		return
	if a.trail.is_empty() or (a.trail[-1] as Vector2).distance_to(n.p) > CRUMB:
		a.trail.append(n.p)
	# how far there is still to go in those footsteps
	var left: float = (a.trail[-1] as Vector2).distance_to(n.p) + (a.p as Vector2).distance_to(a.trail[0])
	for i in range(a.trail.size() - 1):
		left += (a.trail[i] as Vector2).distance_to(a.trail[i + 1])
	var gap := float(a.get("gap", k[3]))
	if left > gap + (3.0 if a.moved else 9.0):
		a.moved = true
		a.still = 0.0
		var go := minf(left - gap, clampf((left - gap) * 2.4, float(k[0]) * 0.7, float(k[1])) * dt)
		while go > 0.0 and not a.trail.is_empty():
			var d: Vector2 = a.trail[0] - a.p
			if d.length() <= go:
				go -= d.length()
				a.p = a.trail.pop_front()
				continue
			a.p += d.normalized() * go
			_turn(a, d.angle(), dt, 9.0)
			break
		a.going = true
		return
	a.moved = false
	a.still = float(a.still) + dt
	# to one side of them, so you see both
	var beside: Vector2 = n.p + Vector2(gap * float(a.side) if a.has("side") else (gap if (a.p as Vector2).x >= (n.p as Vector2).x else -gap), 6.0)
	if float(a.still) < 2.5 and (a.p as Vector2).distance_to(beside) > 3.0:
		var to: Vector2 = (a.p as Vector2).move_toward(beside, float(k[0]) * dt)
		if open(to, 4.0) and absf(lift(to) - lift(n.p)) < 4.0:
			_turn(a, (beside - a.p).angle(), dt)
			a.p = to
			a.trail = [n.p]
			a.going = true
			return
	a.pose = ""
	for q in SETTLED:
		if float(a.still) > float(q[0]):
			a.pose = q[1]
	if a.kind == "ox":
		a.pose = "_l" if float(a.still) > 25.0 else ("_e" if fposmod(float(a.still), 9.0) > 5.0 else "")
	elif str(a.pose) == "_s":
		_turn(a, ((s.player.p if (s.player.p as Vector2).distance_to(a.p) < 60.0 else n.p) - a.p).angle(), dt, 3.0)

## Clear ground beside someone standing at p.
func _side(p: Vector2, gap: float) -> Vector2:
	for d: Vector2 in [Vector2(gap, 6), Vector2(-gap, 6), Vector2(0, gap), Vector2(0, -gap)]:
		if open(p + d, 4.0) and absf(lift(p + d) - lift(p)) < 4.0:
			return p + d
	return p

## Under your hand: up on its haunches, facing you.
func _greet(a: Dictionary, dt: float):
	a.still = 2.6
	if a.kind in SITS:
		if not (float(a.z) > 0.0 and str(a.pose) in ["_l", "_z"]):
			a.pose = "_s"
		elif str(a.pose) == "_z":
			a.pose = "_l"
		_turn(a, (s.player.p - a.p).angle(), dt, 5.0)
	else:
		a.pose = ""

# ------------------------------------------------------------------ petting

## What the use key offers with one of them beside you, or null.
func near():
	if bool(s.player.get("moving", false)) or not hand.is_empty():
		return null
	var best = null
	var bd := INF
	for a in list:
		var d: float = (a.p as Vector2).distance_to(s.player.p)
		if d < float(KINDS[a.kind][5]) + (float(a.at.get("reach", 0.0)) if float(a.z) > 0.0 else 0.0) and d < bd and bool(a.in) and not a.going and a.hop.is_empty() and absf(lift(a.p) - lift(s.player.p)) < 8.0:
			bd = d
			best = a
	if best == null:
		return null
	return {"kind": "person", "pet": best, "p": best.p, "at": best.p, "d": bd, "name": str(best.name), "title": str(best.name).to_upper(), "what": "Pet the " + str(KINDS[best.kind][6])}

func pet(a: Dictionary):
	a.petted = PET + 0.6
	a.path = []
	a.erase("next")
	a.t = 3.0
	hand = {"a": a, "t": PET}
	s.player.face = ((a.p as Vector2) - s.player.p).angle()
	if a.kind == "cat":
		g.audio.play("cat_purr", Vector2.ZERO, -8.0)
	if not told and (g.home.st().get("pets", {}) as Dictionary).is_empty():
		told = true
		g.notify("Want one of your own? Kepler, Haven and other big stations have an animal shelter.", Color("#8fe07a"))

## Your pose while you do, or "".
func pose() -> String:
	if hand.is_empty():
		return ""
	var high: bool = float(hand.a.z) > 6.0 or hand.a.kind == "ox"
	return ("act:type%d:idle" if high else "act:work%d:kneel") % (int(float(hand.t) * 2.6) % 2)

# ------------------------------------------------------------------ drawing

func frame(a: Dictionary) -> String:
	if a.going:
		return "%s_w%d%s" % [a.nm, posmod(int(a.walk), 4), a.wear]
	return str(a.nm) + str(a.pose) + str(a.wear)

func draw(v):
	for a in list:
		if not bool(a.in) or not seen(a, 30.0):
			continue
		var nm := frame(a)
		if Lively.ready_now(v, nm):
			a["last"] = nm
		elif not a.has("last"):
			continue
		var face := float(a.face)
		if float(a.petted) > 0.0 and a.kind in SITS:             # leans into it
			face += sin(float(a.petted) * (13.0 if a.kind != "cat" else 4.0)) * 0.09
		var breath := 1.0 + (0.014 * sin(float(s.t) * 1.7 + float(a.k) * 50.0) if str(a.pose) in ["_z", "_l"] and not a.going else 0.0)
		v.put(a.last, a.p, face, float(a.k) * float(KINDS[a.kind][7]) * breath, Color(0, 0, 0.45 * float(a.get("flash", 0.0)), 1), lift(a.p) + float(a.z), order(a.p) + (float(a.at.get("front", 6.0)) if float(a.z) > 0.0 else 0.0))

## blob(point, radius) lays one shadow.
func shade(blob: Callable):
	for a in list:
		if bool(a.in) and float(a.z) <= 0.0 and seen(a, 20.0):
			blob.call(a.p, float(KINDS[a.kind][4]))
