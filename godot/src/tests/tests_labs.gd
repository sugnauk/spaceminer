extends RefCounted
## Tests of "Hit the lab" (careers/blackmarket.gd, stations/drug_lab.gd).
## Group: labs.

const DT := 1.0 / 60.0

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func ok(c: bool, m: String):
	t.ok(c, m)

func suites() -> Array:
	return [test_lab_offer, test_lab_rooms, test_lab_life, test_lab_run]

func test_lab_offer():
	t.fresh()
	var r := RandomNumberGenerator.new()
	var seen := {}
	for i in range(40):
		r.seed = i
		var m: Dictionary = g.bmarket.offer(r, "hit_lab", true)
		seen[m.lab] = true
		ok(str(m.scene) == "druglab" and g.bmarket.units(m) > 0 and m.stash.size() == 1 and not "%" in str(m.desc) and str(m.client) != "", "%s: %s" % [m.lab, m.desc])
		ok(str(m.lab) != "farm" or not g.universe.lawful(g.db.system_of(int(m.wi))), "no dead freighter left lying in lawful space")
	ok(seen.size() >= 3, "not always the same lab")

func _lab(k: String):
	t.fresh()
	if g.scenes.in_mode():
		g.scenes._unmount()
	var r := RandomNumberGenerator.new()
	r.seed = 5
	var m: Dictionary = g.bmarket.offer(r, "hit_lab", true, {"lab": k})
	g.ground.st().active = m
	g.S.current = int(m.wi)
	g.ground.ensure_mode()
	ResourceLoader.load_threaded_request(str(g.scenes.modes.druglab.scene))
	g.scenes._mount("druglab", {"mission": m})
	return g.scenes.mode_node

func _walks(r, to: Vector2) -> bool:
	return r.player.p.distance_to(to) < 60.0 or r.foot_path(r.player.p, to).size() > 1

func _goal(r, k: String) -> Dictionary:
	return r.goals.filter(func(q): return str(q.k) == k and not q.done)[0]

func test_lab_rooms():
	for k in ["tunnels", "farm", "kitchen", "works"]:
		var r = _lab(k)
		ok(r.rooms.size() == 6 and r.goal_room == 5 and r.start_room == 0, "%s: six rooms, the bosses' last" % k)
		for i in range(6):
			ok(_walks(r, r.clear_spot(r.room_centre(i))) == (i != 5), "%s: %s %s" % [k, r.pd.rooms[i][0], "is locked" if i == 5 else "can be walked to"])
		for q in r.goals:
			ok(not r.blocked(q.p, 7.0) and _walks(r, q.p), "%s: you can get to %s and stand there (%s)" % [k, q.name, q.k])
		for s in r.staff:
			ok(not r.blocked(s.p, 4.0) and _walks(r, s.p), "%s: a worker stands free at %s" % [k, s.p / 24.0])
		for c in r.cargo:
			ok(_walks(r, r.clear_spot(c.p + Vector2(0, 24))), "%s: a way to the pallet at %s" % [k, c.p / 24.0])
			ok(r._room_at(c.p) != 5, "%s: nothing they make in the bosses' room" % k)
		ok(r.cargo.size() >= 4 and r.SiteRob.left(r) == int(r.mission.stash_n), "%s: all of it on pallets" % k)
		ok(r.lab.burn.all(func(b): return int(b[0]) != 5), "%s: nor anything to burn there" % k)
		for q in r.props + r.statics:
			ok(r.vox.has_sprite(str(q[0])), "%s: a model for %s" % [k, q[0]])
		var n := int(r.lab.lounge[2])
		ok(r.bosses_left() == n and r.enemies.filter(func(e): return e.boss).size() == 1, "%s: %d bosses, one over them" % [k, n])
		for q in r.goals.filter(func(x): return str(x.k) in ["key", "door"]):
			r._finish(q)
		ok(_walks(r, r.clear_spot(r.room_centre(5))), "%s: the door opens" % k)
		for e in r.enemies:
			if e.get("lead", false):
				ok(not r.blocked(e.p, 7.0) and _walks(r, e.p), "%s: a boss can get up from the couch" % k)

func test_lab_life():
	for k in ["tunnels", "farm", "kitchen", "works"]:
		var r = _lab(k)
		var off: Array = r.enemies.filter(func(e): return e.has("life") and not e.get("lead", false))
		ok(off.size() >= 2, "%s: %d guards busy with something else (%s)" % [k, off.size(), r.watch])
		for e in off:
			ok(r.vox.has_sprite("vx_off_bandit_" + r.life._pose(e, r.life.doing(e))) and _walks(r, r.clear_spot(e.p)), "%s: %s" % [k, r.life.doing(e)])
		ok(r.enemies.filter(func(e): return not e.has("life") and not e.has("dog")).size() >= 3, "%s: and some on their rounds" % k)

func test_lab_run():
	var r = _lab("kitchen")
	ok(not r.tag_cargo(r.cargo[0]), "no robots while the bosses are standing")
	ok(_goal(r, "burn").shut and _goal(r, "door").shut, "nothing burns yet, and the door wants its key")
	r.raise_alarm()
	for i in range(30):
		r.step_mission(DT)
		for e in r.enemies:
			r.step_enemy(e, DT)
	ok(r.enemies.filter(func(e): return e.get("lead", false)).all(func(e): return str(e.state) == "patrol" and e.has("life")), "the bosses hear none of it")
	r._finish(_goal(r, "key"))
	ok(r.key and not _goal(r, "door").shut, "the key")
	r._finish(_goal(r, "door"))
	var pay := float(r.mission.reward)
	r._finish(_goal(r, "free"))
	ok(float(r.mission.reward) > pay and not r.cages[0].walker.is_empty(), "a prisoner out, and more pay")
	ok(r.sec.is_empty() or r.sec.cams.is_empty() or r.alarm or r.sec.get("cut", false), "who blinds the cameras")
	for e in r.enemies:
		if e.get("lead", false):
			r.hurt_enemy(e, 1.0e6, e.p + Vector2(20, 0))
	r.enemies = r.enemies.filter(func(e): return e.dead)
	r.step_mission(DT)
	ok(r.lock_on and r.police_t > 0.0 and not _goal(r, "burn").shut, "bosses beaten: robots in, more of them on the way")
	r.police_t = 0.01
	r.step_mission(DT)
	ok(r.alive() > 0, "there they are")
	r.enemies.clear()
	r.waves = 0
	r.player.p = r.exit_p
	ok(r.tag_cargo(r.cargo[0]), "now they fetch it")
	for i in range(6000):
		if r.hauling() == 0:
			break
		r.step_bots(DT)
	ok(r.haul() > 0 and not r.objective.done, "%d units aboard, and the lab still stands" % r.haul())
	var had: int = r.haul()
	r._finish(_goal(r, "burn"))
	ok(r.to_burn() == 1 and not r.objective.done and r.fires.size() > 0, "one hall alight")
	r._finish(_goal(r, "burn"))
	ok(r.objective.done, "both: done")
	r.t += r.BURN_T + 1.0
	r._burn(DT)
	ok(r.haul() == had and int(r.mission.burned) > 0, "what was left in there is ash, and not yours")
	for i in range(3000):
		r.step_mission(DT)
	ok(r.staff.is_empty() and r.cages[0].walker.is_empty(), "everybody else got out")
	var c := str(r.mission.client)
	var was: float = g.orgs.value(c)
	r.leave()
	ok(g.ground.active().is_empty() and g.orgs.value(c) > was, "paid, and the crew that sent you likes you better")
