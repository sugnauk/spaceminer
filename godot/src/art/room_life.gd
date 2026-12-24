extends RefCounted
## What things do to the air and light around them: one row a model, read by
## src/art/air.gd whenever that model is drawn in a room, wherever that room
## is. A lamp you place in your quarters lights them the same way it lights a
## bar, and a new model only needs a row here.
##
## A row is a list of effects, each
##   [kind, offset from the model's middle (x, y on the floor, up), half its size
##    (across, and down the floor or up in the air), colour, strength, own number]
## Kinds: POOL a steady lamp (it lifts a little as you come near), FIRE light
## that leans and jumps, WATER a web of light through water, FAN a lamp behind
## a turning fan, LEAVES a lamp through leaves, HOLO light off a hologram,
## SUN daylight through a window, SHAFT light standing in the air, SCREEN the
## changing light of a television, BEAT light that pulses with music,
## THROB a machine's slow breath, STEAM,
## COLD (vapour that falls), EMBERS (own number: half its width in voxels),
## GLINT, HEAT (the air swims).

enum {POOL, SUN, WATER, FAN, LEAVES, SHAFT, HOLO, FIRE, DARK, STEAM, EMBERS, GLINT, COLD, SCREEN, BEAT, HEAT, THROB}

const WARM := Color(1.0, 0.72, 0.42)
const FLAME := Color(1.0, 0.62, 0.28)
const CYAN := Color(0.32, 0.85, 1.0)
const GREEN := Color(0.62, 1.0, 0.6)
const DAY := Color(1.0, 0.93, 0.82)
const VAPOUR := Color(0.95, 0.95, 1.0)
const GOLD := Color(1.0, 0.9, 0.62)

const _HEARTH := [[FIRE, Vector3(0, 40, 0), Vector2(120, 80), FLAME, 1.35], [FIRE, Vector3(0, 18, 0), Vector2(40, 26), Color(1.0, 0.62, 0.28), 0.9],
	[EMBERS, Vector3(0, 6, 12), Vector2(15, 38), Color(1.0, 0.55, 0.2), 0.9, 20.0], [HEAT, Vector3(0, 6, 14), Vector2(18, 26), Color.WHITE, 1.0]]
const _WINDOW := [[SUN, Vector3(0, 0, 0), Vector2(22, 46), DAY, 0.8], [SHAFT, Vector3(0, 4, 34), Vector2(26, 0), DAY, 0.1, 1.0]]
const _CUP := [[STEAM, Vector3(0, 0, 0), Vector2(4.5, 14), VAPOUR, 0.9]]
const _DISH := [[STEAM, Vector3(0, 0, 0), Vector2(6.5, 15), VAPOUR, 0.7]]

