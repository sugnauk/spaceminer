extends RefCounted
## Your own cat and dog: their coats (art/pet_coats.gd), adopting them
## (stations/pet_shelter.gd) and life at home (stations/home_pets.gd).

const Gen := preload("res://src/onfoot/crew_gen.gd")
const HomePets := preload("res://src/stations/home_pets.gd")
const PetPanel := preload("res://src/stations/pet_panel.gd")
const PetCoats := preload("res://src/art/pet_coats.gd")
const Shelter := preload("res://src/stations/pet_shelter.gd")
const Pets := preload("res://src/onfoot/pets.gd")
const Packed := preload("res://src/art/packed_tex.gd")

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_coats, test_kept, test_shelter, test_at_home, test_with_crew]

func ok(c: bool, what: String):
	t.ok(c, what)

## Every breed, coat, collar and bed there is to choose has what it needs, and
## a dressed animal has its coat's colours and nothing else.
func test_coats():
	var d := PetCoats.data()
	for sort in HomePets.SORTS:
		ok(HomePets.BREED_NAMES[sort].keys().all(func(b): return (Pets.BREEDS[b] == "cat") == (sort == "cat")), "%s breeds" % sort)
		ok(HomePets.COAT_NAMES[sort].keys().all(func(c): return d.coats.has(c)), "every coat a %s can have is in the table" % sort)
	ok(HomePets.PARTS.collar.keys().all(func(c): return c == "none" or d.collars.has(c)), "and every collar")
	ok(HomePets.PARTS.colour.keys().all(func(c): return d.collar_colours.has(c)) and HomePets.PARTS.cloth.keys().all(func(c): return d.bed_colours.has(c)), "and every colour")
	for l in [Pets.CATS, Pets.DOGS, Pets.GUARDS]:
		for nm: String in l:
			var w := nm.get_slice("@", 1).split(".")
			ok(Pets.BREEDS.has(nm.get_slice("@", 0)) and d.coats.has(w[0]) and (w.size() == 1 or d.collars.has(w[1]) and d.collar_colours.has(w[2])), "%s is one there can be" % nm)
	var plain := _rows("vx_own_short_s@ginger")
	var dressed := _rows("vx_own_short_s@ginger.bell.navy")
	var lut := Marshalls.base64_to_raw(str(d.coats.ginger))
	ok(plain.keys().all(func(m): return lut.find(m) >= 0), "a ginger cat is all ginger's colours")
	ok(not plain.has(int(d.collar_colours.navy)) and dressed.has(int(d.collar_colours.navy)) and dressed.has(int(d.collars.bell)), "its collar and bell are on it")
	ok(_rows("vx_own_terr@piebald").keys() != _rows("vx_own_terr@red").keys(), "another coat is another colour")
	for b in HomePets.PARTS.bed:
		for size in (["a"] if b == "tree" else ["a", "b"]):
			var m = PetCoats.model("vx_own_bed_%s_%s@red" % [b, size])
			ok(m != null and float(m.get("lie", 0.0)) > 0.0, "a %s to lie on (%s)" % [b, size])

## The materials a model shows: {row: how many}.
func _rows(nm: String) -> Dictionary:
	var m = PetCoats.model(nm)
	var out := {}
	if m == null:
		return out
	var px := Packed.pixels(m.tex).get_data()
	var row := int(m.w) * (1 + int(m.depth)) * 4
	for y in range(int(m.h)):
		for i in range(y * row + int(m.w) * 4, (y + 1) * row, 4):
			if px[i + 3] > 0:
				out[px[i]] = int(out.get(px[i], 0)) + 1
	return out

func test_kept():
	var st := {"pets": {"cat": {"breed": "lion", "coat": "golden", "collar": 7, "name": "  A name far too long for a cat "}, "parrot": {}, "dog": 3}}
	var l := HomePets.saved(st)
	ok(l.keys() == ["cat"], "only a cat and a dog are kept")
	ok(l.cat.breed == "short" and l.cat.coat == "ginger" and l.cat.collar == "band" and (l.cat.name as String).length() <= HomePets.NAME_LEN, "what isn't known is made good")
	ok(HomePets.saved({"pets": {"dog": {"bed": "tree"}}}).dog.bed != "tree", "no dog sleeps up a post")
	st = {}
	var a := HomePets.adopt(st, "cat", "slim", "points")
	var b := HomePets.adopt(st, "dog", "terr", "piebald")
	ok(a.name != b.name and a.spot != b.spot and st.pets.size() == 2, "each has a name and a corner of its own")
	b["spot"] = a.spot
	var back = JSON.parse_string(JSON.stringify(st))
	ok(HomePets.saved(back) == st.pets, "and they come back from a save as they were")

