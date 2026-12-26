extends RefCounted
## The four jobs of each crew (careers/crew_work.gd) and the two big ones on
## foot: the drug vault and the customs burn room.

const DT := 1.0 / 30.0

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_ladder, test_hunted, test_pound, test_drug_vault, test_burn_room]

func ok(c: bool, what: String):
	t.ok(c, what)

func test_ladder():
	t.fresh()
	var cw = g.crewwork
	for c in ["cinder_hand", "lantern"]:
		for i in range(4):
			ok(cw.step(c) == i and cw.rows(c)[i][1] == "now", "%s: job %d" % [c, i + 1])
			var why: String = cw.take(c, "dock")
			var m: Dictionary = g.ground.active()
			ok(why == "" and str(m.get("cw", "")) == c and not "%" in str(m.desc), "%s: %s taken (%s)" % [c, m.get("name", ""), why])
			ok(cw.lock(c) != "", "one at a time")
			if c == "lantern":
				ok(g.universe.lawful(g.db.system_of(int(m.wi))), "%s is where there is law" % m.name)
			if i == 3:
				ok(g.crewwork.WAYS[cw.job(c).k].has(str(m.way)) and m.has("scene") and g.bmarket.units(m) >= 300, "the big one: your way in, and a huge stash")
			if i == 1:
				g.ground.fail("test")
				ok(cw.step(c) == 1 and cw.take(c) == "", "failed: the same step again")
			g.ground.complete()
		ok(cw.step(c) == 4 and cw.wait(c) > 0.0 and cw.lock(c) != "", "%s: all four done, and a rest" % c)
		g.S.play_time = float(g.S.get("play_time", 0.0)) + cw.AGAIN + 1.0
		ok(cw.lock(c) == "" and str(cw.job(c).k) == str(cw.LADDER[c].jobs[3].k), "the big one comes back")
	ok(cw.step("evening_set") == 0, "the Evening Set's are the break-ins")
	g.heists.st().done = 3
	ok(cw.step("evening_set") == 3 and cw.rows("evening_set")[3][1] == "now", "three of them, then the casino")
	g.S.contracts.active.clear()
	var why: String = cw.take("shears")
	ok(why == "" and str(g.S.contracts.active[0].kind) == "plunder" and cw.busy("shears"), "Cutler's first is a space job (%s)" % why)
	g.economy.complete(g.S.contracts.active[0])
	ok(cw.step("shears") == 1 and not cw.busy("shears"), "done, one step up")

func test_hunted():
	t.fresh()
	var cw = g.crewwork
	var rep: float = g.orgs.value("lantern")
	cw.recognised()
	ok(cw.hunted() and g.orgs.value("lantern") < rep and cw.lock("lantern") != "", "they know you: no work from Crowe")
	var am = g.travel_events.amb
	g.travel_events.st().clock = float(g.travel_events.st().clock) + am.HUNT_WAIT
	ok(am.hunted() and am._payer() == cw, "and a hunter finds you")
	g.S.play_time = float(g.S.get("play_time", 0.0)) + cw.HUNT + 1.0
	ok(not am.hunted() and not cw.hunted(), "until they have calmed down")

func test_pound():
	t.fresh()
	var cw = g.crewwork
	cw.st().step.shears = 3
	g.S.contracts.active.clear()
	var why: String = cw.take("shears")
	ok(why == "", "the customs pound taken (%s)" % why)
	var o: Dictionary = g.S.contracts.active[0]
	ok(str(o.kind) == "lift" and o.get("pound", false) and g.universe.lawful(g.db.system_of(int(o.planet))) and "customs pound" in str(o.text), "out of the customs pound, in lawful space")
	ok(g.sjobs.extra(o) >= g.sjobs.POUND_GUARDS, "more guards than a company keeps")

func _room(c: String, way: String):
	t.fresh()
	if g.scenes.in_mode():
		g.scenes._unmount()
	var cw = g.crewwork
	cw.st().step[c] = 3
	var m: Dictionary = cw.make(c, way)
	g.ground.st().active = m
	cw.st().live["ground:" + str(m.id)] = c
	g.S.current = int(m.wi)
	g.ground.ensure_mode()
	ResourceLoader.load_threaded_request(str(g.scenes.modes[str(m.scene)].scene))
	g.scenes._mount(str(m.scene), {"mission": m})
	return g.scenes.mode_node

func _walks(r, from: Vector2, to: Vector2) -> bool:
	return from.distance_to(to) < 60.0 or r.foot_path(from, to).size() > 1

