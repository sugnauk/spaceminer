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
##  * Freight (8.3): a buyer below target orders lots of each good it is
##    short of, from the maker with the best price gap over open routes (gap
##    = buyer's price factor - maker's, less FREIGHT_COST a hop; blockaded
##    or closed routes carry nothing; hidden passages count PASSAGE_HOPS),
##    at most MAX_HOPS away. It orders up to its target plus what it uses
##    while a lot travels, a lot of at most LOT of its capacity once per
##    ORDER_T * hops^HOP_EXP, so far supply is thin. The lot leaves the
##    maker at once and is in transit (S.inventory.freight) for
##    transit(hops) seconds. Cut a supply line and the next link runs short;
##    open it and it recovers. Lots arrive in lumps, so an industrial buyer
##    swings around a level a little under its target.
##  * Haulers (flight/traffic.gd): a docked NPC hauler in the maker's system
##    claim()s a lot and flies it; the lot is delivered when the hauler docks
##    at the buyer (deliver()), and a hauler destroyed or raided loses it
##    (lose()). A lot no hauler carries (the systems you are not in, or no
##    hauler free) arrives on its own at its eta; a carried lot whose hauler
##    is late by LATE arrives anyway. Each lot is delivered or lost once, by
##    id, whichever level of the sim moves it, and traffic is rebuilt
##    unbound on load, so cargo is never doubled.
##  * Piracy: raid(route id, secs) puts pirates on a route; every lot that
##    crosses it while they are there loses PIRACY_LOSS of its load, so the
##    buyers downstream run short and dear.
##  * Economic contracts (8.5): cargo contracts on the trade terminal come
##    from real needs (needs_from()): a buyer of a good this station makes
##    that wants more than its stock, lots on the way and loads on contract
##    cover over NEED_T. Accepting loads the units out of the maker's store,
##    delivering puts them in the buyer's store, and a lost load is tallied
##    lost. Loads on contract count as inbound, so NPC buyers don't order
##    them twice.
##  * Faction colonies (9.5, factions/colonies.gd) order lots tagged "col":
##    they fly and can be raided like any other, but land in the colony,
##    not the station's store, and never count as the station's inbound.
##  * Supply runs (galaxy plan step 3, careers/supply_runs.gd): a load you
##    carry for a faction's front or colony is a lot too (carry()): hauler
##    PLAYER, so it never arrives without you and no NPC claims it; tagged
##    "col" (a colony) or "war" (a front's stockpile), never the station's
##    inbound. It lands when you dock (deliver()) and is lost with you.
##  * disrupt(si, secs) stops a system's makers (war damage, a test).
##  * Conservation: units move between stations and your hold, are created
##    only by extraction and salvage, turned into other goods by recipes and
##    used up only by consumption, lost to pirates or spilled when a store is
##    full on arrival (tallied in lost).
##  * Crafting materials (one economy, stage 1): careers/industry.gd buys
##    and sells them through draw() and fill(), in fractional units of the
##    good each one trades as (content.json MATERIAL_GOODS).
##
## State: S.inventory (store): {stock: {si: {good: units}}, down: {si:
## until}, freight: [{id, k, from, to, n, t0, eta, via: [route ids],
## hauler}], fid, raids: {route id: until}, lost: {good: units}}, built on
## first look.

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
const MAX_HOPS := 8.0
const RESERVE := 0.5        # works stop when an input falls to half its target
const HOP_EXP := 1.5         # supply thins with hops^HOP_EXP
const TRANSIT_T0 := 120.0   # a lot's transit: load, undock and dock
const TRANSIT_HOP := 90.0   # plus this times hops^HOP_EXP
const MIN_LOT := 0.1        # smallest lot, as a share of the buyer's target
const LOT := 0.05           # biggest lot, as a share of the buyer's capacity
const ORDER_T := 60.0      # a buyer orders a good once per ORDER_T * hops^HOP_EXP
const FREIGHT_COST := 0.05  # price factor a trader allows for each hop
const PIRACY_LOSS := 0.6    # share of a lot pirates take on a raided route
const NEED_T := 1800.0      # 8.5: a buyer contracts for what it uses over this long
const NEED_MIN := 6.0       # smallest need worth a cargo contract (units)
const SPARE_KEEP := 0.25    # a maker keeps this share of its target off contract
const LATE := 1800.0        # a carried lot this late arrives without its hauler
const USE_EMA := 600.0      # how fast a buyer's idea of its own use follows it
const CLAIM_LEFT := 60.0    # a hauler claims a lot only with this much transit left
const PASSAGE_HOPS := 2.0   # a hidden passage or corridor counts double
const STEP := 5.0           # economy tick (s of play)
const CHUNK := 60.0         # longest single sim step on catch-up
const CAP_MIN := 160.0
const CAP_MAX := 700.0
const CAP_DEFAULT := 400.0
const PLAYER := -2          # hauler id of a lot in your hold (supply runs)

