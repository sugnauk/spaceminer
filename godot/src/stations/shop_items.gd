extends RefCounted
## What the high street's shops sell (v0.23: two floors, open shopfronts on
## both sides of each street, grouped into sectors). A display holds an item
## ref {kind, key}; price, locks and buying go through the game's own
## purchase functions (the same ones the remote windows use), so the
## walkable shops and the remote shortcut can never disagree. When the trade
## module (g.trade) knows a kind, its prices and rules win.
##
## v0.25: the station is a stack of floors joined by lifts (see
## exchange.gd FLOORS). Each floor has a raised mezzanine with a row of
## shops along its back (row "n") and an open atrium with a row of shops
## along its front (row "s"):
##   Concourse (lobby): hangar lift, contract hub, back room, Concord Yards
##     and the doors to the ship sales hall.
##   Consumables (food): a cafe, a noodle bar, a grill and a bar (hunger, thirst and
##     small on-foot buffs, personal.gd FOODS), then combat stims and field
##     supplies (boosts.gd).
##   No two shops that stand together sell the same goods (test_no_overlap).
##   Outfitters (gear): barber, clothes, armour, helmets, guns, health shots.
##   Shipworks (ship): ship upgrades, mining gear, systems, ordnance,
##     drones, base kits, hauler hire and BOLT & BEEP, the companion bot shop.
##
## Each system's culture (galaxy.culture) changes what some shops carry and
## their prices; see stock().
##
## v0.66: research is gone, so the ship shops carry more. Gear, vehicles and
## plans (schematics, retrofits, charters: src/progression/plans.gd) each say
## where they are sold: every station, capitals (and your home system), or
## only in one culture's space. Those shops open with a catalogue terminal
## (kind "catalogue") listing everything they stock here (catalogue()); the
## pedestals feature the local specialities first, then the next upgrades.

const Keepsakes := preload("res://src/stations/keepsakes.gd")
const Refit := preload("res://src/core/refit.gd")
const Suits := preload("res://src/onfoot/suits.gd")
const GunMods := preload("res://src/onfoot/gun_mods.gd")
const Bosses := preload("res://src/onfoot/bosses.gd")
const GunData := preload("res://src/onfoot/gun_data.gd")
const GunTricks := preload("res://src/onfoot/gun_tricks.gd")
const Rarity := preload("res://src/onfoot/rarity.gd")

## Sectors: name and the colour shops in it are carpeted and signed in.
const SECTORS := [
	{"id": "style", "name": "STYLE QUARTER", "livery": Color("#d03a8a")},
	{"id": "armoury", "name": "ARMOURY", "livery": Color("#c8303a")},
	{"id": "food", "name": "CONSUMABLES", "livery": Color("#d9a522")},
	{"id": "ship", "name": "SHIP WORKS", "livery": Color("#e0631c")},
	{"id": "yard", "name": "YARDS & FLEETS", "livery": Color("#1fa89a")},
	{"id": "services", "name": "SERVICES", "livery": Color("#3a8fd8")},
	{"id": "home", "name": "HOME & GARDEN", "livery": Color("#5fae4a")},
]
## Shops. floor: the FLOORS id it is on; row: "n" (back of the
## mezzanine, facing south) or "s" (front of the atrium, facing north); col:
## west edge in tiles; front: shopfront model; ctr: what the keeper stands
## behind (counter, noodlebar or bar). id is what stock() and auto-routing use.
const ZONES := [
	# --- Concourse
	{"id": "contracts", "name": "CONTRACT HUB", "sub": "On-foot jobs · bounties", "sector": 5, "floor": "lobby", "row": "n", "col": 10, "front": "pillars"},
	{"id": "hidden", "name": "BACK ROOM", "sub": "No questions asked", "sector": 5, "floor": "lobby", "row": "n", "col": 26, "front": "neon"},
	{"id": "yard", "name": "CONCORD YARDS", "sub": "Small ships · ship insurance", "sector": 4, "floor": "lobby", "row": "s", "col": 12, "front": "neon"},
	# v0.26: pay fines, settle warrants, check your standing
	{"id": "law", "name": "SECURITY OFFICE", "sub": "Fines · warrants · standing", "sector": 5, "floor": "lobby", "row": "s", "col": 28, "front": "pillars"},
	# --- Consumables: food, then stims and field supplies (boosts.gd)
	{"id": "cafe", "name": "LONG HAUL ROASTERS", "sub": "Coffee and local bakes", "sector": 2, "floor": "food", "row": "n", "col": 4, "front": "arch"},
	{"id": "noodles", "name": "BELT NOODLES", "sub": "Noodles and local bowls", "sector": 2, "floor": "food", "row": "n", "col": 12, "front": "awning", "ctr": "noodlebar"},
	{"id": "grill", "name": "GRAV-GRILL", "sub": "Skewers and local grills", "sector": 2, "floor": "food", "row": "n", "col": 20, "front": "awning", "ctr": "noodlebar"},
	{"id": "bar", "name": "THE SLAG PIT", "sub": "Bar · stout and local pours", "sector": 2, "floor": "food", "row": "n", "col": 28, "front": "neon", "ctr": "bar"},
	{"id": "food2", "name": "KICKSTART", "sub": "Combat stims", "sector": 2, "floor": "food", "row": "s", "col": 8, "front": "neon"},
	{"id": "rations", "name": "LAST RESORT", "sub": "Field supplies · grenades and shield cells", "sector": 2, "floor": "food", "row": "s", "col": 16, "front": "pillars"},
	# --- Outfitters
	{"id": "barber", "name": "FADE & FLUX", "sub": "Barber · hair styles", "sector": 0, "floor": "gear", "row": "n", "col": 4, "front": "neon"},
	{"id": "threads", "name": "NEBULA THREADS", "sub": "Clothes · wardrobe mirror", "sector": 0, "floor": "gear", "row": "n", "col": 12, "front": "arch"},
	{"id": "helmets", "name": "HALO HELMS", "sub": "Helmets and visors", "sector": 1, "floor": "gear", "row": "s", "col": 8, "front": "neon"},
	{"id": "armour", "name": "IRONHIDE", "sub": "Body armour", "sector": 1, "floor": "gear", "row": "n", "col": 28, "front": "pillars"},
	{"id": "guns", "name": "GUN SHOP", "sub": "Personal weapons", "sector": 1, "floor": "gear", "row": "n", "col": 20, "front": "pillars"},
	{"id": "pharmacy", "name": "MEDI-SPARK", "sub": "Health shots", "sector": 1, "floor": "gear", "row": "s", "col": 24, "front": "arch"},
	# --- Shipworks
	{"id": "outfit", "name": "OUTFITTER", "sub": "Your corp's fitters · flight upgrades", "sector": 3, "floor": "ship", "row": "n", "col": 4, "front": "arch"},
	{"id": "outfit2", "name": "OUTFITTER MINING", "sub": "Mining beam, optics, tractor and drone upgrades", "sector": 3, "floor": "ship", "row": "n", "col": 12, "front": "arch"},
	{"id": "gear", "name": "RUSTBANNER WORKS", "sub": "Drills, beams and scanners", "sector": 3, "floor": "ship", "row": "n", "col": 20, "front": "pillars"},
	{"id": "systems", "name": "RUSTBANNER SYSTEMS", "sub": "Engines, reactors, holds", "sector": 3, "floor": "ship", "row": "n", "col": 28, "front": "pillars"},
	{"id": "ordnance", "name": "ORDNANCE DEPOT", "sub": "Ship guns, missiles and flares", "sector": 1, "floor": "ship", "row": "n", "col": 36, "front": "pillars"},
	{"id": "fleet", "name": "DRONE FLEETS", "sub": "Drones and fleet craft", "sector": 4, "floor": "ship", "row": "s", "col": 8, "front": "awning"},
	{"id": "modules", "name": "HABITAT WORKS", "sub": "Kits for your base", "sector": 4, "floor": "ship", "row": "s", "col": 16, "front": "arch"},
	{"id": "haulers", "name": "HAULAGE OFFICE", "sub": "Hire a hauler and crew", "sector": 5, "floor": "ship", "row": "s", "col": 24, "front": "awning"},
	{"id": "bots", "name": "BOLT & BEEP", "sub": "Companion bots", "sector": 4, "floor": "ship", "row": "s", "col": 32, "front": "neon"},
	# v0.25: decor shop on the shipworks floor
	{"id": "decor", "name": "GREEN THUMB", "sub": "Decor & Plants · furniture for your ship and base", "sector": 6, "floor": "ship", "row": "s", "col": 44, "front": "garden"},
	# v0.80: paints and liveries (paint_shop.gd, refit.gd)
	{"id": "paint", "name": "CHROMA WORKS", "sub": "Paints and liveries · faction and maker colours", "sector": 3, "floor": "ship", "row": "n", "col": 44, "front": "neon"},
]
## The dish each food (personal.gd FOODS) shows on its display, its shop card
## and its slot in your pouch and fridge (food.py).
const FOOD_MODEL := "vx_int_food_"
## What each food place sells: its staple, the same everywhere, then the two
## dishes of the region you are in (region()). A dish is on one menu only.
const STAPLE := {"cafe": "coffee", "noodles": "noodles", "grill": "skewers", "bar": "brew"}
const REGION_MENU := {
	"frontier": {"cafe": ["tea", "bun"], "noodles": ["ration", "hotpot"], "grill": ["burger", "ribs"], "bar": ["fizz", "sour"]},
	"concord": {"cafe": ["orbit_tea", "star_cake"], "noodles": ["clear_broth", "rice_box"], "grill": ["reef_fish", "herb_cutlet"], "bar": ["senate_spritz", "white_vermouth"]},
	"rust": {"cafe": ["boiler_tea", "slab_bread"], "noodles": ["scrap_stew", "bolt_dumplings"], "grill": ["furnace_sausage", "clan_roast"], "bar": ["coolant_shot", "banner_ale"]},
	"vharr": {"cafe": ["resin_nectar", "spore_puffs"], "noodles": ["hive_jelly", "tendril_soup"], "grill": ["charred_carapace", "amber_grubs"], "bar": ["glow_sap", "brood_bitters"]},
	"traders": {"cafe": ["gilded_mocha", "honey_twist"], "noodles": ["port_dumplings", "saffron_noodles"], "grill": ["lantern_crab", "spiced_kebab"], "bar": ["gamblers_fizz", "gold_rum"]},
}
## Trading stations outside free-port space that cook the free ports' food.
const PORT_FOOD := ["crossroads"]
## Where a region's food is sold, for a dish's card.
const REGION_NAME := {"frontier": "on the Frontier", "concord": "in Concord space", "rust": "in Rustbanner space", "vharr": "in Vharr space", "traders": "at trading ports"}
## The real part each ship upgrade and gear slot shows (shipworks.py).
const PART := "vx_sh_part_"
const GEAR_SLOTS := ["weapon", "tractor", "scanner", "cargo", "engine", "reactor", "cooling", "aux", "bay"]
const SLOT_PART := {"weapon": "laser", "tractor": "tractor", "scanner": "range", "cargo": "cargo",
	"engine": "engine", "reactor": "reactor", "cooling": "cooling", "aux": "aux", "bay": "droneTech"}
