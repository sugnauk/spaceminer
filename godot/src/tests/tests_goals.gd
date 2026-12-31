extends RefCounted
## Crafting and progression checks: money ores versus crafting materials,
## the crafting bench, craft-only gear, upgrade materials, goals and "Make it"
## orders and save compatibility. Run by tests.gd.

var g
var t      # tests.gd harness (ok, fresh, step)

func _init(game, harness):
	g = game
	t = harness

func ok(c: bool, what: String):
	t.ok(c, what)

func suites() -> Array:
	return [test_split, test_material_trade, test_round_trip, test_output_export, test_bay_ore, test_local_cost, test_bench, test_grid_match, test_craft_gear, test_upgrade_mats, test_ship_marks, test_upgrade_refund, test_sustained, test_mastery,
		test_goal_plan, test_make_it, test_tiers, test_save_compat, test_only_miners_mine, test_diggers, test_ship_parts, test_parts_leave_hull, test_folding_wings, test_steering_jets]

func run_all():
	for s in suites():
		t.fresh()
		s.call()

func idx(name: String) -> int:
	for i in range(g.db.res_count):
		if str(g.db.res(i).name) == name:
			return i
	return -1

func test_split():
	var money := 0
	for i in range(g.db.res_count):
		if g.db.is_money(i):
			money += 1
			ok(str(g.db.res(i).source) == "rock", "money ores are mined (%s)" % g.db.res(i).name)
	ok(money >= 6, "several money ores (%d)" % money)
	# no recipe, gear or upgrade ever asks for a money ore
	var clean := true
	for c in g.db.data.CRAFT:
		for k in g.goals.craft_mats(c):
			clean = clean and not g.db.is_money(int(k))
	for r in g.db.data.RECIPES:
		for k in r.inp:
			clean = clean and not g.db.is_money(int(k))
	for s in g.db.data.EQUIPMENT:
		for e in g.db.data.EQUIPMENT[s]:
			for k in e.get("mats", {}):
				clean = clean and not g.db.is_money(int(k))
	for l in range(g.UPGRADE_MATS.size()):
		for k in g.upgrade_mats(l):
			clean = clean and not g.db.is_money(int(k))
	ok(clean, "no recipe, gear or upgrade uses a money ore")
	# every early belt has both kinds
	for pi in range(3):
		var has_money := false
		var has_craft := false
		for r in g.db.planets[pi].resources:
			has_money = has_money or g.db.is_money(int(r))
			has_craft = has_craft or not g.db.is_money(int(r))
		ok(has_money and has_craft, "%s spawns money and crafting ores" % g.db.planets[pi].name)
	# delivery: money sold, materials kept
	var silver := idx("Silver")
	var iron := idx("Iron")
	var hold: Array = g.empty_cargo()
	hold[silver] = 5
	hold[iron] = 7
	var cr0 := float(g.S.credits)
	g.industry.deliver(0, hold, Vector2.ZERO, false)
	ok(int(g.S.stock[silver]) == 0 and float(g.S.credits) > cr0, "money ore sold on delivery")
	ok(int(g.S.stock[iron]) == 7, "crafting ore kept on delivery")

## A station that makes (role "sell") or uses ("buy") a good, or -1.
func station_with(k: String, r: String) -> int:
	for si in range(g.db.systems.size()):
		if g.market.role(si, k) == r:
			return si
	return -1

func test_material_trade():
	var iron := idx("Iron")
	g.S.credits = 10000.0
	ok(g.industry.material_good(iron) == "bulkore", "iron trades as bulk ore")
	# one economy: buy where the station makes bulk ore, out of its real store
	var maker := station_with("bulkore", "sell")
	var user := station_with("bulkore", "buy")
	ok(maker >= 0 and user >= 0, "a station makes bulk ore and one uses it")
	g.S.current = g.db.capital_planet(maker)
	var s0: float = g.market.stock(maker, "bulkore")
	var price: float = g.industry.material_buy_price(iron, 10)
	ok(g.industry.buy_lock(iron, 10) == "", "the bulk ore maker sells iron")
	ok(g.industry.buy_material(iron, 10), "buy crafting ore at the exchange")
	ok(int(g.S.stock[iron]) == 10 and absf(float(g.S.credits) - (10000.0 - price * 10.0)) < 0.01, "paid the station's price")
	ok(absf(s0 - g.market.stock(maker, "bulkore") - 10.0 * 7.0 / 18.0) < 0.01, "the units came out of the station's store")
	ok(g.industry.sell_lock(iron, 10) != "" and g.industry.sell_stock(iron, 10) == 0.0, "the maker doesn't buy iron back")
	# sell where bulk ore is used: the store fills
	g.S.current = g.db.capital_planet(user)
	var none := station_with("bulkore", "")
	g.S.current = g.db.capital_planet(none)
	ok(none >= 0 and g.industry.buy_lock(iron, 10) != "" and not g.industry.buy_material(iron, 10), "a station that doesn't trade bulk ore sells no iron")
	ok(g.industry.sell_lock(iron, 10) != "", "nor buys it")
	g.S.current = g.db.capital_planet(user)
	var u0: float = g.market.stock(user, "bulkore")
	var cr := float(g.S.credits)
	var each: float = g.industry.material_sell_price(iron, 10)
	var got: float = g.industry.sell_stock(iron, 10)
	ok(int(g.S.stock[iron]) == 0 and got > 0.0 and absf(got - each * 10.0) < 0.01, "sold at half the station's rate (%.0f)" % got)
	ok(absf(g.market.stock(user, "bulkore") - u0 - 10.0 * 7.0 / 18.0) < 0.01, "the units went into the station's store")
	ok(absf(float(g.S.credits) - cr - got) < 0.01, "sale credited")
	ok(not g.industry.buy_material(idx("Gold"), 1), "money ores can't be bought as materials")
	# an empty store sells nothing, and its price is up
	var d: Dictionary = g.market.inv(maker)
	g.S.current = g.db.capital_planet(maker)
	var full: float = g.industry.material_buy_price(iron)
	d["bulkore"] = 1.0
	ok(g.industry.material_buy_price(iron) > full, "a short store charges more")
	ok(not g.industry.buy_material(iron, 10), "can't buy more than the store holds")
	# rare finds keep the old exchange price
	ok(g.industry.material_good(idx("Crystal")) == "" and g.industry.buy_lock(idx("Crystal"), 10) == "", "rare finds trade anywhere")
	# the bench's Buy missing buys the shortfall from the store
	d["bulkore"] = g.market.target(maker, "bulkore")
	g.S.stock[iron] = 3
	var mats := {iron: 8}
	ok(g.industry.buy_missing_lock(mats) == "", "buy missing is open")
	ok(g.industry.buy_missing(mats) == "" and int(g.S.stock[iron]) == 8, "buy missing tops the stock up")
	ok(g.industry.buy_missing_lock(mats) == "Nothing missing", "nothing left to buy")

