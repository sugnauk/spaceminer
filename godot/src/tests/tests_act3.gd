extends RefCounted
## Act 3 of the main story (tools/content_act3.py): the closed lanes
## (careers/muster.gd), the night before, the last battle (galaxy/war_finale.gd),
## the way to the heart on foot (stations/heart_raid.gd) and both endings.

const Heart := preload("res://src/stations/heart_raid.gd")
const T := 24.0

var t
var g
var K := "sixth_ship"            # tests_light.gd is the same chapter against the Concord
var foe := "vharr"
var room_ := Heart

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_opens, test_lanes, test_eve, test_battle, test_heart, test_home, test_lure, test_back_in, test_setbacks, test_lines]

func ok(c: bool, what: String):
	t.ok(c, what)

## At war with the Vharr, trusted by `with`, at step n of the chapter.
func _setup(n := 0, with := ["concord", "rust"], flags := []):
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
	g.S.unlocked = g.db.planets.size()
	g.S.velocity = Vector2.ZERO
	for w in g.S.worlds:
		w.warships = []
	for f in with:
		g.factions.change(f, 40.0 - g.factions.standing(f), "test")
	for f in ["concord", "rust"]:
		if not f in with:
			g.factions.change(f, -5.0 - g.factions.standing(f), "test")
	for k in ["dead_air", "the_hunt"]:
		g.story.rec(k).opened = true
		g.story.rec(k).closed = true
	for f in flags:
		g.story.st().flags[f] = true
	g.war.declare(foe)
	g.story.rec(K).step = n
	g.story.sync()

func _job() -> Dictionary:
	for o in g.S.contracts.offers:
		if str(o.get("story", "")) == K:
			return o
	return {}

func _go(wi: int, p: Vector2):
	g.rocks.ensure(wi)
	g.S.current = wi
	g.S.player = p
	g.S.velocity = Vector2.ZERO
	g.S.flag_hp = g.combat.flag_max()

func _clear(o: Dictionary):
	for s in g.muster.ships(o).duplicate():
		if not s.has("spire"):
			g.S.worlds[int(o.planet)].warships.erase(s)

func _begin() -> Dictionary:
	var e: Dictionary = g.wfinale.begin(K)
	if not e.is_empty():
		_go(int(e.wi), g.battle.FIELD + g.battle.OUT * g.battle.sgn(e, str(e.ally)) * 900.0)
		_battle(e, 3.2)            # their mothership has jumped in
	return e

func _battle(e: Dictionary, secs: float):
	for i in range(int(secs * 5.0)):
		g.S.flag_hp = g.combat.flag_max()
		g.gevents.step(0.2)

func _open(e: Dictionary):
	for s in g.msiege.parts(e, str(e.foe)).duplicate():
		if str(s.goal) == "mshd":
			g.combat.destroy(int(e.wi), s)
	g.gevents.step(0.1)

func _room(e: Dictionary):
	var r = room_.new()
	r.free_later = false
	g.add_child(r)
	r.setup(g, {"mission": g.wfinale.mission(e)})
	return r

func _run(r, secs: float):
	for i in range(int(secs * 20.0)):
		r.player.hp = g.personal.max_hp()
		r._process(0.05)

func _cut(r, i: int):
	r.player.p = (r.goals[i].p as Vector2) + Vector2(0, 14)
	r.player.moving = false
	r._process(0.02)
	r.interact()
	_run(r, r.work_t() + 0.4)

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
	return seen.keys().any(func(c): return (Vector2(c) * 6.0).distance_to(p) < r)

# ---------------------------------------------------------------- the opening

