extends RefCounted
## The deck of the casino (casino_deck.gd): an amphitheatre round the Orbit
## wheel that climbs to the north, towards the star. The main floor, over it a
## terrace round three sides, and over that the balcony under the great window.
## West of the floor are the Ore Reels, east of it the bar and the cashier.
## Tiles; heights in world units.

const Grid := preload("res://src/stations/deck_grid.gd")

const W := 120
const H := 55
const UP := 36.0
const WHEEL := Vector2(60, 28.6)
const FLOOR := Vector2(26, 14)          # half the main floor, and of the terrace round it
const TERRACE := Vector2(37, 22)
const MID := Vector2(60, 29)

const CARPET := "vx_cas_carpet_"
const MARBLE := "vx_cas_marble"
const RUNNER := "vx_cas_runner"

const AMBER := "#ffb050"
const ROSE := "#ff5a5a"
const TEAL := "#3fd8c8"

static func plan() -> Dictionary:
	var a := Grid.new(W, H)
	var p := {"shops": {"bar": [0, 92, 31]}, "marks": [], "lights": [], "lamps": []}
	_floor(a)
	_edges(a)
	_marks(p)
	p["lifts"] = [{"id": "berth", "fl": 0, "x": 52.0, "y": 44.4, "to": -1, "label": "YOUR BERTH", "sign": "▼ YOUR BERTH"}]
	p["floors"] = [{"id": "deck", "name": "THE PERIHELION", "lv": 1, "crowd": 108, "sub": "Orbit · Redline · Meteors · Ore Reels", "grid": a}]
	return p

const EDGE := "vx_cas_edge_"
const AROUND := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(-1, -1)]

static func marble(model: String) -> bool:
	return model == MARBLE or model.begins_with(EDGE)

## Where the marble meets carpet on the same level, it takes a dressed edge: a
## bit for each side (north, east, south, west: 1 2 4 8) and each corner that
## only touches (16 32 64 128).
static func _edges(a):
	var soft := func(x: int, y: int, lv: float) -> bool:
		if x < 0 or y < 0 or x >= W or y >= H or a.at(x, y) == Grid.VOID:
			return false
		var m := str(a.model(x, y))
		return (m.begins_with(CARPET) or m == RUNNER) and is_equal_approx(a.za[y * W + x], lv)
	for y in range(H):
		for x in range(W):
			if a.at(x, y) == Grid.VOID or str(a.model(x, y)) != MARBLE:
				continue
			var lv: float = a.za[y * W + x]
			var mask := 0
			for i in range(8):
				var d: Vector2i = AROUND[i]
				if soft.call(x + d.x, y + d.y, lv) and (i < 4 or (mask & ((1 if d.y < 0 else 4) | (2 if d.x > 0 else 8))) == 0):
					mask |= 1 << i
			if mask > 0:
				a.tile[y * W + x] = EDGE + str(mask)

static func _carpet(x: int, y: int) -> String:
	return CARPET + str((x + y) % 2)

static func _floor(a):
	for y in range(H):
		for x in range(W):
			var q := (Vector2(x + 0.5, y + 0.5) - MID) / TERRACE
			if q.length() <= 1.0 and y < 32:
				a.put(x, y, UP, _carpet(x, y), "The Terrace")
	_oct(a, 15, 29, 41, 47, 5, "The Reel Hall", false)
	_oct(a, 79, 29, 105, 47, 5, "The Shade Bar", true)
	for y in range(H):
		for x in range(W):
			var d := ((Vector2(x + 0.5, y + 0.5) - MID) / FLOOR).length()
			if d <= 1.0:
				var by := ((Vector2(x + 0.5, y + 0.5) - WHEEL) / Vector2(7.4, 5.8)).length()
				a.put(x, y, 0.0, MARBLE if by < 1.0 or d > 0.93 else _carpet(x, y), "The Main Floor")
	a.rect(49, 42, 71, 52, 0.0, MARBLE, "The Foyer")
	a.rect(58, 34, 62, 52, 0.0, RUNNER)
	a.octagon(45, 1, 75, 8, 2, UP * 2.0, MARBLE, "The Star Balcony")
	a.rect(56, 1, 64, 8, UP * 2.0, RUNNER, "The Star Balcony")
	a.stairs(55, 13, 10, 0.0, UP)
	a.stairs(50, 8, 4, UP, UP * 2.0)
	a.stairs(66, 8, 4, UP, UP * 2.0)
	for x in [36, 80]:                       # up to the ends of the terrace
		a.stairs(x, 21, 4, 0.0, UP)

