extends RefCounted
## The first match of Broadside (board.gd): dealt from a fixed pack, a step at a
## time, then a short match of your own to the end. Nothing is played for and
## nothing is saved.

const Rules := preload("res://src/broadside/rules.gd")
const SET := {"first": 0, "fleets": [["sparrow", "outrider", "packhorse", "unit.hauler"], ["halyard", "concord.cruiser", "rust.cruiser", "vharr.cruiser"]],
	"pack": [50, 9, 33, 32, 20, 5, 28, 40, 44, 17, 47, 43, 22, 29, 12, 15, 45, 3, 24, 37, 8, 19, 30, 41, 0, 26, 48, 11]}
## what: the order to give; say: [large, small]; reply: what the other side does,
## an order after another (then its turn ends).
const STEPS := [
	{"what": {"k": "play", "cards": [50], "ship": 0}, "say": ["Four battles", "Each ship faces another. Click the king, then your first ship: it grows by 13."], "reply": [{"k": "play", "cards": [9], "ship": 0}]},
	{"what": {"k": "play", "cards": [33, 20], "ship": 0}, "say": ["Two orders", "From now on you have two orders a turn. A ship has a place for each suit: play both nines on the first ship together."], "reply": []},
	{"what": {"k": "dump", "cards": [28]}, "say": ["Discard", "One heart short. Click the four, then Discard: you draw another. The first discard of a turn costs no order."], "reply": []},
	{"what": {"k": "play", "cards": [12], "ship": 0}, "say": ["All four suits", "An ace of hearts! Play it on the first ship. A ship with all four suits can fire."], "reply": [{"k": "play", "cards": [32], "ship": 1}]},
	{"what": {"k": "fire", "cards": [], "ship": 0, "card": -1}, "say": ["Fire!", "You say when. Yours is stronger, so it sinks theirs: click Fire on the ship."], "reply": []}]

var b                            # board.gd
var at := 0
var left: Array = []             # what the other side does next
var free := 0                    # your own turns since the steps

func _init(board):
	b = board

static func deal() -> Rules:
	var m := Rules.new()
	m.start(1, "galactic", SET)
	m.pack = m.pack.slice(m.pack.size() - (SET.pack.size() - 10))     # a short match
	return m

func step() -> Dictionary:
	return STEPS[at] if at < STEPS.size() else {}

## May this card be picked now?
func may(c: int) -> bool:
	return step().is_empty() or step().what.cards.has(c)

func right(mv: Dictionary) -> bool:
	var s := step()
	if s.is_empty():
		return true
	var x: Array = mv.cards.duplicate()
	var y: Array = s.what.cards.duplicate()
	x.sort()
	y.sort()
	return mv.k == s.what.k and x == y and int(mv.get("ship", -1)) == int(s.what.get("ship", -1))

## Is a button there yet?
func shows(k: String) -> bool:
	return step().is_empty() or step().what.k == k

func played(p: int, _mv: Dictionary):
	if p == 1:
		left = left.slice(1)
		return
	if step().is_empty():
		free += 1
		return
	left = step().reply + ([{"k": "pass", "cards": []}] if not step().reply.is_empty() else [])
	at += 1

func reply() -> Dictionary:
	return left[0] if not left.is_empty() else {}

func words() -> Array:
	if b.m.over or b.show_i >= 0 or b.m.turn == 1 or b.note_t > 0.0:
		return []
	if not step().is_empty():
		return step().say
	if b.m.final():
		return ["Last cards", "The pack is empty. Play out what you hold."]
	if free < 2:
		return ["Your orders", "Sinking a ship costs no order. You can also swap two of your ships. Sink three to win."]
	return []

func finished():
	b.table.st().taught = true
