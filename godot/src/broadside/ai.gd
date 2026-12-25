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
## casual   sees printed values only and often picks a so-so move
## regular  knows abilities and matching cards, seldom throws anything away
## veteran  weighs Jettisons, reinforcements and what is left in the pack
## master   deals the unseen cards out many times, answers for you, and plays
##          the last hands to the end
##
## think(), then step(microseconds) every frame until true, then `best`.

const Rules := preload("res://src/broadside/rules.gd")
const LEVELS := {
	"casual": {"name": "Casual", "slip": 0.075, "deep": false},
	"regular": {"name": "Regular", "slip": 0.07, "deep": false},
	"veteran": {"name": "Veteran", "slip": 0.02, "deep": false},
	"master": {"name": "Master", "slip": 0.0, "deep": true}}
## How a person plays: what they like a little more (or less) than the odds say.
const WAYS := {
	"even": {},
	"raider": {"call": 0.05, "combo": -0.005},
	"miner": {"call": -0.03, "combo": 0.02, "dump": -0.01},
	"merchant": {"dump": 0.012, "call": -0.01},
	"officer": {"lead": 0.02},
	"legend": {"read": true}}
const AVG := 8.0                 # an average card
const THINK := 1.1               # s of work a master spends at most
const TRUST := 0.3               # and how much its first sight counts beside them
const TRIES := 20                # deals a master looks at

var rng := RandomNumberGenerator.new()
var best := {}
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

## What a ship's ability may still bring, when about `k` more cards reach it.
static func _hope(s: Rules.Ship, k: float) -> float:
	match s.ab:
		"low", "suit", "court": return k * s.n * 0.28
		"ore": return k * 0.23 * (s.n - 3.0)
		"variety": return minf(k * 0.7, 4.0 - (s.seen & 1) - (s.seen >> 1 & 1) - (s.seen >> 2 & 1) - (s.seen >> 3 & 1)) * s.n
		"cargo": return 0.0 if s.count >= 4 else s.n * clampf((s.count + k - 1.5) / 3.0, 0.0, 1.0)
		"first": return 0.0 if s.plays > 0 else s.n * minf(k, 1.0)
		"carrier": return minf(s.n - s.extra, k * 2.5)
		"raid": return minf(s.n - s.extra, k * 0.6)
		"grow": return minf(5.0 - s.extra, k * 0.8)
		"pair": return s.n * minf(k * 0.15, 1.0)
		"late": return s.n * minf(k, 0.8)
		"salvage": return minf(s.n - s.extra, k)
		"smuggle": return minf(s.n - s.extra, k * 0.6)
	return 0.0

## The odds for the side with fleet `a`. `ra`, `rb`: the worth of the cards it
## and the other may still play; `ka`, `kb`: how many.
static func value(a: Array, b: Array, ra: float, rb: float, ka: float, kb: float, wise: bool) -> float:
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
		all += m
		var s := 0.0
		if x.open():
			m += sa + (_hope(x, na) if wise else 0.0)
			s += na
		if y.open():
			m -= sb + (_hope(y, nb) if wise else 0.0)
			s += nb
		var p: float
		var t := 0.0                 # the chance of a level battle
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

## The odds after a move, for whoever makes it. st: {hand, mine, foes, foe_hand,
## foe_sum (or -1 when it can't be known), pack, avg (of an unseen card)}.
static func after(st: Dictionary, m: Dictionary, wise: bool) -> float:
	var a: Array = st.mine
	var b: Array = st.foes
	var l: Array = m.cards
	var pack: int = st.pack
	var avg: float = st.avg
	var rest := _sum(st.hand) - _sum(l)
	var got := mini(l.size() if pack > 0 else 0, pack)
	var last: bool = pack == 0
	match str(m.k):
		"play":
			var i: int = m.ship
			a = a.duplicate()
			var s: Rules.Ship = a[i].copy() if not wise else _lite(a[i])
			s.lay(l, b[i], last)
			a[i] = s
			for j in range(a.size()):
				if j != i and a[j].ab == "carrier" and a[j].extra < a[j].n:
					a[j] = _lite(a[j])
					a[j].extra += 1
		"call":
			a = a.duplicate()
			b = b.duplicate()
			a.append(_blank())
			b.append(_blank())
	var foe: float = st.foe_sum if st.foe_sum >= 0.0 else st.foe_hand * avg
	var left := pack - got
	if st.has("sets"):               # what it keeps for a play of several cards
		rest += st.sets * _pairing(st.hand, l)
	var kept: float = st.hand.size() - l.size() + got
	var half := left * 0.5
	# the other side moves next, and draws first
	return value(a, b, rest + (got + half) * avg, foe + half * avg, kept + half, st.foe_hand + half, wise)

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

