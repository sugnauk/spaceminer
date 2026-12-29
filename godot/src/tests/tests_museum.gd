extends RefCounted
## The museum at your home base (careers/museum.gd, stations/museum_hall.gd) and the robots who staff the base (stations/service_bots.gd).

const Data := preload("res://src/careers/museum.gd")
const Plans := preload("res://src/stations/museum_plans.gd")
const Hall := preload("res://src/stations/museum_hall.gd")
const UI := preload("res://src/stations/museum_ui.gd")
const Bots := preload("res://src/stations/service_bots.gd")
const T := 24.0

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func ok(c: bool, m: String):
	t.ok(c, m)

func suites() -> Array:
	return [test_museum_record, test_museum_pay, test_museum_steps, test_museum_outlaws, test_museum_stands, test_museum_progress, test_museum_hall, test_museum_visitors, test_museum_outside, test_base_robots]

func _setup():
	g.S = g.new_state(true)
	g.rebuild_all()
	g.S.credits = 1.0e7

## Inside the hall, with this many of its expansions.
func _hall(steps := 0):
	if not g.home.has_module("museum"):
		g.home.buy("museum")
	while g.museum.size() < steps:
		g.home.grow_museum()
	var wi: int = g.base.base_wi()
	g.travel(wi)
	g.exchange._swap(g.exchange.BASE, {"wi": wi, "home": true, "label": "HOME BASE", "sub": ""})
	return g.exchange.node

func test_museum_record():
	_setup()
	var mu = g.museum
	var lost: Array = []
	for w in Data.WINGS:
		for k in mu.ids(w):
			var a: Dictionary = mu.about(w, str(k))
			if str(a.get("name", "")) == "" or str(a.get("how", "")) == "" or not ResourceLoader.exists("res://assets/voxel/%s.png" % str(a.model)):
				lost.append("%s:%s" % [w, k])
	ok(lost.is_empty(), "every exhibit has a name, a way to get it and a model %s" % str(lost.slice(0, 6)))
	mu._sweep(true)
	mu.st().got["bones:ribs"] = {"t": 0, "wi": -1}
	mu._sweep(true)
	ok(not mu.st().got.has("bones:ribs"), "an older save's skeleton leaves the record")
	ok(not mu.mine("ships").is_empty() and mu.when("ships", mu.mine("ships")[0]).begins_with("From before"), "the ship you had already has no date")
	var n: int = mu.mine("ores").size()
	g.effects.on_collect(18, 3, Vector2.ZERO)
	ok(mu.has("ores", 18) and mu.mine("ores").size() == n + 1, "gold you mine is on the steps")
	ok(mu.when("ores", "18").contains(str(g.db.planets[int(g.S.current)].name)), "with the day and the place: %s" % mu.when("ores", "18"))
	ok(not mu.add("ores", 18), "only the first counts")
	g.S.hull_owned.append(5)
	mu._sweep(false)
	ok(mu.has("ships", str(g.db.hull(5).key)), "so is a ship you buy")
	g.giants.st().heads.append({"kind": "crab", "name": "Kettle", "t": 1700000000, "tier": 4, "wi": 2})
	mu._sweep(false)
	ok(mu.has("giants", "crab") and mu.when("giants", "crab").begins_with("14 Nov 2023"), "a giant keeps the day you beat it: %s" % mu.when("giants", "crab"))
	g.giants.st().heads.append_array([{"kind": "ray", "form": "spotted", "name": "Old Lanterns", "t": 1700000000, "tier": 4, "wi": 2}])
	mu._sweep(false)
	ok(mu.has("giants", "spotted") and not mu.has("giants", "ray") and str(mu.about("giants", "spotted").name) == "Spotted eagle ray", "the spotted ray has a stand of its own")
	g.giants.st().heads.append({"kind": "ray", "form": "stone", "name": "Old Millstone", "t": 1700000000, "tier": 4, "wi": 2})
	mu._sweep(false)
	ok(mu.has("giants", "ray") and str(mu.about("giants", "spotted").text).begins_with("Old Lanterns") and g.giants.heads().filter(func(h): return str(h.kind) == "ray").size() == 1, "and keeps it when you kill the stone one after")
	g.bus.emit_event("mothership_lost", {"id": "ship:rust", "name": "Test", "fac": "rust", "by": "concord", "wi": 1, "you": false})
	ok(not mu.has("flags", "rust"), "no flag for a fight you were not in")
	g.bus.emit_event("mothership_lost", {"id": "ship:rust", "name": "Test", "fac": "rust", "by": "concord", "wi": 1, "you": true})
	ok(mu.has("flags", "rust"), "a flag for one you were in")
	g.broadside.st().tally["oda"] = [1, 0, 0]
	mu._sweep(false)
	ok(mu.mine("cards") == ["oda"], "you hold the card of whoever you beat")
	var back: Dictionary = JSON.parse_string(JSON.stringify(mu.st()))
	ok(back.got.size() == mu.st().got.size() and back.got.has("ores:18"), "it all goes in the save")
	t.fresh()

