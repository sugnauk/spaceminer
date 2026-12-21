extends RefCounted
## Cargo storage (v0.189): somewhere to keep cargo off the ship, as crates.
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
##
## While your ship is parked (your base's gallery bay, a station hangar),
## loader robots carry the crates: the cargo control panel
## (stations/cargo_panel.gd) moves lots between the open hold and the place
## you're parked at (store(), take()), the base's auto rules unload on
## landing (auto_unload()), and freight crews ship stored lots between
## places for a fee by the jump (send(); they arrive by galaxy time, step()).
##
## Items use the hold's ids: "ore:<res>", "goods:<key>", "illicit:<key>".
## Contract loads stay aboard. Illicit goods only store at your base and at
## Gallows Rock. One cell holds hold.cell_units() units, as in the hold.
##
## State: S.cbay (store): {"base": {id: units}, "sta": {"<si>": {id: units}},
## "ship": [{from, to, items: {id: units}, eta}], "auto": {ore, goods},
## "rows": extra floor bought}.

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
## Freight crews between your places: a fee per unit per jump (and a floor),
## a base time and a time per jump (galaxy seconds).
const FEE_UNIT := 2.0
const FEE_MIN := 250.0
const ETA_BASE := 90.0
const ETA_JUMP := 60.0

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
	return g.home.base_si() if place == "base" else int(place)

func place_name(place: String) -> String:
	if place == "base":
		return "Your base's cargo bay"
	return "%s storage" % g.universe.station_name(int(place))

## The station place where you are now (the system's station).
func here_station() -> String:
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
	ks.sort_custom(func(a, b): return int(a) < int(b))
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
	return BAY_W * rows() if place == "base" else STATION_CELLS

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
	var w := BAY_W if place == "base" else 6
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
	if kind == "illicit" and place != "base" and int(place) != g.universe.outlaw_si():
		return "Contraband only stores at your base or Gallows Rock"
	return ""

## Move up to n units from your open hold to a place. Returns units moved.
func store(place: String, id: String, n: int) -> int:
	if store_lock(place, id) != "":
		return 0
	var m := mini(n, mini(g.hold.open_units(id), room(place, id)))
	if m <= 0:
		return 0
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

## Store everything you can from the hold. Returns units moved.
func store_all(place: String, kinds := ["ore", "goods", "illicit"]) -> int:
	var n := 0
	for lot in g.hold.lots():
		var id := str(lot.id)
		if id.split(":")[0] in kinds:
			n += store(place, id, int(lot.units))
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
	if jumps(a, b) < 0:
		return "No known route"
	if room(b, id) < n:
		return "No room there"
	if float(g.S.credits) < fee(a, b, n):
		return "Not enough credits"
	return ""

## Ship n units of a lot from one place to another. The crates leave at
## once and arrive after eta(); the room they need is kept for them.
func send(a: String, b: String, id: String, n: int) -> bool:
	if send_lock(a, b, id, n) != "":
		return false
	g.S.credits = float(g.S.credits) - fee(a, b, n)
	var it := items(a)
	it[id] = int(it[id]) - n
	if int(it[id]) <= 0:
		it.erase(id)
	(st().ship as Array).append({"from": a, "to": b, "items": {id: n}, "eta": now() + eta(a, b)})
	return true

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

# ------------------------------------------------------------------- names

func item_name(id: String) -> String:
	return str(g.hold.item_info(id).name)
