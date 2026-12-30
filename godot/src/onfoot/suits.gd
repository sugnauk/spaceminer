extends RefCounted
## Modular space suits (v0.35): helmet, torso and legs pieces you mix and
## match across sets, plus backpacks. Static catalogue and stats; what you
## own and wear lives in personal.gd (look/owned) and loadout.gd.
##
## Classes: 0 light, 1 medium, 2 heavy. Each class has three tiers, and
## each tier at least two sets (SETS). Your TORSO's class is
## your suit class, which sets the backpacks you can wear (a pack's class
## can't be above the torso's). The backpack sets how many guns you carry
## (gun overhaul): one big gun and a sidearm, or two big guns and a sidearm
## with a weapon-mount pack (PACKS guns: 2).
## Every piece adds armour (damage cut), health and inventory slots, and
## heavier pieces slow you down: speed is set by the weight of all pieces.
## Helmets add the recharging shield.
##
## Piece keys are the set key in each slot (look.helmet = "marine" is the
## Marine helmet), so models are vx_chr_helmet_<set>, vx_chr_torso_<set>,
## vx_chr_legs_<set>_<pose> and vx_chr_pack_<pack> (art/voxel/pipeline/
## suits.py builds them; keep SETS in step with it).

const CLASS_NAMES := ["Light", "Medium", "Heavy"]
const CLASS_COL := ["#7fd8ff", "#f6e3a6", "#ff8a96"]
const TIER_NAMES := ["", "Mk I", "Mk II", "Mk III"]
const SLOTS := ["helmet", "torso", "legs"]

## Per class, per slot (helmet, torso, legs): health, damage cut, pockets
## (inventory slots), price before the tier multiplier.
const HP := [[5.0, 12.0, 6.0], [10.0, 26.0, 14.0], [16.0, 44.0, 24.0]]
const CUT := [[0.02, 0.05, 0.03], [0.04, 0.10, 0.06], [0.06, 0.16, 0.10]]
const POCKETS := [[0, 4, 2], [0, 6, 3], [0, 8, 4]]
const PRICE := [[250.0, 500.0, 350.0], [600.0, 1400.0, 900.0], [1200.0, 3000.0, 1900.0]]
const SHIELD := [15.0, 30.0, 45.0]
const TIER_MULT := [1.0, 1.0, 1.25, 1.5]
const RELIC_MULT := 1.75          # what only a boss or a giant gives: as far past Epic as a Relic gun is (personal.gd RARITY_MULT)
const TIER_PRICE := [1.0, 1.0, 2.4, 5.5]
## Speed: each piece weighs class x its slot's share; 1.06 at none,
## about 0.93 in a full medium suit, 0.80 in a full heavy one.
const WEIGHT := {"helmet": 0.3, "torso": 1.0, "legs": 0.7, "pack": 0.3}
const SPEED_BASE := 1.06
const SPEED_PER := 0.065
## The flight suit's own pockets when no armour is worn on torso / legs.
const BASE_POCKETS := 4

