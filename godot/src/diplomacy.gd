extends RefCounted
## Diplomacy (factions stage 4): treaties, Vharr tribute truces, and buying or
## leasing ring sectors from the other factions.
##
## Treaties need a minimum standing to sign and lapse if standing falls well
## below it:
##  * border pact: freezes the border, so neither side spreads into the other's
##    empty sectors (colonies, stage 5, read border_frozen);
##  * open trade: no tariff on trade routes, 10% off their land and technology;
##  * non-aggression: they launch no raids on you or your freighters;
##  * alliance: shared defence (allied ships join your fights) and escorts that
##    halve raids on your routes.
## The Vharr sign nothing. Ore tribute buys a timed truce instead, during which
## they launch no raids. Each truce in a row costs more; the price relaxes
## again after an hour without one.
##
## Land: the Clans sell sectors readily, the Concord only to friends, and the
## Vharr never. Prices fall as standing rises. A lease lets your vehicles work
## a faction sector for a share of the ore value mined there; the faction's own
## miners stand down meanwhile. A faction always keeps half of its holdings on
## each planet of its home system, so it can never be bought out of existence.
##
## State: S.diplo {treaties, truce, truces, calm, royalties} and per-sector
## fields (lease) on w.sectors, all created on first use.

const TREATIES := [
	{"key": "border", "name": "Border pact", "min": -15.0, "cost": 1500.0,
		"desc": "Freezes the border between you: neither side expands into the other's empty sectors."},
	{"key": "trade", "name": "Open trade", "min": 10.0, "cost": 2500.0,
		"desc": "No tariff on your trade routes to them, and 10% off their land and technology."},
	{"key": "nonaggression", "name": "Non-aggression pact", "min": 0.0, "cost": 3500.0,
		"desc": "They launch no raids on your sectors or your freighters."},
	{"key": "alliance", "name": "Alliance", "min": 50.0, "cost": 12000.0,
		"desc": "Shared defence: their warships join your fights, and their escorts halve raids on your routes. Includes non-aggression."},
]
const LAPSE := 10.0             # a treaty lapses this far below its minimum
const TRUCE_TIME := 1800.0      # seconds of peace one tribute buys
const TRUCE_GROW := 1.35
const LAND_MIN := {"rust": -30.0, "concord": 15.0}
const LEASE_MIN := {"rust": -30.0, "concord": 0.0}
const LEASE_SHARE := 0.25
const HOME_SYSTEM := {"rust": 1, "vharr": 3, "concord": 4}

var g
var tick := 0.0

func _init(game):
	g = game

func st() -> Dictionary:
	if not g.S.has("diplo"):
		g.S.diplo = {"treaties": {}, "truce": 0.0, "truces": 0, "calm": 0.0, "royalties": {}}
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

# ---------------------------------------------------------------- land

## Faction sectors on planets you have charted: [[wi, k, fac], ...].
func faction_sectors(fac := "") -> Array:
	var out: Array = []
	for wi in range(mini(int(g.S.unlocked), g.S.worlds.size())):
		var w: Dictionary = g.S.worlds[wi]
		if w.get("stub", false):
			continue
		var secs: Array = g.claims.sectors(wi)
		for k in range(secs.size()):
			var o := str(secs[k].owner)
			if g.factions.is_ai(o) and (fac == "" or o == fac):
				out.append([wi, k, o])
	return out

## A faction keeps at least half its holdings on each planet of its home system.
func protected(wi: int, k: int) -> bool:
	var fac: String = g.claims.owner(wi, k)
	if g.db.system_of(wi) != int(HOME_SYSTEM.get(fac, -1)):
		return false
	var base := 0
	for h in g.factions.holdings(wi):
		if str(h[0]) == fac:
			base = int(h[1])
	var left := 0
	for s in g.claims.sectors(wi):
		if str(s.owner) == fac:
			left += 1
	return left - 1 < int(ceil(base / 2.0))

func sector_value(wi: int, k: int) -> float:
	var v := 0.0
	for r in g.S.worlds[wi].rocks:
		if g.claims.sector_at(wi, r.p) == k:
			v += int(r.amount) * float(g.db.res(int(r.type)).value)
			for l in r.get("layers", []):
				v += int(l.amount) * float(g.db.res(int(l.type)).value)
	return v

func land_mult(fac: String) -> float:
	var f := clampf(2.2 - g.factions.standing(fac) / 100.0, 1.2, 3.0)
	if has_treaty(fac, "trade"):
		f *= 0.9
	return f

func buy_cost(wi: int, k: int) -> float:
	var fac: String = g.claims.owner(wi, k)
	var base := 1000.0 * pow(wi + 1, 1.3) + sector_value(wi, k) * 0.2
	return float(g.price(base * land_mult(fac), 1.0, 0))

func buy_lock(wi: int, k: int) -> String:
	var fac: String = g.claims.owner(wi, k)
	if not g.factions.is_ai(fac):
		return "Not a faction sector"
	if fac == "vharr":
		return "The Vharr never sell land"
	if g.factions.standing(fac) < float(LAND_MIN[fac]):
		return "They sell land at standing %+d or better" % int(LAND_MIN[fac])
	if protected(wi, k):
		return "Part of their home region"
	if float(g.S.credits) < buy_cost(wi, k):
		return "Not enough credits"
	return ""