var tick := 0.0
var _hops: Array = []       # [si][sj] route hops this tick (INF when cut)
var _hops_sig := PackedByteArray()
var _hops_src = null
var _short := {}            # {si: {good: [missing inputs]}} (live, not saved)
var _from := {}             # {si: {good: supplier si}} latest order
var _game = null            # the game state the live dicts below belong to
var _use := {}              # {"si:good": units used a second, smoothed} (live)
var _next := {}             # {"si:good": play time it may order again} (live)
var _near := {}             # {"si:good": hops to its latest supplier} (live)
var _via: Array = []        # [s0][v] = [previous system, route id] on the best path
var _recipes := {}          # {si: [profile, {good: [inputs]}]} cache

func _init(game):
	g = game

func store_default() -> Dictionary:
	return {"stock": {}, "down": {}, "freight": [], "fid": 1, "raids": {}, "lost": {}}

func st() -> Dictionary:
	var s: Dictionary = g.stores.section(self)
	for k in ["down", "raids", "lost"]:
		if not s.has(k) or not s[k] is Dictionary:
			s[k] = {}
	if not s.has("freight") or not s.freight is Array:
		s.freight = []
	if not s.has("fid"):
		s.fid = 1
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

## The average price multiplier while the stock moves by u units (negative:
## out of the store), after `ahead` units have already moved the same way as u.
## A trade priced with it costs the same in one go as unit by unit, and a store
## bought out and refilled passes the same prices both ways.
func factor_over(si: int, k: String, u: float, ahead := 0.0) -> float:
	if role(si, k) == "":
		return 0.0
	if absf(u) < 0.0001:
		return factor(si, k)
	var t := target(si, k)
	var a := stock(si, k) + ahead * signf(u)
	return (_factor_sum(t, a + u) - _factor_sum(t, a)) / u

## factor() summed over every stock level from 0 to s, for a target t.
func _factor_sum(t: float, s: float) -> float:
	var lo := maxf(1.0, t / pow(CEIL, 1.0 / ELASTIC))      # below this the factor stands still at its ceiling
	var hi := maxf(lo, t / pow(FLOOR, 1.0 / ELASTIC))      # above this at its floor
	var sum: float = clampf(pow(t / lo, ELASTIC), FLOOR, CEIL) * minf(s, lo)
	if s > lo:
		var e := 1.0 - ELASTIC
		sum += pow(t, ELASTIC) * (pow(minf(s, hi), e) - pow(lo, e)) / e
	return sum + FLOOR * maxf(0.0, s - hi)

## Take up to n units out of the station (you buy). Returns units taken.
func take(si: int, k: String, n: int) -> int:
	if role(si, k) != "sell" or n <= 0:
		return 0
	var d := inv(si)
	var t := mini(n, int(floorf(float(d[k]))))
	d[k] = float(d[k]) - t
	return t

