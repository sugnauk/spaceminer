extends RefCounted
## Faction visual identity as data: which voxel model each military class
## uses, and how each faction's weapons and engines look. Gameplay code reads
## these tables; voxel_world.gd draws from them. Presentation only.
##
## Faction keys: "you" (player corporation), "vharr", "rust", "concord".

const CLASSES := ["fighter", "interceptor", "gunship", "corvette", "frigate",
	"destroyer", "cruiser", "battleship", "carrier", "dreadnought"]

## Model per faction and class (godot/assets/voxel/<name>.png/.json).
const SHIPS := {
	"you": {"fighter": "vx_war_fighter", "interceptor": "vx_war_interceptor", "gunship": "vx_war_gunship",
		"corvette": "vx_war_corvette", "frigate": "vx_war_frigate", "destroyer": "vx_war_destroyer",
		"cruiser": "vx_war_cruiser", "battleship": "vx_war_battleship", "carrier": "vx_war_carrier",
		"dreadnought": "vx_war_dreadnought", "repair": "vx_war_repair", "turret": "vx_war_pdturret"},
	"vharr": {"fighter": "vx_vharr_fighter", "interceptor": "vx_vharr_interceptor", "gunship": "vx_vharr_raider",
		"corvette": "vx_vharr_corvette", "frigate": "vx_vharr_frigate", "destroyer": "vx_vharr_destroyer",
		"cruiser": "vx_vharr_cruiser", "battleship": "vx_vharr_battleship", "carrier": "vx_vharr_carrier",
		"dreadnought": "vx_vharr_capital", "hauler": "vx_vharr_hauler"},
	"rust": {"fighter": "vx_rust_fighter", "interceptor": "vx_rust_interceptor", "gunship": "vx_rust_raider",
		"corvette": "vx_rust_corvette", "frigate": "vx_rust_frigate", "destroyer": "vx_rust_destroyer",
		"cruiser": "vx_rust_cruiser", "battleship": "vx_rust_battleship", "carrier": "vx_rust_carrier",
		"dreadnought": "vx_rust_capital", "repair": "vx_rust_repair", "hauler": "vx_rust_hauler"},
	"concord": {"fighter": "vx_concord_fighter", "interceptor": "vx_concord_interceptor", "gunship": "vx_concord_raider",
		"corvette": "vx_concord_corvette", "frigate": "vx_concord_frigate", "destroyer": "vx_concord_destroyer",
		"cruiser": "vx_concord_cruiser", "battleship": "vx_concord_battleship", "carrier": "vx_concord_carrier",
		"dreadnought": "vx_concord_capital", "hauler": "vx_concord_hauler"},
}

## Structures per faction.
const STRUCTS := {
	"you": {"outpost": "vx_struct_outpost", "shipyard": "vx_struct_shipyard", "beacon": "vx_struct_beacon"},
	"vharr": {"outpost": "vx_vharr_outpost", "shipyard": "vx_vharr_shipyard"},
	"rust": {"outpost": "vx_rust_outpost", "shipyard": "vx_rust_shipyard"},
	"concord": {"outpost": "vx_concord_outpost", "shipyard": "vx_concord_shipyard"},
}

## Shipyard construction (player): scaffold plus a hull stage by progress.
const BUILD_SCAFFOLD := "vx_build_scaffold"
const BUILD_STAGES := ["vx_build_hull_0", "vx_build_hull_1", "vx_build_hull_2"]
## Wreck debris, any faction.
const WRECKS := {"small": "vx_wreck_small", "medium": "vx_wreck_medium", "large": "vx_wreck_large",
	"chunks": ["vx_wreck_chunk_0", "vx_wreck_chunk_1", "vx_wreck_chunk_2"]}

