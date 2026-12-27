extends RefCounted
## What the Vharr's own places are made of (hall kit "hive": the Swarm's
## stations, its mothership and war base). exchange.gd sk() asks swap() for
## every piece it puts up: the hall kit, shop fittings and street furniture
## all have a twin the Swarm grew (art/voxel/pipeline/hive_halls.py, vx_hh_*).
## One shop on a Swarm station is let to people from outside (TRADER): it
## keeps the fittings, sign and keeper it has everywhere else.
##
## A piece with no row here stays what it was, so a new hall piece needs one.

const Voxel := preload("res://src/art/voxel.gd")
const T := 24.0                 # a tile, world units
const TRADER := "cafe"          # the one human shop
## Floors laid four tiles by four: hall tile -> which of the three skins.
const FLOORS := {"vx_int_floor_walk": "street", "vx_int_floor_line": "street", "vx_int_floor_hazard": "street", "vx_int_dp_isle": "hide", "vx_int_floor_plaza": "hide", "vx_int_floor_shop": "hide",
	"vx_int_floor_dark": "deck", "vx_int_hangar_deck": "deck"}
## Pieces with as many looks as the hall's own: base name -> [model, how many].
const MANY := {"vx_int_wall_back": ["wall", 8], "vx_int_deck_front": ["drop", 4], "vx_sm_house": ["cell", 6], "vx_sm_roof": ["dome", 5], "vx_int_dp_drape": ["drape", 3]}
const ONE := {
	"vx_int_wall_back_window": "wall_eye", "vx_int_wall_back_door": "wall_door", "vx_int_wall_front": "front", "vx_int_wall_side": "side",
	"vx_int_rail": "rail", "vx_int_rail_side": "rail_side", "vx_int_dp_kerb": "kerb", "vx_int_stairs_wide": "steps",
	"vx_int_dp_column": "column", "vx_int_pillar": "pillar", "vx_int_dp_trough": "trough", "vx_int_dp_festoon": "festoon", "vx_sm_parapet": "brow",
	"vx_sd_wall": "part", "vx_sd_wall_low": "part_low", "vx_sd_ledge": "ledge", "vx_sd_bar": "back_bar", "vx_sd_riser": "riser",
	"vx_int_shopfront_low": "mouth_low", "vx_int_shopfront_pillars": "mouth", "vx_int_shopfront_neon": "mouth", "vx_int_shopfront_arch": "mouth", "vx_int_shopfront_awning": "mouth",
	"vx_int_counter": "counter", "vx_int_noodlebar": "long_counter", "vx_int_bar": "bar",
	"vx_decor_bench": "bench", "vx_decor_table_round": "table", "vx_decor_table_long": "table", "vx_decor_chair_cafe": "stool", "vx_decor_stool": "stool",
	"vx_decor_fern": "frond", "vx_decor_cactus": "frond", "vx_decor_bloom": "frond", "vx_decor_bamboo": "frond", "vx_decor_palm": "growth_v2", "vx_decor_tree_small": "growth", "vx_decor_tree_big": "growth",
	"vx_city_glowtree": "growth", "vx_int_planter_big": "trough", "vx_int_vending": "feeder", "vx_city_stall": "stall", "vx_city_foodcart": "cart",
	"vx_int_mission_board": "board", "vx_int_screen": "eye_screen", "vx_int_crate_2x2": "pantry", "vx_int_crates": "pantry", "vx_int_clut_crates": "pantry", "vx_int_clut_barrels": "pantry", "vx_int_clut_canisters": "pantry"}
## Fittings that hold goods: the same size, grown over ("sh_stand" -> vx_hh_sh_stand).
const GROWN := ["sh_stand", "sh_pad", "sh_model_table", "sh_turntable", "sh_dais", "sh_bot_dock", "sh_berth", "sh_gunrack", "sh_ammo_wall", "sh_counter", "sh_case",
	"sh_helmet_wall", "sh_mannequin", "sh_plinth", "sh_fitting", "sh_med_cabinet", "sh_nade_crate", "sh_till", "sh_food_fridge", "sh_deli", "sh_shell_wall", "sh_stash_wall",
	"sh_parts_wall", "sh_bust", "sh_food_case", "int_pedestal", "int_terminal", "int_hangar_terminal", "int_kiosk_brand", "int_wayfinder", "int_holo_globe", "int_platform",
	"int_rack", "int_cover_cases", "int_cell", "int_locker_tiny"]
