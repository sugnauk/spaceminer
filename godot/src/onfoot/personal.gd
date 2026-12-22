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
const GunFeel := preload("res://src/onfoot/gun_feel.gd")
const Acts := preload("res://src/onfoot/acts.gd")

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
const HEADS := ["round", "square", "long", "slim", "broad", "rugged"]
## Free face options (art/voxel/pipeline/heads.py): look field -> {key: name}.
## A field missing from an older save's look uses FACE_DEFAULT.
const FACE := {
	"head": {"round": "Round", "square": "Square", "long": "Long", "slim": "Slim", "broad": "Broad", "rugged": "Rugged", "oval": "Oval", "heart": "Heart", "diamond": "Diamond",
		"chiselled": "Chiselled", "heavy": "Heavy", "gaunt": "Gaunt"},
	"lid": {"open": "Open", "wide": "Wide", "narrow": "Narrow", "almond": "Almond", "sleepy": "Sleepy", "stern": "Stern", "sad": "Sad", "lashes": "Long lashes", "wink": "One eye shut"},
	"eyes": EYES,
	"eyes2": EYES_TWO,
	"nose": {"straight": "Straight", "button": "Button", "long": "Long", "broad": "Broad", "hooked": "Hooked", "broken": "Broken", "upturned": "Upturned", "sharp": "Sharp", "flat": "Flat", "bulb": "Bulbous"},
	"mouth": {"level": "Level", "smile": "Smile", "smirk": "Smirk", "frown": "Frown", "full": "Full lips", "thin": "Thin", "wide": "Wide", "grin": "Grin", "gritted": "Gritted teeth",
		"goldtooth": "Gold tooth", "open": "Shouting"},
	"ear": {"round": "Round", "small": "Small", "large": "Large", "pointed": "Pointed", "long": "Long pointed", "notched": "Notched", "chrome": "Chrome"},
	"brow": {"straight": "Straight", "arched": "Arched", "heavy": "Heavy", "stern": "Stern", "thin": "Thin", "slit": "Slit", "": "None"},
	"beard": {"": "Clean shaven", "stubble": "Stubble", "tash": "Moustache", "goatee": "Goatee", "chops": "Mutton chops", "short": "Short beard", "full": "Full beard", "long": "Long beard",
		"handlebar": "Handlebar", "braided": "Beaded plaits", "forked": "Forked beard", "soulpatch": "Soul patch", "anchor": "Anchor", "circle": "Circle beard", "wizard": "Down to the belt"},
	"detail": {"": "Smooth", "lines": "Lines", "weathered": "Weathered", "tired": "Tired eyes", "dimples": "Dimples", "hollow": "Hollow cheeks", "moles": "Moles", "blush": "Flushed",
		"vitiligo": "Pale patches", "scales": "Scales", "seams": "Synthetic seams"},
	"paint": {"": "None", "liner": "Eyeliner", "wing": "Winged liner", "smoke": "Smoky eyes", "azure": "Blue shadow", "violet": "Violet shadow", "gilt": "Gold shadow", "glitter": "Glitter", "raccoon": "Black mask",
		"redlip": "Red lips", "plumlip": "Plum lips", "blacklip": "Black lips", "pearl": "Pearl lips"},
	"mark": {"": "None", "scar": "Scar", "freckles": "Freckles", "warpaint": "War paint", "stripes": "Clan stripes", "tattoo": "Ink", "circuit": "Circuit ink", "plate": "Jaw implant",
		"claw": "Claw marks", "kohl": "Eye black", "skull": "Skull paint", "cross": "Crossed scars", "burn": "Burns", "tribal": "Raider ink", "barcode": "Barcode", "star": "Gold star",
		"web": "Web ink", "halfred": "Half red", "tears": "Tear ink", "visorband": "White band", "runes": "Glowing runes"},
	"jewel": {"": "None", "hoops": "Gold hoops", "bighoops": "Big hoops", "stud": "Studs", "cuffs": "Ear cuffs", "nosering": "Nose ring", "septum": "Septum ring", "browring": "Brow ring",
		"lipring": "Lip ring", "chain": "Nose chain", "spikes": "Spikes", "tusks": "Tusks"},
	"extra": {"": "None", "glasses": "Glasses", "shades": "Shades", "monocle": "Monocle", "patch": "Eye patch", "optic": "Optic band", "goggles": "Goggles", "headset": "Headset", "respirator": "Respirator",
		"scarf": "Face scarf", "lens": "Targeting eye"},
}
const EYES := {"brown": "Brown", "dark": "Near black", "hazel": "Hazel", "honey": "Honey", "green": "Green", "moss": "Moss", "teal": "Teal", "blue": "Blue", "ice": "Ice blue", "grey": "Grey",
	"violet": "Violet", "crimson": "Crimson", "odd": "Odd eyes", "amber": "Amber implant", "cyan": "Cyan implant", "red": "Red implant", "neon": "Green implant"}
## The right eye alone, when it differs from the pair.
const EYES_TWO := {"": "Same as the other", "brown": "Brown", "dark": "Near black", "hazel": "Hazel", "honey": "Honey", "green": "Green", "moss": "Moss", "teal": "Teal", "blue": "Blue",
	"ice": "Ice blue", "grey": "Grey", "violet": "Violet", "crimson": "Crimson", "amber": "Amber implant", "cyan": "Cyan implant", "red": "Red implant", "neon": "Green implant"}
const FACE_DEFAULT := {"head": "round", "lid": "open", "eyes": "brown", "eyes2": "", "nose": "straight", "mouth": "level", "ear": "round", "brow": "straight", "beard": "", "detail": "", "paint": "",
	"mark": "", "jewel": "", "extra": ""}
