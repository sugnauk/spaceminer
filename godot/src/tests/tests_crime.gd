extends RefCounted
## Black Market Contracts: when the page opens, the crimes on it, robbing a
## place seen and unseen, big stashes and the hold, the satellite ring and the
## customs cutters.

const SiteRob := preload("res://src/stations/site_rob.gd")
var t
var g
var h

func _init(tests):
	t = tests
	g = tests.g
	h = preload("res://src/tests/tests_missions.gd").new(tests)

func suites() -> Array:
	return [test_opens, test_page, test_crimes, test_unseen, test_seen, test_outlaws, test_huge, test_ring, test_cutters, test_market]

func ok(c: bool, what: String):
	t.ok(c, what)

func _done(kind := "haul", illegal := false):
	g.bus.emit_event("contract", {"id": "x", "kind": kind, "state": "done", "illegal": illegal})

func test_opens():
	var b = g.bmarket
	g.ground.st().done = 0
	g.S.erase("bmarket")
	ok(b.left() == 3 and g.ground.hidden_lock().contains("3 more"), "nobody deals with a new pilot")
	_done("haul", true)
	_done("plunder")
	ok(b.left() == 3, "a crime is not a regular mission")
	_done()
	_done("combat")
	ok(b.left() == 1 and not b.st().open, "one to go")
	_done("ground")
	ok(b.st().open and g.ground.hidden_lock() == "", "three regular missions of any kind open it")
	g.S.erase("bmarket")
	g.ground.st().done = 5
	ok(b.left() == 0, "an older save with jobs done has it open")
	g.S.bmarket = {"done": 3, "open": true}

func test_page():
	var ca = g.contracts_app
	g.S.current = 0
	g.ground.st().done = 0
	g.S.erase("bmarket")
	ok(not ca.entries().any(func(e): return str(e.cat) == "backroom"), "a closed Black Market lists nothing")
	g.S.bmarket = {"done": 3, "open": true}
	var es: Array = ca.entries().filter(func(e): return str(e.cat) == "backroom" and not e.active)
	ok(es.size() >= 6, "open, it has its own full page anywhere (%d jobs)" % es.size())
	ok(es.any(func(e): return e.get("gm") is Dictionary and str(e.gm.type) == "rob"), "there is always a robbery on it")
	for p in ["c_onfoot", "c_backroom"]:
		g.ui.open(p)
		ok(not g.ui.body.find_children("*", "Button", true, false).filter(func(x): return x.has_meta("near_sort")).is_empty(), p + ": the same page, filters and all")
	g.ui.close()

func test_crimes():
	var b = g.bmarket
	var r := RandomNumberGenerator.new()
	r.seed = 77
	var sizes := {}
	for k in b.CRIMES:
		for i in range(20):
			var m: Dictionary = b.offer(r, k)
			var whole: bool = bool(m.illegal) and g.ground.TYPES.has(str(m.type)) and float(m.reward) > 0.0 and not "%" in str(m.desc) and str(m.desc).contains(str(m.site))
			if m.has("stash") and str(m.type) != "store":      # a station's store: tests_raid_deck.gd
				sizes[m.haul] = int(sizes.get(m.haul, 0)) + 1
				var band: Array = b.SIZES[m.haul]
				whole = whole and b.units(m) >= int(band[0]) and b.units(m) <= int(band[1]) + 16
			if not whole:
				ok(false, "%s is a whole contract: %s" % [k, str(m)])
	ok(sizes.size() == 3 and int(sizes.load) > int(sizes.huge), "loads are common and a huge stash rare %s" % str(sizes))

func _rob(k := "depot", stash := {"goods:meds": 60}, seed_v := 4242) -> Variant:
	g.S.current = 0
	g.S.bmarket = {"done": 3, "open": true}
	g.S.worlds[0].warships = []
	g.contraband.st().hold = {}
	g.merchant.st().hold = {}
	var c: Dictionary = g.bmarket.CRIMES[k]
	var p := {"foe": str(c.foes[0]), "stash": stash.duplicate(), "mtwist": null, "bonus": null, "dil": null, "crime": k, "theme": c.get("theme", null)}
	if c.get("outlaws", false):
		p.outlaws = true
	return h._board(str(c.type), seed_v, p)

func _laid(room) -> int:
	var n := 0
	for c in room.cargo:
		if c.has("stash") and not c.gone:
			n += int(c.n)
	return n

func _quiet(room):
	room.alarm = false
	for e in room.enemies:
		e.dead = true

func _haul(room, secs := 90.0):
	for i in range(int(secs / 0.1)):
		room.step_bots(0.1)
		if room.hauling() == 0:
			break

func test_unseen():
	var room = _rob()
	if room == null:
		return
	ok(_laid(room) == 60, "the whole stash is laid out (%d)" % _laid(room))
	ok(room.cargo.filter(func(c): return c.has("stash")).size() <= SiteRob.STACKS, "in no more stacks than you can count")
	var reach := true
	for c in room.cargo:
		if c.has("stash") and room.path_to(room.exit_p, c.p + Vector2(0, 12)).size() < 2:
			reach = false
	ok(reach, "your robots can walk to every stack")
	_quiet(room)
	var room_for: int = g.hold.open_room("goods:meds")
	for c in room.cargo.duplicate():
		if c.has("stash") and SiteRob.got(room) < 24:
			room.tag_cargo(c)
			SiteRob.step(room)
			_haul(room)
	ok(int(g.merchant.st().hold.get("meds", 0)) >= mini(24, room_for), "they are in your hold (%d)" % int(g.merchant.st().hold.get("meds", 0)))
	room.check_objective()
	ok(room.objective.done, "with enough aboard the job is done")
	ok(not room.alarm and g.law.max_wanted() == 0, "nobody saw it: no alarm and no wanted level")
	var got: int = SiteRob.got(room)
	ok(int(room.mission.stash["goods:meds"]) == 60 - got, "a second trip finds the rest")