## Goods carried off from the station's store, whether it sells them or buys them.
func rob(si: int, k: String, n: int):
	if role(si, k) != "":
		var d := inv(si)
		d[k] = maxf(0.0, float(d.get(k, 0.0)) - n)

## Put up to n units into the station (you sell). Returns units accepted.
func put(si: int, k: String, n: int) -> int:
	if role(si, k) != "buy" or n <= 0:
		return 0
	var d := inv(si)
	var t := mini(n, room(si, k))
	d[k] = float(d[k]) + t
	return t

## One economy: take exactly u units (may be fractional) out of a store
## (a maker's or a user's) for crafting materials you buy. All or nothing.
func draw(si: int, k: String, u: float) -> bool:
	if role(si, k) == "" or u <= 0.0 or stock(si, k) < u:
		return false
	var d := inv(si)
	d[k] = float(d[k]) - u
	return true

## Put exactly u units into a buyer's store (materials you sell). All or nothing.
func fill(si: int, k: String, u: float) -> bool:
	if role(si, k) != "buy" or u <= 0.0 or cap(si) - stock(si, k) < u:
		return false
	var d := inv(si)
	d[k] = float(d[k]) + u
	return true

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
	_check_game()
	return _short.get(si, {}).get(k, [])

## Where a buyer's supply of a good came from last tick (-1 if none).
func source(si: int, k: String) -> int:
	return int(_from.get(si, {}).get(k, -1))

## Route hops between two systems over open routes (INF when cut off).
func hops(a: int, b: int) -> float:
	if _hops.size() != g.db.systems.size():
		_route_hops()
	if a < 0 or a >= _hops.size() or b < 0 or b >= _hops.size():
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
			adj[int(r.ia)].append([int(r.ib), w, str(r.get("id", ""))])
			adj[int(r.ib)].append([int(r.ia), w, str(r.get("id", ""))])
	if _hops.size() == n and sig == _hops_sig and is_same(src, _hops_src):
		return
	_hops_sig = sig
	_hops_src = src
	_hops = []
	_via = []
	for s0 in range(n):
		var d: Array = []
		d.resize(n)
		d.fill(INF)
		d[s0] = 0.0
		var via: Array = []
		via.resize(n)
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
					via[e[0]] = [u, e[2]]
		_hops.append(d)
		_via.append(via)

## The route ids a lot crosses from a to b over open routes ([] if none).
func path_via(a: int, b: int) -> Array:
	if _hops.is_empty():
		_route_hops()
	var out: Array = []
	if a < 0 or a >= _via.size() or b < 0 or b >= _via.size():
		return out
	var v := b
	var guard := 0
	while v != a and _via[a][v] != null and guard < 64:
		out.push_front(str(_via[a][v][1]))
		v = int(_via[a][v][0])
		guard += 1
	return out if v == a else []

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

## Live order book for another game (a load or a new game): forget it.
func _check_game():
	if is_same(_game, g.S):
		return
	_game = g.S
	_use = {}
	_next = {}
	_near = {}
	_from = {}
	_short = {}

