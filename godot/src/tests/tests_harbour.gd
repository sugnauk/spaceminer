extends RefCounted
## The ring of moored ships round your home base (careers/harbour.gd, stations/harbour_view.gd) and the collection page (ui/fleet_book.gd).

const Harbour := preload("res://src/careers/harbour.gd")
const Refit := preload("res://src/core/refit.gd")
const Hull := preload("res://src/stations/base_hull.gd")

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func ok(c: bool, m: String):
	t.ok(c, m)

func suites() -> Array:
	return [test_harbour_places, test_harbour_ring, test_harbour_fly, test_harbour_save, test_collection_rows, test_collection_rewards, test_collection_page]

func _setup(n: int):
	g.S = g.new_state(true)
	g.S.credits = 1.0e9
	g.rebuild_all()
	for i in range(g.db.data.HULLS.size()):
		if g.S.hull_owned.size() < n and not g.S.hull_owned.has(i):
			g.S.hull_owned.append(i)
	g.travel(g.base.base_wi())

func test_harbour_places():
	_setup(4)
	var hb = g.harbour
	ok(hb.sections() == 0 and g.home.gallery().size() == 4, "the first four ships have a bay, and there is no ring yet")
	ok(g.home.bay_fee(20) == 0.0 and hb.would_moor(20), "the fifth moors outside, so no bay to pay for")
	g.S.hull_owned.append(20)
	ok(g.home.gallery().size() == 4 and hb.moored(20) and hb.sections() == 1, "it does, and the first section stands")
	ok(g.home.unberthed().is_empty(), "nobody asks for a bay for it")
	var in_: int = g.home.gallery()[2]
	ok(hb.moor(in_) and not g.home.gallery().has(in_), "a ship in a bay can go out")
	ok(hb.bring_in(20) and g.home.gallery().has(20) and not hb.moored(20), "and one outside come in")
	hb.sync()
	ok(g.home.gallery().has(20), "where it stays")
	ok(g.home.hide_ship(20) and not hb.moored(20) and not g.home.gallery().has(20), "a ship in the vault is in neither")
	_setup(60)
	hb.sync()
	ok(hb.count() == hb.ROOM and hb.sections() == hb.SECTIONS, "a closed ring holds %d" % hb.ROOM)
	ok(g.home.gallery().size() == 60 - hb.ROOM, "and the rest get bays again")
	ok(hb.moor_lock(int(g.home.gallery()[-1])) != "", "with no berth to be had")
	var gone: int = hb.st().berths[5]
	g.S.hull_owned.erase(gone)
	hb.sync()
	ok(not hb.moored(gone) and hb.count() == hb.ROOM, "a berth left free goes to the next ship in a bay")

func test_harbour_ring():
	for n in [5, 9, 17, 40]:
		_setup(n)
		var v = g.harbour.view
		var l: Dictionary = v.layout()
		var box: Rect2 = g.base_hull.plan().box
		ok(l.berths.size() == g.harbour.sections() * 3 and l.quays.size() == g.harbour.sections() * l.n / 8, "%d ships: %d sections" % [n, g.harbour.sections()])
		ok(l.quays.all(func(q): return not box.grow(40.0).has_point(q.p)), "the ring clears the base")
		ok(not l.spokes.is_empty() and l.spokes.any(func(q): return box.grow(120.0).has_point(q.p)), "and a spoke reaches it")
		var near := INF
		for a in range(l.berths.size()):
			for b in range(a):
				near = minf(near, l.berths[a].ship.distance_to(l.berths[b].ship) - (l.berths[a].size.y + l.berths[b].size.y) * 0.5)
		ok(near > -30.0, "no ship lies on another (%.0f apart)" % near)
		var hub: Vector2 = g.drawer.dev_hub(int(g.S.current))
		ok(not box.grow(40.0).has_point(hub) and l.c.distance_to(hub) < l.r - 100.0, "the commercial hub floats between base and ring")
		for i in range(20):
			g.time += 7.0
			var at: Vector2 = v._tram(l.track, i % 2)[0]
			ok(absf(l.c.distance_to(at) - l.r) < 40.0, "the tram keeps to the ring")
	for kit in ["yard", "frost", "forge", "rock"]:
		for p in ["quay", "knee", "tower", "tram", "arm_sl", "arm_sr", "arm_ml", "arm_mr", "arm_ll", "arm_lr", "arm_xll", "arm_xlr"]:
			ok(ResourceLoader.exists("res://assets/voxel/vx_hb_%s_%s.png" % [kit, p]), "a %s harbour has its %s" % [kit, p])

