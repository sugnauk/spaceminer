extends "res://src/stations/tube_yards.gd"
## The ground by the tube of Clan Hold: barracks and the yards between them,
## where the clans eat, mend and hang out their colours. Round the hangar and the
## prize yard they work iron, round the other stops they eat and trade. Which is
## where: the plan's "quarters" (tube_plans.py QUARTERS).

const LAID := {"feast": "timber", "smithy": "works", "shells": "steel", "scrap": "works", "colours": "stone", "beds": "lawn", "pines": "lawn", "spring": "lawn", "grove": "lawn", "trader": "timber", "roast": "timber", "coal": "steel"}
const TOPS := [
	["/_clan", []], ["vx_rf_tar", [["vx_rf_tower", 0.3], ["vx_rf_solar", 0.74]]], ["vx_rf_metal", [["vx_rf_washing", 0.5]]], ["/", []],
	["vx_sd_floor_brick", [["vx_rf_tarp", 0.5]]], ["vx_rf_metal", [["vx_rf_skylight", 0.32], ["vx_rf_dish", 0.8]]], ["/_gilt", []], ["vx_rf_tar", [["vx_rf_garden", 0.3], ["vx_ob_barrels_0", 0.76]]],
	["vx_sd_floor_works", [["vx_rf_coop", 0.28], ["vx_ob_dryrack_0", 0.7]]]]
const WAYS := {
	"yards": {"many": 12, "front": ["vx_ob_barrels_1", "vx_cd_trolley", "vx_ob_chainheap_0", "vx_ob_boxstack_1", "vx_ob_coalsacks", "vx_ob_anchor_0", "vx_ob_barrow_1", "vx_ob_ropecoil_0"],
		"string": "vx_ob_lampstring", "lamp": "vx_ob_yardlight", "tree": ["vx_fl_snowpine", "vx_ob_barrels_0", "vx_fl_birch"], "tub": ["vx_ob_chainheap_1", "vx_ob_cordwood_0", "vx_ob_ropecoil_1"]},
	"mess": {"busy": true, "many": 7, "front": ["vx_ob_barrels_0", "vx_cd_sign_cup", "vx_ob_cordwood_1", "vx_city_bench", "vx_cd_sign_bowl", "vx_ob_potrack_0", "vx_fl_tub", "vx_ob_grain_1"],
		"string": "vx_cd_festoon", "lamp": "vx_ob_lamppost", "tree": ["vx_fl_birch", "vx_fl_snowpine_v2", "vx_cd_tree"], "tub": ["vx_fl_tub", "vx_ob_barrels_0", "vx_ob_potrack_1"]},
	"barracks": {"many": 10, "front": ["vx_ob_cordwood_0", "vx_city_bench", "vx_fl_tub", "vx_ob_barrels_1", "vx_ob_potrack_1", "vx_ob_dryrack_1", "vx_cd_planter"],
		"string": "vx_ob_lampstring", "lamp": "vx_ob_lamppost", "tree": ["vx_fl_snowpine", "vx_fl_birch", "vx_fl_ironwood"], "tub": ["vx_fl_pond", "vx_fl_tub", "vx_ob_cordwood_1"]}}
const FIRE := Color(1.0, 0.55, 0.2)

func _init(r):
	super(r)
	floors = LAID
	roofs = TOPS
	streets = WAYS
	between = "barracks"
	posts = [["vx_md_rust_banner", FIRE], ["vx_ob_lamppost", FIRE], ["vx_fl_snowpine", Color(1.0, 0.75, 0.45)], ["vx_ob_yardlight", Color(1.0, 0.8, 0.5)]]

func ground(x: int, y: int) -> String:
	return "vx_rf_basalt" + ("_v2" if Vary.cell_hash(x, y, 8) % 30 == 0 else "")

func _tile(kind: String, x: int, y: int):
	if kind == "lawn":
		_lay("vx_sm_lawn" + ["", "", "_v2", "_v3"][Vary.cell_hash(x, y, 7) % 4], x, y)
	else:
		super(kind, x, y)

