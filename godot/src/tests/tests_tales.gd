extends RefCounted
## The big stories of the hand-made crew (onfoot/crew_tales_own.gd): every word
## of them, every mission played to its end, and what the endings change
## (crew_deeds.gd). (dev: tools/test.sh tales)

const Gen := preload("res://src/onfoot/crew_gen.gd")
const Own := preload("res://src/onfoot/crew_tales_own.gd")
const CrewUI := preload("res://src/ui/crew_ui.gd")

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_own_words, test_own_marlow, test_own_tock, test_own_sparrow, test_own_gus, test_own_ends, test_own_save]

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
	g.crew.st().erase("deeds")
	g.crew.st().erase("auk")
	for w in g.S.worlds:
		w.warships = []

func _clean(x: String) -> bool:
	return x != "" and not "{" in x and not "}" in x and not "%" in x

func _friend(key: String) -> Dictionary:
	var c: Dictionary = g.crew.hire(Gen.special(key), 0.0)
	c.bond = g.bonds.TRUSTED
	return c

## The next step of their story: you say yes and go there.
func _take(c: Dictionary) -> Dictionary:
	g.bonds.tale(c).rest = 0.0
	var sd: Dictionary = g.bonds.step_def(c)
	var who := "%s %d" % [str(c.special), int(g.bonds.tale(c).step) + 1]
	ok((g.bonds.page(c).lines as Array).all(_clean) and g.bonds.lock(c) == "", "%s: asked" % who)
	ok(g.bonds.take(c), "%s: taken" % who)
	var at: Dictionary = g.bonds.tale(c).at
	g.S.current = int(at.wi)
	if sd.has("sys"):
		ok(str(g.db.systems[g.db.system_of(int(at.wi))].key) == str(sd.sys), "%s: in %s" % [who, sd.sys])
	ok(_clean(g.bonds.now_text(c)), "%s: %s" % [who, g.bonds.now_text(c)])
	ok((g.bonds.page(c, "take").lines as Array).all(_clean), "%s: and where" % who)
	return g.S.contracts.active.back() if g.bonds.in_space(sd) else g.ground.active()

func _moved(c: Dictionary, n: int, what: String):
	ok(int(g.bonds.tale(c).step) == n and str(g.bonds.tale(c).state) == ("end" if n == 3 else ""), what)

func _board(what: String):
	ok(g.ground.board() and g.scenes.mode_node != null, "%s opens" % what)
	return g.scenes.mode_node

func _home(room):
	room.player.p = room.exit_p
	room.leave()
	if g.scenes.in_mode():
		g.scenes.exit()

func _run(room, secs: float):
	for i in range(int(secs / 0.05)):
		room.player.hp = room.max_hp() if room.has_method("max_hp") else 100.0
		room._process(0.05)

func test_own_words():
	_open_all()
	var bad: Array = []
	for key in Own.OWN:
		var c := _friend(key)
		var s: Dictionary = Own.OWN[key]
		g.bonds.tale(c).at = {"wi": int(g.S.current), "place": "Somewhere"}
		var all: Array = s.end + [s.name]
		for ch in s.choice:
			all += ch.after + ch.home + [ch.say, g.bonds.deeds.fill(str(ch.does))]
		for sd in s.steps:
			for a in sd.ask:
				all += a
			all += sd.more + sd.again + [sd.name, sd.take, sd.yes, sd.brief, sd.won, sd.lost, str(sd.text).replace("%s", "there")]
			for p in sd.get("talk", []):
				all += p.lines + p.say
		for x in all:
			if not _clean(g.bonds.fill(c, x)):
				bad.append(x)
		ok(s.steps.size() == 3 and s.choice.size() == 2, "%s: three missions and a choice" % key)
		g.crew.st().list = []
	ok(bad.is_empty(), "every word filled in %s" % str(bad))

## A person on a station's deck, talked to until they have nothing left to say.
func _meet(c: Dictionary, o: Dictionary):
	var key := str(o.npc)
	var opts := {"wi": int(o.planet), "label": "STATION", "sub": ""}
	g.exchange._swap(g.exchange.hall_scene(opts), opts)
	var room = g.exchange.node
	ok(room.meet != null and not room.meet.o.is_empty(), "%s waits at %s" % [key, g.bonds.station_name(int(o.planet))])
	if room.meet.o.is_empty():
		g.exchange._unmount()
		return
	room.enter_floor(room.meet.fl)
	room.player.p = room.meet.p + Vector2(0, 24)
	for i in range(6):
		room._process(0.05)
	ok(room.near is Dictionary and room.near.get("meet", false), "%s: you can walk up" % key)
	room.interact()
	var talk = room.modal
	ok(talk != null and talk.buttons.size() >= 1, "%s: and talk" % key)
	var n := 0
	while is_instance_valid(talk) and not talk.gone and n < 9:
		ok((talk.now.lines as Array).all(_clean), "%s: %s" % [key, str(talk.now.lines[0]).left(40)])
		talk.pick(str(talk.now.say[0].act))
		n += 1
	ok(n == g.bonds.steps(c)[int(g.bonds.tale(c).step) - 1].talk.size(), "%s: %d pages" % [key, n])
	g.exchange._unmount()