const SLOT_NAME := {"weapon": "Mining tool", "tractor": "Tractor", "scanner": "Scanner", "cargo": "Cargo bay", "engine": "Engine",
	"reactor": "Reactor", "cooling": "Cooling", "aux": "Auxiliary", "bay": "Drone bay"}
const UP_FLIGHT := ["engine", "cargo", "fuel", "guns", "fleetPower"]
const UP_PART := {"guns": "vx_sh_sgun_cannon"}      # upgrades shown as something other than PART + key

## The shop that sells a ship upgrade: flight ones at the Outfitter, the rest at Outfitter Mining.
static func upgrade_zone(key: String) -> String:
	return "outfit" if UP_FLIGHT.has(key) else "outfit2"

## The model an upgrade shows on its stand.
static func part_model(key: String) -> String:
	return str(UP_PART.get(key, PART + key))

## Shops with a catalogue terminal, and the gear slots each one sells.
const CATALOGUE := {"outfit": [], "outfit2": [], "gear": ["weapon", "tractor", "scanner"],
	"systems": ["cargo", "engine", "reactor", "cooling", "aux", "bay"], "fleet": [], "modules": []}
const VENDOR := "exchange"
const MISSILE_PRICE := 220
const FLARE_PRICE := 60

var g
var city := false        # a capital city's counter (city_shop.gd): hulls sell here
var outpost := false     # a trading post on open ground: it sells the station's range
var fence := false       # task 5.7: this station's Back Room is a black market (exchange.gd)

func _init(game):
	g = game

static func zone_index(id: String) -> int:
	for i in range(ZONES.size()):
		if ZONES[i].id == id:
			return i
	return -1

static func livery(z: int) -> Color:
	if z < 0:
		return Color("#8562bb")      # a place in the Oruun quarter (oruun_quarter.gd)
	return SECTORS[int(ZONES[z].sector)].livery

## This system's culture (galaxy.culture), or {} when there is none.
func culture() -> Dictionary:
	var gx = g.get("galaxy")
	if gx != null and gx.has_method("culture"):
		return gx.culture(g.db.system_of(int(g.S.current)))
	return {}

## The region whose food is cooked here (a REGION_MENU key).
func region() -> String:
	return g.casting.region(g.db.system_of(int(g.S.current)))

## What a food place serves in a region.
static func menu(zone: String, reg: String) -> Array:
	return [STAPLE[zone]] + REGION_MENU[reg][zone]

## The one region that cooks this dish, or "".
static func region_of(dish: String) -> String:
	for r in REGION_MENU:
		for z in REGION_MENU[r]:
			if REGION_MENU[r][z].has(dish):
				return r
	return ""

## Whose range the gun shop here sells (gun_data.gd HOUSES).
func house() -> String:
	var cu := culture()
	var up := GunData.house_of(str(cu.get("key", "frontier")), g.get("exchange") != null and g.exchange.at_den() and not city)
	if not city or outpost or g.get("sites") == null:
		return up
	return GunData.city_house(g.sites.capitals.maker(g.db.system_of(int(g.S.current))), up)

## The special only this station sells (keepsakes.gd, a decor key), or "" in a
## city, an outpost, a criminal base or aboard a warship.
func keepsake() -> String:
	if city or outpost or (g.get("exchange") != null and g.exchange.at_den()):
		return ""
	return Keepsakes.of(str(g.db.systems[g.db.system_of(int(g.S.current))].key))

## A shop's name and line on its sign, wherever you are now: the gun shop
## trades under its house's name.
static func title(game, z: int) -> Array:
	var room = game.scenes.mode_node if game != null and game.get("scenes") != null else null
	if room == null and game != null and game.get("exchange") != null:
		room = game.exchange.node
	return room.shop_sign(z) if room != null and room.has_method("shop_sign") else chain(game, z)

## The name it has everywhere else; the gun shop goes by its house.
static func chain(game, z: int) -> Array:
	var zd: Dictionary = ZONES[z]
	if str(zd.id) != "guns" or game == null or game.get("db") == null:
		return [str(zd.name), str(zd.sub)]
	var room = game.scenes.mode_node if game.get("scenes") != null else null
	if room == null and game.get("exchange") != null:
		room = game.exchange.node
	var it = room.get("items") if room != null else null
	if it == null or not (it is Object) or not it.has_method("house"):
		it = load("res://src/stations/shop_items.gd").new(game)
		if room != null and room.get("site") is Dictionary and not (room.site as Dictionary).is_empty():
			it.city = true
			it.outpost = str(room.site.get("kind", "")) == "outpost"
	var h: Dictionary = GunData.HOUSES[it.house()]
	return [str(h.name), str(h.sub)]

