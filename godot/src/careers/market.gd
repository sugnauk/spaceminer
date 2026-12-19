extends RefCounted
## Station inventories (galaxy redesign task 8.1) and production and
## consumption (task 8.2): real stock of every commodity a station trades,
## prices that come from that stock, and the goods that make and use it.
##
##  * Goods: content.json COMMODITIES (tools/content_market.py), twelve in
##    three tiers. Which ones a station trades is merchant.gd profile(): its
##    identity's exports and imports plus its economy's extra goods.
##  * Each traded good has a stock in units. A station sells what it makes
##    (stocked up to TARGET_SELL of its capacity) and buys what it needs
##    (kept near TARGET_BUY). Capacity is the station's liquidity: busy
##    worlds hold more, so a trade moves their price less.
##  * Price factor = (target / stock) ^ ELASTIC, clamped to [FLOOR, CEIL]:
##    buying a station out runs its price up to the ceiling and empties its
##    stock; flooding it runs the price down to the floor, and a full store
##    buys no more. Stock never goes negative or past capacity.
##  * Production (8.2): a maker tops its shelf up to target at cap/PROD_T a
##    second. Raw goods are extracted from nothing. Made goods follow
##    content.json MAKES: one unit of each input the station trades per unit
##    made, taken from its own stock down to RESERVE of the input's target,
##    so when an input runs low production stops (short()) and the input's
##    price sits high but under the ceiling. Salvage yards (LOCAL_WORKS) strip wrecks and need no inputs.
##  * Consumption: a buyer's population and industry use target/USE_T a
##    second (less while short), and work through any surplus over target
##    in about ABSORB_T, so a store you flood frees up again.
##  * Supply (the stand-in for 8.3's visible haulers): a buyer below target
##    draws from the nearest maker with stock over open routes (blockaded
##    or closed ones carry nothing; hidden passages count PASSAGE_HOPS),
##    at most MAX_HOPS away, at cap/(FLOW_T * hops^2) a second, so far
##    supply is thin; a drained maker counts FILL_W hops further. Cut a supply
##    line and the next link runs short; open it and it recovers.
##  * disrupt(si, secs) stops a system's makers (war damage, a test).
##  * Conservation: units move between stations and your hold, are created
##    only by extraction and salvage, turned into other goods by recipes and
##    used up only by consumption.
##
## State: S.inventory (store): {stock: {si: {good: units}}, down: {si:
## until}}, built on first look.

var g
var store_key := "inventory"

const TARGET_SELL := 0.8
const TARGET_BUY := 0.15
const ELASTIC := 0.5
const FLOOR := 0.5
const CEIL := 1.8
const RECOVER := 900.0      # reference swing time (s), kept for callers
const PROD_T := 900.0       # a maker refills a full shelf in this long
const USE_T := 3600.0       # a buyer at target uses target/USE_T a second
const ABSORB_T := 900.0     # and works through any surplus over this long
const FLOW_T := 1200.0      # supply rate cap/(FLOW_T * hops^2) a second
const MAX_HOPS := 8.0
const RESERVE := 0.5        # works stop when an input falls to half its target
const HOP_EXP := 1.5         # supply thins with hops^HOP_EXP
const FILL_W := 3.0         # hops a drained maker counts as
const PASSAGE_HOPS := 2.0   # a hidden passage or corridor counts double
const STEP := 5.0           # economy tick (s of play)
const CHUNK := 60.0         # longest single sim step on catch-up
const CAP_MIN := 160.0
const CAP_MAX := 700.0
const CAP_DEFAULT := 400.0

var tick := 0.0
var _hops: Array = []       # [si][sj] route hops this tick (INF when cut)
var _hops_sig := PackedByteArray()
var _hops_src = null
var _short := {}            # {si: {good: [missing inputs]}} (live, not saved)
var _from := {}             # {si: {good: supplier si}} last tick
var _recipes := {}          # {si: [profile, {good: [inputs]}]} cache

func _init(game):
	g = game

func store_default() -> Dictionary:
	return {"stock": {}, "down": {}}

