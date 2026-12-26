extends RefCounted
## Broadside: the rules, with no scene in them (table.gd is the table you see).
## Poker between two fleets of four, one ship of every size, that face each other
## ship by ship.
##
## The ships are dealt like cards: of the three of every size one goes to each
## side and one is left over, and each side may throw one of its four back for it.
##
## A round: a new pack is dealt, three open cards that all ships share and eight
## for each hand. You may discard up to LIMIT cards for new ones, once. It has two
## turns: in the first you put a card behind every ship, open, in the second one
## face down. The three open cards and its own two are a ship's hand of poker.
## After each turn both sides raise as many battles as they like. A battle is
## worth one hit, and one more for each turn in which it was raised; whoever folds
## takes a single hit and is out of it. Then all cards turn over, and the better
## hand hits the ship opposite. HULL hits sink a ship, NEEDS ships sunk win. Every
## ship has one special move a match (ships.gd), made when all cards are down, and
## a side may make one of them a round.
##
## Who acts is `turn`, on what is `phase`; `late`: it is turn two:
##   pick     {k: "pick", ship: the one of your four to throw back, or -1}
##   first    {k: "change", cards} at most once, then {k: "lay", cards: one a battle}
##   raise    {k: "raise", ships: lanes, or none}, player 0 and then player 1
##   answer   to those raises: {k: "answer", fold: the lanes of `asked` you leave}
##   second   {k: "lay", cards: one for each battle nobody left}
##   ready    player 1 may make a move now; {k: "ready"}
##   raise    and answer, as before
##   done     the battles are settled: {k: "deal"} starts the next round
## and in ready and the late raise {k: "move", ship, at}, a special move.
##
## A card is an int: suit * 13 + rank, rank 0 (a two) to 12 (an ace). The match is
## a seed and a list of moves (`log`), so any match can be played again. A
## computer opponent never sees this object, only view().

const Ships := preload("res://src/broadside/ships.gd")
const FLEET := 4
const HULL := 3
const NEEDS := 3
const HAND := 8
const LIMIT := 3                 # cards to discard, once a round
const ROUNDS := 15               # a match that isn't won by then goes to the better fleet
const VERSION := 7               # of the rules: a match saved under others can't go on
const SUITS := ["Hearts", "Diamonds", "Clubs", "Spades"]
const RANKS := ["2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K", "A"]
const KINDS := ["High card", "Pair", "Two pairs", "Three of a kind", "Straight", "Flush", "Full house", "Four of a kind", "Straight flush"]
const KIND := 371293             # 13^5: from one kind of hand to the next in score()

class Ship extends RefCounted:
	var id := ""
	var cls := ""
	var hull := HULL
	var spent := false               # its move is made
	var fx := ""                     # what its move does this round: "gun", "devour", "wide"
	var more: Array = []             # the open cards it hatched

	func _init(id_ := ""):
		id = id_
		cls = str(Ships.CARDS[id_].cls) if id_ != "" else ""

	func copy() -> Ship:
		var s := Ship.new(id)
		s.hull = hull
		s.spent = spent
		s.fx = fx
		s.more = more.duplicate()
		return s

var fleets: Array = [[], []]
var hands: Array = [[], []]
var laid: Array = [[], []]       # by player and lane: the open card, then the one face down
var board: Array = []            # the three open cards
var pack: Array = []             # the first is drawn next
var gone: Array = [[], []]       # what each has thrown away this round
var lost: Array = []             # and what a move destroyed, for all to see
var spare: Array = []            # by size: the ship nobody was dealt
var raises: Array = [{}, {}]     # by turn: lane -> who raised it
var asked: Array = []            # the lanes just raised, that wait for an answer
var late := false                # turn two
var folds := {}                  # lane -> who folded
var spy := [false, false]        # sees all their cards
var moved := [false, false]      # has made a special move this round
var changed := false             # has discarded this round
var phase := "pick"
var turn := 0
var round_ := 0
var over := false
var seed_ := 0
var log: Array = []
var told: Array = []             # what the last move did, for the table: see play()
var _set := {}

