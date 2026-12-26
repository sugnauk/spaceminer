extends RefCounted
## Redline, the rules: every card you take heats the reactor, and the closest to
## 21 without going over wins. Picture cards are ten, an ace one or eleven.
## An ace and a ten at once is a perfect burn and pays three for two; the house
## draws to 16 and stands on every 17. You may double on two cards, and split a
## pair once. A fresh pack of six decks for every hand, so nothing is worth counting.
##
## A card is an int as in Broadside: suit * 13 + rank, rank 0 (a two) to 12 (an ace).

const TOP := 21
const STAND := 17

var hands: Array = []            # yours: {cards, bet, done, doubled}
var house: Array = []
var at := 0                      # the hand you are playing
var over := false
var bag: Array = []              # what is still to come, last first
var paid := 0.0                  # what it all gives back

func start(bet: float, seed_: int):
	bag = []
	for i in range(312):
		bag.append(i % 52)
	var r := RandomNumberGenerator.new()
	r.seed = seed_
	for i in range(bag.size() - 1, 0, -1):
		var j := r.randi_range(0, i)
		var c: int = bag[i]
		bag[i] = bag[j]
		bag[j] = c
	bag = bag.slice(0, 60)       # more than any hand can need
	hands = [{"cards": [bag.pop_back(), bag.pop_back()], "bet": bet, "done": false, "doubled": false}]
	house = [bag.pop_back(), bag.pop_back()]
	at = 0
	over = false
	paid = 0.0
	if perfect(house) or perfect(hands[0].cards):
		hands[0].done = true
		_settle()

static func worth(c: int) -> int:
	var r := c % 13
	return 11 if r == 12 else mini(r + 2, 10)

static func heat(cards: Array) -> int:
	var n := 0
	var aces := 0
	for c in cards:
		n += worth(c)
		aces += 1 if int(c) % 13 == 12 else 0
	while n > TOP and aces > 0:
		n -= 10
		aces -= 1
	return n

## An ace in it still counts as eleven.
static func soft(cards: Array) -> bool:
	var low := 0
	for c in cards:
		low += 1 if int(c) % 13 == 12 else worth(c)
	return heat(cards) != low

static func perfect(cards: Array) -> bool:
	return cards.size() == 2 and heat(cards) == TOP

func hand() -> Dictionary:
	return hands[at]

func can_double() -> bool:
	return not over and hand().cards.size() == 2

func can_split() -> bool:
	return not over and hands.size() == 1 and hand().cards.size() == 2 and worth(hand().cards[0]) == worth(hand().cards[1])

func hit():
	if over:
		return
	hand().cards.append(bag.pop_back())
	if heat(hand().cards) >= TOP:
		_next()

func stand():
	if not over:
		_next()

## Twice the bet for one more card. Its cost is the table's to take.
func double_up():
	if not can_double():
		return
	hand().bet *= 2.0
	hand().doubled = true
	hand().cards.append(bag.pop_back())
	_next()

func split():
	if not can_split():
		return
	var h := hand()
	var c: int = h.cards.pop_back()
	hands.append({"cards": [c, bag.pop_back()], "bet": h.bet, "done": false, "doubled": false})
	h.cards.append(bag.pop_back())
	if heat(h.cards) == TOP:
		_next()

func _next():
	hands[at].done = true
	while at < hands.size() - 1:
		at += 1
		if heat(hands[at].cards) < TOP:
			return
		hands[at].done = true
	if hands.any(func(h): return heat(h.cards) <= TOP):
		while heat(house) < STAND:
			house.append(bag.pop_back())
	_settle()

func _settle():
	over = true
	paid = 0.0
	for h in hands:
		h.back = _back(h)
		paid += float(h.back)

func _back(h: Dictionary) -> float:
	var me := heat(h.cards)
	var it := heat(house)
	var mine := perfect(h.cards) and hands.size() == 1
	if mine or perfect(house):
		return h.bet if mine and perfect(house) else (floorf(float(h.bet) * 2.5) if mine else 0.0)
	if me > TOP:
		return 0.0
	return h.bet * 2.0 if it > TOP or me > it else (h.bet if me == it else 0.0)

## What to do by the book (the tests play it many times over): "hit", "stand", "double" or "split".
func book() -> String:
	var c: Array = hand().cards
	var n := heat(c)
	var up := worth(house[0])
	if can_split():
		var p := worth(c[0])
		if p in [11, 8] or (p in [2, 3, 7] and up <= 7) or (p == 6 and up <= 6) or (p == 9 and not up in [7, 10, 11]):
			return "split"
	if soft(c):
		if can_double() and n in [16, 17, 18] and up in [4, 5, 6]:
			return "double"
		return "stand" if n >= 19 or (n == 18 and up <= 8) else "hit"
	if can_double() and ((n == 11 and up < 11) or (n == 10 and up < 10) or (n == 9 and up in [3, 4, 5, 6])):
		return "double"
	return "stand" if n >= 17 or (n >= 13 and up <= 6) or (n == 12 and up in [4, 5, 6]) else "hit"

func save() -> Dictionary:
	return {"hands": hands.duplicate(true), "house": house.duplicate(), "at": at, "over": over, "bag": bag.duplicate(), "paid": paid}

func load_(d: Dictionary) -> bool:
	if not d.has("hands") or (d.hands as Array).is_empty() or (d.house as Array).size() < 2:
		return false
	var whole := func(l): return l.map(func(x): return int(x))
	hands = d.hands.duplicate(true)
	for h in hands:
		h.cards = whole.call(h.cards)
	house = whole.call(d.house)
	bag = whole.call(d.bag)
	at = int(d.at)
	over = bool(d.over)
	paid = float(d.paid)
	return true
