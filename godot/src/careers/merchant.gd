extends RefCounted
## Merchant career (rework milestone 5): commodity trading between stations.
##
##  * Commodities: twelve legal goods in three tiers (task 8.1, content.json
##    COMMODITIES), separate from ore. Every station produces some (it sells
##    them cheap) and consumes others (it buys them dear): its identity's
##    exports and imports plus its economy's raw and processed goods.
##  * Prices come from real stock (careers/market.gd): buying drains a
##    station's stock and raises its price, selling fills its store and
##    lowers its price; both drift back over about fifteen minutes. Station
##    events (shortages, gluts) push prices further.
##  * You only know a station's prices from your last visit: the trade
##    terminal shows how old each reading is. Data older than 30 minutes is
##    marked stale.
##  * Freight hold: your ship's cargo rating in units of freight, separate
##    from the ore hold. Bigger hulls carry more.
##  * Cargo contracts: haul a load from this station to another one. Twists:
##    rush (a timer, pays more), fragile (hull damage cuts the pay), ambush
##    (raiders wait at the drop) and hidden (the load is laced with
##    contraband: pays best, and a scan will find it).
##  * Cargo insurance: 6% of the hold's value; if you die, 80% is refunded.
##  * Warehouses: store freight at any station (500 units each).
##  * Automated routes are the freighter routes in trade.gd.
##  * v0.47 trading through risk, not spreadsheets: stations in lawless and
##    frontier space pay a risk premium (RISK_PREMIUM) and safe core
##    stations pay less, so the best margins run through hostile space.
##    Carrying freight out there draws pirate interdictions. Raided convoys
##    and blockades cause sharp shortages (EVENTS "raided" and "siege") you
##    can rush to fill. Two new cargo twists: blockade (the drop is in
##    contested space and raiders wait in force) and smuggle (the whole load
##    is contraband: get it past the scans or lose the job).
##  * Task 8.5: cargo contracts come from real needs (market.gd
##    needs_from()): a buyer short of a good this station makes. The load
##    comes out of this station's store and goes into the buyer's, pay
##    rises with the buyer's price (its urgency), and a run whose buyer has
##    filled up is withdrawn from the board. Fewer needs, fewer runs.
##  * Task 6.5: smuggling runs come only from smuggler contacts
##    (smuggling.gd), priced by the customs on the route. Cargo insurance is
##    refused while contraband is aboard and voided when a scan finds some.
##
## State: S.merchant (store).

var g
var store_key := "merchant"

## Trade goods from content.json COMMODITIES (task 8.1): {key: {name,
## price, cat}}, in the trade terminal's order.
var GOODS := {}
var ORDER: Array = []
const STALE := 1800.0
const INSURE_RATE := 0.06
const INSURE_REFUND := 0.8
const OFFERS := 4
const NEED_LOAD_MIN := 6.0        # 8.5: smallest load a need is posted for
## v0.48 difficulty tiers (tiers.gd, 0 Easy .. 4 Elite): a cargo run's tier
## is how dangerous its twist is, one higher into outer space. Ambush and
## blockade drops send one more raider pack for each tier above Hard.
const Tiers := preload("res://src/careers/tiers.gd")
const Special := preload("res://src/careers/special_cargo.gd")   # hot, live, core
const TWIST_TIER := {"": 0, "rush": 1, "fragile": 1, "ambush": 2, "hidden": 2, "blockade": 3, "smuggle": 3, "hot": 1, "live": 1, "core": 1}
## Smuggling runs come from contacts (smuggling.gd, task 6.5), not the open board.
const TWISTS := ["", "", "rush", "fragile", "ambush", "hidden", "blockade"]
const TWIST_PAY := {"": 1.0, "rush": 1.5, "fragile": 1.25, "ambush": 1.4, "hidden": 1.7, "blockade": 2.1, "smuggle": 2.4, "hot": 1.6, "live": 1.5, "core": 1.55}
const TWIST_TEXT := {"": "", "rush": "RUSH: deliver within the time limit", "fragile": "FRAGILE: hull damage cuts the pay",
	"ambush": "Reports of raiders near the drop", "hidden": "No questions asked: don't get scanned",
	"blockade": "BLOCKADE: the drop is under siege, raiders wait in force", "smuggle": "SMUGGLING: the whole load is contraband. Scanned means lost",
	"hot": Special.KINDS.hot.text, "live": Special.KINDS.live.text, "core": Special.KINDS.core.text}
