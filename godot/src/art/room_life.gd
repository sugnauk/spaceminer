extends RefCounted
## What things do to the air and light around them: one row a model, read by
## src/art/air.gd whenever that model is drawn in a room, wherever that room
## is. A lamp you place in your quarters lights them the same way it lights a
## bar, and a new model only needs a row here.
##
## A row is a list of effects, each
##   [kind, offset from the model's middle (x, y on the floor, up), half its size
##    (across, and down the floor or up in the air), colour, strength, own number]
## Kinds: POOL a steady lamp (it lifts a little as you come near; own number 1:
## neon, a colour each), FIRE light
## that leans and jumps, WATER a web of light through water, FAN a lamp behind
## a turning fan, LEAVES a lamp through leaves, HOLO light off a hologram,
## SUN daylight through a window, SHAFT light standing in the air, SCREEN the
## changing light of a television, BEAT light that pulses with music,
## THROB a machine's slow breath, STEAM,
## COLD (vapour that falls), EMBERS (own number: half its width in voxels),
## GLINT, HEAT (the air swims), HALO the glow in the air round a lamp (its
## offset's third number: how high the bulb hangs).

enum {POOL, SUN, WATER, FAN, LEAVES, SHAFT, HOLO, FIRE, DARK, STEAM, EMBERS, GLINT, COLD, SCREEN, BEAT, HEAT, THROB, HALO}

const Slant := preload("res://src/art/slant.gd")
const WARM := Color(1.0, 0.72, 0.42)
const LANTERN := Color(1.0, 0.78, 0.28)       # paper lanterns and small bulbs: more gold
const FLAME := Color(1.0, 0.62, 0.28)
const CYAN := Color(0.32, 0.85, 1.0)
const GREEN := Color(0.62, 1.0, 0.6)
const DAY := Color(1.0, 0.93, 0.82)
const VAPOUR := Color(0.95, 0.95, 1.0)
const NEON := [Color(1.0, 0.3, 0.62), Color(0.3, 0.85, 1.0), Color(0.72, 0.42, 1.0), Color(1.0, 0.62, 0.28), Color(0.35, 1.0, 0.75)]
const GOLD := Color(1.0, 0.9, 0.62)

const _HEARTH := [[FIRE, Vector3(0, 40, 0), Vector2(120, 80), FLAME, 1.35], [FIRE, Vector3(0, 18, 0), Vector2(40, 26), Color(1.0, 0.62, 0.28), 0.9],
	[EMBERS, Vector3(0, 6, 12), Vector2(15, 38), Color(1.0, 0.55, 0.2), 0.9, 20.0], [HEAT, Vector3(0, 6, 14), Vector2(18, 26), Color.WHITE, 1.0],
	[HALO, Vector3(0, 6, 9), Vector2(62, 44), FLAME, 0.45]]
const _WINDOW := [[SUN, Vector3(0, 0, 0), Vector2(22, 46), DAY, 0.8], [SHAFT, Vector3(0, 4, 34), Vector2(26, 0), DAY, 0.1, 1.0]]
const _PANE2 := [[SUN, Vector3(0, 0, 0), Vector2(42, 50), DAY, 0.8], [SHAFT, Vector3(0, 4, 34), Vector2(46, 0), DAY, 0.1, 1.0]]      # stations/wall_bays.gd, two and three tiles
const _PANE3 := [[SUN, Vector3(0, 0, 0), Vector2(62, 52), DAY, 0.8], [SHAFT, Vector3(0, 4, 34), Vector2(68, 0), DAY, 0.1, 1.0]]
## A lamp on a post: its pool on the floor, and a glow round each bulb.
const _TWO := [[POOL, Vector3(0, 8, 0), Vector2(112, 80), LANTERN, 0.8], [HALO, Vector3(-13.5, 0, 42), Vector2(34, 34), LANTERN, 0.5], [HALO, Vector3(13.5, 0, 42), Vector2(34, 34), LANTERN, 0.5]]
const _ONE := [[POOL, Vector3(10, 8, 0), Vector2(98, 70), LANTERN, 0.8], [HALO, Vector3(13.5, 0, 43), Vector2(38, 38), LANTERN, 0.55]]
const _TREE := [[POOL, Vector3(0, 8, 0), Vector2(104, 74), WARM, 0.75], [HALO, Vector3(0, 0, 60), Vector2(42, 42), WARM, 0.55]]
const _POST := [[POOL, Vector3(7.5, 8, 0), Vector2(100, 72), WARM, 0.75], [HALO, Vector3(7.5, 0, 41), Vector2(36, 36), WARM, 0.55]]
const _STRING := [[POOL, Vector3(0, 26, 0), Vector2(104, 44), WARM, 0.5], [HALO, Vector3(-43, 0, 10), Vector2(46, 24), WARM, 0.35], [HALO, Vector3(0, 0, 8), Vector2(46, 24), WARM, 0.35], [HALO, Vector3(43, 0, 10), Vector2(46, 24), WARM, 0.35]]
const _BED := [[POOL, Vector3(-38, -14, 0), Vector2(52, 40), WARM, 0.5], [POOL, Vector3(38, -14, 0), Vector2(52, 40), WARM, 0.5], [HALO, Vector3(-31, -25, 17), Vector2(30, 28), WARM, 0.4], [HALO, Vector3(31, -25, 17), Vector2(30, 28), WARM, 0.4]]
const _CUP := [[STEAM, Vector3(0, 0, 0), Vector2(4.5, 14), VAPOUR, 0.9]]
const _DISH := [[STEAM, Vector3(0, 0, 0), Vector2(6.5, 15), VAPOUR, 0.7]]