## Buying materials and selling them straight back never pays, at any station,
## for anything it buys, whatever is on its shelf and however the trade is
## split. (Pricing a whole batch at the rate before it moved the store did.)
func test_round_trip():
	var ind = g.industry
	var trades := 0
	var gains: Array = []
	for i in range(g.db.res_count):
		g.S.stock[i] = 0
	for si in range(g.db.systems.size()):
		g.S.current = g.db.capital_planet(si)
		for i in range(g.db.res_count):
			var k: String = ind.material_good(i)
			if g.db.is_money(i) or (k != "" and g.market.role(si, k) != "buy"):
				continue
			var cap: float = g.market.cap(si)
			for level in ([0.02, 0.05, 0.1, 0.14, 0.2, 0.3, 0.5, 0.75, 0.98] if k != "" else [1.0]):
				for way in [[10, 10], [10, 1], [1, 10], [60, 60]]:
					if k != "":
						g.market.inv(si)[k] = cap * level
					var n: int = maxi(way[0], way[1])
					if ind.buy_lock(i, n) != "":
						continue
					g.S.credits = 1e7
					for b in range(n / int(way[0])):
						ind.buy_material(i, way[0])
					var paid := 1e7 - float(g.S.credits)
					for s in range(n / int(way[1])):
						ind.sell_stock(i, way[1])
					trades += 1
					if paid <= 0.0 or int(g.S.stock[i]) != 0 or float(g.S.credits) > 1e7:
						gains.append("%s at %s, %d%% full, %s: %.0f" % [str(g.db.res(i).name), g.universe.station_name(si), int(level * 100.0), str(way), float(g.S.credits) - 1e7])
						g.S.stock[i] = 0
	ok(trades > 1000 and gains.is_empty(), "no round trip at a station gains money (%d tried) %s" % [trades, str(gains.slice(0, 5))])
	# one lot pays what the same units pay one at a time
	var user := station_with("bulkore", "buy")
	var iron := idx("Iron")
	g.S.current = g.db.capital_planet(user)
	var shelf: Dictionary = g.market.inv(user)
	var got := {}
	for lot in [60, 1]:
		shelf["bulkore"] = 5.0
		g.S.stock[iron] = 60
		got[lot] = 0.0
		for s in range(60 / int(lot)):
			got[lot] = float(got[lot]) + ind.sell_stock(iron, lot)
	ok(absf(float(got[60]) / float(got[1]) - 1.0) < 0.02, "one lot pays what singles do (%.0f, %.0f)" % [float(got[60]), float(got[1])])
	# ores that share a store: the hold's offer is what it pays
	for i in range(g.S.cargo.size()):
		g.S.cargo[i] = 0
	shelf["bulkore"] = 5.0
	for i in [iron, idx("Nickel")]:
		g.progress.discover(i, g.S.player)      # catalogued already: no bounty in the sums
	g.S.cargo[iron] = 30
	g.S.cargo[idx("Nickel")] = 30
	var offer: float = ind.hold_offer().cr
	var cr := float(g.S.credits)
	ind.sell_hold()
	ok(offer > 0.0 and absf(float(g.S.credits) - cr - offer) <= 1.0, "the hold sells for its offer (%.0f, offered %.0f)" % [float(g.S.credits) - cr, offer])

## One economy, stage 3: craft costs and goal shortfalls are priced from
## this system's station stores.
func test_local_cost():
	var iron := idx("Iron")
	var maker := station_with("bulkore", "sell")
	var none := station_with("bulkore", "")
	g.S.current = g.db.capital_planet(maker)
	var v: Dictionary = g.industry.local_value(iron)
	ok(bool(v.local) and absf(float(v.cr) - g.industry.material_buy_price(iron)) < 0.01, "iron costs the maker's price")
	var c: Dictionary = g.industry.local_cost({iron: 10})
	ok(absf(float(c.cr) - g.industry.material_buy_price(iron, 10) * 10.0) < 0.01 and bool(c.local), "a set of materials sums local prices")
	# a short store makes crafting dearer
	var d: Dictionary = g.market.inv(maker)
	d["bulkore"] = 1.0
	ok(float(g.industry.local_value(iron).cr) > float(v.cr), "a short store raises the craft price")
	d["bulkore"] = g.market.target(maker, "bulkore")
	g.S.current = g.db.capital_planet(none)
	var off: Dictionary = g.industry.local_cost({iron: 10})
	ok(not bool(off.local) and off.off.has("Iron") and absf(float(off.cr) - float(g.db.res(iron).value) * 10.0) < 0.01, "where no store sells it, iron is mined at base value")
	ok(not bool(g.industry.local_value(idx("Gold")).local), "money ore can't be bought")
	ok(g.goals.buy_text(iron) == "mine it", "the goal says mine it")
	# the bench prices a blueprint here: materials plus bench time
	var b: Dictionary = {}
	for x in g.crafting.of_kind("mod"):
		b = x
		break
	if not b.is_empty():
		var lc: Dictionary = g.crafting.local_cost(b)
		var want: float = float(g.industry.local_cost(g.crafting.mats_for(b)).cr) + g.crafting.craft_time(b) * float(g.crafting.data().get("time_value", 8.0))
		ok(absf(float(lc.cr) - want) < 0.01, "bench cost is local materials plus time")
	# a goal's raw shortfall is priced and buyable here
	g.S.current = g.db.capital_planet(maker)
	ok(g.goals.buy_text(iron).begins_with("buy here"), "the goal offers to buy it here")
	g.S.stock[iron] = 0
	g.S.credits = 100000.0
	g.goals.set_goal("craft:%d:%d" % [iron, 6])
	var p: Dictionary = g.goals.plan("craft:%d:%d" % [iron, 6])
	if int(p.raws.get(iron, 0)) > 0:
		ok(float(p.buy.cr) > 0.0, "the plan prices its raw shortfall (%.0f CR)" % float(p.buy.cr))
		var bm: Dictionary = g.goals.buy_mats(p)
		ok(g.industry.buy_missing(bm) == "" and int(g.S.stock[iron]) >= int(p.raws[iron]), "buy missing fills the plan's shortfall")

