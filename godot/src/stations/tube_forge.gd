extends "res://src/stations/tube_hold.gd"
## The streets by the tube of the clans' working stations (Clan Hold's own are
## tube_hold.gd): Anvil pours plate, Cinder lives on ground that never went out,
## Foundry bends keels. What lies on the ground and on the roofs is each one's
## own (the plan's "own"); which places stand where: tube_plans.py QUARTERS.

const YARDS := {
	"anvil": {"plates": "works", "smithy": "works", "boiler": "brick", "hearth": "brick", "feast": "brick", "trader": "brick", "roast": "brick", "coal": "steel", "beds": "lawn", "pines": "lawn", "spring": "lawn", "grove": "lawn"},
	"cinder": {"hearth": "works", "boiler": "brick", "colours": "tile", "feast": "tile", "trader": "tile", "roast": "tile", "coal": "works", "beds": "lawn", "pines": "lawn", "spring": "lawn", "grove": "lawn"},
	"foundry": {"frames": "steel", "shells": "steel", "smithy": "works", "boiler": "tile", "hearth": "tile", "feast": "brick", "trader": "brick", "roast": "brick", "coal": "works", "beds": "lawn", "pines": "lawn", "spring": "lawn", "grove": "lawn"}}
const LIDS := {
	"anvil": [["/_clan", []], ["vx_rf_tar", [["vx_rf_tower", 0.3], ["vx_rf_solar", 0.74]]], ["vx_sd_floor_brick", [["vx_rf_tarp", 0.5]]], ["vx_rf_metal", [["vx_rf_washing", 0.5]]], ["/", []],
		["vx_rf_tar", [["vx_rf_garden", 0.3], ["vx_ob_barrels_0", 0.76]]], ["vx_sd_floor_works", [["vx_rf_coop", 0.28], ["vx_ob_dryrack_0", 0.7]]], ["vx_rf_metal", [["vx_rf_skylight", 0.32], ["vx_rf_dish", 0.8]]]],
	"cinder": [["vx_rf_tar", [["vx_rf_garden", 0.3], ["vx_ob_barrels_0", 0.76]]], ["/_gilt", []], ["vx_sd_floor_brick", [["vx_rf_washing", 0.5]]], ["vx_rf_metal", [["vx_rf_skylight", 0.32], ["vx_rf_tower", 0.72]]], ["/_clan", []],
		["vx_rf_pave", [["vx_ob_dryrack_0", 0.3], ["vx_rf_garden", 0.72]]], ["vx_rf_tar", [["vx_rf_tarp", 0.5]]], ["vx_sd_floor_brick", [["vx_rf_coop", 0.3], ["vx_rf_dish", 0.78]]]],
	"foundry": [["vx_rf_metal", [["vx_rf_solar", 0.26], ["vx_rf_solar", 0.7]]], ["/_clan", []], ["vx_rf_pave", [["vx_rf_garden", 0.28], ["vx_rf_dish", 0.78]]], ["vx_rf_tar", [["vx_rf_washing", 0.5]]], ["vx_sd_floor_steel", [["vx_rf_tower", 0.3], ["vx_rf_skylight", 0.74]]],
		["/", []], ["vx_sd_floor_brick", [["vx_rf_tarp", 0.5]]], ["vx_rf_metal", [["vx_rf_coop", 0.28], ["vx_ob_boxstack_1", 0.74]]]]}
const WORK := {"many": 11, "front": ["vx_ob_barrels_1", "vx_cd_trolley", "vx_ob_chainheap_0", "vx_ob_coalsacks", "vx_ob_boxstack_1", "vx_ob_barrow_1", "vx_ob_ropecoil_0", "vx_ob_cordwood_0"],
	"string": "vx_ob_lampstring", "lamp": "vx_ob_yardlight", "tree": ["vx_fl_ironwood", "vx_ob_barrels_0", "vx_fl_snowpine"], "tub": ["vx_ob_chainheap_1", "vx_ob_cordwood_1", "vx_ob_ropecoil_1"]}
const MEALS := {"busy": true, "many": 6, "front": ["vx_ob_barrels_0", "vx_cd_sign_cup", "vx_ob_cordwood_1", "vx_city_bench", "vx_cd_sign_bowl", "vx_ob_potrack_0", "vx_fl_tub", "vx_ob_grain_1"],
	"string": "vx_cd_festoon", "lamp": "vx_ob_lamppost", "tree": ["vx_fl_birch", "vx_cd_tree", "vx_fl_snowpine_v2"], "tub": ["vx_fl_tub", "vx_ob_barrels_0", "vx_ob_potrack_1"]}
const LANES := {"many": 8, "front": ["vx_city_bench", "vx_fl_tub", "vx_ob_barrels_1", "vx_ob_dryrack_1", "vx_ob_potrack_1", "vx_cd_planter", "vx_ob_cordwood_0"],
	"string": "vx_ob_lampstring", "lamp": "vx_ob_lamppost", "tree": ["vx_fl_birch", "vx_fl_snowpine", "vx_fl_ironwood"], "tub": ["vx_fl_pond", "vx_fl_tub", "vx_ob_cordwood_1"]}