static func suit(c: int) -> int:
	return c / 13

static func card_name(c: int) -> String:
	return "%s of %s" % [RANKS[c % 13], SUITS[c / 13]]

# ------------------------------------------------------------ hands of poker

## Five cards as one number: the kind of hand first, then its cards.
static func score(l: Array) -> int:
	var q: Array = []
	var flush := true
	for c in l:
		q.append(c % 13)
		flush = flush and c / 13 == l[0] / 13
	q.sort()
	var by: Array = []               # how many of a rank * 16 + the rank
	var n := 1
	for i in range(5):
		if i < 4 and q[i] == q[i + 1]:
			n += 1
		else:
			by.append(n * 16 + q[i])
			n = 1
	by.sort()
	by.reverse()
	var kind := 0
	var top := -1
	match by.size():
		5:
			if q[4] - q[0] == 4:
				top = q[4]
			elif q[4] == 12 and q[3] == 3:   # an ace also goes under a two
				top = 3
			kind = (8 if flush else 4) if top >= 0 else (5 if flush else 0)
		4: kind = 1
		3: kind = 3 if by[0] >= 48 else 2
		2: kind = 7 if by[0] >= 64 else 6
	var x := kind
	for i in range(5):
		x = x * 13 + ((top if i == 0 else 0) if top >= 0 else (by[i] % 16 if i < by.size() else 0))
	return x

static func kind_of(x: int) -> int:
	return mini(x / KIND, 8)

## What a ship makes with these two cards, or the ones that lie there.
func score_of(p: int, lane: int, cards: Array = laid[p][lane]) -> int:
	var s: Ship = fleets[p][lane]
	var l: Array = cards + s.more
	var best := 0
	for i in range(l.size()):
		for j in range(i):
			best = maxi(best, score(board + [l[i], l[j]]))
	return best + (KIND if s.fx == "devour" else 0)

# ------------------------------------------------------------ the match

## A new match. `set_` may fix things for the lesson and the tests: {fleets: [[ids],
## [ids]], pack: [the cards dealt first in round one]}. Without fleets they are dealt.
func start(sd: int, set_ := {}):
	seed_ = sd
	_set = set_
	log = []
	over = false
	round_ = 0
	phase = "pick"
	turn = 0
	fleets = [[], []]
	spare = []
	if set_.has("fleets"):
		fleets = set_.fleets.map(func(l): return l.map(func(id): return Ship.new(id)))
		_deal()
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([sd, "ships"])
	for cls in Ships.ORDER:
		var l: Array = Ships.of(cls)
		for p in range(2):
			fleets[p].append(Ship.new(l.pop_at(rng.randi() % l.size())))
		spare.append(l[0])

func picking() -> bool:
	return phase == "pick"

## The lanes in which both ships still fight.
func live() -> Array:
	return range(FLEET).filter(func(i): return i < fleets[0].size() and i < fleets[1].size() and fleets[0][i].hull > 0 and fleets[1][i].hull > 0)

## The battles that nobody has left this round.
func on() -> Array:
	return live().filter(func(i): return not folds.has(i))

## In how many turns this battle was raised.
func pushed(lane: int) -> int:
	return raises.filter(func(r): return r.has(lane)).size()

## The hits it is worth.
func stake(lane: int) -> int:
	return 1 + pushed(lane)

## May this battle still be raised in this turn?
func can_raise(lane: int) -> bool:
	return phase == "raise" and on().has(lane) and not raises[int(late)].has(lane)

## How many ships p has sunk.
func sunk(p: int) -> int:
	return fleets[1 - p].filter(func(s): return s.hull <= 0).size()

func hull(p: int) -> int:
	return fleets[p].reduce(func(n, s): return n + s.hull, 0)

