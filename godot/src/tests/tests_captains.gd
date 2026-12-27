extends RefCounted
## The captains (galaxy/captains.gd): who they are, their timetable, flying and
## docking by it, what they remember, and their escape pods.
## dev: tools/test.sh captains

const CaptainUI := preload("res://src/ui/captain_ui.gd")

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_captain_cast, test_captain_rounds, test_captains_flying, test_captains_at_station, test_captain_day, test_captain_event, test_captain_hire, test_captain_memory, test_captain_pods, test_captain_calls, test_captain_work, test_captain_save]

func ok(c: bool, what: String):
	t.ok(c, what)

func _start():
	g.S = g.new_state(true)
	g.rebuild_all()
	g.S.current = g.db.capital_planet(1)
	g.S.player = Vector2(0, 90000)
	g.S.velocity = Vector2.ZERO
	g.captains.made_for = null
	g.captains.skip.clear()
	g.captains.rng.seed = 7
	g.captains._make()

## A time at which captain i's leg is one of `kinds` at planet wi (-1: anywhere).
func _when(i: int, kinds: Array, wi := -1) -> float:
	for n in range(4000):
		var a: Dictionary = g.captains.at(i, 60.0 + n * 10.0)
		if str(a.k) in kinds and (wi < 0 or int(a.wi) == wi) and float(a.t) < 20.0:
			return 60.0 + n * 10.0
	return -1.0

func test_captain_cast():
	_start()
	var cp = g.captains
	var names := {}
	var ships := {}
	var per := {}
	var trades := {}
	var bad: Array = []
	for i in range(cp.COUNT):
		var c: Dictionary = cp.who(i)
		names[c.name] = true
		ships[c.ship] = true
		per[int(c.home)] = int(per.get(int(c.home), 0)) + 1
		trades[c.trade] = int(trades.get(c.trade, 0)) + 1
		if not FileAccess.file_exists("res://assets/voxel/%s.json" % cp.model(i)):
			bad.append(cp.model(i))
	ok(names.size() == cp.COUNT, "two hundred captains, no two with the same name (%d)" % names.size())
	ok(ships.size() == cp.COUNT, "and no two ships with the same name (%d)" % ships.size())
	ok(per.size() == cp.homes.size() and per.values().max() - per.values().min() <= 1, "they are spread evenly over %d home stations" % per.size())
	ok(trades.size() == cp.JOBS.size() and bad.is_empty(), "every trade is there, and every hull exists %s" % str(bad))
	var a: Dictionary = cp.who(17)
	cp.people.clear()
	cp.tables.clear()
	cp.made_for = null
	ok(cp.who(17).name == a.name and cp.who(17).hull == a.hull and str(cp.who(17).who) == str(a.who), "a captain is the same person every time")

func test_captain_rounds():
	_start()
	var cp = g.captains
	var out_ := 0
	var docked := 0
	var bad := 0
	for i in range(cp.COUNT):
		var x: Dictionary = cp.at(i, 5000.0)
		if x.has("event"):            # today's guest of the casino is off their round
			continue
		if str(x.k) == "dock":
			docked += 1
		elif str(x.k) != "jump":
			out_ += 1
		var y: Dictionary = cp.at(i, 5000.0 + float(x.dur) - float(x.t) + 0.5)
		if int(y.serial) != int(x.serial) + 1:
			bad += 1
	ok(bad == 0, "each leg follows the one before")
	ok(docked > 80 and out_ > 10 and out_ < 90, "at any moment most are docked and some fly (%d docked, %d flying near a station)" % [docked, out_])
	var most := 0
	for h in cp.homes:
		g.S.play_time = 5000.0
		most = maxi(most, cp.docked_at(h).size())
	ok(most < 20 and most > 0, "no station is flooded with them (at most %d docked)" % most)

