extends RefCounted
## Seven more small ships' hand-drawn decks: rows as in ship_decks.gd, which
## reads them (pieces: art/voxel/pipeline/ship_decks_dash.py).

const WARM := Color(1.0, 0.76, 0.48)
const FIRE := Color(1.0, 0.5, 0.18)
const LAMP := Color(1.0, 0.86, 0.68)
const SKY := Color(0.6, 0.85, 1.0)
const RED := Color(1.0, 0.2, 0.12)
const VIOLET := Color(0.7, 0.5, 1.0)
const SEA := Color(0.35, 0.95, 0.9)

const BERTHS := {"vx_sk_barnacle_dory": Vector2(0.55, 1.25)}

const PLANS := {
	# paints other people's ships between races, and her own never
	"talon": {
		"size": [7, 11],
		"rooms": [["nose", 2], ["bridge", 3], ["hall", 5], ["cargo", 1]],
		"doors": {}, "parts": [],
		"fit": [["tiny_locker", 0.5, 5.4]],
		"set": [
			["pots", 5.85, 5.45, [4.85, 5.15, 6.9, 5.85]],
			["panel", 1.15, 8.0, [0.4, 6.4, 1.9, 9.6]],
			["stool", 2.35, 6.75, [2.1, 6.5, 2.6, 7.0]]],
		"bays": [[0, 10, 1, 1], [6, 10, 1, 1]],
		"lights": [[3.5, 3.4, 2.4, LAMP, 0.6], [5.8, 6.1, 2.0, WARM, 1.1], [1.2, 7.2, 2.0, LAMP, 1.0], [1.2, 9.0, 1.8, WARM, 0.8], [3.6, 7.4, 2.2, LAMP, 0.7], [5.8, 8.4, 2.0, WARM, 0.7], [3.5, 10.2, 2.4, LAMP, 0.7]],
	},
	# always a day's flight from the nearest beach
	"swift": {
		"size": [5, 10],
		"rooms": [["nose", 2], ["bridge", 3], ["hall", 4], ["cargo", 1]],
		"doors": {}, "parts": [],
		"fit": [["tiny_locker", 0.5, 5.4]],
		"set": [
			["boards", 4.35, 7.0, [3.8, 5.5, 4.95, 8.55]],
			["lounger", 0.78, 7.3, [0.3, 6.5, 1.35, 8.1]],
			["cooler", 0.6, 8.6, [0.1, 8.3, 1.1, 8.9]]],
		"bays": [[0, 9, 1, 1], [4, 9, 1, 1]],
		"lights": [[2.5, 3.4, 2.0, SKY, 0.6], [0.9, 7.0, 1.9, WARM, 1.1], [4.2, 6.4, 1.8, SEA, 0.8], [4.2, 8.0, 1.7, SEA, 0.7], [2.4, 6.6, 1.9, LAMP, 0.8], [2.5, 9.0, 2.1, WARM, 0.7]],
	},
	# shoes off at the seat, please
	"vesper": {
		"size": [7, 11],
		"rooms": [["nose", 2], ["bridge", 3], ["hall", 5], ["cargo", 1]],
		"doors": {}, "parts": [],
		"fit": [["tiny_locker", 0.5, 5.4]],
		"set": [
			["screen", 5.45, 5.35, [4.05, 5.15, 6.9, 5.55]],
			["tea", 1.75, 7.9, [1.0, 7.4, 2.5, 8.4]],
			["bonsai", 6.35, 6.6, [5.8, 6.3, 6.9, 6.95]]],
		"bays": [[0, 10, 1, 1], [6, 10, 1, 1]],
		"lights": [[3.5, 3.4, 2.2, VIOLET, 0.6], [2.1, 7.8, 2.0, WARM, 1.2], [5.4, 5.9, 2.0, WARM, 0.8], [6.2, 7.2, 1.6, LAMP, 0.7], [6.3, 8.9, 1.5, VIOLET, 0.8], [3.8, 8.6, 1.9, LAMP, 0.5], [3.5, 10.2, 2.2, VIOLET, 0.6]],
	},
	# two pilots, one line of tape, one kettle under negotiation
	"gemini": {
		"size": [7, 11],
		"rooms": [["nose", 2], ["bridge", 3], ["hab", 4], ["cargo", 2]],
		"doors": {5: 3, 9: 3}, "parts": [],
		"fit": [["stand", 2.5, 5.45], ["wall", 5.0, 5.4], ["fridge", 6.5, 5.4], ["bunk", 0.58, 7.85, "cot_a"], ["bunk", 6.42, 7.85, "cot_b"], ["bench", 1.0, 9.4], ["med_station", 2.5, 9.4], ["locker", 6.5, 9.4]],
		"set": [
			["tidy", 1.0, 5.45, [0.05, 5.1, 1.95, 5.75]],
			["mess", 5.12, 9.5, [4.15, 9.1, 6.0, 9.8]]],
		"bays": [[5, 10, 2, 1]],
		"lights": [[3.5, 3.4, 2.4, LAMP, 0.7], [1.2, 6.1, 1.9, SKY, 0.8], [0.9, 7.8, 1.7, LAMP, 0.7], [5.4, 6.2, 1.9, WARM, 1.0], [6.0, 8.0, 1.8, FIRE, 0.7], [3.5, 7.2, 1.8, LAMP, 0.6], [1.4, 10.0, 1.8, LAMP, 0.8], [5.2, 10.2, 1.8, WARM, 0.9]],
	},
	# goes down for what others leave; sleeps in the dory
	"barnacle": {
		"size": [7, 12],
		"rooms": [["nose", 2], ["bridge", 3], ["hab", 3], ["cargo", 4]],
		"doors": {5: 3, 8: 3}, "parts": [],
		"fit": [["galley", 1.0, 5.4], ["fridge", 2.5, 5.4], ["med_station", 4.45, 5.4], ["stand", 5.3, 5.45], ["bunk", 6.3, 6.72, "dory"], ["bench", 1.0, 8.4], ["wall", 5.0, 8.4], ["locker", 6.5, 8.4]],
		"set": [
			["pool", 1.05, 7.0, [0.2, 6.5, 1.9, 7.55]],
			["shells", 2.48, 8.4, [2.0, 8.1, 2.95, 8.65]],
			["suit", 0.72, 10.6, [0.2, 10.3, 1.25, 10.95]]],
		"bays": [[5, 10, 2, 2]],
		"lights": [[3.5, 3.4, 2.4, SEA, 0.6], [1.2, 6.0, 1.8, WARM, 1.0], [1.1, 7.2, 1.5, SEA, 0.9], [6.2, 7.2, 1.7, WARM, 1.0], [3.6, 6.8, 1.7, LAMP, 0.6], [1.6, 9.0, 1.9, WARM, 0.9], [0.9, 10.6, 1.7, FIRE, 0.7], [3.5, 10.0, 2.1, SEA, 0.8], [5.6, 9.4, 1.8, LAMP, 0.8], [5.2, 11.2, 1.9, WARM, 0.6]],
	},
	# the night shift: eleven hours of coffee, one of running
	"outrider": {
		"size": [7, 12],
		"rooms": [["nose", 2], ["bridge", 3], ["cell", 3], ["hall", 2], ["cargo", 2]],
		"doors": {5: 3}, "parts": [],
		"fit": [["cell", 1.0, 6.0], ["tiny_locker", 4.42, 5.4]],
		"set": [
			["snacks", 5.9, 5.45, [4.95, 5.15, 6.85, 5.75]],
			["desk", 6.3, 7.95, [5.8, 7.0, 6.85, 8.9]],
			["cones", 0.72, 9.0, [0.15, 8.3, 1.3, 9.75]]],
		"bays": [[0, 11, 1, 1], [6, 11, 1, 1]],
		"lights": [[3.5, 3.4, 2.4, SKY, 0.6], [1.0, 6.4, 1.7, RED, 0.8], [5.6, 6.1, 2.0, WARM, 1.1], [6.0, 7.9, 1.8, LAMP, 1.1], [3.4, 7.2, 1.8, LAMP, 0.6], [0.9, 9.0, 1.7, SKY, 0.9], [3.5, 9.6, 2.0, LAMP, 0.8], [3.5, 11.2, 2.2, SKY, 0.6]],
	},
	# everything aboard belonged to somebody
	"gaff": {
		"size": [7, 13],
		"rooms": [["nose", 2], ["bridge", 3], ["hab", 4], ["cargo", 4]],
		"doors": {5: 3, 9: 3}, "parts": [],
		"fit": [["galley", 1.0, 5.4], ["fridge", 2.5, 5.4], ["med_station", 4.5, 5.4], ["stand", 5.5, 5.45], ["locker", 6.5, 5.4], ["bunk", 6.42, 7.85, "cot"], ["bench", 1.0, 9.4], ["wall", 5.0, 9.4]],
		"set": [
			["barrel", 5.0, 7.35, [4.5, 6.9, 5.5, 7.8]],
			["perch", 2.45, 7.7, [2.2, 7.45, 2.7, 7.95]],
			["chest", 1.0, 7.4, [0.2, 6.95, 1.85, 7.8]],
			["winch", 1.0, 11.9, [0.25, 11.4, 1.85, 12.75]]],
		"bays": [[5, 11, 2, 2]],
		"lights": [[3.5, 3.4, 2.4, RED, 0.5], [1.2, 6.0, 1.8, WARM, 1.0], [1.0, 7.8, 1.8, FIRE, 1.0], [4.9, 7.9, 1.8, WARM, 1.1], [6.3, 7.6, 1.5, WARM, 0.7], [3.3, 6.9, 1.8, LAMP, 0.6], [1.4, 10.0, 1.9, WARM, 0.9], [1.1, 11.9, 1.7, RED, 0.8], [3.6, 11.4, 2.0, LAMP, 0.7], [5.4, 10.4, 1.9, WARM, 0.8]],
	},
}