func test_museum_pay():
	_setup()
	var mu = g.museum
	mu.st().begun = true
	for i in range(20):
		mu.step(Data.SWEEP + 0.01)
	ok(float(mu.st().till) == 0.0, "no hall, no visitors, no money")
	g.home.buy("museum")
	ok(g.home.has_module("museum") and mu.open(), "the hall is built")
	var low: float = mu.rate()
	for w in Data.WINGS:
		for k in mu.ids(w):
			mu.add(w, str(k))
	ok(is_equal_approx(mu.share(), 1.0) and is_equal_approx(mu.rate(), Data.FULL_PAY) and mu.rate() > low * 5.0, "a full hall pays best")
	ok(mu.visitors() == int(Data.VISITORS[1]), "and draws the most visitors")
	mu.st().till = 1.0e9
	mu.step(Data.SWEEP + 0.01)
	ok(float(mu.st().till) <= Data.FULL_PAY * Data.TILL_HOURS + 1.0, "the till only holds so much")
	var c: float = g.S.credits
	var n: float = mu.collect()
	ok(n > 0.0 and is_equal_approx(g.S.credits, c + n) and mu.collect() == 0.0, "you collect it once")
	ok(mu.guest_book().size() == 4, "the guest book has lines in it")
	t.fresh()

## Its expansions are bought in order, for money, and the base makes room.
func test_museum_steps():
	_setup()
	var mu = g.museum
	var hm = g.home
	ok(mu.size() == 0 and mu.grow_lock() != "" and not mu.grow(), "no hall, nothing to expand: %s" % mu.grow_lock())
	hm.buy("museum")
	hm.buy("hydro")
	ok(mu.size() == 0 and not hm.cells_of("museum")[0].has("step"), "an older save's hall has no expansions")
	var id := int(hm.cells_of("museum")[0].id)
	ok(is_equal_approx(mu.price(0), float(Data.STEPS[0].cost) + float(Data.STEPS[0].fee)), "the first has the builders' fee for moving your rooms")
	for w in Data.WINGS:
		for k in mu.ids(w):
			mu.add(w, str(k), -1, true)
	var paid: float = hm.cost_of("museum")
	var was := Vector2i(3, 3)
	for i in range(Data.STEPS.size()):
		var s: Dictionary = Data.STEPS[i]
		var price: float = mu.price(i)
		g.S.credits = price - 1.0
		ok(not mu.grow() and mu.size() == i, "%s costs %s" % [s.name, "₢%s" % g.fmt(price)])
		g.S.credits = price + 7.0
		ok(mu.grow() and mu.size() == i + 1 and is_equal_approx(float(g.S.credits), 7.0), "and is yours for that")
		paid += float(s.cost)
		var c: Dictionary = hm.cells_of("museum")[0]
		var now: Vector2i = hm.cell_size(c)
		ok(int(c.id) == id and now.x >= was.x and now.y >= was.y and Vector2(now) * Vector2(12, 10) == (Plans.PLANS[i + 1].size + Vector2(2, 2)), "the same room, %s squares now" % str(now))
		was = now
		ok(is_equal_approx(hm.worth(c), paid), "worth what you put in")
		ok(is_equal_approx(mu.share(), 1.0) and is_equal_approx(mu.rate(), Data.FULL_PAY * float(s.pay)) and mu.visitors() == int(Data.VISITORS[1]) + 3 * mini(i + 1, 2), "full, it draws %d visitors" % mu.visitors())
		ok(ResourceLoader.exists("res://assets/voxel/%s.png" % s.model), "there is a picture of it")
	ok(not mu.grow() and mu.grow_lock() != "", "then it is done: %s" % mu.grow_lock())
	var back: Dictionary = JSON.parse_string(JSON.stringify(hm.cells_of("museum")[0]))
	ok(int(back.step) == 3 and hm.cell_size(back) == was, "its size goes in the save")
	ok(mu.price(0) == float(Data.STEPS[0].cost), "the fee is charged once")
	# nothing you have built moves, but for that fee
	for look in ["yard", "ice", "forge", "den"]:
		_setup()
		hm.st().styles = ["ice", "forge", "den"]
		hm.set_style(look)
		for k in ["range", "hydro", "storage", "trophy", "obs"]:
			hm.buy(k)
		var stood := {}
		for c in hm.cells():
			stood[int(c.id)] = Vector2i(int(c.x), int(c.y))
		hm.buy("museum")
		ok(hm.cells().all(func(c): return not stood.has(int(c.id)) or stood[int(c.id)] == Vector2i(int(c.x), int(c.y))), "%s: buying a museum moves no room" % look)
		var there: Vector2i = Vector2i(int(hm.cells_of("museum")[0].x), int(hm.cells_of("museum")[0].y))
		mu.grow()
		ok(Vector2i(int(hm.cells_of("museum")[0].x), int(hm.cells_of("museum")[0].y)) != there, "its first expansion moves it to the middle")
		stood = {}
		for c in hm.cells():
			if str(c.key) != "museum":
				stood[int(c.id)] = Vector2i(int(c.x), int(c.y))
		mu.grow()
		mu.grow()
		hm.remove(int(hm.cells_of("museum")[0].id))
		ok(hm.cells().size() == stood.size() and hm.cells().all(func(c): return stood[int(c.id)] == Vector2i(int(c.x), int(c.y))), "and after that they stay, even if you sell it")
	# decor on its floor is on its floor after
	_setup()
	hm.buy("museum")
	id = int(hm.cells_of("museum")[0].id)
	var spots: Array = hm.decor_spots(id)
	ok(hm.place_decor(id, spots[-1], "vx_at_plant") and hm.place_decor(id, spots[0], "vx_at_plant"), "you put two plants in it")
	for i in range(3):
		hm.grow_museum()
		ok(hm.decor_in(id).size() == 2 and hm.decor_in(id).all(func(d): return hm.decor_spots(id).has(Vector2i(int(d.x), int(d.y)))), "they stand in a free place after an expansion too")
	t.fresh()

