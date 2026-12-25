extends RefCounted
## Space fishing (careers/fishing.gd): the shoals, a cast from throw to box
## played by a hand that is a little slow, the ways to lose a fish, legends,
## and what becomes of a catch: sold, cooked, kept alive, or wanted by a cook.
## Run with tools/test.sh fishing.

const Data := preload("res://src/careers/fishing_data.gd")
const FishBody := preload("res://src/art/fish_body.gd")
const FishTank := preload("res://src/stations/fish_tank.gd")
const DT := 1.0 / 30.0

var t
var g
var f

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_shoals, test_cast, test_strike, test_lose, test_hard, test_legend, test_box, test_kitchen, test_orders, test_tackle, test_tank, test_card, test_save]

func ok(cond: bool, msg: String):
	t.ok(cond, "fishing: " + msg)

func _fresh(water := "ice"):
	t.fresh()
	if g.scenes.in_mode():
		g.scenes.exit({})
	f = g.fishing
	f.rng.seed = 90210
	f._to("")
	f.on = {}
	f.here = {}
	f.fish.clear()
	g.S.fishing = f.store_default()
	g.pilot.st().calm = 99.0
	for i in range(g.db.planets.size()):
		if f.water_of(i) == water:
			g.S.current = i
			break
	g.S.player = f.shoals(int(g.S.current))[0].p + Vector2(-140, 60)
	g.S.velocity = Vector2.ZERO
	f.step(DT, Vector2.ZERO, false)

## Put this fish on the line.
func _hook(k: String, size := 0.5):
	f.lure = (g.S.player as Vector2) + Vector2(180, 0)
	f.on = {"k": k, "p": f.lure, "a": 0.0, "goal": f.lure, "t": 0.0, "beat": 0.0, "bend": 0.0, "wary": 0.0, "z": 0.0, "size": size, "fast": 1.0}
	f.fish.append(f.on)
	f._hook()

## Somebody who does what the card says, a fifth of a second late. Gives
## [landed, seconds].
func _play(limit := 180.0, lazy := false) -> Array:
	var late: Array = []
	var s := 0.0
	var hold := false
	var steer := Vector2.ZERO
	while f.phase == "fight" and s < limit:
		late.append([f.strain, f.running(), f.side])
		if late.size() > 6:
			var was: Array = late.pop_front()
			hold = lazy or (not was[1] and float(was[0]) < (0.70 if hold else 0.55))
			if was[1] and float(was[0]) < 0.35:
				hold = true
			var out: Vector2 = (f.lure - (g.S.player as Vector2)).normalized().orthogonal()
			steer = Vector2.ZERO if lazy else -out * float(was[2])
		f.step(DT, steer, hold)
		s += DT
	return [f.phase == "landed", s]

func test_shoals():
	_fresh()
	var waters := {}
	for wi in range(g.db.planets.size()):
		var l: Array = f.shoals(wi)
		ok(l.size() >= 2, "every planet has two shoals (%d)" % wi)
		waters[f.water_of(wi)] = true
		for s in l:
			ok(f.stock(s).size() >= 3, "with fish in them")
	ok(waters.size() >= 4, "planets make different waters (%s)" % str(waters.keys()))
	for w in Data.WATERS:
		ok(f._kinds(w).size() == 3 and f.legend_of(w) != "", "three kinds and a legend in %s" % w)
	var s: Dictionary = f.shoals(int(g.S.current))[0]
	ok(f.st().seen.has(s.id) and f.fish.size() >= 3, "flying near one shows you its fish")
	ok(f.marks(int(g.S.current)).size() == 1, "and puts it on the map")
	ok(f.chart(int(g.S.current), g.S.player, 1.0e6) >= 1 and f.marks(int(g.S.current)).size() == f.shoals(int(g.S.current)).size(), "a scanner ping finds the others")
	var want: Array = Data.LURES.keys().map(func(k): return "lure_" + k) + ["boom_foot", "boom_rod"]
	for k in Data.FISH:
		want.append_array([k + "_0", k + "_1", k + "_2"])
	ok(want.all(func(n): return ResourceLoader.exists("res://assets/voxel/%s%s.png" % [FishBody.PRE, n])), "every fish and lure has its model")
	for i in range(600):
		f._school(DT)
	ok(f.fish.all(func(q): return (q.p as Vector2).distance_to(s.p) < f.SHOAL_R * 1.8), "a shoal stays together")

func test_cast():
	_fresh()
	ok(str(f.prompt().get("kind", "")) == "fish", "you can cast in a shoal")
	g.S.velocity = Vector2(300, 0)
	ok(f.held_reason() != "" and not f.cast(), "not at speed")
	g.S.velocity = Vector2.ZERO
	ok(f.cast(), "you can when slow")
	var seen := {}
	var secs := 0.0
	while f.phase != "bite" and secs < 90.0:
		seen[f.phase] = true
		ok(f.step(DT, Vector2.RIGHT, false), "the ship holds still while you fish") if secs == 0.0 else f.step(DT, Vector2.ZERO, false)
		secs += DT
	ok(f.phase == "bite" and seen.has("throw") and seen.has("drift") and seen.has("nibble"), "it lies, something noses at it, and it bites (%.0f s)" % secs)
	f.step(DT, Vector2.ZERO, true)
	ok(f.phase == "fight", "strike then and it is on")
	var r := _play()
	ok(r[0], "and a common fish comes in (%.0f s)" % r[1])
	var k: String = f.on.k
	ok(f.caught(k) == 1 and float(f.on.kg) > 0.0, "it goes in the log")
	f.settle("keep")
	ok(f.st().box.size() == 1 and not f.fishing(), "and in the box")

