extends RefCounted
## The decks of the old freight line's stations (line_deck.gd), laid over their
## outside models at their own size like lair_plans.gd's: one tile is 24 world
## units inside and out.
##
## plan(id): what lair_plans.gd's plan() gives, and besides
## robots: [kind, x, y, facing] at a job, or [kind, x, y, x2, y2] on a round.
## pours: [x, y, height, how far it falls]: ore running out of a loading arm.
## ships: [model, x, y, facing, height, half its length], up on the blocks in the slip.

const Grid := preload("res://src/stations/deck_grid.gd")

const UP := 36.0
const PLATE := "vx_int_floor_walk"
const DARK := "vx_int_floor_dark"
const DOCK := "vx_int_hangar_deck"
const OPEN := "vx_lw_slip"

## What each piece blocks, in world units (line_deck.gd, line_dead.gd).
const BOX := {"rollers": Vector2(218, 62), "press": Vector2(84, 46), "lathe": Vector2(150, 34), "tools": Vector2(156, 18), "board": Vector2(180, 12), "board_2": Vector2(180, 12), "board_3": Vector2(180, 12),
	"medwall": Vector2(162, 20), "reels": Vector2(124, 26), "stretcher": Vector2(92, 30), "wagon": Vector2(126, 62), "ledgers": Vector2(90, 18), "scales": Vector2(134, 38), "spout": Vector2(60, 34),
	"engine": Vector2(126, 52), "lockers": Vector2(134, 22)}

const WHITE := "#ffe9c8"
const FIRE := "#ff7a2a"
const BLUE := "#6fb4ff"

static func plan(id: String) -> Dictionary:
	var a := Grid.new(80, 40) if id == "works" else Grid.new(60, 36)
	var p := {"shops": {}, "lifts": [], "marks": [], "lights": [], "sparks": [], "lamps": [], "robots": [], "ships": [], "pours": []}
	match id:
		"trade":
			_trade(a, p)
		"gate":
			_gate(a, p)
		_:
			_works(a, p)
	p["floors"] = [{"id": "deck", "name": str(p.deck), "lv": 1, "crowd": int(p.crowd), "sub": str(p.deck_sub), "grid": a}]
	p["outside"] = {"model": "vx_cut_line_" + id, "pieces": 5 if id == "works" else 4, "piece": 360.0, "at": Vector2(a.w, a.h) * 0.5, "lift": [-27.0], "scale": 1.0}
	return p

