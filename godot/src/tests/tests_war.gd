extends RefCounted
## Act 2 of the main story (tools/content_act2.py), the war room's contracts
## (careers/war_jobs.gd), the inside of the war bases (stations/warbase_raid.gd)
## and who you go to war with (careers/war_side.gd).

const Raid := preload("res://src/stations/warbase_raid.gd")
const T := 24.0
const HUNT := "the_hunt"

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_war_table, test_supply, test_scout, test_war_bases, test_sabotage, test_unseen, test_hunt, test_hunt_guest, test_decks_reach, test_war_choice, test_mother_lost, test_story_music]

func ok(c: bool, what: String):
	t.ok(c, what)

func _setup():
	t.fresh()
	if g.scenes.in_mode():
		g.scenes.exit({})
	if g.exchange.node != null:
		g.exchange._unmount()
	g.S.contracts.offers.clear()
	g.S.contracts.active.clear()
	for h in [3, 6]:
		if not g.S.hull_owned.has(h):
			g.S.hull_owned.append(h)
	g.S.unlocked = maxi(int(g.S.unlocked), 3)
	g.S.velocity = Vector2.ZERO
	for w in g.S.worlds:
		w.warships = []

func _on(o: Dictionary) -> bool:
	return g.S.contracts.active.has(o)

func _step(secs: float, dt := 0.1):
	for i in range(maxi(1, int(secs / dt))):
		g.jobs.step(int(g.S.current), g.S.player, dt)

func _go(wi: int, p: Vector2):
	g.rocks.ensure(wi)
	g.S.current = wi
	g.S.player = p
	g.S.velocity = Vector2.ZERO

func _take(fac: String, kind: String) -> Dictionary:
	var o: Dictionary = g.wjobs.make(fac, kind)
	ok(not o.is_empty() and float(o.reward.credits) > 0.0 and not "%" in str(o.text), "%s: %s" % [kind, o.get("text", "?")])
	g.S.contracts.offers.append(o)
	ok(g.jobs.lock_text(o) == "" and g.economy.accept(int(o.id)), "%s can be taken" % kind)
	ok(not g.brief.objectives(o).is_empty() and not g.jobs.target(o).is_empty(), "with steps and a marker")
	return o

func _aboard(id: String):
	if g.exchange.node != null:
		g.exchange._unmount()
	var m: Dictionary = g.mothers.by_id(id)
	g.S.current = int(m.wi)
	var o: Dictionary = g.mothers.dock_opts(id)
	o["wi"] = int(m.wi)
	g.exchange._swap(g.exchange.MOTHER, o)
	return g.exchange.node

## Where you can walk from p on a 6 wu lattice.
func _walk(room, p: Vector2) -> Dictionary:
	var a := Vector2i((p / 6.0).round())
	var seen := {a: true}
	var q: Array = [a]
	while not q.is_empty():
		var c: Vector2i = q.pop_back()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if not seen.has(n) and not room.blocked(Vector2(n) * 6.0, 7.0):
				seen[n] = true
				q.append(n)
	return seen

func _near(seen: Dictionary, p: Vector2, r: float) -> bool:
	var c := Vector2i((p / 6.0).round())
	var k := ceili(r / 6.0)
	for y in range(-k, k + 1):
		for x in range(-k, k + 1):
			if Vector2(x, y).length() * 6.0 < r and seen.has(c + Vector2i(x, y)):
				return true
	return false

# ------------------------------------------------------------- in space

func test_war_table():
	_setup()
	for f in ["concord", "rust", "vharr"]:
		var of: Array = g.wjobs.offers(f)
		ok(of.size() == 3, "%s posts three contracts on its war table (%d)" % [f, of.size()])
		for o in of:
			ok(str(o.foe) != f and g.factions.is_ai(str(o.foe)), "%s: against the %s" % [o.cname, o.foe])
	ok(not g.wjobs.offers("concord").any(func(o): return str(o.foe) == "rust"), "the Concord and the Clans leave each other alone")

