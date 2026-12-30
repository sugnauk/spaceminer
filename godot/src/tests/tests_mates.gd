extends RefCounted
## How at home your crew are and the stories they tell you (onfoot/crew_bonds.gd,
## crew_tales.gd): the bar, the talk, every story's mission in its real place,
## the person beside you in it, and their lockers. (dev: tools/test.sh mates)

const Gen := preload("res://src/onfoot/crew_gen.gd")
const Tales := preload("res://src/onfoot/crew_tales.gd")
const CrewUI := preload("res://src/ui/crew_ui.gd")
const Talk := preload("res://src/ui/crew_talk.gd")

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_mate_words, test_mate_bar, test_mate_asks, test_mate_missions, test_mate_beside, test_mate_course, test_mate_save, test_mate_room, test_mate_talk]

func ok(c: bool, what: String):
	t.ok(c, what)

func _open_all():
	for si in range(g.db.systems.size()):
		g.progress.open_system(si)
	g.S.unlocked = g.db.planets.size()
	g.ground.st().done = 12
	g.S.contracts.active = []
	g.ground.st().active = {}
	g.crew.st().list = []
	for w in g.S.worlds:
		w.warships = []

func _fly(k: String):
	for i in range(g.db.data.HULLS.size()):
		if str(g.db.data.HULLS[i].get("key", "")) == k:
			g.S.hull_id = i
	g.ship.compute()

## Somebody of a trade who trusts you already.
func _friend(job: String, key := "mates") -> Dictionary:
	var c := Gen.roll(key + job)
	c.job = job
	c = g.crew.hire(c, 0.0)
	c.bond = g.bonds.TRUSTED
	return c

func _clean(x: String) -> bool:
	return x != "" and not "{" in x and not "}" in x and not "%" in x

func test_mate_words():
	_open_all()
	var bad: Array = []
	for job in Gen.JOBS:
		if not Tales.TRADE.has(job):
			bad.append(job)
			continue
		var s: Dictionary = Tales.TRADE[job]
		for i in range(6):
			var c := _friend(job, "words%d" % i)
			g.bonds.tale(c).at = {"wi": int(g.S.current), "place": "Somewhere"}
			var all: Array = s.end + s.home + [s.name, s.thanks]
			for sd in s.steps:
				for a in sd.ask:
					all += a
				all += sd.more + sd.again + [sd.name, sd.take, sd.yes, sd.brief, sd.won, sd.lost, str(sd.text).replace("%s", "there")]
			for x in all:
				if not _clean(g.bonds.fill(c, x)):
					bad.append(g.bonds.fill(c, x))
			g.crew.st().list = []
	ok(bad.is_empty() and Tales.TRADE.size() == Gen.JOBS.size(), "a story for every trade, with every name filled in %s" % str(bad))

func test_mate_bar():
	_open_all()
	_fly("sojourn")
	var c: Dictionary = g.crew.hire(Gen.roll("bar"), 0.0)
	var b = g.bonds
	ok(b.level(c) == 0 and b.name_of(c) == "New aboard" and not b.has_more(c), "new aboard: nothing to say yet")
	for i in range(600):
		g.crew.step(1.0, false)
	ok(absf(float(c.bond) - 20.0) < 1.0, "ten minutes together (%.1f)" % float(c.bond))
	for i in range(100):
		g.crew.step(1.0, true)
	ok(absf(float(c.bond) - 20.0) < 1.0, "sitting at a station doesn't count")
	g.bus.emit_event("contract", {"id": "x", "kind": "ground", "state": "done", "wi": 0})
	ok(absf(float(c.bond) - 32.0) < 1.0, "a job done together does (%.1f)" % float(c.bond))
	b.add(c, 40.0)
	ok(b.level(c) == 1 and b.part(c) > 0.0 and b.part(c) < 1.0, "then settled in")
	b.add(c, 9999.0)
	ok(b.level(c) == 2 and float(c.bond) == b.TRUSTED and b.stars(c) == int(c.skill), "trusted, and that is as far as time takes it")
	for i in range(5):
		b.step()
	ok(g.crew.list().has(c), "nobody leaves by themselves")

