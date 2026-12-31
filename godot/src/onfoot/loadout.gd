extends RefCounted
## Personal inventory and loadout (v0.35), built around looting on foot.
##
##  * Weapons (gun overhaul): one big gun and one sidearm ready (personal
##    st.guns, keys 1-3), two big guns with a weapon-mount backpack. Spare
##    guns ride in your inventory (st.stowed) at GUN_SIZE slots each; past
##    that they go to your ship's weapon wall.
##  * Pack: everything else you pick up rides in your inventory slots
##    (personal.pack_slots(): the core's and legs' pockets plus a backpack).
##    Items: loot valuables (LOOT), suit pieces ("suit:<slot>:<key>").
##    Health shots go on the medpen belt and food in the pouch (gear.gd).
##    Spare magazines ("mag:<gun>", shops stage 2) stack personal.MAG_STACK
##    to a slot; your ship and base armoury top them up free (restock()).
##  * Personal items are never moved for you: you put them in the ship's
##    lockers and cupboards yourself (unload(), only aboard your ship, its
##    hangar or your base). Valuables sell at any station (sell()).
##  * Bulk cargo (ore, salvage, contraband) never fits in a pack: on a site
##    you tag it and your loader robots carry the crates into the cargo grid
##    (derelict.gd, hold.load_units()).
##  * Body boxes: die on foot and everything on you stays in a body box
##    where you fell, for losses.gd BOX_TIME of play; you wake in a basic
##    flight suit with a sidearm. A site that only exists for a contract
##    takes its box with it when the contract ends.
##
## Container items (crates, bodies, body boxes) are [{k, n}] with keys:
##   LOOT keys, "suit:<slot>:<key>", "gun:<key>:<rarity>[:<attachments>]" (gun_mods.gd), "medpen", "grenade",
##   "boost:<key>" (boosts.gd), "food:<key>", "cr" (credits) and "cargo:<hold item id>" (bulk, robots).
##
## State: S.loadout (store): {pack: [{k, n}], locker: {k: n}, boxes: [box]}
## box: {mid (the place), site, wi, p: [x, y], items: [{k, n, gd?}], mk (armour upgrades), left (seconds)}.

const Suits := preload("res://src/onfoot/suits.gd")
const GunMods := preload("res://src/onfoot/gun_mods.gd")

var g
var store_key := "loadout"