## v0.47 risk premium on what stations pay, by the system's security.
const RISK_PREMIUM := {"core": 0.9, "frontier": 1.2, "outer": 1.5}
const SMUGGLE_GOODS := ["starsalt", "driftmoss", "burnrush"]
## Pirates interdict freight haulers outside core space: average seconds
## between attempts while your hold is full, and the shortest gap.
const INTERDICT_EVERY := {"frontier": 300.0, "outer": 150.0}
const INTERDICT_GAP := 120.0
const RUSH_TIME := 480.0          # v0.68: 8 minutes (stations sit further out)
const HAUL_MIN := 2.0             # minutes to load and dock, before the jumps (v0.68: 1.5 before the bigger stations)
const HAUL_HOP := 2.0             # minutes per jump
const EVENTS := {"shortage": 1.6, "glut": 0.6, "strike": 1.35, "festival": 1.25, "raided": 2.0, "siege": 2.2, "wanted": 1.9}
const EVENT_NAMES := {"raided": "Convoy raided", "siege": "Under siege", "wanted": "Wanted now"}

var rng := RandomNumberGenerator.new()
var market_cache := {}            # si -> {produces: [], consumes: []}
var tick := 0.0
var docked_si := -1
var interdict_cd := 60.0

func _init(game):
	g = game
	rng.seed = 2468
	for c in g.db.data.get("COMMODITIES", []):
		GOODS[str(c.key)] = {"name": str(c.name), "price": float(c.base), "cat": str(c.cat)}
		ORDER.append(str(c.key))

func connect_bus():
	g.bus.ship_destroyed.connect(_on_destroyed)
	g.bus.scanned.connect(_on_scanned)

# ------------------------------------------------------------------ store

func store_default() -> Dictionary:
	return {"hold": {}, "paid": {}, "seen": {}, "events": {}, "offers": {}, "jobs": [],
		"insured": 0.0, "next_id": 1, "profit": 0.0, "delivered": 0, "event_t": 120.0}

func store_migrate(s: Dictionary, _from_version: int):
	# task 8.1: station stock moved to S.inventory (market.gd)
	if s.has("merchant") and s.merchant is Dictionary:
		s.merchant.erase("markets")

func st() -> Dictionary:
	return g.stores.section(self)

# ---------------------------------------------------------------- markets

## What a system's station produces and consumes: its identity's exports
## and imports (task 5.1) plus its economy's extra goods (task 8.1), else
## seeded.
func profile(si: int) -> Dictionary:
	if market_cache.has(si):
		return market_cache[si]
	var r := RandomNumberGenerator.new()
	r.seed = si * 7717 + 31
	var pool: Array = ORDER.duplicate()
	for i in range(pool.size() - 1, 0, -1):
		var j := r.randi_range(0, i)
		var t = pool[i]
		pool[i] = pool[j]
		pool[j] = t
	var noise := {}
	for k in ORDER:
		noise[k] = r.randf_range(0.9, 1.1)
	var p := {"produces": pool.slice(0, 4), "consumes": pool.slice(4, 8), "noise": noise}
	# task 5.1: an atlas system's identity names its exports and imports
	var idn: Dictionary = g.galaxy.identity(si) if g.get("galaxy") != null else {}
	if idn.has("exports"):
		p.produces = (idn.exports as Array).duplicate()
		p.consumes = (idn.imports as Array).duplicate()
		# task 8.1: its economy trades the raw and processed goods too
		var et: Dictionary = g.db.data.get("ECONOMY_TRADE", {}).get(str(idn.get("economy", "")), {})
		for k in et.get("sells", []):
			if not p.produces.has(k) and not p.consumes.has(k):
				p.produces.append(str(k))
		for k in et.get("buys", []):
			if not p.produces.has(k) and not p.consumes.has(k):
				p.consumes.append(str(k))
	market_cache[si] = p
	return p

func event_mult(si: int, k: String) -> float:
	var e: Dictionary = st().events.get(str(si), {})
	if e.is_empty() or str(e.res) != k:
		return 1.0
	return float(EVENTS.get(str(e.kind), 1.0))

## Price the station sells to you at (0 = it does not sell this).
## f: price it at this stock factor instead of the store's own (market.factor_over()).
func buy_price(si: int, k: String, f := -1.0) -> float:
	var pr := profile(si)
	if not pr.produces.has(k):
		return 0.0
	return roundf(float(GOODS[k].price) * 0.75 * float(pr.noise[k]) * (f if f >= 0.0 else g.market.factor(si, k)) * event_mult(si, k) * 10.0) / 10.0