static func _lite(s: Rules.Ship) -> Rules.Ship:
	var t := Rules.Ship.new()
	t.id = s.id; t.ab = s.ab; t.n = s.n; t.suit = s.suit; t.base = s.base; t.sum = s.sum; t.extra = s.extra
	t.plays = s.plays; t.ranks = s.ranks; t.lock = s.lock; t.seen = s.seen; t.used = s.used; t.count = s.count
	return t

static var _none: Rules.Ship
static func _blank() -> Rules.Ship:
	if _none == null:
		_none = Rules.Ship.new()
		_none.ab = "plain"
		_none.base = 6
	return _none

# ------------------------------------------------------------ choosing

static func _plays(hand: Array, fleet: Array) -> Array:
	var out: Array = []
	for q in Rules.sets(hand):
		for i in range(fleet.size()):
			if fleet[i].takes(q):
				out.append({"k": "play", "cards": q, "ship": i})
	return out

func _state() -> Dictionary:
	var un: Array = _v.unseen
	var st := {"hand": _v.hand, "mine": _v.mine, "foes": _v.foes, "foe_hand": _v.foe_hand, "foe_sum": -1.0, "pack": _v.pack, "avg": _sum(un) / maxf(un.size(), 1) if _name != "regular" and _name != "casual" else AVG}
	if _name == "veteran" or _name == "master":
		st.sets = 4.0
	return st

## Everything it could do, with the odds at first sight, best first.
func _rate() -> Array:
	var st := _state()
	var out: Array = []
	var h: Array = _v.hand
	var wise := _name != "casual"
	for m in _plays(h, _v.mine):
		var x := after(st, m, wise)
		if m.cards.size() > 1:
			x += float(_way.get("combo", 0.0)) - (0.01 if _name == "casual" else 0.0)
			if m.cards.size() == 4 and _name == "casual":
				x -= 0.05
		if _way.has("lead"):         # likes to be just in front
			var i: int = m.ship
			var was := Rules.edge(_v.mine[i], _v.foes[i])
			if was <= 0.0 and was + _sum(m.cards) > 0.0:
				x += _way.lead
		out.append([m, x])
	var stuck := out.is_empty()
	if stuck:
		for c in h:
			out.append([{"k": "drop", "cards": [c]}, 1.0 - (c % 13) * 0.01])
	if not bool(_v.dumped) and int(_v.pack) > 0 and _name != "casual":
		var low: Array = h.duplicate()
		low.sort_custom(func(a, b): return a % 13 < b % 13)
		if _v.mine.size() < Rules.MOST and h.size() >= 2 and int(_v.ships_left) >= 2:
			for q in _pairs(low):
				out.append([{"k": "call", "cards": q}, after(st, {"k": "call", "cards": q}, wise) + float(_way.get("call", 0.0)) - (0.03 if _name == "regular" else 0.0)])
		if int(_v.dumps[0]) > 0 and not stuck:
			# a Jettison is worth the best play with the card it brings, on average
			var top := -1.0
			for e in out:
				top = maxf(top, e[1])
			for c in low.slice(0, 3):
				if c % 13 + 2 > (4 if _name == "regular" else 9):
					break
				var rest: Array = h.filter(func(x): return x != c)
				var tot := 0.0
				var tries := 3
				for k in range(tries):
					var hd := rest + [_v.unseen[rng.randi_range(0, _v.unseen.size() - 1)]]
					var s2 := st.duplicate()
					s2.hand = hd
					s2.pack = int(st.pack) - 1
					var good := 0.0
					for m in _plays(hd, _v.mine):
						if m.cards.size() > 1 or not rest.has(m.cards[0]) or k == 0:
							good = maxf(good, after(s2, m, wise))
					tot += good
				out.append([{"k": "dump", "cards": [c]}, tot / tries + float(_way.get("dump", 0.0)) - 0.012])
	if _name == "casual" and _v.pack > 0 and not bool(_v.dumped) and _v.mine.size() < Rules.MOST and h.size() >= 2 and rng.randf() < 0.04:
		out.append([{"k": "call", "cards": h.slice(0, 2)}, 2.0])
	for e in out:
		e[1] += rng.randfn(0.0, 1.0) * float(_lv.slip)
	out.sort_custom(func(a, b): return a[1] > b[1])
	return out

