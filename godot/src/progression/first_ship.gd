extends RefCounted
## Your first ship, built up a part at a time (the Cruiser, db.starter).
##
## A new pilot is handed a hull that only flies. Each of the opening jobs
## (first_job.gd, led by guided_start.gd) earns one of PARTS, and it is fitted
## when you next dock. How many are on is the "stage"; it belongs to the pilot,
## not to the ship, so losing the ship loses none of it.
##
## The hull's row in content.json is the finished ship, and its `stages` say
## what differs before that. apply() lays the right one over the row, so
## everything that reads db.hull() just sees the ship as it is now, and swaps
## the model (voxel.gd `stands`).
##
## Until she is finished no ship is sold, rented or auctioned to you
## (sales_lock()), jobs ask for the part they need (job_lock()), and nobody
## attacks you before the guns are on (travel_events.gd lock()).
##
## State: S.first_ship (store). The default is the finished ship, so older
## saves have all of her; a new game sets stage 0 (begin()).

const Voxel := preload("res://src/art/voxel.gd")

## In the order they are earned: [id, name, what it does, where it goes on].
const PARTS := [
	["scan", "Scanner", "finds what nobody has marked", "on the ring behind the cockpit"],
	["mine", "Mining laser", "cuts ore out of rocks", "in the fork of the nose"],
	["guns", "Guns", "aim themselves, you pull the trigger", "in the brackets on the wings"],
	["hold", "Cargo holds", "double what she carries", "in the cradles along her sides"],
	["engine", "Main engine", "makes her a fast ship", "between the other two engines"],
]
const DONE := 5
const COL := Color("#7fe6ff")
## The part a job on the board needs. Anything not here can turn into a fight.
const NEEDS := {"deliver": "mine", "rare": "mine", "extract": "mine", "clear": "mine", "prospect": "mine"}

var g
var store_key := "first_ship"
var row := {}                   # the finished ship's row of content.json
var laid := -1                  # the stage laid over the row now

func _init(game):
	g = game

func store_default() -> Dictionary:
	return {"stage": DONE}

func st() -> Dictionary:
	return g.stores.section(self)

func stage() -> int:
	return clampi(int(st().get("stage", DONE)), 0, DONE)

func complete() -> bool:
	return stage() >= DONE

## Is this part on her? Every other ship has all it is meant to have.
func has(part: String) -> bool:
	return complete() or int(g.S.hull_id) != int(g.db.starter) or stage() > index(part)

func index(part: String) -> int:
	for i in range(PARTS.size()):
		if str(PARTS[i][0]) == part:
			return i
	return -1

func part_name(part: String) -> String:
	return str(PARTS[index(part)][1])

## The part that comes next ([] when she is finished).
func next() -> Array:
	return [] if complete() else PARTS[stage()]

# ------------------------------------------------------------------ building

func begin():
	set_stage(0)

func finish():
	set_stage(DONE)

func set_stage(n: int):
	st().stage = clampi(n, 0, DONE)
	apply()
	g.ship.compute()

## Bolt the next part on, with a word about it. Returns it ([] if none is left).
func fit_next() -> Array:
	var p := next()
	if p.is_empty():
		return p
	set_stage(stage() + 1)
	if str(p[0]) == "guns":
		g.pilot.st().missiles = g.pilot.missiles_max()
	g.S.flag_hp = g.combat.flag_max()
	if complete():
		g.progress.show_banner("YOUR CRUISER IS FINISHED", "%s fitted. Ship sales are open to you" % str(p[1]), COL, 4)
	else:
		g.progress.show_banner("%s FITTED" % str(p[1]).to_upper(), "Part %d of %d, %s" % [stage(), DONE, str(p[3])], COL, 3)
	g.notify("%s fitted to your Cruiser: %s" % [str(p[1]), str(p[2])], COL)
	return p

## Make the database and the models match the stage. Cheap when they do.
func apply():
	var n := stage()
	if n == laid:
		return
	var h: Dictionary = g.db.hull(int(g.db.starter))
	if row.is_empty():
		row = h.duplicate(true)
	var less: Array = row.get("stages", [])
	laid = n
	h.merge(row.duplicate(true), true)
	var model := "vx_ship_" + str(row.key)
	Voxel.stands.erase(model)
	Voxel.stands.erase(model + "_bare")
	if n < less.size():
		h.merge((less[n] as Dictionary).duplicate(true), true)
		Voxel.stands[model] = "%s_%d" % [model, n]
		Voxel.stands[model + "_bare"] = "%s_%d_bare" % [model, n]      # the same without her moving laser (ship_parts.gd)
	if g.get("vworld") != null:
		g.vworld.drop_thumbs(model)

# --------------------------------------------------------------------- locks

## Why no ship can be bought, rented or bid for ("" once she is finished).
func sales_lock() -> String:
	if complete():
		return ""
	var left := DONE - stage()
	return "Ship sales open when your Cruiser is finished (%d part%s to go)" % [left, "" if left == 1 else "s"]

## Say so and answer whether sales are shut.
func shut() -> bool:
	if complete():
		return false
	g.notify(sales_lock(), Color("#ffcf4a"))
	return true

## Why she can't take this job yet ("" when she can).
func job_lock(o: Dictionary) -> String:
	if complete() or o.has("starter") or int(g.S.hull_id) != int(g.db.starter):
		return ""
	var part := str(NEEDS.get(str(o.get("kind", "")), "guns"))
	return "" if has(part) else "Your Cruiser needs her %s first" % part_name(part).to_lower()