## The next round: ships that are left close ranks, so each faces one of theirs.
func _deal():
	round_ += 1
	for p in range(2):
		fleets[p] = fleets[p].filter(func(s): return s.hull > 0) + fleets[p].filter(func(s): return s.hull <= 0)
		for s in fleets[p]:
			s.fx = ""
			s.more = []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_, round_])
	pack = range(52)
	for i in range(51, 0, -1):
		var j := rng.randi_range(0, i)
		var x = pack[i]
		pack[i] = pack[j]
		pack[j] = x
	if round_ == 1 and _set.has("pack"):
		pack = _set.pack + pack.filter(func(c): return not _set.pack.has(c))
	board = _take(3)
	hands = [_take(HAND), _take(HAND)]
	gone = [[], []]
	lost = []
	laid = [[[], [], [], []], [[], [], [], []]]
	raises = [{}, {}]
	asked = []
	late = false
	folds = {}
	spy = [false, false]
	moved = [false, false]
	changed = false
	phase = "first"
	turn = 0

func _take(n: int) -> Array:
	var l := pack.slice(0, n)
	pack = pack.slice(n)
	return l

# ------------------------------------------------------------ special moves

## Could p make the move of the ship in this lane now?
func can_move(p: int, lane: int) -> bool:
	return turn == p and why_not(p, lane) == ""

## Why p can't make it, or "".
func why_not(p: int, lane: int) -> String:
	var s: Ship = fleets[p][lane]
	if s.hull <= 0:
		return "It is sunk."
	if s.spent:
		return "Its move is spent. Each works once a match."
	if not live().has(lane):
		return "It has nobody to fight."
	if moved[p]:
		return "You have made a move this round. One a round."
	if folds.has(lane):
		return "That battle is folded."
	if not late or not phase in ["ready", "raise"]:
		return "Once all cards are down."
	return "It needs another ship to trade with." if Ships.CARDS[s.id].aim != "" and aims(p, lane).is_empty() else ""

## What its move may be aimed at: lanes, or places among the open cards.
func aims(p: int, lane: int) -> Array:
	match str(Ships.CARDS[fleets[p][lane].id].aim):
		"mine", "foe": return on().filter(func(i): return i != lane)
		"board": return [0, 1, 2]
	return []

func _move(p: int, lane: int, at: int):
	var s: Ship = fleets[p][lane]
	s.spent = true
	moved[p] = true
	var was := -1
	match s.id:
		"mistral": trade(p, lane, at)
		"pirate.grapnel": trade(1 - p, lane, at)
		"pirate.flenser":
			was = laid[1 - p][lane][0]
			laid[1 - p][lane][0] = laid[p][lane][0]
			laid[p][lane][0] = was
		"hunter.headsman": spy[p] = true
		"flint":
			was = laid[1 - p][lane][0]
			laid[1 - p][lane][0] = _take(1)[0]
			lost.append(was)
		"aurelia":
			was = board[at]
			board[at] = laid[p][lane][0]
			laid[p][lane][0] = was
		"vharr.cradle": s.more = _take(2)
		"worldbreaker":
			was = board[at]
			board[at] = _take(1)[0]
			lost.append(was)
		"pirate.gallowglass":
			var l := _take(3)
			l.sort_custom(func(a, b): return score_of(p, lane, [laid[p][lane][0], a]) > score_of(p, lane, [laid[p][lane][0], b]))
			gone[p] += [laid[p][lane][1]] + l.slice(1)
			laid[p][lane][1] = l[0]
		"culverin": s.fx = "gun"
		"titan.vharr": s.fx = "devour"
		"claymore": s.fx = "wide"
	told.append(["move", p, lane, at, s.id, was])

## Two ships of q change places, with their cards.
func trade(q: int, i: int, j: int):
	for l in [fleets[q], laid[q]]:
		var x = l[i]
		l[i] = l[j]
		l[j] = x

# ------------------------------------------------------------ playing