## The Works: the slip with its floor open to space, the forge at its head, and
## a gallery along the north side with the shops, the mess and the yard office.
static func _works(a, p: Dictionary):
	a.rect(19, 20, 67, 31, 0, DOCK, "The Slip")
	for k in range(9):                        # between the keel road and the side roads
		for y in [21, 27]:
			a.paint(21 + k * 4, y, 24 + k * 4, y + 3, OPEN)
	a.octagon(4, 17, 19, 31, 4, 0, DARK, "The Forge")
	a.rect(14, 17, 68, 20, UP, PLATE, "The Gallery")
	a.rect(20, 10, 32, 17, UP, DARK, "The Plate Shop")
	a.rect(33, 11, 43, 17, UP, DARK, "The Engine Shop")
	a.rect(45, 12, 55, 17, UP, PLATE, "The Mess")
	a.rect(57, 12, 66, 17, UP, PLATE, "The Yard Office")
	for x in [33, 50]:
		a.stairs(x, 20, 4, 0, UP)
	p.deck = "THE WORKS"
	p.deck_sub = "Slip · forge · shops · yard office"
	p.crowd = 10
	p.lifts = [{"id": "berth", "fl": 0, "x": 64.5, "y": 20.9, "to": -1, "label": "YOUR BERTH", "sign": "▼ YOUR BERTH"}]
	p.marks = [["forge", 11.4, 24.2], ["rollers", 23.4, 22.4],
		["crane", 29.0, 25.7], ["crane", 47.4, 25.7],
		["rib", 21.0, 20.5], ["rib", 30.3, 20.5], ["rib", 39.2, 20.5], ["rib", 48.0, 20.5], ["rib", 56.4, 20.5],
		["pad", 62.6, 25.6],
		["cradle", 26.0, 25.6], ["cradle", 34.4, 25.6], ["cradle", 40.8, 25.6], ["cradle", 46.0, 25.6], ["cradle", 51.2, 25.6],
		["press", 22.2, 11.4], ["press", 26.0, 11.4], ["tools", 28.6, 10.5], ["plates_0", 28.6, 14.0],
		["tools", 36.4, 11.5], ["engine", 40.0, 13.0], ["lathe", 36.6, 14.8],
		["lockers", 48.2, 12.6], ["seats", 47.6, 15.2], ["seats", 52.6, 14.4],
		["board", 61.5, 12.5], ["desk", 61.5, 15.6],
		["crates", 20.6, 29.6], ["crates", 58.4, 30.0], ["crates", 36.8, 30.4], ["loader", 57.0, 28.4], ["engine", 54.6, 29.6]]
	p.ships = [["vx_ship_leviathan_bare", 46.0, 25.4, PI, 16.0, 175.0], ["vx_ship_mule_bare", 30.2, 25.4, PI, 16.0, 150.0]]
	p.robots = [["smith", 38.8, 28.2, -PI * 0.5], ["smith", 26.6, 28.4, -PI * 0.4], ["smith", 24.1, 13.4, -PI * 0.5], ["clerk", 58.4, 14.4, -PI * 0.3], ["ambrose", 50.0, 14.0, PI * 0.5],
		["porter", 23.0, 25.4, 51.0, 29.3], ["porter", 18.0, 18.6, 66.0, 18.6], ["box", 36.0, 19.2, 62.0, 19.2]]
	p.lights = [[11.4, 24.2, 60, 330, FIRE, 1.9], [21.0, 22.4, 40, 170, FIRE, 1.0], [23.0, 13.4, 50, 120, FIRE, 0.8], [26.6, 13.4, 50, 120, FIRE, 0.8],
		[29.0, 24.0, 130, 230, WHITE, 0.9], [47.4, 24.0, 130, 230, WHITE, 0.9], [38.4, 25.0, 120, 200, WHITE, 0.6], [61.5, 13.8, 74, 130, BLUE, 0.7]]
	p.sparks = [[38.8, 27.2, 40], [26.8, 27.0, 40], [50.2, 24.0, 62]]
	p.lamps = [[22, 14], [29.6, 14], [36, 14.6], [41, 14.6], [47.6, 14.6], [52.6, 14.6], [59, 15], [64, 15], [17, 18.6], [26, 18.6], [36, 18.6], [46, 18.6], [56, 18.6], [66, 18.6],
		[22, 29], [34, 29], [46, 29.4], [57, 29], [62.6, 24], [66, 22]]

