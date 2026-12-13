extends RefCounted
## v0.48 capital planets and capital cities, run as part of the headless
## suite in tests.gd (dev: -- --smoke --planets-only).

const Gen := preload("res://src/planets/surface_gen.gd")
const CityShop := preload("res://src/planets/city_shop.gd")

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_capitals, test_city_sites, test_city_map, test_city_landing, test_city_shops, test_base_at_capital]

func ok(c: bool, what: String):
	t.ok(c, what)

func pname(wi: int) -> String:
	return str(g.db.planets[wi].name)

func test_capitals():
	var want := ["Terra", "Forgeheart", "Boreal", "Lumen", "Terminus"]
	for si in range(5):
		ok(pname(g.db.capital_planet(si)) == want[si], "%s's capital is %s" % [str(g.db.systems[si].name), want[si]])
		ok(g.universe.station_planet(si) == g.db.capital_planet(si), "%s's main station orbits its capital" % str(g.db.systems[si].name))
		ok(not g.galaxy.exchange_spots(g.db.capital_planet(si)).is_empty(), "%s's capital has a station to dock at" % str(g.db.systems[si].name))
	ok(g.universe.has_station(0), "Terra keeps its station")
	var bad: Array = []
	for si in range(g.db.systems.size()):
		var wi: int = g.db.capital_planet(si)
		var s: Dictionary = g.db.systems[si]
		if wi < int(s.first) or wi >= int(s.first) + int(s.count) or str(g.db.planets[wi].type) == "gas":
			bad.append(str(s.name))
	ok(bad.is_empty() and g.db.systems.size() > 5, "every generated system has a capital planet of its own that isn't a gas giant %s" % str(bad))

func test_city_sites():
	var cities: Array = g.sites.all().filter(func(s): return str(s.kind) == "city")
	ok(cities.size() == g.db.systems.size(), "one capital city per system (%d)" % cities.size())
	var keys := {}
	for c in cities:
		keys[str(c.key)] = true
	ok(keys.size() == cities.size(), "capital city keys are unique")
	ok(g.sites.site("city_terra").get("name", "") == "Meridian", "Terra's capital city is Meridian")
	for si in range(g.db.systems.size()):
		var c: Dictionary = g.sites.capitals.city_site(si)
		if g.sites.planet_of(c) != g.db.capital_planet(si) or g.sites.sites_in_system(si).filter(func(s): return str(s.kind) == "city").size() != 1:
			ok(false, "system %d's city stands on its capital and is reachable from it" % si)
			return
	ok(true, "every city stands on its system's capital planet")
	var fh: int = g.db.capital_planet(1)
	var bodies: Array = g.landing.bodies(fh)
	ok(bodies.size() == 1 and str(bodies[0].key) == "forgeheart", "Forgeheart is landable now it has a city")
	ok(g.landing.sites_on("terra").size() >= 4, "Terra keeps Greenfall and its sites next to Meridian")
	var c0: Dictionary = g.sites.site("city_forgeheart")
	ok(g.landing.fee(c0) > 0.0 and g.landing.is_port(c0), "capital cities charge a landing fee like a landing zone")
	ok(g.sites.capitals.maker(1) == "WarTech" and g.sites.capitals.maker(0) == "Optimus", "each capital is a ship maker's home")
	ok(str(c0.ground) == "sand" and str(g.sites.site("city_boreal").ground) == "meadow" and int(Gen.biome_of(g.sites.site("city_lumen"))) == 1, "cities get their planet's ground")

