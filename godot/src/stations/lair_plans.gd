extends RefCounted
## The decks of the criminal bases (lair_deck.gd), laid over their outside
## models at their own size like mother_plans.gd's: one tile is 24 world units
## inside and out, so the slip is where the slip is and the big vat stands in
## the ring you flew past.
##
## plan(id): {floors, shops, lifts, outside, marks, posts, lights, steam}.
## marks: what stands where, [kind, x, y, extra]. posts: the crew's own on
## guard, [x, y, facing, model]. lights: [x, y, height, reach, colour, k].
## steam: [x, y, height]. sparks: [x, y, height], where a torch is cutting.
## back: {name, at, house: [x, y, facing]}, the back room (back_room.gd), and
## users: [drug ("" for crew), pose, x, y, facing] who is in it.
## lamps: [x, y], the hard white ones. All in tiles, heights in world units.

const Grid := preload("res://src/stations/deck_grid.gd")

const W := 120
const H := 55
const UP := 36.0

const PLATE := "vx_int_floor_walk"
const DARK := "vx_int_floor_dark"
const DOCK := "vx_int_hangar_deck"
const GRATE := "vx_ld_grate"

const GREEN := "#8fe03a"
const RED := "#ff2430"
const HOT := "#ff8a3a"
const SAND := "vx_ld_sand"

static func plan(id: String) -> Dictionary:
	var a := Grid.new(W, H)
	var p := {"shops": {}, "lifts": [], "marks": [], "posts": [], "lights": [], "steam": [], "sparks": [], "lamps": [], "users": []}
	match id:
		"split":
			_split(a, p)
		"liner":
			_liner(a, p)
		_:
			_kitchens(a, p)
	p["floors"] = [{"id": "deck", "name": str(p.deck), "lv": 1, "crowd": int(p.crowd), "sub": str(p.deck_sub), "grid": a}]
	p["outside"] = {"model": "vx_cut_den_" + id, "pieces": 8, "piece": 360.0, "at": Vector2(W, H) * 0.5, "lift": [-27.0], "scale": 1.0}
	if id == "kitchens":                # plates of the rooms' own size, not the blown-up hull
		p["outside"] = {"rim": 6, "plate": "vx_rim_clan"}
	return p

## Whatever plate was to hand.
static func _patch(gr):
	for y in range(gr.h):
		for x in range(gr.w):
			var i: int = y * gr.w + x
			if gr.tile[i] == PLATE:
				if absi(hash(Vector2i(x / 3, (y + x / 3) / 2))) % 10 < 5:
					gr.tile[i] = DARK

