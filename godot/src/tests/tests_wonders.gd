extends RefCounted
## Wonders (art/wonders.gd): the great pieces and small finds of each place.
## That they are drawn from models that exist, stand clear of everything in a
## city, and keep nobody from getting about.

const Wonders := preload("res://src/art/wonders.gd")
const CityWonders := preload("res://src/planets/city_wonders.gd")
const SmallFinds := preload("res://src/art/small_finds.gd")
const DeckWonders := preload("res://src/stations/deck_wonders.gd")
const Courts := preload("res://src/stations/deck_courts.gd")
const Items := preload("res://src/stations/shop_items.gd")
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
	var plans := {}
	var bad: Array = []
	for key in Courts.COURTS:
		var row: Array = Courts.COURTS[key]
		var pl: Dictionary = Courts.apply(row[0], key)
		var lost := _cut_off(pl)
		var by_street := range(48).any(func(k): return _at(Courts.Layouts.plan(row[0], key), row[1] + Vector2.from_angle(k * TAU / 48.0) * (Courts.R - 0.6)) in ["=", "-", "O"])
		if not lost.is_empty() or pl.paths.is_empty() and not by_street:
			bad.append([key, lost])
		if plans.values().any(func(q): return q[0] == row[0] and q[1].distance_to(row[1]) < 6.0):
			bad.append([key, "same spot"])
		plans[key] = row
		var si: int = g.db.system_by_key(key)
		if plans.values().filter(func(q): return q[0] == row[0]).size() > 1 and OS.get_environment("ALL_COURTS") == "":
			continue        # one of each shape is walked for real (ALL_COURTS=1: every one)
		var room = walk._enter(key)
		ok(room.shape == row[0], "%s: its court was picked on the plan it has (%s)" % [key, room.shape])
		var seen: Dictionary = walk._walk(room, room.lift_front(room.hangar_lift()))
		var shut := range(room.plan.docks.size()).filter(func(i): return not room.bays.any(func(b): return b.dock == i and walk._near(seen, b.front(), 14.0)))
		shut.append_array(room.stops.filter(func(q): return not walk._near(seen, q.p, 46.0)))
		for z in range(Items.ZONES.size()):
			if room.zone_open(z) and not walk._near(seen, room.shop_entry(z), 16.0):
				shut.append(Items.ZONES[z].id)
		shut.append_array(range(3).filter(func(i): return room.lift_spots(i, room.FLOORS[0].grid).is_empty()).map(func(i): return "lifts at dock %d" % i))
		var kind: String = DeckWonders.OF_STATION[key][0][0]
		ok(room.wonders.list.size() == 1 and shut.is_empty(), "%s: its %s stands there and you still get everywhere %s" % [key, kind, str(shut)])
		var a: Dictionary = room.wonders.list[0]
		var hit: Array = room.props[0].filter(func(q): return Wonders.solids(a).any(func(r): return r.has_point(q[1])))
		ok(hit.is_empty(), "%s: nothing stands in it %s" % [key, str(hit)])
		var round_ := range(24).filter(func(k): return not walk._near(seen, _middle(room, a) + Vector2.from_angle(k * TAU / 24.0) * Vector2(5.6, 4.9) * T, 30.0))
		ok(round_.is_empty(), "%s: and you can walk right round it %s" % [key, str(round_)])
		_small_seen(room, key)
		walk._off()
	ok(plans.size() == 23 and bad.is_empty(), "every station's landmark has a court of its own with paths to it, and no shop or dock is cut off %s" % str(bad))

func _middle(room, a: Dictionary) -> Vector2:
	return a.p + DeckWonders.foot(room).get_center()

func _at(pl: Dictionary, q: Vector2) -> String:
	return pl.rows[int(q.y)][int(q.x)]

## Shops and docks of a plan you can't walk to from its tower hall.
func _cut_off(pl: Dictionary) -> Array:
	var shut := {}
	for s in pl.shops.values():
		for y in range(s[4] if s.size() > 4 else 5):
			for x in range(s[3] if s.size() > 4 else 8):
				shut[Vector2i(s[0] + x, s[1] + y)] = true
	var at := Vector2i(int(pl.tower[0]), int(pl.tower[1]) + 12)
	var seen := {at: true}
	var next: Array = [at]
	while not next.is_empty():
		var t: Vector2i = next.pop_back()
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var q: Vector2i = t + d
			if not seen.has(q) and not shut.has(q) and not (pl.rows[q.y][q.x] in [" ", "#", "B", "x", "M"]):
				seen[q] = true
				next.append(q)
	var out: Array = pl.shops.keys().filter(func(k): return not seen.has(Vector2i(pl.shops[k][0] + 4, pl.shops[k][1] + ((pl.shops[k][4] if pl.shops[k].size() > 4 else 5) if pl.shops[k][2] == "n" else -1))))
	return out + range(pl.docks.size()).filter(func(i):
		var q := Vector2(pl.docks[i][0], pl.docks[i][1]) - Vector2.from_angle(deg_to_rad(float(pl.docks[i][2]))) * 4.0
		return not seen.has(Vector2i(q)))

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