func test_supply():
	_setup()
	var o := _take("concord", "supply")
	var wi := int(o.planet)
	_go(wi, g.wjobs.site(o) + Vector2(60, 0))
	g.S.velocity = Vector2(500, 0)
	_step(1.0)
	ok(float(o.t) == 0.0, "you have to stop to load")
	g.S.velocity = Vector2.ZERO
	_step(g.wjobs.LOAD_T + 0.3)
	ok(bool(o.loaded), "the shells come aboard")
	var m: Vector2 = g.wjobs.mouth(o)
	var a: Vector2 = g.S.player
	for i in range(20):
		g.S.player = a.lerp(m, i / 20.0)
		_step(0.2)
	ok(int(o.wave) == int(o.waves) and g.wjobs.ships(o).size() >= 4, "raiders jump you on the way in (%d waves, %d ships)" % [o.wave, g.wjobs.ships(o).size()])
	ok(str(g.jobs.target(o).label).begins_with("DOCK"), "the marker is on the harbour")
	g.wjobs.docked("ship:rust")
	ok(_on(o), "the wrong harbour does not count")
	g.wjobs.docked(str(o.mother))
	ok(not _on(o) and g.wjobs.ships(o).is_empty(), "docking delivers them")
	ok(not g.wjobs.offers("concord").any(func(x): return str(x.kind) == "supply"), "she doesn't need more straight away")
	# lost
	_setup()
	o = _take("rust", "supply")
	_go(int(o.planet), g.wjobs.site(o))
	_step(g.wjobs.LOAD_T + 0.3)
	g.wjobs.on_ship_lost()
	ok(not _on(o), "lose the ship and the shells go with it")

func test_scout():
	_setup()
	var o := _take("concord", "scout")
	var id := str(o.quarry)
	ok(o.cands.size() == 3 and g.wjobs.hidden(id) and not g.mothers.known_in(int(g.mothers.by_id(id).si)), "three places she may be, and the map won't say which")
	for i in range(4):
		if str(o.phase) != "search":
			break
		var x: Dictionary = o.cands.filter(func(c): return str(c.st) == "?")[0]
		var wi: int = g.universe.station_planet(int(x.si))
		_go(wi, g.mothers.pos(wi, "ship") + Vector2(0, 700))
		_step(0.3)
		ok(str(x.st) != "?", "%s: %s" % [g.db.systems[int(x.si)].name, x.st])
	ok(str(o.phase) == "scan" and o.spots.size() == 3 and not g.wjobs.hidden(id), "found")
	for sp in o.spots:
		g.S.player = sp.p
		_step(g.wjobs.SCAN_T + 0.3)
		ok(bool(sp.done), "scanned from one side")
	ok(str(o.phase) == "run" and g.wjobs.spying(id) and _on(o), "she has seen you")
	ok(g.wjobs.ships(o).size() > 0, "and sends fighters")
	g.S.player = g.S.player + Vector2(0, 9000)
	_step(0.3)
	ok(not _on(o), "out of her sky and it is done")

# ---------------------------------------------------------- in a war base

func _raid(fac: String, job: String):
	_setup()
	var o: Dictionary
	if job == "sabotage":
		o = g.wjobs.make("concord" if fac != "concord" else "vharr", "warbase")
		if str(o.mother) != "base:" + fac:
			o.mother = "base:" + fac
			o.mname = str(g.mothers.by_id("base:" + fac).name)
			o.planet = int(g.mothers.by_id("base:" + fac).wi)
		g.S.contracts.active.append(o)
		g.ground.st().active = g.wjobs.contract(o, job, [])
	else:
		o = {"id": 77, "kind": "warbase", "mother": "base:" + fac, "mname": "The base", "cname": "Listen", "text": "Listen", "tier": 1, "planet": int(g.mothers.by_id("base:" + fac).wi), "faction": "concord", "foe": fac, "story": "none"}
		g.ground.st().active = g.wjobs.contract(o, job, ["a", "b", "c"])
	g.S.current = int(o.planet)
	g.ground.board()
	return g.scenes.mode_node if g.scenes.in_mode() else null