func st() -> Dictionary:
	var s: Dictionary = g.stores.section(self)
	if not s.has("down") or not s.down is Dictionary:
		s.down = {}
	return s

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

# --------------------------------------------- production and use (8.2)

## The inputs a station uses to make one good (empty for raw goods and
## salvage yards): the good's MAKES inputs that the station trades.
func recipe(si: int, k: String) -> Array:
	var pr: Dictionary = g.merchant.profile(si)
	if not _recipes.has(si) or not is_same(_recipes[si][0], pr):
		var out := {}
		var trades: Array = pr.produces + pr.consumes
		var idn: Dictionary = g.galaxy.identity(si) if g.get("galaxy") != null else {}
		var local: bool = (g.db.data.get("LOCAL_WORKS", []) as Array).has(str(idn.get("economy", "")))
		var makes: Dictionary = g.db.data.get("MAKES", {})
		for p in pr.produces:
			var ins: Array = []
			if not local:
				for i in makes.get(p, []):
					if trades.has(str(i)):
						ins.append(str(i))
			out[p] = ins
		_recipes[si] = [pr, out]
	return _recipes[si][1].get(k, [])

## Whether a system's makers are stopped (disrupt()).
func is_down(si: int) -> bool:
	var u = st().down.get(str(si), null)
	if u == null:
		return false
	if float(g.S.get("play_time", 0.0)) >= float(u):
		st().down.erase(str(si))
		return false
	return true

## Stop a system's production for secs of play time (war damage, tests).
func disrupt(si: int, secs: float):
	st().down[str(si)] = float(g.S.get("play_time", 0.0)) + secs

func restore(si: int):
	st().down.erase(str(si))

## The inputs a maker is out of ([] when it is making, or full).
func short(si: int, k: String) -> Array:
	return _short.get(si, {}).get(k, [])

## Where a buyer's supply of a good came from last tick (-1 if none).
func source(si: int, k: String) -> int:
	return int(_from.get(si, {}).get(k, -1))

## Route hops between two systems over open routes (INF when cut off).
func hops(a: int, b: int) -> float:
	if _hops.is_empty():
		_route_hops()
	if a < 0 or a >= _hops.size():
		return INF
	return float(_hops[a][b])

## All-pairs hops over open routes: lanes, highways and local routes
## count 1, hidden passages and corridors PASSAGE_HOPS (NPC traders know
## them); blockaded and closed routes carry nothing.
## Worked out again only when a route opens or shuts.
func _route_hops():
	var n: int = g.db.systems.size()
	var adj: Array = []
	for i in range(n):
		adj.append([])
	var sig := PackedByteArray()
	var src: Array = g.routes.all() if g.get("routes") != null else []
	if g.get("routes") != null:
		for r in src:
			var open_r: bool = g.routes.status(r) == "open"
			sig.append(1 if open_r else 0)
			if not open_r:
				continue
			var w := PASSAGE_HOPS if bool(r.get("hidden", false)) else 1.0
			adj[int(r.ia)].append([int(r.ib), w])
			adj[int(r.ib)].append([int(r.ia), w])
	if _hops.size() == n and sig == _hops_sig and is_same(src, _hops_src):
		return
	_hops_sig = sig
	_hops_src = src
	_hops = []
	for s0 in range(n):
		var d: Array = []
		d.resize(n)
		d.fill(INF)
		d[s0] = 0.0
		var open: Array = [s0]
		while not open.is_empty():
			var best := 0
			for qi in range(1, open.size()):
				if d[open[qi]] < d[open[best]]:
					best = qi
			var u: int = open[best]
			open.remove_at(best)
			for e in adj[u]:
				var nd: float = d[u] + float(e[1])
				if nd < d[e[0]] and nd <= MAX_HOPS:
					if d[e[0]] == INF:
						open.append(e[0])
					d[e[0]] = nd
		_hops.append(d)

## Makers make, buyers use, and supply flows from makers to buyers.
func step(dt: float):
	tick += dt
	if tick < STEP:
		return
	var left := tick
	tick = 0.0
	while left > 0.0:
		var d := minf(left, CHUNK)
		sim(d)
		left -= d

