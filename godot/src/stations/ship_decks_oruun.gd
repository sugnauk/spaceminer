extends RefCounted
## The hand-drawn decks of the Oruun's two ships: rows as in ship_decks.gd,
## which reads them (pieces: art/voxel/pipeline/ship_decks_oruun.py). Slim
## hulls with their width in the shoulders and wings, so each deck brings its
## own size, and its living quarters reach out into both under raised cabins
## (cabin() in fine_oruun.py).

const WARM := Color(1.0, 0.78, 0.5)
const LAMP := Color(1.0, 0.87, 0.66)
const GOLD := Color(1.0, 0.82, 0.4)
const DUSK := Color(0.74, 0.56, 1.0)

const BERTHS := {"vx_sk_cantor_cradle": Vector2(0.5, 1.0), "vx_sk_chorale_shell": Vector2(0.5, 1.0)}

const PLANS := {
	# somewhere to practise between two stations: a bed in one shoulder and
	# seven glass bells in the other
	"cantor": {
		"size": [9, 13], "own": true,
		"rooms": [["nose", 2, 3], ["bridge", 3, 3], ["hab", 5, 0], ["cargo", 3, 2]],
		"doors": {5: 4, 10: 4}, "parts": [],
		"fit": [
			["bench", 3.0, 5.4], ["fridge", 5.5, 5.4], ["med_station", 6.5, 5.4],
			["bunk", 0.65, 7.9, "cradle"],
			["wall", 3.0, 10.4], ["stand", 5.5, 10.45], ["locker", 6.5, 10.4]],
		"set": [
			["desk", 1.0, 5.45, [0.15, 5.0, 1.85, 5.85]],
			["scores", 8.0, 5.4, [7.2, 5.0, 8.85, 5.75]],
			["harp", 8.45, 8.1, [8.05, 7.05, 9.0, 9.15]],
			["tea", 6.85, 8.0, [6.5, 7.6, 7.2, 8.4]],
			["tubes", 2.6, 11.5, [2.1, 11.15, 3.1, 11.85]]],
		"bays": [[2, 12, 1, 1], [6, 12, 1, 1]],
		"spots": [],
		"lights": [
			[4.5, 3.2, 2.4, LAMP, 0.7],
			[3.0, 6.1, 1.9, WARM, 0.8], [0.8, 6.2, 1.9, GOLD, 0.9], [0.7, 8.2, 2.1, WARM, 0.8], [8.1, 6.2, 1.9, GOLD, 0.9], [8.1, 8.2, 2.3, DUSK, 1.0], [4.5, 8.4, 2.2, LAMP, 0.7],
			[3.0, 11.2, 1.8, GOLD, 0.8], [6.0, 11.4, 1.9, LAMP, 0.8], [4.5, 12.3, 1.7, DUSK, 0.5]],
	},
	# the ring's heart stands in the middle of the ship, and the crew live
	# round it: the table in one wing, the choir's bench in the other
	"chorale": {
		"size": [11, 23], "own": true,
		"rooms": [["nose", 2, 3], ["bridge", 3, 3], ["hab", 5, 0], ["choir", 5, 1], ["crew", 3, 3], ["cargo", 5, 3]],
		"doors": {5: 5, 10: 6, 15: 5, 18: 5}, "parts": [],
		"fit": [
			["galley", 3.0, 5.4], ["fridge", 4.5, 5.4], ["med_station", 6.5, 5.4], ["stand", 7.5, 5.45], ["locker", 8.5, 5.4],
			["bench", 3.0, 10.4], ["wall", 5.0, 10.4], ["stand", 7.55, 10.45], ["locker", 8.5, 10.4],
			["bunk", 3.62, 16.75, "shell"], ["bunk", 7.38, 16.75, "shell"]],
		"set": [
			["organ", 1.0, 5.45, [0.1, 5.0, 1.9, 5.85]],
			["scores", 10.0, 5.4, [9.2, 5.0, 10.85, 5.75]],
			["hearth", 1.8, 7.95, [1.25, 7.4, 2.35, 8.35]],
			["stalls", 10.3, 8.0, [10.0, 6.85, 10.95, 9.15]],
			["heart", 5.5, 12.95, [4.8, 12.4, 6.2, 13.5]],
			["tines_a", 1.5, 13.05, [1.05, 11.75, 1.95, 14.35]],
			["tines_b", 9.5, 13.05, [9.05, 11.75, 9.95, 14.35]],
			["mats", 3.4, 13.75], ["mats", 7.6, 13.75],
			["robes", 6.5, 15.42, [6.1, 15.0, 6.95, 15.7]],
			["coils", 3.95, 18.5, [3.05, 18.0, 4.8, 18.85]],
			["bench", 7.05, 18.5, [6.2, 18.0, 7.95, 18.85]]],
		"bays": [[3, 20, 1, 3], [7, 20, 1, 3]],
		"spots": [
			["seat", 1.02, 7.7, 0], ["seat", 2.58, 7.7, 180], ["seat", 1.18, 8.51, 0], ["seat", 2.42, 8.51, 180],
			["brew", 3.0, 6.2, -90], ["bunk", 3.62, 16.7, 90], ["bunk", 7.38, 16.7, 90],
			["helm", 7.1, 3.9, -90], ["gun", 3.8, 3.9, -90], ["engine", 3.95, 19.4, -90], ["med", 6.5, 6.2, -90], ["hold", 5.5, 20.6, 90]],
		"lights": [
			[5.5, 3.2, 2.8, LAMP, 0.7],
			[1.0, 6.2, 2.0, GOLD, 0.9], [10.0, 6.2, 2.0, GOLD, 0.8], [3.0, 6.1, 2.0, WARM, 0.8], [1.8, 7.9, 2.4, GOLD, 1.0], [9.8, 8.4, 2.4, DUSK, 1.0], [5.6, 8.0, 2.6, LAMP, 0.8], [8.0, 7.6, 2.0, LAMP, 0.6],
			[5.5, 12.9, 3.6, GOLD, 1.0], [2.9, 11.4, 2.2, LAMP, 0.6], [1.8, 13.4, 2.2, DUSK, 1.0], [9.2, 13.4, 2.2, DUSK, 1.0], [7.6, 11.3, 2.0, LAMP, 0.6],
			[3.6, 15.9, 1.8, GOLD, 0.9], [7.4, 15.9, 1.8, GOLD, 0.9], [5.5, 16.6, 2.0, WARM, 0.7],
			[3.9, 19.1, 2.1, GOLD, 0.9], [7.1, 19.1, 2.1, WARM, 0.9], [3.9, 21.4, 2.2, LAMP, 0.8], [7.1, 21.4, 2.2, LAMP, 0.8], [5.5, 21.6, 2.4, DUSK, 0.5]],
	},
}
