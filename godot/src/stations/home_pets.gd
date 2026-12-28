extends "res://src/onfoot/pets.gd"
## Your own cat and dog, at home (home_base.gd `pets`). You adopt them at a
## station (stations/pet_shelter.gd), one of each at most. They follow you from
## room to room; stay a while and they find somewhere near you to lie down, on a
## chair, the sofa, your bed or their own, and come along again when you leave.
##
## Kept with the base (home.st().pets): breed and coat for good; name, collar
## and bed as you like, at its bed (pet_panel.gd). saved() makes good what is there.
## How they look: art/pet_coats.gd. Petting, hopping and walking: onfoot/pets.gd.

const Decor := preload("res://src/stations/decor.gd")
const PetCrew := preload("res://src/stations/pet_crew.gd")

const SORTS := ["cat", "dog"]
const BREED_NAMES := {
	"cat": {"short": "Shorthair", "long": "Longhair", "slim": "Slender"},
	"dog": {"shep": "Shepherd", "retr": "Retriever", "husk": "Husky", "hound": "Hound", "mast": "Mastiff", "terr": "Terrier"}}
const COAT_NAMES := {
	"cat": {"ginger": "Ginger tabby", "silver": "Silver tabby", "brown": "Brown tabby", "black": "Black", "tuxedo": "Black and white", "calico": "Tortoiseshell and white", "points": "Dark points", "blue": "Blue-grey", "white": "White"},
	"dog": {"saddle": "Black and tan", "golden": "Golden", "choc": "Chocolate", "wolf": "Wolf grey", "brindle": "Brindle", "fawn": "Fawn", "tanpatch": "Tan patches", "red": "Red", "piebald": "Black patches", "inkdog": "Black"}}
## What to choose for each part, in the order shown.
const PARTS := {
	"collar": {"band": "Plain band", "bell": "Bell", "studs": "Studs", "lit": "Lit band", "kerchief": "Kerchief", "none": "None"},
	"colour": {"red": "Red", "teal": "Teal", "navy": "Navy", "black": "Black", "rust": "Rust", "green": "Green", "violet": "Violet", "cream": "Cream"},
	"bed": {"nest": "Plush nest", "basket": "Wicker basket", "crate": "Old cargo crate", "cot": "Canvas cot", "tree": "Climbing post"},
	"cloth": {"sage": "Sage", "rust": "Rust", "blue": "Blue", "olive": "Olive", "oat": "Oat", "red": "Red", "violet": "Violet", "black": "Black"},
	"spot": {"bedside": "By your bed", "fire": "By the fire", "books": "By the bookshelf", "tank": "In the armoury"}}
const PART_NAMES := {"collar": "Collar", "colour": "Colour", "bed": "Bed", "cloth": "Cloth", "spot": "Where it stands"}
const COLOURS := {
	"colour": {"red": "#c42a2a", "teal": "#2a8576", "navy": "#1f2f5c", "black": "#141218", "rust": "#b4623f", "green": "#3f7d4f", "violet": "#5b3a8a", "cream": "#c9bc9e"},
	"cloth": {"sage": "#7f9c7e", "rust": "#b4623f", "blue": "#2a5f99", "olive": "#5d6236", "oat": "#b9a483", "red": "#8e1d1d", "violet": "#4a2a78", "black": "#443a36"}}
const START := {
	"cat": {"breed": "short", "coat": "ginger", "collar": "band", "colour": "red", "bed": "nest", "cloth": "sage", "spot": "bedside"},
	"dog": {"breed": "retr", "coat": "golden", "collar": "band", "colour": "teal", "bed": "basket", "cloth": "rust", "spot": "fire"}}
const NAME_LEN := 14
## Where a bed goes: room and room-local tiles; the nearest clear floor to it.
const SPOTS := {"bedside": ["quarters", 21.2, 3.7], "fire": ["common", 14.4, 2.7], "books": ["quarters", 11.4, 2.9], "tank": ["armoury", 7.4, 1.5]}
const BED_R := {"a": 10.0, "b": 14.0}
## Furniture they get up on: places on it (its own x and y), how high, whether
## a dog has room there too, and how far in front of it they are drawn.
const PERCH := {
	"vx_at_chair_e": [[Vector2(2.9, 0)], 9.5, false, 8.0], "vx_at_chair_w": [[Vector2(-2.9, 0)], 9.5, false, 8.0],
	"vx_at_sofa_n": [[Vector2(-18, -3), Vector2(18, -3)], 9.5, true, 14.0], "vx_at_bed": [[Vector2(-1.2, 15.6)], 11.5, true, 40.0]}
const DECOR_PERCH := {"sofa": 9.5, "bed": 11.0, "chair_lounge": 9.0}
const NEARBY := 270.0            # a place to lie is this near you, and
const LEFT := {"cat": 250.0, "dog": 170.0}           # they come after you once you are this far off
const BORED := {"cat": [4.0, 10.0], "dog": [7.0, 16.0]}    # s beside you before they look for one