const OF := {
	# the home base
	"vx_at_hearth": _HEARTH,
	"vx_at_lamp": [[POOL, Vector3(6, 6, 0), Vector2(58, 44), WARM, 0.55], [SHAFT, Vector3(6, 2, 38), Vector2(20, 0), WARM, 0.10]],
	"vx_at_side": [[POOL, Vector3(0, 6, 0), Vector2(56, 42), WARM, 0.5]],
	"vx_at_kitchen": [[POOL, Vector3(0, 22, 0), Vector2(58, 30), WARM, 0.35], [STEAM, Vector3(3, 4, 27), Vector2(6, 22), VAPOUR, 1.0], [STEAM, Vector3(30, 2, 30), Vector2(4.5, 14), VAPOUR, 0.8]],
	"vx_at_coffee": [[STEAM, Vector3(3, 0, 11), Vector2(3.5, 9), VAPOUR, 0.6]],
	"vx_at_dining": [[STEAM, Vector3(0, 0, 18), Vector2(5, 12), VAPOUR, 0.6]],
	"vx_at_tree": [[LEAVES, Vector3(8, 18, 0), Vector2(46, 34), DAY, 0.42]],
	"vx_at_holo_table": [[HOLO, Vector3(0, 26, 0), Vector2(118, 96), CYAN, 0.42], [SHAFT, Vector3(0, 4, 52), Vector2(34, 0), CYAN, 0.07]],
	"vx_at_projector": [[HOLO, Vector3(0, 16, 0), Vector2(104, 70), CYAN, 0.4]],
	"vx_at_music": [[BEAT, Vector3(0, 10, 0), Vector2(52, 34), Color(0.78, 0.55, 1.0), 0.45]],
	"vx_at_console": [[SCREEN, Vector3(0, 20, 0), Vector2(36, 26), CYAN, 0.4]],
	"vx_at_media": [[SCREEN, Vector3(0, 34, 0), Vector2(62, 40), Color(0.5, 0.78, 1.0), 0.6]],
	"vx_wb_bench": [[POOL, Vector3(0, 18, 0), Vector2(56, 34), WARM, 0.4]],
	"vx_bh_globe": [[HOLO, Vector3(0, 10, 0), Vector2(44, 34), CYAN, 0.4]],
	"vx_bh_heater": [[FIRE, Vector3(0, 12, 0), Vector2(76, 54), FLAME, 1.2], [HEAT, Vector3(0, 0, 24), Vector2(14, 22), Color.WHITE, 0.9]],
	"vx_bh_crucible": [[FIRE, Vector3(0, 14, 0), Vector2(92, 64), FLAME, 1.5], [EMBERS, Vector3(0, 0, 18), Vector2(13, 34), Color(1.0, 0.55, 0.2), 0.9, 17.0], [HEAT, Vector3(0, 0, 20), Vector2(20, 30), Color.WHITE, 1.2]],
	"vx_bh_sound": [[BEAT, Vector3(0, 16, 0), Vector2(60, 40), Color(0.72, 0.5, 1.0), 0.6]],
	"vx_bh_drinks": [[POOL, Vector3(0, 18, 0), Vector2(40, 28), WARM, 0.4], [COLD, Vector3(0, 8, 0), Vector2(12, 7), VAPOUR, 0.35]],
	"vx_bh_game": [[HOLO, Vector3(0, 6, 0), Vector2(50, 38), Color(0.4, 1.0, 0.9), 0.4]],
	"vx_bh_herbs": [[LEAVES, Vector3(0, 14, 0), Vector2(46, 32), GREEN, 0.5]],
	"vx_bh_trellis": [[LEAVES, Vector3(0, 16, 0), Vector2(46, 32), GREEN, 0.5]],
	"vx_int_planter_big": [[LEAVES, Vector3(0, 14, 0), Vector2(48, 36), GREEN, 0.45]],
	"vx_ft_tank": [[WATER, Vector3(0, 40, 0), Vector2(100, 58), Color(0.45, 0.9, 1.0), 0.95]],
	"vx_arm_plinth": [[HOLO, Vector3(0, 6, 0), Vector2(42, 32), CYAN, 0.4]],
	"vx_int_wall_back_window": _WINDOW,
	"vx_at_wall_wood_window": _WINDOW,
	# what you buy for it
	"vx_decor_lamp_floor": [[POOL, Vector3(6, 6, 0), Vector2(62, 46), WARM, 0.7], [SHAFT, Vector3(6, 2, 38), Vector2(20, 0), WARM, 0.11]],
	"vx_decor_lamp_table": [[FIRE, Vector3(0, 6, 0), Vector2(44, 32), Color(1.0, 0.35, 0.5), 0.6]],
	"vx_decor_bloom": [[HOLO, Vector3(0, 6, 0), Vector2(46, 34), Color(0.6, 0.5, 1.0), 0.55], [EMBERS, Vector3(0, 0, 14), Vector2(12, 28), Color(0.7, 0.75, 1.0), 0.6, 16.0]],
	"vx_decor_hydro": [[LEAVES, Vector3(0, 12, 0), Vector2(46, 32), Color(0.9, 0.55, 1.0), 0.6]],
	"vx_decor_tree_big": [[LEAVES, Vector3(10, 24, 0), Vector2(62, 46), DAY, 0.5]],
	"vx_decor_tree_small": [[LEAVES, Vector3(7, 14, 0), Vector2(42, 30), DAY, 0.42]],
	"vx_decor_palm": [[LEAVES, Vector3(7, 16, 0), Vector2(44, 32), DAY, 0.42]],
	"vx_decor_bamboo": [[LEAVES, Vector3(7, 16, 0), Vector2(44, 32), DAY, 0.42]],
	"vx_decor_neon_noodle": [[POOL, Vector3(0, 22, 0), Vector2(48, 34), Color(1.0, 0.32, 0.55), 0.6]],
	"vx_decor_neon_planet": [[POOL, Vector3(0, 22, 0), Vector2(48, 34), Color(0.4, 0.85, 1.0), 0.6]],
	"vx_decor_screen": [[SCREEN, Vector3(0, 22, 0), Vector2(46, 32), Color(0.5, 0.78, 1.0), 0.6]],
	"vx_decor_table_bar": [[POOL, Vector3(0, 10, 0), Vector2(46, 30), WARM, 0.4]],
	"vx_decor_trophy": [[GLINT, Vector3(0, 0, 24), Vector2(7, 7), GOLD, 0.9]],
	# shops, bars, streets
	"vx_int_lamp": [[POOL, Vector3(0, 6, 0), Vector2(54, 40), WARM, 0.45]],
	"vx_int_arcade": [[SCREEN, Vector3(0, 16, 0), Vector2(38, 28), Color(0.8, 0.5, 1.0), 0.6]],
	"vx_int_vending": [[POOL, Vector3(0, 16, 0), Vector2(36, 26), CYAN, 0.4], [COLD, Vector3(0, 8, 0), Vector2(10, 6), VAPOUR, 0.3]],
	"vx_sh_food_fridge": [[POOL, Vector3(0, 14, 0), Vector2(38, 26), Color(0.7, 0.9, 1.0), 0.4], [COLD, Vector3(0, 9, 0), Vector2(16, 8), VAPOUR, 0.45]],
	"vx_sh_kitchen_grill": [[FIRE, Vector3(0, 26, 0), Vector2(74, 44), FLAME, 1.0], [STEAM, Vector3(-8, 0, 28), Vector2(9, 24), VAPOUR, 0.8], [HEAT, Vector3(0, 4, 26), Vector2(26, 20), Color.WHITE, 0.8]],
	"vx_sh_kitchen_noodles": [[STEAM, Vector3(-10, 0, 26), Vector2(8, 24), VAPOUR, 0.9], [STEAM, Vector3(12, 0, 26), Vector2(8, 21), VAPOUR, 0.8]],
	"vx_sh_kitchen_cafe": [[STEAM, Vector3(6, 0, 28), Vector2(5, 15), VAPOUR, 0.8]],
	"vx_sh_kitchen_bar": [[POOL, Vector3(0, 24, 0), Vector2(60, 34), Color(1.0, 0.6, 0.75), 0.4]],
	"vx_cd_fan": [[FAN, Vector3(0, 40, 0), Vector2(70, 50), WARM, 0.5, 0.6]],
	"vx_we_wok": [[FIRE, Vector3(0, 10, 0), Vector2(52, 38), FLAME, 1.0], [STEAM, Vector3(0, 0, 16), Vector2(8, 24), VAPOUR, 0.9]],
	"vx_cd_globe_base": [[HOLO, Vector3(0, 18, 0), Vector2(120, 90), CYAN, 0.45]],
	# what only one ship has (stations/ship_decks.gd)
	"vx_sk_duskwing_fire": [[FIRE, Vector3(0, 6, 0), Vector2(96, 72), FLAME, 1.3], [EMBERS, Vector3(0, 0, 12), Vector2(10, 34), Color(1.0, 0.55, 0.2), 0.9, 14.0], [HEAT, Vector3(0, 0, 12), Vector2(14, 24), Color.WHITE, 0.9]],
	"vx_sk_nomad_ring": [[FIRE, Vector3(0, 6, 0), Vector2(90, 64), FLAME, 0.9]],
	"vx_sk_floe_sauna": [[FIRE, Vector3(0, 18, 0), Vector2(74, 52), FLAME, 0.8], [STEAM, Vector3(0, 0, 24), Vector2(12, 26), VAPOUR, 0.9]],
	"vx_sk_skiff_stove": [[FIRE, Vector3(0, 12, 0), Vector2(46, 34), FLAME, 0.9], [HEAT, Vector3(0, 0, 18), Vector2(9, 16), Color.WHITE, 0.8]],
	"vx_sk_bullock_heater": [[FIRE, Vector3(0, 14, 0), Vector2(70, 46), FLAME, 1.0], [HEAT, Vector3(0, 0, 22), Vector2(20, 20), Color.WHITE, 0.8]],
	"vx_sk_quarryman_oven": [[FIRE, Vector3(0, 16, 0), Vector2(66, 44), FLAME, 1.0], [HEAT, Vector3(0, 0, 24), Vector2(14, 20), Color.WHITE, 0.8]],
	"vx_sk_trawler_range": [[FIRE, Vector3(0, 14, 0), Vector2(56, 36), FLAME, 0.7], [STEAM, Vector3(6, 0, 28), Vector2(6, 20), VAPOUR, 0.9]],
	"vx_sk_drover_oven": [[FIRE, Vector3(-4, 18, 0), Vector2(66, 44), FLAME, 1.0], [HEAT, Vector3(-4, 0, 24), Vector2(14, 20), Color.WHITE, 0.8]],
	"vx_sk_limpet_kiln": [[FIRE, Vector3(0, 16, 0), Vector2(56, 40), FLAME, 0.9], [HEAT, Vector3(0, 0, 40), Vector2(8, 18), Color.WHITE, 0.9]],
	"vx_sk_starling_decks": [[BEAT, Vector3(-30, 0, 0), Vector2(84, 80), Color(0.75, 0.45, 1.0), 0.6]],
	"vx_sk_swift_boards": [[WATER, Vector3(-14, 0, 0), Vector2(40, 90), Color(0.45, 0.9, 1.0), 0.4]],
	"vx_sk_barnacle_pool": [[WATER, Vector3(0, 4, 0), Vector2(56, 42), Color(0.45, 0.9, 1.0), 0.6]],
	"vx_sk_nightjar_amps": [[BEAT, Vector3(0, 16, 0), Vector2(62, 40), Color(1.0, 0.6, 0.35), 0.5]],
	"vx_sk_nomad_tree": [[LEAVES, Vector3(6, 16, 0), Vector2(50, 36), DAY, 0.42]],
	"vx_sk_hawkmoth_bower": [[LEAVES, Vector3(0, 14, 0), Vector2(54, 40), GREEN, 0.4]],
	"vx_sk_hawkmoth_pond": [[WATER, Vector3(0, 6, 0), Vector2(56, 42), Color(0.45, 0.9, 1.0), 0.6]],
}

