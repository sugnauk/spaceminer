extends RefCounted
## Robbing a station's storage deck (careers/station_raid.gd, stations/store_deck.gd),
## and what ships and convoys carry (careers/ship_loads.gd, flight/traffic.gd).

const SiteRob := preload("res://src/stations/site_rob.gd")
const Loads := preload("res://src/careers/ship_loads.gd")
var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_ways_in, test_decks, test_quiet, test_loud, test_shut_out, test_job, test_loads, test_convoy]

func ok(c: bool, what: String):
	t.ok(c, what)

func _ready_up() -> int:
	if g.scenes.in_mode():
		g.scenes._unmount()
	if not g.ground.active().is_empty():
		g.ground.st().active = {}
	g.S.current = 0
	g.S.bmarket = {"done": 3, "open": true}
	g.S.erase("sraid")
	g.S.worlds[0].warships = []
	g.S.velocity = Vector2.ZERO
	g.contraband.st().hold = {}
	g.merchant.st().hold = {}
	var si: int = g.db.system_of(0)
	g.law.set_wanted(si, 0)
	return si

func _enter(way := "hatch", map := -1, lay := 0) -> Variant:
	_ready_up()
	var m: Dictionary = g.sraid.offer_at(0, 4242, 1)
	m.way = way
	if map >= 0:
		m.map = map
		m.lay = lay
	g.S.player = g.sraid.port(0, way).p
	if not g.ground.give(m) or not g.ground.board() or g.scenes.mode != "store":
		ok(false, "in by the %s" % way)
		return null
	return g.scenes.mode_node

func _calm(room):
	for e in room.enemies:
		e.dead = true
	room.hands.clear()

func test_ways_in():
	_ready_up()
	ok(g.sraid.here(0), "the first station has a store to rob")
	var c: Vector2 = g.exchange.spots(0)[0]
	var a: Dictionary = g.sraid.port(0, "hatch")
	var b: Dictionary = g.sraid.port(0, "lock")
	ok((a.p as Vector2).distance_to(b.p) > 60.0, "the hatch and the freight lock are apart on the hull")
	for pt in g.exchange.all_ports(0):
		ok((pt.entry as Vector2).distance_to(a.p) > 40.0 and (pt.entry as Vector2).distance_to(b.p) > 40.0, "and clear of the docks")
	g.S.player = a.p + (a.p - c).normalized() * 60.0
	var pr: Dictionary = g.sraid.prompt()
	ok(not pr.is_empty() and str(pr.held) == "", "at the hatch you can slip in")
	g.S.bmarket = {"done": 0, "open": false}
	g.ground.st().done = 0
	ok(g.sraid.prompt().is_empty(), "nobody shows a new pilot that hatch")
	g.S.bmarket = {"done": 3, "open": true}

func test_decks():
	for map in range(2):
		for lay in range(2):
			var room = _enter("hatch", map, 100 + lay)
			if room == null:
				return
			var nm := "deck %d%s" % [map, " mirrored" if lay == 1 else ""]
			ok(room.path_to(room.player.p, room.objective.p).size() > 1, nm + ": the way from the hatch to the dock office")
			room.open_lock()
			room.open_cage()
			var lost := 0
			for cg in room.cargo:
				if cg.has("stash") and room.path_to(room.load_p() + Vector2(0, 60), cg.p + Vector2(0, 12)).size() < 2:
					lost += 1
			ok(lost == 0, nm + ": robots can walk from the lock to every stack (%d can't)" % lost)
			ok(room.path_to(room.lift_p + Vector2(0, 40), room.objective.p).size() > 1, nm + ": and a patrol out of the goods lift")
			ok(room.calls.size() >= 2 and room.hands.size() >= 2 and room.enemies.size() >= 3, nm + ": dock hands, alarm posts and guards")
			g.scenes._unmount()

func _tag(room, units: int):
	for cg in room.cargo.duplicate():
		if cg.has("stash") and SiteRob.got(room) < units:
			room.tag_cargo(cg)
			for i in range(1500):
				room.step_bots(0.1)
				if room.hauling() == 0:
					break

func test_quiet():
	var room = _enter()
	if room == null:
		return
	var si: int = g.db.system_of(0)
	_calm(room)
	ok(not room.alarm and not room.lock_on, "in by the hatch: no alarm, the loading lock shut")
	room.open_lock()
	_tag(room, 12)
	var had: int = room.got()
	ok(had > 0, "the robots carry it out to your ship (%d units)" % had)
	ok(not room.alarm and g.law.wanted(si) == 0, "and nobody saw")
	var before := {}
	for k in room.mission.had:
		if int(room.mission.had[k]) > int(room.mission.stash[k]) and str(k).begins_with("goods:"):
			before[k] = float(g.market.stock(si, str(k).substr(6)))
	g.sraid.left(room)
	ok(before.keys().all(func(k): return float(g.market.stock(si, str(k).substr(6))) < float(before[k]) or float(before[k]) <= 0.0), "what you took is gone from the station's market")
	ok(g.sraid.refusal(si) == "", "unseen, the station still lets you dock")
	ok(g.sraid.why(0) != "", "but the locks are changed for a while")
	ok(g.ground.active().is_empty(), "your own raid leaves no contract behind")