func test_city_map():
	for key in ["city_terra", "city_forgeheart", "city_lumen"]:
		var s: Dictionary = g.sites.site(key)
		var m: Dictionary = Gen.generate(s)
		var pads: Array = m.pads
		ok(pads.size() == 5 and pads.filter(func(p): return p.big).size() == 1 and bool(pads[4].big), "%s: five pads, the last one large" % key)
		var shops: Array = (m.kiosks as Array).filter(func(k): return str(k.kind) == "sf_shop")
		var zones := {}
		for k in shops:
			zones[str(k.zone)] = true
		ok(shops.size() >= 20 and zones.has("guns") and zones.has("outfit") and zones.has("cafe"), "%s: a market quarter and upgrade yard of %d shops" % [key, shops.size()])
		ok((m.kiosks as Array).any(func(k): return str(k.kind) == "sf_showroom") and (m.displays as Array).size() == 3, "%s: a ship showroom with hulls on display" % key)
		ok((m.kiosks as Array).any(func(k): return str(k.kind) == "sf_tower") and (m.kiosks as Array).any(func(k): return str(k.kind) == "sf_fuel"), "%s: a spaceport with the tower and fuel" % key)
		var seen: PackedByteArray = Gen.reach(m, Gen.tile_of(m.spawn))
		var lost: Array = []
		for k in m.kiosks:
			var tt: Vector2i = Gen.tile_of(k.p + Vector2(0, 16))
			if seen[tt.y * Gen.W + tt.x] == 0:
				lost.append(str(k.label))
		for p in pads:
			var tp: Vector2i = Gen.tile_of(p.c)
			if seen[tp.y * Gen.W + tp.x] == 0:
				lost.append("pad %d" % int(p.n))
		ok(lost.is_empty(), "%s: every counter and pad can be walked to %s" % [key, str(lost)])
		var hit: Array = []
		for k in m.kiosks:
			for r in m.solids:
				if (r as Rect2).has_point(k.p + Vector2(0, 18)):
					hit.append(str(k.label))
					break
		ok(hit.is_empty(), "%s: nothing stands where you stand to use a counter %s" % [key, str(hit)])

func test_city_landing():
	var fh: int = g.db.capital_planet(1)
	for si in range(3):
		g.S.permits[str(si)] = true
	g.S.unlocked = maxi(int(g.S.unlocked), fh + 1)
	g.S.credits = 100000.0
	var moved: bool = g.travel(fh)
	ok(moved and int(g.S.current) == fh, "fly to Forgeheart")
	ok(g.landing.lock("city_forgeheart") == "", "a capital city accepts your ship (%s)" % g.landing.lock("city_forgeheart"))
	g.landing.choose("city_forgeheart")
	ok(g.landing.landed_site() == "city_forgeheart", "land at Anvilgate")
	var sc = g.sites.scene()
	ok(sc != null and str(sc.map.kind) == "city", "Anvilgate opens on foot")
	if sc != null:
		ok(sc.showcase.size() == 3, "the WarTech showroom has three hulls on display")
		ok(sc.ship_pad.n >= 1 and sc.ship_pad.n <= 5, "your ship stands on a numbered pad")
		sc.open_shop("guns")
		ok(sc.modal != null and sc.modal.list().size() > 0, "the gun shop's counter lists its stock")
		sc.modal.close()
		sc.leave()
	if g.get("scenes") != null and g.scenes.in_mode():
		g.scenes.exit()
	g.landing.st().site = ""

func test_city_shops():
	g.S.current = 0
	var sh = CityShop.new(g, null, "yard")
	sh.tab = "maker"
	var lst: Array = sh.list()
	ok(lst.size() >= 5 and lst.all(func(it): return g.sites.capitals.maker_builds("Optimus", int(it.key))), "Meridian's showroom leads with Optimus hulls")
	sh.tab = "M"
	ok(sh.list().size() >= 5, "the showroom sells every class (M: %d)" % sh.list().size())
	# the maker's discount: buy the cutter at Meridian
	var cutter := -1
	for i in range(g.db.data.HULLS.size()):
		if str(g.db.hull(i).key) == "cutter":
			cutter = i
	var cost: float = g.hull_cost(cutter)
	g.S.credits = cost * 2.0
	var before := float(g.S.credits)
	var got: bool = sh.buy({"kind": "hull", "key": cutter})
	ok(got and g.S.hull_owned.has(cutter), "buy a hull in a capital showroom")
	ok(absf((before - float(g.S.credits)) - cost * 0.85) < 2.0, "the maker's home showroom takes 15%% off (paid %s of %s)" % [g.fmt(before - float(g.S.credits)), g.fmt(cost)])
	var sh2 = CityShop.new(g, null, "pharmacy")
	ok(sh2.list().size() > 0, "specialist shops sell the station's stock")
	sh.free()
	sh2.free()

func test_base_at_capital():
	var ember := -1
	for i in range(g.base.OPTIONS.size()):
		if int(g.base.OPTIONS[i].si) == 1:
			ember = i
	g.base.choose(ember)
	ok(g.base.base_wi() == g.db.capital_planet(1), "an Ember Freeport start puts your base at Forgeheart, beside the station")