func buy(wi: int, k: int) -> bool:
	if buy_lock(wi, k) != "":
		return false
	var fac: String = g.claims.owner(wi, k)
	var cost := buy_cost(wi, k)
	g.S.credits = float(g.S.credits) - cost
	var e: Dictionary = g.factions.econ(fac)
	e.credits = float(e.credits) + cost
	var s: Dictionary = g.claims.sectors(wi)[k]
	s.owner = g.claims.PLAYER
	s.stage = 1
	s.erase("lease")
	s["bought"] = fac
	s["claimed"] = float(g.S.play_time)
	g.factions.change(fac, 2.0 if fac == "rust" else 0.0, "land sale")
	g.notify("Bought sector %d of %s from the %s for %s CR" % [k + 1, g.db.planets[wi].name, g.factions.def(fac).name, g.fmt(cost)], g.claims.OWNER_COL[g.claims.PLAYER])
	g.audio.play("build", Vector2.ZERO)
	return true

func leased(wi: int, k: int) -> bool:
	return str(g.claims.sectors(wi)[posmod(k, g.claims.SECTORS)].get("lease", "")) == g.claims.PLAYER

func lease_share(fac: String) -> float:
	return LEASE_SHARE * (0.8 if has_treaty(fac, "trade") else 1.0)

func lease_cost(wi: int, k: int) -> float:
	return float(g.price(buy_cost(wi, k) * 0.12, 1.0, 0))

func lease_lock(wi: int, k: int) -> String:
	var fac: String = g.claims.owner(wi, k)
	if not g.factions.is_ai(fac):
		return "Not a faction sector"
	if fac == "vharr":
		return "The Vharr never lease land"
	if leased(wi, k):
		return "Leased"
	if g.factions.standing(fac) < float(LEASE_MIN[fac]):
		return "They lease at standing %+d or better" % int(LEASE_MIN[fac])
	if float(g.S.credits) < lease_cost(wi, k):
		return "Not enough credits"
	return ""

func lease(wi: int, k: int) -> bool:
	if lease_lock(wi, k) != "":
		return false
	var fac: String = g.claims.owner(wi, k)
	var cost := lease_cost(wi, k)
	g.S.credits = float(g.S.credits) - cost
	var e: Dictionary = g.factions.econ(fac)
	e.credits = float(e.credits) + cost
	g.claims.sectors(wi)[k]["lease"] = g.claims.PLAYER
	g.notify("Leased sector %d of %s from the %s: they take %d%% of the ore value mined there" % [k + 1, g.db.planets[wi].name, g.factions.def(fac).short, int(lease_share(fac) * 100.0)], g.factions.color(fac))
	return true

func end_lease(wi: int, k: int, why := ""):
	var s: Dictionary = g.claims.sectors(wi)[k]
	if not s.has("lease"):
		return
	s.erase("lease")
	for u in g.S.worlds[wi].units:
		g.fleet.claim(wi, u, -1)
	g.notify("Lease on sector %d of %s ended%s" % [k + 1, g.db.planets[wi].name, " (" + why + ")" if why != "" else ""], g.factions.color(str(s.owner)))

## Royalty on ore freed from rocks in a leased sector (rocks.spawn_ore).
func on_ore(w: Dictionary, p: Vector2, t: int, n: int):
	var wi := int(w.get("planet", 0))
	if w.get("stub", false) or not w.has("sectors"):
		return
	var k: int = g.claims.sector_at(wi, p)
	if not leased(wi, k):
		return
	var fac: String = g.claims.owner(wi, k)
	var fee := n * float(g.db.res(t).value) * lease_share(fac)
	g.S.credits = float(g.S.credits) - fee
	var e: Dictionary = g.factions.econ(fac)
	e.credits = float(e.credits) + fee
	st().royalties[fac] = float(st().royalties.get(fac, 0.0)) + fee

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
	# leases end when the owner turns against you or the sector changes hands
	for wi in range(mini(int(g.S.unlocked), g.S.worlds.size())):
		var w: Dictionary = g.S.worlds[wi]
		if w.get("stub", false) or not w.has("sectors"):
			continue
		for k in range(w.sectors.size()):
			var sec: Dictionary = w.sectors[k]
			if not sec.has("lease"):
				continue
			var o := str(sec.owner)
			if not g.factions.is_ai(o):
				sec.erase("lease")
			elif g.factions.standing(o) < float(LEASE_MIN.get(o, 0.0)) - LAPSE:
				end_lease(wi, k, "standing too low")

# ------------------------------------------------------------------ dev

## --diplo-demo: a mid-game diplomatic position for renders. The player is at
## the second Kepler planet with freighters running to the Clans' port in the
## same ring, a bought sector, a leased one, treaties and foreign tech.
func dev_demo():
	var wi := int(g.db.systems[0].first) + 1
	for key in ["trade", "diplo", "ftech", "fgoods"]:
		g.S.erase(key)       # start clean even over a save from an earlier demo
	for si in range(3):
		g.S.permits[str(si)] = true
	g.S.unlocked = maxi(int(g.S.unlocked), int(g.db.systems[2].first) + 1)
	for i in range(int(g.S.unlocked)):
		g.rocks.ensure(i)
	g.S.credits = 400000.0
	g.S.rp = 2500.0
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
	var ep := int(g.db.systems[1].first)
	for k in range(g.claims.SECTORS):
		if g.claims.owner(ep, k) == "rust":
			if buy_lock(ep, k) == "":
				buy(ep, k)
			else:
				lease(ep, k)
				break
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
	g.S.tutorial = g.progress.TUTORIAL.size()
	g.S.player = g.trade.freighter_pos(r, wi, 0)[0] + Vector2(-60, 120)
	g.camera.position = g.S.player

