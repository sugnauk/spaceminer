extends RefCounted
## Broadside's opponents. One is given what a player at the table may know
## (rules.gd view()) and nothing else: its hand, what it threw away itself, both
## fleets, and how many cards are left. Never the match itself.
##
## It weighs a position by the odds of winning more battles than it loses: each
## battle is a lead and how much could still change it, and the odds of all of
## them together give one number from 0 to 1. So it lets a battle go when the
## cards do more elsewhere, and stops feeding one that is won.
##
## casual   sees printed values only, often picks a so-so move, and at
##          times leaves it at one order
## regular  knows abilities and matching cards, seldom throws anything away
## veteran  weighs discards, matching cards kept back and what is left
## master   deals the unseen cards out many times, answers for you, and plays
##          the last hands to the end
##
## It is asked for one order at a time; with two left it looks at what could
## follow. think(), then step(microseconds) every frame until true, then `best`.

const Rules := preload("res://src/broadside/rules.gd")
const LEVELS := {
	"casual": {"name": "Casual", "slip": 0.15, "deep": false},
	"regular": {"name": "Regular", "slip": 0.045, "deep": false},
	"veteran": {"name": "Veteran", "slip": 0.02, "deep": false},
	"master": {"name": "Master", "slip": 0.0, "deep": true}}
## How a person plays: what they like a little more (or less) than the odds say.
const WAYS := {
	"even": {},
	"raider": {"fire": 0.03, "combo": -0.005},
	"miner": {"combo": 0.02, "dump": -0.01},
	"merchant": {"dump": 0.012},
	"officer": {"lead": 0.02},
	"legend": {"read": true}}
const AVG := 8.0                 # an average card
const THINK := 1.1               # s of work a master spends at most
const TRUST := 0.3               # and how much its first sight counts beside them
const SHOT := 9.0                # power: what being about to fire is worth
const DEAD := 0.35               # what a card counts for that fits nowhere now
const COSTS := 16.0              # power: what an order is worth that puts no card on a ship
const IDLE := 0.2                # how often a casual player leaves it at one order
const WIDE := 6                  # first orders it looks past
const TRIES := 20                # deals a master looks at

var rng := RandomNumberGenerator.new()
var best := {}
var nodump := false               # for the sim: what is discarding worth
var busy := false
var odds := 0.5                  # how it thinks it stands
var _v := {}
var _lv := {}
var _way := {}
var _name := ""
var _spent := 0
var _top: Array = []             # [move, sum, tries, value at first sight]
var _next := 0
var _deal := {}

# ------------------------------------------------------------ the odds

## The chance that a normal draw lies below x.
static func _phi(x: float) -> float:
	return 1.0 / (1.0 + exp(-1.7 * x))

## What a ship may still gain besides the cards' own worth, when about `k` more
## reach it: from its ability, and from firing.
static func _hope(s: Rules.Ship, k: float) -> float:
	var x := 0.0
	var c := s.held.size()
	match s.ab:
		"low", "suit", "court": x = k * s.n * 0.28
		"ore": x = k * 0.23 * (s.n - 3.0)
		"variety": x = minf(k, 4.0 - s.suits()) * s.n
		"cargo": x = 0.0 if c >= 4 else s.n * clampf((c + k - 1.5) / 3.0, 0.0, 1.0)
		"late": x = 0.0 if s.seen == 15 else s.n * clampf((c + k - 1.5) / 3.0, 0.0, 1.0)
		"first": x = 0.0 if s.plays > 0 else s.n * minf(k, 1.0)
		"carrier": x = minf(s.n - s.extra, k * 2.5)
		"raid": x = minf(s.n - s.extra, k * 0.6)
		"grow": x = minf(6.0 - s.extra, k * 0.8 * s.n)
		"pair": x = s.n * minf(k * 0.15, 1.0)
		"salvage": x = minf(s.n - s.extra, k)
		"smuggle": x = minf(s.n - s.extra, k * 0.6)
	if s.seen != 15:
		x += SHOT * clampf(s.suits() + k * 0.8 - 3.0, 0.0, 1.0)
	return x