## The outlaws and the captain of the war you fought have stands; captains you never fought don't.
func test_museum_outlaws():
	_setup()
	var mu = g.museum
	g.home.buy("museum")
	ok(not mu.wings().has("outlaws") and not mu.wings().has("captains"), "the first hall has no room for them, and does not ask for them")
	g.bosses.st().wins["ivy"] = 2
	mu._sweep(true)
	ok(mu.mine("outlaws") == ["ivy"] and str(mu.about("outlaws", "ivy").text).ends_with("2 times."), "an outlaw you beat before is on record: %s" % mu.about("outlaws", "ivy").text)
	var ends := {}
	for k in g.db.data.STORIES:
		var w: Dictionary = g.db.data.STORIES[k].get("lastwar", {})
		if not w.is_empty():
			ends[str(w.captain)] = str(k)
	ok(ends.size() == Data.CAPTAINS.size() and ends.keys().all(func(k): return Data.CAPTAINS.has(k) and Data.CAPTAINS[k].story == ends[k]), "the captains are those of the last wars %s" % str(ends))
	g.home.grow_museum()
	g.home.grow_museum()
	var room = _hall()
	ok(not room.museum.stands.any(func(e): return e[0] == "captains") and room.museum.stands.filter(func(e): return e[0] == "outlaws").size() == 13, "a stand for each outlaw, and none for a war you have not fought")
	g.exchange._unmount()
	g.story.rec("patient_light").merge({"opened": true, "closed": true}, true)
	mu._sweep(false)
	room = _hall()
	ok(room.museum.stands.filter(func(e): return e[0] == "captains").map(func(e): return e[1]) == ["holt"], "the one you beat has the place at the top")
	g.exchange._unmount()
	t.fresh()

