extends "res://src/tests/tests_light.gd"
## The last chapter of the war against the Clans (tools/content_first_hands.py
## "first_hands"): welded hulks, a last round aboard Old Thunder, her dry dock
## (stations/dock_raid.gd), Forgemistress Kell (onfoot/duels/kell.gd) and its
## two endings, with the other Oruun ship when the sixth is already home.

func _init(tests):
	super(tests)
	K = "first_hands"
	foe = "rust"
	room_ = preload("res://src/stations/dock_raid.gd")

func suites() -> Array:
	return [test_opens_hands, test_hulks, test_last_round, test_dock, test_boxes, test_kell, test_chains, test_moot, test_seventh, test_lines_hands]

func test_opens_hands():
	_setup(0, [])
	g.factions.change("vharr", -70.0 - g.factions.standing("vharr"), "test")
	g.orgs.change("lantern", maxf(0.0, 200.0 - g.orgs.value("lantern")), "test")
	g.story.sync()
	ok(g.story.is_open(K) and str(_job().get("kind", "")) == "muster" and _job().text.contains("hulks"), "the Lamplighter hires you: %s" % _job().get("text", ""))
	ok(not g.story.is_open("sixth_ship") and not g.story.is_open("patient_light"), "and the other wars' chapters are shut")

func test_hulks():
	_at(0)
	var o := _job()
	ok(g.economy.accept(int(o.id)) and o.lanes.size() == 3, "three lanes to open: %s" % o.text)
	var wi := int(o.planet)
	_go(wi, g.muster.site(o) + Vector2(0, 400))
	g.jobs.step(wi, g.S.player, 0.1)
	ok(range(3).all(func(i): return not g.muster.spire(o, i).is_empty()), "three hulks")
	g.S.player = g.muster.site(o)
	var came := []
	for i in range(3):
		_clear(o)
		g.combat.destroy(wi, g.muster.spire(o, i))
		g.jobs.step(wi, g.S.player, 0.1)
		came.append(bool(o.lanes[i].came))
	ok(came == [true, true, true], "the smugglers, the Vharr and one Oruun ship come (%s)" % str(came))
	ok(g.muster.force(o, "oruun") == 0, "and hers has no guns")
	_clear(o)
	g.jobs.step(wi, g.S.player, 0.1)
	ok(int(g.story.rec(K).step) == 1, "the first mission is done")

func test_last_round():
	_at(1)
	var o := _job()
	ok(str(o.kind) == "talk" and int(g.mothers.by_id("ship:rust").si) == g.db.system_of(int(o.planet)), "Old Thunder is at Anvil")
	ok(g.wfinale.keeps("ship:rust") and g.wfinale.keeps("ship:vharr") and not g.wfinale.keeps("ship:concord"), "and stays there, and so does your side's ship")
	ok(g.economy.accept(int(o.id)), "you say you'll come")
	ok(g.mothers.refusal(g.mothers.by_id("ship:rust")) == "", "and you may dock, war or no war: %s" % g.mothers.refusal(g.mothers.by_id("ship:rust")))
	ok(g.story.stops_of(o).size() == 5, "five people to drink with: %d" % g.story.stops_of(o).size())
	for sp in g.story.stops_of(o):
		if sp.has("ask"):
			g.story.rec(K).stop = str(sp.key)
			ok(g.story.pending(K).options.size() == 2 and g.story.choose(K, 1), "%s asks and is answered" % sp.key)
		if g.story.rec(K).get("stop", "") == "" and not str(sp.key) in o.get("seen", []):
			g.story._seen(K, str(sp.key))
	ok(g.story.flag("bench_torches") and g.story.flag("promise_crews"), "what you said is remembered")
	ok(g.story.pending(K).options.size() == 2, "then how it starts")
	var before: Array = g.wfinale.strengths(K)
	g.story.choose(K, 0)
	ok((g.story.flag("plan_knife") or g.story.flag("plan_custom")) and g.wfinale.ready(K), "and the last battle is ready (%s, %s)" % [before, g.wfinale.strengths(K)])

