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

var g
var store_key := "char"

## Colour slots used by the interior scenes for the character layers.
const SLOT_SUIT := 57
const SLOT_SKIN := 58
const SLOT_HAIR := 59
const SLOT_HELMET := 60
const SLOT_TORSO := 61

const SKINS := ["#f1d3b8", "#e0b48e", "#c98e62", "#9a6440", "#6e4428", "#4a2c1a", "#b7c9a8", "#a8b8d8"]
const COLOURS := ["#e0631c", "#c8303a", "#d9a522", "#1fa89a", "#3a8fd8", "#8a4ad0", "#7cba2a", "#d03a8a",
	"#e8e8e8", "#3b4049", "#16191f", "#b5653a", "#5d6236", "#2ab8d0"]
const HAIR_COLOURS := ["#1a1410", "#3a2416", "#6a4220", "#b07a3a", "#e0c070", "#d8d8d8", "#a8301c", "#3a8fd8", "#d03a8a", "#7cba2a"]
const HEADS := ["round", "square", "long"]

## Catalogues: key -> {name, price, ...}. "" is always owned (none).
const HAIR := {
	"": {"name": "Shaved", "price": 0}, "buzz": {"name": "Buzz cut", "price": 40}, "crop": {"name": "Crop", "price": 60},
	"mohawk": {"name": "Mohawk", "price": 90}, "long": {"name": "Long", "price": 90}, "bun": {"name": "Bun", "price": 70},
	"braids": {"name": "Braids", "price": 120},
}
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
}
## Torso: clothes (looks only) and armour (health, damage cut, speed).
const TORSO := {
	"": {"name": "Flight suit", "price": 0, "hp": 0.0, "cut": 0.0, "speed": 1.0},
	"jacket": {"name": "Spacer jacket", "price": 120, "hp": 0.0, "cut": 0.0, "speed": 1.0, "clothes": true},
	"coat": {"name": "Long coat", "price": 220, "hp": 0.0, "cut": 0.0, "speed": 1.0, "clothes": true},
	"hoodie": {"name": "Dock hoodie", "price": 80, "hp": 0.0, "cut": 0.0, "speed": 1.0, "clothes": true},
	"light": {"name": "Light rig", "price": 900, "hp": 25.0, "cut": 0.1, "speed": 1.0},
	"medium": {"name": "Marine plate", "price": 3200, "hp": 50.0, "cut": 0.2, "speed": 0.93},
	"heavy": {"name": "Juggernaut plate", "price": 8500, "hp": 90.0, "cut": 0.32, "speed": 0.82},
	"stealth": {"name": "Shade weave", "price": 0, "hp": 30.0, "cut": 0.12, "speed": 1.1, "rare": true},
}
## Personal weapons. dmg per shot, rate (shots a second), spread (radians),
## mag, reload (s), range (wu), pellets.
const WEAPONS := {
	"pistol": {"name": "Sidearm P9", "price": 300, "dmg": 14.0, "rate": 3.0, "spread": 0.05, "mag": 12, "reload": 1.1, "range": 360.0, "pellets": 1},
	"smg": {"name": "Hornet SMG", "price": 1400, "dmg": 8.0, "rate": 11.0, "spread": 0.12, "mag": 36, "reload": 1.6, "range": 300.0, "pellets": 1},
	"rifle": {"name": "Lancer rifle", "price": 3200, "dmg": 22.0, "rate": 5.0, "spread": 0.03, "mag": 30, "reload": 2.0, "range": 520.0, "pellets": 1},
	"shotgun": {"name": "Breacher shotgun", "price": 2400, "dmg": 9.0, "rate": 1.4, "spread": 0.32, "mag": 6, "reload": 2.4, "range": 220.0, "pellets": 8},
	"energy": {"name": "Voidcaster", "price": 0, "dmg": 40.0, "rate": 2.2, "spread": 0.02, "mag": 10, "reload": 1.8, "range": 600.0, "pellets": 1, "rare": true},
	# v0.26 unique weapons: crafted from blueprints only (src/careers/crafting.gd).
	# bounce: wall ricochets; charge: seconds of held fire for a full charge
	# (charge_k extra damage) and pierce: targets a shot passes through;
	# burst: seconds before the slug splits into frags; leech: share of
	# damage dealt that comes back as health.
	"caromel": {"name": "Corvane Caromel", "price": 0, "dmg": 16.0, "rate": 3.2, "spread": 0.04, "mag": 14, "reload": 1.1, "range": 460.0, "pellets": 1, "rare": true, "craft": true, "bounce": 2, "col": "#ffb36a"},
	"arc9": {"name": "Helix Arc-9", "price": 0, "dmg": 30.0, "rate": 1.6, "spread": 0.01, "mag": 8, "reload": 2.2, "range": 650.0, "pellets": 1, "rare": true, "craft": true, "charge": 1.2, "charge_k": 1.2, "pierce": 2, "col": "#7fe6ff"},
	"scatterhawk": {"name": "WarTech Scatterhawk", "price": 0, "dmg": 9.0, "rate": 2.5, "spread": 0.05, "mag": 16, "reload": 1.8, "range": 380.0, "pellets": 1, "rare": true, "craft": true, "burst": 0.16, "frags": 6, "col": "#ff6a4a"},
	"leech": {"name": "Umbra Leech", "price": 0, "dmg": 7.0, "rate": 10.0, "spread": 0.1, "mag": 40, "reload": 1.5, "range": 300.0, "pellets": 1, "rare": true, "craft": true, "leech": 0.15, "col": "#b06aff"},
}
const RARITY := ["common", "rare", "epic", "relic"]
const RARITY_MULT := [1.0, 1.15, 1.32, 1.55]
const RARITY_COL := ["#c8c8c8", "#4aa8ff", "#b06aff", "#ffcf4a"]
## Food (v0.25): health on foot for a while, plus a small fight buff:
## dmg (+gun damage), spd (+move speed), cut (less damage taken). Every
## meal also patches up injuries (heal). Only the last meal counts.
const FOODS := {
	"noodles": {"name": "Belt noodles", "price": 25, "hp": 15.0, "mins": 10.0, "heal": 30.0},
	"skewers": {"name": "Grav-grill skewers", "price": 40, "hp": 20.0, "mins": 12.0, "dmg": 0.05},
	"tea": {"name": "Spice tea", "price": 15, "hp": 8.0, "mins": 20.0, "cut": 0.03},
	"coffee": {"name": "Long-haul coffee", "price": 20, "hp": 5.0, "mins": 15.0, "spd": 0.10},
	"bun": {"name": "Hab-bakery bun", "price": 18, "hp": 12.0, "mins": 15.0, "heal": 20.0},
	"ration": {"name": "Hot ration box", "price": 35, "hp": 30.0, "mins": 15.0, "cut": 0.05},
	"burger": {"name": "Mass-driver burger", "price": 45, "hp": 25.0, "mins": 12.0, "dmg": 0.08},
	"brew": {"name": "Slag-pit stout", "price": 30, "hp": 10.0, "mins": 10.0, "dmg": 0.12, "spd": -0.05},
	"fizz": {"name": "Ion fizz", "price": 18, "hp": 5.0, "mins": 10.0, "spd": 0.08},
	# local dishes: only in their culture's food courts
	"orbit_tea": {"name": "Concord orbit tea", "price": 60, "hp": 18.0, "mins": 30.0, "local": true, "cut": 0.05},
	"scrap_stew": {"name": "Rustbanner scrap stew", "price": 20, "hp": 30.0, "mins": 8.0, "local": true, "heal": 40.0},
	"hive_jelly": {"name": "Vharr hive jelly", "price": 90, "hp": 40.0, "mins": 15.0, "local": true, "spd": 0.06},
	"port_dumplings": {"name": "Free-port dumplings", "price": 35, "hp": 22.0, "mins": 14.0, "local": true, "dmg": 0.06},
	# v0.25: grown in your base's hydroponics garden, never sold
	"greens": {"name": "Base-grown greens", "price": 0, "hp": 12.0, "mins": 15.0, "local": true},
	# v0.26 galley meals: cooked from food packs (crafting.gd), never sold.
	# Stronger and longer than anything off a stall, and they mix buffs.
	"stirfry": {"name": "Garden stir-fry", "price": 0, "hp": 30.0, "mins": 30.0, "local": true, "meal": true, "heal": 50.0, "cut": 0.06},
	"powerbowl": {"name": "Spacer's power bowl", "price": 0, "hp": 25.0, "mins": 30.0, "local": true, "meal": true, "dmg": 0.10, "spd": 0.08},
	"habstew": {"name": "Hab stew", "price": 0, "hp": 50.0, "mins": 40.0, "local": true, "meal": true, "heal": 60.0, "cut": 0.10},
	"navbreakfast": {"name": "Navigator's breakfast", "price": 0, "hp": 20.0, "mins": 35.0, "local": true, "meal": true, "spd": 0.15},
	"brawler": {"name": "Brawler's feast", "price": 0, "hp": 40.0, "mins": 30.0, "local": true, "meal": true, "dmg": 0.15},
}
const MEDPEN_PRICE := 120
const MEDPEN_MAX := 5
const MEDPEN_HEAL := 60.0
const GRENADE_PRICE := 150       # v0.47 frag grenades (src/stations/derelict.gd NADE)
const GRENADE_MAX := 4
const BASE_HP := 100.0