## One economy tick of dt seconds.
func sim(dt: float):
	_check_game()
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
	var used := {}              # units of each buyer's good used this tick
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
			# 8.6: worked-out deposits slow a system's mines (never below the floor)
			if k == "bulkore" and g.get("plots") != null:
				m = minf(room, rate * g.plots.yield_si(si))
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
				used["%d:%s" % [si, i]] = float(used.get("%d:%s" % [si, i], 0.0)) + m
			d[k] = float(d[k]) + m
	# consumption
	for si in range(n):
		var d: Dictionary = all[str(si)]
		for k in g.merchant.profile(si).consumes:
			var s := float(d[k])
			var t: float = tg[si][k]
			var use := minf(s, t) * dt / USE_T + maxf(0.0, s - t) * minf(1.0, dt / ABSORB_T)
			d[k] = maxf(0.0, s - use)
			var uk := "%d:%s" % [si, k]
			var rate := (float(used.get(uk, 0.0)) + minf(s, t) * dt / USE_T) / dt
			_use[uk] = lerpf(float(_use.get(uk, rate)), rate, minf(1.0, dt / USE_EMA))
	# freight: lots in transit arrive, buyers short of a good order a lot
	_arrive(caps)
	var now := float(g.S.get("play_time", 0.0))
	var inbound := {}
	for f in st().freight:
		if f.has("col") or f.has("war"):
			continue    # 9.5: bound for a faction colony or a front, not the station
		var key := "%d:%s" % [int(f.to), str(f.k)]  # same key as _use
		inbound[key] = float(inbound.get(key, 0.0)) + float(f.n)
	# 8.5: a load you carry on contract counts as on its way
	for j in _jobs():
		var key := "%d:%s" % [int(j.to), str(j.res)]
		inbound[key] = float(inbound.get(key, 0.0)) + float(j.n)
	var blocked := _embargoed(n)
	var makers := {}
	for k in order:
		makers[k] = []
	for si in range(n):
		for k in g.merchant.profile(si).produces:
			makers[k].append(si)
	for si in range(n):
		var d: Dictionary = all[str(si)]
		for k in g.merchant.profile(si).consumes:
			var uk := "%d:%s" % [si, k]
			var t: float = tg[si][k]
			# order up to target plus what it uses while the next lot travels
			var on: float = float(inbound.get(uk, 0.0))
			var lead: float = float(_use.get(uk, 0.0)) * transit(maxf(1.0, float(_near.get(uk, 1.0))))
			var want: float = t + lead - float(d[k]) - on
			if want < maxf(1.0, MIN_LOT * t) or float(d[k]) >= t:
				continue
			if now < float(_next.get(uk, -INF)):
				continue
			var fi := _want_f(t, float(d[k]))
			var best := -1
			var bh := INF
			var bs := -INF
			for sj in makers[k]:
				var h: float = _hops[si][sj]
				var have := float(all[str(sj)][k])
				if h == INF or h <= 0.0 or have < 1.0:
					continue
				if blocked.has(si * 1000 + sj):
					continue    # 9.3: an embargo between their legal owners
				# the best price gap after freight; a drained maker is dear
				var gap := fi - _want_f(tg[sj][k], have)
				if gap <= 0.0:
					continue
				var sc := gap - FREIGHT_COST * h
				if sc > bs:
					best = sj
					bh = h
					bs = sc
			if best < 0:
				if _from.has(si):
					_from[si].erase(k)
				continue
			_near[uk] = bh
			var src: Dictionary = all[str(best)]
			var m := minf(minf(want, LOT * caps[si]), floorf(float(src[k])))
			if m < 1.0:
				continue
			src[k] = float(src[k]) - m
			ship(best, si, k, m, bh)
			# one lot per ORDER_T * hops^HOP_EXP: far supply is thin
			_next[uk] = now + ORDER_T * pow(bh, HOP_EXP)
			if not _from.has(si):
				_from[si] = {}
			_from[si][k] = best

## Pairs of systems (a * 1000 + b) whose legal owners embargo each other
## (faction diplomacy, 9.3): no freight runs between them.
func _embargoed(n: int) -> Dictionary:
	var out := {}
	if g.get("diplomacy") == null or not g.S.has("galaxy"):
		return out
	var sov: Array = []
	for si in range(n):
		# the home cluster trades with everyone: no embargo reaches it
		sov.append("" if g.db.is_home(si) else g.galaxy.sovereign(si))
	var any := false
	for pk in g.diplomacy.relations():
		var ab: PackedStringArray = str(pk).split("|")
		if g.diplomacy.embargo(ab[0], ab[1]):
			any = true
	if not any:
		return out
	for a in range(n):
		for b in range(n):
			var fa := str(sov[a])
			var fb := str(sov[b])
			if fa != "" and fb != "" and fa != fb and g.diplomacy.embargo(fa, fb):
				out[a * 1000 + b] = true
	return out