## The item refs a shop shows, at most 6 (one per display).
func stock(zone: String) -> Array:
	var out: Array = []
	var cu := culture()
	var p = g.get("personal")
	# ordinary stations sell basic gear off the shelves; the full catalogue
	# terminal is in capital space only (audit v0.71)
	var capital: bool = cu.is_empty() or bool(cu.get("capital", false))
	if CATALOGUE.has(zone) and capital:
		out.append({"kind": "catalogue", "key": zone})
	match zone:
		"outfit":
			for u in g.db.data.UP:
				if UP_FLIGHT.has(str(u.key)):
					out.append({"kind": "upgrade", "key": str(u.key)})
		"outfit2":
			for u in g.db.data.UP:
				if not UP_FLIGHT.has(str(u.key)):
					out.append({"kind": "upgrade", "key": str(u.key)})
		"gear", "systems":
			# this space's specialities first (the reason to come here),
			# then the next piece for each slot
			for it in specialities(zone):
				out.append(it)
			# v0.84: the next handheld mining tool (src/planets/ground_kit.gd)
			if zone == "gear" and g.get("sites") != null and g.sites.kit.next_tool() != "":
				out.append({"kind": "groundkit", "key": g.sites.kit.next_tool()})
			for s in CATALOGUE[zone]:
				if g.db.data.EQUIPMENT.has(s):
					var it := {"kind": "equipment", "key": s}
					if not _has_gear(out, s, gear_index(s)):
						out.append(it)
		"yard":
			# v0.85: only what this yard can sell. v0.91.1: every yard sells
			# small ships (purchases.station_hulls); every yard insures the
			# ships you own. Medium and larger hulls are sold on planets, so
			# a yard with nothing left to sell says where instead of showing
			# hulls it would refuse to sell.
			# a war rank puts that fleet's warships first (war_ranks.gd); the
			# open claims and the directory keep their places, small ships make room
			var claims := {}
			for c in g.ownership.st().claims:
				claims[int(c.hull)] = true
			var here: Array = g.purchases.station_hulls(int(g.S.current))
			var war: Array = g.wranks.hulls(int(g.S.current)).filter(func(i): return not g.S.hull_owned.has(i)).slice(0, 2)
			if not war.is_empty():
				here = war + here.filter(func(i): return not war.has(i)).slice(0, maxi(0, 5 - war.size() - claims.size()))
			for i in here:
				if not g.S.hull_owned.has(i):
					out.append({"kind": "hull", "key": int(i)})
				elif g.ownership.multi(int(i)):
					out.append({"kind": "spare", "key": int(i)})    # v0.196 another copy
			# v0.196: every ship is insured; the yard settles open claims
			var seen: Array = []
			for c in g.ownership.st().claims:
				if not seen.has(int(c.hull)):
					seen.append(int(c.hull))
					out.append({"kind": "insure", "key": int(c.hull)})
			# last, so it takes a display only when one is free
			out.append({"kind": "shipdir", "key": ""})
		"fleet":
			# the mech, until you own one (or to repair it)
			if g.get("sites") != null and (not g.sites.kit.has_mech() or bool(g.sites.kit.rv().wrecked)):
				out.append({"kind": "groundkit", "key": "mech"})
			for it in specialities(zone):
				out.append(it)
			for i in range(g.db.data.UNITS.size()):
				if out.size() >= 6:
					break
				if g.plans.sold_here(str(g.db.unit(i).get("sold", ""))) and not out.has({"kind": "unit", "key": i}):
					out.append({"kind": "unit", "key": i})
		"modules":
			for it in specialities(zone):
				out.append(it)
			for b in g.db.data.STRUCTURES:
				if out.size() < 6:
					out.append({"kind": "structure", "key": str(b.key)})
		"barber":
			for k in p.HAIR if p != null else {}:
				if k != "":
					out.append({"kind": "hair", "key": k})
		"threads":
			out.append({"kind": "wardrobe", "key": ""})
			for k in p.TORSO if p != null else {}:
				if k != "" and p.TORSO[k].get("clothes", false):
					out.append({"kind": "torso", "key": k})
			for k in p.TROUSERS if p != null else {}:
				out.append({"kind": "legs", "key": k})
			for k in p.HELMETS if p != null else {}:
				if p.HELMETS[k].get("hat", false):
					out.append({"kind": "helmet", "key": k})
		"armour":
			# the suit kiosk (every piece) and four whole sets on mannequins:
			# the one only this region sells, then three from other
			# categories, a different pick in each system
			out.append({"kind": "suitshop", "key": "all"})
			var si: int = g.db.system_of(int(g.S.current))
			var ws: String = g.wranks.armour_here()      # a war fleet's own, for its officers
			if ws != "":
				out.append({"kind": "suitset", "key": ws})
			out.append({"kind": "suitset", "key": Bosses.local_set(region())})
			var cats: Array = Suits.CATS.keys().filter(func(c): return c != Suits.cat_of(Bosses.local_set(region())))
			for n in range(3):
				var of: Array = Suits.sets_in(cats[posmod(si + n, cats.size())]).filter(func(k): return Bosses.sold(k))      # some are won, some sold elsewhere
				out.append({"kind": "suitset", "key": str(of[posmod(si / cats.size() + n, of.size())])})
			out.append({"kind": "pack", "key": str(Suits.PACK_ORDER[posmod(si, Suits.PACK_ORDER.size())])})
		"helmets":
			out.append({"kind": "suitshop", "key": "helmet"})
			for k in p.HELMETS if p != null else {}:
				if k != "" and not p.HELMETS[k].get("hat", false) and not p.HELMETS[k].get("rare", false) and not p.HELMETS[k].get("starter", false) and out.size() < 6:
					out.append({"kind": "helmet", "key": k})
		"guns":
			for k in GunData.guns_of(house()) if p != null else []:
				# lawful stations keep heavy weapons for pilots they trust
				if str(cu.get("law", "")) == "strict" and p.WEAPONS[k].get("heavy", false) and g.get("factions") != null and g.factions.standing("concord") < GunData.TRUSTED:
					continue
				out.append({"kind": "gun", "key": k})
			out = graded(out)
		"pharmacy":
			out.append({"kind": "medpen", "key": "medpen"})
		"cafe", "noodles", "grill", "bar":
			for k in menu(zone, region()):
				out.append({"kind": "food", "key": k})
		"food2":
			for k in g.boosts.STIMS + [g.boosts.LOCAL[region()].stim]:
				out.append({"kind": "boost", "key": k})
		"rations":
			out.append({"kind": "grenade", "key": "grenade"})
			for k in g.boosts.SUPPLIES + [g.boosts.LOCAL[region()].nade]:
				out.append({"kind": "boost", "key": k})
		"contracts":
			out.append({"kind": "missions", "key": "legal"})
		"hidden":
			# Gallows Rock's fixers post illegal work; elsewhere in lawless
			# space the Back Room is a black market that fences contraband
			out.append({"kind": "fence", "key": ""} if fence else {"kind": "missions", "key": "illegal"})
		"law":
			out.append({"kind": "lawdesk", "key": ""})
		"haulers":
			out.append({"kind": "hauler", "key": ""})
		"bots":
			var cm = g.get("companions")
			if cm != null:
				for k in cm.ORDER:
					out.append({"kind": "bot", "key": k})
				out.append({"kind": "botchip", "key": ""})
		"decor":
			# the catalogue stand (everything) first, then featured pieces
			# that change from station to station
			out.append({"kind": "decor_cat", "key": ""})
			for k in decor_featured(5):
				out.append({"kind": "decor", "key": k})
		"paint":
			# the catalogue counter, then featured schemes for your ship
			out.append({"kind": "paintshop", "key": ""})
			for k in paint_featured():
				out.append({"kind": "paint", "key": k})
		"ordnance":
			# space combat stage 2: ship guns (ship_guns.gd). Every depot has
			# laser repeaters; two more types rotate station to station
			var sg = g.get("sguns")
			if sg != null and not sg.hardpoints().is_empty():
				for k in gun_stock():
					out.append({"kind": "shipgun", "key": k})
			out.append({"kind": "missile", "key": ""})
			out.append({"kind": "flare", "key": ""})
			# v0.26: the station's crafting spot (crafting.gd)
			out.append({"kind": "fabricator", "key": ""})
	# the system's speciality: its culture adds one item to a shop
	# capitals have the capital shopping district: every shop fully stocked;
	# ordinary stations carry a smaller range (the speciality always shows)
	var cap: int = 6 if capital or zone == "yard" else 4    # v0.91.1: every yard is a full ship dealer
	# shops stage 1: the gun shop is a showroom with room for every gun it
	# sells (showroom.gd): three sidearms, three in the rack, three in cases
	if zone == "guns":
		cap = 9
	elif zone in ["food2", "rations"]:
		cap = maxi(cap, 6)                     # what this region alone sells has the last stand
	# the one thing only this station sells stands at the front of Habitat Works
	var special := keepsake() if zone == Keepsakes.ZONE else ""
	if special != "":
		out.insert(mini(1, out.size()), {"kind": "decor", "key": special})
		cap = maxi(cap, 5)
	out = out.filter(func(it): return sellable(it)).slice(0, cap)
	for extra in cu.get("extras", []):
		if str(extra.get("zone", "")) == zone and not out.has(extra.item) and sellable(extra.item):
			if out.size() >= cap:
				out.pop_back()
			out.append(extra.item)
	out = out.slice(0, maxi(6, cap))
	# shops stage 2: the gun shop's ammo wall sells spare magazines for the
	# guns you carry, on top of its guns
	var lo = g.get("loadout")
	if zone == "guns" and lo != null:
		for k in lo.mag_keys().slice(0, 3):
			out.append({"kind": "mag", "key": str(k)})
	# attachments: the bench with all of them, and two of this shop's own pick
	if zone == "guns" and g.get("gmods") != null:
		out.append({"kind": "gunbench", "key": ""})
		var all: Array = GunMods.MODS.keys()
		for i in range(2):
			out.append({"kind": "gunmod", "key": all[posmod(int(g.S.current) * 5 + i * 7, all.size())]})
	return out

## Kinds whose lock means "not sold to you here" (not "come back later"):
## a shelf never shows these locked (v0.85: shops only show what they can
## sell you).
const AWAY_LOCKS := ["hull", "unit", "paint", "botchip", "plan", "structure", "insure", "spare"]

## Can this shop sell (or fit, or serve) this item to you here? Locked
## items of the AWAY_LOCKS kinds can't be, so shelves leave them out.
## Ship gun types this station's Ordnance Depot sells: laser repeaters,
## then two of the others picked by the station.
func gun_stock() -> Array:
	var SG = preload("res://src/flight/ship_guns.gd")
	var rest: Array = SG.ORDER.slice(1)
	var n := int(g.S.current) * 7 + 3
	var a: String = rest[posmod(n, rest.size())]
	var b: String = rest[posmod(n + 1 + posmod(int(g.S.current), 2), rest.size())]
	var out := ["laser", a]
	if b != a:
		out.append(b)
	return out

## Better copies on show (onfoot/rarity.gd): one gun of the range is a Rare
## and, at two shops in three, another is an Epic. They change every FINE_T
## of play. Never the cheapest gun, and never a Relic: those are found or won.
## The shop's list (city_shop.gd) has the plain ones of these guns as well.
const FINE_T := 2700.0
const FINE_EPIC := 0.67
func graded(out: Array) -> Array:
	var guns: Array = out.filter(func(i): return str(i.kind) == "gun")
	guns.sort_custom(func(a, b): return float(GunData.WEAPONS[str(a.key)].price) < float(GunData.WEAPONS[str(b.key)].price))
	var pick: Array = guns.slice(1)
	if pick.is_empty():
		return out
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("fine|%d|%s|%s|%d" % [int(g.S.current), house(), city, int(float(g.S.get("play_time", 0.0)) / FINE_T)])
	var fine: Dictionary = pick.pop_at(rng.randi() % pick.size())
	fine["r"] = 1
	if not pick.is_empty() and rng.randf() < FINE_EPIC:
		pick[rng.randi() % pick.size()]["r"] = Rarity.EPIC
	return out