func legal(m: Dictionary) -> bool:
	if over:
		return false
	var l: Array = m.get("cards", [])
	for i in range(l.size()):
		if not hands[turn].has(l[i]) or l.find(l[i]) != i:
			return false
	var i := int(m.get("ship", -1))
	match str(m.get("k", "")):
		"pick": return phase == "pick" and i >= -1 and i < FLEET
		"change": return phase == "first" and not changed and l.size() <= LIMIT
		"lay": return phase in ["first", "second"] and l.size() == on().size()
		"move":
			return i >= 0 and i < FLEET and can_move(turn, i) and (Ships.CARDS[fleets[turn][i].id].aim == "" or aims(turn, i).has(int(m.get("at", -1))))
		"ready": return phase == "ready"
		"raise": return _lanes(m.get("ships"), can_raise)
		"answer": return phase == "answer" and _lanes(m.get("fold"), asked.has)
		"deal": return phase == "done"
	return false

func _lanes(l, fits: Callable) -> bool:
	return l is Array and range(l.size()).all(func(n): return l.find(l[n]) == n and fits.call(l[n])) and phase in ["raise", "answer"]

## Make a move. `told` then says what happened, in order: [what, player, ...]:
## ["pick", p, the ship thrown back or "", the new one], ["change", p, cards, the new ones], ["lay", p], ["open"] (both have
## laid: their open cards show), ["move", p, lane, at, ship, the card that was
## there], ["raise", p, lane] and ["stay" or "fold", p, lane] for each battle, ["settle", settle()],
## ["round"], ["over"].
func play(m: Dictionary) -> bool:
	if not legal(m):
		return false
	var p := turn
	var i := int(m.get("ship", -1))
	told = []
	log.append(m.duplicate(true))
	match str(m.k):
		"pick":
			var was := ""
			if i >= 0:
				was = fleets[p][i].id
				fleets[p][i] = Ship.new(spare[i])
				spare[i] = was
			told.append(["pick", p, was, fleets[p][i].id if i >= 0 else ""])
			turn = 1 - p
			if p == 1:
				_deal()
				told.append(["round"])
		"change":
			var got := _take(m.cards.size())
			hands[p] = hands[p].filter(func(c): return not m.cards.has(c)) + got
			gone[p] += m.cards
			changed = true
			told.append(["change", p, m.cards.duplicate(), got])
		"lay":
			var l := on()
			for n in range(l.size()):
				laid[p][l[n]].append(m.cards[n])
				hands[p].erase(m.cards[n])
			told.append(["lay", p])
			changed = false
			turn = 1 - p
			if p == 1:
				told.append(["open"])
				if phase == "first":
					phase = "raise"
				else:
					phase = "ready"
					turn = 1
		"move":
			_move(p, i, int(m.get("at", -1)))
		"ready":
			phase = "raise"
			turn = 0
		"raise":
			for n in m.ships:
				raises[int(late)][n] = p
				told.append(["raise", p, n])
			asked = m.ships.filter(func(n): return can_fold(1 - p, n))
			if asked.is_empty():
				_raised(p)
			else:
				phase = "answer"
				turn = 1 - p
		"answer":
			for n in asked:
				if m.fold.has(n):
					folds[n] = p
				told.append(["fold" if m.fold.has(n) else "stay", p, n])
			_raised(1 - p)
		"deal":
			_deal()
			told.append(["round"])
	return true

## p has had its raise.
func _raised(p: int):
	asked = []
	phase = "raise"
	turn = 1
	if on().is_empty() or (p == 1 and late):
		_settle()
	elif p == 1:
		late = true
		phase = "second"
		turn = 0

## Nobody folds against the big gun.
func can_fold(p: int, lane: int) -> bool:
	return fleets[1 - p][lane].fx != "gun"

