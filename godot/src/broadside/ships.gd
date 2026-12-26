extends RefCounted
## Broadside's twelve ships, three of each size. A fleet is one of every size,
## and all twelve lie on the table before a match, so they are soon known by
## heart. A ship is worth the same as any other in a fight; what sets it apart is
## one special move, once a match (rules.gd move()), most of them about the cards.
##
## Change what a ship does and run godot/tools/broadside_sim.gd: a fleet with it
## should win about half its matches.

const ORDER := ["S", "M", "L", "XL"]
const SIZES := {"S": "Small", "M": "Medium", "L": "Large", "XL": "Capital"}

## id: `short` is what its move is called, `text` what it does, `icon` its picture
## (ui_style.gd icon()). `when` it can be made: "early" while cards are still laid,
## "open" once the first cards lie there, "last" once all of them do, "" any time.
## `aim`, what you point at: "mine" or "foe" (a ship), "board" (an open card).
const CARDS := {
	"mistral": {"name": "Mistral", "model": "vx_ship_mistral", "brand": "Halcyon Coachworks", "cls": "S", "role": "Racer",
		"short": "Slip away", "icon": "dash", "when": "open", "aim": "mine", "text": "It trades places with another ship of yours, cards and all.",
		"words": "A folded fan on each shoulder. Both spread wide, mostly for the photographs."},
	"flint": {"name": "Flint", "model": "vx_ship_flint", "brand": "Umbra Works", "cls": "S", "role": "Stealth bomber",
		"short": "Bomb run", "icon": "missile", "when": "open", "aim": "", "text": "Blows up the open card opposite. A random card takes its place.",
		"words": "One heavy gun, one bomb bay and a quiet way home."},
	"pirate.flenser": {"name": "Flenser", "model": "vx_pirate_flenser", "brand": "Pirates", "cls": "S", "role": "Pirate cutter",
		"short": "Steal", "icon": "hand", "when": "open", "aim": "", "text": "Its open card and the one opposite change hands.",
		"words": "It takes the cargo off in strips."},
	"pirate.grapnel": {"name": "Grapnel", "model": "vx_pirate_grapnel", "brand": "Pirates", "cls": "M", "role": "Pirate boarder",
		"short": "Hook", "icon": "salvage", "when": "open", "aim": "foe", "text": "Drags another ship of theirs in front of it, cards and all.",
		"words": "Four hooks, and no brakes to speak of."},
	"hunter.headsman": {"name": "Headsman", "model": "vx_hunter_headsman", "brand": "The guild", "cls": "M", "role": "Bounty hunter",
		"short": "Hunt", "icon": "combat", "when": "last", "aim": "", "text": "You see all their face-down cards.",
		"words": "It has your picture on the wall."},
	"aurelia": {"name": "Aurelia", "model": "vx_ship_aurelia", "brand": "Halcyon Coachworks", "cls": "M", "role": "Explorer",
		"short": "Trade", "icon": "roll", "when": "open", "aim": "board", "text": "Its open card changes places with one of the three on the table.",
		"words": "A lit glass bell, and four long ribbons that taste the space behind it."},
	"culverin": {"name": "Culverin", "model": "vx_ship_culverin", "brand": "WarTech Arms", "cls": "L", "role": "Siege ship",
		"short": "Big gun", "icon": "burst", "when": "", "aim": "", "text": "This round it hits once more if it wins, and nobody can fold against it.",
		"words": "One coil gun as long as the hull, and a ship hung on it wherever it would fit."},
	"pirate.gallowglass": {"name": "Gallowglass", "model": "vx_pirate_gallowglass", "brand": "Pirates", "cls": "L", "role": "Pirate flagship",
		"short": "Smuggle", "icon": "crate", "when": "early", "aim": "", "text": "You draw two extra cards.",
		"words": "Its captain has never once been introduced."},
	"vharr.cradle": {"name": "Cradle", "model": "vx_vharr_cradle", "brand": "Vharr Swarm", "cls": "L", "role": "Swarm carrier",
		"short": "Hatch", "icon": "mine", "when": "open", "aim": "", "text": "Two more cards come to it, face up. Its best two count.",
		"words": "It hatches as it flies."},
	"worldbreaker": {"name": "Worldbreaker", "model": "vx_ship_worldbreaker", "brand": "Optimus Heavy Industries", "cls": "XL", "role": "Formation breaker",
		"short": "Smash", "icon": "fist", "when": "open", "aim": "board", "text": "Destroys one of the three open cards. A new one takes its place.",
		"words": "Too large for any dock. It waits outside, and so does everybody else."},
	"titan.vharr": {"name": "Vharr Titan", "model": "vx_titan_vharr", "brand": "Vharr Swarm", "cls": "XL", "role": "Titan",
		"short": "Devour", "icon": "backroom", "when": "", "aim": "", "text": "Its hand counts one kind better this round: a pair as two pairs.",
		"words": "It was a moon's worth of hunger once."},
	"claymore": {"name": "Claymore", "model": "vx_ship_claymore", "brand": "WarTech Arms", "cls": "XL", "role": "Battleship",
		"short": "Broadside", "icon": "fleet", "when": "", "aim": "", "text": "If it wins this round, it also hits the ships beside its target.",
		"words": "A long blade, two great guns, and a bridge where the hand would go."},
}

static func card(id: String) -> Dictionary:
	return CARDS[id].merged({"id": id})

static func has(id: String) -> bool:
	return CARDS.has(id)

static func ids() -> Array:
	return CARDS.keys()

## The three ships of a size.
static func of(cls: String) -> Array:
	return ids().filter(func(id): return CARDS[id].cls == cls)