func _init(game):
	g = game

# ------------------------------------------------------------------ store

func store_default() -> Dictionary:
	return {"look": {"head": "round", "skin": 1, "hair": "crop", "hair_col": 1, "suit_col": 8, "helmet": "classic", "helmet_col": 0, "torso": "", "torso_col": 9,
			"legs": "", "pack": ""},
		"owned": {"hair": ["", "buzz", "crop"], "helmet": ["", "classic", "dome"], "torso": [""], "legs": [""], "pack": [""]},
		"guns": [{"key": "pistol", "r": 0}], "gun": 0, "stowed": [], "medpens": 2, "grenades": 2, "fed": 0.0, "fed_hp": 0.0, "fed_key": "", "carry": []}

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
	return catalogue(slot).get(key, {})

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

## Weapons you can have drawn in the loadout, and stowed in the inventory.
func equip_slots() -> int:
	return int(Suits.EQUIP[suit_class()])

func stow_slots() -> int:
	return int(Suits.STOW[suit_class()])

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
	if slot == "torso":
		# a lighter core can't carry the pack or as many weapons
		if not pack_fits(str(look().get("pack", ""))):
			look().pack = ""
		if g != null and g.get("loadout") != null:
			g.loadout.fit_guns()
	return true

## Step through options for a look field (wardrobe arrows).
func cycle(field: String, d: int):
	var lk := look()
	match field:
		"head":
			lk.head = HEADS[posmod(HEADS.find(str(lk.head)) + d, HEADS.size())]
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
	var food := float(st().fed_hp) if float(st().fed) > 0.0 else 0.0
	return BASE_HP + armour_stat("hp") + food