## All cards turn over, battle by battle: {lane, who (won, -1 level), folded (who,
## or -1), hits: taken by each, sc: both scores (0 with a card missing), beside: lanes a broadside reached}.
func _settle():
	phase = "done"
	turn = 0
	for lane in live():
		if not live().has(lane):         # a broadside got there first
			continue
		var f: Array = [fleets[0][lane], fleets[1][lane]]
		var r := {"lane": lane, "who": -1, "folded": int(folds.get(lane, -1)), "hits": [0, 0], "sc": range(2).map(func(p): return score_of(p, lane) if laid[p][lane].size() > 1 else 0), "beside": []}
		if r.folded >= 0:
			r.hits[r.folded] = 1
			f[r.folded].hull = maxi(0, f[r.folded].hull - 1)
		elif r.sc[0] != r.sc[1]:
			var w := 0 if r.sc[0] > r.sc[1] else 1
			r.who = w
			r.hits[1 - w] = stake(lane) + (1 if f[w].fx == "gun" else 0)
			f[1 - w].hull = maxi(0, f[1 - w].hull - r.hits[1 - w])
			if f[w].fx == "wide":
				for i in [lane - 1, lane + 1]:
					if i >= 0 and i < FLEET and fleets[1 - w][i].hull > 0:
						fleets[1 - w][i].hull -= 1
						r.beside.append(i)
		told.append(["settle", r])
	over = winner() >= 0 or round_ >= ROUNDS
	if over:
		told.append(["over"])

## Who has won: 0, 1, or -1 for nobody (yet). When both sink their third in one
## round it is whoever sank more, then whoever has more hull; level, you play on.
func winner() -> int:
	var a := sunk(0)
	var b := sunk(1)
	if maxi(a, b) < NEEDS and round_ < ROUNDS:
		return -1
	if a != b:
		return 0 if a > b else 1
	return -1 if hull(0) == hull(1) else (0 if hull(0) > hull(1) else 1)

func result() -> Dictionary:
	return {"winner": winner(), "sunk": [sunk(0), sunk(1)], "hull": [hull(0), hull(1)], "rounds": round_}

# ------------------------------------------------------------ what a player sees

## Does p see card n behind ship `lane` of the other side?
func sees(p: int, lane: int, n: int) -> bool:
	return spy[p] or (n == 0 and phase != "first") or (phase == "done" and not folds.has(lane))

## What player p may know, and all a computer opponent is ever given: the match
## with the cards it can't see blanked out (-1), and no pack, seed or log.
func view(p: int):
	var v = new()
	for k in ["board", "lost", "raises", "asked", "late", "folds", "spy", "moved", "changed", "phase", "turn", "round_", "over"]:
		var x = get(k)
		v.set(k, x.duplicate(true) if x is Array or x is Dictionary else x)
	v.fleets = fleets.map(func(f): return f.map(func(s): return s.copy()))
	v.hands[p] = hands[p].duplicate()
	v.gone[p] = gone[p].duplicate()
	v.laid = laid.duplicate(true)
	for lane in range(laid[1 - p].size()):
		for n in range(laid[1 - p][lane].size()):
			if not sees(p, lane, n):
				v.laid[1 - p][lane][n] = -1
	return v

## All 52 cards, wherever they are; a test counts them.
func all_cards() -> Array:
	var l: Array = pack + board + lost + hands[0] + hands[1] + gone[0] + gone[1]
	for p in range(2):
		for q in laid[p]:
			l += q
		for s in fleets[p]:
			l += s.more
	return l

# ------------------------------------------------------------------- saving

func save() -> Dictionary:
	return {"v": VERSION, "seed": seed_, "log": log.duplicate(true)}

## Play a saved match up to where it was. False when it no longer fits (the
## rules or the ships have changed since).
func load_(s: Dictionary, set_ := {}) -> bool:
	if int(s.get("v", 1)) != VERSION or not s.has("seed") or not s.get("log") is Array:
		return false
	start(int(s.seed), set_)
	for m in s.log:
		if not m is Dictionary:
			return false
		var q := {"k": str(m.get("k", ""))}
		if m.has("cards"):
			q.cards = Array(m.cards).map(func(c): return int(c))
		for x in ["ships", "fold"]:
			if m.has(x):
				q[x] = Array(m[x]).map(func(n): return int(n))
		for x in ["ship", "at"]:
			if m.has(x):
				q[x] = int(m[x])
		if not play(q):
			return false
	return true