## The plain copies of what stock() shows as a better one, for a shop's list.
static func plain(l: Array) -> Array:
	var out: Array = []
	for it in l:
		if str(it.kind) == "gun" and int(it.get("r", 0)) > 0:
			out.append({"kind": "gun", "key": it.key})
		out.append(it)
	return out

## What this shop asks for a gun, by its tier.
func gun_price(key: String, r: int) -> float:
	return round(float(GunData.WEAPONS[key].get("price", 0)) * float(Rarity.PRICE[clampi(r, 0, 3)]) * markup("gun"))

func sellable(item: Dictionary) -> bool:
	if not AWAY_LOCKS.has(str(item.kind)):
		return true
	var d := info(item)
	return str(d.lock) == "" or bool(d.owned)

## What this shop sells only in this space (sold tag = this culture), then
## plans for it that are on sale here and not owned yet.
func specialities(zone: String) -> Array:
	var out: Array = []
	var ck := str(culture().get("key", ""))
	if ck != "":
		for s in CATALOGUE.get(zone, []):
			var list: Array = g.db.data.EQUIPMENT.get(s, [])
			for i in range(list.size()):
				if str(list[i].get("sold", "")) == ck and not g.S.owned[s].has(i):
					out.append({"kind": "equipment", "key": s, "i": i})
		if zone == "fleet":
			for i in range(g.db.data.UNITS.size()):
				if str(g.db.unit(i).get("sold", "")) == ck:
					out.append({"kind": "unit", "key": i})
	for k in g.plans.for_zone(zone):
		if not g.plans.has(k) and g.plans.sold_here(str(g.plans.def(k).get("sold", ""))):
			out.append({"kind": "plan", "key": k})
	return out

func _has_gear(list: Array, slot: String, i: int) -> bool:
	for it in list:
		if str(it.kind) == "equipment" and str(it.key) == slot and int(it.get("i", gear_index(slot))) == i:
			return true
	return false

## Everything a ship shop stocks here: its upgrades or gear (every piece
## sold in this space, owned ones too so you can refit), vehicles, kits and
## plans. The catalogue terminal and the capital city counters list this.
func catalogue(zone: String) -> Array:
	var out: Array = []
	match zone:
		"outfit", "outfit2":
			for u in g.db.data.UP:
				if upgrade_zone(str(u.key)) == zone:
					out.append({"kind": "upgrade", "key": str(u.key)})
		"gear", "systems":
			for s in CATALOGUE[zone]:
				var list: Array = g.db.data.EQUIPMENT.get(s, [])
				for i in range(list.size()):
					if list[i].get("craft", 0) or float(list[i].get("cost", 0)) <= 0.0:
						continue
					if g.S.owned[s].has(i) or g.plans.sold_here(str(list[i].get("sold", ""))):
						out.append({"kind": "equipment", "key": s, "i": i})
		"fleet":
			for i in range(g.db.data.UNITS.size()):
				if g.plans.sold_here(str(g.db.unit(i).get("sold", ""))):
					out.append({"kind": "unit", "key": i})
		"modules":
			for b in g.db.data.STRUCTURES:
				out.append({"kind": "structure", "key": str(b.key)})
	for k in g.plans.for_zone(zone):
		if g.plans.has(k) or g.plans.sold_here(str(g.plans.def(k).get("sold", ""))):
			out.append({"kind": "plan", "key": k})
	return out

## Featured paint at this station, for the ship you fly: the livery of the
## faction that runs the station, then the plain colours. (Everything else comes
## up at the ship auctions, careers/auctions.gd.)
func paint_featured() -> Array:
	var out: Array = []
	var rp = g.get("reputation")
	var sf: String = rp.station_faction(rp.here()) if rp != null else ""
	var hi := int(g.S.hull_id)
	var brand := str(g.db.hull(hi).get("brand", ""))
	var two: Array = []
	for p in Refit.PAINTS:
		var kind := str(p.get("kind", "basic"))
		if kind == "faction" and str(p.faction) == sf:
			if not out.any(func(x): return Refit.paint_kind(str(x)) == "faction"):
				out.push_front(str(p.key))    # one livery from the station's faction
		elif kind == "set" and g.purchases.refit.paint_lock(hi, str(p.key)) == "":
			out.append(str(p.key))
		elif kind == "maker" and brand.contains(str(p.brand)):
			if g.purchases.refit.paint_lock(hi, str(p.key)) == "":
				out.append(str(p.key))
		elif kind == "basic" and g.purchases.refit.paint_lock(hi, str(p.key)) == "":
			two.append(str(p.key))
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242 + int(g.S.current) * 17
	while out.size() < 5 and not two.is_empty():
		out.append(two.pop_at(rng.randi() % two.size()))
	return out

## Featured decor at this station: a plant first, then a mix, picked by
## the station so each exchange shows a different selection.
func decor_featured(n: int) -> Array:
	var Decor = load("res://src/stations/decor.gd")
	var rng := RandomNumberGenerator.new()
	rng.seed = 9001 + int(g.S.current) * 31
	var plants: Array = Decor.keys_in("plant")
	var rest: Array = []
	for k in Decor.CATALOGUE:
		if not str(Decor.CATALOGUE[k].cat) in ["plant", "keepsake", "find"] or k == "tree_big":
			rest.append(k)
	var out: Array = [plants[rng.randi() % plants.size()]]
	while out.size() < n and not rest.is_empty():
		var k = rest[rng.randi() % rest.size()]
		rest.erase(k)
		if not out.has(k):
			out.append(k)
	return out

func _trade_has(item: Dictionary) -> bool:
	var t = g.get("trade")
	return t != null and t.has_method("item_price") and float(t.item_price(item, int(g.S.current), VENDOR)) >= 0.0

## Next piece of equipment for a slot: the first one not owned yet that is
## sold here (v0.66: some gear is sold only in capitals or one culture's
## space; plans.gd sold_here).
func gear_index(slot: String) -> int:
	var list: Array = g.db.data.EQUIPMENT[slot]
	var owned: Array = g.S.owned[slot]
	var last := 0
	for i in range(list.size()):
		if list[i].get("craft", 0):     # craft-only gear comes from the bench
			continue
		last = i
		if not owned.has(i) and g.plans.sold_here(str(list[i].get("sold", ""))):
			return i
	return last

## Price factor at this station (its culture's markup on personal goods).
func markup(kind: String) -> float:
	var cu := culture()
	if kind in ["hair", "torso", "helmet", "legs", "pack", "suitset", "gun", "food", "medpen", "grenade", "mag", "boost"]:
		return float(cu.get("markup", 1.0))
	return 1.0