func test_opens():
	_setup(0, [])
	ok(not g.story.is_open(K) and g.story.lock_text(K).contains("friend"), "nobody trusts you: %s" % g.story.lock_text(K))
	g.factions.change("rust", 50.0, "test")
	g.story.sync()
	ok(g.story.is_open(K) and str(_job().get("kind", "")) == "muster", "one friend opens the last chapter")
	g.S.credits = 1.0e6
	ok(g.war.truce(), "the war can still be called off")
	g.story.sync()
	ok(_job().is_empty() and g.story.is_open(K), "the chapter waits, and nothing is lost")
	g.war.declare("vharr")
	g.story.sync()
	ok(not _job().is_empty(), "at war again, it goes on")
	_setup()
	g.war.declare("rust")
	g.story.rec(K).opened = false
	ok(g.story.lock_text(K).contains("war"), "it is only for this war: %s" % g.story.lock_text(K))

func test_lanes():
	_setup(0, ["concord"], ["crown_warned"])
	var o := _job()
	ok(g.economy.accept(int(o.id)) and o.lanes.size() == 3, "three lanes to open: %s" % o.text)
	var wi := int(o.planet)
	_go(wi, g.muster.site(o) + Vector2(0, 400))
	g.jobs.step(wi, g.S.player, 0.1)
	ok(g.muster.webs(o).size() == 3 and range(3).all(func(i): return not g.muster.spire(o, i).is_empty()), "three spires, with lightning between them")
	var hp: float = g.combat.flag_hp() + g.pilot.shield("f") + g.pilot.shield("r")
	var w: Array = g.muster.webs(o)[0]
	g.S.player = (w[0] as Vector2).lerp(w[1], 0.5)
	g.jobs.step(wi, g.S.player, 0.1)
	ok(g.combat.flag_hp() + g.pilot.shield("f") + g.pilot.shield("r") < hp, "the lightning burns you")
	g.S.player = g.muster.site(o)
	var came := []
	for i in range(3):
		_clear(o)
		g.combat.destroy(wi, g.muster.spire(o, i))
		g.jobs.step(wi, g.S.player, 0.1)
		came.append(bool(o.lanes[i].came))
		ok(g.muster.raiders(o) > 0, "they answer lane %d" % (i + 1))
	ok(came == [true, false, true], "the Concord and the Oruun come, the Clans don't trust you yet (%s)" % str(came))
	ok(g.jobs.help_ships(o).size() == g.muster.force(o, "concord") + g.muster.force(o, "oruun"), "in their own ships")
	ok(g.muster.webs(o).is_empty() and bool(o.last), "no lightning is left, and the last force is out")
	ok(not g.brief.objectives(o).is_empty() and not g.jobs.target(o).is_empty(), "with steps and a marker")
	_clear(o)
	g.jobs.step(wi, g.S.player, 0.1)
	ok(int(g.story.rec(K).step) == 1, "with that beaten, the first mission is done")

func test_eve():
	_setup(1, ["concord", "rust"])
	var o := _job()
	ok(str(o.kind) == "talk" and int(g.mothers.by_id("ship:concord").si) == g.db.system_of(int(o.planet)), "your side's mothership has come to Crossroads")
	ok(g.wfinale.keeps("ship:concord") and not g.wfinale.keeps("ship:vharr"), "and stays there")
	ok(g.economy.accept(int(o.id)), "the round can be taken")
	ok(g.story.stops_of(o).size() == 5, "five people to see")
	g.factions.change("rust", -60.0, "test")
	ok(g.story.stops_of(o).size() == 4, "no Warmaster aboard if the Clans are not with you")
	g.factions.change("rust", 60.0, "test")
	for sp in g.story.stops_of(o):
		if sp.has("ask"):
			g.story.rec(K).stop = str(sp.key)
			ok(g.story.pending(K).options.size() == 2 and g.story.choose(K, 0), "%s asks and is answered" % sp.key)
		if g.story.rec(K).get("stop", "") == "":
			if not str(sp.key) in o.get("seen", []):
				g.story._seen(K, str(sp.key))
	ok(g.story.flag("bench_marines") and g.story.flag("promise_ship"), "what you said is remembered")
	ok(int(g.story.rec(K).step) == 2 and g.story.pending(K).options.size() == 2, "then the admiral's question")
	g.story.choose(K, 0)
	ok(g.story.flag("plan_spear") and g.wfinale.ready(K) and _job().is_empty(), "and the last battle is ready")

