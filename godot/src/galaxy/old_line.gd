extends RefCounted
## The old freight line (g.line): the stations a dead company left behind,
## which you take back one by one and open again (docs/galaxy/LATE_GAME.md).
##
##  * A station opens when its story chain closes (tools/content_old_line.py),
##    whichever of its two endings you pick; way() tells which.
##  * lanes(): an open station has a lane to your home base. It takes one jump
##    and no fuel or toll, and only you fly it (routes.gd _add_line()).
##  * Your haulers work the lanes while you are away. What they earn waits in
##    the account of your base like any other income (careers/accounts.gd), and
##    nothing out there is ever lost.
##  * The Works: mend() makes any ship of yours whole, wherever it lies, and
##    fit() builds a modification into its hull (core/refit.gd WORKS), as the
##    ships of an auction have them.
##
## Save (stores "line"): {earned: credits ever}. What is open is read from the
## story's flags, so there is nothing to get out of step.

const Refit := preload("res://src/core/refit.gd")

## flags: the two endings, the one open to everybody first.
const STATIONS := {
	"works": {"name": "The Works", "system": "abandoned_works", "chain": "line_works", "flags": ["works_public", "works_private"],
		"runs": "Posy Lund", "does": "Mends and refits any ship"},
}
const HAULERS := ["hauler", "freighter", "space train", "transport", "lifter"]     # roles that carry freight
const PER_SHIP := 4.0          # credits a second a hauler of yours earns on the lanes
const LINE := 6.0              # and what the line's own robots carry, for each open station
const SHIPS_MAX := 8           # haulers that find work, for each open station
const BILLS := 8.0             # credits a second from strangers' repairs
const PAY_T := 5.0
const MEND_K := 0.02           # of a ship's price, to make it whole from anywhere
const FIT_K := 0.10            # of a ship's price, for one modification
const FIT_MIN := 8000.0
const OWN_K := 0.5             # off a refit in a yard that is yours alone

var store_key := "line"
var g
var _t := 0.0

func _init(game):
	g = game

func store_default() -> Dictionary:
	return {"earned": 0.0}

func st() -> Dictionary:
	return g.stores.section(self)

# ------------------------------------------------------------ the stations

## Which ending opened it: 0 to everybody, 1 for you alone, -1 still shut.
func way(id: String) -> int:
	var fl: Array = STATIONS[id].flags
	for i in range(fl.size()):
		if g.story.flag(str(fl[i])):
			return i
	return -1

func open(id: String) -> bool:
	return way(id) >= 0

func opened() -> Array:
	return STATIONS.keys().filter(open)

func si_of(id: String) -> int:
	return int(g.db.system_by_key(str(STATIONS[id].system)))

func home_si() -> int:
	return int(g.db.system_of(g.base.base_wi()))

# --------------------------------------------------------------- the lanes

## [[system, system]]: every open station to your home base.
func lanes() -> Array:
	var out: Array = []
	var h := home_si()
	for id in opened():
		var si := si_of(id)
		if si >= 0 and h >= 0 and si != h and not out.has([si, h]):
			out.append([si, h])
	return out

## Changes whenever lanes() does.
func key() -> String:
	var l := lanes()
	return "" if l.is_empty() else str(l)

## Your ships that carry freight, but for the one you fly and those on hire.
func haulers() -> Array:
	return (g.S.hull_owned as Array).map(func(h): return int(h)).filter(func(h):
		var role := str(g.db.hull(h).get("role", "")).to_lower()
		return h != int(g.S.hull_id) and not g.purchases.rentals.is_rented(h) and HAULERS.any(func(w): return role.contains(w)))

## Credits a second the line earns.
func rate() -> float:
	var n := opened().size()
	if n == 0:
		return 0.0
	var r := LINE * n + PER_SHIP * mini(haulers().size(), SHIPS_MAX * n)
	if way("works") == 0:
		r += BILLS
	return r

func step(dt: float):
	_t += dt
	if _t < PAY_T:
		return
	var went := _t
	_t = 0.0
	var r := rate()
	if r > 0.0:
		st().earned = float(st().earned) + g.accounts.deposit(g.base.base_wi(), "line", r * went, r)

# --------------------------------------------------------------- The Works

func _yard_lock(i: int) -> String:
	if not open("works"):
		return "The Works is shut"
	if not (g.S.hull_owned as Array).any(func(h): return int(h) == i):
		return "Not yours"
	if g.purchases.rentals.is_rented(i):
		return "It goes back to the rental yard"
	return ""

func hurt(i: int) -> bool:
	return i != int(g.S.hull_id) and g.damage.st().others.has(str(i))

func mend_cost(i: int) -> float:
	return g.pay.tidy(maxf(200.0, float(g.db.hull(i).price) * MEND_K))

func mend_lock(i: int) -> String:
	var why := _yard_lock(i)
	if why != "":
		return why
	if not hurt(i):
		return "Nothing to mend"
	return "" if float(g.S.credits) >= mend_cost(i) else "Not enough credits"

## Any ship you are not flying, wherever it lies. (The one you fly is mended
## like at every dock.)
func mend(i: int) -> bool:
	if mend_lock(i) != "":
		return false
	g.S.credits = float(g.S.credits) - mend_cost(i)
	g.damage.st().others.erase(str(i))
	return true

func fit_cost(i: int) -> float:
	return g.pay.tidy(maxf(FIT_MIN, float(g.db.hull(i).price) * FIT_K) * (OWN_K if way("works") == 1 else 1.0))

## What a hull could still have built in.
func fits(i: int) -> Array:
	var have: Array = Refit.works_of(g.S, i).have
	return Refit.WORKS.keys().filter(func(k): return not have.has(k) and Refit.works_fit(g.db, i, k))

func fit_lock(i: int, k: String) -> String:
	var why := _yard_lock(i)
	if why != "":
		return why
	if not k in fits(i):
		return "Already built in" if Refit.works_of(g.S, i).have.has(k) else "It would do nothing on this ship"
	if (Refit.works_of(g.S, i).have as Array).size() >= Refit.WORKS_ON:
		return "No room for a fourth"
	return "" if float(g.S.credits) >= fit_cost(i) else "Not enough credits"

func fit(i: int, k: String) -> bool:
	if fit_lock(i, k) != "":
		return false
	g.S.credits = float(g.S.credits) - fit_cost(i)
	g.purchases.refit.add_works(i, [k])
	return true
