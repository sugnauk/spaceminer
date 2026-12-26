extends RefCounted
## Wear and mess in the capital cities (planets/city_wear.gd): that it follows
## how well off a street is, keeps out of the way and off other people's walls.

const Wear := preload("res://src/planets/city_wear.gd")
const CityForm := preload("res://src/planets/city_form.gd")
const Gen := preload("res://src/planets/surface_gen.gd")
const Routines := preload("res://src/stations/routines.gd")
const T := 24.0

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func ok(c: bool, m: String):
	t.ok(c, m)

func suites() -> Array:
	return [test_city_wear, test_city_day, test_town_day]

## A city's day (planets/city_day.gd): shops shut and open, people come to eat,
## drink and shop, and cleaners and guards are out whatever the hour.
func test_city_day():
	g.S.play_time = 6.0 * Routines.HOUR           # 15:00
	var key := "city_terra"
	g.S.current = int(g.sites.planet_of(g.sites.site(key)))
	ok(g.sites.enter(key, 0, {"district": "port"}), "you land in the city")
	var sc = g.sites.scene()
	var d = sc.day
	ok(d != null and d.shops.size() > 10 and d.sites.size() == d.SITES, "a city has shopkeepers and dock work")
	var about := func(kind: String): return sc.npcs.filter(func(n): return n.has("rt") and str(n.rt.kind) == kind)
	ok(about.call("clean").size() == d.CLEANERS and about.call("guard").size() == d.PAIRS * 2, "cleaners and pairs of guards are out")
	ok(about.call("guest").any(func(n): return not bool(n.rt.bar)), "people look round the shops")
	var town: int = sc.npcs.filter(func(n): return not n.has("rt")).size()
	# a keeper greets you, and puts their hands up when you raise a gun
	var kp: Dictionary = d.shops.filter(func(x): return int(x.on) >= 0 and x.k.has("room"))[0].k
	sc.player.p = (kp.room as Rect2).get_center()
	sc.shopkeep.step(0.05, sc.keepers)
	ok(kp.inside and kp.state != "idle", "a shopkeeper greets you (%s)" % kp.state)
	sc.player.aim = true
	sc.shopkeep.step(0.05, sc.keepers)
	ok(sc.in_stance() and kp.state == "hup", "hands up at the sight of a gun")
	sc.player.aim = false
	# on the job
	var w: Dictionary = d.staff.filter(func(n): return str(n.rt.kind) == "clean")[0]
	sc.player.p = w.p + Vector2(40, 0)
	var pair: Dictionary = d.staff.filter(func(n): return n.rt.has("lead"))[0]
	var gone := {}
	var held := 0
	for i in range(600):
		g.S.play_time += 0.1
		sc.t += 0.1
		sc.rng.seed = i
		for n in d.staff:
			var was: Vector2 = n.p
			d.person(n, 0.1)
			gone[n.rt.id] = float(gone.get(n.rt.id, 0.0)) + was.distance_to(n.p)
			held += int(sc.blocked(n.p, 4.0))
		d.step(0.1)
	ok(gone.values().filter(func(x): return x > 40.0).size() > gone.size() * 3 / 4 and held == 0, "they get about, and through no wall (%d of %d)" % [gone.values().filter(func(x): return x > 40.0).size(), gone.size()])
	ok((pair.p as Vector2).distance_to(pair.rt.lead.p) < 90.0, "guards keep together")
	ok(d.arms(w).begins_with("sweep"), "a cleaner has a broom in hand")
	# one town of three peoples, who stop to talk, and a few who know you
	var kinds := {}
	for n in sc.npcs:
		if n.has("folk"):
			kinds[str(n.folk.get("race", "human"))] = int(kinds.get(str(n.folk.get("race", "human")), 0)) + 1
	ok(kinds.size() == 3 and int(kinds.human) > int(kinds.oruun), "humans, Oruun and Thessil live there (%s)" % [kinds])
	var talking := 0
	var sizes := {}
	var stuck := 0
	for i in range(900):
		sc.t += 0.1
		sc.step_npcs(0.1)
		if i % 100 == 0:
			for n in sc.npcs:
				if n.get("ring") != null:
					talking += 1
					sizes[n.ring.who.size()] = true
					stuck += int(sc.blocked(n.p, 3.0) or n.ring.who.size() < 2)
	ok(talking > 100 and sizes.size() == 3 and stuck == 0, "they stand together by twos, threes and fours (%d in 10 looks of %d people, %s, %d wrong)" % [talking, sc.npcs.size(), sizes.keys(), stuck])
	ok(sc.regulars != null and sc.regulars.all.size() == 4, "a city has its regulars")
	var reg: Dictionary = sc.regulars.all[0]
	sc.player.p = reg.p + Vector2(20, 0)
	sc.regulars.clear_of = func(_n): return true
	sc.regulars.step(0.1, sc.player.p, false)
	ok(sc.regulars.all.any(func(n): return n.has("hail")) and sc.talk.greeting(), "who say hello: %s" % str(sc.talk.cur.get("line", "")))
	# late at night
	g.S.play_time = 17.0 * Routines.HOUR         # 02:00
	d.settle()
	ok(sc.npcs.filter(func(n): return not n.has("rt")).size() < town, "the streets thin out at night")
	g.S.play_time = 14.0 * Routines.HOUR         # 23:00
	d.settle()
	ok(d.shops.any(func(x): return bool(x.shut)) and d.shops.all(func(x): return bool(x.shut) == bool(x.k.get("away", false))), "and some shops are shut")
	ok(about.call("guest").filter(func(n): return bool(n.rt.bar)).size() >= 6 and about.call("clean").size() == d.CLEANERS, "the bars are full")
	ok(d.places.all(func(q): return q.taken == null or not bool(q.shop.shut)), "nobody stands in a shut shop")
	g.scenes.exit()

