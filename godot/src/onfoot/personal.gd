extends RefCounted
## Your character (v0.23): looks, clothes and armour, personal weapons,
## health shots and food. Drawn as layers (body, head, hair, helmet, torso)
## that share one pivot, each with its own colour slot, so everything can be
## customised. Clothes, armour, helmets and weapons are bought on the upper
## floor of the high street; you change your look at a wardrobe mirror (the
## clothes shop and your hangar). Armour and helmets matter on foot: armour
## adds health and cuts damage, a helmet adds a recharging shield.
##
## State: S.char (store).

const Suits := preload("res://src/onfoot/suits.gd")
const Sprig := preload("res://src/onfoot/sprig.gd")
const GunMods := preload("res://src/onfoot/gun_mods.gd")
const GunFeel := preload("res://src/onfoot/gun_feel.gd")
const Acts := preload("res://src/onfoot/acts.gd")
const Cloth := preload("res://src/onfoot/cloth.gd")
const Carry := preload("res://src/onfoot/carry.gd")
const Rig := preload("res://src/onfoot/rig.gd")
const Tumble := preload("res://src/onfoot/tumble.gd")

var g
var store_key := "char"

## Colour slots used by the interior scenes for the character layers.
const SLOT_SUIT := 57
const SLOT_SKIN := 58
const SLOT_HAIR := 59
const SLOT_HELMET := 60
const SLOT_TORSO := 61

const SKINS := ["#f1d3b8", "#e0b48e", "#c98e62", "#9a6440", "#6e4428", "#4a2c1a", "#b7c9a8", "#a8b8d8", "#f8e4d4", "#eac0a0", "#d49a70", "#b57a50", "#7a5236", "#2e1c14", "#9ac0a0", "#c8a8d8", "#d88a78", "#9aa4ac", "#e8d47a", "#5a7a8a"]
const COLOURS := ["#e0631c", "#c8303a", "#d9a522", "#1fa89a", "#3a8fd8", "#8a4ad0", "#7cba2a", "#d03a8a",
	"#e8e8e8", "#3b4049", "#16191f", "#b5653a", "#5d6236", "#2ab8d0"]
const HAIR_COLOURS := ["#1a1410", "#3a2416", "#6a4220", "#b07a3a", "#e0c070", "#d8d8d8", "#a8301c", "#3a8fd8", "#d03a8a", "#7cba2a",
	"#0c0c12", "#54301a", "#8a5a34", "#c89a58", "#f2e2a8", "#f4f4f4", "#8c9098", "#d8582a", "#f08a3a", "#6a1a24", "#e03030", "#f07ab8",
	"#8a3ad0", "#4a2a90", "#2a4ad0", "#2ad0d8", "#1a7a6a", "#28b05a", "#d8e03a", "#3a4a5a"]
## Free face options (art/voxel/pipeline/faces.py): look field -> {key: name}.
## A field missing from an older save's look uses FACE_DEFAULT; an option
## that no longer exists becomes the one FACE_WAS names.
const FACE := {
	"head": {"round": "Strong", "slim": "Fine", "broad": "Heavy jaw"},
	"lid": {"": "Open", "lashes": "Lashes", "narrow": "Narrow", "wink": "One eye shut"},
	"eyes": EYES,
	"eyes2": EYES_TWO,
	"nose": {"straight": "Straight", "button": "Button", "broad": "Broad"},
	"mouth": {"level": "Level", "smile": "Smile", "smirk": "Smirk", "frown": "Frown", "grin": "Grin", "goldtooth": "Gold tooth"},
	"ear": {"round": "Round", "pointed": "Pointed", "chrome": "Chrome"},
	"brow": {"straight": "Fine", "heavy": "Heavy", "stern": "Stern", "slit": "Slit", "": "None"},
	"beard": {"": "Clean shaven", "stubble": "Stubble", "tash": "Moustache", "goatee": "Goatee", "chops": "Mutton chops", "short": "Short beard", "full": "Full beard", "long": "Long beard", "forked": "Forked beard"},
	"detail": {"": "Smooth", "lines": "Lines", "tired": "Tired eyes", "hollow": "Hollow cheeks"},
	"paint": {"": "None", "liner": "Eyeliner", "azure": "Blue shadow", "violet": "Violet shadow", "gilt": "Gold shadow", "redlip": "Red lips", "blacklip": "Black lips"},
	"mark": {"": "None", "scar": "Scar", "claw": "Claw marks", "freckles": "Freckles", "warpaint": "War paint", "stripes": "Clan stripe", "tattoo": "Ink", "star": "Brow mark", "kohl": "Eye black",
		"raccoon": "Black mask", "halfred": "Half red", "circuit": "Circuit ink", "plate": "Steel plate", "cyborg": "Half machine"},
	"jewel": {"": "None", "hoops": "Gold hoops", "stud": "Studs", "nosering": "Nose ring", "browring": "Brow ring", "tusks": "Tusks"},
	"extra": {"": "None", "glasses": "Glasses", "shades": "Shades", "patch": "Eye patch", "optic": "Optic band", "goggles": "Goggles", "headset": "Headset", "respirator": "Respirator",
		"lens": "Targeting eye", "scarf": "Face scarf"},
}
const FACE_WAS := {
	"head": {"square": "round", "long": "round", "chiselled": "round", "rugged": "broad", "heavy": "broad", "oval": "slim", "heart": "slim", "diamond": "slim", "gaunt": "slim"},
	"lid": {"almond": "lashes", "sleepy": "narrow", "stern": "narrow"},
	"nose": {"upturned": "button", "broken": "broad", "flat": "broad", "bulb": "broad"},
	"mouth": {"wide": "smile", "gritted": "grin", "open": "grin"},
	"ear": {"long": "pointed"},
	"beard": {"handlebar": "tash", "braided": "forked", "soulpatch": "goatee", "anchor": "goatee", "circle": "goatee", "wizard": "long"},
	"detail": {"weathered": "lines"},
	"paint": {"wing": "liner", "smoke": "liner", "glitter": "gilt", "plumlip": "redlip"},
	"mark": {"cross": "scar", "burn": "claw", "tribal": "tattoo", "barcode": "tattoo", "web": "tattoo", "skull": "raccoon", "tears": "kohl", "visorband": "stripes", "runes": "circuit"},
	"jewel": {"bighoops": "hoops", "cuffs": "stud", "spikes": "stud", "septum": "nosering", "lipring": "nosering", "chain": "nosering"},
	"extra": {"monocle": "lens"},
}
## Ready-made heads to start from: the parts and colours of each. Any of it
## can be changed afterwards. Their hair comes with them, free.
const HEADS := {
	"corsair": {"name": "Corsair", "hair": "long", "beard": "full", "brow": "heavy", "extra": "patch", "skin": 10, "hair_col": 2},
	"pilot": {"name": "Pilot", "head": "slim", "lid": "lashes", "nose": "button", "hair": "bob", "mark": "stripes", "skin": 1, "hair_col": 3},
	"reaver": {"name": "Reaver", "hair": "fauxhawk", "beard": "goatee", "brow": "heavy", "mark": "raccoon", "skin": 9, "hair_col": 10},
	"captain": {"name": "Captain", "hair": "slick", "beard": "full", "brow": "heavy", "mark": "scar", "skin": 3, "hair_col": 16},
	"duellist": {"name": "Duellist", "head": "slim", "lid": "lashes", "nose": "button", "hair": "pony", "brow": "stern", "mark": "star", "skin": 0, "hair_col": 6},
	"bruiser": {"name": "Bruiser", "head": "broad", "hair": "", "beard": "stubble", "brow": "heavy", "mark": "cyborg", "skin": 12, "hair_col": 1},
	"mechanic": {"name": "Mechanic", "head": "slim", "lid": "lashes", "nose": "button", "hair": "bun", "extra": "goggles", "skin": 10, "hair_col": 17},
	"drifter": {"name": "Drifter", "hair": "shag", "beard": "stubble", "brow": "heavy", "skin": 1, "hair_col": 11},
	"medic": {"name": "Medic", "head": "slim", "lid": "lashes", "nose": "button", "hair": "pixie", "extra": "glasses", "skin": 3, "hair_col": 0},
	"gunslinger": {"name": "Gunslinger", "hair": "side", "beard": "tash", "brow": "heavy", "skin": 9, "hair_col": 12},
	"hermit": {"name": "Hermit", "hair": "tonsure", "beard": "long", "brow": "heavy", "detail": "lines", "skin": 1, "hair_col": 15},
	"singer": {"name": "Singer", "head": "slim", "lid": "lashes", "nose": "button", "hair": "afro", "jewel": "hoops", "skin": 4, "hair_col": 1},
	"smuggler": {"name": "Smuggler", "hair": "dreads", "beard": "short", "brow": "heavy", "skin": 12, "hair_col": 0},
	"rookie": {"name": "Rookie", "head": "slim", "lid": "lashes", "nose": "button", "hair": "pigtails", "mark": "freckles", "mouth": "smile", "skin": 0, "hair_col": 4},
	"sergeant": {"name": "Sergeant", "head": "broad", "hair": "crop", "brow": "stern", "mark": "claw", "skin": 1, "hair_col": 12},
	"racer": {"name": "Racer", "head": "slim", "lid": "lashes", "nose": "button", "hair": "undercut", "brow": "stern", "jewel": "nosering", "mouth": "smirk", "skin": 11, "hair_col": 5},
	"gambler": {"name": "Gambler", "hair": "pomp", "beard": "stubble", "brow": "heavy", "mouth": "goldtooth", "skin": 9, "hair_col": 1},
	"oracle": {"name": "Oracle", "head": "slim", "lid": "lashes", "nose": "button", "hair": "hime", "mark": "tattoo", "skin": 2, "hair_col": 1},
	"cutter": {"name": "Cutter", "hair": "spikes", "brow": "stern", "extra": "lens", "skin": 1, "hair_col": 2},
	"raider": {"name": "Raider", "hair": "viking", "beard": "forked", "brow": "heavy", "mark": "warpaint", "skin": 0, "hair_col": 6},
	"deckhand": {"name": "Deckhand", "hair": "cornrows", "beard": "short", "brow": "heavy", "skin": 3, "hair_col": 0},
	"navigator": {"name": "Navigator", "head": "slim", "lid": "lashes", "nose": "button", "hair": "curls", "skin": 12, "hair_col": 1},
}
const EYES := {"brown": "Brown", "dark": "Near black", "hazel": "Hazel", "honey": "Honey", "green": "Green", "moss": "Moss", "teal": "Teal", "blue": "Blue", "ice": "Ice blue", "grey": "Grey",
	"violet": "Violet", "crimson": "Crimson", "odd": "Odd eyes", "amber": "Amber implant", "cyan": "Cyan implant", "red": "Red implant", "neon": "Green implant"}