## Base revamp stage 8: surplus your hub can't store stands in your base's
## cargo bay (no more automatic shipping); a plant with nowhere to put its
## product stops.
func test_output_export():
	var iron := idx("Iron")
	var wi: int = g.base.st().wi
	g.cbay.st().base = {}
	g.industry.stockpiled = 0
	# fill the hub so delivered iron overflows
	g.S.stock[idx("Crystal")] = g.industry.storage_cap()
	var lots0: int = g.market.freight().size()
	var sold0 := float(g.S.market.sold[iron])
	var hold: Array = g.empty_cargo()
	hold[iron] = 18
	g.industry.deliver(wi, hold, Vector2.ZERO, false)
	ok(int(g.S.stock[iron]) == 0, "nothing kept when the hub is full")
	ok(g.market.freight().size() == lots0, "nothing ships itself to a station")
	ok(int(g.cbay.items("base").get("ore:%d" % iron, 0)) == 18, "the surplus stands in the cargo bay")
	ok(is_equal_approx(float(g.S.market.sold[iron]), sold0), "and isn't sold until you sell it")
	ok(g.industry.stockpile_text() != "", "the stock panel says where it went")
	# money ore your drones bring in doesn't sell either (Angus: sell at a station)
	var money := -1
	for i in range(g.db.res_count):
		if g.db.is_money(i):
			money = i
			break
	var msold := float(g.S.market.sold[money])
	var mh: Array = g.empty_cargo()
	mh[money] = 12
	g.industry.deliver(wi, mh, Vector2.ZERO, false)
	ok(is_equal_approx(float(g.S.market.sold[money]), msold) and int(g.cbay.items("base").get("ore:%d" % money, 0)) == 12, "drone money ore waits in the cargo bay")
	# a full bay: the plant stops
	var it: Dictionary = g.cbay.items("base")
	it["ore:%d" % idx("Crystal")] = g.cbay.cells("base") * g.cbay.unit()
	ok(not g.industry.output_room(iron), "no room in stores or bay")
	var b := {"key": "refinery", "recipe": "auto", "busy": "", "prog": 0.0, "status": ""}
	g.S.stock[iron] = 40
	g.industry.process(b, wi, 1.0)
	ok(str(b.busy) == "" and str(b.status).begins_with("output full"), "a plant with nowhere to put its product waits (%s)" % str(b.status))
	g.cbay.st().base = {}
	g.S.stock[iron] = 0
	g.S.stock[idx("Crystal")] = 0

## Ore in your base's cargo bay counts for crafting, after your stock.
func test_bay_ore():
	var ind = g.industry
	var iron := idx("Iron")
	var id := "ore:%d" % iron
	g.cbay.st().base = {id: 30}
	g.S.stock[iron] = 10
	ok(ind.have(iron) == 40 and g.crafting.have(iron) == 40, "stock and bay count together")
	ok(ind.missing_of({iron: 45}) == {iron: 5}, "only what neither holds is missing")
	ok(ind.pay(0.0, {iron: 25}) and int(g.S.stock[iron]) == 0 and int(g.cbay.items("base")[id]) == 15, "stock goes first, the bay pays the rest")
	ok(not ind.pay(0.0, {iron: 16}) and int(g.cbay.items("base")[id]) == 15, "too little takes nothing")
	ok(ind.pay(0.0, {iron: 15}) and not g.cbay.items("base").has(id), "an emptied lot is gone from the bay")
	# the crafting bench, with everything it needs in the bay
	var b: Dictionary = g.crafting.of_kind("munition").filter(func(q): return g.crafting.has(str(q.key)))[0]
	var mats: Dictionary = g.crafting.mats_for(b)
	g.pilot.st().missiles = 0
	for r in mats:
		g.S.stock[int(r)] = 0
		g.cbay.st().base["ore:%d" % int(r)] = int(mats[r])
	ok(g.crafting.craft(str(b.key), "workshop"), "the bench builds from bay ore: " + g.crafting.lock(str(b.key), "workshop"))
	ok(g.cbay.items("base").is_empty(), "and uses it up")
	# plants: plain Auto leaves the crates alone, a picked recipe uses them
	var rec: Dictionary = {}
	for q in g.db.data.RECIPES:
		if q.building == "refinery" and not q.has("plan") and (q.inp as Dictionary).has(str(iron)):
			rec = q
			break
	for i in range(g.db.res_count):
		g.S.stock[i] = 0
	for k in rec.inp:
		g.cbay.st().base["ore:%d" % int(k)] = int(rec.inp[k])
	var p := {"key": "refinery", "recipe": "auto", "busy": "", "prog": 0.0, "status": ""}
	ind.process(p, 0, 0.01)
	ok(str(p.busy) == "" and not g.cbay.items("base").is_empty(), "plain Auto leaves your crates alone")
	var out := int((rec.out as Dictionary).keys()[0])
	g.S.worlds[0].structures.append({"key": "refinery", "p": Vector2.ZERO, "recipe": "auto", "prog": 0.0, "busy": "", "status": "idle"})
	g.goals.craft_order(out, 1)
	ok(str(g.goals.pick_recipe("refinery").get("key", "")) == str(rec.key), "a production order can use the bay")
	g.goals.toggle_run()
	p.recipe = str(rec.key)
	ind.process(p, 0, 0.01)
	ok(str(p.busy) == str(rec.key) and g.cbay.items("base").is_empty(), "a recipe you picked uses the bay")
	g.cbay.st().base = {}

func test_bench():
	var iron := idx("Iron")
	var ri := idx("Refined iron")
	var c: Dictionary = g.goals.craft_by_key("r_ref_iron")
	ok(not c.is_empty(), "bench has the refined iron recipe")
	ok(not g.goals.can_craft(c), "can't craft without materials")
	g.S.stock[iron] = 10
	ok(g.goals.craft("r_ref_iron", 5) == 2, "crafts as many as the materials allow")
	ok(int(g.S.stock[iron]) == 2 and int(g.S.stock[ri]) == 2, "bench consumes inputs and adds outputs")
	# schematic-gated recipes stay locked
	var st: Dictionary = g.goals.craft_by_key("r_steel")
	ok(g.goals.craft_lock(st) != "", "steel needs its schematics")
	g.S.plans["steel"] = true
	ok(g.goals.craft_lock(st) == "", "the schematics unlock it")
	g.S.stock[ri] = 4
	g.S.stock[idx("Nickel")] = 4
	ok(g.goals.craft("r_steel", 1) == 1, "steel crafted at the bench")

func test_grid_match():
	var c: Dictionary = g.goals.craft_by_key("r_ref_iron")
	var cells: Array = []
	for cell in c.grid:
		cells.append(-1 if cell == null else int(cell[0]))
	ok(g.goals.match_grid(cells).get("key", "") == "r_ref_iron", "the recipe's own pattern matches")
	# the same shape shifted one column still matches (Minecraft rule)
	var gear: Dictionary = g.goals.craft_by_key("g_weapon_11")
	var gc: Array = []
	for cell in gear.grid:
		gc.append(-1 if cell == null else int(cell[0]))
	ok(g.goals.match_grid(gc).get("key", "") == "g_weapon_11", "drill head pattern matches")
	var empty: Array = []
	empty.resize(9)
	empty.fill(-1)
	ok(g.goals.match_grid(empty).is_empty(), "an empty grid matches nothing")
	var shifted: Array = empty.duplicate()
	shifted[0] = idx("Iron")
	shifted[1] = idx("Iron")
	var shifted2: Array = empty.duplicate()
	shifted2[7] = idx("Iron")
	shifted2[8] = idx("Iron")
	ok(g.goals._norm(shifted) == g.goals._norm(shifted2), "patterns are compared after shifting to the corner")