## Display info: {name, desc, price, lock, owned, model, scale}
func info(item: Dictionary) -> Dictionary:
	var d := {"name": "", "desc": "", "price": 0.0, "lock": "", "owned": false, "model": "vx_holo_cargo", "scale": 1.0, "verb": "Buy"}
	if _trade_has(item):
		var t = g.get("trade")
		d.price = float(t.item_price(item, int(g.S.current), VENDOR))
		d.lock = str(t.item_lock(item, int(g.S.current), VENDOR))
	var p = g.get("personal")
	match str(item.kind):
		"upgrade":
			for u in g.db.data.UP:
				if u.key == item.key:
					var lvl: int = g.ups.level(u.key)
					var next: int = mini(lvl + 1, int(u.max))
					d.name = "%s  %s %d" % [u.name, "Mark" if u.has("ship") else "Lv", next]
					d.desc = str(u.desc)
					if u.has("ship"):
						d.desc += " Fitted to your %s only." % str(g.db.hull(int(g.S.hull_id)).name)
					var um: Dictionary = g.ups.mats(u.key)
					if not um.is_empty() and lvl < int(u.max):
						d.desc += " Also needs " + g.db.mats_text(um) + "."
						if not g.industry.can_pay(0.0, um):
							d.lock = g.industry.missing_text(0.0, um)
					d.price = float(g.ups.cost(u.key))
					d.owned = lvl >= int(u.max)
					var why: String = g.ups.lock(u.key)
					if why != "":
						d.lock = why
					elif u.has("ship") and lvl < g.ups.STANDING_MARK:
						d.desc += " " + g.ups.road_text(u.key)
					d.model = part_model(u.key)
		"equipment":
			var slot := str(item.key)
			var i := int(item.get("i", gear_index(slot)))
			var m: Dictionary = g.db.eq(slot, i)
			d.name = str(m.name)
			d.desc = SLOT_NAME.get(slot, slot) + ". " + str(m.get("desc", ""))
			if slot == "weapon":
				var t: Dictionary = g.ship.sustained(m)
				if not t.needs.is_empty():
					d.desc += " For full damage on this ship: %s." % " and ".join(t.needs)
			d.price = float(m.get("cost", 0))
			d.owned = g.S.owned[slot].has(i)
			if d.owned:
				d.lock = "Fitted" if int(g.S.equipment[slot]) == i else ""
				d.verb = "Fit"
				d.price = 0.0
			elif d.lock == "":
				d.lock = g.equip_lock(slot, i)
			d.model = PART + str(SLOT_PART.get(slot, "cargo"))
		"hull":
			var i := int(item.key)
			var h: Dictionary = g.db.hull(i)
			d.name = str(h.name)
			d.desc = "%s · Class %s · %s. %s. Hull %d, shield %d, %d cargo cells, speed %d.%s Insured: claim ₢%s if lost." % [h.get("brand", ""), h.get("cls", "S"), h.get("role", "Hull"),
				Refit.loadout_text(h), int(240.0 * float(h.get("hp", 1.0))), int(60.0 * float(h.get("shield", 1.0))), int(h.get("cargo", 10)), int(200.0 * float(h.get("spd", 1.0))),
				(" " + str(h.gear) + "." if str(h.get("gear", "")) != "" else ""), g.fmt(g.purchases.insure_fee(i))]
			# v0.177 the price includes its bay in your base's hangar
			var bay: float = g.purchases.bay_fee(i)
			if bay > 0.0:
				d.desc += " Includes a ₢%s bay in your base's hangar." % g.fmt(bay)
			d.price = float(g.purchases.buy_cost(i))
			d.lock = g.hull_lock(i)
			d.model = "vx_ship_" + str(h.key)
			d.scale = -16.0      # fit the model to 16 voxels
		"unit":
			var k := int(item.key)
			var u: Dictionary = g.db.unit(k)
			d.name = str(u.name)
			d.desc = str(u.get("desc", ""))
			d.price = float(g.unit_cost(k))
			d.lock = g.unit_lock(k)
			d.model = g.vworld.unit_name(str(u.key)) if g.vworld != null else ""
			d.scale = -13.0
		"structure":
			var b: Dictionary = g.db.struct_by_key[item.key]
			d.name = str(b.name) + " kit"
			d.desc = str(b.get("desc", "")) + " Built at your base."
			d.price = float(b.cost)
			if not g.industry.can_build(item.key):
				d.lock = "Locked"
			elif g.world().structures.size() >= 26:
				d.lock = "Station is full"
			d.model = "vx_struct_" + str(item.key) if item.key != "refinery" else "vx_refinery"
			d.scale = -15.0
		"suitshop":
			d.name = "Suit catalogue" if str(item.key) == "all" else "Helmet catalogue"
			d.desc = "Every set, core, pair of legs and backpack we stock: light, medium and heavy, three tiers each. Helmets on their own are at Halo Helms." if str(item.key) == "all" else "Every helmet we stock: light, medium and heavy, three tiers each."
			d.verb = "Browse"
			d.model = ""
		"suitset":
			var sk := str(item.key)
			var sd: Dictionary = Suits.SETS.get(sk, {})
			d.name = "%s set (%s %s)" % [str(sd.get("name", sk)), Suits.CLASS_NAMES[int(sd.get("cls", 0))], Suits.TIER_NAMES[int(sd.get("tier", 1))]]
			d.desc = "%s, by %s. %s Core: %s. Perk: %s." % [str(Suits.CATS.get(Suits.cat_of(sk), "")), str(sd.get("maker", "")), str(sd.get("desc", "")), Suits.piece_text("torso", sk, p.mk_of("torso", sk)), Suits.perk_text(sk)] + Suits.whole_text(sk)
			if Suits.region_of(sk) != "":
				d.desc += " Only %s." % REGION_NAME[Suits.region_of(sk)]
			d.price = set_missing_price(sk) * markup("suitset")
			d.owned = set_missing_price(sk) <= 0.0
			d.model = "vx_chr_torso_" + sk
			d.scale = -14.0
			d.verb = "Buy and wear"
			if d.owned:
				d.verb = "Wear"
				d.lock = "Wearing" if worn_set(sk) else ""
		"legs", "pack":
			var slot3 := str(item.kind)
			var plain: bool = p.is_clothes(slot3, str(item.key))
			var pc: Dictionary = p.catalogue(slot3)[str(item.key)] if plain else Suits.piece(slot3, str(item.key))
			d.name = str(pc.get("name", item.key))
			d.desc = Suits.piece_text(slot3, str(item.key), p.mk_of(slot3, str(item.key))) + (". Needs a %s or heavier core." % Suits.CLASS_NAMES[int(pc.get("cls", 0))].to_lower() if slot3 == "pack" and int(pc.get("cls", 0)) > 0 else ".")
			if plain:
				d.desc = "Clothes: looks only."
			d.price = float(pc.get("price", 0.0)) * markup(slot3)
			d.owned = p.owns(slot3, str(item.key))
			d.model = ("vx_chr_pack_" if slot3 == "pack" else "vx_chr_legs_%s_idle" % str(item.key)) + (str(item.key) if slot3 == "pack" else "")
			d.scale = -14.0
			if d.owned:
				d.lock = "Wearing" if str(p.look().get(slot3, "")) == str(item.key) else ""
				d.verb = "Wear"
				d.price = 0.0
		"hair", "helmet", "torso":
			var slot2 := str(item.kind)
			var cat: Dictionary = p.catalogue(slot2)
			var it: Dictionary = cat.get(str(item.key), {})
			d.name = str(it.get("name", item.key))
			d.price = float(it.get("price", 0)) * markup(slot2)
			d.owned = p.owns(slot2, str(item.key))
			match slot2:
				"hair":
					d.desc = "A new hair style. Colours are free, here and at any mirror."
					d.model = "vx_chr_hair_" + str(item.key)
				"helmet":
					d.desc = "Shield %d on foot (recharges in cover)." % int(it.get("shield", 0))
					if it.get("hat", false):
						d.desc = "A hat: looks only, no shield."
					elif Suits.is_set(str(item.key)):
						d.desc = Suits.piece_text("helmet", str(item.key), p.mk_of("helmet", str(item.key))) + "."
					d.model = "vx_chr_helmet_" + str(item.key)
				"torso":
					if Suits.is_set(str(item.key)):
						d.desc = "Suit core: %s. Perk: %s." % [Suits.piece_text("torso", str(item.key), p.mk_of("torso", str(item.key))), Suits.perk_text(str(item.key))] + Suits.whole_text(str(item.key))
					elif it.get("clothes", false):
						d.desc = "Clothes: looks only. Wear it over your flight suit."
					else:
						d.desc = "Armour: +%d health, %d%% less damage%s." % [int(it.hp), int(float(it.cut) * 100.0), (", slower on foot" if float(it.speed) < 1.0 else "")]
					d.model = "vx_chr_torso_" + str(item.key)
			if it.has("region"):
				d.desc += " Only %s." % REGION_NAME[str(it.region)]
			d.scale = -14.0
			if d.owned:
				var worn: bool = str(p.look()[slot2]) == str(item.key)
				d.lock = "Wearing" if worn else ""
				d.verb = "Wear"
				d.price = 0.0
		"gun":
			var w: Dictionary = p.WEAPONS.get(str(item.key), {})
			var gr2 := int(item.get("r", 0))
			d.name = p.gun_name({"key": str(item.key), "r": gr2})
			var big: bool = str(w.get("cls", "big")) == "big"
			d.desc = "%s %s by %s. %s %d damage%s, %s, %d rounds. Range %dm." % [("Big gun" if big else "Sidearm"),
				("(slung on your back)" if big else "(thigh holster)"), str(w.get("maker", "Kessler Arms")), str(w.get("desc", "")),
				roundi(float(w.dmg) * float(p.RARITY_MULT[gr2])), (" x%d pellets" % int(w.pellets)) if int(w.pellets) > 1 else "", fire_text(w), roundi(float(w.mag) * p.mag_mult(gr2)), int(float(w.range) / 10.0)]
			d.trick = str(GunTricks.TRICKS.get(str(w.get("trick", "")), ""))
			d.price = gun_price(str(item.key), gr2)
			d.owned = p.has_gun(str(item.key), gr2) >= 0
			if d.owned:
				d.verb = "Equip"
				d.price = 0.0
				d.lock = "Equipped" if str(p.gun().key) == str(item.key) and int(p.gun().get("r", 0)) >= gr2 else ""
			d.model = "vx_gun_" + str(item.key)
			d.scale = -18.0 if big else -11.0
		"gunmod":
			var gm: Dictionary = GunMods.MODS.get(str(item.key), {})
			d.name = str(gm.get("name", item.key))
			d.desc = "%s: %s %s. Fits any gun with the place for it, except Vharr ones. You have %d loose." % [str(GunMods.SLOT_NAMES[gm.slot]), str(gm.desc), str(gm.short), g.gmods.loose(str(item.key))]
			d.price = g.gmods.price(str(item.key)) * markup("gun")
			d.model = "vx_gmod_" + str(item.key)
			d.scale = 1.0
		"gunbench":
			d.name = "Attachment bench"
			d.desc = "Sights, barrels, silencers and grips: see them on your own guns, buy them and have them fitted."
			d.verb = "Use"
			d.model = "vx_gmod_farglass"
			d.scale = 1.0
		"medpen":
			d.name = "Health shot"
			d.desc = "Heals %d on foot (Q). You carry %d of %d." % [int(p.medpen_heal()), int(p.st().medpens), p.MEDPEN_MAX]
			d.price = p.medpen_price() * markup("medpen")
			var gr = g.get("gear")
			if gr != null and int(p.st().medpens) >= p.MEDPEN_MAX:
				d.desc += " Spares go in your ship's med station (%d of %d)." % [int(gr.st().medcab), int(gr.capacity().meds)]
			if (gr == null and int(p.st().medpens) >= p.MEDPEN_MAX) or (gr != null and not gr.medpen_room()):
				d.lock = "Pockets full"
			d.model = "vx_holo_fuel"
			d.scale = -10.0
		"mag":
			var lo = g.loadout
			var gk := str(item.key)
			d.name = lo.mag_name(gk)
			d.desc = "A spare %d-round magazine: reload (R) takes one from your pack. You carry %d (%d to an inventory slot). Your ship and base armoury top you up to %d free." % [
				int(p.WEAPONS.get(gk, {}).get("case", p.WEAPONS.get(gk, {}).get("mag", 0))), lo.mags(gk), int(p.MAG_STACK), int(p.MAG_FREE)]
			d.price = p.mag_price(gk) * markup("mag")
			if not lo.carried_keys().has(gk):
				d.lock = "You don't carry one"
			elif lo.room_for(lo.mag_key(gk)) <= 0:
				d.lock = "Inventory full"
			d.model = "vx_sh_mag_box"
			d.scale = -10.0
		"grenade":
			d.name = "Frag grenade"
			d.desc = g.controls.fill("Thrown with {grenade}: hits through cover, staggers everyone in the blast and knocks shields aside. You carry %d of %d." % [int(p.st().get("grenades", 0)), p.grenade_max()])
			d.price = float(p.GRENADE_PRICE) * markup("grenade")
			if int(p.st().get("grenades", 0)) >= p.grenade_max():
				d.lock = "Belt full"
			d.model = "vx_boost_frag"
			d.scale = 1.0
		"boost":
			var bk := str(item.key)
			d.name = str(g.boosts.ITEMS[bk].name) + (" stim" if str(g.boosts.ITEMS[bk].kind) == "stim" else "")
			d.desc = g.boosts.card(bk)
			if g.boosts.region_of(bk) != "":
				d.desc += " Only %s." % REGION_NAME[g.boosts.region_of(bk)]
			d.price = float(g.boosts.ITEMS[bk].price) * markup("boost")
			if g.boosts.room(bk) <= 0:
				d.lock = "Belt full"
			d.model = "vx_boost_" + bk
			d.scale = 1.0
		"food":
			var f: Dictionary = p.FOODS.get(str(item.key), {})
			d.name = str(f.get("name", item.key))
			d.desc = "%s on foot for %d minutes." % [p.food_text(f), int(f.mins)]
			var only := region_of(str(item.key))
			if only != "":
				d.desc += " Only %s." % REGION_NAME[only]
			d.price = float(f.get("price", 0)) * markup("food")
			d.verb = "Drink" if p.is_drink(str(item.key)) else "Eat"
			if g.get("gear") != null and not p.wants(str(item.key)):
				d.desc += " You've had enough for now: it's packed to take away (pouch, then your ship's fridge)."
				d.verb = "Take away"
			d.model = FOOD_MODEL + str(item.key)
			d.scale = 1.0
		"chair":
			d.name = "Barber's chair"
			d.desc = "Take a seat and change your look: hair, beard, brows, face, eyes, marks and colours."
			d.verb = "Sit down"
			d.model = "vx_sh_barber_chair"
		"rack":
			d.name = {"torso": "Jackets and tops", "legs": "Trousers", "helmet": "Hats"}.get(str(item.key), "Clothes")
			d.desc = "Go through the rack and try anything on before you buy it."
			d.verb = "Browse"
			d.model = "vx_sh_rack_" + str(item.key)
		"wardrobe":
			d.name = "Fitting room"
			d.desc = "Try things on in front of the mirror: armour, clothes, hair, face and colours."
			d.verb = "Use"
			d.model = ""
		"missions":
			var illegal := str(item.key) == "illegal"
			d.name = "Black Market Contracts" if illegal else "Contract board"
			d.desc = "Illegal jobs: big pay, a crimestat if you're seen." if illegal else "Clear bandits, recover cargo, rescue crew, bounties."
			d.verb = "Browse"
			d.model = "vx_sh_stash_table" if illegal else "vx_ch_table"
			d.scale = -12.0
			if illegal and g.get("ground") != null and g.ground.hidden_lock() != "":
				d.lock = g.ground.hidden_lock()
		"fence":
			var cb = g.get("contraband")
			var v: float = cb.sale_value() if cb != null else 0.0
			d.name = "Black market fence"
			d.desc = ("Sell your contraband here, no questions asked: ₢%s for what you carry." % g.fmt(v)) if v > 0.0 else "Buys contraband, no questions asked, and knows what it fetches elsewhere."
			d.verb = "Deal"
			d.model = "vx_sh_stash_table"
			d.scale = -12.0
			if cb == null or not cb.black_market():
				d.lock = "The fence won't deal with you"
		"lawdesk":
			var lw = g.get("law")
			d.name = "Security terminal"
			d.verb = "Use"
			d.model = ""        # v0.91.2: the booking kiosk prop is the terminal (exchange.gd)
			d.scale = -12.0
			if lw != null and not lw.desk_here():
				d.desc = "An empty desk: lawless ports keep no records. Fines can only be paid in lawful space."
			elif lw != null and lw.record_total() > 0.0:
				d.desc = "Pay ₢%s to clear your fines and warrants. Also: your faction standing." % g.fmt(lw.record_total())
			else:
				d.desc = "Your record is clean. Check your faction standing, or turn yourself in."
		"hauler":
			d.name = "Hauler and crew"
			d.desc = "Waits outside this station for your next mining run (a mining contract supplies one free)."
			d.price = float(g.base.rent_cost())
			d.lock = g.base.hauler_lock()
			d.model = "vx_unit_hauler"
			d.verb = "Hire"
		"bot":
			var cm = g.companions
			var bk: Dictionary = cm.KINDS.get(str(item.key), {})
			d.name = str(bk.get("name", item.key)) + " companion bot"
			d.desc = str(bk.get("desc", "")) + " Follows you on foot and works aboard for free as a gunner (aim %d%%), engineer or co-pilot; chips make it better at each. You own %d of %d." % [int(cm.AIM_BASE * 100.0), cm.owned().size(), cm.MAX_BOTS]
			d.price = float(bk.get("price", 0.0))
			d.lock = cm.buy_lock(str(item.key))
			d.model = str(bk.get("model", ""))
			d.scale = 1.0
		"botchip":
			var cm2 = g.companions
			var tb: Dictionary = chip_target()
			d.name = "Bot upgrade chip"
			d.model = "vx_sh_chips"
			d.scale = -10.0
			if tb.is_empty():
				d.desc = "Makes a companion bot better at its job: +10% turret aim, faster repairs or quicker flares (two chips each)."
				d.lock = "You have no bots" if cm2.owned().is_empty() else "Every bot has both chips"
			else:
				d.desc = "Makes %s better at its job: +10%% aim, faster repairs or quicker flares (now %s). Two chips per bot." % [str(tb.name), cm2.skill_line(tb)]
				d.price = cm2.chip_price(tb)
		"decor":
			var dc = g.get("decor")
			var di: Dictionary = dc.info(str(item.key)) if dc != null else {}
			d.name = str(di.get("name", item.key))
			d.desc = str(di.get("desc", "")) + " Place it with Decorate in your ship or home base."
			if di.has("system"):
				d.desc = "Sold only at %s. " % dc.sold_at(str(item.key)) + str(d.desc)
				d.lock = dc.buy_lock(str(item.key))
			d.price = float(di.get("price", 0))
			if dc != null and dc.total(str(item.key)) > 0:
				d.desc += " You own %d." % dc.total(str(item.key))
			d.model = str(di.get("model", ""))
			d.scale = -15.0
		"catalogue":
			var zi := zone_index(str(item.key))
			d.name = "Catalogue"
			d.desc = "Everything %s stocks here: %d lines. Capitals carry the broad range; some lines are sold only in their makers' space." % [str(ZONES[zi].name) if zi >= 0 else "this shop", catalogue(str(item.key)).size()]
			d.verb = "Browse"
			d.model = ""
		"plan":
			var pl = g.plans
			var pd: Dictionary = pl.def(str(item.key))
			d.name = str(pd.get("name", item.key))
			d.desc = "%s. %s Sold in %s." % [pl.kind_name(str(item.key)), str(pd.get("desc", "")), pl.where_text(str(pd.get("sold", "")))]
			d.price = pl.price(str(item.key))
			d.owned = pl.has(str(item.key))
			d.lock = "Owned" if d.owned else pl.sold_lock(str(pd.get("sold", "")))
			d.model = "vx_sh_easel"
		"paintshop":
			d.name = "Paint catalogue"
			d.desc = "Every paint scheme and livery for your %s: faction liveries, maker signatures, two-tone liveries and solid colours." % str(g.db.hull(int(g.S.hull_id)).name)
			d.verb = "Browse"
			d.model = ""
		"paint":
			var rf = g.purchases.refit
			var hi := int(g.S.hull_id)
			var pd: Dictionary = Refit.paint_def(str(item.key))
			var h: Dictionary = g.db.hull(hi)
			d.name = str(pd.get("name", item.key))
			var what := "Solid colour"
			match str(pd.get("kind", "basic")):
				"faction":
					what = "Livery of the %s (needs Friendly standing, sold at their stations)" % (g.reputation.name_of(str(pd.faction)) if g.get("reputation") != null else str(pd.faction))
				"set":
					what = "Yours for owning every ship by %s, on any ship" % str(pd.maker)
				"maker":
					what = "%s signature livery, only on their hulls" % str(pd.brand)
				_:
					if pd.has("col2"):
						what = "Two-tone livery"
			d.desc = "%s. For your %s; it stays with the ship." % [what, str(h.name)]
			d.swatch = [Color(str(pd.get("col", "#ffffff"))), Refit.accent_of(pd)]
			d.owned = rf.paints_owned(hi).has(str(item.key))
			d.price = 0.0 if d.owned else rf.paint_price(hi, str(item.key))
			d.verb = "Apply" if d.owned else "Buy and apply"
			if rf.rented(hi):
				d.lock = "Rented ships can't be painted"
			elif rf.paint_of(g.S, hi) == str(item.key):
				d.lock = "Applied"
			else:
				d.lock = rf.paint_lock(hi, str(item.key))
			d.model = "vx_ship_" + str(h.key)
			d.scale = -16.0
		"kith":
			preload("res://src/stations/kith_desk.gd").fill_info(g, d, item)
		"story_stop":
			d.merge(preload("res://src/stations/story_stops.gd").info(g, item.sp), true)
		"oruun":
			preload("res://src/stations/oruun_quarter.gd").fill_info(d, item, g)
		"shipdir":
			# v0.85: says where the hulls this yard doesn't sell are sold
			# (v0.91.1: medium and larger, on planets)
			d.name = "Ship directory"
			d.desc = g.purchases.hull_market_note() + ". Your Wristlink's Shipyard app lists every hull."
			d.verb = "Where to buy"
			d.model = "vx_sh_directory"
			d.info_only = true
		"insure":
			# v0.196: an open insurance claim on one of your ships
			var ih := int(item.key)
			var hn := str(g.db.hull(ih).name)
			var c: Dictionary = g.ownership.next_claim(ih)
			d.name = "Claim: the " + hn
			if c.is_empty():
				d.desc = "Your %s is back at your base." % hn
				d.lock = "Settled"
			elif not bool(c.paid):
				d.desc = "Your %s was destroyed. Pay the claim (a tenth of its price) and it is back at your base in %s." % [hn, g.ownership.clock(float(c.left))]
				d.price = float(c.fee)
				d.verb = "Pay claim"
			else:
				d.desc = "Your %s is back at your base in %s. Rush it: twice the claim halves the wait." % [hn, g.ownership.clock(float(c.left))]
				d.price = g.ownership.rush_fee(c)
				d.verb = "Rush"
				d.lock = g.ownership.rush_lock(c) if g.ownership.rush_lock(c) != "Not enough credits" else ""
			d.model = "vx_ship_" + str(g.db.hull(ih).key)
			d.scale = -16.0
		"spare":
			var si := int(item.key)
			var sh: Dictionary = g.db.hull(si)
			d.name = "Another " + str(sh.name)
			d.desc = "You own %d. Another copy flies as a spare, or decks out a capital's hangar: bay ships launch as your wingmen in a fight." % g.ownership.copies(si)
			d.price = g.ownership.spare_cost(si)
			d.lock = g.ownership.spare_lock(si)
			d.model = "vx_ship_" + str(sh.key)
			d.scale = -16.0
		"decor_cat":
			d.name = "Full catalogue"
			d.desc = "Every plant, piece of furniture, display and wall piece GREEN THUMB sells (200 to ₢15,000)."
			d.verb = "Browse"
			d.model = "vx_decor_bonsai"
			d.scale = -15.0
		"groundkit":
			d.merge(g.sites.kit.shop_info(str(item.key)), true)
		"fabricator":
			d.name = "Fabricator bench"
			var crf = g.get("crafting")
			d.desc = "Build ship mods, ship parts, missiles and hunter's gear from your blueprints, and buy basic blueprints."
			if crf != null:
				d.desc += " You own %d of %d blueprints." % [crf.owned_count(), crf.bps().size()]
			d.verb = "Use"
			d.model = "vx_int_craft_bench"
			d.scale = -14.0
		"shipgun":
			var sg = g.sguns
			var k := str(item.key)
			var gt: Dictionary = sg.t(k)
			var slot: int = sg.next_slot(k)
			var sizes: Array = sg.hardpoints()
			d.name = str(gt.name)
			d.desc = str(gt.desc) + " Your guns: %s." % sg.fit_text()
			d.model = "vx_sh_sgun_" + k
			if slot < 0:
				d.lock = "Fitted" if not sizes.is_empty() else "No hardpoints"
				d.owned = not sizes.is_empty()
				d.price = 0.0
			else:
				d.price = sg.fit_cost(k, slot)
				d.verb = "Fit"
				d.desc += " Fits hardpoint %d (size %s, now %s)." % [slot + 1, str(sizes[slot]), str(sg.t(sg.kind(slot)).short)]
		"missile":
			d.name = "Missile"
			d.desc = "Heavy ordnance for your ship. You carry %d." % int(g.pilot.st().missiles)
			d.price = float(MISSILE_PRICE)
			if int(g.pilot.st().missiles) >= 8:
				d.lock = "Racks full"
			d.model = "vx_sh_missiles"
		"flare":
			d.name = "Flare pack"
			d.desc = "Decoys incoming missiles. You carry %d." % int(g.pilot.st().flares)
			d.price = float(FLARE_PRICE)
			if int(g.pilot.st().flares) >= 12:
				d.lock = "Racks full"
			d.model = "vx_sh_flares"
	# v0.26 reputation: Hostile owners refuse service, friends get a discount
	var rp = g.get("reputation")
	if rp != null:
		rp.shop_adjust(d, item)
	_dest_info(d, item)
	if d.lock == "" and not d.owned and not g.industry.can_pay(d.price, {}):
		d["short"] = true
	return d