## The right eye alone, when it differs from the pair.
const EYES_TWO := {"": "Same as the other", "brown": "Brown", "dark": "Near black", "hazel": "Hazel", "honey": "Honey", "green": "Green", "moss": "Moss", "teal": "Teal", "blue": "Blue",
	"ice": "Ice blue", "grey": "Grey", "violet": "Violet", "crimson": "Crimson", "amber": "Amber implant", "cyan": "Cyan implant", "red": "Red implant", "neon": "Green implant"}
const FACE_DEFAULT := {"head": "round", "lid": "", "eyes": "dark", "eyes2": "", "nose": "straight", "mouth": "level", "ear": "round", "brow": "straight", "beard": "", "detail": "", "paint": "",
	"mark": "", "jewel": "", "extra": ""}
## Fields whose models go by another name: vx_chr_<name>_<key>.
const FACE_MODEL := {"head": "skin", "eyes2": "eyer"}
## The layers of a face in drawing order, up to the hair: [field, colour slot (0: its own colours)].
const FACE_LAYERS := [["head", SLOT_SKIN], ["ear", SLOT_SKIN], ["nose", SLOT_SKIN], ["mouth", SLOT_SKIN], ["detail", SLOT_SKIN], ["paint", 0], ["mark", 0], ["eyes", 0], ["eyes2", 0],
	["lid", SLOT_SKIN], ["brow", SLOT_HAIR], ["beard", SLOT_HAIR]]
## What a saved look keeps: your face, hair and their colours, not clothes.
const EARS_OVER := ["pointed", "chrome"]
const MARKS_OVER := ["cyborg"]           # covers the eye, brow and beard on its side
const LOOK_FIELDS := ["head", "lid", "eyes", "eyes2", "nose", "mouth", "ear", "brow", "beard", "detail", "paint", "mark", "jewel", "extra", "hair", "hair_col", "hair_col2", "skin"]
const LOOKS_MAX := 12

## Catalogues: key -> {name, price, ...}. "" is always owned (none).
const HAIR := {
	"": {"name": "Shaved", "price": 0}, "buzz": {"name": "Buzz cut", "price": 40}, "crop": {"name": "Crop", "price": 60}, "fade": {"name": "Flat top fade", "price": 80},
	"slick": {"name": "Slicked back", "price": 80}, "side": {"name": "Side parting", "price": 90}, "undercut": {"name": "Undercut", "price": 100}, "pomp": {"name": "Pompadour", "price": 120},
	"spikes": {"name": "Spikes", "price": 90}, "fauxhawk": {"name": "Faux hawk", "price": 100}, "mohawk": {"name": "Mohawk", "price": 90}, "topknot": {"name": "Topknot", "price": 90},
	"viking": {"name": "Raider plait", "price": 160}, "cornrows": {"name": "Cornrows", "price": 130}, "curls": {"name": "Curls", "price": 100}, "afro": {"name": "Afro", "price": 110},
	"dreads": {"name": "Dreadlocks", "price": 130}, "bob": {"name": "Bob", "price": 100}, "pixie": {"name": "Pixie", "price": 80}, "shag": {"name": "Shag", "price": 90},
	"bowl": {"name": "Bowl cut", "price": 40}, "long": {"name": "Long", "price": 90}, "hime": {"name": "Straight and level", "price": 130}, "pony": {"name": "Ponytail", "price": 90},
	"captain": {"name": "Captain's tail", "price": 140}, "mullet": {"name": "Mullet", "price": 70}, "bun": {"name": "Bun", "price": 70}, "spacebuns": {"name": "Space buns", "price": 120},
	"pigtails": {"name": "Pigtails", "price": 90}, "braids": {"name": "Braids", "price": 120}, "sidebraid": {"name": "Side plait", "price": 130}, "tonsure": {"name": "Bald on top", "price": 20},
}
## Older styles, and what you have in their place (owned or worn).
const HAIR_WAS := {"waves": "long", "curtains": "side", "liberty": "spikes", "wolf": "shag", "emo": "undercut", "highpony": "pony", "halfup": "pony", "twists": "curls", "ringlets": "curls",
	"flow": "slick", "bigwave": "pomp", "receding": "tonsure", "crown": "bun", "warhawk": "mohawk"}