## Price the station pays you (0 = it does not buy this).
func sell_price(si: int, k: String, f := -1.0) -> float:
	var pr := profile(si)
	if not pr.consumes.has(k):
		return 0.0
	var om: float = g.orgs.sell_mult(si, "sell") if g.get("orgs") != null else 1.0
	return roundf(float(GOODS[k].price) * 1.3 * float(pr.noise[k]) * (f if f >= 0.0 else g.market.factor(si, k)) * event_mult(si, k) * risk_premium(si) * om * g.runs.sell_mult(si) * 10.0) / 10.0

## What danger adds to a station's buying price (v0.47).
func risk_premium(si: int) -> float:
	return float(RISK_PREMIUM.get(g.universe.security(si), 1.0))

# ------------------------------------------------------------------ docking

func docked() -> bool:
	if g.dens.aboard() != "":
		return true
	return g.universe.has_station(int(g.S.current)) and g.fuel.at_station()

func here_si() -> int:
	return g.db.system_of(int(g.S.current))

## Record what you can see at the station you are docked at.
## src: where the reading came from ("visit", or a broker, galaxy 7.3).
func observe(si: int, src := "visit"):
	var prices := {}
	for k in ORDER:
		prices[k] = [buy_price(si, k), sell_price(si, k)]
	var rd := {"t": float(g.S.play_time), "prices": prices}
	if src != "visit":
		rd["src"] = src
	st().seen[str(si)] = rd

## Last known prices at a station: {t, age, stale, prices} or {}.
func known(si: int) -> Dictionary:
	var s: Dictionary = st().seen.get(str(si), {})
	if s.is_empty():
		return {}
	var age := float(g.S.play_time) - float(s.t)
	return {"t": s.t, "age": age, "stale": age > STALE, "prices": s.prices, "src": str(s.get("src", "visit"))}

# -------------------------------------------------------------- freight hold

func hold_cap() -> int:
	return int(g.ship.st.get("cap", 40))

func used() -> int:
	var n := 0
	for k in st().hold:
		n += int(st().hold[k])
	for j in st().jobs:
		if str(j.get("twist", "")) != "smuggle":
			n += int(j.n)      # a smuggled load rides in the contraband holds
	return n

func room() -> int:
	return maxi(0, hold_cap() - used())

func buy(k: String, n: int) -> int:
	if not docked():
		return 0
	var si := here_si()
	var p := buy_price(si, k)
	if p <= 0.0:
		return 0
	var got := 0
	var spent := 0.0
	while got < n and room() > 0 and float(g.S.credits) >= buy_price(si, k):
		var u := buy_price(si, k)
		if g.market.take(si, k, 1) < 1:
			break       # sold out
		g.S.credits = float(g.S.credits) - u
		spent += u
		st().hold[k] = int(st().hold.get(k, 0)) + 1
		got += 1
	if got > 0:
		st().paid[k] = float(st().paid.get(k, 0.0)) + spent
		observe(si)
	return got

func sell(k: String, n: int) -> float:
	if not docked():
		return 0.0
	var si := here_si()
	if sell_price(si, k) <= 0.0:
		return 0.0
	var have := int(st().hold.get(k, 0))
	n = mini(mini(n, have), g.market.room(si, k))
	if n <= 0:
		if have > 0 and not g.smoke:
			g.notify("%s's store of %s is full" % [g.universe.station_name(si), goods_name(k)], Color("#ff8a4a"))
		return 0.0
	var got := 0.0
	for i in range(n):
		got += sell_price(si, k)
		g.market.put(si, k, 1)
	var avg := float(st().paid.get(k, 0.0)) / maxf(1.0, float(have))
	st().paid[k] = maxf(0.0, float(st().paid.get(k, 0.0)) - avg * n)
	st().hold[k] = have - n
	if int(st().hold[k]) <= 0:
		st().hold.erase(k)
		st().paid.erase(k)
	g.earn(got)
	st().profit = float(st().profit) + got - avg * n
	g.bus.emit_event("cargo_sold", {"wi": int(g.S.current), "station": str(si), "res": k, "amount": n, "credits": got, "illegal": false, "profit": got - avg * n})
	observe(si)
	return got

func hold_value() -> float:
	var v := 0.0
	for k in st().hold:
		v += float(GOODS[k].price) * int(st().hold[k])
	return v

## Value of the freight you're hauling: the hold plus contract loads.
func freight_value() -> float:
	var v := hold_value()
	for j in st().jobs:
		if GOODS.has(str(j.res)):
			v += float(GOODS[j.res].price) * int(j.n)
	return v

