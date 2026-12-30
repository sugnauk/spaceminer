extends RefCounted
## Cargo storage (v0.190): somewhere to keep cargo off the ship, as crates.
##
## Places that store cargo:
##   "base"     your base's cargo bay, a room at the west end of the north
##              hangar row (home.gd module "cargo"). Its floor is a grid of
##              crate cells; stored lots stand on it as 1x1, 1x2 and 2x2
##              crates (the hold's sizes, hold.gd pack()) that block you
##              (stations/home_base.gd build_cargo()). It fills from the back
##              wall towards the door; a strip by the door always stays clear.
##              More floor: buy_rows().
##   "<si>"     a storage lot by the landing bays of the station in system si
##              (free, STATION_CELLS cells; its crates pile by your pad).
##   "den:<id>" what a crime crew keeps for you at its base (galaxy/dens.gd);
##              DEN_CELLS by your standing, and so at Gallows Rock.
##
## While your ship is parked (your base's gallery bay, a station hangar),
## loader robots carry the crates: the cargo control panel
## (stations/cargo_panel.gd) moves lots between the open hold and the place
## you're parked at (store(), take()), the base's auto rules unload on
## landing (auto_unload()), and freight crews ship stored lots between
## places for a fee by the jump (send(); they arrive by galaxy time, step()).
##
## Unloading (UI overhaul stage 2): the deck crew at a public station's
## storage lot charge UNLOAD_UNIT CR a unit to carry crates off your ship
## (at least UNLOAD_MIN a move); your base's robots are free. Loading back
## aboard is free everywhere.
##
## Selling (stage 2): the cargo screen's Sell tab sells whole lots from your
## hold (the deck crew's fee comes off) or from this station's storage on
## the local market: ore almost anywhere with a station, trade goods only
## where the station uses them, contraband only at a fence (an Outer Rim
## freeport, Gallows Rock or a lawless port of yours; nearest_fence()).
##
## Items use the hold's ids: "ore:<res>", "goods:<key>", "illicit:<key>".
## Contract loads stay aboard. Illicit goods only store at your base, a
## criminal base and Gallows Rock. One cell holds hold.cell_units() units, as in the hold.
##
## Smuggling runs: a crew carries contraband between those places for a share
## of the crates (RUN_CUT) instead of a fee, one run at a time. The police in
## every system on the way that bans the stuff may stop them (run_risk(),
## shown before you send). It is decided when they leave and told when they
## are due (settle()): the load is gone, nobody comes after you, and no crew
## runs for you for RUN_SHY seconds.
##
## State: S.cbay (store): {"base": {id: units}, "sta": {"<si>": {id: units}},
## "ship": [{from, to, items: {id: units}, eta}], "auto": {ore, goods},
## "rows": extra floor bought, "shy": time crews carry contraband again}. A
## smuggling run's shipment also has "run": the system it is caught in, or -1.

var g
var store_key := "cbay"

## The base bay's crate grid: BAY_W cells wide; ROWS0 rows deep to start,
## ROW_STEP more per floor extension (ROW_PRICE, at most ROW_PRICE.size()).
const BAY_W := 16
const ROWS0 := 4
const ROW_STEP := 2
const ROW_PRICE := [6000, 10000, 15000, 22000]
## A station's storage lot.
const STATION_CELLS := 24
## What a crime crew keeps for you, by standing (Hostile .. Honoured): from
## Neutral on a good stash, for a friend the biggest there is.
const DEN_CELLS := [0, 60, 120, 200, 280, 340]
## Freight crews between your places: a fee per unit per jump (and a floor),
## a base time and a time per jump (galaxy seconds).
const FEE_UNIT := 2.0
const FEE_MIN := 250.0
const ETA_BASE := 90.0
const ETA_JUMP := 60.0
## A smuggling run: the crew's share, the least they go out for, the chance of
## being stopped (a base, then per system by its security, times up to
## RUN_BIG for RUN_FULL units or more) and how long nobody runs after that.
const RUN_CUT := 0.15
const RUN_MIN := 10
const RUN_BASE := 0.03
const RUN_SEC := {"core": 0.06, "frontier": 0.03}
const RUN_BIG := 2.0
const RUN_FULL := 300.0
const RUN_CAP := 0.4
const RUN_SHY := 1200.0
## The deck crew's unloading fee at public storage.
const UNLOAD_UNIT := 1.0
const UNLOAD_MIN := 25.0

