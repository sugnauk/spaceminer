extends RefCounted
## Wonders (art/wonders.gd): the great pieces and small finds of each place.
## That they are drawn from models that exist, stand clear of everything in a
## city, and keep nobody from getting about.

const Wonders := preload("res://src/art/wonders.gd")
const CityWonders := preload("res://src/planets/city_wonders.gd")
const SmallFinds := preload("res://src/art/small_finds.gd")
const DeckWonders := preload("res://src/stations/deck_wonders.gd")
const StationDeck := preload("res://src/stations/station_deck.gd")
const FS := preload("res://src/factions/faction_style.gd")
const CityForm := preload("res://src/planets/city_form.gd")
const Gen := preload("res://src/planets/surface_gen.gd")
const T := 24.0

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func ok(c: bool, m: String):
	t.ok(c, m)

func suites() -> Array:
	return [test_wonder_models, test_wonder_stations, test_wonder_decks, test_small_finds, test_finds_outside, test_wonder_cities, test_paving]

## Stands in for the voxel layer and writes down what it is asked to draw.
class Pad:
	var names := {}
	func put(nm: String, _p = null, _a = 0, _k = 0, _c = null, _z = 0, _o = 0):
		names[nm] = true
	func add_light(_p, _z, _r, _c, _e):
		pass

func test_wonder_models():
	var pad := Pad.new()
	for k in Wonders.KINDS:
		for turn in range(3):
			for i in range(24):
				Wonders.draw(pad, {"kind": k, "p": Vector2.ZERO, "to": Vector2(1200, 0), "turn": turn}, 0.0, i * 0.63)
	var lost := pad.names.keys().filter(func(n): return not FileAccess.file_exists("res://assets/voxel/%s.json" % n))
	ok(pad.names.size() > 20 and lost.is_empty(), "every part of a wonder has its model %s" % str(lost))
	var keys: Array = g.db.systems.map(func(s): return str(s.key))
	var bad: Array = []
	for k in DeckWonders.OF_STATION:
		if not (k in keys or k == "den" or ":" in k) or DeckWonders.OF_STATION[k].any(func(r): return not Wonders.KINDS.has(r[0])):
			bad.append(k)
	var cities: Array = g.sites.capitals.sites().map(func(s): return str(s.key))
	for k in CityWonders.OF_CITY:
		if not k in cities or CityWonders.OF_CITY[k].any(func(r): return not Wonders.KINDS.has(r[0])):
			bad.append(k)
	ok(bad.is_empty(), "and each belongs to a real place %s" % str(bad))

## One station of every plan that has a square for them, and that no two
## stations of one plan use the same one.
func test_wonder_stations():
	var walk = load("res://src/tests/tests_station.gd").new(t)
	var used := {}
	var twice: Array = []
	for key in DeckWonders.OF_STATION:
		if key == "concord_prime" or key == "den" or ":" in key:
			continue        # its five areas are walked in the station group; the others below
		var si: int = g.db.system_by_key(key)
		var row: Array = DeckWonders.OF_STATION[key][0]
		var plan: String = StationDeck.shape_of(g, FS.station_key(g, si), g.db.capital_planet(si))
		var id := "%s %s" % [plan, row[1]]
		if used.has(id):
			twice.append(key)
		used[id] = true
		if used.keys().any(func(u): return u != id and u.begins_with(plan + " ")):
			continue
		var room = walk._enter(key)
		var seen: Dictionary = walk._walk(room, room.lift_front(room.hangar_lift()))
		var shut := range(room.plan.docks.size()).filter(func(i): return not walk._near(seen, room.dock_point(i, 2.6) * T, 40.0))
		shut.append_array(room.stops.filter(func(q): return not walk._near(seen, q.p, 46.0)))
		ok(room.wonders.list.size() == 1 and shut.is_empty(), "%s: its %s stands there and you still get everywhere %s" % [key, row[0], str(shut)])
		var a: Dictionary = room.wonders.list[0]
		var hit: Array = room.props[0].filter(func(q): return Wonders.solids(a).any(func(r): return r.has_point(q[1])))
		ok(hit.is_empty(), "%s: nothing stands in it %s" % [key, str(hit)])
		_small_seen(room, key)
		_ground_fits(room, key)
		walk._off()
	ok(twice.is_empty(), "stations of one shape keep theirs in different squares %s" % str(twice))

