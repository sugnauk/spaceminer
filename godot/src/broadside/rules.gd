extends RefCounted
## Broadside: the rules, with no scene in them (table.gd is the table you see).
## Two fleets face each other ship by ship. One shared pack of 52 cards; on your
## turn you put a card, or several of one rank, on one of your ships and draw
## back to five. A ship never takes the suits of its last play twice running.
## Two cards face down call a new ship for each side; a Jettison swaps one card
## before you play. When the pack is gone both hands are played out, and whoever
## wins more of the ship battles wins.
##
## A card is an int: suit * 13 + rank, rank 0 (a two) to 12 (an ace, worth 14).
## A move is a Dictionary: {k: "play", cards, ship}, {k: "call", cards: [a, b]},
## {k: "dump", cards: [c]} (a Jettison: you still have to play), {k: "drop",
## cards: [c]} (only when nothing fits anywhere).
##
## The match is a seed and a list of moves (`log`), so any match can be played
## again. A computer opponent never sees this object, only view().

const Ships := preload("res://src/broadside/ships.gd")
const HAND := 5
const FLEET := 3
const MOST := 7                  # ships a side
const DUMPS := 3                 # Jettisons at the start; one more for every new ship
const SUITS := ["Hearts", "Diamonds", "Clubs", "Spades"]
const SYSTEMS := ["Reactors", "Shields", "Weapons", "Engines"]
const RANKS := ["2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K", "A"]

## One ship on the table and all that has been played on it.
class Ship extends RefCounted:
	var id := ""
	var ab := ""                     # its ability (ships.gd ABILITIES)
	var n := 0                       # the number in it
	var suit := -1                   # the suit in it
	var base := 0
	var sum := 0                     # its cards, with what the ability adds to each
	var extra := 0                   # what the ability has earned apart from cards
	var plays := 0
	var ranks := 0                   # a bit a rank it holds
	var lock := 0                    # a bit a suit it can't take next
	var seen := 0                    # a bit a suit it holds
	var used := false                # a once-a-match ability is spent
	var cards: Array = []            # [the cards of one play, ...]
	var count := 0

	func copy() -> Ship:
		var s := Ship.new()
		s.id = id; s.ab = ab; s.n = n; s.suit = suit; s.base = base; s.sum = sum; s.extra = extra
		s.plays = plays; s.ranks = ranks; s.lock = lock; s.seen = seen; s.used = used; s.count = count
		s.cards = cards.duplicate(true)
		return s

	func power() -> int:
		var p := base + sum + extra
		match ab:
			"variety": p += n * ((seen & 1) + (seen >> 1 & 1) + (seen >> 2 & 1) + (seen >> 3 & 1))
			"cargo":
				if count >= 4:
					p += n
		return p

	## What one card is worth on it.
	func worth(c: int, last: bool) -> int:
		var r := c % 13
		var v := r + 2
		match ab:
			"low":
				if r <= 3: v += n
			"ore":
				if r <= 2: v = n
			"suit":
				if c / 13 == suit: v += n
			"court":
				if r >= 9 and r <= 11: v += n
			"late":
				if last: v += n
			"first":
				if plays == 0 and count == 0: v += n
		return v

	## May it take these cards (all of one rank) now?
	func takes(l: Array) -> bool:
		match ab:
			"few":
				if plays >= n: return false
			"single":
				if l.size() > 1: return false
			"proud":
				if l[0] % 13 + 2 < n: return false
		if lock == 0:
			return true
		var bad := false
		for c in l:
			if lock >> (c / 13) & 1 and not (ab == "free" and c / 13 == suit):
				bad = true
		return not bad or (ab == "ignore" and not used)

	## Can anything still be added to it?
	func open() -> bool:
		if ab == "few" and plays >= n:
			return false
		return lock != 15 or (ab == "ignore" and not used) or ab == "free"

	## Lay cards on it: what that adds. `foe` is the ship opposite.
	func lay(l: Array, foe: Ship, last: bool) -> int:
		var was := power()
		if ab == "ignore" and not used:
			for c in l:
				if lock >> (c / 13) & 1:
					used = true
		var add := 0
		var i := 0
		lock = 0
		for c in l:
			add += worth(c, last) if ab != "first" or i == 0 else c % 13 + 2
			i += 1
			lock |= 1 << (c / 13)
		sum += add
		match ab:
			"pair":
				if l.size() == 2: extra += n
			"raid":
				if foe != null and foe.ranks >> (l[0] % 13) & 1:
					extra = mini(extra + 2 * l.size(), n)
			"grow": extra = mini(extra + n, n * 5)
		seen |= lock
		ranks |= 1 << (l[0] % 13)
		plays += 1
		count += l.size()
		cards.append(l.duplicate())
		return power() - was

var fleets: Array = [[], []]
var hands: Array = [[], []]
var pack: Array = []             # the last is drawn next
var docks: Array = []            # the ship cards still to come, the last is next
var bin: Array = [[], []]        # face down, by who put them there
var dumps: Array = [DUMPS, DUMPS]
var turn := 0
var first := 0
var dumped := false              # this turn's Jettison is spent
var over := false
var seed_ := 0
var deck := "galactic"
var log: Array = []
var told: Array = []             # what the last move did, for the table: see play()
var tally := {"plays": [0, 0], "cards": [0, 0], "combos": [0, 0], "calls": [0, 0], "dumps": [0, 0], "drops": [0, 0], "turns": 0}