func test_dock():
	_at(2, ["plan_knife", "bench_torches"])
	var e := _begin()
	ok(str(e.foe) == "rust" and g.msiege.alive(e, "vharr") and g.msiege.alive(e, "rust"), "both motherships are in it")
	ok(g.wfinale.shields(e) == 2, "and the shield you cut is down")
	_open(e)
	g.S.player = g.wfinale.mouth(e) + Vector2(100, 0)
	ok(g.wfinale.enter() and str(g.scenes.mode) == "dock", "in you fly, to the dry dock")
	g.scenes.exit({})
	var r = _room(e)
	for x in r.enemies:
		if not r.duel.owns(x):
			x.shocked = 1.0e6
	ok(r.allies.any(func(a): return str(a.name) == "Josie Tarn") and r.work_t() < 3.0, "Josie Tarn is with you, and quick")
	var seen := _walk(r, r.player.p)
	ok(_near(seen, r.goals[0].p, r.USE_R - 6.0) and _near(seen, r.goals[1].p, r.USE_R - 6.0), "the yard chain and the crane can be reached")
	ok(_near(seen, r.helm_at(), 10.0), "and the old ship")
	ok(not _near(seen, r.duel.box.get_center(), 60.0), "the foundry is shut behind the containers")
	_cut(r, 1)
	ok(r.cuts() == 0, "the crane does nothing until the yard chain is cut")
	_cut(r, 0)
	ok(r.cuts() == 1, "one chain off")
	r.leave()
	ok(int(e.inside.cuts) == 1, "leave, and it stays off")
	_drop(r)
	r = _room(e)
	for x in r.enemies:
		x.shocked = 1.0e6
	_cut(r, 1)
	_run(r, 1.6)
	r.boxes.clear()
	seen = _walk(r, r.player.p)
	ok(r.cuts() == 2 and _near(seen, r.duel.box.get_center(), 80.0), "the containers swing away: the door is open")
	r.die()
	ok(bool(r.dead), "go down out here and you are out")
	_drop(r)

func test_boxes():
	var r = _aboard()
	r.player.p = r.at_deck(Vector2(52.0, 27.0))
	var p := Vector2.INF
	for i in range(40):
		p = r._drop_at()
		if p != Vector2.INF:
			break
	ok(p != Vector2.INF, "the cranes find somewhere to drop one")
	var box := Rect2(p - r.DROP_BOX * 0.5, r.DROP_BOX)
	r.boxes = [{"p": p, "t": 0.0, "k": 0, "box": box, "down": false}]
	r.drop_t = 99.0
	r.player.p = p
	r.player.hp = 100.0
	r.player.shield = 0.0
	r._drops(r.DROP_T - 0.1)
	ok(r.player.hp == 100.0 and not r.solids.has(box), "a shadow first")
	r._drops(0.2)
	ok(r.player.hp < 100.0 and r.solids.has(box) and not r.blocked(r.player.p, 5.0), "then the container: it hurts, and you are not stuck in it (%d, %s)" % [int(r.player.hp), r.player.p])
	r.player.p = r.at_deck(Vector2(60.0, 27.0))
	r._drops(r.DROP_STAY + 0.1)
	ok(not r.solids.has(box), "and up it goes again")
	_drop(r)