const HERE := {"anvil": {"ironworks": WORK, "alehouse": MEALS, "lanes": LANES}, "cinder": {"ashfield": WORK, "feasting": MEALS, "lanes": LANES}, "foundry": {"keels": WORK, "rivets": MEALS, "lanes": LANES}}
const PAVED := {"ironworks": "works", "alehouse": "brick", "ashfield": "brick", "feasting": "tile", "keels": "steel", "rivets": "brick"}

var own := ""

func _init(r):
	super(r)
	own = r.plan.own
	floors = YARDS[own]
	roofs = LIDS[own]
	streets = HERE[own]
	between = "lanes"
	posts = [["vx_md_rust_banner", FIRE], ["vx_ob_lamppost", FIRE], ["vx_fl_snowpine" if own == "foundry" else "vx_fl_ironwood", Color(1.0, 0.75, 0.45)], ["vx_ob_yardlight", Color(1.0, 0.8, 0.5)]]

func ground(x: int, y: int) -> String:
	var h := Vary.cell_hash(x, y, 8)
	if own == "cinder" and Vary.cell_hash(x / 3, y / 3, 9) % 6 == 0:      # it still glows between the houses
		return room.sights.slag(x, y)
	if own == "foundry":
		return "vx_sd_floor_steel" + ("_v2" if h % 6 == 0 else "")
	return "vx_rf_basalt" + ("_v2" if h % 24 == 0 else "")

func _pave(kind: String, x: int, y: int):
	_tile(PAVED.get(kind, {"anvil": "tile", "cinder": "brick", "foundry": "tile"}[own]), x, y)

# ------------------------------------------------------------------ places

## Bar and plate still warm, and the ladle it came in.
func _plates(p: Vector2, half: float, k: int):
	_put("vx_ss_ingots", p + Vector2(-half + 58, -118))
	_put("vx_ss_ingots", p + Vector2(half - 60, -52))
	_put("vx_ss_ladle", p + Vector2(half - 44, -122))
	_put("vx_ob_barrow_%d" % (k % 2), p + Vector2(-half + 34, -40))
	_who("engineer", p + Vector2(-6, -84), PI if k % 2 else 0.0, "work", k)
	_who("dockhand", p + Vector2(-half + 66, -46), 0.0, "work", k + 1)
	_fire(p + Vector2(0, -90))

## The house's boiler: hot water, dry clothes and somebody to talk to.
func _boiler(p: Vector2, half: float, k: int):
	_put("vx_ss_boiler", p + Vector2(-half + 62, -104))
	_put("vx_ob_dryrack_%d" % (k % 2), p + Vector2(half - 38, -118))
	_put("vx_ob_coalsacks", p + Vector2(half - 34, -62))
	_put("vx_city_bench", p + Vector2(10, -24))
	_who("overalls", p + Vector2(-half + 62, -58), -PI * 0.5, "work", k)
	_who("town", p + Vector2(4, -23), PI * 0.5, "sit", k + 1, "sit")
	if k % 2:
		_who("town", p + Vector2(half - 38, -88), -PI * 0.5, "work", k + 2)
	_fire(p + Vector2(-half + 62, -62))

## A fire in half a boiler, and whoever has a tune.
func _hearth(p: Vector2, half: float, k: int):
	var c := p + Vector2(0, -80)
	_put("vx_ss_hearth", c)
	for i in range(5):
		var a := i * TAU / 5.0 + k
		var q := c + Vector2.from_angle(a) * Vector2(66, 50)
		_put("vx_decor_stool", q)
		if i < 3 or (k + i) % 3:
			_who("poncho" if i == 0 else ["dockhand", "town", "engineer", "town", "pilot"][(i + k) % 5], q, (c - q).angle(), ["strum", "clap", "talk", "eat", "clap"][i], k * 5 + i, "sit")
	_put("vx_ob_cordwood_%d" % (k % 2), p + Vector2(-half + 32, -138))
	_put("vx_ob_barrels_0", p + Vector2(half - 28, -136))
	_fire(c + Vector2(0, 14))
	room.glow(c, 150.0, Color(FIRE, 0.3))

## Ribs for a hull, bent this morning.
func _frames(p: Vector2, half: float, k: int):
	_put("vx_ss_frame" + ("_v2" if k % 2 else ""), p + Vector2(0, -108))
	_put("vx_ob_chainheap_%d" % (k % 2), p + Vector2(half - 34, -40))
	_put("vx_int_craft_bench", p + Vector2(-half + 44, -36))
	_who("engineer", p + Vector2(-20, -62), -PI * 0.5, "work", k)
	_who("dockhand", p + Vector2(38, -58), -PI * 0.5, "talk" if k % 2 else "work", k + 1)
	room.lamp(p + Vector2(0, -70))
	room.glow(p + Vector2(0, -90), 110.0, Color(FIRE, 0.3))