func test_craft_gear():
	var key := "g_weapon_11"
	var c: Dictionary = g.goals.craft_by_key(key)
	var slot := str(c.eq[0])
	var i := int(c.eq[1])
	ok(g.db.eq(slot, i).get("craft", 0) == 1, "drill head is craft-only")
	g.S.credits = 1e9
	ok(g.equip_lock(slot, i) != "" and not g.equip(slot, i), "craft-only gear can't be bought")
	for k in g.goals.craft_mats(c):
		g.S.stock[int(k)] = int(g.goals.craft_mats(c)[k])
	ok(g.goals.craft(key) == 1, "gear crafted")
	ok(g.S.owned[slot].has(i), "crafted gear is owned")
	ok(g.equip(slot, i) and int(g.S.equipment[slot]) == i, "crafted gear can be fitted")
	ok(g.goals.craft_lock(c) != "", "a piece is only crafted once")
	# legendary gear is craft-only
	var legendary := 0
	for s in g.db.data.EQUIPMENT:
		for e in g.db.data.EQUIPMENT[s]:
			if float(e.get("cost", 0)) >= 70000.0:      # above the dearest shop part (content.py EQ_SHOP_SCALE)
				ok(int(e.get("craft", 0)) == 1, "%s is craft-only" % e.name)
			if int(e.get("craft", 0)) == 1 and float(e.get("cost", 0)) >= 36000.0:
				legendary += 1
	ok(legendary >= 6, "legendary gear found (%d)" % legendary)
	# hulls stay credit-only
	var hull_craft := false
	for h in g.db.data.HULLS:
		hull_craft = hull_craft or h.get("craft", 0)
	ok(not hull_craft, "ships are bought with credits")

func _take_mats(key: String):
	var need: Dictionary = g.ups.mats(key)
	for k in need:
		g.S.stock[int(k)] = int(need[k])

func test_upgrade_mats():
	var up = g.ups
	g.S.credits = 1e9
	ok(g.buy_upgrade("laser") and g.buy_upgrade("laser") and is_equal_approx(1e9 - float(g.S.credits), 3000.0), "the first two marks need only credits, 3,000 on a small ship")
	ok(not up.mats("laser").is_empty(), "mark 3 needs materials")
	ok(not g.buy_upgrade("laser"), "blocked without materials")
	_take_mats("laser")
	ok(g.buy_upgrade("laser") and up.level("laser") == 3, "credits plus materials buy the mark")
	# company upgrades keep their own ladder
	ok(not g.upgrade_mats(2).is_empty() and up.cost("droneTech") == 300 and up.cost("refine") == 5000, "drone engineering keeps its price, the sales network starts at 5,000")

## Marks belong to one ship, are priced by its class, and the last two are earned.
func test_ship_marks():
	var up = g.ups
	var rp = g.reputation
	g.S.credits = 1e9
	var small: int = int(g.S.hull_id)
	var big := -1
	var mid := -1
	for i in range(g.db.data.HULLS.size()):
		match str(g.db.hull(i).cls):
			"M": mid = i
			"X": big = i
	for h in [mid, big]:
		g.S.hull_owned.append(h)
	ok(up.cost("engine", small) == 1000 and up.cost("engine", mid) == 5000 and up.cost("engine", big) == 40000, "the first mark costs 1,000 on a small ship, 5,000 on a medium one, 40,000 on a capital")
	# what mark 5 does, against none
	g.ship.compute()
	var st0: Dictionary = g.ship.st.duplicate()
	var dps0: float = g.ship.gun_dps(["S"], "frigate")
	for k in ["laser", "guns", "engine", "cargo", "tractor", "range", "fuel"]:
		up.set_level(k, 5)
	g.ship.compute()
	var st: Dictionary = g.ship.st
	ok(is_equal_approx(float(st.dmg), float(st0.dmg) * 2.5) and is_equal_approx(g.ship.gun_dps(["S"], "frigate"), dps0 * 1.5), "mark 5: mining 2.5 times, ship guns 1.5 times")
	ok(is_equal_approx(float(st.top), float(st0.top) * 1.3) and is_equal_approx(float(st.fuel_cap), float(st0.fuel_cap) * 2.0) and int(st.cap) == int(int(st0.cap) * 1.75), "mark 5: engine +30%, fuel doubled, hold +75%")
	ok(is_equal_approx(float(st.range), float(st0.range) + 120.0) and float(st.reach) > float(st0.reach) + 119.0, "mark 5: 120 more mining range and tractor reach")
	g.S.hull_id = mid
	g.ship.compute()
	ok(up.level("laser") == 0, "another ship starts at mark 0")
	# a cargo part adds at most the ship's own hold
	g.S.hull_id = small
	up.set_level("cargo", 0)
	g.S.owned.cargo.append(3)
	g.S.equipment.cargo = 3
	g.ship.compute()
	ok(int(g.ship.st.cap) == int(g.ship.st.cells) * 3 * 2, "container racks double a small hold at most")
	g.S.equipment.cargo = 0
	# mark 4: standing; mark 5: standing and a contract a tier above the ship
	up.set_level("laser", 3)
	var who: String = up.runner()
	ok(who != "", "somebody runs the first station")
	var full: float = g.factions.standing(who) if g.factions.is_ai(who) else 0.0
	g.factions.change(who, -full, "test")
	ok(up.lock("laser").contains("Trusted") and not g.buy_upgrade("laser"), "mark 4 waits for Trusted standing")
	g.factions.change(who, 20.0, "test")
	ok(up.lock("laser") != "", "Friendly isn't enough")
	g.factions.change(who, 40.0, "test")
	_take_mats("laser")
	ok(up.lock("laser") == "" and g.buy_upgrade("laser") and up.level("laser") == 4, "Trusted pilots get mark 4")
	ok(up.contract_tier(small) == 2 and up.contract_tier(mid) == 3 and up.contract_tier(big) == 4, "mark 5 asks for a Hard contract on a small ship, Veteran on a medium, Elite on a capital")
	_take_mats("laser")
	ok(up.lock("laser").contains("Hard contract") and not g.buy_upgrade("laser"), "mark 5 waits for a contract")
	rp.on_board_mission({"kind": "salvage", "faction": who, "tier": 1}, true)
	ok(up.lock("laser") != "", "a Standard contract isn't enough")
	g.bus.emit_event("contract", {"id": "merc:9", "kind": "escort", "state": "failed", "grade": 4})
	ok(up.lock("laser") != "", "nor is a failed one")
	rp.on_board_mission({"kind": "salvage", "faction": who, "tier": 2}, true)
	ok(g.buy_upgrade("laser") and up.maxed("laser") and not g.buy_upgrade("laser"), "a Hard contract opens mark 5, and that is the last")
	rp.st().hardest = {}
	g.bus.emit_event("contract", {"id": "merc:9", "kind": "escort", "state": "done", "grade": 4})
	ok(rp.hardest(who) == 4, "contracts away from the board count too")

