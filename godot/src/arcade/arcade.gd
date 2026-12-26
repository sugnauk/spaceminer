extends RefCounted
## The old machines and pool tables that stand about in stations and cities
## (`g.arcade`): which games there are, where they stand, and the best scores.
## They are for fun: they cost nothing and pay nothing. A machine up close is
## machine.gd, a game a file of its own (swarm.gd is the pattern).
##
## State: S.arcade (store): {best: {"<place>/<game>": your best there}, tried: [games you have played]}

const Swarm := preload("res://src/arcade/swarm.gd")
const Machine := preload("res://src/arcade/machine.gd")
const GAMES := {
	"swarm": {"script": Swarm, "name": "Swarm Watch", "model": "vx_ar_swarm", "body": Color("#2a2148"), "trim": Color("#a07cff"), "other": Color("#5fe08a"), "dark": Color("#070812"),
		"badge": Swarm.PICS.mite[0], "par": 3600}}
const NAMES := ["DAG", "ROOK", "MIRA", "TOVE", "OSK", "PELL", "JUNO", "HOB", "SELA", "KIT", "VEX", "BRAM", "NIX", "ODA", "FINN", "LUX"]
const KEEP := 6                  # how many a list holds

var g
var store_key := "arcade"

func _init(game):
	g = game

func store_default() -> Dictionary:
	return {"best": {}, "tried": []}

func st() -> Dictionary:
	return g.stores.section(self)

## The best scores on one machine: the people round there, and you.
func board(id: String, place: String) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = hash([id, place])
	var out: Array = []
	var names := NAMES.duplicate()
	var top: float = float(GAMES[id].par) * r.randf_range(0.8, 1.5)
	for i in range(KEEP):
		out.append({"name": names.pop_at(r.randi() % names.size()), "score": int(top * pow(0.74, i) / 10.0) * 10, "you": false})
	var mine := int(st().best.get(place + "/" + id, 0))
	if mine > 0:
		out.append({"name": "YOU", "score": mine, "you": true})
		out.sort_custom(func(a, b): return a.score > b.score or a.score == b.score and a.you)
		out.resize(KEEP)
	return out

## A game of yours is over. Returns the place it takes on the list, from 1; 0: none, or no better than before.
func played(id: String, place: String, score: int) -> int:
	if not st().tried.has(id):
		st().tried.append(id)
	var key := place + "/" + id
	if score <= int(st().best.get(key, 0)):
		return 0
	st().best[key] = score
	var l := board(id, place)
	for i in range(l.size()):
		if l[i].you:
			return i + 1
	return 0

## Dev: straight to a machine (-- --demo --arcade [game]).
func dev_open(args: PackedStringArray):
	var over := CanvasLayer.new()
	over.layer = 90
	g.add_child(over)
	var m := Machine.new(g, args[0] if args.size() > 0 and GAMES.has(args[0]) else "swarm", "dev")
	over.add_child(m)
	g.ui.touch_ctrl.set_process_input(false)      # you are in space here, and its pad would take every tap
	m.closed.connect(func():
		g.ui.touch_ctrl.set_process_input(true)
		over.queue_free())
