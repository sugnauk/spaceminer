extends RefCounted
## The side stories (content_side_stories.py) and the kinds of job that came
## with them (careers/side_jobs.gd, planets/survey.gd): every chain is played
## down both branches with the real ships, sites and decisions, and each new
## kind is flown to the end and failed.

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_patrol, test_plunder, test_satellites, test_board_offers, test_friends, test_side_chains, test_side_dead, test_side_sites, test_survey_offer]

func ok(c: bool, what: String):
	t.ok(c, what)

func _setup():
	t.fresh()
	if g.get("scenes") != null and g.scenes.in_mode():
		g.scenes.exit({})
	g.S.contracts.offers.clear()
	g.S.contracts.active.clear()
	for h in [3, 6]:
		if not g.S.hull_owned.has(h):
			g.S.hull_owned.append(h)
	g.S.velocity = Vector2.ZERO
	for w in g.S.worlds:
		w.warships = []

var _n := 0
func _job(kind: String, tier := 0) -> Dictionary:
	_n += 1
	var o := {"id": 8800 + _n, "faction": "lantern" if kind == "plunder" else "concord", "kind": kind, "res": -1, "n": 0, "planet": -1, "sector": -1, "key": "", "tier": tier}
	var r := {"credits": 0.0, "items": {}, "rep": 20.0}
	ok(g.jobs.make(o, r, 0), "a %s job can be made" % kind)
	o.reward = r
	g.S.contracts.offers.append(o)
	ok(g.economy.accept(int(o.id)), "and taken")
	_go(o)
	return o

func _go(o: Dictionary):
	g.rocks.ensure(int(o.planet))
	g.S.current = int(o.planet)
	g.S.player = (o.site as Vector2) + Vector2(3000, 0)
	g.S.velocity = Vector2.ZERO
	_step(0.1)

func _step(secs: float, dt := 0.1):
	for i in range(maxi(1, int(secs / dt))):
		g.jobs.step(int(g.S.current), g.S.player, dt)

func _on(o: Dictionary) -> bool:
	return g.S.contracts.active.has(o)

func _ship(o: Dictionary, sp: Dictionary) -> Dictionary:
	return g.combat.find(g.S.worlds[int(o.planet)], int(sp.get("ship", -1)))

# -------------------------------------------------------------- the new jobs

func test_patrol():
	_setup()
	var o := _job("patrol")
	ok(g.galaxy.sovereign(g.db.system_of(int(o.planet))) == "concord", "the police patrol Concord space")
	ok(o.spots.size() == int(o.n) and g.jobs.help_ships(o).size() == 2, "the suspects are out there and two police ships fly with you")
	ok(g.jobs.help_ships(o).all(func(s): return ResourceLoader.exists("res://assets/voxel/%s.json" % s.model)), "in police ships")
	var first: Dictionary = o.spots[0]
	var s := _ship(o, first)
	ok(not g.combat.foe_of_player(s), "an unproven suspect is not fair game")
	g.S.player = s.p + Vector2(120, 0)
	g.S.velocity = Vector2(900, 0)
	_step(5.0)
	ok(float(first.t) == 0.0, "flying past at speed reads nothing")
	g.S.velocity = Vector2.ZERO
	_step(5.0)
	ok(str(first.st) == "clean" and _on(o), "the first ship is honest and flies on")
	var bad: Dictionary = o.spots.filter(func(x): return x.bad)[0]
	s = _ship(o, bad)
	g.S.player = s.p + Vector2(120, 0)
	_step(5.0)
	ok(str(bad.st) == "run" and g.combat.foe_of_player(s), "a smuggler runs, and then it is")
	ok(g.sjobs.ships(o).any(func(x): return str(x.get("crew", "")) == "pirate"), "with guns")
	ok(str(g.jobs.target(o).label) == "SMUGGLER RUNNING", "the marker goes with it")
	g.combat.hit(int(o.planet), s, 99999.0)
	ok(s.get("disabled", false) and g.boarding.boardable(s), "it is crippled, never blown up, and can be boarded")
	_step(0.2)
	ok(int(o.got) == 1, "that is an arrest")
	for sp in o.spots:
		if str(sp.st) == "wait":
			var x := _ship(o, sp)
			g.S.player = x.p + Vector2(100, 0)
			_step(5.0)
			if str(sp.st) == "run":
				_step(g.sjobs.RUN_T + 1.0)
	ok(not _on(o) and g.mlog.count("space:patrol", "done") == 1, "every ship read finishes it")
	ok(g.S.worlds[int(o.planet)].warships.all(func(x): return not x.has("sjob") and not x.has("ally_job")), "and everyone goes home but the hulk")
	# all of them get away
	_setup()
	o = _job("patrol")
	for sp in o.spots:
		var x := _ship(o, sp)
		g.S.player = x.p + Vector2(100, 0)
		_step(5.0)
		if str(sp.st) == "run":
			_step(g.sjobs.RUN_T + 1.0)
	ok(not _on(o) and g.mlog.count("space:patrol", "failed") >= 1, "letting every smuggler go fails it")