func _pave(kind: String, x: int, y: int):
	_tile({"yards": "steel", "mess": "brick", "barracks": "stone"}[kind], x, y)

func _colour(p: Vector2, k: int):
	_put("vx_md_rust_banner", p, 0.0, room.ZONE_SLOT + posmod(k, 6))

func _fire(p: Vector2):
	room.lamp(p)
	room.glow(p, 110.0, Color(FIRE, 0.34))

# ------------------------------------------------------------------ places

## A long table, whoever isn't on watch round it, and the roast.
func _feast(p: Vector2, half: float, k: int):
	_colour(p + Vector2(-half + 22, -150), k)
	_colour(p + Vector2(half - 22, -150), k + 2)
	_put("vx_md_rust_stall_%d" % (k % 3), p + Vector2(0, -132))
	_who("chef", p + Vector2(0, -108), PI * 0.5, "serve", k)
	for i in range(2):
		var q := p + Vector2([-48, 50][i], -52)
		_put("vx_decor_table_long", q)
		for e in range(4):
			var s := Vector2([-20, 20][e % 2], -17 if e < 2 else 17)
			_put("vx_decor_stool", q + s)
			if (k + i * 3 + e) % 4:
				_who("town" if e % 2 else "dockhand", q + s, PI * 0.5 if e < 2 else -PI * 0.5, "eat", k + i * 9 + e, "sit")
	_put("vx_ob_barrels_0", p + Vector2(half - 26, -98))
	_fire(p + Vector2(0, -86))

## Plate beaten straight by the light of the fire.
func _smithy(p: Vector2, half: float, k: int):
	_put("vx_ob_kiln_1", p + Vector2(-half + 50, -112))
	_put("vx_ob_kiln_1_top", p + Vector2(-half + 50, -112))
	_put("vx_int_craft_bench", p + Vector2(22, -112))
	_put("vx_int_tool_wall", p + Vector2(64, -138))
	_put("vx_ob_coalsacks", p + Vector2(-half + 34, -30))
	_put("vx_ob_anchor_%d" % (k % 2), p + Vector2(half - 34, -40))
	_put("vx_ob_chainheap_%d" % (k % 2), p + Vector2(10, -26))
	_who("engineer", p + Vector2(22, -88), -PI * 0.5, "work", k)
	_who("armourer", p + Vector2(-18, -70), PI, "work", k + 1)
	_fire(p + Vector2(-half + 58, -78))

## Shells counted before they go aboard.
func _shells(p: Vector2, half: float, k: int):
	for i in range(3):
		_put("vx_md_rust_shells", p + Vector2((i - 1) * 58, -128 + (i % 2) * 14))
	_put("vx_ob_boxstack_%d" % (k % 4), p + Vector2(-half + 36, -44))
	_put("vx_cd_trolley", p + Vector2(half - 28, -36))
	_who("dockhand", p + Vector2(22, -74), -PI * 0.5, "work", k)
	_who("officer", p + Vector2(-20, -70), 0.0, "talk", k + 1)
	room.lamp(p + Vector2(0, -90))

func _scrap(p: Vector2, half: float, k: int):
	_put("vx_ob_freightcrane_%d" % (k % 4), p + Vector2(-half + 28, -122))
	_put("vx_ob_chainheap_0", p + Vector2(18, -136))
	_put("vx_ob_anchor_%d" % ((k + 1) % 2), p + Vector2(half - 40, -112))
	_put("vx_ob_chainheap_1", p + Vector2(half - 34, -46))
	_put("vx_ob_boxstack_%d" % (k % 4), p + Vector2(-22, -50))
	_who("dockhand", p + Vector2(20, -88), -PI * 0.5, "work", k)
	_who("engineer", p + Vector2(42, -66), PI, "talk", k + 1)

