extends RefCounted
## Route table (v0.28, issue #98): where every feature, hotkey and kiosk of
## the game lives in the Wristlink hub. It replaces the old command-window
## HUBS / TABS lists and the quick menu's window list, and
## test_hub_reachability (tests_rework.gd) walks all of it: a feature id, a
## hotkey or a kiosk kind with no route fails the build, so nothing is left
## orphaned as new screens arrive.
##
##   const Routes = preload("res://src/ui/routes.gd")
##   Routes.resolve("industry") -> ["corp", "industry"]
##   g.ui.open("industry")       # opens the Wristlink at Corp > Industry
##
## A page id ("sub") names one builder in the hub; each belongs to exactly
## one app. Feature ids, old window ids and hotkey actions all resolve to a
## page (or to Pause for settings, which stay out of the Wristlink).

## The seven apps (v0.71: Inventory and Craft joined Ship, Standing joined
## Records), in rail order (keys 1-7 jump to them): [id, name, icon,
## [[page id, tab label], ...]]. The first page is the app's front page.
const APPS := [
	["home", "Home", "home", [["home", "Overview"], ["news", "News"], ["people", "People"], ["goals", "Goals"], ["log", "Log"]]],
	["contracts", "Contracts", "jobs", [["c_all", "All"], ["c_active", "Active"], ["c_combat", "Combat"], ["c_mining", "Mining"],
		["c_cargo", "Cargo"],
		["c_onfoot", "On foot"], ["c_salvage", "Salvage"], ["c_backroom", "Black Market"], ["c_trade", "Street prices"]]],
	["map", "Map", "map", [["galaxy", "Galaxy"], ["system", "System"], ["local", "Local"], ["area", "Area"], ["landing", "Landing"]]],
	["ship", "Ship", "ship", [["upgrades", "Loadout"], ["inventory", "Inventory"], ["shipyard", "Hangar"], ["collection", "Collection"], ["logbook", "Logbook"], ["craft", "Blueprints"],
		["craft_bench", "Bench"], ["insurance", "Insurance"]]],
	["corp", "Corp", "corp", [["industry", "Industry"], ["fleet", "Fleet"],
		["colonies", "Stations"], ["outposts", "Outposts"], ["base", "Base"], ["crew", "Crew & hire"]]],
	["market", "Market", "exchange", [["guide", "Advisor"], ["ships", "Ships"], ["trade", "Commodities"], ["market", "Ore prices"]]],
	["records", "Records", "records", [["career", "Pilot record"], ["factions", "Factions"], ["law", "Law"], ["codex", "Codex"],
		["achievements", "Achievements"]]],
]

## Pages that open outside the Wristlink (Pause keeps Settings, proposal 3.4).
const PAUSE_PAGES := ["settings"]

## Pages of the Wristlink that are in no app: search, opened from the box in
## its header (finder.gd).
const TOOL_PAGES := ["search"]

