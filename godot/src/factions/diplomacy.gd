extends RefCounted
## Diplomacy (factions stage 4): treaties and Vharr tribute truces.
##
## Treaties need a minimum standing to sign and lapse if standing falls well
## below it:
##  * border pact: freezes the border between you;
##  * open trade: no tariff on trade routes, 10% off their technology;
##  * non-aggression: they launch no raids on you or your freighters;
##  * alliance: shared defence (allied ships join your fights) and escorts that
##    halve raids on your routes.
## The Vharr sign nothing. Ore tribute buys a timed truce instead, during which
## they launch no raids. Each truce in a row costs more; the price relaxes
## again after an hour without one.
##
## v0.77: buying and leasing faction sectors is gone; the late game is your
## own stations (colonies.gd).
##
## State: S.diplo {treaties, truce, truces, calm}, created on first use.

const TREATIES := [
	{"key": "border", "name": "Border pact", "min": -15.0, "cost": 1500.0,
		"desc": "Freezes the border between you: neither side expands into the other's empty sectors."},
	{"key": "trade", "name": "Open trade", "min": 10.0, "cost": 2500.0,
		"desc": "No tariff on your trade routes to them, and 10% off their technology."},
	{"key": "nonaggression", "name": "Non-aggression pact", "min": 0.0, "cost": 3500.0,
		"desc": "They launch no raids on your stations or your freighters."},
	{"key": "alliance", "name": "Alliance", "min": 50.0, "cost": 12000.0,
		"desc": "Shared defence: their warships join your fights, and their escorts halve raids on your routes. Includes non-aggression."},
]
const LAPSE := 10.0             # a treaty lapses this far below its minimum
const TRUCE_TIME := 1800.0      # seconds of peace one tribute buys
const TRUCE_GROW := 1.35

var g
var tick := 0.0

func _init(game):
	g = game

func st() -> Dictionary:
	if not g.S.has("diplo"):
		g.S.diplo = {"treaties": {}, "truce": 0.0, "truces": 0, "calm": 0.0}
	return g.S.diplo

func treaty_def(key: String) -> Dictionary:
	for t in TREATIES:
		if t.key == key:
			return t
	return {}

# ------------------------------------------------------------- treaties

func has_treaty(fac: String, key: String) -> bool:
	var t: Dictionary = st().treaties.get(fac, {})
	if t.has(key):
		return true
	return key == "nonaggression" and t.has("alliance")

func treaty_cost(key: String) -> float:
	return float(g.price(float(treaty_def(key).cost) * pow(float(maxi(1, int(g.S.unlocked))), 1.3), 1.0, 0))

func treaty_lock(fac: String, key: String) -> String:
	if fac == "vharr":
		return "The Vharr sign no treaties"
	if st().treaties.get(fac, {}).has(key):
		return "In force"
	var d := treaty_def(key)
	if g.factions.standing(fac) < float(d.min):
		return "Needs standing %+d" % int(d.min)
	if float(g.S.credits) < treaty_cost(key):
		return "Not enough credits"
	return ""

func sign_treaty(fac: String, key: String) -> bool:
	if treaty_lock(fac, key) != "":
		return false
	var cost := treaty_cost(key)
	g.S.credits = float(g.S.credits) - cost
	var e: Dictionary = g.factions.econ(fac)
	e.credits = float(e.credits) + cost
	if not st().treaties.has(fac):
		st().treaties[fac] = {}
	st().treaties[fac][key] = float(g.S.play_time)
	g.factions.change(fac, 3.0, "treaty")
	if g.get("goals") != null:
		g.goals.on_treaty(fac)
	g.notify("%s signed with the %s" % [treaty_def(key).name, g.factions.def(fac).name], g.factions.color(fac))
	g.audio.play("upgrade", Vector2.ZERO)
	return true

func cancel(fac: String, key: String):
	var t: Dictionary = st().treaties.get(fac, {})
	if t.has(key):
		t.erase(key)
		g.factions.change(fac, -5.0, "treaty cancelled")
		g.notify("You cancelled the %s with the %s" % [treaty_def(key).name, g.factions.def(fac).name], g.factions.color(fac))

func treaties_of(fac: String) -> Array:
	return st().treaties.get(fac, {}).keys()

## Interfaces for combat (stage 3) and colonies (stage 5).
func raids_allowed(fac: String, _wi := -1) -> bool:
	if fac == "vharr":
		return float(st().truce) <= 0.0
	return not has_treaty(fac, "nonaggression")

func allies_defend(_wi := -1) -> Array:
	var out: Array = []
	for fac in st().treaties:
		if st().treaties[fac].has("alliance"):
			out.append(fac)
	return out

func border_frozen(fac: String) -> bool:
	return has_treaty(fac, "border")

func border_pact(fac: String) -> bool:
	return border_frozen(fac)

# ----------------------------------------------------------- Vharr truce

func truce_left() -> float:
	return float(st().truce)

## Value of ore the Vharr want for the next truce.
func truce_value() -> float:
	return 600.0 * pow(float(maxi(1, int(g.S.unlocked))), 1.4) * pow(TRUCE_GROW, int(st().truces))

