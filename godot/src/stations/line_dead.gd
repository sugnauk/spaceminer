extends "res://src/stations/site_art.gd"
## A station of the old freight line on the day you take it back: the deck you
## will walk later (line_plans.gd), shut for thirty years. Same floors, same
## machines in the same places, no light but the emergency lamps. A mission with
## `deck` ("works", "trade", "gate") plays here (tools/content_old_line.py).
##
## A site has one level, so where the deck steps up there is a wall, and the
## stairs are the way through it.

const Plans := preload("res://src/stations/line_plans.gd")

## [x0, y0, x1, y1, kind, floor plate]: the rooms, the airlock first and the
## one with the desk last.
const ROOMS := {
	"works": [[58, 21, 67, 31, "airlock"], [21, 21, 57, 31, "hub"], [4, 17, 19, 31, "engine"], [20, 10, 32, 17, "store"], [33, 11, 43, 17, "engine"], [45, 12, 55, 17, "mess"], [57, 12, 66, 17, "office"]],
	"trade": [[48, 21, 56, 30, "airlock"], [19, 21, 47, 30, "hub"], [2, 6, 18, 23, "store"], [19, 7, 44, 16, "store"], [45, 8, 56, 16, "office"]],
	"gate": [[45, 15, 55, 24, "airlock"], [23, 15, 44, 24, "hub"], [10, 13, 21, 24, "server"], [22, 27, 43, 33, "store"], [43, 22, 53, 31, "mess"], [43, 6, 53, 13, "engine"], [22, 4, 42, 11, "hab"]],
}
## Seen over the machines, and low enough to shoot over.
const COVER := ["crates", "wagon", "sickbed", "sickbed_2", "stretcher", "plates_0", "counter", "desk", "surgeon", "seats", "loader"]
const OVAL := {"forge": Vector2(110, 98), "heap": Vector2(127, 116), "silo_iron": Vector2(59, 56), "silo_ice": Vector2(59, 56), "silo_gold": Vector2(59, 56), "silo_coal": Vector2(59, 56), "ear": Vector2(74, 70), "lens": Vector2(56, 53)}
const MORE := {"surgery": Vector2(138, 60), "sickbed": Vector2(54, 92), "sickbed_2": Vector2(54, 92), "belt": Vector2(196, 34), "rib": Vector2(54, 30), "plates_0": Vector2(132, 34),
	"desk": Vector2(120, 38), "counter": Vector2(120, 42), "surgeon": Vector2(120, 42), "crates": Vector2(32, 24), "loader": Vector2(20, 16), "seats": Vector2(30, 14)}
## The line's board, before this station's own lamp is lit.
const BOARD := {"board": "board_cold", "board_2": "board", "board_3": "board_2"}
## Machines that are out (line_decks.py COLD).
const OUT := ["forge", "press", "rollers", "lens"]
## Low things to vault where the ways through don't pass: [x, y, seen side on
## as you go east or west]. site_furnish.gd rows() lays them with its own.
const CRATES := {
	"works": [[12.5, 30.2, false], [27.5, 22.6, true]],
	"trade": [[12.4, 8.6, false], [24.4, 18.6, true], [36.5, 18.6, true], [33.5, 28.3, true], [38.6, 28.3, true], [43.6, 28.2, true], [43.4, 22.4, true]],
	"gate": [[16.4, 11.6, false], [18.6, 8.4, false], [16.8, 23.4, false], [24.6, 15.9, true], [36.4, 15.9, true], [25.6, 21.8, true], [30.6, 22.4, true], [36.2, 22.0, true], [49.6, 11.6, false], [50.6, 25.0, false]],
}
const NAMES := {"loader": "int_loader_bot", "seats": "md_rust_table", "plates_0": "ld_plates_0", "pad": "ld_pad"}
## What thirty years left lying about.
const JUNK := ["int_clut_junk", "int_clut_cables", "int_clut_pipes", "int_clut_barrels"]

## Walls put up across the deck when it was shut, each with a door to kick in
## (site_doors.gd): [across the deck's width?, its line, from, to, where the
## door begins, how wide]. The first is the bulkhead by the airlock, so nobody
## sees you come in; the others shut off the side rooms and stores.
const WALLS := {
	"works": [[false, 57, 20, 31, 22, 3], [true, 17, 32, 45, 37, 3], [true, 17, 45, 57, 49, 3]],
	"trade": [[false, 47, 20, 30, 22, 3], [false, 18, 11, 20, 16, 3]],
	"gate": [[false, 44, 14, 24, 19, 3], [false, 21, 14, 24, 18, 3]],
}
## Doors at the head of the stairs, where there are walls already: [x0, y0, x1, y1].
const STAIRS := {"works": [[33, 20, 36, 20], [50, 20, 53, 20]], "trade": [[26, 20, 29, 20]], "gate": [[27, 24, 29, 24], [38, 24, 40, 24]]}

var boxes: Array = []      # [Rect2 in world units, low enough to shoot over]
var swing: Array = []      # the tiles of each door drawn by hand (site_doors.gd)

static func make(id: String, tier: int) -> Dictionary:
	var s = load("res://src/stations/line_dead.gd").new()
	s.draw(id)
	var b: Dictionary = s.plan("derelict", tier)
	b.place = id
	b.calm_r = 16.0           # further than a guard sees
	b.crew_max = 10 + tier * 2
	b.swing = s.swing
	b.low = CRATES[id]
	return b