## Styles too tall for a hat: they show as a buzz cut under one.
const TALL_HAIR := ["mohawk", "fauxhawk", "afro", "spikes", "topknot", "fade", "pomp", "spacebuns", "curls", "pony"]
## Headgear that leaves your face showing.
const OPEN_HELMETS := ["visor", "cap", "beanie", "bandana", "stetson", "tricorn", "cavalier"]
const HELMETS := {
	"": {"name": "No helmet", "price": 0, "shield": 0.0},
	# v0.28: the original white spacer's helmet and life-support pack, the
	# look every pilot starts in. Cosmetic (no shield), never sold.
	"classic": {"name": "Spacer's helmet", "price": 0, "shield": 0.0, "starter": true},
	"visor": {"name": "Pilot's visor cap", "price": 150, "shield": 10.0},
	"dome": {"name": "EVA dome", "price": 400, "shield": 25.0},
	"combat": {"name": "Marine helmet", "price": 1800, "shield": 45.0},
	"bounty": {"name": "Hunter's helm", "price": 0, "shield": 70.0, "rare": true},
	"relic": {"name": "Voidcrown relic", "price": 0, "shield": 100.0, "rare": true},
	# hats: looks only, from the clothes shop
	"cap": {"name": "Dock cap", "price": 45, "shield": 0.0, "hat": true},
	"beanie": {"name": "Beanie", "price": 40, "shield": 0.0, "hat": true},
	"bandana": {"name": "Bandana", "price": 35, "shield": 0.0, "hat": true},
	"stetson": {"name": "Frontier hat", "price": 160, "shield": 0.0, "hat": true},
	"tricorn": {"name": "Captain's tricorn", "price": 240, "shield": 0.0, "hat": true},
	"cavalier": {"name": "Plumed cavalier", "price": 280, "shield": 0.0, "hat": true},
}
## Torso: clothes (looks only) and armour (health, damage cut, speed).
const TORSO := {
	"": {"name": "Flight suit", "price": 0, "hp": 0.0, "cut": 0.0, "speed": 1.0},
	"jacket": {"name": "Raider jacket", "price": 120, "hp": 0.0, "cut": 0.0, "speed": 1.0, "clothes": true},
	"coat": {"name": "Captain's greatcoat", "price": 220, "hp": 0.0, "cut": 0.0, "speed": 1.0, "clothes": true},
	"hoodie": {"name": "Smuggler's hoodie", "price": 80, "hp": 0.0, "cut": 0.0, "speed": 1.0, "clothes": true},
	"bomber": {"name": "Void runner bomber", "price": 180, "hp": 0.0, "cut": 0.0, "speed": 1.0, "clothes": true},
	"flannel": {"name": "Deckhand shirt", "price": 90, "hp": 0.0, "cut": 0.0, "speed": 1.0, "clothes": true},
	"overalls": {"name": "Gunner's apron", "price": 110, "hp": 0.0, "cut": 0.0, "speed": 1.0, "clothes": true},
	"puffer": {"name": "Corsair vest", "price": 130, "hp": 0.0, "cut": 0.0, "speed": 1.0, "clothes": true},
	"racer": {"name": "Circuit race top", "price": 210, "hp": 0.0, "cut": 0.0, "speed": 1.0, "clothes": true},
	"poncho": {"name": "Drifter poncho", "price": 150, "hp": 0.0, "cut": 0.0, "speed": 1.0, "clothes": true},
	"blazer": {"name": "Senate frock coat", "price": 420, "hp": 0.0, "cut": 0.0, "speed": 1.0, "clothes": true},
	"light": {"name": "Light rig", "price": 900, "hp": 25.0, "cut": 0.1, "speed": 1.0},
	"medium": {"name": "Marine plate", "price": 3200, "hp": 50.0, "cut": 0.2, "speed": 0.93},
	"heavy": {"name": "Juggernaut plate", "price": 8500, "hp": 90.0, "cut": 0.32, "speed": 0.82},
	"stealth": {"name": "Shade weave", "price": 0, "hp": 30.0, "cut": 0.12, "speed": 1.1, "rare": true},
}
## Trousers (looks only), in the legs slot with the suit legs.
const TROUSERS := {
	"jeans": {"name": "Belt denims", "price": 70, "clothes": true},
	"cargos": {"name": "Cargo trousers", "price": 85, "clothes": true},
	"track": {"name": "Track bottoms", "price": 60, "clothes": true},
	"slacks": {"name": "Pressed slacks", "price": 140, "clothes": true},
}
## Every gun, the shops that sell them and what they do: gun_data.gd.
const GunData := preload("res://src/onfoot/gun_data.gd")
const WEAPONS := GunData.WEAPONS
## Inventory slots a spare gun takes in your pack.
const GUN_SIZE := {"side": 2, "big": 4}
const RARITY := ["common", "rare", "epic", "relic"]
const RARITY_MULT := [1.0, 1.15, 1.32, 1.55]
const RARITY_COL := ["#c8c8c8", "#4aa8ff", "#b06aff", "#ffcf4a"]
## Food (v0.25): a small fight buff on foot for a while: dmg (+gun
## damage), spd (+move speed), cut (less damage taken). Every meal also
## patches up injuries (heal). The last meal and the last drink count.
## food and water: how much of your hunger and thirst it fills (needs.gd).
const FOODS := {
	"noodles": {"name": "Belt noodles", "price": 25, "food": 40.0, "water": 25.0, "mins": 10.0, "heal": 30.0},
	"skewers": {"name": "Grav-grill skewers", "price": 40, "food": 50.0, "mins": 12.0, "dmg": 0.05},
	"tea": {"name": "Spice tea", "price": 15, "food": 0.0, "water": 65.0, "mins": 20.0, "cut": 0.03},
	"coffee": {"name": "Long-haul coffee", "price": 20, "food": 0.0, "water": 65.0, "mins": 15.0, "spd": 0.10},
	"bun": {"name": "Hab-bakery bun", "price": 18, "food": 30.0, "mins": 15.0, "heal": 20.0},
	"hotpot": {"name": "Miner's hotpot", "price": 55, "food": 90.0, "water": 30.0, "mins": 18.0, "cut": 0.04},
	"ribs": {"name": "Smoked belt ribs", "price": 60, "food": 70.0, "mins": 12.0, "dmg": 0.10},
	"sour": {"name": "Void sour", "price": 40, "food": 0.0, "water": 40.0, "mins": 8.0, "spd": 0.14, "cut": -0.05},
	"ration": {"name": "Hot ration box", "price": 35, "food": 75.0, "mins": 15.0, "cut": 0.05},
	"burger": {"name": "Mass-driver burger", "price": 45, "food": 60.0, "mins": 12.0, "dmg": 0.08},
	"brew": {"name": "Slag-pit stout", "price": 30, "food": 0.0, "water": 40.0, "mins": 10.0, "dmg": 0.12, "spd": -0.05},
	"fizz": {"name": "Ion fizz", "price": 18, "food": 0.0, "water": 65.0, "mins": 10.0, "spd": 0.08},
	# the first dish of each region (shop_items.gd REGION_MENU)
	"orbit_tea": {"name": "Concord orbit tea", "price": 60, "food": 25.0, "water": 80.0, "mins": 30.0, "cut": 0.05},
	"scrap_stew": {"name": "Rustbanner scrap stew", "price": 20, "food": 75.0, "water": 30.0, "mins": 8.0, "heal": 100.0},
	"hive_jelly": {"name": "Vharr hive jelly", "price": 90, "food": 100.0, "water": 25.0, "mins": 15.0, "spd": 0.06},
	"port_dumplings": {"name": "Free-port dumplings", "price": 35, "food": 55.0, "water": 10.0, "mins": 14.0, "dmg": 0.06},
	# sold in one region only (shop_items.gd REGION_MENU, models food_regions.py).
	# Concord: effects that last
	"star_cake": {"name": "Glazed star cake", "price": 55, "food": 35.0, "mins": 26.0, "spd": 0.04},
	"clear_broth": {"name": "Clear broth", "price": 45, "food": 40.0, "water": 55.0, "mins": 28.0, "cut": 0.03},
	"rice_box": {"name": "Garden rice box", "price": 60, "food": 70.0, "water": 10.0, "mins": 24.0, "cut": 0.03},
	"reef_fish": {"name": "Seared reef fish", "price": 70, "food": 60.0, "mins": 24.0, "dmg": 0.05},
	"herb_cutlet": {"name": "Herb cutlet", "price": 75, "food": 65.0, "mins": 22.0, "dmg": 0.06},
	"senate_spritz": {"name": "Senate spritz", "price": 45, "food": 0.0, "water": 40.0, "mins": 22.0, "spd": 0.06},
	"white_vermouth": {"name": "White vermouth", "price": 50, "food": 0.0, "water": 40.0, "mins": 25.0, "cut": 0.04},
	# Rustbanner: cheap, filling, mends injuries
	"boiler_tea": {"name": "Boiler tea", "price": 10, "food": 0.0, "water": 65.0, "mins": 10.0, "heal": 70.0},
	"slab_bread": {"name": "Slab bread", "price": 12, "food": 45.0, "mins": 10.0, "heal": 80.0},
	"bolt_dumplings": {"name": "Bolt dumplings", "price": 20, "food": 60.0, "mins": 9.0, "heal": 90.0},
	"furnace_sausage": {"name": "Furnace sausage", "price": 25, "food": 70.0, "mins": 9.0, "heal": 90.0, "dmg": 0.05},
	"clan_roast": {"name": "Clan roast", "price": 35, "food": 85.0, "mins": 10.0, "heal": 100.0, "dmg": 0.06},
	"coolant_shot": {"name": "Coolant shot", "price": 12, "food": 0.0, "water": 40.0, "mins": 8.0, "spd": 0.12, "cut": -0.05},
	"banner_ale": {"name": "Banner ale", "price": 15, "food": 0.0, "water": 40.0, "mins": 9.0, "dmg": 0.08, "spd": -0.04},
	# Vharr: filling, and speed
	"resin_nectar": {"name": "Resin nectar", "price": 45, "food": 40.0, "water": 80.0, "mins": 14.0, "spd": 0.05},
	"spore_puffs": {"name": "Spore puffs", "price": 40, "food": 70.0, "mins": 12.0, "spd": 0.04},
	"tendril_soup": {"name": "Tendril soup", "price": 65, "food": 90.0, "water": 40.0, "mins": 14.0, "spd": 0.04},
	"charred_carapace": {"name": "Charred carapace", "price": 80, "food": 95.0, "mins": 13.0, "cut": 0.03},
	"amber_grubs": {"name": "Amber grubs", "price": 55, "food": 80.0, "mins": 12.0, "spd": 0.06},
	"glow_sap": {"name": "Glow sap", "price": 50, "food": 25.0, "water": 65.0, "mins": 10.0, "spd": 0.12},
	"brood_bitters": {"name": "Brood bitters", "price": 50, "food": 20.0, "water": 40.0, "mins": 10.0, "spd": 0.08, "dmg": 0.04},
	# free ports: harder hits
	"gilded_mocha": {"name": "Gilded mocha", "price": 45, "food": 0.0, "water": 65.0, "mins": 15.0, "dmg": 0.05},
	"honey_twist": {"name": "Honey twist", "price": 35, "food": 35.0, "mins": 14.0, "dmg": 0.04},
	"saffron_noodles": {"name": "Saffron noodles", "price": 45, "food": 60.0, "water": 20.0, "mins": 13.0, "dmg": 0.07},
	"lantern_crab": {"name": "Lantern crab", "price": 65, "food": 70.0, "mins": 12.0, "dmg": 0.1},
	"spiced_kebab": {"name": "Spiced kebab", "price": 45, "food": 60.0, "mins": 12.0, "dmg": 0.09},
	"gamblers_fizz": {"name": "Gambler's fizz", "price": 40, "food": 0.0, "water": 40.0, "mins": 8.0, "dmg": 0.12, "cut": -0.05},
	"gold_rum": {"name": "Gold rum", "price": 50, "food": 0.0, "water": 40.0, "mins": 10.0, "dmg": 0.12, "spd": -0.04},
	# the Oruun kitchen (oruun_quarter.gd): long, gentle meals
	"chime_bowl": {"name": "Chime-fruit bowl", "price": 45, "food": 60.0, "water": 30.0, "mins": 25.0, "local": true, "spd": 0.05, "cut": 0.02},
	"lownote_broth": {"name": "Low-note broth", "price": 55, "food": 85.0, "water": 40.0, "mins": 25.0, "local": true, "cut": 0.05},
	# only off the stalls of a festival (stations/festivals.gd DISHES)
	"bell_cakes": {"name": "Bell cakes", "price": 60, "food": 70.0, "mins": 30.0, "local": true, "spd": 0.08, "cut": 0.04},
	"hush_tea": {"name": "Hush tea", "price": 45, "food": 20.0, "water": 80.0, "mins": 30.0, "local": true, "cut": 0.08},
	"petal_tart": {"name": "Petal tart", "price": 60, "food": 80.0, "water": 10.0, "mins": 30.0, "local": true, "heal": 100.0, "cut": 0.04},
	"nectar_cup": {"name": "Nectar cup", "price": 45, "food": 25.0, "water": 80.0, "mins": 30.0, "local": true, "dmg": 0.08},
	"sunroot_cakes": {"name": "Sunroot cakes", "price": 30, "food": 50.0, "mins": 20.0, "local": true, "dmg": 0.05},
	# v0.25: grown in your base's hydroponics garden, never sold
	"greens": {"name": "Base-grown greens", "price": 0, "food": 30.0, "water": 15.0, "mins": 15.0, "local": true},
	# v0.26 galley meals: cooked from food packs (crafting.gd), never sold.
	# Stronger and longer than anything off a stall, and they mix buffs.
	"stirfry": {"name": "Garden stir-fry", "price": 0, "food": 75.0, "water": 15.0, "mins": 30.0, "local": true, "meal": true, "heal": 50.0, "cut": 0.06},
	"powerbowl": {"name": "Spacer's power bowl", "price": 0, "food": 60.0, "water": 20.0, "mins": 30.0, "local": true, "meal": true, "dmg": 0.10, "spd": 0.08},
	"habstew": {"name": "Hab stew", "price": 0, "food": 100.0, "water": 40.0, "mins": 40.0, "local": true, "meal": true, "heal": 60.0, "cut": 0.10},
	"navbreakfast": {"name": "Navigator's breakfast", "price": 0, "food": 50.0, "water": 40.0, "mins": 35.0, "local": true, "meal": true, "spd": 0.15},
	"brawler": {"name": "Brawler's feast", "price": 0, "food": 100.0, "mins": 30.0, "local": true, "meal": true, "dmg": 0.15},
	# ... from game meat (src/planets/hunting.gd)
	"huntroast": {"name": "Hunter's roast", "price": 0, "food": 100.0, "mins": 40.0, "local": true, "meal": true, "dmg": 0.12, "heal": 50.0},
	"gamestew": {"name": "Trapper's stew", "price": 0, "food": 90.0, "water": 35.0, "mins": 45.0, "local": true, "meal": true, "cut": 0.08, "spd": 0.06},
}
## Stamina on foot is for dodge rolls and sprinting. It comes back on its
## own, faster on a stim (boosts.gd stam_rate) and slower when you're short
## of food or water (needs.gd). Eating never refills it.
const STAMINA_MAX := 100.0
const STAMINA_REGEN := 14.0       # per second, fed and watered
const STAMINA_DELAY := 0.9        # s after spending before it comes back
const SPRINT_MULT := 1.45
const SPRINT_DRAIN := 20.0        # per second
const ROLL_STAMINA := 22.0
const SERVE_AT := 60.0            # hunger or thirst at which a stall serves you a second helping
const MEDPEN_PRICE := 120
const MEDPEN_MAX := 5
const MEDPEN_HEAL := 60.0
const GRENADE_PRICE := 150       # v0.47 frag grenades (src/stations/derelict.gd NADE)
const GRENADE_MAX := 4
## Shops stage 2: spare magazines. Each gun loads its own ("mag:<gun>" in
## your pack, loadout.gd), MAG_STACK to an inventory slot. Reloading takes
## one; with none left the gun runs dry. Your ship and base armoury top
## you up to MAG_FREE for every gun you carry, free (loadout.restock());
## more come from the gun shop's ammo wall at mag_price().
const MAG_STACK := 4
const MAG_FREE := 4
const MAG_RARE_PRICE := 140.0
const BASE_HP := 100.0