## Every credit and material an older save put into its upgrades comes back.
func test_upgrade_refund():
	var s: Dictionary = g.new_state(true)
	s.upgrades = {"laser": 4, "engine": 0, "cargo": 1, "tractor": 0, "range": 0, "refine": 1, "fuel": 0, "droneTech": 3, "fleetPower": 2}
	s.version = g.saver.VERSION
	s.erase("ship_ups")
	s.credits = 100.0
	var iron := -1
	for i in range(g.db.res_count):
		if str(g.db.res(i).name) == "Iron":
			iron = i
	var had: int = int(s.stock[iron])
	s = g.saver.migrate(s)
	var want: float = 100.0 + g.price(60, 1.7, 0) + g.price(60, 1.7, 1) + g.price(60, 1.7, 2) + g.price(60, 1.7, 3) + g.price(55, 1.6, 0) + g.price(240, 1.85, 0) + g.price(500, 1.7, 0) + g.price(500, 1.7, 1)
	ok(is_equal_approx(float(s.credits), want) and int(s.stock[iron]) == had + 22, "old upgrades pay back their credits and materials (%d)" % int(s.credits))
	ok(not s.upgrades.has("laser") and int(s.upgrades.refine) == 0 and int(s.upgrades.droneTech) == 3 and not s.upgrades.has("fleetPower"), "drone engineering stays, fleet power is refunded")
	s = g.saver.migrate(s)
	ok(is_equal_approx(float(s.credits), want), "and only once")

## Ship mastery grows from every career, and each ship has paths that suit it.
func test_mastery():
	var pr = g.progress
	var gain := func(f: Callable) -> float:
		var was := float(pr.mastery().xp)
		f.call()
		return float(pr.mastery().xp) - was
	var kill: float = gain.call(func(): g.bus.emit_event("ship_destroyed", {"who": "crimson", "cls": "fighter", "by": "you"}))
	var big: float = gain.call(func(): g.bus.emit_event("ship_destroyed", {"who": "crimson", "cls": "cruiser", "by": "you"}))
	ok(kill > 0.0 and big > kill, "fighting earns mastery, a cruiser more than a fighter (%.0f, %.0f)" % [kill, big])
	ok(gain.call(func(): g.bus.emit_event("ship_destroyed", {"who": "crimson", "cls": "fighter", "by": ""})) == 0.0, "somebody else's kill earns none")
	var short: float = gain.call(func(): g.bus.emit_event("contract", g.merchant._event({"id": 1, "twist": "", "hops": 1}, "done")))
	var far: float = gain.call(func(): g.bus.emit_event("contract", g.merchant._event({"id": 2, "twist": "", "hops": 4}, "done")))
	ok(short > 0.0 and far > short, "hauling earns it, more the further you go (%.0f, %.0f)" % [short, far])
	ok(gain.call(func(): g.bus.emit_event("contract", {"id": "ground:1", "kind": "ground", "state": "done"})) == 0.0, "work on foot is not the ship's")
	ok(gain.call(func(): g.bus.emit_event("cargo_sold", {"amount": 10, "profit": -50.0})) == 0.0, "goods sold at a loss earn nothing")
	ok(gain.call(func(): g.bus.emit_event("cargo_sold", {"amount": 10, "profit": 900.0})) > 0.0, "a trade that pays does")
	ok(gain.call(func(): g.bus.emit_event("scanned", {"by": "you", "charted": 1})) > 0.0, "charting a system earns it")
	ok(gain.call(func(): g.bus.emit_event("scanned", {"by": "police"})) == 0.0, "being scanned does not")
	# every ship: two paths or more, mining ones only where there is a mining tool
	var keys: Array = g.db.data.MASTERY.map(func(p): return p.key)
	var good := true
	for h in g.db.data.HULLS:
		var mines: bool = h.has("dig") or h.guns.any(func(s): return str(s).ends_with("m"))
		good = good and h.paths.size() >= 2 and h.paths.all(func(k): return k in keys) and h.paths.has("extraction") == mines
	ok(good, "every ship has paths that suit it")
	# a save from before: a fighter on the mining path keeps its xp, path and rank
	g.S.hull_id = 9
	g.S.mastery["9"] = {"xp": 2600.0, "spec": "hunting"}
	ok(pr.mastery_level() == 3 and g.ship.spec("hunting") == 2, "an old choice keeps its rank")
	var plain: float = g.ship.gun_dps(["M"], "fighter")
	var shield: float = g.pilot.shield_max()
	pr.choose_spec("extraction")
	ok(str(pr.mastery().spec) == "hunting", "a path this ship lacks can't be taken")
	pr.choose_spec("gunnery")
	ok(str(pr.mastery().spec) == "gunnery" and pr.paths().any(func(p): return p.key == "hunting"), "the old path stays on the list after a change")
	ok(is_equal_approx(g.ship.gun_dps(["M"], "fighter"), plain * 1.1), "gunnery rank 1: 10% more gun damage")
	pr.mastery().xp = 10000.0
	ok(is_equal_approx(g.ship.gun_dps(["M"], "fighter"), plain * 1.2) and is_equal_approx(g.pilot.shield_max(), shield * 1.15), "rank 3: 20% more damage, 15% more shield")
	pr.choose_spec("hunting")
	ok(g.ship.spec("hunting") == 3, "and it can be taken back")

## What a mining tool really holds on your ship, and what it lacks.
func test_sustained():
	g.ship.compute()
	var w: Array = g.db.data.EQUIPMENT.weapon
	var base: Dictionary = g.ship.sustained()
	ok(is_equal_approx(float(base.hold), float(base.peak)) and base.needs.is_empty(), "the starter laser holds its full damage")
	var lance: Dictionary = g.ship.sustained(w[3])
	ok(float(lance.hold) < float(lance.peak) * 0.5 and lance.needs.size() == 2, "a void lance on starter parts settles far below its rating (%d of %d, needs %s)" % [int(lance.hold), int(lance.peak), str(lance.needs)])
	for k in lance.needs.size():
		var slot: String = ["reactor", "cooling"][k]
		for i in range(g.db.data.EQUIPMENT[slot].size()):
			if str(g.db.eq(slot, i).name) == str(lance.needs[k]):
				g.S.equipment[slot] = i
	g.S.equipment.weapon = 3
	g.ship.compute()
	var fixed: Dictionary = g.ship.sustained()
	ok(is_equal_approx(float(fixed.hold), float(fixed.peak)), "the parts it names fix it (%d of %d)" % [int(fixed.hold), int(fixed.peak)])