## Price factor for a stock against a target (factor() without lookups).
## How badly a store wants a good, for ordering: the price factor without
## its ceiling, so a buyer run dry still outbids a maker that is only low
## (10.5: with both at the ceiling no lot moved and the maker sat on its
## stock while its buyers starved).
func _want_f(t: float, s: float) -> float:
	return maxf(FLOOR, pow(t / maxf(1.0, s), ELASTIC))

# ------------------------------------------------------- freight (8.3)

## Seconds a lot takes over h hops.
func transit(h: float) -> float:
	return TRANSIT_T0 + TRANSIT_HOP * pow(maxf(1.0, h), HOP_EXP)

## Put a lot of n units of k in transit from a to b (already taken out of
## a's stock). Returns the lot.
func ship(a: int, b: int, k: String, n: float, h := -1.0) -> Dictionary:
	var s := st()
	if h < 0.0:
		h = hops(a, b)
	var now := float(g.S.get("play_time", 0.0))
	var f := {"id": int(s.fid), "k": k, "from": a, "to": b, "n": n, "t0": now,
		"eta": now + transit(h if h != INF else 1.0), "via": path_via(a, b), "hauler": -1}
	s.fid = int(s.fid) + 1
	s.freight.append(f)
	return f

## Load n units of k at station a into your hold as a lot for b, tagged
## (supply runs: {"col": si} or {"war": faction}). Returns the lot, or {}
## when a has none to spare.
func carry(a: int, b: int, k: String, n: int, tag: Dictionary) -> Dictionary:
	var got := take(a, k, n)
	if got < 1:
		return {}
	var f := ship(a, b, k, float(got))
	f.hauler = PLAYER
	f.merge(tag)
	return f

## Every lot in transit.
func freight() -> Array:
	return st().freight

func lot(id: int) -> Dictionary:
	for f in st().freight:
		if int(f.id) == id:
			return f
	return {}

## Units of a good in transit (conservation checks).
func in_transit(k: String) -> float:
	var n := 0.0
	for f in st().freight:
		if str(f.k) == k:
			n += float(f.n)
	return n

## Units of a good on its way to a station.
func inbound(si: int, k: String) -> float:
	var n := 0.0
	for f in st().freight:
		if int(f.to) == si and str(f.k) == k and not f.has("col") and not f.has("war"):
			n += float(f.n)
	return n

## A docked hauler in system a takes the oldest lot leaving a that no other
## hauler carries (to b only, when b >= 0). Returns the lot or {}.
func claim(a: int, hauler_id: int, b := -1) -> Dictionary:
	var now := float(g.S.get("play_time", 0.0))
	for f in st().freight:
		if int(f.from) != a or int(f.hauler) != -1 or (b >= 0 and int(f.to) != b):
			continue
		if float(f.eta) - now < CLAIM_LEFT:
			continue
		f.hauler = hauler_id
		return f
	return {}

## Traffic was rebuilt: no lot has a hauler any more.
func unbind_all():
	for f in st().freight:
		if int(f.hauler) != PLAYER:
			f.hauler = -1

## Pirates on a route for secs of play time.
func raid(route_id: String, secs: float):
	st().raids[route_id] = float(g.S.get("play_time", 0.0)) + secs

func end_raid(route_id: String):
	st().raids.erase(route_id)

func raided(route_id: String) -> bool:
	var u = st().raids.get(route_id, null)
	if u == null:
		return false
	if float(g.S.get("play_time", 0.0)) >= float(u):
		st().raids.erase(route_id)
		return false
	return true

## A lot reaches its buyer now (its hauler docked). Pirates on a route it
## crossed take their share; a full store spills the rest. Returns units
## delivered (0 when the lot was already delivered or lost).
func deliver(id: int) -> float:
	var s := st()
	for i in range(s.freight.size()):
		var f: Dictionary = s.freight[i]
		if int(f.id) != id:
			continue
		s.freight.remove_at(i)
		return _land(f, cap(int(f.to)))
	return 0.0