func _tick(sc, secs: float):
	for i in range(maxi(1, int(secs * 30.0))):
		if not is_instance_valid(sc) or sc.leaving:
			return
		sc.step(1.0 / 30.0) if sc.has_method("step") else sc._process(1.0 / 30.0)

func test_war_bases():
	for f in ["vharr", "concord", "rust"]:
		for job in ["sabotage", "listen"]:
			var sc = _raid(f, job)
			ok(sc != null and sc.goals.size() == 3, "%s: inside to %s" % [f, job])
			if sc == null:
				continue
			var seen := _walk(sc, sc.player.p)
			for q in sc.goals:
				ok(_near(seen, q.p, Raid.USE_R - 6.0), "%s: you can walk to %s" % [f, q.name])
			ok(_near(seen, sc.exit_p, 20.0) and not sc.blocked(sc.from, 7.0) and _near(seen, sc.from, 20.0), "%s: and to the way out and the harbour" % f)
			var bad: Array = sc.enemies.filter(func(e): return not _near(seen, e.p, 14.0))
			ok(sc.enemies.size() >= 8 and bad.is_empty(), "%s: %d soldiers, %d walled in" % [f, sc.enemies.size(), bad.size()])
			var miss := {}
			for p in sc.props:
				if not sc.vox.has_sprite(str(p[0])):
					miss[str(p[0])] = true
			ok(miss.is_empty(), "%s: every piece has its model %s" % [f, str(miss.keys())])
			var hi := 0.0
			for q in sc.tiles:
				hi = maxf(hi, sc.floor_rise((Vector2(q) + Vector2(0.5, 0.5)) * T))
			ok(hi > 20.0, "%s: its decks stand at different heights (%d)" % [f, hi])
	_setup()

func test_sabotage():
	var sc = _raid("vharr", "sabotage")
	if sc == null:
		return
	sc.enemies.clear()
	for q in sc.goals:
		sc.player.p = q.p + Vector2(0, 14)
		sc.player.moving = false
		sc.update_near()
		ok(sc.near is Dictionary and str(sc.near.kind) == "warbase", "you can set a charge on %s (%s)" % [q.name, sc.prompt])
		sc.interact()
		for i in range(40):
			sc.player.moving = false
			sc.player.since_hit = 9.0
			sc.step_mission(0.1)
		ok(bool(q.done), "and it takes")
		sc.enemies.clear()
	ok(sc.objective.done and sc.alarm and sc.fuse > 60.0, "the last one starts the clock and the alarm")
	sc._step_alarm(6.0)
	ok(sc.enemies.size() > 0, "squads come in from the harbour")
	var o: Dictionary = g.S.contracts.active[0]
	sc.leave()
	for i in range(200):
		if not g.scenes.in_mode():
			break
		sc._process(0.05) if is_instance_valid(sc) else null
	ok(not _on(o) and g.wjobs.quiet("base:vharr"), "out in time, its guns are quiet")
	ok(g.ground.active().is_empty(), "and the contract is paid")
	# too slow
	sc = _raid("rust", "sabotage")
	for q in sc.goals:
		sc._finish(q)
	sc.enemies.clear()
	sc.fuse = 0.05
	sc._step_fuse(0.1)
	ok(sc.dead, "too slow and it takes you with it")
	_setup()

