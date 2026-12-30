extends RefCounted
## Adverts, campaign posters, news screens and graffiti (art/adverts.gd,
## art/ad_picks.gd): that every sheet can be painted, that the words fit, and
## that what hangs in a city or a station is real and out of the way.

const KithShips := preload("res://src/factions/kith_ships.gd")
const WallPaint := preload("res://src/art/wall_paint.gd")
const Adverts := preload("res://src/art/adverts.gd")
const Copy := preload("res://src/art/ad_copy.gd")
const Picks := preload("res://src/art/ad_picks.gd")
const Items := preload("res://src/stations/shop_items.gd")
const Signs := preload("res://src/stations/shop_signs.gd")
const Bosses := preload("res://src/onfoot/bosses.gd")
const CityForm := preload("res://src/planets/city_form.gd")
const Gen := preload("res://src/planets/surface_gen.gd")
const Ads := preload("res://src/planets/city_adverts.gd")
const Giants := preload("res://src/art/ad_giants.gd")
const Banners := preload("res://src/art/banners.gd")
const Aftermath := preload("res://src/art/aftermath.gd")
const Legacy := preload("res://src/galaxy/legacy.gd")
const T := 24.0

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func ok(c: bool, m: String):
	t.ok(c, m)

func suites() -> Array:
	return [test_advert_pictures, test_advert_boards, test_advert_frames, test_advert_news, test_advert_city, test_advert_giants, test_advert_station, test_aftermath]

## Everything on sale has a picture, everyone who campaigns a face or a crest.
func test_advert_pictures():
	var gone: Array = []
	for h in g.db.data.HULLS:
		if int(h.get("price", 0)) > 0 and not KithShips.has("vx_ship_" + str(h.key)) and not Adverts.has("ship:" + str(h.key)):
			gone.append(h.key)
	for reg in Items.REGION_MENU:
		for z in Items.STAPLE:
			for k in Items.menu(z, reg):
				if not Adverts.has("food:" + str(k)):
					gone.append(k)
	for k in Items.GunData.for_sale():
		if not Adverts.has("gun:" + str(k)):
			gone.append(k)
	for z in Items.ZONES:
		if Copy.SHOPS.has(str(z.id)) and str(z.id) != "guns" and not Adverts.has("shop:" + Signs.slug(str(z.name))):
			gone.append(z.name)
	for k in Bosses.TABLE:
		if not Adverts.has("bill:" + str(Bosses.TABLE[k].set)):
			gone.append(k)
	ok(gone.is_empty(), "every ship, dish, gun, shop and named outlaw has its picture %s" % str(gone))
	var strangers: Array = []
	for r in Copy.CAMPAIGNS:
		for c in Copy.CAMPAIGNS[r]:
			if not g.people.keys().has(c.who):
				strangers.append(c.who)
			for col in c.col:
				if not Adverts.inks().has(col):
					strangers.append(col)
	ok(strangers.is_empty(), "only people of the galaxy run for office %s" % str(strangers))
	var long: Array = []
	for r in Copy.NOTICES:
		for n in Copy.NOTICES[r]:
			if Adverts.lines_of(n[0], Adverts.CAPS[-1], Adverts.size_of("poster").x - 6).is_empty():
				long.append(n[0])
	ok(long.is_empty(), "every notice fits its smallest sheet %s" % str(long))