## The Trade House: the quay with its loading arms, the silos in two rows over
## it with the belt between them, the stockpile in its round pit, and Ida
## Penrose's counting house at the far end.
static func _trade(a, p: Dictionary):
	a.rect(19, 20, 56, 30, 0, DOCK, "The Quay")
	a.octagon(2, 6, 19, 23, 5, UP, DARK, "The Stockpile")
	a.rect(18, 16, 56, 20, UP, PLATE, "The Gallery")
	a.rect(19, 7, 44, 19, UP, PLATE, "The Silos")
	a.rect(45, 8, 56, 17, UP, PLATE, "The Counting House")
	for x in [26, 47]:
		a.stairs(x, 20, 4, 0, UP)
	p.deck = "THE TRADE HOUSE"
	p.deck_sub = "Quay · silos · stockpile · counting house"
	p.crowd = 9
	p.lifts = [{"id": "berth", "fl": 0, "x": 53.4, "y": 20.9, "to": -1, "label": "YOUR BERTH", "sign": "▼ YOUR BERTH"}]
	p.marks = [["heap", 10.5, 14.6],
		["silo_iron", 22.5, 9.5], ["silo_ice", 28.8, 9.5], ["silo_gold", 35.0, 9.5], ["silo_coal", 41.2, 9.5],
		["silo_gold", 23.2, 15.6], ["silo_iron", 29.5, 15.6], ["silo_coal", 35.8, 15.6], ["silo_ice", 41.9, 15.6],
		["belt", 24.0, 12.6], ["belt", 32.0, 12.6], ["belt", 40.0, 12.6],
		["spout", 22.8, 22.4], ["spout", 33.4, 22.4], ["spout", 38.8, 22.4], ["spout", 44.2, 22.4],
		["pad", 51.6, 25.4],
		["wagon", 22.6, 28.6], ["wagon", 27.4, 28.6], ["wagon", 47.0, 28.7], ["loader", 31.0, 28.6],
		["ledgers", 47.0, 8.6], ["board_2", 52.0, 8.5], ["counter", 52.2, 12.0], ["seats", 46.7, 12.0], ["seats", 47.6, 15.0],
		["scales", 10.5, 21.4],
		["crates", 41.4, 28.8], ["crates", 5.4, 20.0]]
	p.ships = [["vx_ship_leviathan_bare", 37.5, 25.6, PI, 16.0, 175.0]]
	p.robots = [["smith", 24.8, 27.2, PI * 0.5], ["clerk", 49.0, 10.6, -PI * 0.5], ["smith", 7.2, 21.2, -PI * 0.2],
		["porter", 28.8, 22.8, 20.6, 25.4], ["porter", 19.5, 18.9, 54.0, 18.9], ["box", 30.0, 19.5, 55.0, 19.5]]
	p.pours = [[33.4, 23.4, 84, 40], [38.8, 23.4, 84, 40], [44.2, 23.4, 84, 40]]
	p.lights = [[10.5, 14.0, 120, 330, WHITE, 1.1], [24.0, 12.6, 90, 200, WHITE, 0.8], [32.4, 12.6, 90, 200, WHITE, 0.8], [40.0, 12.6, 90, 200, WHITE, 0.8],
		[24.0, 24.6, 130, 230, WHITE, 0.8], [36.0, 25.0, 130, 230, WHITE, 0.9], [46.0, 25.0, 130, 220, WHITE, 0.8], [52.2, 10.6, 74, 140, BLUE, 0.7], [47.0, 11.0, 80, 130, WHITE, 0.6]]
	p.lamps = [[21, 18.4], [28, 18.4], [36, 18.4], [44, 18.4], [52, 18.2], [48.6, 13.4], [54.6, 14.4], [6, 9], [15, 9], [6, 20.4], [15, 20.4], [21, 27], [30, 26.6], [42, 28.6], [51.6, 24], [54.6, 27]]