const OF := {
	# the home base
	"vx_at_hearth": _HEARTH,
	"vx_at_lamp": [[POOL, Vector3(6, 6, 0), Vector2(74, 54), WARM, 0.6], [HALO, Vector3(4.5, 0, 36), Vector2(36, 34), WARM, 0.5], [SHAFT, Vector3(6, 2, 38), Vector2(20, 0), WARM, 0.10]],
	"vx_at_side": [[POOL, Vector3(0, 4, 0), Vector2(80, 58), WARM, 0.65], [HALO, Vector3(-1, -1.5, 16), Vector2(36, 34), WARM, 0.5]],
	"vx_at_bed": _BED,
	"vx_at_bed_sleep": _BED,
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
	"vx_decor_cards": [[HOLO, Vector3(0, 6, 0), Vector2(50, 38), Color(0.4, 1.0, 0.9), 0.4]],
	"vx_decor_cards_s": [[HOLO, Vector3(0, 6, 0), Vector2(50, 38), Color(0.4, 1.0, 0.9), 0.4]],
	"vx_bh_game": [[HOLO, Vector3(0, 6, 0), Vector2(50, 38), Color(0.4, 1.0, 0.9), 0.4]],
	"vx_bh_herbs": [[LEAVES, Vector3(0, 14, 0), Vector2(46, 32), GREEN, 0.5]],
	"vx_bh_trellis": [[LEAVES, Vector3(0, 16, 0), Vector2(46, 32), GREEN, 0.5]],
	"vx_int_planter_big": [[LEAVES, Vector3(0, 14, 0), Vector2(48, 36), GREEN, 0.45]],
	"vx_ft_tank": [[WATER, Vector3(0, 40, 0), Vector2(100, 58), Color(0.45, 0.9, 1.0), 0.95]],
	"vx_ft_tank_iron": [[WATER, Vector3(0, 40, 0), Vector2(100, 58), Color(0.95, 0.75, 0.5), 0.8]],
	"vx_ft_tank_pale": [[WATER, Vector3(0, 40, 0), Vector2(100, 58), Color(0.6, 0.8, 1.0), 0.95]],
	"vx_arm_plinth": [[HOLO, Vector3(0, 6, 0), Vector2(42, 32), CYAN, 0.4]],
	"vx_int_wall_back_window": _WINDOW,
	"vx_at_wall_wood_window": _WINDOW,
	# what you buy for it
	"vx_decor_lamp_floor": [[POOL, Vector3(6, 6, 0), Vector2(76, 56), WARM, 0.7], [HALO, Vector3(6.8, 0, 27), Vector2(34, 32), WARM, 0.5], [SHAFT, Vector3(6, 2, 38), Vector2(20, 0), WARM, 0.11]],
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
	"vx_int_lamp": [[POOL, Vector3(0, 6, 0), Vector2(70, 50), WARM, 0.6], [HALO, Vector3(0, 0, 16), Vector2(28, 28), WARM, 0.45]],
	"vx_int_dp_festoon": _STRING,
	"vx_int_dp_festoon_oruun": _STRING,
	"vx_int_dp_festoon_hive": [],          # the Vharr's are no lamps
	"vx_fs_lantern": [[POOL, Vector3(0, 8, 0), Vector2(104, 74), WARM, 0.75], [HALO, Vector3(-13.5, 0, 56), Vector2(32, 32), WARM, 0.5], [HALO, Vector3(13.5, 0, 56), Vector2(32, 32), WARM, 0.5]],
	"vx_fs_hearth": [[FIRE, Vector3(0, 10, 0), Vector2(120, 86), FLAME, 0.9], [HALO, Vector3(0, 0, 13), Vector2(56, 44), FLAME, 0.4], [EMBERS, Vector3(0, 0, 14), Vector2(15, 38), Color(1.0, 0.55, 0.2), 0.9, 20.0]],
	"vx_fs_string": _STRING,
	"vx_cas_lamp": _TREE,
	"vx_cas_wall": [[POOL, Vector3(0, 22, 0), Vector2(46, 36), WARM, 0.45], [HALO, Vector3(0, 4, 41), Vector2(30, 28), WARM, 0.4]],
	"vx_sto_lamp": _TREE,
	"vx_sk_large_lamp": [[POOL, Vector3(0, 8, 0), Vector2(80, 58), WARM, 0.6], [HALO, Vector3(0, 0, 31), Vector2(38, 38), WARM, 0.45]],
	"vx_sk_albatross_lamppost": [[POOL, Vector3(0, 8, 0), Vector2(84, 60), WARM, 0.7], [HALO, Vector3(0, 0, 44), Vector2(34, 34), WARM, 0.5]],
	"vx_ob_lamppost": _POST,
	"vx_os_lamp": _POST,
	"vx_ob_lampstring": [[POOL, Vector3(0, 16, 0), Vector2(84, 50), WARM, 0.6], [HALO, Vector3(-13, 0, 28), Vector2(34, 26), WARM, 0.4], [HALO, Vector3(20, 0, 29), Vector2(34, 26), WARM, 0.4]],
	"vx_fest_lamp": [[POOL, Vector3(0, 8, 0), Vector2(84, 60), LANTERN, 0.7], [HALO, Vector3(0, 0, 37), Vector2(38, 38), LANTERN, 0.5]],
	# the Oruun's own (their quarter, their ship, the song festival)
	"vx_or_lantern": _TWO,
	"vx_or_lantern_v2": _ONE,
	"vx_or_home": [[POOL, Vector3(0, 46, 0), Vector2(104, 48), LANTERN, 0.7], [HALO, Vector3(21, 22, 27), Vector2(30, 30), LANTERN, 0.4], [HALO, Vector3(48, 22, 27), Vector2(26, 26), LANTERN, 0.35], [HALO, Vector3(-25.5, 21, 27), Vector2(30, 34), LANTERN, 0.35]],
	"vx_or_home_v2": [[POOL, Vector3(0, 46, 0), Vector2(104, 48), LANTERN, 0.7], [HALO, Vector3(-18, 22, 27), Vector2(30, 30), LANTERN, 0.4], [HALO, Vector3(-46.5, 22, 27), Vector2(26, 26), LANTERN, 0.35], [HALO, Vector3(22.5, 21, 27), Vector2(30, 34), LANTERN, 0.35]],
	"vx_or_home_v3": [[POOL, Vector3(0, 46, 0), Vector2(104, 48), LANTERN, 0.7], [HALO, Vector3(-42, 22, 27), Vector2(30, 30), LANTERN, 0.4], [HALO, Vector3(42, 22, 27), Vector2(30, 30), LANTERN, 0.4], [HALO, Vector3(0, 21, 27), Vector2(30, 34), LANTERN, 0.35]],
	"vx_or_alcove": [[POOL, Vector3(0, 24, 0), Vector2(100, 50), LANTERN, 0.5], [HALO, Vector3(-43.5, 0, 22), Vector2(28, 28), LANTERN, 0.35], [HALO, Vector3(0, 0, 26), Vector2(28, 28), LANTERN, 0.35], [HALO, Vector3(43.5, 0, 22), Vector2(28, 28), LANTERN, 0.35]],
	"vx_or_table": [[POOL, Vector3(0, 0, 0), Vector2(70, 50), LANTERN, 0.7], [HALO, Vector3(0, 0, 14), Vector2(30, 28), LANTERN, 0.5]],
	"vx_or_counter": [[POOL, Vector3(0, 22, 0), Vector2(112, 40), LANTERN, 0.6]],
	"vx_or_kitchen": [[FIRE, Vector3(0, 26, 0), Vector2(110, 52), FLAME, 0.8], [HALO, Vector3(0, 2, 34), Vector2(36, 34), FLAME, 0.4], [HALO, Vector3(-30, 3, 37), Vector2(28, 28), LANTERN, 0.35]],
	"vx_or_plinth": [[POOL, Vector3(0, 4, 0), Vector2(42, 30), LANTERN, 0.5]],
	"vx_or_resonator": [[POOL, Vector3(0, 12, 0), Vector2(80, 56), LANTERN, 0.6], [HALO, Vector3(0, 0, 48), Vector2(44, 44), LANTERN, 0.4]],
	"vx_or_desk": [[POOL, Vector3(20, 14, 0), Vector2(60, 40), LANTERN, 0.5], [HALO, Vector3(31.5, 0, 28), Vector2(28, 28), LANTERN, 0.45]],
	"vx_or_workbench": [[POOL, Vector3(-20, 20, 0), Vector2(74, 44), LANTERN, 0.5], [HALO, Vector3(-30, 3, 26), Vector2(28, 28), LANTERN, 0.45]],
	"vx_or_chime": [[POOL, Vector3(0, 14, 0), Vector2(230, 160), LANTERN, 0.8], [HALO, Vector3(0, 0, 69), Vector2(76, 76), LANTERN, 0.5]],
	"vx_int_arcade": [[SCREEN, Vector3(0, 16, 0), Vector2(38, 28), Color(0.8, 0.5, 1.0), 0.6]],
	"vx_int_vending": [[POOL, Vector3(0, 16, 0), Vector2(36, 26), CYAN, 0.4], [COLD, Vector3(0, 8, 0), Vector2(10, 6), VAPOUR, 0.3]],
	"vx_sh_food_fridge": [[POOL, Vector3(0, 14, 0), Vector2(38, 26), Color(0.7, 0.9, 1.0), 0.4], [COLD, Vector3(0, 9, 0), Vector2(16, 8), VAPOUR, 0.45]],
	"vx_sh_kitchen_grill": [[FIRE, Vector3(0, 26, 0), Vector2(74, 44), FLAME, 1.0], [STEAM, Vector3(-8, 0, 28), Vector2(9, 24), VAPOUR, 0.8], [HEAT, Vector3(0, 4, 26), Vector2(26, 20), Color.WHITE, 0.8]],
	"vx_sh_kitchen_noodles": [[STEAM, Vector3(-10, 0, 26), Vector2(8, 24), VAPOUR, 0.9], [STEAM, Vector3(12, 0, 26), Vector2(8, 21), VAPOUR, 0.8]],
	"vx_sh_kitchen_cafe": [[STEAM, Vector3(6, 0, 28), Vector2(5, 15), VAPOUR, 0.8]],
	"vx_sh_kitchen_bar": [[POOL, Vector3(0, 24, 0), Vector2(60, 34), Color(1.0, 0.6, 0.75), 0.4]],
	"vx_cd_fan": [[FAN, Vector3(0, 40, 0), Vector2(70, 50), WARM, 0.5, 0.6]],
	"vx_we_wok": [[FIRE, Vector3(0, 10, 0), Vector2(52, 38), FLAME, 1.0], [STEAM, Vector3(0, 0, 16), Vector2(8, 24), VAPOUR, 0.9]],
	"vx_int_terminal": [[SCREEN, Vector3(0, 12, 0), Vector2(30, 22), CYAN, 0.35]],
	"vx_int_mission_board": [[SCREEN, Vector3(0, 18, 0), Vector2(46, 28), CYAN, 0.45]],
	"vx_int_counter": [[POOL, Vector3(0, 14, 0), Vector2(40, 26), WARM, 0.3]],
	"vx_int_craft_bench": [[POOL, Vector3(0, 14, 0), Vector2(40, 28), WARM, 0.35]],
	"vx_decor_table_round": [[POOL, Vector3(0, 4, 0), Vector2(36, 28), WARM, 0.35]],
	"vx_sh_deli": [[POOL, Vector3(0, 14, 0), Vector2(40, 26), WARM, 0.4], [STEAM, Vector3(0, 0, 16), Vector2(9, 16), VAPOUR, 0.6]],
	"vx_sh_med_cabinet": [[POOL, Vector3(0, 14, 0), Vector2(36, 26), Color(0.55, 1.0, 0.85), 0.35]],
	"vx_sh_turntable": [[HOLO, Vector3(0, 10, 0), Vector2(110, 84), CYAN, 0.35]],
	"vx_sh_dais": [[SHAFT, Vector3(0, 6, 60), Vector2(26, 0), WARM, 0.1]],
	"vx_city_stall": [[POOL, Vector3(0, 20, 0), Vector2(54, 38), WARM, 0.55], [STEAM, Vector3(6, 0, 22), Vector2(7, 24), VAPOUR, 0.7]],
	"vx_city_foodcart": [[POOL, Vector3(0, 16, 0), Vector2(48, 34), WARM, 0.55], [STEAM, Vector3(-4, 0, 20), Vector2(7, 26), VAPOUR, 0.8]],
	"vx_cd_stall": [[POOL, Vector3(0, 20, 0), Vector2(56, 38), WARM, 0.55], [STEAM, Vector3(0, 0, 24), Vector2(8, 26), VAPOUR, 0.7]],
	"vx_cd_steamer": [[STEAM, Vector3(0, 0, 14), Vector2(10, 40), VAPOUR, 0.7]],
	"vx_city_neonpost": [[POOL, Vector3(0, 10, 0), Vector2(76, 56), WARM, 0.75, 1.0]],
	"vx_cd_pole": [[POOL, Vector3(0, 10, 0), Vector2(70, 50), WARM, 0.6, 1.0]],
	"vx_cd_festoon": [[POOL, Vector3(0, 34, 0), Vector2(84, 40), WARM, 0.6]],
	"vx_cd_spec": [[SCREEN, Vector3(0, 14, 0), Vector2(40, 30), CYAN, 0.5]],
	"vx_int_kiosk_brand": [[SCREEN, Vector3(0, 14, 0), Vector2(40, 28), CYAN, 0.4]],
	"vx_int_shopfront_low": [[POOL, Vector3(0, 16, 0), Vector2(48, 30), WARM, 0.35, 1.0]],
	"vx_cd_booth": [[POOL, Vector3(0, 18, 0), Vector2(44, 32), CYAN, 0.45]],
	"vx_cd_sign_cup": [[POOL, Vector3(0, 26, 0), Vector2(56, 44), Color(1.0, 0.55, 0.75), 0.6]],
	"vx_cd_sign_bowl": [[POOL, Vector3(0, 26, 0), Vector2(56, 44), Color(1.0, 0.5, 0.3), 0.6]],
	"vx_cd_sign_bolt": [[POOL, Vector3(0, 26, 0), Vector2(56, 44), Color(1.0, 0.85, 0.35), 0.6]],
	"vx_cd_sign_arrow": [[POOL, Vector3(0, 26, 0), Vector2(56, 44), Color(0.45, 0.9, 1.0), 0.6]],
	"vx_cd_sign_eye": [[POOL, Vector3(0, 26, 0), Vector2(56, 44), Color(0.75, 0.45, 1.0), 0.6]],
	"vx_cd_sign_planet": [[POOL, Vector3(0, 26, 0), Vector2(56, 44), Color(0.4, 0.75, 1.0), 0.6]],
	"vx_cd_tree": [[LEAVES, Vector3(8, 12, 0), Vector2(46, 34), Color(0.9, 0.6, 1.0), 0.4]],
	"vx_cd_koi": [[WATER, Vector3(0, 10, 0), Vector2(60, 44), CYAN, 0.6]],
	"vx_we_vent": [[STEAM, Vector3(0, 0, 4), Vector2(11, 46), VAPOUR, 0.75]],
	"vx_we_leak": [[STEAM, Vector3(0, 0, 8), Vector2(6, 18), VAPOUR, 0.45]],
	"vx_we_bar": [[POOL, Vector3(0, 14, 0), Vector2(50, 36), Color(1.0, 0.55, 0.8), 0.5]],
	"vx_ch_holo_world": [[HOLO, Vector3(0, 20, 0), Vector2(130, 100), CYAN, 0.45]],
	"vx_ch_holo_ship": [[HOLO, Vector3(0, 20, 0), Vector2(130, 100), CYAN, 0.45]],
	"vx_ch_servers": [[SCREEN, Vector3(0, 12, 0), Vector2(30, 24), Color(0.5, 0.7, 1.0), 0.35]],
	"vx_ch_wall_map": [[SCREEN, Vector3(0, 26, 0), Vector2(60, 36), CYAN, 0.4]],
	"vx_sm_pond": [[WATER, Vector3(0, 10, 0), Vector2(80, 60), CYAN, 0.55]],
	"vx_sm_vat_l": [[HOLO, Vector3(31, 14, 0), Vector2(56, 40), Color(0.5, 1.0, 0.6), 0.4]],
	# rough places: criminal bases, the refinery, the prison ship, bunkers
	"vx_ld_still": [[STEAM, Vector3(4, 0, 30), Vector2(8, 28), VAPOUR, 0.8], [HEAT, Vector3(0, 0, 18), Vector2(14, 20), Color.WHITE, 0.7]],
	"vx_ld_vat": [[HOLO, Vector3(0, 14, 0), Vector2(62, 46), Color(0.55, 1.0, 0.45), 0.5], [STEAM, Vector3(0, 0, 22), Vector2(12, 26), Color(0.75, 1.0, 0.7), 0.6]],
	"vx_ld_chandelier": [[POOL, Vector3(0, 10, 0), Vector2(130, 96), WARM, 0.6], [GLINT, Vector3(6, 0, 30), Vector2(6, 6), GOLD, 0.9]],
	"vx_ld_pool": [[WATER, Vector3(0, 0, 0), Vector2(120, 86), CYAN, 0.7]],
	"vx_ld_torch": [[FIRE, Vector3(0, 8, 0), Vector2(80, 58), FLAME, 1.0], [EMBERS, Vector3(0, 0, 22), Vector2(8, 26), Color(1.0, 0.55, 0.2), 0.8, 11.0]],
	"vx_ph_drumfire": [[FIRE, Vector3(0, 8, 0), Vector2(90, 64), FLAME, 1.1], [EMBERS, Vector3(0, 0, 16), Vector2(10, 34), Color(1.0, 0.55, 0.2), 0.9, 13.0], [HEAT, Vector3(0, 0, 16), Vector2(14, 22), Color.WHITE, 1.0]],
	"vx_ph_laundry": [[STEAM, Vector3(0, 0, 20), Vector2(12, 28), VAPOUR, 0.7]],
	"vx_ph_screens": [[SCREEN, Vector3(0, 16, 0), Vector2(46, 32), CYAN, 0.5]],
	"vx_rn_steam": [[STEAM, Vector3(0, 0, 4), Vector2(12, 44), VAPOUR, 0.7]],
	"vx_rn_melt": [[HEAT, Vector3(0, 10, 4), Vector2(22, 26), Color.WHITE, 0.9]],
	"vx_rn_stream": [[HEAT, Vector3(0, 6, 8), Vector2(18, 26), Color.WHITE, 1.0]],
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
	# the large ships
	"vx_sk_forge_furnace": [[FIRE, Vector3(0, 18, 0), Vector2(92, 62), FLAME, 1.3], [EMBERS, Vector3(0, 6, 20), Vector2(12, 34), Color(1.0, 0.55, 0.2), 0.9, 16.0], [HEAT, Vector3(0, 4, 26), Vector2(16, 24), Color.WHITE, 1.0]],
	"vx_sk_tender_stove": [[FIRE, Vector3(0, 12, 0), Vector2(50, 36), FLAME, 0.9], [HEAT, Vector3(0, 0, 20), Vector2(9, 16), Color.WHITE, 0.8]],
	"vx_sk_poleaxe_hearth": _HEARTH,
	"vx_sk_bastion_hearth": [[FIRE, Vector3(0, 40, 0), Vector2(150, 96), FLAME, 1.4], [FIRE, Vector3(0, 14, 0), Vector2(56, 28), Color(1.0, 0.62, 0.28), 0.9],
		[EMBERS, Vector3(0, 4, 12), Vector2(30, 40), Color(1.0, 0.55, 0.2), 0.9, 34.0], [HEAT, Vector3(0, 4, 14), Vector2(30, 28), Color.WHITE, 1.0]],
	"vx_sk_warhammer_votives": [[FIRE, Vector3(0, 6, 0), Vector2(44, 34), FLAME, 0.6]],
	"vx_sk_culverin_volcano": [[FIRE, Vector3(0, 6, 0), Vector2(60, 44), FLAME, 0.9], [EMBERS, Vector3(0, 0, 24), Vector2(7, 26), Color(1.0, 0.55, 0.2), 0.9, 9.0]],
	"vx_sk_culverin_bridge": [[WATER, Vector3(0, 6, 0), Vector2(56, 42), Color(0.45, 0.9, 1.0), 0.6]],
	"vx_sk_albatross_fountain": [[WATER, Vector3(0, 6, 0), Vector2(72, 54), Color(0.45, 0.9, 1.0), 0.8]],
	"vx_sk_condor_screen": [[SCREEN, Vector3(0, 40, 0), Vector2(90, 60), Color(1.0, 0.72, 0.5), 0.6]],
	"vx_sk_worldbreaker_score": [[SCREEN, Vector3(0, 20, 0), Vector2(56, 30), Color(1.0, 0.8, 0.4), 0.35]],
	"vx_sk_cauldron_range": [[FIRE, Vector3(0, 20, 0), Vector2(100, 44), FLAME, 0.8], [STEAM, Vector3(-49, 0, 30), Vector2(7, 22), VAPOUR, 0.9], [STEAM, Vector3(-16, 0, 30), Vector2(7, 24), VAPOUR, 0.9], [STEAM, Vector3(17, 0, 30), Vector2(7, 22), VAPOUR, 0.9]],
	"vx_sk_derrick_tub": [[STEAM, Vector3(0, 0, 18), Vector2(12, 20), VAPOUR, 0.8]],
	"vx_sk_dray_glasshouse": [[LEAVES, Vector3(0, 8, 0), Vector2(76, 54), GREEN, 0.45]],
	"vx_sk_cauldron_peppers": [[LEAVES, Vector3(0, 12, 0), Vector2(66, 34), GREEN, 0.4]],
	"vx_sk_leviathan_board": [[WATER, Vector3(-106, 36, 0), Vector2(190, 84), Color(0.45, 0.9, 1.0), 0.8]],         # over the pool beside it
	"vx_sk_clydesdale_reef": [[WATER, Vector3(0, 4, 0), Vector2(92, 74), Color(0.45, 0.9, 1.0), 0.9]],
	"vx_sk_clydesdale_tank_a": [[WATER, Vector3(0, 24, 0), Vector2(94, 44), Color(0.45, 0.9, 1.0), 0.8]],
	"vx_sk_clydesdale_tank_b": [[WATER, Vector3(0, 24, 0), Vector2(94, 44), Color(0.45, 0.9, 1.0), 0.8]],
	"vx_sk_clydesdale_jelly": [[WATER, Vector3(0, 12, 0), Vector2(50, 40), Color(0.75, 0.5, 1.0), 0.7]],
	"vx_sk_clydesdale_sub": [[WATER, Vector3(0, 6, 0), Vector2(110, 76), Color(0.45, 0.9, 1.0), 0.6]],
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
## The same for the decks of the motherships (vx_md_<fleet>_<piece>, the Vharr's vx_hh_md_<piece>).
const MOTHER := {
	"holo": [[HOLO, Vector3(0, 20, 0), Vector2(110, 84), CYAN, 0.42]],
	"war_table": [[HOLO, Vector3(0, 26, 0), Vector2(120, 92), CYAN, 0.42]],
	"helm": [[SCREEN, Vector3(0, 16, 0), Vector2(46, 32), CYAN, 0.45]],
	"core": [[THROB, Vector3(0, 16, 0), Vector2(150, 112), Color(0.55, 0.8, 1.0), 0.6], [HEAT, Vector3(0, 0, 30), Vector2(26, 36), Color.WHITE, 1.0]],
	"engine": [[THROB, Vector3(0, 14, 0), Vector2(80, 58), Color(0.55, 0.8, 1.0), 0.55], [HEAT, Vector3(0, 0, 18), Vector2(18, 26), Color.WHITE, 1.0]],
	"garden": [[LEAVES, Vector3(6, 14, 0), Vector2(56, 42), GREEN, 0.45]],
	"stall": [[POOL, Vector3(0, 18, 0), Vector2(50, 36), WARM, 0.45], [STEAM, Vector3(4, 0, 22), Vector2(7, 20), VAPOUR, 0.6]],
}
## Trees and glowing plants of open ground (vx_fl_<plant>).
const WILD := {
	"lumen": [[HOLO, Vector3(0, 4, 0), Vector2(56, 42), Color(0.45, 0.9, 1.0), 0.5], [EMBERS, Vector3(0, 0, 8), Vector2(14, 34), Color(0.6, 0.95, 1.0), 0.6, 18.0]],
	"spore": [[EMBERS, Vector3(0, 0, 14), Vector2(18, 44), Color(1.0, 0.85, 0.6), 0.5, 24.0]],
	"shroom": [[POOL, Vector3(0, 4, 0), Vector2(44, 32), Color(0.75, 0.55, 1.0), 0.4]],
	"ember": [[FIRE, Vector3(0, 4, 0), Vector2(46, 34), FLAME, 0.6], [EMBERS, Vector3(0, 0, 8), Vector2(12, 40), Color(1.0, 0.55, 0.2), 0.8, 16.0]],
	"crystal": [[GLINT, Vector3(3, 0, 18), Vector2(8, 8), Color(0.8, 0.95, 1.0), 0.9]],
	"shards": [[GLINT, Vector3(2, 0, 10), Vector2(6, 6), Color(0.8, 0.95, 1.0), 0.8]],
	"pond": [[WATER, Vector3(0, 0, 0), Vector2(52, 38), CYAN, 0.45]],
}
## Adverts that move (art/adverts.gd, vx_ad#<kind>#...).
const ADS := {
	"tv": [[SCREEN, Vector3(0, 26, 0), Vector2(60, 42), Color(0.5, 0.78, 1.0), 0.55]],
	"wall": [[SCREEN, Vector3(0, 40, 0), Vector2(90, 60), Color(0.5, 0.78, 1.0), 0.55]],
	"show": [[HOLO, Vector3(0, 24, 0), Vector2(90, 66), CYAN, 0.4]],
}

## Everything a station sells once: each catches the light now and then.
const _KEEP := [[GLINT, Vector3(4, 0, 16), Vector2(6, 6), GOLD, 0.8]]
## Drinks and dishes that come hot.
const HOT := ["coffee", "tea", "orbit_tea", "boiler_tea", "gilded_mocha", "lownote_broth", "clear_broth"]
const HOT_DISH := ["noodles", "hotpot", "scrap_stew", "habstew", "gamestew", "saffron_noodles", "chime_bowl", "tendril_soup", "bolt_dumplings", "port_dumplings", "ribs", "clan_roast", "huntroast", "furnace_sausage"]

static var _table := {}
static var _rows := {}
static var _tail: RegEx

## The row of a model, or [] if it does nothing; what it finds is kept. A
## variant (_v3), a swaying step (_w1) or a station's own version (_white)
## does what the plain model does.
static func find(name: String) -> Array:
	if name.begins_with(Slant.PRE):
		_rows[name] = find(Slant.host(name)) if not Slant.part(name) else []
		return _rows[name]
	if _tail == null:
		_tail = RegEx.create_from_string("(_v[0-9]+|_w[0-9]|_[0-9]|_bare|_white|_gilt|_dark|_hive|_clan|_den)+$")
	var r = table().get(name)
	if r == null:
		r = table().get(_tail.sub(name, ""))
	if r == null and name.begins_with("vx_ad#"):
		r = ADS.get(name.get_slice("#", 1))
	_rows[name] = r if r != null else []
	return _rows[name]

## What find() knows already: voxel.gd looks here first, for every sprite of every frame.
static func known() -> Dictionary:
	return _rows

## Model name -> its row.
static func table() -> Dictionary:
	if _table.is_empty():
		_table = OF.duplicate()
		_table["vx_sh_kitchen_grill_f1"] = OF["vx_sh_kitchen_grill"]
		_table["vx_sh_kitchen_grill_f2"] = OF["vx_sh_kitchen_grill"]
		for w in load("res://src/stations/ship_layout.gd").MAKERS.values():
			for k in CABIN:
				_table["vx_sc_%s_%s" % [w, k]] = CABIN[k]
		for w in ["concord", "rust"]:
			for k in MOTHER:
				_table["vx_md_%s_%s" % [w, k]] = MOTHER[k]
		for k in MOTHER:
			_table["vx_hh_md_" + k] = MOTHER[k]
		for k in WILD:
			_table["vx_fl_" + k] = WILD[k]
		for k in HOT:
			_table["vx_int_food_" + k] = _CUP
		for k in HOT_DISH:
			_table["vx_int_food_" + k] = _DISH
		for k in load("res://src/stations/keepsakes.gd").ITEMS:
			if not _table.has("vx_keep_" + k):
				_table["vx_keep_" + k] = _KEEP
		for k in ["", "_white", "_gilt", "_clan", "_oruun"]:      # only the _v2 are windows, so find() can't drop the kit
			_table["vx_sw_hall_nook_v2" + k] = _WINDOW
			_table["vx_sw_hall_pair_v2" + k] = _PANE2
			_table["vx_sw_hall_bay_v2" + k] = _PANE3
	return _table
