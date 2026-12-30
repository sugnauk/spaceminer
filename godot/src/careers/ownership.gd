extends RefCounted
## Ship ownership and insurance claims (fleet battles stage 1, v0.196).
##
##  * Several copies of a small (S) or medium (M) ship: the first copy is the
##    hull type in S.hull_owned, every further one a spare here. Copies share
##    the hull's paint and mods (refit.gd keeps those per hull type). Large
##    ships and capitals (L, XL, X) stay one of each.
##  * Every ship you own is insured. Losing one files a claim: pay a tenth of
##    its price (CLAIM_SHARE) and wait WAIT seconds of play by its class, then
##    it is back at your base. A claim you can't pay yet waits, unpaid, until
##    you pay it (Wristlink Insurance app, the bay services terminal). A rush
##    (RUSH_MULT times the fee) halves the time left, once. The free starter
##    has no claim: it is always on the pad.
##  * A copy is "at hand" when it is neither in a claim, stowed in a
##    capital's hangar (flagship.gd) nor guarding a station (guards.gd); "free" when it is also not the ship you
##    fly. You can only fly or stow a free copy.
##
## Prices are hours of play (tools/content.py price_hulls); `value` on a hull
## is its old price, still used for running costs.
##
## State: S.fleet_own (store): {spares: {hull index: n}, claims: [{hull, left,
## wait, fee, paid, rushed}], filed, paid_total}.

var g
var store_key := "fleet_own"

## Claim wait by hull class, in seconds of play.
const WAIT := {"S": 300.0, "M": 900.0, "L": 1800.0, "XL": 3600.0, "X": 3600.0}
const CLAIM_SHARE := 0.1
const RUSH_MULT := 2.0
const MULTI := ["S", "M"]
const MAX_COPIES := 8           # of one small or medium hull

func _init(game):
	g = game

func store_default() -> Dictionary:
	return {"spares": {}, "claims": [], "filed": 0, "paid_total": 0.0}

func st() -> Dictionary:
	return g.stores.section(self)

func _cls(i: int) -> String:
	return str(g.db.hull(i).get("cls", "S"))

func is_starter(i: int) -> bool:
	return i == int(g.db.starter) or float(g.db.hull(i).get("price", 0.0)) <= 0.0

# ------------------------------------------------------------ copies

## Whether you may own more than one of this hull.
func multi(i: int) -> bool:
	return MULTI.has(_cls(i)) and not is_starter(i) and not g.laurels.earned_only(i)

func spares(i: int) -> int:
	return int(st().spares.get(str(i), 0))

## Copies you own of this hull (claims included).
func copies(i: int) -> int:
	if not g.S.hull_owned.has(i):
		return 0
	return 1 + spares(i)

func claims_of(i: int) -> Array:
	return (st().claims as Array).filter(func(c): return int(c.hull) == i)

## Copies not waiting on a claim.
func ready_copies(i: int) -> int:
	return maxi(0, copies(i) - claims_of(i).size())

func stowed_total(i: int) -> int:
	return g.flagship.stowed_count(i) if g.get("flagship") != null else 0

## Copies at your base or flown: not in a claim, a hangar or on guard.
func at_hand(i: int) -> int:
	return ready_copies(i) - stowed_total(i) - g.guards.count(i)

## Copies you could switch to or stow now (not the one you fly).
func free_copies(i: int) -> int:
	return at_hand(i) - (1 if int(g.S.hull_id) == i else 0)

## Why you can't buy another copy ("" = you can).
func spare_lock(i: int) -> String:
	if g.first_ship.sales_lock() != "":
		return g.first_ship.sales_lock()
	if not g.S.hull_owned.has(i):
		return "Buy the first one"
	if g.purchases.rentals.is_rented(i):
		return "You are renting this one"
	if g.laurels.earned_only(i):
		return "Earned, not sold: one is all you get"
	if not multi(i):
		return "Large ships and capitals: one of each" if not is_starter(i) else "The starter is free: one is enough"
	if copies(i) >= MAX_COPIES:
		return "%d is the most of one hull" % MAX_COPIES
	return ""

## The price of one more copy (no bay fee: spares share the bay or fly in a
## capital's hangar).
func spare_cost(i: int) -> float:
	return g.hull_cost(i)

func buy_spare(i: int) -> bool:
	if spare_lock(i) != "":
		return false
	if not g.industry.pay(spare_cost(i), {}):
		return false
	st().spares[str(i)] = spares(i) + 1
	g.audio.play("upgrade", g.S.player)
	g.notify("Another %s joins your fleet: %d owned" % [str(g.db.hull(i).name), copies(i)], Color("#8fe07a"))
	return true

## Every copy you own, as [hull, n], best first (for fleet lists).
func fleet() -> Array:
	var out: Array = []
	for h in g.S.hull_owned:
		out.append([int(h), copies(int(h))])
	out.sort_custom(func(a, b): return float(g.db.hull(a[0]).price) > float(g.db.hull(b[0]).price))
	return out