## Slake's Kitchens: up from the slip into the cook line, the vat hall behind
## it with a gantry over the brew, the drying loft over that, and her own room
## in the bow of the third hull.
static func _kitchens(a, p: Dictionary):
	a.rect(57, 36, 89, 45, 0, DOCK, "The Slip")
	a.rect(60, 33, 65, 36, 0, DARK, "The Ramp")
	a.rect(24, 27, 84, 31, 0, PLATE, "The Cook Line")
	a.rect(28, 31, 52, 36, 0, PLATE, "The Cook Line")
	a.rect(56, 31, 82, 33, 0, PLATE, "The Cook Line")
	a.rect(28, 13, 84, 24, 0, PLATE, "The Vat Hall")
	for x in [28, 74]:
		a.rect(x, 24, x + 5, 27, 0, DARK, "The Vat Hall")
	a.rect(50, 24, 58, 27, 0, DARK, "The Vat Hall")
	a.rect(48, 5, 81, 13, UP, PLATE, "The Drying Loft")
	a.stairs(60, 13, 4, 0, UP)
	a.stairs(76, 13, 4, 0, UP)
	# over the vat on a gantry two tiles wide
	a.rect(53, 13, 55, 23, UP, GRATE, "The Gantry")
	a.stairs(53, 23, 2, 0, UP)
	a.rect(84, 26, 87, 30, 0, DARK, "Slake's Table")
	a.octagon(86, 21, 101, 33, 3, 0, PLATE, "Slake's Table")
	a.rect(15, 14, 26, 23, 0, DARK, "The Tasting Room")
	a.rect(26, 17, 28, 20, 0, DARK, "The Tasting Room")
	_patch(a)
	p.deck = "THE KITCHENS"
	p.deck_sub = "Vats · drying loft · Slake's table"
	p.crowd = 24
	p.shops = {"hidden": [0, 49, 5], "guns": [0, 57, 5], "bar": [0, 65, 5], "noodles": [0, 73, 5], "food2": [0, 28, 31], "rations": [0, 36, 31], "pharmacy": [0, 44, 31]}
	p.lifts = [{"id": "berth", "fl": 0, "x": 68.5, "y": 36.8, "to": -1, "label": "YOUR BERTH", "sign": "▼ YOUR BERTH"}]
	p.marks = [["pad", 64.6, 41.4, 0], ["pad", 74.6, 41.4, 1], ["pad", 84.0, 41.4, 2], ["store", 69.6, 41.6],
		["vat", 54, 18.4], ["hung", 79.6, 19.4],
		["pot", 33.4, 16.6, 0], ["pot", 37.2, 19.6, 1], ["pot", 41.4, 16.4, 0], ["pot", 65.6, 18.6, 1], ["pot", 69.6, 21.6, 0], ["pot", 59.0, 31.0, 0], ["pot", 70.6, 31.2, 1], ["pot", 77.6, 31.0, 0],
		["still", 43.0, 21.6], ["still", 65.8, 22.2], ["still", 74.0, 31.0], ["still", 25.8, 28.4],
		["bench", 30.0, 28.6, 0], ["bench", 40.0, 28.6, 1], ["bench", 46.6, 28.6, 2], ["bench", 59.6, 28.4, 1], ["bench", 68.0, 28.6, 0], ["bench", 76.0, 28.6, 2], ["bench", 38.8, 23.0, 0], ["bench", 71.0, 17.6, 1],
		["rack", 52.8, 11.6, 0], ["rack", 59.8, 11.7, 1], ["rack", 67.4, 11.6, 0], ["rack", 74.0, 11.7, 1],
		["pipes", 34.4, 13.4], ["pipes", 43.0, 13.4], ["pipes", 70.6, 13.4], ["pipes", 28.0, 27.4], ["pipes", 41.0, 27.4], ["pipes", 65.0, 27.4],
		["drums", 46.8, 14.8], ["drums", 62.0, 22.8], ["drums", 82.2, 23.0], ["drums", 82.0, 28.4], ["drums", 58.8, 44.0], ["drums", 71.4, 37.4], ["drums", 87.6, 37.6],
		["column", 31.0, 24.8], ["column", 48.6, 24.0], ["column", 60.0, 24.0], ["column", 73.0, 24.0], ["column", 37.0, 30.4], ["column", 52.6, 30.4], ["column", 66.6, 30.2], ["column", 88.6, 24.0], ["column", 98.4, 24.0],
		["cage", 63.0, 16.6], ["cage", 80.4, 28.0], ["cage", 99.4, 27.2], ["pot", 91.2, 31.0, 0], ["pot", 97.6, 31.0, 1], ["drums", 88.4, 24.6], ["bench", 94.4, 31.6, 1],
		["names", 91.0, 21.5], ["names", 96.4, 21.5], ["names", 76.0, 36.4],
		["slake", 94.0, 26.0], ["seats", 63.4, 11.8], ["seats", 71.0, 11.8], ["crates", 60.6, 37.6], ["crates", 79.4, 37.4], ["crates", 80.4, 44.2], ["crates", 69.8, 44.4], ["loader", 73.0, 38.8]]
	p.marks += [["couch", 17.6, 15.1], ["stack", 20.6, 15.0], ["couch", 23.6, 15.1], ["litter", 17.4, 17.4], ["litter", 23.4, 17.4], ["mattress", 17.4, 21.2], ["mattress", 23.2, 21.4], ["stack", 15.9, 18.6], ["strips", 27.0, 18.6],
		["redtube", 17.6, 14.3], ["redtube", 23.6, 14.3]]
	p.back = {"name": "The Tasting Room", "at": [20.6, 18.4], "house": [24.8, 17.9, 2.6]}
	p.users = [["", "idle", 22.6, 21.6, 3.6], ["", "idle", 21.2, 22.3, 0.4], ["driftmoss", "sit", 16.5, 15.5, 1.57], ["starsalt", "sit", 18.8, 15.5, 1.2], ["burnrush", "ease", 19.8, 18.4, 1.57], ["burnrush", "ease", 21.4, 19.2, 2.6], ["spawnglass", "sit", 23.7, 15.5, 1.57], ["driftmoss", "down", 17.6, 21.5, 0.0], ["starsalt", "kneel", 25.2, 20.0, 2.4]]
	p.posts = [[66.4, 38.0, 1.57, "vx_foe_bandit_b_idle"], [70.8, 38.6, 1.57, "vx_foe_bandit_heavy_idle"], [60.4, 32.2, 1.57, "vx_foe_bandit_b_idle"], [64.6, 32.2, 1.57, "vx_foe_bandit_b_idle"],
		[84.6, 26.6, 3.14, "vx_foe_bandit_heavy_idle"], [84.6, 29.2, 3.14, "vx_foe_bandit_b_idle"], [91.0, 23.8, 1.3, "vx_foe_bandit_heavy_idle"], [97.4, 23.8, 1.8, "vx_foe_bandit_heavy_idle"],
		[50.4, 12.2, 1.57, "vx_foe_bandit_sniper_idle"], [57.6, 12.3, 1.57, "vx_foe_bandit_sniper_idle"], [50.8, 25.6, 0.0, "vx_foe_bandit_b_idle"], [78.2, 23.2, 1.57, "vx_foe_bandit_b_idle"], [87.8, 43.8, 3.4, "vx_foe_bandit_b_idle"]]
	p.lights = [[51.0, 18.4, 26, 210, GREEN, 1.5], [57.0, 18.4, 26, 210, GREEN, 1.5], [33.4, 17.4, 40, 110, GREEN, 0.9], [41.4, 17.2, 40, 110, GREEN, 0.9], [37.2, 20.4, 44, 110, GREEN, 0.8], [65.6, 19.4, 44, 120, GREEN, 0.9], [69.6, 22.4, 40, 110, GREEN, 0.8],
		[59.0, 31.8, 40, 110, GREEN, 0.8], [70.6, 32.0, 44, 110, GREEN, 0.8], [77.6, 31.8, 40, 110, GREEN, 0.8],
		[79.6, 20.6, 50, 170, RED, 1.2], [62.4, 34.4, 40, 130, RED, 1.0], [86.0, 28.0, 40, 130, RED, 1.0], [88.0, 41.0, 40, 180, RED, 0.9], [58.4, 39.0, 40, 150, RED, 0.9],
		[53.0, 12.0, 66, 130, RED, 0.7], [67.4, 12.0, 66, 130, RED, 0.7]]
	p.lights += [[91.4, 26.6, 30, 120, RED, 1.3], [96.6, 26.6, 30, 120, RED, 1.3], [94.0, 24.2, 60, 90, RED, 1.0], [94.0, 28.6, 80, 130, "#ffe9b0", 1.3], [91.2, 31.8, 40, 110, GREEN, 0.8], [97.6, 31.8, 44, 110, GREEN, 0.8]]
	p.lights += [[17.6, 16.0, 60, 130, RED, 0.95], [23.6, 16.0, 60, 130, RED, 0.95], [20.6, 20.4, 60, 150, RED, 1.2], [27.0, 18.6, 40, 80, RED, 1.2]]
	p.lamps = [[36, 22], [70, 19.6], [33, 29.6], [48, 29.6], [63, 29.4], [79, 29.6], [94, 27.6], [62.4, 39.4], [77, 39.6], [53, 9.6], [69, 9.6]]
	p.steam = [[51.4, 17.4, 14], [56.6, 19.6, 14], [52.0, 20.6, 14], [57.0, 16.4, 14], [33.4, 16.6, 44], [41.4, 16.4, 44], [37.2, 19.6, 50], [65.6, 18.6, 50], [69.6, 21.6, 44], [59.0, 31.0, 44], [70.6, 31.2, 50], [77.6, 31.0, 44], [30.0, 13.8, 40], [70.0, 13.8, 40], [91.2, 31.0, 44], [97.6, 31.0, 50]]