## The two cards it could best spare, in a few ways: the lowest, but not half a pair.
static func _pairs(low: Array) -> Array:
	var lone: Array = low.filter(func(c): return low.count(c) == 1 and not low.any(func(d): return d != c and d % 13 == c % 13))
	var out: Array = [low.slice(0, 2)]
	if lone.size() >= 2 and lone.slice(0, 2) != out[0]:
		out.append(lone.slice(0, 2))
	return out

func think(v: Dictionary, level := "regular", way := "even"):
	_v = v
	_name = level
	_lv = LEVELS[level]
	_way = WAYS.get(way, {})
	_spent = 0
	var l := _rate()
	best = l[0][0]
	odds = clampf(l[0][1], 0.0, 1.0)
	busy = bool(_lv.deep) and l.size() > 1 and str(best.k) != "drop"
	if busy:
		_top = l.slice(0, 4).map(func(e): return [e[0], 0.0, 0, e[1]])
		_next = 0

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

## One move, what the other would answer, and then the odds; near the end, all
## the way through.
func _try(e: Array):
	var m: Dictionary = e[0]
	var mine: Array = _v.hand.duplicate()
	var foe: Array = _deal.foe
	var pack: Array = _deal.pack.duplicate()
	var a: Array = _v.mine.duplicate()
	var b: Array = _v.foes.duplicate()
	var side := 0
	var hands := [mine, foe.duplicate()]
	var fl := [a, b]
	var deep := 99 if pack.size() + mine.size() + foe.size() <= 9 else (2 if m.k != "dump" else 3)
	var mv := m
	var x := 0.0
	for t in range(deep):
		var h: Array = hands[side]
		for c in mv.cards:
			h.erase(c)
		var final := pack.is_empty()
		if mv.k == "play":
			var i: int = mv.ship
			var s := _lite(fl[side][i])
			s.lay(mv.cards, fl[1 - side][i], final)
			fl[side][i] = s
			for j in range(fl[side].size()):
				if j != i and fl[side][j].ab == "carrier" and fl[side][j].extra < fl[side][j].n:
					fl[side][j] = _lite(fl[side][j])
					fl[side][j].extra += 1
		elif mv.k == "call":
			a.append(_blank())
			b.append(_blank())
		while h.size() < Rules.HAND and not pack.is_empty():
			h.append(pack.pop_back())
		if mv.k != "dump" and not hands[1 - side].is_empty():
			side = 1 - side
		if hands[side].is_empty():
			break
		if t == deep - 1:
			break
		# the answer: the best at first sight
		var st := {"hand": hands[side], "mine": fl[side], "foes": fl[1 - side], "foe_hand": hands[1 - side].size(), "foe_sum": _sum(hands[1 - side]) if pack.is_empty() else -1.0, "pack": pack.size(), "avg": AVG}
		var hi := -1.0
		mv = {}
		for q in _plays(hands[side], fl[side]):
			var y := after(st, q, true)
			if y > hi:
				hi = y
				mv = q
		if mv.is_empty():
			var low: Array = hands[side].duplicate()
			low.sort_custom(func(p, q): return p % 13 < q % 13)
			mv = {"k": "drop", "cards": [low[0]]}
	var half := pack.size() * 0.5
	x = value(a, b, _sum(hands[0]) + half * AVG, _sum(hands[1]) + half * AVG, hands[0].size() + half, hands[1].size() + half, true)
	e[1] += x
	e[2] += 1
