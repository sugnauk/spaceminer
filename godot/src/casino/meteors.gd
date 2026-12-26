extends RefCounted
## Meteors, the rules: two rocks are thrown across the table. The first throw of
## a round is the launch: 7 or 11 and the ship is safe, 2, 3 or 12 and it is hit.
## Anything else is the course: it must come again before a 7 does.
##
## Bets, by key: "safe" (the ship makes it; stays until the round is over), "hit" (it
## doesn't; a 12 at the launch is nobody's), "dust" (this throw alone: 2, 3, 4, 9, 10,
## 11 or 12), and "4" "5" "6" "8" "9" "10": that number before a 7. A number that
## comes pays and its bet stays, to be taken down whenever you like.

const NUMBERS := [4, 5, 6, 8, 9, 10]
const ODDS := {4: [9, 5], 5: [7, 5], 6: [7, 6], 8: [7, 6], 9: [7, 5], 10: [9, 5]}
const KEYS := ["safe", "hit", "dust", "4", "5", "6", "8", "9", "10"]

var bets := {}                   # key -> credits on the table
var course := 0                  # the number to make, 0 at the launch
var last := [0, 0]

## May you put more on this now, or take it back?
func open(key: String) -> bool:
	return course == 0 or not key in ["safe", "hit"]

## Throw. Returns {sum, paid: what comes back to you, bets that gave: {key: credits
## back}, lost: [keys], over: the round ended, safe: how}. Winnings leave the
## table; only a bet that pays every time it comes stays up.
func roll(a: int, b: int) -> Dictionary:
	var n := a + b
	last = [a, b]
	var out := {"sum": n, "paid": 0.0, "gave": {}, "lost": [], "over": false, "safe": false}
	if bets.has("dust"):
		_end("dust", {2: 3, 12: 4, 3: 2, 4: 2, 9: 2, 10: 2, 11: 2}.get(n, 0), out)
	if n == 7:
		for k in NUMBERS:
			if bets.has(str(k)):
				_end(str(k), 0, out)
	elif bets.has(str(n)):
		var o: Array = ODDS[n]
		var won := floorf(float(bets[str(n)]) * o[0] / o[1])
		out.gave[str(n)] = won
		out.paid += won
	if course == 0:
		if n in [7, 11]:
			_round(true, 0, out)
		elif n in [2, 3, 12]:
			_round(false, 1 if n == 12 else 2, out)
		else:
			course = n
	elif n == course:
		_round(true, 0, out)
	elif n == 7:
		_round(false, 2, out)
	return out

func _round(safe: bool, hit_back: int, out: Dictionary):
	out.over = true
	out.safe = safe
	course = 0
	if bets.has("safe"):
		_end("safe", 2 if safe else 0, out)
	if bets.has("hit"):
		_end("hit", 0 if safe else hit_back, out)

func _end(key: String, times: int, out: Dictionary):
	if times > 0:
		out.gave[key] = float(bets[key]) * times
		out.paid += float(bets[key]) * times
	else:
		out.lost.append(key)
	bets.erase(key)

func on_table() -> float:
	var n := 0.0
	for k in bets:
		n += float(bets[k])
	return n

func save() -> Dictionary:
	return {"bets": bets.duplicate(), "course": course}

func load_(d: Dictionary):
	bets = {}
	for k in d.get("bets", {}):
		if KEYS.has(k):
			bets[k] = float(d.bets[k])
	course = int(d.get("course", 0))
	if course != 0 and not NUMBERS.has(course):
		course = 0