func _land(f: Dictionary, c: float) -> float:
	var n := float(f.n)
	# pirates take their share of NPC lots; you fight for your own
	for rid in (f.get("via", []) if int(f.get("hauler", -1)) != PLAYER else []):
		if raided(str(rid)):
			_tally(str(f.k), n * PIRACY_LOSS)
			n *= 1.0 - PIRACY_LOSS
	# 9.5: a lot for a faction colony builds the colony, not the station store
	if f.has("col"):
		var used: float = g.colonies.receive(f, n) if g.get("colonies") != null else 0.0
		_tally(str(f.k), n - used)
		return used
	# step 3: war goods you carried build the front's stockpile
	if f.has("war"):
		var wused: float = g.sruns.receive(f, n) if g.get("sruns") != null else 0.0
		_tally(str(f.k), n - wused)
		return wused
	var d := inv(int(f.to))
	if role(int(f.to), str(f.k)) != "buy":
		_tally(str(f.k), n)
		return 0.0
	var put_n := minf(n, maxf(0.0, c - float(d[f.k])))
	_tally(str(f.k), n - put_n)
	d[f.k] = float(d[f.k]) + put_n
	return put_n

## A lot is gone (its hauler destroyed or raided). Returns units lost.
func lose(id: int) -> float:
	var s := st()
	for i in range(s.freight.size()):
		if int(s.freight[i].id) == id:
			var f: Dictionary = s.freight[i]
			s.freight.remove_at(i)
			_tally(str(f.k), float(f.n))
			return float(f.n)
	return 0.0

func _tally(k: String, n: float):
	if n > 0.0:
		st().lost[k] = float(st().lost.get(k, 0.0)) + n

## Lots due arrive: any no hauler carries, and carried ones LATE overdue.
func _arrive(caps: Array):
	var s := st()
	var now := float(g.S.get("play_time", 0.0))
	var keep: Array = []
	var due: Array = []
	for f in s.freight:
		if int(f.hauler) == PLAYER:
			keep.append(f)    # in your hold: it lands when you dock
			continue
		var late := float(f.eta) + (LATE if int(f.hauler) >= 0 else 0.0)
		if now >= late:
			due.append(f)
		else:
			keep.append(f)
	if due.is_empty():
		return
	s.freight = keep
	for f in due:
		if int(f.hauler) >= 0 and g.get("traffic") != null and g.traffic.has_method("freight_gone"):
			g.traffic.freight_gone(int(f.hauler), int(f.id))
		_land(f, float(caps[int(f.to)]) if int(f.to) < caps.size() else cap(int(f.to)))

# ------------------------------------------------ economic contracts (8.5)

## Your accepted cargo contracts that carry real market goods.
func _jobs() -> Array:
	if g.get("merchant") == null:
		return []
	return (g.merchant.st().get("jobs", []) as Array).filter(func(j): return j.get("econ", false))

## Units of a good on its way to a station in your hold, on contract.
func contracted(si: int, k: String) -> float:
	var n := 0.0
	for j in _jobs():
		if int(j.to) == si and str(j.res) == k:
			n += float(j.n)
	return n

## Units a buyer wants delivered: its target plus what it will use over
## NEED_T, less its stock, the lots on their way and the loads on contract.
## A buyer whose supply is cut wants the most.
func need(si: int, k: String) -> float:
	if role(si, k) != "buy":
		return 0.0
	var t := target(si, k)
	var use: float = float(_use.get("%d:%s" % [si, k], t / USE_T))
	return maxf(0.0, t + use * NEED_T - stock(si, k) - inbound(si, k) - contracted(si, k))