func test_own_marlow():
	_open_all()
	var c := _friend("marlow")
	_meet(c, _take(c))
	_moved(c, 1, "Harrow has told you")
	_take(c)
	var room = _board("the Kettledrum")
	ok("log" in room.objective_text(), "the log, not a data core: %s" % room.objective_text())
	room.player.p = room.objective.p + Vector2(0, 20)
	room.update_near()
	ok("galley log" in room.prompt, room.prompt)
	room.interact()
	_run(room, 0.3)
	ok(room.objective.taken, "taken")
	_run(room, 0.2)
	_home(room)
	_moved(c, 2, "the log is aboard")
	_take(c)
	ok(not g.dens.hostile("kitchens"), "her guns let a guest in")
	room = _board("supper")
	ok(room.enemies.is_empty() and room.watch.size() > 3, "nobody has a gun out (%d guards)" % room.watch.size())
	ok(not room.fire(), "neither do you")
	_run(room, 1.0)
	var way: Array = room.path_to(room.player.p, room.at_deck(room.TABLE) + Vector2(0, 26))
	ok(way.size() > 1, "you can walk to her table")
	room.player.p = room.at_deck(room.TABLE) + Vector2(0, 26)
	room.update_near()
	room.interact()
	ok(room.ph == "table" and room.talk != null, "you sit down")
	var n := 0
	while room.ph == "table" and n < 9:
		ok(room.talk.now.has("lines") and (room.talk.now.lines as Array).all(_clean), "she says: %s" % str(room.talk.now.get("lines", [""])[0]).left(30))
		room.talk.pick(str(room.talk.now.say[0].act))
		n += 1
	ok(room.ph == "out" and room.enemies.size() > 3 and room.watch.is_empty(), "supper is over (%d of them)" % room.enemies.size())
	ok(not room.objective.done, "and you are not out yet")
	ok(room.path_to(room.player.p, room.exit_p).size() < 2, "with the ramp shut")
	for e in room.enemies:
		e.dead = true
	room.squads = 0
	room.player.p = room.gate_box.get_center() + Vector2(0, -60)
	_run(room, 2.5)
	ok(room.gate >= 1.0 and room.path_to(room.player.p, room.exit_p).size() > 1, "Tansy lifts the shutter, and the way is open")
	room.player.p = room.exit_p
	_run(room, 0.2)
	ok(room.objective.done, "back at the ship")
	_home(room)
	_moved(c, 3, "and he has something to ask")
	ok(g.dens.hostile("kitchens") or not g.orgs.hostile(str(g.dens.DENS.kitchens.org)), "no longer a guest")

func test_own_tock():
	_open_all()
	var c := _friend("tock")
	var o := _take(c)
	g.jobs.step(int(o.planet), o.site, 0.1)
	ok("MASTER CLOCK" in str(g.jobs.target(o).label), str(g.jobs.target(o).label))
	g.economy.complete(o)
	_moved(c, 1, "the clock is in one piece")
	_take(c)
	var room = _board("the time office")
	ok(room.charges_left() == 3 and "Punch" in room.objective_text(), room.objective_text())
	var dark: float = room.CrewSite.lamp(room, [Color.WHITE, 1.0, 1.0], room.objective.charges[0].p)[1]
	for ch in room.objective.charges:
		room.player.p = ch.p + Vector2(0, 20)
		room.update_near()
		ok(room.near is Dictionary and str(room.near.kind) == "charge" and "Wake" in room.prompt, room.prompt)
		room.plant(ch)
	ok(float(room.CrewSite.lamp(room, [Color.WHITE, 1.0, 1.0], room.objective.charges[0].p)[1]) > dark, "each one brings the lamps back")
	_run(room, 0.3)
	ok(room.objective.done, "all three awake")
	_home(room)
	_moved(c, 2, "ready for payday")
	_take(c)
	room = _board("four minutes to")
	ok(room.allies.size() == 4, "Tock and three cross machines beside you (%d)" % room.allies.size())
	ok("4:00" in room.objective_text(), room.objective_text())
	var came := 0
	for i in range(2420):
		room.player.hp = 1.0e6
		room.step_mission(0.1)
		came = maxi(came, room.alive())
		if i % 100 == 99:
			for e in room.enemies:
				e.dead = true
	ok(came > 1, "scavengers came")
	ok(room.objective.done, "it strikes at four minutes and not before")
	_home(room)
	_moved(c, 3, "payday")

