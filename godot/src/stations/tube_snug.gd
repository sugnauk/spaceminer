extends "res://src/stations/tube_hold.gd"
## The streets by the tube of Glacier, where they cut ice all day and want to be
## warm after it: broth, wool, fish off the racks, tubs that steam. Which is
## where: the plan's "quarters" (tube_plans.py QUARTERS).

const ICE_LAID := {"broth": "brick", "wool": "brick", "fish": "tile", "cuts": "steel", "steam": "tile", "firs": "lawn", "hothouse": "lawn", "beds": "lawn", "trader": "brick", "roast": "brick", "blocks": "steel", "grove": "lawn"}
const ICE_TOPS := [
	["/_white", []], ["vx_sd_floor_brick", [["vx_rf_tarp", 0.5]]], ["vx_rf_tar", [["vx_rf_skylight", 0.32], ["vx_rf_dish", 0.8]]], ["/", []],
	["vx_rf_metal", [["vx_rf_washing", 0.5]]], ["/_gilt", []], ["vx_rf_pave", [["vx_rf_garden", 0.3], ["vx_ob_cordwood_0", 0.74]]], ["vx_rf_metal", [["vx_rf_tower", 0.3], ["vx_rf_solar", 0.74]]]]
const ICE_WAYS := {
	"shelf": {"many": 12, "front": ["vx_ss_iceblock", "vx_cd_trolley", "vx_ob_barrels_1", "vx_dw_sled", "vx_ob_ropecoil_0", "vx_ob_boxstack_1", "vx_ob_cordwood_0"],
		"string": "vx_ob_lampstring", "lamp": "vx_ob_yardlight", "tree": ["vx_fl_snowpine", "vx_fl_snowpine_v2", "vx_ob_barrels_0"], "tub": ["vx_ob_cordwood_1", "vx_ob_ropecoil_1", "vx_fl_shards"]},
	"thaw": {"busy": true, "many": 6, "front": ["vx_cd_sign_bowl", "vx_cd_steamer", "vx_city_bench", "vx_ob_cordwood_1", "vx_cd_sign_cup", "vx_ob_barrels_0", "vx_fl_tub", "vx_dw_stove"],
		"string": "vx_cd_festoon", "lamp": "vx_ob_lamppost", "tree": ["vx_fl_snowpine", "vx_fl_birch", "vx_fl_snowpine_v2"], "tub": ["vx_fl_tub", "vx_ob_potrack_1", "vx_ob_cordwood_0"]},
	"cabins": {"many": 9, "front": ["vx_ob_cordwood_0", "vx_city_bench", "vx_ob_cordwood_1", "vx_fl_tub", "vx_dw_sled", "vx_ob_potrack_0", "vx_ob_barrels_1"],
		"string": "vx_ob_lampstring", "lamp": "vx_ob_lamppost", "tree": ["vx_fl_snowpine", "vx_fl_birch", "vx_fl_snowpine_v2"], "tub": ["vx_fl_shards", "vx_fl_tub", "vx_ob_cordwood_1"]}}
const WRAPPED := ["puffer", "coat", "flannel", "puffer", "poncho"]

func _init(r):
	super(r)
	floors = ICE_LAID
	roofs = ICE_TOPS
	streets = ICE_WAYS
	between = "cabins"
	posts = [["vx_fl_snowpine", Color(1.0, 0.8, 0.5)], ["vx_ob_lamppost", FIRE], ["vx_fl_snowpine_v2", Color(1.0, 0.8, 0.5)], ["vx_ob_yardlight", Color(1.0, 0.85, 0.6)]]

func ground(x: int, y: int) -> String:
	return "vx_rf_pave" + ("_v2" if Vary.cell_hash(x, y, 8) % 14 == 0 else "")

func _pave(kind: String, x: int, y: int):
	_tile({"shelf": "steel", "thaw": "brick", "cabins": "tile"}[kind], x, y)

func _who(job: String, p: Vector2, face: float, act: String, seed_: int, legs := ""):
	super(WRAPPED[posmod(seed_, WRAPPED.size())] if job == "town" else job, p, face, act, seed_, legs)

# ------------------------------------------------------------------ places

## A pot that is never empty, and benches round the stove.
func _broth(p: Vector2, half: float, k: int):
	_put("vx_cd_stall", p + Vector2(-half + 44, -124))
	_put("vx_dw_stove", p + Vector2(28, -126))
	_put("vx_ob_cordwood_0", p + Vector2(half - 32, -128))
	_who("chef", p + Vector2(-half + 88, -112), PI * 0.5, "serve", k)
	for i in range(2):
		var q := p + Vector2([-50, 50][i], -52)
		_put("vx_decor_table_long", q)
		for e in range(4):
			var s := Vector2([-20, 20][e % 2], -17 if e < 2 else 17)
			_put("vx_decor_stool", q + s)
			if (k + i * 3 + e) % 4:
				_who("town" if e % 2 else "dockhand", q + s, PI * 0.5 if e < 2 else -PI * 0.5, "eat", k + i * 9 + e, "sit")
	_fire(p + Vector2(20, -92))

