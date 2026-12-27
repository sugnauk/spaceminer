extends RefCounted
## What your deeds leave behind (galaxy/legacy.gd): wreck fields, what crowds
## say (stations/crowd_talk.gd) and the friends who come when you are losing.

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_wreck_fields, test_wreck_salvage, test_gossip, test_crowd_talk, test_deed_hooks, test_mothership_lost, test_rescue, test_relief]

func ok(c: bool, what: String):
	t.ok(c, what)

func _kill(p: Vector2, fac := "rust", by_you := true):
	var s: Dictionary = g.combat.spawn(int(g.S.current), fac, "fighter", p)
	s.by_player = by_you
	g.combat.destroy(int(g.S.current), s)

func _systems(key: String) -> int:
	return g.db.system_by_key(key)

func test_wreck_fields():
	t.fresh()
	var L = g.legacy
	var at := Vector2(4000, 1500)
	g.S.player = at
	for i in range(L.FIGHT_N - 1):
		_kill(at + Vector2(i * 60, 0))
	ok(L.fields(0).is_empty(), "a skirmish leaves no field")
	_kill(at)
	ok(L.fields(0).size() == 1 and (L.fields(0)[0].p as Vector2).distance_to(at) < 120.0, "four ships down leave their wrecks where they fell")
	ok(int(L.fields(0)[0].n) == 4 and str(L.fields(0)[0].a) == "rust", "it knows whose and how many")
	for i in range(4):
		_kill(at + Vector2(200, i * 20))
	ok(L.fields(0).size() == 1 and int(L.fields(0)[0].n) == 8, "more fighting there adds to it")
	g.S.player = Vector2(100, 0)
	for i in range(6):
		_kill(Vector2(100, 40))
	ok(L.fields(0).size() == 1, "the station keeps its own space clear")
	g.S.player = Vector2(-5000, 5000)
	for i in range(6):
		_kill(at)
	ok(int(L.fields(0)[0].n) == 8, "ships lost far from you are not your fight")
	# a battle's wrecks outlast a small fight's
	var b: Dictionary = L.leave(0, g.bfields.spot(int(g.S.current)), "battle", "BATTLE OF TEST", 40, "vharr", "concord")
	g.S.play_time = float(g.S.play_time) + L.FADE + 10.0
	L._trim(0)
	ok(L.fields(0) == [b], "a small fight is cleared away in time, a battlefield stays")
	for i in range(8):
		L.leave(0, Vector2(6000 + i * 1000, 0), "fight", "F", 4, "rust")
	ok(L.fields(0).size() == L.MAX_WI and L.fields(0).has(b), "a planet keeps only so many, the battle among them")
	for w in range(1, 12):
		for i in range(4):
			L.leave(w, Vector2(6000 + i * 1000, 0), "battle", "BATTLE OF A PLACE WITH A NAME", 80, "rust", "vharr")
	var bytes: int = var_to_str(L.st()).length()
	ok(L.st().fields.size() == L.MAX and bytes < 8000, "all of it stays small in the save (%d fields, %d bytes)" % [L.st().fields.size(), bytes])