## Whatever hangs has its board, in neon for the cities and in blocks for
## everywhere else, and none is shown smaller than the game's own blocks allow.
func test_advert_boards():
	var bad: Array = []
	for look in [{"city": true}, {"city": true, "outpost": true}, {}]:
		var p = Picks.new(g, 5, look.merged({"shops": [{"zone": "cafe", "name": "LONG HAUL ROASTERS", "p": Vector2(900, 0)}]}))
		var sort: String = "tube_" if look.get("city", false) and not look.get("outpost", false) else "relief_"
		for n in p.arts + p.vote_arts + ["shop_cafe"]:
			var b: String = p.look(n)
			if not b.begins_with(sort) or not ResourceLoader.exists("res://assets/voxel/vx_as_%s.png" % b):
				if not (str(n).begins_with("after_") or str(n).begins_with("spoiled_")):
					bad.append(b if b != "" else n)
		var a: Dictionary = p.art(Vector2.ZERO, "shop", Vector2(122, 170))
		if a.is_empty() or float(a.wide) < Banners.natural(p.look(a.n)) * Picks.LEAST:
			bad.append(a)
		if not p.art(Vector2.ZERO, "goods", Vector2(60, 33)).is_empty():
			bad.append("too small a wall")
	ok(bad.is_empty(), "every advert has its board for a city and for elsewhere %s" % str(bad))

## Each frame takes each kind of sheet, and the picture lands on it.
func test_advert_frames():
	var p = Picks.new(g, 5, {"city": true, "shops": [{"zone": "cafe", "name": "LONG HAUL ROASTERS", "p": Vector2(900, 0)}]})
	var kinds := {}
	for s in p.goods + p.votes + p.notices + p.bills + [p.shop_near(Vector2.ZERO)]:
		kinds[s.t] = s
	ok(kinds.has("ship") and kinds.has("food") and kinds.has("gun") and kinds.has("vote") and kinds.has("shop"), "a city advertises ships, food, guns, shops and people %s" % str(kinds.keys()))
	ok((kinds.shop.dir as Vector2) == Vector2.RIGHT and str(kinds.shop.far) == "55 M", "a shop's advert points the way there (%s)" % str(kinds.shop.far))
	var bad: Array = []
	for f in ["board", "wall", "banner", "poster", "easel"]:
		var n := Adverts.size_of(f)
		for k in kinds:
			var c := Adverts.paint(kinds[k], n.x, n.y)
			var used := {}
			for q in c.px:
				used[q] = true
			if used.size() < 3 or Adverts.compose(f, kinds[k]).is_empty():
				bad.append([f, k])
	ok(bad.is_empty(), "every frame can carry every sheet %s" % str(bad))
	var ship: Dictionary = kinds.ship
	var i := 0
	for h in g.db.data.HULLS:
		if str(h.key) == ship.key:
			ok(str(ship.price) == g.fmt(float(g.purchases.buy_cost(i)) * (1.0 - g.sites.capitals.hull_discount(i))), "at the price the showroom asks (%s: %s)" % [ship.name, ship.price])
		i += 1

## The screens carry the galaxy's own news.
func test_advert_news():
	Adverts.reset_news()
	var plain: Array = Adverts.bulletin()
	ok(plain.size() >= 3 and plain[0].t == "news", "there is always something on (%d stories)" % plain.size())
	var si: int = g.db.system_of(int(g.S.current))
	g.news.report("you", "A freelancer did something remarkable", [si], {"delay": 0.0})
	Adverts.reset_news()
	var told: bool = Adverts.bulletin().any(func(s): return str(s.text).contains("something remarkable"))
	ok(told == g.news.feed(5).any(func(e): return str(e.text).contains("something remarkable")), "the screens show what the news feed shows")
	ok(str(Adverts.bulletin()[0].outlet) == str(g.news.outlet(si)[0]).to_upper(), "read out by the station of whoever rules here")