func test_goal_plan():
	g.S.plans["steel"] = true
	# jump permits are gone: no permit goals, even for a system not yet charted
	g.S.open_systems.erase("1")
	g.goals.cache = {}
	ok(g.goals.plan("permit:1").is_empty(), "there are no jump permit goals")
	ok(not g.goals.candidates().any(func(k): return str(k).begins_with("permit:")), "no permit goal is offered")
	g.S.open_systems["1"] = true
	# exercise the planner on a steel order
	var steel := idx("Steel")
	g.S.contracts.active.append({"id": 99001, "res": steel, "n": 20, "kind": "rare", "faction": "", "reward": {"credits": 3000.0}})
	g.goals.cache = {}
	var p: Dictionary = g.goals.plan("contract:99001")
	g.S.contracts.active.pop_back()
	g.goals.cache = {}
	ok(not p.is_empty(), "a steel contract has a goal plan")
	var found := false
	for n in p.items:
		if int(n.res) == steel:
			found = true
			ok(n.kids.size() == 2, "steel expands into refined iron and nickel")
	ok(found, "the plan lists steel")
	ok(p.raws.has(idx("Iron")) and p.raws.has(idx("Nickel")), "plan names the ores to mine")
	ok(p.locks.size() > 0, "plan says a plant or schematic is still missing")
	ok(not p.ready and float(p.frac) < 0.5, "an empty stock is far from ready")
	ok(g.goals.tracker_lines().size() >= 1, "tracker has a goal line")
	# with no jump permit goals a fresh corporation can have nothing on offer;
	# the tracker then points at charting, surveys and the recipe book
	g.S.contracts.active.append({"id": 99002, "res": steel, "n": 20, "kind": "rare", "faction": "", "reward": {"credits": 3000.0}})
	g.goals.cache = {}
	ok(g.goals.candidates().has("contract:99002"), "a rare-ore contract is offered as a goal")
	g.S.contracts.active.pop_back()
	g.goals.cache = {}

func test_make_it():
	g.S.credits = 1e9
	g.S.plans["refining"] = true
	g.industry.build("refinery", 0)
	var iron := idx("Iron")
	var copper := idx("Copper")
	var si := idx("Silicon")
	g.S.stock[iron] = 40
	g.S.stock[copper] = 40
	g.S.stock[si] = 40
	g.goals.craft_order(idx("Refined iron"), 3)
	g.goals.refresh()
	var r: Dictionary = g.industry.auto_recipe("refinery")
	ok(str(r.get("key", "")) == "ref_iron", "a running order steers Auto plants (picked %s)" % r.get("key", "none"))
	ok(g.goals.wants(iron), "the order keeps the ore it needs")
	for k in range(200):
		g.industry.step(0.1)
		g.goals.step(0.1)
	ok(int(g.S.stock[idx("Refined iron")]) >= 3, "plants made the order")
	ok(not g.goals.running(), "the order finished by itself")
	# without an order Auto no longer starves cheap recipes forever
	g.S.stock[idx("Copper wire")] = 400
	ok(str(g.industry.auto_recipe("refinery").get("key", "")) != "wire", "Auto rotates away from piled-up goods")

func test_tiers():
	var c: Dictionary = g.goals.state()
	# tier reveal state seeds silently
	g.goals.check_tiers()
	ok(c.has("tiers"), "tiers tracked")

func test_save_compat():
	# an older save has no corp state: it is created on demand
	g.S.erase("corp")
	g.S.earned = 2e5
	g.S.stock[idx("Gold")] = 10
	var cr := float(g.S.credits)
	var c: Dictionary = g.goals.state()
	ok(c.has("goal") and not c.has("level"), "an older save gets its goals")
	ok(int(g.S.stock[idx("Gold")]) == 0 and float(g.S.credits) > cr, "money ores in an older stock are cashed in")
	var path := "user://test_goals.save"
	# a save from when corporations had levels: they go, the rest stays
	c.level = 12
	c.xp = 340.0
	c.crafted = 7
	cr = float(g.S.credits)
	ok(g.saver.save(path), "save with corp state")
	g.S = g.new_state(true)
	ok(g.saver.load_game(path), "load")
	c = g.goals.state()
	ok(int(c.crafted) == 7 and not c.has("level") and not c.has("xp"), "an old level is dropped, goals survive")
	ok(is_equal_approx(float(g.S.credits), cr), "dropping the level costs no credits")
	for e in ["", ".bak1", ".bak2"]:
		if FileAccess.file_exists(path + e):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path + e))

# ------------------------------------------------- mining ships and moving parts

func _hull_of(key: String) -> int:
	for i in range(g.db.data.HULLS.size()):
		if str(g.db.hull(i).key) == key:
			return i
	return -1

## Only a hull with a mining mount cuts rock; the starter always can, and what
## was spent on mining on any other ship comes back.
func test_only_miners_mine():
	var keys: Array = []
	for i in range(g.db.data.HULLS.size()):
		if g.db.mines(i):
			keys.append(str(g.db.hull(i).key))
	keys.sort()
	ok(keys == ["badger", "bastion", "cauldron", "cruiser", "cutter", "derrick", "dragline", "dreadminer", "forge", "mattock", "prospector", "quarryman", "skiff", "worldbreaker", "wraith"], "the mining ships are %s" % ", ".join(keys))
	ok(g.db.mines(g.db.starter), "the free starter mines, so nobody is ever without a mining ship")
	var fighter := _hull_of("kestrel")
	var r: Dictionary = g.world().rocks[0]
	for k in [g.db.starter, fighter]:
		if not g.S.hull_owned.has(k):
			g.S.hull_owned.append(k)
		g.S.hull_id = k
		g.ship.compute()
		g.S.player = r.p + Vector2(float(r.size) + 40.0, 0)
		var hit: bool = g.ship.fire(0.1, true, false, Vector2.ZERO)
		ok(hit == (k == g.db.starter), "%s %s" % [g.db.hull(k).name, "cuts rock" if k == g.db.starter else "has nothing to cut with"])
	ok(g.ship.mine_hint().contains(str(g.db.hull(g.db.starter).name)), "it tells you which of your ships mines: %s" % g.ship.mine_hint())
	ok(g.ups.lock("laser") != "" and g.ups.lock("range") != "" and g.ups.lock("engine") == "", "no mining marks for a fighter")
	# an older save with mining marks, a crafted mod and a bought one on a fighter
	var s: Dictionary = g.new_state(true)
	s.version = g.saver.VERSION
	s.hull_owned = [g.db.starter, fighter]
	s.ship_ups.marks = {str(fighter): {"laser": 2, "engine": 1}, str(g.db.starter): {"laser": 3}}
	s.mods = {str(fighter): ["focus", "gyros"]}
	s[g.crafting.store_key].fitted = {str(fighter): {"mining": 1, "speed": 1}}
	s.credits = 100.0
	var had := 0
	for n in s.stock:
		had += int(n)
	s = g.saver.migrate(s)
	var price: Array = g.db.data.UP_PRICE["S"]
	ok(is_equal_approx(float(s.credits), 100.0 + float(price[0]) + float(price[1]) + 3000.0), "its mining marks and lenses pay back their price (%d)" % int(s.credits))
	var now := 0
	for n in s.stock:
		now += int(n)
	ok(now > had, "and the mod its materials")
	ok(s.ship_ups.marks[str(fighter)] == {"engine": 1} and int(s.ship_ups.marks[str(g.db.starter)].laser) == 3 and s.mods[str(fighter)] == ["gyros"]
		and s[g.crafting.store_key].fitted[str(fighter)] == {"speed": 1}, "everything else stays fitted")
	var after := float(s.credits)
	s = g.saver.migrate(s)
	ok(is_equal_approx(float(s.credits), after), "and only once")