func test_captains_flying():
	_start()
	var cp = g.captains
	var tf = g.traffic
	var wi := int(g.S.current)
	tf.build()
	var i := -1
	var at := -1.0
	for n in cp.round_of(wi):
		at = _when(n, ["out"], wi)
		if at > 0.0:
			i = n
			break
	ok(i >= 0, "somebody leaves this station by the timetable")
	g.S.play_time = at
	for n in range(30):
		cp.tick = 1.0
		cp.step(0.0, false)
	ok(cp.flying().size() <= cp.MAX_FLYING and cp.flying().size() > 0, "a few captains fly here at once (%d)" % cp.flying().size())
	for a in cp.flying():
		tf.remove(a)
	var s: Dictionary = cp.fly(i, cp.at(i))
	ok(str(s.call) == str(cp.who(i).ship) and str(s.model) == cp.model(i), "they fly their own ship under its own name")
	var gone := false
	for n in range(4000):
		tf.tick(s, 0.1, wi)
		if cp._done(s, wi):
			gone = true
			break
	ok(gone and str(s.leg.k) == "jump", "they fly out and jump")
	cp.tick = 1.0
	cp.step(0.0, false)
	ok(cp.agent(i).is_empty() and not cp.about(i, cp.at(i)), "and are not put back while the clock still has them here")
	# one coming in ends up docked
	for n in cp.round_of(wi):
		at = _when(n, ["in"], wi)
		if at > 0.0:
			i = n
			break
	g.S.play_time = at
	s = cp.fly(i, cp.at(i))
	for n in range(6000):
		tf.lane_in.erase(wi)
		tf.tick(s, 0.1, wi)
		if cp._done(s, wi):
			break
	ok(str(s.leg.k) == "dock", "one coming in docks (%s)" % str(s.leg.k))
	tf.remove(s)
	for a in cp.flying():
		tf.remove(a)
	var f: Dictionary = cp.friend_near(Vector2.ZERO, 1.0e6)
	ok(f.is_empty(), "nobody near, nobody to stop for you")
	s = cp.fly(i, cp.at(i))
	tf.tick(s, 1.0, wi)
	f = cp.friend_near(Vector2.ZERO, 1.0e6)
	ok(int(f.get("i", -1)) == i and int(f.id) == int(s.id), "a passing captain would stop for you")
	# they stop for you, as flight/escape_pod.gd has them do, then go their way
	cp.tick = 1.0
	cp.step(0.0, false)
	s.leg = {"k": "engaged", "wi": wi, "t": 0.0, "dur": 60.0}
	s.plan = []
	cp.tick = 1.0
	cp.step(0.0, false)
	s["at"] = Vector2(1234, 5678)
	cp.tick = 1.0
	cp.step(0.0, false)
	s.leg.t = 60.0
	tf.tick(s, 0.1, wi)
	ok(str(s.leg.k) == "fly" and (tf.where(s)[0] as Vector2).distance_to(s.at) < 60.0, "one who stopped for you flies on from there")
	for n in range(4000):
		if str(s.leg.k) != "jump":
			tf.tick(s, 0.1, wi)
	cp.tick = 1.0
	cp.step(0.0, false)
	ok(not is_same(cp.agent(i), s), "jumps, and is back on the timetable")
	for a in cp.flying():
		tf.remove(a)
	s = cp.fly(i, cp.at(i))
	tf.tick(s, 1.0, wi)
	cp.deed(i, "sold")
	ok(cp.friend_near(Vector2.ZERO, 1.0e6).is_empty() and int(cp.foe_near(Vector2.ZERO, 1.0e6).get("i", -1)) == i, "one you sold would not")
	tf.remove(s)

func test_captains_at_station():
	_start()
	var cp = g.captains
	var wi := int(g.S.current)
	g.S.play_time = 5000.0
	while cp.docked_at(wi).size() < 2:
		g.S.play_time += 50.0
	var l: Array = cp.docked_at(wi)
	var o := {"wi": wi, "label": "TEST", "region": g.exchange.FStyle.station_key(g, g.galaxy.system_of(wi))}
	g.exchange._swap(g.exchange.hall_scene(o), o)
	var room = g.exchange.node
	var seated: Array = room.regulars.captains if room.get("regulars") != null else []
	ok(seated.size() == mini(l.size(), room.regulars.CAPTAINS), "docked captains are about the station (%d of %d docked)" % [seated.size(), l.size()])
	var n: Dictionary = seated[0]
	var i := int(n.regular.captain)
	room.player.p = n.p
	room.player["moving"] = false
	var d = g.crew.beside(room, [n])
	ok(d != null and int(d.get("captain", -1)) == i, "standing beside one, you can talk to them")
	room.regulars.hello(n)
	ok(int(cp.rec(i).met) == 1, "they say hello, and you have met")
	room.near = d
	room.interact()
	ok(room.modal != null and int(room.modal.get("i")) == i, "talking opens their card")
	g.S.credits = 1000.0
	ok(cp.drink(i, CaptainUI.DRINK) and cp.feel(i) == 1, "a drink warms them to you")
	ok(not cp.drink(i, CaptainUI.DRINK), "one a visit")
	cp.left_dock(i)
	ok(not cp.docked_at(wi).has(i), "a ship that left the hangar early takes its captain along")
	g.exchange._unmount()