## Weapons and engines per faction.
##  beam:  continuous weapons. shape: "solid" (straight core + bloom),
##         "pulse" (dashed packets), "twin" (two parallel strands),
##         "lance" (thick core with ring flares), "chain" (jagged arc).
##  bolt:  projectiles. style: "tracer" (short bright streak), "plasma"
##         (round glowing blob), "slug" (dark core, hot tip), "needle" (thin, fast).
##  plume: engine exhaust. shape: "cone" (tapered), "flare" (wide short
##         burst), "ragged" (flickering, uneven), "ring" (clean narrow jet with halo).
##  hit:   impact flash colour and spark count.
const FX := {
	"you": {
		"beam": {"col": Color("#ffb347"), "core": Color("#fff1d6"), "width": 2.0, "shape": "solid"},
		"bolt": {"col": Color("#ffd27a"), "style": "tracer", "len": 10.0, "size": 2.0},
		"plume": {"col": Color("#57b8ff"), "shape": "cone", "len": 1.0},
		"hit": {"col": Color("#ffb347"), "sparks": 8},
		"shield": null,
	},
	"vharr": {
		"beam": {"col": Color("#ff2a3a"), "core": Color("#ffd0d0"), "width": 2.6, "shape": "lance"},
		"bolt": {"col": Color("#ff3b4a"), "style": "plasma", "len": 6.0, "size": 3.2},
		"plume": {"col": Color("#ff2a3a"), "shape": "flare", "len": 1.3},
		"hit": {"col": Color("#ff4a3a"), "sparks": 12},
		"shield": null,
	},
	"rust": {
		"beam": {"col": Color("#3cff8a"), "core": Color("#e8ffd0"), "width": 1.8, "shape": "chain"},
		"bolt": {"col": Color("#ffb040"), "style": "slug", "len": 8.0, "size": 2.6},
		"plume": {"col": Color("#3cff8a"), "shape": "ragged", "len": 0.9},
		"hit": {"col": Color("#ffa040"), "sparks": 14},
		"shield": null,
	},
	"concord": {
		"beam": {"col": Color("#3cf0e0"), "core": Color("#f0fffd"), "width": 1.6, "shape": "twin"},
		"bolt": {"col": Color("#7ffcf0"), "style": "needle", "len": 14.0, "size": 1.4},
		"plume": {"col": Color("#3cf0e0"), "shape": "ring", "len": 1.1},
		"hit": {"col": Color("#bffcf6"), "sparks": 6},
		"shield": {"col": Color("#3cf0e0"), "alpha": 0.25},
	},
}

## Crews outside the big fleets: police, pirates and bounty hunters fly their
## own ships (art/voxel/pipeline/fine_crews.py). A warship keeps the faction
## and class it was spawned with for the rules; its crew (combat_view.gd
## crew()) only decides the model, its name, its engine colour and its lights.
##  ships: class -> [model, draw scale], a list to pick from by the ship's id.
const CREWS := {
	"police": {"name": "Police", "plume": {"col": Color("#57b8ff"), "shape": "cone", "len": 1.0}, "beacons": true, "ships": {
		"fighter": [["vx_police_outrider", 0.5]], "interceptor": [["vx_police_outrider", 0.55]],
		"gunship": [["vx_police_truncheon", 0.55]], "corvette": [["vx_police_bailiff", 0.55]],
		"frigate": [["vx_police_bailiff", 0.66], ["vx_police_truncheon", 0.66]],
		"destroyer": [["vx_police_magistrate", 0.68]], "cruiser": [["vx_police_magistrate", 0.78]]}},
	"pirate": {"name": "Pirates", "plume": {"col": Color("#ff8a3a"), "shape": "ragged", "len": 1.0}, "ships": {
		"fighter": [["vx_pirate_gaff", 0.48], ["vx_pirate_flenser", 0.42]], "interceptor": [["vx_pirate_flenser", 0.48]],
		"gunship": [["vx_pirate_marlinspike", 0.52]], "corvette": [["vx_pirate_grapnel", 0.55]],
		"frigate": [["vx_pirate_undertow", 0.6]], "destroyer": [["vx_pirate_undertow", 0.7]],
		"cruiser": [["vx_pirate_gallowglass", 0.82]]}},
	"hunter": {"name": "Bounty hunter", "plume": {"col": Color("#ffc04a"), "shape": "cone", "len": 1.1}, "ships": {
		"fighter": [["vx_hunter_headsman", 0.42]], "interceptor": [["vx_hunter_headsman", 0.45]],
		"gunship": [["vx_hunter_headsman", 0.6]], "corvette": [["vx_hunter_headsman", 0.6]]}},
	# the Swarm's newer broods fly among its older ships ("" = the fleet's own)
	"vharr": {"name": "Vharr Swarm", "plume": {"col": Color("#ff2a3a"), "shape": "flare", "len": 1.3}, "ships": {
		"fighter": [["vx_vharr_sliver", 0.36], ["", 1.0]], "gunship": [["", 1.0], ["vx_vharr_mantle", 0.5]],
		"corvette": [["vx_vharr_shrike", 0.52], ["", 1.0]], "carrier": [["vx_vharr_cradle", 0.85], ["", 1.0]]}},
}