## A miner with a drill has no laser: it cuts what it touches, faster.
func test_diggers():
	var keep: Array = [g.S.hull_id, g.S.facing, g.S.player]
	var alone := func(o): return g.rocks.query(int(g.S.current), o.p, 250.0).size() == 1
	var r: Dictionary = g.world().rocks.filter(alone)[0]
	for i in range(g.db.data.HULLS.size()):
		var h: Dictionary = g.db.hull(i)
		if not g.db.mines(i):
			continue
		var man = JSON.parse_string(FileAccess.get_file_as_string("res://assets/voxel/vx_ship_%s.json" % h.key))
		var laser: bool = man.get("works", []).any(func(p): return str(p.model) == "@mine" or p.has("mouth"))
		ok(laser != h.has("dig"), "%s mines with a %s and nothing else" % [h.name, "drill" if h.has("dig") else "laser"])
	for key in ["cutter", "dreadminer", "bastion", "worldbreaker"]:
		var hi := _hull_of(key)
		g.S.hull_id = hi
		g.ship.compute()
		var edge := float(r.size)
		g.S.facing = PI
		g.S.player = r.p + Vector2(edge + float(g.ship.st.range) + 40.0, 0)
		g.ship.target_id = -1
		var far := float(r.hp)
		g.ship.fire(0.1, true, true, r.p)
		ok(is_equal_approx(float(r.hp), far), "%s can't reach a rock from afar" % key)
		g.S.player = r.p + Vector2(edge + float(g.ship.st.range) - 5.0, 0)
		g.S.facing = 0.0
		g.ship.fire(0.1, true, true, r.p)
		ok(is_equal_approx(float(r.hp), far), "nor with its back to it")
		g.S.facing = PI
		g.beams.clear()
		g.ship.fire(0.001, true, true, r.p)
		ok(float(r.hp) < far and g.beams.is_empty(), "nose to the rock it cuts, with no beam (%s)" % key)
		r.hp = far
	var cut := _hull_of("cutter")
	g.S.hull_id = cut
	g.ship.compute()
	var plain := float(g.ship.st.dmg)
	var reach := float(g.ship.st.range)
	var was = g.S.ship_ups.marks.get(str(cut))
	g.S.ship_ups.marks[str(cut)] = {"range": 2}
	g.ship.compute()
	ok(is_equal_approx(float(g.ship.st.dmg), plain * 1.2) and is_equal_approx(float(g.ship.st.range), reach), "on a drill, marks of range dig faster instead")
	g.S.ship_ups.marks.erase(str(cut))
	if was != null:
		g.S.ship_ups.marks[str(cut)] = was
	g.S.hull_id = keep[0]
	g.S.facing = keep[1]
	g.S.player = keep[2]
	g.ship.firing = false
	g.ship.compute()

## Every part a hull lists is there to draw, and missiles leave their rails.
## Steering jets: every ship that flies has nozzles on its nose, tail and both
## sides, and the ones that fire push it the way it goes.
## A hull whose parts are models of their own is drawn without them, or each
## would leave a still copy of itself behind.
func test_parts_leave_hull():
	var dir := "res://assets/voxel/"
	var left: Array = []
	var seen := 0
	for h in g.db.data.HULLS:
		var n := "vx_ship_" + str(h.key)
		if FileAccess.file_exists(dir + n + "_bare.json"):
			seen += 1
			if not JSON.parse_string(FileAccess.get_file_as_string(dir + n + ".json")).get("bare", false):
				left.append(n)
	ok(seen >= 20 and left.is_empty(), "no ship keeps a still copy of a part that moves (%s)" % str(left))

## Folding wings: every pair has its models and a hull without them, parked
## makes a ship narrower, guns stay on the hull, and what hangs under a wing
## goes with it.
func test_folding_wings():
	var P = load("res://src/art/ship_parts.gd")
	var v = load("res://src/art/voxel.gd").new(null)
	var wrong: Array = []
	var loose: Array = []
	var seen := 0
	for h in g.db.data.HULLS:
		var n := "vx_ship_" + str(h.key)
		var wings: Array = P.works(v, n).filter(func(p): return str(p.get("move", "")) == "wing")
		if wings.is_empty():
			continue
		seen += 1
		if wings.size() != 2 or not v.has_sprite(n + "_bare") or not wings.all(func(p): return v.has_sprite(str(p.model))) or not v.sprite(n).get("bare", false):
			wrong.append(n)
			continue
		var out: Dictionary = P.state(0.0)
		var shut: Dictionary = P.state(1.0)
		for p in wings:
			var tip := Vector3(0, float(p.s) * 20.0, 0)
			var still: Array = P.joint(p, 0, out)
			var up: Vector3 = (P.joint(p, 0, shut)[0] as Basis) * tip
			if not (still[0] as Basis).is_equal_approx(Basis.IDENTITY) or up.y * float(p.s) > 14.0:
				wrong.append(n)
			out.d.boost = 1.0
			var fast: Vector3 = (P.joint(p, 0, out)[0] as Basis) * tip
			out.d.boost = 0.0
			if fast.x > 0.01 or fast.y * float(p.s) < 5.0:
				wrong.append(n + " on boost")
			for k in ["fit_gun", "fit_turret", "fit_rad"]:
				for a in v.sprite(n).anchors.get(k, []):
					if float(a[0]) >= float(p.hold[0]) and float(a[0]) <= float(p.hold[1]) and float(a[1]) * float(p.s) > float(p.hold[2]):
						loose.append(n + " " + k)
		# lamps out on a wing come in with it
		var far := 0.0
		var near := 0.0
		for q in P.ride(v, n, "lights", out):
			far = maxf(far, absf(q.y))
		for q in P.ride(v, n, "lights", shut):
			near = maxf(near, absf(q.y))
		if near > far + 0.01:
			wrong.append(n + " lamps")
	ok(seen >= 20 and wrong.is_empty(), "%d ships fold their wings when parked and sweep them on boost (%s)" % [seen, str(wrong)])
	v.free()
	ok(loose.is_empty(), "no gun or radiator is bolted to a wing that folds (%s)" % str(loose))