## A clan's colours over the ground it drills on.
func _colours(p: Vector2, half: float, k: int):
	for i in range(4):
		_colour(p + Vector2((i - 1.5) * half * 0.55, -146), k + i / 2)
	for i in range(3):
		_who("officer" if i == 0 else "pilot", p + Vector2([0, -26, 26][i], [-92, -48, -48][i]), PI * 0.5 if i == 0 else -PI * 0.5, "talk" if i == 0 else "watch", k + i)
	_put("vx_ob_barrels_1", p + Vector2(half - 28, -30))
	_fire(p + Vector2(0, -116))

## Kale and roots under lamps.
func _beds(p: Vector2, half: float, k: int):
	for y in [-136, -96, -56]:
		for x in [-0.5, 0.5]:
			_put("vx_int_dp_trough", p + Vector2(x * half * 0.95, y))
	_put("vx_ob_barrow_0", p + Vector2(half - 34, -20))
	_who("overalls", p + Vector2(-8, -74), 0.0, "work", k)
	if k % 2:
		_who("town", p + Vector2(20, -28), PI, "talk", k + 1)

func _pines(p: Vector2, half: float, k: int):
	for i in range(6):
		_put(["vx_fl_snowpine", "vx_fl_birch", "vx_fl_snowpine_v2"][(i + k) % 3], p + Vector2((i % 3 - 1) * 72 + (i / 3) * 18, -132 + (i / 3) * 54))
	_put("vx_fl_log", p + Vector2(-half + 40, -24))
	_put("vx_city_bench", p + Vector2(12, -26))
	_who("town", p + Vector2(6, -25), PI * 0.5, "sit", k, "sit")
	if k % 2:
		_who("kid", p + Vector2(62, -34), PI, "talk", k)

## Meltwater, warm from the old engines.
func _spring(p: Vector2, half: float, k: int):
	_put("vx_sm_pond", p + Vector2(0, -84))
	_put("vx_fl_snowpine", p + Vector2(-half + 20, -132))
	_put("vx_fl_birch", p + Vector2(half - 22, -128))
	_put("vx_city_bench", p + Vector2(-32, -20))
	_who("town", p + Vector2(-38, -19), PI * 0.5, "sit", k, "sit")
	_who("town", p + Vector2(34, -26), -PI * 0.5, "watch", k + 1)

func _grove(p: Vector2, half: float, k: int):
	_put(["vx_fl_snowpine", "vx_fl_birch", "vx_fl_ironwood"][k % 3], p + Vector2(-half + 24, -42))
	_put("vx_ob_cordwood_%d" % (k % 2), p + Vector2(half - 30, -44))
	_put("vx_city_bench", p + Vector2(12, -20))
	if k % 3:
		_who("town", p + Vector2(6, -19), PI * 0.5, "sit", k, "sit")

func _trader(p: Vector2, half: float, k: int):
	_put("vx_ob_stall_%d" % (k % 5), p + Vector2(-26, -58))
	_put("vx_ob_grain_%d" % (k % 3), p + Vector2(half - 26, -60))
	_put("vx_ob_woolbale_%d" % (k % 2), p + Vector2(half - 28, -24))
	_who("vendor", p + Vector2(-18, -74), PI * 0.5, "serve", k)
	_who("town", p + Vector2(-30, -24), -PI * 0.5, "browse", k + 1)
	if k % 2:
		_who("dockhand", p + Vector2(4, -24), PI, "talk", k + 2)

func _roast(p: Vector2, half: float, k: int):
	_put("vx_city_foodcart", p + Vector2(-10, -46), 0.0, room.ZONE_SLOT + k % 6)
	_put("vx_ob_barrels_0", p + Vector2(half - 22, -36))
	_who("chef", p + Vector2(22, -40), PI * 0.5, "serve", k)
	_who("dockhand", p + Vector2(-12, -16), -PI * 0.5, "queue", k + 1)
	_fire(p + Vector2(0, -26))

func _coal(p: Vector2, half: float, k: int):
	_put("vx_ob_coalsacks", p + Vector2(-half + 32, -38))
	_put(["vx_ob_cordwood_0", "vx_ob_chainheap_0", "vx_ob_barrels_1"][k % 3], p + Vector2(half - 32, -36))
	_who("dockhand", p + Vector2(2, -26), [0.0, PI][k % 2], "work", k)