## Loot valuables: size (slots a stack takes), stack, value (credits each).
const LOOT := {
	"chip": {"name": "Encrypted data chip", "size": 1, "stack": 10, "value": 220.0, "col": "#56d8ff"},
	"cell": {"name": "Power cell", "size": 1, "stack": 4, "value": 140.0, "col": "#8fe07a"},
	"parts": {"name": "Weapon parts", "size": 1, "stack": 5, "value": 180.0, "col": "#c8c8c8"},
	"tags": {"name": "Gang tags", "size": 1, "stack": 20, "value": 45.0, "col": "#d9a522"},
	"meds": {"name": "Med supplies", "size": 1, "stack": 5, "value": 110.0, "col": "#ff8a8a"},
	"relic": {"name": "Relic shard", "size": 1, "stack": 3, "value": 1200.0, "col": "#ffcf4a"},
	"husk": {"name": "Husk gland", "size": 1, "stack": 6, "value": 260.0, "col": "#ff5a4a"},
	# out of the big rocks (galaxy/odd_rocks.gd): sell them or put them on show
	"amber": {"name": "Gas amber", "size": 1, "stack": 4, "value": 450.0, "col": "#8cff7a", "icon": "gem"},
	"stormglass": {"name": "Storm glass", "size": 1, "stack": 4, "value": 650.0, "col": "#5cc8ff", "icon": "gem"},
	"pearl": {"name": "Ember pearl", "size": 1, "stack": 4, "value": 1300.0, "col": "#ff8a4a", "icon": "gem"},
	"geode": {"name": "Whole geode crystal", "size": 1, "stack": 3, "value": 1400.0, "col": "#c78bff", "icon": "gem"},
	"star": {"name": "Star heart", "size": 1, "stack": 1, "value": 8000.0, "col": "#ffcf6a", "icon": "gem"},
	"chainpearl": {"name": "Chain pearl", "size": 1, "stack": 4, "value": 1500.0, "col": "#d9a0ff", "icon": "gem"},      # what the Chain gives (flight/drifter.gd)
	# out of crates (crate_loot.gd): only good for selling
	"watch": {"name": "Antique clockwork", "size": 1, "stack": 4, "value": 480.0, "col": "#f6e3a6", "icon": "gear"},
	"gold": {"name": "Gold bar", "size": 1, "stack": 4, "value": 750.0, "col": "#ffd75a", "icon": "ingot"},
	"codes": {"name": "Bank access codes", "size": 1, "stack": 4, "value": 1600.0, "col": "#6ae8ff", "icon": "chip"},
	"diamond": {"name": "Void diamond", "size": 1, "stack": 3, "value": 2600.0, "col": "#c78bff", "icon": "gem"},
	"core": {"name": "Prototype reactor core", "size": 2, "stack": 1, "value": 3600.0, "col": "#7ff0ff", "icon": "module"},
	"deed": {"name": "Deed to a small moon", "size": 1, "stack": 1, "value": 7000.0, "col": "#e8eef4", "icon": "chip"},
	"jewel": {"name": "The Blind Star", "size": 1, "stack": 1, "value": 9000.0, "col": "#ffcf4a", "icon": "gem"},
	# from the animals you hunt (src/planets/hunting.gd): for the crafting
	# bench and the galley (tools/content.py HUNT_VALUE keeps the same values)
	"hide": {"name": "Animal hide", "size": 1, "stack": 5, "value": 60.0, "col": "#c58a52", "icon": "hide"},
	"pelt": {"name": "Thick pelt", "size": 1, "stack": 5, "value": 110.0, "col": "#e0cfae", "icon": "hide"},
	"chitin": {"name": "Chitin plate", "size": 1, "stack": 5, "value": 90.0, "col": "#7f93a8", "icon": "shield"},
	"horn": {"name": "Horn and fang", "size": 1, "stack": 6, "value": 80.0, "col": "#f0e6cc", "icon": "horn"},
	"gland": {"name": "Bio gland", "size": 1, "stack": 6, "value": 120.0, "col": "#8fe07a", "icon": "drop"},
	"meat": {"name": "Game meat", "size": 1, "stack": 6, "value": 25.0, "col": "#d9705a", "icon": "meat"},
	"prime": {"name": "Prime hide", "size": 2, "stack": 2, "value": 420.0, "col": "#ffcf4a", "icon": "hide"},
	"lumen": {"name": "Luminous organ", "size": 1, "stack": 3, "value": 600.0, "col": "#6ae8ff", "icon": "gem"},
	"scute": {"name": "Burrower scute", "size": 2, "stack": 3, "value": 240.0, "col": "#b0653c", "icon": "shield"},
	"rimepelt": {"name": "Rimeclaw pelt", "size": 2, "stack": 3, "value": 260.0, "col": "#cfe6ff", "icon": "hide"},
	"barkhide": {"name": "Mirejaw barkhide", "size": 2, "stack": 3, "value": 240.0, "col": "#6f7f42", "icon": "hide"},
	"wingskin": {"name": "Razorwing skin", "size": 2, "stack": 3, "value": 250.0, "col": "#c8703a", "icon": "hide"},
	# from the giant beasts (src/planets/giants/giants.gd)
	"gw_collar": {"name": "Worm collar plate", "size": 2, "stack": 2, "value": 2600.0, "col": "#8a5a44", "icon": "shield"},
	"gw_belly": {"name": "Worm belly shell", "size": 2, "stack": 2, "value": 2600.0, "col": "#6f4636", "icon": "shield"},
	"gw_spine": {"name": "Worm tail spine", "size": 2, "stack": 2, "value": 2600.0, "col": "#d9cbb0", "icon": "horn"},
	"gw_fang": {"name": "Great worm fang", "size": 2, "stack": 2, "value": 3400.0, "col": "#efe2c6", "icon": "horn"},
	"gw_ember": {"name": "Worm ember gland", "size": 1, "stack": 2, "value": 1800.0, "col": "#ff8a4a", "icon": "drop"},
	"hb_brow": {"name": "Hillback brow plate", "size": 2, "stack": 2, "value": 1900.0, "col": "#5a4c40", "icon": "shield"},
	"hb_knee": {"name": "Hillback kneecap", "size": 2, "stack": 2, "value": 1900.0, "col": "#d9cbb0", "icon": "shield"},
	"hb_horn": {"name": "Hillback horn", "size": 2, "stack": 2, "value": 2400.0, "col": "#efe2c6", "icon": "horn"},
	"hb_shell": {"name": "Hillback shell stone", "size": 2, "stack": 2, "value": 1900.0, "col": "#6b7350", "icon": "shield"},
	"hb_amber": {"name": "Hillback amber", "size": 1, "stack": 2, "value": 1300.0, "col": "#d9ff5a", "icon": "drop"},
	"kr_hook": {"name": "Kraken hook", "size": 2, "stack": 2, "value": 3200.0, "col": "#c9d3d8", "icon": "horn"},
	"kr_crown": {"name": "Kraken crown spine", "size": 2, "stack": 2, "value": 2600.0, "col": "#8b9aa8", "icon": "horn"},
	"kr_fin": {"name": "Kraken fin", "size": 2, "stack": 2, "value": 2400.0, "col": "#35425f", "icon": "hide"},
	"kr_eye": {"name": "Kraken eye", "size": 1, "stack": 2, "value": 3400.0, "col": "#54f0ff", "icon": "gem"},
	"kr_ink": {"name": "Kraken light gland", "size": 1, "stack": 2, "value": 1800.0, "col": "#1d8fa8", "icon": "drop"},
	"sr_vein": {"name": "Storm ray vein", "size": 2, "stack": 2, "value": 3000.0, "col": "#7fe6ff", "icon": "gem"},
	"sr_sting": {"name": "Storm ray sting", "size": 2, "stack": 2, "value": 3200.0, "col": "#8aa6e6", "icon": "horn"},
	"sr_scoop": {"name": "Storm ray scoop", "size": 2, "stack": 2, "value": 2600.0, "col": "#2b3f68", "icon": "horn"},
	"vc_crusher": {"name": "Volcano crab crusher", "size": 2, "stack": 2, "value": 2900.0, "col": "#61575a", "icon": "horn"},
	"vc_cutter": {"name": "Volcano crab cutter", "size": 2, "stack": 2, "value": 2700.0, "col": "#b09a7e", "icon": "horn"},
	"vc_slab": {"name": "Slab of living basalt", "size": 2, "stack": 2, "value": 3000.0, "col": "#4a4243", "icon": "gem"},
	"vc_eye": {"name": "Volcano crab eye", "size": 1, "stack": 2, "value": 2400.0, "col": "#ff9422", "icon": "gem"},
	"vc_heart": {"name": "Ember that won't go out", "size": 1, "stack": 2, "value": 1800.0, "col": "#dc4a10", "icon": "drop"},
	"sw_shank": {"name": "Stiltwalker joint", "size": 2, "stack": 2, "value": 2700.0, "col": "#8a6240", "icon": "horn"},
	"sw_point": {"name": "Stiltwalker leg point", "size": 2, "stack": 2, "value": 2600.0, "col": "#5e4732", "icon": "horn"},
	"sw_burl": {"name": "Stiltwalker eye burl", "size": 2, "stack": 2, "value": 2900.0, "col": "#7b5a3c", "icon": "gem"},
	"sw_amber": {"name": "Living amber", "size": 1, "stack": 2, "value": 1700.0, "col": "#f0a21e", "icon": "drop"},
	"gs_brow": {"name": "Lantern stag brow bone", "size": 2, "stack": 2, "value": 2300.0, "col": "#a99cec", "icon": "shield"},
	"gs_hide": {"name": "Lantern stag star hide", "size": 2, "stack": 2, "value": 2500.0, "col": "#5468c6", "icon": "hide"},
	"gs_ruff": {"name": "Lantern stag ruff", "size": 2, "stack": 2, "value": 2100.0, "col": "#a7b0f6", "icon": "hide"},
	"gs_palm": {"name": "Lantern stag antler", "size": 2, "stack": 2, "value": 3100.0, "col": "#ece4ff", "icon": "horn"},
	"gs_light": {"name": "Cold lantern gland", "size": 1, "stack": 2, "value": 1700.0, "col": "#cfd6ff", "icon": "drop"},
	"sr_spark": {"name": "Storm gland", "size": 1, "stack": 2, "value": 1900.0, "col": "#36bdea", "icon": "drop"},
	"trophy": {"name": "Alpha trophy", "size": 2, "stack": 1, "value": 1500.0, "col": "#ffb347", "icon": "horn"},
}
## Slots a suit piece takes in the pack.
const PIECE_SIZE := {"helmet": 2, "torso": 4, "legs": 3, "pack": 3}
const MAX_BOXES := 4
const LOCKER_PER := 20            # valuables per locker aboard

