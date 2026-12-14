extends RefCounted
## v0.55 mission markers (src/ui/mission_marks.gd): every job you take shows
## up on the maps with its system, planet and spot; the one you took last is
## tracked, with a route when it is in another system.

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_marks]

func ok(c: bool, what: String):
	t.ok(c, what)

func test_marks():
	var mk = g.marks
	ok(mk != null, "mission markers are set up")
	if mk == null:
		return
	g.S.current = 0
	g.S.player = Vector2(0, 60)
	g.S.credits = 100000.0
	g.S.contracts.active.clear()
	mk.invalidate()
	ok(mk.targets(true).filter(func(x): return str(x.key).begins_with("job:")).is_empty(), "no space jobs, no space job marks")
	# a field mission on this planet: marked at its site and tracked
	var fac: String = g.db.data.FACTIONS[0].key
	var o := {"id": 9901, "faction": fac, "kind": "salvage", "res": -1, "n": 0, "planet": -1, "sector": -1, "key": "", "tier": 0}
	var r := {"credits": 0.0, "rp": 0.0, "bp": 0, "items": {}, "rep": 10.0}
	ok(g.jobs.make(o, r, 0), "a salvage job can be made")
	o.reward = r
	o.planet = 0
	o.site = Vector2(1200, -300)
	g.S.contracts.offers.append(o)
	ok(g.economy.accept(9901), "the salvage job can be taken")
	mk.invalidate()
	var m: Dictionary = mk.by_key("job:9901")
	ok(not m.is_empty() and int(m.wi) == 0 and m.p == Vector2(1200, -300), "a taken job is marked at its planet and spot")
	ok(int(m.get("si", -1)) == g.db.system_of(0), "and in its star system")
	ok(mk.tracked_key() == "job:9901", "the job you just took is tracked")
	ok(mk.on_planet(0).size() >= 1 and mk.in_system(g.db.system_of(0)).size() >= 1, "planet and system lists find it")
	ok(mk.route().is_empty(), "no jump route to a job in this system")
	# a cargo haul to another system: tracked in turn, with a route there
	var dest := -1
	for si in range(1, g.db.systems.size()):
		if g.progress.system_open(si) and not g.galaxy.route(g.db.system_of(0), si).is_empty():
			dest = si
			break
	ok(dest >= 0, "another system is open")
	if dest >= 0:
		var j: Dictionary = g.merchant.make_offer(g.db.system_of(0), dest)
		j.twist = ""
		j.n = 1
		j.t0 = float(g.S.play_time)
		j.dmg = 0.0
		j.hull0 = g.combat.flag_hp()
		g.merchant.st().jobs.append(j)
		mk.invalidate()
		var key := "cargo:%s" % str(j.get("id", j.res))
		var c: Dictionary = mk.by_key(key)
		ok(not c.is_empty() and int(c.si) == dest and str(c.place) == "station", "a cargo haul is marked at the station it goes to")
		ok(mk.tracked_key() == key, "the newest job takes over the tracker")
		var rt: Array = mk.route()
		ok(rt.size() >= 2 and int(rt[0]) == g.db.system_of(0) and int(rt[rt.size() - 1]) == dest, "the tracked job has a jump route from here")
		ok(mk.station_marks(dest).size() == 1 and bool(mk.station_marks(dest)[0].tracked), "the station map at the drop-off lists the haul")
		ok(mk.where_text(c).find(str(g.db.systems[dest].name)) >= 0, "where-text names the system")
		g.merchant.st().jobs.erase(j)
	# choosing another job by hand, then finishing the tracked one
	mk.track("job:9901")
	ok(mk.tracked_key() == "job:9901", "TRACK picks a job by hand")
	ok(mk.tracked().get("label", "") == "SALVAGE", "the tracked job carries its map label")
	g.S.contracts.active.erase(o)
	mk.invalidate()
	ok(mk.by_key("job:9901").is_empty() and mk.tracked_key() != "job:9901", "a finished job leaves the maps")
	# an on-foot contract: marked at its site
	var gr = g.ground
	if gr != null and gr.active().is_empty():
		var offer: Array = gr.offers("legal")
		var pick: Dictionary = {}
		for x in offer:
			if not x.has("site_key"):
				pick = x
				break
		if not pick.is_empty():
			pick.tier = 1      # offers can roll a tier above yours (locked)
		if not pick.is_empty() and gr.accept(str(pick.id)):
			mk.invalidate()
			var gm: Dictionary = mk.by_key("ground:" + str(pick.id))
			ok(not gm.is_empty() and gm.p == gr.site_pos(gr.active()), "an on-foot contract is marked at its site")
			ok(mk.tracked_key() == "ground:" + str(pick.id), "and tracked once taken")
			gr.abandon()
