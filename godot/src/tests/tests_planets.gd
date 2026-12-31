extends RefCounted
## v0.48 capital planets and capital cities, run as part of the headless
## suite in tests.gd (dev: -- --smoke --planets-only).

const Liquid := preload("res://src/art/liquid.gd")
const Gen := preload("res://src/planets/surface_gen.gd")
const Towns := preload("res://src/planets/towns.gd")
const Kit := preload("res://src/planets/towns/kit.gd")
const CityForm := preload("res://src/planets/city_form.gd")
const CityAir := preload("res://src/planets/city_air.gd")
const TransitMap := preload("res://src/stations/transit_map.gd")
const CityShop := preload("res://src/planets/city_shop.gd")
const PadWalk := preload("res://src/planets/pad_walk.gd")

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_capitals, test_city_sites, test_city_map, test_city_form, test_lowtown, test_own_streets, test_wide_city, test_houses, test_city_depth, test_city_landing, test_walk_aboard, test_city_hall, test_station_hulls, test_city_shops, test_shops_sell_only, test_shop_stands, test_base_at_capital, test_lawless_base, test_outposts, test_outpost_map, test_outpost_shops, test_outpost_stores, test_outpost_town, test_wilds, test_wild_plans, test_wild_maps, test_wild_land, test_wild_jobs, test_lively, test_biomes, test_flora, test_wildlife, test_liquids, test_planet_flight]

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

func _district(key: String, d: String) -> Dictionary:
	var s: Dictionary = g.sites.site(key).duplicate()
	s.district = d
	return Gen.generate(s)

## v0.94 cyberpunk capitals: three maps (spaceport, market, showroom)
## joined by the mag-train, every counter and pad walkable on each.
func test_city_map():
	for key in ["city_terra", "city_forgeheart", "city_lumen"]:
		var port: Dictionary = _district(key, "port")
		var pads: Array = port.pads
		ok(pads.size() == 14 and pads.filter(func(p): return p.big).size() == 2 and bool(pads[13].big) and bool(pads[12].big), "%s: fourteen pads at the spaceport, the last two large" % key)
		ok((port.kiosks as Array).any(func(k): return str(k.kind) == "sf_tower") and (port.kiosks as Array).any(func(k): return str(k.kind) == "sf_fuel"), "%s: a spaceport with the tower and fuel" % key)
		var market: Dictionary = _district(key, "market")
		var shops: Array = (market.kiosks as Array).filter(func(k): return str(k.kind) == "sf_shop")
		var zones := {}
		for k in shops:
			zones[str(k.zone)] = true
		ok(shops.size() >= 17 and zones.has("guns") and zones.has("cafe") and zones.has("law"), "%s: a market plaza of %d shops" % [key, shops.size()])
		var show: Dictionary = _district(key, "show")
		ok((show.kiosks as Array).any(func(k): return str(k.kind) == "sf_showroom") and (show.displays as Array).size() >= 16, "%s: a ship showroom with hulls on display" % key)
		ok((show.kiosks as Array).any(func(k): return str(k.kind) == "sf_shop" and str(k.zone) == "outfit"), "%s: the upgrade shops are in the showroom" % key)
		for d in ["port", "market", "show"]:
			var m: Dictionary = {"port": port, "market": market, "show": show}[d]
			var trains: Array = (m.kiosks as Array).filter(func(k): return str(k.kind) == "sf_train")
			ok(trains.size() == 2 and not trains.any(func(k): return str(k.to) == d), "%s %s: the mag-train rides to the other two districts" % [key, d])
			m = Gen.generate(_site_of(key, d))     # W and H belong to the map just generated
			var seen: PackedByteArray = Gen.reach(m, Gen.tile_of(m.spawn))
			var lost: Array = []
			for k in m.kiosks:
				var tt: Vector2i = Gen.tile_of(k.p + Vector2(0, 16))
				if seen[tt.y * Gen.W + tt.x] == 0:
					lost.append(str(k.label))
			for p in m.pads:
				var tp: Vector2i = Gen.tile_of(p.c)
				if seen[tp.y * Gen.W + tp.x] == 0:
					lost.append("pad %d" % int(p.n))
			ok(lost.is_empty(), "%s %s: every counter and pad can be walked to %s" % [key, d, str(lost)])
			var hit: Array = []
			for k in m.kiosks:
				for r in m.solids:
					if (r as Rect2).has_point(k.p + Vector2(0, 18)):
						hit.append(str(k.label))
						break
			ok(hit.is_empty(), "%s %s: nothing stands where you stand to use a counter %s" % [key, d, str(hit)])

## One city, one shape (city_form.gd): every form holds the three districts,
## every counter and pad can be walked to from your pad, nothing you walk on
## lies outside the outline, and the picture from the air has the same shape.
func test_city_form():
	var base: Dictionary = g.sites.site("city_terra").duplicate()
	base.key = "city_test"
	var used := {}
	for pt in CityForm.BY_TYPE:
		used[CityForm.BY_TYPE[pt]] = pt
	ok(used.size() == CityForm.FORMS.size(), "every city shape stands on some kind of planet")
	for fk in used:
		var s: Dictionary = base.duplicate()
		s.ptype = used[fk]
		var form: Dictionary = CityForm.FORMS[fk]
		var m: Dictionary = Gen.generate(s)
		var W := int(m.w)
		ok(str(m.form) == fk and (m.areas as Array).size() == 3 and (m.pads as Array).size() == 14, "%s: three districts and fourteen pads in one city" % str(form.name))
		var seen: PackedByteArray = Gen.reach(m, Gen.tile_of(m.spawn))
		var lost: Array = []
		for k in m.kiosks:
			var tt: Vector2i = Gen.tile_of(k.p + Vector2(0, 16))
			if seen[tt.y * W + tt.x] == 0:
				lost.append(str(k.label))
		for p in m.pads:
			var tp: Vector2i = Gen.tile_of(p.c)
			if seen[tp.y * W + tp.x] == 0:
				lost.append("pad %d" % int(p.n))
		ok(lost.is_empty(), "%s: every counter and pad can be walked to %s" % [str(form.name), str(lost)])
		var ins := CityForm.mask(form, W)
		var street := CityForm._streets(form, m.areas, ins, W)
		var out := 0
		for i in range(seen.size()):
			if seen[i] == 1 and ins[i] == 0 and street[i] == 0 and not CityForm._in_area(m.areas, i % W, i / W):
				out += 1
		ok(out == 0, "%s: you never walk outside its outline (%d tiles)" % [str(form.name), out])
		var air: Image = CityAir.paint(s)
		var off := 0
		for y in range(0, CityForm.H, 5):
			for x in range(0, W, 5):
				if ins[y * W + x] == 1 and air.get_pixel(x * CityAir.PX, y * CityAir.PX).a < 0.9:
					off += 1
		ok(off == 0, "%s: from the air it has the same outline (%d off)" % [str(form.name), off])
		var tall: int = m.props.filter(func(pr): return str(pr[0]).begins_with("vx_cb_block_") or (str(pr[0]).begins_with("vx_ho_") and not "_low_" in str(pr[0]))).size()
		ok(tall > 100, "%s: housing fills it (%d blocks)" % [str(form.name), tall])

## A capital with streets of its own (city_lowtown.gd): the train stops in the
## heart of each district, all of it can be walked to, no house stands in the
## ship yard, and the picture from the air is the same city.
func test_lowtown():
	var s: Dictionary = g.sites.site("city_gibbet")
	var form: Dictionary = CityForm.of(s)
	ok(form.has("own"), "Lowtown has streets of its own")
	var Low = load(str(form.own))
	var m: Dictionary = Gen.generate(s)
	var W := int(m.w)
	var seen: PackedByteArray = Gen.reach(m, Gen.tile_of(m.spawn))
	var lost: Array = []
	for p in m.kiosks.map(func(k): return k.p + Vector2(0, 16)) + m.pads.map(func(k): return k.c) + m.displays.map(func(k): return k.p) + m.stops.values():
		var t := Gen.tile_of(p)
		if seen[t.y * W + t.x] == 0:
			lost.append(t)
	ok(lost.is_empty(), "every counter, pad, ship and stop can be walked to %s" % str(lost))
	var shops: Array = m.kiosks.filter(func(k): return str(k.kind) == "sf_shop").map(func(k): return str(k.zone))
	var want: Array = CityForm.city().SHOW_SHOPS.duplicate()
	for row in CityForm.city().CANYON_SHOPS:
		want += row.map(func(q): return q[0])
	shops.sort()
	want.sort()
	ok(shops == want, "it has the same shops as any capital (%d of %d)" % [shops.size(), want.size()])
	ok((m.pads as Array).size() == 14 and (m.displays as Array).size() == 17, "fourteen pads and seventeen ships")
	for i in range(14):
		for j in range(i):
			if (m.pads[i].r as Rect2i).grow(1).intersects(m.pads[j].r):
				ok(false, "pads %d and %d are apart" % [i + 1, j + 1])
	var yard := PackedVector2Array(Low.WALL)
	ok(not m.houses.any(func(h): return Geometry2D.is_point_in_polygon(Vector2(h.get_center()), yard)), "no house among the ships")
	var near: Array = m.areas.filter(func(a): return absf(m.stops[a.d].x / 24.0 - (a.r as Rect2i).get_center().x) < 6.0 and absf(m.stops[a.d].y / 24.0 - 88.0) < 16.0)
	ok(near.size() == 4, "the train stops in the middle of every district (%d)" % near.size())
	var air: Image = CityAir.paint(s)
	var dry: Array = []                  # the moon garden and its boats lie in the pool
	for a in m.wonders:
		for q in ([a.p + Vector2(-124, -64), a.p + Vector2(124, 64)] if a.kind == "moon" else [a.p, a.to]):
			if int(m.surf[int(q.y / 24.0) * W + int(q.x / 24.0)]) != 7:
				dry.append([a.kind, q])
	ok(m.wonders.size() == 2 and dry.is_empty(), "the moon garden and the paper boats are in the pool %s" % str(dry))
	ok(air.get_size() == Vector2i(W, CityForm.H) * CityAir.PX and air.get_pixelv(Vector2i(Low.SINK * CityAir.PX) + Vector2i(0, 24)).b > 0.3, "from the air you see the pool")