func test_strike():
	_fresh()
	f.cast()
	while f.phase != "nibble":
		f.step(DT, Vector2.ZERO, false)
	f.step(DT, Vector2.ZERO, true)
	ok(f.phase == "drift" and f.on.is_empty(), "too soon scares it off")
	for i in range(3000):
		if f.phase == "bite":
			break
		f.step(DT, Vector2.ZERO, false)
	for i in range(40):
		f.step(DT, Vector2.ZERO, false)
	ok(f.phase != "fight" and f.phase != "bite", "too late and it is gone")
	f.stop()
	ok(not f.fishing(), "and you can pack up")

func test_lose():
	_fresh()
	_hook("pike")
	var r := _play(60.0, true)
	ok(not r[0] and f.phase == "lost" and f.why.contains("parted"), "winding without a stop parts the line")
	_fresh()
	_hook("pike")
	for i in range(300):
		f.step(DT, Vector2.ZERO, false)
		if f.phase == "lost":
			break
	ok(f.phase == "lost" and f.why.contains("slack"), "and never winding loses the hook (%s)" % f.why)
	_fresh()
	_hook("pike")
	g.pilot.st().calm = 0.0
	f.step(DT, Vector2.ZERO, true)
	ok(f.phase == "lost", "under fire the line is cut")

## How each fish fights, played by the same slowish hand.
func test_hard():
	var line := ""
	for k in Data.FISH:
		var d: Dictionary = Data.FISH[k]
		var row := []
		for l in range(3):
			var won := 0
			var secs := 0.0
			for i in range(8):
				_fresh(str(d.water) if d.water != "wreck" else "gas")
				f.rng.seed = 100 + i
				f.st().line = l
				_hook(k, 0.1 + 0.11 * i)
				var r := _play()
				won += int(r[0])
				secs += float(r[1])
			row.append([won, secs / 8.0])
		line += "\n  %-9s %s" % [k, "   ".join(row.map(func(q): return "%d/8 %4.0f s" % q))]
		var rank := int(d.rank)
		ok(int(row[mini(rank, 2)][0]) >= 6, "%s comes in on the line meant for it (%s)" % [k, str(row)])
		ok(float(row[mini(rank, 2)][1]) < [35.0, 45.0, 60.0, 110.0][rank], "%s in fair time (%s)" % [k, str(row)])
	print("fishing, landed of 8 and seconds, by line:" + line)

func test_legend():
	_fresh()
	ok(f.shadow.is_empty(), "no shadow before you know the water")
	for k in f._kinds("ice"):
		f.st().log[k] = [1, 1.0, 0.0]
	f._fill(f.here)
	ok(not f.shadow.is_empty() and f.shadow.k == "rime", "then Old Rime lies under the shoal")
	f.st().lures.append("ice")
	f.use_lure("ice")
	f.cast()
	var secs := 0.0
	while not (f.phase in ["nibble", "bite"] and f.is_same_legend()) and secs < 240.0:
		f.step(DT, Vector2.ZERO, false)
		secs += DT
	ok(f.is_same_legend(), "and comes up to the lure it likes (%.0f s)" % secs)
	_hook("rime")
	f.shadow = f.on
	f.fish.erase(f.on)
	f.stam = 0.1
	f._land()
	f.settle("free")
	ok(f.blessed("ice") and not f.legend_about("ice"), "let go, it blesses the water and is away for a while")
	g.S.play_time = float(g.S.play_time) + 4000.0
	ok(f.legend_about("ice"), "and can be met again")
	f.st().legends["rime"] = ["keep", 0.0]
	ok(not f.legend_about("ice"), "kept, it is gone for good")

func _dock():
	var wi: int = g.universe.station_planet(g.db.system_of(int(g.S.current)))
	g.S.current = wi
	g.exchange._mount({})

