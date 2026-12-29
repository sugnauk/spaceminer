extends RefCounted
## Breaking big rocks by hand (flight/fracture.gd): the charge, clean breaks,
## blowouts, and small rocks left as they were.

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_charge, test_clean_break, test_blowout, test_small_rocks, test_any_miner, test_clean_pay, test_rock_card, test_odd_kinds, test_gas, test_storm, test_molten, test_finds, test_odd_jobs]

func ok(cond: bool, msg: String):
	t.ok(cond, "mining: " + msg)

const DT := 1.0 / 60.0

## One rock and nothing else, and your ship beside it.
func _rock(size: float, amount := 60, id := -1) -> Dictionary:
	var wi := int(g.S.current)
	var w: Dictionary = g.world()
	w.rocks.clear()
	w.ore.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	if id >= 0:
		w.next_id = id
	var r: Dictionary = g.rocks.add_rock(w, Vector2(4000, 900), size, int(g.db.planets[wi].resources[0]), -1, amount, wi, rng, false)
	r.shape = 0
	r.odd = ""
	g.S.player = r.p + Vector2(size + 40.0, 0)
	g.S.velocity = Vector2.ZERO
	g.S.facing = PI
	g.rocks.rebuild(wi)
	g.crack.clear()
	g.ship.compute()
	return r

func _hold(sec: float, r: Dictionary, on := true):
	for i in range(int(sec / DT)):
		if float(r.hp) <= 0.0:
			return
		g.ship.fire(DT, on, false, Vector2.ZERO)
		g.step_effects(DT)

## Work it like a good pilot does. Returns the seconds it took.
func _work(r: Dictionary, most := 60.0) -> float:
	var s := 0.0
	var on := true
	while float(r.hp) > 0.0 and s < most and g.world().rocks.has(r):
		var b: Vector2 = g.crack.band(r)
		if g.crack.charge > lerpf(b.x, b.y, 0.7):
			on = false
		elif g.crack.charge < lerpf(b.x, b.y, 0.35):
			on = true
		g.ship.fire(DT, on, false, Vector2.ZERO)
		g.step_effects(DT)
		s += DT
	return s

func test_charge():
	var r := _rock(60.0, 60, 8)
	ok(g.crack.big(r) and g.crack.temper_of(r) == 0, "a big calm rock")
	_hold(1.0, r)
	var c1: float = g.crack.charge
	ok(c1 > 0.2 and g.crack.zone() == "cold", "holding fire heats it (%.2f)" % c1)
	_hold(0.5, r, false)
	ok(g.crack.charge < c1 and g.crack.charge > 0.0, "letting go cools it (%.2f)" % g.crack.charge)
	var hp := float(r.hp)
	_hold(0.5, r)
	var cold := hp - float(r.hp)
	while g.crack.zone() == "cold":
		_hold(DT * 1.5, r)
	hp = float(r.hp)
	_hold(0.5, r)
	ok(g.crack.zone() == "green" and hp - float(r.hp) > cold * 2.0, "it cracks far faster in the green")
	hp = float(r.hp)
	_hold(0.2, r, false)
	ok(float(r.hp) < hp, "and goes on cracking for a moment once you let go")
	_hold(6.0, r, false)
	ok(g.crack.rid < 0 and float(r.hp) > 0.0, "left alone it goes cold")
	# a temper: it flares before it surges
	var w := _rock(60.0, 60, 1)
	ok(g.crack.temper_of(w) == 2, "a wild one")
	g.crack.take(w)
	g.crack.charge = 0.5
	g.crack.surge_t = 0.01
	g.crack.push(0.02, w, 1.0, 0)
	ok(g.crack.flaring() and g.crack.surge == 0.0, "flares first")
	for i in range(40):
		g.crack.push(DT, w, 1.0, 0)
	ok(not g.crack.flaring() and g.crack.charge > 0.5 + 0.4 * 0.68 + 0.02, "then its charge jumps")
	for tp in g.crack.TEMPERS:
		ok(float(tp.surge) < 1.0 - 0.76 and g.crack.OVER_T - float(tp.half) / float(tp.down) > 0.8, "%s: you always have time to let go" % tp.name)

