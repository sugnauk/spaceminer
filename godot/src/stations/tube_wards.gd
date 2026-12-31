extends "res://src/stations/tube_courts.gd"
## The streets by the tube of the independents (Central Free Port's own are
## tube_courts.gd): Haven's miners and their children, the lodgers and the Order
## at Eidolon, travellers of every people between ships at Crossroads, and those
## who have been in the queue at Narrows long enough to know their neighbours.
## What each has is by the plan's "own"; which stands where: tube_plans.py QUARTERS.

const GREEN := {"pool": "lawn", "orchard": "lawn", "vines": "lawn", "grove": "lawn", "allot": "lawn"}
const PLACES := {
	"haven": {"crates": "works", "stack": "works", "play": "brick", "tea": "tile", "cart": "brick", "silk": "tile"},
	"eidolon": {"vigil": "mosaic", "archive": "tile", "tea": "tile", "cart": "tile"},
	"crossroads": {"camp": "tile", "crates": "works", "bales": "works", "stack": "works", "tea": "mosaic", "rugs": "tile", "cart": "tile", "spice": "tile", "silk": "mosaic"},
	"narrows": {"waiting": "brick", "crates": "steel", "scales": "steel", "stack": "steel", "tea": "brick", "cart": "brick"}}
const FAR := {"haven": "hamlet", "eidolon": "lodgings", "crossroads": "crossing", "narrows": "tollside"}
const LIDS := {
	"haven": [["/_gilt", []], ["vx_sd_floor_brick", [["vx_rf_washing", 0.5]]], ["vx_rf_pave", [["vx_rf_garden", 0.28], ["vx_decor_tree_small", 0.72]]], ["/", []], ["vx_rf_tar", [["vx_rf_coop", 0.28], ["vx_rf_garden", 0.72]]], ["vx_rf_metal", [["vx_rf_tower", 0.3], ["vx_rf_solar", 0.74]]],
		["/_clan", []], ["vx_sd_floor_brick", [["vx_rf_tarp", 0.5]]]],
	"eidolon": [["vx_rf_basalt", [["vx_rf_skylight", 0.32], ["vx_rf_dish", 0.8]]], ["/", []], ["vx_rf_pave", [["vx_rf_garden", 0.28], ["vx_decor_flowers", 0.8]]], ["vx_rf_tar", [["vx_rf_skylight", 0.3], ["vx_rf_solar", 0.72]]], ["/_white", []], ["vx_sd_floor_mosaic", [["vx_decor_table_round", 0.3], ["vx_fl_tub", 0.72]]],
		["vx_rf_basalt", [["vx_rf_washing", 0.5]]]],
	"narrows": [["vx_rf_metal", [["vx_rf_washing", 0.5]]], ["vx_rf_tar", [["vx_rf_tower", 0.3], ["vx_rf_solar", 0.74]]], ["/", []], ["vx_sd_floor_brick", [["vx_rf_tarp", 0.5]]], ["vx_rf_metal", [["vx_rf_solar", 0.26], ["vx_rf_solar", 0.7]]], ["vx_rf_pave", [["vx_rf_coop", 0.28], ["vx_rf_garden", 0.72]]],
		["/_clan", []], ["vx_rf_tar", [["vx_ob_dryrack_0", 0.5]]]]}
const CALM := {"many": 9, "front": ["vx_city_bench", "vx_fl_tub", "vx_decor_flowers", "vx_cd_planter", "vx_ob_potrack_1", "vx_decor_fern", "vx_ob_barrels_1"],
	"string": "vx_ob_lampstring", "lamp": "vx_ob_lamppost", "tree": ["vx_cd_tree", "vx_fl_birch", "vx_decor_tree_small"], "tub": ["vx_fl_tub", "vx_fl_pond", "vx_cd_planter"]}
const STILL := {"many": 9, "front": ["vx_ss_foldstone", "vx_city_bench", "vx_fl_st_lavender", "vx_fl_tub", "vx_decor_fern", "vx_ss_foldstone_v2"],
	"string": "vx_int_dp_festoon", "lamp": "vx_ob_lamppost", "tree": ["vx_fl_willow", "vx_fl_lumen", "vx_city_glowtree"], "tub": ["vx_fl_pond", "vx_fl_st_lavender_v2", "vx_fl_tub"]}