## In the capitals: a few, far apart, on the walls, nothing in the way.
func test_advert_city():
	var m: Dictionary = CityForm.generate({"kind": "city", "seed": 77, "ptype": "temperate", "key": "city_terra"})
	var n := {}
	for a in m.ads:
		n[a.kind] = int(n.get(a.kind, 0)) + 1
	ok(int(n.get("news", 0)) == 2 and int(n.get("tag", 0)) > 12 and int(n.get("poster", 0)) in range(3, 40), "a city has its paint and paper %s" % str(n))
	var sold: int = int(n.get("art", 0)) + int(n.get("board", 0)) + int(n.get("show", 0))
	ok(sold in range(8, 46), "and only a few adverts (%d)" % sold)
	var wrong := 0
	var part := m.duplicate()
	part.erase("showroom")               # that is all of its ship district: the news wall stands among the hulls
	var avoid: Array = load("res://src/planets/city_gen.gd").keep_clear(part)
	for a in m.ads:
		if a.kind in ["news", "easel"]:
			var p: Vector2 = a.p
			var i := Gen.idx(int(p.x / T), int(p.y / T))
			if m.block[i] != 0 or avoid.any(func(r): return (r as Rect2).has_point(p)):
				wrong += 1
	ok(wrong == 0, "nothing stands before a counter, on a stair or on a pad")
	var again: Dictionary = CityForm.generate({"kind": "city", "seed": 77, "ptype": "temperate", "key": "city_terra"})
	ok(str(again.ads) == str(m.ads), "and it is the same each time you come")

## Every other kind of city has giants of its own, out of everybody's way, with
## something on them that is sold in that very city.
func test_advert_giants():
	var was: int = g.S.current
	var seen := {}
	var left: Array = []
	var bad: Array = []
	var planned := {}                     # the ones with streets of their own
	for s in g.sites.capitals.sites():
		if str(s.kind) != "city" or str(s.key) == Ads.SHOWCASE:
			continue
		var fk: String = CityForm.form_of(s)
		if not Giants.OF_FORM.has(fk):
			left.append(s.name)
			continue
		var kind: String = Giants.OF_FORM[fk]
		g.S.current = g.db.capital_planet(int(s.si))
		var o: Dictionary = Picks.new(g, 5, {"city": true}).giant({"kind": kind, "p": Vector2.ZERO})
		var how: Dictionary = Giants.SHOWS[kind]
		if how.has("holo"):
			if not FileAccess.file_exists("res://assets/voxel/%s.json" % o.model) or str(o.name) == "":
				bad.append([s.name, o])
		else:
			for n in o.pics:
				if not Banners.board(n) or Banners.height(n, o.wide) > how.room.y + 0.5 or o.wide > how.room.x + 0.5:
					bad.append([s.name, n])
		if CityForm.of(s).has("own"):
			planned[s.key] = s
		elif not seen.has(fk):
			seen[fk] = s
	g.S.current = was
	print("    giants: ", seen.keys().map(func(k): return [k, seen[k].key]))
	ok(left.is_empty(), "every capital has giant adverts %s" % str(left))
	ok(bad.is_empty(), "with a picture that fits them %s" % str(bad))
	var wrong: Array = []
	for fk in ["crater", "dome", "island"].filter(func(k): return seen.has(k)):      # the shared forms, where a capital still uses one
		var m: Dictionary = CityForm.generate(seen[fk])
		var wet := 0
		for a in m.giants:
			var c := Vector2i((a.p / T).floor())
			wet += int(int(m.surf[Gen.idx(c.x, c.y - 2)]) == CityForm.SURF_RIVER)
			for x in range(c.x - 6, c.x + 7):          # nobody can walk where it stands
				if m.block[Gen.idx(x, c.y)] == 0 and not m.solids.any(func(r): return (r as Rect2).has_point(Vector2(x + 0.5, c.y + 0.5) * T)):
					wrong.append([fk, c, x])
		if m.giants.size() != 4 or wet != 2:
			wrong.append([fk, m.giants.size(), wet])
	ok(wrong.is_empty(), "two in the river and one before each great tower %s" % str(wrong))
	for s in planned.values():
		if "#" in str(CityForm.of(s).own):
			ok(CityForm.generate(s).giants.size() == CityForm.areas(CityForm.of(s)).size(), "%s: one behind each district" % s.name)

func _count(room) -> Dictionary:
	var n := {}
	for f in room.props:
		for pr in f:
			if Adverts.is_ad(str(pr[0])):
				var k := Adverts.frame_of(str(pr[0]))
				n[k] = int(n.get(k, 0)) + 1
	return n

