extends RefCounted
## The museum at your home base (careers/museum.gd, stations/museum_hall.gd) and the robots who staff the base (stations/service_bots.gd).

const Data := preload("res://src/careers/museum.gd")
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
	return [test_museum_record, test_museum_pay, test_museum_leviathan, test_museum_hall, test_museum_visitors, test_museum_outside, test_base_robots]

func _setup():
	g.S = g.new_state(true)
	g.rebuild_all()
	g.S.credits = 1.0e7

func _hall():
	if not g.home.has_module("museum"):
		g.home.buy("museum")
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
	ok(mu.has("bones", Data.GIVEN) and mu.mine("bones").size() == 1, "the ribs come with the hall")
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

## The bones come out of the leviathan hunts Hedda already has (careers/deep_hunts.gd).
func test_museum_leviathan():
	_setup()
	var mu = g.museum
	g.home.buy("museum")
	mu.look_round()
	ok(mu.next_haul() == 0 and mu.hunt_lock() != "" and not mu.ask_hedda(), "nobody knows whose ribs they are: %s" % mu.hunt_lock())
	g.bhunts.st().met = true
	g.giants.st().kills["worm"] = 1
	g.dhunts.auto = true
	mu.step(Data.SWEEP + 0.01)
	ok(bool(mu.st().told), "once you hunt giants for her, Hedda rings about them")
	g.dhunts.auto = false
	g.dhunts.st().open = g.dhunts.make(-1, "moon")
	ok(mu.ask_hedda() and str(g.dhunts.st().open.beast) == Data.BEAST, "ask, and the leviathan is the hunt she has")
	ok(not mu.ask_hedda() and mu.hunt_lock() != "", "once is enough: %s" % mu.hunt_lock())
	ok(not mu.christen(Data.NAMES[0]), "no name before it is whole")
	for i in range(Data.HAULS.size()):
		if i > 0:
			ok(mu.ask_hedda(), "she finds another cloud")
		ok(g.dhunts.take(), "you take it")
		ok("already" in mu.hunt_lock(), "one hunt at a time")
		g.dhunts.came_out("lost")
		mu._sweep(false)
		ok(mu.next_haul() == i, "thrown out, you bring nothing home")
		g.dhunts.came_out("won")
		mu._sweep(false)
		ok(Data.HAULS[i].all(func(k): return mu.has("bones", k)) and mu.when("bones", Data.HAULS[i][0]) != "Came with the hall", "haul %d is on the stage" % (i + 1))
	ok(mu.whole() and mu.mine("bones").size() == Data.BONES.size(), "three hunts, and it is whole")
	ok(mu.has("deep", "nebula") and not mu.has("deep", "ring"), "with a lamp of the living one in the case")
	ok(mu.christen(Data.NAMES[1]) and mu.beast_name() == Data.NAMES[1], "you name it")
	# somebody who hunted before they had a hall
	_setup()
	g.dhunts.st().kills = {"nebula": 2, "moon": 1}
	g.home.buy("museum")
	mu.look_round()
	ok(mu.next_haul() == 2 and mu.has("deep", "moon"), "hunts from before the hall count")
	t.fresh()

func test_museum_hall():
	_setup()
	var room = _hall()
	ok(room.museum != null and room.museum.r.key == "museum", "you can walk into it")
	var kinds := {}
	var shut: Array = []
	for s in room.stations:
		if str(s.kind) in ["exhibit", "curator"]:
			kinds[str(s.get("wing", "desk"))] = true
			if room.solids.any(func(b): return (b as Rect2).has_point(s.p)):
				shut.append(str(s.get("wing", "desk")))
	ok(Data.WINGS.keys().all(func(w): return kinds.has(w) or (w == "bones" and Hall.P.stage == null)) and kinds.has("desk"), "every wing can be read, and the curator is in")
	ok(shut.is_empty(), "from where you can stand %s" % str(shut))
	ok(Hall.P.beasts.size() >= g.museum.ids("giants").size() and (Hall.P.has("shelf") or Hall.P.treasures.size() >= Data.SPECIALS.size() + Data.PLACES.size()), "every giant and treasure has a stand")
	var todo: Array = [Vector2i(33, 7)]                   # half tiles, from beside the stage: every display can be walked to
	var seen := {todo[0]: true}
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if n.x >= 0 and n.y >= 0 and n.x <= 68 and n.y <= 35 and not seen.has(n) and not room.blocked(room.museum.at(n.x * 0.5, n.y * 0.5), 5.0):
				seen[n] = true
				todo.append(n)
	var lost: Array = room.stations.filter(func(s): return str(s.kind) == "exhibit" and not seen.keys().any(func(c): return room.museum.at(c.x * 0.5, c.y * 0.5).distance_to(s.p) < 20.0)).map(func(s): return [s.wing, (s.p - room.museum.at(0, 0)) / T])
	ok(lost.is_empty(), "and all of it can be walked up to %s" % str(lost))
	for w in Data.WINGS:
		room.open_modal(UI.Exhibit.new(g, room, w))
		if room.modal.box.get_child_count() < 2:
			ok(false, "%s has something to say" % w)
		room.modal.close()
	room.open_modal(UI.Desk.new(g, room))
	for tab in ["hall", "looks", "book", "beast"]:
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
	_setup()
	for w in Data.WINGS:
		for k in g.museum.ids(w):
			g.museum.add(w, str(k), -1, true)
	var room = _hall()
	var h = room.museum
	ok(h.guests.size() == int(Data.VISITORS[1]), "a full hall is busy")
	var hit := {}
	for a in range(Hall.P.spots.size()):
		for b in range(Hall.P.spots.size()):
			if a == b:
				continue
			var p: Vector2 = Hall.P.spots[a][0]
			for q in Hall.way(a, b):
				var n := int(ceil(p.distance_to(q) / 0.25))
				for i in range(n + 1):
					var x: Vector2 = p.lerp(q, i / float(maxi(1, n)))
					var at: Vector2 = h.at(x.x, x.y)
					if room.solids.any(func(s): return (s as Rect2).grow(4.0).has_point(at)):
						hit["%d>%d at %s" % [a, b, str(x)]] = true
				p = q
	ok(hit.is_empty(), "their ways are clear %s" % str(hit.keys().slice(0, 4)))
	var from: Array = h.guests.map(func(n): return n.p)
	for i in range(900):
		h.step(1.0 / 15.0)
	ok(range(from.size()).any(func(i): return from[i] != h.guests[i].p), "and they go from one thing to the next")
	var spots := {}
	for n in h.guests:
		spots[n.spot] = true
	ok(spots.size() == h.guests.size(), "no two want the same spot")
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
	for k in ["power", "factory", "lab", "shipyard"]:
		w.structures.append({"key": k, "p": Vector2.ZERO, "recipe": "auto", "prog": 0.0, "busy": "", "status": "idle", "built": 0.0})
	var pl: Dictionary = bh.plan()
	var r: Dictionary = pl.rooms.filter(func(x): return x.key == "museum")[0]
	var roof := Rect2(r.at - Vector2(3, 2) * bh.CELL * 0.5, Vector2(3, 2) * bh.CELL)
	ok(ResourceLoader.exists("res://assets/voxel/%s.png" % bh.model("museum")), "it has a roof")
	ok(pl.plots.all(func(p): return not roof.grow(20.0).has_point(p)), "the yard's buildings stand clear of it")
	ok(not roof.has_point(g.industry.crusher_pos(Vector2.ZERO)), "so does the crusher")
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