## Armour alone (no food buff), shown in the inventory.
func armour_cut() -> float:
	return minf(0.6, armour_stat("cut"))

func damage_cut() -> float:
	return minf(0.6, armour_stat("cut") + food_buff("cut"))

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
	return (Suits.SPEED_BASE - Suits.SPEED_PER * w) * legacy

func speed_mult() -> float:
	return suit_speed() * (1.0 + food_buff("spd"))

## Inventory slots: the flight suit's pockets (or the core's), the legs'
## pockets and the backpack.
func pack_slots() -> int:
	var lk := look()
	var n := 0
	var t := str(lk.get("torso", ""))
	n += int(Suits.piece("torso", t).pockets) if Suits.is_set(t) else Suits.BASE_POCKETS + (2 * piece_class("torso", t) if TORSO.has(t) and t != "" and not bool(TORSO[t].get("clothes", false)) else 0)
	var l := str(lk.get("legs", ""))
	n += int(Suits.piece("legs", l).pockets) if Suits.is_set(l) else 0
	var pk := str(lk.get("pack", ""))
	n += int(Suits.piece("pack", pk).pockets) if Suits.is_pack(pk) else 0
	return n

## The buff your last meal gives while it lasts (dmg, spd or cut), else 0.
func food_buff(stat: String) -> float:
	if float(st().fed) <= 0.0:
		return 0.0
	return float(FOODS.get(str(st().get("fed_key", "")), {}).get(stat, 0.0))

## A dish's effect as a short line: "+15 health, +10% speed".
static func food_text(f: Dictionary) -> String:
	var parts: Array = ["+%d health" % int(f.get("hp", 0))]
	if float(f.get("dmg", 0.0)) != 0.0:
		parts.append("%+d%% gun damage" % int(round(float(f.dmg) * 100.0)))
	if float(f.get("spd", 0.0)) != 0.0:
		parts.append("%+d%% speed" % int(round(float(f.spd) * 100.0)))
	if float(f.get("cut", 0.0)) != 0.0:
		parts.append("%d%% less damage" % int(round(float(f.cut) * 100.0)))
	return ", ".join(parts)