## The Gatehouse: the berth in the middle, a curved arm on either side of it.
## North and a deck higher the hospital, with the harbour light at its end;
## at the head the listening room; south the boat houses and the mess.
static func _gate(a, p: Dictionary):
	var mid := Vector2(32.5, 18.75)
	for y in range(a.h):
		for x in range(a.w):
			var q := Vector2(x + 0.5, y + 0.5) - mid
			if (q / Vector2(21.0, 15.0)).length() > 1.0 or (q / Vector2(14.4, 10.4)).length() < 1.0 or (x >= 45 and absf(q.y) < 9.0) or y in [11, 12]:
				continue
			if y < 11:
				a.put(x, y, UP, PLATE, "The Hospital" if x < 43 else "The Harbour Light")
			else:
				a.put(x, y, 0.0, DARK, "The Boat Houses" if y > 24 else "The Listening Room")
	a.rect(20, 14, 55, 24, 0, DOCK, "The Harbour")
	for k in range(4):                       # between the keel road and the side roads
		for y in [15, 20]:
			a.paint(23 + k * 4, y, 26 + k * 4, y + 3, OPEN)
	a.ellipse(15.6, 18.75, 6.0, 5.4, 0, DARK, "The Listening Room")
	a.rect(22, 4, 43, 11, UP, PLATE, "The Hospital")
	a.rect(22, 27, 43, 33, 0, DARK, "The Boat Houses")
	for y in range(6, 14):
		for x in range(43, 53):
			if Vector2((x + 0.5 - 47.8) / 4.9, (y + 0.5 - 10.4) / 4.6).length() <= 1.0 or (y > 10 and x > 44 and x < 51):
				a.put(x, y, UP, PLATE, "The Harbour Light")
	for y in range(24, 31):
		for x in range(43, 53):
			if Vector2((x + 0.5 - 47.8) / 4.9, (y + 0.5 - 26.4) / 4.6).length() <= 1.0:
				a.put(x, y, 0.0, PLATE, "The Mess")
	for x in [27, 38]:                       # the walks over open space
		a.rect(x, 11, x + 3, 14, UP, PLATE, "The Hospital")
		a.rect(x, 24, x + 3, 27, 0, PLATE, "The Boat Houses")
		a.stairs(x, 14, 3, 0, UP)
	a.stairs(46, 14, 4, 0, UP)
	a.stairs(14, 11, 5, 0, UP)
	p.deck = "THE GATEHOUSE"
	p.deck_sub = "Hospital · harbour light · listening room · boat houses"
	p.crowd = 10
	p.lifts = [{"id": "berth", "fl": 0, "x": 53.4, "y": 14.9, "to": -1, "label": "YOUR BERTH", "sign": "▼ YOUR BERTH"}]
	p.marks = [["ear", 15.2, 18.9], ["reels", 18.6, 25.6], ["lens", 47.9, 9.4],
		["medwall", 25.8, 4.6], ["surgery", 25.4, 7.6], ["sickbed", 31.0, 6.4], ["sickbed_2", 34.0, 6.4],
		["board_3", 39.4, 4.5], ["surgeon", 39.4, 7.4],
		["pad", 49.2, 19.4], ["cradle", 26.4, 18.9], ["cradle", 31.6, 18.9], ["cradle", 36.8, 18.9],
		["cradle", 26.2, 30.2], ["cradle", 34.8, 30.2], ["tools", 30.6, 27.6], ["lockers", 36.2, 27.6], ["engine", 40.8, 31.4],
		["seats", 46.0, 26.4], ["seats", 49.6, 26.0], ["seats", 47.8, 29.0], ["crates", 22.6, 22.8], ["crates", 43.4, 22.8], ["loader", 41.6, 22.4], ["stretcher", 40.4, 15.9]]
	p.ships = [["vx_ship_kingfisher_bare", 31.6, 18.7, PI, 16.0, 148.0], ["vx_ship_swift_bare", 26.2, 30.0, PI, 16.0, 90.0], ["vx_ship_swift_bare", 34.8, 30.0, PI, 16.0, 90.0]]
	p.robots = [["clerk", 32.5, 4.9, PI * 0.5], ["smith", 22.9, 9.6, -PI * 0.3], ["clerk", 11.0, 16.0, 0.6], ["smith", 30.6, 31.6, -PI * 0.2],
		["porter", 21.4, 18.2, 21.4, 23.4], ["box", 40.6, 10.4, 23.5, 10.4]]
	p.lights = [[47.9, 9.4, 90, 420, "#ffe2a0", 1.8], [25.4, 7.8, 100, 190, "#e8fff4", 1.0], [32.5, 6.6, 90, 190, "#ffe9d8", 0.8], [39.4, 6.4, 74, 150, BLUE, 0.7],
		[15.2, 18.9, 70, 260, BLUE, 1.0], [31.6, 18.8, 130, 260, WHITE, 0.9], [42.0, 19.0, 130, 220, WHITE, 0.7], [26.2, 29.8, 100, 190, WHITE, 0.8], [35.0, 29.8, 100, 190, WHITE, 0.8], [47.8, 27.0, 80, 170, WHITE, 0.8]]
	p.sparks = [[31.0, 30.6, 34]]
	p.lamps = [[23, 10], [30, 10], [36, 10], [42, 9], [19, 9.4], [44.4, 11], [51.4, 11], [11.4, 22], [19, 16], [22, 16], [35, 16], [44, 16], [53, 21], [24, 27.4], [41, 28], [50.6, 28], [45, 28]]