func _wool(p: Vector2, half: float, k: int):
	_put("vx_ob_hankrack_0", p + Vector2(-46, -146))
	_put("vx_ob_clothline_%d" % (k % 3), p + Vector2(34, -140))
	_put("vx_ob_woolbale_0", p + Vector2(-half + 38, -98))
	_put("vx_ob_woolbale_1", p + Vector2(-half + 40, -58))
	_put("vx_sh_fold_table", p + Vector2(22, -92), 0.0, room.ZONE_SLOT + k % 6)
	_put("vx_sh_clothes_rail", p + Vector2(half - 34, -52), 0.0, room.ZONE_SLOT + (k + 2) % 6)
	_who("vendor", p + Vector2(24, -112), PI * 0.5, "serve", k)
	_who("town", p + Vector2(20, -66), -PI * 0.5, "browse", k + 1)
	_who("town", p + Vector2(-6, -34), 0.0, "talk", k + 2)
	_fire(p + Vector2(0, -70))

## What they pull up from under the ice of the moon below.
func _fish(p: Vector2, half: float, k: int):
	_put("vx_ob_fishrack_0", p + Vector2(-40, -138))
	_put("vx_ob_fishrack_1", p + Vector2(44, -142))
	_put("vx_ob_stall_%d" % (k % 5), p + Vector2(-20, -82))
	_put("vx_ob_barrels_0", p + Vector2(half - 28, -86))
	_put("vx_ss_iceblock_v2", p + Vector2(half - 46, -34))
	_who("vendor", p + Vector2(-12, -98), PI * 0.5, "serve", k)
	_who("town", p + Vector2(-26, -48), -PI * 0.5, "queue", k + 1)
	_who("town", p + Vector2(-46, -38), -PI * 0.4, "talk", k + 2)
	room.lamp(p + Vector2(0, -70))

func _cuts(p: Vector2, half: float, k: int):
	_put("vx_ss_iceblock", p + Vector2(-half + 50, -128))
	_put("vx_ss_iceblock_v2", p + Vector2(half - 50, -120))
	_put("vx_dw_sled", p + Vector2(-26, -52))
	_put("vx_ob_freightcrane_%d" % (2 + k % 2), p + Vector2(half - 24, -56))
	_put("vx_ob_ropecoil_0", p + Vector2(-half + 24, -40))
	_who("dockhand", p + Vector2(0, -92), 0.0, "work", k)
	_who("engineer", p + Vector2(24, -50), PI, "work", k + 1)
	_who("dockhand", p + Vector2(-66, -74), 0.0, "talk", k + 2)
	room.lamp(p + Vector2(0, -80))

## A hot tub in the open, which is the whole point of the place.
func _steam(p: Vector2, half: float, k: int):
	_put("vx_ss_hottub", p + Vector2(-46, -106))
	_put("vx_ss_hottub", p + Vector2(50, -82))
	for i in range(3):
		_put(["vx_fl_snowpine", "vx_fl_snowpine_v2"][(i + k) % 2], p + Vector2([-half + 16, 4, half - 16][i], [-40, -150, -146][i]))
	_put("vx_city_bench", p + Vector2(-30, -22))
	_put("vx_ob_cordwood_0", p + Vector2(half - 34, -20))
	_who("town", p + Vector2(-36, -21), PI * 0.5, "sit", k, "sit")
	_who("town", p + Vector2(4, -44), 0.0, "talk", k + 1)
	steam.append(p + Vector2(-46, -110))
	steam.append(p + Vector2(50, -86))
	_fire(p + Vector2(0, -60))

func _firs(p: Vector2, half: float, k: int):
	_pines(p, half, k)

func _hothouse(p: Vector2, half: float, k: int):
	_put("vx_ob_hothouse_0", p + Vector2(-46, -118))
	_put("vx_ob_hothouse_1", p + Vector2(56, -118))
	for x in [-0.5, 0.5]:
		_put("vx_int_dp_trough", p + Vector2(x * half * 0.95, -52))
	_put("vx_ob_barrow_0", p + Vector2(half - 34, -18))
	_who("overalls", p + Vector2(4, -74), -PI * 0.5, "work", k)
	room.glow(p + Vector2(0, -100), 120.0, Color(1.0, 0.75, 0.45, 0.3))
	room.lamp(p + Vector2(0, -76))

func _blocks(p: Vector2, half: float, k: int):
	_put("vx_ss_iceblock" + ("_v2" if k % 2 else ""), p + Vector2(-half + 46, -40))
	_put("vx_dw_sled", p + Vector2(half - 44, -30))
	_who("dockhand", p + Vector2(8, -48), PI, "work", k)

# ------------------------------------------------------------------- drawing

var steam: Array = []

func draw(v):
	super(v)
	for q: Vector2 in steam:
		if room.visible_at(q, 60.0):
			for i in range(3):
				var u := fmod(room.t * 0.22 + i / 3.0 + q.x * 0.01, 1.0)
				v.put("vx_wo_quench_puff", q + Vector2(sin(room.t * 0.6 + i * 2.0) * 6.0 + (i - 1) * 9.0, 0), i * 2.0, (0.25 + 0.5 * u) * (1.0 - u * u), Color(0, 0, 0, 1), 22.0 + u * 44.0, q.y + 8.0)
