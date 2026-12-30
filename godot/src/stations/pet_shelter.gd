extends RefCounted
## The animal shelter: a counter with somebody behind it and a few animals
## waiting beside it, on the floor of the stations in AT (deck_room.gd
## `shelter`). Here you adopt a cat and a dog, one of each at most, and choose
## breed and coat (ShelterPanel). They then live in your base: home_pets.gd.

const Folk := preload("res://src/onfoot/folk.gd")
const HomePets := preload("res://src/stations/home_pets.gd")
const PetPanel := preload("res://src/stations/pet_panel.gd")
const Pets := preload("res://src/onfoot/pets.gd")
const CharPanels := preload("res://src/stations/char_panels.gd")

const T := 24.0
## Station systems with one.
const AT := ["haven", "concord_prime", "kepler", "crossroads", "narrows", "ember", "aurora", "foundry", "anvil", "clan_hold"]
const FEE := 250.0
const HALF := Vector2(74, 16)    # what it takes of the floor, either side of its middle
const BLURB := {"cat": "Sleeps wherever it is warmest.", "dog": "Goes wherever you go."}

var g
var room
var p := Vector2.INF             # the middle of its counter
var who: Dictionary
var waiting: Array = []          # {nm, at, face, k, bed}
var t := 0.0

## Null where there is none, or no room for it.
static func seat(room_, key: String, free: Callable):
	if not key in AT:
		return null
	var o = new()
	o.g = room_.g
	o.room = room_
	o.p = o._place(room_.lift_front(room_.hangar_lift()), free)
	if o.p == Vector2.INF:
		return null
	var r := RandomNumberGenerator.new()
	r.seed = hash([key, "shelter"])
	o.who = Folk.make("vendor", r.randi() % 997)
	var cat: String = Pets.CATS[r.randi() % Pets.CATS.size()]
	var cat2: String = Pets.CATS[(Pets.CATS.find(cat) + 1 + r.randi() % (Pets.CATS.size() - 1)) % Pets.CATS.size()]
	var dog: String = ["retr@golden", "husk@wolf", "shep@saddle", "retr@choc", "hound@brindle"][r.randi() % 5]
	var lie := 2.25
	o.waiting = [
		{"nm": cat, "pose": "_z", "at": Vector2(-44, 2), "face": 0.0, "z": lie, "bed": "vx_own_bed_nest_a@" + ["sage", "oat", "blue"][r.randi() % 3]},
		{"nm": cat2, "pose": "_z", "at": Vector2(-66, -8), "face": 0.6, "z": 27.0, "on": Vector2(2.1, -3.0), "bed": "vx_own_bed_tree_a@rust"},
		{"nm": dog, "pose": "_l", "at": Vector2(48, 2), "face": PI * 0.42, "z": 2.4, "bed": "vx_own_bed_basket_b@" + ["rust", "olive", "red"][r.randi() % 3]}]
	room_.solids.append_array([Rect2(o.p - Vector2(24, 16), Vector2(48, 24)), Rect2(o.p + Vector2(-78, -16), Vector2(46, 26)), Rect2(o.p + Vector2(33, -10), Vector2(30, 22))])
	return o

## Level, clear floor near the lift you come in by, but not in front of it.
func _place(from: Vector2, free: Callable) -> Vector2:
	var all: Array = []
	for y in range(-30, 31):
		for x in range(-34, 35):
			var q := ((from / T).floor() + Vector2(x + 0.5, y + 0.5)) * T
			if q.distance_to(from) > 6.0 * T:
				all.append(q)
	all.sort_custom(func(a, b): return a.distance_squared_to(from) < b.distance_squared_to(from))
	for q: Vector2 in all:
		if _fits(q, free):
			return q
	return Vector2.INF

func _fits(q: Vector2, free: Callable) -> bool:
	var z: float = room.floor_z(q)
	for y in [0.0, 24.0, -16.0, 48.0]:
		for x in [0.0, -72.0, 72.0, -36.0, 36.0, -54.0, 54.0, -18.0, 18.0]:
			var a := q + Vector2(x, y)
			if absf(room.floor_z(a) - z) > 0.5 or not free.call(a, 11.0):
				return false
	return true

func step(dt: float):
	t += dt

func front() -> Vector2:
	return p + Vector2(0, 16)

## What the use key offers there, or null.
func near(at: Vector2):
	if at.distance_to(front()) > 34.0:
		return null
	return {"kind": "tram", "p": p, "shelter": true, "title": "ANIMAL SHELTER", "what": "Adopt a cat or a dog"}

