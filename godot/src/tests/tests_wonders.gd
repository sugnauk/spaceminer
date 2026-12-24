extends RefCounted
## Wonders (art/wonders.gd): the great pieces and small finds of each place.
## That they are drawn from models that exist, stand clear of everything in a
## city, and keep nobody from getting about.

const Wonders := preload("res://src/art/wonders.gd")
const CityWonders := preload("res://src/planets/city_wonders.gd")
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
	return [test_wonder_models, test_wonder_stations, test_wonder_cities]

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
		if not k in keys or DeckWonders.OF_STATION[k].any(func(r): return not Wonders.KINDS.has(r[0])):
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
		if key == "concord_prime":
			continue        # its five areas are walked in the station group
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
		walk._off()
	ok(twice.is_empty(), "stations of one shape keep theirs in different squares %s" % str(twice))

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