## The Swarm's names for its shops (signs: shop_signs.py, style "brood"). The
## guns are the Brood Pit's (gun_data.gd HOUSES).
const SIGNS := {
	"contracts": ["THE ASKING", "Jobs for outsiders"], "hidden": ["THE SOFT WALL", "No questions asked"], "yard": ["SHELL YARD", "Small ships · ship insurance"], "law": ["THE TOLL", "Fines · warrants · standing"],
	"noodles": ["TENDRIL BOWLS", "Hive jelly and soup"], "grill": ["CHAR PIT", "Carapace and grubs"], "bar": ["THE SAP HOUSE", "Glow sap and bitters"], "food2": ["QUICKENING", "Combat stims"],
	"rations": ["SPIT AND SHELL", "Grenades and shield cells"], "helmets": ["SHED BROWS", "Helmets and visors"], "armour": ["SHED SKINS", "Carapace and plate"], "pharmacy": ["SALVE SACS", "Medpens"],
	"outfit": ["THE GROWERS", "Flight upgrades"], "outfit2": ["STRIP GROWERS", "Mining upgrades"], "gear": ["THE BORERS", "Drills, beams and scanners"], "systems": ["ORGAN HALL", "Engines, reactors, holds"],
	"ordnance": ["SPITTER GLANDS", "Ship guns · missiles"], "fleet": ["DRONE CRADLE", "Drones and fleet craft"], "modules": ["BURROW KITS", "Kits for your base"], "haulers": ["THE CARRIERS", "Hire a hauler and crew"], "bots": ["SMALL KIN", "Companion bots"]}
const KEEPER := "vx_vh_trader"
## The trader's frames (vharr_brood.py) for what a shopkeeper does
## (shopkeep.gd): [frames, frames a second], or one that stays.
const POSES := {"wave": [["_a", "_u"], 1.6], "open": [["_u"], 1.0], "nod": [["_n", ""], 3.0], "bow": [["_n"], 1.0], "clap": [["_k0", "_k1"], 6.0], "pump": [["_u", "_k1"], 4.0],
	"cheer": [["_u", "_a"], 4.5], "shrug": [["_h"], 1.0], "sigh": [["_n"], 1.0], "point": [["_g"], 1.0], "lean": [["", "_a"], 0.4]}

## The Swarm's twin of hall piece nm standing at p on a floor that starts at
## y0, or "" if it has none.
static func swap(nm: String, p := Vector2.ZERO, y0 := 0.0) -> String:
	var base := nm
	var v := 1
	var cut := nm.rfind("_v")
	if cut > 0 and nm.substr(cut + 2).is_valid_int():
		base = nm.substr(0, cut)
		v = int(nm.substr(cut + 2))
	if FLOORS.has(base):
		return "vx_hh_%s_%d%d" % [FLOORS[base], posmod(floori(p.x / T), 4), posmod(-floori((p.y - y0) / T), 4)]
	if MANY.has(base):
		var k := (v - 1) % int(MANY[base][1])
		return "vx_hh_" + str(MANY[base][0]) + ("_v%d" % (k + 1) if k > 0 else "")
	if ONE.has(base):
		return "vx_hh_" + str(ONE[base])
	for q in [["vx_sd_floor_", "shop"], ["vx_sd_stage_", "stage"], ["vx_sd_trench_", "trench"], ["vx_sd_hang_", "hang"]]:
		if base.begins_with(q[0]):
			return "vx_hh_" + str(q[1]) + ("_v2" if v == 2 and q[1] in ["shop", "trench"] else "")
	if GROWN.has(base.trim_prefix("vx_")):
		return "vx_hh_" + base.trim_prefix("vx_")
	return ""

## Somebody behind a counter: the frame they are in. With nobody there they
## look over their jars.
static func pose(k: Dictionary, t: float) -> String:
	if POSES.has(str(k.state)):
		var m: Array = POSES[str(k.state)]
		return m[0][int(float(k.st) * float(m[1])) % m[0].size()]
	if k.get("inside", false) or fmod(t + k.p.x, 9.0) > 6.5:
		return ""
	return "_t%d" % (int(t * 1.2) % 2)

static func draw_keeper(v, k: Dictionary, t: float, tint: Color):
	var hop := 1.6 * absf(sin(float(k.st) * 7.0)) if str(k.state) == "cheer" else 0.0
	v.put(KEEPER + pose(k, t), k.p, float(k.face), 1.0, tint, float(k.z) + hop, k.p.y + 0.1)