## The capitals laid out by a row of city_plans.gd: everything in the row fits,
## all of it can be walked to, no two share a plan, and what every capital has
## is there.
func test_own_streets():
	var Plans = load("res://src/planets/city_plans.gd")
	var want: Array = CityForm.city().SHOW_SHOPS.duplicate()
	for row in CityForm.city().CANYON_SHOPS:
		want += row.map(func(q): return q[0])
	want.sort()
	var grounds := {}
	for key in Plans.PLANS:
		var s: Dictionary = g.sites.site(key)
		var form: Dictionary = CityForm.of(s)
		var kit = CityForm.kit(str(form.own))
		var m: Dictionary = Gen.generate(s)
		var W := int(m.w)
		var nm := str(s.name)
		ok(kit.problems.is_empty(), "%s: everything in its plan has room %s" % [nm, str(kit.problems)])
		var seen: PackedByteArray = Gen.reach(m, Gen.tile_of(m.spawn))
		var lost: Array = []
		for p in m.kiosks.map(func(k): return k.p + Vector2(0, 16)) + m.pads.map(func(k): return k.c) + m.displays.map(func(k): return k.p) + m.stops.values():
			var t := Gen.tile_of(p)
			if seen[t.y * W + t.x] == 0:
				lost.append(t)
		ok(lost.is_empty(), "%s: every counter, pad, ship and stop can be walked to %s" % [nm, str(lost)])
		var hit: Array = []
		for k in m.kiosks:
			if m.solids.any(func(r): return (r as Rect2).has_point(k.p + Vector2(0, 18))):
				hit.append(str(k.label))
		ok(hit.is_empty(), "%s: nothing stands where you stand to use a counter %s" % [nm, str(hit)])
		var shut: Array = m.stairs.filter(func(sr):
			var way := Rect2(Vector2(sr.position) * 24.0, Vector2(sr.size) * 24.0).grow_individual(-8.0, 14.0, -8.0, 14.0)
			return m.solids.any(func(r): return (r as Rect2).intersection(way).size.x > way.size.x * 0.5))
		ok(shut.is_empty(), "%s: every flight of stairs is open %s" % [nm, str(shut)])
		var shops: Array = m.kiosks.filter(func(k): return str(k.kind) == "sf_shop").map(func(k): return str(k.zone))
		shops.sort()
		ok(shops == want, "%s: it has the same shops as any capital (%d of %d)" % [nm, shops.size(), want.size()])
		ok((m.pads as Array).size() == 14 and (m.displays as Array).size() == 17, "%s: fourteen pads and seventeen ships" % nm)
		var bare: Array = m.pads.filter(func(k): return m.surf[(k.r as Rect2i).get_center().y * W + (k.r as Rect2i).get_center().x] != Gen.SURF_PAD) + m.displays.filter(func(k): return m.surf[Gen.tile_of(k.p).y * W + Gen.tile_of(k.p).x] != Gen.SURF_DAIS)
		ok(bare.is_empty() and W == int(kit.row.get("w", 608)), "%s: its pads and plinths are paved where they stand (%d not), %d wide" % [nm, bare.size(), W])
		ok(not form.has("mark") or m.has("landmark"), "%s: its landmark stands" % nm)
		ok(m.houses.size() > 60, "%s: housing round it (%d)" % [nm, m.houses.size()])
		ok(m.wonders.size() == load("res://src/planets/city_wonders.gd").OF_CITY.get(key, []).size(), "%s: its wonders have room (%d)" % [nm, m.wonders.size()])
		var h := hash(kit.ground().open)
		ok(not grounds.has(h), "%s: no other capital has its streets" % nm)
		grounds[h] = true

## The wide cities: a fourth stop where you eat, rides you can look out on, and
## more building than floor. [stops west to east, the food stop's name, yards]
const WIDE := {"city_mercato": [["show", "market", "food", "port"], "Lantern Quay", 2],
	"city_resinhold": [["port", "show", "food", "market"], "Feeding Hall", 2],
	"city_boreal": [["port", "market", "food", "show"], "Soup Street", 2],
	"city_gibbet": [["market", "port", "food", "show"], "The Bends", 0]}

func test_wide_city():
	for key in WIDE:
		var nm := str(g.sites.site(key).name)
		var line: Array = WIDE[key][0]
		if g.scenes.in_mode():
			g.scenes.exit({})
		ok(g.sites.enter(key, 0, {"district": "port"}), "you land in %s" % nm)
		var sc = g.scenes.mode_node
		var m: Dictionary = sc.map
		ok(m.stops.keys() == line and int(m.w) > 900, "%s: four stops across %d tiles" % [nm, int(m.w)])
		for d in m.stops:
			var to: Array = m.kiosks.filter(func(k): return str(k.kind) == "sf_train" and (k.p as Vector2).distance_to(m.stops[d]) < 400.0).map(func(k): return str(k.to))
			ok(to.size() == 3 and not d in to, "%s, %s: the train goes to the other three" % [nm, d])
		for z in ["cafe", "noodles", "grill", "bar"]:
			ok(m.kiosks.any(func(k): return str(k.get("zone", "")) == z and str(CityForm.area_at(m, k.p).d) == "food"), "%s: %s is at %s" % [nm, z, WIDE[key][1]])
		for i in range(3):
			var t: float = sc.ride_time(m.stops[line[i]], m.stops[line[i + 1]])
			ok(t > 5.0 and t < 11.0, "%s: %s to %s takes %.1f s" % [nm, line[i], line[i + 1], t])
		var far: float = sc.ride_time(m.stops[line[3]], m.stops[line[0]])
		ok(far < 17.0, "%s: right across takes %.1f s" % [nm, far])
		_further_is_longer(nm, sc)
		ok(CityForm.city().name_of(m, "food") == WIDE[key][1], "%s: the food stop goes by its own name" % nm)
		var kit = CityForm.kit(str(CityForm.of(g.sites.site(key)).own))
		var G: Dictionary = kit.ground()
		var share := float(Array(G.open).count(1)) / Array(G.ins).count(1)
		ok(share < 0.56, "%s: about half of it is floor (%d%%)" % [nm, int(share * 100.0)])
		if str(sc.site.get("faction", "")) == "vharr":      # they keep no hours, but they work
			_brood_yard(nm, sc, WIDE[key][2])
		else:
			var at: int = sc.day.sites.size() if sc.day != null else 0
			ok(at == 2 + WIDE[key][2], "%s: crates are carried in the cargo yard and its own yards (%d)" % [nm, at])
		sc._ride("food")
		ok(sc.district_now() == "food", "%s: and you can ride there" % nm)

## A further stop always takes longer, by enough to notice.
func _further_is_longer(nm: String, sc):
	var rides: Array = []          # [how far, seconds]
	for a in sc.map.stops:
		for b in sc.map.stops:
			if a != b:
				rides.append([(sc.map.stops[a] as Vector2).distance_to(sc.map.stops[b]), sc.ride_time(sc.map.stops[a], sc.map.stops[b])])
	ok(rides.all(func(p): return rides.all(func(q): return p[0] < q[0] * 1.2 or p[1] > q[1] * 1.1)), "%s: a fifth further is a tenth longer at least" % nm)

## The Vharr at work in the yards of their capital (brood_yard.gd).
func _brood_yard(nm: String, sc, own: int):
	var b = sc.brood_yard
	var at := {}
	for y in (b.yards if b != null else []):
		at[y.r] = true
	ok(sc.day == null and at.size() == own, "%s: Vharr work in each of its yards (%d)" % [nm, at.size()])
	if b == null:
		return
	var was: Array = b.folk.map(func(n): return n.p)
	var carried := {}
	var set_down := {}
	var lost := 0
	for i in range(600):
		b.step(0.1)
		for n in b.folk:
			if n.load:
				carried[n.i] = true
			elif carried.has(n.i):
				set_down[n.i] = true
			if not Rect2(Vector2(n.yard.r.position) * 24.0, Vector2(n.yard.r.size) * 24.0).has_point(n.p) or sc.blocked(n.p, 2.0):
				lost += 1
	var workers: int = b.folk.filter(func(n): return n.k == "worker").size()
	ok(set_down.size() > workers * 0.8, "%s: the workers fetch and carry (%d of %d in a minute)" % [nm, set_down.size(), workers])
	ok(lost == 0 and b.folk.all(func(n): return n.k == "worker" or n.p != was[n.i]), "%s: nobody walks through a vat or out of the yard (%d)" % [nm, lost])

## The houses of a capital (houses.gd): every design is there, none stands
## beside its like, feature buildings are few and stand in quarters, and two cities don't build the same street.
func test_houses():
	var Houses = CityForm.Houses
	for look in Houses.DESIGNS:
		var gone: Array = (Houses.models(look) + Houses.models(look, true) + Houses.models(look, false, true) + Houses.models(look, true, true)).filter(func(n): return Houses.reach(n) <= 0.0)
		ok(gone.is_empty(), "%s: every house design has a model %s" % [look, str(gone)])
		ok(load("res://src/planets/terrain.gd").FRONTS.has(look), "%s: terrace walls have their own fronts" % look)
	var Gen_ = load("res://src/planets/city_gen.gd")
	ok(Gen_.TOWERS.all(func(n): return ResourceLoader.exists("res://assets/voxel/%s.png" % n)), "every tower has a model")
	for own in range(12):
		var few: Array = Gen_.towers({"own": own})
		ok(few.all(func(n): return few.count(n) == 1), "city %d has %d different towers" % [own, few.size()])
	var streets: Array = []
	for key in ["city_gibbet", "city_terra", "city_resinhold", "city_forgeheart", "city_boreal", "city_warhall", "city_lumen"]:
		var look_: String = {"city_resinhold": "hive", "city_forgeheart": "rust", "city_boreal": "ice", "city_warhall": "sand", "city_lumen": "glass"}.get(key, "neon")
		var set_: Dictionary = Houses.DESIGNS[look_]
		var m: Dictionary = Gen.generate(g.sites.site(key))
		var hs: Array = m.props.filter(func(pr): return str(pr[0]).begins_with("vx_ho_"))
		var twins := 0
		var kinds = {}
		for i in range(hs.size()):
			kinds[hs[i][0]] = true
			for j in range(i):
				if hs[i][0] == hs[j][0] and (hs[i][1] as Vector2).distance_to(hs[j][1]) < 10.0 * CityForm.T:
					twins += 1
		ok(twins == 0, "%s: no house stands beside its like (%d do)" % [key, twins])
		var plain: Array = Houses.models(look_) + Houses.models(look_, true)
		var shown: int = hs.filter(func(pr): return pr[0] not in plain).size()
		ok(shown > 0 and shown * 5 < hs.size(), "%s: mostly ordinary housing, %d feature buildings among %d" % [key, shown, hs.size()])
		var full: int = m.quarters.filter(func(q): return hs.filter(func(pr): return pr[0] not in plain and (((pr[1] as Vector2) / CityForm.T - q[0]) / Houses.WIDE).length() < 1.3).size() >= (2 if m.has("run_spots") else 3)).size()      # terraces cut on the slant have fewer plots to a street
		var areas: int = m.areas.size()
		ok(m.quarters.size() == areas and full >= (areas - 1 if m.has("run_spots") else areas), "%s: a high street for each of its areas, %d well filled %s" % [key, full, str(m.quarters.map(func(q): return [q, hs.filter(func(pr): return pr[0] not in plain and (((pr[1] as Vector2) / CityForm.T - q[0]) / Houses.WIDE).length() < 1.3).size()]))])
		kinds = kinds.keys().filter(func(n): return n in plain)
		ok(kinds.size() == set_.tall.size() + set_.low.size(), "%s: every kind of ordinary house is built somewhere (%d)" % [key, kinds.size()])
		streets.append(hs.slice(0, 40).map(func(pr): return pr[0]))
	ok(streets[0] != streets[1], "two cities don't build the same street")