## Sets: key -> {name, maker, cat (CATS), cls, tier, desc}. made: only ever
## crafted, from a giant's parts (tools/content.py CRAFT_HIDES), never sold or found.
## boss: only ever off a named boss (its row in bosses.gd TABLE names the set).
## region: the only space whose shops sell it (shop_items.gd region()).
const SETS := {
	"shade": {"name": "Shade", "maker": "Umbra", "cat": "stealth", "cls": 0, "tier": 3, "desc": "Black on black: a deep hood, lapped cloth and one faint violet light."},
	"revenant": {"name": "Revenant", "maker": "Umbra", "cat": "stealth", "cls": 1, "tier": 3, "desc": "Bone plate under a ragged shroud, a skull on each shoulder."},
	"nightblade": {"name": "Nightblade", "maker": "Umbra", "cat": "stealth", "cls": 0, "tier": 2, "desc": "Crescents front and shoulders, a full moon behind."},
	"mantis": {"name": "Mantis", "maker": "Vharr", "cat": "stealth", "cls": 1, "tier": 3, "desc": "Toothed scythes, a ringed belly and wings half open."},
	"nightjar": {"name": "Lurker", "maker": "Corvane", "cat": "stealth", "cls": 0, "tier": 2, "desc": "Night trooper: four dim lenses and a cape of torn camouflage."},
	"mirage": {"name": "Mirage", "maker": "Helix", "cat": "stealth", "cls": 1, "tier": 3, "desc": "Mirror plate caught coming apart, its splinters still in the air."},
	"corvid": {"name": "Corvid", "maker": "Corvane", "cat": "stealth", "cls": 0, "tier": 2, "desc": "Plague raven: bone skulls, oily feathers and a belt of vials."},
	"foxfire": {"name": "Foxfire", "maker": "Umbra", "cat": "stealth", "cls": 0, "tier": 3, "desc": "Shrine fox with three tails, prayer beads and cold flames."},
	"static": {"name": "Static", "maker": "Helix", "cat": "stealth", "cls": 0, "tier": 3, "desc": "Signal thief: a dead screen in a hood, wired to a jammer."},
	"cobra": {"name": "Cobra", "maker": "Optimus", "cat": "stealth", "cls": 1, "tier": 2, "desc": "Snake king's gold collar, a cobra reared on each shoulder."},
	"mako": {"name": "Tiburon", "maker": "WarTech", "cat": "stealth", "cls": 1, "tier": 2, "desc": "Combat diver: ribbed black rubber, an air set and one wide mask."},
	"widow": {"name": "Widow", "maker": "Vharr", "cat": "stealth", "cls": 1, "tier": 3, "desc": "Black plate, a red hourglass and eight folded legs."},
	"ronin": {"name": "Ronin", "maker": "Umbra", "cat": "stealth", "cls": 1, "tier": 3, "desc": "Black lacquer laced in red under a wide iron war hat."},
	"shinobi": {"name": "Shinobi", "maker": "Umbra", "cat": "stealth", "cls": 0, "tier": 2, "desc": "Wrapped head to toe, a straight sword down the spine."},
	"blackout": {"name": "Blackout", "maker": "Corvane", "cat": "stealth", "cls": 1, "tier": 2, "desc": "Night raid kit: goggles, plate carrier and pouches."},
	"longwatch": {"name": "Longwatch", "maker": "Corvane", "cat": "stealth", "cls": 0, "tier": 3, "desc": "A sniper's cloak of rags with one amber scope."},
	"breacher": {"name": "Breacher", "maker": "WarTech", "cat": "stealth", "cls": 2, "tier": 2, "desc": "First through the door: matt slabs, a gas mask and charges."},
	"vesper": {"name": "Duskcoat", "maker": "Halcyon", "cat": "stealth", "cls": 0, "tier": 3, "desc": "A duellist's long black coat, plated sleeves and a blank mask."},
	"tiburon": {"name": "Mako", "maker": "WarTech", "cat": "stealth", "cls": 2, "tier": 3, "desc": "Great white: open jaws round the visor and broad fins."},
	"dockhand": {"name": "Drifter", "maker": "Optimus", "cat": "explorer", "cls": 0, "tier": 1, "desc": "Flight jacket, half a breastplate and a mirrored visor."},
	"wisp": {"name": "Wisp", "maker": "Helix", "cat": "explorer", "cls": 0, "tier": 2, "desc": "Sleek runner's suit with a glass dome."},
	"courier": {"name": "Courier", "maker": "Concord", "cat": "explorer", "cls": 0, "tier": 2, "desc": "Clean white courier suit with gold trim."},
	"kestrel": {"name": "Falconer", "maker": "Corvane", "cat": "explorer", "cls": 0, "tier": 3, "desc": "Ranger's suit with twin optics and a relay mast."},
	"scav": {"name": "Scav rig", "maker": "Rustbanner", "cat": "scavenger", "cls": 0, "tier": 1, "desc": "Hull panels off three ships, a welder's mask and a day's salvage on your back."},
	"scrapmail": {"name": "Scrapmail", "maker": "Rustbanner", "cat": "scavenger", "cls": 1, "tier": 1, "desc": "Rust-red plates riveted over mesh."},
	"slagplate": {"name": "Slagplate", "maker": "Rustbanner", "cat": "scavenger", "cls": 2, "tier": 1, "desc": "Furnace-scarred plate, riveted thick."},
	"brace": {"name": "Brace", "maker": "Atlas", "cat": "battle", "cls": 1, "tier": 1, "desc": "Industrial plate for rough work."},
	"marine": {"name": "Marine", "maker": "WarTech", "cat": "battle", "cls": 1, "tier": 2, "desc": "Boarding armour: an iron war mask with a burning T-visor."},
	"warden": {"name": "Warden", "maker": "Concord", "cat": "battle", "cls": 1, "tier": 2, "desc": "Security plate in ivory and teal."},
	"vector": {"name": "Vector", "maker": "Helix", "cat": "battle", "cls": 1, "tier": 3, "desc": "Finned assault suit with glowing seams."},
	"bulwark": {"name": "Bulwark", "maker": "Atlas", "cat": "battle", "cls": 2, "tier": 1, "desc": "Slab-sided heavy plate."},
	"bastion": {"name": "Siegebreaker", "maker": "WarTech", "cat": "battle", "cls": 2, "tier": 2, "desc": "Breaching armour with a power pack."},
	"aegis": {"name": "Aegis", "maker": "Concord", "cat": "battle", "cls": 2, "tier": 2, "desc": "Ceremonial heavy plate, gold-edged."},
	"colossus": {"name": "Colossus", "maker": "Optimus", "cat": "battle", "cls": 2, "tier": 3, "desc": "Walking bulkhead in iron and yellow."},
	"imp": {"name": "Imp", "maker": "Umbra", "cat": "beasts", "cls": 0, "tier": 2, "desc": "Smuggler's leathers with a grinning ember mask."},
	"stag": {"name": "Wild Hunt", "maker": "Corvane", "cat": "beasts", "cls": 0, "tier": 3, "desc": "Hunter's cape and pelts under a stag skull and antlers."},
	"ram": {"name": "Ramhead", "maker": "Rustbanner", "cat": "beasts", "cls": 1, "tier": 2, "desc": "Boarding mail with great curled horns and a fur ruff."},
	"oni": {"name": "Oni", "maker": "Umbra", "cat": "beasts", "cls": 1, "tier": 3, "desc": "Red lacquer demon mask, gold horns and a white mane."},
	"bull": {"name": "Minotaur", "maker": "Rustbanner", "cat": "beasts", "cls": 2, "tier": 3, "desc": "Bull-horned breaker's plate with a ring through the snout."},
	"dread": {"name": "Dread King", "maker": "Vharr", "cat": "beasts", "cls": 2, "tier": 3, "desc": "Black iron, a burning skull and a crown of six horns."},
	"talon": {"name": "Thornback", "maker": "Vharr", "cat": "beasts", "cls": 1, "tier": 3, "desc": "Spined Vharr hunting armour."},
	"carapace": {"name": "Hive carapace", "maker": "Vharr", "cat": "beasts", "cls": 2, "tier": 3, "desc": "Horned Vharr war shell."},
	"drover": {"name": "Wayfarer", "maker": "the frontier's own tailors", "region": "frontier", "cat": "explorer", "cls": 0, "tier": 3, "desc": "Oilskins, a dust mask and a hat worn to rags, for a long way from anywhere."},
	"praetor": {"name": "Praetor", "maker": "Concord", "region": "concord", "cat": "battle", "cls": 1, "tier": 3, "desc": "Midnight plate edged in ivory under a full cloak: a guard of honour who has been to war."},
	"warbrand": {"name": "Warbrand", "maker": "Rustbanner", "region": "rust", "cat": "scavenger", "cls": 2, "tier": 3, "desc": "Hull iron over hides and fur, a welded face and the clan's burnt flag down the back."},
	"broodsworn": {"name": "Broodsworn", "maker": "Vharr", "region": "vharr", "cat": "beasts", "cls": 1, "tier": 3, "desc": "Grown in a Vharr vat to fit a human, from the same black shell as their soldiers."},
	"corsair": {"name": "Corsair", "maker": "the free ports", "region": "traders", "cat": "stealth", "cls": 0, "tier": 3, "desc": "A gilt mask in a deep hood, mail of old coins and a silk cloak."},
	"hoplite": {"name": "Hoplite", "maker": "WarTech", "cat": "battle", "cls": 1, "tier": 2, "desc": "Old bronze, a tall red crest and a red cloak: how soldiers looked before there were ships."},
	"strategos": {"name": "Strategos", "maker": "WarTech", "boss": true, "cat": "battle", "cls": 2, "tier": 3, "desc": "A general's black bronze edged in old gold, a pale crest from ear to ear and a cloak that has been to every war."},
	"greatworm": {"name": "Great worm", "maker": "your own bench", "made": true, "cat": "beasts", "cls": 2, "tier": 3, "desc": "Shell off a Great worm, its teeth stood round your neck. Only ever made at a bench."},
	"hillback": {"name": "Hillback", "maker": "your own bench", "made": true, "cat": "beasts", "cls": 2, "tier": 3, "desc": "Shell stone with the grass still on it, and a Hillback's own horns. Only ever made at a bench."},
	"kraken": {"name": "Ice kraken", "maker": "your own bench", "made": true, "cat": "beasts", "cls": 1, "tier": 3, "desc": "Hide off an Ice kraken, a crown of the ice it lived under, and four of its arms down your back. Only ever made at a bench."},
	"stormray": {"name": "Storm ray", "maker": "your own bench", "made": true, "cat": "beasts", "cls": 0, "tier": 3, "desc": "A Storm ray's wings for a cloak, the lightning still in them. Only ever made at a bench."},
	"crab": {"name": "Volcano crab", "maker": "your own bench", "made": true, "cat": "beasts", "cls": 2, "tier": 3, "desc": "Living basalt, lit from inside, with the crab's own claw on your shoulder. Only ever made at a bench."},
	"stilt": {"name": "Stiltwalker", "maker": "your own bench", "made": true, "cat": "beasts", "cls": 1, "tier": 3, "desc": "Bark, root and leaf off a Stiltwalker. The leaves haven't noticed. Only ever made at a bench."},
	# (the Storm ray's again, in its cousins' colours: art/voxel/pipeline/ray_colours.py; "as": it fights like that one and shares its perk)
	"stoneray": {"name": "Stone stingray", "maker": "your own bench", "made": true, "as": "stormray", "cat": "beasts", "cls": 0, "tier": 3, "desc": "A Stone stingray's wings for a cloak, grey as the rock it lies under. Only ever made at a bench."},
	"eagleray": {"name": "Spotted eagle ray", "maker": "your own bench", "made": true, "as": "stormray", "cat": "beasts", "cls": 0, "tier": 3, "desc": "A Spotted eagle ray's wings for a cloak, near black with a pale edge. Only ever made at a bench."},
}
## Categories group the sets by look wherever you browse them (the armour shop,
## the armoury, the character screen). Stats come from class and tier alone.
const CATS := {"stealth": "Stealth", "explorer": "Explorer", "scavenger": "Scavenger", "battle": "Battle", "beasts": "Beasts and demons"}
## Every set, category by category.
const SET_ORDER := [
	"shade", "revenant", "nightblade", "mantis", "nightjar", "mirage", "corvid", "cobra", "foxfire", "mako", "static", "widow",
	"ronin", "shinobi", "blackout", "longwatch", "breacher", "vesper", "tiburon", "corsair",
	"dockhand", "wisp", "courier", "kestrel", "drover",
	"scav", "scrapmail", "slagplate", "warbrand",
	"brace", "marine", "warden", "vector", "bulwark", "bastion", "aegis", "colossus", "praetor", "hoplite", "strategos",
	"imp", "stag", "ram", "oni", "bull", "dread", "talon", "carapace", "broodsworn", "greatworm", "hillback", "kraken", "stormray", "stoneray", "eagleray", "crab", "stilt",
]