## The odds for the side with fleet `a`. `ra`, `rb`: the worth of the cards it
## and the other may still play; `ka`, `kb`: how many. `next`: who moves now, 0
## the first side.
static func value(a: Array, b: Array, ra: float, rb: float, ka: float, kb: float, wise: bool, next := 1) -> float:
	var n := a.size()
	var oa := 0
	var ob := 0
	for i in range(n):
		if a[i].open(): oa += 1
		if b[i].open(): ob += 1
	var sa := ra / maxf(oa, 1)
	var sb := rb / maxf(ob, 1)
	var na := ka / maxf(oa, 1)
	var nb := kb / maxf(ob, 1)
	var d := PackedFloat32Array()    # the chance of each score, from -n to n
	d.resize(2 * n + 1)
	d[n] = 1.0
	var all := 0.0
	for i in range(n):
		var x: Rules.Ship = a[i]
		var y: Rules.Ship = b[i]
		var m := Rules.edge(x, y)
		all += m if x.done == 0 else float(x.power() - y.power())
		var s := 0.0
		if x.open():
			var z := minf(1.0, x.room() / maxf(na, 0.01))
			m += sa * z + (_hope(x, na * z) if wise else 0.0)
			s += na * z
		if y.open():
			var z := minf(1.0, y.room() / maxf(nb, 0.01))
			m -= sb * z + (_hope(y, nb * z) if wise else 0.0)
			s += nb * z
		var p: float
		var t := 0.0                 # the chance of a level battle
		if x.done == 0:              # guns that are ready
			for e in [[x, y, 1.0, 0], [y, x, -1.0, 1]]:
				if e[0].seen == 15 and not (e[0].shot and next == e[3]):
					if e[0].beats(e[1]):
						m += e[2] * (99.0 if next == e[3] else SHOT * 1.4)
					elif not e[1].held.is_empty():
						m += e[2] * SHOT * (0.8 if next == e[3] else 0.5)
		if s <= 0.01:
			p = 1.0 if m > 0.0 else 0.0
			if m == 0.0: t = 1.0
		else:
			s = 1.0 + 4.6 * sqrt(s)
			p = _phi(m / s)
			t = 0.25 / s * minf(p, 1.0 - p) * 2.0
			p -= t * 0.5
		var q := 1.0 - p - t
		var e := PackedFloat32Array()
		e.resize(2 * n + 1)
		for j in range(n - i, n + i + 1):
			var w := d[j]
			if w > 0.0:
				e[j + 1] += w * p
				e[j - 1] += w * q
				e[j] += w * t
		d = e
	var out := 0.0
	for j in range(n + 1, 2 * n + 1):
		out += d[j]
	if ka + kb < 0.01:
		return out + d[n] * (1.0 if all > 0.0 else (0.5 if all == 0.0 else 0.0))
	return out + d[n] * _phi((all + ra - rb) / (6.0 + 8.0 * sqrt(ka + kb)))

static func _sum(l: Array) -> float:
	var t := 0.0
	for c in l:
		t += c % 13 + 2
	return t

## What a hand is worth to a fleet: a card that fits nowhere counts for less.
static func _use(hand: Array, fleet: Array) -> float:
	var t := 0.0
	for c in hand:
		t += (c % 13 + 2) * (1.0 if fleet.any(func(s): return s.takes([c])) else DEAD)
	return t

## An order in copies of the fleets. True: a ship was sunk.
static func _do(a: Array, b: Array, m: Dictionary) -> bool:
	match str(m.k):
		"play":
			var i: int = m.ship
			var s: Rules.Ship = a[i].copy()
			a[i] = s
			s.lay(m.cards, b[i])
			for j in range(a.size()):
				if j != i and a[j].ab == "carrier" and a[j].extra < a[j].n and a[j].done == 0:
					a[j] = a[j].copy()
					a[j].extra += 1
		"fire":
			var i: int = m.ship
			a[i] = a[i].copy()
			b[i] = b[i].copy()
			return a[i].fire(b[i], int(m.card)) == -1
		"swap":
			var s: Rules.Ship = a[m.ship]
			a[m.ship] = a[m.with]
			a[m.with] = s
			for i in [m.ship, m.with]:
				a[i] = a[i].copy()
				b[i] = b[i].copy()
				a[i].hunt = Rules.HUNT if Rules.hunts(a[i], b[i]) else 0
				b[i].hunt = Rules.HUNT if Rules.hunts(b[i], a[i]) else 0
		"dump":
			for j in range(a.size()):
				if a[j].ab in ["smuggle", "salvage"] and a[j].done == 0:
					a[j] = a[j].copy()
					a[j].extra = mini(a[j].extra + (2 if a[j].ab == "smuggle" else m.cards.size()), a[j].n)
	return false