## Street depth (city_depth.gd): raised terraces, channels, fronts on the
## walls and lines of lights, all built and none of it in the way.
func test_city_depth():
	var vx = preload("res://src/art/voxel.gd").new(null)
	for d in ["port", "market", "show"]:
		var m: Dictionary = Gen.generate(_site_of("city_terra", d))
		ok((m.daises as Array).size() > 0 and m.surf.has(Gen.SURF_CHANNEL), "%s: raised terraces and channels" % d)
		# walk-in shops: a raised stage behind the counter, their trade's floor
		var rooms_n: int = m.props.filter(func(pr): return str(pr[0]).begins_with("vx_sd_room_")).size()
		var shells: int = m.props.filter(func(pr): return str(pr[0]) == "vx_city_shop_shell").size()
		var low: Array = m.get("keepers", []).filter(func(k): return m.surf[Gen.idx(Gen.tile_of(k.p).x, Gen.tile_of(k.p).y)] != Gen.SURF_DAIS)
		ok(rooms_n == shells and low.is_empty(), "%s: %d shops laid out in depth, keepers on the stage" % [d, rooms_n])
		var r: Rect2i = m.daises[0]
		var mid := Vector2(r.get_center()) * Gen.T
		var out := Vector2(float(r.position.x) - 0.5, float(r.get_center().y)) * Gen.T
		ok(absf(Gen.lift_at(m, mid) - Gen.lift_at(m, out) - Gen.DAIS_H * Gen.VOX) < 0.01, "%s: a terrace stands %d voxels up" % [d, int(Gen.DAIS_H)])
		var missing := {}
		var hung := 0
		for pr in m.props:
			if not vx.has_sprite(str(pr[0])):
				missing[pr[0]] = true
			if pr.size() > 7:
				hung += 1
		ok(missing.is_empty() and hung > 20, "%s: every prop is built, %d of them up on the walls or overhead %s" % [d, hung, str(missing.keys())])
		var shut: Array = []
		for sr: Rect2i in m.stairs:
			var way := Rect2(Vector2(sr.position) * Gen.T, Vector2(sr.size) * Gen.T).grow_individual(-8.0, 14.0, -8.0, 14.0)
			for s in m.solids:
				if (s as Rect2).intersection(way).size.x > way.size.x * 0.5:
					shut.append(sr)
		ok(shut.is_empty(), "%s: every flight of stairs is open %s" % [d, str(shut)])
	vx.free()

func _site_of(key: String, d: String) -> Dictionary:
	var s: Dictionary = g.sites.site(key).duplicate()
	s.district = d
	return s

func test_city_landing():
	var fh: int = g.db.capital_planet(1)
	for si in range(3):
		g.progress.open_system(si)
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
		ok(sc.district_now() == "port", "you land at the spaceport")
		ok(sc.ship_pad.n >= 1 and sc.ship_pad.n <= 14, "your ship stands on a numbered pad")
		ok(sc.depth != null and sc.depth.chunks_n > 0, "everything in the city casts a shadow (%d chunks)" % (sc.depth.chunks_n if sc.depth != null else 0))
		ok(sc.traffic.size() == 13, "the other thirteen pads see traffic (%d)" % sc.traffic.size())
		sc.open_shop("guns")
		ok(sc.modal != null and sc.modal.list().size() > 0, "the gun shop's counter lists its stock")
		sc.modal.close()
		sc.modal = null
		# the shop terminal, from anywhere inside each shop (shop_terminal.gd)
		var here: Vector2 = sc.player.p
		var shut: Array = []
		for k in sc.kiosks.filter(func(k): return k.has("room")):
			sc.player.p = (k.room as Rect2).position + Vector2(12, 60)
			sc.near = null
			sc.interact()
			if sc.modal == null:
				shut.append(str(k.zone))
			else:
				sc.modal.close()
				sc.modal = null
		ok(shut.is_empty(), "every city shop's terminal opens from its corner %s" % str(shut))
		sc.player.p = here
		ok(sc.shop_here().is_empty() and not sc.open_terminal(), "there is no shop terminal out on the pads")
		sc.leave()
	if g.get("scenes") != null and g.scenes.in_mode():
		g.scenes.exit()
	g.landing.st().site = ""

## Walking into your ship on a planet pad and out again (pad_walk.gd).
func test_walk_aboard():
	g.S.credits = 100000.0
	g.landing.choose("city_terra")
	var sc = g.sites.scene()
	ok(sc != null and sc.ship_len > 0.0, "land on a pad at Meridian")
	if sc != null:
		sc.enemies.clear()
		ok(PadWalk.can(sc), "your ship can be walked into on the pad")
		PadWalk.board(sc)
		var room = sc.inside
		ok(room != null and g.scenes.room() == room and g.scenes.mode_node == sc and str(g.scenes.mode) == "surface", "aboard, the deck is the room you are in")
		ok(room != null and room.ship != null and room.ship.on_deck(room.player.p), "you start on your own ramp")
		ok(g.personal.bareheaded() == bool(g.personal.look().get("bare", false)), "indoors aboard")
		sc.disembark()
		ok(sc.inside == null and g.scenes.room() == sc and sc.player.p.distance_to(sc.ramp_p) < sc.SHIP_R, "down the ramp, beside your ship")
		PadWalk.board(sc)
		sc.inside.start_launch()
		ok(sc.leaving or not g.scenes.in_mode() or g.sites.scene() != sc, "the pilot seat takes off")
	if g.get("scenes") != null and g.scenes.in_mode():
		g.scenes.exit()
	g.landing.st().site = ""

## v0.77: the walkable Sales Hall opens off a capital city's showroom, and
## its doors lead back into the city.
func test_city_hall():
	var fh: int = g.db.capital_planet(1)
	for si in range(3):
		g.progress.open_system(si)
	g.S.unlocked = maxi(int(g.S.unlocked), fh + 1)
	g.S.credits = 5000.0     # the landing fee
	g.travel(fh)
	g.landing.choose("city_forgeheart")
	var sc = g.sites.scene()
	ok(sc != null, "land at Anvilgate for the hall")
	if sc == null:
		return
	sc.t = 1.0
	ok(g.audio.score.place_theme() == "city_crater", "the furnace city's own music plays (%s)" % g.audio.score.place_theme())
	var big: Dictionary = g.entrances.city_due(sc)
	ok(str(big.get("name", "")) == "Anvilgate", "the city makes an entrance the first time")
	g.entrances.start(big)
	ok(g.entrances.city_due(sc).is_empty(), "and only then")
	var pad: int = int(sc.ship_pad.n)
	var rides: Array = sc.kiosks.filter(func(k): return str(k.kind) == "sf_train" and str(k.to) == "show" and k.p.distance_to(sc.map.stops.port) < 400.0)
	ok(rides.size() == 1 and sc.district_now() == "port", "the spaceport's mag-train goes to the showroom")
	sc.player.p = sc.map.stops.port
	sc.near = null
	sc.update_near()
	ok(sc._by_train(), "where the map's route ends you can get on (%s)" % str(sc.near))
	sc.player.p = sc._train("port").front(0.0) + Vector2(30, 6)
	sc.near = null
	sc.update_near()
	ok(sc.on_train(sc.world.position + (sc._train("port").p - Vector2(0, (sc._train("port").z + 30.0) * sc.vox.view_tan)) * sc.world.scale), "walk up to the train and press it (%s)" % str(sc.near))
	sc.use_kiosk(rides[0])
	var pick = sc.modal
	ok(pick != null and pick.get_script() == TransitMap and pick.rows.size() == sc.map.stops.size() and str(pick.tr.title) == "MAG-TRAIN", "it has the same stop picker as a station's trams")
	if pick == null:
		return
	pick.ride(pick.rows.find(pick.rows.filter(func(r): return str(r.to) == "show")[0]))
	sc = g.sites.scene()
	ok(sc != null and sc.district_now() == "show" and int(sc.ship_pad.n) == pad, "ride the mag-train to the showroom; your ship stays on its pad")
	# the ride as you see it: on through the doors, down the line, off again
	g.smoke = false
	sc._ride("port")
	var seen: Array = []
	var off := 0.0
	var secs := 0.0
	while not sc.ride.is_empty() and secs < 40.0:
		sc._ride_step(0.05)
		secs += 0.05
		var car = sc._train("show" if sc.ride.is_empty() else sc.ride.at)
		if not sc.ride.is_empty() and (seen.is_empty() or seen[-1] != car.stage):
			seen.append(car.stage)
		if not sc.ride.is_empty() and car.riding():
			off = maxf(off, sc.player.p.distance_to(car.spot()))
	g.smoke = true
	ok(seen == ["in", "turn", "shut", "ride", "open", "out"] and off < 1.0 and sc.district_now() == "port" and not sc.blocked(sc.player.p, 6.0), "you walk on, ride inside the train and walk off at the spaceport (%.1f s, %s)" % [secs, str(seen)])
	sc._ride("show")
	if sc == null:
		return
	ok(sc.showcase.size() >= 3 and sc.player.p.distance_to(sc.map.stops.show) < 60.0, "step off the train among the hulls on display (%d)" % sc.showcase.size())
	var doors: Array = sc.kiosks.filter(func(k): return str(k.kind) == "sf_hall")
	ok(doors.size() == 1, "the city showroom has doors to the Ship Sales Hall")
	if doors.is_empty():
		return
	sc.use_kiosk(doors[0])
	ok(g.scenes.mode == "sales_hall" and g.scenes.mode_node != null, "walk through into the Sales Hall")
	ok(g.purchases.hull_sold_here(), "every hull is for sale in the hall")
	g.scenes.mode_node.leave()
	var back = g.sites.scene()
	ok(g.scenes.mode == "surface" and back != null and str(back.site_key_now()) == "city_forgeheart" and back.district_now() == "show", "the hall's doors lead back into the city showroom")
	if back != null:
		var home: Array = back.kiosks.filter(func(k): return str(k.kind) == "sf_train" and str(k.to) == "port")
		ok(home.size() == sc.map.stops.size() - 1, "every other platform has a machine for it")
		back.ride_stop("port")
		back = g.sites.scene()
		ok(back != null and back.district_now() == "port" and int(back.ship_pad.n) == pad, "the mag-train takes you back to your ship")
	if back != null:
		back.leave()
	if g.scenes.in_mode():
		g.scenes.exit()
	g.landing.st().site = ""