## Armour perks: every set has one, and no two sets of a class
## share one (but for the ones that are another set in other colours, "as"), so each is its own thing to wear. Your TORSO carries it: the
## helmet and legs are free to match or not. key -> {name, text, the stats
## it changes}. personal.perk(stat) reads them.
const PERKS := {
	"reload": {"name": "Quick hands", "text": "reload 10% faster", "reload": 0.10},
	"steady": {"name": "Steady aim", "text": "shots spread 10% less", "spread": 0.10},
	"mags": {"name": "Big magazines", "text": "magazines hold 10% more", "mag": 0.10},
	"nades": {"name": "Grenadier", "text": "carry one more frag grenade", "nades": 1.0},
	"bots": {"name": "Bot breaker", "text": "10% more damage to drones and turrets", "bots": 0.10},
	"fleet": {"name": "Fleet foot", "text": "move 5% faster", "spd": 0.05},
	"lungs": {"name": "Deep lungs", "text": "20% more stamina", "stam": 0.20},
	"wind": {"name": "Second wind", "text": "stamina returns 20% faster", "stam_rate": 0.20},
	"shield": {"name": "Big shield", "text": "shield 20% stronger", "shield": 0.20},
	"quick": {"name": "Quick shield", "text": "shield recharges 1 second sooner", "shield_wait": 1.0},
	"tough": {"name": "Tough", "text": "10% more health", "hp": 0.10},
	"last": {"name": "Last stand", "text": "15% less damage when under a third of your health", "last": 0.15},
	"padding": {"name": "Blast padding", "text": "25% less damage from explosions", "blast": 0.25},
	"medic": {"name": "Field medic", "text": "health shots heal 20% more", "heal": 0.20},
	"pockets": {"name": "Deep pockets", "text": "3 more slots", "slots": 3.0},
	"scav": {"name": "Scavenger", "text": "10% more credits from bodies and crates", "loot": 0.10},
	# the regional sets': half of each of two
	"trail": {"name": "Trail hardened", "text": "10% more stamina and shots spread 5% less", "stam": 0.10, "spread": 0.05},
	"honour": {"name": "Guard of honour", "text": "shield 10% stronger, back half a second sooner", "shield": 0.10, "shield_wait": 0.5},
	"forge": {"name": "Forge born", "text": "5% more health, 12% less damage from explosions", "hp": 0.05, "blast": 0.12},
	"graft": {"name": "Living shell", "text": "5% more health and stamina returns 10% faster", "hp": 0.05, "stam_rate": 0.10},
	"fortune": {"name": "Golden hands", "text": "reload 5% faster, 5% more credits from bodies and crates", "reload": 0.05, "loot": 0.05},
	"wall": {"name": "Shield wall", "text": "shield 5% stronger, 12% less damage from explosions", "shield": 0.05, "blast": 0.12},
	"general": {"name": "Old campaigner", "text": "shots spread 5% less, 8% less damage when under a third of your health", "spread": 0.05, "last": 0.08},
	# and the giants'
	"hill": {"name": "Old as hills", "text": "5% more health and health shots heal 10% more", "hp": 0.05, "heal": 0.10},
	"deep": {"name": "Cold blooded", "text": "10% more stamina and shield 10% stronger", "stam": 0.10, "shield": 0.10},
	"storm": {"name": "Storm charged", "text": "move 3% faster and shield recharges half a second sooner", "spd": 0.03, "shield_wait": 0.5},
	"furnace": {"name": "Furnace heart", "text": "12% less damage from explosions, 8% less when under a third of your health", "blast": 0.12, "last": 0.08},
	"rooted": {"name": "Rooted", "text": "shots spread 5% less and reload 5% faster", "spread": 0.05, "reload": 0.05},
}
## Set -> its perk.
const SET_PERK := {
	"vesper": "reload", "longwatch": "steady", "nightjar": "mags", "imp": "nades", "static": "bots", "wisp": "fleet", "stag": "lungs", "shinobi": "wind",
	"kestrel": "shield", "foxfire": "quick", "dockhand": "tough", "shade": "last", "nightblade": "padding", "corvid": "medic", "courier": "pockets", "scav": "scav",
	"blackout": "reload", "vector": "steady", "marine": "mags", "cobra": "nades", "brace": "bots", "talon": "fleet", "mako": "lungs", "mantis": "wind",
	"mirage": "shield", "warden": "quick", "ram": "tough", "revenant": "last", "oni": "padding", "widow": "medic", "ronin": "pockets", "scrapmail": "scav",
	"bastion": "reload", "colossus": "mags", "breacher": "nades", "bull": "lungs", "aegis": "shield", "carapace": "tough", "dread": "last", "bulwark": "padding",
	"tiburon": "wind", "slagplate": "scav", "greatworm": "fleet",
	"drover": "trail", "praetor": "honour", "warbrand": "forge", "broodsworn": "graft", "corsair": "fortune", "hoplite": "wall", "strategos": "general",
	"hillback": "hill", "kraken": "deep", "stormray": "storm", "stoneray": "storm", "eagleray": "storm", "crab": "furnace", "stilt": "rooted",
}
const MK_MAX := 3

