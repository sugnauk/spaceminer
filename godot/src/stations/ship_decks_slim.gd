extends RefCounted
## The last thirteen small ships' hand-drawn decks: rows as in ship_decks.gd,
## which reads them (pieces: art/voxel/pipeline/ship_decks_slim.py).

const WARM := Color(1.0, 0.76, 0.48)
const FIRE := Color(1.0, 0.5, 0.18)
const LAMP := Color(1.0, 0.86, 0.68)
const SKY := Color(0.6, 0.85, 1.0)
const RED := Color(1.0, 0.2, 0.12)
const PINK := Color(1.0, 0.45, 0.7)
const VIOLET := Color(0.7, 0.45, 1.0)

const BERTHS := {}

const PLANS := {
	# moving day: a mattress, three boxes and a kettle
	"cruiser": {
		"size": [3, 14],
		"rooms": [["nose", 2], ["bridge", 3], ["hall", 5], ["cargo", 4]],
		"doors": {}, "parts": [],
		"fit": [["stand", 0.5, 5.45], ["tiny_locker", 2.5, 5.4], ["fridge", 0.5, 10.4], ["med_station", 2.5, 10.4]],
		"set": [
			["bed", 0.52, 7.55, [0.0, 6.25, 0.95, 8.85]],
			["crate", 2.55, 6.7, [2.15, 6.3, 3.0, 7.1]],
			["chair", 2.5, 7.8, [2.1, 7.4, 3.0, 8.3]],
			["boxes", 2.52, 9.35, [2.1, 8.8, 3.0, 9.9]]],
		"bays": [[0, 11, 1, 2], [2, 11, 1, 1]],
		"lights": [[1.5, 3.4, 1.8, SKY, 0.6], [0.5, 6.2, 1.7, WARM, 1.0], [2.4, 7.0, 1.6, LAMP, 0.9], [0.8, 9.0, 1.6, WARM, 0.7], [1.5, 12.0, 1.8, LAMP, 0.7]],
	},
	# three rounds before breakfast
	"tusker": {
		"size": [3, 12],
		"rooms": [["nose", 2], ["bridge", 3], ["hall", 5], ["cargo", 2]],
		"doors": {}, "parts": [],
		"fit": [["tiny_locker", 2.5, 5.4]],
		"set": [
			["bag", 0.55, 6.2, [0.25, 5.8, 0.85, 6.6]],
			["bell", 2.5, 8.7, [2.1, 8.1, 2.95, 9.2]],
			["irons", 0.52, 9.1, [0.15, 8.7, 0.9, 9.5]]],
		"bays": [[0, 10, 1, 1], [2, 10, 1, 1]],
		"lights": [[1.5, 3.4, 1.8, LAMP, 0.6], [0.9, 6.4, 1.8, WARM, 1.1], [2.2, 8.4, 1.7, WARM, 1.0], [1.2, 9.2, 1.5, LAMP, 0.7], [1.5, 11.0, 1.8, RED, 0.6]],
	},
	# nobody has beaten the captain, who keeps the score
	"stiletto": {
		"size": [3, 13],
		"rooms": [["nose", 2], ["bridge", 3], ["hall", 7], ["cargo", 1]],
		"doors": {}, "parts": [],
		"fit": [["tiny_locker", 2.5, 10.4]],
		"set": [
			["board", 0.75, 5.35, [0.1, 5.1, 1.4, 5.6]],
			["rail", 2.65, 8.2, [2.3, 7.1, 2.95, 9.3]]],
		"bays": [[0, 12, 1, 1], [2, 12, 1, 1]],
		"lights": [[1.5, 3.4, 1.8, LAMP, 0.6], [0.7, 5.9, 1.7, WARM, 1.4], [1.0, 7.6, 1.6, LAMP, 0.6], [2.3, 8.2, 1.7, RED, 0.8], [1.0, 9.8, 1.7, WARM, 0.9], [1.5, 11.8, 1.8, LAMP, 0.7]],
	},
	# goes looking for the weather
	"partisan": {
		"size": [3, 13],
		"rooms": [["nose", 2], ["bridge", 3], ["hall", 6], ["cargo", 2]],
		"doors": {}, "parts": [],
		"fit": [["tiny_locker", 2.5, 5.4]],
		"set": [
			["kites", 0.55, 7.6, [0.05, 6.0, 0.8, 9.2]],
			["coil", 2.45, 9.4, [2.05, 9.0, 2.85, 9.8]]],
		"bays": [[0, 11, 1, 1], [2, 11, 1, 1]],
		"lights": [[1.5, 3.4, 1.8, LAMP, 0.6], [0.8, 6.8, 1.8, WARM, 1.0], [0.9, 8.4, 1.7, LAMP, 0.9], [2.3, 9.6, 1.9, SKY, 1.3], [1.5, 11.8, 1.8, LAMP, 0.7]],
	},
	# second class, by way of everywhere
	"halyard": {
		"size": [3, 13],
		"rooms": [["nose", 2], ["bridge", 3], ["hall", 3], ["cargo", 5]],
		"doors": {}, "parts": [],
		"fit": [["tiny_locker", 2.5, 5.4]],
		"set": [
			["holes", 0.55, 7.0, [0.05, 5.5, 0.9, 8.4]],
			["sacks", 2.5, 7.6, [2.05, 7.0, 2.95, 8.2]]],
		"bays": [[0, 9, 1, 3], [2, 9, 1, 3]],
		"lights": [[1.5, 3.4, 1.8, LAMP, 0.6], [1.0, 6.4, 1.8, WARM, 1.1], [2.3, 7.6, 1.6, LAMP, 0.9], [1.5, 9.4, 1.9, WARM, 0.8], [1.5, 11.6, 1.9, LAMP, 0.7]],
	},
	# please close the ramp quietly
	"petrel": {
		"size": [3, 11],
		"rooms": [["nose", 2], ["bridge", 3], ["hall", 3], ["cargo", 3]],
		"doors": {}, "parts": [],
		"fit": [["tiny_locker", 2.5, 5.4]],
		"set": [
			["nests", 0.5, 7.0, [0.05, 5.8, 0.9, 8.2]],
			["scope", 2.45, 7.7, [2.1, 7.1, 2.9, 8.3]]],
		"bays": [[0, 9, 1, 2], [2, 9, 1, 1]],
		"lights": [[1.5, 3.4, 1.8, SKY, 0.6], [1.0, 6.6, 1.8, WARM, 1.0], [2.2, 7.6, 1.7, LAMP, 1.0], [1.5, 9.4, 1.9, LAMP, 0.8]],
	},
	# open all hours, somewhere
	"tern": {
		"size": [3, 13],
		"rooms": [["nose", 2], ["bridge", 3], ["hall", 6], ["cargo", 2]],
		"doors": {}, "parts": [],
		"fit": [["tiny_locker", 2.5, 5.4]],
		"set": [
			["freezer", 0.52, 7.6, [0.05, 6.05, 0.7, 9.15]],
			["cone", 2.5, 8.0, [2.2, 7.75, 2.8, 8.25]]],
		"bays": [[0, 11, 1, 1], [2, 11, 1, 1]],
		"lights": [[1.5, 3.4, 1.8, SKY, 0.6], [1.0, 6.6, 1.8, PINK, 0.7], [1.0, 8.6, 1.8, LAMP, 1.1], [2.3, 7.8, 1.6, WARM, 1.0], [1.6, 10.4, 1.8, LAMP, 0.9], [1.5, 12.0, 1.7, SKY, 0.6]],
	},
	# headphones on, lights down, twelve decibels to the outside
	"starling": {
		"size": [5, 12],
		"rooms": [["nose", 2], ["bridge", 3], ["hall", 5], ["cargo", 2]],
		"doors": {}, "parts": [],
		"fit": [["tiny_locker", 0.5, 5.4]],
		"set": [
			["ball", 0.55, 7.7, [0.25, 7.2, 0.85, 7.95]],
			["decks", 4.5, 7.6, [4.1, 6.4, 4.95, 8.8]]],
		"bays": [[0, 10, 1, 1], [4, 10, 1, 1]],
		"lights": [[2.5, 3.4, 2.0, VIOLET, 0.6], [1.6, 6.8, 1.9, PINK, 0.9], [3.2, 8.0, 1.9, SKY, 0.9], [1.4, 9.0, 1.7, VIOLET, 1.1], [4.2, 7.0, 1.5, VIOLET, 1.0], [2.5, 10.8, 2.0, LAMP, 0.6]],
	},
	# a bomber you have to whisper in
	"flint": {
		"size": [7, 11],
		"rooms": [["nose", 2], ["bridge", 3], ["hab", 4], ["cargo", 2]],
		"doors": {5: 3, 9: 3}, "parts": [],
		"fit": [["fridge", 0.5, 5.4], ["locker", 1.5, 5.4], ["stand", 2.5, 5.45], ["bunk", 6.42, 7.75, "cot"], ["bench", 1.0, 9.4], ["wall", 5.0, 9.4]],
		"set": [
			["shelf", 5.47, 5.42, [4.1, 5.1, 6.9, 5.75]],
			["games", 1.75, 7.5, [0.7, 7.0, 2.8, 8.0]]],
		"bays": [[6, 9, 1, 2]],
		"lights": [[3.5, 3.4, 2.4, VIOLET, 0.5], [5.4, 6.0, 2.1, WARM, 1.2], [1.8, 7.3, 1.9, WARM, 1.1], [6.2, 7.6, 1.6, WARM, 0.8], [3.6, 7.2, 1.8, LAMP, 0.6], [1.3, 10.0, 1.9, WARM, 0.8], [4.8, 10.2, 1.9, VIOLET, 0.8]],
	},
	# the drill is for the rock; the hat is for the bees
	"badger": {
		"size": [5, 11],
		"rooms": [["nose", 2], ["bridge", 3], ["hab", 3], ["cargo", 3]],
		"doors": {5: 2, 8: 2}, "parts": [],
		"fit": [["wall", 1.0, 5.4], ["stand", 3.5, 5.45], ["med_station", 4.5, 5.4], ["bunk", 4.42, 7.02, "cot"], ["bench", 1.0, 8.4], ["fridge", 3.5, 8.4]],
		"set": [
			["jars", 4.5, 8.42, [4.05, 8.1, 4.95, 8.65]],
			["hive", 4.45, 10.0, [4.1, 9.05, 4.9, 10.95]]],
		"bays": [[0, 9, 1, 2]],
		"lights": [[2.5, 3.4, 2.2, LAMP, 0.7], [1.0, 6.6, 1.9, WARM, 1.0], [4.2, 7.0, 1.7, WARM, 0.9], [2.5, 6.6, 1.6, LAMP, 0.5], [1.0, 9.0, 1.7, WARM, 0.9], [4.2, 9.4, 1.7, WARM, 1.1], [2.5, 10.0, 2.0, LAMP, 0.9]],
	},
	# second delivery at six
	"drover": {
		"size": [5, 13],
		"rooms": [["nose", 2], ["bridge", 3], ["hab", 3], ["cargo", 5]],
		"doors": {5: 2, 8: 2}, "parts": [],
		"fit": [["stand", 3.5, 5.45], ["fridge", 4.5, 5.4], ["bunk", 4.42, 7.02, "cot"], ["bench", 1.0, 8.4], ["wall", 4.0, 8.4], ["med_station", 4.5, 10.4]],
		"set": [
			["oven", 1.02, 5.55, [0.05, 5.1, 1.95, 5.95]],
			["trays", 0.55, 7.15, [0.05, 6.1, 0.75, 7.95]]],
		"bays": [[0, 10, 1, 3], [4, 12, 1, 1]],
		"lights": [[2.5, 3.4, 2.2, LAMP, 0.7], [0.9, 6.2, 2.0, FIRE, 1.2], [4.3, 6.8, 1.7, WARM, 0.8], [2.4, 7.0, 1.7, WARM, 0.7], [1.0, 9.0, 1.7, WARM, 0.9], [0.9, 11.2, 1.8, WARM, 0.8], [2.8, 10.4, 2.0, LAMP, 0.8], [3.8, 12.0, 1.8, LAMP, 0.7]],
	},
	# round ship, round pots
	"limpet": {
		"size": [5, 11],
		"rooms": [["nose", 2], ["bridge", 3], ["hab", 3], ["cargo", 3]],
		"doors": {5: 2, 8: 2}, "parts": [],
		"fit": [["wall", 1.0, 5.4], ["stand", 3.5, 5.45], ["med_station", 4.5, 5.4], ["bunk", 4.42, 7.02, "cot"], ["bench", 1.0, 8.4], ["fridge", 3.5, 8.4]],
		"set": [
			["wheel", 0.68, 7.05, [0.2, 6.35, 1.15, 7.75]],
			["pots", 4.5, 8.42, [4.05, 8.1, 4.95, 8.65]],
			["kiln", 4.42, 10.2, [4.0, 9.75, 4.9, 10.6]]],
		"bays": [[0, 9, 1, 2]],
		"lights": [[2.5, 3.4, 2.2, SKY, 0.6], [0.9, 6.8, 1.8, WARM, 1.1], [4.2, 7.0, 1.6, WARM, 0.8], [2.5, 6.6, 1.6, LAMP, 0.6], [1.0, 9.0, 1.7, WARM, 0.9], [4.2, 10.4, 1.7, FIRE, 1.2], [2.5, 9.8, 1.9, LAMP, 0.9]],
	},
	# all the news that fits
	"cuttle": {
		"size": [5, 14],
		"rooms": [["nose", 2], ["bridge", 3], ["hab", 3], ["cargo", 6]],
		"doors": {5: 2, 8: 2}, "parts": [],
		"fit": [["wall", 1.0, 5.4], ["stand", 3.5, 5.45], ["med_station", 4.5, 5.4], ["bunk", 4.42, 7.02, "cot"], ["bench", 1.0, 8.4], ["fridge", 3.5, 8.4]],
		"set": [
			["press", 0.72, 7.05, [0.25, 6.3, 1.2, 7.8]],
			["prints", 4.55, 10.4, [4.15, 8.85, 4.95, 11.9]]],
		"bays": [[0, 10, 1, 4], [4, 12, 1, 2]],
		"lights": [[2.5, 3.4, 2.2, LAMP, 0.7], [0.9, 6.8, 1.8, WARM, 1.0], [4.2, 7.0, 1.6, WARM, 0.8], [2.5, 6.6, 1.6, LAMP, 0.6], [1.0, 9.0, 1.7, WARM, 0.9], [4.2, 9.8, 1.8, LAMP, 1.1], [2.5, 10.2, 1.9, LAMP, 0.8], [2.5, 12.6, 2.1, WARM, 0.7]],
	},
	# faster than the people it owes
	"mistral": {
		"size": [5, 16],
		"rooms": [["nose", 2], ["bridge", 3], ["hab", 5], ["cargo", 6]],
		"doors": {5: 2, 10: 2}, "parts": [],
		"fit": [["wall", 1.0, 5.4], ["stand", 3.5, 5.45], ["med_station", 4.5, 5.4], ["bunk", 4.42, 8.8, "cot"], ["bench", 1.0, 10.4], ["fridge", 0.5, 12.4], ["locker", 4.5, 12.4]],
		"set": [
			["table", 1.05, 7.85, [0.45, 6.9, 1.65, 8.8]],
			["bar", 4.0, 10.42, [3.05, 10.1, 4.95, 10.75]]],
		"bays": [[0, 14, 1, 1], [4, 14, 1, 1]],
		"lights": [[2.5, 3.4, 2.2, LAMP, 0.7], [1.1, 7.4, 2.0, WARM, 1.3], [1.1, 9.0, 1.6, WARM, 0.7], [4.2, 8.6, 1.7, WARM, 0.8], [2.8, 6.8, 1.7, LAMP, 0.6], [4.0, 11.1, 1.9, WARM, 1.2], [1.1, 11.1, 1.7, LAMP, 0.9], [2.5, 13.6, 2.2, WARM, 0.8]],
	},
}
