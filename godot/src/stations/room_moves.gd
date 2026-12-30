extends "res://src/stations/ship_moves.gd"
## What moves in rooms and streets: vending machines, lockers, kitchens, fans,
## stalls, dishes, drills. The rows are godot/room_moves.json (written by
## art/voxel/pipeline/room_moves.py), played as ShipMoves plays a ship's.
##
## A scene keeps one as `moves`. Whatever it draws as a prop goes through
## skin_at(), which says what to draw in its place and remembers the piece;
## then draw_seen() puts the parts of all that was drawn. Nothing is looked for
## beforehand, so a new prop with a row moves wherever it is put, and only what
## is in view costs anything. step_all() wants everybody who stands still (who
## walks past a locker doesn't open it), you among them.

const ROOM_LIMBS := 40           # the table of tipping parts is shared with capes and beasts
const HEAR := 150.0
const NEAR := 700.0              # people further off are out of view

static var ours := {}

var known := {}                  # Vector3(place, height) -> piece
var seen: Array = []             # drawn this frame, their parts still to come
var drawn := {}                  # in view since the last step: piece place -> piece
var you := Vector2.INF
var sold := {}                   # vending machines you have paid at (onfoot/everyday.gd): place -> true

static func rows_of(model: String):
	if ours.is_empty():
		ours = JSON.parse_string(FileAccess.get_file_as_string("res://room_moves.json"))
	return ours.get(model)

func _init():
	super(null)
	most = ROOM_LIMBS

## model stands at p: what to draw instead.
func skin_at(model: String, p: Vector2, ang := 0.0, sc := 1.0, tint := Color(0, 0, 0, 1), lift := 0.0, order = null) -> String:
	var row = rows_of(model)
	if row == null:
		return model
	var key := Vector3(p.x, p.y, lift)
	var q = known.get(key)
	if q == null or q.model != model:
		_piece(model, p, ang, lift, 0.0, false, row.parts)
		q = pieces.pop_back()
		q["fine"] = float(row.get("fine", 0.5))
		known[key] = q
	q.ang = ang
	q["sc"] = sc
	q["tint"] = tint
	q.order = p.y if order == null else float(order)
	seen.append(q)
	drawn[key] = q
	return model + "_bare" if row.bare else model

## Once a frame, with those in view last time.
func step_all(dt: float, player: Vector2, others: Array, reduced: bool, at_once := false, play := Callable()):
	you = player
	still = reduced
	pieces = drawn.values()
	drawn = {}
	var by := others.filter(func(p): return p.distance_squared_to(player) < NEAR * NEAR)
	step(dt, [player] + by, false, at_once, play)

func draw_seen(v):
	limbs = 0
	for q in seen:
		put(v, q)
	seen.clear()

## A piece and its parts at once, for what is no prop.
func put_whole(v, model: String, p: Vector2, ang: float, sc: float, tint: Color, lift: float, order: float):
	var n := seen.size()
	v.put(skin_at(model, p, ang, sc, tint, lift, order), p, ang, sc, tint, lift, order)
	if seen.size() > n:
		put(v, seen.pop_back())

## Pieces turn with the wall they stand at, and are drawn at any size.
func reached(q: Dictionary, a: Array, p: Vector2) -> bool:
	if p == you and str(q.model) == "vx_int_vending" and not sold.has(q.p):
		return false                 # nothing falls for nothing
	var at: Vector2 = (p - q.p).rotated(-float(q.ang)) / (Voxel.VOXEL * float(q.fine) * float(q.sc))
	return at.x >= a[0] and at.x < a[2] and at.y >= a[1] and at.y < a[3]

## You paid at the machine at p: its can falls, again if there was one.
func sell(p: Vector2):
	sold[p] = true
	for q in known.values():
		if q.p == p:
			(q.k as Array).fill(0.0)

func heard(q: Dictionary) -> bool:
	return you.distance_to(q.p) < HEAR