## The one region that sells a set, or "" (anywhere).
static func region_of(key: String) -> String:
	return str(SETS.get(key, {}).get("region", ""))

## Backpacks: key -> {name, cls, slots, price, guns}. guns: big guns you
## can carry slung on your back (2 for a pack with a weapon mount). The ones
## named <style>_<size> come in a style per kind of armour (CATS); a style is
## only a look, the size sets the slots, guns, price and weight.
const PACKS := {
	"satchel": {"name": "Runner satchel", "cls": 0, "slots": 6, "price": 400.0, "guns": 1},
	"harness": {"name": "Gunrunner harness", "cls": 0, "slots": 3, "price": 900.0, "guns": 2},
	"sling": {"name": "Courier sling", "cls": 0, "slots": 8, "price": 1100.0, "guns": 1},
	"fieldpack": {"name": "Field pack", "cls": 1, "slots": 10, "price": 1800.0, "guns": 2},
	"mule": {"name": "Mule frame", "cls": 2, "slots": 16, "price": 4200.0, "guns": 2},
	"stealth_s": {"name": "Shadow pack S", "cls": 0, "slots": 6, "price": 400.0, "guns": 1},
	"stealth_m": {"name": "Shadow pack M", "cls": 1, "slots": 10, "price": 1800.0, "guns": 2},
	"stealth_l": {"name": "Shadow pack L", "cls": 2, "slots": 16, "price": 4200.0, "guns": 2},
	"explorer_s": {"name": "Trail pack S", "cls": 0, "slots": 6, "price": 400.0, "guns": 1},
	"explorer_m": {"name": "Trail pack M", "cls": 1, "slots": 10, "price": 1800.0, "guns": 2},
	"explorer_l": {"name": "Trail pack L", "cls": 2, "slots": 16, "price": 4200.0, "guns": 2},
	"scavenger_s": {"name": "Salvage pack S", "cls": 0, "slots": 6, "price": 400.0, "guns": 1},
	"scavenger_m": {"name": "Salvage pack M", "cls": 1, "slots": 10, "price": 1800.0, "guns": 2},
	"scavenger_l": {"name": "Salvage pack L", "cls": 2, "slots": 16, "price": 4200.0, "guns": 2},
	"battle_s": {"name": "Assault pack S", "cls": 0, "slots": 6, "price": 400.0, "guns": 1},
	"battle_m": {"name": "Assault pack M", "cls": 1, "slots": 10, "price": 1800.0, "guns": 2},
	"battle_l": {"name": "Assault pack L", "cls": 2, "slots": 16, "price": 4200.0, "guns": 2},
	"beast_s": {"name": "Ribcage pack S", "cls": 0, "slots": 6, "price": 400.0, "guns": 1},
	"beast_m": {"name": "Ribcage pack M", "cls": 1, "slots": 10, "price": 1800.0, "guns": 2},
	"beast_l": {"name": "Ribcage pack L", "cls": 2, "slots": 16, "price": 4200.0, "guns": 2},
}
const PACK_ORDER := ["satchel", "harness", "sling", "fieldpack", "mule",
	"stealth_s", "stealth_m", "stealth_l", "explorer_s", "explorer_m", "explorer_l", "scavenger_s", "scavenger_m", "scavenger_l",
	"battle_s", "battle_m", "battle_l", "beast_s", "beast_m", "beast_l"]

