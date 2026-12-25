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
	return [test_own_words, test_own_marlow, test_own_tock, test_own_sparrow, test_own_gus, test_own_bartholomew, test_own_hexley, test_own_ginger, test_own_solenne, test_own_fennel, test_own_velvet, test_own_nightshift, test_own_ends, test_own_save]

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
	g.crew.st().erase("licence")
	g.S.credits = 5.0e7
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

## On foot on a planet: land, go up to what you came for and take it.
func _fetch(c: Dictionary, word: String):
	var m := _take(c)
	g.S.current = int(m.wi)
	ok(g.sites.enter(str(m.site_key), 0), "%s: down" % word)
	var room = g.sites.scene()
	ok(room != null and str(room.objective.kind) == "fetch" and word in room.objective_text(), "%s: %s" % [word, room.objective_text()])
	ok(room.allies.any(func(x): return x.has("mate")), "%s: together" % word)
	ok(not room.blocked(room.objective.p, 7.0) and room.path_to(room.player.p, room.objective.p).size() > 0, "%s: you can walk to it" % word)
	for e in room.enemies:
		e.dead = true
	room.player.p = room.objective.p + Vector2(0, 16)
	room.update_near()
	ok(room.near is Dictionary and str(room.near.kind) == "sf_fetch", "%s: %s" % [word, room.prompt])
	room.interact()
	_run(room, 0.2)
	ok(room.objective.done and "ship" in room.objective_text(), "%s: taken" % word)
	g.scenes.exit()
	g.ground.st().active = m
	g.ground.complete()

func _core(c: Dictionary, word: String):
	_take(c)
	var room = _board(word)
	ok(word in room.objective_text(), room.objective_text())
	room.player.p = room.objective.p + Vector2(0, 20)
	room.update_near()
	room.interact()
	_run(room, 0.3)
	_home(room)

## A healer's rounds with nobody from the Thessil in it.
func _rounds(c: Dictionary):
	var o := _take(c)
	ok(not o.has("kith") and int(o.n) >= 3, "rounds of %d ships" % int(o.n))
	var tj = g.tjobs
	g.S.velocity = Vector2.ZERO
	for i in range(4000):
		if not g.S.contracts.active.has(o):
			break
		var sp: Dictionary = tj.urgent(o)
		for x in g.S.worlds[int(o.planet)].warships.filter(func(w): return str(w.fac) == "rust"):
			g.S.worlds[int(o.planet)].warships.erase(x)
		g.S.player = sp.p if not sp.is_empty() else o.site
		tj.step(o, int(o.planet), g.S.player, 0.1)
		if i == 1:
			ok(str(tj.ships(o)[0].model) == str(g.bonds.step_def(c).model), "in their own ships")
	ok(not g.S.contracts.active.has(o), "everybody seen to")

func test_own_bartholomew():
	_open_all()
	var c := _friend("bartholomew")
	_fetch(c, "ward tags")
	_moved(c, 1, "thirty nine of forty")
	_take(c)
	var room = _board("the company store")
	ok("Matron" in room.objective_text(), room.objective_text())
	for ch in room.objective.charges:
		room.plant(ch)
	_run(room, 0.3)
	_home(room)
	_moved(c, 2, "the night staff is up")
	_take(c)
	room = _board("Hollis Deep")
	ok("Wyn" in room.objective_text(), room.objective_text())
	room.crew.following = true
	ok("back" in room.objective_text(), room.objective_text())
	for e in room.enemies:
		e.dead = true
	room.crew.p = room.exit_p
	room.player.p = room.exit_p
	_run(room, 0.2)
	_home(room)
	_moved(c, 3, "bed forty is green")

func test_own_hexley():
	_open_all()
	var c := _friend("hexley")
	_rounds(c)
	_moved(c, 1, "it is the tonic")
	_core(c, "sealed file")
	_moved(c, 2, "six hundred names")
	var m := _take(c)
	for plan in 2:                       # the prison ship is one of two
		m.map = plan
		_operation(plan)
	m.erase("map")
	g.ground.st().active = m
	g.ground.complete()
	_moved(c, 3, "he will live")