func test_wreck_salvage():
	t.fresh()
	var L = g.legacy
	var J = g.junk
	var at := Vector2(4000, 1500)
	var f: Dictionary = L.leave(0, at, "battle", "BATTLE OF TEST", 40, "vharr", "concord")
	var jf: Dictionary = L.junk_field(f)
	ok(jf.pieces.size() == 5 and J.all_fields(0).has(jf), "a battlefield has pieces to salvage")
	ok(J.marks(0).has(jf), "and is on your map without a scan")
	var h: Dictionary = jf.pieces[1]
	ok(J.piece(str(h.id)) == h and g.salvage.hulk(str(h.id)) != {}, "salvage finds a piece by its id")
	g.salvage.strip_all(h)
	ok(g.salvage.stripped(str(h.id)) and J.left(jf) == 4, "it can be cut up")
	J.prune()
	ok(not g.salvage.st().hulks.has(str(h.id)) and int(f.cut) == 2, "the save keeps one bit for it")
	ok(L.junk_field(f).pieces.size() == 4 and J.piece(str(h.id)).is_empty(), "and it is gone")
	g.S.play_time = float(g.S.play_time) + J.RESPAWN * 3.0
	J.prune()
	ok(L.junk_field(f).pieces.size() == 4, "for good")
	var part: Dictionary = L.junk_field(f).pieces[0]
	g.salvage.scrape(part, 0)
	ok(g.salvage.st().hulks.has(str(part.id)), "a half cut piece is remembered")
	L.remove(f)
	J.prune()
	ok(not g.salvage.st().hulks.keys().any(func(k): return str(k).begins_with("junk:w")), "a field that goes takes its records with it")

func test_gossip():
	t.fresh()
	var L = g.legacy
	var home: int = g.db.system_of(0)
	ok(L.gossip(home).is_empty(), "nobody talks about a stranger")
	L.deed("battle", home, "concord", "rust", 5)
	var here: Array = L.gossip(home)
	ok(not here.is_empty() and here.any(func(x): return x.tone == "pro"), "a Concord station is proud of a battle won for it")
	ok(here.any(func(x): return str(x.line).contains(str(g.db.systems[home].name))), "they name the place")
	var hold := _systems("clan_hold")
	var j: int = L.jumps_to(hold, home)
	ok(j > 0 and L.gossip(hold).is_empty(), "word has not reached the Clans yet (%d jumps)" % j)
	g.S.play_time = float(g.S.play_time) + L.WORD_T * j + 1.0
	var there: Array = L.gossip(hold)
	ok(not there.is_empty() and there.all(func(x): return x.tone == "con"), "when it does, they hold it against you")
	g.S.play_time = float(g.S.play_time) + 3600.0 * 24.0
	ok(L.gossip(home).is_empty(), "old news dies down")
	# every line there is reads right
	L.clear()
	var bad: Array = []
	for k in L.TALK:
		for tone in L.TALK[k]:
			for l in L.TALK[k][tone]:
				for s in l:
					var x: String = L.fill(str(s), {"si": 0, "f": "concord", "x": "rust", "n": 3, "a": "Rook \"Ash\""})
					if x.contains("{") or x.length() > 90:
						bad.append(x)
	ok(bad.is_empty(), "every line fills in and fits a bubble %s" % str(bad))
	var flags := {}
	for c in g.db.data.STORIES.values():
		for s in c.steps:
			for o in s.get("ask", {}).get("options", []):
				flags[str(o.flag)] = true
		for o in c.finale:
			flags[str(o.flag)] = true
	ok(flags.keys().all(func(x): return L.STORY_TALK.has(x)), "every story decision has something said about it %s" % str(flags.keys().filter(func(x): return not L.STORY_TALK.has(x))))
	for i in range(60):
		L.deed("work", home, "concord", "", 1, str(i))
	L.deed("titan", home, "concord", "vharr")
	ok(L.st().deeds.size() == L.DEEDS and str(L.st().deeds.back().k) == "titan", "it remembers the biggest thirty")

