extends RefCounted
## Trading with a clock or a hand on the stick: loads that need looking after
## (careers/special_cargo.gd), refining ore (careers/refinery.gd) and timed
## deals (careers/deals.gd).

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_offers, test_hot, test_live, test_core, test_refine, test_refine_limits, test_deals, test_keep]

func ok(cond: bool, msg: String):
	t.ok(cond, "cargo: " + msg)

const DT := 1.0 / 30.0

func _fresh():
	t.fresh()
	if g.scenes.in_mode():
		g.scenes.exit({})
	g.S.current = g.universe.station_planet(g.db.system_of(int(g.S.current)))
	g.S.velocity = Vector2.ZERO
	g.ship.compute()

## A load aboard, out in open space.
func _load(tw: String) -> Dictionary:
	_fresh()
	g.S.player = Vector2(6000, 5000)
	var j := {"id": 7000, "from": 0, "to": 1, "res": g.special.KINDS[tw].goods[0], "n": 10, "pay": 1000.0, "twist": tw, "hops": 1, "tier": 1,
		"t0": float(g.S.play_time), "hull0": g.combat.flag_hp(), "dmg": 0.0}
	g.merchant.st().jobs = [j]
	g.special.hull = -1.0
	g.special.tick = 0.0
	g.special.face = float(g.S.facing)
	return j

func _fly(sec: float, turn := 0.0, boost := false):
	for i in range(int(sec / DT)):
		g.S.facing = float(g.S.facing) + turn * DT
		g.S.velocity = Vector2.from_angle(float(g.S.facing)) * 220.0
		g.ship.boost = boost
		g.special.step(DT)
	g.ship.boost = false

func test_offers():
	_fresh()
	var si: int = g.merchant.here_si()
	var seen := {}
	for to in g.merchant.destinations(si):
		for k in g.merchant.ORDER:
			for i in range(12):
				var o: Dictionary = g.merchant.make_offer(si, int(to), str(k), 20)
				if g.special.is_kind(str(o.get("twist", ""))):
					seen[str(o.twist)] = k
					ok(k in g.special.KINDS[o.twist].goods, "only the goods that suit it (%s)" % k)
	ok(seen.size() == 3, "stations post all three kinds of special load (%s)" % str(seen.keys()))
	var j := _load("live")
	ok(g.merchant.load_name(j) == "Live animals" and g.merchant.TWIST_TEXT.live != "", "and say what it is")
	_fly(1.0)
	ok(g.special.CargoFx.kind("job:7000") == "live", "it rides in a crate of its own")

func test_hot():
	var j := _load("hot")
	ok(g.merchant.time_left(j) > 400.0 and g.merchant.time_left(j) < INF, "unstable ore has a time limit")
	_fly(0.2)
	var was: float = g.special.time_left(j)
	g.S.flag_hp = g.combat.flag_hp()
	g.special.hull = g.combat.flag_hp() + g.combat.flag_max() * 0.2
	g.special.step(DT)
	ok(g.special.time_left(j) < was - 10.0, "a hit takes time off it")
	g.pilot.st()
	var hp: float = g.combat.flag_hp() + g.pilot.shield("f") + g.pilot.shield("r")
	j.t0 = float(g.S.play_time) - 9999.0
	g.merchant.step_jobs()
	ok(not g.merchant.st().jobs.has(j), "out of time, it blows and the contract is lost")
	ok(g.combat.flag_hp() + g.pilot.shield("f") + g.pilot.shield("r") < hp and g.combat.flag_hp() > 0.0, "which hurts, but doesn't kill")

func test_live():
	var j := _load("live")
	_fly(10.0, 0.5)
	ok(float(j.care) < 0.2 and g.merchant.payout(j) == 1000.0, "gentle turns don't bother them")
	_fly(8.0, 2.4)
	ok(float(j.care) > g.special.SORE, "throwing the ship about does (%.2f)" % float(j.care))
	var pay: float = g.merchant.payout(j)
	ok(pay < 1000.0 and pay >= 1000.0 * g.special.LEAST, "and costs pay (%d)" % int(pay))
	_fly(20.0)
	pay = g.merchant.payout(j)
	_fly(5.0)
	ok(float(j.care) < 0.1 and g.merchant.payout(j) == pay, "they calm down, but what is done is done")

func test_core():
	var j := _load("core")
	_fly(5.0, 0.0, true)
	ok(float(j.care) > 0.4 and float(j.care) < 0.75, "boosting heats the cores (%.2f)" % float(j.care))
	_fly(15.0)
	ok(float(j.care) < 0.05, "and they cool down again")
	_fly(12.0, 0.0, true)
	ok(not g.merchant.st().jobs.has(j), "boost on and on, and they go out of the airlock")