var beds := {}                   # cat | dog -> {p, z, size, model, rect, foot}
var routed := false              # one way worked out a frame
var friends: PetCrew             # what they and your crew do together

func _init(home_base):
	super(home_base)
	rng.seed = 7741
	friends = PetCrew.new(self)
	for k in SORTS:
		if mine().has(k):
			_bed(k)
	for k in SORTS:
		if mine().has(k):
			_move_in(k)

# ------------------------------------------------------------- what is kept

func mine() -> Dictionary:
	return saved(g.home.st())

## The pets kept in a base's state, made good: what isn't known goes back to
## how one starts.
static func saved(st: Dictionary) -> Dictionary:
	if not st.get("pets") is Dictionary:
		st["pets"] = {}
	var all: Dictionary = st.pets
	for k in all.keys():
		if not (k is String and k in SORTS) or not all[k] is Dictionary:
			all.erase(k)
			continue
		var a: Dictionary = all[k]
		if not BREED_NAMES[k].has(str(a.get("breed", ""))):
			a["breed"] = START[k].breed
		if not COAT_NAMES[k].has(str(a.get("coat", ""))):
			a["coat"] = START[k].coat
		for part in PARTS:
			if not has_choice(k, part, str(a.get(part, ""))):
				a[part] = START[k][part]
		a["name"] = clean(str(a.get("name", "")))
		if a.name == "":
			a["name"] = NAMES[0 if k == "cat" else 1]
	return all

static func clean(t: String) -> String:
	return t.strip_edges().replace("\n", " ").left(NAME_LEN).strip_edges()

## A climbing post is no use to a dog.
static func has_choice(sort: String, part: String, key: String) -> bool:
	return PARTS[part].has(key) and not (sort == "dog" and part == "bed" and key == "tree")

## A new one for this base. Its name is one no other animal of yours has.
static func adopt(st: Dictionary, sort: String, breed: String, coat: String) -> Dictionary:
	var all := saved(st)
	var a: Dictionary = START[sort].duplicate()
	a.breed = breed
	a.coat = coat
	var free := NAMES.filter(func(n): return not all.values().any(func(b): return str(b.name) == n))
	a["name"] = free[randi() % free.size()]
	if all.values().any(func(b): return str(b.spot) == str(a.spot)):
		a.spot = PARTS.spot.keys().filter(func(q): return not all.values().any(func(b): return str(b.spot) == q))[0]
	all[sort] = a
	return a

## The model's name in what it wears: breed@coat.collar.colour (add()).
static func dressed(a: Dictionary) -> String:
	return "%s@%s%s" % [a.breed, a.coat, "" if str(a.collar) == "none" else ".%s.%s" % [a.collar, a.colour]]

static func bed_model(a: Dictionary) -> String:
	return "vx_own_bed_%s_%s@%s" % [a.bed, bed_size(a), a.cloth]

static func bed_size(a: Dictionary) -> String:
	return "a" if BREEDS[str(a.breed)] != "dog" else "b"

# ------------------------------------------------------------- moving in

func whose(sort: String) -> Dictionary:
	for a in list:
		if str(a.sort) == sort:
			return a
	return {}

func _bed(sort: String):
	var a: Dictionary = mine()[sort]
	var at: Array = SPOTS[a.spot]
	var r: Dictionary = s.first_room(at[0])
	if r.is_empty():
		r = s.rooms[0]
	var size := bed_size(a)
	var rad: float = BED_R[size]
	var p := _clear(s.at(r, at[1], at[2]) if str(r.key) == str(at[0]) else (Vector2(r.rect.position) + Vector2(r.rect.size) * 0.5) * 24.0, rad)
	var model := bed_model(a)
	var man = s.vox.sprite(model)
	var b := {"p": p, "size": size, "model": model, "z": float(man.lie) * 1.5 if man != null else 2.0, "on": Vector2(2.1, -3.0) if str(a.bed) == "tree" else Vector2.ZERO, "rect": Rect2(p - Vector2(rad, rad * 0.8), Vector2(rad * 2.0, rad * 1.6))}
	b["bowl"] = _bowl(p, rad)
	beds[sort] = b
	s.solids.append(b.rect)
	s.add_station("pet_bed", p + Vector2(0, rad + 11.0), r, "%s's bed: name, collar and bed" % str(a.name), SORTS.find(sort))

## Its bowl stands to one side of the bed.
func _bowl(p: Vector2, rad: float) -> Vector2:
	for d: Vector2 in [Vector2(rad + 8.0, 4.0), Vector2(-rad - 8.0, 4.0), Vector2(rad + 8.0, 12.0), Vector2(-rad - 8.0, 12.0)]:
		if open(p + d, 5.0) and absf(lift(p + d) - lift(p)) < 0.1:
			return p + d
	return Vector2.INF

