extends "res://src/stations/tube_yards.gd"
## The streets by the tube of the two rich Concord stations. Highbank ("own" in
## its plan): cream stone and gilt, clipped trees, the bankers' chess tables.
## Aurora: dark stone, lamps low over still water, music. Which street is
## where: the plan's "quarters" (tube_plans.py QUARTERS).

const LAID := {"tables": "terrazzo", "books": "mosaic", "tailor": "terrazzo", "music": "mosaic", "chess": "terrazzo", "fountain": "lawn", "topiary": "lawn", "roses": "lawn", "mirror": "lawn",
	"florist": "tile", "kiosk": "tile", "bower": "lawn"}
const TOPS := {
	"highbank": [
		["/_gilt", []], ["vx_sd_floor_terrazzo", [["vx_rf_garden", 0.3], ["vx_ss_topiary", 0.76]]], ["vx_rf_marble", [["vx_rf_skylight", 0.32], ["vx_decor_palm", 0.78]]],
		["/_white", []], ["vx_sd_floor_mosaic", [["vx_decor_table_round", 0.3], ["vx_ss_topiary_v2", 0.72]]], ["vx_rf_pave", [["vx_rf_garden", 0.28], ["vx_decor_tree_small", 0.7]]],
		["vx_rf_tar", [["vx_rf_solar", 0.28], ["vx_rf_dish", 0.8]]], ["vx_sd_floor_brick", [["vx_rf_tarp", 0.5]]]],
	"aurora": [
		["vx_rf_basalt", [["vx_rf_garden", 0.3], ["vx_fl_lumen", 0.74]]], ["/_white", []], ["vx_sd_floor_mosaic", [["vx_decor_table_round", 0.3], ["vx_decor_bloom", 0.7]]],
		["vx_rf_tar", [["vx_rf_skylight", 0.34], ["vx_rf_dish", 0.8]]], ["vx_rf_pave", [["vx_rf_garden", 0.3], ["vx_decor_bamboo", 0.74]]], ["/_gilt", []],
		["vx_sd_floor_tile", [["vx_rf_washing", 0.5]]], ["vx_rf_metal", [["vx_rf_tower", 0.3], ["vx_rf_solar", 0.74]]]]}
const WAYS := {
	"highbank": {
		"bank": {"many": 11, "front": ["vx_ss_topiary", "vx_city_bench", "vx_decor_flowers", "vx_ss_topiary_v2", "vx_cd_planter", "vx_ss_coffer"],
			"string": "vx_ob_lampstring", "lamp": "vx_ob_lamppost", "tree": ["vx_ss_topiary_v2", "vx_cd_tree", "vx_ss_topiary"], "tub": ["vx_cd_planter", "vx_decor_flowers", "vx_ss_topiary"]},
		"arcade": {"busy": true, "many": 6, "front": ["vx_sh_mannequin", "vx_cd_sign_cup", "vx_ss_topiary", "vx_city_bench", "vx_cd_sign_bowl", "vx_sh_clothes_rail", "vx_decor_flowers", "vx_cd_planter"],
			"string": "vx_cd_festoon", "lamp": "vx_ob_lamppost", "tree": ["vx_cd_tree", "vx_decor_palm", "vx_ss_topiary_v2"], "tub": ["vx_cd_planter", "vx_fl_tub", "vx_decor_bloom"]},
		"mews": {"many": 10, "front": ["vx_decor_flowers", "vx_city_bench", "vx_ss_topiary", "vx_fl_tub", "vx_decor_bloom", "vx_cd_planter", "vx_fl_st_lavender"],
			"string": "vx_int_dp_festoon", "lamp": "vx_ob_lamppost", "tree": ["vx_cd_tree", "vx_fl_birch", "vx_cd_tree_v2"], "tub": ["vx_fl_pond", "vx_fl_tub", "vx_cd_planter"]}},
	"aurora": {
		"dusk": {"many": 7, "front": ["vx_decor_bloom", "vx_city_bench", "vx_decor_bamboo", "vx_fl_tub", "vx_decor_fern", "vx_ob_potrack_0"],
			"string": "vx_ob_lampstring", "lamp": "vx_city_glowtree", "tree": ["vx_fl_willow", "vx_fl_lumen", "vx_fl_bamboo"], "tub": ["vx_fl_pond", "vx_fl_tub", "vx_decor_bloom"]},
		"arcade": {"busy": true, "many": 6, "front": ["vx_cd_sign_cup", "vx_decor_bloom", "vx_city_bench", "vx_cd_sign_bowl", "vx_decor_bamboo", "vx_cd_steamer", "vx_cd_planter"],
			"string": "vx_cd_festoon", "lamp": "vx_ob_lamppost", "tree": ["vx_city_glowtree", "vx_fl_willow", "vx_decor_bamboo"], "tub": ["vx_cd_planter", "vx_fl_pond", "vx_decor_bloom"]},
		"mews": {"many": 9, "front": ["vx_decor_fern", "vx_fl_tub", "vx_city_bench", "vx_decor_bamboo", "vx_decor_flowers", "vx_ob_potrack_1"],
			"string": "vx_int_dp_festoon", "lamp": "vx_ob_lamppost", "tree": ["vx_fl_willow", "vx_fl_lumen", "vx_cd_tree_v2"], "tub": ["vx_fl_pond", "vx_fl_tub", "vx_decor_bloom"]}}}