func test_unseen():
	var sc = _raid("concord", "listen")
	var e: Dictionary = sc.enemies[0]
	sc.enemies = [e]
	sc.t = 20.0
	e.p = sc.player.p + Vector2(0, -90)
	e.state = "patrol"
	e.face = -PI * 0.5
	ok(not sc.visible_to(e), "behind its back you are not seen")
	e.face = PI * 0.5
	ok(sc.visible_to(e) and not sc.sees(e), "in front of it you are, but it needs a moment")
	for i in range(60):
		e.face = PI * 0.5
		sc.step_enemy(e, 1.0 / 30.0)
	ok(str(e.state) == "fight", "look too long and it knows")
	ok(not sc.alarm, "one guard is not the whole base")
	sc._step_alarm(Raid.CALL + 0.1)
	ok(sc.alarm and sc.squads > 0, "give it time and it calls the rest")
	_setup()

# -------------------------------------------------------------- the story

func _offers() -> Array:
	return g.S.contracts.offers.filter(func(o): return str(o.get("story", "")) == HUNT)

func _open(flags := []):
	_setup()
	g.story.rec("dead_air").closed = true
	for f in flags:
		g.story.st().flags[f] = true
	g.story.rec(HUNT).opened = true
	g.story.sync()

## Skip to a mission: the first one's offer, posted when the chapter opened, goes.
func _at_step(i: int):
	g.S.contracts.offers = g.S.contracts.offers.filter(func(o): return str(o.get("story", "")) != HUNT)
	g.story.rec(HUNT).step = i

func _next(i: int) -> Dictionary:
	g.story.sync()
	var of := _offers()
	ok(of.size() == 1, "The Hunt posts mission %d" % i)
	if of.is_empty():
		return {}
	var o: Dictionary = of[0]
	ok(not "%" in str(o.text) and g.jobs.lock_text(o) == "" and g.economy.accept(int(o.id)), "%s: %s" % [o.cname, o.text])
	ok(not g.jobs.target(o).is_empty() and not g.brief.objectives(o).is_empty(), "with a marker and steps")
	return o

func _decide(i: int):
	var q: Dictionary = g.story.pending(HUNT)
	ok(not q.is_empty(), "a decision waits")
	if q.is_empty():
		return
	var opt: Dictionary = q.options[i]
	var before := {}
	for f in opt.get("stand", {}):
		before[f] = g.factions.standing(f) if g.factions.is_ai(f) else g.orgs.value(f)
	ok(g.story.choose(HUNT, i), "%s: %s" % [q.who, opt.label])
	for f in before:
		var now: float = g.factions.standing(f) if g.factions.is_ai(f) else g.orgs.value(f)
		ok(signf(now - before[f]) == signf(float(opt.stand[f])), "%s moves %s" % [opt.label, f])

func _round(id: String, picks: Array):
	var room = _aboard(id)
	room.step(0.05) if room.has_method("step") else room._process(0.05)
	var n := 0
	for i in range(5):
		var open: Array = g.story.stops_aboard(id).filter(func(x): return bool(x.open))
		if open.is_empty():
			break
		g.story.use_stop(id, str(open[0].key))
		if not g.story.pending(HUNT).is_empty() and int(g.story.pending(HUNT).step) >= 100:
			ok(str(g.story.pending(HUNT).note) != "", str(g.story.pending(HUNT).note))
			g.story.choose(HUNT, int(picks[n]))
		n += 1
	g.exchange._unmount()

