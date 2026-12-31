extends RefCounted
## The drug trade: where a stash goes once you have it. Reached as g.btrade.
## contraband.gd holds the goods and the black markets; this adds the rest.
##
##  * Black markets: each pays its own price for each good, and it moves over
##    the hours (place_k()). Where a good comes from it is worth little.
##  * Where nothing forbids it a contact sells what their people make
##    (supply(), buy()), a few crates at a time, for less than anyone pays.
##  * A crew's boss takes the lot in one go for a low, flat price (bulk()):
##    no market to flood, but nothing under BULK_MIN units.
##  * City dealers (planets/street_dealer.gd) stand in one back street of every
##    capital whose law bans the stuff. The best price there is, for the two
##    goods they are short of (wants()) and only as many as they can hide.
##    A guard who watches a hand-over costs you the goods and a warrant.
##  * People who use it (onfoot/users.gd) pay the most of anyone, for one dose
##    each: feed(). They want another after FED seconds.
##  * The house dealer in a base's back room sells single doses: house_buy().
##  * A crew that isn't Hostile keeps a store for you (cargo_bay.gd, place
##    "den:<id>"), the bigger the better you stand.
##
## Goods of a smuggling run you have taken are never sold here (spare()).
##
## State: S.btrade (store): bought {si: {good: units not yet restocked}},
## dealt {si: {e: round, k: {good: units}}}, shy {si: play time they are back},
## fed {user: play time it wears off}.

const LOW := 0.8                  # what a market pays, against the street price
const HIGH := 1.25
const HOME := 0.5                 # and for what is made round the corner
const DRIFT := 1800.0             # s of play from one price to the next
const BUY := 0.62
const STOCK := [10, 14, 18, 24, 30]     # units a contact has, by trust
const RESTOCK := 1200.0           # s to fill up again
const BULK := [0.0, 0.14, 0.17, 0.2, 0.23, 0.26]      # by standing with the crew
const BULK_MIN := 20
const DEALER := 1.7
const ROOM := [6, 10]             # units a dealer takes of a good, from and to
const ROUND := 1200.0             # s before they want something else
const USER := 1.9                # what somebody who needs one pays
const HOUSE := 2.0               # and what the house asks you
const FED := 900.0
const GONE := 0.4                # how many are far gone when you walk in
const NAMES := ["Moth", "Sixpence", "Little Ansel", "Rook", "Halfway", "Pim", "Tansy", "Cousin", "Needles", "Old Dov", "Wick", "Marrow", "Juno Late", "Button", "Crumb"]
const COL := Color("#c79bff")
const ROCK := "rock"              # Gallows Rock, among the places with a boss
const ROCK_ORG := "lantern"
const ROCK_BOSS := "Vesna Crowe"

var g
var store_key := "btrade"

func _init(game):
	g = game

func store_default() -> Dictionary:
	return {"bought": {}, "dealt": {}, "shy": {}, "fed": {}}

func store_migrate(_s: Dictionary, _from_version: int):
	pass

func st() -> Dictionary:
	return g.stores.section(self)

func now() -> float:
	return float(g.S.get("play_time", 0.0))

func goods() -> Dictionary:
	return g.contraband.GOODS

static func roll(key: Array) -> float:
	return float(absi(hash(key)) % 10007) / 10006.0

# --------------------------------------------------------- what a place pays

## A market's own price for a good, times the street price.
func place_k(si: int, k: String) -> float:
	if k in made_in(si):
		return HOME
	var u := now() / DRIFT + roll(["when", si, k])
	var e := floori(u)
	return lerpf(LOW, HIGH, lerpf(roll(["pays", si, k, e]), roll(["pays", si, k, e + 1]), smoothstep(0.0, 1.0, u - e)))

## What the contact in a system sells: legal there, and not what a crew's own
## base next door pays extra for.
func made_in(si: int) -> Array:
	var c: String = g.smuggling.contact_at(si)
	if c == "":
		return []
	var out: Array = []
	for k in g.smuggling.contact(c).goods:
		if not g.dens.in_system(si).any(func(m): return k in g.dens.DENS[m.id].goods):
			out.append(k)
	return out

## Credits for n units sold here one after another (contraband.gd price()).
func quote(k: String, n: int) -> float:
	var v := 0.0
	for i in range(n):
		v += g.contraband.price(k, i)
	return v

# ------------------------------------------------------------- what you have

## Units aboard that are yours to sell.
func spare(k: String) -> int:
	var n: int = g.merchant.contra_have(k)
	for j in g.merchant.st().jobs:
		if str(j.get("twist", "")) == "smuggle" and str(j.res) == k:
			n -= int(j.n)
	return maxi(0, n)

func aboard() -> Dictionary:
	var out := {}
	for k in goods():
		if spare(k) > 0:
			out[k] = spare(k)
	return out