## The bot an upgrade chip bought here goes to: your follower, else the first
## bot with a chip slot left.
func chip_target() -> Dictionary:
	var cm = g.get("companions")
	if cm == null:
		return {}
	var a: Dictionary = cm.active()
	if not a.is_empty() and cm.chip_price(a) > 0.0:
		return a
	for b in cm.owned():
		if cm.chip_price(b) > 0.0:
			return b
	return {}

## Buy at this station: its owner's discount and refusal (reputation.gd)
## wrap the purchase; ships carry their discount in purchases.hull_cost.
## v0.35 whole sets: the pieces you don't own yet, 10% off together.
func set_missing_price(key: String) -> float:
	var p = g.personal
	var t := 0.0
	var all := true
	for sl in Suits.SLOTS:
		if not p.owns(sl, key):
			t += float(Suits.piece(sl, key).price)
		else:
			all = false
	return Suits.set_price(key) if all else t

func worn_set(key: String) -> bool:
	for sl in Suits.SLOTS:
		if str(g.personal.look().get(sl, "")) != key:
			return false
	return true

## Buy the pieces of a set you're missing and put the whole set on.
func buy_set(key: String) -> bool:
	var p = g.personal
	var price: float = set_missing_price(key) * markup("suitset")
	if price > 0.0 and Bosses.earned(key):
		return false
	if float(g.S.credits) < price:
		g.notify("Not enough credits", Color("#ff8a96"))
		return false
	g.S.credits = float(g.S.credits) - price
	for sl in ["torso", "legs", "helmet"]:
		p.grant(sl, key)
		p.wear(sl, key)
	if price > 0.0:
		g.notify("Bought: %s set" % str(Suits.SETS[key].name), Color("#8fe07a"))
	return true