func test_shelter():
	var wi: int = g.db.capital_planet(g.db.system_by_key("concord"))
	g.S.current = wi
	var o := {"wi": wi, "label": "x", "region": g.exchange.FStyle.station_key(g, g.galaxy.system_of(wi))}
	var seen := 0
	for key in Shelter.AT:
		var si: int = g.db.systems.find_custom(func(s): return str(s.key) == key)
		ok(si >= 0, "%s is a place" % key)
	for key in ["concord_prime", "kepler"]:
		var si: int = g.db.systems.find_custom(func(s): return str(s.key) == key)
		wi = g.db.capital_planet(si)
		g.S.current = wi
		o = {"wi": wi, "label": "x", "region": g.exchange.FStyle.station_key(g, g.galaxy.system_of(wi))}
		g.exchange._swap(g.exchange.hall_scene(o), o)
		var room = g.exchange.node
		var sh = room.shelter
		ok(sh != null, "%s has an animal shelter" % key)
		if sh == null:
			g.exchange._unmount()
			continue
		seen += 1
		room.player.p = sh.front() + Vector2(0, 8)
		ok(not room.blocked(room.player.p, 7.0) and room.crowd.path(0, room.lift_front(room.hangar_lift()), room.player.p).size() > 0, "%s: you can walk up to it" % key)
		room.update_near()
		ok(room.near is Dictionary and room.near.has("shelter"), "%s: it is what you use there" % key)
		room.interact()
		var m = room.modal
		ok(m is Shelter.ShelterPanel, "%s: it opens" % key)
		g.home.st().erase("pets")
		m.pick_tab("dog")
		m.choose("breed", "husk")
		g.S.credits = 10.0
		m.adopt()
		ok(HomePets.saved(g.home.st()).is_empty(), "nothing without the fee")
		g.S.credits = 1000.0
		m.adopt()
		m.adopt()
		ok(HomePets.saved(g.home.st()).size() == 1 and str(g.home.st().pets.dog.breed) == "husk" and is_equal_approx(float(g.S.credits), 1000.0 - Shelter.FEE), "one husky, paid for once")
		m.close()
		g.exchange._unmount()
	ok(seen > 0, "a shelter was tried")
	g.home.st().erase("pets")

func test_at_home():
	var st: Dictionary = g.home.st()
	st.erase("pets")
	HomePets.adopt(st, "cat", "long", "tuxedo")
	HomePets.adopt(st, "dog", "retr", "golden")
	g.home.buy("quarters")
	g.exchange._swap(g.exchange.BASE, {"wi": g.base.base_wi(), "home": true, "label": "HOME", "sub": ""})
	var room = g.exchange.node
	var pets = room.pets
	ok(pets != null and pets.list.size() == 2 and pets.beds.size() == 2, "both are at home")
	ok(pets.beds.values().all(func(b): return not (b.rect as Rect2).grow(6.0).has_point(room.player.p)), "no bed where you come in")
	ok(not (pets.beds.cat.rect as Rect2).intersects(pets.beds.dog.rect), "each bed has its own floor")
	for i in range(3):
		room._process(0.05)
	# off to the far side of the base: they come after you
	var r: Dictionary = room.first_room("workshop")
	room.player.p = room.mates.nearest_free(room.at(r, 11.0, 6.5))
	var bumped := 0
	for i in range(900):
		pets.step(0.05)
		for a in pets.list:
			if a.going and a.hop.is_empty() and float(a.z) <= 0.0 and room.blocked(a.p, 2.0):
				bumped += 1
	ok(pets.list.all(func(a): return (a.p as Vector2).distance_to(room.player.p) < 330.0), "they come after you: %s" % [pets.list.map(func(a): return int((a.p as Vector2).distance_to(room.player.p)))])
	ok(bumped < 20, "round the furniture, not through it (%d)" % bumped)
	# and in the quarters they lie on things
	var q: Dictionary = room.first_room("quarters")
	room.player.p = room.mates.nearest_free(room.at(q, 14.5, 4.4))
	var up := {}
	for i in range(30000):
		if up.has(["cat", false]) and up.has(["dog", false]) and up.size() > 2:
			break
		pets.step(0.05)
		for a in pets.list:
			if float(a.z) > 0.0 and a.hop.is_empty():
				up[[a.sort, a.at.get("own", false)]] = true
	ok(up.has(["cat", false]) and up.has(["dog", false]), "both get up on the furniture: %s" % [up.keys()])
	ok(up.has(["cat", true]) or up.has(["dog", true]), "and use their own beds")
	# under your hand
	var cat: Dictionary = pets.whose("cat")
	room.player.p = cat.at.get("foot", cat.p + Vector2(0, 14)) if float(cat.z) > 0.0 else cat.p + Vector2(0, 14)
	cat.going = false
	cat.path = []
	cat.hop = {}
	var n = pets.near()
	ok(n != null and n.kind == "own_pet", "one is there to pet")
	if n != null:
		pets.pet(n.pet)
		ok(pets.pose() != "", "you bend down to it")
	# its panel
	for b in room.stations.filter(func(x): return str(x.kind) == "pet_bed"):
		ok(not room.blocked(b.p, 6.0), "you can stand at the bed")
	var p = PetPanel.PetPanel.new(g, room, "cat")
	room.open_modal(p)
	p.pick("collar", "kerchief")
	p.pick("colour", "violet")
	ok(str(cat.wear) == "@tuxedo.kerchief.violet", "a new collar goes on at once")
	p.pick_tab("bed")
	p.pick("bed", "tree")
	p.pick("spot", "tank")
	ok(str(pets.beds.cat.model).begins_with("vx_own_bed_tree") and str(room.room_at(pets.beds.cat.p).get("key", "")) == "armoury", "a new bed, in the armoury")
	ok(room.stations.filter(func(x): return str(x.kind) == "pet_bed").size() == 2 and room.solids.count(pets.beds.cat.rect) == 1, "and the old one is gone")
	p.call_it("  Moth ")
	ok(str(st.pets.cat.name) == "Moth" and cat.name == "Moth", "it goes by its new name")
	p.pick_tab("name")
	p.goodbye()
	ok(st.pets.has("cat"), "goodbye asks twice")
	p.goodbye()
	ok(not st.pets.has("cat") and pets.list.size() == 1 and pets.beds.size() == 1, "then it has a new home")
	g.exchange._unmount()
	st.erase("pets")