func test_seen():
	var room = _rob()
	if room == null:
		return
	_quiet(room)
	var c: Dictionary = room.cargo.filter(func(x): return x.has("stash"))[0]
	room.tag_cargo(c)
	ok(g.law.max_wanted() == 0, "not seen yet")
	var e: Dictionary = room.enemies[0]
	e.dead = false
	e.state = "fight"
	SiteRob.step(room)
	ok(g.law.max_wanted() == 1 and room.alarm, "a guard who sees you with it raises the alarm: wanted")
	SiteRob.step(room)
	ok(g.law.max_wanted() == 1, "once a job, not once a second")
	# the old illegal jobs follow the same rule
	g.scenes._unmount()
	room = h._board("core", 4242, {"mtwist": null, "bonus": null, "dil": null})
	if room == null:
		return
	_quiet(room)
	room.near = {"kind": "objective"}
	room.interact()
	ok(bool(room.objective.taken) and not room.alarm and g.law.max_wanted() == 0, "a data core lifted unseen is nobody's business")

func test_outlaws():
	var room = _rob("crew_store", {"illicit:starsalt": 30})
	if room == null:
		return
	room.alarm = true
	room.tag_cargo(room.cargo.filter(func(x): return x.has("stash"))[0])
	SiteRob.step(room)
	ok(g.law.max_wanted() == 0, "outlaws don't call the police")

func test_huge():
	var room = _rob("crew_store", {"illicit:starsalt": 500, "illicit:driftmoss": 120})
	if room == null:
		return
	ok(_laid(room) == 620, "a huge stash is all there (%d)" % _laid(room))
	_quiet(room)
	var cap: int = g.contraband.open_room()
	ok(cap >= g.contraband.HOLD and cap == maxi(g.contraband.HOLD, int(g.ship.st.cap)), "contraband fills the ship's hold")
	for i in range(30):
		var c: Dictionary = SiteRob._next(room, room.exit_p)
		if c.is_empty():
			break
		room.tag_cargo(c)
	_haul(room, 400.0)
	ok(g.contraband.count("hold") == cap and g.contraband.open_room() == 0, "you leave with a full hold (%d of %d)" % [g.contraband.count("hold"), cap])
	ok(int(room.mission.stash["illicit:starsalt"]) + int(room.mission.stash.get("illicit:driftmoss", 0)) == 620 - g.contraband.count("hold") - g.contraband.count("hidden") - g.contraband.count("ghost"), "and nothing is lost on the way")
	room.check_objective()
	ok(room.objective.done, "a full hold is a job done")
	g.contraband.st().hold = {}

func test_ring():
	var w = g.watch
	var wi: int = g.universe.station_planet(0)
	var k: Dictionary = w.ring(wi)
	ok(not k.is_empty() and float(k.r) >= w.RING_MIN and w.sats(wi).size() == w.SATS, "a safe station has a ring of satellites")
	ok(w.ring(g.universe.outlaw_wi()).is_empty(), "Gallows Rock has none")
	g.S.worlds[wi].warships = []
	var free := Vector2.INF
	# somewhere in the ring with nobody near
	for i in range(72):
		var p: Vector2 = (k.c as Vector2) + Vector2.from_angle(TAU * i / 72.0) * (float(k.r) - 200.0)
		if g.law.witness(wi, p, "trespass") == "":
			free = p
			break
	ok(free != Vector2.INF, "other crimes in the ring need somebody to see them")
	ok(g.law.witness(wi, free, "assault") != "", "an attack in the ring is always seen (%s)" % g.law.witness(wi, free, "assault"))
	ok(not w.inside(wi, (k.c as Vector2) + Vector2(float(k.r) + 50.0, 0)), "and outside it, it is not the ring that sees you")

func test_cutters():
	var w = g.watch
	var G = g.gates
	var gt := {}
	for si in range(g.db.home_systems):
		for x in G.of_system(si):
			if gt.is_empty() and w.guarded(x) and g.universe.lawful(si) and G.customs_chance(x) < 1.0:
				gt = x
	ok(not gt.is_empty(), "a lawful gate has a customs cutter")
	if gt.is_empty():
		return
	var wi: int = int(gt.wi)
	g.S.current = wi
	var far := 0.0
	var close := INF
	for i in range(80):
		var d: float = (w.cutter(gt, i * 0.5).p as Vector2).distance_to(gt.p)
		far = maxf(far, d)
		close = minf(close, d)
	ok(far > w.BEAT * 0.95 and close < 400.0, "it flies out and back (%d to %d)" % [int(close), int(far)])
	w.arrived(gt)
	ok((w.cutter(gt, w.clock()).p as Vector2).distance_to(gt.p) > w.BEAT * 0.9, "you never come out of a gate on top of it")
	g.contraband.st().hold = {}
	var r0: float = g.contraband.scan_range()
	g.contraband.st().hold = {"starsalt": 300}
	ok(g.contraband.scan_range() > r0 * 1.9, "a big load is scanned from further off")
	g.S.player = w.cutter(gt, w.clock()).p + Vector2(50, 0)
	ok(not g.contraband.scanner_near().is_empty(), "beside the cutter you are scanned")
	g.contraband.st().hold = {}
	g.S.current = 0

func test_market():
	var cb = g.contraband
	ok(cb.PRICE_FLOOR < 0.2, "a flooded market pays next to nothing")
	g.contraband.st().hold = {}
