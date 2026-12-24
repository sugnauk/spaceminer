extends RefCounted
## Deals with a clock on them (g.deals): what stations within two jumps want badly
## or have too much of right now, and where the other half of the trade is. They
## are the market's own events (merchant.gd st().events, which move the real
## prices), found and put side by side; when there are fewer than FEW about as you
## dock, a station nearby posts one. Shown on top of the trade terminal.

const FEW := 2
const KIND := "wanted"

var g

func _init(game):
	g = game

func left(d: Dictionary) -> float:
	return maxf(0.0, float(d.until) - float(g.S.play_time))

## The deals in reach, best margin first: {k, kind, until, buy (system), cost,
## sell (system), pays, usual, hops, stock}. hops: from where you buy to where
## you sell. `out` counts the jumps from here to where you buy.
func list() -> Array:
	var m = g.merchant
	var here: int = m.here_si()
	var open: Array = m.destinations(here) + [here]
	var out: Array = []
	for si in open:
		var e: Dictionary = m.st().events.get(str(si), {})
		if e.is_empty() or float(e.until) <= float(g.S.play_time):
			continue
		var k := str(e.res)
		var glut: bool = float(m.EVENTS.get(str(e.kind), 1.0)) < 1.0
		var best := {}
		for s2 in open:
			if s2 == si:
				continue
			var a: int = si if glut else s2
			var b: int = s2 if glut else si
			var cost: float = m.buy_price(a, k)
			var pays: float = m.sell_price(b, k)
			if cost <= 0.0 or pays <= cost or g.market.stock(a, k) < 5.0:
				continue
			var d := {"k": k, "kind": str(e.kind), "until": float(e.until), "buy": a, "cost": cost, "sell": b, "pays": pays,
				"usual": float(m.GOODS[k].price), "hops": _hops(a, b), "out": _hops(here, a), "stock": int(g.market.stock(a, k))}
			if best.is_empty() or _worth(d) > _worth(best):
				best = d
		if not best.is_empty():
			out.append(best)
	out.sort_custom(func(x, y): return _worth(x) > _worth(y))
	return out

func _hops(a: int, b: int) -> int:
	return 0 if a == b else maxi(1, g.jobs.jumps(g.universe.station_planet(a), g.universe.station_planet(b)))

func _worth(d: Dictionary) -> float:
	return (float(d.pays) - float(d.cost)) / (2.0 + int(d.hops) + int(d.out))

## On docking: something worth flying for (merchant.step).
func top_up():
	var m = g.merchant
	var here: int = m.here_si()
	var have := list().size()
	var near: Array = m.destinations(here).filter(func(si): return not m.st().events.has(str(si)))
	while have < FEW and not near.is_empty():
		var si: int = near.pop_at(m.rng.randi() % near.size())
		var made: Array = m.profile(here).produces.filter(func(k): return m.profile(si).consumes.has(k) and g.market.stock(here, k) >= 10.0)
		if made.is_empty():
			continue
		m.st().events[str(si)] = {"kind": KIND, "res": made[m.rng.randi() % made.size()], "until": float(g.S.play_time) + 420.0 + 150.0 * _hops(here, si) + m.rng.randf_range(0.0, 240.0)}
		have += 1

## "4:05", for a card.
func clock(d: Dictionary) -> String:
	var t := int(left(d))
	return "%d:%02d left" % [t / 60, t % 60]