const WAIT := {"busy": true, "many": 7, "front": ["vx_ss_bundles", "vx_city_bench", "vx_ob_boxstack_1", "vx_cd_sign_cup", "vx_ss_bundles_v2", "vx_ob_barrels_1", "vx_int_vending"],
	"string": "vx_cd_festoon", "lamp": "vx_ob_yardlight", "tree": ["vx_ob_barrels_0", "vx_cd_tree", "vx_fl_birch"], "tub": ["vx_ss_bundles", "vx_fl_tub", "vx_ob_ropecoil_1"]}
const HERE := {
	"haven": {"pithead": WAYS.wharf, "hamlet": CALM, "marketside": WAYS.bazaar},
	"eidolon": {"vigils": STILL, "lodgings": CALM},
	"crossroads": {"caravans": WAIT, "crossing": WAYS.court, "lanebazaar": WAYS.bazaar},
	"narrows": {"queues": WAIT, "tollside": CALM}}
const PAVED := {"pithead": "steel", "hamlet": "brick", "marketside": "tile", "vigils": "mosaic", "lodgings": "tile", "caravans": "steel", "crossing": "tile", "lanebazaar": "brick", "queues": "steel", "tollside": "brick"}
const LIGHTS := {"haven": Color(1.0, 0.75, 0.4), "eidolon": Color(0.65, 0.45, 1.0), "crossroads": Color(0.3, 0.8, 1.0), "narrows": Color(1.0, 0.65, 0.25)}

var own := ""

func _init(r):
	super(r)
	own = r.plan.own
	floors = PLACES[own].merged(GREEN)
	roofs = LIDS.get(own, TOPS)
	streets = HERE[own]
	between = FAR[own]
	var by: Array = {"haven": ["vx_dw_prop", "vx_cd_tree"], "eidolon": ["vx_ss_foldstone", "vx_fl_lumen"], "crossroads": ["vx_city_neonpost", "vx_ob_datepalm_0"], "narrows": ["vx_ob_yardlight", "vx_fl_birch"]}[own]
	posts = [[by[0], LIGHTS[own]], ["vx_ob_lamppost", Color(1.0, 0.75, 0.45)], [by[1], LIGHTS[own]], ["vx_ob_lamppost", Color(1.0, 0.75, 0.45)]]

func ground(x: int, y: int) -> String:
	var h := Vary.cell_hash(x, y, 8)
	match own:
		"haven":
			return "vx_rf_pave" + ("_v2" if h % 9 == 0 else "")
		"eidolon":
			return "vx_rf_basalt" + ("_v2" if h % 24 == 0 else "")
		"narrows":
			return "vx_sd_floor_steel" + ("_v2" if h % 6 == 0 else "")
	return super(x, y)

func _pave(kind: String, x: int, y: int):
	_tile(PAVED[kind], x, y)

## Few Oruun and Thessil get as far as a mining town or the queue at Narrows.
func _who(job: String, p: Vector2, face: float, act: String, seed_: int, legs := ""):
	if job == "town" and own in ["haven", "narrows"] and seed_ % 3:
		job = "overalls" if seed_ % 2 else "dockhand"
	super(job, p, face, act, seed_, legs)

func _light(p: Vector2, r := 100.0):
	room.lamp(p)
	room.glow(p, r, Color(LIGHTS[own], 0.3))

# ------------------------------------------------------------------ places

## A family's beds, and the bench they look at them from.
func _allot(p: Vector2, half: float, k: int):
	for y in [-134, -96]:
		for x in [-0.5, 0.5]:
			_put("vx_int_dp_trough" if (k + y) % 4 else "vx_ob_vinerow_%d" % (k % 3), p + Vector2(x * half * 0.95, y))
	_put(["vx_decor_tree_small", "vx_cd_tree", "vx_fl_birch"][k % 3], p + Vector2(-half + 26, -50))
	_put("vx_ob_barrow_0", p + Vector2(half - 32, -50))
	_put("vx_city_bench", p + Vector2(6, -22))
	_who("overalls", p + Vector2(-6, -72), -PI * 0.5, "work", k)
	if k % 3:
		_who("town", p + Vector2(0, -21), PI * 0.5, "sit", k + 1, "sit")