func _operation(plan: int):
	var room = _board("prison ship %d" % (plan + 1))
	ok(room.second() == (plan == 1), "on plan %d" % (plan + 1))
	ok("Corrie" in room.objective_text(), room.objective_text())
	var at: int = range(room.cells.size()).filter(func(i): return str(room.cells[i].kind) == "target")[0]
	var bed: Dictionary = room.cells[at]
	room.unlock(at)
	ok(is_same(room.bed, bed) and room.hostages.is_empty(), "he can't be moved")
	ok("doctor" in room.objective_text(), room.objective_text())
	for e in room.enemies:
		e.dead = true
	room.player.p = room.clear_spot(bed.p + Vector2(0, 60.0 if bed.north else -60.0))
	for x in room.allies:
		x.p = room.player.p
	room._step_job(0.05)
	ok(not room.doc.is_empty() and room.allies.is_empty() and room.alarm, "the doctor gets to work, and everybody hears")
	room._step_job(1.0)
	var had := float(room.objective.work)
	var e: Dictionary = room.spawn_enemy(room.player.p, 0, "")
	room._step_job(1.0)
	ok(room.jam and float(room.objective.work) == had and "door" in room.objective_text(), room.objective_text())
	e.dead = true
	var came := 0
	for i in range(1700):
		room.player.hp = 1.0e6
		room.step_mission(0.05)
		came = maxi(came, room.alive())
		for x in room.enemies:
			x.dead = true
	ok(came >= 2, "guards came for the door (%d)" % came)
	ok(room.objective.get("cured", false) and room.hostages.size() == 1 and room.allies.size() == 1, "done, and both on their feet")
	room.hostages[0].p = room.hatch
	room._step_job(0.05)
	ok(room.objective.done, "out")
	g.scenes.exit()

func test_own_ginger():
	_open_all()
	var c := _friend("ginger")
	var o := _take(c)
	ok(g.dens.found("liner") and int(o.planet) == int(g.dens.one("liner").wi) and (o.site as Vector2).distance_to(g.dens.pos("liner")) < 1.0, "a course to the Last Call")
	g.jobs.step(int(o.planet), o.site, 0.1)
	g.pit.settle(0, false, 100.0, 0.0)
	ok(g.S.contracts.active.has(o), "losing does not count")
	g.pit.settle(0, true, 100.0, 0.0)
	_moved(c, 1, "a win in the pit")
	_meet(c, _take(c))
	_moved(c, 2, "Nan has said her piece")
	_take(c)
	var room = _board("Dock Four")
	ok(room.allies.size() == 3 and "5:00" in room.objective_text() and "shift bell" in room.objective_text(), "%s (%d beside you)" % [room.objective_text(), room.allies.size()])
	for i in range(3020):
		room.player.hp = 1.0e6
		room.step_mission(0.1)
		if i % 100 == 99:
			for e in room.enemies:
				e.dead = true
	ok(room.objective.done, "the shift bell")
	_home(room)
	_moved(c, 3, "the hour is up")
	g.bonds.deeds.st().ginger = 0             # and from then on, wherever you hold a place
	g.ground.st().active = {"id": "x1", "type": "defend", "foe": "bandit", "tier": 1, "wi": int(g.S.current), "seed": 7, "illegal": false, "name": "Hold it", "desc": "", "site": "An outpost", "reward": 100.0}
	room = _board("an ordinary outpost")
	ok(room.allies.size() == 2 and room.allies[0].name == "Nan Brody" and "wave" in room.objective_text(), "Nan and Pell turn up (%d)" % room.allies.size())
	g.scenes.exit()