## Sell n units of a good at the black market you are at. Returns credits.
func sell(k: String, n: int) -> float:
	n = mini(n, spare(k))
	if n <= 0 or not g.contraband.black_market():
		return 0.0
	var got: float = quote(k, n)
	g.merchant.contra_take(k, n)
	g.contraband.flood(k, n)
	_paid(k, n, got)
	return got

func _paid(k: String, n: int, got: float):
	g.earn(got)
	g.contraband.st().earned = float(g.contraband.st().earned) + got
	g.bus.emit_event("cargo_sold", {"wi": int(g.S.current), "station": str(here()), "res": k, "amount": n, "credits": got, "illegal": true})

func here() -> int:
	return int(g.db.system_of(int(g.S.current)))

# ----------------------------------------------------- buying where it's legal

## The contact at the station you are docked at, "" for none you have met.
func seller() -> String:
	if not g.merchant.docked() or g.dens.aboard() != "":
		return ""
	var c: String = g.smuggling.contact_at(here())
	return c if c != "" and g.smuggling.met(c) and not g.people.contact_low(c) else ""

func stock(si: int, k: String) -> int:
	var c: String = g.smuggling.contact_at(si)
	if c == "" or not k in made_in(si):
		return 0
	var cap := int(STOCK[clampi(g.smuggling.trust(c), 0, STOCK.size() - 1)])
	return maxi(0, floori(cap - float(st().bought.get(str(si), {}).get(k, 0.0))))

## Priced by the best ship you own, not the one you came in, and always over
## what the same station would give you for it.
func buy_price(si: int, k: String) -> float:
	var full: float = float(goods()[k].price) * float(g.pay.FOUND[clampi(g.pay.rank(), 0, g.pay.FOUND.size() - 1)])
	return roundf(full * BUY * g.orgs.buy_mult(si, "fence"))

func buy_lock(k: String, n: int) -> String:
	if seller() == "":
		return "Nobody here sells it"
	if stock(here(), k) <= 0:
		return "Sold out, come back later"
	if n <= 0 or g.merchant.smuggle_room() < n:
		return "No room in your hold"
	if float(g.S.credits) < buy_price(here(), k) * n:
		return "Not enough credits"
	return ""

## As many as there are, fit and you can pay for.
func buy_max(k: String) -> int:
	return clampi(floori(float(g.S.credits) / buy_price(here(), k)), 0, mini(stock(here(), k), g.merchant.smuggle_room()))

func buy(k: String, n: int) -> int:
	n = mini(n, stock(here(), k))
	if n <= 0 or buy_lock(k, n) != "":
		return 0
	g.S.credits = float(g.S.credits) - buy_price(here(), k) * n
	var b: Dictionary = st().bought.get_or_add(str(here()), {})
	b[k] = float(b.get(k, 0.0)) + n
	return g.contraband.add(k, n)

# ------------------------------------------------------------ the crew's boss

## The place whose boss you can sell to here: a base's id, ROCK or "".
func boss_at() -> String:
	var id: String = g.dens.aboard()
	if id != "":
		return id
	return ROCK if here() == int(g.universe.outlaw_si()) and g.merchant.docked() else ""

func boss_org(at: String) -> String:
	return ROCK_ORG if at == ROCK else str(g.dens.DENS[at].org)

func boss_name(at: String) -> String:
	return ROCK_BOSS if at == ROCK else str(g.people.name_of(str(g.dens.DENS[at].boss)))

func bulk_price(at: String, k: String) -> float:
	return roundf(float(goods()[k].price) * g.pay.found_mult() * float(BULK[g.orgs.rank(boss_org(at))]))

## All of it: aboard, and in the store you have here (not what you're keeping).
func bulk_goods(at: String) -> Dictionary:
	var out := aboard()
	var it: Dictionary = g.cbay.items(store_at(at))
	for id in it:
		if str(id).begins_with("illicit:") and int(it[id]) > 0:
			var k := str(id).substr(8)
			out[k] = int(out.get(k, 0)) + int(it[id])
	for k in out.keys():
		if g.loadout.kept("illicit:" + str(k)):
			out.erase(k)
	return out

func bulk_value(at: String) -> float:
	var v := 0.0
	var all := bulk_goods(at)
	for k in all:
		v += bulk_price(at, k) * int(all[k])
	return v

static func units(d: Dictionary) -> int:
	var n := 0
	for k in d:
		n += int(d[k])
	return n

func bulk_lock(at: String) -> String:
	if g.orgs.hostile(boss_org(at)):
		return "They won't deal with you (Hostile)"
	if units(bulk_goods(at)) < BULK_MIN:
		return "Not worth their time under %d units" % BULK_MIN
	return ""

func bulk(at: String) -> float:
	if at == "" or at != boss_at() or bulk_lock(at) != "":
		return 0.0
	var got := 0.0
	var all := bulk_goods(at)
	var it: Dictionary = g.cbay.items(store_at(at))
	for k in all:
		var v := bulk_price(at, k) * int(all[k])
		g.merchant.contra_take(k, spare(k))
		it.erase("illicit:" + k)
		_paid(k, int(all[k]), v)
		got += v
	return got