## Fields whose models go by another name: vx_chr_<name>_<key>.
const FACE_MODEL := {"head": "skin", "eyes2": "eyer"}
## The layers of a face in drawing order, up to the hair: [field, colour slot (0: its own colours)].
const FACE_LAYERS := [["head", SLOT_SKIN], ["ear", SLOT_SKIN], ["nose", SLOT_SKIN], ["mouth", SLOT_SKIN], ["detail", SLOT_SKIN], ["paint", 0], ["mark", 0], ["eyes", 0], ["eyes2", 0],
	["lid", SLOT_SKIN], ["brow", SLOT_HAIR], ["beard", SLOT_HAIR]]
## What a saved look keeps: your face, hair and their colours, not clothes.
const EARS_OVER := ["pointed", "long", "chrome"]
const LOOK_FIELDS := ["head", "lid", "eyes", "eyes2", "nose", "mouth", "ear", "brow", "beard", "detail", "paint", "mark", "jewel", "extra", "hair", "hair_col", "hair_col2", "skin"]
const LOOKS_MAX := 12

## Catalogues: key -> {name, price, ...}. "" is always owned (none).
const HAIR := {
	"": {"name": "Shaved", "price": 0}, "buzz": {"name": "Buzz cut", "price": 40}, "crop": {"name": "Crop", "price": 60},
	"mohawk": {"name": "Mohawk", "price": 90}, "long": {"name": "Long", "price": 90}, "bun": {"name": "Bun", "price": 70},
	"braids": {"name": "Braids", "price": 120}, "fade": {"name": "Flat top fade", "price": 80}, "slick": {"name": "Slicked back", "price": 80},
	"side": {"name": "Side sweep", "price": 90}, "undercut": {"name": "Undercut", "price": 100}, "spikes": {"name": "Spikes", "price": 90},
	"curls": {"name": "Curls", "price": 100}, "afro": {"name": "Afro", "price": 110}, "bob": {"name": "Bob", "price": 100},
	"pony": {"name": "Ponytail", "price": 90}, "topknot": {"name": "Topknot", "price": 90}, "dreads": {"name": "Dreadlocks", "price": 130},
	"captain": {"name": "Captain's tail", "price": 140}, "waves": {"name": "Swept mane", "price": 140}, "curtains": {"name": "Curtains", "price": 90},
	"pomp": {"name": "Pompadour", "price": 120}, "mullet": {"name": "Mullet", "price": 70}, "cornrows": {"name": "Cornrows", "price": 130},
	"pigtails": {"name": "Pigtails", "price": 90}, "liberty": {"name": "Liberty spikes", "price": 150},
	"pixie": {"name": "Pixie", "price": 80}, "shag": {"name": "Shag", "price": 90}, "wolf": {"name": "Wolf cut", "price": 120}, "bowl": {"name": "Bowl cut", "price": 40},
	"emo": {"name": "Long fringe", "price": 100}, "hime": {"name": "Straight and level", "price": 130}, "spacebuns": {"name": "Space buns", "price": 120},
	"highpony": {"name": "High ponytail", "price": 110}, "halfup": {"name": "Half up", "price": 120}, "sidebraid": {"name": "Side plait", "price": 130}, "viking": {"name": "Raider plait", "price": 160},
	"fauxhawk": {"name": "Faux hawk", "price": 100}, "twists": {"name": "Twists", "price": 110}, "ringlets": {"name": "Ringlets", "price": 140}, "flow": {"name": "Swept back", "price": 110},
	"bigwave": {"name": "Big wave", "price": 150}, "receding": {"name": "Receding", "price": 20}, "tonsure": {"name": "Bald on top", "price": 20}, "crown": {"name": "Crown plait", "price": 150},
	"warhawk": {"name": "War hawk", "price": 200},
}
## Styles too tall for a hat: they show as a buzz cut under one.
const TALL_HAIR := ["mohawk", "afro", "spikes", "topknot", "curls", "fade", "undercut", "side", "pomp", "liberty", "spacebuns", "highpony", "halfup", "fauxhawk", "twists", "bigwave", "crown", "warhawk", "viking"]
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
## Personal weapons (gun overhaul, v0.165). Every gun has its own voxel
## model (art/voxel/pipeline/guns.py: vx_gun_<key> on its side for shop
## cards, vx_chr_gun_<key> in your hands, vx_chr_gunback_<key> slung on
## your back, vx_chr_gunhip_<key> holstered) and its own bullets, firing
## pattern, flash and sound (stations/derelict.gd fire()).
##  cls    - "big" (a primary: carried on your back) or "side" (a sidearm:
##           holstered on your thigh). You carry one sidearm and one big
##           gun, two with a weapon-mount backpack (suits.gd PACKS guns).
##  hold   - "rifle" (at the shoulder) or "pistol" (out in both hands)
##  dmg per shot (per pellet), rate (shots a second; bursts a second for
##  "burst"), spread (radians), mag, reload (s), range (wu), pellets.
##  fire   - semi / auto / burst (burst_n shots, burst_gap s apart) /
##           pump (slow, racks the slide between shots) / spin (rate climbs
##           from rate0 to rate over spin_t s of held fire) / charge
##  shot   - how a round looks: tracer, needle, slug, pellet, beam, plasma,
##           bolt, grenade
##  speed  - round speed (wu/s); kick: spread bloom per shot (sustained fire
##           opens the cone up); shake: screen kick per shot; flash: muzzle
##           flash size; casing: brass / shell / "" (what ejects); sfx
##  pierce - targets a round passes through; knock: shove on a hit (wu);
##  blast  - grenade blast radius; slow: move speed while firing
##  maker, desc: the shop card.
const WEAPONS := {
	# sidearms
	"pistol": {"name": "Kessler P9", "maker": "Kessler Arms", "cls": "side", "hold": "pistol", "price": 300, "dmg": 14.0, "rate": 3.2, "spread": 0.05, "mag": 12, "reload": 1.1, "range": 360.0, "pellets": 1,
		"fire": "semi", "shot": "tracer", "speed": 950.0, "kick": 0.15, "shake": 0.04, "flash": 5.0, "casing": "brass", "sfx": "gun_light", "col": "#ffd27a",
		"desc": "Reliable service pistol. Quick to draw, quick to reload."},
	"revolver": {"name": "Kessler Hammer .50", "maker": "Kessler Arms", "cls": "side", "hold": "pistol", "price": 950, "dmg": 38.0, "rate": 1.5, "spread": 0.03, "mag": 6, "reload": 2.2, "range": 430.0, "pellets": 1,
		"fire": "semi", "shot": "slug", "speed": 1150.0, "kick": 0.6, "shake": 0.2, "flash": 9.0, "casing": "", "sfx": "gun_heavy", "col": "#fff0c8", "pierce": 1, "knock": 6.0,
		"desc": "Six heavy slugs that punch through the first body they hit."},
	"machpistol": {"name": "Optimus Wasp", "maker": "Optimus", "cls": "side", "hold": "pistol", "price": 750, "dmg": 9.0, "rate": 2.6, "spread": 0.09, "mag": 21, "reload": 1.3, "range": 300.0, "pellets": 1,
		"fire": "burst", "burst_n": 3, "burst_gap": 0.055, "shot": "needle", "speed": 980.0, "kick": 0.22, "shake": 0.05, "flash": 5.0, "casing": "brass", "sfx": "gun_light", "col": "#ffcf4a",
		"desc": "Three-round bursts from a pocket-sized frame."},
	# big guns
	"smg": {"name": "Hornet SMG", "maker": "Kessler Arms", "cls": "big", "hold": "rifle", "price": 1400, "dmg": 8.0, "rate": 11.0, "spread": 0.09, "mag": 36, "reload": 1.6, "range": 300.0, "pellets": 1,
		"fire": "auto", "shot": "needle", "speed": 1000.0, "kick": 0.09, "shake": 0.03, "flash": 5.0, "casing": "brass", "sfx": "gun_smg", "col": "#9fe8ff",
		"desc": "A hose of fast needles. The cone opens up the longer you hold it."},
	"rifle": {"name": "Lancer assault rifle", "maker": "Kessler Arms", "cls": "big", "hold": "rifle", "price": 3200, "dmg": 21.0, "rate": 6.0, "spread": 0.03, "mag": 30, "reload": 2.0, "range": 540.0, "pellets": 1,
		"fire": "auto", "shot": "tracer", "speed": 1100.0, "kick": 0.12, "shake": 0.06, "flash": 7.0, "casing": "brass", "sfx": "gun_rifle", "col": "#ffae4a",
		"desc": "Steady automatic fire at any range. The all-rounder."},
	"shotgun": {"name": "Breacher pump shotgun", "maker": "Rustbanner", "cls": "big", "hold": "rifle", "price": 2400, "dmg": 9.0, "rate": 1.1, "spread": 0.3, "mag": 6, "reload": 2.6, "range": 230.0, "pellets": 9,
		"fire": "pump", "shot": "pellet", "speed": 820.0, "kick": 0.0, "shake": 0.35, "flash": 14.0, "casing": "shell", "sfx": "gun_shotgun", "col": "#ffcf8a", "knock": 9.0,
		"desc": "A cone of nine pellets that knocks people off their feet up close."},
	"dmr": {"name": "Corvane Longshot", "maker": "Corvane", "cls": "big", "hold": "rifle", "price": 4200, "dmg": 62.0, "rate": 1.0, "spread": 0.008, "mag": 8, "reload": 2.4, "range": 900.0, "pellets": 1,
		"fire": "semi", "shot": "beam", "speed": 2600.0, "kick": 0.7, "shake": 0.22, "flash": 10.0, "casing": "brass", "sfx": "gun_dmr", "col": "#bff4ff", "pierce": 1, "laser": true,
		"desc": "Marksman rifle: one hard shot a second that crosses a room and passes through."},
	"lmg": {"name": "WarTech Mauler LMG", "maker": "WarTech", "cls": "big", "hold": "rifle", "price": 5400, "dmg": 15.0, "rate": 13.0, "rate0": 4.0, "spin_t": 0.9, "spread": 0.07, "mag": 90, "reload": 3.6, "range": 480.0, "pellets": 1,
		"fire": "spin", "shot": "tracer", "speed": 1050.0, "kick": 0.035, "shake": 0.07, "flash": 8.0, "casing": "brass", "sfx": "gun_lmg", "col": "#ff8a4a", "slow": 0.7, "heavy": true,
		"desc": "Spins up into a wall of fire. Slow to move with, slower to reload."},
	"launcher": {"name": "Optimus Thumper", "maker": "Optimus", "cls": "big", "hold": "rifle", "price": 6200, "dmg": 70.0, "rate": 0.9, "spread": 0.02, "mag": 4, "reload": 3.0, "range": 460.0, "pellets": 1,
		"fire": "semi", "shot": "grenade", "speed": 520.0, "kick": 0.0, "shake": 0.25, "flash": 9.0, "casing": "", "sfx": "gun_thump", "col": "#ffb347", "blast": 64.0, "heavy": true,
		"desc": "Lobs a grenade that bursts where it lands. Clears cover, and anyone behind it."},
	"energy": {"name": "Voidcaster", "maker": "Relic", "cls": "big", "hold": "rifle", "price": 0, "dmg": 40.0, "rate": 2.2, "spread": 0.02, "mag": 10, "reload": 1.8, "range": 600.0, "pellets": 1, "rare": true,
		"fire": "semi", "shot": "plasma", "speed": 700.0, "kick": 0.2, "shake": 0.08, "flash": 9.0, "casing": "", "sfx": "gun_plasma", "col": "#c07aff",
		"desc": "A relic plasma caster. Slow glowing bolts that hit very hard."},
	# v0.26 unique weapons: crafted from blueprints only (src/careers/crafting.gd).
	# bounce: wall ricochets; charge: seconds of held fire for a full charge
	# (charge_k extra damage) and pierce: targets a shot passes through;
	# burst: seconds before the slug splits into frags; leech: share of
	# damage dealt that comes back as health.
	"caromel": {"name": "Corvane Caromel", "maker": "Corvane", "cls": "side", "hold": "pistol", "price": 0, "dmg": 16.0, "rate": 3.2, "spread": 0.04, "mag": 14, "reload": 1.1, "range": 460.0, "pellets": 1, "rare": true, "craft": true, "bounce": 2, "col": "#ffb36a",
		"fire": "semi", "shot": "tracer", "speed": 950.0, "kick": 0.15, "shake": 0.04, "flash": 5.0, "casing": "brass", "sfx": "gun_light", "desc": "Rounds ricochet off walls twice."},
	"arc9": {"name": "Helix Arc-9", "maker": "Helix", "cls": "big", "hold": "rifle", "price": 0, "dmg": 30.0, "rate": 1.6, "spread": 0.01, "mag": 8, "reload": 2.2, "range": 650.0, "pellets": 1, "rare": true, "craft": true, "charge": 1.2, "charge_k": 1.2, "pierce": 2, "col": "#7fe6ff",
		"fire": "charge", "shot": "bolt", "speed": 1600.0, "kick": 0.3, "shake": 0.12, "flash": 8.0, "casing": "", "sfx": "gun_plasma", "desc": "Charges between shots for up to 2.2x damage; every bolt punches through two targets."},
	"scatterhawk": {"name": "WarTech Scatterhawk", "maker": "WarTech", "cls": "big", "hold": "rifle", "price": 0, "dmg": 9.0, "rate": 2.5, "spread": 0.05, "mag": 16, "reload": 1.8, "range": 380.0, "pellets": 1, "rare": true, "craft": true, "burst": 0.16, "frags": 6, "col": "#ff6a4a",
		"fire": "semi", "shot": "slug", "speed": 900.0, "kick": 0.2, "shake": 0.1, "flash": 8.0, "casing": "shell", "sfx": "gun_rifle", "desc": "Flechette slugs that burst into six fragments a short way out."},
	"leech": {"name": "Umbra Leech", "maker": "Umbra", "cls": "big", "hold": "rifle", "price": 0, "dmg": 7.0, "rate": 10.0, "spread": 0.1, "mag": 40, "reload": 1.5, "range": 300.0, "pellets": 1, "rare": true, "craft": true, "leech": 0.15, "col": "#b06aff",
		"fire": "auto", "shot": "needle", "speed": 1000.0, "kick": 0.08, "shake": 0.03, "flash": 5.0, "casing": "brass", "sfx": "gun_smg", "desc": "Every hit drains a little health back to you."},
	# one of a kind: taken off the target of a story's finale (story_finale.gd)
	"maul": {"name": "Teague's Maul", "maker": "Rustbanner", "cls": "big", "hold": "rifle", "price": 0, "dmg": 13.0, "rate": 1.9, "spread": 0.2, "mag": 10, "reload": 2.2, "range": 300.0, "pellets": 9, "rare": true, "unique": true, "knock": 16.0, "col": "#ff6a3a",
		"fire": "auto", "shot": "pellet", "speed": 900.0, "kick": 0.05, "shake": 0.4, "flash": 16.0, "casing": "shell", "sfx": "gun_shotgun", "desc": "The outcast Warmaster's own twin-drum shotgun. It fires as fast as you can hold on, and nobody stays standing."},
	"reliquary": {"name": "The Reliquary Lance", "maker": "Relic", "cls": "big", "hold": "rifle", "price": 0, "dmg": 46.0, "rate": 1.9, "spread": 0.006, "mag": 12, "reload": 2.0, "range": 900.0, "pellets": 1, "rare": true, "unique": true, "pierce": 4, "leech": 0.05, "col": "#c9a0ff",
		"fire": "semi", "shot": "beam", "speed": 2600.0, "kick": 0.3, "shake": 0.16, "flash": 12.0, "casing": "", "sfx": "gun_plasma", "laser": true, "desc": "The Archivist's relic lance. One beam goes through everyone in the room and gives a little of it back to you."},
}
## Shop order: sidearms, then big guns from light to heavy.
const WEAPON_ORDER := ["pistol", "machpistol", "revolver", "smg", "shotgun", "rifle", "dmr", "lmg", "launcher"]
## Inventory slots a spare gun takes in your pack.
const GUN_SIZE := {"side": 2, "big": 4}
const RARITY := ["common", "rare", "epic", "relic"]
const RARITY_MULT := [1.0, 1.15, 1.32, 1.55]
const RARITY_COL := ["#c8c8c8", "#4aa8ff", "#b06aff", "#ffcf4a"]
## Food (v0.25): a small fight buff on foot for a while: dmg (+gun
## damage), spd (+move speed), cut (less damage taken). Every meal also
## patches up injuries (heal). Only the last meal counts. Shops stage 3:
## food is stamina, not health (that's medpens): eating refills stam
## stamina at once, and while fed your stamina fills higher and faster.
const FOODS := {
	"noodles": {"name": "Belt noodles", "price": 25, "stam": 40.0, "mins": 10.0, "heal": 30.0},
	"skewers": {"name": "Grav-grill skewers", "price": 40, "stam": 50.0, "mins": 12.0, "dmg": 0.05},
	"tea": {"name": "Spice tea", "price": 15, "stam": 20.0, "mins": 20.0, "cut": 0.03},
	"coffee": {"name": "Long-haul coffee", "price": 20, "stam": 20.0, "mins": 15.0, "spd": 0.10},
	"bun": {"name": "Hab-bakery bun", "price": 18, "stam": 30.0, "mins": 15.0, "heal": 20.0},
	"hotpot": {"name": "Miner's hotpot", "price": 55, "stam": 90.0, "mins": 18.0, "cut": 0.04},
	"ribs": {"name": "Smoked belt ribs", "price": 60, "stam": 70.0, "mins": 12.0, "dmg": 0.10},
	"sour": {"name": "Void sour", "price": 40, "stam": 15.0, "mins": 8.0, "spd": 0.14, "cut": -0.05},
	"ration": {"name": "Hot ration box", "price": 35, "stam": 75.0, "mins": 15.0, "cut": 0.05},
	"burger": {"name": "Mass-driver burger", "price": 45, "stam": 60.0, "mins": 12.0, "dmg": 0.08},
	"brew": {"name": "Slag-pit stout", "price": 30, "stam": 25.0, "mins": 10.0, "dmg": 0.12, "spd": -0.05},
	"fizz": {"name": "Ion fizz", "price": 18, "stam": 20.0, "mins": 10.0, "spd": 0.08},
	# local dishes: only at their culture's noodle bars
	"orbit_tea": {"name": "Concord orbit tea", "price": 60, "stam": 45.0, "mins": 30.0, "local": true, "cut": 0.05},
	"scrap_stew": {"name": "Rustbanner scrap stew", "price": 20, "stam": 75.0, "mins": 8.0, "local": true, "heal": 40.0},
	"hive_jelly": {"name": "Vharr hive jelly", "price": 90, "stam": 100.0, "mins": 15.0, "local": true, "spd": 0.06},
	"port_dumplings": {"name": "Free-port dumplings", "price": 35, "stam": 55.0, "mins": 14.0, "local": true, "dmg": 0.06},
	# the Oruun kitchen (oruun_quarter.gd): long, gentle meals
	"chime_bowl": {"name": "Chime-fruit bowl", "price": 45, "stam": 60.0, "mins": 25.0, "local": true, "spd": 0.05, "cut": 0.02},
	"lownote_broth": {"name": "Low-note broth", "price": 55, "stam": 85.0, "mins": 25.0, "local": true, "cut": 0.05},
	"sunroot_cakes": {"name": "Sunroot cakes", "price": 30, "stam": 50.0, "mins": 20.0, "local": true, "dmg": 0.05},
	# v0.25: grown in your base's hydroponics garden, never sold
	"greens": {"name": "Base-grown greens", "price": 0, "stam": 30.0, "mins": 15.0, "local": true},
	# v0.26 galley meals: cooked from food packs (crafting.gd), never sold.
	# Stronger and longer than anything off a stall, and they mix buffs.
	"stirfry": {"name": "Garden stir-fry", "price": 0, "stam": 75.0, "mins": 30.0, "local": true, "meal": true, "heal": 50.0, "cut": 0.06},
	"powerbowl": {"name": "Spacer's power bowl", "price": 0, "stam": 60.0, "mins": 30.0, "local": true, "meal": true, "dmg": 0.10, "spd": 0.08},
	"habstew": {"name": "Hab stew", "price": 0, "stam": 100.0, "mins": 40.0, "local": true, "meal": true, "heal": 60.0, "cut": 0.10},
	"navbreakfast": {"name": "Navigator's breakfast", "price": 0, "stam": 50.0, "mins": 35.0, "local": true, "meal": true, "spd": 0.15},
	"brawler": {"name": "Brawler's feast", "price": 0, "stam": 100.0, "mins": 30.0, "local": true, "meal": true, "dmg": 0.15},
	# ... from game meat (src/planets/hunting.gd)
	"huntroast": {"name": "Hunter's roast", "price": 0, "stam": 100.0, "mins": 40.0, "local": true, "meal": true, "dmg": 0.12, "heal": 50.0},
	"gamestew": {"name": "Trapper's stew", "price": 0, "stam": 90.0, "mins": 45.0, "local": true, "meal": true, "cut": 0.08, "spd": 0.06},
}
## Shops stage 3: stamina on foot. Sprinting and dodge rolls spend it and
## it comes back on its own: to STAMINA_MAX and quickly while you're fed,
## only to STAMINA_HUNGRY and slowly when you're not. Eat from your pouch
## on the go (the eat key) to refill it.
const STAMINA_MAX := 100.0
const STAMINA_HUNGRY := 60.0
const STAMINA_REGEN := 14.0       # per second, fed
const STAMINA_REGEN_HUNGRY := 6.0
const STAMINA_DELAY := 0.9        # s after spending before it comes back
const SPRINT_MULT := 1.45
const SPRINT_DRAIN := 20.0        # per second
const ROLL_STAMINA := 22.0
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
			"legs": "", "pack": "", "eyes": "brown", "brow": "straight", "beard": "", "mark": "", "extra": "", "bare": false},
		"owned": {"hair": ["", "buzz", "crop"], "helmet": ["", "classic", "dome"], "torso": [""], "legs": [""], "pack": [""]},
		"guns": [{"key": "pistol", "r": 0}], "gun": 0, "stowed": [], "medpens": 2, "grenades": 2, "fed": 0.0, "fed_key": "", "carry": []}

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
# to that piece's design for good (st().mk, "slot:set" -> Mk), so losing the
# piece in the field and finding or buying it again keeps its Mk. The shop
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

