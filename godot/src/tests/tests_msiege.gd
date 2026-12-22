extends RefCounted
## Motherships and war bases in a siege (galaxy/mother_siege.gd): who comes,
## taking one apart, the 90 seconds aboard, the break-up and the next one.
## Run with the headless suite in tests.gd.

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_join, test_apart, test_harbour, test_escape, test_loss, test_war_base, test_story, test_saved]

func ok(c: bool, what: String):
	t.ok(c, what)

## A Vharr siege of a Concord system with both motherships in it, and you
## with the defenders.
func _siege(join := true, giants = true) -> Dictionary:
	var gs: Dictionary = g.galaxy.state()
	var si := -1
	for i in range(g.db.systems.size()):
		if not g.galaxy.protected(i) and not g.db.is_home(i) and g.gevents.battle_planet(i) >= 0:
			si = i
			break
	return _event(si, "vharr", "concord", join, giants)

func _event(si: int, att: String, def: String, join := true, giants = null) -> Dictionary:
	var gs: Dictionary = g.galaxy.state()
	gs.owner[str(si)] = def
	gs.strength[str(si)] = 130.0
	gs.contested[str(si)] = {"att": att, "def": def, "s": 160.0, "from": si, "t": 0.0}
	var e: Dictionary = g.gevents.open(si)
	if giants != null:
		e.giants = giants
	if join:
		g.gevents.join(int(e.id), def)
	g.S.worlds[int(e.wi)].stub = false
	g.S.worlds[int(e.wi)].warships = []
	g.S.current = int(e.wi)
	g.S.player = e.p
	g.gevents.step(0.05)      # they form up
	for x in g.msiege.giants(e).values():
		x["in"] = 9.0             # past the jump in
	g.gevents.step(0.05)      # and the giants' parts are put out
	return e

func _shoot(e: Dictionary, goal: String):
	for s in g.msiege.parts(e, str(e.foe)):
		if str(s.goal) == goal:
			s.by_player = true
			g.combat.destroy(int(e.wi), s)

func test_join():
	var q = g.msiege
	var m = g.mothers
	var home := int(m.by_id("ship:vharr").si)
	var e := _siege()
	ok(q.alive(e, "vharr") and q.alive(e, "concord"), "siege: both motherships come")
	ok(not g.titans.owns(e, "vharr") and not g.titans.owns(e, "concord"), "and take the titans' places")
	ok(m.here(int(e.wi)).filter(func(x): return x.war).size() == 2 and int(m.by_id("ship:vharr").si) == int(e.si), "they are at the battle, not at home")
	var a: Vector2 = q.place(e, "vharr")
	var b: Vector2 = q.place(e, "concord")
	ok(absf(a.y - b.y) > 2000.0 and maxf(a.distance_to(e.p), b.distance_to(e.p)) < g.battle.NEAR, "one on each flank of the field")
	var rg: Dictionary = g.rocks.ring(int(e.wi))
	for c in [a, b]:
		for x in [-1440.0, 0.0, 1440.0]:
			var d: float = (c + Vector2(x, 520.0)).distance_to(rg.c)
			ok(d < float(rg["in"]) or d > float(rg.out), "clear of the belt")
	ok(m.bodies(int(e.wi)).is_empty(), "you fly over them in the battle")
	ok(q.parts(e, "vharr").size() == 9, "six batteries and three projectors; the vents are under armour (%d)" % q.parts(e, "vharr").size())
	ok(q.note(e).contains("Broodcrown"), "the board says who is there")
	# too far away, they stay out and the titans fight
	g.battle.pause(e)
	g.gevents.close(e, "concord")
	ok(int(m.by_id("ship:vharr").si) == home, "the attackers' ship goes home again")
	var far := -1
	for i in range(g.db.systems.size()):
		if q.hops(home, i) > q.HOPS and q.hops(int(m.by_id("ship:concord").si), i) > q.HOPS and not g.galaxy.protected(i) and not g.db.is_home(i) and g.gevents.battle_planet(i) >= 0 and g.S.worlds.size() > g.gevents.battle_planet(i) and not g.galaxy.state().contested.has(str(i)):
			far = i
	if far >= 0:
		var e2 := _event(far, "vharr", "concord")
		ok(q.giants(e2).is_empty() and g.titans.alive(e2, "vharr"), "out of reach, the titans fight instead")

