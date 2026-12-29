extends RefCounted
## A walkable deck as a grid of tiles, cut to any outline and with heights
## (deck_room.gd). Built from rectangles, ellipses and stairs, or from a
## ready-made mask (rows of characters). It then knows how high any point is,
## where one tile can be walked to from the next, where walls and railings go
## and what blocks you.
##
## Tiles count from the deck's north-west corner: x east, y south.

const VOID := 0
const FLOOR := 1
const STAIR := 2                # climbs to the north
const STEP := 10.0              # a bigger height difference than this is a drop
enum {N, E, S, W}
const DIRS := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]

var slant := {}                  # tiles a slanted wall runs across (deck_slants.gd)
var w := 1
var h := 1
var kind := PackedByteArray()
var za := PackedFloat32Array()   # height of each tile's north edge
var zb := PackedFloat32Array()   # and of its south edge
var tile: PackedStringArray = [] # its floor model
var room: PackedStringArray = [] # the name of the place it belongs to

func _init(w_: int, h_: int):
	w = w_
	h = h_
	kind.resize(w * h)
	za.resize(w * h)
	zb.resize(w * h)
	tile.resize(w * h)
	room.resize(w * h)

# ---------------------------------------------------------------- laying it

func put(x: int, y: int, z: float, model: String, place := ""):
	if x < 0 or y < 0 or x >= w or y >= h:
		return
	var i := y * w + x
	kind[i] = FLOOR
	za[i] = z
	zb[i] = z
	tile[i] = model
	if place != "":
		room[i] = place

## x1 and y1 are one past the last tile.
func rect(x0: int, y0: int, x1: int, y1: int, z: float, model: String, place := ""):
	for y in range(y0, y1):
		for x in range(x0, x1):
			put(x, y, z, model, place)

func ellipse(cx: float, cy: float, rx: float, ry: float, z: float, model: String, place := ""):
	for y in range(floori(cy - ry), ceili(cy + ry) + 1):
		for x in range(floori(cx - rx), ceili(cx + rx) + 1):
			if Vector2((x + 0.5 - cx) / rx, (y + 0.5 - cy) / ry).length() <= 1.0:
				put(x, y, z, model, place)

## An octagon: a rectangle with its corners cut off c tiles deep.
func octagon(x0: int, y0: int, x1: int, y1: int, c: int, z: float, model: String, place := ""):
	for y in range(y0, y1):
		for x in range(x0, x1):
			if mini(x - x0, x1 - 1 - x) + mini(y - y0, y1 - 1 - y) >= c:
				put(x, y, z, model, place)

## Two rows of steps up to the north, from z0 at row y + 2 to z1 at row y.
func stairs(x: int, y: int, wide: int, z0: float, z1: float):
	for k in range(2):
		for c in range(wide):
			put(x + c, y + k, 0.0, "", "")
			var i := (y + k) * w + x + c
			kind[i] = STAIR
			za[i] = lerpf(z1, z0, k * 0.5)
			zb[i] = lerpf(z1, z0, (k + 1) * 0.5)

## Repaint the floor where there is one.
func paint(x0: int, y0: int, x1: int, y1: int, model: String):
	for y in range(maxi(0, y0), mini(h, y1)):
		for x in range(maxi(0, x0), mini(w, x1)):
			if kind[y * w + x] == FLOOR:
				tile[y * w + x] = model

func clear(x0: int, y0: int, x1: int, y1: int):
	for y in range(maxi(0, y0), mini(h, y1)):
		for x in range(maxi(0, x0), mini(w, x1)):
			kind[y * w + x] = VOID

## From a mask: rows of characters, each looked up in legend:
## {"#": {"z": height, "tile": model, "place": name}}. "^" is a stair, two rows
## of them climb from the floor south of them to the floor north of them.
func from_mask(rows: Array, legend: Dictionary):
	for y in range(mini(h, rows.size())):
		var r := str(rows[y])
		for x in range(mini(w, r.length())):
			var d: Dictionary = legend.get(r[x], {})
			if not d.is_empty():
				put(x, y, float(d.get("z", 0.0)), str(d.get("tile", "")), str(d.get("place", "")))
	for y in range(1, mini(h, rows.size()) - 2):
		for x in range(w):
			if x < str(rows[y]).length() and str(rows[y])[x] == "^" and str(rows[y + 1])[x] == "^":
				stairs(x, y, 1, za[(y + 2) * w + x], zb[(y - 1) * w + x])

# ------------------------------------------------------------------ asking

func at(x: int, y: int) -> int:
	return VOID if x < 0 or y < 0 or x >= w or y >= h else int(kind[y * w + x])

func model(x: int, y: int) -> String:
	return tile[y * w + x]

