extends RefCounted
## Ship auctions: the catalogue, looking a lot over, bidding against rivals,
## selling, the one-off ships (careers/auctions.gd) and both rooms
## (stations/auction_house.gd).

const Refit := preload("res://src/core/refit.gd")
const Auctions := preload("res://src/careers/auctions.gd")
const Cast := preload("res://src/onfoot/cast.gd")

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_auction_paint, test_auction_works, test_auction_sales, test_auction_bidding, test_auction_sell, test_auction_ones, test_auction_rooms]

func ok(c: bool, what: String):
	t.ok(c, what)

func test_auction_paint():
	var rf = g.purchases.refit
	var vx = preload("res://src/art/voxel.gd").new(g)
	var rare: Array = Refit.PAINTS.filter(func(p): return str(p.get("kind", "")) == "auction" and not p.has("model"))
	var ones: Array = Refit.PAINTS.filter(func(p): return p.has("model"))
	ok(rare.size() == 12 and ones.size() == 6, "twelve rare colourways and six one-off ships (%d, %d)" % [rare.size(), ones.size()])
	ok(rare.all(func(p): return Refit.PATTERNS.has(str(p.get("pattern", ""))) and p.has("from")), "every rare colourway has a pattern the shader knows, and a story")
	var sold := {}
	for h in Auctions.HOUSES:
		for k in Auctions.HOUSES[h].rare + Auctions.HOUSES[h].one:
			sold[k] = not Refit.paint_def(k).is_empty()
	ok(sold.size() == 18 and not sold.values().has(false), "each comes up at one house or both")
	for p in ones:
		ok(vx.has_sprite(str(p.model)) and g.purchases._hull_id(str(p.hull)) >= 0 and p.has("does"), "%s has its own model, a hull and something only it does" % p.name)
	ok(rare.all(func(p): return rf.paint_lock(0, str(p.key)) == Refit.ONLY), "no paint shop sells them")
	ok(Refit.SHOP.size() == 6 and Refit.SHOP.all(func(k): return rf.paint_lock(0, k) == ""), "the paint shop mixes six plain colours")
	vx.free()

func test_auction_sales():
	var A = g.auctions
	g.S.credits = 500000.0
	for h in Auctions.HOUSES:
		ok(A.house_at(g.db.system_by_key(str(Auctions.HOUSES[h].system))) == h, "%s stands in a system there is" % Auctions.HOUSES[h].name)
		var hulls := {}
		var colours := {}
		for n in range(1, 41):
			var c: Dictionary = A._catalogue(h, n)
			var here := {}
			for l in c.lots:
				here[int(l.hull)] = true
				hulls[int(l.hull)] = true
				colours[str(l.paint)] = true
				if float(g.db.hull(int(l.hull)).price) <= 0.0 or float(l.worth) <= 0.0 or A.open_price(l) >= float(l.worth) or str(l.paint) == "":
					ok(false, "%s sale %d: a lot that makes no sense: %s" % [h, n, l])
			if here.size() != Auctions.LOTS:
				ok(false, "%s sale %d has %d different ships" % [h, n, here.size()])
		ok(hulls.size() >= 12, "%s: the ships change from sale to sale (%d in 40)" % [h, hulls.size()])
		ok(A.rare_keys(h).all(func(k): return colours.has(k)), "%s: every rare colourway of the house turns up" % h)
	var a: Dictionary = A.sale("round")
	ok(A.sale("round") == a, "a sale stays the same while it lasts")
	A.step(Auctions.EVERY + 1.0)
	ok(int(A.sale("round").n) == int(a.n) + 1, "and new ships come in after it")

