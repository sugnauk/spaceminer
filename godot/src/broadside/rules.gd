extends RefCounted
## Broadside: the rules, with no scene in them (table.gd is the table you see).
## Two fleets of four face each other ship by ship. One shared pack of 52 cards.
## A turn is two orders, any two of: PLAY a card, or several of one rank, on one
## of your ships; DISCARD as many cards as you like and draw as many (the first
## of a turn is free); FIRE a ship that holds all four suits at the ship opposite;
## SWAP the places of two of your ships. After an order you draw back to five. A ship that fires sinks the
## other if it is stronger, and that order was free; if not, it shoots off one of
## their cards there, which one is your choice. Three sunk wins. When neither
## side can do any more, whoever leads more battles wins; level on those, whoever
## sank more; then the greater power in all.
##
## The fleets are picked from ten ships on the table, a ship in turn, into any
## battle you have free: face a ship of theirs, or open a new battle. Every size
## hunts another (HUNTS): a ship that faces its prey is worth HUNT more. Then
## each of you may change cards of the first hand, once.
##
## A card is an int: suit * 13 + rank, rank 0 (a two) to 12 (an ace, worth 14).
## A move is a Dictionary: {k: "pick", id, ship: the battle}, {k: "hand", cards}
## (the first hand; none keeps it), {k: "play", cards, ship}, {k: "dump", cards}
## (discard), {k: "fire", ship, card: the one to shoot off, or -1}, {k: "swap",
## ship, with}, {k: "pass"} (enough for this turn).
##
## The match is a seed and a list of moves (`log`), so any match can be played
## again. A computer opponent never sees this object, only view().

const Ships := preload("res://src/broadside/ships.gd")
const HAND := 5
const FLEET := 4
const POOL := 10                 # ships on the table to pick from
const PICKS := [1, 0, 0, 1, 0, 1, 1, 0]      # who takes a ship when: 0 whoever starts the match
const ORDERS := 2                # a turn
const OPENS := 1                 # but one in the very first turn, for who starts has an edge
const SWAPS := 2                 # a match, each
const HUNTS := {"S": "XL", "M": "S", "L": "M", "XL": "L"}     # small ships swarm the giants, and so on down
const HUNT := 8
const SUNK := 500.0              # the lead of a ship that sank its foe
const VERSION := 4               # of the rules: a match saved under others can't go on
const SUITS := ["Hearts", "Diamonds", "Clubs", "Spades"]
const SYSTEMS := ["Reactors", "Shields", "Weapons", "Engines"]
const RANKS := ["2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K", "A"]