## Older armour (before v0.35) keeps working as torso / helmet pieces with
## a class: key -> class.
const LEGACY_TORSO := {"light": 0, "medium": 1, "heavy": 2, "stealth": 0}
const LEGACY_HELMET := {"visor": 0, "dome": 0, "combat": 1, "bounty": 1, "relic": 2}

## Who wears what on the ground (loot drops): foe kind -> sets by tier band.
const FOE_SETS := {
	"bandit": ["scav", "dockhand", "scrapmail", "slagplate", "imp"],
	"rust": ["scav", "scrapmail", "slagplate", "brace", "ram", "bull"],
	"guard": ["warden", "marine", "bastion", "aegis", "courier"],
	"husk": [],
	"wrecker": ["scav", "scrapmail", "slagplate", "ram"],
}

static func is_set(key: String) -> bool:
	return SETS.has(key)

static func is_pack(key: String) -> bool:
	return PACKS.has(key)

## A piece's category ("" for packs, clothes and older loose armour).
static func cat_of(key: String) -> String:
	return str(SETS[key].cat) if SETS.has(key) else ""

static func sets_in(cat: String) -> Array:
	return SET_ORDER.filter(func(k): return cat_of(k) == cat)

static func slot_index(slot: String) -> int:
	return SLOTS.find(slot)