func _init(game):
	g = game

# ------------------------------------------------------------------ store

func store_default() -> Dictionary:
	return {"pack": [], "locker": {}, "boxes": [], "keep": {}}

func store_migrate(_s: Dictionary, _from_version: int):
	pass

func st() -> Dictionary:
	return g.stores.section(self)

func p():
	return g.personal

# ------------------------------------------------------------------- keep

## What the sell-everything buttons leave alone, by kind: a loot key or a
## hold id ("ore:2", "goods:food", "illicit:rift"). Rare finds you can put
## on show are kept until you say otherwise; only your own choices are saved.
func kept(k: String) -> bool:
	return bool(st().get("keep", {}).get(k, g.odd.showable(k)))

func set_keep(k: String, on: bool):
	var marks: Dictionary = st().get("keep", {})
	if on == g.odd.showable(k):
		marks.erase(k)
	else:
		marks[k] = on
	st()["keep"] = marks

# ------------------------------------------------------------------ items

static func kind_of(k: String) -> String:
	if LOOT.has(k):
		return "loot"
	return k.split(":")[0]

func item_name(k: String) -> String:
	var parts := k.split(":")
	match parts[0]:
		"suit":
			return str(p().info(parts[1], parts[2]).get("name", parts[2])) if parts.size() > 2 else k
		"gun":
			return p().gun_name(GunMods.from_item(k))
		"medpen":
			return "Health shot"
		"grenade":
			return "Frag grenade"
		"boost":
			return str(g.boosts.ITEMS.get(parts[1], {}).get("name", parts[1]))
		"mag":
			return mag_name(parts[1] if parts.size() > 1 else "")
		"food":
			return str(p().FOODS.get(parts[1], {}).get("name", parts[1]))
		"cr":
			return "Credits"
		"cargo":
			var id := k.substr(6)
			return str(g.hold.item_info(id).name) + " (cargo)" if g.get("hold") != null else id
	return str(LOOT.get(k, {}).get("name", k))

