extends "res://src/tests/tests_act3.gd"
## The last chapter of the war against the Concord (tools/content_act3.py
## "patient_light"): the same frame as Act 3, with gun towers, the Steadfast
## Accord, her vault (stations/vault_raid.gd), Fleet Admiral Holt
## (onfoot/duels/holt.gd) and its own two endings.

func _init(tests):
	super(tests)
	K = "patient_light"
	foe = "concord"
	room_ = preload("res://src/stations/vault_raid.gd")

func suites() -> Array:
	return [test_opens_light, test_towers, test_round, test_line, test_vault, test_back_light, test_holt, test_carry, test_beacon, test_after_sixth, test_lines_light]

func _friends():
	g.factions.change("vharr", -40.0 - g.factions.standing("vharr"), "test")
	g.orgs.change("lantern", maxf(0.0, 200.0 - g.orgs.value("lantern")), "test")
	g.story.sync()

func _at(n := 0, flags := []):
	_setup(n, [], flags)
	_friends()

func test_opens_light():
	_setup(0, [])
	g.factions.change("vharr", -70.0 - g.factions.standing("vharr"), "test")
	g.orgs.change("lantern", maxf(0.0, 200.0 - g.orgs.value("lantern")), "test")      # one friend is enough
	g.story.sync()
	ok(not g.muster.will("vharr"), "the Vharr don't trust you")
	ok(g.story.is_open(K) and str(_job().get("kind", "")) == "muster" and _job().text.contains("gun towers"), "and Sketh hires you all the same: %s" % _job().get("text", ""))
	ok(not g.story.is_open("sixth_ship"), "and the other war's chapter is shut")

func test_towers():
	_at(0)
	var o := _job()
	ok(g.economy.accept(int(o.id)) and o.lanes.size() == 3, "three lanes to open: %s" % o.text)
	var wi := int(o.planet)
	_go(wi, g.muster.site(o) + Vector2(0, 400))
	g.jobs.step(wi, g.S.player, 0.1)
	ok(range(3).all(func(i): return not g.muster.spire(o, i).is_empty()), "three towers")
	ok(g.muster.ships(o).all(func(s): return s.has("spire") or str(s.fac) == "concord"), "and the Concord's ships round them")
	g.S.player = g.muster.site(o)
	var came := []
	for i in range(3):
		_clear(o)
		g.combat.destroy(wi, g.muster.spire(o, i))
		g.jobs.step(wi, g.S.player, 0.1)
		came.append(bool(o.lanes[i].came))
	ok(came == [true, true, true], "the Vharr, the smugglers and the Oruun come (%s)" % str(came))
	ok(g.muster.force(o, "oruun") == 0 and g.jobs.help_ships(o).size() == g.muster.force(o, "vharr") + g.muster.force(o, "lantern"), "the Oruun bring beds, not guns")
	_clear(o)
	g.jobs.step(wi, g.S.player, 0.1)
	ok(int(g.story.rec(K).step) == 1, "the first mission is done")

func test_round():
	_at(1)
	var o := _job()
	ok(str(o.kind) == "talk" and int(g.mothers.by_id("ship:vharr").si) == g.db.system_of(int(o.planet)), "the Broodcrown has come to Highbank")
	ok(g.wfinale.keeps("ship:vharr") and not g.wfinale.keeps("ship:concord"), "and stays there")
	ok(g.economy.accept(int(o.id)) and g.story.stops_of(o).size() == 4, "four people to see")
	for sp in g.story.stops_of(o):
		if sp.has("ask"):
			g.story.rec(K).stop = str(sp.key)
			ok(g.story.pending(K).options.size() == 2 and g.story.choose(K, 1), "%s asks and is answered" % sp.key)
		if g.story.rec(K).get("stop", "") == "" and not str(sp.key) in o.get("seen", []):
			g.story._seen(K, str(sp.key))
	ok(g.story.flag("bench_crackers") and g.story.flag("promise_free"), "what you said is remembered")
	ok(g.story.pending(K).options.size() == 2, "then Sketh's question")
	g.story.choose(K, 0)
	ok(g.story.flag("plan_dark") and g.wfinale.ready(K), "and the last battle is ready")

func test_line():
	_at(2, ["plan_mass"])
	var mass: Array = g.wfinale.strengths(K)
	g.story.st().flags.erase("plan_mass")
	g.story.st().flags["plan_dark"] = true
	ok(float(g.wfinale.strengths(K)[1]) < float(mass[1]) - 10.0, "a quiet night costs you strength in the line")
	var e := _begin()
	ok(str(e.foe) == "concord" and g.msiege.alive(e, "vharr") and g.msiege.alive(e, "concord"), "both motherships are in it")
	ok(g.wfinale.shields(e) == 2, "and one projector is down already")
	_battle(e, 11.0)
	ok(g.battle.ships(e, "vharr").any(func(s): return str(s.get("model", "")).begins_with("vx_pirate_")), "the smugglers are in your line")
	_open(e)
	g.S.player = g.wfinale.mouth(e) + Vector2(100, 0)
	ok(g.wfinale.window(e) and str(g.wfinale.prompt().get("kind", "")) == "maw", "shields down: you can fly in")
	ok(g.wfinale.enter() and str(g.scenes.mode) == "vault", "and it is her vault you go for")
	g.scenes.exit({})