func draw(id: String):
	var deck: Dictionary = Plans.plan(id)
	var a = deck.floors[0].grid
	var gone := _walls(id)
	tint = Color("#5a4c44"); lamp = [L.COLD, L.WARM]
	size = Vector2i(a.w, a.h) + Vector2i(2, 2)
	for y in range(a.h):
		for x in range(a.w):
			var k: int = a.kind[y * a.w + x]
			if k == a.VOID or (k == a.FLOOR and _under(a, x, y)):
				continue
			if gone.has(Vector2i(x, y)):
				continue
			floor_to(x, y, "vx_int_floor_hazard" if k == a.STAIR else str(a.tile[y * a.w + x]))
	for r in ROOMS[id]:
		var i := _add(Rect2i(r[0], r[1], r[2] - r[0], r[3] - r[1]), str(r[4]), (r[2] - r[0]) * (r[3] - r[1]) > 200)
		for y in range(r[1], r[3]):
			for x in range(r[0], r[2]):
				if tiles.has(Vector2i(x, y)) and not body.has(Vector2i(x, y)):
					body[Vector2i(x, y)] = i
	start = 0
	goal = rooms.size() - 1
	for m in deck.marks:
		if str(m[0]) == "wagon" and absf(float(m[1]) - float(WALLS[id][0][1])) < 3.0:
			continue                      # the bulkhead stands there
		_mark(str(BOARD.get(m[0], m[0])), float(m[1]), float(m[2]))
	for q in deck.ships:                  # up on the blocks, never finished
		p(str(q[0]).trim_prefix("vx_"), q[1], q[2], rad_to_deg(float(q[3])), 1.0, float(q[4]), 30.0)
		_block(Vector2(q[1], q[2]) * T, Vector2(float(q[5]) * 1.7, 64), false)
	for i in range(deck.lamps.size()):
		var q: Array = deck.lamps[i]
		if i % 3 == 0:
			light(q[0], q[1], [L.COLD, L.HAZARD, L.WARM][i / 3 % 3], 0.7, 4.0)
		elif tiles.has(Vector2i(int(q[0]), int(q[1]))):
			p(JUNK[i % JUNK.size()], q[0], q[1])
	_prune()

## The tiles the walls stand on. Their doors, and those on the stairs, go in swing.
func _walls(id: String) -> Dictionary:
	var gone := {}
	for w: Array in WALLS[id]:
		var door: Array = []
		for k in range(int(w[2]), int(w[3])):
			var q := Vector2i(k, int(w[1])) if w[0] else Vector2i(int(w[1]), k)
			if k >= int(w[4]) and k < int(w[4]) + int(w[5]):
				door.append(q)
			else:
				gone[q] = true
		swing.append(door)
	for w: Array in STAIRS[id]:
		swing.append(range(int(w[0]), int(w[2]) + 1).map(func(x): return Vector2i(x, int(w[1]))))
	return gone

## Beside a floor a step higher: the wall between the two.
func _under(a, x: int, y: int) -> bool:
	var z: float = a.za[y * a.w + x]
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var q: Vector2i = Vector2i(x, y) + d
		if q.x >= 0 and q.y >= 0 and q.x < a.w and q.y < a.h and a.kind[q.y * a.w + q.x] == a.FLOOR and a.za[q.y * a.w + q.x] > z + 1.0:
			return true
	return false

func _block(at: Vector2, z: Vector2, low: bool):
	boxes.append([Rect2(at - z * 0.5, z), low])

func _mark(kind: String, x: float, y: float):
	var at := Vector2(x, y) * T
	match kind:
		"crane":
			p("lw_crane_n", x, y - 124.0 / T, 0, 1.0, 0.01)
			p("lw_crane", x, y, 0, 1.0, 0.01, 125.0)
			_block(at + Vector2(0, -124), Vector2(60, 22), false)
			_block(at + Vector2(0, 124), Vector2(60, 22), false)
			return
		"pad":                                # your own ship is not in yet
			p(NAMES.pad, x, y, 0, 1.0, 0.01, -8000.0)
			return
		"cradle":
			p("lw_cradle", x, y, 0, 1.0, 0.01, -60.0)
			return
		"crates":
			p(["int_crate_2x2", "int_crates", "int_cargo_box"][int(at.x) % 3], x, y, 0, 1.0, 0.01)
		_:
			p(str(NAMES.get(kind, "lw_" + kind + ("_cold" if kind in OUT else ""))), x, y, 0, 1.0, 0.01, -90.0 if OVAL.has(kind) and not kind.begins_with("silo") else 0.0)
	if OVAL.has(kind):
		var r: Vector2 = OVAL[kind]
		for i in range(9):
			var v := (i - 4) / 4.5
			boxes.append([Rect2(at + Vector2(-sqrt(1.0 - v * v) * r.x, v * r.y - r.y / 9.0), Vector2(sqrt(1.0 - v * v) * r.x * 2.0, r.y / 4.5)), false])
	elif kind == "spout":
		boxes.append([Rect2(at + Vector2(-30, -62), Vector2(60, 36)), false])
	else:
		_block(at, Plans.BOX.get(kind.trim_suffix("_cold"), MORE.get(kind, Vector2(30, 20))), kind in COVER)

## The pieces' own sizes: a crane's beam and a loading arm are over your head.
func furnish(d):
	for q in boxes:
		(d.covers if q[1] else d.solids).append(q[0])
	super(d)