static func value(c: int) -> int:
	return c % 13 + 2

static func suit(c: int) -> int:
	return c / 13

static func card_name(c: int) -> String:
	return "%s of %s" % [RANKS[c % 13], SUITS[c / 13]]

static func make(id: String) -> Ship:
	var d: Dictionary = Ships.card(id)
	var s := Ship.new()
	s.id = id
	s.ab = d.ab
	s.n = d.n
	s.suit = d.suit
	s.base = d.base
	return s

## A new match. `set_` may fix things for the tutorial and the tests:
## {fleets: [[ids], [ids]], docks: [ids], pack: [cards], first: 0 or 1}.
func start(sd: int, deck_ := "galactic", set_ := {}):
	seed_ = sd
	deck = deck_
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	pack = range(52)
	_mix(pack, rng)
	docks = Ships.deck(deck).duplicate()
	_mix(docks, rng)
	first = rng.randi_range(0, 1)
	first = int(set_.get("first", first))
	turn = first
	if set_.has("pack"):
		var top: Array = set_.pack.duplicate()
		top.reverse()
		pack = pack.filter(func(c): return not top.has(c)) + top
	if set_.has("docks"):
		var next: Array = set_.docks.duplicate()
		next.reverse()
		docks = docks.filter(func(c): return not next.has(c)) + next
	fleets = [[], []]
	hands = [[], []]
	for i in range(FLEET):
		for p in range(2):
			fleets[p].append(make(docks.pop_back()))
	if set_.has("fleets"):
		fleets = set_.fleets.map(func(l): return l.map(func(id): return make(id)))
	for i in range(HAND):
		for p in range(2):
			hands[p].append(pack.pop_back())
	for f in range(FLEET):
		_meet(f)