## v0.91.1: every station sells small ships (Core more work boats, the
## Frontier and Outer Rim more fighters); medium and larger only on planets.
func test_station_hulls():
	var pu = g.purchases
	var by_sec := {}
	for si in range(5):
		var wi: int = g.universe.station_planet(si)
		by_sec[g.universe.security_of_planet(wi)] = pu.station_hulls(wi)
	ok(by_sec.has("core") and (by_sec.core as Array).size() == 4, "a Core station sells four small ships")
	ok(by_sec.has("frontier") and (by_sec.frontier as Array).size() == 4, "a Frontier station sells four small ships")
	var all_f: Array = []
	for k in by_sec:
		all_f += by_sec[k]
	ok(all_f.all(func(i): return str(g.db.hull(i).cls) == "S"), "stations sell only small ships")
	ok(not all_f.has(g.db.starter), "the starter runabout is not sold")
	g.S.current = g.universe.station_planet(0)
	var fs: Array = pu.station_hulls(int(g.S.current))
	ok(fs.is_empty() or not pu.hull_sold_here(int(fs[0])), "a station's ships are bought there, not from the Wristlink")
	var mid := -1
	for i in range(g.db.data.HULLS.size()):
		if str(g.db.hull(i).cls) == "M":
			mid = i
			break
	ok(mid >= 0 and not pu.hull_sold_here(mid), "a medium hull is not sold off-planet")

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
	var bay: float = g.purchases.bay_fee(cutter)
	g.S.credits = cost * 2.0 + bay
	var before := float(g.S.credits)
	var got: bool = sh.buy({"kind": "hull", "key": cutter})
	ok(got and g.S.hull_owned.has(cutter), "buy a hull in a capital showroom")
	ok(absf((before - float(g.S.credits)) - cost * 0.85 - bay) < 2.0, "the maker's home showroom takes 15%% off (paid %s of %s)" % [g.fmt(before - float(g.S.credits)), g.fmt(cost)])
	var sh2 = CityShop.new(g, null, "pharmacy")
	ok(sh2.list().size() > 0, "specialist shops sell the station's stock")
	sh.free()
	sh2.free()

## v0.85: a shelf only shows what it can sell you: no hull a station yard
## would refuse, no drones that need a shipyard you lack, no locked paint.
func test_shops_sell_only():
	var Items = load("res://src/stations/shop_items.gd")
	var old_cur := int(g.S.current)
	g.S.credits = 10000000.0
	var bad: Array = []
	var dirs := 0
	for wi in range(g.db.planets.size()):
		if not g.universe.has_station(wi):
			continue
		g.S.current = wi
		var it = Items.new(g)
		for z in Items.ZONES:
			for item in it.stock(str(z.id)):
				var d: Dictionary = it.info(item)
				if str(item.kind) == "hull" and not g.purchases.station_hulls(wi).has(int(item.key)):
					bad.append("%s: %s" % [z.id, d.name])
				elif Items.AWAY_LOCKS.has(str(item.kind)) and str(d.lock) != "" and not bool(d.owned):
					bad.append("%s: %s (%s)" % [z.id, d.name, d.lock])
				if str(item.kind) == "shipdir":
					dirs += 1
	g.S.current = old_cur
	ok(bad.is_empty(), "station shelves show only what they can sell %s" % str(bad.slice(0, 4)))
	ok(dirs > 0, "every yard says where bigger ships are sold")
	# v0.196: the yard settles insurance claims on the ships you own
	var it2 = Items.new(g)
	var hal := 21
	g.S.hull_owned.append(hal)
	ok(g.purchases.insured(hal) and not it2.stock("yard").has({"kind": "insure", "key": hal}), "every ship you own is insured: nothing to buy")
	var cr0 := float(g.S.credits)
	g.S.credits = 0.0
	g.ownership.file(hal)
	ok(it2.stock("yard").has({"kind": "insure", "key": hal}), "an unpaid claim shows at the yard")
	g.S.credits = 10000000.0
	ok(it2.buy({"kind": "insure", "key": hal}) and bool(g.ownership.next_claim(hal).paid), "pay the claim at the yard")
	g.ownership.st().claims.clear()
	g.S.credits = cr0
	g.S.hull_owned.erase(hal)
	# the shared card: owned things read green, a price strip when for sale
	var Card = load("res://src/stations/shop_card.gd")
	ok(Card.mine({"lock": "Equipped", "owned": true}) and not Card.mine({"lock": "Racks full", "owned": false}), "owned items show a green status, blocked ones red")
	ok(Card.kind_tag(g, {"kind": "gun", "key": "smg"}, {}) == "PERSONAL WEAPON", "cards say what kind of thing is for sale")

## v0.85: city and outpost shops put featured stock on stands outside,
## like the station pedestals, and their counters list picture rows.
func test_shop_stands():
	var m: Dictionary = _district("city_terra", "market")
	var shops: Array = (m.kiosks as Array).filter(func(k): return str(k.kind) == "sf_shop")
	var selling := shops.filter(func(k): return str(k.zone) != "law")
	ok(m.has("shop_stands") and selling.all(func(k): return (m.shop_stands as Array).filter(func(s): return str(s.zone) == str(k.zone)).size() == (2 if str(k.zone) == "barber" else 4)), "four display stands in every city shop, two chairs at the barber (%d)" % (m.get("shop_stands", []) as Array).size())
	var blocked := 0
	for st in m.shop_stands:
		if str(st.get("base", "")) == "deli":
			continue           # dishes lie on the counter itself
		for r in m.solids:
			if (r as Rect2).has_point(st.p):
				blocked += 1
	ok(blocked == 0, "the stands stand on open pavement")
	var SR = preload("res://src/stations/showroom.gd")
	var vx = preload("res://src/art/voxel.gd").new(null)
	var built := true
	for k in shops:
		for w in SR.city_walls(str(k.zone)):
			built = built and (str(w) == "" or vx.has_sprite(str(w)))
	for b in SR.STAND_FITTINGS:
		for w in SR.STAND_FITTINGS[b].slice(0, 2):
			built = built and (str(w) == "" or vx.has_sprite(str(w)))
	for z in SR.KITCHENS:
		built = built and vx.has_sprite("vx_sh_kitchen_" + str(SR.KITCHENS[z]))
	vx.free()
	ok(built, "every city shop's walls and stand fittings are built")
	ok(shops.all(func(k): return k.has("room") and (k.room as Rect2).has_point(k.p) and selling.all(func(s): return s == k or not (s.room as Rect2).intersects(k.room))), "every city shop knows its own floor, so its terminal opens anywhere on it")
	var sh = CityShop.new(g, null, "guns")
	var rows := 0
	for c in sh.box.get_children():
		if c is Button and c.has_meta("item_name"):
			rows += 1
	ok(rows == sh.list().size() and rows > 0, "the gun counter lists picture rows (%d)" % rows)
	sh.free()

func test_base_at_capital():
	var ember := -1
	for i in range(g.base.OPTIONS.size()):
		if int(g.base.OPTIONS[i].si) == 1:
			ember = i
	g.base.choose(ember)
	ok(g.base.base_wi() == g.db.capital_planet(1), "the Ember Cut Yard base sits at Forgeheart, beside the station")

## A lawless home: a base beside Gallows Rock, where no authority's law runs
## and the den port shares your base's space.
func test_lawless_base():
	var at := -1
	for i in range(g.base.OPTIONS.size()):
		if int(g.base.OPTIONS[i].si) == g.universe.outlaw_si():
			at = i
	ok(at >= 0, "Gallows Rock is one of the base locations")
	var si: int = g.universe.outlaw_si()
	ok(not (g.galaxy.owner(si) in ["concord", "rust", "vharr"]), "the lawless base is outside every faction's territory (%s)" % g.galaxy.owner(si))
	ok(g.authority.key_of(si) == "syndicate" and g.authority.penalty("contraband", si).is_empty(), "no law runs there: smuggled goods are legal")
	ok(g.base.choose(at), "you can set up the base there")
	var wi: int = g.base.base_wi()
	ok(wi == g.universe.outlaw_wi() and g.base.hub_kind(wi) == "hub", "the base hub sits in the outlaw port's space")
	var dp: Dictionary = g.exchange.den_port(wi)
	ok(not dp.is_empty() and (dp.c as Vector2).length() > 400.0, "the den port still docks beside your base, clear of its hub (%d away)" % int((dp.c as Vector2).length()))
	ok(g.base.option_of_base().name == "Gallows Rock Hideout", "the base is named for its place")
	for k in range(60):
		g.sim_step(1.0)
	ok(g.contracts_app.entries().size() > 0, "the board has work at the hideout (%d)" % g.contracts_app.entries().size())

# ------------------------------------------------------------- v0.55 outposts

func test_outposts():
	var outs: Array = g.sites.all().filter(func(s): return str(s.get("kind", "")) == "outpost" and bool(s.get("shops", false)))
	var want := 0
	for si in range(g.db.systems.size()):
		var sy: Dictionary = g.db.systems[si]
		for wi in range(int(sy.first), int(sy.first) + int(sy.count)):
			if wi != g.db.capital_planet(si) and str(g.db.planets[wi].type) != "gas":
				want += 1
	ok(outs.size() == want, "every planet that isn't a capital or a gas giant has an outpost (%d of %d)" % [outs.size(), want])
	var keys := {}
	for s in g.sites.all():
		keys[str(s.key)] = true
	ok(keys.size() == g.sites.all().size(), "site keys stay unique with the outposts (%d)" % keys.size())
	ok(g.sites.site("outpost_vulcan").get("max_cls", "") == "M" and g.landing.fee(g.sites.site("outpost_vulcan")) == 0.0, "outposts take S and M hulls and charge no fee")
	ok(g.landing.bodies(1).size() == 1, "Vulcan is landable now it has an outpost")
	ok(g.sites.site("outpost_hyperion").is_empty() and g.sites.site("outpost_terra").is_empty(), "no outposts on gas giants or capitals")
	ok(g.sites.capitals.outposts_in(1).size() >= 3, "Ember Verge has outposts round its capital")
	var gen_ok := true
	for s in outs:
		if g.db.system_of(g.sites.planet_of(s)) != int(s.si):
			gen_ok = false
	ok(gen_ok, "each outpost is reached from its own planet")

const Flagship := preload("res://src/planets/flagship.gd")