func item_col(k: String) -> Color:
	var parts := k.split(":")
	match parts[0]:
		"suit":
			return Color(Suits.CLASS_COL[p().piece_class(parts[1], parts[2])]) if parts.size() > 2 else Color.WHITE
		"gun":
			return Color(p().RARITY_COL[clampi(int(parts[2]) if parts.size() > 2 else 0, 0, 3)])
		"cargo":
			return g.hold.item_info(k.substr(6)).col if g.get("hold") != null else Color.WHITE
		"cr":
			return Color("#ffcf4a")
		"medpen":
			return Color("#8fe07a")
		"grenade":
			return Color("#ffb347")
		"boost":
			return Color(str(g.boosts.ITEMS.get(parts[1], {}).get("col", "#ffffff")))
		"mag":
			return Color("#d9a84a")
	return Color(str(LOOT.get(k, {}).get("col", "#ffffff")))

## How rare an item is, Common to Relic (0-3): onfoot/rarity.gd.
func tier_of(k: String) -> int:
	return load("res://src/onfoot/rarity.gd").of(k)

## Slots n units of an item take in the pack (0 for things that don't go
## in the pack).
func slots_for(k: String, n: int) -> int:
	if LOOT.has(k):
		var it: Dictionary = LOOT[k]
		return int(ceil(float(n) / float(it.stack))) * int(it.size)
	if k.begins_with("suit:"):
		return int(PIECE_SIZE.get(k.split(":")[1], 3)) * n
	if k.begins_with("mag:"):
		return int(ceil(float(n) / float(p().MAG_STACK)))
	return 0

func value_of(k: String) -> float:
	if LOOT.has(k):
		return float(LOOT[k].value) * (g.pay.found_mult() if g.get("pay") != null else 1.0)
	if k.begins_with("suit:"):
		var parts := k.split(":")
		return float(p().catalogue(parts[1]).get(parts[2], {}).get("price", 0.0)) * 0.35      # upgrades stay yours, so they aren't sold
	return 0.0

# ------------------------------------------------------------------- pack

func pack() -> Array:
	return st().pack

func capacity() -> int:
	return p().pack_slots()

func used() -> int:
	var n := stowed_slots()
	for it in pack():
		n += slots_for(str(it.k), int(it.n))
	return n

func free_slots() -> int:
	return capacity() - used()

func pack_count(k: String) -> int:
	for it in pack():
		if str(it.k) == k:
			return int(it.n)
	return 0

## Units of an item that still fit in the pack.
func room_for(k: String) -> int:
	if LOOT.has(k):
		var have := pack_count(k)
		var it: Dictionary = LOOT[k]
		var top_up := (int(it.stack) - have % int(it.stack)) % int(it.stack)
		return top_up + maxi(0, free_slots()) / int(it.size) * int(it.stack)
	if k.begins_with("suit:"):
		return maxi(0, free_slots()) / slots_for(k, 1)
	if k.begins_with("mag:"):
		var st_n := int(p().MAG_STACK)
		return (st_n - pack_count(k) % st_n) % st_n + maxi(0, free_slots()) * st_n
	return 0

## Put up to n units in the pack. Returns units added.
func pack_add(k: String, n: int) -> int:
	var m := mini(n, room_for(k))
	if m <= 0:
		return 0
	for it in pack():
		if str(it.k) == k and (LOOT.has(k) or k.begins_with("mag:")):
			it.n = int(it.n) + m
			return m
	pack().append({"k": k, "n": m})
	return m

func pack_take(k: String, n: int) -> int:
	for i in range(pack().size()):
		var it: Dictionary = pack()[i]
		if str(it.k) == k:
			var m := mini(n, int(it.n))
			it.n = int(it.n) - m
			if int(it.n) <= 0:
				pack().remove_at(i)
			return m
	return 0

## Overflow after the pack shrank (lighter suit, pack taken off): the last
## items go to the lockers when you're at your ship, else they stay (you
## just can't pick anything else up until there's room).
func settle():
	if free_slots() >= 0 or not at_ship():
		return
	while free_slots() < 0 and not pack().is_empty():
		var it: Dictionary = pack().back()
		unload(str(it.k), int(it.n))

# ------------------------------------------------------------ suit pieces

## Real gear (armour pieces and packs) as opposed to clothes and the
## cosmetic spacer's helmet, which never leave you.
func is_gear(slot: String, key: String) -> bool:
	if key == "":
		return false
	if Suits.is_set(key) or Suits.is_pack(key):
		return true
	if slot == "torso":
		return Suits.LEGACY_TORSO.has(key)
	if slot == "helmet":
		return Suits.LEGACY_HELMET.has(key)
	return false

## Put on a suit piece from your pack. Aboard your ship what you had on
## goes to storage as usual; in the field it goes into your pack (so there
## must be room for it once the new piece is out).
func wear_from_pack(k: String) -> bool:
	var parts := k.split(":")
	if parts.size() < 3 or pack_count(k) <= 0:
		return false
	var sl := parts[1]
	var key := parts[2]
	if sl == "pack" and not p().pack_fits(key):
		return false
	var old := str(p().look().get(sl, ""))
	var old_k := "suit:%s:%s" % [sl, old]
	var swap_out := not at_ship() and is_gear(sl, old)
	if swap_out and free_slots() + slots_for(k, 1) - slots_for(old_k, 1) < 0:
		g.notify("No room in your inventory for the %s" % item_name(old_k), Color("#ff8a4a"))
		return false
	pack_take(k, 1)
	p().grant(sl, key)
	if not p().wear(sl, key):
		pack_add(k, 1)
		return false
	if swap_out:
		p().ungrant(sl, old)
		pack().append({"k": old_k, "n": 1})
	fit_guns()
	return true

