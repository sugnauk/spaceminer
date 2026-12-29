extends RefCounted
## Your own drug lab (g.ownlab), under the workshop of your home base.
##
##  * It opens with the black market. Opening it up (LINES' first) gives you the
##    room and the grow racks; the still and the press are bought one by one,
##    and each brings somebody to work it.
##  * A batch: what goes in comes from your cargo bay, then your hold. It takes
##    BATCH_T of play, wherever you are, and waits on its pallet until you store
##    it in the cargo bay. From there it is goods like any other.
##  * Nobody takes a cut (Slake's vats, galaxy/dens.gd, do) and nobody raids it.
##
## The room and its people: stations/home_lab.gd.
## State: S.ownlab (store): lines {good: {n: units on it, t: when it began, told}}, made.

const COL := Color("#8fe07a")
const BATCH_T := 1500.0
const ORDER := ["driftmoss", "starsalt", "burnrush"]
const LINES := {
	"driftmoss": {"name": "Grow racks", "cost": 30000.0, "cap": 24, "needs": {"biomass": 2}, "who": "a grower", "desc": "Two racks of moss under violet lamps."},
	"starsalt": {"name": "Salt still", "cost": 45000.0, "cap": 20, "needs": {"volatiles": 1, "biomass": 1}, "who": "a cook", "desc": "A tank, two columns and a cold coil."},
	"burnrush": {"name": "Rush press", "cost": 70000.0, "cap": 16, "needs": {"volatiles": 1, "meds": 1}, "who": "a presser", "desc": "A filling head and a press for the tins."},
}

var g
var store_key := "ownlab"
var tick := 0.0

func _init(game):
	g = game

func store_default() -> Dictionary:
	return {"lines": {}, "made": 0}

func store_migrate(_s: Dictionary, _from_version: int):
	pass

func st() -> Dictionary:
	return g.stores.section(self)

func now() -> float:
	return float(g.S.get("play_time", 0.0))

# ------------------------------------------------------------- what you have

func built() -> bool:
	return has(ORDER[0])

func has(k: String) -> bool:
	return (st().lines as Dictionary).has(k)

## Can you know about it yet? It takes somebody on the black market to want it.
func open() -> bool:
	return built() or int(g.bmarket.left()) <= 0

func buy_lock(k: String) -> String:
	if has(k):
		return "You have it"
	if not open():
		return str(g.bmarket.why())
	if k != ORDER[0] and not built():
		return "Open up the cellar first"
	return "" if float(g.S.credits) >= float(LINES[k].cost) else "Not enough credits"

func buy(k: String) -> bool:
	if buy_lock(k) != "":
		return false
	g.S.credits = float(g.S.credits) - float(LINES[k].cost)
	st().lines[k] = {"n": 0, "t": 0.0, "told": true}
	return true

# --------------------------------------------------------------- the batches

## Units of an ingredient in your cargo bay and your hold.
func stock(m: String) -> int:
	return int(g.cbay.items("base").get("goods:" + m, 0)) + int(g.merchant.st().hold.get(m, 0))

func can_make(k: String) -> int:
	var n := int(LINES[k].cap)
	for m in LINES[k].needs:
		n = mini(n, stock(m) / int(LINES[k].needs[m]))
	return n

func on(k: String) -> int:
	return int(st().lines[k].n) if has(k) else 0

func left(k: String) -> float:
	return maxf(0.0, BATCH_T - (now() - float(st().lines[k].t))) if on(k) > 0 else 0.0

func running(k: String) -> bool:
	return left(k) > 0.0

func ready(k: String) -> bool:
	return on(k) > 0 and not running(k)

func start_lock(k: String) -> String:
	if not has(k):
		return "You don't have the %s" % str(LINES[k].name).to_lower()
	if running(k):
		return "A batch is on"
	if on(k) > 0:
		return "Store the last batch first"
	if can_make(k) <= 0:
		for m in LINES[k].needs:
			if stock(m) < int(LINES[k].needs[m]):
				return "You need more %s" % str(g.merchant.goods_name(m)).to_lower()
	return ""

## Start as big a batch as you have the ingredients for. Returns its units.
func start(k: String) -> int:
	if start_lock(k) != "":
		return 0
	var n := can_make(k)
	for m in LINES[k].needs:
		_use(m, n * int(LINES[k].needs[m]))
	st().lines[k] = {"n": n, "t": now(), "told": false}
	return n

func _use(m: String, n: int):
	var bay: Dictionary = g.cbay.items("base")
	var id := "goods:" + m
	var a := mini(n, int(bay.get(id, 0)))
	if a > 0:
		bay[id] = int(bay[id]) - a
		if int(bay[id]) <= 0:
			bay.erase(id)
	n -= a
	if n <= 0:
		return
	var ms: Dictionary = g.merchant.st()
	var have := int(ms.hold[m])
	ms.paid[m] = maxf(0.0, float(ms.paid.get(m, 0.0)) * (1.0 - float(n) / have))
	ms.hold[m] = have - n
	if have - n <= 0:
		ms.hold.erase(m)
		ms.paid.erase(m)

## A finished batch into the cargo bay, as far as there is room. Returns units.
func collect(k: String) -> int:
	if not ready(k):
		return 0
	var n: int = g.cbay.deposit("base", "illicit:" + k, on(k))
	st().lines[k].n = on(k) - n
	st().made = int(st().made) + n
	return n

func step(dt: float):
	tick += dt
	if tick < 1.0:
		return
	tick = 0.0
	for k in st().lines:
		if ready(k) and not bool(st().lines[k].told):
			st().lines[k].told = true
			g.notify("Your lab has finished: %d %s, under your workshop" % [on(k), str(g.contraband.GOODS[k].name)], COL)