func test_captain_memory():
	_start()
	var cp = g.captains
	var bad: Array = []
	for i in range(cp.COUNT):
		for x in [cp.hail(i), cp.radio(i), cp.chat(i, i)]:
			if x == "" or x.contains("{"):
				bad.append(x)
	for k in cp.DEEDS:
		_start()
		cp.deed(3, k)
		for x in [cp.hail(3), cp.radio(3), cp.whereabouts(3), cp.chat(3, 1)]:
			if x == "" or x.contains("{"):
				bad.append(k + ":" + x)
		if not cp.SAY.has(cp._topic(3, cp.SAY, true)):
			bad.append(k)
	ok(bad.is_empty(), "there is something to say for everything between you %s" % str(bad.slice(0, 4)))
	_start()
	cp.deed(3, "robbed")
	ok(cp.feel(3) == -2 and cp._topic(3, cp.SAY, true) == "robbed", "one you robbed holds it against you")
	cp.deed(3, "shot")
	cp.deed(3, "rescued")
	ok(cp.feel(3) == -1 and cp._topic(3, cp.SAY, true) == "shot_rescued", "shot down and then picked up, they don't know what to say")
	cp.deed(4, "rescued")
	cp.deed(4, "job")
	ok(cp.feel(4) == 3 and cp.known()[0] == 4, "rescued and worked for, a good friend, first on the list")

func test_captain_pods():
	_start()
	var cp = g.captains
	var wi := int(g.S.current)
	var o: Dictionary = g.combat.spawn(wi, "concord", "corvette", Vector2(3000, 3000))
	o.captain = 5
	o.by_player = true
	cp.rng.seed = 1
	while cp.pods().is_empty():
		cp.st().met.erase("5")
		g.combat.destroy(wi, o)
	ok(cp.pods().size() == 1 and cp.last(5) == "shot" and cp.out(5), "shot down, a captain gets out in a pod and knows who did it")
	ok(cp.marks().size() == 1, "the pod is marked")
	var p: Dictionary = cp.pod_of(5)
	g.S.player = p.p
	cp.tick = 1.0
	cp.step(0.0, false)
	ok(bool(p.aboard) and cp.captives().size() == 1, "slowly alongside, they come aboard")
	var was := float(g.S.credits)
	cp.tick = 1.0
	cp.step(0.0, true)
	ok(cp.pods().is_empty() and float(g.S.credits) > was and cp.last(5) == "rescued", "docked, they are safe and grateful")
	ok(cp.out(5) and cp.docked_at(int(cp.who(5).home)).find(5) < 0, "they need another ship first")
	var hull := str(cp._cast(5, 0).hull)
	g.S.play_time = float(g.S.play_time) + cp.BACK + 1.0
	ok(not cp.out(5) and str(cp.who(5).hull) != hull, "and come back in one")
	# left to drift
	p = cp.eject(6, wi, Vector2(3000, 3000))
	g.S.player = p.p + Vector2(900, 0)
	cp._pods(1.0, false)
	g.S.player = Vector2(0, 90000)
	cp._pods(cp.POD_AIR + 1.0, false)
	ok(cp.pods().is_empty() and cp.last(6) == "left", "one you flew past was saved by somebody else, and saw you leave")
	p = cp.eject(7, wi, Vector2(3000, 3000))
	cp._pods(cp.POD_AIR + 1.0, false)
	ok(not cp.has(7) or cp.last(7) != "left", "one you never saw holds nothing against you")
	# sold
	p = cp.eject(8, wi, Vector2.ZERO)
	p.aboard = true
	cp.sell(8)
	ok(not cp.pod_of(8).is_empty(), "nobody buys people here")
	g.S.current = g.universe.outlaw_wi()
	cp._pods(1.0, true)
	ok(not cp.pod_of(8).is_empty(), "at the outlaw port you choose")
	was = float(g.S.credits)
	cp.sell(8)
	ok(cp.last(8) == "sold" and float(g.S.credits) - was > cp.thanks() and cp.out(8), "sold, for more than their thanks")
	# death
	cp.rec(9)
	var name_ := str(cp.who(9).name)
	cp._dies(9)
	g.S.play_time = float(g.S.play_time) + cp.BACK + 1.0
	ok(str(cp.who(9).name) != name_ and cp.feel(9) == 0 and not cp.out(9), "when one dies a newcomer takes the route")

