extends RefCounted
## Broadside's opponents. One is given what a player at the table may know
## (rules.gd view()) and nothing else: never your hand, your face-down cards or
## the pack.
##
## It knows how poker hands compare. A card behind a ship is worth the odds of
## winning there, against what people usually put down in the first turn, and
## against the open card opposite in the second. So it lets a battle go when the
## cards do more elsewhere. It raises what is good, bluffs now and then, and
## remembers that a raise of yours may be a bluff too. After turn one it judges a
## ship by the second card it means to put there. A special move is made when
## it changes the odds enough.
##
## A level is how many discards it thinks through (`tries`), how loosely it lays
## its cards (`noise`) and judges a raise (`slip`), and how much a special move
## must promise (`dear`).
##
## think(), then step(microseconds) every frame until true, then `best`.

const Rules := preload("res://src/broadside/rules.gd")
const Ships := preload("res://src/broadside/ships.gd")
const LEVELS := {
	"casual": {"name": "Casual", "tries": 3, "noise": 1.0, "slip": 0.34, "dear": 2.2},
	"regular": {"name": "Regular", "tries": 9, "noise": 0.6, "slip": 0.22, "dear": 1.5},
	"veteran": {"name": "Veteran", "tries": 20, "noise": 0.3, "slip": 0.12, "dear": 1.2},
	"master": {"name": "Master", "tries": 70, "noise": 0.08, "slip": 0.0, "dear": 1.0}}
## How a person plays: `bluff`: how often a bad hand is raised; `nerve`: how much
## later (or sooner) than the odds say they fold.
const WAYS := {
	"even": {"bluff": 0.2, "nerve": 0.0},
	"raider": {"bluff": 0.4, "nerve": 0.08},
	"miner": {"bluff": 0.06, "nerve": 0.0},
	"merchant": {"bluff": 0.15, "nerve": -0.05},
	"officer": {"bluff": 0.12, "nerve": 0.03},
	"legend": {"bluff": 0.22, "nerve": 0.0}}
const GOOD := 0.58               # odds that are worth a raise, most of the time
const DEALS := 6                 # hands it imagines after a discard
const WORTH := [0.38, 0.28, 0.2]     # what a special move must bring, by round

var rng := RandomNumberGenerator.new()
var best := {}
var busy := false
var m: Rules                     # what it sees
var p := 1
var _lv := {}
var _way := {}
var _jobs: Array = []            # what is still to think through, a Callable each
var _left: Array = []            # cards that may be anywhere
var _pairs := {}                 # two cards -> what they are worth behind any ship
var _line: Array = []            # what other pairs make, sorted
var _seconds: Array = []         # a lane: {card -> what it is worth there as the second}
var _foes := {}                  # a lane -> what they may have there, sorted
var _top := 0.0

func stop():
	busy = false
	_jobs = []

func think(view: Rules, level := "regular", way := "even"):
	m = view
	p = m.turn
	_lv = LEVELS[level]
	_way = WAYS.get(way, WAYS.even)
	best = {}
	busy = true
	_jobs = []
	_pairs = {}
	_line = []
	_seconds = []
	_foes = {}
	var known: Array = m.board + m.lost + m.hands[p] + m.gone[p]
	for q in range(2):
		for l in m.laid[q]:
			known += l
		for s in m.fleets[q]:
			known += s.more
	_left = range(52).filter(func(c): return not known.has(c))
	match m.phase:
		"pick": best = {"k": "pick", "ship": rng.randi() % Rules.FLEET if rng.randf() < 0.4 else -1}
		"first", "second": _cards()
		"ready": _special()
		"raise":
			_mean()
			var l := {"k": "raise", "ships": _raise()}
			if p == 0 and m.late:    # the side with no "ready" of its own (only a computer's in the sim)
				_special()
			best = l
		"answer":
			_mean()
			best = {"k": "answer", "fold": m.asked.filter(_folds)}
		_: best = {"k": "deal"}

## Think for some microseconds; true once `best` is there.
func step(usec: int) -> bool:
	var end := Time.get_ticks_usec() + usec
	while not _jobs.is_empty():
		_jobs.pop_front().call()
		if Time.get_ticks_usec() >= end:
			break
	busy = not _jobs.is_empty()
	return not busy

func _some(l: Array, n: int) -> Array:
	var q := l.duplicate()
	for i in range(mini(n, q.size())):
		var j := rng.randi_range(i, q.size() - 1)
		var x = q[i]
		q[i] = q[j]
		q[j] = x
	return q.slice(0, n)

# ------------------------------------------------------------ the cards

## What two cards are worth behind a ship, 0 to 1, among all that others may have.
func _pair(a: int, b: int) -> float:
	var key := mini(a, b) * 52 + maxi(a, b)
	if not _pairs.has(key):
		if _line.is_empty():
			for i in range(_left.size()):
				for j in range(i + 1, _left.size(), 3):
					_line.append(Rules.score(m.board + [_left[i], _left[j]]))
			_line.sort()
		_pairs[key] = pow(float(_line.bsearch(Rules.score(m.board + [a, b]))) / _line.size(), 2.2)      # they choose their pairs too
	return _pairs[key]

