extends RefCounted
## Which of a station's avenues have a tram. Five lines meeting at one tower
## crowd its foot with track, so three run: the one to the shuttle pads, where
## most people's first ship is, and the two that spread best round the tower
## with it, long ones first. The decks (station_deck.gd) and the view from
## space (exchange_dock.gd) both ask here, so they agree.

const MOST := 3
const PADS := 2                 # exchange_dock.gd DOCKS

const LEAST := 55.0             # tiles from tower to dock: any nearer and you may as well walk

## Streets that cross open hull, so no track fits: shape -> docks.
const SHUT := {"clans": [2]}

## Dock numbers with a tram: tower and docks ([x, y, ...]) in the same units,
## tile: how many of them make a floor tile (station_plans.gd K from space).
static func kept(shape: String, tower: Vector2, docks: Array, tile := 1.0) -> Array:
	if SHUT.has(shape):
		return range(docks.size()).filter(func(i): return not SHUT[shape].has(i) and (Vector2(docks[i][0], docks[i][1]) - tower).length() >= LEAST * tile)
	var to: Array = docks.map(func(d): return Vector2(d[0], d[1]) - tower)
	var far := 1.0
	for v: Vector2 in to:
		far = maxf(far, v.length())
	var best: Array = [PADS]
	var most := -INF
	for a in range(docks.size()):
		for b in range(a + 1, docks.size()):
			if a == PADS or b == PADS or minf(to[a].length(), to[b].length()) < LEAST * tile:
				continue
			var three := [a, b, PADS]
			var apart := PI
			var long := 0.0
			for i in range(MOST):
				var v: Vector2 = to[three[i]]
				apart = minf(apart, absf(v.angle_to(to[three[(i + 1) % MOST]])))
				long += v.length() / far
			if minf(apart, 1.75) + long * 0.35 > most:
				most = minf(apart, 1.75) + long * 0.35
				best = three
	best.sort()
	return best