## Nothing hangs off its pedestal: a figure stays over the slab it stands on, but for what is up in the air at the back.
func test_museum_stands():
	var off: Array = []
	for m in g.museum.ids("giants").map(func(k): return str(g.museum.about("giants", k).model)) + g.museum.ids("outlaws").map(func(k): return "vx_pd_boss_" + k) + g.museum.ids("captains").map(func(k): return "vx_pd_boss_" + k):
		var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/voxel/%s.json" % m))
		var sheet := Image.load_from_file(ProjectSettings.globalize_path("res://assets/voxel/%s.png" % m))
		var w := int(info.w)
		var slab := Rect2i()
		var all := Rect2i()
		for z in range(int(info.depth)):
			var r := sheet.get_region(Rect2i(w * (z + 1), 0, w, int(info.h))).get_used_rect()
			if not r.has_area():
				continue
			if not slab.has_area():
				slab = r
				all = r
			all = all.merge(r)
		if all.position.x < slab.position.x - 2 or all.end.x > slab.end.x + 2 or all.end.y > slab.end.y + 2:
			off.append(m)
	ok(off.is_empty(), "every figure stays on its stand %s" % str(off))

## Every hull, story and kind of work has its place, and they show how far you are.
func test_museum_progress():
	_setup()
	var mu = g.museum
	var on: Array = mu.shelves().reduce(func(a, b): return a + b.hulls, [])
	ok(on.size() == g.db.data.HULLS.size() and g.db.data.HULLS.all(func(h): return on.has(str(h.key))), "every hull has one place on the shelves")
	ok(mu.shelves().all(func(b): return not b.hulls.is_empty()), "and no maker's shelf is empty")
	var bare: Array = g.db.data.HULLS.filter(func(h): return not ResourceLoader.exists("res://assets/voxel/vx_mu_ship_%s.png" % h.key)).map(func(h): return h.key)
	bare += g.db.data.HULLS.filter(func(h): return not ResourceLoader.exists("res://assets/voxel/vx_mu_big_%s.png" % h.key)).map(func(h): return h.key)
	ok(bare.is_empty(), "each has its toy, small and big (museum_ships.py) %s" % str(bare))
	var told: Array = mu.ids("stories")
	ok(told.size() == g.story.keys().size() and g.story.keys().all(func(k): return told.has(k) and Data.STORY_MODEL.has(k)), "every story has a niche")
	var odd: Array = g.mlog.TYPES.keys().filter(func(k): return not Data.WORKS.values().any(func(w): return (w.keys as Array).any(func(q): return k == q or (str(q).ends_with(":") and str(k).begins_with(str(q))))))
	ok(odd.is_empty(), "every kind of mission counts for a plaque %s" % str(odd))
	ok(mu.next_story() == "" and mu.plaque("cargo") == 0, "nothing to show yet")
	g.story.rec("dead_air").merge({"opened": true, "step": 2}, true)
	ok(mu.chapters("dead_air")[0] == 2 and mu.next_story() == "dead_air", "two lamps are lit in a story's niche")
	g.story.rec("dead_air").closed = true
	mu._sweep(false)
	ok(mu.has("stories", "dead_air") and mu.chapters("dead_air")[0] == mu.chapters("dead_air")[1] and mu.next_story() == "", "over, all are, and it is on show")
	for n in [[1, 1], [10, 2], [50, 3]]:
		g.mlog.tally("cargo:rush").done = n[0]
		ok(mu.plaque("cargo") == n[1], "%d cargo jobs: %s" % [n[0], Data.PLAQUE_NAMES[n[1]]])
	mu._sweep(false)
	ok(mu.has("works", "cargo"), "and the crate is on the steps")
	var w := "ships:%d" % Data.SHELVES.find("Halcyon Coachworks")
	for k in mu.ids(w).slice(1):
		mu.add("ships", k)
	ok("ships:%d" % mu.next_shelf()[0] == w and mu.next_shelf()[1] == 1, "the curator knows the shelf you have nearly filled")
	ok(g.codex.feats.metric("shelves") == 0.0, "nearly is not full")
	mu.add("ships", mu.ids(w)[0])
	g.codex.feats.cache.clear()
	ok(g.codex.feats.metric("shelves") == 1.0 and "ships:%d" % mu.next_shelf()[0] != w, "now it is")
	# Hedda finds you the giants whose stands are empty
	ok(mu.hunt_lock() != "" and not mu.ask_hedda(), "not before you hunt giants: %s" % mu.hunt_lock())
	g.bhunts.st().met = true
	g.giants.st().kills["worm"] = 1
	g.dhunts.auto = false
	g.dhunts.st().kills = {"moon": 1}
	g.dhunts.st().heads = [{"kind": "moon", "t": 1700000000, "wi": 1}]
	mu._sweep(false)
	ok(mu.next_giant() == "nebula" and mu.ask_hedda() and str(g.dhunts.st().open.beast) == "nebula", "ask for the next, and she has it")
	ok(not mu.ask_hedda() and mu.hunt_lock() != "", "once is enough: %s" % mu.hunt_lock())
	t.fresh()