func _dock(scene, o: Dictionary):
	if g.exchange.node != null:
		g.exchange._unmount()
	g.exchange._swap(scene, o)
	return g.exchange.node

## In the stations, on a fleet's own ship and among criminals.
func test_advert_station():
	var ex = g.exchange
	var si: int = g.db.system_by_key("free_port")
	var wi: int = g.db.capital_planet(si)
	g.S.current = wi
	var room = _dock(ex.SCENE, {"wi": wi, "label": "X", "region": ex.FStyle.station_key(g, si)})
	var n := _count(room)
	ok(int(n.get("tv", 0)) + int(n.get("news", 0)) >= 1 and int(n.get("art", 0)) in range(2, 14), "a station has news and a few adverts %s" % str(n))
	var o: Dictionary = g.mothers.dock_opts("ship:concord")
	o["wi"] = int(g.mothers.by_id("ship:concord").wi)
	g.S.current = o.wi
	room = _dock(ex.MOTHER, o)
	var sold := 0
	for f in room.props:
		for pr in f:
			if not Adverts.is_ad(str(pr[0])):
				continue
			if ["ship", "food", "gun", "shop"].has(str(pr[0]).get_slice("#", 2).get_slice("_", 0)) if Adverts.frame_of(pr[0]) == "art" else (Adverts.slots[pr[0]].list as Array).any(func(s): return s.t in ["ship", "food", "gun", "shop"]):
				sold += 1
	ok(not _count(room).is_empty() and sold == 0, "nobody sells anything on a fleet's walls %s" % str(_count(room)))
	o = g.mothers.dock_opts("ship:vharr")
	o["wi"] = int(g.mothers.by_id("ship:vharr").wi)
	g.S.current = o.wi
	ok(_count(_dock(ex.MOTHER, o)).is_empty(), "the Swarm hangs nothing on its walls")
	# graffiti: other pieces next door and on the station, and Gallows Rock has some
	var mixes: Array = []
	for q in [["kepler", true], ["ember", true], ["kepler", false]]:
		g.S.current = g.db.capital_planet(g.db.system_by_key(q[0]))
		mixes.append(load("res://src/art/ad_picks.gd").new(g, 1, {"city": q[1]}).graffs("any", WallPaint.FRONT if q[1] else WallPaint.ALONG))
	ok(mixes.all(func(l): return l.size() >= 3) and not mixes[0].any(func(n): return mixes[1].has(n)) and mixes[0].filter(func(n): return mixes[2].has(n)).size() < 3, "each place has graffiti of its own %s" % str(mixes))
	g.S.current = g.db.capital_planet(g.db.system_by_key("outlaw_port"))
	room = _dock(ex.DEN, {"wi": g.S.current, "label": "X", "region": "den", "style": "den"})
	ok(room.props.any(func(f): return f.any(func(pr): return str(pr[0]).contains("#skin#"))), "somebody has been at Gallows Rock with a can")
	ex._unmount()
	g.S.current = 0