func test_kell():
	var r = _aboard()
	ok(r.allies.any(func(a): return str(a.name) == "Third Claw"), "Vharr soldiers with you")
	for i in range(2):
		_cut(r, i)
	r.player.p = r.at_deck(Vector2(23.0, 30.5))
	_run(r, 0.3)
	ok(r.ph == "boss" and r.duel.ph == "intro", "Kell lets you come in, and shuts the door (%s, %s)" % [r.ph, r.duel.ph])
	_run(r, 3.0)
	ok(r.duel.live() and not _near(_walk(r, r.player.p), r.at_deck(Vector2(38.0, 27.5)), 30.0), "nobody comes or goes")
	r.player.shield = 0.0
	r.die()
	ok(not r.dead and r.duel.ph == "fell" and r.duel.tries == 2, "go down in here and you have another try")
	_run(r, 4.0)
	for m in r.duel.b.MOVES:
		r.duel.begin("fight")
		r.duel._begin(m)
		_run(r, float(r.duel.b.MOVES[m].t) + 0.4)
		ok(r.duel.box.grow(30.0).has_point(r.duel.at) and not r.dead, "%s runs, and she stays in her foundry" % m)
	for n in range(3):
		r.duel.begin("fight")
		r.duel.open_up("vent")
		r.duel.yaw = 0.0
		r.hurt_enemy(r.sketh, 99999.0, r.duel.at + Vector2(-60, 0))
		ok(r.duel.phase == mini(2, n + 1), "phase %d" % r.duel.phase)
	ok(r.ph == "kneel" and not bool(r.sketh.dead) and not r.duel.shut_in(), "the suit is done, Kell is not, and the way out is open")
	_run(r, 1.0)
	ok(_near(_walk(r, r.player.p), (r.goals[2].p as Vector2) + Vector2(0, 12), 6.0), "you can walk up to the winch")
	_cut(r, 2)
	ok(r.ph == "helm" and bool(r.goals[2].done), "the last chain is yours to cut (%s)" % r.ph)
	_run(r, 2.0)
	ok(r.read_i == 0, "Marune waits until you come")
	r.player.p = r.helm_at()
	for i in range(8):
		_run(r, 0.1)
		if r.ph == "helm" and r.near != null:
			r.interact()
	ok(r.ph == "ask" and r.read_i == r.READ.size(), "you read the wheel (%s, %d)" % [r.ph, r.read_i])
	_run(r, 12.0)
	var q: Dictionary = g.story.pending(K)
	ok(g.wfinale.asking(K) and q.options.size() == 2, "then it is up to you: %s" % q.get("who", ""))
	var e: Dictionary = r._event()
	r.leave()
	_drop(r)
	r = _room(e)
	_run(r, 0.3)
	ok(r.ph in ["kneel", "helm", "ask"] and r.duel.ph == "won", "come back, and she is still down (%s)" % r.ph)
	if r.ph == "kneel":
		_cut(r, 2)
	r.player.p = r.helm_at()
	for i in range(8):
		_run(r, 0.1)
		if r.ph == "helm" and r.near != null:
			r.interact()
	_run(r, 14.0)
	g.story.choose(K, 0)
	ok(r.ph == "out" and r.outcome == 0 and r.fuse > 60.0, "you take her: a clock starts (%s)" % r.ph)
	_run(r, 10.0)
	ok(r.ship_z > 60.0, "up she goes through the roof")
	r.player.p = r.exit_p
	r.leave()
	ok(e.get("boarded", false) and int(e.end.i) == 0, "and you go after her")
	_drop(r)

func test_chains():
	_at(2, ["promise_whole"])
	var e := _begin()
	_open(e)
	var stand: float = g.orgs.value("lantern")
	g.wfinale.on_leave(g.wfinale.mission(e), 0, false)
	_battle(e, 12.0)
	ok(str(e.end.st) == "fly" and not g.wfinale.hunters(e).is_empty() and str(g.bgoals.hud(e).text).contains("GUARD HER"), "she crosses the battle with Clan ships after her")
	_end(e, 75.0)
	ok(bool(g.story.rec(K).closed) and g.story.flag("hands_home"), "she reaches your side")
	ok(g.orgs.value("lantern") > stand + 10.0, "the smugglers remember it")
	ok("First Hands" in g.finale.titles() and g.story.flag("paint_war_hands") and not g.story.st().allies.is_empty(), "a ship beside you, a title and a livery (%s)" % str(g.finale.titles()))
	ok(str(g.war.foe()) == "rust", "and the war goes on")
	_battle(e, 40.0)
	ok(g.mothers.lost("ship:rust") and e.get("done", false) and not g.gsim.systems_of("rust").is_empty(), "Old Thunder is gone, and the Clans are not")
	g.battle.cur = {}
	g.S.current = int(g.gevents.battle_planet(g.story._si("crossroads")))
	ok(g.wfinale.berth_at() != Vector2.INF and g.wfinale.beacon_at() == Vector2.INF, "and she lies at Crossroads with her lights on")