func _unbed(sort: String):
	if not beds.has(sort):
		return
	s.solids.erase(beds[sort].rect)
	s.stations = s.stations.filter(func(q): return str(q.kind) != "pet_bed" or int(q.i) != SORTS.find(sort))
	beds.erase(sort)

## The nearest floor to p with room for something so big, and to walk past it.
func _clear(p: Vector2, r: float) -> Vector2:
	for i in range(240):
		var q := p + Vector2.from_angle(i * 2.4) * 2.6 * sqrt(float(i))
		if open(q, r + 2.0) and open(q + Vector2(0, r + 11.0), 6.0) and absf(lift(q + Vector2(r, 0)) - lift(q - Vector2(r, 0))) < 0.1 and absf(lift(q + Vector2(0, r)) - lift(q - Vector2(0, r))) < 0.1:
			return q
	return p

func _move_in(sort: String):
	var a: Dictionary = mine()[sort]
	var b: Dictionary = beds[sort]
	add(dressed(a), "", b.p, {"sort": sort, "places": [_own(sort)], "name": a.name, "k": 1.0, "mode": "rest", "bored": 8.0, "gap": 13.0 if sort == "cat" else 17.0, "side": -1.0 if sort == "cat" else 1.0})

func _own(sort: String) -> Dictionary:
	var b: Dictionary = beds[sort]
	return {"p": b.p + b.on, "z": b.z, "foot": b.p + Vector2(0, BED_R[b.size] + 9.0), "face": 0.3, "front": 9.0, "reach": 12.0, "own": true}

## After a choice in its panel: the animal and its bed as they now are.
func restyle(sort: String, part: String):
	var c: Dictionary = mine()[sort]
	var a := whose(sort)
	a.name = c.name
	if part in ["bed", "spot", "cloth", "name"]:
		_unbed(sort)
		_bed(sort)
		if s.get("mates") != null:
			s.mates.solid_n = -1         # they find their way round it anew
	if part in ["bed", "spot"]:
		a.hop = {}
		a.path = []
		a.erase("next")
		_sit_at(a, _own(sort))
		a.pose = "_s" if sort == "dog" else "_l"
		a.mode = "rest"
		a.t = 20.0
	if part in ["collar", "colour"]:
		var old := str(a.wear)
		a.wear = dressed(c).trim_prefix(str(c.breed))
		for nm in s.vox.sprites.keys():      # what it wore before is only memory
			if old != a.wear and str(nm).begins_with(a.nm) and str(nm).ends_with(old) and nm != a.get("last"):
				s.vox.sprites.erase(nm)

## It goes to live with somebody else.
func part_with(sort: String):
	_unbed(sort)
	mine().erase(sort)
	list = list.filter(func(a): return str(a.sort) != sort)
	hand = {}

# ------------------------------------------------------------- what a place answers

func way(a: Dictionary, to: Vector2) -> Array:
	if s.get("mates") == null or routed:
		return []
	routed = true
	var end: Vector2 = s.mates.nearest_free(to)
	return s.mates.way(a.p, end) if end != Vector2.INF else []

func open(p: Vector2, r: float) -> bool:
	return not s.blocked(p, r)

func lift(p: Vector2) -> float:
	return s.floor_z(p)

func seen(a: Dictionary, r: float) -> bool:
	return s.visible_at(a.p, r)

func awake(_a: Dictionary) -> bool:
	return true

# ------------------------------------------------------------------ moving

func step(dt: float):
	routed = false
	friends.step(minf(dt, 0.1))
	super(dt)

## Have you gone off, so that it comes after you?
func wants_you(a: Dictionary) -> bool:
	return (a.p as Vector2).distance_to(s.player.p) > float(LEFT[a.sort]) * (1.0 if friends.job_of(a).is_empty() else 1.6) and not away() and s.get("mates") != null

## Under a hand: yours, or one of the crew's.
func _greet(a: Dictionary, dt: float):
	super(a, dt)
	var j := friends.job_of(a)
	if not j.is_empty() and (hand.is_empty() or not is_same(hand.a, a)):
		a.face = rotate_toward(float(a.face), ((j.b.p as Vector2) - a.p).angle(), dt * 10.0)

func away() -> bool:
	return s.in_ship() or s.arrive >= 0.0 or s.launch >= 0.0 or s.asleep()