func _init(game):
	g = game

# ------------------------------------------------------------------ store

func store_default() -> Dictionary:
	return {"base": {}, "sta": {}, "ship": [], "auto": {"ore": false, "goods": false}, "rows": 0}

func store_migrate(_s: Dictionary, _from_version: int):
	pass

func st() -> Dictionary:
	return g.stores.section(self)

func now() -> float:
	return g.home.now() if g.get("home") != null else float(g.S.get("play_time", 0.0))

func unit() -> int:
	return g.hold.cell_units()

# ----------------------------------------------------------------- places

## The station place in system si.
static func sta(si: int) -> String:
	return str(si)

## The system a place is in.
func si_of(place: String) -> int:
	if is_den(place):
		return g.dens.si_of(place.substr(4))
	return g.home.base_si() if place == "base" else int(place)

static func is_den(place: String) -> bool:
	return place.begins_with("den:")

func place_name(place: String) -> String:
	if place == "base":
		return "Your base's cargo bay"
	if is_den(place):
		return "Your store at %s" % str(g.dens.DENS[place.substr(4)].name)
	return "%s storage" % g.universe.station_name(int(place))

## The station place where you are now (the system's station).
func here_station() -> String:
	if g.dens.aboard() != "":
		return "den:" + g.dens.aboard()
	return sta(g.industry.exchange_si())

## What is stored at a place: {id: units} (the live dictionary).
func items(place: String) -> Dictionary:
	settle()
	if place == "base":
		return st().base
	var s: Dictionary = st().sta
	if not s.has(place) or not s[place] is Dictionary:
		s[place] = {}
	return s[place]

## Places that hold anything (or have something on its way), base first.
func places() -> Array:
	settle()
	var out: Array = ["base"]
	var ks: Array = st().sta.keys()
	ks.sort_custom(func(a, b): return si_of(str(a)) < si_of(str(b)))
	for k in ks:
		if not (st().sta[k] as Dictionary).is_empty() or not inbound(str(k)).is_empty():
			out.append(str(k))
	return out

## The lots at a place in a stable order: [{id, units}].
func lots(place: String) -> Array:
	var out: Array = []
	var it := items(place)
	for k in it:
		if int(it[k]) > 0:
			out.append({"id": str(k), "units": int(it[k])})
	return out

func units_at(place: String) -> int:
	var n := 0
	var it := items(place)
	for k in it:
		n += int(it[k])
	return n

# ------------------------------------------------------------------ cells

func rows() -> int:
	return ROWS0 + ROW_STEP * int(st().rows)

## Cells a place holds.
func cells(place: String) -> int:
	if place == "base":
		return BAY_W * rows()
	if is_den(place):
		return DEN_CELLS[g.dens.rank(place.substr(4))]
	if int(place) == g.universe.outlaw_si():
		return maxi(STATION_CELLS, DEN_CELLS[g.orgs.rank(g.btrade.ROCK_ORG)])
	return STATION_CELLS

## Cells a load of units takes (every lot rounds up to whole cells).
func cells_for(units: int) -> int:
	return int(ceil(float(maxi(0, units)) / float(unit())))

## Cells in use at a place, counting what is on its way there.
func used(place: String) -> int:
	var n := 0
	var it := items(place)
	for k in it:
		n += cells_for(int(it[k]))
	for s in inbound(place):
		for k in s.items:
			n += cells_for(int(s.items[k]))
	return n

## Units of an item that still fit at a place.
func room(place: String, id: String) -> int:
	var free := cells(place) - used(place)
	var have := int(items(place).get(id, 0))
	var slack := cells_for(have) * unit() - have      # the part-filled crate
	return maxi(0, free * unit() + slack) if free >= 0 else 0