func _init(game):
	g = game

# ------------------------------------------------------------------ store

func store_default() -> Dictionary:
	return {"look": {"head": "round", "skin": 1, "hair": "crop", "hair_col": 1, "suit_col": 8, "helmet": "classic", "helmet_col": 0, "torso": "", "torso_col": 9,
			"legs": "", "pack": "", "eyes": "dark", "brow": "heavy", "beard": "", "mark": "", "extra": "", "bare": false},
		"owned": {"hair": ["", "buzz", "crop"], "helmet": ["", "classic", "dome"], "torso": [""], "legs": [""], "pack": [""]},
		"guns": [{"key": "pistol", "r": 0}], "gun": 0, "stowed": [], "medpens": 2, "grenades": 2, "fed": 0.0, "fed_key": "", "sip": 0.0, "sip_key": "", "hunger": 100.0, "thirst": 100.0, "carry": []}

## v0.28: older saves get the spacer's helmet, and wear it if they had no
## helmet on (the bare head was the default look before).
func store_migrate(s: Dictionary, _from_version: int):
	var c = s.get(store_key)
	if not c is Dictionary or not c.get("owned") is Dictionary or not c.get("look") is Dictionary:
		return
	# v0.35 modular suits: legs and backpack slots, stowed weapons
	for sl in ["legs", "pack"]:
		if not c.look.has(sl):
			c.look[sl] = ""
		if not c.owned.get(sl) is Array:
			c.owned[sl] = [""]
	if not c.get("stowed") is Array:
		c["stowed"] = []
	# gun overhaul: guns are carried by kind (big guns on the back, one
	# sidearm); the suit-class extras go to the pack (fit_guns() sends any
	# the pack can't hold to the ship's weapon wall)
	if c.get("guns") is Array:
		var nbig := int(Suits.PACKS.get(str(c.look.get("pack", "")), {}).get("guns", 1))
		var keep: Array = []
		var nb := 0
		var ns := 0
		for gd in c.guns:
			var big := gun_cls(str(gd.get("key", "pistol"))) == "big"
			if (big and nb < nbig) or (not big and ns < 1):
				keep.append(gd)
				nb += int(big)
				ns += int(not big)
			else:
				c.stowed.append(gd)
		if keep.is_empty():
			keep.append({"key": "pistol", "r": 0})
		c.guns = keep
		c.gun = clampi(int(c.get("gun", 0)), 0, keep.size() - 1)
	# plain faces: hair styles that are gone turn into the nearest one
	if c.owned.get("hair") is Array:
		for old in HAIR_WAS:
			if c.owned.hair.has(old):
				c.owned.hair.erase(old)
				if not c.owned.hair.has(HAIR_WAS[old]):
					c.owned.hair.append(HAIR_WAS[old])
	c.look["hair"] = hair_of(c.look)
	# v0.47 grenades: everyone starts with a pair
	if not c.has("grenades"):
		c["grenades"] = 2
	var own = c.owned.get("helmet")
	if not own is Array or (own as Array).has("classic"):
		return
	(own as Array).append("classic")
	if str(c.look.get("helmet", "")) == "":
		c.look.helmet = "classic"
		if int(c.look.get("helmet_col", 9)) == 9:
			c.look.helmet_col = 0
		if int(c.look.get("suit_col", 0)) == 0:
			c.look.suit_col = 8         # the original white flight suit

func st() -> Dictionary:
	return g.stores.section(self)

func look() -> Dictionary:
	return st().look

func owns(slot: String, key: String) -> bool:
	return key == "" or (st().owned.get(slot, []) as Array).has(key)

## Catalogue of a slot: the older looks and armour plus (v0.35) every
## modular suit piece, key -> {name, price, ...}.
static var _cat := {}

func catalogue(slot: String) -> Dictionary:
	match slot:
		"hair":
			return HAIR
		"helmet", "torso", "legs", "pack":
			if not _cat.has(slot):
				var d := {}
				if slot == "helmet":
					d = HELMETS.duplicate(true)
				elif slot == "torso":
					d = TORSO.duplicate(true)
				else:
					d[""] = {"name": "None" if slot == "pack" else "Flight suit legs", "price": 0}
					if slot == "legs":
						d.merge(TROUSERS)
				var keys: Array = Suits.PACK_ORDER if slot == "pack" else Suits.SET_ORDER
				for k in keys:
					var pc: Dictionary = Suits.piece(slot, k)
					d[k] = {"name": str(pc.name), "price": float(pc.price), "hp": float(pc.hp), "cut": float(pc.cut), "speed": 1.0,
						"shield": float(pc.shield), "cls": int(pc.cls), "tier": int(pc.tier), "suit": true}
					if Suits.region_of(k) != "":
						d[k]["region"] = Suits.region_of(k)
				_cat[slot] = d
			return _cat[slot]
	return {}

## One piece's entry ({} when unknown).
func info(slot: String, key: String) -> Dictionary:
	var it: Dictionary = catalogue(slot).get(key, {})
	var mk := int(marks().get(slot + ":" + key, 0))
	if mk <= int(it.get("tier", 0)) or not Suits.is_set(key):
		return it
	var pc: Dictionary = Suits.piece(slot, key, mk)
	it = it.duplicate()
	for k in ["name", "price", "hp", "cut", "shield", "tier"]:
		it[k] = pc[k]
	return it

# Armour upgrades: any helmet, core or legs of a set can be raised to Mk III
# for the difference in price; it keeps its look. What you paid for belongs
# to that piece's design (st().mk, "slot:set" -> Mk) until you die in it
# (careers/losses.gd). The shop
# price and what a piece sells for stay those of the Mk it's sold at.