func _alone(a: Dictionary, dt: float):
	if float(a.petted) > 0.0 or not a.hop.is_empty():
		super(a, dt)
		return
	var far: float = (a.p as Vector2).distance_to(s.player.p)
	match str(a.mode):
		"busy":
			pass                         # friends moves it
		"heel":
			if away():
				a.mode = "rest"
				a.t = 0.0
				return
			_heel(a, dt)
			if float(a.still) > float(a.bored):
				_settle(a)
		"come":
			if far < 34.0 or away():
				_to_heel(a)
				return
			if a.path.is_empty():
				a.t = float(a.t) - dt
				if float(a.t) <= 0.0:
					a.t = 0.6
					if not _set_off(a, {"p": s.mates.nearest_free(s.player.p) if s.get("mates") != null else s.player.p}) and far > 420.0:
						_to_heel(a)          # no way round to you: it is there when you look
				return
			if _along(a, float(KINDS[a.kind][1]), dt):
				a.erase("next")
				a.t = 0.0
		_:
			if wants_you(a) and a.path.is_empty():
				a.mode = "come"
				a.t = 0.0 if a.sort == "dog" else rng.randf_range(0.3, 1.6)
				return
			super(a, dt)

func _to_heel(a: Dictionary):
	a.mode = "heel"
	a.path = []
	a.erase("next")
	a.trail = [s.player.p]
	a.still = 0.0
	a.moved = true
	a.owner = null
	a.bored = rng.randf_range(BORED[a.sort][0], BORED[a.sort][1])

## Behind you as a stranger's dog is behind them, but never out of a lift.
func _heel(a: Dictionary, dt: float):
	a.owner = s.player
	super(a, dt)
	a.owner = null

## Somewhere near you to lie down; four times in ten its own bed, if that is near.
func _settle(a: Dictionary):
	a.places = places_near(a)
	a.still = 0.0
	if a.places.is_empty() or not _set_off(a, a.places[rng.randi() % a.places.size()]):
		return
	a.mode = "rest"

func places_near(a: Dictionary) -> Array:
	var other: Array = list.filter(func(b): return not is_same(a, b)).map(func(b): return b.p)
	var all: Array = perches(a.sort).filter(func(q): return (q.p as Vector2).distance_to(s.player.p) < NEARBY and not other.any(func(p): return (p as Vector2).distance_to(q.p) < 14.0))
	var free: Array = []
	for q in all:                            # not where somebody sits, unless it goes on a lap
		for i in range(friends.fits(a, q)):
			free.append(q)
	all = free
	for i in range(2):                       # or the floor by your feet
		var p: Vector2 = s.player.p + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(26.0, 60.0)
		if open(p, 9.0):
			all.append({"p": p, "foot": p})
	all.append_array(friends.sides(a).filter(func(q): return (q.p as Vector2).distance_to(s.player.p) < NEARBY))
	var own := _own(a.sort)
	if (own.p as Vector2).distance_to(s.player.p) < NEARBY:
		for i in range(maxi(1, roundi(all.size() * 0.6))):
			all.append(own)
	return all

## Everything in the base a cat or a dog gets up on.
func perches(sort: String) -> Array:
	var all: Array = []
	for pr in s.props:
		var q: Array = PERCH.get(str(pr[0]), [])
		if q.is_empty() or (sort == "dog" and not bool(q[2])):
			continue
		for on: Vector2 in q[0]:
			all.append(_perch(pr[1] + on, float(q[1]), float(q[3])))
	if s.get("decor_ui") != null:
		for e in g.decor.st().placed:
			if DECOR_PERCH.has(str(e.key)) and s.decor_ui.mine(e) and not (sort == "dog" and str(e.key) == "chair_lounge"):
				all.append(_perch(Decor.solid(e, s.decor_ui.tiles_of(e)).get_center(), DECOR_PERCH[e.key], 14.0))
	return all.filter(func(q): return q.foot != Vector2.INF)

## A place on furniture; it hops up from the nearest clear floor beside it.
func _perch(p: Vector2, z: float, front: float) -> Dictionary:
	var foot := Vector2.INF
	for d: Vector2 in [Vector2(0, 26), Vector2(-26, 0), Vector2(26, 0), Vector2(0, -26), Vector2(-40, 0), Vector2(40, 0), Vector2(0, 44), Vector2(0, -44)]:
		if open(p + d, 6.0):
			foot = p + d
			break
	return {"p": p, "z": z, "foot": foot, "face": rng.randf_range(0.1, PI - 0.1), "front": front, "reach": 14.0}

# ------------------------------------------------------------------ petting

func near():
	var a = super()
	if a == null:
		return null
	return {"kind": "own_pet", "pet": a.pet, "p": a.p, "i": -1, "label": "Pet %s" % str(a.name)}

# ------------------------------------------------------------------ drawing

func draw(v):
	for k in beds:
		var b: Dictionary = beds[k]
		if s.visible_at(b.p, 40.0):
			v.put(b.model, b.p, 0.0, 1.0, Color(0, 0, 0, 1), lift(b.p), (b.p as Vector2).y)
	friends.draw(v)
	super(v)