## Every feature from the v0.28 UI audit (audit.md sections 2-6) and the page
## it lives on. Kiosks are "physical places" that also have their own route
## below; these are the hub pages you can read anywhere.
const FEATURES := {
	# Ship
	"upgrades": "upgrades", "loadout": "upgrades", "equipment": "upgrades",
	"shipyard": "shipyard", "hangar": "shipyard", "refit": "shipyard", "paint": "shipyard", "mods": "shipyard", "collection": "collection", "harbour": "collection", "logbook": "logbook", "ship_history": "logbook", "gun_history": "logbook",
	"insurance": "insurance", "insurance_claim": "insurance",
	# Records
	"career": "career", "pilot_record": "career", "plots": "career", "salvage_log": "career", "exploration": "career",
	"codex": "codex", "achievements": "achievements", "trophies": "achievements",
	# Inventory
	"inventory": "inventory", "body_storage": "inventory", "ship_storage": "inventory", "hold": "inventory",
	"base_storage": "inventory", "armoury": "inventory", "cargo_bay": "inventory",
	# Corp
	"fleet": "fleet", "vehicles": "fleet", "military": "fleet", "doctrines": "fleet", "warships": "fleet",
	"industry": "industry", "sectors": "industry", "bottleneck": "industry", "ore_line": "industry",
	"plans": "craft", "schematics": "craft", "retrofits": "craft", "research": "craft", "colonies": "colonies", "base_plan": "base", "base": "base",
	"outposts": "outposts", "outpost": "outposts", "land_claim": "outposts", "claims_ground": "outposts",
	"crew": "crew", "companions": "crew", "hire": "crew", "haulers": "crew", "rentals": "crew",
	"mining_wing": "crew", "wingmen": "crew", "dropship_crew": "crew", "turret_crew": "crew",
	# Contracts
	"contracts": "c_all", "missions": "c_all", "jobs": "c_combat", "combat_ladder": "c_combat", "mission_board": "c_all",
	"active_contracts": "c_active", "merc_board": "c_combat", "bounties": "c_combat",
	"cargo_contracts": "c_cargo", "mining_contracts": "c_mining", "rescue_calls": "c_salvage", "salvage_jobs": "c_salvage",
	"contracts_onfoot": "c_onfoot", "contract_hub": "c_onfoot", "back_room": "c_backroom", "street_prices": "c_trade", "dealers": "c_trade",
	# Standing
	"factions": "factions", "reputation": "factions", "diplomacy": "factions",
	"foreign_tech": "factions",
	"law": "law", "criminal_record": "law", "fines": "law", "prison": "law", "contraband": "law", "bounty_on_you": "law",
	# Market
	"guide": "guide", "buyers_guide": "guide", "ships": "ships", "ship_catalogue": "ships",
	"trade": "trade", "trade_terminal": "trade", "commodities": "trade", "price_data": "trade", "cargo_insurance": "trade",
	"market": "market", "ore_prices": "market",
	# Map
	"galaxy": "galaxy", "galaxy_map": "galaxy", "map": "galaxy", "system": "system", "system_map": "system",
	"local": "local", "local_map": "local", "logistics_overlay": "local",
	# v0.55 area maps: floor plans of wherever you are on foot (src/ui/area_map_ui.gd)
	"area": "area", "area_map": "area", "station_map": "area", "floor_plan": "area", "deck_plan": "area", "minimap": "area",
	# v0.29 planet landings (src/planets/site_map.gd)
	"landing": "landing", "site_map": "landing", "landing_sites": "landing",
	# Craft
	"craft": "craft", "crafting": "craft", "recipes": "craft", "blueprints": "craft", "refine": "craft_bench",
	"crafting_grid": "craft_bench", "craft_goals": "goals", "goal_tree": "goals",
	"craft_queue": "craft_bench", "craft_bench": "craft_bench", "nearest_bench": "craft_bench",
	# Home
	"home": "home", "alerts": "home", "away_report": "home",
	"goals": "goals", "victory": "goals", "log": "log", "notifications": "log",
	"news": "news", "galaxy_news": "news", "history": "news", "history_log": "news",
	"people": "people", "characters": "people", "leaders": "people", "rivals": "people",
	# Pause
	"settings": "settings", "controls": "settings", "audio": "settings", "display": "settings", "accessibility": "settings",
}

## Old command-window ids and aliases from before v0.28 (still accepted by
## ui.open / ui.toggle, the --window dev flag and saved shortcuts).
const ALIASES := {"command": "@last", "wristlink": "@last", "menu": "@pause",
	# the old window ids (their one-letter keys were removed in v0.71)
	"win_upgrades": "upgrades", "win_shipyard": "shipyard", "win_fleet": "fleet", "win_industry": "industry",
	"win_research": "craft", "win_market": "guide", "win_galaxy": "galaxy", "win_factions": "factions",
	"win_military": "fleet", "win_colonies": "colonies", "win_goals": "goals",
	"win_craft": "craft", "win_jobs": "c_combat"}