## A swing and a slide, and somebody to say it is time to come in.
func _play(p: Vector2, half: float, k: int):
	_put("vx_ss_playframe", p + Vector2(-10, -106))
	_put("vx_cd_tree", p + Vector2(-half + 24, -128))
	_put("vx_decor_flowers", p + Vector2(half - 24, -132))
	_put("vx_city_bench", p + Vector2(38, -22))
	_who("kid", p + Vector2(-42, -60), -PI * 0.3, "clap", k)
	_who("kid", p + Vector2(24, -64), PI, "talk", k + 1)
	_who("kid", p + Vector2(-12, -46), 0.0, "watch", k + 2)
	_who("town", p + Vector2(32, -21), PI * 0.5, "sit", k + 3, "sit")
	_light(p + Vector2(0, -56))

## Stones of the Order, and those who sit with them.
func _vigil(p: Vector2, half: float, k: int):
	for i in range(3):
		_put("vx_ss_foldstone" + ("_v2" if (i + k) % 2 else ""), p + Vector2((i - 1) * half * 0.62, -122 + absi(i - 1) * 16))
	_light(p + Vector2(0, -92), 140.0)
	for i in range(3):
		var q := p + Vector2((i - 1) * 44, -48 + absi(i - 1) * 8)
		_rug("vx_decor_rug", q + Vector2(0, 3), room.ZONE_SLOT + (k + i) % 6)
		if (k + i) % 4:
			_who("town", q, -PI * 0.5, "watch", k * 3 + i, "sit")
	_put("vx_fl_st_lavender", p + Vector2(-half + 22, -26))
	_put("vx_fl_st_lavender_v2", p + Vector2(half - 22, -28))

## Tables of old books, and readers who won't buy any.
func _archive(p: Vector2, half: float, k: int):
	_put("vx_ss_books", p + Vector2(-half + 56, -112))
	_put("vx_ss_books", p + Vector2(half - 52, -56))
	_put("vx_decor_lamp_floor", p + Vector2(20, -126))
	_put("vx_city_bench", p + Vector2(-26, -28))
	_who("clerk", p + Vector2(-half + 60, -136), PI * 0.5, "serve", k)
	_who("town", p + Vector2(-half + 50, -84), -PI * 0.5, "browse", k + 1)
	_who("town", p + Vector2(half - 60, -30), -PI * 0.5, "browse", k + 2)
	_who("town", p + Vector2(-32, -27), PI * 0.5, "sit", k + 3, "sit")
	room.lamp(p + Vector2(0, -80))

## Between one ship and the next: a tent, a fire and somebody's songs.
func _camp(p: Vector2, half: float, k: int):
	_put("vx_dw_tent_c", p + Vector2(-half + 50, -120))
	_put("vx_ss_bundles" + ("_v2" if k % 2 else ""), p + Vector2(half - 36, -124))
	_put("vx_ob_woolbale_%d" % (k % 2), p + Vector2(-half + 34, -38))
	var c := p + Vector2(20, -72)
	_put("vx_ss_hearth", c)
	for i in range(4):
		var q := c + Vector2.from_angle(i * TAU / 4.0 + 0.5) * Vector2(58, 40)
		_put("vx_decor_stool", q)
		if (k + i) % 5:
			_who("poncho" if i == 0 else "town", q, (c - q).angle(), ["strum", "eat", "talk", "clap"][i], k * 7 + i, "sit")
	_light(c, 140.0)

## They have been here since the day before yesterday.
func _waiting(p: Vector2, half: float, k: int):
	_put("vx_ss_bundles", p + Vector2(-half + 38, -122))
	_put("vx_ss_bundles_v2", p + Vector2(half - 40, -40))
	_put("vx_int_vending", p + Vector2(half - 24, -138))
	for i in range(2):
		_put("vx_city_bench", p + Vector2([-20, 40][i], [-118, -104][i]))
		_who("town", p + Vector2([-26, 34][i], [-117, -103][i]), PI * 0.5, "sit", k + i, "sit")
	_put("vx_decor_table_round", p + Vector2(-24, -56))
	for s in [-1.0, 1.0]:
		_put("vx_decor_stool", p + Vector2(-24 + s * 17.0, -56))
		_who("town", p + Vector2(-24 + s * 16.0, -55.5), 0.0 if s < 0.0 else PI, "eat" if (k + int(s)) % 3 else "talk", k + 5 + int(s), "sit")
	if k % 2:
		_who("kid", p + Vector2(20, -30), PI, "talk", k + 9)
	room.lamp(p + Vector2(0, -80))
