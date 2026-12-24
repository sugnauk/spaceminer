extends RefCounted
## The Fermata at Crossroads (galaxy/home_ship.gd), the two stories that end
## aboard her (tools/content_kin.py, careers/kin_jobs.gd) and what being Kin
## brings (factions/kith.gd, careers/laurels.gd).

const CHAINS := {"oruun": "open_song", "thessil": "first_bloom"}

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_berth, test_aboard, test_gate, test_attune, test_vigil, test_stops, test_song, test_bloom, test_kin]

func ok(c: bool, what: String):
	t.ok(c, what)

func _setup(partner := true):
	t.fresh()
	if g.get("scenes") != null and g.scenes.in_mode():
		g.scenes.exit({})
	g.S.contracts.offers.clear()
	g.S.contracts.active.clear()
	g.S.unlocked = g.db.planets.size()
	g.guided.st().step = "done"
	for h in [3, 6]:
		if not g.S.hull_owned.has(h):
			g.S.hull_owned.append(h)
	g.S.velocity = Vector2.ZERO
	for w in g.S.worlds:
		w.warships = []
	if partner:
		for r in CHAINS:
			_partner(r)

func _partner(race: String):
	g.kith.did(race, str(g.kith.RACES[race].first))
	g.orgs.change(race, 500.0, "test")
	g.kith.partner(race)

func _offer(k: String) -> Dictionary:
	g.story.sync()
	for o in g.S.contracts.offers:
		if str(o.get("story", "")) == k:
			return o
	return {}

func _take(k: String) -> Dictionary:
	var o := _offer(k)
	ok(not o.is_empty() and g.economy.accept(int(o.get("id", -1))), "%s: step %d can be taken (%s)" % [k, int(g.story.rec(k).step) + 1, str(o.get("text", "no offer"))])
	return o

func _fly_to(o: Dictionary):
	g.rocks.ensure(int(o.planet))
	g.S.current = int(o.planet)
	g.S.player = (o.site as Vector2) + Vector2(0, 700)
	g.S.velocity = Vector2.ZERO
	_step(0.1)

func _step(secs: float, dt := 0.1):
	for i in range(maxi(1, int(secs / dt))):
		g.time += dt
		g.jobs.step(int(g.S.current), g.S.player, dt)

func _on(o: Dictionary) -> bool:
	return g.S.contracts.active.has(o)

# ------------------------------------------------------------------ the ship

func test_berth():
	_setup(false)
	var f = g.fermata
	var wi: int = f.wi()
	ok(wi >= 0 and g.db.system_of(wi) == g.db.system_by_key("crossroads"), "the Fermata is at Crossroads")
	g.rocks.ensure(wi)
	var c: Vector2 = f.pos()
	var rg: Dictionary = g.rocks.ring(wi)
	var near := INF
	for b in f.bodies(wi):
		near = minf(near, (b[0] as Vector2).distance_to(rg.c) - float(b[1]) - float(rg.out))
	ok(near > 0.0, "past the last of the rocks (%d)" % near)
	ok(f.pos() == c, "and she stays where she is")
	var clash := []
	for s in g.universe.sites(wi):
		if absf(s.p.x - c.x) < f.HALF.x and absf(s.p.y - c.y) < f.HALF.y:
			clash.append(s)
	for id in ["ship", "base"]:
		var p: Vector2 = g.mothers.pos(wi, id)
		if absf(p.x - c.x - 250.0) < f.HALF.x and absf(p.y - c.y) < f.HALF.y:
			clash.append(id)
	ok(clash.is_empty(), "nothing else stands where she does (%s)" % [clash])
	var pt: Dictionary = f.port()
	var hit := []
	for i in range(41):                  # the lane in to the berth has to be open for a big ship
		var p: Vector2 = (pt.entry as Vector2).lerp(pt.bay, i / 40.0)
		for b in f.bodies(wi):
			if p.distance_to(b[0]) < float(b[1]) + 60.0:
				hit.append(p - c)
	ok(hit.is_empty(), "her lane is clear all the way to the berth (%s)" % [hit.slice(0, 3)])
	ok(f.ports(wi).size() == 1 and f.ports(wi + 1).is_empty() and f.bodies(wi + 1).is_empty(), "she is in one place only")
	for n in f.sprite_names(wi):
		ok(FileAccess.file_exists("res://assets/voxel/%s.png" % n), "model %s" % n)

