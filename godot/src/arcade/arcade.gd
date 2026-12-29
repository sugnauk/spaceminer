extends RefCounted
## The old machines and pool tables that stand about in stations and cities
## (`g.arcade`): which games there are, where they stand, and the best scores.
## They are for fun: they cost nothing and pay nothing, but for darts (darts_table.gd), played for fun or for money. A machine up close is
## machine.gd, a game a file of its own (swarm.gd is the pattern); the pool table is
## pool_table.gd, its rules pool.gd.
##
## The shooting galleries (gallery.gd, gallery_table.gd) keep their best scores here too.
##
## State: S.arcade (store): {best: {"<place>/<game>": your best there}, tried: [games you have played],
## pool: [won, lost], darts: [won, lost], put: what lies on the match of darts under way}

const Swarm := preload("res://src/arcade/swarm.gd")
const Rock := preload("res://src/arcade/rock.gd")
const Hull := preload("res://src/arcade/hull.gd")
const Haul := preload("res://src/arcade/haul.gd")
const PoolTable := preload("res://src/arcade/pool_table.gd")
const DartsSpot := preload("res://src/arcade/darts_spot.gd")
const Machine := preload("res://src/arcade/machine.gd")
const HomeReels := preload("res://src/casino/home_reels.gd")
const Decor := preload("res://src/stations/decor.gd")
const GAMES := {
	"swarm": {"script": Swarm, "name": "Swarm Watch", "model": "vx_ar_swarm", "body": Color("#2a2148"), "trim": Color("#a07cff"), "other": Color("#5fe08a"), "dark": Color("#070812"),
		"badge": Swarm.PICS.mite[0], "par": 3600},
	"rock": {"script": Rock, "name": "Loose Rock", "model": "vx_ar_rock", "body": Color("#1c2b52"), "trim": Color("#8fb4ff"), "other": Color("#f4f1e6"), "dark": Color("#05070f"),
		"badge": Rock.GUN, "par": 9000},
	"hull": {"script": Hull, "name": "Bulkhead", "model": "vx_ar_hull", "body": Color("#5a1f22"), "trim": Color("#f2604f"), "other": Color("#ffce5c"), "dark": Color("#0b0b12"),
		"badge": ["rr.rr.rr", ".yy.yy.y", "gg.gg.gg"], "par": 3000},
	"haul": {"script": Haul, "name": "Long Haul", "model": "vx_ar_haul", "body": Color("#4a3324"), "trim": Color("#3fb8b0"), "other": Color("#ffce5c"), "dark": Color("#080b14"),
		"badge": Haul.HEAD, "par": 2400}}
const GALLERY := {"stall": {"name": "Shooting gallery", "par": 900}, "cans": {"name": "Cans on a fence", "par": 420}}      # gallery.gd
const NAMES := ["DAG", "ROOK", "MIRA", "TOVE", "OSK", "PELL", "JUNO", "HOB", "SELA", "KIT", "VEX", "BRAM", "NIX", "ODA", "FINN", "LUX"]
const PIECES := {"reel_home": "reels", "arcade_home": "swarm", "pool_home": "pool"}      # what you can put in your base or ship (stations/decor.gd) -> what you play at it
const REACH := 20.0              # from its edge
const KEEP := 6                  # how many a list holds

var g
var store_key := "arcade"

func _init(game):
	g = game

func store_default() -> Dictionary:
	return {"best": {}, "tried": [], "pool": [0, 0], "darts": [0, 0], "put": 0}

func st() -> Dictionary:
	return g.stores.section(self)

## The best scores on one machine: the people round there, and you.
func board(id: String, place: String) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = hash([id, place])
	var out: Array = []
	var names := NAMES.duplicate()
	var top: float = float((GAMES if GAMES.has(id) else GALLERY)[id].par) * r.randf_range(0.8, 1.5)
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

## Who you play at a table: always the same one there.
func player(place: String) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = hash([place, "pool"])
	return {"name": str(NAMES[r.randi() % NAMES.size()]).capitalize(), "skill": r.randf_range(0.15, 0.9)}

func pooled(won: bool):
	st().pool[0 if won else 1] = int(st().pool[0 if won else 1]) + 1

## Who throws at a place's dartboard: always the same one there, and not who plays pool.
## most: what they would put on a match, more the better they are.
func thrower(place: String) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = hash([place, "darts"])
	var l: Array = NAMES.filter(func(n): return n.capitalize() != player(place).name)
	var skill := r.randf_range(0.1, 0.85)
	return {"name": str(l[r.randi() % l.size()]).capitalize(), "skill": skill, "most": [100, 250, 500, 1000][int(skill * 4.0)],
		"wear": DartsSpot.WEAR[r.randi() % DartsSpot.WEAR.size()], "seed": r.randi() % 997}

## Both put in n: yours leaves your account until the match is done.
func darts_bet(n: int):
	darts_back()
	g.S.credits = float(g.S.credits) - n
	st()["put"] = n

## A match that never was (or that the game was shut on): your money back.
func darts_back():
	g.S.credits = float(g.S.credits) + int(st().get("put", 0))
	st()["put"] = 0

## Returns what you are paid.
func darts_done(won: bool) -> int:
	var l: Array = st().get_or_add("darts", [0, 0])
	l[0 if won else 1] = int(l[0 if won else 1]) + 1
	var pay := int(st().get("put", 0)) * (2 if won else 0)
	g.S.credits = float(g.S.credits) + pay
	st()["put"] = 0
	return pay

func title(kind: String) -> String:
	if kind == "darts":
		return "Darts"
	if GALLERY.has(kind):
		return GALLERY[kind].name
	return "Pool" if kind == "pool" else str(GAMES[kind].name)

func screen(kind: String, place: String) -> Control:
	return PoolTable.new(g, place) if kind == "pool" else Machine.new(g, kind, place)

## The piece you placed that you stand at, as a thing to use, or null (as broadside/table.gd near()).
func near(ui, p: Vector2):
	if ui == null or ui.active or not ui.here():
		return null
	for e in g.decor.st().placed:
		if not PIECES.has(str(e.key)) or not ui.mine(e):
			continue
		var r := Decor.solid(e, ui.tiles_of(e))
		if r.grow(REACH).has_point(p):
			var k: String = PIECES[e.key]
			return {"kind": "play", "p": r.get_center(), "game": k, "label": "Play " + (str(g.casino.GAMES.reels.name) if k == "reels" else title(k).to_lower() if k == "pool" else title(k))}
	return null

## The screen of a piece at home. The reels there run on tokens, not money.
func at_home(k: String) -> Control:
	return HomeReels.table(g) if k == "reels" else screen(k, "home")

## Dev: straight to a machine or a table (-- --demo --arcade [game or pool]).
func dev_open(args: PackedStringArray):
	var over := CanvasLayer.new()
	over.layer = 90
	g.add_child(over)
	var m := screen(args[0] if args.size() > 0 and (GAMES.has(args[0]) or args[0] == "pool") else "swarm", "dev")
	over.add_child(m)
	g.ui.touch_ctrl.set_process_input(false)      # you are in space here, and its pad would take every tap
	m.closed.connect(func():
		g.ui.touch_ctrl.set_process_input(true)
		over.queue_free())