## What the perk of the torso you wear adds to a stat (suits.gd PERKS), else 0.
func perk(stat: String) -> float:
	return float(Suits.perk_of(str(look().get("torso", ""))).get(stat, 0.0))

func grenade_max() -> int:
	return GRENADE_MAX + int(perk("nades"))

func medpen_heal() -> float:
	return MEDPEN_HEAL * (1.0 + perk("heal"))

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
	if it.is_empty() or it.get("rare", false):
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

## Drop a piece from what you own (lost in a body box, sold, ...). Takes it
## off first if you wear it.
func ungrant(slot: String, key: String):
	if key == "":
		return
	if str(look().get(slot, "")) == key:
		look()[slot] = ""
	(st().owned.get(slot, []) as Array).erase(key)

func wear(slot: String, key: String) -> bool:
	if not owns(slot, key):
		return false
	if slot == "pack" and not pack_fits(key):
		if g != null:
			g.notify("The %s needs a %s or heavier core" % [str(info("pack", key).get("name", key)), Suits.CLASS_NAMES[piece_class("pack", key)].to_lower()], Color("#ff8a4a"))
		return false
	look()[slot] = key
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
	return k if FACE[field].has(k) else str(FACE_DEFAULT[field])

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
	return g.scenes.in_mode() and str(g.scenes.mode) in ["station_interior", "sales_hall", "ship_aboard"]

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
	var w := 0.0
	var lk := look()
	for sl in ["helmet", "torso", "legs", "pack"]:
		var k := str(lk.get(sl, ""))
		if Suits.is_set(k) or Suits.is_pack(k):
			w += float(piece_class(sl, k)) * float(Suits.WEIGHT[sl])
	var legacy := float(TORSO.get(str(lk.get("torso", "")), {}).get("speed", 1.0))
	return (Suits.SPEED_BASE - Suits.SPEED_PER * w) * legacy * (1.0 + perk("spd"))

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
	return n

