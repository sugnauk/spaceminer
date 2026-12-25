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
## veteran  weighs Jettisons, matching cards kept back and what is left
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
	"raider": {"fire": 0.03, "combo": -0.005},
	"miner": {"combo": 0.02, "dump": -0.01},
	"merchant": {"dump": 0.012},
	"officer": {"lead": 0.02},
	"legend": {"read": true}}
const AVG := 8.0                 # an average card
const THINK := 1.1               # s of work a master spends at most
const TRUST := 0.3               # and how much its first sight counts beside them
const SHOT := 9.0                # power: what being about to fire is worth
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
	match str(m.k):
		"play":
			var i: int = m.ship
			a = a.duplicate()
			b = b.duplicate()
			_lay(a, b, i, l)
	var foe: float = st.foe_sum if st.foe_sum >= 0.0 else st.foe_hand * avg
	var left := pack - got
	if st.has("sets"):               # what it keeps for a play of several cards
		rest += st.sets * _pairing(st.hand, l)
	var kept: float = st.hand.size() - l.size() + got
	var half := left * 0.5
	# the other side moves next, and draws first
	return value(a, b, rest + (got + half) * avg, foe + half * avg, kept + half, st.foe_hand + half, wise)

## A play in copies of the fleets. True: a ship was sunk.
static func _lay(a: Array, b: Array, i: int, l: Array) -> bool:
	var s: Rules.Ship = a[i].copy()
	a[i] = s
	var full := s.lay(l, b[i])
	for j in range(a.size()):
		if j != i and a[j].ab == "carrier" and a[j].extra < a[j].n and a[j].done == 0:
			a[j] = a[j].copy()
			a[j].extra += 1
	if not full:
		return false
	b[i] = b[i].copy()
	return s.fire(b[i]) == -1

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
		if _way.has("fire") and _v.mine[m.ship].suits() + m.cards.size() >= 4:
			x += _way.fire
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
	for e in out:
		e[1] += rng.randfn(0.0, 1.0) * float(_lv.slip)
	out.sort_custom(func(a, b): return a[1] > b[1])
	return out

func think(v: Dictionary, level := "regular", way := "even"):
	_v = v
	_name = level
	_lv = LEVELS[level]
	_way = WAYS.get(way, {})
	_spent = 0
	if not v.pool.is_empty():
		_pick()
		return
	var l := _rate()
	best = l[0][0]
	odds = clampf(l[0][1], 0.0, 1.0)
	busy = bool(_lv.deep) and l.size() > 1 and str(best.k) != "drop"
	if busy:
		_top = l.slice(0, 4).map(func(e): return [e[0], 0.0, 0, e[1]])
		_next = 0

## Which ship to take: what it is worth by itself, what may come of it, how it
## goes with the hand, and how it stands against the ship it has to face, or
## against the best answer there is.
func _pick():
	busy = false
	var foe = _v.foes[_v.mine.size()] if _v.foes.size() > _v.mine.size() else null
	var hi := -INF
	var all: Array = _v.pool.map(func(id): return Rules.make(id))
	for s in all:
		var x := _worth(s, foe, _v.hand)
		if foe != null:
			x -= _worth(foe, s, [])
		elif _name != "casual":      # it leads: they answer with what suits them best
			var worst := INF
			for q in all:
				if q != s:
					worst = minf(worst, _worth(s, q, []) - _worth(q, s, []))
			x = x * 0.5 + worst * 0.5
		x += rng.randfn(0.0, 1.0) * {"casual": 6.0, "regular": 2.5, "veteran": 1.0, "master": 0.5}[_name]
		if x > hi:
			hi = x
			best = {"k": "pick", "cards": [], "id": s.id}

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
	var deep := 99 if pack.size() + mine.size() + foe.size() <= 9 else (4 if m.k != "dump" else 5)
	var mv := m
	var x := 0.0
	for t in range(deep):
		var h: Array = hands[side]
		for c in mv.cards:
			h.erase(c)
		var hot := false
		if mv.k == "play":
			hot = _lay(fl[side], fl[1 - side], mv.ship, mv.cards)
		while h.size() < Rules.HAND and not pack.is_empty():
			h.append(pack.pop_back())
		if mv.k != "dump" and not hot and not hands[1 - side].is_empty():
			side = 1 - side
		if hands[side].is_empty() or not fl[side].any(func(q): return q.open()):
			side = 1 - side
			if hands[side].is_empty() or not fl[side].any(func(q): return q.open()):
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