func test_mate_asks():
	_open_all()
	_fly("sojourn")
	var b = g.bonds
	var a := _friend("cook")
	var c := _friend("gunner")
	ok(b.wants(a) and not b.wants(c), "one at a time")
	var pg: Dictionary = b.page(a)
	ok(pg.say.size() == 3 and (pg.lines as Array).all(_clean) and str(pg.say[0].off) == "", "yes, tell me more, or not today")
	ok(b.answer(a, "more") == "more" and b.page(a, "more").say.size() == 2, "and what it's about")
	ok(b.answer(a, "later") == "" and not b.wants(a) and b.wants(c), "not today: they leave it, and the next one can ask")
	ok(str(b.tale(a).state) == "", "with nothing lost")
	ok(b.recall(a) and b.wants(a) and not b.wants(c), "you can bring it up yourself")
	g.ground.st().active = {"id": "g9999", "type": "clear"}
	ok(b.lock(a) != "" and str(b.page(a).say[0].off) != "" and not b.take(a), "not with another on-foot contract in hand")
	g.ground.st().active = {}
	c.hurt = 60.0
	a.hurt = 60.0
	ok(b.wanting().is_empty(), "nor when they're hurt")
	a.hurt = 0.0
	ok(b.take(a) and is_same(b.current(), a) and b.wanting().is_empty() and b.now_text(a) != "", "yes: it's in your contracts")
	b.drop(a)
	ok(str(b.tale(a).state) == "ask" and g.ground.active().is_empty() and b.current().is_empty(), "called off: back to asking")
	b.recall(a)
	pg = b.page(a)
	ok(pg.say.size() == 2 and _clean(str(pg.lines[0])), "they put it differently the second time")

## Every trade's mission is the work it says, in a place that opens.
func test_mate_missions():
	for job in Tales.TRADE:
		_open_all()
		var c := _friend(job)
		var sd: Dictionary = g.bonds.step_def(c)
		ok(g.bonds.take(c), "%s: taken" % job)
		var at: Dictionary = g.bonds.tale(c).at
		if at.is_empty():
			continue
		g.S.current = int(at.wi)
		ok(_clean(g.bonds.now_text(c)), "%s: %s" % [job, g.bonds.now_text(c)])
		if str(sd.at) == "space":
			var o: Dictionary = g.S.contracts.active[0]
			ok(str(o.kind) == str(sd.type) and int(o.planet) == int(at.wi) and float(o.reward.credits) > 0.0 and _clean(str(o.text)) and g.reputation.rival_of(o) == "" and str(g.brief.briefing(o).text) != "", "%s: %s" % [job, o.cname])
			ok(not g.jobs.target(o).is_empty(), "%s: on the maps" % job)
			if str(o.kind) == "jumpers":
				g.jobs.spawn_jumper(o)
				var s: Dictionary = g.jobs.target_ship(o)
				ok(s.get("boardjob", false) and str(s.get("crew", "")) == "pirate", "%s: a ship to board, not to blow up" % job)
				s.hp = 1.0
				s.disabled = true
				if g.boarding.board(s):
					var in_ship = g.scenes.mode_node
					ok(in_ship.allies.any(func(x): return x.has("mate")), "%s: and they come aboard it with you" % job)
					for i in range(10):
						in_ship._process(0.05)
					g.scenes.exit()
				else:
					ok(false, "%s: could not board" % job)
			else:
				ok(g.sjobs.target(o).label == "DEAD BEACON" or not o.get("spawned", false), "%s: beacons, not satellites" % job)
			g.economy.complete(o)
		else:
			var m: Dictionary = g.ground.active()
			ok(str(m.type) == str(sd.type) and float(m.reward) > 0.0 and _clean(str(m.desc)) and _clean(str(m.name)) and str(m.foe) != "", "%s: %s" % [job, m.name])
			var into: bool = g.sites.enter(str(m.site_key)) if m.has("site_key") else g.ground.board()
			var room = g.scenes.mode_node
			ok(into and room != null, "%s: %s opens" % [job, m.site])
			if room == null:
				continue
			var with: Array = room.allies.filter(func(x): return x.has("mate"))
			ok(room.vip.has("mate") if sd.get("works", false) else with.size() == 1, "%s: they walk in with you" % job)
			ok(g.comms.said.has(g.bonds.fill(c, str(sd.brief))), "%s: and say so" % job)
			for i in range(30):
				room._process(0.05)
			room.feed_suit()
			g.scenes.exit()
			g.landing.st().site = ""
			g.ground.st().active = m
			g.ground.complete()
		ok(str(g.bonds.tale(c).state) == "end" and g.bonds.wants(c), "%s: done, and they want to tell you something" % job)
		ok((g.bonds.page(c).lines as Array).all(_clean), "%s: the last of it" % job)

## They follow, they fight, and if they go down nobody dies of it.
func test_mate_beside():
	_open_all()
	var c := _friend("gunner")
	g.bonds.take(c)
	g.S.current = int(g.bonds.tale(c).at.wi)
	var m: Dictionary = g.ground.active()
	g.ground.board()
	var room = g.scenes.mode_node
	var a: Dictionary = room.allies.filter(func(x): return x.has("mate"))[0]
	var e: Dictionary = room.enemies[0]
	e.p = (a.p as Vector2) + Vector2(20, -30)
	e.hp = 5000.0
	e.state = "fight"
	for i in range(80):
		room.step_allies(0.05)
	ok(float(a.get("aim_t", -9.0)) >= 0.0 or float(a.cool) > 0.0, "they shoot at what is near you")
	a.down = true
	g.roles.squad_back(room.allies, false)
	ok(float(c.hurt) == 0.0, "down on their own mission, they aren't laid up for it")
	g.scenes.exit()
	if not g.ground.active().is_empty():
		g.ground.fail("you had to get out")
	ok(str(g.bonds.tale(c).state) == "ask" and g.crew.list().has(c) and (c.pod as Dictionary).is_empty(), "failed: they are still yours, and will ask again")

