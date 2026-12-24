extends RefCounted
## The two joint projects (careers/joint_jobs.gd, factions/kith.gd PROJECT): how
## they open, their six missions flown and failed, and the Partner at the end.

const Desk := preload("res://src/stations/kith_desk.gd")

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_project, test_cradle, test_pitch, test_verse, test_iron, test_feed, test_proof]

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
	g.kith.did("oruun", "bells")
	g.kith.did("thessil", "sow")
	g.orgs.change("oruun", 500.0, "test")
	g.orgs.change("thessil", 500.0, "test")

## Take the project's mission of this kind, whatever step it is.
func _take(race: String, kind: String) -> Dictionary:
	var steps: Array = g.kith.PROJECT[race].steps
	g.kith.project(race)
	for i in range(3):
		if str(steps[i].kind) == kind:
			g.kith.st().proj[race] = i
	return _go(race)

func _go(race: String) -> Dictionary:
	var o: Dictionary = g.kith.plan(race)
	ok(not o.is_empty() and g.kith.take(race, o) == "", "the envoy has %s, and you can take it" % str(o.get("kind", "nothing")))
	g.rocks.ensure(int(o.planet))
	g.S.current = int(o.planet)
	g.S.player = (o.site as Vector2) + Vector2(4000, 0)
	g.S.velocity = Vector2.ZERO
	_step(0.1)
	return o

func _step(secs: float, dt := 0.1):
	for i in range(maxi(1, int(secs / dt))):
		g.time += dt
		g.jobs.step(int(g.S.current), g.S.player, dt)

func _on(o: Dictionary) -> bool:
	return g.S.contracts.active.has(o)

func _clear(o: Dictionary):
	for s in g.jjobs.raiders(o):
		g.S.worlds[int(o.planet)].warships.erase(s)

## Fly the mission to its end as a good pilot would.
func _fly(o: Dictionary):
	var j = g.jjobs
	for i in range(4000):
		if not _on(o):
			return
		_clear(o)
		match str(o.kind):
			"cradle":
				g.S.player = j.next(o).p
			"pitch":
				g.S.player = j.place(o)
			"verse":
				g.S.player = o.get("mid", o.site)
				g.abilities.chorus_t = 1.0
				for s in j.ships(o):
					g.abilities.sung[int(s.id)] = 10.0
			"iron":
				g.S.player = j.tug(o).p if bool(o.found) else j.next(o).p
			"feed":
				var s: Dictionary = j.tug(o)
				var to: Vector2 = j.next(o).p
				g.S.player = (s.p as Vector2) + (to - (s.p as Vector2)).limit_length(300.0)
			"proof":
				g.S.player = j.tug(o).p
		_step(0.1)
	g.abilities.clear()