func test_own_solenne():
	_open_all()
	var c := _friend("solenne")
	var o := _take(c)
	ok(g.life.water_of(int(o.planet)) == "veil", "in the Bride's own water")
	var mj = g.mjobs
	var from: Vector2 = o.site
	g.S.velocity = Vector2(300, 0)
	for i in range(100):
		mj.step(o, int(o.planet), from, 0.1)
	ok(int(o.got) == 0, "you hear nothing at speed")
	g.S.velocity = Vector2.ZERO
	var n := 0
	while g.S.contracts.active.has(o) and n < 1000:
		g.S.player = mj.target(o).p
		mj.step(o, int(o.planet), g.S.player, 0.1)
		n += 1
	ok(n > 300 and n < 500, "five stones, and she comes up (%d s)" % int(n * 0.1))
	_moved(c, 1, "somebody is singing")
	o = _take(c)
	g.jobs.spawn_jumper(o)
	ok(not g.jobs.target_ship(o).is_empty() and g.life.water_of(int(o.planet)) == "veil", "hunters")
	g.economy.complete(o)
	_moved(c, 2, "driven off")
	o = _take(c)
	var c0: Vector2 = o.site
	for i in range(400):                       # in the wrong place
		var gap := float((o.get("ring", {}) as Dictionary).get("gap", 0.0))
		mj.step(o, int(o.planet), c0 + Vector2.from_angle(gap + PI) * 300.0, 0.05)
	ok(int(o.n) == 0 and g.S.contracts.active.has(o), "outside the gap she only begins again")
	n = 0
	var hp: float = g.combat.flag_max()
	while g.S.contracts.active.has(o) and n < 6000:
		var ring: Dictionary = o.get("ring", {})
		mj.step(o, int(o.planet), c0 + Vector2.from_angle(float(ring.get("gap", 0.0))) * 300.0, 0.05)
		n += 1
	ok(n * 0.05 > 45.0 and n * 0.05 < 120.0 and g.combat.flag_max() == hp, "five verses (%d s)" % int(n * 0.05))
	_moved(c, 3, "and nobody sang alone")

func test_own_fennel():
	_open_all()
	var c := _friend("fennel")
	_rounds(c)
	_moved(c, 1, "Thursday")
	_fetch(c, "wild")
	_moved(c, 2, "somebody from outdoors")
	_core(c, "Fennel's stolen pot")
	_moved(c, 3, "home, and furious")

func test_own_velvet():
	_open_all()
	var c := _friend("velvet")
	var o := _take(c)
	var mj = g.mjobs
	g.S.velocity = Vector2.ZERO
	for i in range(70):
		g.S.player = o.site + Vector2(120, 0)
		mj.step(o, int(o.planet), g.S.player, 0.1)
	ok(str(o.st) == "run" and mj.buyers(o).size() >= 3, "%d buyers' ships" % mj.buyers(o).size())
	mj.step(o, int(o.planet), o.site + Vector2(900, 0), 0.1)
	ok(g.S.contracts.active.has(o) and float(o.done) < 0.5, "not clear of them yet")
	mj.step(o, int(o.planet), o.site + Vector2(mj.CLEAR_R + 50.0, 0), 0.1)
	_moved(c, 1, "clear, with the umbrella")
	ok("Selka" in g.bonds._world(g.bonds.find_place(c, g.bonds.step_def(c))), "on the moon in question")
	_fetch(c, "deed")
	_moved(c, 2, "one moon")
	_take(c)
	var room = _board("three buyers")
	ok(int(room.objective.waves) == 3, "three of them")
	var met: Array = []
	for i in range(900):
		room.player.hp = 1.0e6
		room.step_mission(0.1)
		for e in room.enemies:
			if e.get("buyer", false) and not e.get("surrendered", false):
				met.append(str(e.name))
				e.hp = float(e.max_hp) * 0.3
			elif not e.get("buyer", false):
				e.dead = true
		room.check_objective()
	ok(met.size() == 3 and met[2] == "Dame Persis Oake", "%s" % str(met))
	ok(room.enemies.filter(func(e): return e.get("surrendered", false)).size() == 3 and room.objective.done, "and all three sat down")
	_home(room)
	_moved(c, 3, "three satisfied customers")