func test_crowd_talk():
	t.fresh()
	var L = g.legacy
	var CrowdTalk := preload("res://src/stations/crowd_talk.gd")
	var home: int = g.db.system_of(0)
	var c = CrowdTalk.new(g, home, func(p): return p)
	var a := {"p": Vector2(50, 0), "state": "idle", "talk": null}
	var b := {"p": Vector2(65, 0), "state": "talk", "talk": a}
	a.talk = b
	for i in range(600):
		c.step(0.1, Vector2.ZERO, [a, b])
	ok(c.said == 0, "a crowd with nothing to say is quiet")
	L.deed("titan", home, "concord", "vharr")
	c.pool_t = 0.0
	c.wait = 0.0
	c.step(0.1, Vector2.ZERO, [a, b])
	ok(c.said == 1 and not c.cur.is_empty() and a.has("heed"), "someone you pass says something about you")
	var had_back: bool = str(c.cur.back) != ""
	for i in range(80):
		c.step(0.1, Vector2.ZERO, [a, b])
	ok(not had_back or (c.said == 2 and is_same(c.cur.get("who", b), b)), "and the one with them answers")
	c.step(0.1, Vector2.ZERO, [a, b], true)
	ok(c.cur.is_empty() and not a.has("heed") and not b.has("heed"), "they stop when a shop card opens")
	var before: int = c.said
	for i in range(1800):
		c.step(0.1, Vector2(900, 0), [a, b])
	ok(c.said == before, "nobody shouts across the hall")
	c.free()

func test_deed_hooks():
	t.fresh()
	var L = g.legacy
	var o := {"id": 1, "faction": "concord", "kind": "convoy", "foe": "rust", "planet": 0, "tier": 1, "res": -1, "n": 1, "reward": {"credits": 10.0, "items": {}, "rep": 1.0}, "text": ""}
	g.S.contracts.active.append(o)
	g.economy.complete(o)
	ok(L.st().deeds.size() == 1 and str(L.st().deeds[0].k) == "convoy" and int(L.st().helped.concord) == 1, "a mission done is a deed and a favour")
	L.st().deeds.clear()
	g.law.report("murder", 0, Vector2.ZERO, {"victim": "concord", "witnessed": false})
	var unseen: int = L.st().deeds.size()
	g.law.report("murder", 0, Vector2.ZERO, {"victim": "concord", "witnessed": true})
	ok(unseen == 0 and L.st().deeds.size() == 1, "a crime is talked about only when somebody saw it")
	L.on_story("roake_free", 0)
	ok(L.gossip(0).any(func(x): return str(x.line).contains("Roake")), "a story decision gets round")

func test_mothership_lost():
	t.fresh()
	var L = g.legacy
	g.mothers.st()["wrecks"] = [{"model": "vx_mother_vharr", "wi": 0, "p": [-2500.0, 900.0], "t": 0.0}]
	L._on_mothership({"id": "ship:vharr", "name": "Broodcrown", "fac": "vharr", "by": "concord", "wi": 0, "you": true})
	ok(L.fields(0).size() == 1 and L.fields(0)[0].p == Vector2(-2500, 900) and L.junk_field(L.fields(0)[0]).pieces.size() == 6, "a mothership leaves its wreckage where it died")
	ok(L._hulls(L.fields(0)[0]).size() > 6, "with its escorts' hulls round it")
	ok(L.gossip(g.db.system_of(0)).any(func(x): return str(x.line).contains("Broodcrown")), "and is talked about by name")

func _losing(fac := "vharr") -> Array:
	g.S.player = Vector2(5000, 0)
	var foes: Array = []
	for i in range(3):
		foes.append(g.combat.spawn(0, fac, "fighter", g.S.player + Vector2(300, i * 60)))
	g.S.flag_hp = g.combat.flag_max() * 0.2
	return foes

