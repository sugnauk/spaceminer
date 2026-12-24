extends RefCounted
## What stands between the cockpit's screens and the front of the hull, one a
## ship (art/voxel/pipeline/ship_noses.py, vx_sn_<ship> and its two sides of
## the bridge, _w and _e). A hull without a row here keeps its maker's glazed
## nose (ship_cabin.py).
##
## Places are in tiles, x from the ship's centre line, y from the front of the
## deck; rows under 0 lie ahead of it, inside the hull.
##  front   the row the nose starts at (the .py reads it too)
##  w       how far either side of the centre the hull is opened over it, at
##          its after end and at its front
##  walk    a nose of glass, built on ahead of the hull: none of the hull's own
##          side is left standing round it, and you can walk about in it: `solids` [x0, y0, x1, y1] are in the
##          way. Without it the whole nose is machinery
##  lights  [x, y, reach, colour, strength]

const T := 24.0
const FORE := 2.0                # rows of nose: the screens stand at the after end
const SIDE_ROWS := 2.3           # and the pieces down the sides of the bridge, from SIDE_Y
const SIDE_Y := 2.35
const WARM := Color(1.0, 0.76, 0.48)
const LAMP := Color(1.0, 0.86, 0.68)
const SKY := Color(0.6, 0.85, 1.0)
const CYAN := Color(0.35, 0.85, 1.0)
const RED := Color(1.0, 0.28, 0.16)
const VIOLET := Color(0.72, 0.42, 1.0)
const PINK := Color(1.0, 0.35, 0.68)
const FIRE := Color(1.0, 0.55, 0.2)

const NOSES := {
	"seeker": {"front": -6.6, "w": [3.4, 2.2],
		"lights": [[0.0, -7.6, 2.6, SKY, 0.6], [0.0, -5.0, 2.0, SKY, 0.8], [-1.5, -2.6, 2.2, SKY, 0.9], [1.5, -2.6, 2.2, LAMP, 0.9], [0.0, -1.2, 2.2, LAMP, 0.8], [-1.6, 0.3, 2.0, LAMP, 0.9], [1.7, 0.3, 2.0, WARM, 1.0], [0.0, 1.0, 1.6, CYAN, 1.0]]},
	"broadsword": {"front": -5.2, "w": [2.2, 0.95],
		"lights": [[0.0, -6.2, 2.6, LAMP, 0.7], [0.0, -3.6, 1.8, RED, 0.8], [-1.5, -1.8, 1.6, LAMP, 0.8], [1.5, -1.8, 1.6, LAMP, 0.8], [0.0, -2.0, 1.8, FIRE, 0.9], [-1.1, -0.2, 1.8, LAMP, 0.9], [1.1, -0.2, 1.8, LAMP, 0.9], [0.0, 1.0, 2.2, WARM, 1.0]]},
	"nightjar": {"front": -4.6, "w": [5.4, 2.0],
		"lights": [[0.0, -2.6, 2.4, VIOLET, 1.0], [-1.7, -0.9, 2.0, VIOLET, 0.7], [1.7, -0.9, 2.0, VIOLET, 0.7], [0.0, 0.3, 1.9, FIRE, 1.0], [-2.4, 0.9, 2.0, LAMP, 0.9], [2.4, 0.9, 2.0, LAMP, 0.9], [0.0, 1.4, 1.7, PINK, 0.9]]},
	"nomad": {"front": -0.75, "w": [5.0, 5.0], "walk": true,
		"solids": [[-4.8, 0.95, -2.0, 1.7], [2.0, 0.95, 4.8, 1.7], [-0.5, -0.4, 0.5, 0.5], [-4.8, -0.75, 4.8, 0.1]],
		"lights": [[-3.2, 0.7, 2.2, WARM, 1.0], [3.2, 0.7, 2.2, WARM, 1.0], [0.0, 0.1, 2.4, LAMP, 1.0], [-1.7, 0.2, 1.8, SKY, 0.7], [1.7, 0.2, 1.8, SKY, 0.7]]},
}

static func of(ship) -> Dictionary:
	return NOSES.get(ship.hull, {}) if ship.own_nose else {}

static func at(ship, x: float, y: float) -> Vector2:
	return ship.tile(ship.cc + x, y)

## Into the ship's statics, props and solids (ship_layout.build()); false for
## a hull that has no nose of its own.
static func build(ship) -> bool:
	var n := of(ship)
	if n.is_empty():
		return false
	var o: Vector2 = ship.o
	var front := float(n.front)
	var it := ["vx_sn_" + ship.hull, at(ship, 0.0, (front + FORE) * 0.5), 0.0, 0.0, -8000.0 + o.y, 1.0]
	if n.get("walk", false):
		ship.bay = it                # it reaches past the hull: only there once she is open
	else:
		ship.statics.append(it)
	var row: Array = ship.rows[int(FORE)]
	var mid := SIDE_Y + SIDE_ROWS * 0.5
	for e in [["_w", ship.tile(float(row[0]) + 0.46, mid)], ["_e", ship.tile(float(row[1]) + 0.54, mid)]]:
		ship.props.append(["vx_sn_%s%s" % [ship.hull, e[0]], e[1], 0.0, ship.DECK_Z, e[1].y])
		ship.solids.append(Rect2(e[1] - Vector2(10, SIDE_ROWS * 0.5 * T), Vector2(16 if e[0] == "_w" else 20, SIDE_ROWS * T)))
	if n.get("walk", false):
		for s in n.solids:
			ship.solids.append(Rect2(at(ship, s[0], s[1]), Vector2(s[2] - s[0], s[3] - s[1]) * T))
	else:
		ship.solids.append(Rect2(ship.tile(0, front), Vector2(ship.cols, FORE - 0.1 - front) * T))
	return true

static func light(ship, lm):
	var n := of(ship)
	if n.is_empty():
		return
	lm.dim(Rect2(at(ship, -5.0, float(n.front) + 1.0), Vector2(10.0, maxf(0.0, -1.0 - float(n.front))) * T), 0.22)
	for l in n.lights:
		lm.pool(at(ship, l[0], l[1]), float(l[2]) * T, l[3], l[4])

## Where the hull is cut open over its nose (world), or nothing.
static func hole(ship) -> Rect2:
	var n := of(ship)
	if not n.has("w"):
		return Rect2()
	return Rect2(at(ship, -float(n.w[0]), float(n.front)), Vector2(float(n.w[0]) * 2.0, FORE - float(n.front)) * T)