func test_loud():
	var room = _enter("lock")
	if room == null:
		return
	var si: int = g.db.system_of(0)
	room.step_site(0.1)
	ok(room.alarm and room.lock_on, "blowing the freight lock raises the alarm and lets the robots in")
	ok(g.law.wanted(si) >= 2 and g.law.wanted(si) < 3, "a crime the patrols come for, short of prison (%d)" % g.law.wanted(si))
	ok(room.clock > 30.0, "with time to load before they come (%.0f s)" % room.clock)
	var n: int = room.enemies.size()
	room.clock = 0.05
	for i in range(30):
		room.step_site(0.1)
	ok(room.waves == 1 and room.enemies.size() > n, "then a patrol is out of the goods lift")
	var lv: int = g.law.wanted(si)
	room.raise_alarm()
	ok(g.law.wanted(si) == lv, "one raid is one crime")

func test_shut_out():
	var si := _ready_up()
	g.sraid.shut_out(si)
	var first: float = g.sraid._left("shut", si)
	ok(g.sraid.refusal(si) != "" and first <= 1200.0, "a seen raid shuts you out for %.0f minutes" % (first / 60.0))
	g.sraid.shut_out(si)
	ok(g.sraid._left("shut", si) > first, "longer the second time")
	for i in range(8):
		g.sraid.shut_out(si)
	ok(g.sraid._left("shut", si) <= 3600.0, "never more than an hour")
	g.S.credits = 0.0
	ok(not g.sraid.settle(si), "damages cost money")
	g.S.credits = 1e6
	ok(g.sraid.settle(si) and g.sraid.refusal(si) == "", "pay them and the station lets you in")
	g.sraid.shut_out(si)
	g.S["play_time"] = float(g.S.get("play_time", 0.0)) + 3700.0
	ok(g.sraid.refusal(si) == "", "and time does it too")
	g.S.erase("sraid")

func test_job():
	_ready_up()
	var r := RandomNumberGenerator.new()
	r.seed = 5
	var m: Dictionary = g.bmarket.offer(r, "deck")
	ok(str(m.type) == "store" and g.sraid.here(int(m.wi)) and m.has("store") and float(m.reward) > 0.0, "the Black Market posts raids on real stations: %s" % str(m.name))
	var sums: Array = []
	for i in range(40):
		m.seed = 900 + i
		g.sraid.roll(m)
		sums.append(g.bmarket.units(m))
	sums.sort()
	ok(int(sums[0]) >= 50 and int(sums[39]) > int(sums[20]) * 1.3, "most stores are decent, a few are packed (%d to %d units)" % [sums[0], sums[39]])

func test_loads():
	var r := RandomNumberGenerator.new()
	r.seed = 11
	var tot := {}
	for size in Loads.BAND:
		var ns: Array = []
		for i in range(200):
			var l: Dictionary = Loads.roll(r, size)
			ns.append(l.values().reduce(func(a, b): return a + b, 0))
			for k in l:
				if not (int(l[k]) > 0 and g.hold.open_room(str(k)) >= 0):
					ok(false, "a load of nothing: %s" % str(l))
		ns.sort()
		tot[size] = ns
	ok(int(tot.S[100]) < int(tot.M[100]) and int(tot.M[100]) < int(tot.L[100]) and int(tot.L[100]) < int(tot.XL[100]), "a bigger ship carries more (%d, %d, %d, %d units)" % [tot.S[100], tot.M[100], tot.L[100], tot.XL[100]])
	ok(int(tot.M[199]) > int(tot.M[100]) * 3, "and one in twenty is worth remembering (%d)" % tot.M[199])
	var big := 0
	for i in range(300):
		var n: int = Loads.drugs(r).values().reduce(func(a, b): return a + b, 0)
		if n < 20 or n > 200:
			ok(false, "a run of %d" % n)
		if n >= 80:
			big += 1
	ok(big > 10 and big < 60, "a drug run is 20 to 60 units, now and then a stash (%d in 300)" % big)

func test_convoy():
	_ready_up()
	var tf = g.traffic
	tf.step(0.0)
	var a := {}
	for x in tf.agents:
		if str(x.role) == "hauler" and not x.has("lead") and int(x.home) == 0:
			a = x
	if a.is_empty():
		var st: Dictionary = tf.st_by_wi[0]
		a = tf.make("hauler", st)
	tf.load_cargo(a, "goods")
	a.task = "Hauling"
	var n0: int = tf.agents.size()
	tf.form_convoy(a)
	ok(a.wings.size() == 3 and tf.agents.size() == n0 + 3 and str(a.task).begins_with("Convoy"), "a hauler, another and two police fly as a convoy")
	tf.disband(a)
	ok(a.wings.is_empty() and tf.agents.size() == n0, "and split up when they are home")
	tf.form_convoy(a)
	a.leg = {"k": "work", "wi": 0, "t": 0.0, "dur": 500.0, "c": g.S.player + Vector2(300, 0), "face": 0.0}
	ok(g.merc.raid(a, 0), "you can stop one yourself")
	var ws: Array = g.S.worlds[0].warships
	ok(ws.filter(func(o): return not (o.get("items", {}) as Dictionary).is_empty()).size() == 2, "both haulers carry a load")
	ok(ws.filter(func(o): return o.get("police", false) and o.get("aggro", false)).size() == 2, "and two guards turn on you")
	ok(g.law.wanted(g.db.system_of(0)) >= 1, "it is a crime")
	g.S.worlds[0].warships = []
	g.law.set_wanted(g.db.system_of(0), 0)