func test_clean_break():
	var r := _rock(60.0, 61, 8)
	r.sec = int(g.db.planets[int(g.S.current)].resources[1])
	var w: Dictionary = g.world()
	var was: int = g.rocks.remaining(w)
	var hull: float = g.combat.flag_hp()
	var s := _work(r)
	ok(not w.rocks.has(r) and str(g.crack.last.get("how", "")) == "clean", "worked in the green it breaks clean (%s)" % str(g.crack.last))
	ok(s >= g.crack.LEAST and s < 40.0, "in a fair time (%.0f s)" % s)
	ok(w.rocks.is_empty() and g.rocks.remaining(w) == was, "all of it loose, not a crumb lost (%d of %d)" % [g.rocks.remaining(w), was])
	ok(w.ore.any(func(o): return int(o.type) == int(r.sec)), "its second mineral too")
	ok(g.combat.flag_hp() >= hull, "and no harm to the ship")
	# formations: a layer at a time
	var f := _rock(90.0, 80, 8)
	f["layers"] = [{"type": int(f.type), "amount": 40, "hp": float(f.max)}]
	was = g.rocks.remaining(w)
	g.crack.take(f)
	g.crack.charge = g.crack.mid
	g.crack.work = 1.0
	g.crack.good = 1.0
	g.rocks.damage(int(g.S.current), f, 1e9, g.S.player, true, 1, true)
	ok(f.layers.is_empty() and w.rocks.size() == 1 and g.rocks.remaining(w) == was, "a formation's layer comes off clean, all of it loose")

func test_blowout():
	var r := _rock(60.0, 100, 8)
	r.max = float(r.max) * 100.0
	r.hp = r.max
	var w: Dictionary = g.world()
	var hull: float = g.combat.flag_hp() + g.pilot.shield("f") + g.pilot.shield("r")
	var s := 0.0
	var hot := 0.0
	var amount := 0
	while w.rocks.has(r) and s < 20.0:
		amount = g.rocks.remaining(w)
		_hold(DT * 1.5, r)
		s += DT
		if g.crack.zone() == "hot":
			hot += DT
	ok(s < 20.0 and str(g.crack.last.how) == "blown", "held too long it blows")
	ok(hot > 1.2, "after %.1f s of warning" % hot)
	var left: int = g.rocks.remaining(w)
	ok(left < amount and left >= int(amount * 0.45), "half its ore is gone (%d of %d left)" % [left, amount])
	ok(g.combat.flag_hp() + g.pilot.shield("f") + g.pilot.shield("r") < hull, "and the ship takes it")
	ok(g.combat.flag_hp() > g.combat.flag_max() * 0.5, "but one never costs a sound ship")
	ok(g.damage.spread.slips.book().has("blowout"), "written down as your mistake")
	# one that starts to go can be saved
	r = _rock(60.0, 100, 8)
	r.max = float(r.max) * 100.0
	r.hp = r.max
	while g.crack.over < 0.6:
		_hold(DT * 1.5, r)
	_hold(3.0, r, false)
	ok(w.rocks.has(r) and g.crack.over < 0.6, "let go in time and it calms down")

func test_small_rocks():
	var r := _rock(30.0, 20, 8)
	_hold(0.5, r)
	ok(g.crack.rid < 0 and not g.crack.big(r), "a small rock has no charge")
	_hold(60.0, r)
	ok(not g.world().rocks.has(r) and g.world().ore.size() > 0, "and breaks however you cut it")
	var n := 0
	for f in g.world().rocks:
		n += 1 if g.crack.big(f) else 0
	ok(n == 0, "nor do the pieces of any rock")

## Every mining ship can break a big rock clean, in a fair time.
func test_any_miner():
	var keep := int(g.S.hull_id)
	for i in range(g.db.data.HULLS.size()):
		if not g.db.mines(i) or bool(g.db.hull(i).get("capital", false)):
			continue
		g.S.hull_id = i
		if not g.S.hull_owned.has(i):
			g.S.hull_owned.append(i)
		g.ship.compute()
		var r := _rock(56.0, 60, 8)
		if g.ship.digs():
			g.S.player = r.p + Vector2(56.0 + float(g.ship.st.range) - 5.0, 0)
		var s := _work(r)
		ok(str(g.crack.last.get("how", "")) == "clean" and s < 32.0, "the %s breaks one clean in %.0f s (%s)" % [g.db.hull(i).name, s, str(g.crack.last.get("how", "still whole"))])
	g.S.hull_id = keep
	g.ship.compute()

func test_rock_card():
	var card = g.get_node("RockCard")
	var r := _rock(60.0, 60, 8)
	g.S.player = r.p + Vector2(90, 0)
	ok(int(card.subject().get("id", -1)) == int(r.id), "a big rock in reach is scanned")
	var sum := 0.0
	for e in card.makeup(r):
		sum += float(e[2])
	ok(is_equal_approx(sum, 1.0), "its make-up adds up")
	_rock(30.0)
	ok(card.subject().is_empty(), "a small one isn't")