func test_steering_jets():
	var T = load("res://src/art/thrusters.gd")
	var dir := "res://assets/voxel/"
	var bare: Array = []
	var seen := 0
	var hulls: Array = g.db.data.HULLS.map(func(h): return "vx_ship_" + str(h.key))
	for fac in ["concord", "rust", "vharr", "war"]:
		for cls in ["fighter", "interceptor", "corvette", "frigate", "destroyer", "cruiser", "battleship", "carrier"]:
			hulls.append("vx_%s_%s" % [fac, cls])
	for h in hulls:
		var m = JSON.parse_string(FileAccess.get_file_as_string(dir + str(h) + ".json"))
		var ways := {}
		for n in m.anchors.get("rcs", []):
			var end := "bow" if float(n[0]) > T.middle(m.anchors.rcs) else "tail"
			ways["brake" if int(n[3]) == 0 else end + str(int(signf(float(n[1]))))] = true
		seen += 1
		if ways.size() < 5:
			bare.append(h)
	ok(seen >= 60 and bare.is_empty(), "every ship has steering jets at the bow, the tail and both sides (%s)" % str(bare))
	# bow port, bow starboard, tail port, tail starboard, brake
	var all := [[40, -10, 5, -90], [40, 10, 5, 90], [-40, -10, 5, -90], [-40, 10, 5, 90], [50, 0, 5, 0]]
	var on := func(push: Vector2, turn: float) -> Array: return T.firing(all, push, turn).map(func(k): return k > 0.5)
	ok(on.call(Vector2.ZERO, 1.0) == [true, false, false, true, false], "turning to starboard: port at the bow, starboard at the tail")
	ok(on.call(Vector2.ZERO, -1.0) == [false, true, true, false, false], "and the other two the other way")
	ok(on.call(Vector2(0, 1), 0.0) == [true, false, true, false, false], "sliding to starboard: the whole port side")
	ok(on.call(Vector2(-1, 0), 0.0) == [false, false, false, false, true], "braking: the ones on the bow")
	ok(not on.call(Vector2(1, 0), 0.0).has(true), "speeding up is left to the engines")
	# watched over time: a burst to start a turn, quiet in it, the others to stop it
	T.live.erase("test")
	var a := 0.0
	var fired := {"start": {}, "mid": {}, "stop": {}}
	for i in range(240):
		var t := i / 60.0
		var turning := t > 1.0 and t < 3.0
		a += 1.5 / 60.0 if turning else 0.0
		T.watch("test", all, Vector2(t * 60.0, 0), a, 100.0 + t)
		var part := "start" if t > 1.0 and t < 1.4 else "mid" if t > 2.2 and t < 2.9 else "stop" if t > 3.0 and t < 3.4 else ""
		if part != "":
			for j in range(4):
				if float(T.live["test"].on[j]) < 0.0:
					fired[part][j] = true
	T.live.erase("test")
	ok(fired.start.keys().has(0) and fired.start.keys().has(3) and not fired.start.has(1), "a turn starts with a burst (%s)" % str(fired.start))
	ok(fired.stop.keys().has(1) and fired.stop.keys().has(2) and not fired.stop.has(0), "and is stopped by the opposite one (%s)" % str(fired.stop))

func test_ship_parts():
	var Parts = load("res://src/art/ship_parts.gd")
	var dir := "res://assets/voxel/"
	var bad: Array = []
	var moving := 0
	for f in DirAccess.get_files_at(dir):
		if not f.ends_with(".json") or f.contains("_wk_"):
			continue
		var m = JSON.parse_string(FileAccess.get_file_as_string(dir + f))
		if not m is Dictionary or not m.has("works"):
			continue
		moving += 1
		if m.get("bare", false) and not FileAccess.file_exists(dir + f.replace(".json", "_bare.json")):
			bad.append(f + " bare")
		for p in m.works:
			var nm := "vx_wk_head_lens" if str(p.model) == "@mine" else str(p.model)
			if not FileAccess.file_exists(dir + nm + ".json") or not p.has("at"):
				bad.append("%s %s" % [f, nm])
	ok(moving >= 45 and bad.is_empty(), "%d ships have moving parts, all there %s" % [moving, str(bad)])
	for w in g.db.data.EQUIPMENT.weapon:
		ok(FileAccess.file_exists(dir + "vx_wk_head_%s.json" % str(g.mfx.HEAD_BY_NAME.get(str(w.name), g.mfx.HEAD_BY_KIND.get(str(w.kind), "")))), "%s has a head on the hull" % w.name)
	var v = Voxels.new()
	var st: Dictionary = Parts.state()
	st.missiles = 3
	Parts.run(v, "toy", st, 0.05)
	ok(Parts.pose(v, "toy", st).size() == 5, "three of four rails full, a drill and a gun")
	st.missiles = 2
	Parts.run(v, "toy", st, 0.05)
	ok(Parts.pose(v, "toy", st).size() == 4, "one fired")
	st.missiles = 4
	for i in range(60):
		Parts.run(v, "toy", st, 0.05)
	ok(Parts.pose(v, "toy", st).size() == 6, "all four slide back in")
	st.want.mine = 1.0
	Parts.run(v, "toy", st, 0.5)
	ok(float(st.ph[4]) > 0.5, "the drill turns while you mine")
	st.aim = 1.0
	for i in range(40):
		Parts.run(v, "toy", st, 0.05)
	ok(absf(float(st.aims[5]) - 0.8) < 0.02, "a gun swings as far as its arc")
	# a turning ring of guns: one gun fires, the one facing the target, and the
	# ship hits no harder than others of its size
	var most := {}
	for h in g.db.data.HULLS:
		if not str(h.key) in ["castellan", "palatine", "paragon"]:
			most[h.cls] = maxf(float(most.get(h.cls, 0.0)), _guns_of(h))
	for k in ["castellan", "palatine"]:
		var h: Dictionary = g.db.hull(_hull_of(k))
		ok(_guns_of(h) <= float(most[h.cls]), "%s has no more guns' worth than the next ship its size" % k)
		v.hull = JSON.parse_string(FileAccess.get_file_as_string(dir + "vx_ship_%s.json" % k))
		st = Parts.state()
		st.want.fire = 1.0
		Parts.run(v, k, st, 0.7)
		var ring: Array = Parts.tips_of(v, k, st)
		var good := ring.size() >= 6
		for i in range(8):
			var way := Vector2.from_angle(i * TAU / 8.0)
			var from: Vector2 = load("res://src/art/hull_fit.gd").nearest(ring, way * 250.0, Vector2.ZERO)
			good = good and from.length() > 5.0 and absf(from.angle_to(way)) < 0.65
		ok(good, "%s answers with the gun facing the target (%d in the ring)" % [k, ring.size()])

func _guns_of(h: Dictionary) -> float:
	var t := 0.0
	for key in ["guns", "turrets"]:
		for sz in h.get(key, []):
			t += float(g.ship.SIZE_DMG.get(str(sz), 0.0))
	return t

## A made-up hull: four missiles, a drill and a gun.
class Voxels extends RefCounted:
	var hull := {"works": []}
	func _init():
		for i in range(4):
			hull.works.append({"model": "a", "at": [0, i, 0], "round": i})
		hull.works.append({"model": "b", "at": [9, 0, 0], "move": "spin", "axis": "x", "rate": 4.0, "drive": ["mine"]})
		hull.works.append({"model": "c", "at": [0, 0, 0], "move": "aim", "arc": 0.8, "drive": ["fire"]})
	func sprite(_n: String):
		return hull
