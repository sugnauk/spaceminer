extends RefCounted
## The wild animals of space (flight/space_life.gd): where each lives, how it
## behaves, and what a dead one is worth to a hunter.

## The five waters, by the kind of planet (content.json type); wreck herds also
## live in the first debris field of any planet.
const WATERS := {
	"ice": {"name": "Ringwater", "col": "#8fd8ff", "types": ["frozen", "ocean", "temperate"]},
	"gas": {"name": "Cloudtops", "col": "#ffc58a", "types": ["gas", "toxic"]},
	"hot": {"name": "Emberwater", "col": "#ff8a4a", "types": ["volcanic", "desert", "metallic"]},
	"veil": {"name": "The Veil", "col": "#e08af0", "types": ["anomalous", "crystalline", "magnetic"]},
	"wreck": {"name": "Dead ships", "col": "#8dffb0", "types": ["rogue"]},
}

## rank: 0 common, 1 uncommon, 2 rare, 3 a giant, one to a planet at most.
## hp: health for a small ship's guns (space_life.gd toughens it for bigger
## ones). speed: units a second at ease. shoal: how many keep together.
## temper: shy ones bolt; stout ones turn on you once hurt, and so do their
## kin; hunters also come at a ship that lingers close; old ones, the giants,
## leave you alone until you shoot.
## how: what it attacks with: ram, shock (a ring round it), and the giants'
## fan, bolts, embers, rings, burst (spines all round) and pull. bite: share of your hull a hit takes.
## how2: a giant's attacks once it is half dead: one that is new, one it holds
## back a moment (ram_late), and one you know.
## body: [item of loadout.gd LOOT, least, most, chance]
const KINDS := {
	"sprat": {"name": "Frost sprat", "water": "ice", "rank": 0, "hp": 20.0, "speed": 46.0, "shoal": 6, "temper": "shy", "body": [["meat", 1, 1, 0.8]]},
	"char": {"name": "Glass char", "water": "ice", "rank": 1, "hp": 75.0, "speed": 34.0, "shoal": 2, "temper": "shy", "body": [["hide", 1, 1, 0.9], ["meat", 1, 2, 1.0], ["lumen", 1, 1, 0.06]]},
	"pike": {"name": "Sleet pike", "water": "ice", "rank": 2, "hp": 190.0, "speed": 58.0, "shoal": 1, "temper": "hunter", "how": ["ram"], "bite": 0.11, "body": [["hide", 1, 3, 1.0], ["horn", 1, 2, 0.8], ["meat", 2, 3, 1.0]]},
	"rime": {"name": "Old Rime", "water": "ice", "rank": 3, "hp": 1900.0, "speed": 26.0, "shoal": 1, "temper": "old", "how": ["fan", "ram", "fan"], "how2": ["burst", "ram_late", "fan"], "bite": 0.16, "body": [["pelt", 4, 6, 1.0], ["horn", 3, 5, 1.0], ["meat", 4, 6, 1.0]]},
	"bream": {"name": "Cloud bream", "water": "gas", "rank": 0, "hp": 32.0, "speed": 30.0, "shoal": 5, "temper": "shy", "body": [["meat", 1, 1, 0.9], ["hide", 1, 1, 0.3]]},
	"squid": {"name": "Lantern squid", "water": "gas", "rank": 1, "hp": 90.0, "speed": 40.0, "shoal": 2, "temper": "shy", "ink": true, "body": [["gland", 1, 1, 0.8], ["meat", 1, 2, 1.0], ["lumen", 1, 1, 0.15]]},
	"marlin": {"name": "Jet marlin", "water": "gas", "rank": 2, "hp": 210.0, "speed": 86.0, "shoal": 1, "temper": "stout", "how": ["ram"], "bite": 0.13, "body": [["hide", 2, 3, 1.0], ["horn", 1, 2, 1.0], ["meat", 2, 4, 1.0]]},
	"cock": {"name": "The Weathercock", "water": "gas", "rank": 3, "hp": 1900.0, "speed": 32.0, "shoal": 1, "temper": "old", "how": ["bolts", "ram", "bolts"], "how2": ["rings", "ram_late", "bolts"], "bite": 0.15, "body": [["pelt", 4, 6, 1.0], ["horn", 3, 4, 1.0], ["gland", 2, 3, 1.0], ["meat", 4, 6, 1.0]]},
	"carp": {"name": "Cinder carp", "water": "hot", "rank": 0, "hp": 42.0, "speed": 26.0, "shoal": 4, "temper": "shy", "body": [["meat", 1, 1, 0.9], ["chitin", 1, 1, 0.4]]},
	"crab": {"name": "Slag crab", "water": "hot", "rank": 1, "hp": 95.0, "speed": 14.0, "shoal": 2, "temper": "stout", "how": ["ram"], "bite": 0.06, "body": [["chitin", 1, 2, 1.0], ["meat", 1, 1, 0.8]]},
	"gurnard": {"name": "Kiln gurnard", "water": "hot", "rank": 2, "hp": 190.0, "speed": 48.0, "shoal": 1, "temper": "stout", "how": ["ram", "fan"], "bite": 0.10, "body": [["hide", 1, 3, 1.0], ["gland", 1, 1, 0.7], ["meat", 2, 3, 1.0]]},
	"furnace": {"name": "Old Furnace", "water": "hot", "rank": 3, "hp": 2150.0, "speed": 22.0, "shoal": 1, "temper": "old", "how": ["embers", "ram", "fan"], "how2": ["pull", "ram_late", "embers"], "bite": 0.22, "body": [["chitin", 5, 7, 1.0], ["horn", 2, 4, 1.0], ["gland", 2, 3, 1.0], ["meat", 5, 7, 1.0]]},
	"silkfin": {"name": "Silkfin", "water": "veil", "rank": 0, "hp": 26.0, "speed": 24.0, "shoal": 4, "temper": "shy", "body": [["pelt", 1, 1, 0.45], ["meat", 1, 1, 0.6]]},
	"jelly": {"name": "Bell drifter", "water": "veil", "rank": 1, "hp": 50.0, "speed": 10.0, "shoal": 3, "temper": "stout", "how": ["shock"], "bite": 0.07, "still": true, "body": [["gland", 1, 1, 0.9], ["lumen", 1, 1, 0.12]]},
	"eel": {"name": "Choir eel", "water": "veil", "rank": 2, "hp": 180.0, "speed": 44.0, "shoal": 1, "temper": "hunter", "how": ["shock"], "bite": 0.11, "body": [["pelt", 1, 2, 1.0], ["gland", 1, 1, 0.7], ["meat", 1, 2, 1.0]]},
	"bride": {"name": "The Bride", "water": "veil", "rank": 3, "hp": 1700.0, "speed": 30.0, "shoal": 1, "temper": "old", "how": ["rings", "ram", "rings"], "how2": ["pull", "ram_late", "rings"], "bite": 0.10, "body": [["pelt", 6, 8, 1.0], ["gland", 2, 4, 1.0], ["meat", 3, 5, 1.0]]},
	"biter": {"name": "Rivet biter", "water": "wreck", "rank": 0, "hp": 26.0, "speed": 42.0, "shoal": 5, "temper": "stout", "how": ["ram"], "bite": 0.025, "body": [["chitin", 1, 1, 0.5], ["meat", 1, 1, 0.5]]},
	"gar": {"name": "Cable gar", "water": "wreck", "rank": 1, "hp": 100.0, "speed": 50.0, "shoal": 2, "temper": "shy", "body": [["hide", 1, 2, 1.0], ["meat", 1, 1, 0.9]]},
	"lamper": {"name": "Lamplighter", "water": "wreck", "rank": 2, "hp": 230.0, "speed": 22.0, "shoal": 1, "temper": "hunter", "how": ["ram"], "bite": 0.14, "body": [["hide", 1, 2, 1.0], ["horn", 1, 2, 0.8], ["lumen", 1, 1, 0.35], ["meat", 2, 3, 1.0]]},
	"master": {"name": "The Harbourmaster", "water": "wreck", "rank": 3, "hp": 2150.0, "speed": 20.0, "shoal": 1, "temper": "old", "how": ["pull", "fan", "ram"], "how2": ["embers", "ram_late", "pull"], "bite": 0.18, "body": [["chitin", 4, 6, 1.0], ["horn", 4, 6, 1.0], ["lumen", 1, 2, 1.0], ["meat", 5, 7, 1.0]]},
}
const RANK_COL := ["#c8d4dc", "#6fd0ff", "#c79aff", "#ffcf4a"]
const ODDS := [0.50, 0.32, 0.18]          # of a herd's kinds