const WARM := Color(1.0, 0.78, 0.45)
const VIOLET := Color(0.68, 0.5, 1.0)

var own := "highbank"

func _init(r):
	super(r)
	own = str(r.plan.get("own", own))
	floors = LAID
	roofs = TOPS[own]
	streets = WAYS[own]
	between = "mews"
	if rich():
		posts = [["vx_ss_topiary_v2", WARM], ["vx_ob_lamppost", WARM], ["vx_cd_tree", Color(1.0, 0.85, 0.6)], ["vx_ob_lamppost", WARM]]
	else:
		posts = [["vx_fl_lumen", VIOLET], ["vx_city_glowtree", Color(0.4, 0.85, 1.0)], ["vx_fl_willow", Color(0.9, 0.65, 1.0)], ["vx_ob_lamppost", WARM]]

func rich() -> bool:
	return own == "highbank"

func ground(x: int, y: int) -> String:
	if rich():
		return "vx_rf_marble" + ("_v2" if Vary.cell_hash(x, y, 8) % 9 == 0 else "")
	return "vx_rf_basalt" + ("_v2" if Vary.cell_hash(x, y, 8) % 24 == 0 else "")

func _tile(kind: String, x: int, y: int):
	if kind == "lawn":
		_lay("vx_sm_lawn" + ["", "", "_v2", "_v3"][Vary.cell_hash(x, y, 7) % 4], x, y)
	else:
		super(kind, x, y)

func _pave(kind: String, x: int, y: int):
	_tile({"bank": "terrazzo", "arcade": "mosaic", "dusk": "mosaic", "mews": "brick" if rich() else "tile"}[kind], x, y)

func _shine(p: Vector2, r := 100.0):
	room.lamp(p)
	room.glow(p, r, Color(WARM if rich() else VIOLET, 0.26))

# ------------------------------------------------------------------ places

## Supper outside, a waiter and the kitchen's hatch.
func _tables(p: Vector2, half: float, k: int):
	_put("vx_cd_stall", p + Vector2(-half + 44, -124))
	_put("vx_decor_table_bar", p + Vector2(half - 44, -132))
	_put("vx_ss_topiary" if rich() else "vx_decor_bamboo", p + Vector2(half - 14, -118))
	_put("vx_ob_lampstring", p + Vector2(0, -92))
	for i in range(4):
		var q := p + Vector2([-66, 0, 66, -8][i], [-46, -72, -48, -24][i])
		_put("vx_decor_table_round", q)
		for s in [-1.0, 1.0]:
			_put("vx_decor_chair_cafe", q + Vector2(s * 15.0, 0), 0.0 if s < 0.0 else PI)
			if (k + i * 2 + int(s)) % 4 != 0:
				_who("town", q + Vector2(s * 14.0, 0.5), 0.0 if s < 0.0 else PI, "eat", k + i * 5 + int(s), "sit")
	_who("barkeep", p + Vector2(-half + 84, -112), PI * 0.5, "serve", k)
	_shine(p + Vector2(0, -56))

