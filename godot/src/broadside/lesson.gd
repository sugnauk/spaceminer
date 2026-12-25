extends RefCounted
## The first match of Broadside (board.gd): dealt from a fixed pack, a step at a
## time, then a short match of your own to the end. Nothing is played for and
## nothing is saved.

const Rules := preload("res://src/broadside/rules.gd")
const SET := {"first": 0, "fleets": [["sparrow", "outrider", "packhorse"], ["halyard", "concord.cruiser", "rust.cruiser"]], "docks": ["kestrel", "prospector"],
	"pack": [5, 3, 50, 32, 20, 13, 33, 9, 40, 43, 15, 18, 36, 42, 8, 12, 17, 28, 11, 45, 7, 26, 22, 47, 4, 27]}
## what: the move to make; say: [large, small]; reply: what the other side does.
const STEPS := [
	{"what": {"k": "play", "cards": [50], "ship": 0}, "say": ["Three battles", "Each ship fights the one it faces. Win more of them. Tap the king, then your first ship."], "reply": {"k": "play", "cards": [9], "ship": 0}},
	{"what": {"k": "play", "cards": [33, 20], "ship": 0}, "say": ["Two at once", "That ship took spades, so spades are barred there now. Tap both nines and play them on it together."], "reply": {"k": "play", "cards": [32], "ship": 1}},
	{"what": {"k": "dump", "cards": [40]}, "say": ["Jettison", "Your three is worth little. Press Jettison, tap the three, press again: you draw another card and still play."], "reply": {}},
	{"what": {"k": "play", "cards": [12], "ship": 1}, "say": ["An ace!", "Worth 14, the most there is. Put it on your second ship and take the lead there."], "reply": {"k": "play", "cards": [43], "ship": 2}},
	{"what": {"k": "call", "cards": [15, 42]}, "say": ["Reinforce", "Two weak cards can bring both sides a new ship. Press Reinforce, tap the four and the five, press again."], "reply": {}}]

var b                            # board.gd
var at := 0
var left := {}                   # what the other side does next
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
		left = {}
		return
	if step().is_empty():
		free += 1
		return
	left = step().reply
	at += 1

func reply() -> Dictionary:
	return left

func words() -> Array:
	if b.m.over or b.show_i >= 0 or b.m.turn == 1 or b.note_t > 0.0:
		return []
	if not step().is_empty():
		return step().say
	if b.m.final():
		return ["Final hand", "No more cards come. Play out what you hold; then the fleets fire."]
	if free < 2:
		return ["Your match", "The rest is yours. Try to lead in more battles when the pack runs out."]
	return []

func finished():
	b.table.st().taught = true