## One ship on the table and all that has been played on it.
class Ship extends RefCounted:
	var id := ""
	var ab := ""                     # its ability (ships.gd ABILITIES)
	var n := 0                       # the number in it
	var suit := -1                   # the suit in it
	var cls := ""                    # its size
	var hunt := 0                    # what it gains from facing its prey
	var base := 0
	var sum := 0                     # its cards, with what the ability adds to each
	var extra := 0                   # what the ability has earned apart from cards
	var plays := 0
	var ranks := 0                   # a bit a rank it holds
	var seen := 0                    # a bit a suit it holds, and so is barred from
	var used := false                # a once-a-match ability is spent
	var held: Array = []             # [card, what it is worth here], as they came
	var last := 0                    # how many of them the last play brought
	var shot := false                # it has fired this turn
	var done := 0                    # 1: it sank the ship opposite, -1: it is sunk

	func copy() -> Ship:
		var s := Ship.new()
		s.id = id; s.ab = ab; s.n = n; s.suit = suit; s.base = base; s.sum = sum; s.extra = extra
		s.cls = cls; s.hunt = hunt; s.plays = plays; s.ranks = ranks; s.seen = seen; s.used = used; s.last = last; s.done = done; s.shot = shot
		s.held = held.duplicate()
		return s

	func power() -> int:
		var p := base + sum + extra + hunt
		match ab:
			"variety": p += n * ((seen & 1) + (seen >> 1 & 1) + (seen >> 2 & 1) + (seen >> 3 & 1))
			"cargo":
				if held.size() >= 4:
					p += n
		return p

	## What one card is worth on it.
	func worth(c: int) -> int:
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
			"first":
				if plays == 0: v += n
		return v

	## May it take these cards (all of one rank) now?
	func takes(l: Array) -> bool:
		if done != 0:
			return false
		match ab:
			"few":
				if plays >= n: return false
			"single":
				if l.size() > 1: return false
			"proud":
				if l[0] % 13 + 2 < n: return false
		for c in l:
			if bars(c / 13):
				return ab == "ignore" and not used and l.size() == 1
		return true

	## Is this suit barred, as things are?
	func bars(q: int) -> bool:
		return seen >> q & 1 and not (ab == "free" and q == suit)

	func suits() -> int:
		return (seen & 1) + (seen >> 1 & 1) + (seen >> 2 & 1) + (seen >> 3 & 1)

	## Can anything still be added to it?
	func open() -> bool:
		if done != 0 or (ab == "few" and plays >= n):
			return false
		return seen != 15 or (ab == "ignore" and not used) or ab == "free"

	## About how many more cards it has room for.
	func room() -> float:
		if done != 0:
			return 0.0
		var x := 4.0 - suits()
		match ab:
			"ignore":
				if not used: x += 0.8
			"free": x += 1.0
			"few": x = minf(x, (n - plays) * 1.2)
		return x

	## Has it all it needs to fire now?
	func ready() -> bool:
		return seen == 15 and done == 0 and not shot

	## Is it stronger than the ship opposite?
	func beats(foe: Ship) -> bool:
		return power() > foe.power() or (power() == foe.power() and ab == "ties" and foe.ab != "ties")

	## Lay cards on it. True: that filled it, and it may fire. `foe` is opposite.
	func lay(l: Array, foe: Ship) -> bool:
		var was := seen
		if ab == "ignore" and bars(l[0] / 13):
			used = true
		var i := 0
		for c in l:
			var w: int = worth(c) if ab != "first" or i == 0 else c % 13 + 2
			i += 1
			seen |= 1 << (c / 13)
			if ab == "late" and was != 15 and seen == 15 and i == l.size():
				w += n
			held.append([c, w])
			sum += w
		match ab:
			"pair":
				if l.size() == 2: extra += n
			"raid":
				if foe != null and foe.ranks >> (l[0] % 13) & 1:
					extra = mini(extra + 2 * l.size(), n)
			"grow": extra = mini(extra + n, 6)
		ranks |= 1 << (l[0] % 13)
		plays += 1
		last = l.size()
		return was != 15 and seen == 15

	## Its broadside. -1: the ship opposite is sunk; -2: there was nothing to
	## hit; else the card it shot off: `card`, or their best.
	func fire(foe: Ship, card := -1) -> int:
		shot = true
		if beats(foe):
			done = 1
			foe.done = -1
			return -1
		return foe.lose(card)

	## A card is shot off, and that suit is free again.
	func lose(card := -1) -> int:
		if held.is_empty():
			return -2
		var i := 0
		for j in range(held.size()):
			if held[j][0] == card:
				i = j
				break
			if held[j][1] > held[i][1]:
				i = j
		var e: Array = held.pop_at(i)
		last = 0
		sum -= int(e[1])
		seen = 0
		ranks = 0
		for q in held:
			seen |= 1 << (int(q[0]) / 13)
			ranks |= 1 << (int(q[0]) % 13)
		return e[0]