func test_apart():
	var q = g.msiege
	var e := _siege()
	var foe := str(e.foe)
	var earned := float(e.bonds)
	_shoot(e, "mgun")
	ok(q.left(e, foe, "g") == 0 and float(e.bonds) > earned, "its batteries go one by one, and pay")
	ok(q.hud(e).text.begins_with("BREAK "), "the objective: its shields")
	_shoot(e, "mshd")
	g.gevents.step(0.05)
	ok(q.left(e, foe, "s") == 0 and q.parts(e, foe).size() == 3, "shields down, the vents open")
	var v: Dictionary = q.parts(e, foe)[0]
	ok(g.bgoals.guard(v, true) == 1.0 and g.bgoals.guard(v, false) == 0.0, "only you can finish it")
	_shoot(e, "mvent")
	ok(q.failing(e, foe) and str(e.bt.over) == "", "the last vent starts the end, and the battle is still on")
	ok(g.mothers.refusal(g.mothers.by_id("ship:" + foe)) != "", "nobody docks now")
	var n := 0
	while q.alive(e, foe) and n < 2000:
		g.gevents.step(0.1)
		n += 1
	ok(absf(n * 0.1 - q.CRIT_T) < 2.0, "it breaks up after its %d seconds (%.0f)" % [int(q.CRIT_T), n * 0.1])
	ok(str(e.bt.over) == "concord" and str(e.get("flag", "")) == "giant", "and its fleet runs")
	ok(g.mothers.lost("ship:vharr") and g.mothers.by_id("ship:vharr").is_empty() and not g.mothers.st().wrecks.is_empty(), "it is gone, its wreck stays")

func test_harbour():
	var e := _siege()
	var m = g.mothers
	var mine: Dictionary = m.by_id("ship:concord")
	ok(m.refusal(mine) == "" and m.refusal(m.by_id("ship:vharr")) != "", "you can dock at your side's in the battle, not at theirs")
	var pt: Dictionary = m.ports(int(e.wi)).filter(func(p): return str(p.mother) == "ship:concord")[0]
	ok((pt.c as Vector2) == g.msiege.place(e, "concord"), "its harbour is where it lies in the line")
	g.S.player = pt.entry
	ok(g.exchange.dock(pt) and g.msiege.on_deck() == "ship:concord", "and it takes you in")
	var was: float = g.battle.strength(e, "vharr")
	for i in range(200):
		g.msiege.aboard(0.1)
	ok(g.battle.strength(e, "vharr") < was and g.battle.live(e), "the battle goes on while you are inside")
	g.exchange._unmount()
	ok(not g.exchange.inside() and (g.S.player as Vector2).distance_to(pt.door) < 100.0 and g.battle.live(e), "and you come out into it")

func test_escape():
	var q = g.msiege
	var e := _siege()
	var pt: Dictionary = g.mothers.ports(int(e.wi)).filter(func(p): return str(p.mother) == "ship:concord")[0]
	g.S.player = pt.entry
	g.exchange.dock(pt)
	g.exchange.to_concourse()
	g.battle.set_strength(e, "concord", 1.0)
	q.aboard(0.1)
	ok(q.failing(e, "concord") and absf(q.countdown() - q.ABOARD_T) < 1.0, "its fleet breaks: ninety seconds to get off")
	for i in range(100):
		q.aboard(0.1)
	g.exchange.node._process(0.1)
	ok(g.exchange.node.alarm > 0.0 and g.exchange.node.lamp_col.r > 0.8, "red lights on the decks")
	# in time
	g.exchange.to_hangar()
	ok(q.countdown() > 70.0, "the clock runs on in the hangar")
	g.exchange._unmount()
	ok(g.battle.pod.is_empty() and q.alive(e, "concord"), "launched in time")
	var hull := int(g.S.hull_id)
	# too late: dock is refused, so put yourself back aboard
	var o: Dictionary = g.mothers.dock_opts("ship:concord")
	o["wi"] = int(e.wi)
	g.exchange._swap(g.exchange.MOTHER, o)
	var n := 0
	while q.alive(e, "concord") and n < 2000:
		q.aboard(0.1)
		n += 1
	ok(not g.exchange.inside() and g.battle.pod_on(), "out of time, a pod throws you clear")
	ok(not g.paused, "and the game outside runs again")
	n = 0
	while g.battle.pod_on() and n < 400:
		g.combat.step_player(int(e.wi), 0.05, false)
		n += 1
	ok(not g.combat.flag_down() and int(g.S.hull_id) == hull and g.combat.flag_hp() > 0.0, "you keep your ship and your life")