func test_moot():
	_at(2, ["promise_crews"])
	var e := _begin()
	_open(e)
	var credits: float = g.S.credits
	g.wfinale.on_leave(g.wfinale.mission(e), 1, false)
	_battle(e, 12.0)
	var calm: int = g.battle.ships(e, "rust").filter(func(s): return g.wfinale.down(s)).size()
	ok(calm > 2 and calm < g.battle.ships(e, "rust").size(), "they stop one by one (%d of %d)" % [calm, g.battle.ships(e, "rust").size()])
	_end(e, 40.0)
	ok(g.story.flag("hands_moot") and str(g.war.foe()) == "" and g.S.credits > credits, "the war is over, and it cost you nothing")
	ok(g.msiege.alive(e, "rust"), "no blast: they are taking her apart")
	_battle(e, 40.0)
	ok(g.mothers.lost("ship:rust") and e.get("done", false), "and then there is nothing left of her")

func test_seventh():
	_at(0)
	var first: String = str(g.story.def(K).steps[0].brief)
	for f in ["song_home", "song_lure", "light_trade", "light_all"]:
		_at(0, [f])
		var d: Dictionary = g.story.def(K)
		ok(str(d.steps[0].brief) != first and d.finale.size() == 2 and d.steps[1].stops.size() == 5 and g.wfinale.def(K).lines.size() >= 20, "after %s it is told another way, and all there" % f)
		var seventh: bool = str(d.steps).contains("seventh") or str(g.wfinale.def(K).lines).contains("seventh")
		ok(seventh == f.begins_with("song_"), "%s: %s ship" % [f, "the seventh" if seventh else "the sixth"])
	_setup(0, [])
	g.story.rec(K).closed = true
	g.war.declare("vharr")
	g.factions.change("concord", 50.0, "test")
	g.story.sync()
	ok(not g.story.is_open("sixth_ship"), "and with the ship home by this road, the other rescue is not offered: %s" % g.story.lock_text("sixth_ship"))

func test_lines_hands():
	_setup(0, [])
	var d: Dictionary = g.wfinale.def(K)
	for k in d.lines:
		var l: Array = d.lines[k]
		ok(l.size() == 3 and str(l[2]).length() > 10 and not "\u2014" in str(l[2]), "line %s" % k)
	for k in d.score:
		ok(g.audio.score.STORY.has(str(d.score[k])) and str(d.score[k]) in g.audio.score.STAGED, "music: %s" % d.score[k])
	for k in g.audio.score.STORY:
		for n in g.audio.score.STORY[k]:
			ok(FileAccess.file_exists("res://assets/music/score/%s.ogg.import" % n), "file: %s" % n)
	for n in ["vx_lane_spire_rust", "vx_hands_lash", "vx_hands_lash_cut", "vx_hands_winch_0", "vx_hands_winch_1", "vx_hands_lever_0", "vx_hands_lever_1", "vx_hands_stack", "vx_hands_box_0", "vx_hands_box_1", "vx_hands_box_2", "vx_hands_helm", "vx_kell_names"]:
		ok(ResourceLoader.exists("res://assets/voxel/%s.png" % n), n)
	ok(not g.purchases.refit.paint_def("war_hands").is_empty(), "the livery is in the paint shop")
	for f in ["bench_claws", "bench_torches", "promise_whole", "promise_crews", "plan_knife", "plan_custom", "hands_home", "hands_moot"]:
		ok(g.legacy.STORY_TALK.has(f), "crowds talk about %s" % f)
