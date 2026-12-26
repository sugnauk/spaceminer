extends RefCounted
## The drug trade (careers/black_trade.gd): what each place pays, buying where
## it is legal, a crew's boss, the store at a criminal base, city dealers and
## the guards who watch them, and the screens for it.

const Fence := preload("res://src/stations/fence_desk.gd")
var t
var g
var dens

func _init(tests):
	t = tests
	g = tests.g
	dens = preload("res://src/tests/tests_dens.gd").new(tests)

func suites() -> Array:
	return [test_market_prices, test_buying, test_boss, test_store, test_dealers, test_corner, test_street_prices]

func ok(c: bool, what: String):
	t.ok(c, what)

func _open():
	t.fresh()
	g.S.bmarket = {"done": 3, "open": true}
	g.S.credits = 50000.0

func test_market_prices():
	_open()
	var bt = g.btrade
	var seen := {}
	for si in range(g.db.systems.size()):
		for k in bt.goods():
			var p: float = bt.place_k(si, k)
			if p < bt.LOW - 0.001 and not k in bt.made_in(si) or p > bt.HIGH + 0.001:
				ok(false, "%d %s is out of range (%.2f)" % [si, k, p])
			seen[snappedf(p, 0.01)] = true
	ok(seen.size() > 15, "prices differ from place to place")
	g.S.current = int(g.universe.station_planet(g.universe.outlaw_si()))
	var one: float = g.contraband.price("starsalt")
	ok(bt.quote("starsalt", 40) < one * 40 * 0.95, "selling a lot drops the price")
	g.contraband.st().hold = {"starsalt": 30}
	ok(is_equal_approx(bt.quote("starsalt", 30), g.contraband.sale_value()), "what it says is what it pays")
	g.merchant.st().jobs = [{"twist": "smuggle", "res": "starsalt", "n": 10}]
	ok(bt.spare("starsalt") == 20, "a run's load is not yours to sell")
	g.merchant.st().jobs = []

func test_buying():
	_open()
	var bt = g.btrade
	var any := false
	for c in g.smuggling.contacts():
		var si: int = g.smuggling.contact_si(c)
		for k in bt.made_in(si):
			any = true
			ok(bt.buy_price(si, k) > g.contraband.price_in(si, k), "%s: no profit in selling %s back next door" % [c, k])
			ok(bt.buy_price(si, k) < bt.goods()[k].price * bt.LOW, "%s: a profit in flying %s elsewhere" % [c, k])
			ok(bt.stock(si, k) >= 10, "and a few crates of it")
	ok(any, "somebody sells")

func test_boss():
	_open()
	var bt = g.btrade
	dens._aboard("kitchens")
	ok(bt.boss_at() == "kitchens", "Slake buys at her own table")
	g.contraband.st().hold = {"starsalt": 5}
	ok(bt.bulk_lock("kitchens") != "", "not for a handful")
	g.contraband.st().hold = {"starsalt": 300}
	g.cbay.items("den:kitchens")["illicit:driftmoss"] = 200
	var mins: float = bt.bulk_value("kitchens") / float(g.pay.RATE[g.pay.rank()])
	ok(mins > 15.0 and mins < 60.0, "a huge stash is worth a good while's work (%.0f min)" % mins)
	ok(bt.quote("starsalt", 20) > bt.bulk_price("kitchens", "starsalt") * 20, "the market pays more for the first of it")
	ok(bt.quote("starsalt", 300) < bt.bulk_price("kitchens", "starsalt") * 300 * 2.0, "but not much more for all of it")
	var before: float = g.S.credits
	var worth: float = bt.bulk_value("kitchens")
	ok(is_equal_approx(bt.bulk("kitchens"), worth) and g.S.credits > before, "she pays for the lot")
	ok(bt.aboard().is_empty() and bt.bulk_goods("kitchens").is_empty(), "and takes your store's too")
	dens._off()

func test_store():
	_open()
	var room = dens._aboard("kitchens")
	var cb = g.cbay
	ok(room.store != Vector2.INF and room.displays.any(func(d): return str(d.item.kind) == "store"), "your pallets stand by the berth")
	ok(cb.here_station() == "den:kitchens" and cb.cells("den:kitchens") > 0, "they keep a store for you")
	g.contraband.st().hold = {"starsalt": 30}
	ok(cb.store("den:kitchens", "illicit:starsalt", 30) == 30 and g.contraband.count("hold") == 0, "it goes in")
	ok(cb.units_at("den:kitchens") == 30, "and is there")
	ok(cb.send_lock("den:kitchens", "base", "illicit:starsalt", 10) != "", "no freight crew carries it")
	ok(cb.take("den:kitchens", "illicit:starsalt", 30) == 30, "it comes out again")
	dens._off()

func _city() -> int:
	return int(g.btrade.cities()[0])

