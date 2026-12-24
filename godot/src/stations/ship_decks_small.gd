extends RefCounted
## The small ships' hand-drawn decks: rows as in ship_decks.gd, which reads
## them (pieces: art/voxel/pipeline/ship_decks_small.py). Fighters have no
## bulkheads: their "hall" is open from the seat to the ramp.

const WARM := Color(1.0, 0.76, 0.48)
const FIRE := Color(1.0, 0.5, 0.18)
const LAMP := Color(1.0, 0.86, 0.68)
const SKY := Color(0.6, 0.85, 1.0)
const RED := Color(1.0, 0.2, 0.12)
const PINK := Color(1.0, 0.45, 0.7)

const BERTHS := {"vx_sk_mule_sleeper": Vector2(1.02, 0.42)}

const PLANS := {
	# third hand, slept in, patched with whatever was going
	"skiff": {
		"size": [3, 7],
		"rooms": [["nose", 1], ["bridge", 2], ["hall", 3], ["cargo", 1]],
		"doors": {}, "parts": [],
		"fit": [["tiny_locker", 2.52, 3.4]],
		"set": [
			["hammock", 0.52, 4.65, [0.0, 3.5, 0.85, 5.8]],
			["stove", 2.55, 4.55, [2.15, 4.25, 3.0, 4.9]],
			["junk", 2.55, 5.6, [2.15, 5.1, 3.0, 6.2]]],
		"bays": [[0, 6, 1, 1], [2, 6, 1, 1]],
		"lights": [[1.5, 2.2, 1.7, LAMP, 0.6], [0.5, 4.2, 1.4, WARM, 1.0], [0.6, 5.4, 1.3, WARM, 0.8], [2.4, 4.6, 1.2, FIRE, 0.9], [1.6, 6.2, 1.5, LAMP, 0.6]],
	},
	# everything taken out that wasn't speed
	"sparrow": {
		"size": [5, 8],
		"rooms": [["nose", 1], ["bridge", 2], ["hall", 4], ["cargo", 1]],
		"doors": {}, "parts": [],
		"fit": [["tiny_locker", 0.5, 3.4]],
		"set": [
			["trophies", 0.58, 5.15, [0.05, 4.15, 1.0, 6.15]],
			["pod", 4.42, 4.95, [3.9, 3.75, 4.95, 6.15]]],
		"bays": [[0, 7, 1, 1], [4, 7, 1, 1]],
		"lights": [[2.5, 2.2, 2.0, SKY, 0.6], [0.7, 5.0, 1.7, LAMP, 0.9], [4.3, 5.0, 1.7, SKY, 0.9], [2.5, 4.4, 1.9, LAMP, 0.6], [2.5, 6.8, 2.2, LAMP, 0.7]],
	},
	# a camper van for one man and his pan
	"prospector": {
		"size": [5, 11],
		"rooms": [["nose", 2], ["bridge", 3], ["hab", 3], ["cargo", 3]],
		"doors": {5: 2, 8: 2}, "parts": [],
		"fit": [["wall", 1.0, 5.4], ["stand", 3.5, 5.45], ["med_station", 4.5, 5.4], ["bunk", 0.52, 6.8, "cot"], ["bench", 1.0, 8.4], ["fridge", 3.5, 8.4]],
		"set": [
			["dinette", 4.05, 6.9, [3.5, 6.35, 4.6, 7.35]],
			["finds", 4.5, 8.4, [4.0, 8.0, 5.0, 8.6]],
			["sluice", 4.5, 9.95, [4.05, 9.0, 5.0, 10.95]]],
		"bays": [[0, 9, 1, 2]],
		"lights": [[2.5, 3.4, 2.2, LAMP, 0.7], [0.6, 6.8, 1.5, WARM, 0.6], [4.0, 6.9, 1.8, WARM, 1.0], [2.5, 6.4, 1.6, LAMP, 0.5], [1.0, 9.0, 1.6, WARM, 0.9], [4.4, 9.2, 1.5, SKY, 0.8], [2.5, 10.0, 2.1, LAMP, 0.7]],
	},
	# a workshop for one drill
	"cutter": {
		"size": [5, 13],
		"rooms": [["nose", 2], ["bridge", 3], ["hab", 3], ["workdeck", 3], ["cargo", 2]],
		"doors": {5: 2, 8: 1, 11: 3}, "parts": [],
		"fit": [["wall", 1.0, 5.4], ["stand", 3.55, 5.45], ["bunk", 4.48, 6.8, "cot"], ["bench", 3.6, 8.4, "bits"]],
		"set": [
			["lunch", 0.6, 7.0, [0.1, 6.5, 1.0, 7.6]],
			["spare", 2.95, 9.85, [1.85, 9.45, 4.0, 10.25]],
			["slurry", 4.58, 9.95, [4.15, 9.1, 5.0, 10.75]]],
		"bays": [[0, 11, 1, 2], [4, 12, 1, 1]],
		"lights": [[2.5, 3.4, 2.2, LAMP, 0.7], [0.8, 6.8, 1.7, WARM, 0.9], [4.3, 6.9, 1.6, WARM, 0.6], [2.6, 6.6, 1.6, LAMP, 0.5], [3.6, 8.9, 1.9, LAMP, 1.0], [2.6, 9.9, 1.9, WARM, 0.8], [0.8, 9.4, 1.6, LAMP, 0.6], [4.4, 10.2, 1.3, WARM, 0.7], [2.5, 12.0, 2.2, WARM, 0.8]],
	},
	# a truck: a bed behind the cab, a counter, and shelves of other people's things
	"mule": {
		"size": [7, 14],
		"rooms": [["nose", 2], ["bridge", 3], ["hab", 3], ["cargo", 6]],
		"doors": {5: 3, 8: 2}, "parts": [],
		"fit": [["bunk", 1.12, 5.62, "sleeper"], ["fridge", 4.5, 5.4], ["med_station", 5.5, 5.4], ["stand", 6.5, 5.45], ["locker", 1.0, 8.4], ["bench", 4.05, 8.4], ["wall", 6.0, 8.4]],
		"set": [
			["juke", 0.6, 7.35, [0.1, 7.1, 1.05, 7.65]],
			["diner", 5.35, 6.95, [4.3, 6.35, 6.4, 7.0], [4.45, 7.15, 6.3, 7.6]],
			["shelf", 0.5, 11.35, [0.0, 9.4, 0.95, 13.3]],
			["shelf_e", 6.5, 11.35, [6.05, 9.4, 7.0, 13.3]],
			["trolley", 5.15, 12.95, [4.75, 12.6, 5.55, 13.3]]],
		"bays": [[1, 11, 1, 2], [5, 10, 1, 2]],
		"lights": [[3.5, 3.3, 2.6, LAMP, 0.7], [1.2, 5.9, 1.8, WARM, 1.0], [0.7, 7.5, 1.4, PINK, 0.8], [5.3, 6.6, 2.1, WARM, 1.0], [3.2, 6.8, 1.7, LAMP, 0.5], [4.0, 9.0, 1.9, WARM, 0.9], [1.4, 10.0, 2.0, LAMP, 0.9], [5.6, 10.4, 2.0, LAMP, 0.9], [3.5, 11.2, 2.0, WARM, 0.6], [1.6, 12.8, 1.9, WARM, 0.8], [5.4, 12.8, 1.9, WARM, 0.8]],
	},
	# two pilots, two drones and a teapot
	"pilgrim": {
		"size": [5, 12],
		"rooms": [["nose", 2], ["bridge", 3], ["hab", 3], ["cargo", 4]],
		"doors": {5: 2, 8: 2}, "parts": [],
		"fit": [["wall", 1.0, 5.4], ["stand", 3.5, 5.45], ["med_station", 4.5, 5.4], ["bunk", 4.48, 6.8, "cot"], ["fridge", 0.5, 8.4], ["bench", 4.0, 8.4]],
		"set": [
			["tea", 0.95, 6.85, [0.55, 6.5, 1.35, 7.25]],
			["cradle_a", 0.78, 10.05, [0.05, 9.2, 1.45, 11.0]],
			["cradle_b", 4.22, 10.05, [3.55, 9.2, 4.95, 11.0]]],
		"bays": [[0, 11, 1, 1], [4, 11, 1, 1]],
		"lights": [[2.5, 3.4, 2.2, LAMP, 0.7], [1.0, 6.9, 1.7, WARM, 1.0], [4.4, 6.8, 1.6, WARM, 0.6], [2.5, 6.6, 1.5, LAMP, 0.5], [0.8, 10.0, 1.7, SKY, 0.9], [4.2, 10.0, 1.7, WARM, 0.9], [4.0, 8.9, 1.5, WARM, 0.8], [2.5, 10.4, 1.9, LAMP, 0.7]],
	},
	# one pilot, waiting for the bell
	"kestrel": {
		"size": [5, 12],
		"rooms": [["nose", 2], ["bridge", 3], ["hall", 5], ["cargo", 2]],
		"doors": {}, "parts": [],
		"fit": [["tiny_locker", 0.5, 5.4]],
		"set": [
			["tally", 4.5, 5.2, [4.05, 5.0, 5.0, 5.4]],
			["missiles", 0.68, 8.0, [0.05, 6.3, 1.25, 9.7]],
			["chair", 4.28, 7.3, [3.75, 6.5, 4.85, 8.15]],
			["belts", 4.5, 9.2, [4.1, 8.35, 5.0, 10.05]]],
		"bays": [[0, 10, 1, 2], [4, 10, 1, 2]],
		"lights": [[2.5, 3.4, 2.0, LAMP, 0.6], [4.4, 5.8, 1.5, LAMP, 0.9], [0.8, 7.2, 1.8, RED, 0.9], [0.8, 8.9, 1.8, RED, 0.9], [4.3, 7.2, 1.6, WARM, 1.0], [2.5, 7.2, 1.9, LAMP, 0.6], [4.4, 9.2, 1.4, WARM, 0.8], [2.5, 10.6, 2.2, LAMP, 0.7]],
	},
	# a hunter, a cell, and the dog who does the finding
	"hound": {
		"size": [5, 10],
		"rooms": [["nose", 2], ["bridge", 3], ["cell", 2], ["hall", 2], ["cargo", 1]],
		"doors": {5: 2}, "parts": [],
		"fit": [["cell", 1.0, 6.0], ["tiny_locker", 4.5, 5.4]],
		"set": [
			["board", 3.52, 5.18, [3.0, 5.0, 4.0, 5.35]],
			["desk", 0.6, 8.05, [0.05, 7.2, 0.95, 8.95]],
			["dog", 4.2, 7.8, [3.65, 7.3, 4.8, 8.3]]],
		"bays": [[0, 9, 1, 1], [4, 9, 1, 1]],
		"lights": [[2.5, 3.4, 2.0, LAMP, 0.6], [1.0, 6.3, 1.6, RED, 0.8], [3.6, 5.6, 1.5, WARM, 1.2], [0.7, 7.8, 1.6, WARM, 1.0], [4.1, 7.7, 1.8, WARM, 1.2], [2.5, 7.4, 1.7, LAMP, 0.6], [2.5, 9.2, 2.0, LAMP, 0.7]],
	},
}
