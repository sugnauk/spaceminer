extends RefCounted
## Mid-space drop-offs (careers/dead_drop.gd): the offers, where the marks are,
## a clean swap, the patrol, the robbers, and what goes wrong.

const DT := 0.1
var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_offers, test_clean, test_lights, test_patrol, test_trap, test_leaving, test_robbing_the_buyer, test_screens]

func ok(c: bool, what: String):
	t.ok(c, what)

func _open():
	t.fresh()
	g.S.bmarket = {"done": 3, "open": true}
	g.S.current = 0
	g.contraband.crates = []
	g.drops.st().cool = {}
	g.contraband.scan_t = -1.0

## Take a drop-off that goes the way `how`, and be at its mark, stopped.
func _at_mark(how: String, tier := 0) -> Dictionary:
	_open()
	var j: Dictionary = g.drops.make(g.db.system_of(0), int(g.jobs.site_worlds().filter(g.drops.fits)[0]))
	j.tier = tier
	j.drop.how = how
	g.drops._set_wait(j)
	j.t0 = 0.0
	j.dmg = 0.0
	j.hull0 = g.combat.flag_hp()
	g.merchant.st().jobs = [j]
	g.contraband.st().hold = {str(j.res): int(j.n)}
	g.S.current = int(j.drop.wi)
	g.rocks.ensure(int(j.drop.wi))
	g.S.worlds[int(j.drop.wi)].warships = []
	g.S.player = j.drop.p + Vector2(60, 0)
	g.S.velocity = Vector2.ZERO
	g.drops.step(DT)
	return j

## Step until the job's state is one of these.
func _until(j: Dictionary, sts: Array, secs := 60.0) -> bool:
	for i in range(int(secs / DT)):
		if str(j.drop.st) in sts:
			return true
		g.time += DT
		g.drops.step(DT)
	return str(j.drop.st) in sts

func _live(j: Dictionary) -> bool:
	return g.merchant.st().jobs.has(j)

func test_offers():
	_open()
	var wi: int = g.universe.station_planet(0)
	g.S.current = wi
	var os: Array = g.drops.offers_for(g.db.system_of(wi))
	ok(os.size() == g.drops.OFFERS, "a station has %d drop-offs" % os.size())
	ok(g.merchant.lock_text(os[0]) == "", "the first is one you can take")
	ok(g.drops.offers_for(g.db.system_of(wi)).is_empty(), "and no more for a while")
	for o in os:
		var rg: Dictionary = g.rocks.ring(int(o.drop.wi))
		var p: Vector2 = o.drop.p
		var d: float = p.distance_to(rg.c) - float(rg.out)
		ok(d > 0.0 and d < g.ship.BORDER_MARGIN, "the mark is out past the belt, inside the border (%d)" % int(d))
		for q in g.exchange.spots(int(o.drop.wi)):
			ok(p.distance_to(Vector2(q)) > 2500.0, "nowhere near a station")
		ok(str(o.drop.how) == "clean", "nothing goes wrong on your first one")
		ok(float(o.pay) > 0.0 and g.drops.text(o).contains("cut your lights"), "it pays, and says what to do")
	g.S.bmarket = {"done": 0, "open": false}
	g.drops.st().cool = {}
	ok(g.drops.offers_for(g.db.system_of(wi)).is_empty(), "nothing until the Black Market is open")
	g.drops.st().done = 5
	var n := {"clean": 0, "crew": 0, "patrol": 0}
	for i in range(400):
		n[g.drops.roll(0, 1)] += 1
	ok(n.clean > 160 and n.crew > 40 and n.patrol > 40, "mostly clean, sometimes not (%s)" % n)