func test_aboard():
	_setup(false)
	var wi: int = g.fermata.wi()
	g.S.current = wi
	g.exchange._swap(g.exchange.FERMATA, {"wi": wi, "fermata": true})
	var r = g.exchange.node
	ok(r != null and r.quarter != null and str(r.FLOORS[0].name) == "THE GARDEN DECK", "her lift opens on the garden deck")
	for i in range(20):
		r._process(0.05)
	ok(r.quarter.bloom == "green" and not r.quarter.lit, "nothing flowers, and the lamp is dark")
	var talk := 0
	for d in r.displays:
		if str(d.item.get("kind", "")) == "oruun":
			talk += 1
	ok(talk >= 4, "there are people to talk to (%d)" % talk)
	g.story.st().flags["song_joke"] = true
	g.story.st().flags["bloom_gold"] = true
	ok(g.fermata.lamp() and g.fermata.garden() == "gold", "what you chose shows")
	g.exchange._swap(g.exchange.FERMATA, {"wi": wi, "fermata": true})
	r = g.exchange.node
	ok(r.quarter.bloom == "gold" and r.quarter.lit, "inside too")
	g.scenes.exit({})

# ---------------------------------------------------------------- the stories

func test_gate():
	_setup(false)
	for r in CHAINS:
		ok(_offer(CHAINS[r]).is_empty() and g.story.lock_text(CHAINS[r]).begins_with("Become a Partner"), "%s waits for a Partner" % CHAINS[r])
	_partner("oruun")
	ok(not _offer("open_song").is_empty() and _offer("first_bloom").is_empty(), "each race opens its own story")
	_partner("thessil")
	ok(not _offer("first_bloom").is_empty(), "and the other in its turn")

func test_attune():
	_setup()
	var o := _take("open_song")
	_fly_to(o)
	ok(str(o.kind) == "attune" and o.spots.size() == g.kjobs.PLACES, "there are sour places round her hull")
	var inside := 0
	for sp in o.spots:
		if g.fermata.bodies(int(o.planet)).any(func(b): return (sp.p as Vector2).distance_to(b[0]) < float(b[1]) + 40.0):
			inside += 1
	ok(inside == 0, "a ship can get to each of them (%d can't be reached)" % inside)
	var sp: Dictionary = g.kjobs.next(o)
	g.S.player = (sp.p as Vector2) + Vector2(0, 400)
	g.S.velocity = Vector2(600, 0)
	_step(0.2)
	ok(g.kjobs.near_k == 0.0, "going fast you hear nothing")
	g.S.velocity = Vector2.ZERO
	_step(0.2)
	var far: float = g.kjobs.near_k
	g.S.player = sp.p
	_step(0.2)
	ok(far > 0.0 and g.kjobs.near_k > far, "the hum grows as you close in")
	for i in range(g.kjobs.PLACES):
		g.S.player = g.kjobs.next(o).p
		_step(g.kjobs.HOLD_T + 0.5)
	ok(not _on(o) and int(g.story.rec("open_song").step) == 1, "all of them ringing, the story goes on")

func test_vigil():
	_setup()
	g.story.sync()
	g.story.rec("open_song").step = 3
	g.S.contracts.offers.clear()
	var o := _take("open_song")
	ok(str(o.kind) == "vigil", "the last line")
	_fly_to(o)
	_step(3.0)
	var raiders: Array = g.kjobs.raiders(o)
	ok(not raiders.is_empty() and raiders.all(func(s): return str(s.crew) == "pirate"), "pirates come, and only pirates")
	for s in raiders:
		s.p = (o.site as Vector2) + Vector2(100, 0)
	var was: float = o.song
	_step(0.3)
	ok(is_equal_approx(float(o.song), was) or float(o.song) - was < 0.002, "nobody sings with raiders among them")
	for i in range(3000):
		if not _on(o):
			break
		for s in g.kjobs.raiders(o):
			g.S.worlds[int(o.planet)].warships.erase(s)
		_step(0.1)
	ok(not _on(o) and int(o.wave) == g.kjobs.WAVES.size(), "every wave beaten, the song is finished")
	ok(g.kjobs.ships(o).is_empty(), "and nobody is left behind out there")
	ok(g.story.pending("open_song").get("options", []).size() == 3, "the last line is yours: three to choose from")
	# lost
	_setup()
	g.story.sync()
	g.story.rec("open_song").step = 3
	g.S.contracts.offers.clear()
	o = _take("open_song")
	_fly_to(o)
	for i in range(2):
		g.S.worlds[int(o.planet)].warships.erase(g.combat.find(g.S.worlds[int(o.planet)], int(o.spots[i].ship)))
	_step(0.2)
	ok(not _on(o) and int(g.story.rec("open_song").step) == 3 and not _offer("open_song").is_empty(), "with too few voices it fails, and can be flown again")

