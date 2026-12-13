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

static func ship(fac: String, cls: String) -> String:
	return str(SHIPS.get(fac, SHIPS.you).get(cls, SHIPS.you.get(cls, "vx_war_fighter")))

static func fx(fac: String) -> Dictionary:
	return FX.get(fac, FX.you)