# ---------------------------------------------------------------- the battle

func test_battle():
	_setup(2, ["concord", "rust"], ["plan_wall"])
	var wall: Array = g.wfinale.strengths(K)
	g.story.st().flags.erase("plan_wall")
	g.story.st().flags["plan_spear"] = true
	ok(float(g.wfinale.strengths(K)[1]) < float(wall[1]) - 10.0, "a night strike costs you strength in the line")
	var e := _begin()
	ok(g.battle.live(e) and g.msiege.alive(e, "vharr") and g.msiege.alive(e, "concord"), "both motherships are in it")
	ok(g.wfinale.shields(e) == 2, "and one projector is down already")
	ok(g.gevents.name_of(e).contains("last battle") and not g.gevents.entries(_app()).is_empty(), "it is on the board: %s" % g.gevents.name_of(e))
	_battle(e, 11.0)
	ok(g.battle.ships(e, "concord").any(func(s): return str(s.fac) == "rust") and g.battle.ships(e, "concord").any(func(s): return str(s.get("model", "")) == "vx_oruun_skiff"), "Clan ships and Oruun skiffs are in your line")
	g.S.player = g.wfinale.mouth(e)
	ok(g.wfinale.prompt().is_empty(), "its mouth is shut while a projector stands")
	g.battle.set_strength(e, "vharr", 1.0)
	g.battle.check(e)
	ok(str(e.bt.over) == "" and g.battle.strength(e, "vharr") > 10.0, "their line stands until you have been aboard")
	_open(e)
	ok(g.wfinale.window(e) and g.msiege.parts(e, "vharr").all(func(s): return str(s.goal) != "mvent"), "shields down: the way in opens, and no reactor to shoot")
	ok(str(g.bgoals.hud(e).text).contains("MOUTH"), "the bar says so")
	g.S.player = g.wfinale.mouth(e) + Vector2(100, 0)
	ok(str(g.wfinale.prompt().get("kind", "")) == "maw", "and you can fly in")

func _app():
	return g.ui.win.app if g.ui.win.get("app") != null else App.new()

class App extends RefCounted:
	func _e(id: String, cat: String, name: String, pay: String, sub: String, on: bool) -> Dictionary:
		return {"id": id, "cat": cat, "name": name, "pay": pay, "sub": sub, "active": on}
	func _route(_a, _b = null):
		pass