## v0.47 shortages from raids and sieges: a station that needs one of its
## goods badly, for a while. Called by convoy and escort failures, trade
## route raids and now and then by the event timer in contested space.
func raid_shortage(si: int, kind := "raided") -> Dictionary:
	if si < 0 or si >= g.db.systems.size():
		return {}
	var pr := profile(si)
	var k: String = pr.consumes[rng.randi() % pr.consumes.size()]
	var e := {"kind": kind, "res": k, "until": float(g.S.play_time) + rng.randf_range(480.0, 780.0)}
	st().events[str(si)] = e
	if not g.smoke:
		g.notify("%s: %s pays %d%% over for %s. Get there first" % [str(EVENT_NAMES.get(kind, kind)), g.universe.station_name(si), roundi((float(EVENTS[kind]) - 1.0) * 100.0), goods_name(k)], Color("#ffe08a"))
	return e

## Pirates go for haulers outside core space (v0.47).
func step_interdict(dt: float):
	interdict_cd -= dt
	if interdict_cd > 0.0 or docked() or g.get("pilot") == null:
		return
	if g.law.in_prison() or g.scenes.in_mode():
		return
	# task 6.3: pirates go for you where nobody guards you
	var sec: String = g.authority.danger_key_of_planet(int(g.S.current)) if g.get("authority") != null else g.universe.security_of_planet(int(g.S.current))
	if not INTERDICT_EVERY.has(sec) or freight_value() < 400.0:
		return
	var every: float = float(INTERDICT_EVERY[sec]) / clampf(freight_value() / 4000.0, 0.5, 2.0)
	if rng.randf() < dt / every:
		interdict_cd = INTERDICT_GAP
		g.travel_events.freight_ambush()      # a captain and a snare ship (flight/ambush.gd)

## Insure what is in the hold right now.
func insure() -> bool:
	var v := hold_value()
	var fee := roundf(v * INSURE_RATE)
	if v <= 0.0 or float(g.S.credits) < fee:
		return false
	var why := insure_lock()
	if why != "":
		g.notify(why, Color("#ff8a4a"))
		return false
	g.S.credits = float(g.S.credits) - fee
	st().insured = v
	g.notify("Cargo insured for ₢%s" % g.fmt(v), Color("#8fe07a"))
	return true

## Why the underwriters won't cover you now ("" when they will): task 6.5,
## no policy while contraband is aboard.
func insure_lock() -> String:
	if g.get("contraband") != null and g.contraband.total() > 0:
		return "Underwriters won't cover a ship carrying contraband"
	return ""

# ---------------------------------------------------------------- contracts

## Systems a run from si can go to: open, reachable and close by
## (galaxy.LOCAL). si < 0: every open system you can reach.
func destinations(si: int) -> Array:
	var out: Array = []
	for s2 in (g.galaxy.local(si) if si >= 0 else range(g.db.systems.size())):
		if s2 != si and g.progress.system_open(s2) and g.galaxy.reachable(s2, si):
			out.append(s2)
	return out

func offers(si: int) -> Array:
	var o: Dictionary = st().offers
	# task 8.5: a run whose buyer has filled up since is withdrawn
	if o.has(str(si)) and g.get("market") != null:
		var local: Dictionary = g.galaxy.local(si)
		for x in (o[str(si)] as Array).duplicate():
			if not local.has(int(x.to)):
				o[str(si)].erase(x)    # old saves kept far ones
			elif x.get("econ", false) and not g.market.still_needed(x):
				o[str(si)].erase(x)
			elif x.has("sup") and g.get("sruns") != null and not g.sruns.live(x):
				o[str(si)].erase(x)    # step 3: the front or colony no longer needs it
	if not o.has(str(si)) or o[str(si)].is_empty():
		o[str(si)] = []
		# task 8.5: every run answers a real need: a buyer of a good this
		# station makes that is running short (market.needs_from()), the
		# most urgent first, at most two to one drop
		var per := {}
		for nd in needs_from(si):
			if o[str(si)].size() >= OFFERS:
				break
			if int(per.get(int(nd.to), 0)) >= 2:
				continue
			var off := make_offer(si, int(nd.to), str(nd.k), int(nd.n))
			if off.is_empty():
				continue
			per[int(nd.to)] = int(per.get(int(nd.to), 0)) + 1
			o[str(si)].append(off)
		# step 3: faction war-supply and colony-supply runs (supply_runs.gd)
		if g.get("sruns") != null:
			o[str(si)].append_array(g.sruns.offers_from(si))
		# the system's signature run (galaxy/landmarks.gd, task 5.2)
		var sig: Dictionary = g.landmarks.sig_haul(si) if g.get("landmarks") != null else {}
		if not sig.is_empty():
			o[str(si)].append(sig)
	# task 6.5: a smuggler contact you have met posts runs here
	if g.get("smuggling") != null and o[str(si)].filter(func(x): return x.has("contact") and not x.has("drop")).is_empty():
		o[str(si)].append_array(g.smuggling.runs_for(si))
	# loads to hand over in empty space (dead_drop.gd)
	if docked() and si == here_si() and not o[str(si)].any(func(x): return x.has("drop")):
		o[str(si)].append_array(g.drops.offers_for(si))
	# task 6.6: who posted each run, its pay by their view of you
	if g.get("orgs") != null:
		g.orgs.tag_offers(o[str(si)], si)
	return o[str(si)]