func place(x: int, y: int) -> String:
	return "" if at(x, y) == VOID else room[y * w + x]

## Height at a point, in tiles (0 off the deck).
func height(p: Vector2) -> float:
	var x := floori(p.x)
	var y := floori(p.y)
	if at(x, y) == VOID:
		return 0.0
	var i := y * w + x
	return lerpf(za[i], zb[i], p.y - y)

## Can you walk from tile (x, y) to its neighbour in direction d?
func open(x: int, y: int, d: int) -> bool:
	var q: Vector2i = Vector2i(x, y) + DIRS[d]
	if at(x, y) == VOID or at(q.x, q.y) == VOID:
		return false
	return absf(drop(x, y, d)) < STEP

## How far down it is to that neighbour (minus: up).
func drop(x: int, y: int, d: int) -> float:
	var q: Vector2i = Vector2i(x, y) + DIRS[d]
	var a := y * w + x
	var b := q.y * w + q.x
	match d:
		N:
			return za[a] - zb[b]
		S:
			return zb[a] - za[b]
	var up := za[a] - za[b]
	var dn := zb[a] - zb[b]
	return up if absf(up) > absf(dn) else dn

## Straight across the floor from a to b (tiles), without a wall between?
func sees(a: Vector2, b: Vector2) -> bool:
	var n := ceili(a.distance_to(b) * 3.0)
	var x := floori(a.x)
	var y := floori(a.y)
	for k in range(1, n + 1):
		var p := a.lerp(b, float(k) / n)
		var qx := floori(p.x)
		var qy := floori(p.y)
		if qx != x and not open(x, y, E if qx > x else W):
			return false
		x = qx
		if qy != y and not open(x, y, S if qy > y else N):
			return false
		y = qy
	return true

## Every edge you can't cross: [x, y, direction, height of the floor on this
## side, drop to the next tile (INF: nothing there)].
func edges() -> Array:
	# open() and drop() written out: a big station has 70,000 sides to look at
	var out: Array = []
	for y in range(h):
		for x in range(w):
			var a := y * w + x
			if int(kind[a]) == VOID or slant.has(Vector2i(x, y)):      # the slanted wall is its edge
				continue
			for d in range(4):
				var qx: int = x + DIRS[d].x
				var qy: int = y + DIRS[d].y
				var b := qy * w + qx
				if qx < 0 or qy < 0 or qx >= w or qy >= h or int(kind[b]) == VOID:
					out.append([x, y, d, za[a], INF])
					continue
				if za[a] == za[b] and za[a] == zb[a] and za[b] == zb[b]:
					continue                     # level floor, nearly all of it
				var fall := drop(x, y, d)
				if absf(fall) >= STEP:
					out.append([x, y, d, za[a], fall])
	return out

## The same edges as blockers, runs joined: Rect2s in tiles.
func blockers(thick := 0.42) -> Array:
	var runs := {}
	for e in edges():
		var x: int = e[0]
		var y: int = e[1]
		var d: int = e[2]
		var inner := float(e[4]) != INF
		# a railing stands on the edge, a wall beyond it
		var t0 := -thick * 0.5 if inner else 0.0
		match d:
			N:
				_run(runs, ["h", y, x, inner], x, Rect2(x, y - t0 - thick, 1, thick))
			S:
				_run(runs, ["H", y + 1, x, inner], x, Rect2(x, y + 1 + t0, 1, thick))
			W:
				_run(runs, ["v", x, y, inner], y, Rect2(x - t0 - thick, y, thick, 1))
			E:
				_run(runs, ["V", x + 1, y, inner], y, Rect2(x + 1 + t0, y, thick, 1))
	var out: Array = []
	for k in runs:
		out.append_array(runs[k])
	return out

func _run(runs: Dictionary, key: Array, _at: int, r: Rect2):
	var k := "%s%d%s" % [key[0], key[1], key[3]]
	if not runs.has(k):
		runs[k] = []
	var l: Array = runs[k]
	if not l.is_empty():
		var q: Rect2 = l.back()
		var across: bool = str(key[0]).to_lower() == "h"
		if (across and is_equal_approx(q.end.x, r.position.x)) or (not across and is_equal_approx(q.end.y, r.position.y)):
			l[l.size() - 1] = q.merge(r)
			return
	l.append(r)

## Every tile reachable on foot from (x, y).
func reach(x: int, y: int) -> Dictionary:
	var seen := {Vector2i(x, y): true}
	var q: Array = [Vector2i(x, y)]
	while not q.is_empty():
		var c: Vector2i = q.pop_back()
		for d in range(4):
			var n: Vector2i = c + DIRS[d]
			if not seen.has(n) and open(c.x, c.y, d):
				seen[n] = true
				q.append(n)
	return seen

func count() -> int:
	return w * h - kind.count(VOID)