## Hotkey actions (controls.gd) and what they open. Every action in the
## "Menus and windows" category must be here (the reachability test checks).
const ACTIONS := {
	"wristlink": "@last", "win_map": "@map", "win_inventory": "inventory", "win_contracts": "c_all", "win_codex": "codex",
	# actions in the same category that are not windows
	"menu": "@pause", "pause": "@pause", "quick_menu": "@quick",
}

## Every kiosk in the world (the "kind" a station, base, hangar or sales hall
## dispatches on) -> [where it is, the hub page that shows the same data].
## A kiosk is that page with its action buttons switched on (proposal 2.3).
const KIOSKS := {
	# exchange concourse and shops (stations/exchange.gd)
	"shop": ["Shop counter", "guide"], "wardrobe": ["Wardrobe mirror / fitting room", "career"], "chair": ["Barber's chair", "career"], "rack": ["Clothes rack", "career"], "decor_cat": ["Decor catalogue", "guide"], "catalogue": ["Shop catalogue", "guide"], "paintshop": ["Paint shop", "shipyard"],
	"lawdesk": ["Security office", "law"], "fabricator": ["Station fabricator", "craft_bench"], "suitshop": ["Suit outfitter", "inventory"], "gunbench": ["Gun shop's attachment bench", "inventory"],
	"missions": ["Contract Hub / Black Market", "c_onfoot"], "oruun": ["Oruun exhibit or storyteller", "codex"], "kith": ["The Oruun and Thessil envoys", "c_all"], "lift": ["Lift", "galaxy"], "stage_lift": ["Stage lift (any floor)", "galaxy"],
	# home base (stations/home_base.gd)
	"planner": ["Base planner", "base"], "bay": ["Hangar bay console", "shipyard"], "armoury": ["Armoury", "inventory"],
	"giant_head": ["Giant beast trophy (base armoury)", "achievements"], "gun_bay": ["Gun wall bay (base and ship)", "inventory"], "pod": ["Suit pod (base and ship)", "inventory"], "suitbench": ["Armour bench (base workshop)", "inventory"], "telescope": ["Telescope (base observation deck)", "home"], "records": ["Record player (home base)", "base"],
	"storage": ["Storage room / ship lockers", "inventory"], "workshop": ["Workshop", "shipyard"], "craft": ["Workshop bench", "craft_bench"],
	"galley": ["Galley", "craft_bench"], "trophy": ["Trophy pedestal", "achievements"], "ops": ["Mission terminal / hub holo table", "c_all"], "map": ["Hub galaxy map console", "galaxy"], "hterm": ["Hangar terminal (base gallery)", "shipyard"], "fit": ["Empty armoury slot (fit a gun wall or suit pod)", "base"], "paint": ["Paint and mods bay (base)", "shipyard"],
	"pet_bed": ["Your cat's or dog's bed (home base)", "base"], "hire": ["Hire hall", "crew"], "hydro": ["Hydroponics", "base"], "bunk": ["Bunk", "base"], "mirror": ["Mirror", "career"],
	"cards": ["Games table (base and ship)", "base"], "play": ["Reel machine, arcade machine or pool table you placed", "base"], "curator": ["Museum curator (home base)", "base"], "exhibit": ["Museum exhibit (home base)", "base"], "photo": ["Your photo in a frame (home base)", "base"], "range": ["Firing range", "career"], "ore": ["Ore line", "industry"], "utility": ["Utility room", "base"],
	# sales hall (stations/sales_hall.gd)
	"desk": ["Sales desk", "ships"], "deal": ["Ship display", "ships"],
	"hull": ["Hull display (Concord Yards)", "ships"], "unit": ["Drone and vehicle display", "fleet"],
	# hangar (stations/hangar.gd)
	"bench": ["Ship's bench", "craft_bench"], "seat": ["Pilot seat", "shipyard"], "board": ["Boarding ramp", "shipyard"],
	"bulkhead": ["Bulkhead door (aboard your ship)", "career"], "repair": ["Damage spot", "career"], "cargo": ["Cargo hold", "inventory"],
	# UI overhaul stage 1: something you dropped on the floor (onfoot/floor_items.gd)
	"floor": ["Item on the floor (pick up)", "inventory"],
	# v0.47 aboard (stations/hangar.gd): med beds, and a capital's flight deck
	"med_bed": ["Med bed", "career"], "flight_deck": ["Flight deck console (capitals)", "shipyard"], "terminal": ["Bay services terminal (hangar)", "shipyard"],
	# your crew (onfoot/crew.gd): someone to hire or the rescue desk, and one of yours
	"person": ["Someone in a crowd / rescue desk", "crew"], "mate": ["One of your crew", "crew"],
	# space
	"fence": ["Black-market fence", "c_trade"], "dealer": ["City dealer (a back street of a capital)", "c_trade"], "store": ["Your store at a criminal base", "inventory"],
	# v0.29 planet surfaces (planets/surface.gd): what you can use on foot
	"sf_ship": ["Your landed ship (stow ore, take off)", "inventory"], "sf_kiosk": ["Landing-zone counter", "c_onfoot"],
	"sf_ore": ["Ore node (hand drill)", "inventory"], "sf_salvage": ["Wreck salvage point", "c_salvage"], "sf_scan": ["Field survey mark", "c_onfoot"],
	"sf_crate": ["Supply crate", "inventory"], "sf_survivor": ["Crash survivors", "c_onfoot"], "sf_revive": ["Downed crewmate", "crew"],
	# the counters behind sf_kiosk (planets/surface.gd use_kiosk)
	"sf_contracts": ["Surface contract board", "c_onfoot"], "sf_tower": ["Control tower desk", "local"],
	"sf_med": ["Med bay", "career"], "sf_galley": ["Galley", "craft_bench"], "sf_fuel": ["Fuel & repair", "upgrades"],
	"sf_trade": ["Ore & salvage buyer", "market"], "sf_fab": ["Fabricator", "craft_bench"], "sf_outfit": ["Outfitter", "inventory"],
	# v0.83 your outpost (planets/outposts.gd)
	"sf_claim": ["Claim terminal", "outposts"], "sf_silo": ["Outpost silo", "outposts"], "sf_bunk": ["Outpost hab", "outposts"],
	"sf_garage": ["Vehicle garage", "outposts"],
}