func _play(b: int, war: int):
	_open(["fall_shared"] if b == 0 else ["fall_claimed"])
	var o := _next(1)
	ok(str(o.mother) == "ship:concord", "it happens at the Steadfast Accord")
	_go(int(o.planet), g.wjobs.site(o))
	_step(g.wjobs.LOAD_T + 0.3)
	g.wjobs.docked("ship:concord")
	o = _next(2)
	_round("ship:concord", [])
	ok(not _on(o), "envoy and admiral heard")
	_decide(b)
	o = _next(3)
	_round("ship:rust", [b, b, b])
	ok(not _on(o) and g.story.flag("clans_pledged" if b == 0 else "clans_wait"), "the moot %s" % ("pledges its guns" if b == 0 else "says wait"))
	o = _next(4)
	ok(str(o.kind) == "land" and preload("res://src/planets/giants/giants.gd").on(g.ground.active()), "a landing at the desert relay")
	g.ground.active().hunt.way = "led" if b == 0 else "slain"
	g.ground.complete("test")
	ok(not _on(o) and g.story.flag("worm_led" if b == 0 else "worm_slain"), "the relay is silent")
	o = _next(5)
	ok(int(o.escorts) == (1 if b == 0 else 3), "%d hunters fly with their leader" % int(o.escorts))
	_go(int(o.planet), (o.site as Vector2) + Vector2(3000, 0))
	_step(0.2)
	var s: Dictionary = g.jobs.target_ship(o)
	ok(not s.is_empty(), "the pack is there")
	g.story._beats()
	ok(int(o.get("beat", 0)) == 1, "and Talbot has something to say about it")
	g.combat.hit(int(o.planet), s, 999999.0)
	g.jobs.on_kill(s)
	_step(0.2)
	ok(not _on(o), "the pack is broken")
	_decide(b)
	o = _next(6)
	if b == 0:
		ok(str(o.kind) == "talk" and g.story.guest("base:vharr"), "a guest walks in by the front door")
		_round("base:vharr", [])
	else:
		ok(str(o.kind) == "warbase" and str(g.ground.active().type) == "listen", "or by the drains")
		g.ground.complete("test")
	ok(not _on(o), "you know where the Broodcrown goes")
	_decide(b)
	var q: Dictionary = g.story.pending(HUNT)
	ok(int(q.get("step", 0)) == -1 and q.options.size() == 3, "three wars to choose from")
	var f := str(q.options[war].war)
	ok(g.war.terms(f, q.options[war].stand).size() >= 4, "each says what it costs and who comes")
	ok(g.story.choose(HUNT, war) and g.war.at_war(f), "at war with the %s" % f)
	ok(g.factions.standing(f) <= -50.0 and bool(g.story.rec(HUNT).closed), "hostile, and the act is over")

func test_hunt():
	_play(1, 0)
	ok(float(g.story.rec(HUNT).get("ask", -1)) < 0, "nothing left open")

func test_hunt_guest():
	_play(0, 1)

func test_decks_reach():
	# everyone a story sends you to can be reached on foot
	_open()
	for x in [["ship:concord", 1, []], ["ship:rust", 2, []], ["base:vharr", 5, ["hunt_guest"]]]:
		_open(x[2])
		_at_step(x[1])
		g.story.sync()
		g.economy.accept(int(_offers()[0].id))
		var room = _aboard(x[0])
		ok(not g.story.stops_aboard(x[0]).is_empty(), "%s: there are people to see" % x[0])
		for sp in g.story.stops_aboard(x[0]):
			if int(sp.fl) != room.fl:
				room.ride(int(sp.fl))
			var p: Vector2 = room.at(int(sp.fl), float(sp.x), float(sp.y))
			if str(sp.look[0]) == "none" and room.admiral != Vector2.INF:
				p = room.admiral
			ok(_near(_walk(room, room.player.p), p, 36.0), "%s: you can walk up to %s" % [x[0], sp.name])
		g.exchange._unmount()
	_setup()

func test_war_choice():
	_setup()
	ok(g.war.foe() == "", "you start as nobody's enemy")
	g.S.standing["concord"] = 40.0
	g.war.declare("vharr")
	var o := {"id": 5, "kind": "jumpers", "faction": "prospectors", "foe": "vharr", "tier": 2, "planet": 0}
	ok(g.war.helpers(o).has("concord") and not g.war.helpers(o).has("rust"), "those who trust you come")
	ok(g.war.pay(o) > 1.0 and g.jobs.helpers(o).any(func(h): return str(h[0]) == "concord"), "and jobs against them pay more")
	g.factions.change("vharr", 80.0, "test")
	g.war.step(0.1)
	ok(g.factions.standing("vharr") <= -50.0, "no favour buys you out of it")
	g.S.credits = 1000.0
	ok(not g.war.truce(), "a truce costs money")
	g.S.credits = 90000.0
	g.story.rec(HUNT).closed = true
	g.story.rec(HUNT).opened = true
	g.story.rec(HUNT).step = 6
	ok(g.war.truce() and g.war.foe() == "" and g.factions.standing("vharr") > -50.0, "and ends it")
	ok(int(g.story.pending(HUNT).get("step", 0)) == -1, "the choice is open again")
	_setup()