func test_clean():
	var j := _at_mark("clean")
	ok(str(j.drop.st) == "here" and str(g.drops.prompt().text).contains("Cut the lights"), "at the mark, the key cuts your lights")
	var sig: float = g.pilot.signature()
	g.interact.use()
	ok(g.drops.dark() and g.pilot.signature() < sig * 0.5, "dark, you are much harder to see")
	ok(_until(j, ["come"], 30.0), "you wait, and somebody comes")
	var s: Dictionary = g.combat.find(g.S.worlds[int(j.drop.wi)], int(j.drop.ship))
	ok(not g.combat.foe_of_player(s), "your guns leave them alone")
	var was: float = g.S.credits
	ok(_until(j, ["swap"], 30.0), "they come alongside by themselves")
	for i in range(300):
		g.time += DT
		g.drops.step(DT)
	ok(not _live(j) and is_equal_approx(g.S.credits - was, float(j.pay)), "the load goes over and you are paid")
	ok(g.merchant.contra_have(str(j.res)) == 0 and g.drops.st().done == 1, "nothing left aboard")
	ok(g.S.worlds[int(j.drop.wi)].warships.is_empty(), "and they are gone")
	ok(g.drops.sig_k() == 1.0, "your lights are back on")

## Cutting the lights is a sequence, and says how fast you may go.
func test_lights():
	var j := _at_mark("clean")
	var L = g.drops.lights
	ok(L.lamp(0.0) == 1.0 and L.heat() == 1.0 and L.dim() == 0.0, "all lit at the mark")
	g.S.velocity = Vector2(60, 0)
	ok(str(g.drops.prompt().held).contains("45") and g.drops.label(j).contains("45"), "too fast to cut them, and it says how slow")
	g.S.velocity = Vector2.ZERO
	g.drops.cut(j)
	for i in range(14):
		g.drops.step(DT)
	ok(L.lamp(0.0) == 0.0 and L.lamp(1.0) == 1.0, "the bow is out while the stern still burns")
	ok(L.heat() < 1.0 and L.heat() > 0.0, "and the engines are running down")
	for i in range(30):
		g.drops.step(DT)
	ok(L.lamp(1.0) == 0.0 and L.heat() == 0.0 and L.dim() == 1.0, "then everything is out")
	g.comms.said.clear()
	for i in range(80):
		g.drops.step(DT)
	ok(str(j.drop.st) == "wait" and L.SCRAPS.clean.has(str(g.comms.said.back() if not g.comms.said.is_empty() else "")), "you overhear a radio in the dark")
	g.S.velocity = Vector2(80, 0)
	g.drops.step(DT)
	ok(g.drops.dark(), "drifting is fine")
	g.S.velocity = Vector2(120, 0)
	for i in range(30):
		g.drops.step(DT)
	ok(not g.drops.dark() and L.lamp(1.0) == 1.0 and L.heat() == 1.0, "too fast, and they are all back")

func test_patrol():
	var j := _at_mark("patrol")
	g.drops.cut(j)
	var wi := int(j.drop.wi)
	var close := INF
	var seen := false
	for i in range(600):
		g.time += DT
		g.drops.step(DT)
		g.law.step_response(DT, wi, g.db.system_of(wi), g.S.worlds[wi])      # (it sends police home that nobody called)
		for s in g.S.worlds[wi].warships:
			if s.get("police", false):
				close = minf(close, (s.p as Vector2).distance_to(g.S.player))
				seen = seen or close < g.contraband.scan_range()
		if str(j.drop.st) == "come":
			break
	ok(close < 300.0 and not seen, "a patrol passes right by and misses you in the dark (%d)" % int(close))
	ok(str(j.drop.st) == "come", "then the buyer comes")
	j.drop.dark = false
	ok(close < g.contraband.scan_range(), "with your lights on it would have scanned you")
	# lights on in the middle of it
	j = _at_mark("patrol")
	g.drops.cut(j)
	g.S.velocity = Vector2(200, 0)
	g.drops.step(DT)
	g.drops.step(DT)
	ok(not g.drops.dark() and str(j.drop.st) == "here", "flying lights you up")

