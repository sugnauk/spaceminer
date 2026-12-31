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
	return [test_city_wear, test_city_day, test_town_day, test_pets, test_pastimes]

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
	sc.roster.greeted.clear()
	sc.roster.step(0.05, sc.player.p, false)
	ok(sc.talk.greeting() and sc.talk.tag == sc.roster.called(kp), "and says who they are: %s, %s" % [sc.talk.tag, sc.talk.cur.get("line", "")])
	sc.talk._end()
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
	for nm in (OS.get_environment("TOWNS") if OS.has_environment("TOWNS") else "vulcan,nyx,scaffold,coffer,shard,chorus").split(","):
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

## Animals that live with people (onfoot/pets.gd): on a station, at an outpost
## and in a city they are there, get about without walking through things, keep
## up with their owners, and can be petted.
func test_pets():
	var Pets = preload("res://src/onfoot/pets.gd")
	for a in Pets.BREEDS.keys().map(func(n): return [n, Pets.BREEDS[n]]) + [["packer", "ox"], ["hen", "hen"], ["hen_v2", "hen"], ["goat", "goat"], ["pig", "pig"], ["piglet", "piglet"], ["ferret", "ferret"], ["tortoise", "tortoise"]]:
		var pre: String = "vx_own_" if Pets.BREEDS.has(a[0]) else ("vx_pet_" if ResourceLoader.exists("res://assets/voxel/vx_pet_%s.png" % a[0]) else "vx_an_")
		var poses: Array = ["", "_w0", "_w1", "_w2", "_w3"] + Pets.REST["dog" if a[1] == "terrier" else a[1]].map(func(q): return q[0]) + (["_d"] if a[1] == "tortoise" else ["_d", "_d2"])
		var gone := poses.filter(func(q): return not ResourceLoader.exists("res://assets/voxel/%s%s%s.png" % [pre, a[0], q]))
		ok(gone.is_empty(), "%s has every pose it takes %s" % [a[0], gone])
	g.S.play_time = 3.0 * Routines.HOUR
	var only := OS.get_environment("PETS")           # PETS=concord: that place alone
	for key in ["outpost_coffer", "outpost_scaffold", "city_terra"]:
		if only != "" and only != key:
			continue
		g.S.current = int(g.sites.planet_of(g.sites.site(key)))
		ok(g.sites.enter(key, 0, {} if key != "city_terra" else {"district": "port"}), "you land at %s" % key)
		var sc = g.sites.scene()
		ok(sc.pets != null, "%s has animals" % key)
		if sc.pets != null:
			_pets(sc, sc.pets, func(p, r): return sc.blocked(p, r), key)
		g.scenes._unmount()
	for at in ["concord", "outlaw_port"]:
		if only != "" and only != at:
			continue
		var wi: int = g.db.capital_planet(g.db.system_by_key(at))
		g.S.current = wi
		var o := {"wi": wi, "label": "x", "region": g.exchange.FStyle.station_key(g, g.galaxy.system_of(wi))}
		if at == "outlaw_port":
			o["style"] = "den"
		g.exchange._swap(g.exchange.DEN if at == "outlaw_port" else g.exchange.hall_scene(o), o)
		var room = g.exchange.node
		ok(room.pets != null, "the station at %s has animals" % at)
		ok(room.pets.list.all(func(a): return str(a.kind) in ["cat", "dog", "terrier", "ferret", "tortoise"]), "no birds")
		_pets(room, room.pets, func(p, r): return room.blocked(p, r), at)
		g.exchange._unmount()