## Ships the sides buy from the yards and fly among their own warships ("" =
## their own). Each side has its own makers, so a line of battle can be told by
## its colours: a new ship goes to the side that buys its maker's, and to no
## other. The Swarm buys from nobody.
##   concord  Corvane, Umbra and Halcyon   rust  Optimus, Atlas and Tidewright
##   you      WarTech and Helix
const MAKERS := {"concord": ["Corvane", "Umbra", "Halcyon"], "rust": ["Optimus", "Atlas", "Tidewright"], "you": ["WarTech", "Helix"]}
const BOUGHT := {
	"concord": {
		"fighter": ["", "halyard", "mistral", "vesper", "merlin", "sirocco"], "interceptor": ["", "starling", "halyard"],
		"gunship": ["", "flint", "consul"], "corvette": ["", "consul", "strix", "aurelia", "goshawk"],
		"frigate": ["", "castellan", "duskwing"], "destroyer": ["", "seneschal", "", "nocturne"], "cruiser": ["", "palatine", "cormorant", "gyrfalcon", "margrave"]},
	"rust": {
		"fighter": ["", "limpet", "barnacle"], "interceptor": ["", "cuttle", "badger"], "gunship": ["", "scrapjaw", "drover"],
		"corvette": ["", "mattock", "bullock", "turbot"], "frigate": ["", "percheron", "floe"],
		"destroyer": ["", "stevedore", "teamster", "dredger"], "cruiser": ["", "dragline", "clydesdale"]},
	"you": {
		"fighter": ["", "kestrel", "partisan", "sparrow", "buckler", "katar", "glaive"], "interceptor": ["", "talon", "swift", "stiletto"],
		"gunship": ["", "tusker", "tern"], "corvette": ["", "broadsword", "halberd", "mace"],
		"frigate": ["", "cataphract"], "destroyer": ["", "warhammer", "bombard"], "cruiser": ["", "culverin", "poleaxe", "claymore"]},
}
## How long a bought ship is drawn, by the class it serves as (world units
## before the model's own voxel size, like the fleets' ships).
const BOUGHT_LEN := {"fighter": 30.0, "interceptor": 34.0, "gunship": 48.0, "corvette": 58.0, "frigate": 78.0,
	"destroyer": 100.0, "cruiser": 122.0}

## The yard-built hull a warship flies, or "" for the side's own design.
static func bought(fac: String, cls: String, id: int) -> String:
	var l: Array = BOUGHT.get(fac, {}).get(cls, [])
	var k := str(l[posmod(id, l.size())]) if not l.is_empty() else ""
	return "vx_ship_" + k if k != "" else ""

## [model, scale] a crew flies for a class, or [] where it has none.
static func crew_ship(crew: String, cls: String, id: int) -> Array:
	var l: Array = CREWS.get(crew, {}).get("ships", {}).get(cls, [])
	if l.is_empty():
		return []
	var e: Array = l[posmod(id, l.size())]
	return e if str(e[0]) != "" else []

static func ship(fac: String, cls: String) -> String:
	return str(SHIPS.get(fac, SHIPS.you).get(cls, SHIPS.you.get(cls, "vx_war_fighter")))

static func fx(fac: String) -> Dictionary:
	return FX.get(fac, FX.you)

