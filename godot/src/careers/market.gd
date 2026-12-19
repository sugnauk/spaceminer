extends RefCounted
## Station inventories (galaxy redesign task 8.1): real stock of every
## commodity a station trades, and prices that come from that stock.
##
##  * Goods: content.json COMMODITIES (tools/content_market.py), twelve in
##    three tiers. Which ones a station trades is merchant.gd profile(): its
##    identity's exports and imports plus its economy's extra goods.
##  * Each traded good has a stock in units. A station sells what it makes
##    (stocked near TARGET_SELL of its capacity) and buys what it needs
##    (kept low, near TARGET_BUY). Capacity is the station's liquidity: busy
##    worlds hold more, so a trade moves their price less.
##  * Price factor = (target / stock) ^ ELASTIC, clamped to [FLOOR, CEIL]:
##    buying a station out runs its price up to the ceiling and empties its
##    stock; flooding it runs the price down to the floor, and a full store
##    buys no more. Stock never goes negative or past capacity.
##  * Conservation: units only move between a station and your hold. The
##    one other change is the drift back to target (RECOVER seconds for a
##    full swing), the stand-in for production and consumption until task
##    8.2 makes those real recipes.
##
## State: S.inventory (store): {si: {good: units}}, built on first look.

var g
var store_key := "inventory"

const TARGET_SELL := 0.8
const TARGET_BUY := 0.15
const ELASTIC := 0.5
const FLOOR := 0.5
const CEIL := 1.8
const RECOVER := 900.0
const CAP_MIN := 160.0
const CAP_MAX := 700.0
const CAP_DEFAULT := 400.0

var tick := 0.0

func _init(game):
	g = game

func store_default() -> Dictionary:
	return {"stock": {}}

func st() -> Dictionary:
	return g.stores.section(self)

## "sell" when the station sells k, "buy" when it buys k, "" otherwise.
func role(si: int, k: String) -> String:
	var pr: Dictionary = g.merchant.profile(si)
	if pr.produces.has(k):
		return "sell"
	if pr.consumes.has(k):
		return "buy"
	return ""

## How many units of one good the station can hold: its liquidity, from
## its population (a frontier listening post holds 160, a capital 700).
func cap(si: int) -> float:
	var idn: Dictionary = g.galaxy.identity(si) if g.get("galaxy") != null else {}
	if not idn.has("population"):
		return CAP_DEFAULT
	var pop := maxf(1.0, float(idn.population))
	return clampf(roundf(250.0 + 110.0 * log(pop / 1.0e6) / log(10.0)), CAP_MIN, CAP_MAX)

## The stock a good settles back to.
func target(si: int, k: String) -> float:
	return roundf(cap(si) * (TARGET_SELL if role(si, k) == "sell" else TARGET_BUY))

## The station's live stock: {good: units} for every good it trades.
func inv(si: int) -> Dictionary:
	var all: Dictionary = st().stock
	var key := str(si)
	if not all.has(key):
		all[key] = {}
	var d: Dictionary = all[key]
	var pr: Dictionary = g.merchant.profile(si)
	for k in pr.produces + pr.consumes:
		if not d.has(k):
			d[k] = target(si, k)
	return d

func stock(si: int, k: String) -> float:
	if role(si, k) == "":
		return 0.0
	return float(inv(si).get(k, 0.0))

## Room left in the station's store for a good it buys.
func room(si: int, k: String) -> int:
	if role(si, k) != "buy":
		return 0
	return maxi(0, int(cap(si) - stock(si, k)))

## The price multiplier from stock: 1 at target, up to CEIL when it runs
## dry, down to FLOOR when it is flooded.
func factor(si: int, k: String) -> float:
	if role(si, k) == "":
		return 0.0
	var s := maxf(1.0, stock(si, k))
	return clampf(pow(target(si, k) / s, ELASTIC), FLOOR, CEIL)

## Take up to n units out of the station (you buy). Returns units taken.
func take(si: int, k: String, n: int) -> int:
	if role(si, k) != "sell" or n <= 0:
		return 0
	var d := inv(si)
	var t := mini(n, int(floorf(float(d[k]))))
	d[k] = float(d[k]) - t
	return t

## Put up to n units into the station (you sell). Returns units accepted.
func put(si: int, k: String, n: int) -> int:
	if role(si, k) != "buy" or n <= 0:
		return 0
	var d := inv(si)
	var t := mini(n, room(si, k))
	d[k] = float(d[k]) + t
	return t

## Units of a good in every station's store (conservation checks).
func total(k: String) -> float:
	var n := 0.0
	for key in st().stock:
		n += float(st().stock[key].get(k, 0.0))
	return n

## Stock drifts back to target: makers restock, buyers use up what they
## bought (task 8.2 replaces this with recipes).
func step(dt: float):
	tick += dt
	if tick < 1.0:
		return
	var dt1 := tick
	tick = 0.0
	for key in st().stock:
		var si := int(key)
		var d: Dictionary = st().stock[key]
		var rate := cap(si) * dt1 / RECOVER
		for k in d:
			var t := target(si, k)
			var s := float(d[k])
			d[k] = minf(t, s + rate) if s < t else maxf(t, s - rate)

## One line for the trade terminal.
func stock_text(si: int, k: String) -> String:
	match role(si, k):
		"sell":
			return "stock %d" % int(stock(si, k))
		"buy":
			var r := room(si, k)
			return "wants %d" % r if r > 0 else "store full"
	return ""
