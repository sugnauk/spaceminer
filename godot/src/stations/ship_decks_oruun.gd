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
		"size": [7, 13], "own": true,
		"rooms": [["nose", 2, 2], ["bridge", 3, 2], ["hab", 5, 0], ["cargo", 3, 1]],
		"doors": {5: 3, 10: 3}, "parts": [],
		"fit": [
			["bench", 2.0, 5.4], ["fridge", 4.5, 5.4], ["med_station", 5.5, 5.4],
			["bunk", 0.65, 7.9, "cradle"],
			["wall", 2.0, 10.4], ["stand", 4.5, 10.45], ["locker", 5.5, 10.4]],
		"set": [
			["tubes", 0.52, 5.55, [0.05, 5.0, 1.0, 5.95]],
			["scores", 6.5, 5.4, [6.05, 5.0, 6.95, 5.75]],
			["harp", 6.45, 8.1, [6.05, 7.05, 7.0, 9.15]],
			["tea", 5.1, 8.0, [4.75, 7.6, 5.45, 8.4]]],
		"bays": [[1, 12, 1, 1], [5, 12, 1, 1]],
		"spots": [],
		"lights": [
			[3.5, 3.2, 2.4, LAMP, 0.7],
			[2.0, 6.1, 1.9, WARM, 0.8], [0.6, 6.4, 1.8, GOLD, 0.8], [0.7, 8.2, 2.1, WARM, 0.8], [6.3, 6.3, 1.8, GOLD, 0.9], [6.1, 8.2, 2.3, DUSK, 1.0], [3.5, 8.4, 2.1, LAMP, 0.7],
			[2.0, 11.2, 1.8, GOLD, 0.8], [5.0, 11.4, 1.9, LAMP, 0.8], [3.5, 12.3, 1.7, DUSK, 0.5]],
	},
	# the ring's heart stands in the middle of the ship, and the crew live
	# round it: the table in one wing, the choir's bench in the other
	"chorale": {
		"size": [9, 23], "own": true,
		"rooms": [["nose", 2, 2], ["bridge", 3, 2], ["hab", 5, 0], ["choir", 5, 1], ["crew", 3, 2], ["cargo", 5, 2]],
		"doors": {5: 4, 10: 5, 15: 4, 18: 4}, "parts": [],
		"fit": [
			["galley", 2.0, 5.4], ["fridge", 3.5, 5.4], ["med_station", 5.5, 5.4], ["stand", 6.5, 5.45], ["locker", 7.5, 5.4],
			["bench", 2.0, 10.4], ["wall", 4.0, 10.4], ["stand", 6.55, 10.45], ["locker", 7.5, 10.4],
			["bunk", 2.62, 16.75, "shell"], ["bunk", 6.38, 16.75, "shell"]],
		"set": [
			["pipes", 0.5, 5.45, [0.05, 5.0, 0.95, 5.8]],
			["scores", 8.5, 5.4, [8.05, 5.0, 8.95, 5.75]],
			["hearth", 1.8, 7.95, [1.25, 7.4, 2.35, 8.35]],
			["stalls", 8.3, 8.0, [8.0, 6.85, 8.95, 9.15]],
			["heart", 4.5, 12.95, [3.8, 12.4, 5.2, 13.5]],
			["tines_a", 1.5, 13.05, [1.05, 11.75, 1.95, 14.35]],
			["tines_b", 7.5, 13.05, [7.05, 11.75, 7.95, 14.35]],
			["robes", 5.5, 15.42, [5.1, 15.0, 5.95, 15.7]],
			["coils", 2.95, 18.5, [2.05, 18.0, 3.8, 18.85]],
			["bench", 6.05, 18.5, [5.2, 18.0, 6.95, 18.85]]],
		"bays": [[2, 20, 1, 3], [6, 20, 1, 3]],
		"spots": [
			["seat", 1.02, 7.7, 0], ["seat", 2.58, 7.7, 180], ["seat", 1.18, 8.51, 0], ["seat", 2.42, 8.51, 180],
			["brew", 2.0, 6.2, -90], ["bunk", 2.62, 16.7, 90], ["bunk", 6.38, 16.7, 90],
			["helm", 6.1, 3.9, -90], ["gun", 2.8, 3.9, -90], ["engine", 2.95, 19.4, -90], ["med", 5.5, 6.2, -90], ["hold", 4.5, 20.6, 90]],
		"lights": [
			[4.5, 3.2, 2.8, LAMP, 0.7],
			[0.6, 6.2, 1.8, GOLD, 0.8], [8.4, 6.2, 1.8, GOLD, 0.8], [2.0, 6.1, 2.0, WARM, 0.8], [1.8, 7.9, 2.3, GOLD, 1.0], [7.8, 8.4, 2.3, DUSK, 1.0], [4.6, 8.0, 2.4, LAMP, 0.7],
			[4.5, 12.9, 3.6, GOLD, 1.0], [1.9, 11.4, 2.2, LAMP, 0.6], [1.8, 13.4, 2.2, DUSK, 1.0], [7.2, 13.4, 2.2, DUSK, 1.0], [6.6, 11.3, 2.0, LAMP, 0.6],
			[2.6, 15.9, 1.8, GOLD, 0.9], [6.4, 15.9, 1.8, GOLD, 0.9], [4.5, 16.6, 2.0, WARM, 0.7],
			[2.9, 19.1, 2.1, GOLD, 0.9], [6.1, 19.1, 2.1, WARM, 0.9], [2.9, 21.4, 2.2, LAMP, 0.8], [6.1, 21.4, 2.2, LAMP, 0.8], [4.5, 21.6, 2.4, DUSK, 0.5]],
	},
}