func test_trap():
	var j := _at_mark("crew", 2)
	g.drops.cut(j)
	ok(_until(j, ["come"]), "a crew comes in like a buyer")
	var wi := int(j.drop.wi)
	ok(not g.S.worlds[wi].warships.any(func(s): return g.combat.foe_of_player(s)), "and shows nothing yet")
	_until(j, ["fight"])
	var foes: Array = g.S.worlds[wi].warships.filter(func(s): return g.combat.foe_of_player(s))
	ok(str(j.drop.st) == "fight" and foes.size() == 3, "close by, it is a trap (%d)" % foes.size())
	for s in foes:
		g.S.worlds[wi].warships.erase(s)
	g.drops.step(DT)
	ok(str(j.drop.st) == "here", "beat them and the buyer is still to come")
	g.drops.cut(j)
	_until(j, ["swap"])
	var pay := float(j.pay)
	var was: float = g.S.credits
	for i in range(300):
		g.drops.step(DT)
	ok(g.S.credits - was > pay * 1.2, "and pays you more for it")
	# or run for it
	j = _at_mark("crew")
	g.drops.cut(j)
	_until(j, ["fight"])
	g.S.player += Vector2(g.drops.LOSE + 200.0, 0)
	g.drops.step(DT)
	ok(_live(j) and str(j.drop.st) == "go" and str(j.drop.how) == "clean", "run, and the buyer names another place")

func test_leaving():
	var j := _at_mark("clean")
	g.drops.cut(j)
	_until(j, ["come"])
	var p: Vector2 = j.drop.p
	g.S.player += Vector2(1200, 0)
	g.drops.step(DT)
	ok(_live(j) and str(j.drop.st) == "go" and j.drop.p != p, "fly off and the buyer names another place")
	for i in range(g.drops.MOVES):
		g.drops._move(j, int(j.drop.wi))
	ok(not _live(j) and g.merchant.contra_have(str(j.res)) == 0, "too often, and the job and its load are gone")
	# a scan that takes the load ends it, and the ships don't hang about
	j = _at_mark("clean")
	g.drops.cut(j)
	_until(j, ["come"])
	g.bus.emit_event("scanned", {"by": "police", "wi": int(j.drop.wi), "found": {str(j.res): int(j.n)}})
	ok(not _live(j), "a scan that finds the load ends the job")
	for i in range(100):
		g.drops.step(DT)
	ok(g.S.worlds[int(j.drop.wi)].warships.is_empty(), "and the buyer leaves")

func test_robbing_the_buyer():
	var j := _at_mark("clean")
	g.drops.cut(j)
	_until(j, ["come"])
	var s: Dictionary = g.combat.find(g.S.worlds[int(j.drop.wi)], int(j.drop.ship))
	s.sh = 0.0
	s.hp = float(s.hp) * 0.8
	g.drops.step(DT)
	ok(not _live(j) and g.combat.foe_of_player(s), "shoot at the buyer and they shoot back")
	ok(g.btrade.spare(str(j.res)) == int(j.n), "the load is yours to sell")
	ok(not g.travel_events.st().get("debt", {}).is_empty(), "but somebody will be sent after you")
	g.S.current = 0
	ok(g.drops.offers_for(g.db.system_of(0)).is_empty(), "and nobody deals with you for a while")

func test_screens():
	var j := _at_mark("clean")
	var es: Array = g.contracts_app.entries().filter(func(e): return str(e.key) == "cargo:%d" % int(j.id))
	ok(es.size() == 1 and str(es[0].cat) == "backroom" and str(es[0].title).contains("empty space"), "it is on the Black Market page")
	j.drop.st = "go"
	ok(g.marks.targets(true).any(func(m): return m.p == j.drop.p), "on your way, the mark is on the map")
	j.drop.st = "here"
	var ms: Array = g.marks.targets(true).filter(func(m): return str(m.key) == "cargo:%d" % int(j.id))
	ok(ms.size() == 1 and ms[0].p == null and int(ms[0].wi) == int(j.drop.wi), "at the mark, it is where you are")
	ok(g.mlog.TYPES.has(g.merchant.log_key(j)), "and your record has a line for it")
	g.ui.open("c_backroom")
	g.ui.close()
	g.S.current = g.universe.station_planet(int(j.to))
	g.merchant.step_jobs()
	ok(_live(j), "docking at the station there doesn't deliver it")