func test_harbour_fly():
	_setup(8)
	var hb = g.harbour
	hb.sync()
	var was: int = g.S.hull_id
	var h: int = hb.st().berths[1]
	var b: Dictionary = hb.view.berth(1)
	g.S.player = b.ship
	g.S.velocity = Vector2.ZERO
	var o: Dictionary = hb.prompt()
	ok(str(o.get("kind", "")) == "swap" and str(o.text).contains(str(g.db.hull(h).name)), "beside a moored ship you can take it out")
	ok(o.run.call() and int(g.S.hull_id) == h and hb.berth_of(h) == 1 and not hb.lies(h), "you fly it, and its berth waits empty")
	ok(g.home.gallery().has(h) and g.home.bay_of(h) >= 0, "it has a bay to land in meanwhile")
	ok(hb.view.beside(b.ship).is_empty() or hb.view.beside(b.ship).hull != h, "nothing to take there now")
	ok(g.select_hull(was) and hb.lies(h) and not g.home.gallery().has(h), "back in the old ship, it lies outside again")
	g.S.player = Vector2(0, -90)
	ok(hb.prompt().is_empty(), "no such offer over the base itself")
	g.flagship.st().parked = {"hull": h, "wi": 3, "p": Vector2.ZERO}
	ok(not hb.lies(h), "a capital ship parked elsewhere is not at its berth")
	g.flagship.st().parked = {}

func test_harbour_save():
	_setup(9)
	g.harbour.sync()
	var before: Array = g.harbour.st().berths.duplicate()
	var s: Dictionary = JSON.parse_string(JSON.stringify(g.S.harbour))
	g.S.harbour = s
	g.harbour.store_migrate(g.S, 0)
	g.harbour.sync()
	ok(g.harbour.st().berths == before and g.harbour.moored(before[0]), "every ship is at its berth after loading")

func test_collection_rows():
	_setup(3)
	var hb = g.harbour
	var all: Array = []
	for m in hb.rows():
		all.append_array(hb.ships(m))
		ok(Harbour.COLS.has(m) and hb.ships(m).size() > 0, "%s has a row of %d" % [m, hb.ships(m).size()])
		ok(Refit.PAINTS.any(func(p): return str(p.get("maker", "")) == m), "and colours of its own")
	all.sort()
	ok(all == range(g.db.data.HULLS.size()), "every ship is in one row")
	ok(range(g.db.data.HULLS.size()).all(func(i): return hb.how(i) != ""), "and says how to get it")
	ok(Refit.PAINTS.all(func(p): return str(p.get("kind", "")) != "set" or Refit.PATTERNS.has(p.pattern)), "the colours use patterns there are")

func test_collection_rewards():
	_setup(1)
	var hb = g.harbour
	var m := "Halcyon Coachworks"
	var ids: Array = hb.ships(m)
	var last: int = ids[-1]
	var full: float = g.hull_cost(last)
	g.S.hull_owned.append(ids[0])
	ok(g.hull_cost(last) == full and not hb.reached(m, "price"), "one of four is not enough")
	g.S.hull_owned.append(ids[1])
	ok(hb.reached(m, "price") and absf(g.hull_cost(last) - full * 0.9) < 2.0, "half a maker's ships: the rest a tenth cheaper")
	ok(g.purchases.refit.paint_lock(int(g.S.hull_id), "set_halcyon") != "", "their colours still locked")
	g.S.hull_owned.append(ids[2])
	hb.moor(ids[2])
	g.damage.st().others[str(ids[2])] = {"scar": 0.4, "wounds": [], "shut": [], "sub": {}, "hp": 0.3}
	for i in range(int(hb.MEND / 2.0) + 4):
		hb.step(2.0)
	ok(not g.damage.st().others.has(str(ids[2])), "three quarters: their robots mend a moored ship")
	g.damage.st().others[str(ids[0])] = {"scar": 0.4, "wounds": [], "shut": [], "sub": {}, "hp": 0.3}
	hb.bring_in(ids[0])
	for i in range(int(hb.MEND / 2.0) + 4):
		hb.step(2.0)
	ok(g.damage.st().others.has(str(ids[0])), "but not one in a bay")
	g.S.hull_owned.append(last)
	ok(g.purchases.refit.paint_lock(int(g.S.hull_id), "set_halcyon") == "" and g.purchases.refit.paints_for(int(g.S.hull_id)).any(func(p): return p.key == "set_halcyon"), "all of them: their colours, on any ship")
	var cr: float = g.S.credits
	ok(g.purchases.refit.apply_paint(int(g.S.hull_id), "set_halcyon") and float(g.S.credits) == cr, "for nothing")
	hb.step(3.0)
	ok(hb.st().told.size() == 3, "each is announced once")
	ok(not hb.steps(Harbour.EARNED).any(func(s): return s.key == "price"), "no price on ships nobody sells")

func test_collection_page():
	_setup(12)
	g.ui.open("collection")
	var words: Array = g.ui.body.find_children("*", "Label", true, false).map(func(l): return str(l.text))
	ok(words.has("12 of %d" % g.db.data.HULLS.size()), "the page counts your ships")
	ok(words.any(func(w): return w.begins_with("Moored, berth")) and words.has("You fly it"), "and says where they are")
	ok(range(g.db.data.HULLS.size()).all(func(i): return words.has(str(g.db.hull(i).name))), "every ship is on it")
	ok(range(g.db.data.HULLS.size()).all(func(i): return g.ui.apps.book.picture(str(g.db.hull(i).key)) != null), "with its picture")
	g.ui.close()
	g.ui.apps.book.pics.clear()