func test_museum_hall():
	for n in range(Plans.PLANS.size()):
		_hall_of(n)

func _hall_of(n: int):
	_setup()
	g.S.hull_owned = [0, 1, 2]
	for w in Data.WINGS:
		for k in g.museum.ids(w).slice(1):
			g.museum.add(w, str(k), -1, true)
	var room = _hall(n)
	var pl: Dictionary = Plans.PLANS[n]
	print("  the museum with %d expansions" % n)
	ok(room.museum != null and room.museum.r.key == "museum", "you can walk into it")
	var kinds := {}
	var shut: Array = []
	for s in room.stations:
		if str(s.kind) in ["exhibit", "curator"]:
			kinds[str(s.get("wing", "desk")).get_slice(":", 0)] = true
			if room.solids.any(func(b): return (b as Rect2).has_point(s.p)):
				shut.append(str(s.get("wing", "desk")))
	ok(g.museum.wings().all(func(w): return kinds.has(w)) and kinds.has("desk"), "every wing can be read, and the curator is in")
	ok(shut.is_empty(), "from where you can stand %s" % str(shut))
	var h = room.museum
	ok(h.places.size() == g.db.data.HULLS.size() and h.tales.size() == g.museum.ids("stories").size() and (h.figures if n < 2 else h.stands.filter(func(e): return e[0] == "giants")).size() == g.museum.ids("giants").size(), "every ship, story and giant has its place")
	ok((h.figures + h.stands.map(func(e): return [e[1], e[2]])).all(func(e): return room.solids.any(func(b): return (b as Rect2).has_point(e[1]))) and h.places.all(func(e): return e[1].x > h.at(0, 0).x and e[1].x < h.at(pl.size.x, 0).x), "the giants on their stands, the ships between the walls")
	ok(pl.treasures.size() == Data.SPECIALS.size() + Data.PLACES.size() and Data.FLAGS.size() == Hall.FLAGS_V.size(), "so have treasures and flags")
	var todo: Array = [Vector2i(pl.stand * 2.0)]           # half tiles, from where you stand after buying it: every display can be walked to
	ok(not room.blocked(h.at(pl.stand.x, pl.stand.y), 7.0), "there is room for you there")
	var seen := {todo[0]: true}
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q: Vector2i = c + d
			if q.x >= 0 and q.y >= 0 and q.x <= pl.size.x * 2 and q.y <= pl.size.y * 2 and not seen.has(q) and not room.blocked(room.museum.at(q.x * 0.5, q.y * 0.5), 5.0):
				seen[q] = true
				todo.append(q)
	var lost: Array = room.stations.filter(func(s): return str(s.kind) == "exhibit" and not seen.keys().any(func(c): return room.museum.at(c.x * 0.5, c.y * 0.5).distance_to(s.p) < 20.0)).map(func(s): return [s.wing, (s.p - room.museum.at(0, 0)) / T])
	ok(seen.has(Vector2i(int(pl.size.x), 2)) and range(-3, 4).all(func(i): return not room.blocked(h.at(pl.size.x * 0.5 + i * 0.4, 1.0), 7.0)), "from the way in, which is clear")
	ok(lost.is_empty(), "and all of it can be walked up to %s" % str(lost))
	for w in g.museum.wings() + ["ships:0", "stories:main", "outlaws:dax", "giants:worm"]:
		room.open_modal(UI.Exhibit.new(g, room, w))
		if room.modal.box.get_child_count() < 2:
			ok(false, "%s has something to say" % w)
		room.modal.close()
	room.open_modal(UI.Desk.new(g, room))
	for tab in ["hall", "looks", "grow", "book", "next"]:
		room.modal.pick_tab(tab)
		ok(room.modal.box.get_child_count() >= 2, "the curator's page: %s" % tab)
	room.modal.close()
	for k in ["night", "old", "day"]:
		g.museum.set_look(k)
		room.museum.wear(k)
		var left: Array = (room.museum.r.statics + room.props + room.wwalls).filter(func(e): return str(e[0]).begins_with("vx_mu_") and not str(e[0]).begins_with("vx_mu_%s_" % k))
		var gone: Array = (room.museum.r.statics + room.props + room.wwalls).filter(func(e): return str(e[0]).begins_with("vx_mu_") and room.vox.sprite(str(e[0])) == null)
		ok(left.is_empty() and gone.is_empty(), "the whole hall changes to %s" % Data.LOOKS[k])
	g.exchange._unmount()
	t.fresh()