func test_heart():
	_setup(2, ["concord", "rust"], ["bench_cutters", "promise_ship"])
	var e := _begin()
	_open(e)
	var r = _room(e)
	ok(r.allies.size() >= 3 and r.allies.any(func(a): return str(a.name) == "Dagny Brack"), "Brack and two more with torches beside you")
	var seen := _walk(r, r.player.p)
	ok(_near(seen, r.goals[0].p, r.USE_R - 6.0) and _near(seen, r.goals[1].p, r.USE_R - 6.0), "both outer bindings can be reached")
	ok(not _near(seen, r.goals[2].p, 60.0), "the heart is shut")
	ok(_near(seen, r.exit_p, 30.0), "and so can the way out")
	for x in r.enemies:
		x.shocked = 1000.0
	_cut(r, 0)
	ok(r.cuts() == 1 and r.enemies.size() > 8, "one cut, and more of them come")
	r.leave()
	ok(int(e.inside.cuts) == 1 and g.wfinale.window(e), "leave, and what is cut stays cut")
	_drop(r)
	r = _room(e)
	ok(r.cuts() == 1, "it is when you come back")
	for x in r.enemies:
		x.shocked = 1000.0
	_cut(r, 1)
	_run(r, 1.5)
	ok(r.cuts() == 2 and r.singers.size() == r.FOLK, "two cut: some of the singers can stand")
	seen = _walk(r, r.player.p)
	ok(_near(seen, r.goals[2].p, r.USE_R - 6.0), "the way to the heart is open")
	r.player.p = r.at_deck(Vector2(33.0, 27.0))
	r._process(0.05)
	ok(r.ph == "boss" and not r.sketh.is_empty(), "Sketh is there: %s" % r.sketh.get("name", ""))
	r.near = null
	for n in range(3):
		r.calm = 0.0
		r.hurt_enemy(r.sketh, 9999.0, r.player.p)
		ok(r.stage == mini(3, n + 2), "stage %d" % r.stage)
	ok(r.ph == "kneel" and not bool(r.sketh.dead), "beaten, not dead")
	_cut(r, 2)
	_run(r, 4.0)
	ok(r.ph == "ask" and g.wfinale.asking(K), "the last roots cut, Marune asks")
	var q: Dictionary = g.story.pending(K)
	ok(str(q.get("who", "")) == "Marune" and q.options.size() == 2, "two ways to end it")
	ok(float(q.options[0].stand.concord) == 16.0 and float(q.options[1].stand.concord) == 1.0, "a promise kept or broken shows on the card (%s, %s)" % [q.options[0].stand, q.options[1].stand])
	r.leave()
	_drop(r)
	r = _room(e)
	ok(r.ph == "kneel" and r.enemies.size() > 0 and r.enemies.all(func(x): return float(x.shocked) > 100.0), "come back after beating him and nobody fights on")
	_cut(r, 2)
	_run(r, 4.0)
	g.story.choose(K, 1)
	ok(r.ph == "out" and r.lured() and r.fuse > 60.0, "a clock starts")
	_run(r, 20.0)
	ok(r.front() > 0.0 and r.singers.all(func(b): return (b.p as Vector2).distance_to(r.player.p) < 450.0), "the floor goes, and nobody is left behind")
	r.player.p = r.exit_p
	r.leave()
	ok(e.get("boarded", false) and int(e.end.i) == 1, "out, with the answer")
	_drop(r)

func _drop(r):
	r.get_parent().remove_child(r)
	r.free()

func test_home():
	_setup(2, ["concord"], ["promise_ship"])
	var e := _begin()
	_open(e)
	g.wfinale.on_leave(g.wfinale.mission(e), 0, false)
	ok(e.has("end") and g.wfinale.charmed(e) and g.battle.budget(e) == 0, "while she tears free nobody fights you")
	var stand: float = g.factions.standing("concord")
	var from: Vector2 = e.end.p
	_battle(e, 12.0)
	ok(str(e.end.st) == "fly" and (e.end.p as Vector2).distance_to(from) > 60.0 and not g.wfinale.hunters(e).is_empty(), "she flies, with fighters after her")
	ok(str(g.bgoals.hud(e).text).contains("GUARD"), "and you guard her")
	for i in range(275):
		if e.end.st == "gone":
			break
		_battle(e, 0.2)
		g.combat.step_world(int(e.wi), 0.2, true)
	ok(bool(g.story.rec(K).closed) and int(g.story.rec(K).branch) == 0 and g.story.flag("song_home"), "she is home")
	ok(float(e.guard) >= g.wfinale.FLOOR and g.factions.standing("concord") > stand + 10.0, "whatever state she is in (%.2f), and the Concord remember" % float(e.guard))
	ok(g.story.st().allies.has("oruun") and "Voice of the Sixth" in g.finale.titles() and g.story.flag("paint_war_sixth"), "an Oruun ship, a title and a livery")
	_battle(e, 40.0)
	ok(g.mothers.lost("ship:vharr") and e.get("done", false), "the Broodcrown is gone and the battle over")
	ok(not g.gsim.systems_of("vharr").is_empty(), "the Vharr are not")