## Take off a worn piece: into storage aboard your ship, into your pack in
## the field.
func take_off(sl: String) -> bool:
	var key := str(p().look().get(sl, ""))
	if key == "":
		return false
	if at_ship() or not is_gear(sl, key):
		p().wear(sl, "")
		fit_guns()
		return true
	var k := "suit:%s:%s" % [sl, key]
	# room once it's off (taking off legs or a pack shrinks the inventory)
	p().look()[sl] = ""
	var room := capacity() - used()
	p().look()[sl] = key
	if room < slots_for(k, 1):
		g.notify("No room in your inventory", Color("#ff8a4a"))
		return false
	p().wear(sl, "")
	p().ungrant(sl, key)
	pack().append({"k": k, "n": 1})
	fit_guns()
	return true

# ---------------------------------------------------------------- weapons
# Gun overhaul: you carry guns by kind, not by suit class. Ready guns
# (personal st.guns, keys 1-3) are your big guns (on your back, one or two
# with a weapon-mount backpack) and one sidearm (on your thigh), big guns
# first. Spare guns ride in your inventory (st.stowed), each taking
# GUN_SIZE pack slots; past that they go to your ship's weapon wall.

func equipped() -> Array:
	return p().st().guns

func stowed() -> Array:
	if not p().st().get("stowed") is Array:
		p().st()["stowed"] = []
	return p().st().stowed

static func gun_key(gd: Dictionary) -> String:
	return str(gd.get("key", "pistol"))

## Ready guns of a kind ("big" / "side").
func ready_of(cls: String) -> int:
	var n := 0
	for gd in equipped():
		if p().gun_cls(gun_key(gd)) == cls:
			n += 1
	return n

func ready_room(cls: String) -> bool:
	return ready_of(cls) < (p().big_slots() if cls == "big" else 1)

## Pack slots a spare gun takes.
func gun_slots(key: String) -> int:
	return int(p().GUN_SIZE[p().gun_cls(key)])

func stowed_slots() -> int:
	var n := 0
	for gd in stowed():
		n += gun_slots(gun_key(gd))
	return n

## Whether a gun of this key fits on you (ready, else in your pack).
func can_carry(key: String) -> bool:
	return ready_room(p().gun_cls(key)) or free_slots() >= gun_slots(key)

## Any gun at all (the old check; a sidearm is the smallest).
func can_carry_gun() -> bool:
	return ready_room("big") or ready_room("side") or free_slots() >= int(p().GUN_SIZE.side)

func ship_room_gun() -> bool:
	return g.get("gear") != null and g.gear.rack().size() < int(g.gear.capacity().guns)

## Big guns first, then the sidearm, so key 1 is always your main gun.
## Keeps the drawn gun drawn.
func sort_ready():
	var eq := equipped()
	if eq.is_empty():
		return
	var cur: Dictionary = eq[clampi(int(p().st().gun), 0, eq.size() - 1)]
	var big := eq.filter(func(gd): return p().gun_cls(gun_key(gd)) == "big")
	var side := eq.filter(func(gd): return p().gun_cls(gun_key(gd)) != "big")
	eq.clear()
	eq.append_array(big + side)
	p().st().gun = maxi(0, eq.find(cur))

## Give a gun to you: ready if its kind has room, then your pack, then
## (allow_ship) the ship's weapon wall. Returns where it went ("loadout",
## "stowed", "ship", or "" if nowhere).
func give_gun(gd: Dictionary, allow_ship := true) -> String:
	var key := gun_key(gd)
	g.logbook.gun_came(gd)
	if ready_room(p().gun_cls(key)):
		equipped().append(gd)
		sort_ready()
		return "loadout"
	if free_slots() >= gun_slots(key):
		stowed().append(gd)
		return "stowed"
	if allow_ship and g.get("gear") != null:
		g.gear.rack().append(gd)
		return "ship"
	return ""

## Swap a spare gun from your pack into your hands: it takes a free ready
## slot of its kind, or swaps with the ready gun of that kind (the drawn one
## if it's that kind), which goes into the pack in its place.
func draw_stowed(i: int) -> bool:
	var sw := stowed()
	if i < 0 or i >= sw.size():
		return false
	var gd: Dictionary = sw[i]
	var cls: String = p().gun_cls(gun_key(gd))
	var eq := equipped()
	if ready_room(cls):
		sw.remove_at(i)
		eq.append(gd)
		sort_ready()
		p().st().gun = eq.find(gd)
		return true
	var cur := clampi(int(p().st().gun), 0, eq.size() - 1)
	var j := cur if p().gun_cls(gun_key(eq[cur])) == cls else -1
	if j < 0:
		for k in range(eq.size()):
			if p().gun_cls(gun_key(eq[k])) == cls:
				j = k
				break
	if j < 0:
		return false
	# the swapped-out gun must fit where the drawn one was
	if free_slots() + gun_slots(gun_key(gd)) - gun_slots(gun_key(eq[j])) < 0:
		g.notify("No room in your inventory for the %s" % p().gun_name(eq[j]), Color("#ff8a4a"))
		return false
	sw[i] = eq[j]
	eq[j] = gd
	p().st().gun = j
	return true

