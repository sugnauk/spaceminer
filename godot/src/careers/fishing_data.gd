extends RefCounted
## What there is to catch and what to catch it with (careers/fishing.gd).

## The five waters. types: the planets whose space has it (content.json env);
## wrecks also lie in the debris fields of any planet.
const WATERS := {
	"ice": {"name": "Ringwater", "where": "Ice rings round frozen, ocean and temperate worlds", "col": "#8fd8ff", "types": ["frozen", "ocean", "temperate"], "lure": "ice", "part": "fish_ice"},
	"gas": {"name": "Cloudtops", "where": "Bright rings of gas giants and toxic worlds", "col": "#ffc58a", "types": ["gas", "toxic"], "lure": "spark", "part": "fish_gas"},
	"hot": {"name": "Emberwater", "where": "Dust belts of volcanic, desert and metal worlds", "col": "#ff8a4a", "types": ["volcanic", "desert", "metallic"], "lure": "ember", "part": "fish_hot"},
	"veil": {"name": "The Veil", "where": "Strange light round anomalous, crystal and magnetic worlds", "col": "#e08af0", "types": ["anomalous", "crystalline", "magnetic"], "lure": "bloom", "part": "fish_veil"},
	"wreck": {"name": "Dead ships", "where": "Debris fields anywhere, and rogue worlds", "col": "#8dffb0", "types": ["rogue"], "lure": "lamp", "part": "fish_wreck"},
}

