extends RefCounted
## Durak for two: the rules and the computer, with no scene in them
## (stations/card_table.gd is the table you sit at). 36 cards, six to a hand;
## the bottom card of the pack names the trump suit. One attacks with a card,
## the other beats it with a higher one of its suit or with a trump. The
## attacker may go on with cards of any rank that lies on the table. Beat them
## all and they are thrown away and you attack next; else you take the lot and
## are attacked again. Once the pack is gone, whoever is left with cards loses.
##
## A card is an int: suit * 9 + rank, rank 0 (a six) to 8 (an ace). A move is a
## card, or PASS: "done" for the attacker, "take" for the defender.
##
## The computer sees only what a player would: its hand, the table, what has
## been thrown away and the cards it watched you take up (`shown`). "hard"
## deals the rest out at random many times and plays each deal to the end, a
## few milliseconds a frame: think(), then step() until true, then `best`.

const PASS := -1
const HAND := 6
const RANKS := ["6", "7", "8", "9", "10", "J", "Q", "K", "A"]
const LEVELS := {
	"easy": {"name": "Easy", "slip": 0.35, "time": 0.0},
	"normal": {"name": "Normal", "slip": 0.0, "time": 0.0},
	"hard": {"name": "Hard", "slip": 0.0, "time": 1.2}}

var hands: Array = [[], []]
var deck: Array = []             # the first is the trump at the bottom, the last is drawn next
var trump := 0
var table: Array = []            # [the attack, what beat it or PASS]
var attacker := 0
var taking := false              # the defender has given up and may be thrown more
var room := HAND                 # how many attacks this round takes
var gone: Array = []             # thrown away
var shown: Array = [[], []]      # cards in a hand that the other saw go there
var result := PASS               # PASS while it goes on, 0 or 1 who won, 2 a draw
var last := ""                   # what ended the last round: "beaten" or "taken"

var rng := RandomNumberGenerator.new()
var busy := false
var best := PASS
var deals := 0
var _level := {}
var _spent := 0
var _tries: Array = []           # [move, won, played]
var _next := 0

static func suit(c: int) -> int:
	return c / 9

static func rank(c: int) -> int:
	return c % 9

func deal():
	deck = range(36)
	for i in range(35, 0, -1):
		var j := rng.randi_range(0, i)
		var x: int = deck[i]
		deck[i] = deck[j]
		deck[j] = x
	trump = suit(deck[0])
	hands = [[], []]
	shown = [[], []]
	table = []
	gone = []
	taking = false
	result = PASS
	last = ""
	busy = false
	for i in range(HAND):
		for p in range(2):
			hands[p].append(deck.pop_back())
	# the lowest trump attacks first
	attacker = rng.randi_range(0, 1)
	var low := 99
	for p in range(2):
		for c in hands[p]:
			if suit(c) == trump and rank(c) < low:
				low = rank(c)
				attacker = p
	room = HAND

## Whose turn it is.
func turn() -> int:
	return 1 - attacker if open() and not taking else attacker

## An attack nobody has beaten yet.
func open() -> bool:
	return not table.is_empty() and table.back()[1] == PASS

func beats(c: int, what: int) -> bool:
	return rank(c) > rank(what) if suit(c) == suit(what) else suit(c) == trump

func moves() -> Array:
	var out: Array = []
	if result != PASS:
		return out
	var me := turn()
	if me != attacker:
		for c in hands[me]:
			if beats(c, table.back()[0]):
				out.append(c)
		out.append(PASS)
		return out
	if table.is_empty():
		return hands[me].duplicate()
	if table.size() < room:
		var on := 0
		for t in table:
			on |= 1 << rank(t[0])
			if t[1] != PASS:
				on |= 1 << rank(t[1])
		for c in hands[me]:
			if on & (1 << rank(c)):
				out.append(c)
	out.append(PASS)
	return out

func play(m: int) -> bool:
	if not moves().has(m):
		return false
	_do(m)
	return true

func _do(m: int):
	var me := turn()
	if m != PASS:
		if table.is_empty():
			room = mini(HAND, hands[1 - me].size())
			last = ""
		hands[me].erase(m)
		shown[me].erase(m)
		if me == attacker:
			table.append([m, PASS])
		else:
			table.back()[1] = m
			if hands[me].is_empty() or table.size() >= room:
				_round_over(false)
				return
		if taking and (table.size() >= room or hands[me].is_empty()):
			_round_over(true)
	elif me != attacker:
		taking = true
		if table.size() >= room or hands[attacker].is_empty() or moves().size() == 1:
			_round_over(true)
	else:
		_round_over(taking)

func _round_over(taken: bool):
	var d := 1 - attacker
	for t in table:
		for c in t:
			if c == PASS:
				continue
			if taken:
				hands[d].append(c)
				shown[d].append(c)
			else:
				gone.append(c)
	table = []
	taking = false
	last = "taken" if taken else "beaten"
	for p in [attacker, d]:
		while hands[p].size() < HAND and not deck.is_empty():
			var c: int = deck.pop_back()
			hands[p].append(c)
			if deck.is_empty():
				shown[p].append(c)       # the trump lay open all along
	if not taken:
		attacker = d
	if deck.is_empty():
		if hands[0].is_empty() and hands[1].is_empty():
			result = 2
		elif hands[0].is_empty():
			result = 0
		elif hands[1].is_empty():
			result = 1