## The buff your last meal gives while it lasts (dmg, spd or cut), else 0.
func food_buff(stat: String) -> float:
	if float(st().fed) <= 0.0:
		return 0.0
	return float(FOODS.get(str(st().get("fed_key", "")), {}).get(stat, 0.0))

## What a running stim adds (boosts.gd), else 0.
func boost(stat: String) -> float:
	return g.boosts.buff(stat) if g != null and g.get("boosts") != null else 0.0

## Everything adding to the damage you do: your meal and a stim.
func dmg_mult() -> float:
	return 1.0 + food_buff("dmg") + boost("dmg")

## A dish's effect as a short line: "+40 stamina, +10% speed".
static func food_text(f: Dictionary) -> String:
	var parts: Array = ["+%d stamina" % int(f.get("stam", 0))]
	if float(f.get("dmg", 0.0)) != 0.0:
		parts.append("%+d%% gun damage" % int(round(float(f.dmg) * 100.0)))
	if float(f.get("spd", 0.0)) != 0.0:
		parts.append("%+d%% speed" % int(round(float(f.spd) * 100.0)))
	if float(f.get("cut", 0.0)) != 0.0:
		parts.append("%d%% %s damage taken" % [absi(int(round(float(f.cut) * 100.0))), "less" if float(f.cut) > 0.0 else "more"])
	return ", ".join(parts)