func test_plunder():
	_setup()
	var o := _job("plunder", 1)
	ok(o.spots.size() == int(o.n) and g.jobs.help_ships(o).size() == 2, "the convoy is there, and two pirates are with you")
	var p0: Vector2 = o.spots[0].p
	_step(1.0)
	ok(p0.distance_to(o.spots[0].p) < 1.0, "it waits until you are near")
	g.S.player = (o.spots[0].p as Vector2) + Vector2(900, 0)
	_step(2.0)
	ok(p0.distance_to(o.spots[0].p) > 5.0 and not o.get("spotted", false), "then it makes for its jump point")
	g.S.player = (o.spots[0].p as Vector2) + Vector2(300, 0)
	_step(0.3)
	ok(o.get("spotted", false) and g.sjobs.ships(o).any(func(x): return str(x.get("crew", "")) == "police" and x.aggro), "the police escort turns on you")
	var w0: float = g.orgs.value("lantern")
	for i in range(int(o.need)):
		var s := _ship(o, o.spots[i])
		g.combat.hit(int(o.planet), s, 99999.0)
		ok(s.get("disabled", false) and not g.haul.ship_items(s).is_empty(), "a freighter is stopped with its cargo aboard")
		_step(0.1)
	ok(not _on(o) and g.mlog.count("space:plunder", "done") == 1, "enough of them finishes it")
	ok(o.get("charged", false) and g.orgs.value("lantern") > w0, "it is one crime, and Gallows Rock thinks more of you")
	_setup()
	o = _job("plunder", 0)
	g.S.player = (o.spots[0].p as Vector2) + Vector2(900, 0)
	for i in range(300):
		if not _on(o):
			break
		g.S.player = (o.spots.filter(func(x): return str(x.st) == "wait")[0].p as Vector2) + Vector2(900, 0)
		_step(1.0)
	ok(not _on(o) and g.mlog.count("space:plunder", "failed") >= 1, "a convoy that jumps out fails it")

func test_satellites():
	_setup()
	var o := _job("repair", 1)
	var wi := int(o.planet)
	for sp in o.spots:
		ok(g.vworld == null or ResourceLoader.exists("res://assets/voxel/vx_junk_sat_%s.json" % sp.k), "a dead %s satellite has its model" % sp.k)
	var sp: Dictionary = o.spots[0]
	g.S.player = sp.p + Vector2(40, 0)
	_step(g.sjobs.FIX_T * 0.5)
	ok(bool(sp.wave) and g.sjobs.ships(o).size() > 0, "scavengers come for it")
	for s in g.sjobs.ships(o):
		s.p = sp.p + Vector2(200, 0)
	var at: float = sp.t
	_step(2.0)
	ok(is_equal_approx(at, sp.t) and o.jam, "nothing gets mended while they are close")
	for x in o.spots:
		g.S.player = x.p + Vector2(40, 0)
		for i in range(60):
			for s in g.sjobs.ships(o):
				g.S.worlds[wi].warships.erase(s)
			_step(0.5)
			if str(x.st) == "done":
				break
	ok(not _on(o) and g.mlog.count("space:repair", "done") == 1, "mending them all finishes it")
	ok((g.sjobs.st().lit.get(str(wi), []) as Array).size() == int(o.n), "and they stay lit for good")
	_setup()
	o = _job("satheft", 1)
	var guards: Array = g.sjobs.ships(o)
	ok(guards.size() >= 2 and guards.all(func(x): return x.watch), "a patrol circles working satellites")
	var a0: Vector2 = guards[0].p
	_step(3.0)
	ok(a0.distance_to(guards[0].p) > 10.0 and not o.get("spotted", false), "round and round")
	for s in guards:
		s.home = s.home + Vector2(4000, 0)
		s.p = s.home
	g.S.player = o.spots[0].p + Vector2(40, 0)
	_step(g.sjobs.STRIP_T + 0.5)
	ok(str(o.spots[0].st) == "done" and not o.get("spotted", false) and o.get("charged", false), "in the gap you strip one unseen, and it is still a crime")
	guards[0].p = g.S.player + Vector2(90, 0)
	guards[0].home = g.S.player
	_step(0.2)
	ok(o.get("spotted", false) and guards.all(func(x): return x.aggro), "too close and they all come for you")
	g.S.player = o.spots[1].p + Vector2(40, 0)
	_step(g.sjobs.STRIP_T + 0.5)
	ok(not _on(o), "you can still finish under fire")