func test_mate_course():
	_open_all()
	_fly("sojourn")
	var c := _friend("engineer")
	var had: int = g.bonds.stars(c)
	var does: float = g.crew.skill("engineer")
	g.bonds.take(c)
	g.ground.complete()
	ok(g.bonds.level(c) == 2 and g.bonds.wants(c) and g.bonds.part(c) > 0.7, "the mission done, one talk to go")
	ok(g.bonds.answer(c, "thanks") == "thanks" and g.bonds.level(c) == 3, "then they are family")
	ok(g.bonds.stars(c) == had + 1 and g.crew.skill("engineer") == does + 1.0, "with a star more at their work")
	ok("star" in str(g.bonds.page(c, "thanks").gift) and not g.bonds.has_more(c), "which the talk says")
	ok(CrewUI.Card.stars(4).length() == 4, "four stars fit")
	var heard := {}
	for i in range(80):
		heard[g.crew.line(c)] = true
	ok(g.bonds.home_lines(c).any(func(l): return heard.has(l)) and g.bonds.home_lines(c).all(_clean), "and new things to say at the table")
	# a mission that vanished
	var d := _friend("medic")
	g.bonds.take(d)
	g.ground.st().active = {}
	g.bonds.step()
	ok(str(g.bonds.tale(d).state) == "ask", "a lost mission goes back to asking")

func test_mate_save():
	_open_all()
	var c := _friend("trader")
	g.bonds.take(c)
	var back: Dictionary = JSON.parse_string(JSON.stringify(c))
	g.crew.st().list = [back]
	ok(is_same(g.bonds.current(), back) and not g.bonds.along(g.ground.active()).is_empty(), "a save keeps them on their mission")
	ok(_clean(g.bonds.now_text(back)), "and its words")
	g.ground.complete()
	ok(str(g.bonds.tale(back).state) == "end", "and it still ends")
	var old: Dictionary = Gen.roll("old save")
	ok(g.bonds.level(old) == 0 and g.bonds.part(old) == 0.0 and str(g.bonds.tale(old).state) == "", "somebody hired before any of this starts at the beginning")

## Aboard: lockers by the bunks, nobody walled in, and whoever wants a word
## stands apart until you come.
func test_mate_room():
	for hull in ["sojourn", "margrave", "ox"]:
		_open_all()
		_fly(hull)
		var n: int = mini(4, g.crew.berths())
		if n < 1:
			continue
		for job in ["cook", "gunner", "medic", "pilot"].slice(0, n):
			_friend(job, hull)
		g.exchange._swap(g.exchange.HANGAR, {"wi": g.S.current, "aboard": true, "label": "ABOARD", "sub": ""})
		var room = g.exchange.node
		for i in range(8):
			room._process(0.05)
		var life = room.mates
		life.refresh()
		ok(life.lockers.size() == g.crew.aboard().size(), "%s: a locker each (%d of %d)" % [hull, life.lockers.size(), g.crew.aboard().size()])
		var cut: Array = life.places.filter(func(q): return life.way(room.player.p, q.by).is_empty())
		ok(cut.is_empty(), "%s: every place can still be walked to %s" % [hull, str(cut.map(func(q): return q.kind))])
		for i in range(900):
			life.step(0.05)
		var b: Dictionary = life.caller()
		ok(not b.is_empty() and not str(b.place.kind if b.place != null else "") in ["seat", "side"], "%s: who wants a word isn't at the table" % hull)
		if not b.is_empty():
			var nr = life.near(b.p)
			ok(nr != null and "has to say" in str(nr.label), "%s: and you can go and hear it" % hull)
		g.exchange._unmount()

func test_mate_talk():
	_open_all()
	_fly("sojourn")
	var c := _friend("navigator")
	g.exchange._swap(g.exchange.HANGAR, {"wi": g.S.current, "aboard": true, "label": "ABOARD", "sub": ""})
	var room = g.exchange.node
	var talk = CrewUI.talk(g, room, c)
	ok(talk is Talk, "walking up opens the talk")
	room.modal = talk
	room.add_child(talk)
	talk.closed.connect(func(): room.modal = null)
	ok(talk.buttons.size() == 3 and not room.hud.visible, "three answers, and nothing else on the screen")
	talk.pick("more")
	ok(talk.buttons.size() == 2, "tell me more")
	talk.pick("take")
	ok(is_same(g.bonds.current(), c) and talk.buttons.size() == 1, "yes")
	talk.pick("close")
	ok(room.modal == null, "and it closes")
	var card = CrewUI.talk(g, room, c)
	ok(not card is Talk, "after that you get their card")
	room.add_child(card)
	card.queue_free()
	g.exchange._unmount()