## rank: 0 common, 1 uncommon, 2 rare, 3 a legend, one of a kind.
## kg: least and most. price: credits for one of middling weight.
## pull: how hard it fights; runs: seconds between its runs; stam: seconds of
## good pressure it takes to tire it out (half of that will bring it in); dart: how far it breaks to the side.
## speed: units a second; shoal: how many keep together; tank: lives in the
## base's fish tank (fish_tank.gd).
const FISH := {
	"sprat": {"name": "Frost sprat", "water": "ice", "rank": 0, "kg": [0.4, 1.6], "cm": 38, "price": 70, "pull": 0.30, "runs": 9.0, "stam": 11.6, "dart": 0.3, "speed": 46.0, "shoal": 5, "tank": true,
		"about": "Moves through the ice in hundreds and turns all at once. Good practice, better on toast."},
	"char": {"name": "Glass char", "water": "ice", "rank": 1, "kg": [2.0, 9.0], "cm": 82, "price": 240, "pull": 0.48, "runs": 6.5, "stam": 20.0, "dart": 0.5, "speed": 34.0, "shoal": 2, "tank": true,
		"about": "You can read a letter through it. The two orange lights are its roe, and the reason it is hunted."},
	"pike": {"name": "Sleet pike", "water": "ice", "rank": 2, "kg": [14.0, 46.0], "cm": 190, "price": 820, "pull": 0.78, "runs": 4.2, "stam": 33.4, "dart": 0.8, "speed": 58.0, "shoal": 1,
		"about": "Hangs still among the bergs until something smaller goes by. Grows a ridge of ice down its back each winter."},
	"rime": {"name": "Old Rime", "water": "ice", "rank": 3, "kg": [640.0, 880.0], "cm": 610, "price": 14000, "pull": 0.95, "runs": 4.0, "stam": 86.7, "dart": 0.7, "speed": 26.0, "shoal": 1,
		"about": "A sturgeon as old as the ring it swims in. The first surveyors marked it on their charts as a rock."},
	"bream": {"name": "Cloud bream", "water": "gas", "rank": 0, "kg": [1.0, 4.5], "cm": 52, "price": 90, "pull": 0.36, "runs": 8.5, "stam": 13.3, "dart": 0.3, "speed": 30.0, "shoal": 4, "tank": true,
		"about": "Wears the bands of the planet it was born over, storm and all. No two giants have the same bream."},
	"squid": {"name": "Lantern squid", "water": "gas", "rank": 1, "kg": [3.0, 12.0], "cm": 110, "price": 280, "pull": 0.52, "runs": 5.5, "stam": 21.6, "dart": 0.9, "speed": 40.0, "shoal": 2,
		"about": "Flies backwards and flashes at whatever follows it. Calls to its own kind in light."},
	"marlin": {"name": "Jet marlin", "water": "gas", "rank": 2, "kg": [40.0, 130.0], "cm": 310, "price": 1100, "pull": 0.88, "runs": 3.4, "stam": 36.7, "dart": 1.0, "speed": 86.0, "shoal": 1,
		"about": "The fastest thing in the clouds that nobody built. Pilots have been overtaken by one and not reported it."},
	"cock": {"name": "The Weathercock", "water": "gas", "rank": 3, "kg": [420.0, 610.0], "cm": 480, "price": 15500, "pull": 1.0, "runs": 3.4, "stam": 90.0, "dart": 0.9, "speed": 32.0, "shoal": 1,
		"about": "It turns to face a storm before the instruments do. Gas miners go home when it shows its fins."},
	"carp": {"name": "Cinder carp", "water": "hot", "rank": 0, "kg": [2.0, 7.0], "cm": 66, "price": 100, "pull": 0.42, "runs": 8.0, "stam": 14.9, "dart": 0.3, "speed": 26.0, "shoal": 3, "tank": true,
		"about": "Its crust cracks when it bends and the fire shows. Handle with gloves, or on a plate."},
	"crab": {"name": "Slag crab", "water": "hot", "rank": 1, "kg": [4.0, 15.0], "cm": 74, "price": 310, "pull": 0.62, "runs": 7.0, "stam": 21.6, "dart": 0.2, "speed": 14.0, "shoal": 2,
		"about": "It does not bite the lure so much as arrest it. Will not let go, which is how you catch one."},
	"gurnard": {"name": "Kiln gurnard", "water": "hot", "rank": 2, "kg": [9.0, 32.0], "cm": 140, "price": 900, "pull": 0.74, "runs": 4.4, "stam": 33.4, "dart": 0.9, "speed": 48.0, "shoal": 1,
		"about": "Keeps its wings shut near the ground. Opened, they are the only green thing for a million miles."},
	"furnace": {"name": "Old Furnace", "water": "hot", "rank": 3, "kg": [980.0, 1400.0], "cm": 560, "price": 16000, "pull": 1.05, "runs": 4.4, "stam": 93.4, "dart": 0.5, "speed": 22.0, "shoal": 1,
		"about": "A catfish the size of a freighter's boiler, and hotter. It has eaten at least one freighter's boiler."},
	"silkfin": {"name": "Silkfin", "water": "veil", "rank": 0, "kg": [0.6, 2.4], "cm": 48, "price": 130, "pull": 0.32, "runs": 7.0, "stam": 13.3, "dart": 0.6, "speed": 24.0, "shoal": 3, "tank": true,
		"about": "Mostly fin. Two males will spread their tails at each other for an hour and then leave, both sure they won."},
	"jelly": {"name": "Bell drifter", "water": "veil", "rank": 1, "kg": [1.0, 6.0], "cm": 60, "price": 260, "pull": 0.40, "runs": 9.0, "stam": 20.0, "dart": 0.1, "speed": 10.0, "shoal": 3,
		"about": "It has no idea it has been caught. The Thessil say it has no idea it was ever free."},
	"eel": {"name": "Choir eel", "water": "veil", "rank": 2, "kg": [8.0, 26.0], "cm": 260, "price": 980, "pull": 0.72, "runs": 4.0, "stam": 33.4, "dart": 1.0, "speed": 44.0, "shoal": 1,
		"about": "Lights its spots in the order of a tune. The Oruun know the tune, and will not say where they heard it first."},
	"bride": {"name": "The Bride", "water": "veil", "rank": 3, "kg": [210.0, 300.0], "cm": 450, "price": 18000, "pull": 0.92, "runs": 3.6, "stam": 86.7, "dart": 1.0, "speed": 30.0, "shoal": 1,
		"about": "Nobody has seen all of her train. It is thought lucky to meet her and unlucky to say so."},
	"biter": {"name": "Rivet biter", "water": "wreck", "rank": 0, "kg": [1.0, 5.0], "cm": 45, "price": 85, "pull": 0.46, "runs": 6.5, "stam": 13.3, "dart": 0.5, "speed": 42.0, "shoal": 4, "tank": true,
		"about": "Eats hull plate and grows it down its back. A shoal can strip a shuttle in a week."},
	"gar": {"name": "Cable gar", "water": "wreck", "rank": 1, "kg": [3.0, 11.0], "cm": 170, "price": 270, "pull": 0.56, "runs": 5.5, "stam": 21.6, "dart": 0.7, "speed": 50.0, "shoal": 2,
		"about": "Lies along the wiring of a dead ship and looks exactly like more of it. Electricians hate them."},
	"lamper": {"name": "Lamplighter", "water": "wreck", "rank": 2, "kg": [16.0, 58.0], "cm": 120, "price": 880, "pull": 0.80, "runs": 5.0, "stam": 33.4, "dart": 0.4, "speed": 22.0, "shoal": 1,
		"about": "Hangs its green light in a dark cargo bay and waits. Salvagers have waved at it."},
	"master": {"name": "The Harbourmaster", "water": "wreck", "rank": 3, "kg": [1100.0, 1700.0], "cm": 520, "price": 17000, "pull": 1.05, "runs": 4.2, "stam": 93.4, "dart": 0.5, "speed": 20.0, "shoal": 1,
		"about": "Its lamp is the exact green of a clear berth. Three captains have lined up to dock with it."},
}
const RANKS := ["Common", "Uncommon", "Rare", "Legend"]
const RANK_COL := ["#c8d4dc", "#6fd0ff", "#c79aff", "#ffcf4a"]
const ODDS := [0.58, 0.29, 0.13]          # of a shoal's kinds, with the plain spoon
const ODDS_LURE := [0.40, 0.36, 0.24]     # and with the lure that water likes

