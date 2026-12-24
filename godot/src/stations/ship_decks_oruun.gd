extends RefCounted
## The hand-drawn decks of the Oruun's two ships: rows as in ship_decks.gd,
## which reads them (pieces: art/voxel/pipeline/ship_decks_oruun.py). Slim
## hulls with their width in the shoulders and wings, so each deck brings its
## own size.

const WARM := Color(1.0, 0.78, 0.5)
const LAMP := Color(1.0, 0.87, 0.66)
const GOLD := Color(1.0, 0.82, 0.4)
const DUSK := Color(0.74, 0.56, 1.0)

const BERTHS := {"vx_sk_cantor_cradle": Vector2(0.5, 1.0), "vx_sk_chorale_shell": Vector2(0.5, 1.0)}

const PLANS := {
	# somewhere to practise between two stations: a bed and seven glass bells
	"cantor": {
		"size": [5, 13], "own": true,
		"rooms": [["nose", 2], ["bridge", 3], ["hab", 5], ["cargo", 3]],
		"doors": {5: 2, 10: 2}, "parts": [],
		"fit": [
			["bench", 1.0, 5.4], ["fridge", 3.5, 5.4], ["med_station", 4.5, 5.4],
			["bunk", 0.62, 7.85, "cradle"],
			["wall", 1.0, 10.4], ["stand", 3.5, 10.45], ["locker", 4.5, 10.4]],
		"set": [
			["harp", 4.5, 8.0, [4.1, 6.95, 5.0, 9.05]],
			["tubes", 0.6, 11.5, [0.1, 11.15, 1.1, 11.85]]],
		"bays": [[0, 12, 1, 1], [4, 12, 1, 1]],
		"spots": [],
		"lights": [
			[2.5, 3.2, 2.4, LAMP, 0.7],
			[1.0, 6.1, 1.9, WARM, 0.8], [0.6, 7.1, 1.9, GOLD, 1.0], [4.2, 7.9, 2.3, DUSK, 1.0], [2.5, 8.8, 1.9, LAMP, 0.6],
			[1.0, 11.2, 1.8, GOLD, 0.8], [4.0, 11.4, 1.9, LAMP, 0.8], [2.5, 12.3, 1.7, DUSK, 0.5]],
	},
	# the ring's heart stands in the middle of the ship, and the crew live round it
	"chorale": {
		"size": [7, 23], "own": true,
		"rooms": [["nose", 2, 1], ["bridge", 3, 1], ["hab", 5, 0], ["choir", 5, 0], ["crew", 3, 1], ["cargo", 5, 1]],
		"doors": {5: 3, 10: 4, 15: 3, 18: 3}, "parts": [],
		"fit": [
			["galley", 1.0, 5.4], ["fridge", 2.5, 5.4], ["med_station", 4.5, 5.4], ["stand", 5.5, 5.45], ["locker", 6.5, 5.4],
			["bench", 1.0, 10.4], ["wall", 3.0, 10.4], ["stand", 5.55, 10.45], ["locker", 6.5, 10.4],
			["bunk", 1.62, 16.75, "shell"], ["bunk", 5.38, 16.75, "shell"]],
		"set": [
			["hearth", 1.8, 7.95, [1.25, 7.4, 2.35, 8.35]],
			["stalls", 6.3, 8.0, [6.0, 6.85, 6.95, 9.15]],
			["heart", 3.5, 12.95, [2.8, 12.4, 4.2, 13.5]],
			["tines_a", 0.5, 13.05, [0.05, 11.75, 0.95, 14.35]],
			["tines_b", 6.5, 13.05, [6.05, 11.75, 6.95, 14.35]],
			["robes", 4.5, 15.42, [4.1, 15.0, 4.95, 15.7]],
			["coils", 1.95, 18.5, [1.05, 18.0, 2.8, 18.85]],
			["bench", 5.05, 18.5, [4.2, 18.0, 5.95, 18.85]]],
		"bays": [[1, 20, 1, 3], [5, 20, 1, 3]],
		"spots": [
			["seat", 1.02, 7.7, 0], ["seat", 2.58, 7.7, 180], ["seat", 1.18, 8.51, 0], ["seat", 2.42, 8.51, 180],
			["brew", 1.0, 6.2, -90], ["bunk", 1.62, 16.7, 90], ["bunk", 5.38, 16.7, 90],
			["helm", 5.1, 3.9, -90], ["gun", 1.8, 3.9, -90], ["engine", 1.95, 19.4, -90], ["med", 4.5, 6.2, -90], ["hold", 3.5, 20.6, 90]],
		"lights": [
			[3.5, 3.2, 2.8, LAMP, 0.7],
			[1.0, 6.1, 2.0, WARM, 0.9], [1.8, 7.9, 2.2, GOLD, 1.0], [6.0, 7.0, 2.0, GOLD, 0.8], [6.0, 9.0, 2.0, DUSK, 0.9], [4.0, 8.4, 2.0, LAMP, 0.6],
			[3.5, 12.9, 3.6, GOLD, 1.0], [0.9, 11.4, 2.2, LAMP, 0.6], [0.8, 13.4, 2.2, DUSK, 1.0], [6.2, 13.4, 2.2, DUSK, 1.0], [5.6, 11.3, 2.0, LAMP, 0.6],
			[1.6, 15.9, 1.8, GOLD, 0.9], [5.4, 15.9, 1.8, GOLD, 0.9], [3.5, 16.6, 2.0, WARM, 0.7],
			[1.9, 19.1, 2.1, GOLD, 0.9], [5.1, 19.1, 2.1, WARM, 0.9], [1.9, 21.4, 2.2, LAMP, 0.8], [5.1, 21.4, 2.2, LAMP, 0.8], [3.5, 21.6, 2.4, DUSK, 0.5]],
	},
}