## Splitrock: the crack is the floor, with three stolen ships in it at three
## stages of being nobody's. Over its north side the parts ledge and the paint
## bays, over that the ledge with the shops, and the foreman's window at the
## west end of it, where she sees all of the floor.
static func _split(a, p: Dictionary):
	a.rect(33, 27, 91, 37, 0, DOCK, "The Cutting Floor")
	a.rect(31, 29, 33, 35, 0, DARK, "The Cutting Floor")
	a.rect(30, 17, 90, 27, UP, PLATE, "The Parts Ledge")
	a.rect(28, 20, 30, 25, UP, DARK, "The Parts Ledge")
	a.rect(66, 19, 90, 27, UP, PLATE, "The Paint Bays")
	for x in [44, 60]:
		a.stairs(x, 27, 4, 0, UP)
	a.stairs(86, 27, 4, 0, UP)
	a.rect(40, 9, 88, 17, UP * 2.0, PLATE, "The Shelf")
	for x in [46, 70]:
		a.stairs(x, 17, 4, UP, UP * 2.0)
	a.rect(37, 13, 40, 16, UP * 2.0, DARK, "The Foreman's Window")
	a.octagon(23, 8, 38, 18, 2, UP * 2.0, PLATE, "The Foreman's Window")
	a.rect(42, 37, 78, 44, 0, PLATE, "The Low Side")
	a.rect(38, 37, 42, 40, 0, DARK, "The Low Side")
	a.rect(24, 38, 36, 47, 0, DARK, "The Dead Shift")
	a.rect(36, 41, 42, 44, 0, DARK, "The Dead Shift")
	_patch(a)
	p.deck = "SPLITROCK"
	p.deck_sub = "Cutting floor · parts · paint bays · the foreman"
	p.crowd = 26
	p.shops = {"hidden": [0, 40, 9], "systems": [0, 48, 9], "ordnance": [0, 56, 9], "bar": [0, 64, 9], "gear": [0, 72, 9], "paint": [0, 80, 9],
		"rations": [0, 46, 39], "fleet": [0, 54, 39], "pharmacy": [0, 62, 39], "bots": [0, 70, 39]}
	p.lifts = [{"id": "berth", "fl": 0, "x": 82.0, "y": 28.4, "to": -1, "label": "YOUR BERTH", "sign": "▼ YOUR BERTH"}]
	p.marks = [["pad", 85.6, 32.8, 0], ["pad", 76.4, 32.8, 1], ["store", 81.0, 33.6],
		["wreck", 64.4, 32.4, 0], ["wreck", 51.6, 32.4, 1], ["wreck", 39.4, 32.4, 2],
		["torch", 71.4, 30.0], ["torch", 57.6, 35.0], ["torch", 46.0, 29.4],
		["bells", 34.6, 21.2], ["bells", 41.0, 21.2], ["plates", 54.6, 21.2, 0], ["plates", 61.0, 21.2, 1], ["plates", 33.6, 25.2, 1],
		["bay", 69.6, 21.6, 0], ["bay", 76.6, 21.6, 1], ["bay", 83.6, 21.6, 2],
		["hook", 52.6, 25.2], ["hook", 65.0, 25.0], ["hook", 73.2, 29.0], ["hook", 34.2, 28.6],
		["sorted", 41.2, 18.0], ["sorted", 53.4, 18.0], ["sorted", 58.6, 18.0], ["sorted", 65.0, 18.0],
		["column", 36.6, 26.4], ["column", 50.6, 26.4], ["column", 57.6, 26.4], ["column", 67.4, 26.4], ["column", 80.0, 26.4], ["column", 56.0, 16.2], ["column", 64.0, 16.2], ["column", 80.0, 16.2],
		["drums", 48.4, 28.0], ["drums", 70.4, 25.0], ["drums", 88.6, 25.6], ["drums", 40.0, 38.4], ["drums", 90.0, 35.8], ["drums", 32.4, 29.8], ["pipes", 79.6, 28.0],
		["hung", 61.4, 25.0], ["cage", 43.4, 15.8], ["cage", 85.0, 15.6], ["cage", 30.6, 23.4],
		["names", 27.0, 8.6], ["trophy", 32.2, 9.2], ["cutler", 30.4, 12.8], ["sorted", 25.4, 16.4], ["plates", 34.8, 16.6, 0],
		["seats", 53.0, 15.4], ["seats", 75.4, 15.6], ["crates", 70.4, 36.0], ["crates", 80.8, 36.2], ["crates", 57.4, 28.4], ["crates", 44.2, 38.2], ["crates", 76.8, 38.0], ["loader", 60.4, 38.2], ["loader", 73.0, 35.8]]
	p.posts = [[80.0, 29.6, 1.57, "vx_foe_bandit_heavy_idle"], [84.2, 29.6, 1.57, "vx_foe_bandit_b_idle"], [43.0, 28.0, 1.57, "vx_foe_bandit_b_idle"], [59.2, 28.2, 1.57, "vx_foe_bandit_b_idle"],
		[38.8, 13.4, 0.4, "vx_foe_bandit_heavy_idle"], [38.8, 15.6, 0.4, "vx_foe_bandit_b_idle"], [26.6, 11.2, 1.0, "vx_foe_bandit_heavy_idle"], [34.6, 11.4, 2.0, "vx_foe_bandit_heavy_idle"],
		[50.6, 16.3, 1.57, "vx_foe_bandit_sniper_idle"], [66.6, 16.3, 1.57, "vx_foe_bandit_sniper_idle"], [81.0, 24.6, 1.57, "vx_foe_bandit_b_idle"], [39.6, 36.0, 0.0, "vx_foe_bandit_b_idle"], [73.4, 38.0, 4.7, "vx_foe_bandit_b_idle"]]
	p.lights = [[64.6, 31.0, 60, 230, HOT, 1.2], [53.4, 31.0, 60, 220, HOT, 1.1], [41.6, 31.4, 60, 210, HOT, 1.0], [80.6, 33.0, 60, 240, RED, 1.1], [89.4, 30.0, 50, 160, RED, 1.0],
		[33.0, 34.6, 40, 170, RED, 1.0], [38.0, 22.6, 66, 180, RED, 1.0], [47.6, 23.8, 66, 170, RED, 0.9], [58.0, 22.4, 66, 170, RED, 0.9], [69.6, 23.4, 72, 150, RED, 1.4], [76.6, 23.4, 72, 140, "#2fb8b0", 0.8], [83.6, 23.4, 72, 140, "#ffb23a", 0.9],
		[45.4, 15.4, 104, 170, RED, 0.9], [61.0, 15.4, 104, 170, RED, 0.9], [77.0, 15.4, 104, 170, RED, 0.9], [54.6, 38.6, 40, 170, RED, 0.8], [68.4, 38.6, 40, 170, RED, 0.8], [40.4, 38.4, 40, 130, RED, 0.8]]
	p.lights += [[27.0, 13.0, 104, 130, RED, 1.2], [33.8, 13.0, 104, 130, RED, 1.2], [30.4, 14.6, 130, 130, "#ffe2b8", 1.3]]
	p.lamps = [[84, 30.4], [70.4, 33.6], [57.4, 31.4], [45.2, 34.4], [35, 30.6], [37, 23.6], [56.4, 23.8], [73, 24.8], [86.6, 24.6], [48.6, 15.4], [68.6, 15.4], [82.4, 15.4], [30.4, 14.6], [50, 38.2], [66, 38.2], [75, 38.2]]
	# a pocket cut in the rock where the shift goes when it can't sleep
	p.back = {"name": "The Dead Shift", "at": [30.0, 42.6], "house": [34.4, 40.3, 2.4]}
	p.marks += [["couch", 27.0, 39.1], ["stack", 30.0, 39.0], ["stack", 32.2, 39.0], ["fire", 30.6, 43.2], ["litter", 26.6, 41.7], ["mattress", 26.2, 45.4], ["mattress", 33.6, 45.6], ["crates", 25.0, 43.4], ["strips", 38.4, 42.6], ["redtube", 27.0, 38.3], ["drums", 34.8, 38.8]]
	p.users = [["", "idle", 32.6, 41.6, 2.8], ["", "idle", 28.2, 45.4, -0.7], ["burnrush", "ease", 28.6, 42.0, 0.6], ["burnrush", "ease", 32.6, 43.8, 3.0], ["burnrush", "ease", 30.4, 45.2, -1.4], ["starsalt", "sit", 25.9, 39.5, 1.57], ["driftmoss", "sit", 28.2, 39.5, 1.4], ["driftmoss", "down", 33.8, 45.9, 0.0], ["starsalt", "kneel", 25.4, 41.0, 0.6]]
	p.posts += [[40.4, 41.4, 0.4, "vx_foe_bandit_heavy_idle"]]
	p.lights += [[27.0, 40.2, 60, 130, RED, 0.9], [33.0, 40.4, 60, 120, RED, 0.7], [38.4, 42.6, 40, 90, RED, 1.2], [26.4, 45.0, 50, 120, RED, 0.7]]
	p.sparks = [[69.6, 31.4, 34], [55.6, 33.8, 30], [43.8, 31.0, 26], [67.0, 34.6, 20]]