func test_own_sparrow():
	_open_all()
	var c := _friend("sparrow")
	var o := _take(c)
	var mj = g.mjobs
	mj.step(o, int(o.planet), o.site + Vector2(3000, 0), 0.1)
	ok(str(mj.prey(o).model) == "vx_ship_percheron" and str(o.st) == "wait", "a Haddon hauler, doing its rounds")
	mj.step(o, int(o.planet), mj.prey(o).p + Vector2(500, 0), 0.1)
	ok(str(o.st) == "run", "it runs")
	mj.step(o, int(o.planet), mj.prey(o).p + Vector2(700, 0), 5.0)
	ok(float(o.done) == 0.0, "too far off to read")
	for i in range(800):
		if g.S.contracts.active.has(o):
			mj.step(o, int(o.planet), mj.prey(o).p + Vector2(250, 0), 0.05)
	_moved(c, 1, "close behind it for half a minute, and you have the papers")
	o = _take(c)
	g.jobs.spawn_jumper(o)
	var s: Dictionary = g.jobs.target_ship(o)
	ok(str(s.model) == "vx_ship_drover" and s.get("boardjob", false), "the Little Auk, to board and not to blow up")
	s.hp = 1.0
	s.disabled = true
	ok(g.boarding.board(s), "aboard her")
	if g.scenes.in_mode():
		ok(g.scenes.mode_node.allies.any(func(x): return x.has("mate")), "with Sparrow")
		_run(g.scenes.mode_node, 0.3)
		g.scenes.exit()
	g.economy.complete(o)
	_moved(c, 2, "she has her ship")
	for w in g.S.worlds:
		w.warships = []
	o = _take(c)
	g.S.player = o.site
	g.jobs.step(int(o.planet), g.S.player, 0.1)
	var l: Array = g.jobs.convoy(o)
	ok(l.size() == 1 and str(l[0].name) == "The Little Auk" and (l[0].p as Vector2).distance_to(o.site) < 200.0, "one ship, setting off from the rim")
	ok(str(g.jobs.target(o).label) == "THE LITTLE AUK", "marked by her name")
	var from: float = g.jobs.convoy_progress(o)
	var secs := 0.0
	while g.S.contracts.active.has(o) and secs < 900.0:
		var there: Array = g.jobs.convoy(o)
		if not there.is_empty():
			g.S.player = there[0].p
			there[0].hp = g.combat.hp_cap(there[0])
		for r in g.S.worlds[int(o.planet)].warships.filter(func(x): return str(x.get("fac", "")) == "rust"):
			g.S.worlds[int(o.planet)].warships.erase(r)
		g.jobs.step(int(o.planet), g.S.player, 0.25)
		secs += 0.25
	ok(from < 0.1 and secs < 420.0, "home in %d seconds" % int(secs))
	_moved(c, 3, "down, in the same bay")
	# lost
	g.bonds.tale(c).merge({"state": "", "step": 0}, true)
	o = _take(c)
	mj.step(o, int(o.planet), o.site, 0.1)
	mj.step(o, int(o.planet), o.site, 0.1)
	mj.prey(o).hp = float(o.hp) * 0.5
	mj.step(o, int(o.planet), o.site, 0.1)
	ok(not g.S.contracts.active.has(o) and str(g.bonds.tale(c).state) == "ask", "fire on it and it's off, to be asked again")

func test_own_gus():
	_open_all()
	var c := _friend("gus")
	var o := _take(c)
	var mj = g.mjobs
	mj.step(o, int(o.planet), o.site + Vector2(600, 0), 0.1)
	mj.step(o, int(o.planet), o.site + Vector2(600, 0), 0.1)
	g.S.velocity = Vector2.ZERO
	for i in range(4000):
		if g.S.contracts.active.has(o):
			mj.step(o, int(o.planet), mj.prey(o).p + Vector2(600, 0), 0.05)
	_moved(c, 1, "followed home")
	_meet(c, _take(c))
	_moved(c, 2, "Hessil has told you")
	var m := _take(c)
	ok(str(m.type) == "nest" and float(m.reward) > 0.0, "a nest")
	var room = _board("the Listening Bed")
	ok("Fern" in room.objective_text() and not "egg" in room.objective_text(), room.objective_text())
	ok(room.allies.any(func(x): return x.has("mate")), "Gus is with you")
	var spots: Array = room.uses.filter(func(u): return str(u.k) == "royal")
	ok(spots.size() == 1, "one Fern (%d)" % spots.size())
	for e in room.enemies:
		e.dead = true
	if spots.size() == 1:
		room.used(spots[0])
		ok(not room.carry.is_empty() and "Fern" in room.objective_text(), "on your back: %s" % room.objective_text())
		room._egg_lost()
		ok(not room.carry.is_empty() and room.alarm, "she never hatches, but everybody hears")
		_run(room, 0.3)
		room.win("Fern is home")
		ok(not room.TOLD.egg.any(func(x): return g.comms.said.has(x)), "nobody calls her an egg")
	g.scenes.exit()
	g.ground.st().active = m
	g.ground.complete()
	_moved(c, 3, "home, in her pot")