## A bookseller who has read them all.
func _books(p: Vector2, half: float, k: int):
	_put("vx_ss_books", p + Vector2(-6, -108))
	_put("vx_decor_shelf", p + Vector2(-half + 24, -150))
	_put("vx_decor_shelf", p + Vector2(half - 24, -150))
	_put("vx_decor_chair_lounge", p + Vector2(-46, -36), 0.0)
	_put("vx_decor_lamp_floor", p + Vector2(-68, -46))
	_who("town", p + Vector2(-45, -35.5), 0.0, "sit", k + 3, "sit")
	_who("vendor", p + Vector2(half - 26, -100), PI, "watch", k)
	_who("town", p + Vector2(-26, -72), -PI * 0.5, "browse", k + 1)
	_who("town", p + Vector2(22, -70), -PI * 0.5, "browse", k + 2)
	_put("vx_city_bench", p + Vector2(40, -20))
	_shine(p + Vector2(0, -70))

func _tailor(p: Vector2, half: float, k: int):
	_put("vx_sh_clothes_rail", p + Vector2(-46, -138), 0.0, room.ZONE_SLOT + k % 6)
	_put("vx_sh_clothes_rail", p + Vector2(16, -142), 0.0, room.ZONE_SLOT + (k + 2) % 6)
	_put("vx_sh_fold_table", p + Vector2(half - 36, -110), 0.0, room.ZONE_SLOT + (k + 4) % 6)
	for i in range(3):
		_put("vx_sh_mannequin", p + Vector2(-58 + i * 44, -78 + (i % 2) * 12), 0.0, room.ZONE_SLOT + (k + i) % 6)
	_put("vx_ss_topiary" if rich() else "vx_decor_bloom", p + Vector2(half - 18, -34))
	_who("clerk", p + Vector2(half - 36, -90), PI, "talk", k)
	_who("town", p + Vector2(20, -84), 0.0, "talk", k + 1)
	_who("town", p + Vector2(-36, -40), -PI * 0.5, "browse", k + 2)
	_shine(p + Vector2(0, -60))

## Somebody plays every evening, and people stop.
func _music(p: Vector2, half: float, k: int):
	_put("vx_decor_rug", p + Vector2(0, -118), 0.0, room.ZONE_SLOT + k % 6)
	_put("vx_decor_stool", p + Vector2(-14, -122))
	_who("hoodie", p + Vector2(-14, -121), PI * 0.5, "strum", k, "sit")
	_who("poncho", p + Vector2(14, -120), PI * 0.5, "strum", k + 1)
	for s in [-1.0, 1.0]:
		_put("vx_decor_lamp_floor", p + Vector2(s * 40, -132))
		_put("vx_fl_lumen" if not rich() else "vx_ss_topiary_v2", p + Vector2(s * (half - 20), -138))
		_put("vx_city_bench", p + Vector2(s * 44, -52))
		_who("town", p + Vector2(s * 44 - 8, -51), -PI * 0.5, "sit", k + 5 + int(s), "sit")
	_who("town", p + Vector2(-8, -64), -PI * 0.5, "clap", k + 9)
	_who("town", p + Vector2(14, -56), -PI * 0.5, "watch", k + 11)
	if k % 2:
		_who("kid", p + Vector2(-30, -78), -PI * 0.4, "clap", k)
	_shine(p + Vector2(0, -100), 130.0)

func _chess(p: Vector2, half: float, k: int):
	for i in range(2):
		var q := p + Vector2([-40, 44][i], [-104, -56][i])
		_put("vx_wo_chess", q)
		_who("town", q + Vector2(-26, 2), 0.0, "sit", k + i * 4, "sit")
		_put("vx_decor_stool", q + Vector2(-27, 1))
		_put("vx_decor_stool", q + Vector2(27, 1))
		_who("clerk" if rich() else "town", q + Vector2(26, 2), PI, "sit", k + i * 4 + 1, "sit")
	_who("town", p + Vector2(-34, -66), -PI * 0.5, "watch", k + 12)
	_put("vx_cd_tree", p + Vector2(half - 22, -134))
	_put("vx_ss_topiary", p + Vector2(-half + 18, -146))
	_put("vx_city_bench", p + Vector2(-half + 44, -18))
	_shine(p + Vector2(0, -70))

func _fountain(p: Vector2, half: float, k: int):
	_put("vx_city_fountain", p + Vector2(0, -92))
	for s in [-1.0, 1.0]:
		_put("vx_ss_topiary" if rich() else "vx_decor_bloom", p + Vector2(s * (half - 14), -148))
		_put("vx_ss_topiary_v2" if rich() else "vx_fl_bamboo", p + Vector2(s * (half - 14), -30))
	_put("vx_city_bench", p + Vector2(-38, -14))
	_who("town", p + Vector2(-44, -13), PI * 0.5, "sit", k, "sit")
	_who("town", p + Vector2(30, -24), -PI * 0.5, "talk", k + 1)
	_who("kid", p + Vector2(46, -26), PI, "talk", k)
	room.glow(p + Vector2(0, -80), 90.0, Color(0.5, 0.85, 1.0, 0.24))