var pool: Array = []             # the ships to pick from: ids, "" for one that is taken
var fleets: Array = [[], []]
var hands: Array = [[], []]
var pack: Array = []             # the last is drawn next
var bin: Array = [[], []]        # face down, by who put them there
var wreck: Array = []            # shot off, for all to see
var swaps: Array = [0, 0]        # how many each has left
var orders := ORDERS             # left this turn
var dumped := false              # this turn's free discard is spent
var opening := 0                 # how many still look over their first hand
var turn := 0
var first := 0
var over := false
var seed_ := 0
var deck := "galactic"
var log: Array = []
var told: Array = []             # what the last move did, for the table: see play()
var tally := {"plays": [0, 0], "cards": [0, 0], "combos": [0, 0], "fired": [0, 0], "sunk": [0, 0], "dumps": [0, 0], "gone": [0, 0], "swaps": [0, 0], "passes": [0, 0], "turns": 0}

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
	s.cls = "XL" if d.cls == "X" else str(d.cls)
	s.base = d.base
	return s

## A new match. `set_` may fix things for the tutorial and the tests:
## {fleets: [[ids], [ids]], pack: [cards], first: 0 or 1, pick: true}. With
## `pick` the ships lie on the table and the two of you take turns (picker()),
## and then each looks over the first hand.
func start(sd: int, deck_ := "galactic", set_ := {}):
	seed_ = sd
	deck = deck_
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	pack = range(52)
	_mix(pack, rng)
	var docks: Array = Ships.deck(deck).duplicate()
	_mix(docks, rng)
	first = rng.randi_range(0, 1)
	first = int(set_.get("first", first))
	turn = first
	swaps = [SWAPS, SWAPS]
	orders = OPENS
	opening = 0
	if set_.has("pack"):
		var top: Array = set_.pack.duplicate()
		top.reverse()
		pack = pack.filter(func(c): return not top.has(c)) + top
	fleets = [[], []]
	hands = [[], []]
	pool = docks.slice(0, POOL) if set_.get("pick", false) else []
	for i in range(FLEET if pool.is_empty() else 0):
		for p in range(2):
			fleets[p].append(make(docks.pop_back()))
	if set_.has("fleets"):
		fleets = set_.fleets.map(func(l): return l.map(func(id): return make(id)))
	for i in range(HAND):
		for p in range(2):
			hands[p].append(pack.pop_back())
	if picking():
		fleets = [[null, null, null, null], [null, null, null, null]]
		turn = picker()
	else:
		for f in range(fleets[0].size()):
			_meet(f)

## The ships it was picked from, as they lay; [] when they were dealt.
func table() -> Array:
	var l: Array = pool.duplicate()
	for e in log:
		if str(e.k) == "pick":
			l[int(e.at)] = str(e.id)
	return l

func picking() -> bool:
	return not pool.is_empty() and taken() < FLEET * 2

## How many ships are taken, by one side or by both.
func taken(p := -1) -> int:
	var n := 0
	for q in range(2):
		if p < 0 or q == p:
			n += fleets[q].filter(func(s): return s != null).size()
	return n

## Who takes a ship now.
func picker() -> int:
	return first if PICKS[taken()] == 0 else 1 - first