## The odds after an order, for whoever gives it. st: {hand, mine, foes, foe_hand,
## foe_sum (or -1 when it can't be known), pack, avg (of an unseen card), orders}.
static func after(st: Dictionary, m: Dictionary, wise: bool) -> float:
	var a: Array = st.mine.duplicate()
	var b: Array = st.foes.duplicate()
	var l: Array = m.cards
	var pack: int = st.pack
	var avg: float = st.avg
	var hot := _do(a, b, m)
	var left_: Array = st.hand.filter(func(c): return not l.has(c)) if not l.is_empty() else st.hand
	var rest := _use(left_, a) if wise else _sum(left_)
	var got := mini(l.size(), pack)
	var foe: float = st.foe_sum if st.foe_sum >= 0.0 else st.foe_hand * avg
	var left := pack - got
	if st.has("sets"):               # what it keeps for a play of several cards
		rest += st.sets * _pairing(st.hand, l)
	rest -= float(st.get("debt", 0.0)) + (_cost(m) if not (m.k == "dump" and bool(st.get("free", false))) else 0.0)
	var kept: float = left_.size() + got
	var half := left * 0.5
	var on: bool = m.k != "pass" and (hot or int(st.orders) > 1 or (m.k == "dump" and bool(st.get("free", false))))
	return value(a, b, rest + (got + half) * avg, foe + half * avg, kept + half, st.foe_hand + half, wise, 0 if on else 1)

## What an order costs that puts no card on a ship, in power.
static func _cost(m: Dictionary) -> float:
	match str(m.k):
		"dump": return COSTS
		"swap", "pass": return COSTS * 0.5
	return 0.0

## How many cards of what is left could go out together with another.
static func _pairing(hand: Array, gone: Array) -> float:
	var had := 0
	var twice := 0.0
	for c in hand:
		if gone.has(c):
			continue
		var b: int = 1 << (int(c) % 13)
		if had & b:
			twice += 1.0
		had |= b
	return twice

# ------------------------------------------------------------ choosing

static func _plays(hand: Array, fleet: Array) -> Array:
	var out: Array = []
	for q in Rules.sets(hand):
		for i in range(fleet.size()):
			if fleet[i].takes(q):
				out.append({"k": "play", "cards": q, "ship": i})
	return out

static func _shots(a: Array, b: Array) -> Array:
	var out: Array = []
	for i in range(a.size()):
		if a[i].ready():
			if a[i].beats(b[i]):
				out.append({"k": "fire", "cards": [], "ship": i, "card": -1})
			else:
				for e in b[i].held:
					out.append({"k": "fire", "cards": [], "ship": i, "card": int(e[0])})
	return out

func _state() -> Dictionary:
	var un: Array = _v.unseen
	var st := {"hand": _v.hand, "mine": _v.mine, "foes": _v.foes, "foe_hand": _v.foe_hand, "foe_sum": -1.0, "pack": _v.pack, "orders": _v.orders, "free": _v.free, "avg": _sum(un) / maxf(un.size(), 1) if _name != "regular" and _name != "casual" else AVG}
	if _name == "veteran" or _name == "master":
		st.sets = 4.0
	return st

## A little more or less for how this person plays.
func _taste(m: Dictionary) -> float:
	var x := 0.0
	match str(m.k):
		"play":
			if m.cards.size() > 1:
				x += float(_way.get("combo", 0.0)) - (0.01 if _name == "casual" else 0.0)
				if m.cards.size() == 4 and _name == "casual":
					x -= 0.05
			if _way.has("fire") and _v.mine[m.ship].suits() + m.cards.size() >= 4:
				x += _way.fire
			if _way.has("lead"):     # likes to be just in front
				var was := Rules.edge(_v.mine[m.ship], _v.foes[m.ship])
				if was <= 0.0 and was + _sum(m.cards) > 0.0:
					x += _way.lead
		"dump": x += float(_way.get("dump", 0.0)) - 0.01
		"swap": x -= 0.02            # there are only two in a match
		"fire":
			if _way.has("fire"):
				x += _way.fire
	return x

## The cards of a hand, the least useful first.
func _least(h: Array) -> Array:
	var worth := {}
	for c in h:
		var top := -4.0
		for s in _v.mine:
			if s.takes([c]):
				top = maxf(top, float(s.worth(c)))
		if h.any(func(q): return q != c and q % 13 == c % 13):
			top += 3.0
		worth[c] = top
	var l: Array = h.duplicate()
	l.sort_custom(func(p, q): return worth[p] < worth[q] if worth[p] != worth[q] else p < q)
	return l