## Real needs this station can fill for the drops you can reach (8.5).
func needs_from(si: int) -> Array:
	if g.get("market") == null:
		return []
	return g.market.needs_from(si, destinations(si))

## A cargo run of k from from_si to to_si for a need of up to `want`
## units (task 8.5). With no good given (dev tools), a good the drop buys
## and the origin makes, else any. {} when the need is too small to haul.
func make_offer(from_si: int, to_si: int, k := "", want := -1) -> Dictionary:
	var econ := k != ""
	if k == "":
		var both: Array = profile(from_si).produces.filter(func(x): return profile(to_si).consumes.has(x))
		k = str(both[rng.randi() % both.size()]) if not both.is_empty() else str(ORDER[rng.randi() % ORDER.size()])
	# loads fit the hold you fly and the need; the run is priced by
	# payscale.gd at the rank of that ship (HAUL_MIN + HAUL_HOP minutes a
	# jump), plus the load at the buyer's price factor (its urgency)
	var n := rng.randi_range(8, maxi(30, int(hold_cap() * 0.6)))
	if want >= 0:
		n = mini(want, maxi(int(NEED_LOAD_MIN), int(hold_cap() * 0.8)))
		if n < int(NEED_LOAD_MIN):
			return {}
	var urgency: float = g.market.factor(to_si, k) if econ and g.get("market") != null else 1.0
	var hops: int = maxi(1, g.jobs.jumps(g.universe.station_planet(from_si), g.universe.station_planet(to_si)))
	# v0.60: the drop's danger (universe.mission_band) decides which twists
	# a run can have, so the tier matches the place
	var band: Vector2i = g.universe.mission_band(to_si)
	var outer := 1 if g.universe.security(to_si) == "outer" else 0
	var fit_tw: Array = TWISTS.filter(func(x): return int(TWIST_TIER[x]) + outer >= band.x and int(TWIST_TIER[x]) + outer <= band.y)
	var pool: Array = fit_tw if not fit_tw.is_empty() else TWISTS
	var tw: String = pool[rng.randi() % pool.size()]
	# a blockade twist needs a real blockade or siege at the drop
	# (galaxy/conflicts.gd); smuggling a lawful one
	if tw == "blockade" and not real_blockade(to_si):
		tw = "ambush"
	if tw == "smuggle":
		if not g.universe.lawful(to_si):
			tw = "hidden"
		else:
			k = SMUGGLE_GOODS[rng.randi() % SMUGGLE_GOODS.size()]
			n = rng.randi_range(6, 16)
	if econ and tw in ["", "rush", "fragile"]:
		var sp: String = g.special.roll(k, rng)       # a load that needs looking after
		if sp != "" and int(TWIST_TIER[sp]) + outer <= maxi(1, band.y):
			tw = sp
	var run: float = g.pay.rate(g.pay.flying_rank()) * (HAUL_MIN + HAUL_HOP * hops)
	var unit: float = float(GOODS[k].price) if GOODS.has(k) else float(g.contraband.GOODS[k].price) * 0.25
	var pay: float = g.pay.tidy((run + n * unit * 0.35 * maxf(1.0, urgency)) * float(TWIST_PAY[tw]))
	var id := int(st().next_id)
	st().next_id = id + 1
	var tier := clampi(Tiers.clamp_idx(int(TWIST_TIER[tw]) + outer), band.x, band.y)
	var o := {"id": id, "from": from_si, "to": to_si, "res": k, "n": n, "pay": pay, "twist": tw, "hops": hops, "tier": tier}
	if econ and tw != "smuggle":
		o.econ = true
	return o

## A live blockade or siege touching system si (conflicts.gd), so a cargo
## run's blockade twist is never invented.
func real_blockade(si: int) -> bool:
	if g.get("conflicts") == null:
		return false
	for e in g.conflicts.at(si):
		if str(e.kind) in ["blockade", "siege", "liberation"]:
			return true
	return false