## The Last Call: the pool deck aft, a gallery of shops over the promenade, the
## ballroom amidships with its floor taken out for the fights, and the
## first-class lounge in the bow where the rock came through the wall. The
## gallery runs round three sides of the pit; the fighters' gate is the fourth.
static func _liner(a, p: Dictionary):
	a.octagon(13, 20, 30, 35, 3, 0, PLATE, "The Pool Deck")
	a.rect(28, 25, 58, 34, 0, PLATE, "The Promenade")
	a.rect(26, 26, 30, 29, 0, PLATE, "The Promenade")
	a.rect(30, 18, 57, 26, UP, PLATE, "The Gallery")
	a.rect(57, 36, 89, 45, 0, DOCK, "The Valet Dock")
	a.rect(56, 30, 70, 36, 0, DARK, "The Crew Gate")
	a.ellipse(63.0, 22.6, 8.9, 8.6, UP, PLATE, "The Gallery")
	a.ellipse(63.0, 22.6, 6.1, 5.6, 0, SAND, "The Pit")
	a.rect(61, 27, 65, 31, 0, SAND, "The Fighters' Gate")
	a.rect(61, 30, 65, 32, 0, DARK, "The Fighters' Gate")
	a.octagon(70, 15, 83, 28, 3, UP, PLATE, "The First-Class Lounge")
	a.rect(69, 19, 72, 25, UP, DARK, "The First-Class Lounge")
	a.rect(85, 16, 97, 26, UP, DARK, "The Powder Room")
	a.rect(82, 20, 85, 23, UP, DARK, "The Powder Room")
	a.stairs(26, 24, 4, 0, UP)
	a.rect(26, 21, 31, 24, UP, PLATE, "The Gallery")
	a.stairs(54, 26, 3, 0, UP)
	_patch(a)
	p.deck = "THE LAST CALL"
	p.deck_sub = "Pool · gallery · the pit · first-class lounge"
	p.crowd = 34
	p.shops = {"bar": [0, 16, 20], "hidden": [0, 31, 18], "armour": [0, 39, 18], "guns": [0, 47, 18], "decor": [0, 30, 29], "rations": [0, 38, 29], "pharmacy": [0, 46, 29]}
	p.lifts = [{"id": "berth", "fl": 0, "x": 67.6, "y": 36.8, "to": -1, "label": "YOUR BERTH", "sign": "▼ YOUR BERTH"}]
	p.marks = [["pad", 64.4, 41.5, 0], ["pad", 74.2, 41.5, 1], ["pad", 84.0, 41.5, 2], ["store", 69.3, 41.6],
		["pool", 21.4, 29.4], ["lounger", 15.6, 27.0, 0], ["lounger", 15.4, 30.4, 1], ["lounger", 27.4, 31.4, 0], ["lounger", 24.0, 33.2, 1], ["lounger", 19.0, 33.4, 0],
		["pillar", 28.6, 29.6], ["pillar", 57.4, 28.6], ["pillar", 31.0, 25.4], ["pillar", 39.4, 25.6], ["pillar", 47.4, 25.6], ["pillar", 72.6, 17.4], ["pillar", 72.6, 26.4],
		["mast", 56.4, 16.9], ["mast", 69.6, 17.0], ["mast", 56.4, 27.9], ["mast", 69.6, 27.8],
		["gate", 63.0, 30.7], ["board", 67.6, 32.6], ["rope", 58.4, 31.0], ["ring", 63.0, 22.4],
		["luggage", 59.0, 34.6, 0], ["luggage", 69.0, 34.8, 1], ["luggage", 29.2, 22.0, 1], ["luggage", 72.0, 37.6, 0], ["luggage", 34.6, 28.2, 1],
		["piano", 80.0, 24.6], ["booth", 74.0, 24.4], ["booth", 79.4, 17.6], ["chandelier", 74.4, 18.6], ["loot", 77.0, 15.6], ["easel", 81.2, 20.4],
		["fairweather", 77.6, 21.4],
		["cage", 80.4, 37.6], ["drums", 87.2, 37.6], ["crates", 77.6, 37.4], ["crates", 80.0, 44.2], ["loader", 69.6, 44.0], ["pipes", 48.0, 27.0], ["seats", 43.0, 25.2], ["seats", 51.0, 25.2]]
	p.posts = [[65.6, 37.6, 1.57, "vx_foe_bandit_b_idle"], [70.0, 37.8, 1.57, "vx_foe_bandit_heavy_idle"], [60.0, 32.6, 1.57, "vx_foe_bandit_heavy_idle"], [66.0, 31.6, 1.57, "vx_foe_bandit_b_idle"],
		[70.4, 19.8, 3.14, "vx_foe_bandit_heavy_idle"], [70.4, 24.4, 3.14, "vx_foe_bandit_heavy_idle"], [75.2, 21.0, 2.6, "vx_foe_bandit_b_idle"], [80.2, 22.0, 0.6, "vx_foe_bandit_b_idle"],
		[56.6, 20.2, 0.0, "vx_foe_bandit_sniper_idle"], [66.8, 15.4, 1.9, "vx_foe_bandit_sniper_idle"], [25.4, 29.8, 2.6, "vx_foe_bandit_b_idle"], [87.6, 43.6, 3.4, "vx_foe_bandit_b_idle"]]
	p.lights = [[63.0, 22.6, 130, 190, "#ffe0b8", 1.9], [58.6, 21.0, 70, 130, RED, 1.0], [67.4, 21.0, 70, 130, RED, 1.0], [63.0, 16.6, 76, 170, RED, 1.0], [63.0, 30.6, 60, 130, RED, 1.2],
		[21.4, 29.4, 14, 190, "#ff3048", 1.3], [18.0, 32.6, 40, 130, RED, 0.8], [27.4, 27.4, 50, 150, RED, 0.9], [36.0, 27.4, 50, 160, RED, 0.8], [44.0, 27.4, 50, 160, RED, 0.8], [52.4, 28.4, 50, 160, RED, 0.9],
		[35.0, 24.6, 76, 150, "#ff7a50", 0.8], [43.0, 24.6, 76, 150, "#ff7a50", 0.8], [51.0, 24.6, 76, 150, "#ff7a50", 0.8],
		[77.6, 22.6, 100, 130, "#ffe2b8", 1.4], [74.0, 24.4, 60, 100, RED, 1.0], [79.4, 17.6, 60, 100, RED, 1.0], [81.0, 25.4, 66, 120, "#ff7a50", 0.9], [74.4, 18.6, 56, 110, "#ffb060", 0.8],
		[60.4, 38.6, 40, 170, RED, 0.9], [87.6, 41.0, 40, 180, RED, 0.9]]
	# behind the lounge, for guests who don't want to be seen to stay
	p.back = {"name": "The Powder Room", "at": [91.0, 21.4], "house": [95.4, 19.2, 2.6]}
	p.marks += [["couch", 87.8, 17.1], ["stack", 90.9, 17.0], ["couch", 94.0, 17.1], ["litter", 87.6, 19.5], ["litter", 93.8, 21.4], ["lounger", 86.4, 23.8, 0], ["mattress", 90.0, 24.6], ["strips", 84.0, 21.6], ["redtube", 87.8, 16.3], ["redtube", 94.0, 16.3], ["chandelier", 93.6, 24.4]]
	p.users = [["", "idle", 86.6, 21.0, 0.5], ["", "idle", 87.8, 22.0, 3.9], ["spawnglass", "sit", 86.7, 17.5, 1.57], ["spawnglass", "sit", 89.0, 17.5, 1.3], ["starsalt", "sit", 94.2, 17.5, 1.57], ["starsalt", "ease", 90.6, 20.6, 1.8], ["driftmoss", "ease", 92.0, 21.8, 2.6], ["spawnglass", "down", 90.2, 24.9, 0.0], ["driftmoss", "kneel", 92.2, 19.4, 2.0]]
	p.posts += [[82.6, 23.6, -1.2, "vx_foe_bandit_heavy_idle"]]
	p.lights += [[87.8, 18.2, 96, 140, "#ff2f8e", 1.1], [94.0, 18.2, 96, 140, "#ff2f8e", 1.1], [91.0, 22.6, 96, 170, "#9a3cff", 1.1], [84.0, 21.6, 80, 90, RED, 1.2]]
	p.lamps = [[18.4, 26.4], [25.0, 32.0], [33, 27.6], [41, 27.6], [49.6, 27.6], [34.6, 24.6], [42.6, 24.6], [50.6, 24.6], [58.4, 33.4], [68.2, 34.0], [62.4, 38.0], [77, 39.6], [77.6, 22.6]]