# ------------------------------------------------------------------- saving

func pack() -> Dictionary:
	return {"hands": hands.duplicate(true), "deck": deck.duplicate(), "trump": trump, "table": table.duplicate(true), "attacker": attacker,
		"taking": taking, "room": room, "gone": gone.duplicate(), "shown": shown.duplicate(true), "result": result, "last": last}

## Read a saved game back (JSON turns ints into floats). False when it is
## not a whole pack of cards.
func unpack(s: Dictionary) -> bool:
	if not (s.get("hands") is Array and s.get("table") is Array and s.get("deck") is Array and s.get("gone") is Array and s.get("shown") is Array) or s.hands.size() != 2 or s.shown.size() != 2:
		return false
	var ints := func(l): return Array(l).map(func(x): return int(x))
	hands = [ints.call(s.hands[0]), ints.call(s.hands[1])]
	shown = [ints.call(s.shown[0]), ints.call(s.shown[1])]
	deck = ints.call(s.deck)
	gone = ints.call(s.gone)
	table = s.table.map(func(t): return ints.call(t))
	trump = int(s.get("trump", 0))
	attacker = int(s.get("attacker", 0))
	taking = bool(s.get("taking", false))
	room = int(s.get("room", HAND))
	result = int(s.get("result", PASS))
	last = str(s.get("last", ""))
	var all: Array = hands[0] + hands[1] + deck + gone
	for t in table:
		all.append_array(t.filter(func(c): return c != PASS))
	all.sort()
	return all == range(36)

# ------------------------------------------------------------ the computer

## What a card is worth keeping: its rank, and trumps above all.
func worth(c: int) -> int:
	return rank(c) + (12 if suit(c) == trump else 0)

## A sound move without looking ahead.
func sound() -> int:
	var l := moves()
	if l.size() == 1:
		return l[0]
	var me := turn()
	var pick := PASS
	var low := 99
	for c in l:
		if c == PASS:
			continue
		var w := worth(c)
		if me == attacker and table.is_empty():
			for o in hands[me]:             # a pair can be thrown one after the other
				if o != c and rank(o) == rank(c) and suit(c) != trump:
					w -= 2
					break
		if w < low:
			low = w
			pick = c
	if table.is_empty():
		return pick
	var early := deck.size() > 6
	if me == attacker:
		# go on with what is cheap; trumps only at the end
		if taking:
			return pick if low < (7 if early else 12) else PASS
		return pick if low < (9 if early else 15) else PASS
	# take rather than spend a high trump early on
	if early and low >= 17 and table.size() <= 2:
		return PASS
	return pick

func think(level := "normal"):
	_level = LEVELS[level]
	_spent = 0
	deals = 0
	var l := moves()
	best = sound()
	if rng.randf() < float(_level.slip):
		best = l[rng.randi_range(0, l.size() - 1)]
	busy = float(_level.time) > 0.0 and l.size() > 1
	_tries = l.map(func(m): return [m, 0.0, 0])
	_next = 0

func stop():
	busy = false

## Carry on for up to this many microseconds. True once the move is chosen.
func step(budget: int) -> bool:
	if not busy:
		return true
	var t0 := Time.get_ticks_usec()
	while Time.get_ticks_usec() - t0 < budget:
		_try()
		if deals >= 600:
			break
	_spent += Time.get_ticks_usec() - t0
	if _spent > float(_level.time) * 1e6 or deals >= 600:
		var top := -1.0
		var by := sound()
		for t in _tries:
			var v: float = t[1] / maxf(t[2], 1.0) + (0.02 if t[0] == by else 0.0)
			if t[2] > 0 and v > top:
				top = v
				best = t[0]
		busy = false
	return not busy

var _guess                       # the deal being tried, the same for every move

## One deal of the cards it can't see, played out after one of its moves.
func _try():
	var me := turn()
	if _next == 0 or _guess == null:
		_guess = _deal_for(me)
	var t: Array = _tries[_next]
	_next = (_next + 1) % _tries.size()
	var c = get_script().new()
	c._as(_guess)
	c._do(t[0])
	var n := 0
	while c.result == PASS and n < 200:
		c._do(c.sound())
		n += 1
	t[1] += 1.0 if c.result == me else (0.5 if c.result == 2 or c.result == PASS else 0.0)
	t[2] += 1
	deals += 1

func _as(o):
	hands = [o.hands[0].duplicate(), o.hands[1].duplicate()]
	deck = o.deck.duplicate()
	table = o.table.duplicate(true)
	trump = o.trump
	attacker = o.attacker
	taking = o.taking
	room = o.room
	result = o.result

func _deal_for(me: int):
	var o = get_script().new()
	o._as(self)
	var you := 1 - me
	var sure: Array = shown[you]
	var hid: Array = hands[you].filter(func(c): return not sure.has(c))
	var n := hid.size()
	hid.append_array(deck.slice(1))       # the bottom card lies open
	for i in range(hid.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var x: int = hid[i]
		hid[i] = hid[j]
		hid[j] = x
	o.hands[you] = sure + hid.slice(0, n)
	o.deck = deck.slice(0, 1) + hid.slice(n)
	return o