func test_outpost_map():
	for key in Towns.TOWNS:
		var s: Dictionary = g.sites.site(key)
		var m: Dictionary = Gen.generate(s)
		var shops: Array = (m.kiosks as Array).filter(func(k): return str(k.kind) == "sf_shop")
		ok(shops.all(func(k): return k.has("store")) and (m.kiosks as Array).filter(func(k): return str(k.kind) == "sf_workshop").size() == 1, "%s: every counter is in a walk-in store, and one local workshop (%d)" % [key, shops.size()])
		var has: Array = (m.stores as Array).map(func(q): return str(q.kind))
		ok(has.size() == Towns.stores(key).size() and has.all(func(k): return Towns.stores(key).has(k)), "%s: the big stores its description names, and no other %s" % [key, str(has)])
		if Towns.TOWNS.has(key):
			ok(has.size() in [1, 2] and Vector2i(Gen.W, Gen.H) == Towns.TOWNS[key].size and m.marks.size() > 0 and m.ore.size() >= 4, "%s: a plan of its own, one or two big stores, a landmark and ore" % key)
		var apart := true
		for st in m.stores:
			var sr := Rect2i(st.o, Flagship.size(str(st.kind)))
			for t2 in [m.pads[0].r] + ([] if m.has("place") else [m.yard]) + (m.stores as Array).filter(func(q): return q != st).map(func(q): return Rect2i(q.o, Flagship.size(str(q.kind)))):
				apart = apart and not sr.intersects(t2)
			apart = apart and Rect2i(2, 2, Gen.W - 4, Gen.H - 4).encloses(sr)
		ok(apart, "%s: the stores stand clear of the pad, the yard and each other" % key)
		var walk: PackedByteArray = Gen.reach(m, Gen.tile_of(m.spawn))
		var shut: Array = []
		for sd in m.shop_stands:
			var ds: Vector2 = preload("res://src/stations/showroom.gd").stand_solid(str(sd.get("base", "bench")))
			var near := false
			for dd in [Vector2(0, ds.y * 0.5 + 14), Vector2(0, -ds.y * 0.5 - 14), Vector2(ds.x * 0.5 + 14, 0), Vector2(-ds.x * 0.5 - 14, 0)]:
				var dt: Vector2i = Gen.tile_of(sd.p + dd)
				near = near or walk[dt.y * Gen.W + dt.x] != 0
			if not near:
				shut.append("%s %d" % [sd.zone, int(sd.n)])
		ok(shut.is_empty(), "%s: you can walk up to every stand %s" % [key, str(shut)])
		ok((m.kiosks as Array).any(func(k): return str(k.kind) == "sf_fuel") and (m.pads as Array).size() == 1, "%s: one pad and fuel" % key)
		var seen: PackedByteArray = Gen.reach(m, Gen.tile_of(m.spawn))
		var lost: Array = []
		for k in m.kiosks:
			var tt: Vector2i = Gen.tile_of(k.p + Vector2(0, 16))
			if seen[tt.y * Gen.W + tt.x] == 0:
				lost.append(str(k.label))
		ok(lost.is_empty(), "%s: every counter can be walked to %s" % [key, str(lost)])
		ok((m.kiosks as Array).all(func(k): return not str(k.kind) in ["sf_shop", "sf_workshop"] or (k.has("room") and (k.room as Rect2).has_point(k.p))), "%s: each counter has the floor its terminal opens from" % key)
	var by := {}
	for o in g.sites.all().filter(func(q): return str(q.kind) == "outpost" and bool(q.get("shops", false))):
		var reg: String = g.casting.region(int(o.si))
		for k in Towns.stores(str(o.key)):
			by["%s %s" % [reg, k]] = true
		if not str(o.desc).contains("local workshop"):
			ok(false, "%s says what it has" % str(o.name))
	ok(by.size() == 20, "every region has all four kinds of store in its outposts (%d of 20)" % by.size())
	var dw: Dictionary = Gen.generate(g.sites.site("drywell"))
	ok(not dw.has("stores"), "Drywell keeps its hand-made layout")

func test_outpost_shops():
	var s: Dictionary = g.sites.site("outpost_vulcan")
	g.S.current = 1
	var sh = CityShop.new(g, null, "guns", s)
	ok(sh.list().filter(func(it): return str(it.kind) == "gun" and int(it.get("r", 0)) == 0).size() == 5, "an outpost's gun hall keeps its house's whole range (%d)" % sh.list().size())
	var sh_o = CityShop.new(g, null, "outfit", s)
	ok(sh_o.list().size() >= 4, "a full parts counter in the ship yard (%d)" % sh_o.list().size())
	var sh_a = CityShop.new(g, null, "armour", s)
	ok(sh_a.list().size() > 3, "the armour hall sells the shop's whole range (%d)" % sh_a.list().size())
	for si2 in range(g.db.systems.size()):
		var on: Array = Flagship.Halls.sets_for(si2, Flagship.Halls.SETS.size())
		var heads: Array = Flagship.Halls.pick(si2, "helmet").map(func(it): return str(it.key))
		var cats := {}
		for k in on:
			cats[Flagship.Halls.Suits.cat_of(k)] = true
		if on.size() != Flagship.Halls.SETS.size() or cats.size() != Flagship.Halls.Suits.CATS.size() or on.any(func(k): return heads.has(k) or Flagship.Halls.Bosses.earned(k)) or heads.size() != Flagship.Halls.BUSTS.size():
			ok(false, "system %d's armour hall shows suits of every kind and other helmets %s %s" % [si2, str(on), str(heads)])
	var yd = CityShop.new(g, null, "yard", s)
	ok(not yd.kiosk_tabs().any(func(q): return str(q[0]) in ["L", "XL"]) and yd.list().size() > 0 and yd.list().all(func(it): return str(g.db.hull(int(it.key)).cls) in ["S", "M"]), "an outpost's yard sells small and medium ships only")
	var hs: Array = Flagship.range_of(g, g.sites.capitals.maker(int(s.si)), "S")
	yd.show_hull(int(hs[0]))
	ok(int(yd.list()[yd.sel].key) == int(hs[0]), "the terminal by a ship opens on that ship")
	ok(g.sites.capitals.makes.range_of("outpost_vulcan").size() == Flagship.LOCALS.size(), "a stand in the forge for each local make")
	var ws = CityShop.new(g, null, "guns", s, true)
	var rng_v: Array = ws.list()
	ok(rng_v.filter(func(it): return str(it.kind) == "localgun").size() == 3 and rng_v.filter(func(it): return str(it.kind) == "localship").size() == 2, "the workshop sells three local guns and two local ship weapons")
	var mk := "outpost_vulcan"
	var other: Array = g.sites.capitals.makes.range_of("outpost_cryos")
	var names := {}
	for it in rng_v:
		names[str(ws.info_of(it).name)] = true
	ok(names.keys().all(func(n): return n.begins_with("Vulcan-made")), "local makes carry their outpost's name (%s)" % str(names.keys()))
	var dup := 0
	for it in other:
		if names.has(str(ws.info_of(it).name)):
			dup += 1
	ok(dup == 0, "another outpost's range is different")
	# none of it is on any station or city shelf
	var all_shop: Array = []
	for z in sh.items.ZONES:
		all_shop.append_array(sh.items.stock(str(z.id)))
	ok(not all_shop.any(func(it): return CityShop.local(it)), "local makes are never on a station shelf")
	# buy a local gun: stats follow the make
	var gun: Dictionary = rng_v[0]
	g.S.credits = 1e6
	var before := float(g.S.credits)
	ok(ws.buy(gun), "buy a local gun")
	ok(absf(before - float(g.S.credits) - g.sites.capitals.makes.price(gun)) < 1.0, "it costs the workshop's price")
	var got: Dictionary = {}
	for gd in g.personal.st().guns + g.personal.st().get("stowed", []):
		if str(gd.get("make", "")) == mk:
			got = gd
	ok(not got.is_empty() and g.personal.gun_name(got).begins_with("Vulcan-made"), "it arrives as a Vulcan-made gun")
	if not got.is_empty():
		var a: Dictionary = g.personal.gun_stats(got)
		var b: Dictionary = g.personal.gun_stats({"key": str(got.key), "r": 0})
		ok(a.dmg != b.dmg or a.rate != b.rate or a.mag != b.mag or a.range != b.range or a.reload != b.reload or a.spread != b.spread, "a local make shoots differently from the standard gun")
	# buy a local ship weapon: it is fitted and the ship uses its stats
	var sw: Dictionary = rng_v[3]
	var base: Dictionary = g.db.eq("weapon", int(sw.key))
	if g.equip_lock("weapon", int(sw.key)) == "":
		ok(ws.buy(sw) and int(g.S.equipment.weapon) == int(sw.key) and str(g.ship.E("weapon").name).begins_with("Vulcan-made"), "buy and fit a local ship weapon")
		ok(g.ship.E("weapon").dmg != base.dmg or g.ship.E("weapon").range != base.range or g.ship.E("weapon").energy != base.energy or g.ship.E("weapon").heat != base.heat, "the ship weapon's stats follow the make")
		g.equip("weapon", 0)
		ok(not str(g.ship.E("weapon").name).begins_with("Vulcan-made"), "fitting another weapon takes the local make off")
		ok(str(ws.info_of(sw).verb) == "Fit" and ws.buy(sw) and str(g.ship.E("weapon").name).begins_with("Vulcan-made"), "and you can fit your local make again for free")
	ws.free()
	sh.free()
	sh_o.free()
	sh_a.free()
	yd.free()

## The flagship stores of an outpost on foot (flagship.gd): two outposts have all four between them.
func test_outpost_stores():
	g.S.credits = 5e7
	var kinds := {}
	for key in ["outpost_cutpurse", "outpost_emberlode"]:
		g.S.current = g.sites.planet_of(g.sites.site(key))
		g.sites.enter(key)
		var sc = g.sites.scene()
		ok(sc != null and sc.store != null and sc.store.staff.size() >= 8, "%s: staff in both stores (%d)" % [key, sc.store.staff.size() if sc != null and sc.store != null else 0])
		if sc == null or sc.store == null:
			return
		for st in sc.stands:
			kinds[str(st.item.kind)] = int(kinds.get(str(st.item.kind), 0)) + 1
			ok(str(sc.stand_info(st).get("name", "")) != "", "a card for the %s on its stand" % str(st.item.kind))
		var missing := {}
		for pr in sc.props:
			if not sc.vox.has_sprite(str(pr[0])):
				missing[str(pr[0])] = true
		for d in sc.store.halls.dishes:
			if not sc.vox.has_sprite("vx_int_food_" + str(d)):
				missing[str(d)] = true
		ok(missing.is_empty(), "%s: every piece of the stores is built %s" % [key, str(missing.keys())])
		if key == "outpost_cutpurse":
			_guns_and_ships(sc)
		else:
			ok(sc.store.halls.sitters.size() > 12, "people at the tables (%d)" % sc.store.halls.sitters.size())
			var din: Dictionary = sc.stands.filter(func(st): return str(st.item.kind) == "food")[0]
			var had := float(g.S.credits)
			sc.use_stand(din)
			ok(float(g.S.credits) < had, "buy a dish off the food hall's counter")
		sc.leave()
		if g.get("scenes") != null and g.scenes.in_mode():
			g.scenes.exit()
		g.landing.st().site = ""
	ok(int(kinds.get("gun", 0)) == 5 and int(kinds.get("localgun", 0)) == 3 and int(kinds.get("localship", 0)) == 2 and int(kinds.get("hull", 0)) == 3, "the whole gun range, the local makes and three ship models are out %s" % str(kinds))
	ok(int(kinds.get("suitset", 0)) == 8 and int(kinds.get("helmet", 0)) == 7 and int(kinds.get("pack", 0)) == 4 and int(kinds.get("food", 0)) == 12, "eight suits, seven helmets, four packs and twelve dishes are out %s" % str(kinds))