func test_project():
	_setup()
	var k = g.kith
	k.st().first.clear()
	ok(k.project("oruun") == -1 and k.plan("oruun").is_empty(), "a stranger hears of no project")
	g.orgs.change("oruun", -150.0, "test")
	k.did("oruun", "bells")
	ok(k.trust("oruun") == 2 and k.project("oruun") == -1, "nor does every Friend")
	g.orgs.change("oruun", 500.0, "test")
	g.comms.said.clear()
	k.ring()
	ok(k.project("oruun") == 0 and g.comms.said.has(str(k.PROJECT.oruun.open)), "with all the trust a Friend can hold the envoy calls about it")
	g.orgs.change("oruun", -120.0, "test")
	ok(k.project("oruun") == 0, "and it stays open if you lose a little")
	var room = Node.new()
	for race in k.RACES:
		g.orgs.change(race, 500.0, "test")
		k.did(race, str(k.RACES[race].first))
		for step in range(3):
			var kind := str(k.PROJECT[race].steps[step].kind)
			var d = Desk.new(g, room, race)
			d.pick_tab("work")
			var o: Dictionary = k.plan(race)
			ok(str(o.get("kind", "")) == kind and g.jobs.lock_text(o) == "", "%s step %d is %s, open to you" % [race, step + 1, kind])
			ok(ResourceLoader.exists("res://assets/voxel/%s.json" % preload("res://src/ui/job_model.gd").KINDS[kind][0]), "with a picture")
			d.free()
			o = _go(race)
			ok(k.plan(race).is_empty(), "one at a time")
			if step == 0:                 # given up, it comes back
				g.jobs.fail(o, "test")
				ok(k.project(race) == 0 and not k.plan(race).is_empty() and g.jjobs.ships(o).is_empty(), "failed, it can be flown again, and nothing is left behind")
				o = _go(race)
			g.comms.said.clear()
			_fly(o)
			ok(not _on(o) and int(k.st().proj[race]) == step + 1, "%s can be flown to its end" % kind)
			if step < 2:
				ok(k.trust(race) == 2 and g.comms.said.has(str(k.PROJECT[race].steps[step].call)), "and its maker calls")
		ok(k.trust(race) == 3 and g.comms.said.has(str(k.RACES[race].calls[3])), "after the third you are a Partner of the %s" % race)
		ok(k.project(race) == -1 and k.plan(race).is_empty() and k.waiting(race).has(str(k.RACES[race].gifts[3])), "the project is over, and its gift waits")
	room.free()

func test_cradle():
	_setup()
	var o := _take("oruun", "cradle")
	var sp: Dictionary = o.spots[0]
	ok(g.jjobs.raiders(o).size() >= 4 and str(o.spots[1].st) == "later", "pirates are at the wreck")
	g.S.player = (sp.p as Vector2) + Vector2(60, 0)
	_step(4.0)
	ok(float(sp.t) == 0.0 and bool(o.jam), "nothing is cut with them about")
	_clear(o)
	_step(8.0)
	ok(int(o.wave) == 1 and not g.jjobs.raiders(o).is_empty(), "half-way their friends come")
	_clear(o)
	_step(8.0)
	ok(str(sp.st) == "done" and _on(o) and (g.jobs.target(o).p as Vector2) == o.spots[1].p, "the core is out, and the skiff is marked")
	g.S.player = o.spots[1].p
	_step(3.0)
	ok(not _on(o), "handed over")

func test_pitch():
	_setup()
	var o := _take("oruun", "pitch")
	var sp: Dictionary = g.jjobs.lit(o)
	g.S.player = (o.site as Vector2) + Vector2(20, 0)
	var was: Vector2 = sp.p
	_step(3.0)
	ok(float(sp.t) == 0.0 and (sp.p as Vector2).distance_to(was) > 40.0, "the drones fly on; from the middle you help nobody")
	for i in range(30):
		g.S.player = g.jjobs.place(o)
		_step(0.1)
	var t0 := float(sp.t)
	ok(t0 > 2.5, "in your place beside the lit one it listens")
	g.S.player = o.site
	_step(2.0)
	ok(float(sp.t) < t0, "and loses the note when you leave")
	ok(TAU / g.jjobs.TURN_V > 20.0 and g.jjobs.TURN_V * (g.jjobs.RING_R + g.jjobs.OUT) < 90.0, "at a pace any ship can hold")

func test_verse():
	_setup()
	ok(g.abilities.given() == "", "you have no projector yet")
	var o := _take("oruun", "verse")
	ok(g.abilities.given() == "chorus" and not g.kith.has("chorus"), "the prototype is on your ship for this one")
	ok(g.jjobs.ships(o).size() == 4, "four ships in the line")
	for i in range(900):
		_clear(o)
		g.S.player = o.get("mid", o.site)
		_step(0.1)
	ok(_on(o) and int(o.got) == 0 and int(o.wave) == 3, "they wait at the jump point until they have heard it")
	g.S.energy = 9999.0
	g.abilities.cds.clear()
	ok(g.abilities.use(g.abilities.GIVEN_SLOT), "you sing")
	for i in range(6):
		g.abilities.step(int(o.planet), 0.1)
	_step(3.0)
	ok(bool(o.sang) and not _on(o), "and they are away")
	ok(g.abilities.given() == "", "the prototype goes back")
	g.abilities.clear()
	g.kith.st().made.clear()
	o = _take("oruun", "verse")
	for s in g.jjobs.ships(o).slice(0, 2):
		g.S.worlds[int(o.planet)].warships.erase(s)
	_step(0.2)
	ok(not _on(o) and g.kith.trust("oruun") == 2, "with two lost it has failed")

