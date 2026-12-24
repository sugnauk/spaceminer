extends RefCounted
## The hand-drawn decks of the Thessil's two ships: rows as in ship_decks.gd,
## which reads them (pieces: art/voxel/pipeline/ship_decks_thessil.py). Grown
## hulls, each deck as wide as its hull is there, so widest behind the cockpit.

const WARM := Color(1.0, 0.76, 0.48)
const LAMP := Color(1.0, 0.86, 0.68)
const BLOOM := Color(1.0, 0.56, 0.74)
const GROW := Color(1.0, 0.78, 0.9)
const LEAF := Color(0.72, 1.0, 0.62)

const BERTHS := {"vx_sk_samara_nest": Vector2(0.5, 1.0),
	"vx_sk_arbour_leaf_a": Vector2(0.48, 0.88), "vx_sk_arbour_leaf_b": Vector2(0.48, 0.88)}

const PLANS := {
	# (the living room draws in at the back, where the crescent does)
	# a seed with room for one: a nest to sleep in and seedlings for company
	"samara": {
		"size": [7, 13], "own": true,
		"rooms": [["nose", 2, 2], ["bridge", 3, 0], ["hab", 3, 0], ["hab", 2, 1], ["cargo", 3, 1]],
		"doors": {5: 3, 10: 3}, "parts": [],
		"fit": [
			["bench", 1.95, 5.4], ["fridge", 4.6, 5.4], ["med_station", 5.5, 5.4],
			["bunk", 0.62, 6.9, "nest"],
			["wall", 2.0, 10.4], ["stand", 4.5, 10.45], ["locker", 5.5, 10.4]],
		"set": [
			["study", 0.98, 2.5, [0.05, 2.0, 1.95, 2.9]],
			["sill", 6.55, 3.75, [6.12, 2.7, 7.0, 4.75]],
			["couch", 5.75, 7.2, [4.7, 6.35, 6.8, 7.25], [5.35, 7.25, 6.15, 7.85]],
			["basket", 2.3, 11.55]],
		"bays": [[1, 12, 1, 1], [5, 12, 1, 1]],
		"spots": [],
		"lights": [
			[3.5, 3.2, 2.4, LAMP, 0.7], [1.0, 3.3, 2.0, LAMP, 0.9], [6.3, 3.7, 2.2, GROW, 0.95],
			[1.9, 6.1, 1.9, WARM, 0.9], [0.7, 6.4, 1.9, BLOOM, 1.0], [5.7, 7.6, 2.3, WARM, 0.9], [3.5, 8.8, 1.9, LAMP, 0.6],
			[2.0, 11.2, 1.8, WARM, 0.8], [5.0, 11.4, 1.9, LAMP, 0.8], [3.5, 12.3, 1.7, BLOOM, 0.5]],
	},
	# a garden with a kitchen at one end and a workshop for leaves at the other
	"arbour": {
		"size": [9, 23], "own": true,
		"rooms": [["nose", 2, 2], ["bridge", 3, 1], ["hab", 4, 0], ["garden", 6, 0], ["crew", 3, 0], ["cargo", 5, 1]],
		"doors": {5: 4, 9: 5, 15: 3, 18: 4}, "parts": [],
		"fit": [
			["galley", 2, 5.4], ["fridge", 3.5, 5.4], ["med_station", 5.5, 5.4], ["stand", 6.5, 5.45], ["locker", 7.5, 5.4],
			["bench", 2, 9.4], ["wall", 4, 9.4], ["stand", 6.55, 9.45], ["locker", 7.5, 9.4],
			["bunk", 0.7, 16.75, "leaf_a"], ["bunk", 2.45, 16.75, "leaf_b"], ["bunk", 6.62, 16.75, "leaf_b"], ["bunk", 8.3, 16.75, "leaf_a"]],
		"set": [
			["hearth", 2.75, 7.45, [2.25, 6.95, 3.25, 7.85]],
			["bower", 8.2, 7.5, [7.85, 6.75, 8.95, 8.25]],
			["bed_a", 0.75, 12.3, [0.05, 10.8, 1.42, 13.85]],
			["bed_b", 8.25, 12.3, [7.58, 10.8, 8.95, 13.85]],
			["tree", 4.6, 12.1, [4.2, 11.75, 5, 12.35]],
			["drawers", 4.75, 15.5, [4.28, 15.0, 5.22, 15.75]],
			["vats", 2.15, 18.6, [1.1, 18.0, 3.2, 18.95]],
			["press", 6.7, 18.55, [5.65, 18.0, 7.85, 18.9]]],
		"bays": [[1, 20, 2, 3], [6, 20, 2, 3]],
		"spots": [
			["seat", 2, 7.2, 0], ["seat", 3.5, 7.2, 180], ["seat", 2.12, 7.95, 0], ["seat", 3.38, 7.95, 180],
			["brew", 2, 6.2, -90], ["bunk", 0.7, 16.75, 90], ["bunk", 2.45, 16.75, 90], ["bunk", 6.62, 16.75, 90], ["bunk", 8.3, 16.75, 90],
			["helm", 6.1, 3.9, -90], ["gun", 2.8, 3.9, -90], ["engine", 2.15, 19.5, -90], ["med", 5.5, 6.2, -90], ["hold", 4.5, 20.6, 90]],
		"lights": [
			[4.5, 3.2, 2.8, LAMP, 0.7],
			[2, 6.1, 2.0, WARM, 1.0], [2.75, 7.4, 2.1, WARM, 0.9], [7.9, 7.4, 2.2, BLOOM, 0.9], [5.4, 6.2, 1.8, LAMP, 0.6],
			[2, 10.2, 2.0, WARM, 0.8], [0.9, 11.2, 2.4, GROW, 1.0], [0.9, 13.4, 2.4, GROW, 1.0], [8.1, 11.2, 2.4, GROW, 1.0], [8.1, 13.4, 2.4, GROW, 1.0],
			[4.6, 11.6, 2.6, LEAF, 0.7], [4.6, 13.6, 2.2, LAMP, 0.7],
			[0.8, 16.0, 1.8, BLOOM, 0.9], [8.2, 16.0, 1.8, BLOOM, 0.9], [2.0, 16.4, 2.2, WARM, 0.9], [6.3, 16.4, 2.3, WARM, 0.9],
			[2.2, 19.0, 2.1, LEAF, 0.8], [6.6, 19.0, 2.1, WARM, 0.9], [2, 21.4, 2.2, LAMP, 0.8], [7, 21.4, 2.2, LAMP, 0.8], [4.5, 21.6, 2.4, BLOOM, 0.5]],
	},
}