func test_stops():
	_setup()
	var o := _take("first_bloom")
	ok(str(o.mother) == g.fermata.ID and int(o.planet) == g.fermata.wi(), "the house call is aboard the Fermata")
	ok(g.brief.objectives(o).size() >= 4, "the card lists who to see")
	g.S.current = int(o.planet)
	g.exchange._swap(g.exchange.FERMATA, {"wi": int(o.planet), "fermata": true})
	var r = g.exchange.node
	r._process(0.05)
	ok(r.stops != null and r.stops.spots.size() == 3, "all three are there")
	for x in r.stops.spots:
		ok(not r.solids.any(func(q): return (q as Rect2).has_point(x.p + Vector2(0, 26))), "you can stand by %s" % str(x.sp.name))
	g.story.use_stop(g.fermata.ID, "imbry")
	r._process(0.05)
	var bed: Dictionary = r.stops.spots.filter(func(x): return str(x.sp.key) == "bed")[0]
	r.player.p = bed.p + Vector2(0, 10)
	for i in range(100):
		r.stops.step(0.05)
	ok(g.story.stops_aboard(g.fermata.ID).size() == 1, "standing by the grey bed looks after it")
	g.story.use_stop(g.fermata.ID, "brindle")
	ok(not _on(o) and int(g.story.rec("first_bloom").step) == 1, "and Brindle knows what is wrong")
	g.scenes.exit({})

## Finish whatever step is posted, the way the scene it ends in would.
func _through(k: String):
	for i in range(g.story.steps(k).size()):
		if int(g.story.rec(k).step) >= g.story.steps(k).size():
			return
		var o := _take(k)
		if str(o.kind) == "talk":
			for sp in g.story.stops_of(o):
				g.story.use_stop(str(o.mother), str(sp.key))
				if not g.story.pending(k).is_empty():
					g.story.choose(k, 0)
		elif str(o.kind) in ["land", "aboard"]:
			var m: Dictionary = g.ground.active()
			ok(int(m.get("story_job", -1)) == int(o.id), "%s puts a contract on foot" % str(o.cname))
			g.ground.st().active = {}
			g.story.on_ground(m, true)
		else:
			g.economy.complete(o)
		ok(not _on(o), "%s is done" % str(o.cname))

func test_song():
	_setup()
	_through("open_song")
	ok(g.kith.trust("oruun") == 3 and not g.fermata.lamp(), "until you choose, nothing has changed")
	ok(g.story.choose("open_song", 2) and g.fermata.lamp() and g.story.flag("song_joke"), "the last line lights her lamp")
	ok(g.kith.trust("oruun") == 4 and g.kith.rank_name("oruun") == "Kin", "and you are Kin of the Oruun")
	ok(g.kith.trust("thessil") == 3 and g.fermata.garden() == "", "of the Oruun only")

func test_bloom():
	for i in range(2):
		_setup()
		_through("first_bloom")
		ok(g.story.choose("first_bloom", i) and g.fermata.garden() == ["gold", "pink"][i], "the garden flowers in %s" % ["gold", "pink"][i])
		ok(g.kith.trust("thessil") == 4, "and you are Kin of the Thessil")

func test_kin():
	_setup()
	var keys := {"oruun": ["cantor", "chorale"], "thessil": ["samara", "arbour"]}
	for r in keys:
		for k in keys[r]:
			var i: int = g.purchases._hull_id(k)
			ok(not g.S.hull_owned.has(i) and g.laurels.lock(i) != "", "a %s can't be bought" % k)
	g.laurels.wait = 0.0
	g.laurels.step(0.1)
	ok(not g.S.hull_owned.has(g.purchases._hull_id("cantor")), "nor given to a Partner")
	ok(is_equal_approx(g.kith.cap("oruun"), g.kith.CAP_PARTNER), "a Partner's standing stops short of the top")
	g.story.rec("open_song").closed = true
	g.laurels.wait = 0.0
	g.laurels.step(0.1)
	ok(keys.oruun.all(func(k): return g.S.hull_owned.has(g.purchases._hull_id(k))), "Kin of the Oruun are given a Cantor and a Chorale")
	ok(not keys.thessil.any(func(k): return g.S.hull_owned.has(g.purchases._hull_id(k))), "and not the Thessil's ships")
	ok(g.kith.cap("oruun") > 900.0, "and nothing holds their standing back")
	g.story.rec("first_bloom").closed = true
	g.laurels.wait = 0.0
	g.laurels.step(0.1)
	ok(keys.thessil.all(func(k): return g.S.hull_owned.has(g.purchases._hull_id(k))), "Kin of the Thessil get a Samara and an Arbour")
	g.kith.ring()
	ok(int(g.kith.st().seen.oruun) == 4, "their envoy calls you Kin")
