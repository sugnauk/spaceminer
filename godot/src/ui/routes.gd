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

## The ten apps, in rail order (keys 1-0 jump to them): [id, name, icon,
## [[page id, tab label], ...]]. The first page is the app's front page.
const APPS := [
	["home", "Home", "home", [["home", "Overview"], ["goals", "Goals"], ["log", "Log"]]],
	["contracts", "Contracts", "jobs", [["c_all", "All"], ["c_active", "Active"], ["c_combat", "Combat"], ["c_cargo", "Cargo"],
		["c_onfoot", "On foot"], ["c_salvage", "Salvage"], ["racing", "Racing"], ["c_backroom", "Back room"], ["jobs", "Space board"]]],
	["map", "Map", "map", [["galaxy", "Galaxy"], ["system", "System"], ["local", "Local"], ["area", "Area"], ["landing", "Landing"]]],
	["inventory", "Inventory", "inventory", [["inventory", "Carried"], ["deliveries", "Deliveries"], ["warehouse", "Warehouses"]]],
	["ship", "Ship", "ship", [["upgrades", "Loadout"], ["shipyard", "Hangar"], ["insurance", "Insurance"]]],
	["corp", "Corp", "corp", [["industry", "Industry"], ["fleet", "Fleet"], ["military", "Military"], ["plans", "Plans"],
		["colonies", "Colonies"], ["base", "Base"], ["crew", "Crew & hire"]]],
	["standing", "Standing", "factions", [["factions", "Factions"], ["law", "Law"]]],
	["market", "Market", "exchange", [["guide", "Advisor"], ["ships", "Ships"], ["trade", "Commodities"], ["market", "Ore prices"]]],
	["craft", "Craft", "craft", [["craft", "Recipes"], ["refine", "Refine"], ["craft_goals", "Goals"], ["craft_bench", "Bench"]]],
	["records", "Records", "records", [["career", "Pilot record"], ["codex", "Codex"], ["achievements", "Achievements"]]],
]

## Pages that open outside the Wristlink (Pause keeps Settings, proposal 3.4).
const PAUSE_PAGES := ["settings"]

## Every feature from the v0.28 UI audit (audit.md sections 2-6) and the page
## it lives on. Kiosks are "physical places" that also have their own route
## below; these are the hub pages you can read anywhere.
const FEATURES := {
	# Ship
	"upgrades": "upgrades", "loadout": "upgrades", "equipment": "upgrades",
	"shipyard": "shipyard", "hangar": "shipyard", "refit": "shipyard", "paint": "shipyard", "mods": "shipyard",
	"insurance": "insurance", "insurance_claim": "insurance",
	# Records
	"career": "career", "pilot_record": "career", "plots": "career", "salvage_log": "career", "exploration": "career",
	"codex": "codex", "achievements": "achievements", "trophies": "achievements",
	# Inventory
	"inventory": "inventory", "body_storage": "inventory", "ship_storage": "inventory", "hold": "inventory",
	"base_storage": "inventory", "deliveries": "deliveries", "deliver_toggle": "deliveries", "warehouse": "warehouse",
	# Corp
	"fleet": "fleet", "vehicles": "fleet", "military": "military", "doctrines": "military",
	"industry": "industry", "sectors": "industry", "bottleneck": "industry", "ore_line": "industry",
	"plans": "plans", "schematics": "plans", "retrofits": "plans", "research": "plans", "colonies": "colonies", "base_plan": "base", "base": "base",
	"crew": "crew", "companions": "crew", "hire": "crew", "haulers": "crew", "rentals": "crew",
	"mining_wing": "crew", "wingmen": "crew", "dropship_crew": "crew", "turret_crew": "crew",
	# Contracts
	"contracts": "c_all", "missions": "c_all", "jobs": "jobs", "combat_ladder": "jobs", "mission_board": "jobs",
	"active_contracts": "c_active", "merc_board": "c_combat", "bounties": "c_combat",
	"cargo_contracts": "c_cargo", "mining_contracts": "c_cargo", "rescue_calls": "c_salvage", "salvage_jobs": "c_salvage",
	"contracts_onfoot": "c_onfoot", "contract_hub": "c_onfoot", "back_room": "c_backroom", "racing": "racing",
	# Standing
	"factions": "factions", "reputation": "factions", "diplomacy": "factions", "land": "factions",
	"trade_routes": "factions", "foreign_tech": "factions",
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
	"craft": "craft", "crafting": "craft", "recipes": "craft", "blueprints": "craft", "refine": "refine",
	"crafting_grid": "refine", "craft_goals": "craft_goals", "goal_tree": "craft_goals",
	"craft_queue": "craft_bench", "craft_bench": "craft_bench", "nearest_bench": "craft_bench",
	# Home
	"home": "home", "corp_level": "home", "alerts": "home", "away_report": "home",
	"goals": "goals", "victory": "goals", "log": "log", "notifications": "log",
	# Pause
	"settings": "settings", "controls": "settings", "audio": "settings", "display": "settings", "accessibility": "settings",
}