## Units a maker can spare for a contract: its stock over SPARE_KEEP of
## its target (the rest stays for its own buyers).
func spare(si: int, k: String) -> float:
	if role(si, k) != "sell":
		return 0.0
	return maxf(0.0, stock(si, k) - SPARE_KEEP * target(si, k))

## The real needs a station's makers can fill, most urgent first: every
## buyer of a good this station makes, in one of `dests`, reachable over
## open routes, that wants at least NEED_MIN units. Each is {to, k, n (the
## units wanted, at most the spare), hops, factor (the buyer's price factor,
## its urgency), cut (true when no lot is coming)}.
func needs_from(a: int, dests: Array) -> Array:
	var out: Array = []
	if a < 0 or a >= g.db.systems.size():
		return out
	if _hops.is_empty():
		_route_hops()
	for k in g.merchant.profile(a).produces:
		var sp := spare(a, k)
		if sp < NEED_MIN:
			continue
		for b in dests:
			if int(b) == a or role(int(b), k) != "buy":
				continue
			var h := hops(a, int(b))
			if h == INF or h > MAX_HOPS:
				continue
			var want := need(int(b), k)
			if want < NEED_MIN:
				continue
			out.append({"to": int(b), "k": k, "n": floorf(minf(want, sp)), "hops": h,
				"factor": factor(int(b), k), "cut": inbound(int(b), k) < 1.0 and stock(int(b), k) < target(int(b), k)})
	out.sort_custom(func(x, y): return float(x.factor) - FREIGHT_COST * float(x.hops) > float(y.factor) - FREIGHT_COST * float(y.hops))
	return out

## Whether a posted contract's need is still there (its buyer's store is
## not yet full to target).
func still_needed(o: Dictionary) -> bool:
	var to := int(o.to)
	var k := str(o.res)
	return role(to, k) == "buy" and stock(to, k) + inbound(to, k) + contracted(to, k) < target(to, k) + float(_use.get("%d:%s" % [to, k], target(to, k) / USE_T)) * NEED_T

## One line on the need behind a contract, for the board.
func need_text(to: int, k: String) -> String:
	if role(to, k) != "buy":
		return ""
	var nm: String = str(g.merchant.GOODS[k].name).to_lower() if g.merchant.GOODS.has(k) else k
	var pct := int(roundf(100.0 * stock(to, k) / maxf(1.0, target(to, k))))
	var why := "its store of %s is at %d%%" % [nm, pct] if pct < 90 else "it gets through its %s fast and wants a reserve" % nm
	if inbound(to, k) < 1.0 and stock(to, k) < target(to, k) * 0.5:
		why += " and no supply is coming"
	elif inbound(to, k) >= 1.0:
		why += ", %d on the way" % int(inbound(to, k))
	var c := cause(to, k)
	return "%s needs it: %s.%s" % [g.universe.station_name(to), why, ("  Why: %s." % c) if c != "" else ""]

## Unload a contract into the buyer's store (you deliver it); what will
## not fit spills. Returns the units the store took.
func unload_contract(si: int, k: String, n: int) -> int:
	var got := put(si, k, n)
	_tally(k, float(n - got))
	return got

## A contract load lost (your ship, a failed run).
func lose_contract(k: String, n: int):
	_tally(k, float(n))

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
			var on := inbound(si, k)
			if on >= 1.0:
				return "wants %d, %d on the way" % [r, int(on)]
			if stock(si, k) < target(si, k) * 0.5 and not _hops.is_empty() and source(si, k) < 0:
				return "wants %d, no supply" % r
			return "wants %d" % r
	return ""

# ------------------------------------------------- the why (plan step 5)