## One economy tick of dt seconds.
func sim(dt: float):
	var all: Dictionary = st().stock
	var n: int = g.db.systems.size()
	# this tick's targets and capacities, worked out once
	var tg: Array = []
	var caps: Array = []
	for si in range(n):
		var c := cap(si)
		caps.append(c)
		var t := {}
		var pr0: Dictionary = g.merchant.profile(si)
		for k in pr0.produces:
			t[k] = roundf(c * TARGET_SELL)
		for k in pr0.consumes:
			t[k] = roundf(c * TARGET_BUY)
		tg.append(t)
		inv(si)
	_route_hops()
	var order: Array = g.merchant.ORDER
	# production: raw first, then what is made from it (ORDER is by tier)
	_short = {}
	for si in range(n):
		var d: Dictionary = all[str(si)]
		var pr: Dictionary = g.merchant.profile(si)
		var down := is_down(si)
		var rate: float = caps[si] * dt / PROD_T
		for k in order:
			if not pr.produces.has(k):
				continue
			var room: float = tg[si][k] - float(d[k])
			if room <= 0.0:
				continue
			if down:
				continue
			var m := minf(room, rate)
			var miss: Array = []
			for i in recipe(si, k):
				# works keep a reserve of each input for the station's own use
				var spare: float = float(d.get(i, 0.0)) - RESERVE * float(tg[si].get(i, 0.0))
				if spare < 1.0:
					miss.append(i)
				m = minf(m, spare)
			if not miss.is_empty():
				if not _short.has(si):
					_short[si] = {}
				_short[si][k] = miss
				continue
			if m <= 0.0:
				continue
			for i in recipe(si, k):
				d[i] = maxf(0.0, float(d[i]) - m)
			d[k] = float(d[k]) + m
	# consumption
	for si in range(n):
		var d: Dictionary = all[str(si)]
		for k in g.merchant.profile(si).consumes:
			var s := float(d[k])
			var t: float = tg[si][k]
			var use := minf(s, t) * dt / USE_T + maxf(0.0, s - t) * minf(1.0, dt / ABSORB_T)
			d[k] = maxf(0.0, s - use)
	# supply: each buyer below target draws from its nearest maker
	_from = {}
	var makers := {}
	for k in order:
		makers[k] = []
	for si in range(n):
		for k in g.merchant.profile(si).produces:
			makers[k].append(si)
	for si in range(n):
		var d: Dictionary = all[str(si)]
		var c: float = caps[si]
		for k in g.merchant.profile(si).consumes:
			var want: float = tg[si][k] - float(d[k])
			if want <= 0.0:
				continue
			var best := -1
			var bh := INF
			var bs := INF
			for sj in makers[k]:
				var h: float = _hops[si][sj]
				var have := float(all[str(sj)][k])
				if h == INF or h <= 0.0 or have < 1.0:
					continue
				# nearest first, but a drained maker loses to a stocked one
				var sc := h + FILL_W * (1.0 - clampf(have / maxf(1.0, tg[sj][k]), 0.0, 1.0))
				if sc < bs:
					best = sj
					bh = h
					bs = sc
			if best < 0:
				continue
			var src: Dictionary = all[str(best)]
			var m := minf(minf(want, c * dt / (FLOW_T * pow(bh, HOP_EXP))), float(src[k]))
			src[k] = float(src[k]) - m
			d[k] = float(d[k]) + m
			if not _from.has(si):
				_from[si] = {}
			_from[si][k] = best

## One line for the trade terminal.
func stock_text(si: int, k: String) -> String:
	match role(si, k):
		"sell":
			var miss := short(si, k)
			if is_down(si):
				return "stock %d, works down" % int(stock(si, k))
			if not miss.is_empty():
				return "stock %d, no %s" % [int(stock(si, k)), str(g.merchant.GOODS[miss[0]].name).to_lower()]
			return "stock %d" % int(stock(si, k))
		"buy":
			var r := room(si, k)
			if r <= 0:
				return "store full"
			if stock(si, k) < target(si, k) * 0.5 and not _hops.is_empty() and source(si, k) < 0:
				return "wants %d, no supply" % r
			return "wants %d" % r
	return ""