func test_board_offers():
	_setup()
	var seen := {}
	for i in range(900):
		var o: Dictionary = g.economy.make_contract()
		if g.sjobs.mine(o):
			seen[str(o.kind)] = o
	ok(seen.has("patrol") and seen.has("repair"), "ride alongs and satellite repairs post on the board (%s)" % str(seen.keys()))
	for k in seen:
		var o: Dictionary = seen[k]
		ok(float(o.reward.credits) > 0.0 and not g.brief.objectives(o).is_empty(), "%s: pay, a briefing and steps" % o.text)
	var o2 := {"id": 9001, "faction": "lantern", "kind": "plunder", "res": -1, "n": 0, "planet": -1, "sector": -1, "key": "", "tier": 0}
	ok(g.jobs.make(o2, {"credits": 0.0, "items": {}, "rep": 1.0}, 0) and g.economy.poster_name(o2) == g.orgs.name_of("lantern"), "Gallows Rock posts in its own name (%s)" % g.economy.poster_name(o2))
	ok(g.reputation.rival_of(o2) == "concord", "against the Concord")

func test_friends():
	_setup()
	g.S.standing["concord"] = 0.0
	var o := {"id": 1, "kind": "jumpers", "faction": "concord", "org": "customs", "foe": "pirates", "tier": 1, "planet": 0}
	ok(g.jobs.helpers(o).is_empty() and g.jobs.grudge(o) == 0, "nobody knows you yet")
	g.orgs.change("customs", 320.0, "test")
	ok(g.jobs.helpers(o) == [["customs", 2]] and g.jobs.odds_text(o).contains("The police send 2 ships"), "the police send ships to a trusted deputy: %s" % g.jobs.odds_text(o))
	g.orgs.change("lantern", -150.0, "test")
	ok(g.jobs.grudge(o) == 1 and g.jobs.odds_text(o).contains("grudge"), "and the pirates bring one more for an enemy")
	g.story.st().allies["marr"] = true
	g.S.standing["concord"] = 60.0
	var n := 0
	for h in g.jobs.helpers(o):
		n += int(h[1])
	ok(str(g.jobs.helpers(o)[0][0]) == "marr" and n == g.jobs.HELP_MAX, "friends come first and never more than %d ships" % g.jobs.HELP_MAX)
	ok(not g.jobs.helpers({"id": 2, "kind": "jumpers", "faction": "prospectors", "foe": "hunter", "tier": 2, "planet": 0}).any(func(h): return str(h[0]) == "marr"), "Marr does not fly against herself")

# ------------------------------------------------------------- the stories

func _offers(k: String) -> Array:
	return g.S.contracts.offers.filter(func(o): return str(o.get("story", "")) == k)