## A small find for each, on floor you can walk to and not out past the windows.
func _small_seen(room, key: String):
	var at: Array = room.wonders.small.map(func(a): return a.p)
	var ground = null
	if "grid" in room.FLOORS[0]:
		var from: Vector2 = room.lift_front(room.hangar_lift())
		ground = room.FLOORS[0].grid.reach(floori(from.x / T), floori((from.y - room.oy(0)) / T))
	var out: Array = at.filter(func(p):
		return ground != null and not ground.has(Vector2i(floori(p.x / T), floori((p.y + 34.0 - room.oy(0)) / T))))
	ok(at.size() == SmallFinds.of(key).size() and out.is_empty(), "%s: and there is a corner for its small find %s" % [key, str(at.map(func(p): return (p / T).round()))])

## The paving round a piece was cut to this place's level floor (tools/wonder_ground.gd).
func _ground_fits(room, key: String):
	var a: Dictionary = room.wonders.list[0]
	var cut: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://../art/voxel/pipeline/wonder_ground.json")).get(a.kind, {})
	ok(FileAccess.file_exists("res://assets/voxel/vx_wo_ground_%s.json" % a.kind) and cut == load("res://tools/wonder_ground.gd").look(room, a),
		"%s: the paving round its %s ends where the floor does (if not: tools/wonder_ground.gd, then wonders.py ground_)" % [key, a.kind])

## The criminal bases, motherships and war bases.
func test_wonder_decks():
	var walk = load("res://src/tests/tests_station.gd").new(t)
	var ex = g.exchange
	for key: String in DeckWonders.OF_STATION:
		if not ":" in key:
			continue
		if ex.node != null:
			ex._unmount()
		if key.begins_with("lair:"):
			var o: Dictionary = g.dens.dock_opts(key.trim_prefix("lair:"))
			g.S.current = int(o.get("wi", 0))
			ex._swap(ex.LAIR, o)
		else:
			ex._swap(ex.MOTHER, g.mothers.dock_opts(key).merged({"wi": int(g.mothers.by_id(key).wi)}, true))
		var room = ex.node
		var seen: Dictionary = walk._walk(room, room.lift_front(room.hangar_lift()))
		var shut: Array = room.displays.filter(func(d): return int(d.get("fl", 0)) == 0 and str(d.base) != "none" and room.floor_of(d.p) == 0 and not walk._near(seen, d.get("ap", d.p), 44.0))
		ok(room.wonders.list.size() == 1 and shut.is_empty(), "%s: its %s stands there and every counter can be walked to (%d not)" % [key, DeckWonders.OF_STATION[key][0][0], shut.size()])
		var hit: Array = room.props[0].filter(func(q): return Wonders.solids(room.wonders.list[0]).any(func(r): return r.has_point(q[1])))
		ok(hit.is_empty(), "%s: nothing stands in it %s" % [key, str(hit)])
		_small_seen(room, key)
		_ground_fits(room, key)
	walk._off()

## They move on when you have been away, keep their corner, and stay put
## when you only step out for a minute.
func test_small_finds():
	var lost: Array = []
	for k in SmallFinds.KINDS:
		for s in range(4):
			if not FileAccess.file_exists("res://assets/voxel/vx_sf_%s_%d.json" % [k, s]):
				lost.append("%s %d" % [k, s])
	for p in SmallFinds.OF:
		for k in SmallFinds.OF[p]:
			if not k in SmallFinds.KINDS:
				lost.append(k)
	ok(lost.is_empty(), "every small find has its four models %s" % str(lost))
	g.sites.st().back = {}
	var was: float = float(g.S.get("play_time", 0.0))
	var steps: Array = []
	for i in range(6):
		g.S.play_time = was + i * 700.0
		steps.append(SmallFinds.stage(g, "kepler"))
		g.S.play_time += 60.0
		steps.append(SmallFinds.stage(g, "kepler"))
	ok(steps == [0, 0, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3], "they move on a step a visit, not when you pop out %s" % str(steps))
	g.S.play_time = was
	var walk = load("res://src/tests/tests_station.gd").new(t)
	var at: Array = []
	for i in range(2):
		at.append(walk._enter("kepler").wonders.small.map(func(a): return a.p))
	ok(at[0].size() == 1 and at[0] == at[1], "and stand in the same corner every time")
	walk._off()