## Pages that are really a note on another page (none at the moment).
const PAGE_ALIAS := {}

# ------------------------------------------------------------------ lookup

## The app a page belongs to ("" for none).
static func app_of(page: String) -> String:
	for a in APPS:
		for s in a[3]:
			if s[0] == page:
				return a[0]
	return ""

static func app_def(id: String) -> Array:
	for a in APPS:
		if a[0] == id:
			return a
	return []

static func app_index(id: String) -> int:
	for i in range(APPS.size()):
		if APPS[i][0] == id:
			return i
	return -1

## Every page id in rail order.
static func pages() -> Array:
	var out: Array = []
	for a in APPS:
		for s in a[3]:
			out.append(s[0])
	return out

static func page_label(page: String) -> String:
	for a in APPS:
		for s in a[3]:
			if s[0] == page:
				return s[1]
	return page.capitalize()

## Any id (page, feature, alias, app, kiosk or action) -> page id, "@last",
## "@map", "@pause", "@quick", or "" when it has no route.
static func resolve(id: String) -> String:
	if id in PAUSE_PAGES or id in TOOL_PAGES:
		return id
	if app_of(id) != "":
		return id
	if PAGE_ALIAS.has(id):
		return PAGE_ALIAS[id]
	if FEATURES.has(id):
		return FEATURES[id]
	if ALIASES.has(id):
		return ALIASES[id]
	if ACTIONS.has(id):
		return ACTIONS[id]
	if not app_def(id).is_empty():
		return app_def(id)[3][0][0]
	if KIOSKS.has(id):
		return resolve(str(KIOSKS[id][1]))
	return ""

## True when an id leads somewhere real: a page of an app, Pause, or one of
## the hub's own targets.
static func routed(id: String) -> bool:
	var r := resolve(id)
	return r in PAUSE_PAGES or r in TOOL_PAGES or r in ["@last", "@map", "@pause", "@quick"] or app_of(r) != ""