## Finish one story job the way it is finished in play. cap: how a boarding ends.
func _finish(o: Dictionary, cap := "surrendered"):
	var sy = g.story
	match str(o.kind):
		"land", "aboard":
			var m: Dictionary = g.ground.active()
			ok(int(m.get("story_job", -1)) == int(o.id), "%s: its contract is in your on-foot slot" % o.cname)
			ok(not g.jobs.target(o).is_empty() and not g.brief.objectives(o).is_empty(), "with a marker and steps")
			g.ground.complete("test")
		"jumpers":
			_go(o)
			var s: Dictionary = g.jobs.target_ship(o)
			ok(not s.is_empty(), "%s: they are out there" % o.cname)
			if s.is_empty():
				g.economy.complete(o)
				return
			g.combat.hit(int(o.planet), s, 999999.0)
			if o.get("board", false):
				ok(g.boarding.boardable(s) and str(s.captain) == str(o.target), "%s: %s's ship can be boarded" % [o.cname, s.captain])
				var m: Dictionary = g.boarding.mission_for(s)
				ok(ResourceLoader.exists("res://assets/voxel/%s.json" % m.model) and (str(o.get("crew", "")) != "police" or (m.foe == "guard" and not m.outlaw)), "aboard the %s" % m.model)
				sy.on_boarded(s, cap)
			else:
				g.jobs.on_kill(s)
				if _on(o):
					_step(0.1)
		"salvage":
			_go(o)
			g.economy.complete(o)
		_:
			_go(o)
			ok(o.get("spawned", false) and not g.jobs.target(o).is_empty(), "%s: it is set up" % o.cname)
			g.economy.complete(o)
	ok(not _on(o), "%s: done" % o.cname)

## Play chain k to the end, taking option b of every decision.
func _play(k: String, b: int, cap := "surrendered"):
	var sy = g.story
	var d: Dictionary = sy.def(k)
	_setup()
	g.S.unlocked = maxi(int(g.S.unlocked), 3)
	sy.sync()
	if k != "deputy":
		ok(_offers(k).is_empty() and sy.lock_text(k) != "", "%s waits: %s" % [d.name, sy.lock_text(k)])
	var r: Dictionary = sy.rec(k)
	r.opened = true
	for i in range(sy.steps(k).size()):
		sy.sync()
		var of := _offers(k)
		ok(of.size() == 1, "%s posts step %d" % [d.name, i + 1])
		if of.is_empty():
			return
		var o: Dictionary = of[0]
		ok(not "%" in str(o.text) and g.jobs.lock_text(o) == "" and g.contracts_app != null, "%s: %s" % [o.cname, o.text])
		ok(float(o.reward.credits) > 0.0 and g.economy.poster_name(o) != "", "it pays")
		var helped := str(r.get("help", ""))
		if helped != "" and str(o.kind) in g.jobs.HELP_KINDS:
			ok(g.jobs.helpers(o).any(func(h): return str(h[0]) == helped), "%s flies with you, as promised" % helped)
		g.economy.accept(int(o.id))
		_finish(o, cap)
		var q: Dictionary = sy.pending(k)
		if not q.is_empty() and int(q.step) >= 0:
			var opt: Dictionary = q.options[b]
			ok(sy.effects(opt).size() > 0 and str(q.who) != "" and str(q.line) != "", "%s asks: %s" % [q.who, opt.label])
			var before := {}
			for f in opt.stand:
				before[f] = g.factions.standing(f) if g.factions.is_ai(f) else g.orgs.value(f)
			ok(sy.choose(k, b), "and is answered")
			for f in opt.stand:
				var now: float = g.factions.standing(f) if g.factions.is_ai(f) else g.orgs.value(f)
				ok(signf(now - before[f]) == signf(float(opt.stand[f])), "%s moves %s" % [opt.label, f])
			ok(sy.flag(str(opt.flag)), "and is remembered as %s" % opt.flag)
	if d.has("ending"):
		if cap == "dead":
			ok(bool(r.closed) and sy.pending(k).is_empty() and sy.flag(str(d.ending.other.flag)), "with the captain dead there is nothing to decide")
			return
		ok(int(sy.pending(k).get("step", 0)) == -1 and sy.choose(k, b), "%s ends on a decision" % d.name)
	else:
		sy.sync()
		var of := _offers(k)
		ok(of.size() == 2 and of.all(func(o): return " · " in g.story.card_desc(o)), "%s: two ways to end it, and what each moves" % d.name)
		var o: Dictionary = of.filter(func(x): return int(x.branch) == b)[0]
		ok(g.jobs.lock_text(o) == "" and not "%" in str(o.text), "%s: %s" % [o.cname, o.text])
		g.economy.accept(int(o.id))
		ok(_offers(k).is_empty(), "taking one ends the other")
		_finish(o, cap)
	var f: Dictionary = d.finale[b]
	if cap == "dead" and f.has("dead"):
		f = f.dead
	ok(bool(r.closed) and sy.flag(str(f.flag)), "%s closes: %s" % [d.name, f.result])
	for a in f.get("ally", {}):
		ok(bool(sy.st().allies.get(a, false)) == bool(f.ally[a]), "%s %s" % [a, "is with you now" if f.ally[a] else "is not"])
	ok(sy.rows().filter(func(x): return x.key == k)[0].line == str(f.result), "and the People page says so")
	ok(_offers(k).is_empty() and g.ground.active().is_empty(), "nothing is left behind")

