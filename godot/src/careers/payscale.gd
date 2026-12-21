extends RefCounted
## Pay scale (v0.26, issues #91 and #66): one place that says what a minute
## of focused play is worth at each stage of the game, so every career pays
## about the same per hour for the same tier of ship.
##
## Ranks follow the ships you fly (HULLS tier in content.json):
##   0 starter   the free Skiff (v0.87; the Prospector before)                 RATE  800 CR/min (~48k/h)
##   1 early     a bought small (S) ship                  1,800       (~108k/h)
##   2 mid       a medium (M) hull                         3,500       (~210k/h)
##   3 upper     a large (L) hull                          5,500       (~330k/h)
##   4 late      capital hulls (XL, X)                     8,000       (~480k/h)
## Tuned with balance_probe.career_path (a pilot who spends 60% of play time
## on paid work climbs the ladder): a 50k ship in about an hour, 1M earned
## by about 8-10 hours, the 3.5M Worldbreaker at about 25-30 hours.
##
## Contracts: pay = RATE[tier] x the minutes the job takes a player
## (job_pay), so a harder job pays more because it sits at a higher tier, not
## because one career happens to be generous. Every contract poster (mission
## board, combat ladder, merc, cargo, on-foot, rescue) prices its work here.
## Found goods (salvage parts, black boxes, exploration data, black-market
## goods, stripped components) pay FOUND by the rank of the ship you fly:
## less than RATE, because a better ship also finds and cuts them faster.
## Costs that grow with the ship (repairs, drive fuel) use cost_mult.
## Mining is paid by ore value and the ship's mining power (economy.gd).

var g

const RATE := [800.0, 1800.0, 3500.0, 5500.0, 8000.0]
const FOUND := [1.0, 2.0, 3.8, 6.0, 9.0]
const RANK_NAMES := ["Starter", "Early", "Mid", "Upper", "Late"]
## Corporation XP per credit earned on a contract. Pay rose with v0.26, so
## XP per credit falls as the tier rises to keep levels at their old pace.
const XP_PER_CR := 1.0 / 30.0

func _init(game):
	g = game

## Rank of one hull (0-4): the free starter is 0, then its size tier.
func hull_rank(hid: int) -> int:
	var h: Dictionary = g.db.hull(hid)
	if float(h.get("price", 0.0)) <= 0.0:
		return 0
	return clampi(int(h.get("tier", 1)), 1, 4)

## The best ship you own sets your progression rank.
func rank() -> int:
	var best := 0
	for hid in g.S.get("hull_owned", [0]):
		best = maxi(best, hull_rank(int(hid)))
	return best

## Rank of the ship you are flying now.
func flying_rank() -> int:
	return hull_rank(int(g.S.get("hull_id", 0)))

## CR a minute of focused work is worth at a tier.
func rate(tier: int) -> float:
	return float(RATE[clampi(tier, 0, RATE.size() - 1)])

## A contract's pay: tier rate x minutes, rounded to a tidy figure.
func job_pay(tier: int, minutes: float) -> float:
	return tidy(rate(tier) * minutes)

## Multiplier for found goods, by the rank of the ship you fly.
func found_mult() -> float:
	return float(FOUND[clampi(flying_rank(), 0, FOUND.size() - 1)])

## Station costs that grow with the hull (repairs, drive fuel): 1.0 for the
## starter, about 1.9 for a 35k fighter, 4.2 for a 180k gunship, 18.7 for a
## 3.5M capital (square root of the hull's `value`, its pre-v0.196 price, over
## 10,000 CR).
func cost_mult(hid := -1) -> float:
	if hid < 0:
		hid = int(g.S.get("hull_id", 0))
	var h: Dictionary = g.db.hull(hid)
	var v := float(h.get("value", h.get("rebuy", h.get("price", 0.0))))
	return maxf(1.0, sqrt(v / 10000.0))

## Corporation XP for credits earned on contracts: the same XP per minute at
## every tier, so levels keep pace with play time instead of with pay.
func xp_for(credits: float, tier := 0) -> float:
	return credits * XP_PER_CR * rate(0) / rate(tier)

## Round to 2-3 significant figures (3,240 -> 3,250; 187,400 -> 187,000).
static func tidy(x: float) -> float:
	if x <= 0.0:
		return 0.0
	var step := 10.0
	if x >= 100000.0:
		step = 1000.0
	elif x >= 10000.0:
		step = 250.0
	elif x >= 1000.0:
		step = 50.0
	return maxf(step, roundf(x / step) * step)
