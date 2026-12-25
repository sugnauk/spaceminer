extends RefCounted
## The Broadside cup (`g.broadside.cup`): a tournament that goes from station to
## station. Eight players, three rounds, one lost match and you are out. What
## goes up on the deck is cup_deck.gd, the board with the names cup_page.gd.
##
## The other matches of a round are decided once you have played yours, by how
## well the two play (chance()), from a number kept in the save.
##
## State: S.broadside.cup = {n, cur: {n, si, kind, deck, t0, t1, field: [eight
## ids, "you" one of them], rounds: [[who came through]...], prize: a ship id},
## won: {kind: times}}.

const Ships := preload("res://src/broadside/ships.gd")
const People := preload("res://src/broadside/people.gd")

const YOU := "you"
const ROUNDS := ["Quarter-final", "Semi-final", "Final"]
const FACE := 3 * 13 + 10        # yours, among the picture cards
## Each kind of cup: what you pay to enter, and what the winner is paid.
const KINDS := {
	"dock": {"name": "The Dockside Cup", "fee": 200, "purse": 1500},
	"lanes": {"name": "The Lanes Cup", "fee": 1000, "purse": 8000},
	"captains": {"name": "The Captains' Cup", "fee": 2500, "purse": 20000},
}
## How often the first beats the second (docs/BROADSIDE.md, measured).
const SKILL := {"casual": 0.0, "regular": 0.6, "veteran": 1.25, "master": 2.2}

var g
var table                        # table.gd

func _init(game, t):
	g = game
	table = t

func st() -> Dictionary:
	var s: Dictionary = table.st()
	if not s.has("cup"):
		s.cup = {"n": 0, "cur": {}, "won": {}}
	return s.cup

func cur() -> Dictionary:
	return st().cur

static func chance(a: String, b: String) -> float:
	return 1.0 / (1.0 + exp(SKILL[People.who(b).level] - SKILL[People.who(a).level]))

## A cup at this system. Everybody else who plays comes, and where they sit is drawn.
func plan(kind: String, si: int, deck: String, prize: String, seed_: int) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = seed_
	var l: Array = People.LIST.keys()
	for i in range(l.size() - 1, 0, -1):
		var j := r.randi_range(0, i)
		var x = l[i]
		l[i] = l[j]
		l[j] = x
	l.insert(r.randi_range(0, 7), YOU)
	st().n = int(st().n) + 1
	st().cur = {"n": int(st().n), "si": si, "kind": kind, "deck": deck, "field": l, "rounds": [], "prize": prize, "seed": seed_}
	return cur()

## Who plays in round i (0 the quarter-finals), in pairs.
func round_(i: int) -> Array:
	if i == 0:
		return cur().field
	return cur().rounds[i - 1] if cur().rounds.size() >= i else []

func now() -> int:
	return cur().rounds.size()

## Are you still in it?
func still_in() -> bool:
	return round_(now()).has(YOU)

## Who you meet next, "" when it is over for you.
func foe() -> String:
	var l := round_(now())
	var i := l.find(YOU)
	return str(l[i ^ 1]) if i >= 0 and l.size() > 1 else ""

## Your match of this round is over: the others are too.
func played(won: bool):
	var c := cur()
	var r := RandomNumberGenerator.new()
	r.seed = hash([int(c.seed), now()])
	var l := round_(now())
	var on: Array = []
	for i in range(0, l.size(), 2):
		var a := str(l[i])
		var b := str(l[i + 1])
		var u := r.randf()
		if a == YOU or b == YOU:
			on.append(YOU if won else (b if a == YOU else a))
		else:
			on.append(a if u < chance(a, b) else b)
	c.rounds.append(on)