## Visitors never walk through anything, whichever two things they go between.
func test_museum_visitors():
	for n in range(Plans.PLANS.size() - 1):
		_visitors_of(n)

func _visitors_of(n: int):
	_setup()
	for w in Data.WINGS:
		for k in g.museum.ids(w):
			g.museum.add(w, str(k), -1, true)
	var room = _hall(n)
	var h = room.museum
	var spots: Array = h.pl.spots
	ok(h.guests.size() == int(Data.VISITORS[1]) + 3 * n and spots.size() >= h.guests.size() + 4, "a full hall is busy (%d expansions)" % n)
	var hit := {}
	for a in range(spots.size()):
		for b in range(spots.size()):
			if a == b:
				continue
			var p: Vector2 = spots[a][0]
			for q in h.way(a, b):
				var m := int(ceil(p.distance_to(q) / 0.25))
				for i in range(m + 1):
					var x: Vector2 = p.lerp(q, i / float(maxi(1, m)))
					var at: Vector2 = h.at(x.x, x.y)
					if room.solids.any(func(s): return (s as Rect2).grow(4.0).has_point(at)):
						hit[str(x.snapped(Vector2(0.5, 0.5)))] = "%d>%d" % [a, b]
				p = q
	ok(hit.is_empty(), "their ways are clear %s" % str(hit).left(300))
	var from: Array = h.guests.map(func(e): return e.p)
	for i in range(900):
		h.step(1.0 / 15.0)
	ok(range(from.size()).any(func(i): return from[i] != h.guests[i].p), "and they go from one thing to the next")
	var taken := {}
	for e in h.guests:
		taken[e.spot] = true
	ok(taken.size() == h.guests.size(), "no two want the same spot")
	g.exchange._unmount()
	t.fresh()