func _guns_and_ships(sc):
	ok(sc.store.ships.size() == 2, "two full-size ships in the yard (%d)" % sc.store.ships.size())
	var was: Vector2 = sc.player.p
	for d in sc.store.ships:
		sc.player.p = d.foot + Vector2(0, 10)
		sc.store.show.step(0.0)
		sc.store.show.step(0.0)              # its doors know who is there
		var at: Vector2 = sc.player.p
		var stuck := false
		while at.y > d.foot.y - 5.0 * 24.0 and not stuck:
			stuck = sc.blocked(at - Vector2(0, 4), 7.0)
			at.y -= 0.0 if stuck else 4.0
		ok(not stuck and (d.deck as Rect2).has_point(at) and sc.ground_lift(at) >= d.z + d.ship.DECK_Z - 0.1, "you can walk up the ramp of the %s and in" % str(d.key))
		sc.player.p = d.foot + Vector2(0, 900)
		sc.store.show.step(0.0)
		sc.store.show.step(0.0)
		ok(sc.store.show.open_d == null, "and it closes behind you")
	sc.player.p = was
	var few: Array = []
	for mk in g.sites.capitals.MAKERS:
		var fit: Array = Flagship.range_of(g, mk, "S").filter(func(i): return Flagship.Show.length(str(g.db.hull(i).key)) <= Flagship.LONGEST)
		if fit.size() < 2:
			few.append(mk)
	ok(few.is_empty(), "every maker has two ships that fit its yard %s" % [few])
	var term: Dictionary = sc.kiosks.filter(func(k): return k.has("hull"))[1]
	ok(int(term.hull) == int(sc.store.ships[1].hull) and str(term.label).contains("₢"), "the terminal by a ship names it and its price (%s)" % str(term.label))
	sc.use_kiosk(term)
	ok(sc.modal != null and int(sc.modal.list()[sc.modal.sel].key) == int(term.hull), "and opens the yard on that ship")
	if sc.modal != null:
		sc.modal.close()
		sc.modal = null
	var lg: Dictionary = sc.stands.filter(func(st): return str(st.item.kind) == "localgun")[0]
	var before := float(g.S.credits)
	sc.use_stand(lg)
	ok(before - float(g.S.credits) > 0.0 and absf(before - float(g.S.credits) - g.sites.capitals.makes.price(lg.item)) < 1.0, "buy a local gun from its case")
	var hs: Array = sc.stands.filter(func(st): return str(st.item.kind) == "hull" and not g.S.hull_owned.has(int(st.item.key)))
	if not hs.is_empty() and sc.stand_info(hs[0]).get("lock", "") == "":
		var key := int(hs[0].item.key)
		sc.use_stand(hs[0])
		ok(g.S.hull_owned.has(key), "buy a ship from its model (%s)" % str(g.db.hull(key).name))

## An outpost with a plan of its own, on foot (towns.gd): it has no gun hall,
## so its smith has a hut.
func test_outpost_town():
	var s: Dictionary = g.sites.site("outpost_tradewind")
	g.S.current = g.sites.planet_of(s)
	g.sites.enter("outpost_tradewind")
	var sc = g.sites.scene()
	ok(sc != null and sc.store != null and sc.store.arms.is_empty() and not sc.store.yard.is_empty(), "Tradewind Rest has a ship yard and no gun hall")
	if sc == null or sc.store == null:
		return
	var missing := {}
	for pr in sc.props:
		if not sc.vox.has_sprite(str(pr[0])):
			missing[str(pr[0])] = true
	for key in Towns.TOWNS:
		var m: Dictionary = Gen.generate(g.sites.site(key))
		# nothing is far from the ship, and every bridge takes you across
		var far: PackedFloat32Array = Towns.steps(m)
		for k in m.kiosks:
			var secs: float = Towns.away(far, k.p) * Gen.T / 112.0
			ok(secs < 15.0, "%s: %s is a short walk from the ship (%.0f s)" % [key, str(k.label), secs])
		for b in m.bridges:              # by the rule of surface.gd step_ok(), bank to bank
			var way: Array = []
			for i in range(b.l.size()):
				way.append((b.l[i] + b.r[i]) * 0.5)
			way.push_front(way[0] * 1.6 - way[1] * 0.6)
			way.append(way[-1] * 1.6 - way[-2] * 0.6)
			var stuck := ""
			for i in range(way.size() - 1):
				for j in range(24):
					var a: Vector2 = way[i].lerp(way[i + 1], j / 24.0)
					var c: Vector2 = way[i].lerp(way[i + 1], (j + 1) / 24.0)
					if absf(Gen.elev(m, c) - Gen.elev(m, a)) > 0.4 or [Vector2(9, 0), Vector2(-9, 0), Vector2(0, 5), Vector2(0, -5)].any(func(d): return absf(Gen.elev(m, c + d) - Gen.elev(m, c)) > 0.6):
						stuck = str(c / Gen.T)
			ok(stuck == "", "%s: you can walk over its bridge %s" % [key, stuck])
		if key == "outpost_driftbone" or str(Towns.TOWNS[key].in) in ["works", "makers", "lasts"]:       # roads take steps wherever they meet a cliff
			var over := 0
			for y in range(9, Gen.H - 5):
				for x in range(5, Gen.W - 5):
					for d in [Vector2i(1, 0), Vector2i(0, 1)]:
						var t := Vector2i(x, y)
						if int(m.surf[Gen.idx(x, y)]) == Gen.SURF_PLAZA and int(m.surf[Gen.idx(x + d.x, y + d.y)]) == Gen.SURF_PLAZA and m.lv[Gen.idx(x, y)] != m.lv[Gen.idx(x + d.x, y + d.y)] and not Gen._walk_step(m, t, t + d):
							over += 1
			ok(over == 0, "%s: no road runs over a cliff (%d tiles do)" % [key, over])
		var hung := ""                   # and in none does a whole road stop at a cliff with no way up near by
		for y in range(12, Gen.H - 6):
			for x in range(6, Gen.W - 6):
				for d in [Vector2i(1, 0), Vector2i(0, 1)]:
					var t := Vector2i(x, y)
					if [-1, 0, 1].all(func(k): return Kit._hangs(m, t + Vector2i(d.y, d.x) * k, t + Vector2i(d.y, d.x) * k + d, 20)):
						hung = str(t)
		ok(hung == "", "%s: its roads have steps up every cliff %s" % [key, hung])
		for i in m.span:
			if far[i] == INF:
				ok(false, "%s: you can stand on every part of its bridges" % key)
				break
		for k in m.marks:
			for i in range(int(k.get("n", 1)) if k.has("model") else 0):
				var md := str(k.model) + ("_%d" % i if int(k.get("n", 1)) > 1 else "")
				if not sc.vox.has_sprite(md):
					missing[md] = true
	Gen.generate(s)                  # the size of the map is kept there
	ok(missing.is_empty(), "every house and landmark is built %s" % str(missing.keys()))
	var ws: Dictionary = sc.kiosks.filter(func(k): return str(k.kind) == "sf_workshop")[0]
	sc.use_kiosk(ws)
	ok(sc.modal != null and sc.modal.list().any(func(it): return str(it.kind) == "localgun"), "the smith's hut sells the local makes")
	if sc.modal != null:
		sc.modal.close()
		sc.modal = null
	sc.leave()
	if g.get("scenes") != null and g.scenes.in_mode():
		g.scenes.exit()
	g.landing.st().site = ""

# ------------------------------------------------------------ v0.57 wild sites

func test_wilds():
	var wild: Array = g.sites.all().filter(func(s): return bool(s.get("wild", false)))
	var by_body := {}
	var kinds := {}
	for s in wild:
		by_body[str(s.body)] = int(by_body.get(str(s.body), 0)) + 1
		kinds[str(s.kind)] = true
	var missing: Array = []
	for wi in range(g.db.planets.size()):
		var p: Dictionary = g.db.planets[wi]
		var pk := str(p.name).to_lower().replace(" ", "_")
		if str(p.type) != "gas" and pk != "terra" and int(by_body.get(pk, 0)) < 2:
			missing.append(str(p.name))
	ok(missing.is_empty(), "every world but the gas giants has two wild sites %s" % str(missing.slice(0, 5)))
	ok(kinds.has("camp") and kinds.has("crash") and kinds.has("ore") and kinds.has("cave") and kinds.has("bunker"), "camps, crashes, ore fields, caves and bunkers all appear (%s)" % str(kinds.keys()))
	ok(wild.all(func(s): return str(s.foe) in g.ground.FOES), "every wild site has someone holding it")
	var keys := {}
	for s in g.sites.all():
		keys[str(s.key)] = true
	ok(keys.size() == g.sites.all().size(), "site keys stay unique (%d sites)" % keys.size())
	ok(g.sites.site("redcut").get("kind", "") == "camp" and not by_body.has("terra"), "Terra keeps its hand-made Redcut and Hollow Fall")
	for si in [1, 2]:
		var hostile: Array = g.sites.sites_in_system(si).filter(func(s): return str(s.kind) in ["camp", "crash"] and str(s.foe) != "" and g.landing.size_lock(s, 0) == "")
		ok(not hostile.is_empty(), "%s has a camp or crash a starter ship can land at" % str(g.db.systems[si].name))
	var t0 := Time.get_ticks_usec()
	for i in range(200):
		g.sites.sites_in_system(i % g.db.systems.size())
	ok(Time.get_ticks_usec() - t0 < 2000000, "looking up a system's sites stays quick (%d ms for 200)" % ((Time.get_ticks_usec() - t0) / 1000))

## The shape of the open ground (planets/wild_depth.gd).
## A stand-in ground scene for art/liquid.gd: just the map and its look.
class WetScene extends Node2D:
	const VIEW_DEG := 42.0
	var map: Dictionary
	var look := {"zenith": Color(0.3, 0.4, 0.6), "haze": Color(0.6, 0.7, 0.8)}