func marks() -> Dictionary:
	return st().get("mk", {}) if g != null else {}

func mk_of(slot: String, key: String) -> int:
	return int(info(slot, key).get("tier", 0)) if Suits.is_set(key) else 0

## What the next Mk costs (0 when it can't go higher).
func upgrade_price(slot: String, key: String) -> float:
	var mk := mk_of(slot, key)
	if mk <= 0 or mk >= Suits.MK_MAX:
		return 0.0
	return float(Suits.piece(slot, key, mk + 1).price) - float(Suits.piece(slot, key, mk).price)

func upgrade(slot: String, key: String) -> bool:
	var price := upgrade_price(slot, key)
	if price <= 0.0 or not owns(slot, key):
		return false
	if float(g.S.credits) < price:
		g.notify("Not enough credits", Color("#ff8a4a"))
		return false
	g.S.credits = float(g.S.credits) - price
	if not st().get("mk") is Dictionary:
		st()["mk"] = {}
	st().mk[slot + ":" + key] = mk_of(slot, key) + 1
	g.notify("Upgraded: %s" % str(info(slot, key).name), Color("#8fe07a"))
	return true

## What the perk of the torso you wear adds to a stat (suits.gd PERKS) and your
## crew aboard (crew.gd), else 0.
func perk(stat: String) -> float:
	return float(Suits.perk_of(str(look().get("torso", ""))).get(stat, 0.0)) + (g.crew.perk(stat) if g.get("crew") != null else 0.0)

func grenade_max() -> int:
	return GRENADE_MAX + int(perk("nades"))

func medpen_heal() -> float:
	return MEDPEN_HEAL * (1.0 + perk("heal")) * g.needs.strength()

## A worn or stored piece's class (0 light, 1 medium, 2 heavy). Clothes,
## the flight suit and cosmetic helmets count as light.
func piece_class(slot: String, key: String) -> int:
	if key == "":
		return 0
	var it := info(slot, key)
	if it.has("cls"):
		return int(it.cls)
	if slot == "torso":
		return int(Suits.LEGACY_TORSO.get(key, 0))
	if slot == "helmet":
		return int(Suits.LEGACY_HELMET.get(key, 0))
	return 0

## Your suit class: the class of your torso armour.
func suit_class() -> int:
	return piece_class("torso", str(look().get("torso", "")))

## Big guns you can carry on your back: one, or two with a backpack that
## has a weapon mount (suits.gd PACKS guns).
func big_slots() -> int:
	return int(Suits.PACKS.get(str(look().get("pack", "")), {}).get("guns", 1))

## Guns you carry ready (keys 1-3): your big guns and one sidearm.
func equip_slots() -> int:
	return big_slots() + 1

## "big" or "side" for a gun key.
static func gun_cls(key: String) -> String:
	return str(WEAPONS.get(key, WEAPONS.pistol).get("cls", "big"))

## "1 big gun + 1 sidearm" for your current backpack.
func carry_text() -> String:
	return "%d big gun%s + 1 sidearm" % [big_slots(), "" if big_slots() == 1 else "s"]

## Whether a backpack fits the torso you wear (pack class <= torso class).
func pack_fits(key: String, torso := "-") -> bool:
	if key == "":
		return true
	var t := str(look().get("torso", "")) if torso == "-" else torso
	return piece_class("pack", key) <= piece_class("torso", t)

## Buy a look item (hair style, helmet, clothes or armour) and wear it.
func buy(slot: String, key: String) -> bool:
	if owns(slot, key):
		return wear(slot, key)
	var it: Dictionary = catalogue(slot).get(key, {})
	if it.is_empty() or it.get("rare", false) or g.bosses.earned(key):
		return false
	var price := float(it.price)
	if float(g.S.credits) < price:
		g.notify("Not enough credits", Color("#ff8a4a"))
		return false
	g.S.credits = float(g.S.credits) - price
	grant(slot, key)
	g.notify("Bought: %s" % str(it.name), Color("#8fe07a"))
	return wear(slot, key)

func grant(slot: String, key: String):
	if not st().owned.get(slot) is Array:
		st().owned[slot] = [""]
	if not owns(slot, key):
		(st().owned[slot] as Array).append(key)
		if g != null and g.get("losses") != null:
			g.losses.stored(slot, key)      # until you put it on

## Drop a piece from what you own (lost in a body box, sold, ...). Takes it
## off first if you wear it.
func ungrant(slot: String, key: String):
	if key == "":
		return
	if str(look().get(slot, "")) == key:
		look()[slot] = ""
	(st().owned.get(slot, []) as Array).erase(key)
	if g != null and g.get("losses") != null:
		g.losses.unstored(slot, key)

func wear(slot: String, key: String) -> bool:
	if not owns(slot, key):
		return false
	if slot == "pack" and not pack_fits(key):
		if g != null:
			g.notify("The %s needs a %s or heavier core" % [str(info("pack", key).get("name", key)), Suits.CLASS_NAMES[piece_class("pack", key)].to_lower()], Color("#ff8a4a"))
		return false
	var old := str(look().get(slot, ""))
	look()[slot] = key
	if g != null and g.get("losses") != null:
		if old != key:
			g.losses.stored(slot, old)
		g.losses.unstored(slot, key)
	if slot == "torso" or slot == "pack":
		# a lighter core can't carry the pack; the pack sets how many big
		# guns ride on your back
		if not pack_fits(str(look().get("pack", ""))):
			look().pack = ""
		if g != null and g.get("loadout") != null:
			g.loadout.fit_guns()
	return true

## A face field of a look (older looks lack the newer ones).
static func face_of(lk: Dictionary, field: String) -> String:
	var k := str(lk.get(field, FACE_DEFAULT[field]))
	k = str(FACE_WAS.get(field, {}).get(k, k))
	return k if FACE[field].has(k) else str(FACE_DEFAULT[field])

static func hair_of(lk: Dictionary) -> String:
	var k := str(lk.get("hair", ""))
	k = str(HAIR_WAS.get(k, k))
	return k if HAIR.has(k) else ""

## Put a ready-made head on: every part of it, its colours and its hair.
func wear_head(key: String):
	var h: Dictionary = HEADS[key]
	var lk := look()
	for f in FACE:
		lk[f] = str(h.get(f, FACE_DEFAULT[f]))
	for f in ["hair", "skin", "hair_col"]:
		lk[f] = h[f]
	lk["hair_col2"] = -1
	if not owns("hair", str(h.hair)):
		st().owned.hair.append(str(h.hair))

## The ready-made head you have on, untouched, or "".
func worn_head() -> String:
	var lk := look()
	for k in HEADS:
		var h: Dictionary = HEADS[k]
		if hair_of(lk) == str(h.hair) and FACE.keys().all(func(f): return face_of(lk, f) == str(h.get(f, FACE_DEFAULT[f]))):
			return k
	return ""

## Saved looks: a face, hair and colours to switch back to.
func saved_looks() -> Array:
	if not st().has("looks"):
		st()["looks"] = []
	return st().looks

func save_look() -> bool:
	if saved_looks().size() >= LOOKS_MAX:
		return false
	var d := {}
	for f in LOOK_FIELDS:
		d[f] = face_of(look(), f) if FACE.has(f) else look().get(f, -1 if f == "hair_col2" else 0)
	saved_looks().append(d)
	return true

func wear_look(i: int):
	var d: Dictionary = saved_looks()[i]
	for f in LOOK_FIELDS:
		if f == "hair":
			wear("hair", str(d.get("hair", "")))      # only if it's yours
		elif d.has(f):
			look()[f] = d[f]

func wears_look(i: int) -> bool:
	var d: Dictionary = saved_looks()[i]
	return LOOK_FIELDS.all(func(f): return face_of(look(), f) == face_of(d, f) if FACE.has(f) else str(look().get(f, -1)) == str(d.get(f, -1)))

## True when you go bareheaded here: look.bare ("helmet off indoors") and a
## station, your base or your ship round you, not a site or a planet.
func bareheaded() -> bool:
	if not bool(look().get("bare", false)) or g == null or g.get("scenes") == null:
		return false
	return g.scenes.in_mode() and (str(g.scenes.mode) in ["station_interior", "sales_hall", "ship_aboard"] or g.scenes.inner != null)

## Is this piece looks only (clothes, trousers, a hat)?
func is_clothes(slot: String, key: String) -> bool:
	var it := info(slot, key)
	return bool(it.get("clothes", false)) or bool(it.get("hat", false))

## Step through options for a look field (wardrobe arrows).
func cycle(field: String, d: int):
	var lk := look()
	match field:
		"head", "lid", "eyes", "eyes2", "nose", "mouth", "ear", "brow", "beard", "detail", "paint", "mark", "jewel", "extra":
			var ks: Array = FACE[field].keys()
			lk[field] = ks[posmod(ks.find(face_of(lk, field)) + d, ks.size())]
		"skin":
			lk.skin = posmod(int(lk.skin) + d, SKINS.size())
		"hair_col":
			lk.hair_col = posmod(int(lk.hair_col) + d, HAIR_COLOURS.size())
		"suit_col", "helmet_col", "torso_col":
			lk[field] = posmod(int(lk[field]) + d, COLOURS.size())
		"hair", "helmet", "torso", "legs", "pack":
			var own: Array = st().owned.get(field, [""])
			var i := own.find(str(lk.get(field, "")))
			wear(field, str(own[posmod(i + d, own.size())]))