## Whether a run carries real market goods: loaded out of the origin's
## store and unloaded into the drop's (8.5). Signature runs do when their
## origin makes the goods and their drop buys them.
func is_econ(o: Dictionary) -> bool:
	return o.get("econ", false) and str(o.get("twist", "")) != "smuggle" and GOODS.has(str(o.res))

## The need behind a run, one line for the board ("" for none).
func need_text(o: Dictionary) -> String:
	if o.has("sup") and g.get("sruns") != null:
		return g.sruns.text(o)
	if not is_econ(o) or g.get("market") == null:
		return ""
	return g.market.need_text(int(o.to), str(o.res))

## A run's tier, 0-4 (old saves work it out from the twist).
func tier_of(j: Dictionary) -> int:
	if j.has("tier"):
		return Tiers.clamp_idx(int(j.tier))
	return Tiers.clamp_idx(int(TWIST_TIER.get(str(j.get("twist", "")), 0)) + (1 if g.universe.security(int(j.to)) == "outer" else 0))

## Why you can't take this run yet ("" when you can): the ship it expects.
func lock_text(j: Dictionary) -> String:
	return Tiers.ship_lock(tier_of(j), g.pay.flying_rank())

func accept(id: int) -> bool:
	if not docked():
		return false
	var si := here_si()
	var list: Array = offers(si)
	for o in list:
		if int(o.id) == id:
			var why := lock_text(o)
			if why != "":
				g.notify(why, Color("#ff8a4a"))
				return false
			if str(o.twist) == "smuggle":
				if smuggle_room() < int(o.n):
					g.notify("Nowhere to stow %d units of contraband" % int(o.n), Color("#ff8a4a"))
					return false
			elif room() < int(o.n):
				g.notify("Not enough room in your freight hold", Color("#ff8a4a"))
				return false
			# task 8.5: the load comes out of this station's store
			if is_econ(o):
				if g.market.stock(si, str(o.res)) < NEED_LOAD_MIN:
					list.erase(o)
					g.notify("%s has sold out of %s" % [g.universe.station_name(si), goods_name(str(o.res))], Color("#ff8a4a"))
					return false
				var got: int = g.market.take(si, str(o.res), int(o.n))
				if got < int(o.n):
					o.pay = g.pay.tidy(float(o.pay) * float(got) / float(o.n))
					o.n = got
			# step 3: a supply run's load is a real freight lot you carry
			elif o.has("sup") and g.get("sruns") != null:
				var got: int = g.sruns.load_run(o, si)
				if got < int(NEED_LOAD_MIN):
					if got > 0:
						g.sruns.lose(o)
						g.market.put(si, str(o.res), got)
					list.erase(o)
					g.notify("%s has sold out of %s" % [g.universe.station_name(si), goods_name(str(o.res))], Color("#ff8a4a"))
					return false
				if got < int(o.n):
					o.pay = g.pay.tidy(float(o.pay) * float(got) / float(o.n))
					o.n = got
			list.erase(o)
			var j: Dictionary = o.duplicate()
			j.t0 = float(g.S.play_time)
			j.hull0 = g.combat.flag_hp()
			j.dmg = 0.0
			st().jobs.append(j)
			if str(j.twist) == "hidden":
				g.contraband.add("starsalt", 4)
			if str(j.twist) == "smuggle":
				g.contraband.add(str(j.res), int(j.n))
			g.bus.emit_event("contract", {"id": "haul:%d" % id, "kind": "haul", "state": "accepted"})
			_log(j, "taken")
			g.notify("Contract accepted: %d %s to %s" % [int(j.n), load_name(j), drop_name(j)], Color("#8fe07a"))
			return true
	return false

## Mission record (mission_log.gd): one type per twist.
func _log(j: Dictionary, what: String):
	if g.get("mlog") != null:
		g.mlog.note(log_key(j), what)

func log_key(j: Dictionary) -> String:
	if j.has("drop"):
		return "cargo:drop"
	return "cargo:" + (str(j.get("twist", "")) if str(j.get("twist", "")) != "" else "plain")

## Where a run goes, in words: a station, or a mark in empty space.
func drop_name(j: Dictionary) -> String:
	return g.drops.place(j) if j.has("drop") else g.universe.station_name(int(j.to))

## Name of a contract's goods (smuggled loads are contraband).
## What a contract carries, by name.
func load_name(o: Dictionary) -> String:
	var tw := str(o.get("twist", ""))
	return str(Special.KINDS[tw].name) if Special.KINDS.has(tw) else goods_name(str(o.res))