static func _oct(a, x0: int, y0: int, x1: int, y1: int, c: int, place: String, marble: bool):
	for y in range(y0, y1):
		for x in range(x0, x1):
			if mini(x - x0, x1 - 1 - x) + mini(y - y0, y1 - 1 - y) >= c:
				a.put(x, y, 0.0, MARBLE if marble else _carpet(x, y), place)

static func _marks(p: Dictionary):
	p.marks = [["orbit", WHEEL.x, WHEEL.y], ["bets", 51.4, 31.6], ["bets", 68.6, 31.6], ["bets", 51.4, 25.4], ["bets", 68.6, 25.4],
		["redline", 43.6, 24.6, 0], ["redline", 40.6, 31.0, 1], ["redline", 45.0, 37.0, 2], ["redline", 76.4, 24.6, 3], ["redline", 79.4, 31.0, 4], ["redline", 75.0, 37.0, 5],
		["dice", 36.4, 15.4, 0], ["dice", 44.6, 12.0, 1], ["dice", 83.6, 15.4, 2], ["dice", 75.4, 12.0, 3],
		["redline", 49.8, 4.6, 6], ["house", 70.2, 4.8, 0],
		["cage", 84.6, 33.4]]
	for r in range(3):
		for i in range(7):
			p.marks.append(["reel", 19.8 + i * 2.5 + (0.0 if r % 2 == 0 else 0.6), 33.4 + r * 4.3, (i / 2 + r) % 3])
	for q in [[49.0, 20.0], [71.0, 20.0], [47.6, 34.6], [72.4, 34.6], [53.4, 39.4], [66.6, 39.4], [30.4, 20.4], [89.6, 20.4], [52.6, 12.2], [67.4, 12.2], [50.4, 49.8], [69.6, 49.8]]:
		p.marks.append(["column", q[0], q[1]])
		p.lights.append([q[0], q[1] + 0.6, 60.0, 150.0, AMBER, 0.9])
	for q in [[46.8, 2.8], [73.2, 2.8], [55.2, 2.4], [64.8, 2.4], [57.0, 44.0], [63.0, 44.0], [30.0, 24.6], [90.0, 24.6], [98.6, 41.0], [85.0, 44.0], [22.0, 44.8], [36.0, 45.2]]:
		p.marks.append(["lamp", q[0], q[1]])
	for q in [[56.0, 41.4], [64.0, 41.4]]:
		p.marks.append(["rope", q[0], q[1]])
	for q in [[89.6, 40.6], [94.6, 42.4], [99.0, 38.6], [90.4, 44.6]]:
		p.marks.append(["seats", q[0], q[1]])
	for q in [[69.6, 44.4], [55.4, 50.4], [33.0, 28.0], [87.0, 28.0], [82.0, 39.4], [102.6, 36.0]]:
		p.marks.append(["plant", q[0], q[1]])
	p.lights += [[WHEEL.x, WHEEL.y + 0.8, 44.0, 420.0, "#ffbe60", 2.1], [WHEEL.x, WHEEL.y - 2.0, 90.0, 260.0, "#ffd890", 1.2],
		[60.0, 3.0, 130.0, 420.0, "#ff9a3c", 1.5], [48.0, 3.0, 120.0, 260.0, "#ff8a3c", 1.0], [72.0, 3.0, 120.0, 260.0, "#ff8a3c", 1.0],
		[24.0, 36.0, 60.0, 230.0, ROSE, 0.8], [34.0, 38.0, 60.0, 230.0, TEAL, 0.7], [28.0, 43.0, 60.0, 220.0, AMBER, 0.8],
		[95.0, 38.0, 60.0, 240.0, AMBER, 1.0], [85.0, 36.0, 60.0, 210.0, AMBER, 1.0]]
	for q in [[43.6, 25.6], [40.6, 32.0], [45.0, 38.0], [76.4, 25.6], [79.4, 32.0], [75.0, 38.0], [36.4, 16.2], [44.6, 12.8], [83.6, 16.2], [75.4, 12.8], [49.8, 5.2], [70.2, 5.2], [51.4, 32.0], [68.6, 32.0], [54.0, 46.0], [66.0, 46.0], [22.0, 36.0], [32.0, 36.0], [27.0, 41.0], [87.0, 38.0], [97.0, 40.0]]:
		p.lamps.append(q)