# --------------------------------------------------------------- stats

## Sum of a stat over the worn armour pieces (helmet, torso, legs).
func armour_stat(stat: String) -> float:
	var t := 0.0
	for sl in ["helmet", "torso", "legs"]:
		t += float(info(sl, str(look().get(sl, ""))).get(stat, 0.0))
	return t

func max_hp() -> float:
	return (BASE_HP + armour_stat("hp")) * (1.0 + perk("hp"))

## Armour alone (no food buff), shown in the inventory.
func armour_cut() -> float:
	return minf(0.6, armour_stat("cut"))

func damage_cut() -> float:
	return 1.0 - (1.0 - minf(0.6, armour_stat("cut") + food_buff("cut"))) * (1.0 - boost("cut"))

## v0.35: speed follows the weight of everything worn. Older armour keeps
## its own speed on top of its class weight being zero.
func suit_speed() -> float:
	var legacy := float(TORSO.get(str(look().get("torso", "")), {}).get("speed", 1.0))
	return (Suits.SPEED_BASE - Suits.SPEED_PER * suit_weight()) * legacy * (1.0 + perk("spd"))

## 0 in your shirt, up to 4.6 in the heaviest of everything. It also sets how
## you roll (rolls.gd).
func suit_weight() -> float:
	var w := 0.0
	var lk := look()
	for sl in ["helmet", "torso", "legs", "pack"]:
		var k := str(lk.get(sl, ""))
		if Suits.is_set(k) or Suits.is_pack(k):
			w += float(piece_class(sl, k)) * float(Suits.WEIGHT[sl])
	return w

func speed_mult() -> float:
	return suit_speed() * (1.0 + food_buff("spd")) * (1.0 + boost("spd"))

## Inventory slots: the flight suit's pockets (or the core's), the legs'
## pockets and the backpack.
func pack_slots() -> int:
	var lk := look()
	var n := 0
	var t := str(lk.get("torso", ""))
	n += int(Suits.piece("torso", t, mk_of("torso", t)).pockets) + int(perk("slots")) if Suits.is_set(t) else Suits.BASE_POCKETS + (2 * piece_class("torso", t) if TORSO.has(t) and t != "" and not bool(TORSO[t].get("clothes", false)) else 0)
	var l := str(lk.get("legs", ""))
	n += int(Suits.piece("legs", l, mk_of("legs", l)).pockets) if Suits.is_set(l) else 0
	var pk := str(lk.get("pack", ""))
	n += int(Suits.piece("pack", pk).pockets) if Suits.is_pack(pk) else 0
	if g.companions != null and str(g.companions.active().get("kind", "")) == "sprig":
		n += Sprig.SLOTS                 # its basket
	return n

## The buff your last meal and your last drink give while they last (dmg,
## spd or cut), else 0.
func food_buff(stat: String) -> float:
	var n := 0.0
	for w in ["fed", "sip"]:
		if float(st().get(w, 0.0)) > 0.0:
			n += float(FOODS.get(str(st().get(w + "_key", "")), {}).get(stat, 0.0))
	return n

## A drink fills more thirst than hunger.
static func is_drink(key: String) -> bool:
	var f: Dictionary = FOODS.get(key, {})
	return float(f.get("water", 0.0)) > float(f.get("food", 0.0))

## Whether a stall serves it to you now (else it is packed to take away):
## its buff isn't running, or you need what it fills.
func wants(key: String) -> bool:
	var drink := is_drink(key)
	return float(st().get("sip" if drink else "fed", 0.0)) <= 0.0 or g.needs.value("thirst" if drink else "hunger") <= SERVE_AT

## What a running stim adds (boosts.gd), else 0.
func boost(stat: String) -> float:
	return g.boosts.buff(stat) if g != null and g.get("boosts") != null else 0.0

## Everything adding to the damage you do: your meal and a stim.
func dmg_mult() -> float:
	return 1.0 + food_buff("dmg") + boost("dmg")

## What a dish mends when it doesn't say (heal).
static func mends(f: Dictionary) -> float:
	return float(f.get("heal", maxf(float(f.get("food", 0.0)), float(f.get("water", 0.0)) * 0.3)))

## A dish's effect as a short line: "+40 food, +25 water, +10% speed".
static func food_text(f: Dictionary) -> String:
	var parts: Array = []
	for w in ["food", "water"]:
		if float(f.get(w, 0.0)) > 0.0:
			parts.append("+%d %s" % [int(f[w]), w])
	if float(f.get("dmg", 0.0)) != 0.0:
		parts.append("%+d%% gun damage" % int(round(float(f.dmg) * 100.0)))
	if float(f.get("spd", 0.0)) != 0.0:
		parts.append("%+d%% speed" % int(round(float(f.spd) * 100.0)))
	if float(f.get("cut", 0.0)) != 0.0:
		parts.append("%d%% %s damage taken" % [absi(int(round(float(f.cut) * 100.0))), "less" if float(f.cut) > 0.0 else "more"])
	if float(f.get("heal", 0.0)) > float(f.get("food", 0.0)):
		parts.append("mends injuries")
	return ", ".join(parts)

## Eat or drink it now: it fills you up, gives its buff for its minutes and
## patches injuries.
func apply_food(key: String):
	var f: Dictionary = FOODS.get(key, {})
	var w := "sip" if is_drink(key) else "fed"
	st()[w] = float(f.get("mins", 0.0)) * 60.0
	st()[w + "_key"] = key
	g.needs.fill(f)
	st().erase("fed_hp")
	var rl = g.get("roles")
	if rl != null and rl.has_method("injury") and rl.injury() > 0.0:
		rl.set_injury(rl.injury() - mends(f))

func stamina_cap() -> float:
	return STAMINA_MAX * (1.0 + perk("stam"))

## Per second. Armour perks and stims raise it, hunger and thirst lower it.
func stamina_regen() -> float:
	return STAMINA_REGEN * (1.0 + perk("stam_rate")) * (1.0 + boost("stam_rate")) * g.needs.strength()

func max_shield() -> float:
	return float(info("helmet", str(look().get("helmet", ""))).get("shield", 0.0)) * (1.0 + perk("shield"))

func gun() -> Dictionary:
	var gs: Array = st().guns
	if gs.is_empty():
		return {"key": "pistol", "r": 0}
	return gs[clampi(int(st().gun), 0, gs.size() - 1)]

## A better copy holds more too: half as much again as it hits harder.
static func mag_mult(r: int) -> float:
	return 1.0 + (float(RARITY_MULT[clampi(r, 0, 3)]) - 1.0) * 0.5

## A weapon's stats with its rarity applied.
func gun_stats(gd: Dictionary) -> Dictionary:
	var base: Dictionary = WEAPONS.get(str(gd.key), WEAPONS.pistol).duplicate()
	var m: float = RARITY_MULT[clampi(int(gd.get("r", 0)), 0, 3)]
	base.dmg = float(base.dmg) * m * dmg_mult()
	base.power = float(gd.get("power", base.get("power", 1.0)))      # how strong its trick is (gun_tricks.gd)
	base.reload = float(base.reload) * (1.0 - boost("reload")) * (1.0 - perk("reload"))
	base.spread = float(base.spread) * (1.0 - boost("spread")) * (1.0 - perk("spread"))
	base.mag = int(round(float(base.mag) * mag_mult(int(gd.get("r", 0)))))
	# v0.55 local makes: an outpost workshop's traits (src/planets/local_makes.gd)
	var mk := str(gd.get("make", ""))
	if mk != "":
		var LM = load("res://src/planets/local_makes.gd")
		base.dmg = float(base.dmg) * LM.mult(mk, "dmg")
		base.rate = float(base.rate) * LM.mult(mk, "rate")
		base.mag = maxi(1, int(round(float(base.mag) * LM.mult(mk, "mag"))))
		base.reload = float(base.reload) * LM.mult(mk, "reload")
		base.range = float(base.range) * LM.mult(mk, "range")
		base.spread = float(base.spread) * LM.mult(mk, "spread")
	GunMods.apply(base, gd)
	# whatever steadies the gun steadies it at the hip too
	var plain := float(WEAPONS.get(str(gd.key), WEAPONS.pistol).spread)
	base.hip = GunMods.hip_of(WEAPONS.get(str(gd.key), WEAPONS.pistol)) * (clampf(float(base.spread) / plain, 0.4, 1.5) if plain > 0.0 else 1.0)
	if int(base.mag) >= 5:               # a couple of rounds a load stays a couple
		base.mag = ceili(float(base.mag) * (1.0 + perk("mag")))
	return base

func gun_name(gd: Dictionary) -> String:
	if str(gd.get("name", "")) != "":
		return str(gd.name)             # one of a kind
	var r := clampi(int(gd.get("r", 0)), 0, 3)
	var made := ""
	if str(gd.get("make", "")) != "" and g != null and g.get("sites") != null:
		made = g.sites.capitals.makes.prefix(str(gd.make)) + " "
	return ("" if r == 0 else RARITY[r].capitalize() + " ") + made + str(WEAPONS.get(str(gd.key), WEAPONS.pistol).name)