func test_iron():
	_setup()
	var o := _take("thessil", "iron")
	ok(o.spots.size() == 3 and g.jjobs.tug(o).is_empty(), "three contacts, and no word which is the tug")
	for sp in o.spots:
		if not bool(sp.real):
			g.S.player = sp.p
			_step(0.1)
	ok(not bool(o.found), "a wreck is a wreck")
	g.S.player = g.jjobs.next(o).p
	_step(0.2)
	var s: Dictionary = g.jjobs.tug(o)
	ok(bool(o.found) and str(s.model) == "vx_jt_tug_cold", "the third is her")
	_step(4.0)
	ok(int(o.wave) == 1 and g.jjobs.raiders(o).all(func(x): return int(x.prey) == int(s.id)), "scavengers come for the tug")
	g.combat.hit(int(o.planet), s, 99999.0)
	ok(s.get("disabled", false) and float(s.hp) > 0.0, "shot to pieces she goes dark, she doesn't blow up")
	_step(0.2)
	ok(not _on(o), "and the mission is lost")

func test_feed():
	_setup()
	var o := _take("thessil", "feed")
	var s: Dictionary = g.jjobs.tug(o)
	var p: Vector2 = s.p
	_step(3.0)
	ok((s.p as Vector2) == p, "the tug waits for you")
	g.S.player = p + Vector2(300, 0)
	_step(0.5)
	ok((s.p as Vector2).x > p.x, "and follows when you are close")
	s.p = (o.spots[0].p as Vector2) + Vector2(100, 0)
	g.S.player = (s.p as Vector2) + Vector2(900, 0)
	_step(8.0)
	ok(int(o.got) == 1 and str(o.spots[0].st) == "done", "in the light it stops by itself, and the graft takes root")
	s.p = o.spots[1].p
	_step(0.3)
	ok(int(o.wave) == 1 and not g.jjobs.raiders(o).is_empty(), "at the second, pirates")

func test_proof():
	_setup()
	var o := _take("thessil", "proof")
	var s: Dictionary = g.jjobs.tug(o)
	var u: float = g.jjobs.hull(o)
	_step(5.0)
	ok(is_equal_approx(g.jjobs.hull(o), u) and int(o.wave) == 0, "nothing starts without you")
	g.S.player = s.p
	_step(10.0)
	ok(g.jjobs.hull(o) > u + 0.08 and int(o.wave) == 1, "her hull closes by itself, and pirates come")
	_step(60.0)
	ok(_on(o) and int(o.wave) == 1 and str(s.model) == "vx_jt_tug2", "whole or not, she isn't safe while they are about")
	# real fighting, with nobody helping her: time enough to act, not to idle
	_clear(o)
	s.hp = g.combat.hp_cap(s) * g.jjobs.START_HULL
	o.wave = 2
	o.next = 0.0
	g.S.player = (s.p as Vector2) + Vector2(1200, 0)
	var alone := 0.0
	while _on(o) and alone < 200.0:
		alone += 0.1
		g.combat.step_world(int(o.planet), 0.1, true)
		_step(0.1)
	print("the last wave alone takes her in %.0f s" % alone)
	ok(not _on(o) and alone > 25.0, "left alone, the last wave takes her, not at once (%.0f s)" % alone)