func test_box():
	_fresh()
	f.st().box = [["sprat", 1.0], ["pike", 30.0], ["rime", 700.0]]
	ok(not f.sell(0), "nobody buys fish out in space")
	ok(f.price("pike", 46.0) > f.price("pike", 14.0) * 2, "big ones are worth much more")
	for i in range(f.room()):
		f.st().box.append(["sprat", 1.0])
	ok(f.full() and f.held_reason() != "", "no casting with a full box")
	f.st().box.resize(3)
	_dock()
	ok(f.docked(), "docked")
	var was := float(g.S.credits)
	var cr: int = f.sell_all()
	ok(cr > 0 and float(g.S.credits) - was == cr and f.st().box.size() == 1, "sell all keeps your legend (%d cr)" % cr)
	var hull := int(g.S.hull_id)
	var plain: int = f.worth(["pike", 30.0])
	for i in range(200):
		if str(g.db.hull(i).key) == "turbot":
			g.S.hull_id = i
			break
	ok(f.worth(["pike", 30.0]) > plain, "a Turbot sells it fried")
	g.S.hull_id = hull
	var pays := {}
	for wi in range(g.db.planets.size()):
		var u: float = f.demand(wi, "ice")
		pays[u] = true
		ok(u >= 0.8 and u <= 1.36, "fair prices (%.2f)" % u)
	ok(pays.size() > 3, "that differ from place to place")
	g.exchange._unmount()

func test_kitchen():
	_fresh()
	for w in Data.WATERS:
		var part := str(Data.WATERS[w].part)
		ok(g.loadout.LOOT.has(part), "%s fillets fit a pack" % w)
		var dishes: Array = g.crafting.bps().filter(func(b): return (b.get("loot", {}) as Dictionary).has(part))
		ok(not dishes.is_empty(), "%s has a dish" % w)
	f.st().box = [["bream", 4.0]]
	var n: int = f.fillets(["bream", 4.0])
	var had: int = g.loadout.pack_count("fish_gas")
	ok(f.fillet(0) and g.loadout.pack_count("fish_gas") == had + n and f.st().box.is_empty(), "a bream cuts into %d fillets" % n)

func test_orders():
	_fresh()
	var l: Array = f.orders()
	ok(l.size() == f.ORDERS, "cooks want fish")
	for o in l:
		ok(int(o.pay) > int(Data.FISH[o.k].price) * int(o.n) * 2, "and pay over the counter")
		ok(g.universe.has_station(int(o.wi)), "at a station")
	var o: Dictionary = l[0]
	for i in range(int(o.n)):
		f.st().box.append([o.k, 1.0 + i])
	f.st().box.append([o.k, 50.0])
	g.S.current = int(o.wi)
	ok(not f.deliver(0), "bring it in person")
	g.exchange._mount({})
	var was := float(g.S.credits)
	ok(f.deliver(0) and float(g.S.credits) == was + int(o.pay), "handed over and paid")
	ok(f.have(o.k) == 1 and float(f.st().box[0][1]) == 50.0, "your biggest stays yours")
	g.exchange._unmount()
	g.S.play_time = float(g.S.play_time) + 9000.0
	ok(f.orders().size() == f.ORDERS and f.orders().all(func(q): return float(q.till) > float(g.S.play_time)), "old orders make way")

func test_tackle():
	_fresh()
	g.S.credits = 1000.0
	ok(not f.buy("lure", "ice"), "no money, no lure")
	g.S.credits = 100000.0
	ok(f.buy("lure", "ice") and f.st().lure == "ice" and not f.buy("lure", "ice"), "a lure is bought once")
	ok(not f.buy("line", 2) and f.buy("line", 1) and f.buy("line", 2) and f.reach() == 400.0, "lines come in order")
	ok(f.buy("room", 1) and f.room() == 24, "and so do boxes")

func test_tank():
	_fresh()
	for k in Data.FISH:
		if Data.FISH[k].get("tank", false):
			ok(FishTank.FISH.has(k) and FishTank.FISH[k].get("wild", false), "%s is known to the tank" % k)
	if not g.base.chosen():
		g.base.choose(0)
	_hook("sprat")
	f._land()
	ok(f.can_tank("sprat") and not f.can_tank("pike"), "small ones can come home")
	f.settle("tank")
	ok(int(f.st().live.sprat) == 1 and f.st().box.is_empty(), "and do, alive")

func test_card():
	_fresh()
	var card = g.get_node("FishCard")
	for p in ["drift", "nibble", "bite", "lost", "fight"]:
		if p == "fight":
			_hook("char")
		else:
			f._to(p)
		ok(str(card.advice()[0]) != "" or p == "lost", "the card says what to do (%s)" % p)
	f._land()
	ok(card.choices(f.on).size() >= 2, "and what to do with it")
	f.stop()
	ok(f.st().box.size() == 1, "walking away from the card keeps the fish")
	for tab in ["log", "box", "orders", "tackle"]:
		load("res://src/ui/win_fishing.gd").tab = tab
		g.ui.open("fishing")
		ok(g.ui.win.visible, "the log's %s page opens" % tab)
	g.ui.close()

func test_save():
	_fresh()
	f.st().box = [["pike", 30.5]]
	f.st().log["pike"] = [2, 30.5, 1.0]
	f.st().lures.append("ember")
	var back = JSON.parse_string(JSON.stringify(g.S.fishing))
	g.S.fishing = back
	ok(f.caught("pike") == 2 and f.have("pike") == 1 and f.room() == 12 and f.worth(f.st().box[0]) > 0, "a saved box loads")
	g.S.erase("fishing")
	ok(f.st().box.is_empty() and f.st().lure == "spoon", "an old save starts with an empty one")
