extends RefCounted
## The hand-drawn decks of the Scythe, the Sirocco, the Katar and the Glaive:
## rows as in ship_decks.gd, which reads them (pieces:
## art/voxel/pipeline/ship_decks_wings.py; sizes and rooms also in its
## SHAPES). The rooms run out into the wings and stay inside the hull's
## outline; ship_layout.GROWN sets each hull over its deck so that this holds:
## change the two together. The seat is under the cockpit you see.

const WARM := Color(1.0, 0.76, 0.48)
const FIRE := Color(1.0, 0.5, 0.18)
const LAMP := Color(1.0, 0.86, 0.68)
const GOLD := Color(1.0, 0.82, 0.45)
const RED := Color(1.0, 0.28, 0.16)
const ICE := Color(0.72, 0.9, 1.0)

const BERTHS := {}

const PLANS := {
	# a picnic, indoors, with a cake
	"sirocco": {
		"size": [11, 13], "own": true, "bow": true, "porch": GOLD,
		"rooms": [["nose", 2, 4], ["bridge", 3, 3], ["hab", 2, 1], ["hab", 3, 0], ["cargo", 3, 2]],
		"doors": {5: 5, 10: 5}, "parts": [],
		"fit": [["stand", 1.6, 5.45], ["med_station", 2.7, 5.4], ["fridge", 9.4, 5.4], ["bunk", 10.42, 8.1, "cot"], ["bench", 3.6, 10.4], ["wall", 7.4, 10.4], ["tiny_locker", 2.0, 10.4]],
		"set": [
			["cooler", 7.4, 5.45, [6.0, 5.05, 8.8, 5.75]],
			["hamper", 2.5, 8.55, [2.7, 7.7, 3.75, 8.4]],
			["horn", 0.9, 7.45, [0.2, 7.1, 1.6, 7.75]],
			["large_armchair", 7.3, 8.6, [6.8, 8.1, 7.8, 9.07]]],
		"bays": [[2, 12, 1, 1], [8, 12, 1, 1]],
		"spots": [],
		"wash": {"hab": [GOLD, 0.35], "cargo": [LAMP, 0.35]},
		"lights": [[5.5, 3.4, 2.2, WARM, 0.7], [7.4, 6.2, 2.4, GOLD, 1.2], [2.4, 6.4, 2.0, LAMP, 0.8], [2.6, 8.6, 2.6, WARM, 1.1], [7.4, 8.4, 2.2, WARM, 0.9], [10.2, 8.2, 1.8, WARM, 0.8], [5.5, 11.4, 2.8, LAMP, 0.8]],
	},
	# the court that shares out the prize. Everyone is innocent until weighed
	"scythe": {
		"size": [15, 23], "own": true, "bow": true, "porch": GOLD,
		"rooms": [["nose", 2, 6], ["bridge", 3, 5], ["hab", 2, 5], ["hab", 5, 6], ["crew", 1, 5], ["crew", 1, 4], ["crew", 3, 0], ["workdeck", 3, 0],
			["cargo", 1, 0], ["cargo", 1, 1], ["cargo", 1, 2]],
		"doors": {5: 7, 12: 7, 17: 7, 20: 7}, "parts": [],
		"fit": [
			["fridge", 5.5, 5.4], ["med_station", 6.5, 5.4], ["galley", 9.0, 5.4],
			["bunk", 12.8, 14.9, "cot_b"], ["bunk", 14.25, 14.9, "cot_a"], ["locker", 11.4, 14.4],
			["wall", 4.6, 17.4], ["bench", 10.4, 17.4], ["locker", 5.6, 20.4], ["locker", 9.4, 20.4], ["stand", 4.6, 20.45], ["stand", 10.4, 20.45]],
		"set": [
			["table", 7.5, 14.3, [6.55, 13.9, 8.45, 14.7]],
			["court", 2.05, 14.6, [0.15, 14.3, 3.95, 15.0]],
			["dock", 2.05, 16.35, [1.45, 15.95, 2.65, 16.7]],
			["scales", 4.75, 15.75, [4.4, 15.45, 5.1, 16.0]],
			["hooks", 1.7, 17.45, [0.1, 17.05, 3.3, 17.8]],
			["plates", 13.2, 17.45, [11.7, 17.05, 14.7, 17.9]],
			["reactor", 2.0, 19.0, [0.6, 18.35, 3.4, 19.55]],
			["haul", 12.8, 19.1, [11.3, 18.5, 14.2, 19.6]]],
		"bays": [[0, 20, 2, 1], [13, 20, 2, 1], [1, 21, 2, 1], [12, 21, 2, 1]],
		"spots": [
			["seat", 6.95, 13.55, 90], ["seat", 8.05, 13.55, 90], ["seat", 6.95, 15.1, -90], ["seat", 8.05, 15.1, -90],
			["brew", 9.0, 6.2, -90], ["bunk", 12.8, 14.85, 90], ["bunk", 14.25, 14.85, 90],
			["helm", 9.1, 3.9, -90], ["gun", 5.9, 3.9, -90], ["engine", 3.8, 19.0, 180], ["med", 6.5, 6.2, -90], ["hold", 7.5, 21.6, 90]],
		"wash": {"bridge": [LAMP, 0.35], "hab": [LAMP, 0.35], "crew": [WARM, 0.35], "workdeck": [LAMP, 0.4], "cargo": [LAMP, 0.45]},
		"lights": [
			[7.5, 3.2, 2.6, RED, 0.6], [7.5, 6.2, 2.2, WARM, 0.9], [7.5, 8.6, 1.8, RED, 0.7], [7.5, 10.8, 1.8, RED, 0.7],
			[7.5, 14.0, 2.8, WARM, 1.2], [2.0, 15.2, 2.6, GOLD, 1.2], [4.6, 15.8, 1.8, GOLD, 0.8], [11.2, 15.6, 2.0, WARM, 0.7], [13.5, 15.2, 2.0, WARM, 0.7],
			[2.0, 18.9, 2.6, FIRE, 1.3], [12.8, 18.9, 2.4, GOLD, 1.1], [7.5, 18.4, 2.4, LAMP, 0.8], [7.5, 21.6, 3.0, LAMP, 0.7]],
	},
	# a knife thrower. The volunteer has the evening off
	"katar": {
		"size": [11, 14], "own": true, "bow": true, "porch": ICE,
		"rooms": [["nose", 2, 4], ["bridge", 3, 4], ["hab", 1, 2], ["hab", 5, 0], ["cargo", 3, 0]],
		"doors": {5: 5, 11: 5}, "parts": [],
		"fit": [["tiny_locker", 2.5, 5.4], ["stand", 8.5, 5.45], ["bunk", 0.6, 7.3, "cot"], ["fridge", 1.5, 6.4], ["locker", 9.5, 6.4], ["wall", 1.4, 11.4], ["bench", 9.4, 11.4], ["med_station", 3.6, 11.4]],
		"set": [
			["wheel", 3.9, 5.75, [2.9, 5.35, 4.9, 6.15]],
			["knives", 7.2, 5.45, [5.9, 5.05, 8.0, 5.75]],
			["large_drums", 9.9, 9.6, [9.15, 9.07, 10.74, 10.16]], ["large_kitbags", 1.1, 9.8]],
		"bays": [[0, 13, 1, 1], [10, 13, 1, 1]],
		"spots": [],
		"wash": {"hab": [LAMP, 0.35], "cargo": [LAMP, 0.4]},
		"lights": [[5.5, 3.4, 2.2, RED, 0.5], [3.9, 6.6, 2.4, LAMP, 1.3], [7.2, 6.4, 2.0, WARM, 1.0], [0.9, 7.6, 1.8, WARM, 0.8], [2.0, 9.2, 1.8, RED, 0.8], [9.0, 9.2, 2.0, RED, 0.8], [5.5, 9.4, 2.0, WARM, 0.6], [1.6, 12.2, 2.0, LAMP, 0.8], [9.3, 12.2, 2.2, WARM, 0.9]],
	},
	# a barber's. He does the close shaves himself
	"glaive": {
		"size": [9, 14], "own": true, "bow": true, "porch": ICE,
		"rooms": [["nose", 2, 3], ["bridge", 3, 3], ["hab", 1, 2], ["hab", 1, 1], ["hab", 4, 0], ["cargo", 3, 1]],
		"doors": {5: 4, 11: 4}, "parts": [],
		"fit": [["tiny_locker", 2.5, 5.4], ["stand", 6.5, 5.45], ["bunk", 8.42, 9.6, "cot"], ["fridge", 1.5, 6.4], ["locker", 7.5, 6.4], ["bench", 2.0, 11.4], ["wall", 7.0, 11.4]],
		"set": [
			["mirror", 1.55, 8.45, [0.1, 8.05, 3.0, 8.8]],
			["chair", 2.0, 9.7, [1.55, 9.4, 2.45, 10.1]],
			["pole", 3.4, 5.6, [3.1, 5.3, 3.7, 5.9]],
			["large_lounge", 6.0, 8.6, [5.12, 8.1, 6.88, 9.1]]],
		"bays": [[1, 13, 1, 1], [7, 13, 1, 1]],
		"spots": [],
		"wash": {"hab": [LAMP, 0.4], "cargo": [LAMP, 0.4]},
		"lights": [[4.5, 3.4, 2.2, RED, 0.5], [3.4, 6.2, 1.8, ICE, 0.9], [2.0, 9.2, 2.6, LAMP, 1.4], [6.0, 8.4, 2.2, WARM, 0.9], [8.2, 9.6, 1.7, WARM, 0.8], [2.4, 12.2, 2.0, WARM, 0.9], [6.8, 12.2, 2.0, LAMP, 0.8]],
	},
}