func test_dealers():
	_open()
	var bt = g.btrade
	ok(not bt.cities().is_empty(), "some city has a dealer")
	for si in range(g.db.systems.size()):
		for k in bt.wants(si):
			if not g.contraband.illegal_here(k, si):
				ok(false, "a dealer in %s where the law allows %s" % [g.galaxy.sys(si).name, k])
	var si := _city()
	var k := str(bt.wants(si)[0])
	var n: int = bt.room(si, k)
	ok(n >= bt.ROOM[0] and n <= bt.ROOM[1] and bt.dealer_price(k) > bt.goods()[k].price * bt.HIGH, "they want a few and pay the most")
	g.contraband.st().hold = {k: 30}
	var got: float = bt.dealt(si, k, 30)
	ok(is_equal_approx(got, bt.dealer_price(k) * n) and bt.room(si, k) == 0 and bt.spare(k) == 30 - n, "only as many as they have room for")
	bt.caught(si, k, 5)
	ok(bt.spare(k) == 25 - n and bt.shy(si) > 0.0, "seen: the goods are gone and so are they")
	g.S.play_time = float(g.S.play_time) + bt.ROUND + 1.0
	ok(bt.shy(si) == 0.0, "for a while")

	for q in bt.cities():
		var plan: Dictionary = load("res://src/planets/city_plans.gd").PLANS.get(str(g.sites.capitals.city_site(q).key), {})
		ok(not plan.get("alleys", []).is_empty(), "%s has a back lane to stand in" % g.sites.capitals.city_name(q))

## In the street: the corner can be walked to, a clean hand-over and a seen one.
func test_corner():
	_open()
	var si := _city()
	var site: Dictionary = g.sites.capitals.city_site(si)
	g.S.current = int(g.sites.planet_of(site))
	g.sites.enter(str(site.key), 0, {})
	var s = g.sites.scene()
	var d = s.dealer
	ok(d != null and d.on(), "a dealer stands in %s" % site.name)
	if d == null or not d.on():
		g.scenes.exit()
		return
	ok(s.map.reached[int(d.p.y / 24.0) * int(s.map.w) + int(d.p.x / 24.0)] == 1, "where you can walk")
	ok(d.guards.size() == 2, "with two guards about")
	var k := str(g.btrade.wants(si)[0])
	g.contraband.st().hold = {k: 30}
	s.player.p = d.p + Vector2(0, 24)
	s.update_near()
	ok(s.near is Dictionary and str(s.near.kind) == "dealer", "you can talk to them")
	s.interact()
	ok(s.modal != null and s.modal.box.get_child_count() > 2, "they say what they want")
	s.modal.close()
	for n in s.npcs:
		if n.has("rt") and str(n.rt.kind) == "guard":
			n.p = d.p + Vector2(3000, 0)
	var have: int = g.btrade.spare(k)
	d.start(k, 3)
	for i in range(60):
		d.step(0.05)
	ok(g.btrade.spare(k) == have - 3 and d.deal.is_empty() and d.on(), "nobody looking: sold")
	ok(d.users.list.size() >= 2 and d.lookout != Vector2.INF, "customers and a lookout share the lane")
	var u: Dictionary = d.users.list[0]
	g.btrade.st().get_or_add("fed", {})[u.key] = 0.0
	g.contraband.st().hold[u.k] = 5
	s.player.p = u.p + Vector2(0, 14)
	s.update_near()
	ok(s.near is Dictionary and s.near.has("user"), "they ask you for one")
	s.interact()
	for i in range(40):
		d.step(0.05)
	ok(d.users.is_high(u) and g.btrade.spare(str(u.k)) == 4 and d.deal.is_empty(), "sold one dose in the lane")
	g.contraband.st().hold = {k: have - 3}
	s.player.p = d.p + Vector2(0, 24)
	d.warned = false
	d.guards[0].p = d.p + Vector2(0, 40)
	d.step(0.01)
	ok(d.warned, "the lookout calls it when a guard comes")
	d.guards[0].face = -PI * 0.5
	d.start(k, 3)
	for i in range(20):
		d.step(0.05)
	ok(g.btrade.spare(k) == have - 6 and not d.on() and g.btrade.shy(si) > 0.0, "a guard looking on: goods gone, dealer gone")
	g.scenes.exit()              # or the next suite is handed this city

func test_street_prices():
	_open()
	g.opening.st().all = true
	g.ui.open("c_trade")
	ok(g.ui.body.find_children("*", "Label", true, false).size() > 12, "the page has it all")
	g.ui.close()
	var room = dens._aboard("kitchens")
	g.contraband.st().hold = {"starsalt": 60, "driftmoss": 12}
	var f = Fence.new(g, room)
	room.open_modal(f)
	for tab in f.kiosk_tabs():
		f.pick_tab(str(tab[0]))
		ok(f.box.get_child_count() >= 2, "%s has something" % tab[1])
	f.pick_tab("sell")
	f._sold("starsalt", 10)
	ok(g.btrade.spare("starsalt") == 50, "ten sold over the counter")
	f.close()
	dens._off()