func _lay(r, way: String, shut: Array):
	for i in range(r.rooms.size()):
		ok(_walks(r, r.player.p, r.clear_spot(r.room_centre(i))) != shut.has(i), "%s: %s %s" % [way, r.pd.rooms[i][0], "is shut off" if shut.has(i) else "can be walked to"])
	for q in r.goals:
		ok(not r.blocked(q.p, 7.0), "%s: you can stand at %s" % [way, q.name])
	for w in r.way_out:
		ok(_walks(r, r.player.p, w.p), "%s: you can get out by %s" % [way, w.name])
	ok(r.cargo.size() >= 8 and r.SiteRob.left(r) == int(r.mission.stash_n), "%s: all of it on pallets" % way)
	for s in r.staff:
		ok(not r.blocked(s.p, 4.0), "%s: the %s stands free" % [way, r.called(s)])

## Everything tagged is taken aboard.
func _load(r, n: int):
	for c in r.cargo.duplicate():
		if n > 0 and c.has("stash") and not c.gone and not c.tagged:
			if r.tag_cargo(c):
				n -= 1
	for i in range(6000):
		if r.hauling() == 0:
			break
		r.step_bots(DT)
		r._judge()

func test_drug_vault():
	for way in ["shift", "dock"]:
		var r = _room("cinder_hand", way)
		ok(r.passes() == (way == "shift") and r.lock_on == (way == "dock"), "%s: %s" % [way, "a coat, and no robots yet" if way == "shift" else "your robots with you"])
		_lay(r, way, [2])
		for c in r.cargo:
			if c.p.y < 13 * 24.0:
				ok(not _walks(r, r.player.p, c.p + Vector2(0, 26)), "the vault is shut")
				break
		for q in r.goals.filter(func(x): return str(x.k) == "keys"):
			r._finish(q)
		ok(r.goals.filter(func(q): return str(q.k) == "cold")[0].need == r.KEY_T, "the keys make short work of the cold door")
		r._finish(r.goals.filter(func(q): return str(q.k) == ("cold" if way == "shift" else "gate"))[0])
		ok(_walks(r, r.player.p, r.clear_spot(r.room_centre(2))), "%s: open" % way)
		for c in r.cargo:
			ok(r.path_to(r.player.p, r.clear_spot(c.p)).size() > 1, "a way to every pallet")
	var v = _room("cinder_hand", "dock")
	ok(v.want() > 0 and not v.objective.done, "%d units wanted" % v.want())
	v.enemies.clear()
	v.staff.clear()
	v.goals.clear()
	v.player.p = v.dock().p
	v.cold_open = true
	_load(v, 20)
	ok(v.haul() > 0 and v.objective.done, "%d units aboard: enough" % v.haul())
	ok(not v.mission.get("logged", false), "and nobody the wiser")
	v.raise_alarm()
	ok(g.crewwork.hunted() and g.law.max_wanted() == 0, "seen: no police, but the Lantern Syndicate knows you")
	v.police_t = 0.01
	v.step_mission(DT)
	ok(v.enemies.size() > 0, "and their people come")
	v.leave()
	ok(g.crewwork.step("cinder_hand") == 4, "brought home")

func test_burn_room():
	for way in ["shift", "ash"]:
		_lay(_room("lantern", way), way, [])
	var r = _room("lantern", "ash")
	ok(not r.tag_cargo(r.cargo[0]), "no robots before the dock is open")
	var all: int = r.SiteRob.left(r)
	r.enemies.clear()
	for s in r.staff:
		s.st = "work"
	r.player.p = r.exit_p
	for i in range(300):
		r._burn(DT * 10.0)
	ok(absi(all - r.SiteRob.left(r) - int(all * 100.0 / r.BURN_T)) <= 2 and r.haul() == 0, "a hundred seconds: %d of %d burned, none of it yours" % [all - r.SiteRob.left(r), all])
	r._finish(r.lever())
	ok(not r.belt_on, "the lever stops it")
	var held: int = r.SiteRob.left(r)
	for i in range(1500):
		if not r.belt_on:
			r._start_again(DT)
	ok(r.belt_on and r.SiteRob.left(r) == held, "until a stoker starts it again")
	r.staff[0].st = "held"
	r.staff[1].st = "held"
	r._finish(r.lever())
	for i in range(1500):
		r._start_again(DT)
	ok(not r.belt_on, "but not with their hands up")
	r._finish(r.goals.filter(func(q): return str(q.k) == "dock")[0])
	r.raise_alarm()
	ok(g.law.max_wanted() > 0 and r.shut_way.shut and not r.dock().get("shut", false), "the alarm is a crime, and the dock stays open")
	r.belt_on = true
	for i in range(9000):
		r._burn(DT)
	ok(r.SiteRob.left(r) == 0, "all of it gone")
	r.leave()
	ok(g.ground.active().is_empty() and g.crewwork.step("lantern") == 3 and g.crewwork.wait("lantern") > 0.0, "nothing left to take: the job is lost, for a while")
