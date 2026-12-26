extends RefCounted
## Orbit, the rules: a star with twenty-five pockets round it and a moon that
## falls into one of them. 1 to 12 are low, 13 to 24 high; half of each are
## ember, half ice. Pocket 0 is the black hole, which swallows every bet that
## didn't name it. All bets give back 24 of every 25 put on them in the long run.
##
## A bet is a key: "n7" a number (24 times your bet back), "t0" to "t2" a third (3 times),
## "low", "high", "odd", "even", "ember", "ice" (twice).

const POCKETS := 25
## Round the wheel, as the pockets lie on it (ember and ice by turns).
const RING := [0, 3, 14, 9, 20, 1, 24, 7, 16, 11, 22, 5, 18, 13, 4, 19, 10, 23, 2, 17, 8, 21, 6, 15, 12]
const EMBER := [3, 9, 1, 7, 11, 5, 13, 19, 23, 17, 21, 15]
const HALVES := ["low", "even", "ember", "ice", "odd", "high"]

static func ember(n: int) -> bool:
	return EMBER.has(n)

## What one credit on this bet gives back when the moon falls in n.
static func back(key: String, n: int) -> int:
	if key.begins_with("n"):
		return 24 if int(key.substr(1)) == n else 0
	if n == 0:
		return 0
	if key.begins_with("t"):
		return 3 if (n - 1) / 8 == int(key.substr(1)) else 0
	var won: bool = {"low": n <= 12, "high": n > 12, "odd": n % 2 == 1, "even": n % 2 == 0, "ember": ember(n), "ice": not ember(n)}.get(key, false)
	return 2 if won else 0

static func pay(bets: Dictionary, n: int) -> float:
	var sum := 0.0
	for k in bets:
		sum += float(bets[k]) * back(k, n)
	return sum

static func words(n: int) -> String:
	return "The black hole" if n == 0 else "%d %s" % [n, "ember" if ember(n) else "ice"]