## Old command-window ids and aliases from before v0.28 (still accepted by
## ui.open / ui.toggle, the --window dev flag and saved shortcuts).
const ALIASES := {"command": "@last", "wristlink": "@last", "menu": "@pause"}

## Hotkey actions (controls.gd) and what they open. Every action in the
## "Menus and windows" category must be here (the reachability test checks).
const ACTIONS := {
	"wristlink": "@last", "win_map": "@map", "win_inventory": "inventory", "win_contracts": "c_all", "win_codex": "codex",
	# old one-letter keys, kept as deep links for v0.28 (proposal 5.1)
	"win_upgrades": "upgrades", "win_shipyard": "shipyard", "win_fleet": "fleet", "win_industry": "industry",
	"win_research": "plans", "win_market": "guide", "win_galaxy": "galaxy", "win_factions": "factions",
	"win_military": "military", "win_colonies": "colonies", "win_goals": "goals", "win_racing": "racing",
	"win_craft": "craft", "win_jobs": "jobs",
	# actions in the same category that are not windows
	"menu": "@pause", "pause": "@pause", "quick_menu": "@quick",
}

## Every kiosk in the world (the "kind" a station, base, hangar or sales hall
## dispatches on) -> [where it is, the hub page that shows the same data].
## A kiosk is that page with its action buttons switched on (proposal 2.3).
const KIOSKS := {
	# exchange concourse and shops (stations/exchange.gd)
	"shop": ["Shop counter", "guide"], "wardrobe": ["Wardrobe mirror", "career"], "decor_cat": ["Decor catalogue", "guide"], "catalogue": ["Shop catalogue", "guide"],
	"lawdesk": ["Security office", "law"], "fabricator": ["Station fabricator", "craft_bench"], "suitshop": ["Suit outfitter", "inventory"],
	"missions": ["Contract Hub / Back Room", "c_onfoot"], "lift": ["Lift", "galaxy"], "stage_lift": ["Stage lift (any floor)", "galaxy"], "arcade": ["Arcade", "records_note"],
	# home base (stations/home_base.gd)
	"planner": ["Base planner", "base"], "bay": ["Hangar bay console", "shipyard"], "armoury": ["Armoury", "inventory"],
	"storage": ["Storage room / ship lockers", "inventory"], "workshop": ["Workshop", "shipyard"], "craft": ["Workshop bench", "craft_bench"],
	"galley": ["Galley", "craft_bench"], "trophy": ["Trophy pedestal", "achievements"], "ops": ["Mission terminal", "c_all"],
	"hire": ["Hire hall", "crew"], "hydro": ["Hydroponics", "base"], "bunk": ["Bunk", "base"], "mirror": ["Mirror", "career"],
	"range": ["Firing range", "career"], "ore": ["Ore line", "industry"], "utility": ["Utility room", "base"],
	# sales hall (stations/sales_hall.gd)
	"desk": ["Sales desk", "ships"], "deal": ["Ship display", "ships"],
	"hull": ["Hull display (Concord Yards)", "ships"], "unit": ["Drone and vehicle display", "fleet"],
	# hangar (stations/hangar.gd)
	"bench": ["Ship's bench", "craft_bench"], "seat": ["Pilot seat", "shipyard"], "board": ["Boarding ramp", "shipyard"],
	"repair": ["Damage spot", "career"], "cargo": ["Cargo hold", "inventory"],
	# v0.47 aboard (stations/hangar.gd): med beds, and a capital's flight deck
	"med_bed": ["Med bed", "career"], "flight_deck": ["Flight deck console (capitals)", "shipyard"],
	# space
	"fence": ["Black-market fence", "law"],
	# v0.29 planet surfaces (planets/surface.gd): what you can use on foot
	"sf_ship": ["Your landed ship (stow ore, take off)", "inventory"], "sf_kiosk": ["Landing-zone counter", "c_onfoot"],
	"sf_ore": ["Ore node (hand drill)", "inventory"], "sf_salvage": ["Wreck salvage point", "c_salvage"],
	"sf_crate": ["Supply crate", "inventory"], "sf_survivor": ["Crash survivors", "c_onfoot"], "sf_revive": ["Downed crewmate", "crew"],
	# the counters behind sf_kiosk (planets/surface.gd use_kiosk)
	"sf_contracts": ["Surface contract board", "c_onfoot"], "sf_tower": ["Control tower desk", "local"],
	"sf_med": ["Med bay", "career"], "sf_galley": ["Galley", "craft_bench"], "sf_fuel": ["Fuel & repair", "upgrades"],
	"sf_trade": ["Ore & salvage buyer", "market"], "sf_fab": ["Fabricator", "craft_bench"], "sf_outfit": ["Outfitter", "inventory"],
}

## A page that is really a note on another page (the arcade has no data of
## its own: its scores are in the pilot record).
const PAGE_ALIAS := {"records_note": "career"}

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
	if id in PAUSE_PAGES:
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
	return r in PAUSE_PAGES or r in ["@last", "@map", "@pause", "@quick"] or app_of(r) != ""