# ------------------------------------------------------ station identity
## Task 5.7: walkable stations look, light, sign, crowd and stock by the
## system's authority (galaxy identity), so a Clan hold is never mistaken for
## a Concord showroom. Read by stations/exchange.gd (palette, hall kit,
## dressing, floor names, shuttered shops, the black market room),
## station_crowd.gd (crowd mix) and shop_panel.gd (signage).
##   kit      hall kit suffix: "" (dark steel), "white" (Concord),
##            "clan" (rusted iron, green light lines), "hive" (black resin,
##            red glow), "gilt" (navy and gold); art/voxel/pipeline/interior.py
##   bg, amb  backdrop colour and ambient light; lamp: lamp colour and
##            strength; pool: the light pools on the floor (a = 0: none)
##   hall     the hall paint (floors, walls, signs); grain: shader grain
##   floors   the four floor names, bottom up; sub: the station's tagline
##   crowd    guard and crew shares, helmet and companion-bot chances,
##            size (x the floor's crowd)
##   decor    stand-in models for seating and plants (exchange DECOR_MODEL)
##   dress    extra set dressing: "banners" (clan war banners on the atrium)
##   closed   shops shuttered here (never the contract hub, security or yard)
const STATIONS := {
	"concord": {"name": "Aurelian Concord", "kit": "white", "bg": "#1c1712", "amb": "#7a6a58", "lamp": "#ffd6a0", "lamp_k": 0.6,
		"pool": "#ffc8803a", "hall": "#d8c8ae", "grain": 0.06, "sun": 0.68,
		"floors": ["CONCOURSE", "PROMENADE", "OUTFITTERS", "SHIPWORKS"], "sub": "Aurelian Concord showroom · all vendors",
		"crowd": {"plate": "warden", "guard": 0.2, "crew": 0.08, "helmet": 0.04, "bot": 0.16, "size": 1.0, "oruun": 0.10, "thessil": 0.05},
		"decor": {"plant": "vx_decor_bonsai", "planter": "vx_int_planter_big"}, "dress": "", "closed": []},
	"clans": {"name": "Rustbanner Clans", "kit": "clan", "bg": "#0b0705", "amb": "#6b4a30", "lamp": "#ffa850", "lamp_k": 1.15,
		"pool": "#ff8a3a4a", "hall": "#8a5a32", "grain": 0.2, "sun": 0.75,
		"floors": ["MUSTER DECK", "MESS HALL", "ARMOURY ROW", "SHIPWRIGHTS"], "sub": "Clan hold · banners, guns and scrap",
		"crowd": {"plate": "slagplate", "guard": 0.06, "crew": 0.38, "helmet": 0.3, "bot": 0.03, "size": 1.0, "oruun": 0.02, "thessil": 0.02},
		"decor": {"table": "vx_decor_table_long", "seat": "vx_decor_stool", "plant": "vx_int_clut_barrels", "planter": "vx_int_clut_crates"},
		"dress": "banners", "closed": ["decor"]},
	"swarm": {"name": "Vharr Swarm", "kit": "hive", "bg": "#0a0410", "amb": "#4a2a5e", "lamp": "#ff4a66", "lamp_k": 0.9,
		"pool": "#c02a5a40", "hall": "#5a3a7a", "grain": 0.16, "sun": 0.7,
		"floors": ["CUSTOMS HALL", "FEEDING DECK", "OUTSIDER STALLS", "BROOD WORKS"], "sub": "Swarm station · outsiders trade under customs",
		"crowd": {"plate": "vharr", "guard": 0.3, "crew": 0.2, "helmet": 0.65, "bot": 0.0, "size": 0.6},
		"decor": {"plant": "vx_decor_cactus", "planter": "vx_city_glowtree"}, "dress": "", "closed": ["barber", "threads", "decor", "paint"]},
	"free_port": {"name": "Free Port", "kit": "gilt", "bg": "#05060c", "amb": "#5a5038", "lamp": "#ffd27a", "lamp_k": 1.1,
		"pool": "#ffc85a3d", "hall": "#c9a24a", "grain": 0.1, "sun": 0.85,
		"floors": ["GRAND CONCOURSE", "NIGHT MARKET", "BAZAAR", "SHIPWORKS"], "sub": "Free port · everything is for sale",
		"crowd": {"plate": "vector", "guard": 0.08, "crew": 0.12, "helmet": 0.08, "bot": 0.22, "size": 1.2, "oruun": 0.10, "thessil": 0.07},
		"decor": {"plant": "vx_decor_bloom", "planter": "vx_decor_tree_small"}, "dress": "", "closed": []},
	"colony": {"name": "Independent colony", "kit": "", "bg": "#07060a", "amb": "#5c4f45", "lamp": "#ffc780", "lamp_k": 1.0,
		"pool": "#ff9e4d3d", "hall": "#c9a24a", "grain": 0.12, "sun": 0.8,
		"floors": ["CONCOURSE", "CONSUMABLES", "OUTFITTERS", "SHIPWORKS"], "sub": "Colony exchange · working station",
		"crowd": {"plate": "brace", "guard": 0.1, "crew": 0.3, "helmet": 0.15, "bot": 0.1, "size": 0.85, "oruun": 0.06, "thessil": 0.09},
		"decor": {}, "dress": "", "closed": []},
	"syndicate": {"name": "Syndicate", "kit": "", "bg": "#07060a", "amb": "#663d33", "lamp": "#ff7350", "lamp_k": 1.0,
		"pool": "#ff5a3a3d", "hall": "#7a3a26", "grain": 0.16, "sun": 0.8,
		"floors": ["CONCOURSE", "CONSUMABLES", "OUTFITTERS", "SHIPWORKS"], "sub": "Syndicate port · no questions asked",
		"crowd": {"plate": "marine", "guard": 0.04, "crew": 0.2, "helmet": 0.3, "bot": 0.05, "size": 0.8, "oruun": 0.02, "thessil": 0.01},
		"decor": {"plant": "vx_int_clut_canisters", "planter": "vx_int_clut_crates"}, "dress": "", "closed": ["decor", "paint"]},
	"none": {"name": "Uncharted", "kit": "", "bg": "#050403", "amb": "#4a4038", "lamp": "#ffc890", "lamp_k": 0.85,
		"pool": "#ffa8583a", "hall": "#6a645c", "grain": 0.14, "sun": 0.7,
		"floors": ["DOCK RING", "GALLEY", "STORES", "WORKSHOP"], "sub": "Frontier station · few vendors, long nights",
		"crowd": {"plate": "scav", "guard": 0.02, "crew": 0.45, "helmet": 0.5, "bot": 0.06, "size": 0.4, "oruun": 0.01, "thessil": 0.01},
		"decor": {"plant": "vx_int_clut_canisters", "planter": "vx_int_clut_crates", "seat": "vx_decor_stool"}, "dress": "",
		"closed": ["barber", "threads", "decor", "paint", "bots", "grill", "food2", "helmets"]},
}
## A faction that holds a system restyles its stations (a Vharr-held
## Highbank is a Swarm station); unclaimed systems keep the plain hall.
const STATION_OWNER := {"concord": "concord", "rust": "clans", "vharr": "swarm"}
## Seeded dev galaxies have no identity: their culture picks the style.
const STATION_CULTURE := {"concord": "concord", "rust": "clans", "vharr": "swarm", "traders": "free_port"}

static func station(key: String) -> Dictionary:
	return STATIONS.get(key, STATIONS.colony)

## The station style key for system si.
static func station_key(g, si: int) -> String:
	var gx = g.get("galaxy") if g != null else null
	if gx == null or si < 0:
		return "colony"
	if bool(g.db.systems[si].get("start", false)):
		return "colony"     # Kepler Reach's home exchange keeps the plain working hall under Concord rule
	var o := str(gx.sovereign(si))     # stations keep their look under an occupier
	if STATION_OWNER.has(o):
		return STATION_OWNER[o]
	var a := str(gx.identity(si).get("authority", ""))
	if STATIONS.has(a):
		return a
	return STATION_CULTURE.get(gx.culture_key(si), "colony")