## The middle of a stream on a hand-drawn site, which lists no gullies: a tile
## with stream all round it and dry land two tiles up.
func _drawn_stream(m: Dictionary) -> Array:
	for i in range(Gen.W * 2 + 1, Gen.W * (Gen.H - 1) - 1):
		if m.nat[i - Gen.W * 2] != Gen.NAT_GULLY and [0, 1, -1, Gen.W, -Gen.W].all(func(d): return m.nat[i + d] == Gen.NAT_GULLY):
			return [Vector2i(i % Gen.W, i / Gen.W)]
	return []

func test_liquids():
	# rows the shaders count on (voxlib.LIQUIDS, liquid.gdshaderinc)
	var pal: Image = load("res://assets/voxel/palette.png").get_image()
	var blank := 0
	for i in range(10):
		if pal.get_pixel(Liquid.ROW0 + i, 0).a < 0.5:
			blank += 1
	ok(blank == 0, "every liquid has its palette row")
	var kinds := {}
	var sc = WetScene.new()
	for s in g.sites.all():
		if str(s.kind) == "city" or kinds.size() >= 5:
			continue
		var m: Dictionary = Gen.generate(s)
		var k := Liquid.stream_kind(m)
		if kinds.has(k):
			continue
		var run: Array = m.gullies[0] if not m.get("gullies", []).is_empty() else _drawn_stream(m)
		if run.is_empty():
			continue
		kinds[k] = true
		sc.map = m
		var w = Liquid.new(sc)
		var mid := (Vector2(run[run.size() / 2]) + Vector2(0.5, 0.5)) * Gen.T
		ok(w.at(mid) == (k >= 0), "%s: its streams are %s" % [str(s.key), "liquid" if k >= 0 else "dry"])
		if k < 0:
			continue
		var up := mid
		while w.at(up):
			up.y -= Gen.T
		var e: float = w.bank_of(up)
		ok(e > up.y and e - up.y < 2.5 * Gen.T, "%s: what stands on the bank is mirrored from its edge" % str(s.key))
		ok(w.bank_of(mid) <= mid.y, "%s: what stands in it is mirrored from the bank behind" % str(s.key))
		if k == Liquid.WATER:
			ok(w.stones.size() > 3 and w.stones.all(func(q): return w.at(q[0])), "%s: the stones in its streams make waves (%d)" % [str(s.key), w.stones.size()])
	var below = Liquid.new(sc)
	below.wet = PackedByteArray()
	below.sink("vx_an_fish_w0", Vector2(40, 40), 0.0, 1.0, 1.0)
	ok(below.swim.is_empty(), "no fish in a dry bed")
	below.wet = PackedByteArray([1])
	below.sink("vx_an_fish_w0", Vector2(40, 40), 0.0, 1.0, 1.0)
	ok(below.swim.size() == 1 and below.deep == null, "a fish waits for the water layer, no layer is made before it is drawn")
	ok(Liquid.doppler(Vector2(12.5, 0), 12.5).length() < 0.001, "drifting with the stream, waves are even all round")
	ok(Liquid.doppler(Vector2.ZERO, 12.5).x < -0.2, "standing in it, they bunch up upstream")
	var fast: Vector2 = Liquid.doppler(Vector2(0, 400), 0.0)
	ok(fast.y > Liquid.doppler(Vector2(0, 40), 0.0).y and fast.length() < 0.9, "the faster you wade the closer they are ahead, but you never outrun them")
	ok(kinds.size() >= 3, "several liquids among the sites %s" % str(kinds.keys()))
	sc.free()

func test_wild_land():
	var seen := {}
	for s in g.sites.all():
		if not bool(s.get("wild", false)) or seen.has(str(s.kind)):
			continue
		seen[str(s.kind)] = true
		var m: Dictionary = Gen.generate(s)
		var count := [0, 0, 0, 0, 0]
		var open_rock := 0
		for i in range(m.nat.size()):
			count[m.nat[i]] += 1
			if m.nat[i] >= Gen.NAT_ROCK and m.block[i] == 0:
				open_rock += 1
		ok(count[Gen.NAT_GULLY] + count[Gen.NAT_ROCK] + count[Gen.NAT_CRAG] > 60 and open_rock == 0, "%s: gullies and outcrops shape the ground, no rock face to walk through (%s, %d open)" % [str(s.kind), str(count), open_rock])
		ok(m.nat == Gen.generate(s).nat, "%s: the same ground every visit" % str(s.kind))
		var gone := {}
		for pr in m.props:
			if str(pr[0]).begins_with("vx_wd_") and not FileAccess.file_exists("res://assets/voxel/%s.json" % str(pr[0])):
				gone[str(pr[0])] = true
		ok(gone.is_empty(), "%s: every landform has a model %s" % [str(s.kind), str(gone.keys())])
	ok(seen.size() >= 4, "land checked on %d kinds of wild site" % seen.size())

## Their hand-drawn layouts (planets/wild_plans.gd): dealt out, walkable, all there.
func test_wild_plans():
	const Plans := preload("res://src/planets/wild_plans.gd")
	var by_land := {}
	var first := {}
	var twice: Array = []
	for s in g.sites.all():
		var pl: String = Plans.plan_of(s)
		if pl == "":
			continue
		var k := "%s on %s" % [pl, load("res://src/planets/biomes.gd").key_of(s)]
		if by_land.has(k):
			twice.append(k)
		by_land[k] = true
		if not first.has(pl):
			first[pl] = s
	ok(twice.is_empty(), "no layout twice on the same kind of land %s" % str(twice))
	ok(first.size() == 35 + Plans.OWN.size(), "every layout is used somewhere (%d)" % first.size())
	ok(Plans.OWN.all(func(k): return by_land.keys().filter(func(q): return str(q).begins_with(k + " on ")).size() == 1), "each hand-placed site has a plan of its own")
	for k in Plans.LEFT:                      # what a story leaves there
		for f in Plans.LEFT[k]:
			var s: Dictionary = g.sites.site(k).duplicate()
			s.after = f
			first["%s after %s" % [k, f]] = s
	var gone := {}
	for pl in first:
		var m: Dictionary = Gen.generate(first[pl])
		var bad: Array = Plans.lost(m) + Plans.lost(m, Plans.BIGGEST) + Plans.adrift(m)
		var calm: bool = pl == "first_garden"             # a quiet place: a few husks, nothing to loot
		ok(bad.is_empty() and m.foes.size() >= (3 if calm else 4) and (calm or m.crates.size() >= 2), "%s: all of it can be walked to, whatever ship you came in %s" % [pl, str(bad)])
		match str(first[pl].kind):
			"crash":
				ok(m.salvage.size() == 5 and m.survivors.size() == 3 and m.has("wreck"), "%s: parts, a black box and survivors" % pl)
			"ore":
				ok(m.ore.size() >= 12, "%s: plenty of ore (%d)" % [pl, m.ore.size()])
		for md in m.props.map(func(q): return str(q[0])) + m.marks.map(func(q): return str(q.get("model", "")) + ("_0" if q.has("n") else "")):
			if md != "" and not FileAccess.file_exists("res://assets/voxel/%s.json" % md):
				gone[md] = true
	ok(gone.is_empty(), "every piece of them has a model %s" % str(gone.keys()))

func test_wild_maps():
	var seen_kinds := {}
	for s in g.sites.all():
		if not bool(s.get("wild", false)) or seen_kinds.get(str(s.kind) + str(s.biome), false):
			continue
		seen_kinds[str(s.kind) + str(s.biome)] = true
		var m: Dictionary = Gen.generate(s)
		var reach: PackedByteArray = Gen.reach(m, Gen.tile_of(m.spawn))
		var lost: Array = []
		var pts: Array = []
		for f in m.foes:
			pts.append(f.p)
		for c in m.crates:
			pts.append(c.p)
		for o in m.ore:
			pts.append(o.p + Vector2(0, 26))
		pts.append(m.boss_p)
		for p in pts:
			var tt: Vector2i = Gen.tile_of(p)
			var ok_any := false
			for d in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = tt + d
				if q.x >= 0 and q.y >= 0 and q.x < Gen.W and q.y < Gen.H and reach[q.y * Gen.W + q.x] == 1:
					ok_any = true
			if not ok_any:
				lost.append(p)
		ok(lost.is_empty() and not (m.foes as Array).is_empty(), "%s (%s): foes, loot and ore can all be reached on foot (%d lost)" % [str(s.kind), str(s.biome), lost.size()])
	ok(seen_kinds.size() >= 6, "wild sites checked across kinds and grounds (%d)" % seen_kinds.size())

func test_wild_jobs():
	var fh: int = g.db.capital_planet(1)
	g.S.current = fh
	var kinds := {}
	for i in range(60):
		var o: Dictionary = g.ground.surface_offer()
		if not o.is_empty():
			kinds[str(g.sites.site(str(o.get("site_key", ""))).get("kind", ""))] = true
	ok(kinds.size() >= 2, "Ember Verge posts ground jobs at its wild sites (%s)" % str(kinds.keys()))

## Scenery that moves: each shape and pose is a real model of one size, and a
## plant's shape comes only from where it stands.
func test_lively():
	const Lively := preload("res://src/art/lively.gd")
	Lively.setup()
	var sets := {}
	for nm in Lively.plants:
		sets[nm] = [nm, nm + "_w0", nm + "_w1"]
	for nm in Lively.FRAMES:
		sets[nm] = [nm]
		for k in range(1, int(Lively.FRAMES[nm][0])):
			sets[nm].append("%s_f%d" % [nm, k])
	var bad: Array = []
	for nm in sets:
		var size := []
		for f in sets[nm]:
			var path := "res://assets/voxel/%s.json" % f
			var d = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
			if d == null:
				bad.append(f)
				continue
			if size.is_empty():
				size = [d.w, d.h]
			elif size != [d.w, d.h]:
				bad.append(f + " changes size")
	ok(sets.size() > 8 and bad.is_empty(), "every plant pose and moving prop has its models %s" % str(bad))
	for st in Lively.STONE:
		for k in range(2):
			var b := Lively.varied("vx_ter_boulder_%d" % k, Vector2.ZERO, st)
			if not ResourceLoader.exists("res://assets/voxel/%s.png" % b):
				bad.append(b)
	ok(bad.is_empty(), "boulders have a model for sand, ash and snow %s" % str(bad))
	var seen := {}
	var same := true
	for i in range(60):
		var p := Vector2(i * 37, i * 91)
		var a := Lively.varied("vx_ter_tree_0", p)
		same = same and a == Lively.varied("vx_ter_tree_0", p)
		seen[a] = true
	ok(same and seen.size() == int(Lively.SHAPES["vx_ter_tree_0"]), "trees take every shape, and the same one each visit (%d)" % seen.size())
	var v = preload("res://src/art/voxel.gd").new(null)
	var poses := {}
	for i in range(80):
		Lively.last_load = -1
		poses[Lively.pose(v, "vx_ter_tree_0", Vector2(100, 100), i * 0.2)] = true
	ok(poses.size() == 3, "a tree leans both ways in the wind (%d poses)" % poses.size())
	ok(Lively.pose(v, "vx_int_crate", Vector2.ZERO, 3.0) == "vx_int_crate", "other props stand still")