func goods_name(k: String) -> String:
	if GOODS.has(k):
		return str(GOODS[k].name)
	if g.get("contraband") != null and g.contraband.GOODS.has(k):
		return str(g.contraband.GOODS[k].name)
	return k

## Room left for a smuggled load: the contraband holds.
func smuggle_room() -> int:
	var c = g.contraband
	return c.hidden_hold_room() + maxi(0, c.compartment_cap() - c.count("hidden")) + c.open_room()

## Units of one contraband good still aboard, in any hold.
func contra_have(k: String) -> int:
	var cs: Dictionary = g.contraband.st()
	return int(cs.ghost.get(k, 0)) + int(cs.hidden.get(k, 0)) + int(cs.hold.get(k, 0))

## Hand over a smuggled load: hidden hold first, then compartment, then hold.
func contra_take(k: String, n: int):
	var cs: Dictionary = g.contraband.st()
	for where in ["ghost", "hidden", "hold"]:
		var have := int(cs[where].get(k, 0))
		var t := mini(have, n)
		if t > 0:
			cs[where][k] = have - t
			if int(cs[where][k]) <= 0:
				cs[where].erase(k)
			n -= t

## A scan that finds a smuggled load ends the job.
func _on_scanned(info: Dictionary):
	var found: Dictionary = info.get("found", {})
	if found.is_empty():
		return
	# task 6.5: contraband found (or declared) voids your cargo policy
	if float(st().insured) > 0.0:
		st().insured = 0.0
		g.notify("Your underwriter voids the cargo policy: contraband aboard", Color("#ff8a4a"))
	for j in st().jobs.duplicate():
		if str(j.get("twist", "")) == "smuggle" and int(found.get(str(j.res), 0)) > 0:
			fail(j, "you handed the load to customs" if info.get("declared", false) else "the load was found and confiscated")

func time_left(j: Dictionary) -> float:
	if str(j.twist) == "hot":
		return g.special.time_left(j)
	if str(j.twist) != "rush":
		return INF
	return RUSH_TIME - (float(g.S.play_time) - float(j.t0))

## Pay for a delivered contract (fragile loads lose pay with damage).
func payout(j: Dictionary) -> float:
	var p := float(j.pay)
	if str(j.twist) == "fragile":
		p *= clampf(1.0 - float(j.dmg) / maxf(1.0, g.combat.flag_max()) * 1.5, 0.3, 1.0)
	return roundf(p * g.special.pay_k(j))

func fail(j: Dictionary, why: String):
	st().jobs.erase(j)
	if is_econ(j) and g.get("market") != null:
		g.market.lose_contract(str(j.res), int(j.n))
	if j.has("sup") and g.get("sruns") != null:
		g.sruns.lose(j)
	if g.get("smuggling") != null:
		g.smuggling.on_run(j, false)
	g.bus.emit_event("contract", _event(j, "failed"))
	_log(j, "failed")
	g.notify("Contract failed: %s" % why, Color("#ff8a4a"))

func step_jobs():
	var si := here_si()
	var at := docked()
	for j in st().jobs.duplicate():
		if str(j.twist) == "hot" and time_left(j) <= 0.0:
			g.special.blow(j)
			continue
		if time_left(j) <= 0.0:
			fail(j, "out of time")
			continue
		# fragile: track hull lost since pickup
		var hp: float = g.combat.flag_hp()
		if hp < float(j.hull0):
			j.dmg = float(j.dmg) + float(j.hull0) - hp
		j.hull0 = hp
		if str(j.twist) in ["ambush", "blockade"] and not j.get("sprung", false) and int(g.S.current) == g.universe.station_planet(int(j.to)) and not at:
			j.sprung = true
			g.pilot.ambush_t = 2.0
			# a second pack holds the line on a blockade, one more for each
			# tier above Hard on either
			for i in range(maxi(0, tier_of(j) - 2)):
				g.pilot.spring_ambush(int(g.S.current))
		if at and int(j.to) == si and not j.has("drop"):
			hand_over(j, si)