## Both ends of every story, picked on the talk itself.
func test_own_ends():
	for key in Own.OWN:
		for i in range(2):
			_open_all()
			var c := _friend(key)
			g.bonds.tale(c).merge({"state": "end", "step": 3}, true)
			var pg: Dictionary = g.bonds.page(c)
			ok(pg.say.size() == 2 and pg.say.all(func(x): return _clean(str(x.does)) and str(x.off) == ""), "%s: two ways it can go" % key)
			var cr := float(g.S.credits)
			var n: int = g.crew.list().size()
			ok(g.bonds.answer(c, "pick%d" % i) == "pick%d" % i and g.bonds.deeds.of(key) == i, "%s: %s" % [key, pg.say[i].text])
			pg = g.bonds.page(c, "pick%d" % i)
			ok((pg.lines as Array).all(_clean) and pg.say.size() == 1, "%s: and what they say to it" % key)
			ok(g.bonds.answer(c, "pick%d" % (1 - i)) == "" and g.bonds.deeds.of(key) == i, "%s: once" % key)
			var leaves: bool = Own.OWN[key].choice[i].get("leaves", false)
			ok(g.crew.list().has(c) != leaves, "%s: %s" % [key, "gone" if leaves else "still yours"])
			if not leaves:
				ok(g.bonds.level(c) == 3 and g.bonds.home_lines(c).size() > 0, "%s: family" % key)
			match "%s%d" % [key, i]:
				"marlow0":
					ok(g.bonds.stars(c) == int(c.skill) + 2, "a star more than family")
				"marlow1":
					ok(g.crew.list().size() == n + 1 and g.crew.list().any(func(x): return str(x.name).begins_with("Tansy")), "Tansy is aboard")
				"tock0":
					var there: int = range(g.db.planets.size()).filter(func(w): return str(g.db.systems[g.db.system_of(w)].key) == "abandoned_works")[0]
					ok(g.bonds.deeds.mended(there) and not g.bonds.deeds.mended(0), "mended free at the Works, and only there")
				"tock1", "sparrow1":
					ok(float(g.S.credits) > cr, "paid %d" % int(float(g.S.credits) - cr))
				"sparrow0":
					g.bonds.deeds.step()
					ok(float(g.S.credits) == cr, "no run yet")
					g.crew.st().clock = float(g.crew.st().clock) + g.bonds.deeds.HAUL_EVERY + 1.0
					g.bonds.deeds.step()
					ok(float(g.S.credits) > cr, "the Auk pays")
				"gus0":
					var off := range(400).filter(func(_x): return g.bonds.deeds.warned()).size()
					ok(off > 140 and off < 260 and g.bonds.deeds.sight_k("vharr") < 1.0 and g.bonds.deeds.sight_k("rust") == 1.0, "half the ambushes (%d of 400)" % off)
				"gus1":
					ok(g.bonds.deeds.homely() == 2.0 and not g.bonds.deeds.warned(), "twice as quick to settle")
	# no berth for Tansy
	_open_all()
	var c := _friend("marlow")
	g.bonds.tale(c).merge({"state": "end", "step": 3}, true)
	while g.crew.list().size() < g.crew.MOST:
		g.crew.hire(Gen.roll("full%d" % g.crew.list().size()), 0.0)
	ok(str(g.bonds.page(c).say[1].off) != "" and g.bonds.answer(c, "pick1") == "" and str(g.bonds.tale(c).state) == "end", "no place for Tansy: the choice waits")

func test_own_save():
	_open_all()
	var c := _friend("sparrow")
	var o := _take(c)
	g.mjobs.step(o, int(o.planet), o.site, 0.1)
	var back: Dictionary = JSON.parse_string(JSON.stringify(o))
	ok(str(back.way) == "chase" and g.mjobs.mine(back) and g.mjobs.steps(back, true, "Go").size() == 4, "a save keeps it")
	ok(not str(g.brief.briefing(o)).is_empty() and g.jobs.progress_of(o) == 0.0, "a briefing for it")
	g.bonds.drop(c)
	ok(str(g.bonds.tale(c).state) == "ask" and not g.S.contracts.active.has(o), "called off, nothing lost")