## Your crew at home get up to stroke, feed and play with them, call them over
## and talk about them; each animal has a favourite.
func test_with_crew():
	var st: Dictionary = g.home.st()
	st.erase("pets")
	HomePets.adopt(st, "cat", "short", "silver").name = "Moth"
	HomePets.adopt(st, "dog", "terr", "piebald").name = "Biscuit"
	g.home.buy("quarters")
	for job in ["cook", "gunner", "medic"]:
		var c := Gen.roll("pets" + job)
		c.job = job
		c.kind = "human"
		g.crew.hire(c, 0.0)
	g.exchange._swap(g.exchange.BASE, {"wi": g.base.base_wi(), "home": true, "label": "HOME", "sub": ""})
	var room = g.exchange.node
	for i in range(4):
		room._process(0.05)
	var pets = room.pets
	var life = room.mates
	var f = pets.friends
	for i in range(30):
		life.step(0.05)
		pets.step(0.05)
	var who: Array = life.folk.filter(func(b): return f.hands(b.c))
	ok(who.size() == 3, "the crew are at home (%d)" % who.size())
	ok(pets.mine().values().all(func(a): return HomePets.PetCrew.pal_name(g, a) != ""), "each has a favourite among them")
	ok(who.all(func(b): return HomePets.PetCrew.lines(g, b.c).size() > 1 and not HomePets.PetCrew.lines(g, b.c).any(func(l): return "{" in l)), "they have something to say about both")
	ok(pets.beds.keys().all(func(k): return f.bowl(k) != Vector2.INF), "a bowl by each bed")
	for kind in f.KINDS:
		for a in pets.list:
			for x in who:                    # nobody else is busy with it
				x.chore = {}
				x.next = null
				x.path = []
				x.till = life.t + 9000.0
			f.jobs = []
			f.fed = {} if a.sort == "dog" else {"dog": f.t}
			if kind == "feed" and a.sort == "dog":
				f.fed = {"cat": f.t}
			a.merge({"mode": "rest", "path": [], "hop": {}, "petted": 0.0, "z": 0.0, "at": {}}, true)
			a.erase("next")
			a.p = pets._own(a.sort).foot
			room.player.p = room.mates.nearest_free(a.p + Vector2(50, 40))
			for o in pets.list.filter(func(o): return not is_same(o, a)):
				o.mode = "off"               # only this one is to be had
				o.t = 1e6
			var b: Dictionary = who[0]
			b.place = b.place if b.place != null else life.places[0]
			var given: bool = life.chores.give(b, kind)
			var saw := {}
			for i in range(3000):
				life.step(0.05)
				a.t = maxf(float(a.t), 3.0)
				pets.step(0.05)
				var j: Dictionary = f.job_of(a)
				if not j.is_empty():
					saw[str(j.st)] = true
					if j.kind == "stroke" and float(a.petted) > 0.0:
						saw["petted"] = true
				elif saw.size() > 0:
					break
			var want: Array = {"stroke": ["petted"], "feed": ["eat"], "play": ["roll", "back"]}[kind]
			ok(given and want.all(func(q): return saw.has(q)), "%s the %s: %s" % [kind, a.sort, saw.keys()])
			ok(str(a.mode) != "busy", "and then it is let go")
			for o in pets.list:
				o.mode = "rest"
	# on a lap, or making room
	var man: Dictionary = who[0]
	for a in pets.list:
		var up: Array = pets.perches(a.sort)
		pets._sit_at(a, up[0])
		a.mode = "rest"
		man.merge({"p": up[0].p, "sit": true, "moving": false, "next": null, "path": [], "chore": {}, "face": 0.0}, true)
		f.jobs = []
		f._laps(0.05)
		ok(bool(a.get("lap", false)) if a.sort == "cat" else a.has("next"), "somebody sits down where the %s lies" % a.sort)
		a.merge({"mode": "rest", "path": [], "hop": {}, "z": 0.0, "at": {}}, true)
		a.erase("next")
	man.sit = false
	# by somebody's side
	for a in pets.list:
		var all: Array = f.sides(a)
		ok(all.is_empty() or all.all(func(q): return not room.blocked(q.p, 5.0)), "room to lie by them")
	g.exchange._unmount()
	for c in g.crew.list().duplicate():
		g.crew.list().erase(c)
	st.erase("pets")