## A ship's cabin, the same in every maker's kit (vx_sc_<maker>_<piece>).
const CABIN := {
	"galley": [[POOL, Vector3(0, 18, 0), Vector2(46, 28), WARM, 0.35], [STEAM, Vector3(6, 2, 24), Vector2(4.5, 15), VAPOUR, 0.8]],
	"fridge": [[COLD, Vector3(0, 8, 0), Vector2(9, 6), VAPOUR, 0.3]],
	"plant": [[LEAVES, Vector3(5, 10, 0), Vector2(32, 24), DAY, 0.4]],
	"console": [[SCREEN, Vector3(0, 14, 0), Vector2(34, 24), CYAN, 0.35]],
	"helm": [[HOLO, Vector3(0, 14, 0), Vector2(54, 38), CYAN, 0.35]],
	"med_station": [[POOL, Vector3(0, 14, 0), Vector2(36, 26), Color(0.55, 1.0, 0.85), 0.35]],
	"bunk": [[POOL, Vector3(0, 14, 0), Vector2(34, 26), WARM, 0.3]],
	"engine": [[THROB, Vector3(0, 12, 0), Vector2(70, 48), Color(0.45, 0.8, 1.0), 0.55], [HEAT, Vector3(0, 0, 16), Vector2(18, 24), Color.WHITE, 1.0]],
}
## Everything a station sells once: each catches the light now and then.
const _KEEP := [[GLINT, Vector3(4, 0, 16), Vector2(6, 6), GOLD, 0.8]]
## Drinks and dishes that come hot.
const HOT := ["coffee", "tea", "orbit_tea", "boiler_tea", "gilded_mocha", "lownote_broth", "clear_broth"]
const HOT_DISH := ["noodles", "hotpot", "scrap_stew", "habstew", "gamestew", "saffron_noodles", "chime_bowl", "tendril_soup", "bolt_dumplings", "port_dumplings", "ribs", "clan_roast", "huntroast", "furnace_sausage"]

static var _table := {}

## Model name -> its row.
static func table() -> Dictionary:
	if _table.is_empty():
		_table = OF.duplicate()
		_table["vx_sh_kitchen_grill_f1"] = OF["vx_sh_kitchen_grill"]
		_table["vx_sh_kitchen_grill_f2"] = OF["vx_sh_kitchen_grill"]
		for w in load("res://src/stations/ship_layout.gd").MAKERS.values():
			for k in CABIN:
				_table["vx_sc_%s_%s" % [w, k]] = CABIN[k]
		for k in HOT:
			_table["vx_int_food_" + k] = _CUP
		for k in HOT_DISH:
			_table["vx_int_food_" + k] = _DISH
		for k in load("res://src/stations/keepsakes.gd").ITEMS:
			if not _table.has("vx_keep_" + k):
				_table["vx_keep_" + k] = _KEEP
	return _table