func test_own_nightshift():
	_open_all()
	var c := _friend("nightshift")
	ok("Marr" in str(g.bonds.page(c).lines), "Marr is looking for them")
	_meet(c, _take(c))
	_moved(c, 1, "a second paper")
	var m := _take(c)
	ok(str(m.type) == "witness" and str(m.who) == "Wren Adeyo", "Wren Adeyo, in %s" % str(m.site))
	ok(g.sites.enter(str(m.site_key), 0), "in the street")
	var room = g.sites.scene()
	ok(room.street != null and str(room.street.job.vip.name) == "Wren Adeyo", "she is there")
	g.scenes.exit()
	g.ground.st().active = m
	g.ground.complete()
	_moved(c, 2, "on the train")
	m = _take(c)
	g.ground.ensure_mode()
	ok(g.scenes.enter("afterhours", {"label": "UP", "sub": "", "mission": m, "way": "roof"}), "up the tower")
	room = g.scenes.mode_node
	ok("desk" in room.objective_text(), room.objective_text())
	room._finish(room.goals[0])
	ok(room.objective.done and g.comms.said.has(str(m.words.got)), "copied, in their own words")
	g.scenes.exit()
	g.ground.st().active = m
	g.ground.complete()
	_moved(c, 3, "eight years of books")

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
				"bartholomew0":
					ok(g.crew.rescue_fee(c) == 0.0, "boats for nothing")
				"bartholomew1":
					c.ride = false
					ok(g.crew.heal_k(c) > 1000.0, "well at once")
				"hexley0":
					ok(g.personal.medpen_price() == g.personal.MEDPEN_PRICE * 0.5, "half price")
				"hexley1":
					ok(g.bonds.deeds.fine_k() == 0.5, "half the fine")
				"ginger0":
					ok(g.bonds.deeds.dockers(), "Nan and Pell will come")
				"ginger1":
					ok(g.bonds.deeds.purse_k() == 1.5 and g.legacy.gossip(0).any(func(x): return str(x.k) == "legend"), "a story in every bar")
				"solenne0":
					var f: Dictionary = g.life.make("bride", Vector2.ZERO)
					g.life._anger(f, 10.0)
					ok(float(f.mad) == 0.0, "the Bride never turns on you")
				"solenne1":
					ok(range(g.db.planets.size()).any(func(w): return g.life.marks(w).any(func(x): return x.big)) or g.life.about(int(g.S.current)).all(func(h): return h.giant == ""), "giants on the map")
				"fennel0":
					ok(g.bonds.deeds.mend_k() == 2.0, "twice as quick to mend")
				"fennel1":
					ok(float(g.S.credits) == cr, "no pots sold yet")
					g.crew.st().clock = float(g.crew.st().clock) + g.bonds.deeds.HAUL_EVERY + 1.0
					g.bonds.deeds.step()
					ok(float(g.S.credits) > cr, "Meridian pays")
				"velvet0":
					ok(float(g.S.credits) < cr and g.bonds.deeds.sale() > 0.0, "it cost you, and they trust you")
				"velvet1":
					ok(float(g.S.credits) > cr, "Haddon pays %d" % int(float(g.S.credits) - cr))
				"nightshift0":
					ok(g.bonds.deeds.scan_k() == 0.5, "half the scans")
				"nightshift1":
					ok(str(c.name) == "Daybreak" and g.bonds.deeds.unseen() < 1.0 and str(c.special) == "nightshift", "a new name")
				"gus0":
					var off := range(400).filter(func(_x): return g.bonds.deeds.warned()).size()
					ok(off > 140 and off < 260 and g.bonds.deeds.sight_k("vharr") < 1.0 and g.bonds.deeds.sight_k("rust") == 1.0, "half the ambushes (%d of 400)" % off)
				"gus1":
					ok(g.bonds.deeds.homely() == 2.0 and not g.bonds.deeds.warned(), "twice as quick to settle")
	# nothing in your pocket for Velvet's buyers
	_open_all()
	var v := _friend("velvet")
	g.bonds.tale(v).merge({"state": "end", "step": 3}, true)
	g.S.credits = 10.0
	ok(str(g.bonds.page(v).say[0].off) != "" and str(g.bonds.page(v).say[1].off) == "", "you can't pay them back with nothing")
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