const CHAINS := ["deputy", "black_flag", "headhunter", "white_ravager", "clean_skies", "higher_ground"]

func test_side_chains():
	for k in CHAINS:
		for b in [0, 1]:
			_play(k, b)
			t.fresh()
	# what lasts
	_setup()
	g.story.st().flags["network_up"] = true
	ok(g.junk.seen({"id": "nowhere"}), "with the network up, debris fields chart themselves")
	g.story.st().flags["marr_beaten"] = true
	g.people.st().hunt.t = 0.0
	g.people._hunt(1.0)
	ok(float(g.people.st().hunt.t) <= 0.0, "a beaten Marr leaves your warrants alone")
	t.fresh()

func test_side_dead():
	_play("deputy", 0, "dead")
	_play("black_flag", 0, "dead")
	var was: String = g.people.name_of("marr")
	_play("headhunter", 0, "dead")
	ok(g.people.name_of("marr") != was, "somebody takes up Marr's warrants: %s" % g.people.name_of("marr"))
	t.fresh()

# ------------------------------------------------------------- the landings

func _tick(sc, secs: float):
	for i in range(maxi(1, int(secs * 30.0))):
		sc.step(1.0 / 30.0) if sc.has_method("step") else sc._process(1.0 / 30.0)

func _land(k: String, i: int, b := -1, flags := []) -> Variant:
	if g.scenes.in_mode():
		g.scenes.exit({})
	_setup()
	g.settings[g.devmode.KEY] = false
	for f in flags:
		g.story.st().flags[f] = true
	var sd: Dictionary = g.story.def(k).finale[b] if b >= 0 else g.story.steps(k)[i]
	var o: Dictionary = g.story.make(k, i, sd, b)
	g.S.contracts.active.append(o)
	g.story.rec(k).opened = true
	g.story.rec(k).step = i
	g.story.on_accept(o)
	var m: Dictionary = g.ground.active()
	g.S.current = int(o.planet)
	if not g.sites.enter(str(m.site_key), 0, {}):
		ok(false, "landed at %s" % m.site_key)
		return null
	return g.sites.scene()