## What your deeds put on the walls (art/aftermath.gd).
func test_aftermath():
	var am = g.aftermath
	var si: int = g.db.system_by_key("kepler")
	var flags: Dictionary = g.story.st().flags
	var wins: Dictionary = g.bosses.st().wins
	var kept := [flags.duplicate(), wins.duplicate()]
	flags.clear()
	wins.clear()
	var a: Dictionary = am.here(si)
	ok(a.murals.is_empty() and a.posters.is_empty() and a.spoiled.is_empty() and a.dead.is_empty(), "a new pilot has changed nothing")
	var hung := func(n: String) -> bool:      # a board for a city and for elsewhere
		return [true, false].all(func(c): return Banners.look(n, c) != "" and ResourceLoader.exists("res://assets/voxel/vx_as_%s.png" % Banners.look(n, c)))
	var gone: Array = []
	for k in Aftermath.BOSSES:
		if not Bosses.TABLE.has(k) or not hung.call("mural_" + k):
			gone.append(k)
	for k in Aftermath.GIANTS:
		if not g.giants.KINDS.has(k) or not hung.call("mural_" + k) or not (Aftermath.GIANTS[k] as Array).all(func(f): return Legacy.STORY_TALK.has(f)):
			gone.append(k)
	for y in Aftermath.YOU:
		if not Legacy.STORY_TALK.has(y.flag) or not hung.call("you_" + str(y.n)):
			gone.append(y.n)
	for f in Aftermath.POSTERS:
		if not Legacy.STORY_TALK.has(f) or not hung.call(Aftermath.POSTERS[f]):
			gone.append(f)
	for f in Aftermath.SPOILED:
		for n in Aftermath.SPOILED[f]:
			if not Legacy.STORY_TALK.has(f) or not hung.call(n) or not hung.call(Aftermath.SPOILED[f][n]):
				gone.append(n)
	for f in Aftermath.DEAD:
		if not Legacy.STORY_TALK.has(f) or not hung.call("mem_" + str(Aftermath.DEAD[f].who)) or not (Aftermath.DEAD[f].at as Array).all(func(k): return g.db.system_by_key(k) >= 0):
			gone.append(f)
	ok(gone.is_empty(), "every deed on the walls is a real one, and has its board %s" % str(gone))
	var im := Image.create(300, 600, false, Image.FORMAT_RGBA8)
	im.fill(Color.WHITE)
	var small := Aftermath.blocks(im, Aftermath.YOU[0])
	ok(small.get_height() == Aftermath.CELLS.y and absi(small.get_width() - 4 - Aftermath.CELLS.y / 2) <= 1 and small.get_pixel(0, 9).a == 0.0, "you are as many blocks high as the mural has room for (%s)" % str(small.get_size()))
	for f in ["song_home", "roake_dead"]:
		flags[f] = true
	wins["ivy"] = 1
	a = am.here(si)
	ok(a.murals == ["you_home", "mural_ivy"] and a.posters == ["after_home"] and a.dead == ["roake"], "you, the boss you beat, a new poster and a memorial %s" % str(a))
	ok(am.here(g.db.system_by_key("aurora")).dead.is_empty(), "she is mourned only where she was known")
	for k in Aftermath.BOSSES:
		wins[k] = 1
	flags["worm_slain"] = true
	var first := {}
	var all_up := true
	for s in range(g.db.systems.size()):
		var up: Array = am.here(s).murals
		first[up[Aftermath.NEWEST + 1]] = true
		all_up = all_up and up.size() == Aftermath.BOSSES.size() + 2 and up[0] == "you_home"
	ok(all_up and first.size() >= 5, "with many beaten, every wall starts with you and other systems show other ones (%d)" % first.size())
	g.S.current = g.db.capital_planet(g.db.system_by_key("outlaw_port"))
	var hole = _dock(g.exchange.DEN, {"wi": g.S.current, "label": "X", "style": "den"})
	ok(hole.props.any(func(f): return f.any(func(pr): return "mural_" in str(pr[0]))), "word of it reaches Gallows Rock %s" % str(_count(hole)))
	g.exchange._unmount()
	for k in Aftermath.BOSSES:
		wins.erase(k)
	wins["ivy"] = 1
	var wi: int = g.db.capital_planet(si)
	g.S.current = wi
	var room = _dock(g.exchange.SCENE, {"wi": wi, "label": "X", "region": g.exchange.FStyle.station_key(g, si)})
	ok(room.props.any(func(f): return f.any(func(pr): return str(pr[0]) == Aftermath.shrine("roake"))), "her shrine stands in the station")
	g.exchange._unmount()
	g.S.current = 0
	flags.clear()
	flags.merge(kept[0])
	wins.clear()
	wins.merge(kept[1])