# ------------------------------------------------------------ delivery

## UI overhaul stage 3 (Angus 2026-12-21): personal kit you buy goes where
## you choose on the shop card: "you" (worn, in your hands or pack, on your
## belt, eaten) or "ship" (your ship's weapon wall, armour stands, med
## station or fridge, gear.gd). The shop's crew deliver to your ship while
## it is parked in this station's hangar or at this city's port; nothing is
## ever delivered to your base: you stock that yourself. The choice is
## remembered (S.gear.dest) and flips with the shop_dest key (F).
const DEST_KINDS := ["gun", "helmet", "torso", "legs", "pack", "suitset", "medpen", "food"]

func dest_applies(item: Dictionary) -> bool:
	return str(item.get("kind", "")) in DEST_KINDS and g.get("gear") != null

## Your choice: "you" or "ship".
func dest_pref() -> String:
	return "ship" if g.get("gear") != null and str(g.gear.st().get("dest", "you")) == "ship" else "you"

func set_dest(d: String):
	if g.get("gear") != null:
		g.gear.st().dest = "ship" if d == "ship" else "you"

func toggle_dest():
	set_dest("you" if dest_pref() == "ship" else "ship")

## Your ship is parked where the shop's crew can reach it.
func ship_parked() -> bool:
	if city:
		return true
	var ex = g.get("exchange")
	return ex != null and ex.inside()