## What a card is worth as the second one behind the ship in live lane n.
func _second(n: int, c: int) -> float:
	if _seconds.is_empty():
		_seconds = m.on().map(func(_l): return {})
	if not _seconds[n].has(c):
		var lane: int = m.on()[n]
		var x := m.score_of(p, lane, [m.laid[p][lane][0], c])
		var l := _foe(lane)
		_seconds[n][c] = pow(float(l.bsearch(x)) / l.size(), 1.6)
	return _seconds[n][c]

## Everything the ship opposite may have, sorted.
func _foe(lane: int) -> Array:
	if not _foes.has(lane):
		var l: Array = _left.map(func(c): return m.score_of(1 - p, lane, [m.laid[1 - p][lane][0], c]))
		l.sort()
		_foes[lane] = l
	return _foes[lane]

## What a hand is about worth.
func _hand(h: Array) -> float:
	var lanes: Array = m.live()
	var l: Array = []                # its best pairs, one after the other
	for i in range(h.size()):
		for j in range(i + 1, h.size()):
			l.append([_pair(h[i], h[j]), i, j])
	l.sort_custom(func(a, b): return a[0] > b[0])
	var used := 0
	var sum := 0.0
	var n := 0
	for e in l:
		if used >> e[1] & 1 or used >> e[2] & 1:
			continue
		used |= 1 << e[1] | 1 << e[2]
		sum += e[0]
		n += 1
		if n == lanes.size():
			break
	return sum

## The best way to give every live lane its second card: [worth, cards].
func _give(h: Array, noise: float) -> Array:
	return _give_on(h, noise, 0, 0.0, [])

func _give_on(h: Array, noise: float, n: int, sum: float, l: Array) -> Array:
	if n == m.on().size():
		return [sum + noise * rng.randf(), l]
	var top := [-1.0, []]
	for c in h:
		if not l.has(c):
			var q := _give_on(h, noise, n + 1, sum + _second(n, c), l + [c])
			if q[0] > top[0]:
				top = q
	return top

## The best way to give every live lane two cards, for the first turn: a job for
## each pair that may come first. One card of each, by chance, is laid.
func _plan(h: Array):
	var v: Array = []
	for i in range(h.size()):
		for j in range(i + 1, h.size()):
			v.append([1 << i | 1 << j, _pair(h[i], h[j]), [h[i], h[j]]])
	_top = -1.0
	var n: int = m.live().size()
	for i in range(v.size()):
		_jobs.append(func():
			var q := _plan_on(v, i + 1, v[i][0], n - 1, _lv.noise)
			if q[1].size() == n - 1 and q[0] + v[i][1] > _top:
				_top = q[0] + v[i][1]
				var l: Array = [v[i][2]] + q[1]
				best = {"k": "lay", "cards": _some(l, n).map(func(e): return e[rng.randi() % 2])})

## All lanes are alike before a card lies there, so the pairs go in order.
func _plan_on(v: Array, from: int, used: int, n: int, noise: float) -> Array:
	if n == 0:
		return [noise * rng.randf(), []]
	var top := [-1.0, []]
	for i in range(from, v.size()):
		if used & v[i][0] == 0:
			var q := _plan_on(v, i + 1, used | v[i][0], n - 1, noise)
			if not q[1].is_empty() or n == 1:
				q[0] += v[i][1]
				if q[0] > top[0]:
					top = [q[0], [v[i][2]] + q[1]]
	return top

func _cards():
	if m.phase == "first" and not m.changed:
		best = {"k": "change", "cards": []}
		_top = -1.0
		for i in range(int(_lv.tries)):
			_jobs.append(_try)
		return
	if m.phase == "first":
		_plan(m.hands[p])
	else:
		_jobs.append(func(): best = {"k": "lay", "cards": _give(m.hands[p], _lv.noise)[1]})

## Would throwing some away make a better hand?
func _try():
	var h: Array = m.hands[p]
	if _top < 0.0:
		_top = _hand(h)
		return
	var out := _some(h, 1 + rng.randi() % Rules.LIMIT)
	var keep := h.filter(func(c): return not out.has(c))
	var sum := 0.0
	for i in range(DEALS):
		sum += _hand(keep + _some(_left, out.size()))
	if sum / DEALS > _top:
		_top = sum / DEALS
		best = {"k": "change", "cards": out}

# ------------------------------------------------------------ raising

## After turn one: lay down, in its own copy, the second cards it has in mind.
func _mean():
	if not m.late:
		var l: Array = _give(m.hands[p], 0.0)[1]
		for n in range(l.size()):
			m.laid[p][m.on()[n]].append(l[n])