func test_captain_calls():
	_start()
	var cp = g.captains
	var te = g.travel_events
	var wi := int(g.S.current)
	for call in ["air", "raid", "core"]:
		te.ev = {}
		te.queue("distress", wi)
		te.ev.sec = "frontier"
		te.ev.call = call
		te.start()
		ok(te.ev.has("captain") and str(te.ev.name) == str(cp.who(int(te.ev.captain)).ship), "a call for help comes from a captain (%s)" % call)
		var i := int(te.ev.captain)
		if call == "air":
			te.calls._rescue(1.0, false)
			ok(cp.last(i) == "rescued", "who remembers who came")
		elif call == "raid":
			te.calls._too_late(5000.0)
			ok(not cp.pod_of(i).is_empty() or int(cp.rec(i).gen) > 0, "too late, their pod drifts there")
		else:
			te.calls._rescue(1.4, true)
			te.ev.stage = "blow"
			te.calls._blow(5000.0)
			ok(cp.pod_of(i).is_empty() and cp.last(i) == "rescued", "off the ship before it blew, nobody is adrift")
	te.ev = {}

func test_captain_work():
	_start()
	var cp = g.captains
	ok(cp.offer(3).is_empty(), "a stranger has no work for you")
	cp.deed(3, "rescued")
	var o: Dictionary = {}
	for n in range(8):
		if o.is_empty():
			o = cp.offer(3)
	ok(not o.is_empty() and int(o.captain) == 3 and g.economy.poster_name(o) == str(cp.who(3).name), "a friend has a job, in their own name")
	ok(g.S.contracts.offers.has(o) and cp.offer(3) == o, "it is on your list, once")
	ok(g.economy.accept(int(o.id)), "you can take it")
	g.economy.complete(o)
	ok(cp.last(3) == "job" and cp.feel(3) == 3, "done, they think more of you")

func test_captain_save():
	_start()
	var cp = g.captains
	cp.deed(3, "robbed")
	cp.eject(5, int(g.S.current), Vector2(100, 200))
	var txt := var_to_str(cp.st())
	ok(txt.length() < 1200, "only what you did is saved (%d bytes)" % txt.length())
	var t0 := Time.get_ticks_usec()
	cp.people.clear()
	cp.tables.clear()
	cp.made_for = null
	cp._make()
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	ok(ms < 400.0, "two hundred captains are worked out in %.0f ms" % ms)

## Mount wi's hall, with whoever is docked in it.
func _hall(wi: int):
	var o := {"wi": wi, "label": "TEST", "region": g.exchange.FStyle.station_key(g, g.galaxy.system_of(wi))}
	g.festivals.dock(o)
	g.exchange._swap(g.exchange.hall_scene(o), o)
	return g.exchange.node

## They eat, go round the shops and look on, in the hall and by the clock.
func test_captain_day():
	_start()
	var cp = g.captains
	var wi := int(g.S.current)
	var seen := {}
	for n in range(120):
		g.S.play_time = 3000.0 + n * 10.0
		for i in cp.docked_at(wi):
			seen[cp.doing(i)] = true
	ok(seen.size() == cp.DAY.size(), "between landing and leaving they eat, shop and look on %s" % str(seen.keys()))
	while cp.docked_at(wi).is_empty():
		g.S.play_time += 10.0
	var room = _hall(wi)
	var n: Dictionary = room.regulars.captains[0]
	ok(str(n.errand) == cp.doing(int(n.regular.captain)), "you find them at what the clock says")
	seen.clear()
	var sat := false
	var shops := {}
	var bag := false
	for k in range(6000):
		room.player.p = n.p + Vector2(150, 0)       # nobody walks about far from you
		room.crowd.step(0.1, int(n.fl))
		if str(n.state) == "act":
			seen[str(n.errand)] = true
			sat = sat or (str(n.errand) == "eat" and str(n.spot.get("kind", "")) == "sit")
			if str(n.errand) == "shop" and str(n.spot.get("kind", "")) == "browse":
				shops[n.spot.p] = true
		bag = bag or n.has("bag")
		if bag and sat and shops.size() >= 2 and seen.size() == 3:
			break
	ok(seen.size() == 3, "and while you watch they go on to the next thing %s" % str(seen.keys()))
	ok(sat and shops.size() >= 2, "sitting down to eat, and looking in at more than one shop (%d)" % shops.size())
	ok(bag or str(n.folk.get("race", "")) != "", "they leave the shops with something")
	g.exchange._unmount()