## The crate layout at a place (hold.gd pack() on the place's grid).
func layout(place: String) -> Dictionary:
	var w := BAY_W if cells(place) > 40 else 6
	return g.hold.pack(lots(place), cells(place), w)

## Floor extensions for the base bay.
func row_lock() -> String:
	var k := int(st().rows)
	if k >= ROW_PRICE.size():
		return "The bay is as big as it gets"
	if float(g.S.credits) < float(ROW_PRICE[k]):
		return "Not enough credits"
	return ""

func row_price() -> float:
	var k := int(st().rows)
	return float(ROW_PRICE[k]) if k < ROW_PRICE.size() else 0.0

func buy_rows() -> bool:
	if row_lock() != "":
		return false
	g.S.credits = float(g.S.credits) - row_price()
	st().rows = int(st().rows) + 1
	return true

# ------------------------------------------------------------- ship <-> place

## Why an item can't be stored at a place ("" when it can).
func store_lock(place: String, id: String) -> String:
	var kind := id.split(":")[0]
	if not kind in ["ore", "goods", "illicit"]:
		return "Contract loads stay aboard"
	if kind == "illicit" and place != "base" and not is_den(place) and int(place) != g.universe.outlaw_si():
		return "Contraband only stores at your base or with a crime crew"
	return ""

## What the deck crew charge to unload units at a place (0 at your base).
func unload_fee(place: String, units: int) -> float:
	if place == "base" or units <= 0:
		return 0.0
	return maxf(UNLOAD_MIN, roundf(UNLOAD_UNIT * units))

## Units of an item a store() would move now (room and what's aboard).
func can_store(place: String, id: String, n: int) -> int:
	if store_lock(place, id) != "":
		return 0
	return maxi(0, mini(n, mini(g.hold.open_units(id), room(place, id))))

## Move up to n units from your open hold to a place, paying the deck crew
## (pay false: the caller pays for a batch). Returns units moved.
func store(place: String, id: String, n: int, pay := true) -> int:
	var m := can_store(place, id, n)
	if m <= 0:
		return 0
	if pay:
		var fee := unload_fee(place, m)
		if float(g.S.credits) < fee:
			return 0
		g.S.credits = float(g.S.credits) - fee
	g.hold._add_open(id, -m)
	var it := items(place)
	it[id] = int(it.get(id, 0)) + m
	return m

## Move up to n units from a place into your open hold. Returns units moved.
func take(place: String, id: String, n: int) -> int:
	var it := items(place)
	var have := int(it.get(id, 0))
	var m: int = g.hold.load_units(id, mini(n, have))
	if m <= 0:
		return 0
	if have - m <= 0:
		it.erase(id)
	else:
		it[id] = have - m
	return m

## Base revamp stage 8: production that lands at a place without passing
## through your hold (your plants' overflow, an outpost's orbital lift).
## Puts up to n units of an item there as far as there's room. Returns
## units put.
func deposit(place: String, id: String, n: int) -> int:
	if n <= 0 or store_lock(place, id) != "":
		return 0
	var m := mini(n, room(place, id))
	if m <= 0:
		return 0
	var it := items(place)
	it[id] = int(it.get(id, 0)) + m
	return m

## Units store_all() would move now.
func store_all_units(place: String, kinds := ["ore", "goods", "illicit"]) -> int:
	var n := 0
	for lot in g.hold.lots():
		var id := str(lot.id)
		if id.split(":")[0] in kinds:
			n += can_store(place, id, int(lot.units))
	return n

## Store everything you can from the hold, one deck crew fee for the lot.
## Returns units moved.
func store_all(place: String, kinds := ["ore", "goods", "illicit"]) -> int:
	var fee := unload_fee(place, store_all_units(place, kinds))
	if float(g.S.credits) < fee:
		return 0
	var n := 0
	for lot in g.hold.lots():
		var id := str(lot.id)
		if id.split(":")[0] in kinds:
			n += store(place, id, int(lot.units), false)
	if n > 0:
		g.S.credits = float(g.S.credits) - unload_fee(place, n)
	return n