## Eat a dish now: its buff for its minutes (a scene on foot refills your
## stamina by its stam); patches injuries.
func apply_food(key: String):
	var f: Dictionary = FOODS.get(key, {})
	st().fed = float(f.get("mins", 0.0)) * 60.0
	st()["fed_key"] = key
	st().erase("fed_hp")
	var rl = g.get("roles")
	if rl != null and rl.has_method("injury") and rl.injury() > 0.0:
		rl.set_injury(rl.injury() - float(f.get("heal", float(f.get("stam", 0.0)))))

## Stamina fills to this while fed, less when not.
func stamina_cap() -> float:
	return (STAMINA_MAX if float(st().get("fed", 0.0)) > 0.0 else STAMINA_HUNGRY) * (1.0 + perk("stam"))

func stamina_regen() -> float:
	return (STAMINA_REGEN if float(st().get("fed", 0.0)) > 0.0 else STAMINA_REGEN_HUNGRY) * (1.0 + perk("stam_rate"))

func max_shield() -> float:
	return float(info("helmet", str(look().get("helmet", ""))).get("shield", 0.0)) * (1.0 + perk("shield"))

func gun() -> Dictionary:
	var gs: Array = st().guns
	if gs.is_empty():
		return {"key": "pistol", "r": 0}
	return gs[clampi(int(st().gun), 0, gs.size() - 1)]