## The load goes to its buyer and you are paid.
func hand_over(j: Dictionary, si: int):
	if str(j.twist) == "smuggle":
		if contra_have(str(j.res)) < int(j.n):
			fail(j, "the load is gone")
			return
		contra_take(str(j.res), int(j.n))
	var pay := payout(j)
	g.earn(pay)
	st().jobs.erase(j)
	# task 8.5: the load fills the buyer's store
	if is_econ(j) and g.get("market") != null:
		g.market.unload_contract(si, str(j.res), int(j.n))
	# step 3: a supply run's lot lands at the front or colony
	if j.has("sup") and g.get("sruns") != null:
		g.sruns.deliver(j)
	st().delivered = int(st().delivered) + 1
	if g.get("smuggling") != null:
		g.smuggling.on_run(j, true)
	_log(j, "done")
	g.bus.emit_event("contract", _event(j, "done"))
	g.notify("Delivered %d %s: +₢%s" % [int(j.n), load_name(j), g.fmt(pay)], Color("#8fe07a"))

## The bus contract event for a run (a supply run names its faction poster).
func _event(j: Dictionary, state: String) -> Dictionary:
	var e := {"id": "haul:%d" % int(j.id), "kind": "haul", "state": state, "hidden": state == "done" and str(j.twist) == "hidden",
		"org": str(j.get("org", "")), "contact": str(j.get("contact", "")), "grade": tier_of(j),
		"minutes": HAUL_MIN + HAUL_HOP * int(j.get("hops", 1))}
	if j.has("sup"):
		e.tier = tier_of(j)
		e.fac = str(j.get("fac", ""))
		e.why = g.sruns.label(j) if g.get("sruns") != null else "Supply run"
	return e

# ------------------------------------------------------------------- death

func _on_destroyed(info: Dictionary):
	if str(info.get("who", "")) != "player":
		return
	var s := st()
	var lost := hold_value()
	if float(s.insured) > 0.0 and lost > 0.0:
		var refund := roundf(minf(lost, float(s.insured)) * INSURE_REFUND)
		g.earn(refund)
		g.notify("Cargo insurance paid out ₢%s" % g.fmt(refund), Color("#8fe07a"))
	s.hold = {}
	s.paid = {}
	s.insured = 0.0
	for j in s.jobs.duplicate():
		fail(j, "cargo lost with your ship")

# -------------------------------------------------------------------- step

func step(dt: float):
	tick += dt
	if tick < 1.0:
		return
	var dt1 := tick
	tick = 0.0
	var s := st()
	# station stock drifts back (task 8.1, market.gd)
	g.market.step(dt1)
	# station events come and go
	s.event_t = float(s.event_t) - dt1
	for key in s.events.keys():
		if float(g.S.play_time) > float(s.events[key].until):
			s.events.erase(key)
	if float(s.event_t) <= 0.0:
		s.event_t = rng.randf_range(180.0, 360.0)
		var open := destinations(-1)
		if not open.is_empty():
			var si: int = open[rng.randi() % open.size()]
			var kinds: Array = ["shortage", "glut", "strike", "festival"]
			if g.universe.security(si) != "core":
				kinds.append_array(["raided", "siege"])
			var kind: String = kinds[rng.randi() % kinds.size()]
			var pr := profile(si)
			var pool: Array = pr.consumes if kind != "glut" else pr.produces
			# task 8.5: the news follows the store: a shortage hits the good
			# the station is shortest of, a glut the one it is fullest of
			var res: String = pool[rng.randi() % pool.size()]
			if g.get("market") != null:
				var best := INF if kind != "glut" else -INF
				for k in pool:
					var r: float = g.market.stock(si, str(k)) / maxf(1.0, g.market.target(si, str(k)))
					if (kind != "glut" and r < best) or (kind == "glut" and r > best):
						best = r
						res = str(k)
			s.events[str(si)] = {"kind": kind, "res": res, "until": float(g.S.play_time) + rng.randf_range(600.0, 1200.0)}
	var at := docked()
	if at:
		var si := here_si()
		observe(si)
		if docked_si != si:
			docked_si = si
			g.deals.top_up()
			if g.get("smuggling") != null:
				g.smuggling.meet(si)
			if g.get("people") != null:
				g.people.meet(si)
			if s.offers.has(str(si)) and s.offers[str(si)].size() < 2:
				s.offers.erase(str(si))
	else:
		docked_si = -1
	step_interdict(dt1)
	step_jobs()

func event_text(si: int) -> String:
	var e: Dictionary = st().events.get(str(si), {})
	if e.is_empty():
		return ""
	return "%s: %s" % [str(EVENT_NAMES.get(str(e.kind), str(e.kind).capitalize())), str(GOODS[e.res].name)]

func hud_text() -> String:
	var n := used()
	if n <= 0:
		return ""
	return "FREIGHT %d/%d%s" % [n, hold_cap(), ("  JOBS %d" % st().jobs.size()) if not st().jobs.is_empty() else ""]
