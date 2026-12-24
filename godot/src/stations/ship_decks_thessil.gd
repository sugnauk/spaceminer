extends RefCounted
## The hand-drawn decks of the Thessil's two ships: rows as in ship_decks.gd,
## which reads them (pieces: art/voxel/pipeline/ship_decks_thessil.py). Grown
## hulls whose rooms run out into both wings, each deck in its hull's own shape.

const WARM := Color(1.0, 0.76, 0.48)
const LAMP := Color(1.0, 0.86, 0.68)
const BLOOM := Color(1.0, 0.56, 0.74)
const GROW := Color(1.0, 0.78, 0.9)
const LEAF := Color(0.72, 1.0, 0.62)

const BERTHS := {"vx_sk_samara_nest": Vector2(0.5, 1.0), "vx_sk_arbour_pod": Vector2(0.5, 1.0)}

const PLANS := {
	# a seed with room for one: a nest to sleep in and seedlings for company
	"samara": {
		"size": [9, 13], "own": true,
		"rooms": [["nose", 2, 3], ["bridge", 3, 3], ["hab", 5, 0], ["cargo", 3, 2]],
		"doors": {5: 4, 10: 4}, "parts": [],
		"fit": [
			["bench", 2.5, 5.4], ["fridge", 5.6, 5.4], ["med_station", 6.5, 5.4],
			["bunk", 0.62, 7.6, "nest"],
			["wall", 3.0, 10.4], ["stand", 5.5, 10.45], ["locker", 6.5, 10.4]],
		"set": [
			["couch", 2.55, 7.6, [1.5, 6.75, 3.6, 7.65], [2.15, 7.65, 2.95, 8.25]],
			["study", 7.95, 5.5, [7.0, 5.0, 8.95, 5.9]],
			["sill", 8.55, 7.9, [8.12, 6.85, 9.0, 8.9]],
			["basket", 3.3, 11.55]],
		"bays": [[2, 12, 1, 1], [6, 12, 1, 1]],
		"spots": [],
		"lights": [
			[4.5, 3.2, 2.4, LAMP, 0.7],
			[2.5, 6.1, 2.0, WARM, 0.9], [0.8, 7.0, 2.2, BLOOM, 1.0], [2.55, 8.2, 2.2, WARM, 0.8], [8.0, 6.2, 2.2, LAMP, 0.9], [8.3, 7.9, 2.4, GROW, 0.95], [4.5, 8.4, 2.4, LAMP, 0.7],
			[3.0, 11.2, 1.8, WARM, 0.8], [6.0, 11.4, 1.9, LAMP, 0.8], [4.5, 12.3, 1.7, BLOOM, 0.5]],
	},
	# a garden with a kitchen at one end and a workshop for leaves at the other
	"arbour": {
		"size": [11, 23], "own": true,
		"rooms": [["nose", 2, 3], ["bridge", 3, 3], ["hab", 4, 2], ["garden", 6, 0], ["crew", 3, 0], ["cargo", 5, 2]],
		"doors": {5: 5, 9: 6, 15: 4, 18: 5}, "parts": [],
		"fit": [
			["galley", 3, 5.4], ["fridge", 4.5, 5.4], ["med_station", 6.5, 5.4], ["stand", 7.5, 5.45], ["locker", 8.5, 5.4],
			["bench", 3, 9.4], ["wall", 5, 9.4], ["stand", 7.55, 9.45], ["locker", 8.5, 9.4],
			["bunk", 0.65, 16.6, "pod"], ["bunk", 10.35, 16.6, "pod"]],
		"set": [
			["hearth", 3.75, 7.45, [3.25, 6.95, 4.25, 7.85]],
			["bower", 8.2, 7.5, [7.85, 6.75, 8.95, 8.25]],
			["bed_a", 0.75, 12.3, [0.05, 10.8, 1.42, 13.85]],
			["pond", 3.05, 12.2, [2.2, 11.45, 3.9, 12.95]],
			["bed_b", 10.25, 12.3, [9.58, 10.8, 10.95, 13.85]],
			["couch", 8.05, 12.1, [7.0, 11.25, 9.1, 12.15], [7.65, 12.15, 8.45, 12.75]],
			["tree", 5.6, 12.1, [5.2, 11.75, 6, 12.35]],
			["drawers", 6.6, 15.5, [6.1, 15.0, 7.1, 15.75]], ["drawers", 8.4, 15.5, [7.9, 15.0, 8.9, 15.75]],
			["vats", 3.15, 18.6, [2.1, 18.0, 4.2, 18.95]],
			["press", 7.7, 18.55, [6.65, 18.0, 8.85, 18.9]]],
		"bays": [[2, 20, 2, 3], [7, 20, 2, 3]],
		"spots": [
			["seat", 3, 7.2, 0], ["seat", 4.5, 7.2, 180], ["seat", 3.12, 7.95, 0], ["seat", 4.38, 7.95, 180],
			["brew", 3, 6.2, -90], ["bunk", 0.65, 16.6, 90], ["bunk", 10.35, 16.6, 90],
			["helm", 7.1, 3.9, -90], ["gun", 3.8, 3.9, -90], ["engine", 3.15, 19.5, -90], ["med", 6.5, 6.2, -90], ["hold", 5.5, 20.6, 90]],
		"lights": [
			[5.5, 3.2, 2.8, LAMP, 0.7],
			[3, 6.1, 2.0, WARM, 1.0], [3.75, 7.4, 2.1, WARM, 0.9], [7.9, 7.4, 2.2, BLOOM, 0.9], [6.4, 6.2, 1.8, LAMP, 0.6],
			[3, 10.2, 2.0, WARM, 0.8], [0.9, 11.2, 2.4, GROW, 1.0], [0.9, 13.4, 2.4, GROW, 1.0], [10.1, 11.2, 2.4, GROW, 1.0], [10.1, 13.4, 2.4, GROW, 1.0],
			[3.0, 12.6, 2.2, LAMP, 0.8], [8.0, 12.8, 2.3, WARM, 0.9],
			[5.6, 11.6, 2.6, LEAF, 0.7], [5.6, 13.6, 2.2, LAMP, 0.7],
			[0.8, 16.0, 1.8, BLOOM, 0.9], [10.2, 16.0, 1.8, BLOOM, 0.9], [3.2, 16.4, 2.2, WARM, 0.8], [7.4, 16.4, 2.2, WARM, 0.8],
			[3.2, 19.0, 2.1, LEAF, 0.8], [7.6, 19.0, 2.1, WARM, 0.9], [3, 21.4, 2.2, LAMP, 0.8], [8, 21.4, 2.2, LAMP, 0.8], [5.5, 21.6, 2.4, BLOOM, 0.5]],
	},
}