## A weapon's stats with its rarity applied.
func gun_stats(gd: Dictionary) -> Dictionary:
	var base: Dictionary = WEAPONS.get(str(gd.key), WEAPONS.pistol).duplicate()
	var m: float = RARITY_MULT[clampi(int(gd.get("r", 0)), 0, 3)]
	base.dmg = float(base.dmg) * m * dmg_mult()
	base.reload = float(base.reload) * (1.0 - boost("reload")) * (1.0 - perk("reload"))
	base.spread = float(base.spread) * (1.0 - boost("spread")) * (1.0 - perk("spread"))
	base.mag = int(round(float(base.mag) * (1.0 + (m - 1.0) * 0.5)))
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
	if int(base.mag) >= 5:               # a couple of rounds a load stays a couple
		base.mag = ceili(float(base.mag) * (1.0 + perk("mag")))
	return base

func gun_name(gd: Dictionary) -> String:
	var r := clampi(int(gd.get("r", 0)), 0, 3)
	var made := ""
	if str(gd.get("make", "")) != "" and g != null and g.get("sites") != null:
		made = g.sites.capitals.makes.prefix(str(gd.make)) + " "
	return ("" if r == 0 else RARITY[r].capitalize() + " ") + made + str(WEAPONS.get(str(gd.key), WEAPONS.pistol).name)

