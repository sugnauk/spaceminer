extends RefCounted
## The first match of Broadside (board.gd): dealt from a fixed pack, a step at a
## time, then a short match of your own to the end. Nothing is played for and
## nothing is saved.

const Rules := preload("res://src/broadside/rules.gd")
const SET := {"first": 0, "fleets": [["sparrow", "outrider", "packhorse", "unit.hauler"], ["halyard", "concord.cruiser", "rust.cruiser", "vharr.cruiser"]],
	"pack": [50, 9, 33, 32, 20, 5, 28, 40, 44, 17, 47, 43, 22, 29, 15, 12, 45, 3, 24, 37, 8, 19, 30, 41, 0, 26, 48, 11]}
## what: the move to make; say: [large, small]; reply: what the other side does.
const STEPS := [
	{"what": {"k": "play", "cards": [50], "ship": 0}, "say": ["Four battles", "Each ship faces another. Tap the king, then your first ship: it grows by 13."], "reply": {"k": "play", "cards": [9], "ship": 0}},
	{"what": {"k": "play", "cards": [33, 20], "ship": 0}, "say": ["Two at once", "A ship has a place for each suit. Tap both nines and play them there together."], "reply": {"k": "play", "cards": [32], "ship": 1}},
	{"what": {"k": "dump", "cards": [28]}, "say": ["One heart short", "You hold no heart. Tap Jettison, then the four, then Throw it: you draw another and still play."], "reply": {}},
	{"what": {"k": "play", "cards": [12], "ship": 0}, "say": ["Fire!", "An ace of hearts. Play it there: a full ship fires, and sinks what is weaker."], "reply": {}}]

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
		return ["Last cards", "The pack is empty. Play out what you hold."]
	if free < 2:
		return ["You go again", "Every ship you sink gives you another turn. Sink three to win."]
	return []

func finished():
	b.table.st().taught = true