func test_city_wear():
	var site := {"kind": "city", "seed": 77, "ptype": "temperate", "key": "city_terra"}
	var m: Dictionary = CityForm.generate(site)
	var mine: Array = m.props.filter(func(pr): return str(pr[0]).begins_with("vx_we_"))
	var n := {}
	var wrong: Array = []
	var lost: Array = []
	for pr in mine:
		var nm: String = str(pr[0]).trim_prefix("vx_we_")
		n[nm] = int(n.get(nm, 0)) + 1
		var tile := Gen.tile_of(pr[1]) - (Vector2i.ONE if nm.begins_with("lit_") else Vector2i.ZERO)      # litter lies on the corner of its tile
		var w: float = Wear.wealth(m, tile)
		if (nm.begins_with("lit_poor") or nm in ["skip", "scrap", "drum"]) and w >= Wear.POOR or (nm.begins_with("lit_rich") or nm == "bar") and w < Wear.RICH:
			wrong.append([nm, w])
		if not FileAccess.file_exists("res://assets/voxel/%s.json" % pr[0]):
			lost.append(pr[0])
	print("    wear: %d of %d props, %d strays, %d sweepers, %s" % [mine.size(), m.props.size(), m.strays.size(), m.sweepers.size(), n])
	ok(lost.is_empty(), "every piece has its model %s" % str(lost))
	ok(wrong.is_empty(), "poor streets are littered, rich ones kept %s" % str(wrong))
	for want in ["leak", "vent", "spout", "drip", "wash_a", "bags", "skip", "drum", "wok", "bar", "bin", "lit_poor", "lit_mid", "lit_rich", "lit_dock"]:
		ok(n.has(want), "a city has its %s" % want)
	ok(not m.sweepers.is_empty() and m.strays.any(func(s): return s[0] == "rat") and m.strays.any(func(s): return s[0] == "dog"), "sweepers uptown, strays downtown")
	var keep: Array = Wear.keep_clear(m)
	var blocking := mine.filter(func(pr): return pr[5] != Vector2.ZERO and not str(pr[0]) in ["vx_we_leak", "vx_we_vent"] and (m.block[Gen.idx(Gen.tile_of(pr[1]).x, Gen.tile_of(pr[1]).y)] != 0 or keep.any(func(r): return (r as Rect2).has_point(pr[1]))))
	ok(blocking.is_empty(), "nothing stands before a counter, on a stair or on a pad %s" % str(blocking.map(func(pr): return [pr[0], pr[1] / T])))
	var over := 0                    # nothing hangs over an advert or a mural
	for pr in mine:
		if str(pr[0]) in ["vx_we_spout", "vx_we_rail_a", "vx_we_rail_b"]:
			over += m.ads.filter(func(a): return a.kind in ["art", "tag", "poster"] and absf(a.p.y - pr[1].y) < 12.0 and absf(a.p.x - pr[1].x) < 9.0 + (a.room.x * 0.5 if a.has("room") else 15.0)).size()
	ok(over == 0, "and nothing on a wall that is taken (%d)" % over)
	var seen := Gen.reach(m, Gen.tile_of(m.spawn))
	var shut: Array = m.stops.values().filter(func(p): return seen[Gen.idx(Gen.tile_of(p).x, Gen.tile_of(p).y)] == 0)
	ok(shut.is_empty(), "you still get everywhere")
	ok(str(CityForm.generate(site).props) == str(m.props), "and it is the same each time you come")