func _pets(sc, pets, wall: Callable, where: String):
	var l: Array = pets.list
	ok(l.size() > 1, "%s: %s" % [where, l.map(func(a): return a.nm)])
	var t0 := Time.get_ticks_usec()
	for i in range(200):
		pets.step(0.02)
	print("%s: %d animals, %.3f ms a step" % [where, l.size(), (Time.get_ticks_usec() - t0) / 200000.0])
	var free: Array = l.filter(func(a): return a.owner == null and not a.kind in pets.YARD)
	var moved := {}
	var through := 0
	var ups := 0
	for a in free:                       # each on its own with the camera on it, two minutes at a time
		a.t = 0.0
		if not sc.get("fl") == null:
			sc.fl = int(a.fl)
		sc.player.p = a.p + Vector2(0, 200)
		var from: Vector2 = a.p
		for i in range(1200):
			sc.view_rect = Rect2(a.p - Vector2(400, 300), Vector2(800, 600))
			a.going = false
			pets._alone(a, 0.1)
			if a.going and a.hop.is_empty() and wall.call(a.p, 2.0):
				through += 1
			if float(a.z) > 0.0:
				ups += 1
			if (a.p as Vector2).distance_to(from) > 20.0:
				moved[a] = true
	ok(free.is_empty() or moved.size() > 0, "%s: %d of %d stroll about, %d places" % [where, moved.size(), free.size(), free.reduce(func(n, a): return n + a.places.size(), 0)])
	ok(through <= 2, "%s: not through walls (%d)" % [where, through])
	for a in l.filter(func(q): return q.owner != null).slice(0, 3):       # an owner walks off, and stops
		var n: Dictionary = a.owner
		var was: Vector2 = n.p
		a.in = true
		a.p = n.p
		a.trail = []
		if n.has("rt"):
			n.rt.at = "x"
		n.vis = true
		if sc.get("fl") != null:
			sc.fl = int(a.fl)
		var far := 0.0
		for i in range(60):
			n.p += Vector2(3.0, 0.0)
			pets.call("_heel", a, 0.1)
			far = maxf(far, (a.p as Vector2).distance_to(n.p))
		for i in range(120):
			pets.call("_heel", a, 0.1)
		ok(far < 90.0 and (a.p as Vector2).distance_to(n.p) < 60.0, "%s: %s keeps up (%.0f) and stops beside them (%.0f)" % [where, a.nm, far, (a.p as Vector2).distance_to(n.p)])
		ok(str(a.pose) in ["_l", "_s", "_e", ""], "and settles")
		n.p = was
	var a: Dictionary = l[0]
	a.going = false
	a.hop = {}
	a.in = true
	if sc.get("fl") != null:
		sc.fl = int(a.get("fl", 0))
	sc.player.p = a.p + Vector2(0, 12)
	sc.player.moving = false
	var by = pets.near()
	ok(by != null and str(by.what).begins_with("Pet the"), "%s: you can pet one" % where)
	if by != null:
		sc.update_near()                 # and through the use key, unless something else is nearer
		if sc.near == null and sc.has_method("meet_near"):
			sc.near = sc.meet_near()
		print("%s: the use key has %s" % [where, sc.near.get("title", sc.near.get("kind", "")) if sc.near is Dictionary else sc.near])
		if sc.near is Dictionary and sc.near.has("pet"):
			sc.interact()
			ok(is_same(pets.hand.get("a"), by.pet), "the use key pets it")
		pets.pet(by.pet)
		ok(pets.pose().begins_with("act:") and pets.near() == null, "with your hand out")
		for i in range(40):
			pets.step(0.1)
		ok(pets.pose() == "", "and then you are done")

## What people do with their time (onfoot/pastimes.gd) and a city's children
## (planets/street_play.gd), who are nobody's target.
func test_pastimes():
	var Pastimes = preload("res://src/onfoot/pastimes.gd")
	var Folk = preload("res://src/onfoot/folk.gd")
	var has := func(n: String) -> bool: return ResourceLoader.exists("res://assets/voxel/%s.png" % n)
	var gone: Array = []
	for q in [["strum", ["strum0", "strum1"]], ["clap", ["clap0", "clap1", "cheer", "hup"]], ["ease", ["ease0", "ease1", "ease2"]], ["photo", ["photo"]], ["pose", ["cheer", "hup"]], ["brush", ["brush0", "brush1"]], ["cards", ["cards0", "cards1", "sit"]]]:
		for job in Pastimes.CAST[q[0]]:
			gone += q[1].map(func(a): return "vx_folk_%s_a_%s" % [job, a]).filter(func(n): return not has.call(n))
	for kid in Folk.KIDS:
		gone += (["idle", "walk0", "walk0h", "walk1", "walk1h", "sit", "hop", "kick"].map(func(a): return "vx_folk_%s_%s" % [kid, a]) + ["idle", "walk0", "walk0h", "walk1", "walk1h", "sit", "cheer", "hup", "wave0", "wave1", "clap0", "clap1", "point", "hold0", "hold1"].map(func(a): return "vx_folk_%s_a_%s" % [kid, a])).filter(func(n): return not has.call(n))
	gone += range(Folk.KID_HEADS).map(func(i): return "vx_folk_head_kid%d" % i).filter(func(n): return not has.call(n))
	gone += ["case", "table", "stool", "hatch", "tools", "hop", "ball_0", "ball_1", "easel_0", "easel_1", "easel_2", "easel_3"].map(func(n): return "vx_pt_" + n).filter(func(n): return not has.call(n))
	ok(gone.is_empty(), "a model for everything they do %s" % str(gone.slice(0, 6)))
	g.S.play_time = 6.0 * Routines.HOUR           # 15:00
	for key in ["city_terra", "outpost_coffer", "outpost_scaffold"]:
		g.S.current = int(g.sites.planet_of(g.sites.site(key)))
		ok(g.sites.enter(key, 0, {} if key != "city_terra" else {"district": "port"}), "you land at %s" % key)
		var sc = g.sites.scene()
		var f = sc.fun
		ok(f != null and f.list.size() >= (9 if key == "city_terra" else 2), "%s: %s" % [key, f.list.map(func(e): return e.kind)])
		ok(f.list.all(func(e): return f.open_at(e.kind) == bool(e.on)), "each at its hours")
		if key == "city_terra":
			_children(sc, f)
		else:
			ok(f.games.is_empty() and f.hands.is_empty(), "no children at an outpost")
		g.scenes._unmount()
	var wi: int = g.db.capital_planet(g.db.system_by_key("concord"))
	g.S.current = wi
	var o := {"wi": wi, "label": "x", "region": g.exchange.FStyle.station_key(g, g.galaxy.system_of(wi))}
	g.exchange._swap(g.exchange.hall_scene(o), o)
	var room = g.exchange.node
	var l: Array = room.fun.list
	ok(l.size() > 3, "the station at concord: %s" % str(l.map(func(e): return [e.fl, e.kind])))
	var cut := 0
	for e in l:                          # the way past it is still open
		var a: Vector2 = e.p - Vector2(room.fun.KINDS[e.kind][2].x * 0.5 + 24.0, 0)
		var b: Vector2 = e.p + Vector2(room.fun.KINDS[e.kind][2].x * 0.5 + 24.0, 0)
		var way: Array = room.crowd.path(int(e.fl), a, b)
		cut += int(way.is_empty())
	ok(cut == 0, "people get past every one of them")
	g.exchange._unmount()
	wi = g.db.capital_planet(g.db.system_by_key("outlaw_port"))       # its crowd keeps to lanes
	g.S.current = wi
	o = {"wi": wi, "label": "x", "region": g.exchange.FStyle.station_key(g, g.galaxy.system_of(wi))}
	g.exchange._swap(g.exchange.hall_scene(o), o)
	l = g.exchange.node.fun.list
	ok(not l.is_empty(), "Gallows Rock too: %s" % str(l.map(func(e): return [e.fl, e.kind])))
	g.exchange._unmount()

