extends "res://src/stations/tube_hold.gd"
## The streets by the tube of Ember: claims staked round a mine, with a smithy,
## an assay table and a canteen to each, and what green will grow in the warmth
## of the seam. Which is where: the plan's "quarters" (tube_plans.py QUARTERS).

const MINE_LAID := {"canteen": "brick", "smithy": "works", "orecart": "works", "assay": "brick", "outfitter": "brick", "beds": "lawn", "cacti": "lawn", "spring": "lawn", "roast": "brick", "heap": "works", "grove": "lawn"}
const MINE_TOPS := [
	["/_clan", []], ["vx_rf_metal", [["vx_rf_tower", 0.3], ["vx_rf_solar", 0.74]]], ["vx_sd_floor_brick", [["vx_rf_tarp", 0.5]]], ["vx_rf_tar", [["vx_rf_garden", 0.3], ["vx_fl_agave", 0.74]]],
	["/", []], ["vx_rf_metal", [["vx_rf_washing", 0.5]]], ["vx_rf_pave", [["vx_rf_coop", 0.28], ["vx_decor_cactus", 0.72]]], ["/_gilt", []], ["vx_sd_floor_brick", [["vx_ob_dryrack_0", 0.5]]]]
const MINE_WAYS := {
	"diggings": {"many": 12, "front": ["vx_ob_barrels_1", "vx_dw_cart", "vx_ob_chainheap_0", "vx_cd_trolley", "vx_dw_powder", "vx_ob_barrow_1", "vx_dw_tub", "vx_ob_ropecoil_0"],
		"string": "vx_ob_lampstring", "lamp": "vx_ob_yardlight", "tree": ["vx_fl_ironwood", "vx_ob_barrels_0", "vx_fl_acacia"], "tub": ["vx_dw_keg", "vx_ob_chainheap_1", "vx_ob_ropecoil_1"]},
	"canteens": {"busy": true, "many": 6, "front": ["vx_cd_sign_bowl", "vx_ob_barrels_0", "vx_city_bench", "vx_cd_sign_cup", "vx_ob_potrack_0", "vx_cd_steamer", "vx_fl_tub", "vx_ob_grain_1"],
		"string": "vx_cd_festoon", "lamp": "vx_ob_lamppost", "tree": ["vx_fl_acacia", "vx_cd_tree", "vx_fl_yucca"], "tub": ["vx_fl_tub", "vx_ob_potrack_1", "vx_decor_cactus"]},
	"claims": {"many": 9, "front": ["vx_city_bench", "vx_ob_barrels_1", "vx_fl_tub", "vx_ob_dryrack_1", "vx_decor_cactus", "vx_ob_potrack_1", "vx_dw_lantern"],
		"string": "vx_ob_lampstring", "lamp": "vx_ob_lamppost", "tree": ["vx_fl_acacia", "vx_fl_ironwood", "vx_fl_yucca"], "tub": ["vx_fl_agave", "vx_fl_tub", "vx_fl_cactus"]}}

func _init(r):
	super(r)
	floors = MINE_LAID
	roofs = MINE_TOPS
	streets = MINE_WAYS
	between = "claims"
	posts = [["vx_dw_prop", FIRE], ["vx_ob_lamppost", FIRE], ["vx_fl_acacia", Color(1.0, 0.75, 0.45)], ["vx_ob_yardlight", Color(1.0, 0.8, 0.5)]]

func ground(x: int, y: int) -> String:
	var h := Vary.cell_hash(x, y, 8)
	return "vx_rf_basalt" + ("_v2" if h % 22 == 0 else "")

func _pave(kind: String, x: int, y: int):
	_tile({"diggings": "steel", "canteens": "brick", "claims": "tile"}[kind], x, y)

# ------------------------------------------------------------------ places

func _canteen(p: Vector2, half: float, k: int):
	_put("vx_cd_stall", p + Vector2(-half + 44, -124))
	_put("vx_ob_kiln_1", p + Vector2(half - 46, -124))
	_put("vx_ob_kiln_1_top", p + Vector2(half - 46, -124))
	_who("chef", p + Vector2(-half + 88, -112), PI * 0.5, "serve", k)
	for i in range(2):
		var q := p + Vector2([-50, 50][i], -48)
		_put("vx_decor_table_long", q)
		for e in range(4):
			var s := Vector2([-20, 20][e % 2], -17 if e < 2 else 17)
			_put("vx_decor_stool", q + s)
			if (k + i * 3 + e) % 4:
				_who("town" if e % 3 == 0 else "engineer", q + s, PI * 0.5 if e < 2 else -PI * 0.5, "eat", k + i * 9 + e, "sit")
	_fire(p + Vector2(half - 50, -88))

