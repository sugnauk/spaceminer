extends RefCounted
## The hand-drawn decks of the Margrave and the Turbot: rows as in
## ship_decks.gd, which reads them (pieces:
## art/voxel/pipeline/ship_decks_classics.py; sizes and rooms also in its
## SHAPES). Both stay inside their hull's outline; ship_layout.GROWN sets each
## hull over its deck so that this holds: change the two together.

const WARM := Color(1.0, 0.76, 0.48)
const FIRE := Color(1.0, 0.5, 0.18)
const LAMP := Color(1.0, 0.86, 0.68)
const GOLD := Color(1.0, 0.82, 0.45)
const SKY := Color(0.6, 0.85, 1.0)
const TEAL := Color(0.4, 0.95, 0.85)

const BERTHS := {}

const PLANS := {
	# a ballroom; the shells for the long gun ride through the middle of the ship.
	# One wedge from the bow to the stern: a tile wider each side every three or four rows, as her hull is
	"margrave": {
		"size": [29, 38], "own": true, "bow": true,
		"rooms": [["nose", 2, 10], ["bridge", 3, 9], ["hab", 3, 8], ["hab", 4, 7], ["hab", 4, 6], ["crew", 3, 5], ["crew", 3, 4],
			["workdeck", 4, 3], ["workdeck", 3, 2], ["cargo", 4, 1], ["cargo", 5, 0]],
		"doors": {5: 14, 16: 14, 22: 14, 29: 14}, "parts": [],
		"fit": [
			["galley", 9.2, 5.4], ["fridge", 10.8, 5.4], ["fridge", 11.9, 5.4],
			["bunk", 5.8, 17.7, "cot_a"], ["bunk", 7.3, 17.7, "cot_b"], ["bunk", 8.8, 17.7, "cot_a"], ["bunk", 20.2, 17.7, "cot_a"], ["bunk", 21.7, 17.7, "cot_b"], ["bunk", 23.2, 17.7, "cot_a"],
			["bunk", 4.8, 20.6, "cot_b"], ["bunk", 6.3, 20.6, "cot_a"], ["bunk", 22.7, 20.6, "cot_a"], ["bunk", 24.2, 20.6, "cot_b"],
			["locker", 10.0, 16.4], ["locker", 11.0, 16.4], ["locker", 12.0, 16.4], ["locker", 13.0, 16.4], ["locker", 16.0, 16.4], ["locker", 17.0, 16.4],
			["med_station", 18.1, 16.4], ["med_station", 19.2, 16.4],
			["wall", 17, 22.4], ["wall", 19.1, 22.4], ["wall", 21.2, 22.4], ["bench", 23.6, 22.4],
			["stand", 2, 29.45], ["stand", 3.1, 29.45], ["stand", 4.2, 29.45], ["stand", 24.8, 29.45], ["stand", 25.9, 29.45], ["stand", 27, 29.45]],
		"set": [
			["band", 18.5, 6.0, [16.1, 5.05, 20.9, 7.0]],
			["piano", 20.3, 9.7, [18.7, 8.45, 21.65, 11.1]],
			["supper", 9.5, 9.0, [7.25, 8.35, 11.75, 9.6]],
			["candles", 11.0, 7.4, [10.75, 7.15, 11.25, 7.65]], ["candles", 17.4, 8.2, [17.15, 7.95, 17.65, 8.45]],
			["candles", 11.2, 14.6, [10.95, 14.35, 11.45, 14.85]], ["candles", 17.8, 14.6, [17.55, 14.35, 18.05, 14.85]],
			["large_sofa", 8.0, 12.9, [6.62, 12.37, 9.38, 13.37]], ["large_lounge", 8.0, 14.7, [7.12, 14.2, 8.88, 15.2]],
			["large_armchair", 20.2, 13.8, [19.7, 13.3, 20.7, 14.27]], ["large_armchair_b", 21.9, 13.8, [21.4, 13.3, 22.4, 14.27]],
			["large_sofa", 14.5, 18.8, [13.12, 18.27, 15.88, 19.27]], ["large_lounge", 14.5, 20.4, [13.62, 19.9, 15.38, 20.9]],
			["large_bookcase", 19.0, 20.6, [18.19, 20.32, 19.81, 20.79]], ["large_lamp", 11.2, 18.6],
			["tailor", 6.5, 22.65, [3.45, 22.18, 9.6, 23.25]], ["mirror", 11.2, 22.2, [10.3, 22.0, 12.1, 22.35]],
			["shell", 10.6, 26.2, [10.0, 24.15, 11.2, 28.1]], ["shell", 18.4, 26.2, [17.8, 24.15, 19.0, 28.1]],
			["large_drill", 25.3, 25.4, [25.08, 25.15, 25.52, 25.65]], ["large_drums", 3.6, 27.2, [2.85, 26.67, 4.44, 27.76]],
			["large_crates", 24.9, 27.4, [23.96, 26.78, 25.59, 28.03]],
			["drone", 8.6, 31.6, [7.6, 30.3, 9.6, 32.9]], ["drone", 20.4, 31.6, [19.4, 30.3, 21.4, 32.9]]],
		"bays": [[0, 33, 7, 5], [22, 33, 7, 5]],
		"spots": [
			["seat", 7.3, 12.9, 90], ["seat", 8.7, 12.9, 90], ["seat", 20.2, 13.8, 90], ["seat", 21.9, 13.8, 90], ["seat", 13.8, 18.8, 90], ["seat", 15.2, 18.8, 90],
			["brew", 9.2, 6.2, -90],
			["bunk", 5.8, 17.65, 90], ["bunk", 7.3, 17.65, 90], ["bunk", 8.8, 17.65, 90], ["bunk", 20.2, 17.65, 90], ["bunk", 21.7, 17.65, 90], ["bunk", 23.2, 17.65, 90],
			["bunk", 4.8, 20.55, 90], ["bunk", 6.3, 20.55, 90], ["bunk", 22.7, 20.55, 90], ["bunk", 24.2, 20.55, 90],
			["helm", 16.1, 3.9, -90], ["gun", 12.9, 3.9, -90], ["engine", 14.5, 27.4, -90], ["med", 18.1, 17.2, -90], ["hold", 14.5, 30.4, 90],
			["hold", 13.6, 31.6, 90], ["hold", 15.4, 31.6, 90], ["engine", 6.5, 23.7, -90], ["engine", 23.6, 23.25, -90]],
		"wash": {"bridge": [LAMP, 0.5], "hab": [GOLD, 0.4], "crew": [WARM, 0.35], "workdeck": [LAMP, 0.5], "cargo": [LAMP, 0.55]},
		"lights": [
			[14.5, 3.2, 2.8, SKY, 0.5], [9.4, 6.2, 2, WARM, 0.9], [18.5, 6.4, 2.8, WARM, 1.0],
			[14.5, 11.3, 3.8, GOLD, 1.3], [11.0, 7.6, 2.2, FIRE, 0.9], [17.4, 8.4, 2.2, FIRE, 0.9], [11.2, 14.6, 2.2, FIRE, 0.9], [17.8, 14.6, 2.2, FIRE, 0.9],
			[9.5, 9.4, 2.4, WARM, 0.9], [20.3, 10.1, 2.4, WARM, 0.9], [8.0, 14.0, 2.6, WARM, 0.8], [21, 13.6, 2.4, WARM, 0.7],
			[6.8, 19.2, 3, WARM, 0.8], [22.2, 19.2, 3, WARM, 0.8], [14.5, 19.0, 2.8, GOLD, 0.9],
			[6.5, 23.8, 3, WARM, 1.1], [14.5, 25.4, 3.0, LAMP, 1.0], [10.6, 26.4, 2.2, LAMP, 0.7], [18.4, 26.4, 2.2, LAMP, 0.7], [22.6, 24, 2.8, WARM, 0.8],
			[8.6, 31.4, 2.6, SKY, 0.7], [20.4, 31.4, 2.6, SKY, 0.7], [14.5, 32, 3.2, LAMP, 0.7], [14.5, 36, 3.0, GOLD, 0.7]],
	},
	# a fish and chip shop, should anyone come aboard with a badge. Round, as
	# her hull is: widest amidships and drawn in at both ends
	"turbot": {
		"size": [17, 18], "own": true, "bow": true,
		"rooms": [["nose", 2, 5], ["bridge", 3, 5], ["hab", 1, 2], ["hab", 1, 1], ["hab", 4, 0], ["workdeck", 2, 0], ["workdeck", 2, 1],
			["cargo", 1, 2], ["cargo", 2, 3]],
		"doors": {5: 8, 11: 8, 15: 8}, "parts": [],
		"fit": [
			["fridge", 2.8, 5.4], ["locker", 3.9, 5.4], ["med_station", 5.1, 5.4],
			["bunk", 0.75, 9.65, "cot_a"], ["bunk", 2.3, 9.65, "cot_b"],
			["wall", 12, 11.4], ["bench", 14.4, 11.4], ["locker", 1.2, 11.4], ["stand", 5.0, 11.45], ["stand", 6.1, 11.45]],
		"set": [
			["fryer", 11.95, 5.6, [9.45, 5.0, 14.5, 6.4]],
			["ice", 5.4, 7.7, [4.0, 7.05, 6.8, 8.35]],
			["booth", 13.2, 9.4, [11.5, 8.4, 12.25, 10.4], [14.15, 8.4, 14.9, 10.4], [12.5, 8.55, 13.9, 10.25]],
			["drive", 12.6, 13.6, [10.7, 12.75, 14.55, 14.45]],
			["trap", 2.7, 13.4, [1.6, 12.5, 3.85, 14.4]]],
		"bays": [[3, 16, 4, 2], [10, 16, 4, 2]],
		"spots": [
			["seat", 11.9, 9.0, 0], ["seat", 11.9, 9.9, 0], ["seat", 14.5, 9.0, 180], ["seat", 14.5, 9.9, 180],
			["brew", 11.95, 6.8, -90], ["bunk", 0.75, 9.6, 90], ["bunk", 2.3, 9.6, 90],
			["helm", 10.1, 3.9, -90], ["gun", 6.9, 3.9, -90], ["engine", 10.2, 13.6, 0], ["med", 5.1, 6.2, -90], ["hold", 8.5, 16.4, 90]],
		"wash": {"bridge": [LAMP, 0.45], "hab": [LAMP, 0.4], "workdeck": [WARM, 0.35], "cargo": [LAMP, 0.45]},
		"lights": [
			[8.5, 3.2, 2.6, TEAL, 0.6], [11.9, 6.4, 2.8, FIRE, 1.2], [9.6, 6.6, 2.0, WARM, 0.8], [5.4, 7.5, 2.4, SKY, 1.0], [13.2, 9.4, 2.4, WARM, 1.0],
			[1.6, 9.6, 2.2, WARM, 0.8], [8.3, 9.2, 2.8, LAMP, 0.8], [12.4, 13.4, 2.8, SKY, 1.0], [14.4, 12.4, 2.0, WARM, 0.8], [2.7, 13.2, 2.2, GOLD, 1.0], [8.0, 13.0, 2.4, LAMP, 0.6],
			[8.5, 16.4, 2.8, LAMP, 0.8]],
	},
}