# ------------------------------------------------------------ claims

func fee(i: int) -> float:
	if is_starter(i):
		return 0.0
	return roundf(float(g.db.hull(i).price) * CLAIM_SHARE / 10.0) * 10.0

func wait_of(i: int) -> float:
	return 0.0 if is_starter(i) else float(WAIT.get(_cls(i), 900.0))

func rush_fee(c: Dictionary) -> float:
	return roundf(float(c.fee) * RUSH_MULT)

## A copy of hull i was destroyed: open its claim (paid at once when you can).
func file(i: int) -> Dictionary:
	if is_starter(i) or not g.S.hull_owned.has(i):
		return {}
	var c := {"hull": i, "left": wait_of(i), "wait": wait_of(i), "fee": fee(i), "paid": false, "rushed": false}
	st().claims.append(c)
	st().filed = int(st().filed) + 1
	pay(c, true)
	return c

func pay(c: Dictionary, quiet := false) -> bool:
	if bool(c.paid):
		return false
	if float(g.S.credits) < float(c.fee):
		if not quiet:
			g.notify("Not enough credits for the claim fee", Color("#ff8a4a"))
		return false
	g.S.credits = float(g.S.credits) - float(c.fee)
	st().paid_total = float(st().paid_total) + float(c.fee)
	c.paid = true
	if not quiet:
		g.notify("Claim paid: your %s is back in %s" % [str(g.db.hull(int(c.hull)).name), clock(float(c.left))], Color("#8fe07a"))
	return true

func rush_lock(c: Dictionary) -> String:
	if not bool(c.paid):
		return "Pay the claim first"
	if bool(c.rushed):
		return "Already rushed"
	if float(g.S.credits) < rush_fee(c):
		return "Not enough credits"
	return ""

## Pay twice the claim to halve the time left.
func rush(c: Dictionary) -> bool:
	if rush_lock(c) != "":
		return false
	g.S.credits = float(g.S.credits) - rush_fee(c)
	st().paid_total = float(st().paid_total) + rush_fee(c)
	c.rushed = true
	c.left = float(c.left) * 0.5
	g.notify("Claim rushed: your %s is back in %s" % [str(g.db.hull(int(c.hull)).name), clock(float(c.left))], Color("#8fe07a"))
	return true

## The soonest claim on this hull (for "back in 4:12" lines), or {}.
func next_claim(i: int) -> Dictionary:
	var best := {}
	for c in claims_of(i):
		if best.is_empty() or (bool(c.paid) and (not bool(best.paid) or float(c.left) < float(best.left))):
			best = c
	return best

## "In a claim: back in 4:12" / "Claim unpaid: 12,000 CR" for a hull none of
## whose copies is at hand ("" when one is).
func claim_note(i: int) -> String:
	var c := next_claim(i)
	if c.is_empty():
		return ""
	if not bool(c.paid):
		return "Claim unpaid: ₢%s" % g.fmt(float(c.fee))
	return "In an insurance claim: back in %s" % clock(float(c.left))

static func clock(s: float) -> String:
	var t := maxi(0, ceili(s))
	return "%d:%02d" % [t / 60, t % 60]

## Paid claims count down in play time; done, the ship waits at your base.
func step(dt: float):
	var cl: Array = st().claims
	for c in cl.duplicate():
		if not bool(c.paid):
			continue
		c.left = float(c.left) - dt
		if float(c.left) <= 0.0:
			cl.erase(c)
			g.notify("Insurance: your %s is back at your base" % str(g.db.hull(int(c.hull)).name), Color("#8fe07a"))
			if g.get("home") != null and g.home.has_method("sync_bays"):
				g.home.sync_bays()

# ------------------------------------------------------------ losing a ship

## The best ship you can fly now that isn't i (the starter at worst).
func best_at_hand(skip := -1) -> int:
	var best: int = int(g.db.starter)
	var away := int(g.flagship.parked().get("hull", -1)) if g.get("flagship") != null else -1
	for j in g.S.hull_owned:
		var k := int(j)
		if k == away or k == skip or at_hand(k) <= 0:
			continue
		if g.purchases.rentals.is_rented(k):
			continue
		if float(g.db.hull(k).get("price", 0)) > float(g.db.hull(best).get("price", 0)):
			best = k
	return best

func career_lines() -> Array:
	var s := st()
	var out: Array = ["Fleet and insurance", "Claims filed %d  //  claim fees paid ₢%s" % [int(s.filed), g.fmt(float(s.paid_total))]]
	for c in s.claims:
		out.append("%s: %s" % [str(g.db.hull(int(c.hull)).name), ("back in " + clock(float(c.left))) if bool(c.paid) else ("unpaid, ₢%s" % g.fmt(float(c.fee)))])
	return out