func test_rescue():
	t.fresh()
	var L = g.legacy
	_losing()
	L.step(1.0)
	ok(L.wing().is_empty(), "nobody comes for a pilot who never helped (Concord standing %d)" % int(g.factions.standing("concord")))
	L.help("concord", L.HELPED)
	g.S.flag_hp = g.combat.flag_max() * 0.9
	L.step(1.0)
	ok(L.wing().is_empty(), "or while you are doing fine")
	g.S.flag_hp = g.combat.flag_max() * 0.2
	L.step(1.0)
	ok(L.wing().size() == 2 and g.comms.said.size() > 0, "losing, with friends near: a wing jumps in and calls you")
	ok(L.wing().all(func(s): return g.combat.foe_of_player(s) == false), "on your side")
	var foe: Dictionary = L.attackers()[0]
	for i in range(40):
		g.merc.step_wing(g.world(), 0.1)
	ok(L.wing().any(func(s): return int(s.tid) >= 0) and foe != {}, "they go for whoever is after you")
	for s in L.attackers():
		g.world().warships.erase(s)
	for i in range(12):
		L.step(1.0)
	ok(L.wing().is_empty(), "and go home once the sky is clear")
	_losing()
	L.step(1.0)
	ok(L.wing().is_empty(), "not every few minutes")
	g.S.play_time = float(g.S.play_time) + L.AID_COOL + 1.0
	L.step(1.0)
	ok(L.wing().size() == 2, "but again later")
	var save: Dictionary = g.S.duplicate(true)
	L.store_migrate(save, 0)
	ok(save.worlds[0].warships.all(func(x): return int(x.get("ally_job", -1)) != L.AID_ID), "a wing does not stay in a save")
	g.travel(1)
	L.step(1.0)
	ok(not g.S.worlds[0].warships.any(func(x): return int(x.get("ally_job", -1)) == L.AID_ID), "nor behind when you leave")
	# not against the law, nor against their own
	t.fresh()
	L.help("concord", 9)
	var foes := _losing("concord")
	for f in foes:
		f.aggro = true
	L.step(1.0)
	ok(L.wing().is_empty(), "never against their own ships")

func test_relief():
	t.fresh()
	var L = g.legacy
	var si: int = g.db.system_of(0)
	var gs: Dictionary = g.galaxy.state()
	gs.owner[str(si)] = "concord"
	gs.strength[str(si)] = 100.0
	gs.known[str(si)] = 1
	gs.contested[str(si)] = {"att": "vharr", "def": "concord", "s": 110.0, "from": si, "t": 0.0}
	var e: Dictionary = g.gevents.open(si)
	g.gevents.join(int(e.id), "concord")
	g.S.player = g.bfields.spot(int(g.S.current)) + Vector2(300, 0)
	g.battle.step(e, 0.1)
	ok(g.battle.live(e), "a fleet battle is on")
	g.battle.set_strength(e, "concord", float(e.bt.s0.concord) * 0.4)
	L.step(1.0)
	ok(str(e.get("relief", "")) == "", "with no friends, no third fleet")
	g.S.standing["rust"] = 30.0
	L.help("rust", L.HELPED)
	var war: bool = g.diplomacy.factions_at_war("rust", "concord")
	if war:
		g.diplomacy.rel("rust", "concord").state = "peace"
	L.step(1.0)
	ok(str(e.get("relief", "")) == "rust", "the Clans you helped join the Concord line")
	ok(g.battle.frac(e, "concord") > 0.55, "your side gets its strength back (%.2f)" % g.battle.frac(e, "concord"))
	var clan: Array = g.battle.ships(e, "concord").filter(func(s): return str(s.fac) == "rust")
	ok(clan.size() == L.RELIEF_SHIPS.size() and clan.all(func(s): return s.get("pact", false)), "in their own ships, on your side")
	var was: float = g.battle.strength(e, "concord")
	g.battle.set_strength(e, "concord", float(e.bt.s0.concord) * 0.4)
	L.step(1.0)
	ok(was > 0.0 and g.battle.frac(e, "concord") < 0.45, "once a battle")
	# it ends, and its wrecks stay
	e.kills = 5
	g.battle.rout(e, "vharr")
	g.battle.finish(e)
	ok(L.fields(0).size() == 1 and str(L.fields(0)[0].name).begins_with("BATTLE OF"), "the battlefield is still there afterwards")
	ok(int(L.fields(0)[0].n) >= 4 and str(L.st().deeds.back().k) == "battle", "and people know you were in it (%d lost)" % int(L.fields(0)[0].n))