func test_lure():
	_setup(2, ["concord", "rust"], ["promise_end"])
	var e := _begin()
	_open(e)
	var n: int = g.battle.ships(e, "vharr").size()
	g.wfinale.on_leave(g.wfinale.mission(e), 1, false)
	for i in range(100):
		_battle(e, 0.2)
		g.combat.step_world(int(e.wi), 0.2, true)
	var near_n: int = g.battle.ships(e, "vharr").filter(func(s): return (s.p as Vector2).distance_to(e.end.p) < 1100.0).size()
	ok(n > 5 and near_n > n / 2, "they fly to the song (%d of %d)" % [near_n, n])
	_battle(e, 18.0)
	ok(g.story.flag("song_lure") and g.battle.ships(e, "vharr").size() < 4, "and your line is waiting for them")
	ok(g.jobs.grudge({"foe": "vharr", "kind": "jumpers"}) == -1, "they send fewer ships from now on")
	_battle(e, 40.0)
	ok(g.mothers.lost("ship:vharr") and e.get("done", false), "the Broodcrown goes with her")

## Go down after both locks and come back: what was opened is still open.
func test_back_in():
	_setup(2, ["concord", "rust"])
	_back_in()

func _back_in():
	var e := _begin()
	_open(e)
	e.inside = {"cuts": 2, "beaten": false}
	var r = _room(e)
	ok(r.cuts() == 2 and _near(_walk(r, r.player.p), r.goals[2].p, 90.0), "come back in and the way to the end is still open")
	r.queue_free()

func test_setbacks():
	_setup(2, ["concord"])
	var e := _begin()
	_open(e)
	g.wfinale.on_leave(g.wfinale.mission(e), -1, true)
	ok(not g.battle.live(e) and not g.wfinale.event(K).is_empty(), "go down inside and the fleets hold")
	_go(int(e.wi), g.wfinale.mouth(e) + Vector2(300, 0))
	_battle(e, 0.4)
	ok(g.wfinale.window(e), "the way in is still open")
	g.S.credits = 1.0e6
	g.war.truce()
	g.story.sync()
	ok(g.wfinale.event(K).is_empty() and not g.mothers.lost("ship:vharr"), "a truce sends everyone home")
	g.war.declare("vharr")
	g.story.sync()
	ok(g.wfinale.ready(K), "and it can be fought again")
	e = _begin()
	g.battle.set_strength(e, "concord", 0.5)
	g.battle.check(e)
	_battle(e, 70.0)
	ok(e.get("done", false) and g.wfinale.ready(K), "a lost battle can be fought again too")
	e = _begin()
	ok(not e.is_empty() and g.msiege.alive(e, "concord"), "with your side's ship in it")
	# won, and you fly off before the end
	_open(e)
	g.wfinale.on_leave(g.wfinale.mission(e), 0, false)
	g.S.current = 0 if int(e.wi) != 0 else 1
	for i in range(12):
		g.gevents.step(0.2)
	ok(bool(g.story.rec(K).closed) and g.mothers.lost("ship:vharr") and e.get("done", false), "fly off once it is won and it ends without you")

## Everything said and drawn is there.
func test_lines():
	var d: Dictionary = g.wfinale.def(K)
	for k in d.lines:
		var l: Array = d.lines[k]
		ok(l.size() == 3 and str(l[2]).length() > 10 and not "—" in str(l[2]), "line %s" % k)
	for p in [["lanes", 4], ["eve", 1], ["crown", 2], ["heart", 3], ["sketh", 2], ["held", 1], ["breakaway", 1], ["home", 1], ["trap", 1], ["homecoming", 1]]:
		ok(g.audio.score.STORY.get(p[0], []).size() >= int(p[1]), "music: %s" % p[0])
	for n in ["vx_sixth_ship", "vx_sixth_ship_grown", "vx_sixth_binding", "vx_sixth_binding_cut", "vx_sixth_veil", "vx_sixth_spike", "vx_oruun_skiff", "vx_lane_spire_vharr"]:
		ok(ResourceLoader.exists("res://assets/voxel/%s.png" % n), n)
	ok(not g.purchases.refit.paint_def("war_sixth").is_empty(), "the livery is in the paint shop")
	for b in g.story.def(K).finale:
		ok(g.legacy.STORY_TALK.has(str(b.flag)), "crowds talk about %s" % b.flag)