## The base's auto rules, run when you land at it. Returns units moved.
func auto_unload() -> int:
	var kinds: Array = []
	var a: Dictionary = st().auto
	if bool(a.get("ore", false)):
		kinds.append("ore")
	if bool(a.get("goods", false)):
		kinds.append("goods")
	if kinds.is_empty():
		return 0
	var n := store_all("base", kinds)
	if n > 0 and not g.smoke:
		g.notify("Loader robots unload %d units into the cargo bay" % n, Color("#8fe07a"))
	return n

func set_auto(k: String, on: bool):
	st().auto[k] = on

# ------------------------------------------------------------ freight crews

## Jumps between two places (-1: no known route).
func jumps(a: String, b: String) -> int:
	var sa := si_of(a)
	var sb := si_of(b)
	return 0 if sa == sb else int(g.galaxy.hops(sa, sb))

func fee(a: String, b: String, units: int) -> float:
	var j := jumps(a, b)
	if j < 0:
		return -1.0
	return roundf(maxf(FEE_MIN, FEE_UNIT * units * maxi(1, j)))

func eta(a: String, b: String) -> float:
	return ETA_BASE + ETA_JUMP * maxi(0, jumps(a, b))

## Why a lot can't be shipped ("" when it can).
func send_lock(a: String, b: String, id: String, n: int) -> String:
	if a == b:
		return "Already there"
	if n <= 0 or int(items(a).get(id, 0)) < n:
		return "Nothing to send"
	var lk := store_lock(b, id)
	if lk != "":
		return lk
	var run := is_run(id)
	if run:
		if run_shy() > 0.0:
			return "No crew will risk it for another %d min" % ceili(run_shy() / 60.0)
		if (st().ship as Array).any(func(s): return s.has("run")):
			return "The crew who would do it are out on a run"
		if n < RUN_MIN:
			return "Not worth their while under %d units" % RUN_MIN
	if jumps(a, b) < 0:
		return "No known route"
	if room(b, id) < n - (run_cut(n) if run else 0):
		return "No room there"
	if not run and float(g.S.credits) < fee(a, b, n):
		return "Not enough credits"
	return ""

## Ship n units of a lot from one place to another. The crates leave at
## once and arrive after eta(); the room they need is kept for them.
func send(a: String, b: String, id: String, n: int) -> bool:
	if send_lock(a, b, id, n) != "":
		return false
	var run := is_run(id)
	if not run:
		g.S.credits = float(g.S.credits) - fee(a, b, n)
	var it := items(a)
	it[id] = int(it[id]) - n
	if int(it[id]) <= 0:
		it.erase(id)
	var s := {"from": a, "to": b, "items": {id: n - (run_cut(n) if run else 0)}, "eta": now() + eta(a, b)}
	if run:
		s["run"] = _run_stopped(a, b, id, n)
	(st().ship as Array).append(s)
	return true

static func is_run(id: String) -> bool:
	return id.begins_with("illicit:")

## Units the crew keep of a run of n.
func run_cut(n: int) -> int:
	return ceili(n * RUN_CUT)

## Seconds until a crew will run contraband again.
func run_shy() -> float:
	return maxf(0.0, float(st().get("shy", 0.0)) - now())

## The systems on the way that ban the stuff: [[si, chance], ...].
func _run_police(a: String, b: String, id: String) -> Array:
	var out: Array = []
	for si in g.galaxy.route(si_of(a), si_of(b), false):
		var p := float(RUN_SEC.get(g.universe.security(si), 0.0))
		if p > 0.0 and g.contraband.illegal_here(id.split(":")[1], si):
			out.append([int(si), p])
	return out

## The chance that a run of n units is stopped on the way.
func run_risk(a: String, b: String, id: String, n: int) -> float:
	var p := RUN_BASE
	for q in _run_police(a, b, id):
		p += float(q[1])
	return minf(RUN_CAP, p * lerpf(1.0, RUN_BIG, clampf(n / RUN_FULL, 0.0, 1.0)))