func _aboard(flags := []):
	_at(2, flags)
	var e := _begin()
	_open(e)
	var r = _room(e)
	for x in r.enemies:
		if not r.duel.owns(x):
			x.shocked = 1.0e6
	return r

func test_vault():
	var r = _aboard(["bench_crackers"])
	var e: Dictionary = r._event()
	ok(r.allies.any(func(a): return str(a.name) == "Josie Tarn") and r.work_t() < 3.0, "Josie Tarn is with you, and quick")
	var seen := _walk(r, r.player.p)
	ok(_near(seen, r.goals[0].p, r.USE_R - 6.0) and _near(seen, r.goals[1].p, r.USE_R - 6.0), "both locks can be reached")
	ok(not _near(seen, r.duel.box.get_center(), 60.0), "the vault is shut")
	ok(r.duel.on() and r.duel.ph == "wait", "and the admiral is in it")
	_cut(r, 0)
	ok(r.cuts() == 1, "one lock open")
	r.leave()
	ok(int(e.inside.cuts) == 1, "leave, and it stays open")
	_drop(r)
	r = _room(e)
	for x in r.enemies:
		x.shocked = 1.0e6
	_cut(r, 1)
	_run(r, 1.6)
	seen = _walk(r, r.player.p)
	ok(r.cuts() == 2 and _near(seen, r.duel.box.get_center(), 80.0), "both: the doors are open")
	ok(r.duel.ph == "wait", "she waits for you")
	r.die()
	ok(bool(r.dead), "go down out here and you are out")
	_drop(r)

func test_back_light():
	_at(2)
	_back_in()

func test_holt():
	var r = _aboard()
	ok(r.allies.any(func(a): return str(a.name) == "Third Claw"), "Vharr soldiers with you")
	for i in range(2):
		_cut(r, i)
	r.player.p = r.at_deck(Vector2(23.0, 27.5))
	_run(r, 0.3)
	ok(r.ph == "boss" and r.duel.ph == "intro", "she lets you come in, and shuts the door (%s, %s)" % [r.ph, r.duel.ph])
	_run(r, 3.0)
	ok(r.duel.live() and not _near(_walk(r, r.player.p), r.at_deck(Vector2(34.0, 27.5)), 30.0), "nobody comes or goes")
	r.player.shield = 0.0
	r.die()
	ok(not r.dead and r.duel.ph == "fell" and r.duel.tries == 2, "go down in here and you have another try")
	_run(r, 4.0)
	var b = r.duel.b
	b._raise()
	_run(r, 1.2)
	ok(b.blocks.filter(func(x): return x.up).size() >= 2, "the blast doors come up: %d, %s" % [b.blocks.filter(func(x): return x.up).size(), r.duel.ph])
	r.duel.begin("fight")
	for n in range(3):
		r.duel.begin("fight")
		r.duel.open_up("reload")
		r.duel.yaw = 0.0
		r.hurt_enemy(r.sketh, 99999.0, r.duel.at + Vector2(60, 0))
		ok(r.duel.phase == mini(2, n + 1), "phase %d" % r.duel.phase)
	ok(r.ph == "kneel" and not bool(r.sketh.dead) and float(r.sketh.hp) == 1.0 and not r.duel.shut_in(), "beaten, not killed, and the way out is open")
	_run(r, 6.0)
	ok(r.read_i == 1, "she takes out the file")
	r.near = null
	r.player.p = r.duel.at + Vector2(60, 20)
	for i in range(3):
		r._process(0.05)
		r.interact()
		r._process(0.05)
	ok(r.ph == "ask" and bool(r.goals[2].done), "and opens the case herself")
	_run(r, 12.0)
	var q: Dictionary = g.story.pending(K)
	ok(g.wfinale.asking(K) and q.options.size() == 2 and str(q.get("who", "")).contains("Holt"), "Holt leaves it to you: %s" % q.get("who", ""))
	var e: Dictionary = r._event()
	r.leave()
	_drop(r)
	r = _room(e)
	_run(r, 0.3)
	ok(r.ph in ["kneel", "ask"] and r.duel.ph == "won", "come back, and she has not picked up her sword")
	_run(r, 14.0)
	g.story.choose(K, 0)
	ok(r.ph == "out" and r.outcome == 0 and r.fuse > 60.0, "you take it: a clock starts")
	_run(r, 20.0)
	ok(r.front() > 0.0, "the ship goes behind you")
	r.player.p = r.exit_p
	r.leave()
	ok(e.get("boarded", false) and int(e.end.i) == 0, "out, with the Light")
	_drop(r)