## Everything it could do, with the odds at first sight, best first.
func _rate() -> Array:
	var st := _state()
	var out: Array = []
	var h: Array = _v.hand
	var wise := _name != "casual"
	var more: bool = int(_v.orders) > 1
	var fr: bool = _v.free
	for m in _plays(h, _v.mine) + _shots(_v.mine, _v.foes):
		out.append([m, after(st, m, wise) + _taste(m)])
	var stuck := out.is_empty()
	if int(_v.swaps[0]) > 0 and wise:
		for i in range(_v.mine.size()):
			for j in range(i + 1, _v.mine.size()):
				if _v.mine[i].done == 0 and _v.mine[j].done == 0:
					var m := {"k": "swap", "cards": [], "ship": i, "with": j}
					out.append([m, after(st, m, wise) + _taste(m)])
	if bool(_v["pass"]):
		var m := {"k": "pass", "cards": []}
		out.append([m, after(st, m, wise) + (0.5 if not wise and rng.randf() < IDLE else 0.0)])
	if more and wise:                # what could follow the ones that look best
		out.sort_custom(func(p, q): return p[1] > q[1])
		for e in out.slice(0, WIDE):
			var m: Dictionary = e[0]
			var a: Array = _v.mine.duplicate()
			var b: Array = _v.foes.duplicate()
			var hot := _do(a, b, m)
			var s2 := st.duplicate()
			s2.mine = a
			s2.foes = b
			s2.hand = h.filter(func(c): return not m.cards.has(c))
			s2.orders = 2 if hot else 1
			s2.debt = _cost(m)
			e[1] = maxf(_follow(s2, true), after(s2, {"k": "pass", "cards": []}, true)) + _taste(m)
		for e in out.slice(WIDE):
			e[1] -= 0.3
	if not h.is_empty() and (int(_v.pack) > 0 or stuck) and (wise or stuck) and (stuck or not nodump):
		var l := _least(h)
		for k in range(1, l.size() + 1):
			if k > 1 and k < l.size() and k % 2 == 0 and more and not fr:
				continue
			var gone: Array = l.slice(0, k)
			var m := {"k": "dump", "cards": gone}
			var x := after(st, m, wise)
			if (more or fr) and wise and int(_v.pack) > 0:       # then a play with what comes, on average
				var tot := 0.0
				for t in range(2):
					var s2 := st.duplicate()
					var a: Array = _v.mine.duplicate()
					_do(a, [], m)
					s2.mine = a
					s2.hand = h.filter(func(c): return not gone.has(c))
					for i in range(mini(k, _v.pack)):
						s2.hand.append(_v.unseen[rng.randi_range(0, _v.unseen.size() - 1)])
					s2.pack = maxi(0, int(st.pack) - k)
					s2.orders = 1 if not fr else st.orders
					s2.free = false
					s2.debt = COSTS if not fr else 0.0
					tot += _follow(s2, wise)
				x = tot / 2.0
			out.append([m, x + _taste(m)])
	for e in out:
		e[1] += rng.randfn(0.0, 1.0) * float(_lv.slip)
	out.sort_custom(func(p, q): return p[1] > q[1])
	return out

## The odds after the best last order from here.
static func _follow(st: Dictionary, wise: bool) -> float:
	var hi := 0.0
	for m in _plays(st.hand, st.mine) + _shots(st.mine, st.foes):
		hi = maxf(hi, after(st, m, wise))
	return hi if hi > 0.0 else after(st, {"k": "pass", "cards": []}, wise)

func think(v: Dictionary, level := "regular", way := "even"):
	_v = v
	_name = level
	_lv = LEVELS[level]
	_way = WAYS.get(way, {})
	_spent = 0
	busy = false
	if not v.pool.is_empty():
		_pick()
		return
	if bool(v.opening):              # which cards of the first hand to change
		best = {"k": "hand", "cards": []}
		for c in _least(v.hand).slice(0, 3):
			var r: int = c % 13
			if r < (5 if _name != "casual" else 2) and not v.hand.any(func(q): return q != c and q % 13 == r) and not v.mine.any(func(s): return s.worth(c) > 7):
				best.cards.append(c)
		return
	var l := _rate()
	best = l[0][0]
	odds = clampf(l[0][1], 0.0, 1.0)
	busy = bool(_lv.deep) and l.size() > 1
	if busy:
		_top = l.slice(0, 4).map(func(e): return [e[0], 0.0, 0, e[1]])
		_next = 0

## Which ship to take, and for which battle: what it is worth by itself, what may
## come of it, how it goes with the hand, and how it stands against the ship it
## faces, or in a new battle against what they may answer with.
func _pick():
	var hi := -INF
	var all: Array = _v.pool.map(func(id): return Rules.make(id))
	var places: Array = []
	var open := false
	for i in range(Rules.FLEET):
		if _v.mine[i] == null and (_v.foes[i] != null or not open):
			places.append(i)
			open = open or _v.foes[i] == null
	for s in all:
		for i in places:
			var foe = _v.foes[i]
			var x := _worth(s, foe, _v.hand)
			if foe != null:
				x -= _worth(foe, s, [])
			else:
				var worst := INF
				var tot := 0.0
				for q in all:
					if q != s:
						var d := _worth(s, q, []) - _worth(q, s, [])
						worst = minf(worst, d)
						tot += d
				x += (worst + tot / maxf(all.size() - 1, 1)) * 0.5 - _worth(s, null, [])
			x += rng.randfn(0.0, 1.0) * {"casual": 6.0, "regular": 2.5, "veteran": 1.0, "master": 0.5}[_name]
			if x > hi:
				hi = x
				best = {"k": "pick", "cards": [], "id": s.id, "ship": i}