## A length of track with a full cart on it, on its way to be weighed.
func _orecart(p: Vector2, half: float, k: int):
	for i in range(8):
		_put("vx_dw_rail_ew", p + Vector2(-84 + i * 24, -92))
	_put("vx_dw_cart_full", p + Vector2([-40, 30][k % 2], -92))
	_put("vx_ss_orepile" + ("_v2" if k % 2 else ""), p + Vector2(-half + 54, -138))
	_put("vx_dw_trestle", p + Vector2(half - 28, -128))
	_put("vx_ob_barrow_0", p + Vector2(-half + 34, -34))
	_put("vx_dw_keg", p + Vector2(half - 20, -36))
	_who("dockhand", p + Vector2([4, -14][k % 2], -78), PI if k % 2 == 0 else 0.0, "work", k)
	_who("engineer", p + Vector2(30, -44), -PI * 0.5, "talk", k + 1)
	_who("dockhand", p + Vector2(48, -40), PI, "talk", k + 2)
	room.lamp(p + Vector2(0, -70))

func _assay(p: Vector2, half: float, k: int):
	_put("vx_dw_scale", p + Vector2(-26, -116))
	_put("vx_int_craft_bench", p + Vector2(half - 40, -112))
	_put("vx_dw_tub", p + Vector2(-half + 24, -50))
	_put("vx_dw_table", p + Vector2(28, -58))
	_who("clerk", p + Vector2(30, -76), PI * 0.5, "work", k)
	_who("dockhand", p + Vector2(24, -34), -PI * 0.5, "talk", k + 1)
	_who("town", p + Vector2(-16, -58), -PI * 0.5, "queue", k + 2)
	_fire(p + Vector2(0, -70))

## Boots, lamps and picks, on credit until you strike something.
func _outfitter(p: Vector2, half: float, k: int):
	_put("vx_int_tool_wall", p + Vector2(-38, -146))
	_put("vx_sh_clothes_rail", p + Vector2(38, -140), 0.0, room.ZONE_SLOT + k % 6)
	_put("vx_ob_stall_%d" % (k % 5), p + Vector2(-14, -88))
	_put("vx_ob_boxstack_%d" % (k % 4), p + Vector2(half - 34, -74))
	_put("vx_dw_lantern", p + Vector2(-half + 18, -40))
	_who("vendor", p + Vector2(-6, -104), PI * 0.5, "serve", k)
	_who("town", p + Vector2(-20, -54), -PI * 0.5, "browse", k + 1)
	_who("engineer", p + Vector2(18, -40), PI, "talk", k + 2)
	_fire(p + Vector2(0, -60))

func _cacti(p: Vector2, half: float, k: int):
	for i in range(7):
		_put(["vx_fl_cactus", "vx_fl_agave", "vx_fl_yucca", "vx_fl_cactus_v2", "vx_decor_cactus"][(i + k) % 5], p + Vector2((i % 4 - 1.5) * 50 + (i / 4) * 22, -136 + (i / 4) * 50))
	_put("vx_fl_acacia", p + Vector2(half - 34, -46))
	_put("vx_city_bench", p + Vector2(-20, -26))
	_who("town", p + Vector2(-26, -25), PI * 0.5, "sit", k, "sit")
	if k % 2:
		_who("overalls", p + Vector2(24, -58), PI, "work", k + 1)

## Water that comes up warm by itself.
func _spring(p: Vector2, half: float, k: int):
	_put("vx_sm_pond", p + Vector2(0, -88))
	_put("vx_fl_acacia", p + Vector2(-half + 28, -138))
	_put("vx_fl_reeds", p + Vector2(half - 20, -122))
	_put("vx_fl_yucca", p + Vector2(half - 22, -34))
	_put("vx_city_bench", p + Vector2(-32, -20))
	_who("town", p + Vector2(-38, -19), PI * 0.5, "sit", k, "sit")
	_who("town", p + Vector2(34, -26), -PI * 0.5, "watch", k + 1)

func _grove(p: Vector2, half: float, k: int):
	_put(["vx_fl_acacia", "vx_fl_yucca", "vx_fl_ironwood"][k % 3], p + Vector2(-half + 26, -42))
	_put("vx_fl_agave", p + Vector2(half - 26, -44))
	_put("vx_city_bench", p + Vector2(12, -20))
	if k % 3:
		_who("town", p + Vector2(6, -19), PI * 0.5, "sit", k, "sit")

func _heap(p: Vector2, half: float, k: int):
	_put("vx_ss_orepile" + ("_v2" if k % 2 else ""), p + Vector2(-14, -40))
	_put("vx_ob_barrow_%d" % (k % 2), p + Vector2(half - 26, -24))
	_who("dockhand", p + Vector2(half - 54, -18), PI, "work", k)