func _ore(n: int) -> int:
	_fresh()
	g.S.player = g.traffic.station_c(int(g.S.current)) if not g.merchant.docked() else g.S.player
	for i in range(g.S.cargo.size()):
		g.S.cargo[i] = 0
	g.S.clean_ore = {}
	var i := int(g.db.planets[int(g.S.current)].resources[0])
	g.S.cargo[i] = n
	return i

func test_refine():
	for how in g.refinery.WAYS:
		var i := _ore(20)
		ok(g.merchant.docked() and g.refinery.lock(i) == "", "ore can be refined at a station")
		var raw: float = g.industry.hold_offer().cr
		ok(g.refinery.start(i, how), "a %s batch goes in" % how)
		ok(int(g.S.cargo[i]) == 0, "the ore leaves the hold")
		var b: Dictionary = g.refinery.st().batches[0]
		ok(not g.refinery.take(b), "it isn't ready at once")
		g.S.play_time = float(g.S.play_time) + 700.0
		ok(g.refinery.take(b) and int(g.S.cargo[i]) == int(20 * float(g.refinery.WAYS[how].keep)), "fewer units come out")
		var cr: float = g.industry.hold_offer().cr
		ok(absf(cr - raw * float(g.refinery.WAYS[how].pay)) < raw * 0.05 + 3.0, "worth more than the raw load (%d, was %d)" % [int(cr), int(raw)])
		var got: float = g.industry.sell_hold()
		ok(got > raw, "and sold for it (%d)" % int(got))
		ok(g.refinery.extra(i) == 0.0 and int(g.S.cargo[i]) == 0, "once")

func test_refine_limits():
	var i := _ore(20)
	g.refinery.start(i, "slow")
	g.S.play_time = float(g.S.play_time) + 700.0
	g.refinery.take(g.refinery.st().batches[0])
	ok(g.refinery.lock(i) != "", "refined ore can't be refined again")
	g.S.cargo[i] = int(g.S.cargo[i]) + 10
	ok(g.refinery.raw(i) == 10, "ore mined since is raw")
	var add: float = g.refinery.extra(i)
	g.S.cargo[i] = 6
	ok(g.refinery.extra(i) < add, "ore used up elsewhere takes its share with it")
	i = _ore(20)
	g.S.clean_ore = {str(i): 20}
	var was: float = g.industry.hold_offer().cr
	ok(float(g.refinery.plan(i, "slow").was) >= was - 1.0, "clean ore keeps its price")
	for k in range(g.refinery.MOST):
		g.S.cargo[i] = 10
		g.refinery.start(i, "quick")
	g.S.cargo[i] = 10
	ok(not g.refinery.start(i, "quick"), "a refinery takes %d batches at a time" % g.refinery.MOST)

func test_deals():
	_fresh()
	g.merchant.st().events = {}
	ok(g.merchant.docked(), "docked")
	g.deals.top_up()
	var ds: Array = g.deals.list()
	ok(ds.size() > 0, "docking finds something worth flying for (%d)" % ds.size())
	for d in ds:
		ok(float(d.pays) > float(d.cost) and g.deals.left(d) > 300.0, "%s: %d for %d" % [d.k, int(d.pays), int(d.cost)])
		ok(g.galaxy.local().has(int(d.sell)) and int(d.hops) <= 4, "close by")
	var ev: Dictionary = g.merchant.st().events.values()[0]
	ev.until = float(g.S.play_time) - 1.0
	ok(g.deals.list().size() == ds.size() - 1 or ds.is_empty(), "and it ends when the clock runs out")

## "Sell all" leaves what you're keeping.
func test_keep():
	_fresh()
	var lo = g.loadout
	lo.st().pack.clear()
	lo.st().keep = {}
	ok(lo.kept("star") and not lo.kept("chip"), "rare finds are kept until you say otherwise")
	lo.pack_add("star", 1)
	lo.pack_add("chip", 2)
	lo.pack_add("tags", 3)
	lo.set_keep("tags", true)
	ok(is_equal_approx(lo.sell_value(), lo.value_of("chip") * 2), "the price on the button leaves them out")
	ok(lo.sell_all() > 0.0 and lo.pack_count("chip") == 0, "the rest sells")
	ok(lo.pack_count("star") == 1 and lo.pack_count("tags") == 3, "what you're keeping stays")
	lo.set_keep("star", false)
	lo.set_keep("tags", false)
	ok(lo.sell_all() > 0.0 and lo.pack_count("star") == 0 and lo.pack_count("tags") == 0, "until you stop keeping it")
	ok(lo.st().keep == {"star": false}, "only your own choices are saved")
	var cs: Dictionary = g.contraband.st()
	cs.hold = {"starsalt": 4}
	ok(g.contraband.sale_units_of("starsalt") == 4, "contraband is offered to a fence")
	lo.set_keep("illicit:starsalt", true)
	ok(g.contraband.sale_units_of("starsalt") == 0 and g.contraband.sale_value() == 0.0, "but not what you're keeping")
	lo.set_keep("illicit:starsalt", false)
	cs.hold = {}
