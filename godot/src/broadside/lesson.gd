extends RefCounted
## The first match of Broadside (board.gd): fixed fleets and a fixed first deal,
## and at each step of the first rounds somebody tells you what to look for. You
## play it yourself, to the end. Nothing is played for and nothing is saved.

const Rules := preload("res://src/broadside/rules.gd")
const C := 26                    # clubs: add the rank less two
const S := 39                    # spades
## On the table a king, a nine and an eight. You hold a pair of nines, a king, a jack and
## a ten (a straight in the making) and three low cards to throw away.
const SET := {"fleets": [["flint", "hunter.headsman", "culverin", "titan.vharr"], ["mistral", "pirate.grapnel", "pirate.gallowglass", "claymore"]],
	"pack": [11, 13 + 7, C + 6, 7, S + 7, S + 11, C + 9, 13 + 8, 0, C + 1, S + 3, 13 + 6, C + 12, 4, S + 2, 13 + 2, C + 3, S + 10, 1, S + 12, C + 10, 13 + 5, S + 8]}
const SAY := {
	"change": "The three open cards count for every ship. Tap your 2, 3 and 5, then Discard.",
	"1lay": "Tap a card, then a ship. Kings and nines pair up with the middle already.",
	"1full": "They will see these four. Happy? Then tap Done.",
	"1raise": "Like a battle? Raise it: the loser takes two hits. A raise can also be a bluff.",
	"answer": "They raised. Stay in if the hand can be good. A fold costs one hit, and you are out of that battle.",
	"2lay": "A second card behind each ship, face down. The ship shows what hand it makes.",
	"2full": "Only you know these. Tap Done.",
	"2raise": "Raise once more, up to three hits. Pictures that glow are special moves: tap that ship.",
	"done": "Three hits sink a ship, three ships sunk win. The rest is yours to find out."}

var b                            # board.gd

func _init(board):
	b = board

static func deal() -> Rules:
	var m := Rules.new()
	m.start(7, SET)
	return m

func played():
	if b.m.round_ > 1:
		b.table.st().taught = true

## What to do now, in the first round; "" when you know.
func words() -> String:
	if b.m.round_ > 1:
		return ""
	var k: String = b.m.phase
	if b.doing() == "change":
		k = "change"
	elif b.doing() == "lay":
		k = ("2" if b.m.late else "1") + ("full" if b.full() else "lay")
	elif k == "raise":
		k = ("2" if b.m.late else "1") + k
	return SAY.get(k, "")

func finished():
	b.table.st().taught = true