func test_auction_bidding():
	var A = g.auctions
	g.S.credits = 5000000.0
	var c: Dictionary = A.sale("round")
	var l: Dictionary = c.lots[0]
	for p in Auctions.PARTS:
		ok(A.look("round", 0, p) != "", "you can look at the %s" % p)
	ok(int(c.looks) == Auctions.LOOKS - 3, "and each look takes one of the sale's")
	ok(A.begin("round", 0) and (A.bid.seats as Array).size() == 3, "three rivals bid against you")
	ok(not A.begin("round", 1), "one lot at a time")
	A.nudge_limit(l, 1)
	A.set_limit(l, A.open_price(l) * 0.5)
	ok(not A.bid_up() and A.bid_lock() == "Over your limit", "your limit holds you back")
	A.set_limit(l, 0.0)
	var had: float = g.S.credits
	for s in A.bid.seats:
		s.max = float(A.bid.price) * 1.2
	A._wait_all()
	var got := ""
	var rounds := 0
	while got != "sold" and rounds < 4000:
		rounds += 1
		if str(A.bid.lead) != "you":
			ok(A.bid_up(), "you top their bid") if rounds < 3 else A.bid_up()
		got = A.step_bid(0.1)
	ok(got == "sold" and str(l.to) == "you", "you win once they are past their limits")
	ok(float(l.price) <= float(l.worth) and is_equal_approx(had - float(g.S.credits), float(l.price) + float(l.mend)), "and pay your bid, and the mending")
	ok(g.S.hull_owned.has(int(l.hull)) and Refit.paint_of(g.S, int(l.hull)) == str(l.paint), "the ship is yours, in its colours")
	ok(Refit.works_of(g.S, int(l.hull)).on == l.works and not l.works.is_empty(), "with what was built into it")
	A.finish()
	# let the next one go: a rival takes it and flies it
	var l2: Dictionary = c.lots[1]
	A.begin("round", 1)
	for s in A.bid.seats:
		s.max = float(l2.worth)
	A._wait_all()
	A.let_go()
	ok(A.skip() == "sold" and Auctions.RIVALS.has(str(l2.to)), "let it go and a rival takes it")
	ok(int(A.flown_by(str(l2.to)).get("hull", -1)) == int(l2.hull) and not g.S.hull_owned.has(int(l2.hull)), "who flies it from then on")
	A.finish()
	var guests := 0
	for i in range(60):
		guests += int(not A.guest(int(g.S.current), func(_h): return true).is_empty())
	ok(guests > 0 and guests < 60, "and may be in a hangar when you call (%d of 60)" % guests)
	var s2 := {}
	A.st().flown["marr"] = {"hull": g.purchases._hull_id("kestrel"), "paint": "rare_radar"}
	A.wear(s2, "marr")
	ok(str(s2.get("model", "")) == "vx_ship_kestrel" and str(s2.get("coat", "")) == "rare_radar", "Marr flies beside you in what she won")
	for who in Auctions.RIVALS:
		ok(Cast.portrait(who) != null, "%s has a face" % who)

## The modifications that come with a ship.
func test_auction_works():
	var A = g.auctions
	var rf = g.purchases.refit
	for h in Auctions.HOUSES:
		for n in range(1, 41):
			for l in A._catalogue(h, n).lots:
				var one: bool = Refit.paint_def(str(l.paint)).has("model")
				var want: int = Auctions.WORKS_BY_RANK[Auctions.rank(l)] - int(one)
				if l.works.size() != want or not l.works.all(func(k): return Refit.works_fit(g.db, int(l.hull), str(k)) and l.works.count(k) == 1):
					ok(false, "%s sale %d: wrong modifications on %s: %s" % [h, n, A.title(l, g.db), l.works])
	ok(A.worth(9, "rare_gold", 3) > A.worth(9, "rare_gold"), "modifications add to the price")
	var i: int = g.purchases._hull_id("kestrel")
	if not g.S.hull_owned.has(i):
		g.S.hull_owned.append(i)
	g.select_hull(i)
	g.ship.compute()
	var read := func(k: String) -> float:
		g.ship.compute()
		match str(Refit.WORKS[k].stat):
			"speed": return float(g.ship.st.top)
			"turn": return float(g.ship.st.turn)
			"guns", "rate": return g.ship.gun_dps(["M"], "frigate")
			"hull": return g.combat.flag_max()
			"shield": return g.pilot.shield_max()
			"cargo": return float(g.ship.st.cap)
			"mining": return float(g.ship.st.dmg)
			"scan": return float(g.ship.st.scan)
			"burn": return float(g.ship.st.burn)
		return Refit.mult(g.S, i, str(Refit.WORKS[k].stat))
	for k in Refit.WORKS:
		A.st().works.clear()
		var was: float = read.call(k)
		rf.add_works(i, [k])
		var now: float = read.call(k)
		ok(absf(now / was - float(Refit.WORKS[k].k)) < 0.02, "%s does what it says (x%.3f)" % [Refit.WORKS[k].name, now / was])
	A.st().works.clear()
	rf.add_works(i, ["overbored", "skin", "eyes"])
	rf.add_works(i, ["gimbals", "skin"])
	var w: Dictionary = Refit.works_of(g.S, i)
	ok(w.have.size() == 4 and w.on.size() == 3, "a second one adds what is new, and three work at once")
	ok(not rf.set_works(i, "gimbals", true) and rf.set_works(i, "eyes", false) and rf.set_works(i, "gimbals", true), "you choose which three")
	var page := VBoxContainer.new()
	g.ui.w_ship.build_works(page, i)
	ok(page.get_child_count() == 6, "on the ship's page")
	page.free()
	rf.strip(i)
	ok(Refit.works_of(g.S, i).have.is_empty(), "they go with the ship")