func _children(sc, f):
	ok(f.games.size() >= 4 and f.hands.size() > 3, "children play and walk with grown-ups: %s, %d by the hand" % [f.games.map(func(e): return e.game), f.hands.size()])
	var kids: Array = f.hands.map(func(q): return q.kid)
	for e in f.games:
		kids += e.kids
	for e in f.list:
		kids += e.cast.filter(func(n): return n.folk.has("kid"))
	var among := func(lst: Array) -> bool: return lst.any(func(n): return n is Dictionary and (n.get("folk") is Dictionary and n.folk.has("kid") or kids.any(func(c): return is_same(c, n))))
	ok(not among.call(sc.npcs) and not among.call(sc.enemies) and not among.call(sc.allies) and not among.call(sc.survivors), "nothing that can be hired, robbed or shot at is a child")
	var walls := 0
	var out := 0
	var moved := {}
	var tags := {}
	var hops := {}
	var t0 := Time.get_ticks_usec()
	var steps := 0
	for e in f.games:
		sc.player.p = e.p + Vector2(0, 220)
		sc.view_rect = Rect2(e.p - Vector2(300, 220), Vector2(600, 440))
		for i in range(1200):
			sc.t += 0.033
			f.step(0.033)
			steps += 1
			if i % 5 == 0:
				for c in e.kids:
					walls += int(sc.blocked(c.p, 2.5))
					out += int(not (e.area as Rect2).grow(26.0).has_point(c.p))
				if e.game == "tag":
					tags[e.it] = true
				elif e.game == "hop":
					hops[e.who] = true
				else:
					moved[e.who] = true
	print("children: %.3f ms a step" % ((Time.get_ticks_usec() - t0) / 1000.0 / maxi(1, steps)))
	ok(walls == 0 and out == 0, "they keep to their patch (%d in walls, %d out of it)" % [walls, out])
	ok(moved.size() == 3 and tags.size() > 1 and hops.size() == 3, "the ball goes round, tag changes hands, everybody has a hop (%d, %d, %d)" % [moved.size(), tags.size(), hops.size()])
	# a gun out near them
	var e: Dictionary = f.games[0]
	sc.view_rect = Rect2(e.p - Vector2(300, 220), Vector2(600, 440))
	sc.player.p = e.p + Vector2(0, 40)
	sc.player.aim = true
	var was: float = e.kids.map(func(c): return (c.p as Vector2).distance_to(sc.player.p)).min()
	for i in range(90):
		f.step(0.033)
	ok(e.kids.map(func(c): return (c.p as Vector2).distance_to(sc.player.p)).min() > was + 15.0, "they run from a gun")
	sc.player.aim = false
	for i in range(500):
		f.step(0.033)
	ok(not e.get("fled", false), "and come back when it is put away")
	g.S.play_time = 13.0 * Routines.HOUR         # 22:00
	f.settle()
	ok(f.games.all(func(q): return not bool(q.on)), "in bed at ten")