func test_loss():
	var m = g.mothers
	ok(m.war_k("vharr") == 1.0, "a faction with both is at full strength")
	var e := _siege()
	g.S.player = m.pos(int(e.wi), "ship")
	g.msiege.fail(e, "vharr", true)
	ok(g.msiege.breaking(int(e.wi)) and g.entrances.due().is_empty(), "no big entrance plays while one is about to blow")
	g.battle.pause(e)
	ok(m.lost("ship:vharr") and m.all().size() == 5 and m.war_k("vharr") < 1.0, "left behind while failing, it is lost all the same, and the Vharr are weaker")
	g.gevents.close(e, "concord")
	m.strategy()
	ok(m.built("ship:vharr") < 0.05, "the yards start on the next one")
	g.S.current = 0
	g.S.play_time = float(g.S.get("play_time", 0.0)) + m.BUILD_T * 0.3
	m.strategy()
	var k: float = m.built("ship:vharr")
	ok(k > 0.05 and k < 1.0 and m.by_id("ship:vharr").is_empty(), "building takes its time (%d%%)" % int(k * 100.0))
	g.S.play_time = float(g.S.play_time) + m.BUILD_T * 5.0
	m.strategy()
	var x: Dictionary = m.by_id("ship:vharr")
	ok(not x.is_empty() and str(x.name) == "Griefmother" and m.war_k("vharr") == 1.0, "a new mothership with a name of its own")
	ok(g.galaxy.owner(int(x.si)) == "vharr", "at a system they hold")
	# without you, nothing is lost for good
	var e2 := _siege(false)
	g.battle.pause(e2)
	g.gevents.close(e2)
	ok(m.all().size() == 6, "a battle you leave to the fleets costs nobody a mothership")
	# too near when it goes: hurt, never killed
	var hp: float = g.combat.flag_hp()
	g.msiege._near_blast(g.S.player)
	ok(g.combat.flag_hp() < hp and g.combat.flag_hp() >= g.combat.flag_max() * 0.19, "a near blast hurts but does not kill")

func test_war_base():
	var q = g.msiege
	var m = g.mothers
	var b: Dictionary = m.by_id("base:concord")
	var e := _event(int(b.si), "vharr", "concord")
	ok(g.galaxy.protected(int(b.si)) and g.titans.big(e), "an attack on a war base is a full siege")
	ok(str(q.giants(e).get("concord", {}).get("id", "")) == "base:concord" and q.place(e, "concord") == m.pos(int(b.wi), "base"), "the base stands where it always stood")
	ok((e.p as Vector2).distance_to(m.pos(int(b.wi), "base")) < 1300.0, "and the fleets fight beside it")
	if q.has(e, "vharr"):
		ok(q.place(e, "vharr").y > (e.p as Vector2).y, "the attackers' ship is across the field from it")
	else:
		ok(g.titans.pos(e, "vharr").y > (e.p as Vector2).y, "the attackers' titan is across the field from it")
	ok((q.field(e) + Vector2(0, q.ASIDE + 500.0)).distance_to(g.ship.border_centre()) < g.ship.border(), "with room to fly round it all")
	q.fail(e, "concord", false)
	var n := 0
	while not e.get("done", false) and n < 3000:
		g.gevents.step(0.1)
		n += 1
	ok(m.lost("base:concord") and str(g.galaxy.owner(int(b.si))) == "concord", "the base falls, the home system does not")
	g.S.current = 0
	m.strategy()
	g.S.play_time = float(g.S.get("play_time", 0.0)) + m.BUILD_T * 5.0
	m.strategy()
	ok(str(m.by_id("base:concord").get("name", "")) == str(b.name), "and is rebuilt where it stood")

func test_story():
	var got := {}
	var f1 := func(i): got["lost"] = i
	var f2 := func(i): got["over"] = i
	g.bus.mothership_lost.connect(f1)
	g.bus.siege_over.connect(f2)
	g.mothers.lose("ship:vharr", "concord", 0, Vector2.ZERO)
	var wi := int(g.universe.station_planet(int(g.mothers.by_id("ship:concord").si)))
	var e: Dictionary = g.msiege.begin(wi, "vharr", "concord", {"tag": "act3", "str_a": 140.0})
	g.S.worlds[wi].stub = false
	g.S.current = wi
	g.S.player = e.p
	g.gevents.step(0.05)
	ok(e.joined and g.msiege.alive(e, "vharr") and g.msiege.alive(e, "concord"), "a story can start one, even when the ship had been lost")
	g.msiege.fail(e, "vharr", true)
	var n := 0
	while not e.get("done", false) and n < 2000:
		g.gevents.step(0.1)
		n += 1
	ok(str(got.get("lost", {}).get("tag", "")) == "act3" and str(got.lost.id) == "ship:vharr", "it hears of the mothership's end")
	ok(bool(got.get("over", {}).get("won", false)) and str(got.over.tag) == "act3", "and of the battle's")
	g.bus.mothership_lost.disconnect(f1)
	g.bus.siege_over.disconnect(f2)

func test_saved():
	var e := _siege()
	var q = g.msiege
	_shoot(e, "mshd")
	g.gevents.step(0.05)
	var text: String = JSON.stringify(g.save.pack(g.S) if g.get("save") != null and g.save.has_method("pack") else g.S.galaxy)
	ok(text.length() > 0, "it goes into a save")
	g.battle.pause(e)
	ok(q.parts(e, str(e.foe)).is_empty(), "leave, and the ships go")
	g.S.player = e.p
	g.gevents.step(0.05)
	g.gevents.step(0.05)
	ok(q.left(e, str(e.foe), "s") == 0 and q.parts(e, str(e.foe)).size() == 9, "come back, and what you shot off is still off")