func test_auction_sell():
	var A = g.auctions
	g.S.credits = 100000.0
	var i: int = g.purchases._hull_id("nomad")
	g.S.hull_owned.append(i)
	g.purchases.refit.give(i, "rare_dune")
	ok(A.can_sell().has(i) and not A.can_sell().has(int(g.S.hull_id)), "a spare ship can be sold, the one you fly can't")
	var n: int = A.put_up("round", i)
	ok(n == Auctions.LOTS and str(A.sale("round").lots[n].paint) == "rare_dune", "it goes up as the last lot, in its colours")
	ok(A.begin("round", n) and not A.you_in(), "and you don't bid on it")
	for s in A.bid.seats:
		s.max = float(A.bid.price) * 1.3
	A._wait_all()
	var had: float = g.S.credits
	ok(A.skip() == "sold", "it sells")
	ok(is_equal_approx(float(g.S.credits) - had, roundf(float(A.bid.lot.price) * (1.0 - Auctions.FEE))), "you are paid less the house's share")
	ok(not g.S.hull_owned.has(i) and Refit.paint_of(g.S, i) == "", "the ship and its colours are gone")
	A.finish()
	# never worth buying new to sell on
	for h in range(g.db.data.HULLS.size()):
		if float(g.db.hull(h).price) > 0.0 and A.own_worth(h) * 1.1 * (1.0 - Auctions.FEE) >= float(g.db.hull(h).price):
			ok(false, "%s sells for more than it costs new" % g.db.hull(h).name)

func test_auction_ones():
	var A = g.auctions
	for p in Refit.PAINTS.filter(func(q): return q.has("model")):
		var i: int = g.purchases._hull_id(str(p.hull))
		if not g.S.hull_owned.has(i):
			g.S.hull_owned.append(i)
		g.purchases.refit.give(i, str(p.key))
		ok(Refit.model_of(g.S, i, g.db) == str(p.model), "%s is drawn as itself" % p.name)
		g.select_hull(i)
		g.ship.compute()
		ok(float(g.ship.st.top) > 0.0, "and flies")
	var nn: int = g.purchases._hull_id(str(Refit.paint_def("lot_noname").hull))
	g.select_hull(nn)
	A.st().code = Auctions.CODE_AFTER
	ok(A.secret_hold() == 0, "No Name's hold is locked at first")
	var had: float = g.S.credits
	for wi in range(Auctions.CODE_AFTER):
		A.on_dock(wi)
	ok(A.secret_hold() > 0 and float(g.S.credits) > had, "after a few stations somebody knows the code")
	A.st().one["lot_noname"] = "you"
	g.purchases.refit.strip(nn)
	ok(str(A.st().one["lot_noname"]) == "", "a one-off you lose goes back to the auctions")

func test_auction_rooms():
	g.S.credits = 500000.0
	for h in Auctions.HOUSES:
		g.S.current = g.db.capital_planet(g.db.system_by_key(str(Auctions.HOUSES[h].system)))
		ok(g.exchange.dock(), "dock at %s" % g.db.systems[g.db.system_of(int(g.S.current))].name)
		g.exchange._swap("res://src/stations/auction_house.tscn", {"house": h, "wi": int(g.S.current)})
		var room = g.exchange.node
		ok(room.has_method("show_lot") and str(room.house) == h, "%s opens" % Auctions.HOUSES[h].name)
		room._process(0.05)
		ok(room.people.size() > 20, "with a crowd")
		for q in room.DESKS[h] + room.PLACES[h]:
			ok(not room.blocked(room.C + q + Vector2(0, 16), 7.0), "you can stand at %s" % q)
		ok(not room.blocked(room.OUT, 7.0), "and leave")
		room.player.p = room.C + room.DESKS[h][2] + Vector2(0, 16)
		room.update_near()
		ok(room.near != null and str(room.near.kind) == "lots", "the desk has the catalogue")
		room.interact()
		ok(room.modal != null, "which opens")
		for id in room.modal.kiosk_tabs():
			room.modal.pick_tab(str(id[0]))
		room.modal.closed.emit()
		room.modal = null
		ok(room.begin(0) and room.modal != null, "bidding starts")
		room.modal._process(0.05)
		room._process(0.05)
		g.auctions.let_go()
		room.modal._go()
		ok(bool(g.auctions.bid.over), "and is over once you let it go and skip")
		room.modal._go()
		ok(g.auctions.bid.is_empty(), "then the room moves on")
		room.modal = null
		room.leave()
		g.exchange._unmount()
