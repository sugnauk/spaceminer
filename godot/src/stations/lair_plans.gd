extends RefCounted
## The decks of the criminal bases (lair_deck.gd), laid over their outside
## models at their own size like mother_plans.gd's: one tile is 24 world units
## inside and out, so the slip is where the slip is and the big vat stands in
## the ring you flew past.
##
## plan(id): {floors, shops, lifts, outside, marks, posts, lights, steam}.
## marks: what stands where, [kind, x, y, extra]. posts: the crew's own on
## guard, [x, y, facing, model]. lights: [x, y, height, reach, colour, k].
## steam: [x, y, height]. All in tiles, heights in world units.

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

static func plan(id: String) -> Dictionary:
	var a := Grid.new(W, H)
	var p := {"shops": {}, "lifts": [], "marks": [], "posts": [], "lights": [], "steam": []}
	match id:
		_:
			_kitchens(a, p)
	p["floors"] = [{"id": "deck", "name": str(p.deck), "lv": 1, "crowd": int(p.crowd), "sub": str(p.deck_sub), "grid": a}]
	p["outside"] = {"model": "vx_cut_den_" + id, "pieces": 8, "piece": 360.0, "at": Vector2(W, H) * 0.5, "lift": [-27.0], "scale": 1.0}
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
	a.rect(22, 13, 84, 24, 0, PLATE, "The Vat Hall")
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
	_patch(a)
	p.deck = "THE KITCHENS"
	p.deck_sub = "Vats · drying loft · Slake's table"
	p.crowd = 24
	p.shops = {"hidden": [0, 49, 5], "guns": [0, 57, 5], "bar": [0, 65, 5], "noodles": [0, 73, 5], "food2": [0, 28, 31], "rations": [0, 36, 31], "pharmacy": [0, 44, 31]}
	p.lifts = [{"id": "berth", "fl": 0, "x": 68.5, "y": 36.8, "to": -1, "label": "YOUR BERTH", "sign": "▼ YOUR BERTH"}]
	p.marks = [["pad", 64.6, 41.4, 0], ["pad", 74.6, 41.4, 1], ["pad", 84.0, 41.4, 2],
		["vat", 54, 18.4], ["hung", 79.6, 19.4], ["hung", 27.4, 16.2],
		["pot", 33.4, 16.6, 0], ["pot", 37.2, 19.6, 1], ["pot", 41.4, 16.4, 0], ["pot", 65.6, 18.6, 1], ["pot", 69.6, 21.6, 0], ["pot", 59.0, 31.0, 0], ["pot", 70.6, 31.2, 1], ["pot", 77.6, 31.0, 0],
		["still", 33.6, 21.8], ["still", 43.0, 21.6], ["still", 65.8, 22.2], ["still", 74.0, 31.0], ["still", 25.8, 28.4],
		["bench", 30.0, 28.6, 0], ["bench", 40.0, 28.6, 1], ["bench", 46.6, 28.6, 2], ["bench", 59.6, 28.4, 1], ["bench", 68.0, 28.6, 0], ["bench", 76.0, 28.6, 2], ["bench", 38.8, 23.0, 0], ["bench", 71.0, 17.6, 1],
		["rack", 52.8, 11.6, 0], ["rack", 59.8, 11.7, 1], ["rack", 67.4, 11.6, 0], ["rack", 74.0, 11.7, 1],
		["pipes", 27.0, 13.4], ["pipes", 34.4, 13.4], ["pipes", 43.0, 13.4], ["pipes", 70.6, 13.4], ["pipes", 28.0, 27.4], ["pipes", 41.0, 27.4], ["pipes", 65.0, 27.4],
		["drums", 24.0, 22.6], ["drums", 46.8, 14.8], ["drums", 62.0, 22.8], ["drums", 82.2, 23.0], ["drums", 82.0, 28.4], ["drums", 58.8, 44.0], ["drums", 71.4, 37.4], ["drums", 87.6, 37.6],
		["column", 31.0, 24.8], ["column", 48.6, 24.0], ["column", 60.0, 24.0], ["column", 73.0, 24.0], ["column", 37.0, 30.4], ["column", 52.6, 30.4], ["column", 66.6, 30.2], ["column", 88.6, 24.0], ["column", 98.4, 24.0],
		["cage", 23.8, 18.4], ["cage", 63.0, 16.6], ["cage", 80.4, 28.0], ["cage", 99.4, 27.2], ["pot", 91.2, 31.0, 0], ["pot", 97.6, 31.0, 1], ["drums", 88.4, 24.6], ["bench", 94.4, 31.6, 1],
		["names", 91.0, 21.5], ["names", 96.4, 21.5], ["names", 76.0, 36.4],
		["slake", 94.0, 26.0], ["seats", 63.4, 11.8], ["seats", 71.0, 11.8], ["crates", 60.6, 37.6], ["crates", 79.4, 37.4], ["crates", 80.4, 44.2], ["crates", 69.8, 44.4], ["loader", 73.0, 38.8]]
	p.posts = [[66.4, 38.0, 1.57, "vx_foe_bandit_b_idle"], [70.8, 38.6, 1.57, "vx_foe_bandit_heavy_idle"], [60.4, 32.2, 1.57, "vx_foe_bandit_b_idle"], [64.6, 32.2, 1.57, "vx_foe_bandit_b_idle"],
		[84.6, 26.6, 3.14, "vx_foe_bandit_heavy_idle"], [84.6, 29.2, 3.14, "vx_foe_bandit_b_idle"], [91.0, 23.8, 1.3, "vx_foe_bandit_heavy_idle"], [97.4, 23.8, 1.8, "vx_foe_bandit_heavy_idle"],
		[50.4, 12.2, 1.57, "vx_foe_bandit_sniper_idle"], [57.6, 12.3, 1.57, "vx_foe_bandit_sniper_idle"], [50.8, 25.6, 0.0, "vx_foe_bandit_b_idle"], [78.2, 23.2, 1.57, "vx_foe_bandit_b_idle"], [87.8, 43.8, 3.4, "vx_foe_bandit_b_idle"]]
	p.lights = [[51.0, 18.4, 26, 210, GREEN, 1.5], [57.0, 18.4, 26, 210, GREEN, 1.5], [33.4, 17.4, 40, 110, GREEN, 0.9], [41.4, 17.2, 40, 110, GREEN, 0.9], [37.2, 20.4, 44, 110, GREEN, 0.8], [65.6, 19.4, 44, 120, GREEN, 0.9], [69.6, 22.4, 40, 110, GREEN, 0.8],
		[59.0, 31.8, 40, 110, GREEN, 0.8], [70.6, 32.0, 44, 110, GREEN, 0.8], [77.6, 31.8, 40, 110, GREEN, 0.8],
		[79.6, 20.6, 50, 170, RED, 1.2], [27.4, 17.6, 50, 170, RED, 1.1], [62.4, 34.4, 40, 130, RED, 1.0], [86.0, 28.0, 40, 130, RED, 1.0], [88.0, 41.0, 40, 180, RED, 0.9], [58.4, 39.0, 40, 150, RED, 0.9],
		[53.0, 12.0, 66, 130, RED, 0.7], [67.4, 12.0, 66, 130, RED, 0.7]]
	p.lights += [[91.4, 26.6, 30, 120, RED, 1.3], [96.6, 26.6, 30, 120, RED, 1.3], [94.0, 24.2, 60, 90, RED, 1.0], [94.0, 28.6, 80, 130, "#ffe9b0", 1.3], [91.2, 31.8, 40, 110, GREEN, 0.8], [97.6, 31.8, 44, 110, GREEN, 0.8]]
	p.steam = [[51.4, 17.4, 14], [56.6, 19.6, 14], [52.0, 20.6, 14], [57.0, 16.4, 14], [33.4, 16.6, 44], [41.4, 16.4, 44], [37.2, 19.6, 50], [65.6, 18.6, 50], [69.6, 21.6, 44], [59.0, 31.0, 44], [70.6, 31.2, 50], [77.6, 31.0, 44], [30.0, 13.8, 40], [70.0, 13.8, 40], [91.2, 31.0, 44], [97.6, 31.0, 50]]