## Song Night and the cups draw captains off their routes.
func test_captain_event():
	_start()
	var cp = g.captains
	var fs = g.festivals
	fs.plan("song")
	var c: Dictionary = fs.cur()
	var wi: int = g.universe.station_planet(int(c.si))
	g.S.play_time = float(c.t0) + 0.5 * (float(c.t1) - float(c.t0))
	var l: Array = cp.docked_at(wi).filter(func(i): return cp.at(i).has("event"))
	ok(l.size() >= 2, "captains come to Song Night (%d there halfway through)" % l.size())
	var strangers: Array = l.filter(func(i): return not cp.by_port[wi].has(i))
	ok(not strangers.is_empty(), "some of them never pass there otherwise (%d)" % strangers.size())
	cp.rec(l[0]).feel = 3
	ok(cp.whereabouts(l[0]).begins_with("Here for Song Night"), "a friend's card says so: %s" % cp.whereabouts(l[0]))
	ok(cp.chat(l[0], 0) in cp.SAY_DAY.song, "and they talk about it")
	g.S.current = wi
	var room = _hall(wi)
	var n: Dictionary = room.regulars.captains[0]
	ok(room.fest != null and str(n.errand) == "song" and (n.p as Vector2).distance_to(room.fest.c) < 420.0, "you find them on its ground")
	g.exchange._unmount()
	g.S.play_time = float(c.t1) + 1.0
	ok(cp.events().is_empty() and not cp.at(l[0]).has("event"), "afterwards they are back on their round")

## Hiring one: not if they hate you, and never in two places.
func test_captain_hire():
	_start()
	var cp = g.captains
	var wi := int(g.S.current)
	g.S.credits = 900000.0
	g.S.play_time = 5000.0
	while cp.docked_at(wi).is_empty():
		g.S.play_time += 10.0
	var i: int = cp.docked_at(wi)[0]
	var fair: float = g.crew.asks(cp.hand(i))
	cp.deed(i, "shot")
	ok(cp.refusal(i) == cp.NO_CREW.shot, "one you shot down won't join you, and says why: %s" % cp.refusal(i))
	cp.rec(i).feel = -1
	ok(cp.refusal(i) == "" and g.crew.asks(cp.hand(i)) > fair, "one who only mistrusts you asks for more")
	cp.rec(i).feel = 3
	ok(g.crew.asks(cp.hand(i)) < fair, "and a friend for less")
	var room = _hall(wi)
	room.open_modal(CaptainUI.Talk.new(g, room, i))
	var n: Dictionary = room.modal.npc()
	ok(not n.is_empty(), "they are in the hall")
	var h = load("res://src/ui/crew_ui.gd").Haggle.new(g, room, cp.hand(i), "cap:%d" % i, n)
	room.open_modal(h)
	h.offer(float(h.h.ask))
	ok(cp.hired(i) and cp.whereabouts(i) == "In your crew", "you agree on a price and they are yours")
	ok(not room.crowd.npcs.has(n) or str(n.state) == "gone", "they leave the hall")
	ok(not cp.docked_at(wi).has(i) and cp.out(i), "and their route")
	g.exchange._unmount()
	g.crew.list()[-1] = JSON.parse_string(JSON.stringify(g.crew.list().back()))
	ok(cp.hired(i), "a save keeps that")
	g.crew.dismiss(int(g.crew.list().filter(func(c): return int(c.get("captain", -1)) == i)[0].id))
	ok(not cp.hired(i) and cp.out(i), "let go, they look for a ship first")
	g.S.play_time += cp.BACK + 1.0
	ok(not cp.out(i), "and then they fly again")