## Why a station is short of a good, in a few words for the trade terminal
## and cargo runs ("" when it isn't short or nothing in the galaxy explains
## it). Reads the live sim: a siege that stopped the works, a maker out of
## an input, a blockade, a raid or an embargo on the way from the nearest
## maker, or that maker's own trouble. depth stops input chains looping.
func cause(si: int, k: String, depth := 0) -> String:
	if depth > 1 or si < 0 or si >= g.db.systems.size():
		return ""
	match role(si, k):
		"sell":
			if is_down(si):
				var sg := _siege_at(si)
				return ("works stopped: %s" % sg) if sg != "" else "works stopped"
			var miss := short(si, k)
			if miss.is_empty():
				return ""
			var why := cause(si, str(miss[0]), depth + 1)
			return "out of %s%s" % [_gname(str(miss[0])), (": " + why) if why != "" else ""]
		"buy":
			if stock(si, k) >= target(si, k) * 0.5:
				return ""
			return _supply_cause(si, k, depth)
	return ""

func _gname(k: String) -> String:
	return str(g.merchant.GOODS[k].name).to_lower() if g.merchant.GOODS.has(k) else k

## "the Vharr are besieging Ironwake" ("" when no siege is on there).
func _siege_at(si: int) -> String:
	if g.get("conflicts") == null:
		return ""
	for e in g.conflicts.at(si):
		if str(e.kind) in ["siege", "liberation"] and str(e.phase) == "on" and int(e.si) == si:
			return "the %s are %s %s" % [g.conflicts.who(str(e.by)), "liberating" if str(e.kind) == "liberation" else "besieging", g.conflicts.sname(si)]
	return ""

## Why a buyer's supply of k is thin: walk every route (open or not) out
## to the nearest maker and report the first thing in the way.
func _supply_cause(si: int, k: String, depth: int) -> String:
	if g.get("routes") == null:
		return ""
	var adj := {}
	for r in g.routes.all():
		for pr in [[int(r.ia), int(r.ib)], [int(r.ib), int(r.ia)]]:
			if not adj.has(pr[0]):
				adj[pr[0]] = []
			adj[pr[0]].append([pr[1], r])
	# breadth first: the nearest maker and the routes that lead there
	var back := {si: null}
	var q: Array = [si]
	var maker := -1
	while not q.is_empty() and maker < 0:
		var u: int = q.pop_front()
		for e in adj.get(u, []):
			var v := int(e[0])
			if back.has(v):
				continue
			back[v] = [u, e[1]]
			if role(v, k) == "sell":
				maker = v
				break
			q.append(v)
	if maker < 0:
		return "no maker within reach"
	var path: Array = []
	var v := maker
	while back[v] != null:
		path.push_front(back[v][1])
		v = int(back[v][0])
	var cf = g.get("conflicts")
	for r in path:
		var e: Dictionary = cf.on_route(str(r.id)) if cf != null else {}
		var st_r: String = g.routes.status(r)
		if st_r == "blockaded":
			var by: String = cf.who(str(e.by)) if not e.is_empty() else "a"
			return "%s blockade on the %s route" % [by, cf.rname(r) if cf != null else g.routes.route_name(r)]
		if not e.is_empty() and str(e.kind) == "raid":
			return "%s raiding the %s route" % [cf.who(str(e.by)), cf.rname(r)]
		if st_r == "closed":
			return "the %s route is closed" % (cf.rname(r) if cf != null else g.routes.route_name(r))
	if g.get("diplomacy") != null and not g.db.is_home(si) and not g.db.is_home(maker):
		var a: String = g.galaxy.sovereign(si)
		var b: String = g.galaxy.sovereign(maker)
		if a != "" and b != "" and a != b and g.diplomacy.embargo(a, b):
			var fa: String = g.factions.def(a).get("short", a)
			var fb: String = g.factions.def(b).get("short", b)
			if g.gsim.at_war(a, b):
				return "no freight from %s: the %s and the %s are at war" % [str(g.db.systems[maker].name), fa, fb]
			return "the %s and the %s embargo each other's freight" % [fa, fb]
	var up := cause(maker, k, depth + 1)
	if up != "":
		return "%s %s" % [str(g.db.systems[maker].name), up]
	return ""