## A suit piece's stats: {name, cls, tier, hp, cut, pockets, shield, price}.
## {} for keys that aren't suit pieces. mk: the piece as upgraded to that Mk
## (0: as sold). Any set can be raised to Mk III (personal.upgrade()).
static func piece(slot: String, key: String, mk := 0) -> Dictionary:
	if slot == "pack":
		if not PACKS.has(key):
			return {}
		var pk: Dictionary = PACKS[key]
		return {"name": str(pk.name), "cls": int(pk.cls), "tier": 1, "hp": 0.0, "cut": 0.0, "pockets": int(pk.slots), "shield": 0.0,
			"price": float(pk.price), "set": "", "slot": "pack"}
	if not SETS.has(key):
		return {}
	var si := slot_index(slot)
	if si < 0:
		return {}
	var s: Dictionary = SETS[key]
	var c := int(s.cls)
	var t := clampi(maxi(int(s.tier), mk), 1, MK_MAX)
	var mult: float = RELIC_MULT if relic(key) else float(TIER_MULT[t])
	var noun: String = {"helmet": "helmet", "torso": "core", "legs": "legs"}[slot]
	return {"name": "%s %s %s" % [str(s.name), noun, TIER_NAMES[t]], "cls": c, "tier": t,
		"hp": float(HP[c][si]) * mult, "cut": float(CUT[c][si]) * mult,
		"pockets": int(POCKETS[c][si]) + (t - 1) * (1 if si > 0 else 0),
		"shield": (float(SHIELD[c]) * mult) if slot == "helmet" else 0.0,
		"price": round(float(PRICE[c][si]) * float(TIER_PRICE[t]) / 10.0) * 10.0, "set": key, "slot": slot}