## Put a ready gun in your pack (one always stays ready).
func stow_equipped(i: int) -> bool:
	var eq := equipped()
	if i < 0 or i >= eq.size() or eq.size() <= 1 or free_slots() < gun_slots(gun_key(eq[i])):
		return false
	stowed().append(eq[i])
	eq.remove_at(i)
	p().st().gun = clampi(int(p().st().gun), 0, eq.size() - 1)
	return true

## After a backpack change (or an old save): ready guns over the limits
## for their kind go into the pack, then to the ship's weapon wall; spare
## guns the pack can't hold any more go to the wall too.
func fit_guns():
	var eq := equipped()
	var keep: Array = []
	var over: Array = []
	var nb := 0
	var ns := 0
	for gd in eq:
		if p().gun_cls(gun_key(gd)) == "big":
			if nb < p().big_slots():
				keep.append(gd)
				nb += 1
			else:
				over.append(gd)
		elif ns < 1:
			keep.append(gd)
			ns += 1
		else:
			over.append(gd)
	if not over.is_empty():
		var cur = eq[clampi(int(p().st().gun), 0, maxi(0, eq.size() - 1))] if not eq.is_empty() else null
		eq.clear()
		eq.append_array(keep)
		p().st().gun = maxi(0, eq.find(cur))
		for gd in over:
			stowed().append(gd)
	sort_ready()
	# spare guns first out when the pack overflows (it shrank)
	var sw := stowed()
	while free_slots() < 0 and not sw.is_empty():
		var gd2: Dictionary = sw.pop_back()
		if g.get("gear") != null:
			g.gear.rack().append(gd2)
	p().st().gun = clampi(int(p().st().gun), 0, maxi(0, eq.size() - 1))
	settle()

# -------------------------------------------------------------- magazines

static func mag_key(gun: String) -> String:
	return "mag:" + gun

func mag_name(gun: String) -> String:
	return "%s magazine" % str(p().WEAPONS.get(gun, {}).get("name", gun))

## Spare magazines for a gun in your pack.
func mags(gun: String) -> int:
	return pack_count(mag_key(gun))

## Take one spare magazine. False when you're out.
func use_mag(gun: String) -> bool:
	return pack_take(mag_key(gun), 1) > 0

## Rounds left in the part-used magazine a reload last opened for a gun
## (a reload tops the gun up and keeps what's left, so nothing is wasted).
func loose(gun: String) -> int:
	return int(st().get("loose", {}).get(gun, 0))

## Rounds you could still load into a gun with a magazine of mag rounds.
func reserve(gun: String, mag: int) -> int:
	return mags(gun) * mag + loose(gun)

## A reload: up to need rounds into the gun, from the open magazine first,
## then from fresh ones. Returns the rounds loaded.
func draw_rounds(gun: String, need: int, mag: int) -> int:
	if not st().has("loose"):
		st().loose = {}
	var lz: Dictionary = st().loose
	var have := int(lz.get(gun, 0))
	while have < need and use_mag(gun):
		have += mag
	var got := mini(need, have)
	have -= got
	if have > 0:
		lz[gun] = have
	else:
		lz.erase(gun)
	return got

## Every gun you carry (ready and stowed), each key once.
func carried_keys() -> Array:
	var out: Array = []
	for gd in equipped() + stowed():
		var k := str(gd.get("key", ""))
		if k != "" and not out.has(k):
			out.append(k)
	return out

## The ones that take magazines (living guns regrow their own ammo).
func mag_keys() -> Array:
	return carried_keys().filter(func(k): return not p().WEAPONS.get(k, {}).has("regrow"))

## Loose rounds picked up for a gun.
func add_loose(gun: String, n: int):
	if not st().has("loose"):
		st().loose = {}
	st().loose[gun] = loose(gun) + n

## Your ship's or base's armoury tops up your spare magazines: MAG_FREE for
## every gun you carry, as far as your inventory has room. Free. Returns
## magazines added.
func restock(say := true) -> int:
	var added := 0
	for k in mag_keys():
		var want := int(p().MAG_FREE) - mags(k) - (1 if loose(k) > 0 else 0)
		if want > 0:
			added += pack_add(mag_key(k), want)
	st().mags_seeded = true
	if added > 0 and say:
		g.notify("Armoury restocked %d spare magazine%s" % [added, "" if added == 1 else "s"], Color("#8fe07a"))
	return added

## Saves from before magazines (and a new game that goes straight to a
## site) get their first free top-up once, wherever you are.
func first_mags():
	if not bool(st().get("mags_seeded", false)):
		st().mags_seeded = true
		restock(false)

## The gun shop's ammo wall: buy n spare magazines for a gun.
func buy_mag(gun: String, n := 1, price := -1.0) -> bool:
	var each: float = p().mag_price(gun) if price < 0.0 else price
	if room_for(mag_key(gun)) < n:
		g.notify("No room in your inventory for more magazines", Color("#ff8a4a"))
		return false
	if float(g.S.credits) < each * n:
		g.notify("Not enough credits", Color("#ff8a4a"))
		return false
	g.S.credits = float(g.S.credits) - each * n
	pack_add(mag_key(gun), n)
	g.notify("%s x%d into your pack (%d spare)" % [mag_name(gun), n, mags(gun)], Color("#8fe07a"))
	return true