func test_mother_lost():
	_open()
	var o := _next(1)
	var m: Dictionary = g.mothers.by_id("ship:concord")
	o.planet = (int(m.wi) + 1) % g.db.planets.size()
	g.story.follow()
	ok(int(o.planet) == int(m.wi), "the job follows her when she jumps")
	g.mothers.destroyed("concord", int(m.wi), "vharr") if g.mothers.has_method("destroyed") else null
	_setup()

## The pieces written for The Hunt play where they should (core/score.gd STORY).
func test_story_music():
	var sc = g.audio.score
	for k in sc.STORY:
		var st: AudioStreamSynchronized = sc.theme_player(k).stream
		for i in range(st.stream_count):
			ok(is_equal_approx(st.get_sync_stream(i).get_length(), st.get_length()), "%s: part %d is as long as the rest" % [k, i + 1])
	ok(absf(sc.length("escape") - Raid.FUSE) < 0.1, "the escape music lasts as long as the charges burn")
	for x in [["ship:concord", 1, [], "song"], ["ship:rust", 2, [], "moot"], ["base:vharr", 5, ["hunt_guest"], "brood"]]:
		_open(x[2])
		_at_step(x[1])
		g.story.sync()
		_aboard(x[0])
		ok(sc.place_theme() == str(x[0]).get_slice(":", 1), "%s: her own theme on an ordinary visit" % x[0])
		g.exchange._unmount()
		g.economy.accept(int(_offers()[0].id))
		_aboard(x[0])
		ok(sc.place_theme() == str(x[3]), "%s: %s on the story's visit" % [x[0], x[3]])
		g.exchange._unmount()
	# shells to the Accord, then the hunters
	_open()
	var o := _next(1)
	_go(int(o.planet), g.wjobs.site(o))
	_step(g.wjobs.LOAD_T + 0.3)
	var r: Dictionary = g.wjobs._raider(o, int(o.planet), "fighter", g.S.player + Vector2(200, 0))
	ok(sc.read() == {"heat": 3.0, "foe": "concord"}, "the Concord's theme at full force on the shell run (%s)" % str(sc.read()))
	g.S.worlds[int(o.planet)].warships = []
	_open()
	_at_step(4)
	g.story.sync()
	o = _next(5)
	_go(int(o.planet), (o.site as Vector2) + Vector2(3000, 0))
	_step(0.2)
	var s: Dictionary = g.jobs.target_ship(o)
	g.S.player = (s.p as Vector2) + Vector2(150, 0)
	s.aggro = true
	ok(sc.read() == {"heat": 3.0, "foe": "hunters"}, "the song is trapped in the hunters' music (%s)" % str(sc.read()))
	g.S.worlds[int(o.planet)].warships = []
	# inside a war base
	_setup()
	var room = _raid("vharr", "sabotage")
	ok(sc.place_theme() == "brood" and float(sc.on_foot(room).heat) == 0.0, "a heartbeat while they don't know you are there")
	room.alarm = true
	ok(sc.on_foot(room) == {"heat": 2.0, "foe": "brood"}, "it wakes with the alarm")
	room.fuse = 60.0
	ok(sc.on_foot(room) == {"heat": 3.0, "foe": "escape"}, "and the charges bring the escape")
	g.scenes.exit({})
	_setup()
	sc.reset()