## Eat a dish now: its health and buff for its minutes; patches injuries.
func apply_food(key: String):
	var f: Dictionary = FOODS.get(key, {})
	st().fed = float(f.get("mins", 0.0)) * 60.0
	st().fed_hp = float(f.get("hp", 0.0))
	st()["fed_key"] = key
	var rl = g.get("roles")
	if rl != null and rl.has_method("injury") and rl.injury() > 0.0:
		rl.set_injury(rl.injury() - float(f.get("heal", float(f.get("hp", 0.0)) * 2.0)))

func max_shield() -> float:
	return float(info("helmet", str(look().get("helmet", ""))).get("shield", 0.0))

func gun() -> Dictionary:
	var gs: Array = st().guns
	if gs.is_empty():
		return {"key": "pistol", "r": 0}
	return gs[clampi(int(st().gun), 0, gs.size() - 1)]

## A weapon's stats with its rarity applied.
func gun_stats(gd: Dictionary) -> Dictionary:
	var base: Dictionary = WEAPONS.get(str(gd.key), WEAPONS.pistol).duplicate()
	var m: float = RARITY_MULT[clampi(int(gd.get("r", 0)), 0, 3)]
	base.dmg = float(base.dmg) * m * (1.0 + food_buff("dmg"))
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
	if lo != null and not lo.can_carry_gun() and not lo.ship_room_gun():
		g.notify("No room: your loadout, inventory and weapon wall are full", Color("#ff8a4a"))
		return false
	g.S.credits = float(g.S.credits) - float(w.price)
	var where := add_gun(key, 0)
	if where == "loadout":
		st().gun = st().guns.size() - 1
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

func buy_grenade() -> bool:
	if int(st().get("grenades", 0)) >= GRENADE_MAX or float(g.S.credits) < GRENADE_PRICE:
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
	vox.set_tint(SLOT_SKIN, Color(SKINS[int(lk.skin) % SKINS.size()]))
	vox.set_tint(SLOT_HAIR, Color(HAIR_COLOURS[int(lk.hair_col) % HAIR_COLOURS.size()]))
	vox.set_tint(SLOT_HELMET, Color(COLOURS[int(lk.helmet_col) % COLOURS.size()]))
	vox.set_tint(SLOT_TORSO, Color(COLOURS[int(lk.torso_col) % COLOURS.size()]))

static func slot_tint(slot: int) -> Color:
	return Color(float(slot) / 255.0, 0, 0, 1)

## Draw the character's layers. pose: idle, walk0, walk0h, walk1, walk1h, climb0, climb1, aim.
func draw(v, p: Vector2, face: float, lift: float, order: float, pose := "idle", lk := {}):
	if lk.is_empty() and g != null and g.get("photo") != null and g.photo.hiding_self():
		return    # photo mode: hide yourself
	if lk.is_empty():
		lk = look()
	var bname := "vx_chr_body_" + pose
	if not v.has_sprite(bname):
		v.put("vx_chr_player_idle", p, face, 1.0, Color(0, 0, 0, 1), lift, order)
		return
	v.put(bname, p, face, 1.0, slot_tint(SLOT_SUIT), lift, order)
	# v0.35 suit legs follow the body's pose (aim stands like idle)
	var lg := str(lk.get("legs", ""))
	if lg != "":
		var lname := "vx_chr_legs_%s_%s" % [lg, "idle" if pose == "aim" else pose]
		if v.has_sprite(lname):
			v.put(lname, p, face, 1.0, slot_tint(SLOT_TORSO), lift, order + 0.0005)
	var tor := str(lk.get("torso", ""))
	if tor != "":
		v.put("vx_chr_torso_" + tor, p, face, 1.0, slot_tint(SLOT_TORSO), lift, order + 0.001)
	var pk := str(lk.get("pack", ""))
	if pk != "":
		v.put("vx_chr_pack_" + pk, p, face, 1.0, slot_tint(SLOT_TORSO), lift, order + 0.0015)
	v.put("vx_chr_head_" + str(lk.get("head", "round")), p, face, 1.0, slot_tint(SLOT_SKIN), lift, order + 0.002)
	var hel := str(lk.get("helmet", ""))
	if hel != "":
		v.put("vx_chr_helmet_" + hel, p, face, 1.0, slot_tint(SLOT_HELMET), lift, order + 0.003)
	elif str(lk.get("hair", "")) != "":
		v.put("vx_chr_hair_" + str(lk.hair), p, face, 1.0, slot_tint(SLOT_HAIR), lift, order + 0.003)