static func _mix(l: Array, rng: RandomNumberGenerator):
	for i in range(l.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var x = l[i]
		l[i] = l[j]
		l[j] = x

## Who hunts whom in battle i.
func _prey(i: int):
	for p in range(2):
		fleets[p][i].hunt = HUNT if hunts(fleets[p][i], fleets[1 - p][i]) else 0

## The two ships of a new battle see each other.
func _meet(i: int):
	_prey(i)
	for p in range(2):
		var s: Ship = fleets[p][i]
		if s.ab == "underdog" and fleets[1 - p][i].base > s.base:
			s.extra += s.n
		if s.ab == "swarm":
			s.extra = s.n * fleets[p].size()

static func hunts(a: Ship, b: Ship) -> bool:
	return HUNTS.get(a.cls, "-") == b.cls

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
	if picking():
		return out
	for q in sets(hands[p]):
		for i in range(fleets[p].size()):
			if fleets[p][i].takes(q):
				out.append({"k": "play", "cards": q, "ship": i})
	return out

## The shots p could fire now: one if it sinks, else one a card of theirs.
func shots(p: int) -> Array:
	var out: Array = []
	for i in range(fleets[p].size()):
		var s: Ship = fleets[p][i]
		if not s.ready():
			continue
		var foe: Ship = fleets[1 - p][i]
		if s.beats(foe):
			out.append({"k": "fire", "cards": [], "ship": i, "card": -1})
		else:
			for e in foe.held:
				out.append({"k": "fire", "cards": [], "ship": i, "card": int(e[0])})
	return out

func switches(p: int) -> Array:
	var out: Array = []
	if int(swaps[p]) > 0 and not picking():
		for i in range(fleets[p].size()):
			for j in range(i + 1, fleets[p].size()):
				if fleets[p][i].done == 0 and fleets[p][j].done == 0:
					out.append({"k": "swap", "cards": [], "ship": i, "with": j})
	return out

## May the turn end here? Not before the first order, unless nothing can be done.
func can_pass() -> bool:
	return not over and not picking() and opening == 0 and (orders < (ORDERS if tally.turns > 0 else OPENS) or ((final() or hands[turn].is_empty()) and plays(turn).is_empty() and shots(turn).is_empty()))

func legal(m: Dictionary) -> bool:
	if over:
		return false
	var l: Array = m.get("cards", [])
	var h: Array = hands[turn]
	for i in range(l.size()):
		if not h.has(l[i]) or l.find(l[i]) != i:
			return false
	var k := str(m.get("k", ""))
	var i := int(m.get("ship", -1))
	if picking():
		return k == "pick" and l.is_empty() and str(m.get("id", "")) != "" and pool.has(str(m.id)) and i >= 0 and i < FLEET and fleets[turn][i] == null
	if opening > 0:
		return k == "hand"
	match k:
		"play":
			return not l.is_empty() and i >= 0 and i < fleets[turn].size() and l.all(func(c): return c % 13 == l[0] % 13) and fleets[turn][i].takes(l)
		"dump": return not l.is_empty()
		"fire": return l.is_empty() and shots(turn).any(func(q): return q.ship == i and (q.card == -1 or q.card == int(m.get("card", -1))))
		"swap": return l.is_empty() and switches(turn).any(func(q): return (q.ship == i and q.with == int(m.get("with", -1))) or (q.with == i and q.ship == int(m.get("with", -1))))
		"pass": return l.is_empty() and can_pass()
	return false

## What the player whose turn it is may do; of the ways to discard, one card and
## the whole hand stand for all of them.
func moves() -> Array:
	if over:
		return []
	if picking():
		var out: Array = []
		for id in pool:
			for i in range(FLEET):
				if id != "" and fleets[turn][i] == null:
					out.append({"k": "pick", "cards": [], "id": id, "ship": i})
		return out
	if opening > 0:
		return [{"k": "hand", "cards": []}]
	var out := plays(turn) + shots(turn) + switches(turn)
	for c in hands[turn]:
		out.append({"k": "dump", "cards": [c]})
	if hands[turn].size() > 1:
		out.append({"k": "dump", "cards": hands[turn].duplicate()})
	if can_pass():
		out.append({"k": "pass", "cards": []})
	return out

## Make a move. `told` then says what happened, in order: [what, player, ...]:
## ["play", p, ship, cards], ["fire", p, ship, the card shot off or -1 for sunk],
## ["swap", p, ship, ship], ["bin", p, how many], ["draw", p, cards], ["final"],
## ["again", p] (that order was free), ["turn", whose it is now], ["over"].
func play(m: Dictionary) -> bool:
	if not legal(m):
		return false
	var p := turn
	told = []
	log.append(m.duplicate(true))
	var l: Array = m.get("cards", [])
	if m.k == "pick":
		log[-1].at = pool.find(str(m.id))
		pool[log[-1].at] = ""
		fleets[p][int(m.ship)] = make(str(m.id))
		told.append(["pick", p, str(m.id)])
		if picking():
			turn = picker()
		else:                        # both fleets stand: whoever starts, starts
			turn = first
			opening = 2
			for i in range(FLEET):
				_meet(i)
		return true
	if m.k == "hand":                # they go under the pack once you have drawn
		for c in l:
			hands[p].erase(c)
		if not l.is_empty():
			told.append(["hand", p, l.size()])
		_draw(p)
		for c in l:
			pack.push_front(c)
		opening -= 1
		turn = 1 - p
		return true
	for c in l:
		hands[p].erase(c)
	var again := false
	match str(m.k):
		"play":
			var i := int(m.ship)
			var s: Ship = fleets[p][i]
			var full := s.lay(l, fleets[1 - p][i])
			told.append(["play", p, i, l.duplicate()])
			if full:
				told.append(["full", p, i])
			tally.plays[p] += 1
			tally.cards[p] += l.size()
			if l.size() > 1:
				tally.combos[p] += 1
			for q in fleets[p]:
				if q != s and q.ab == "carrier" and q.done == 0:
					q.extra = mini(q.extra + 1, q.n)
		"dump":
			if dumped or final():
				bin[p].append_array(l)
			told.append(["bin", p, l.size()])
			tally.dumps[p] += 1
			tally.gone[p] += l.size()
			_binned(l.size())
			for s in fleets[p]:
				if s.ab == "smuggle" and s.done == 0:
					s.extra = mini(s.extra + 2, s.n)
		"fire":
			again = _fire(p, int(m.ship), int(m.get("card", -1)))
		"swap":
			var i := int(m.ship)
			var j := int(m.with)
			var s: Ship = fleets[p][i]
			fleets[p][i] = fleets[p][j]
			fleets[p][j] = s
			swaps[p] -= 1
			tally.swaps[p] += 1
			_prey(i)
			_prey(j)
			told.append(["swap", p, i, j])
		"pass":
			tally.passes[p] += 1
			orders = 0
	_draw(p)
	if m.k == "dump" and not dumped:
		if not final() or not l.is_empty() and not bin[p].has(l[0]):
			for c in l:              # under the pack: they come back at the end
				pack.push_front(c)
		dumped = true
	elif again:
		told.append(["again", p])
	elif orders > 0:
		orders -= 1
	_next(p)
	return true

func _fire(p: int, i: int, card: int) -> bool:
	var c: int = fleets[p][i].fire(fleets[1 - p][i], card)
	told.append(["fire", p, i, c])
	tally.fired[p] += 1
	if c >= 0:
		wreck.append(c)
		_binned(1)
	if c != -1:
		return false
	tally.sunk[p] += 1
	for q in fleets[1 - p]:
		if q.ab == "swarm" and q.done == 0:
			q.extra -= q.n
	return true

## Whose turn it is now, or the end.
func _next(p: int):
	if sunk(p) * 2 > fleets[p].size() or (not can_go(p) and not can_go(1 - p)):
		over = true
		told.append(["over"])
		return
	if orders > 0 and can_go(p):
		return
	tally.turns += 1
	orders = ORDERS
	dumped = false
	for s in fleets[p]:
		s.shot = false
	if can_go(1 - p):                # else they wait, and you play on alone
		turn = 1 - p
	told.append(["turn", turn])

## How many ships p has sunk.
func sunk(p: int) -> int:
	return fleets[p].filter(func(s): return s != null and s.done == 1).size()

## Is there anything p could still do to change the battles? A ship that has
## fired this turn may fire again in the next.
func can_go(p: int) -> bool:
	for i in range(fleets[p].size()):
		var s: Ship = fleets[p][i]
		if s.done == 0 and s.seen == 15 and (s.beats(fleets[1 - p][i]) or not fleets[1 - p][i].held.is_empty()):
			return true
	if final():
		return not plays(p).is_empty()
	return not hands[p].is_empty() and fleets[p].any(func(s): return s.open())

func _binned(k: int):
	for f in fleets:
		for s in f:
			if s.ab == "salvage" and s.done == 0:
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
	for i in range(mini(fleets[0].size(), fleets[1].size())):
		out.append(edge(fleets[0][i], fleets[1][i]) if fleets[0][i] != null and fleets[1][i] != null else 0.0)
	return out

## a's lead over b; a level battle goes to a ship that wins ties.
static func edge(a: Ship, b: Ship) -> float:
	if a.done != 0:
		return a.done * SUNK
	var d := float(a.power() - b.power())
	if d == 0.0 and (a.ab == "ties") != (b.ab == "ties"):
		return 0.5 if a.ab == "ties" else -0.5
	return d

## {score: [a, b], sunk: [a, b], power: [a, b], winner: 0, 1 or -1 for a draw,
## tie: level on battles, so by ships sunk, and level on those by power}
func result() -> Dictionary:
	var sc := [0, 0]
	for d in leads():
		if d != 0.0:
			sc[0 if d > 0.0 else 1] += 1
	var pw := [0, 0]
	for p in range(2):
		for s in fleets[p]:          # sunk or not
			pw[p] += s.power() if s != null else 0
	var w := -1
	if sc[0] != sc[1]:
		w = 0 if sc[0] > sc[1] else 1
	elif sunk(0) != sunk(1):
		w = 0 if sunk(0) > sunk(1) else 1
	elif pw[0] != pw[1]:
		w = 0 if pw[0] > pw[1] else 1
	return {"score": sc, "sunk": [sunk(0), sunk(1)], "power": pw, "winner": w, "tie": sc[0] == sc[1]}

## What player p may know, and all a computer opponent is ever given: its own
## hand and what it threw away, both fleets, and how many cards are elsewhere.
func view(p: int) -> Dictionary:
	var unseen := {}
	for c in range(52):
		unseen[c] = true
	for c in hands[p] + bin[p] + wreck:
		unseen.erase(c)
	for f in fleets:
		for s in f:
			if s != null:
				for e in s.held:
					unseen.erase(e[0])
	var look := func(s): return s.copy() if s != null else null
	return {"hand": hands[p].duplicate(), "mine": fleets[p].map(look), "foes": fleets[1 - p].map(look),
		"foe_hand": hands[1 - p].size(), "pack": pack.size(), "binned": bin[1 - p].size(), "swaps": [swaps[p], swaps[1 - p]], "orders": orders, "free": not dumped,
		"opening": opening > 0, "pass": can_pass(), "unseen": unseen.keys(), "final": final(), "pool": pool.filter(func(id): return id != "") if picking() else []}

## All 52 cards, wherever they are; a test counts them.
func all_cards() -> Array:
	var l: Array = pack + hands[0] + hands[1] + bin[0] + bin[1] + wreck
	for f in fleets:
		for s in f:
			if s != null:
				l.append_array(s.held.map(func(e): return e[0]))
	return l

# ------------------------------------------------------------------- saving

func save() -> Dictionary:
	return {"v": VERSION, "seed": seed_, "deck": deck, "pick": not pool.is_empty(), "log": log.duplicate(true)}

## Play a saved match up to where it was. False when it no longer fits (the
## cards of the ships have changed since).
func load_(s: Dictionary, set_ := {}) -> bool:
	if int(s.get("v", 1)) != VERSION or not s.has("seed") or not s.get("log") is Array:
		return false
	start(int(s.seed), str(s.get("deck", "galactic")), {"pick": bool(s.get("pick", false))}.merged(set_, true))
	for m in s.log:
		if not m is Dictionary:
			return false
		var q := {"k": str(m.get("k", "")), "cards": Array(m.get("cards", [])).map(func(c): return int(c))}
		for x in ["ship", "with", "card"]:
			if m.has(x):
				q[x] = int(m[x])
		if m.has("id"):
			q.id = str(m.id)
		if not play(q):
			return false
	return true
