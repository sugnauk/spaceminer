extends RefCounted
## The decks of the old freight line's stations (line_deck.gd), laid over their
## outside models at their own size like lair_plans.gd's: one tile is 24 world
## units inside and out.
##
## plan(id): what lair_plans.gd's plan() gives, and besides
## robots: [kind, x, y, facing] at a job, or [kind, x, y, x2, y2] on a round.
## ships: [model, x, y, facing, height, half its length], up on the blocks in the slip.

const Grid := preload("res://src/stations/deck_grid.gd")

const UP := 36.0
const PLATE := "vx_int_floor_walk"
const DARK := "vx_int_floor_dark"
const DOCK := "vx_int_hangar_deck"
const OPEN := "vx_lw_slip"

const WHITE := "#ffe9c8"
const FIRE := "#ff7a2a"
const BLUE := "#6fb4ff"

static func plan(id: String) -> Dictionary:
	var a := Grid.new(80, 40)
	var p := {"shops": {}, "lifts": [], "marks": [], "lights": [], "sparks": [], "lamps": [], "robots": [], "ships": []}
	match id:
		_:
			_works(a, p)
	p["floors"] = [{"id": "deck", "name": str(p.deck), "lv": 1, "crowd": int(p.crowd), "sub": str(p.deck_sub), "grid": a}]
	p["outside"] = {"model": "vx_cut_line_" + id, "pieces": 5, "piece": 360.0, "at": Vector2(40, 20), "lift": [-27.0], "scale": 1.0}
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