func buy_gun(key: String) -> bool:
	var w: Dictionary = WEAPONS.get(key, {})
	if w.is_empty() or w.get("rare", false):
		return false
	for gd in st().guns:
		if str(gd.key) == key and int(gd.get("r", 0)) == 0:
			st().gun = st().guns.find(gd)
			return true
	if float(g.S.credits) < float(w.price):
		g.notify("Not enough credits", Color("#ff8a4a"))
		return false
	var lo = g.get("loadout")
	if lo != null and not lo.can_carry(key) and not lo.ship_room_gun():
		g.notify("No room: your loadout, inventory and weapon wall are full", Color("#ff8a4a"))
		return false
	g.S.credits = float(g.S.credits) - float(w.price)
	var where := add_gun(key, 0)
	if where == "loadout":
		for i in range(st().guns.size()):
			if str(st().guns[i].key) == key:
				st().gun = i
	g.notify("Bought: %s%s" % [str(w.name), {"loadout": "", "stowed": " (stowed in your inventory)", "ship": " (sent to your ship's weapon wall)"}.get(where, "")], Color("#8fe07a"))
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

func buy_medpen() -> bool:
	if int(st().medpens) >= MEDPEN_MAX or float(g.S.credits) < MEDPEN_PRICE:
		return false
	g.S.credits = float(g.S.credits) - MEDPEN_PRICE
	st().medpens = int(st().medpens) + 1
	return true

## A spare magazine's price: a share of its gun's price (rare and crafted
## guns, which have none, pay a flat price).
func mag_price(key: String) -> float:
	var w: Dictionary = WEAPONS.get(key, {})
	if w.is_empty() or float(w.get("price", 0)) <= 0.0:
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
## both hands). Your guns are drawn too: the drawn one in your hands, big
## guns slung on your back, the sidearm on your thigh. A look passed in lk
## (a site dressing you in something else) carries no guns unless it has
## "guns": [{key}] and "gun" (the drawn index, -1 for none). kick: how far
## the drawn gun has jumped back in your hands (gun_feel.gd), 0..1.
func draw(v, p: Vector2, face: float, lift: float, order: float, pose := "idle", lk := {}, kick := 0.0):
	if lk.is_empty() and g != null and g.get("photo") != null and g.photo.hiding_self():
		return    # photo mode: hide yourself
	var guns: Array = []
	var drawn := -1
	var bare := false
	if lk.is_empty():
		lk = look()
		bare = bareheaded()
		guns = st().guns
		drawn = clampi(int(st().gun), 0, guns.size() - 1) if not guns.is_empty() else -1
	elif lk.get("guns") is Array:
		guns = lk.guns
		drawn = int(lk.get("gun", -1))
	var arms := ""
	var legs := pose
	var act: Dictionary = Acts.parse(pose)      # something you are doing (acts.gd)
	if not act.is_empty():
		legs = str(act.legs)
		if str(act.tool) != "gun":
			drawn = -1
	elif pose == "ride":
		# in the mech: hands on the controls, guns on their straps
		pose = "aim"
		legs = "idle"
		drawn = -1
	elif pose == "aim" or pose.begins_with("aim_"):
		legs = "idle" if pose == "aim" else pose.substr(4)
		var hk := str(guns[drawn].get("key", "pistol")) if drawn >= 0 and drawn < guns.size() else "pistol"
		arms = str(WEAPONS.get(hk, WEAPONS.pistol).get("hold", "pistol"))
		arms = "aim" if arms == "pistol" else "rifle"
	else:
		drawn = -1            # weapon down: everything on its strap
	var bname := "vx_chr_body_" + (arms + ("" if legs == "idle" else "_" + legs) if arms != "" else pose)
	if arms != "" and not v.has_sprite(bname):
		bname = "vx_chr_body_" + arms
	if not v.has_sprite(bname):
		bname = "vx_chr_body_" + legs
	if not act.is_empty():
		bname = Acts.body_model(act)
	if not v.has_sprite(bname):
		v.put("vx_chr_player_idle", p, face, 1.0, Color(0, 0, 0, 1), lift, order)
		return
	v.put(bname, p, face, 1.0, slot_tint(SLOT_SUIT), lift, order)
	var low := lift             # legs and arms are posed with the body
	if pose == "sit" or act.get("low", false):
		lift -= SIT_DROP
	# v0.35 suit legs follow the body's legs
	var lg := str(lk.get("legs", ""))
	if lg != "":
		var lname: String = "vx_chr_legs_%s_%s" % [lg, legs] if act.is_empty() else Acts.legs_model(act, lg)
		if v.has_sprite(lname):
			v.put(lname, p, face, 1.0, slot_tint(SLOT_TORSO), low, order + 0.0005)
	var tor := str(lk.get("torso", ""))
	if tor != "":
		Suits.put_torso(v, tor, p, face, slot_tint(SLOT_TORSO), lift, order + 0.001)
		if act.is_empty():
			put_arms(v, tor, arms if arms != "" else Gait.arms_of(legs), p, face, slot_tint(SLOT_TORSO), low, order + 0.0012)
		else:
			v.put(Acts.arms_model(act, tor), p, face, 1.0, slot_tint(SLOT_TORSO), low, order + 0.0012)
	var pk := str(lk.get("pack", ""))
	if pk != "":
		# facing the camera the pack is behind you: draw it under the body
		var off := Vector2.from_angle(face) * -0.5 * float(Suits.BACK_DEPTH.get(tor, 0.0))
		v.put("vx_chr_pack_" + pk, p + off, face, 1.0, slot_tint(SLOT_TORSO), lift, order + (0.0015 if sin(face) <= 0.15 else -0.0003))
	draw_guns(v, p, face, lift, order, guns, drawn, pk, kick)
	if not act.is_empty():
		Acts.put_tool(v, act, p, face, low, order)
	draw_head(v, p, face, lift, order, lk, bare)

## Seated, everything above the hips sits this much lower (world units).
const SIT_DROP := 4.5