## Outposts by the hour: work by day, company in the evening, dark at night.
## TOWNS=vulcan,nyx in the environment looks at those instead.
func test_town_day():
	for nm in (OS.get_environment("TOWNS") if OS.has_environment("TOWNS") else "scaffold,coffer,shard,chorus").split(","):
		var key: String = "outpost_" + nm
		g.S.play_time = 3.0 * Routines.HOUR           # noon
		g.S.current = int(g.sites.planet_of(g.sites.site(key)))
		ok(g.sites.enter(key, 0, {}), "you land at %s" % key)
		var sc = g.sites.scene()
		var d = sc.day
		var work: Array = [] if d == null else [d.spots.size(), d.goods.size(), d.drops.size(), d.squares.size()]
		ok(d != null and d.spots.size() > 3 and d.drops.size() > 3 and d.squares.size() > 0, "there is work to do, and somewhere to carry things (%s)" % [work])
		if d == null:
			return
		var crew: Array = d.folk.filter(func(n): return str(n.rt.kind) == "work")
		var busy := crew.filter(func(n): return str(n.rt.act) in ["dig", "hammer", "tend", "reach", "type", "goods", "drop"])
		ok(crew.size() > 5 and busy.size() >= crew.size() * 0.5, "most of them are at it by noon (%d of %d)" % [busy.size(), crew.size()])
		ok(d.sun == 1.0, "in daylight")
		var held := 0
		var climbs := 0
		var gone := {}
		var laden := 0
		var landed := 0
		for i in range(1500):
			sc.t += 0.1
			for k in range(d.folk.size()):
				var n: Dictionary = d.folk[k]
				if str(n.rt.at) == "home":
					continue
				var was: Vector2 = n.p
				var had: bool = n.rt.load
				d.person(n, 0.1)
				gone[k] = float(gone.get(k, 0.0)) + was.distance_to(n.p)
				held += int(sc.blocked(n.p, 2.0))
				climbs += int(absf(sc.ground_lift(n.p) - sc.ground_lift(was)) > 13.0)      # a flight of stairs has high steps
				laden += int(bool(n.rt.load) and not had)
				landed += int(had and not bool(n.rt.load))
		ok(gone.values().filter(func(x): return x > 60.0).size() > gone.size() * 0.5, "they get about")
		ok(held == 0 and climbs == 0, "round the walls and down no ledge (%d, %d)" % [held, climbs])
		ok(d.goods.is_empty() or laden > 0 and landed > 0, "goods are picked up and put down (%d, %d)" % [laden, landed])
		var at := {}
		for q in d.spots + d.goods:
			if q.taken != null:
				ok(is_same(q.taken.rt.spot, q), "a place belongs to who is at it")
				at[q.p] = true
		ok(crew.any(func(n): return d.arms(n) in ["dig0", "dig1", "hammer0", "hammer1", "reach0", "reach1", "work0", "work1", "carry"] or d.arms(n).begins_with("type")), "tools in hand")
		g.S.play_time = 11.0 * Routines.HOUR          # eight in the evening
		d.settle()
		ok(d.folk.any(func(n): return str(n.rt.act) == "rest") and d.sun < 0.6 and d.sun > 0.0, "company at dusk")
		g.S.play_time = 17.5 * Routines.HOUR          # half past two at night
		d.settle()
		var up: Array = d.folk.filter(func(n): return str(n.rt.at) != "home")
		ok(d.sun == 0.0 and up.size() < d.folk.size() * 0.6 and up.any(func(n): return str(n.rt.kind) == "watch"), "asleep but for the watch (%d of %d up)" % [up.size(), d.folk.size()])
		ok(up.all(func(n): return sc.npcs.any(func(m): return is_same(m, n))) and d.folk.all(func(n): return up.has(n) or not sc.npcs.any(func(m): return is_same(m, n))), "who is in bed is not in the street")
		g.scenes._unmount()