## The raw ore taken from stock for the next truce: the commonest ores first.
func truce_ore() -> Dictionary:
	var want := truce_value()
	var order: Array = []
	for i in range(32):
		if int(g.S.stock[i]) > 0 and g.db.rarity(i) <= 2:
			order.append(i)
	order.sort_custom(func(a, b): return int(g.S.stock[a]) * float(g.db.res(a).value) > int(g.S.stock[b]) * float(g.db.res(b).value))
	var take := {}
	var got := 0.0
	for i in order:
		if got >= want:
			break
		var v := float(g.db.res(i).value)
		var n := mini(int(g.S.stock[i]), int(ceil((want - got) / v)))
		take[i] = n
		got += n * v
	return take if got >= want else {}

func truce_lock() -> String:
	if truce_ore().is_empty():
		return "Not enough raw ore in stock (%s CR worth)" % g.fmt(truce_value())
	return ""

func pay_truce() -> bool:
	var take := truce_ore()
	if take.is_empty():
		return false
	var value := 0.0
	for i in take:
		g.S.stock[i] = int(g.S.stock[i]) - int(take[i])
		value += int(take[i]) * float(g.db.res(i).value)
	var e: Dictionary = g.factions.econ("vharr")
	e.credits = float(e.credits) + value
	st().truce = float(st().truce) + TRUCE_TIME
	st().truces = int(st().truces) + 1
	st().calm = 0.0
	g.factions.change("vharr", 2.0, "tribute")
	g.notify("Ore tribute accepted: the Vharr hold off their raids for %d minutes" % int(truce_left() / 60.0), g.factions.color("vharr"))
	return true

# ---------------------------------------------------------------- clock

## Runs online every frame and once for the whole offline span.
func step(dt: float):
	var s := st()
	if float(s.truce) > 0.0:
		s.truce = maxf(0.0, float(s.truce) - dt)
		if float(s.truce) <= 0.0:
			g.notify("The Vharr truce has expired", g.factions.color("vharr"))
	else:
		s.calm = float(s.calm) + dt
		if float(s.calm) >= 3600.0 and int(s.truces) > 0:
			s.calm = 0.0
			s.truces = int(s.truces) - 1
	tick -= dt
	if tick > 0.0:
		return
	tick = 1.0
	# treaties lapse when standing collapses
	for fac in s.treaties:
		for key in s.treaties[fac].keys():
			if g.factions.standing(fac) < float(treaty_def(key).min) - LAPSE:
				s.treaties[fac].erase(key)
				g.notify("The %s let the %s lapse: standing too low" % [g.factions.def(fac).name, treaty_def(key).name], Color("#ff6b4a"))

# ------------------------------------------------------------------ dev

## --diplo-demo: a mid-game diplomatic position for renders. The player is at
## the second Kepler planet with freighters running to the Clans' port in the
## same ring, treaties and foreign tech.
func dev_demo():
	var wi := int(g.db.systems[0].first) + 1
	for key in ["trade", "diplo", "ftech", "fgoods"]:
		g.S.erase(key)       # start clean even over a save from an earlier demo
	for si in range(3):
		g.progress.open_system(si)
	g.S.unlocked = maxi(int(g.S.unlocked), int(g.db.systems[2].first) + 1)
	for i in range(int(g.S.unlocked)):
		g.rocks.ensure(i)
	g.S.credits = 400000.0
	g.S.standing["rust"] = 24.0
	g.S.standing["concord"] = 38.0
	g.travel(wi)
	for i in range(g.db.res_count):
		g.S.stock[i] = 600 if i < 32 else 60
	g.S.stock[32] = 200
	g.S.stock[34] = 200
	for i in range(5):
		g.trade.buy_freighter()
	var port := -1
	for k in range(g.claims.SECTORS):
		if g.claims.owner(wi, k) == "rust":
			port = k
	var r: Dictionary = g.trade.open_route(wi, wi, port)
	g.trade.set_freighters(int(r.id), 3)
	r.mercs = true
	var cp := int(g.db.systems[2].first)
	var cport := -1
	for k in range(g.claims.SECTORS):
		if g.claims.owner(cp, k) == "concord":
			cport = k
	var r2: Dictionary = g.trade.open_route(wi, cp, cport)
	g.trade.set_freighters(int(r2.id), 2)
	sign_treaty("rust", "border")
	sign_treaty("rust", "trade")
	sign_treaty("concord", "nonaggression")
	sign_treaty("concord", "trade")
	g.ftech.buy("rust_salvage")
	g.ftech.buy("concord_shield")
	g.ftech.add_salvage("vharr", 3)
	g.ftech.add_goods("rust", 5)
	for i in range(4):
		g.trade.trip(r)
	g.trade.trip(r2)
	g.S.stock[1] = 4000
	pay_truce()
	r.t = 9.0
	r2.t = 100.0
	g.trade.hold = true  # freighters hold their places for the capture
	g.S.player = g.trade.freighter_pos(r, wi, 0)[0] + Vector2(-60, 120)
	g.camera.position = g.S.player