func _end(e: Dictionary, secs: float):
	for i in range(int(secs * 5.0)):
		if e.end.st == "gone":
			break
		_battle(e, 0.2)
		g.combat.step_world(int(e.wi), 0.2, true)

func test_carry():
	_at(2, ["promise_forty"])
	var e := _begin()
	_open(e)
	var stand: float = g.factions.standing("vharr")
	g.wfinale.on_leave(g.wfinale.mission(e), 0, false)
	_battle(e, 12.0)
	ok(str(e.end.st) == "fly" and not g.wfinale.hunters(e).is_empty() and str(g.bgoals.hud(e).text).contains("GUARD THE LIGHT"), "the Light crosses the battle with fighters after it")
	_end(e, 75.0)
	ok(bool(g.story.rec(K).closed) and g.story.flag("light_trade"), "it reaches the Broodcrown")
	ok(g.factions.standing("vharr") > stand + 10.0, "the Vharr remember it (%.0f to %.0f)" % [stand, g.factions.standing("vharr")])
	ok( g.story.st().allies.has("vharr") and "Keeper of the Light" in g.finale.titles() and g.story.flag("paint_war_light"), "a Vharr ship, a title and a livery")
	ok(str(g.war.foe()) == "concord", "and the war goes on")
	_battle(e, 40.0)
	ok(g.mothers.lost("ship:concord") and e.get("done", false) and not g.gsim.systems_of("concord").is_empty(), "the Accord is gone, and the Concord is not")

func test_beacon():
	_at(2, ["promise_free"])
	var e := _begin()
	_open(e)
	var credits: float = g.S.credits
	var kills: int = g.battle.ships(e, "concord").size()
	g.wfinale.on_leave(g.wfinale.mission(e), 1, false)
	_battle(e, 12.0)
	var calm: int = g.battle.ships(e, "concord").filter(func(s): return g.wfinale.down(s)).size()
	ok(calm > 2 and calm < g.battle.ships(e, "concord").size(), "they stop one by one (%d of %d)" % [calm, g.battle.ships(e, "concord").size()])
	ok(g.battle.ships(e, "concord").size() >= kills - 3, "and nobody shoots them for it")
	_end(e, 40.0)
	ok(g.story.flag("light_all") and str(g.war.foe()) == "" and g.S.credits > credits, "the war is over, and it cost you nothing")
	ok(not g.war.open_to("concord") if g.war.has_method("open_to") else true, "no grudge left")
	_battle(e, 40.0)
	ok(g.mothers.lost("ship:concord") and e.get("done", false), "she could not be saved")
	g.battle.cur = {}
	ok(g.wfinale.beacon_at() != Vector2.INF, "and it still burns over Highbank")

func test_after_sixth():
	_at(0)
	var first: String = str(g.story.def(K).pitch)
	g.story.st().flags["song_home"] = true
	ok(str(g.story.def(K).pitch) != first, "with the forty home already, Sketh asks for something else")
	for sd in g.story.def(K).steps:
		ok(str(sd.name) != "" and str(sd.brief).length() > 40, "it still has its missions: %s" % sd.name)
	ok(g.story.def(K).finale.size() == 2 and g.wfinale.def(K).lines.size() >= 20, "and all its lines")
	_setup(0, [])
	g.story.st().flags["light_all"] = true
	g.war.declare("vharr")
	g.factions.change("concord", 50.0, "test")
	g.story.sync()
	ok(not g.story.is_open("sixth_ship"), "with the forty home by this road, the other rescue is not offered: %s" % g.story.lock_text("sixth_ship"))

func test_lines_light():
	var d: Dictionary = g.wfinale.def(K)
	for k in d.lines:
		var l: Array = d.lines[k]
		ok(l.size() == 3 and str(l[2]).length() > 10 and not "—" in str(l[2]), "line %s" % k)
	for k in d.score:
		ok(g.audio.score.STORY.has(str(d.score[k])) and str(d.score[k]) in g.audio.score.STAGED, "music: %s" % d.score[k])
	for k in g.audio.score.STORY:
		for n in g.audio.score.STORY[k]:
			ok(FileAccess.file_exists("res://assets/music/score/%s.ogg.import" % n), "file: %s" % n)
	for n in ["vx_light_case_0", "vx_light_case_1", "vx_light_lamp", "vx_light_lock", "vx_light_lock_open", "vx_light_door", "vx_light_cradle", "vx_lane_spire_concord"]:
		ok(ResourceLoader.exists("res://assets/voxel/%s.png" % n), n)
	ok(not g.purchases.refit.paint_def("war_light").is_empty(), "the livery is in the paint shop")
	for f in ["bench_brood", "bench_crackers", "promise_forty", "promise_free", "plan_dark", "plan_mass", "light_trade", "light_all"]:
		ok(g.legacy.STORY_TALK.has(f), "crowds talk about %s" % f)