## Why an item can't go to a place now ("" when it can).
func dest_lock(item: Dictionary, d: String) -> String:
	var k := str(item.kind)
	var key := str(item.get("key", ""))
	var p = g.personal
	var gr = g.gear
	if d == "ship":
		if not ship_parked():
			return "Your ship isn't parked here"
		var cap: Dictionary = gr.capacity()
		match k:
			"gun":
				if gr.rack().size() >= int(cap.get("guns", 0)):
					return "Weapon wall full"
			"medpen":
				if int(gr.st().medcab) >= int(cap.get("meds", 0)):
					return "Med station full"
			"food":
				if gr.count(gr.st().fridge) >= int(cap.get("food", 0)):
					return "Fridge full"
		return ""
	match k:
		"gun":
			var lo = g.get("loadout")
			if lo != null and not lo.can_carry(key):
				return "No room on you"
		"medpen":
			if int(p.st().medpens) >= int(p.MEDPEN_MAX):
				return "Belt full"
		"food":
			if not p.wants(str(item.key)) and gr.count(gr.st().pouch) >= int(gr.POUCH_MAX):
				return "Pouch full"
	return ""

## Where an item you buy now goes: your choice, unless only the other
## place can take it.
func dest_for(item: Dictionary) -> String:
	var d := dest_pref()
	var o := "you" if d == "ship" else "ship"
	if dest_lock(item, d) != "" and dest_lock(item, o) == "":
		return o
	return d

## Card info for the "where it goes" box: dest, and each place's lock.
func _dest_info(d: Dictionary, item: Dictionary):
	if not dest_applies(item) or bool(d.owned) or str(d.lock) != "" or d.get("info_only", false):
		return
	var lk := {"you": dest_lock(item, "you"), "ship": dest_lock(item, "ship")}
	d["dest"] = dest_for(item)
	d["dest_lock"] = lk
	if lk.you != "" and lk.ship != "":
		d.lock = "%s, and %s" % [str(lk.you), str(lk.ship).to_lower()]
		return
	if d.dest == "ship":
		d.verb = "Buy, send to ship"

## Buy and have the shop's crew carry it to your ship.
func _buy_to_ship(item: Dictionary) -> bool:
	var k := str(item.kind)
	var key := str(item.get("key", ""))
	var p = g.personal
	var gr = g.gear
	var lk := dest_lock(item, "ship")
	if lk != "":
		g.notify(lk, Color("#ff8a96"))
		return false
	var price := 0.0
	var nm := ""
	var where := ""
	match k:
		"gun":
			var w: Dictionary = p.WEAPONS.get(key, {})
			if w.is_empty() or w.get("rare", false):
				return false
			price = gun_price(key, int(item.get("r", 0)))
			nm = p.gun_name({"key": key, "r": int(item.get("r", 0))})
			where = "weapon wall"
		"helmet", "torso", "legs", "pack":
			var it: Dictionary = p.catalogue(k).get(key, {})
			if it.is_empty() or it.get("rare", false) or Bosses.earned(key):
				return false
			price = float(it.price)
			nm = str(it.name)
			where = "armour stand"
		"suitset":
			if Bosses.earned(key):
				return false
			price = set_missing_price(key) * markup("suitset")
			nm = "%s set" % str(Suits.SETS.get(key, {}).get("name", key))
			where = "armour stand"
		"medpen":
			price = p.medpen_price()
			nm = "Health shot"
			where = "med station"
		"food":
			var f: Dictionary = p.FOODS.get(key, {})
			if f.is_empty():
				return false
			price = float(f.price)
			nm = str(f.name)
			where = "fridge"
		_:
			return false
	if float(g.S.credits) < price:
		g.notify("Not enough credits", Color("#ff8a96"))
		return false
	g.S.credits = float(g.S.credits) - price
	match k:
		"gun":
			gr.rack().append({"key": key, "r": int(item.get("r", 0))})
		"helmet", "torso", "legs", "pack":
			p.grant(k, key)
		"suitset":
			for sl in ["torso", "legs", "helmet"]:
				p.grant(sl, key)
		"medpen":
			gr.st().medcab = int(gr.st().medcab) + 1
		"food":
			gr._add(gr.st().fridge, key, 1)
	g.notify("Bought: %s, sent to your ship's %s" % [nm, where], Color("#8fe07a"))
	return true

func buy(item: Dictionary) -> bool:
	var rp = g.get("reputation")
	if rp == null:
		return _buy(item)
	if rp.refusal() != "":
		return false
	var dc: float = rp.discount()
	if str(item.kind) == "hull" or dc <= 0.0:
		return _buy(item)
	var full: float = float(info(item).price) / (1.0 - dc)
	return rp.buy_discounted(func(): return _buy(item), full)

func _buy(item: Dictionary) -> bool:
	if _trade_has(item):
		return bool(g.get("trade").item_buy(item, int(g.S.current), VENDOR))
	var p = g.get("personal")
	if dest_applies(item) and not bool(info(item).owned):
		if dest_for(item) == "ship":
			return _buy_to_ship(item)
		var lk := dest_lock(item, "you")
		if lk != "" and str(item.kind) == "gun":
			g.notify(lk + ": send it to your ship", Color("#ff8a96"))
			return false
	match str(item.kind):
		"upgrade":
			return g.buy_upgrade(str(item.key))
		"equipment":
			return g.equip(str(item.key), int(item.get("i", gear_index(str(item.key)))))
		"plan":
			return g.plans.buy(str(item.key))
		"hull":
			if not city and not g.S.hull_owned.has(int(item.key)) and not g.purchases.hull_sold_here(int(item.key)):
				g.notify(g.purchases.hull_market_note(), Color("#f6e3a6"))
				return false
			return g.select_hull(int(item.key))
		"unit":
			return g.buy_unit(int(item.key))
		"structure":
			return g.industry.build(str(item.key), g.base.base_wi())
		"hair", "helmet", "torso", "legs", "pack":
			return p.buy(str(item.kind), str(item.key))
		"suitset":
			return buy_set(str(item.key))
		"gun":
			return p.buy_gun(str(item.key), int(item.get("r", 0)), gun_price(str(item.key), int(item.get("r", 0))))
		"gunmod":
			return g.gmods.buy(str(item.key), g.gmods.price(str(item.key)) * markup("gun"))
		"medpen":
			return g.gear.buy_medpen() if g.get("gear") != null else p.buy_medpen()
		"grenade":
			return p.buy_grenade()
		"boost":
			return g.boosts.buy(str(item.key), float(g.boosts.ITEMS[str(item.key)].price) * markup("boost"))
		"mag":
			return g.loadout.buy_mag(str(item.key), 1, p.mag_price(str(item.key)) * markup("mag"))
		"food":
			return g.gear.buy_food(str(item.key)) if g.get("gear") != null else p.eat(str(item.key))
		"hauler":
			return g.base.call_hauler(false)
		"fence":
			return g.get("contraband") != null and g.contraband.sell_all() > 0.0
		"bot":
			return g.companions.buy(str(item.key))
		"botchip":
			var tb: Dictionary = chip_target()
			return not tb.is_empty() and g.companions.buy_chip(int(tb.id))
		"decor":
			return g.get("decor") != null and g.decor.buy(str(item.key))
		"paint":
			return g.purchases.refit.apply_paint(int(g.S.hull_id), str(item.key))
		"groundkit":
			return g.sites.kit.buy(str(item.key))
		"insure":
			var c: Dictionary = g.ownership.next_claim(int(item.key))
			if c.is_empty():
				return false
			return g.ownership.pay(c) if not bool(c.paid) else g.ownership.rush(c)
		"spare":
			return g.ownership.buy_spare(int(item.key))
		"shipdir":
			g.notify(g.purchases.hull_market_note(), Color("#f6e3a6"))
			return false
		"shipgun":
			return g.sguns.buy(str(item.key))
		"missile":
			if float(g.S.credits) < MISSILE_PRICE:
				return false
			g.S.credits = float(g.S.credits) - MISSILE_PRICE
			g.pilot.st().missiles = int(g.pilot.st().missiles) + 1
			return true
		"flare":
			if float(g.S.credits) < FLARE_PRICE:
				return false
			g.S.credits = float(g.S.credits) - FLARE_PRICE
			g.pilot.st().flares = int(g.pilot.st().flares) + 2
			return true
	return false

## How a gun fires, for its shop card: "semi-automatic, 3.2 shots a second".
static func fire_text(w: Dictionary) -> String:
	match str(w.get("fire", "semi")):
		"auto":
			return "automatic, %d rounds a second" % int(round(float(w.rate)))
		"burst":
			return "%d-round bursts" % int(w.get("burst_n", 3))
		"pump":
			return "pump action"
		"spin":
			return "spins up to %d rounds a second" % int(round(float(w.rate)))
		"charge":
			return "charges between shots"
	return "semi-automatic, %.1f shots a second" % float(w.rate)