## The head: face, hair and whatever is on it. bare: leave the helmet off.
## Every layer carries the skull as an invisible stand-in (heads.py MASK),
## so they stack in one order whichever way you face.
static func draw_head(v, p: Vector2, face: float, lift: float, order: float, lk: Dictionary, bare := false):
	var hc := slot_tint(SLOT_HAIR)
	var hel := "" if bare else str(lk.get("helmet", ""))
	if hel != "" and not OPEN_HELMETS.has(hel):
		v.put("vx_chr_skin_" + face_of(lk, "head"), p, face, 1.0, slot_tint(SLOT_SKIN), lift, order + 0.0002)
		v.put("vx_chr_helmet_" + hel, p, face, 1.0, slot_tint(SLOT_HELMET), lift, order + 0.003)
		return
	var z := order + 0.002
	var set_key := str(lk.get("torso", ""))
	var hero := str(lk.get("hero", ""))
	if hero != "":                             # a whole head made by hand (hero_heads.py): face, then hair and beard
		v.put("vx_chr_hero_" + hero, p, face, 1.0, slot_tint(SLOT_SKIN), lift, z)
		if Suits.SETS.has(set_key) and not bool(lk.get("no_gear", false)):
			v.put("vx_chr_gear_" + set_key, p, face, 1.0, slot_tint(SLOT_HELMET), lift, z + 0.00005)
		v.put("vx_chr_herohair_" + hero, p, face, 1.0, hc, lift, z + 0.0001)
		if hel != "":
			v.put("vx_chr_helmet_" + hel, p, face, 1.0, slot_tint(SLOT_HELMET), lift, order + 0.003)
		return
	for l in FACE_LAYERS:
		var k := face_of(lk, str(l[0]))
		# armour's neck guard (heads.py gear) goes under the beard and the hair, so they fall over it
		if str(l[0]) == "beard" and Suits.SETS.has(set_key) and not bool(lk.get("no_gear", false)):
			v.put("vx_chr_gear_" + set_key, p, face, 1.0, slot_tint(SLOT_HELMET), lift, z)
			z += 0.00005
		if k != "":
			# ears that stand clear of the head poke out through the hair
			var over: bool = str(l[0]) == "ear" and EARS_OVER.has(k)
			v.put("vx_chr_%s_%s" % [FACE_MODEL.get(l[0], l[0]), k], p, face, 1.0, slot_tint(int(l[1])), lift, order + 0.00272 if over else z)
		z += 0.00005
	var hr := str(lk.get("hair", ""))
	if hel != "" and hr != "" and TALL_HAIR.has(hr):
		hr = "buzz"
	if hr != "":
		v.put("vx_chr_hair_" + hr, p, face, 1.0, hc, lift, order + 0.0027)
	var jw := face_of(lk, "jewel")
	if jw != "":
		v.put("vx_chr_jewel_" + jw, p, face, 1.0, slot_tint(0), lift, order + 0.00275)
	var ex := face_of(lk, "extra")
	if hel != "":
		v.put("vx_chr_helmet_" + hel, p, face, 1.0, slot_tint(SLOT_HELMET), lift, order + 0.003)
	if ex != "":
		v.put("vx_chr_extra_" + ex, p, face, 1.0, slot_tint(SLOT_HELMET), lift, order + (0.0028 if hel != "" else 0.0031))

## Guns on a character (the gun models are at twice the body's voxel
## resolution; voxel.gd draws them at half scale from their manifest). guns: [{key}], drawn: index in your hands (-1 weapon
## down). Big guns not in your hands sling across your back (the second
## crossed over the first), the sidearm sits in its thigh holster. Painter's
## order by facing: what's behind the body (your back facing the camera,
## or the gun in your hands when you face away) draws under it.
static func draw_guns(v, p: Vector2, face: float, lift: float, order: float, guns: Array, drawn: int, pack := "", kick := 0.0):
	if guns.is_empty():
		return
	var toward := sin(face)            # > 0: facing the camera (down the screen)
	var nb := 0
	for i in range(guns.size()):
		var key := str(guns[i].get("key", "pistol"))
		var w: Dictionary = WEAPONS.get(key, WEAPONS.pistol)
		if i == drawn:
			var hn := "vx_chr_gun_" + key
			if v.has_sprite(hn):
				v.put(hn, p + GunFeel.kick_of(kick, face), face, 1.0, Color(0, 0, 0, 1), lift + GunFeel.KICK_UP * kick, order + (0.0036 if toward > -0.3 else -0.0005))
		elif str(w.get("cls", "big")) == "big":
			put_slung(v, key, p, face, lift, order, nb, pack)
			nb += 1
		else:
			put_holstered(v, key, p, face, lift, order)

## A big gun hung behind a shoulder (nb 0: the left, 1: the right), outside
## a backpack if there is one. Over the body when that corner of the back is
## the near one, under everything when it is the far one.
static func put_slung(v, key: String, p: Vector2, face: float, lift: float, order: float, nb := 0, pack := "", sc := 1.0, tn := Color(0, 0, 0, 1)):
	var nm := ("vx_chr_gunback_" if nb == 0 else "vx_chr_gunback2_") + key
	if not v.has_sprite(nm):
		return
	var side := face + (-PI * 0.5 if nb == 0 else PI * 0.5)
	var near := sin(side) * 5.0 - sin(face) * 6.0 > 1.0
	if pack != "":
		p += Vector2.from_angle(side) * 0.8 * sc
	v.put(nm, p, face, sc, tn, lift, order + (0.0035 if near else -0.0004) + 0.00005 * nb)

## A sidearm in its holster on the right thigh.
static func put_holstered(v, key: String, p: Vector2, face: float, lift: float, order: float, sc := 1.0, tn := Color(0, 0, 0, 1)):
	var nm := "vx_chr_gunhip_" + key
	if v.has_sprite(nm):
		v.put(nm, p, face, sc, tn, lift, order + (0.0034 if sin(face + PI * 0.5) > 0.1 else -0.0004))