## The gun you have on you that is at least this good a copy (its place in
## your loadout), -1 for none.
func has_gun(key: String, r := 0) -> int:
	var l: Array = st().guns
	for i in range(l.size()):
		if str(l[i].key) == key and int(l[i].get("r", 0)) >= r:
			return i
	return -1

func buy_gun(key: String, r := 0, price := -1.0) -> bool:
	var w: Dictionary = WEAPONS.get(key, {})
	if w.is_empty() or w.get("rare", false):
		return false
	if has_gun(key, r) >= 0:
		st().gun = has_gun(key, r)
		return true
	if price < 0.0:
		price = float(w.price)
	if float(g.S.credits) < price:
		g.notify("Not enough credits", Color("#ff8a4a"))
		return false
	var lo = g.get("loadout")
	if lo != null and not lo.can_carry(key) and not lo.ship_room_gun():
		g.notify("No room: your loadout, inventory and weapon wall are full", Color("#ff8a4a"))
		return false
	g.S.credits = float(g.S.credits) - price
	g.logbook.how = "bought"
	var where := add_gun(key, r)
	if where == "loadout":
		st().gun = maxi(0, has_gun(key, r))
	g.notify("Bought: %s%s" % [gun_name({"key": key, "r": r}), {"loadout": "", "stowed": " (stowed in your inventory)", "ship": " (sent to your ship's weapon wall)"}.get(where, "")], Color("#8fe07a"))
	return true

## Add a weapon to you: the loadout if there's a free slot, else stowed in
## your inventory, else your ship's weapon wall. Returns "loadout",
## "stowed", "ship" (or "" when nothing could take it).
func add_gun(key: String, rarity: int, make := "") -> String:
	var gd := {"key": key, "r": rarity}
	if make != "":
		gd["make"] = make
	var lo = g.get("loadout") if g != null else null
	if lo == null:
		st().guns.append(gd)
		return "loadout"
	return lo.give_gun(gd)

func cycle_gun(d: int):
	var n: int = st().guns.size()
	if n > 0:
		st().gun = posmod(int(st().gun) + d, n)

func medpen_price() -> float:
	return MEDPEN_PRICE * g.bonds.deeds.medpen_k()

func buy_medpen() -> bool:
	if int(st().medpens) >= MEDPEN_MAX or float(g.S.credits) < medpen_price():
		return false
	g.S.credits = float(g.S.credits) - medpen_price()
	st().medpens = int(st().medpens) + 1
	return true

## A spare magazine's price: a share of its gun's price (rare and crafted
## guns, which have none, pay a flat price).
func mag_price(key: String) -> float:
	var w: Dictionary = WEAPONS.get(key, {})
	if w.is_empty() or w.get("rare", false):
		return MAG_RARE_PRICE
	return maxf(25.0, roundf(float(w.price) * 0.04 / 5.0) * 5.0)

func buy_grenade() -> bool:
	if int(st().get("grenades", 0)) >= grenade_max() or float(g.S.credits) < GRENADE_PRICE:
		return false
	g.S.credits = float(g.S.credits) - GRENADE_PRICE
	st().grenades = int(st().get("grenades", 0)) + 1
	return true

func eat(key: String) -> bool:
	var f: Dictionary = FOODS.get(key, {})
	if f.is_empty() or float(g.S.credits) < float(f.price):
		return false
	g.S.credits = float(g.S.credits) - float(f.price)
	apply_food(key)
	g.notify("%s: %s on foot for %d minutes" % [str(f.name), food_text(f), int(f.mins)], Color("#8fe07a"))
	return true

func step(dt: float):
	if float(st().fed) > 0.0:
		st().fed = maxf(0.0, float(st().fed) - dt)
	if float(st().get("sip", 0.0)) > 0.0:
		st()["sip"] = maxf(0.0, float(st().sip) - dt)
	g.needs.step(dt)

# --------------------------------------------------------------- drawing

## Write your colours into a scene's voxel tint slots.
func apply_tints(vox):
	var lk := look()
	vox.set_tint(SLOT_SUIT, Color(COLOURS[int(lk.suit_col) % COLOURS.size()]))
	var skin := Color(SKINS[int(lk.skin) % SKINS.size()])
	vox.set_tint(SLOT_SKIN, skin, skin_shade(skin))
	# a second hair colour takes the place of the shaded locks
	var two := int(lk.get("hair_col2", -1))
	vox.set_tint(SLOT_HAIR, Color(HAIR_COLOURS[int(lk.hair_col) % HAIR_COLOURS.size()]), Color(HAIR_COLOURS[two % HAIR_COLOURS.size()]) if two >= 0 else Color(0, 0, 0, 0))
	vox.set_tint(SLOT_HELMET, Color(COLOURS[int(lk.helmet_col) % COLOURS.size()]))
	vox.set_tint(SLOT_TORSO, Color(COLOURS[int(lk.torso_col) % COLOURS.size()]))

## The shaded side of a skin tone (mouth, jaw, ears): warm, never grey.
static func skin_shade(c: Color) -> Color:
	return Color(c.r * 0.88, c.g * 0.72, c.b * 0.64)

static func slot_tint(slot: int) -> Color:
	return Color(float(slot) / 255.0, 0, 0, 1)

## The sleeves, gauntlets and shoulder pads that go with a torso piece
## (armour or clothes), over its chest layer. pose: a leg pose, "aim" or
## "rifle". Anyone drawn wearing a torso piece needs this layer too.
static func put_arms(v, tor: String, pose: String, p: Vector2, face: float, tint: Color, lift: float, order: float):
	var nm := "vx_chr_arms_%s_%s" % [tor, pose]
	if v.has_sprite(nm):
		v.put(nm, p, face, 1.0, tint, lift, order)

## A picture of a dish (food.py) for its slot in the pouch or fridge.
func food_tex(key: String) -> Texture2D:
	if g == null or g.get("vworld") == null:
		return null
	return g.vworld.thumb("vx_int_food_" + key, Vector2i(80, 80), -PI * 0.5 - 0.3)

