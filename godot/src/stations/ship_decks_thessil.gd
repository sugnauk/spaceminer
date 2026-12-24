extends RefCounted
## The hand-drawn decks of the Thessil's two ships: rows as in ship_decks.gd,
## which reads them (pieces: art/voxel/pipeline/ship_decks_thessil.py). Grown
## hulls, slim between broad wings, so each deck brings its own size.

const WARM := Color(1.0, 0.76, 0.48)
const LAMP := Color(1.0, 0.86, 0.68)
const BLOOM := Color(1.0, 0.56, 0.74)
const GROW := Color(1.0, 0.78, 0.9)
const LEAF := Color(0.72, 1.0, 0.62)

const BERTHS := {"vx_sk_samara_nest": Vector2(0.5, 1.0), "vx_sk_arbour_pod": Vector2(0.5, 1.0)}

const PLANS := {
	# a seed with room for one: a nest to sleep in and seedlings for company
	"samara": {
		"size": [5, 13], "own": true,
		"rooms": [["nose", 2], ["bridge", 3], ["hab", 5], ["cargo", 3]],
		"doors": {5: 2, 10: 2}, "parts": [],
		"fit": [
			["bench", 1.0, 5.4], ["fridge", 3.5, 5.4], ["med_station", 4.5, 5.4],
			["bunk", 0.62, 7.85, "nest"],
			["wall", 1.0, 10.4], ["stand", 3.5, 10.45], ["locker", 4.5, 10.4]],
		"set": [
			["sill", 4.55, 7.9, [4.12, 6.85, 5.0, 8.9]],
			["basket", 1.3, 11.55]],
		"bays": [[0, 12, 1, 1], [4, 12, 1, 1]],
		"spots": [],
		"lights": [
			[2.5, 3.2, 2.4, LAMP, 0.7],
			[1.0, 6.1, 1.9, WARM, 0.9], [0.7, 7.2, 1.9, BLOOM, 1.0], [4.4, 7.8, 2.2, GROW, 0.95], [2.5, 8.8, 1.9, LAMP, 0.6],
			[1.0, 11.2, 1.8, WARM, 0.8], [4.0, 11.4, 1.9, LAMP, 0.8], [2.5, 12.3, 1.7, BLOOM, 0.5]],
	},
	# a garden with a kitchen at one end and a workshop for leaves at the other
	"arbour": {
		"size": [7, 23], "own": true,
		"rooms": [["nose", 2], ["bridge", 3], ["hab", 4], ["garden", 6], ["crew", 3], ["cargo", 5]],
		"doors": {5: 3, 9: 4, 15: 2, 18: 3}, "parts": [],
		"fit": [
			["galley", 1.0, 5.4], ["fridge", 2.5, 5.4], ["med_station", 4.5, 5.4], ["stand", 5.5, 5.45], ["locker", 6.5, 5.4],
			["bench", 1.0, 9.4], ["wall", 3.0, 9.4], ["stand", 5.55, 9.45], ["locker", 6.5, 9.4],
			["bunk", 0.65, 16.6, "pod"], ["bunk", 6.35, 16.6, "pod"]],
		"set": [
			["hearth", 1.75, 7.45, [1.25, 6.95, 2.25, 7.85]],
			["bower", 6.2, 7.5, [5.85, 6.75, 6.95, 8.25]],
			["bed_a", 0.75, 12.3, [0.05, 10.8, 1.42, 13.85]],
			["bed_b", 6.25, 12.3, [5.58, 10.8, 6.95, 13.85]],
			["tree", 3.6, 12.1, [3.2, 11.75, 4.0, 12.35]],
			["drawers", 4.6, 15.5, [4.1, 15.0, 5.1, 15.75]],
			["vats", 1.15, 18.6, [0.1, 18.0, 2.2, 18.95]],
			["press", 5.7, 18.55, [4.65, 18.0, 6.85, 18.9]]],
		"bays": [[0, 20, 2, 3], [5, 20, 2, 3]],
		"spots": [
			["seat", 1.0, 7.2, 0], ["seat", 2.5, 7.2, 180], ["seat", 1.12, 7.95, 0], ["seat", 2.38, 7.95, 180],
			["brew", 1.0, 6.2, -90], ["bunk", 0.65, 16.6, 90], ["bunk", 6.35, 16.6, 90],
			["helm", 5.1, 3.9, -90], ["gun", 1.8, 3.9, -90], ["engine", 1.15, 19.5, -90], ["med", 4.5, 6.2, -90], ["hold", 3.5, 20.6, 90]],
		"lights": [
			[3.5, 3.2, 2.8, LAMP, 0.7],
			[1.0, 6.1, 2.0, WARM, 1.0], [1.75, 7.4, 2.1, WARM, 0.9], [5.9, 7.4, 2.2, BLOOM, 0.9], [4.4, 6.2, 1.8, LAMP, 0.6],
			[1.0, 10.2, 2.0, WARM, 0.8], [0.9, 11.2, 2.4, GROW, 1.0], [0.9, 13.4, 2.4, GROW, 1.0], [6.1, 11.2, 2.4, GROW, 1.0], [6.1, 13.4, 2.4, GROW, 1.0],
			[3.6, 11.6, 2.6, LEAF, 0.7], [3.6, 13.6, 2.2, LAMP, 0.7],
			[0.8, 16.0, 1.8, BLOOM, 0.9], [6.2, 16.0, 1.8, BLOOM, 0.9], [4.0, 16.4, 2.0, WARM, 0.8],
			[1.2, 19.0, 2.1, LEAF, 0.8], [5.6, 19.0, 2.1, WARM, 0.9], [1.0, 21.4, 2.2, LAMP, 0.8], [6.0, 21.4, 2.2, LAMP, 0.8], [3.5, 21.6, 2.4, BLOOM, 0.5]],
	},
}