static func _worth(s: Rules.Ship, foe, hand: Array) -> float:
	var x := s.base + _hope(s, 3.5)
	if foe != null and s.ab == "underdog" and foe.base > s.base:
		x += s.n
	if foe != null and Rules.hunts(s, foe):
		x += Rules.HUNT
	if s.ab == "swarm":
		x += s.n * Rules.FLEET
	if not hand.is_empty():          # what each card would be worth there
		var tot := 0.0
		for c in hand:
			if s.takes([c]):
				var q := s.copy()
				q.lay([c], foe if foe != null else s)
				tot += q.power() - s.power() - 8.0
			else:
				tot -= 8.0
		x += tot / hand.size() * 1.5
	return x

func stop():
	busy = false

func step(budget: int) -> bool:
	if not busy:
		return true
	var t0 := Time.get_ticks_usec()
	while Time.get_ticks_usec() - t0 < budget:
		if _next % _top.size() == 0:
			_guess()
		_try(_top[_next % _top.size()])
		_next += 1
		if _next >= _top.size() * TRIES:
			break
	_spent += Time.get_ticks_usec() - t0
	if _spent > THINK * 1e6 or _next >= _top.size() * TRIES:
		var hi := -9.0
		for e in _top:
			if e[2] == 0:
				continue
			var x: float = e[1] / e[2] + e[3] * TRUST
			if x > hi:
				hi = x
				best = e[0]
				odds = e[1] / e[2]
		busy = false
	return not busy

## Deal the unseen cards out once, the same for every move it looks at.
func _guess():
	var un: Array = _v.unseen.duplicate()
	Rules._mix(un, rng)
	var k: int = _v.foe_hand
	_deal = {"foe": un.slice(0, k), "pack": un.slice(k, k + int(_v.pack))}

## One order, what may come after it, and then the odds; near the end, all the
## way through.
func _try(e: Array):
	var mv: Dictionary = e[0]
	var foe: Array = _deal.foe
	var pack: Array = _deal.pack.duplicate()
	var side := 0
	var left: int = _v.orders
	var hands := [_v.hand.duplicate(), foe.duplicate()]
	var fl := [_v.mine.duplicate(), _v.foes.duplicate()]
	var deep := 40 if pack.size() + hands[0].size() + foe.size() <= 9 else 5
	for t in range(deep):
		var h: Array = hands[side]
		for c in mv.cards:
			h.erase(c)
		if not _do(fl[side], fl[1 - side], mv):
			left = left - 1 if mv.k != "pass" else 0
		while h.size() < Rules.HAND and not pack.is_empty():
			h.append(pack.pop_back())
		if left <= 0:
			for i in range(fl[side].size()):
				if fl[side][i].shot:
					fl[side][i] = fl[side][i].copy()
					fl[side][i].shot = false
			side = 1 - side
			left = Rules.ORDERS
		if t == deep - 1:
			break
		# the next one: the best at first sight
		var st := {"hand": hands[side], "mine": fl[side], "foes": fl[1 - side], "foe_hand": hands[1 - side].size(), "foe_sum": _sum(hands[1 - side]) if pack.is_empty() else -1.0, "pack": pack.size(), "avg": AVG, "orders": left}
		var l := _plays(hands[side], fl[side]) + _shots(fl[side], fl[1 - side])
		if l.is_empty():
			if hands[side].is_empty() or pack.is_empty():
				if (_plays(hands[1 - side], fl[1 - side]) + _shots(fl[1 - side], fl[side])).is_empty():
					break
				l = [{"k": "pass", "cards": []}]
			else:
				l = [{"k": "dump", "cards": hands[side].duplicate()}]
		var hi := -1.0
		for q in l:
			var y := after(st, q, true)
			if y > hi:
				hi = y
				mv = q
	var half := pack.size() * 0.5
	e[1] += value(fl[0], fl[1], _sum(hands[0]) + half * AVG, _sum(hands[1]) + half * AVG, hands[0].size() + half, hands[1].size() + half, true, side)
	e[2] += 1