## Ore from clean breaks sells for contract money, however plain it is.
func test_clean_pay():
	var ind = g.industry
	var iron := 1
	g.travel(g.universe.station_planet(1))
	for i in range(g.S.cargo.size()):
		g.S.cargo[i] = 0
	g.S.erase("clean_ore")
	g.S.cargo[iron] = 10
	var plain: float = ind.hold_price(iron)
	g.S.cargo[iron] = 20
	ind.add_clean(iron, 10)
	ok(ind.clean_in(iron) == 10 and ind.hold_price(iron) > plain, "clean iron is worth more (%.0f, plain %.0f)" % [ind.hold_price(iron), plain])
	var cap := float(g.ship.st.cap)
	var rate: float = g.pay.rate(g.pay.flying_rank())
	ok(ind.clean_price() * cap >= rate * 2.0 and ind.clean_price() * cap <= rate * 12.0, "a full hold of it pays a contract's wage (%d CR)" % int(ind.clean_price() * cap))
	g.S.cargo[iron] = 4
	ok(ind.clean_in(iron) == 4, "never more than is aboard")
	if ind.hold_lock(iron) == "":
		var want: float = ind.hold_price(iron) * 4
		ok(absf(ind.sell_hold(iron) - want) <= 1.0, "it is paid out at the station")
		ok(ind.clean_in(iron) == 0, "once")
	# it comes aboard as clean ore
	var r := _rock(60.0, 40, 8)
	_work(r)
	var pure := 0
	for o in g.world().ore:
		pure += int(o.get("c", 0))
	ok(pure >= 25, "a clean break leaves clean ore (%d)" % pure)
	var o: Dictionary = g.world().ore.filter(func(x): return x.has("c"))[0]
	g.S.player = o.p
	g.rocks.rebuild(int(g.S.current))
	for i in range(30):
		g.ship.tractor(DT)
	ok(ind.clean_in(int(o.type)) > 0, "and counts it as it comes aboard")
	g.travel(0)

# ------------------------------------------- the odd ones (galaxy/odd_rocks.gd)

const Odd := preload("res://src/galaxy/odd_rocks.gd")

func _odd(k: String, size := 60.0) -> Dictionary:
	var r := _rock(size, 60, 8)
	r.odd = k
	g.odd.clear()
	g.S.loadout.locker = {}
	g.S.flag_hp = g.combat.flag_max()
	return r

func _count(k: String) -> int:
	return g.odd.loose.filter(func(o): return o.k == k).size()

func test_odd_kinds():
	var seen := {}
	for i in range(12000):
		var k := Odd.kind({"id": i, "type": i % 7, "size": 50.0})
		seen[k] = int(seen.get(k, 0)) + 1
	ok(Odd.KINDS.keys().all(func(k): return seen.get(k, 0) > 20) and int(seen[""]) > 10000, "about one big rock in eight is odd, every kind turns up (%s)" % seen)
	ok(int(seen.heart) < int(seen.geode) and int(seen.geode) < int(seen.gas), "the better, the rarer")
	ok(Odd.kind({"id": 5, "type": 1, "size": 20.0}) == "" and Odd.kind({"size": 60.0, "id": 1, "type": 1, "frag": true, "odd": "gas"}) == "", "never a small rock or a broken piece")
	for k in Odd.KINDS:
		ok(ResourceLoader.exists("res://assets/voxel/vx_rock_%02d.png" % Odd.KINDS[k].vol) and FileAccess.file_exists("res://assets/voxel/vx_rock_%02d.vol" % Odd.KINDS[k].vol), "a %s has a model" % k)
		for f in Odd.KINDS[k].gives:
			ok(g.loadout.LOOT.has(f) and ResourceLoader.exists("res://assets/voxel/vx_find_%s.png" % f), "%s can be carried and seen" % f)
	# a drone leaves them alone
	var r := _odd("geode")
	var wi := int(g.S.current)
	var u: Dictionary = g.fleet.new_unit(0, r.p)
	g.world().units.append(u)
	ok(g.fleet.choose_rock(wi, u, r.p).is_empty(), "your fleet leaves it to you")
	r.odd = ""
	ok(not g.fleet.choose_rock(wi, u, r.p).is_empty(), "and takes an ordinary one")
	g.world().units.erase(u)