## Clipped hedges in a square, with somebody up to clip them.
func _topiary(p: Vector2, half: float, k: int):
	for i in range(6):
		_put("vx_ss_topiary" + ("_v2" if (i + k) % 2 else ""), p + Vector2((i % 3 - 1) * 74, -128 + (i / 3) * 66))
	for s in [-1.0, 1.0]:
		_put("vx_fl_hedge", p + Vector2(s * (half - 42), -152))
		_put("vx_fl_hedge", p + Vector2(s * (half - 42), -10))
	_put("vx_decor_flowers", p + Vector2(-36, -96))
	_put("vx_decor_flowers", p + Vector2(38, -96))
	_who("overalls", p + Vector2(20, -52), PI, "work", k)
	if k % 2:
		_who("town", p + Vector2(-10, -20), -PI * 0.5, "watch", k + 1)

func _roses(p: Vector2, half: float, k: int):
	for i in range(8):
		_put(["vx_decor_bloom", "vx_fl_st_lavender", "vx_decor_flowers", "vx_fl_bloom"][(i + k) % 4], p + Vector2((i % 4 - 1.5) * 44, -134 + (i / 4) * 46))
	_put("vx_cd_tree", p + Vector2(half - 24, -40))
	_put("vx_city_bench", p + Vector2(-20, -28))
	_who("town", p + Vector2(-26, -27), PI * 0.5, "sit", k, "sit")
	if k % 3:
		_who("town", p + Vector2(-12, -27), PI * 0.5, "sit", k + 1, "sit")

## Still water, for looking at.
func _mirror(p: Vector2, half: float, k: int):
	_put("vx_sm_pond", p + Vector2(-34, -96))
	_put("vx_fl_pond", p + Vector2(54, -70))
	_put("vx_fl_willow", p + Vector2(half - 26, -132))
	_put("vx_fl_reeds", p + Vector2(-half + 16, -134))
	_put("vx_fl_lumen" if not rich() else "vx_cd_tree_v2", p + Vector2(-half + 26, -40))
	_put("vx_city_bench", p + Vector2(8, -20))
	_who("town", p + Vector2(2, -19), PI * 0.5, "sit", k, "sit")
	_who("town", p + Vector2(-20, -40), -PI * 0.5, "watch", k + 1)
	room.glow(p + Vector2(-34, -90), 80.0, Color(0.45, 0.8, 1.0, 0.24))

## The small ones: cut flowers,
func _florist(p: Vector2, half: float, k: int):
	_put("vx_city_stall", p + Vector2(-20, -62), 0.0, room.ZONE_SLOT + k % 6)
	for i in range(3):
		_put(["vx_decor_flowers", "vx_decor_bloom", "vx_fl_st_lavender"][(i + k) % 3], p + Vector2(-half + 20 + i * 30, -24))
	_put("vx_ob_potrack_%d" % (k % 2), p + Vector2(half - 24, -60))
	_who("vendor", p + Vector2(-16, -76), PI * 0.5, "serve", k)
	_who("town", p + Vector2(half - 28, -20), PI, "browse", k + 1)

func _kiosk(p: Vector2, half: float, k: int):
	_put("vx_city_foodcart", p + Vector2(-10, -46), 0.0, room.ZONE_SLOT + k % 6)
	_put("vx_cd_planter", p + Vector2(half - 20, -40))
	_who("vendor", p + Vector2(22, -40), PI * 0.5, "serve", k)
	_who("town", p + Vector2(-12, -16), -PI * 0.5, "queue", k + 1)

func _bower(p: Vector2, half: float, k: int):
	_put(["vx_cd_tree", "vx_fl_birch"][k % 2] if rich() else ["vx_fl_willow", "vx_decor_bamboo"][k % 2], p + Vector2(-half + 26, -42))
	_put("vx_ss_topiary" if rich() else "vx_decor_bloom", p + Vector2(half - 22, -46))
	_put("vx_city_bench", p + Vector2(12, -20))
	if k % 3:
		_who("town", p + Vector2(6, -19), PI * 0.5, "sit", k, "sit")