## Is a set Relic: never sold, only won or made (bosses.gd earned())?
static func relic(key: String) -> bool:
	return preload("res://src/onfoot/bosses.gd").earned(key)

## Price of a whole set (helmet, core and legs), 10% off as a bundle.
static func set_price(key: String) -> float:
	var t := 0.0
	for sl in SLOTS:
		t += float(piece(sl, key).price)
	return round(t * 0.9 / 10.0) * 10.0

## What hangs from a torso piece (armour or clothes) and is a model of its own,
## vx_chr_<part>_<key>, so it can move by itself: suits.py hanging().
const HANGING := {"kraken": ["cape"], "stormray": ["cape"], "stoneray": ["cape"], "eagleray": ["cape"], "stilt": ["cape"], "drover": ["tails"], "praetor": ["cape"], "warbrand": ["cape"], "broodsworn": ["cape"], "corsair": ["cape"], "hoplite": ["cape"], "strategos": ["cape"], "courier": ["tails"], "shade": ["cape"], "nightblade": ["tails"], "revenant": ["cape"], "corvid": ["cape"], "foxfire": ["tails"], "longwatch": ["cape"], "vesper": ["tails"], "kestrel": ["cape"], "imp": ["tails"], "stag": ["cape"], "warden": ["cape"], "talon": ["tails"], "oni": ["cape"], "aegis": ["cape"], "carapace": ["cape"], "dread": ["cape"], "stealth": ["tails"], "coat": ["tails"], "blazer": ["tails"]}