func test_gas():
	var r := _odd("gas")
	_hold(0.5, r)
	ok(g.crack.band(r) == Odd.GAS_BAND, "the band is low while there is gas in it")
	var s := _work(r)
	ok(g.crack.last.how == "clean" and _count("amber") == 2, "worked low first it breaks clean and leaves its amber (%.1f s)" % s)
	r = _odd("gas")
	while g.crack.charge < 0.65 and g.world().rocks.has(r):
		_hold(DT * 1.5, r)
	ok(g.crack.zone() == "hot", "the usual heat is too much for the gas")
	_hold(2.0, r)
	ok(g.crack.last.how == "blown" and _count("amber") == 0, "and it catches")

func test_storm():
	var r := _odd("storm")
	_hold(0.2, r)
	g.odd.strike = 0.5
	ok(g.odd.flaring() and not g.odd.striking(), "it flares before it strikes")
	var h0: float = g.combat.flag_hp()
	g.odd.strike = 0.01
	for i in range(30):
		g.ship.fire(DT, false, false, Vector2.ZERO)
	ok(is_equal_approx(g.combat.flag_hp(), h0), "off the trigger it can't touch you")
	g.odd.strike = 0.01
	g.odd.bolt_t = 0.0
	_hold(0.5, r)
	ok(g.odd.bolts.size() > 0 and g.combat.flag_hp() + float(g.S.get("flag_sh", 0.0)) <= h0 + float(g.S.get("flag_sh", 0.0)), "on it, the bolt comes down your beam")
	for i in range(200):
		g.ship.fire(DT, false, false, Vector2.ZERO)
	ok(not g.odd.striking(), "and then it is quiet again")

func test_molten():
	var r := _odd("molten")
	g.crack.take(r)
	g.crack.charge = g.crack.mid
	g.rocks.damage(int(g.S.current), r, 1e9, g.S.player, true, 0, true)
	ok(g.odd.bursts.size() == 1 and _count("pearl") == 2, "it breaks with pearls and a burst to come")
	var far: Vector2 = r.p + Vector2(Odd.BURST_R + 60.0, 0)
	g.S.player = far
	var h0: float = g.combat.flag_hp()
	for i in range(int(Odd.BURST_T / DT) + 5):
		g.odd.step(DT)
	ok(g.odd.bursts.is_empty() and is_equal_approx(g.combat.flag_hp(), h0), "outside the ring it does nothing")

func test_finds():
	var r := _odd("heart")
	g.odd.broke(r, "rough")
	ok(_count("star") == 0, "a rough break loses the heart")
	g.odd.broke(r, "clean")
	ok(_count("star") == 1, "a clean one saves it")
	g.S.player = g.odd.loose[0].p + Vector2(80, 0)
	for i in range(240):
		g.odd.step(DT)
	ok(int(g.loadout.locker().get("star", 0)) == 1 and g.odd.loose.is_empty(), "it comes aboard into the valuables locker")
	ok(g.loadout.tier_of("star") == 3 and g.loadout.value_of("star") > 5000.0, "a Relic, worth a lot")
	var had: int = g.decor.owned("find_star")
	ok(g.odd.show_off("star", true) and g.decor.owned("find_star") == had + 1 and not g.loadout.locker().has("star"), "put on show it becomes decor")
	ok(not g.odd.show_off("star", true), "once")
	ok(g.decor.CATALOGUE.has("find_star") and ResourceLoader.exists("res://assets/voxel/%s.png" % g.decor.CATALOGUE.find_star.model), "with a model to place")
	# full lockers: it waits
	g.S.loadout.locker = {"chip": g.loadout.locker_cap()}
	g.S.loadout.pack = []
	g.odd.broke(r, "clean")
	g.S.player = g.odd.loose[0].p
	g.odd.step(0.5)
	ok(g.odd.loose.size() <= 1, "nothing breaks with full lockers")
	g.odd.clear()
	g.S.loadout.locker = {}

func test_odd_jobs():
	g.travel_events.ev = {}
	ok(not g.travel_events.busy(), "with nothing on its way, pirates are free to hear you cut one")
	var kinds := {}
	for i in range(80):
		var o := {"kind": "extract", "tier": 2, "id": 900 + i}
		if g.jobs.make(o, {"items": {}}, 4) and o.has("odd"):
			kinds[o.odd] = o
	ok(kinds.size() >= 2, "contracts send you to them (%s)" % str(kinds.keys()))
	if kinds.is_empty():
		return
	var o: Dictionary = kinds.values()[0]
	ok(str(Odd.KINDS[o.odd].name).to_lower() in str(o.text), "and say which: %s" % o.text)
	o.planet = int(g.S.current)
	g.jobs.spawn_prize(o)
	ok(Odd.kind(g.jobs.prize_rock(o)) == str(o.odd), "the rock is what the contract says")