## The odds that p wins a lane, by what it sees. The more it was raised, the
## better the cards they must have.
func _chance(lane: int) -> float:
	var raised := m.pushed(lane)
	var mine := m.score_of(p, lane)
	var l: Array = m.laid[1 - p][lane]
	if l.size() > 1 and l[1] >= 0:
		return signf(mine - m.score_of(1 - p, lane)) * 0.5 + 0.5
	var w := 0.0
	var n := 0.0
	for c in _left:
		var x := m.score_of(1 - p, lane, [l[0], c])
		# they put down what makes something, and raise what is good, or a bluff
		var often := 1.0 + 1.6 * Rules.kind_of(x)
		if raised > 0:
			often *= pow(0.15 + _pair(l[0], c), raised)
		w += often * (signf(mine - x) * 0.5 + 0.5)
		n += often
	return w / n

func _slip() -> float:
	return rng.randf_range(-1.0, 1.0) * float(_lv.slip)

## Which battles to raise.
func _raise() -> Array:
	return m.on().filter(func(i):
		if not m.can_raise(i):
			return false
		var c := _chance(i) + _slip()
		return rng.randf() < (0.85 if c > GOOD else (_way.bluff if c < 0.42 and m.can_fold(1 - p, i) else 0.0)))

## Leave a battle they raised? A fold costs one hit, a lost battle its stake.
func _folds(lane: int) -> bool:
	return _chance(lane) + _slip() < (1.0 - 1.0 / m.stake(lane)) * 0.5 - 0.05 + rng.randf() * 0.08 - _way.nerve

# ------------------------------------------------------------ special moves

## How it stands: a battle counts for more when a ship in it is about to sink.
func _stand() -> float:
	var sum := 0.0
	for i in m.on():
		var c := _chance(i)
		var n := m.stake(i)
		sum += c * (1.1 if m.fleets[1 - p][i].hull <= n else 0.6) - (1.0 - c) * (1.1 if m.fleets[p][i].hull <= n else 0.6)
	return sum

func _special():
	best = {"k": "ready"}
	_top = WORTH[mini(2, m.round_ - 1)] * float(_lv.dear)
	var now := _stand()
	for i in m.on():
		if m.can_move(p, i):
			for at in (m.aims(p, i) if Ships.CARDS[m.fleets[p][i].id].aim != "" else [-1]):
				_jobs.append(_weigh.bind(i, at, now))

func _weigh(i: int, at: int, now: float):
	var s: Rules.Ship = m.fleets[p][i]
	var foe: Rules.Ship = m.fleets[1 - p][i]
	var a: Array = m.laid[p][i]
	var b: Array = m.laid[1 - p][i]
	var x := 0.0
	match s.id:
		"mistral", "pirate.grapnel":
			var q := p if s.id == "mistral" else 1 - p
			m.trade(q, i, at)
			x = _stand() - now
			m.trade(q, i, at)
		"aurelia":
			var was: int = m.board[at]
			m.board[at] = a[0]
			a[0] = was
			_pairs = {}
			x = _stand() - now
			a[0] = m.board[at]
			m.board[at] = was
		"worldbreaker":
			var was: int = m.board[at]
			x = _drawn(func(c, _n): m.board[at] = c) - now
			m.board[at] = was
		"flint":
			var was: int = b[0]
			x = _drawn(func(c, _n): b[0] = c) - now
			b[0] = was
		"vharr.cradle":
			x = _drawn(func(c, d): s.more = [c, d]) - now
			s.more = []
		"pirate.gallowglass":
			var was: int = a[1]
			for n in range(6):
				var top := -1
				for c in _some(_left, 3):
					if m.score_of(p, i, [a[0], c]) > top:
						top = m.score_of(p, i, [a[0], c])
						a[1] = c
				x += _stand() / 6.0
			x -= now
			a[1] = was
		"pirate.flenser":
			var was: int = a[0]
			a[0] = b[0]
			b[0] = was
			x = _stand() - now
			b[0] = a[0]
			a[0] = was
		"hunter.headsman": x = 0.31
		"culverin":
			var c := _chance(i)
			x = 0.6 * c if c > 0.6 and foe.hull > m.stake(i) else 0.0
		"titan.vharr":
			var c := _chance(i)
			s.fx = "devour"
			x = _chance(i) - c
			s.fx = ""
		"claymore":
			var c := _chance(i)
			x = c * 0.4 * [i - 1, i + 1].filter(func(q): return q >= 0 and q < Rules.FLEET and m.fleets[1 - p][q].hull > 0).size() if c > 0.55 else 0.0
	if s.hull == 1:                  # it may not get another chance
		x += 0.12
	if x > _top:
		_top = x
		best = {"k": "move", "ship": i, "at": at}

## How it stands after a card or two from the pack, over a few that may come.
func _drawn(put: Callable) -> float:
	var sum := 0.0
	for i in range(6):
		var l := _some(_left, 2)
		put.call(l[0], l[1])
		sum += _stand()
	return sum / 6.0