# ------------------------------------------------------------- containers

## Whether you can take an item now, and why not: "" when you can.
func take_lock(k: String, n := 1) -> String:
	match kind_of(k):
		"cr":
			return ""
		"cargo":
			return "Bulk cargo: tag it for your loader robots"
		"gun":
			var gk := k.split(":")[1] if k.split(":").size() > 1 else "pistol"
			return "" if can_carry(gk) else "No room for it (you carry %s; a spare takes %d inventory slots)" % [p().carry_text(), gun_slots(gk)]
		"medpen":
			return "" if int(p().st().medpens) < int(p().MEDPEN_MAX) else "Medpen belt full"
		"grenade":
			return "" if int(p().st().get("grenades", 0)) < p().grenade_max() else "Grenade belt full"
		"boost":
			return "" if g.boosts.room(k.split(":")[1]) > 0 else "You carry all of those you can"
		"food":
			return "" if g.gear.count(g.gear.st().pouch) < int(g.gear.POUCH_MAX) else "Food pouch full"
	return "" if room_for(k) >= mini(n, 1) else "Inventory full (%d / %d slots)" % [used(), capacity()]

## Take up to n units of an item out of a container entry. Returns units
## taken (the entry is reduced; remove empty entries with tidy()).
func take(entry: Dictionary, n := -1) -> int:
	var k := str(entry.k)
	var want := int(entry.n) if n < 0 else mini(n, int(entry.n))
	var got := 0
	match kind_of(k):
		"cr":
			g.S.credits = float(g.S.credits) + want
			got = want
		"gun":
			var parts := k.split(":")
			while got < want and can_carry(parts[1]):
				give_gun(entry.gd if entry.get("gd") is Dictionary else GunMods.from_item(k), false)
				got += 1
		"medpen":
			got = mini(want, int(p().MEDPEN_MAX) - int(p().st().medpens))
			p().st().medpens = int(p().st().medpens) + got
		"grenade":
			got = maxi(0, mini(want, p().grenade_max() - int(p().st().get("grenades", 0))))
			p().st().grenades = int(p().st().get("grenades", 0)) + got
		"boost":
			got = g.boosts.add(k.split(":")[1], want)
		"food":
			got = mini(want, int(g.gear.POUCH_MAX) - g.gear.count(g.gear.st().pouch))
			if got > 0:
				g.gear._add(g.gear.st().pouch, k.split(":")[1], got)
		"cargo":
			got = 0
		_:
			got = pack_add(k, want)
	entry.n = int(entry.n) - got
	return got

## Take everything that fits. Returns names of what was taken.
func take_all(items: Array) -> Array:
	var out: Array = []
	for e in items:
		if kind_of(str(e.k)) == "cargo":
			continue
		var n := take(e)
		if n > 0:
			out.append(("₢%d" % n) if str(e.k) == "cr" else (item_name(str(e.k)) + (" x%d" % n if n > 1 else "")))
	tidy(items)
	return out

static func tidy(items: Array):
	for i in range(items.size() - 1, -1, -1):
		if int(items[i].n) <= 0:
			items.remove_at(i)

## Put a pack item into a container (dropping it at a body or crate).
func drop_into(items: Array, k: String, n: int) -> int:
	var m := pack_take(k, n)
	if m > 0:
		for e in items:
			if str(e.k) == k and not e.has("hid"):
				e.n = int(e.n) + m
				return m
		items.append({"k": k, "n": m})
	return m

# ------------------------------------------------------ ship and stations

## Aboard your ship, in its hangar or at your base (not on a site or the
## high street): where your lockers and cupboards are.
func at_ship() -> bool:
	var sc = g.get("scenes")
	if sc != null and sc.in_mode():
		return not str(sc.get("mode")) in ["derelict", "warbase", "heart", "vault", "dock", "roofs", "afterhours", "casinovault", "drugvault", "burnroom", "druglab", "hulk", "refinery", "nest", "store", "pit"]
	var ex = g.get("exchange")
	if ex != null and ex.get("node") != null:
		return false
	return true

## At a station that buys loot (docked, or on its high street).
func at_market() -> bool:
	var ex = g.get("exchange")
	if ex != null and ex.get("node") != null:
		return true
	var sc = g.get("scenes")
	if sc != null and sc.in_mode() and str(sc.get("mode")) in ["derelict", "warbase", "heart", "vault", "dock", "roofs", "afterhours", "casinovault", "drugvault", "burnroom", "druglab", "hulk", "refinery", "nest", "store", "pit"]:
		return false
	return g.get("merchant") != null and g.merchant.docked()

func locker() -> Dictionary:
	return st().locker

func locker_cap() -> int:
	return maxi(1, int(g.gear.capacity().get("lockers", 1))) * LOCKER_PER if g.get("gear") != null else LOCKER_PER

func locker_used() -> int:
	var n := 0
	for k in locker():
		n += int(locker()[k])
	return n