const LURES := {
	"spoon": {"name": "Steel spoon", "price": 0, "col": "#e8f4ff", "about": "Every fish has seen one. Some still fall for it."},
	"ice": {"name": "Hoarfrost jig", "price": 1200, "water": "ice", "col": "#7ff3ff", "about": "Rings like cracking ice. Rarer fish come to it in ringwater."},
	"spark": {"name": "Spark fly", "price": 1800, "water": "gas", "col": "#ffc04a", "about": "Crackles like a small storm. For the cloudtops."},
	"ember": {"name": "Ember plug", "price": 1800, "water": "hot", "col": "#ff8a3a", "about": "Kept lit by a pinch of furnace core. For emberwater."},
	"bloom": {"name": "Night bloom", "price": 2400, "water": "veil", "col": "#c98cff", "about": "Folded from Thessil petals. For the Veil."},
	"lamp": {"name": "Dock lamp", "price": 1500, "water": "wreck", "col": "#6dffa0", "about": "Off a berth nobody uses. For dead ships."},
}
## Lines: hold is how much it takes before it parts.
const LINES := [
	{"name": "Tether line", "price": 0, "hold": 1.0, "reach": 260.0, "about": "What came with the winch."},
	{"name": "Spun carbon", "price": 4500, "hold": 1.35, "reach": 330.0, "about": "Holds a pike. Reaches further."},
	{"name": "Leviathan gut", "price": 22000, "hold": 1.8, "reach": 400.0, "about": "The only line that has ever held a legend for long."},
]
const BOXES := [
	{"name": "Cool box", "price": 0, "room": 12}, {"name": "Ice locker", "price": 3500, "room": 24}, {"name": "Fish hold", "price": 14000, "room": 48},
]