## Draw a torso piece and whatever hangs from it. The hanging parts carry the
## torso as an invisible stand-in, so they go over it from every side.
static func put_torso(v, key: String, p: Vector2, face: float, col: Color, lift: float, order: float):
	v.put("vx_chr_torso_" + key, p, face, 1.0, col, lift, order)
	for part in HANGING.get(key, []):
		v.put("vx_chr_%s_%s" % [part, key], p, face, 1.0, col, lift, order + 0.0001)

## A set's perk ({} when it has none) and its line: "Quick hands: reload 10% faster".
static func perk_of(key: String) -> Dictionary:
	return PERKS.get(str(SET_PERK.get(key, "")), {})

static func perk_text(key: String) -> String:
	var k := perk_of(key)
	return "" if k.is_empty() else "%s: %s" % [str(k.name), str(k.text)]

## What wearing all of a set wakes (arc_pairs.gd, powers.gd), " Whole set: ..." or "".
static func whole_text(key: String) -> String:
	var w: String = preload("res://src/onfoot/arc_pairs.gd").text(key)      # (the Great worm's says its burrow too)
	if w == "":
		w = preload("res://src/onfoot/powers.gd").text(key)
	return "" if w == "" else " " + w

## The same in a few words: "energy blade and shield".
static func whole_title(key: String) -> String:
	return preload("res://src/onfoot/powers.gd").title(key) if not preload("res://src/onfoot/arc_pairs.gd").PAIRS.has(key) else preload("res://src/onfoot/arc_pairs.gd").title(key)

## One-line stats for a piece: "Medium · +26 health · 10% armour · 6 slots".
static func piece_text(slot: String, key: String, mk := 0) -> String:
	var p := piece(slot, key, mk)
	if p.is_empty():
		return ""
	var parts: Array = [CLASS_NAMES[int(p.cls)]]
	if float(p.hp) > 0.0:
		parts.append("+%d health" % int(round(float(p.hp))))
	if float(p.cut) > 0.0:
		parts.append("%d%% armour" % int(round(float(p.cut) * 100.0)))
	if float(p.shield) > 0.0:
		parts.append("shield %d" % int(p.shield))
	if int(p.pockets) > 0:
		parts.append("+%d slots" % int(p.pockets))
	if slot == "pack":
		var ng := int(PACKS[key].get("guns", 1))
		parts.append("%d big gun%s + sidearm" % [ng, "" if ng == 1 else "s"])
	return " · ".join(parts)

## Sets a foe kind might wear at a mission tier (empty for husks).
static func foe_sets(foe: String, tier: int) -> Array:
	var pool: Array = FOE_SETS.get(foe, [])
	var out: Array = []
	for k in pool:
		if int(SETS[k].tier) <= clampi(1 + tier / 2, 1, 3):
			out.append(k)
	return out