## Draw the character's layers. pose: idle, walk0, walk0h, walk1, walk1h,
## climb0, climb1, down0p ... down1 (gait.gd down_pose), sit, or weapon up: "aim" standing or "aim_<walk pose>" moving
## (the gun overhaul's walk with your gun raised). Weapon up, the drawn
## gun's hold picks the arms: "rifle" at the shoulder or "aim" (a pistol in
## both hands). "low" and "low_<walk pose>" are the same with the muzzle
## dropped: in your hands, not aiming. Your guns are drawn too: the drawn one in your hands, big
## guns slung on your back, the sidearm on your thigh. A look passed in lk
## (a site dressing you in something else) carries no guns unless it has
## "guns": [{key}] and "gun" (the drawn index, -1 for none). kick: how far
## the drawn gun has jumped back in your hands (gun_feel.gd), 0..1. spin: how
## far you have gone over, radians (tumble.gd: under 0 leaning back in a slide);
## cloth is held still then. joints: where every joint of you is (rig.gd), over the
## arms of pose (a gun up, a gun low, or "idle") standing; {} to go by the pose.
func draw(v, p: Vector2, face: float, lift: float, order: float, pose := "idle", lk := {}, kick = 0.0, spin := 0.0, joints := {}):
	if lk.is_empty() and g != null and g.get("photo") != null and g.photo.hiding_self():
		return    # photo mode: hide yourself
	var guns: Array = []
	var drawn := -1
	var own_guns := false
	var bare := false
	if lk.is_empty():
		lk = look()
		bare = bareheaded()
		guns = st().guns
		drawn = clampi(int(st().gun), 0, guns.size() - 1) if not guns.is_empty() else -1
		own_guns = true
	elif lk.get("guns") is Array:
		guns = lk.guns
		drawn = int(lk.get("gun", -1))
	var arms := ""
	var low_gun := false
	var legs := pose
	var act: Dictionary = Acts.parse(pose)      # something you are doing (acts.gd)
	if not act.is_empty():
		if not joints.is_empty():
			act.legs = "idle"             # they go where the joints have them
		legs = str(act.legs)
		if str(act.tool) != "gun":
			drawn = -1
	elif pose == "ride":
		# in the mech: hands on the controls, guns on their straps
		pose = "aim"
		legs = "idle"
		drawn = -1
	elif pose.get_slice("_", 0) == "low" and (drawn < 0 or drawn >= guns.size()):
		legs = pose.get_slice("_", 1) if pose.contains("_") else "idle"      # nothing to hold
		pose = legs
	elif pose.get_slice("_", 0) in ["aim", "low"]:
		low_gun = pose.begins_with("low")
		legs = "idle" if not pose.contains("_") else pose.get_slice("_", 1)
		var hk := str(guns[drawn].get("key", "pistol")) if drawn >= 0 and drawn < guns.size() else "pistol"
		arms = str(WEAPONS.get(hk, WEAPONS.pistol).get("hold", "pistol"))
		arms = ("lowp" if low_gun else "aim") if arms == "pistol" else ("low" if low_gun else "rifle")
	else:
		drawn = -1            # weapon down: everything on its strap
	var one: Dictionary = {}                  # a gun in your right hand alone (rig.gd)
	if joints.get("one", false) and act.is_empty() and arms != "" and drawn >= 0 and drawn < guns.size():
		one = guns[drawn]
		guns = Tumble.slung(guns, drawn)
		drawn = -1
		arms = ""
		pose = "idle"
	var posed: bool = joints.has("gun") and act.is_empty() and arms != "" and drawn >= 0 and drawn < guns.size()
	if posed:                                 # in both, wherever the joints have it
		arms = ""
		pose = "idle"
	var bname := "vx_chr_body_" + (arms + ("" if legs == "idle" else "_" + legs) if arms != "" else pose)
	if arms != "" and not v.has_sprite(bname):
		bname = "vx_chr_body_" + arms
	if not v.has_sprite(bname):
		bname = "vx_chr_body_" + legs
	var bladed: bool = str(act.get("arms", "")) == "pair"      # arms and what they hold are arc_pairs.gd's
	if not act.is_empty() and not bladed:
		bname = Acts.body_model(act)
	if not v.has_sprite(bname):
		v.put("vx_chr_player_idle", p, face, 1.0, Color(0, 0, 0, 1), lift, order)
		return
	var from: int = v.queue.size()
	if joints.is_empty():              # (joints sort themselves out)
		v.begin_group()
	if not bladed:
		v.put(bname, p, face, 1.0, slot_tint(SLOT_SUIT), lift, order)
	var marks := {from: "bodyup" if arms != "" or not act.is_empty() else "body"}
	var low := lift             # legs and arms are posed with the body
	if legs == "sit" or act.get("low", false):
		lift -= SIT_DROP
	var hands := lift if not act.is_empty() and (legs == "sit" or Acts.standing(act)) else low      # posed for standing, on a seat or the floor
	# v0.35 suit legs follow the body's legs
	var lg := str(lk.get("legs", ""))
	if lg != "":
		var lname: String = "vx_chr_legs_%s_%s" % [lg, legs] if act.is_empty() else Acts.legs_model(act, lg)
		if v.has_sprite(lname):
			marks[v.queue.size()] = "legs"
			v.put(lname, p, face, 1.0, slot_tint(SLOT_TORSO), low, order + 0.0005)
	var tor := str(lk.get("torso", ""))
	var tk := [v.get_instance_id(), "tops"]        # the feathers on your hat, the flag on your pack
	if not cloth.has(tk):
		cloth[tk] = {"you": true}
	var own: Dictionary = cloth[tk] if spin == 0.0 else {}
	if tor != "" and spin != 0.0:
		Tumble.torso(v, tor, p, face, slot_tint(SLOT_TORSO), lift, order, str(lk.get("pack", "")) != "")
		v.put(Acts.arms_model(act, tor), p, face, 1.0, slot_tint(SLOT_TORSO), hands, order + 0.0012)
	elif tor != "" and not joints.is_empty():
		Tumble.torso(v, tor, p, face, slot_tint(SLOT_TORSO), lift, order, str(lk.get("pack", "")) != "", true)
		var ck := [v.get_instance_id(), tor]
		if not cloth.has(ck):
			cloth[ck] = {}
		var at: Vector3 = Rig.shoulders(joints, face)       # what hangs from them hangs there
		Cloth.wear(v, cloth[ck], tor, p + Vector2(at.x, at.y), face + float(joints.get("cturn", 0.0)), 1.0, slot_tint(SLOT_TORSO), lift + at.z, order, "idle", Cloth.held(str(lk.get("pack", "")), Carry.slung(v, guns, drawn)), low, Rig.shoulders(joints, face, true) - at)
		if not act.is_empty():             # hands busy: at a magazine
			v.put(Acts.arms_model(act, tor), p, face, 1.0, slot_tint(SLOT_TORSO), hands, order + 0.0012)
		else:
			if arms == "":
				marks[v.queue.size()] = "sleeves" if posed else "arms"
			put_arms(v, tor, arms if arms != "" else "idle", p, face, slot_tint(SLOT_TORSO), low, order + 0.0012)
	elif tor != "":
		var ck := [v.get_instance_id(), tor]      # its cape or coat tails, swinging in this view
		if not cloth.has(ck):
			if cloth.size() > 40:
				cloth.clear()                     # views long closed
			cloth[ck] = {}
		Cloth.torso(v, cloth[ck], tor, p, face, slot_tint(SLOT_TORSO), lift, order, legs, Cloth.held(str(lk.get("pack", "")), Carry.slung(v, guns, drawn)), low, str(lk.get("pack", "")) != "")
		if act.is_empty():
			put_arms(v, tor, arms if arms != "" else Gait.arms_of(legs), p, face, slot_tint(SLOT_TORSO), low, order + 0.0012)
		elif not bladed:
			v.put(Acts.arms_model(act, tor), p, face, 1.0, slot_tint(SLOT_TORSO), hands, order + 0.0012)
	var pk := str(lk.get("pack", ""))
	if pk != "":
		Carry.put_pack(v, pk, tor, p, face, slot_tint(SLOT_TORSO), lift, order, 1.0, own)
	var held: Array = []
	if spin != 0.0 and drawn >= 0 and drawn < guns.size():
		held = [guns[drawn]]
		guns = Tumble.slung(guns, drawn)
		drawn = -1
	var guns_at: int = v.queue.size()
	var backs := []
	var hold := []
	var thigh := []
	Carry.put_guns(v, p, face, lift, order, guns, drawn, tor, pk, legs, arms if act.is_empty() else str(act.arms), 1.0, Color(0, 0, 0, 1), kick, backs, hold, thigh)
	if posed:
		for i in hold:
			marks[i] = "gun"
	for i in backs:
		marks[i] = "sling"
	for i in thigh:
		marks[i] = "holster"          # at your hip: not swung about with your chest
	var guns_to: int = v.queue.size()
	if not held.is_empty():
		Carry.put_guns(v, p, face, lift, order, held, 0, tor, pk, legs, str(act.get("arms", "")), 1.0, Color(0, 0, 0, 1), kick)
	if not one.is_empty():
		marks[v.queue.size()] = "forer"
		Carry.put_one(v, one, p, face, lift, order)
	if not act.is_empty():
		Acts.put_tool(v, act, p, face, hands, order)
	var top: int = v.queue.size()
	draw_head(v, p, face, lift, order, lk, bare, own if joints.is_empty() else {})
	for i in range(top, v.queue.size()):
		marks[i] = "head"
	v.end_group()
	if not joints.is_empty():
		Rig.joint(v, from, marks, p, face, low, order, joints)
	if spin != 0.0:
		Tumble.over(v, from, guns_at, guns_to, p, face, low, order, spin, Tumble.HIPS)

var cloth := {}                    # [voxel layer, what you wear] -> your loose cloth there (cloth.gd)

## Seated, everything above the hips sits this much lower (world units).
const SIT_DROP := 4.5

## The head: face, hair and whatever is on it. bare: leave the helmet off.
## Every layer carries the skull as an invisible stand-in (heads.py MASK),
## so they stack in one order whichever way you face.
static func draw_head(v, p: Vector2, face: float, lift: float, order: float, lk: Dictionary, bare := false, own := {}):
	var hc: Color = lk.get("hair_tint", slot_tint(int(lk.get("hair_slot", SLOT_HAIR))))      # the tints: somebody else, drawn in your world
	var sc: Color = lk.get("skin_tint", slot_tint(int(lk.get("skin_slot", SLOT_SKIN))))
	var tc: Color = lk.get("helmet_tint", slot_tint(SLOT_HELMET))
	var hel := "" if bare else str(lk.get("helmet", ""))
	if hel != "" and not OPEN_HELMETS.has(hel):
		v.put("vx_chr_neck_bare", p, face, 1.0, sc, lift, order + 0.0002)
		Cloth.topped(v, own, "vx_chr_helmet_" + hel, "helm_" + hel, p, face, tc, lift, order + 0.003)
		return
	var z := order + 0.002
	for l in FACE_LAYERS:
		var k := face_of(lk, str(l[0]))
		if k != "":
			var slot := int(l[1])
			var tn: Color = hc if slot == SLOT_HAIR else (sc if slot == SLOT_SKIN else slot_tint(slot))
			# ears that stand clear of the head poke out through the hair
			var over: bool = str(l[0]) == "ear" and EARS_OVER.has(k)
			var deep := order + 0.0026 if str(l[0]) == "mark" and MARKS_OVER.has(k) else z
			v.put("vx_chr_%s_%s" % [FACE_MODEL.get(l[0], l[0]), k], p, face, 1.0, tn, lift, order + 0.00272 if over else deep)
		z += 0.00005
	var hr := hair_of(lk)
	if hel != "" and hr != "" and TALL_HAIR.has(hr):
		hr = "buzz"
	if hr != "":
		v.put("vx_chr_hair_" + hr, p, face, 1.0, hc, lift, order + 0.0027)
	var jw := face_of(lk, "jewel")
	if jw != "":
		v.put("vx_chr_jewel_" + jw, p, face, 1.0, slot_tint(0), lift, order + 0.00275)
	var ex := face_of(lk, "extra")
	if hel != "":
		Cloth.topped(v, own, "vx_chr_helmet_" + hel, "helm_" + hel, p, face, tc, lift, order + 0.003)
	if ex != "":
		v.put("vx_chr_extra_" + ex, p, face, 1.0, tc, lift, order + (0.0028 if hel != "" else 0.0031))