func on_map(within := Rect2()) -> Array:
	return [] if within.has_area() and not within.has_point(p) else [{"p": front(), "kind": "service", "name": "Animal shelter", "sub": "Adopt a cat or a dog"}]

func open():
	room.open_modal(ShelterPanel.new(g, room))

func draw(v):
	if not room.visible_at(p, 110.0):
		return
	var z: float = room.floor_z(p)
	v.put("vx_int_counter", p, 0.0, 1.0, Color(float(room.HALL_SLOT) / 255.0, 0, 0, 1), z, p.y)
	var close: bool = room.player.p.distance_to(p) < 60.0
	var at := p - Vector2(0, 11)
	Folk.draw(v, who, at, PI * 0.5, z, at.y, 0.0, false, Folk.doing(who, "talk" if close else "serve", t), "", Folk.toward(at, PI * 0.5, room.player.p) if close else 0.0)
	for i in range(waiting.size()):
		var a: Dictionary = waiting[i]
		var q: Vector2 = p + a.at
		var breed: String = str(a.nm).get_slice("@", 0)
		v.put(a.bed, q, 0.0, 1.0, Color(0, 0, 0, 1), z, q.y)
		var pose: String = a.pose
		if close and a.pose == "_z" and i == 0:
			pose = "_l"                    # one ear open for whoever stops
		v.put("vx_own_" + breed + pose + str(a.nm).trim_prefix(breed), q + a.get("on", Vector2.ZERO), a.face, float(Pets.KINDS[Pets.BREEDS[breed]][7]) * (1.0 + 0.012 * sin(t * 1.7 + i * 2.0)), Color(0, 0, 0, 1), z + float(a.z), q.y + 9.0)
	v.add_light(p + Vector2(0, 14), z + 40.0, 130.0, Color(1.0, 0.82, 0.55), 0.7)

class ShelterPanel extends CharPanels.Base:
	var sort := "cat"
	var pick := {}                 # cat | dog -> {breed, coat, collar}

	func _init(game, r):
		for k in HomePets.SORTS:
			pick[k] = {"breed": HomePets.START[k].breed, "coat": HomePets.START[k].coat, "collar": "none", "colour": "red"}
		super(game, r)

	func accent() -> Color:
		return Color("#e0a060")

	func icon_name() -> String:
		return "people"

	func leave_text() -> String:
		return "Leave the shelter"

	func kiosk_tabs() -> Array:
		return [["cat", "Cats"], ["dog", "Dogs"]]

	func kiosk_tab() -> String:
		return sort

	func pick_tab(id: String):
		sort = id
		rebuild()

	func rebuild():
		var keep := scroll.scroll_vertical
		clear()
		var a: Dictionary = pick[sort]
		var mine: Dictionary = HomePets.saved(g.home.st())
		heading("ANIMAL SHELTER", "One cat and one dog find room in your base")
		if mine.has(sort):
			box.add_child(PetPanel.Pic.new(func(): return HomePets.saved(g.home.st()).get(sort, a)))
			box.add_child(para("%s is at your base. To adopt another %s, bring this one back first: at its bed, under Name." % [mine[sort].name, sort], g.ui.C_TEXT))
			return
		box.add_child(PetPanel.Pic.new(func(): return pick[sort]))
		box.add_child(para(words(a), g.ui.C_DIM))
		choice_row("Breed", HomePets.BREED_NAMES[sort], a.breed, {}, func(k): choose("breed", k))
		choice_row("Coat", HomePets.COAT_NAMES[sort], a.coat, {}, func(k): choose("coat", k))
		var poor: bool = float(g.S.credits) < FEE
		action("Adopt  ₢%s" % g.fmt(FEE), adopt, poor, "Not enough credits" if poor else "")
		(func(): scroll.scroll_vertical = keep).call_deferred()

	func words(a: Dictionary) -> String:
		return "%s, %s. %s" % [HomePets.BREED_NAMES[sort][a.breed], str(HomePets.COAT_NAMES[sort][a.coat]).to_lower(), BLURB[sort]]

	func choose(part: String, k: String):
		pick[sort][part] = k
		g.audio.play("tick", Vector2.ZERO)
		rebuild()

	func adopt():
		if HomePets.saved(g.home.st()).has(sort) or float(g.S.credits) < FEE:
			return
		g.S.credits = float(g.S.credits) - FEE
		var a: Dictionary = HomePets.adopt(g.home.st(), sort, pick[sort].breed, pick[sort].coat)
		g.audio.play("purchase", Vector2.ZERO, -6.0)
		g.notify("%s is on the way to your base. Name, collar and bed are yours to choose there." % a.name, Color("#8fe07a"))
		rebuild()