## In a city and at an outpost: a corner for each, one you can walk to.
func test_finds_outside(keys := ["city_terra", "outpost_vulcan"]):
	for key in keys:
		g.sites.enter(key)
		var sc = g.sites.scene()
		if sc == null:
			ok(false, "%s: is open" % key)
			continue
		var want := SmallFinds.of(key, str(sc.site.get("faction", "")) == "vharr").size()
		var seen := Gen.reach(sc.map, Gen.tile_of(sc.map.spawn))
		var far: Array = sc.small.filter(func(a):
			var q := Gen.tile_of(a.p + Vector2(0, 30))
			return seen[Gen.idx(q.x, q.y)] == 0)
		ok(sc.small.size() == want and far.is_empty(), "%s: %d of %d small finds, all to be walked to %s" % [key, sc.small.size(), want, str(far)])
		g.scenes.exit()

func test_wonder_cities():
	for site in g.sites.capitals.sites():
		if not CityWonders.OF_CITY.has(str(site.key)):
			continue
		var m: Dictionary = CityForm.generate(site)
		var want: Array = CityWonders.OF_CITY[str(site.key)]
		ok(m.wonders.size() == want.size(), "%s has room for all its wonders (%d of %d)" % [site.name, m.wonders.size(), want.size()])
		var inside := 0
		var hit := 0
		for a in m.wonders:
			for r: Rect2 in Wonders.solids(a):
				if CityWonders.WET.has(a.kind):
					continue
				inside += m.npcs.filter(func(p): return r.has_point(p)).size()
				hit += m.kiosks.filter(func(k): return r.has_point(k.p)).size()
				hit += m.get("displays", []).filter(func(d): return r.grow(60.0).has_point(d.p)).size()
			ok(m.get("giants", []).all(func(q): return (q.p as Vector2).distance_to(a.p) > 300.0), "%s: no giant advert beside the %s" % [site.name, a.kind])
		ok(inside == 0 and hit == 0, "nobody starts out inside one, and no counter or ship is under one")
		var seen := Gen.reach(m, Gen.tile_of(m.spawn))
		var shut: Array = m.stops.values().filter(func(p): return seen[Gen.idx(Gen.tile_of(p).x, Gen.tile_of(p).y)] == 0)
		ok(shut.is_empty(), "you still get everywhere")
		ok(str(CityForm.generate(site).wonders) == str(m.wonders), "and they stand in the same place each time")

## Every capital has a paving of its own, and the shader draws each of them.
func test_paving():
	var Paving := preload("res://src/planets/city_paving.gd")
	var seen := {}
	var bare: Array = []
	for site in g.sites.capitals.sites():
		if str(site.kind) != "city":
			continue
		var k: int = Paving.of(site)
		if k == Paving.DECK or seen.has(k):
			bare.append(site.name)
		seen[k] = true
	var own: Array = CityForm.OWN.keys().filter(func(k): return int(CityForm.generate(g.sites.capitals.sites().filter(func(x): return str(x.key) == k)[0]).get("paving", 0)) != int(Paving.OF_CITY[k]))
	ok(own.is_empty(), "a city with streets of its own is paved too %s" % str(own))
	ok(bare.is_empty() and seen.size() == Paving.OF_CITY.size(), "no two capitals share their ground %s" % str(bare))
	var code := FileAccess.get_file_as_string("res://shaders/paving.gdshaderinc")
	var lost: Array = seen.keys().filter(func(k): return not code.contains("PAVING == %d\n" % k))
	ok(lost.is_empty(), "each has its pattern in the shader %s" % str(lost))