static func _mix(l: Array, rng: RandomNumberGenerator):
	for i in range(l.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var x = l[i]
		l[i] = l[j]
		l[j] = x

## The two ships of a new battle see each other.
func _meet(i: int):
	for p in range(2):
		var s: Ship = fleets[p][i]
		if s.ab == "underdog" and fleets[1 - p][i].base > s.base:
			s.extra += s.n
		for q in fleets[p]:
			if q.ab == "swarm":
				q.extra = mini(q.n * fleets[p].size(), q.n * MOST)

func final() -> bool:
	return pack.is_empty()

## Every set of cards of one rank in a hand.
static func sets(hand: Array) -> Array:
	var by := {}
	for c in hand:
		if not by.has(c % 13):
			by[c % 13] = []
		by[c % 13].append(c)
	var out: Array = []
	for r in by:
		var l: Array = by[r]
		for m in range(1, 1 << l.size()):
			var q: Array = []
			for i in range(l.size()):
				if m >> i & 1:
					q.append(l[i])
			out.append(q)
	return out

func plays(p: int) -> Array:
	var out: Array = []
	for q in sets(hands[p]):
		for i in range(fleets[p].size()):
			if fleets[p][i].takes(q):
				out.append({"k": "play", "cards": q, "ship": i})
	return out

func can_call(p: int) -> bool:
	return not over and turn == p and not dumped and not final() and fleets[p].size() < MOST and hands[p].size() >= 2 and docks.size() >= 2

func can_dump(p: int) -> bool:
	return not over and turn == p and not dumped and not final() and int(dumps[p]) > 0 and not hands[p].is_empty()

func legal(m: Dictionary) -> bool:
	if over:
		return false
	var l: Array = m.get("cards", [])
	var h: Array = hands[turn]
	for i in range(l.size()):
		if not h.has(l[i]) or l.find(l[i]) != i:
			return false
	match str(m.get("k", "")):
		"play":
			var i := int(m.get("ship", -1))
			return not l.is_empty() and i >= 0 and i < fleets[turn].size() and l.all(func(c): return c % 13 == l[0] % 13) and fleets[turn][i].takes(l)
		"call": return l.size() == 2 and can_call(turn)
		"dump": return l.size() == 1 and can_dump(turn)
		"drop": return l.size() == 1 and plays(turn).is_empty()
	return false

## Everything the player whose turn it is may do.
func moves() -> Array:
	if over:
		return []
	var h: Array = hands[turn]
	var out := plays(turn)
	if out.is_empty():
		for c in h:
			out.append({"k": "drop", "cards": [c]})
	if can_dump(turn):
		for c in h:
			out.append({"k": "dump", "cards": [c]})
	if can_call(turn):
		for i in range(h.size()):
			for j in range(i):
				out.append({"k": "call", "cards": [h[j], h[i]]})
	return out

## Make a move. `told` then says what happened, in order: [what, player, ...]:
## ["play", p, ship, cards, power added], ["bin", p, how many], ["ships", the
## new lane], ["draw", p, cards], ["final"], ["over"].
func play(m: Dictionary) -> bool:
	if not legal(m):
		return false
	var p := turn
	told = []
	log.append(m.duplicate(true))
	for c in m.cards:
		hands[p].erase(c)
	if m.k != "play":
		bin[p].append_array(m.cards)
		told.append(["bin", p, m.cards.size()])
		_binned(m.cards.size())
	match str(m.k):
		"play":
			var i := int(m.ship)
			var add: int = fleets[p][i].lay(m.cards, fleets[1 - p][i], final())
			told.append(["play", p, i, m.cards.duplicate(), add])
			tally.plays[p] += 1
			tally.cards[p] += m.cards.size()
			if m.cards.size() > 1:
				tally.combos[p] += 1
			for j in range(fleets[p].size()):
				var s: Ship = fleets[p][j]
				if j != i and s.ab == "carrier":
					s.extra = mini(s.extra + 1, s.n)
		"call":
			for q in range(2):
				fleets[q].append(make(docks.pop_back()))
				dumps[q] += 1
			_meet(fleets[p].size() - 1)
			tally.calls[p] += 1
			told.append(["ships", fleets[p].size() - 1])
		"dump":
			dumps[p] -= 1
			dumped = true
			tally.dumps[p] += 1
			for s in fleets[p]:
				if s.ab == "smuggle":
					s.extra = mini(s.extra + 2, s.n)
		"drop":
			tally.drops[p] += 1
	_draw(p)
	if m.k != "dump":
		dumped = false
		tally.turns += 1
		if not hands[1 - p].is_empty():
			turn = 1 - p
		elif hands[p].is_empty():
			over = true
			told.append(["over"])
	return true

func _binned(k: int):
	for f in fleets:
		for s in f:
			if s.ab == "salvage":
				s.extra = mini(s.extra + k, s.n)

func _draw(p: int):
	if final():
		return
	var got: Array = []
	while hands[p].size() < HAND and not pack.is_empty():
		var c: int = pack.pop_back()
		hands[p].append(c)
		got.append(c)
	if not got.is_empty():
		told.append(["draw", p, got])
	if pack.is_empty():
		told.append(["final"])

## How the battles stand: a number a lane, above 0 when player 0 is ahead.
func leads() -> Array:
	var out: Array = []
	for i in range(fleets[0].size()):
		out.append(edge(fleets[0][i], fleets[1][i]))
	return out

## a's lead over b; a level battle goes to a ship that wins ties.
static func edge(a: Ship, b: Ship) -> float:
	var d := float(a.power() - b.power())
	if d == 0.0 and (a.ab == "ties") != (b.ab == "ties"):
		return 0.5 if a.ab == "ties" else -0.5
	return d

## {score: [a, b], power: [a, b], winner: 0, 1 or -1 for a draw, tie: decided on power}
func result() -> Dictionary:
	var sc := [0, 0]
	for d in leads():
		if d != 0.0:
			sc[0 if d > 0.0 else 1] += 1
	var pw := [0, 0]
	for p in range(2):
		for s in fleets[p]:
			pw[p] += s.power()
	var w := -1
	if sc[0] != sc[1]:
		w = 0 if sc[0] > sc[1] else 1
	elif pw[0] != pw[1]:
		w = 0 if pw[0] > pw[1] else 1
	return {"score": sc, "power": pw, "winner": w, "tie": sc[0] == sc[1]}

## What player p may know, and all a computer opponent is ever given: its own
## hand and what it threw away, both fleets, and how many cards are elsewhere.
func view(p: int) -> Dictionary:
	var unseen := {}
	for c in range(52):
		unseen[c] = true
	for c in hands[p] + bin[p]:
		unseen.erase(c)
	for f in fleets:
		for s in f:
			for l in s.cards:
				for c in l:
					unseen.erase(c)
	return {"hand": hands[p].duplicate(), "mine": fleets[p].map(func(s): return s.copy()), "foes": fleets[1 - p].map(func(s): return s.copy()),
		"foe_hand": hands[1 - p].size(), "pack": pack.size(), "binned": bin[1 - p].size(), "dumps": [dumps[p], dumps[1 - p]], "dumped": dumped,
		"unseen": unseen.keys(), "ships_left": docks.size(), "final": final()}

## All 52 cards, wherever they are; a test counts them.
func all_cards() -> Array:
	var l: Array = pack + hands[0] + hands[1] + bin[0] + bin[1]
	for f in fleets:
		for s in f:
			for q in s.cards:
				l.append_array(q)
	return l

# ------------------------------------------------------------------- saving

func save() -> Dictionary:
	return {"seed": seed_, "deck": deck, "log": log.duplicate(true)}

## Play a saved match up to where it was. False when it no longer fits (the
## cards of the ships have changed since).
func load_(s: Dictionary, set_ := {}) -> bool:
	if not s.has("seed") or not s.get("log") is Array:
		return false
	start(int(s.seed), str(s.get("deck", "galactic")), set_)
	for m in s.log:
		if not m is Dictionary or not play({"k": str(m.get("k", "")), "cards": Array(m.get("cards", [])).map(func(c): return int(c)), "ship": int(m.get("ship", -1))}):
			return false
	return true