func store_at(at: String) -> String:
	return str(g.universe.outlaw_si()) if at == ROCK else "den:" + at

# --------------------------------------------------------------- city dealers

## The goods this city's dealer is short of now. None where the law allows
## the stuff, or where there is no law.
func wants(si: int) -> Array:
	if g.dens == null or not g.universe.lawful(si) or g.authority.key_of(si) == "swarm":
		return []
	var out: Array = g.bmarket.DRUGS.filter(func(k): return g.contraband.illegal_here(k, si))
	if out.size() > 2:
		out.remove_at(absi(hash(["wants", si, _round(si)])) % out.size())
	return out

func _round(si: int) -> int:
	return floori(now() / ROUND + roll(["round", si]))

func dealer_name(si: int) -> String:
	return NAMES[(si * 7 + 2) % NAMES.size()]

## Units they still take of a good.
func room(si: int, k: String) -> int:
	if not k in wants(si):
		return 0
	var n := ROOM[0] + absi(hash(["room", si, k, _round(si)])) % (ROOM[1] - ROOM[0] + 1)
	var d: Dictionary = st().dealt.get(str(si), {})
	if int(d.get("e", -1)) == _round(si):
		n -= int(d.k.get(k, 0))
	return maxi(0, n)

func dealer_price(k: String) -> float:
	return roundf(float(goods()[k].price) * g.pay.found_mult() * DEALER)

## Seconds of play until a dealer who was seen is back (0: they are there).
func shy(si: int) -> float:
	return maxf(0.0, float(st().shy.get(str(si), 0.0)) - now())

## The hand-over is done and nobody saw it.
func dealt(si: int, k: String, n: int) -> float:
	n = mini(n, mini(spare(k), room(si, k)))
	if n <= 0:
		return 0.0
	_count(si, k, n)
	g.merchant.contra_take(k, n)
	var got := dealer_price(k) * n
	_paid(k, n, got)
	return got

func _count(si: int, k: String, n: int):
	var d: Dictionary = st().dealt.get(str(si), {})
	if int(d.get("e", -1)) != _round(si):
		d = {"e": _round(si), "k": {}}
		st().dealt[str(si)] = d
	d.k[k] = int(d.k.get(k, 0)) + n

## A guard saw it: what was changing hands is gone, you are reported, and the
## dealer stays away for a while.
func caught(si: int, k: String, n: int):
	n = mini(n, spare(k))
	g.merchant.contra_take(k, n)
	g.contraband.st().confiscated = int(g.contraband.st().confiscated) + n
	st().shy[str(si)] = now() + ROUND
	g.law.report("contraband", -1, Vector2.INF, {"witnessed": true, "amount": n, "by": "a city guard"})

## Every city with a dealer you could fly to: {si, name, wants}.
func cities() -> Array:
	var out: Array = []
	for si in range(g.db.systems.size()):
		if g.progress.system_open(si) and not wants(si).is_empty():
			out.append(si)
	return out

## Every black market you could fly to.
func markets() -> Array:
	return range(g.db.systems.size()).filter(func(si): return g.progress.system_open(si) and g.cbay.is_fence(si) and g.universe.has_station(int(g.universe.station_planet(si))))

# ----------------------------------------------------------------------- time

func step(dt: float):
	for si in st().bought:
		var b: Dictionary = st().bought[si]
		for k in b:
			b[k] = maxf(0.0, float(b[k]) - dt * float(STOCK[-1]) / RESTOCK)

# --------------------------------------------- one dose at a time

func street(k: String, m: float) -> float:
	return roundf(float(goods()[k].price) * g.pay.found_mult() * m)

func user_price(k: String) -> float:
	return street(k, USER)

## Is this one still on it? Some are before you ever met them.
func fed(key: String) -> bool:
	var f: Dictionary = st().get("fed", {})
	if f.has(key):
		return now() < float(f[key]) and now() >= float(f[key]) - FED
	return roll(["gone", key]) < GONE

## Sell one dose to somebody. Returns credits.
func feed(key: String, k: String) -> float:
	if spare(k) <= 0 or fed(key):
		return 0.0
	st().get_or_add("fed", {})[key] = now() + FED
	g.merchant.contra_take(k, 1)
	var got := user_price(k)
	_paid(k, 1, got)
	return got

func house_price(k: String) -> float:
	return street(k, HOUSE)

func house_lock(k: String) -> String:
	if g.boosts.room(k) <= 0:
		return "Your pocket is full"
	return "" if float(g.S.credits) >= house_price(k) else "Not enough credits"

func house_buy(k: String) -> bool:
	if house_lock(k) != "":
		return false
	g.S.credits = float(g.S.credits) - house_price(k)
	return g.boosts.add(k, 1) > 0