## Where this run is stopped: a system on the way, or -1 if it gets through.
func _run_stopped(a: String, b: String, id: String, n: int) -> int:
	if randf() >= run_risk(a, b, id, n):
		return -1
	var on_way := _run_police(a, b, id)
	return int(on_way.pick_random()[0]) if not on_way.is_empty() else si_of(b)

func _run_lost(s: Dictionary):
	st()["shy"] = float(s.eta) + RUN_SHY
	for k in s.items:
		var n := int(s.items[k])
		g.contraband.st().confiscated = int(g.contraband.st().confiscated) + n
		if not g.smoke:
			var law: bool = g.contraband.illegal_here(str(k).split(":")[1], int(s.run))
			g.notify("Your smuggling crew were %s %s: %d %s gone%s" % ["caught and jailed in" if law else "robbed near", str(g.galaxy.sys(int(s.run)).name), n, item_name(str(k)), ". They didn't name you" if law else ""], Color("#ff5a5a"))

## Shipments on their way to a place.
func inbound(place: String) -> Array:
	return (st().ship as Array).filter(func(s): return str(s.to) == place)

## Deliver shipments whose time has come.
func settle():
	var sh: Array = st().ship
	if sh.is_empty():
		return
	var t := now()
	var keep: Array = []
	var done: Array = []
	for s in sh:
		if float(s.eta) <= t:
			done.append(s)
		else:
			keep.append(s)
	if done.is_empty():
		return
	st().ship = keep
	for s in done:
		if int(s.get("run", -1)) >= 0:
			_run_lost(s)
			continue
		var to := str(s.to)
		var it: Dictionary = st().base if to == "base" else _sta(to)
		var n := 0
		for k in s.items:
			it[k] = int(it.get(k, 0)) + int(s.items[k])
			n += int(s.items[k])
		if not g.smoke:
			g.notify("Freight crew delivered %d units to %s" % [n, place_name(to).to_lower() if to == "base" else place_name(to)], Color("#8fe07a"))

func _sta(place: String) -> Dictionary:
	var s: Dictionary = st().sta
	if not s.has(place) or not s[place] is Dictionary:
		s[place] = {}
	return s[place]

func step(_dt: float):
	if Engine.get_process_frames() % 30 == 0:
		settle()

# ---------------------------------------------------------------- selling

## A station market where you are (not your base, which has none).
func market_here() -> bool:
	return g.universe.has_station(int(g.S.current)) and not _at_home()

func _at_home() -> bool:
	var ex = g.get("exchange")
	if ex != null and bool(ex.get("last_home")) and ex.inside():
		return true
	var mn = g.scenes.get("mode_node") if g.get("scenes") != null else null
	if mn == null or not is_instance_valid(mn):
		return false
	if mn.get("home") == true:
		return true
	var sc = mn.get_script()
	return sc != null and str(sc.resource_path).ends_with("home_base.gd")

## A fence here: the station buys contraband.
func fence_here() -> bool:
	if not market_here():
		return false
	if g.get("contraband") != null and g.contraband.black_market():
		return true
	return g.db.system_of(int(g.S.current)) == g.universe.outlaw_si()

## Systems whose station fences contraband.
func is_fence(si: int) -> bool:
	return si == g.universe.outlaw_si() or g.universe.security(si) == "outer"

## The nearest fence you have charted: {si, jumps, name}, or {} if none.
func nearest_fence() -> Dictionary:
	var here: int = g.db.system_of(int(g.S.current))
	var best := {}
	for si in range(g.db.systems.size()):
		if not is_fence(si) or not g.progress.system_open(si):
			continue
		var j: int = 0 if si == here else int(g.galaxy.hops(here, si))
		if j < 0:
			continue
		if best.is_empty() or j < int(best.jumps):
			best = {"si": si, "jumps": j, "name": g.universe.OUTLAW_NAME if si == g.universe.outlaw_si() else g.universe.station_name(si)}
	return best