func test_side_sites():
	const Biomes := preload("res://src/planets/biomes.gd")
	var sc = _land("deputy", 1)
	ok(sc != null and str(sc.objective.kind) == "clear" and sc.alive() > 4, "Jackdaw Landing is held (%d)" % (sc.alive() if sc else 0))
	sc = _land("headhunter", 1)
	ok(sc != null and str(sc.objective.kind) == "bounty" and sc.enemies.any(func(e): return e.boss and str(e.name) == "Brannick Shaw"), "Shaw is at Quittance under his own name")
	sc = _land("white_ravager", 1)
	ok(sc != null and sc.enemies.is_empty() and not sc.crew.is_empty(), "nobody shoots at Stormbreak; the hunters wait there")
	var many: int = sc.fauna.beasts.filter(func(a): return a.has("hp") and a.temper == "hunter").size()
	sc = _land("white_ravager", 1, -1, ["shaft_stopped"])
	var few: int = sc.fauna.beasts.filter(func(a): return a.has("hp") and a.temper == "hunter").size()
	ok(few > 0 and few < many, "a quiet shaft means a smaller pack (%d, was %d)" % [few, many])
	# the survey
	sc = _land("white_ravager", 0)
	ok(sc != null and sc.survey != null and sc.enemies.is_empty() and sc.survey.marks.size() >= 4, "tracks, kills and animals to record")
	var last: Dictionary = {}
	for m in sc.survey.marks:
		if m.kind == "clue":
			ok(sc.vox.has_sprite(str(m.nm)), "%s has its model" % m.label)
		last = m
		sc.survey.check()
		sc.player.p = sc.clear_spot(m.p + Vector2(20, 0))
		sc.player.moving = false
		sc.update_near()
		ok(sc.near is Dictionary and str(sc.near.kind) == "sf_scan", "you can record %s (%s)" % [m.label, sc.prompt])
		if not sc.near is Dictionary or str(sc.near.kind) != "sf_scan":
			sc.near = {"kind": "sf_scan", "ref": m, "at": m.p}
		sc.near.ref = m
		sc.interact()
		for i in range(40):
			sc.near = {"kind": "sf_scan", "ref": m, "at": m.p}
			sc.step_work(0.1)
		ok(m.done, "%s is recorded" % m.label)
	sc.check_objective()
	ok(sc.objective.done, "and that is the job")
	var big: Array = sc.fauna.beasts.filter(func(a): return str(a.get("name", "")) == "The White Ravager")
	ok(big.size() == 1 and big[0].st == "leave", "the White Ravager comes to look at you")
	if big.size() == 1:
		sc.fauna.hunt.hurt(big[0], 99999.0, sc.player.p)
		ok(big[0].hp > 0.0, "and cannot be shot for it")
	# the hunts
	sc = _land("white_ravager", 3, 0)
	var h = sc.fauna.hunt
	ok(h.quarry().size() == 1 and h.quarry()[0].name == "The White Ravager" and "ravager_v2" in str(h.quarry()[0].nm), "it dens at the High Den, and it is white")
	var full: float = h.quarry()[0].hp
	h.hurt(h.quarry()[0], 999999.0, sc.player.p)
	sc.check_objective()
	ok(sc.objective.done, "killing it is one way")
	sc = _land("white_ravager", 3, 0, ["ravager_baited"])
	ok(sc.fauna.hunt.quarry()[0].hp < full * 0.7, "poison makes it weaker")
	sc = _land("white_ravager", 3, 1)
	h = sc.fauna.hunt
	var a: Dictionary = h.quarry()[0]
	ok("Drive" in sc.objective_text(), sc.objective_text())
	h.hurt(a, a.max * 0.3, sc.player.p)
	sc.check_objective()
	ok(not sc.objective.done, "a scratch will not turn it")
	h.hurt(a, 999999.0, sc.player.p)
	sc.check_objective()
	ok(sc.objective.done and a.hp > 0.0 and a.st == "leave", "hurt enough it runs, and it cannot be killed")
	for k in ["jackdaw_landing", "quittance", "cold_shaft", "stormbreak", "stillwater", "high_den", "peg_nine", "barrow_hill"]:
		var s: Dictionary = g.sites.site(k)
		ok(not s.is_empty() and Biomes.FIXED.has(k) and bool(s.story), "%s: %s" % [s.name, Biomes.FIXED[k]])
	g.scenes.exit({})
	t.fresh()

func test_survey_offer():
	_setup()
	g.settings[g.devmode.KEY] = false
	var o: Dictionary = {}
	g.S.current = g.db.capital_planet(1)
	for i in range(500):
		var x: Dictionary = g.ground.surface_offer()
		if str(x.get("type", "")) == "survey":
			o = x
			break
	ok(not o.is_empty() and str(o.desc) != "" and float(o.reward) > 0.0, "field surveys are posted: %s" % str(o.get("desc", "")))
	if o.is_empty():
		return
	o.erase("mtwist")
	g.ground.st().active = o
	if not g.sites.enter(str(o.site_key), 0, {}):
		ok(false, "landed")
		return
	var sc = g.sites.scene()
	ok(sc.enemies.is_empty() and sc.survey.marks.size() >= 3 and not sc.objective.done, "plants and animals to record (%s)" % str(sc.survey.marks.map(func(m): return m.label)))
	for m in sc.survey.marks:
		sc.survey.work(m, 9.0)
	sc.check_objective()
	ok(sc.objective.done, "recording them all is the job")
	g.scenes.exit({})
	g.ground.st().active = {}
	t.fresh()
