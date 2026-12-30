extends RefCounted
## Ore Reels, the rules: three reels of ore, three rows of each to see, and five
## lines across them. Three alike on a line pay; a star stands for any ore. Three
## black holes on the middle line win the pot, which a share of every spin feeds.

const STRIPS := [[4, 0, 1, 0, 6, 5, 2, 1, 0, 2, 4, 0, 3, 1, 0, 3, 1, 2, 0, 1, 3, 2, 7],
	[1, 3, 4, 1, 0, 1, 5, 4, 3, 0, 1, 0, 1, 2, 0, 6, 2, 7, 0, 2, 0, 2, 3],
	[1, 4, 2, 1, 0, 2, 0, 4, 1, 3, 2, 3, 0, 1, 7, 0, 2, 0, 5, 0, 6, 1, 3]]
const ORES := ["Iron", "Copper", "Titanium", "Crystal", "Iridium", "Void matter"]      # what 0 to 5 are (content RES)
const STAR := 6
const HOLE := 7
const PAY := [5, 8, 13, 28, 65, 170, 400]        # times what is on the line, three alike
const PAIR := 15                                 # two black holes
const FAR := 400                                 # three of them, but not in the middle
const LINES := [[1, 1, 1], [0, 0, 0], [2, 2, 2], [0, 1, 2], [2, 1, 0]]     # the row in each reel
const FEED := 0.02               # of every spin, into the pot
const SEED := 5000.0             # and what the house starts it with

static func at(reel: int, stop: int, row: int) -> int:
	return STRIPS[reel][posmod(stop + row, STRIPS[reel].size())]

## Three stops -> {lines: [[line, times]], times: in all, of a fifth of the bet, pot: won it}
static func read(stops: Array) -> Dictionary:
	var out := {"lines": [], "times": 0, "pot": false}
	for l in range(LINES.size()):
		var a: Array = []
		for i in range(3):
			a.append(at(i, stops[i], LINES[l][i]))
		var n := worth(a)
		if a.count(HOLE) == 3 and l == 0:
			out.pot = true
			out.lines.append([l, 0])
		elif n > 0:
			out.lines.append([l, n])
			out.times += n
	return out

static func worth(a: Array) -> int:
	match a.count(HOLE):
		3: return FAR
		2: return PAIR
		1: return 0
	var ores: Array = a.filter(func(x): return x != STAR)
	if ores.is_empty():
		return PAY[STAR]
	return PAY[ores[0]] if ores.count(ores[0]) == ores.size() else 0