func test_biomes():
	const Biomes := preload("res://src/planets/biomes.gd")
	const Wildlife := preload("res://src/planets/wildlife.gd")
	var seen := {}
	var type_bad: Array = []
	for s in g.sites.all():
		if str(s.kind) == "city":
			continue
		var k := Biomes.key_of(s)
		seen[k] = true
		if not Biomes.FIXED.has(str(s.key)) and Biomes.BY_TYPE.has(str(s.ptype)) and not k in Biomes.BY_TYPE[str(s.ptype)]:
			type_bad.append(str(s.key))
	var miss: Array = Biomes.LANDS.keys().filter(func(k): return not seen.has(k))
	ok(miss.is_empty(), "every biome is somewhere you can land (%d) %s" % [seen.size(), str(miss)])
	ok(type_bad.is_empty(), "and each on a planet that suits it %s" % str(type_bad))
	var bad: Array = []
	var need := func(nm: String):
		if not ResourceLoader.exists("res://assets/voxel/%s.png" % nm):
			bad.append(nm)
	for k in Biomes.LANDS:
		var l: Dictionary = Biomes.LANDS[k]
		for e in l.trees + l.under:
			need.call(Biomes.model(e[0]))
		for c in l.cover:
			need.call(Biomes.model(c))
		for h in l.herds:
			for pose in ["", "_e", "_w0", "_w1", "_w2", "_w3"]:
				need.call("vx_an_" + str(h[0]) + pose)
			if not Wildlife.SPEC.has(str(h[0]).trim_suffix("_v2")):
				bad.append(h[0])
		for c in l.pal:
			if not Biomes.ROW.has(c):
				bad.append(c)
	ok(bad.is_empty(), "every plant, animal and colour a biome names is there %s" % str(bad))

func test_flora():
	const Biomes := preload("res://src/planets/biomes.gd")
	var done := {}
	var off: Array = []
	var bare: Array = []
	for s in g.sites.all():
		var k := Biomes.key_of(s)
		if str(s.kind) == "city" or done.has(k):
			continue
		done[k] = true
		var m := Gen.generate(s)
		if done.size() == 1:
			ok(str(m.flora) == str(Gen.generate(s).flora) and str(m.cover) == str(Gen.generate(s).cover), "a site grows the same each visit")
		if m.flora.size() + m.cover.size() < 60:
			bare.append(k)
		var pts: Array = Gen.wild_depth()._points(m)
		for e in m.flora:
			var c := Gen.tile_of(e[1])
			if m.block[Gen.idx(c.x, c.y)] != 0 or m.ramp[Gen.idx(c.x, c.y)] != 0 or m.surf[Gen.idx(c.x, c.y)] != Gen.SURF_GROUND:
				off.append([k, e[0]])
			for p in pts:
				if (p as Vector2).distance_to(e[1]) < 20.0:
					off.append([k, e[0], "on a point"])
	ok(bare.is_empty(), "something grows in every biome %s" % str(bare))
	ok(off.is_empty(), "nothing grows on ramps, pads, paths or where people and loot are %s" % str(off.slice(0, 4)))
	for d in ["port", "market", "show"]:
		var cs: Dictionary = g.sites.site("city_terra").duplicate()
		cs.district = d
		var cm := Gen.generate(cs)
		ok(cm.beds.size() > 20, "the %s has its planting (%d)" % [d, cm.beds.size()])

## Enough of a surface scene for the animals: open ground on a real map.
class Meadow extends RefCounted:
	var g
	var site
	var map
	var ramp_p := Vector2(-900, -900)
	var player := {"p": Vector2(-900, -900)}
	var enemies := []
	var bullets := []
	var blasts := []
	var pfly = null
	var dead := false
	var calm := false
	var nofire := true
	var t := 0.0
	func visible_at(_p, _r): return true
	func blocked(p, _r): return Gen.blocked_tile(map, Gen.tile_of(p))
	func step_ok(a, b, _r): return absf(Gen.elev(map, a) - Gen.elev(map, b)) < 0.4
	func _move(p, step, r): return p + step if not blocked(p + step, r) and step_ok(p, p + step, r) else p

func test_wildlife():
	const Wildlife := preload("res://src/planets/wildlife.gd")
	var sc := Meadow.new()
	sc.g = g
	sc.site = g.sites.site("greenfall")
	sc.map = Gen.generate(sc.site)
	var w = Wildlife.new(sc)
	ok(w.beasts.size() > 20 and w.drift.size() > 10 and not w.flock.is_empty(), "a meadow is alive (%d animals)" % w.beasts.size())
	var at: Array = w.beasts.map(func(a): return a.p)
	for i in range(300):
		w.step(0.1)
	var moved := 0
	for i in range(at.size()):
		if w.beasts[i].p.distance_to(at[i]) > 5.0:
			moved += 1
	ok(moved > at.size() / 2, "herds wander about (%d)" % moved)
	for kind in ["antler", "bird"]:
		var a: Dictionary = w.beasts.filter(func(q): return q.kind == kind and q.fly <= 0.0)[0]
		sc.player.p = a.p + Vector2(40, 0)
		w.step(0.05)
		ok(a.run > 0.0 if kind == "antler" else a.fly > 0.0, "a startled %s is off" % kind)
		sc.player.p = Vector2(-900, -900)
	for i in range(300):
		w.step(0.1)
	var lost: Array = w.beasts.filter(func(a): return a.fly <= 0.0 and Gen.blocked_tile(sc.map, Gen.tile_of(a.p)))
	ok(lost.is_empty(), "and nobody ends up inside a cliff (%d)" % lost.size())
	ok(w.beasts.filter(func(a): return a.kind == "bird" and a.fly <= 0.0).size() > 0, "birds come down again")
	for skin in Wildlife.PLUMAGE:
		ok(["_w0", "_w1", "_w2", "_w3", "_g"].all(func(q): return ResourceLoader.exists("res://assets/voxel/vx_an_fly_bird%s%s.png" % [skin, q])), "bird%s flaps and glides" % skin)
	sc.site = g.sites.site("outpost_tradewind")              # drawn by hand: it lists no streams
	sc.map = Gen.generate(sc.site)
	w = Wildlife.new(sc)
	ok(sc.map.get("gullies", []).is_empty() and w.fish.size() > 5 and w.fish.size() <= Wildlife.SHOAL_MOST, "a drawn town's water has a few small fish (%d)" % w.fish.size())
	ok(w.fish.all(func(f): return f.run.all(func(q): return int(sc.map.nat[q.y * Gen.W + q.x]) == Gen.NAT_GULLY)), "and they stay in it")

## The flight down and up (planets/descent.gd): where it goes, and that it
## comes down on the pad you were given.
func test_planet_flight():
	var Fly = load("res://src/planets/planet_fly.gd")
	var Places = load("res://src/planets/ground_places.gd")
	var last := 9.0
	var falls := true
	var t := 2.2
	while t <= Fly.length_of(Fly.ARRIVE):
		var w: Array = Fly.on(Fly.ARRIVE, t)
		falls = falls and float(w[2]) <= last + 0.0001
		last = w[2]
		t += 0.1
	ok(falls, "on the way in it only ever comes lower")
	var a: Array = Fly.on(Fly.ARRIVE, 99.0)
	var b: Array = Fly.on(Fly.LEAVE, 0.0)
	ok(a.slice(1) == b.slice(1) and is_equal_approx(a[3], 65.0), "both ways join the pad with the camera you walk under")
	ok(is_equal_approx(Fly.on(Fly.from_high(Fly.ARRIVE, 0.3), 0.0)[2], 0.3) and is_equal_approx(Fly.on(Fly.from_high(Fly.LEAVE, 0.3), 99.0)[2], 0.3), "they begin and end as high as you were in space")
	var s: Dictionary = g.sites.site("city_terra")
	var early: Dictionary = g.landing._city_map(s)
	var plan = null
	while plan == null:
		plan = g.planet_view.places.want(s, 200000, true, early)
	var m: Dictionary = Gen.generate(s)
	ok(is_same(m, early) and Gen._early.is_empty() and m.pads.size() >= 8, "the capital you fly to is the one you land in")
	var off := 0.0
	for i in m.pads.size():
		var q: Vector2 = Places.pad_cell(plan, i + 1) - Vector2(Places.City.M, Places.City.M)
		off = maxf(off, q.distance_to(m.pads[i].c / 24.0))
	ok(off < 4.0, "each pad is where the city from the air shows it (%.1f tiles off at most)" % off)
	var T = Places.Tiles
	ok(plan.tiles.y == plan.h and plan.kind.count(T.TREE) > 50 and plan.kind.count(T.APRON) > 1000, "every block of it is cut into small ones")
	var homes := {}
	var shown := 0
	for p in m.props:
		if str(p[0]).begins_with("vx_ho_"):
			homes[p[0]] = plan.tiles.kit(str(p[0]))
			shown += int(not homes[p[0]].is_empty())
	ok(homes.size() > 10 and homes.values().count([]) * 10 < homes.size() and plan.kind.count(T.PART) > 5000, "its own houses stand in it: %d of them, %d designs" % [shown, homes.size()])
	ok(plan.light != null and plan.tiles.fronts.get_height() <= 2048, "its street lamps are lit and its fronts fit an iPhone's memory")
	var bare: int = plan.tiles._parts["pad15"][0]
	plan.clear_pad(plan.pads[1])
	var mid: int = (int(plan.pads[1].y) * plan.w + int(plan.pads[1].x)) * 4
	ok(plan.tiles.map[mid] == bare + 7 and plan.tiles.map[mid + 3] <= 2, "nobody is parked on the pad you come down on")
	var globe := {"pose": Basis.IDENTITY, "rim": Color.SKY_BLUE, "atmo": 1.0}      # it isn't drawn without a screen
	for k in globe:
		g.planet_view.hd.material.set_shader_parameter(k, globe[k])
	g.landing.pending = {"site": "city_terra", "pad": 3}
	for how in ["descent", "ascent"]:
		var d = load("res://src/planets/descent.gd").new()
		g.add_child(d)
		d.setup(g, {"phase": how, "site": "city_terra", "pad": 3, "body": "terra"})
		var there := true
		for i in 230:
			d._process(0.05)
			if d.t > Fly.length_of(d.way) - 0.6:
				break
			there = there and Rect2(0.2, 0.2, 0.6, 0.6).has_point(d.ship.at) and d.fly.cam.alt > 0.0
		ok(there and d.t > 5.0 and not d.done, "%s: your ship stays in the picture the whole way" % how)
		d.free()
	g.landing.pending = {}