## Move pack items into the ship: suit pieces to the armour stands and
## lockers (they're yours to wear from storage), valuables to the
## valuables locker (at your base, its safe). Returns units moved.
func unload(k: String, n: int) -> int:
	if not at_ship() or k.begins_with("mag:"):
		return 0      # magazines stay in your pack: the armoury keeps them topped up
	if k.begins_with("suit:"):
		var parts := k.split(":")
		var m := pack_take(k, n)
		for i in range(m):
			if p().owns(parts[1], parts[2]):
				# a spare of something you own: it goes for scrap value
				g.S.credits = float(g.S.credits) + value_of(k)
			else:
				p().grant(parts[1], parts[2])
		return m
	if g.losses.at_base():
		var m1 := pack_take(k, mini(n, g.losses.safe_room()))       # home: into the base's safe
		if m1 > 0:
			g.gear._add(g.losses.safe(), k, m1)
		return m1
	var room := locker_cap() - locker_used()
	var m2 := pack_take(k, mini(n, room))
	if m2 > 0:
		locker()[k] = int(locker().get(k, 0)) + m2
	return m2

func unload_all() -> int:
	var t := 0
	for it in pack().duplicate():
		t += unload(str(it.k), int(it.n))
	return t

func from_locker(k: String, n: int) -> int:
	if not at_ship():
		return 0
	var m := mini(n, mini(int(locker().get(k, 0)), room_for(k)))
	if m <= 0:
		return 0
	locker()[k] = int(locker()[k]) - m
	if int(locker()[k]) <= 0:
		locker().erase(k)
	return pack_add(k, m)

## Sell valuables (and spare suit pieces) from the pack or, docked, the
## locker. Returns credits earned.
func sell(k: String, n: int, from_locker_too := true) -> float:
	if not at_market():
		return 0.0
	var m := pack_take(k, n)
	if m < n and from_locker_too and LOOT.has(k) and (g.get("merchant") != null and g.merchant.docked()):
		var l := mini(n - m, int(locker().get(k, 0)))
		if l > 0:
			locker()[k] = int(locker()[k]) - l
			if int(locker()[k]) <= 0:
				locker().erase(k)
			m += l
	var v := value_of(k) * m
	if v > 0.0:
		g.earn(v)
		g.notify("Sold %s x%d: +₢%s" % [item_name(k), m, g.fmt(v)], Color("#ffd27a"))
	return v

func sell_value() -> float:
	var v := 0.0
	for it in pack():
		if LOOT.has(str(it.k)) and not kept(str(it.k)):
			v += value_of(str(it.k)) * int(it.n)
	return v

func sell_all() -> float:
	var t := 0.0
	for it in pack().duplicate():
		if LOOT.has(str(it.k)) and not kept(str(it.k)):
			t += sell(str(it.k), int(it.n), false)
	return t

# -------------------------------------------------------------- body boxes

func boxes() -> Array:
	return st().boxes

func boxes_for(mid: String) -> Array:
	return boxes().filter(func(b): return str(b.mid) == mid)

## You died at a place: everything on you waits there in a body box for
## losses.gd BOX_TIME. key: the place (derelict.gd body_key()). Returns the box.
func make_box(key: String, name: String, wi: int, at: Vector2) -> Dictionary:
	var mk: Dictionary = p().marks().duplicate()
	var items: Array = g.losses.strip(key == "")
	var kept := {}
	for it in items:
		var id := str(it.k).trim_prefix("suit:")
		if mk.has(id):
			kept[id] = mk[id]
	var box := {"mid": key, "site": name, "wi": wi, "p": [at.x, at.y], "items": items, "mk": kept, "left": g.losses.BOX_TIME}
	if items.is_empty() or key == "":
		return box
	boxes().append(box)
	while boxes().size() > MAX_BOXES:
		g.once.rescue(boxes().pop_front().items)
	return box

## Put a body box's gear back on: armour pieces you aren't wearing now are
## worn (what you wear goes to your ship's storage), weapons fill your
## slots, the rest goes in your pack. What doesn't fit stays in the box.
func recover(box: Dictionary) -> Array:
	g.losses.opened(box)
	var got: Array = []
	var items: Array = box.items
	var logs: Array = g.logbook.numbers(items)
	# armour first, so the core's slots are known before weapons and pack
	for sl in ["torso", "legs", "helmet", "pack"]:
		for e in items:
			var k := str(e.k)
			if k == "suit:%s:%s" % [sl, k.split(":")[-1]] and int(e.n) > 0:
				var key := k.split(":")[2]
				p().grant(sl, key)
				if p().wear(sl, key):
					e.n = int(e.n) - 1
					got.append(item_name(k))
	got.append_array(take_all(items))
	tidy(items)
	g.logbook.fetched(box, logs)
	if items.is_empty():
		boxes().erase(box)
	return got

## The contract a box waits on ended: the box is gone.
func drop_boxes(mid: String):
	for b in boxes_for(mid):
		g.losses.drop(b)

## For the HUD and wristlink: "Body box at Old Tether (5 items)".
func box_text() -> String:
	if boxes().is_empty():
		return ""
	return g.losses.box_line(boxes().back())