## From space: a roof of its own, and the works yard stands clear of it.
func test_museum_outside():
	_setup()
	var bh = g.base_hull
	g.home.buy("museum")
	var wi: int = g.base.base_wi()
	g.travel(wi)
	var w: Dictionary = g.S.worlds[wi]
	for k in ["dronefab", "factory", "tradeport", "shipyard"]:
		w.structures.append({"key": k, "p": Vector2.ZERO, "recipe": "auto", "prog": 0.0, "busy": "", "status": "idle", "built": 0.0})
	var pl: Dictionary = bh.plan()
	var r: Dictionary = pl.rooms.filter(func(x): return x.key == "museum")[0]
	var roof := Rect2(r.at - Vector2(3, 3) * bh.CELL * 0.5, Vector2(3, 3) * bh.CELL)
	ok(ResourceLoader.exists("res://assets/voxel/%s.png" % bh.model("museum")), "it has a roof")
	ok(pl.plots.all(func(p): return not roof.grow(20.0).has_point(p)), "the yard's buildings stand clear of it")
	ok(not roof.has_point(g.industry.crusher_pos(Vector2.ZERO)), "so does the crusher")
	for i in range(Data.STEPS.size()):
		g.home.grow_museum()
		var big: Array = bh.plan().rooms.filter(func(x): return x.key == "museum")
		ok(big.size() == 1, "still one room with %d expansions" % (i + 1))
		for kit in ["yard", "frost", "forge", "rock"]:
			ok(ResourceLoader.exists("res://assets/voxel/vx_roof_%s_museum_%d.png" % [kit, i + 1]), "with a roof to match (%s)" % kit)
	pl = bh.plan()
	var seen := {Vector2i.ZERO: true}
	var todo: Array = [Vector2i.ZERO]
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		for d in bh.DIRS:
			if pl.on.has(c + d) and not seen.has(c + d):
				seen[c + d] = true
				todo.append(c + d)
	ok(seen.size() == pl.on.size(), "one body, no loose parts")
	t.fresh()

## The staff of the base are robots (you hire people; they are crew).
func test_base_robots():
	_setup()
	for k in ["hydro", "hire"]:
		if not g.home.has_module(k):
			g.home.buy(k)
	var room = _hall()
	var folk: Array = room.npcs.filter(func(n): return not n.has("bot") and str(n.get("model", "")) != "vx_int_loader_bot")
	ok(folk.is_empty() and room.npcs.size() >= 5, "%d at work, all robots" % room.npcs.size())
	var gone: Array = []
	for k in Bots.VISITORS + Bots.WORKS:
		for m in [k, k + "_head"] + ([k + "_w"] if k in Bots.WORKS else []):
			if room.vox.sprite(Bots.BODY + m) == null:
				gone.append(m)
	ok(gone.is_empty(), "their models exist %s" % str(gone))
	ok(room.npcs.any(func(n): return str(n.get("bot", "")) == "smith"), "one of them keeps the ship workshop")
	g.exchange._unmount()
	t.fresh()