## What this market pays a unit of an item, sold in a lot of n (0: it won't buy it).
func sell_price(id: String, n := 0) -> float:
	if not market_here():
		return 0.0
	var p := id.split(":")
	var k := p[1] if p.size() > 1 else ""
	var si: int = g.industry.exchange_si()
	match p[0]:
		"ore":
			return g.industry.hold_price(int(k), n)
		"goods":
			return g.merchant.sell_price(si, k)
		"illicit":
			return g.contraband.price(k) if fence_here() else 0.0
	return 0.0

## Why a lot of n units can't sell here ("" when it can).
func sell_lock(id: String, n: int) -> String:
	if n <= 0:
		return "Nothing to sell"
	if not market_here():
		return "No market at your base"
	var p := id.split(":")
	var k := p[1] if p.size() > 1 else ""
	var si: int = g.industry.exchange_si()
	var sn: String = g.universe.station_name(si)
	match p[0]:
		"ore":
			return g.industry.sell_lock(int(k), n)
		"goods":
			if g.merchant.sell_price(si, k) <= 0.0:
				return "%s doesn't buy %s" % [sn, g.merchant.goods_name(k)]
			if g.market.room(si, k) <= 0:
				return "%s's store of %s is full" % [sn, g.merchant.goods_name(k)]
			return ""
		"illicit":
			if fence_here():
				return ""
			var f := nearest_fence()
			if f.is_empty():
				return "Only a fence buys this"
			return "Fence only: %s, %d jump%s" % [str(f.name), int(f.jumps), "" if int(f.jumps) == 1 else "s"]
	return "Contract loads go to their buyer"

## Sell a whole lot from your hold ("hold") or from storage at a place.
## From the hold the deck crew's unloading fee comes off. Units the market
## can't take stay where they were. Returns the credits you got.
func sell(where: String, id: String) -> float:
	var n: int = g.hold.open_units(id) if where == "hold" else int(items(where).get(id, 0))
	if sell_lock(id, n) != "":
		return 0.0
	var have: int = g.hold.open_units(id)
	var p := id.split(":")
	var k := p[1] if p.size() > 1 else ""
	var before := float(g.S.credits)
	# the market sells from the open hold: put exactly the lot there
	var paid_k := -1.0
	if p[0] == "goods":
		paid_k = float(g.merchant.st().paid.get(k, 0.0))
		if where != "hold":
			g.merchant.st().paid[k] = 0.0
	g.hold._add_open(id, n - have)
	match p[0]:
		"ore":
			g.industry.sell_hold(int(k))
		"goods":
			g.merchant.sell(k, n)
		"illicit":
			g.contraband.sell_key(k)
	var left: int = g.hold.open_units(id)
	var sold := n - left
	# what's left goes back where it was
	if where == "hold":
		g.hold._add_open(id, have - n)
	else:
		g.hold._add_open(id, have - left)
		var it := items(where)
		if left > 0:
			it[id] = left
		else:
			it.erase(id)
	if p[0] == "goods" and where != "hold":
		g.merchant.st().paid[k] = paid_k
		if int(g.merchant.st().hold.get(k, 0)) <= 0:
			g.merchant.st().paid.erase(k)
	var fee := unload_fee(str(g.industry.exchange_si()), sold) if where == "hold" and sold > 0 else 0.0
	g.S.credits = float(g.S.credits) - fee
	return float(g.S.credits) - before

## What selling a lot would pay now, after the deck crew (0 when it can't).
func sell_offer(where: String, id: String) -> float:
	var n: int = g.hold.open_units(id) if where == "hold" else int(items(where).get(id, 0))
	if sell_lock(id, n) != "":
		return 0.0
	var cr := roundf(sell_price(id, n) * n)
	if id.begins_with("illicit:"):
		cr = g.btrade.quote(id.substr(8), n)       # the price falls as you sell
	return cr - (unload_fee("x", n) if where == "hold" else 0.0)

# ------------------------------------------------------------------- names

func item_name(id: String) -> String:
	return str(g.hold.item_info(id).name)
