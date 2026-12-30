extends "res://src/stations/tube_yards.gd"
## The ground by the tube of the Central Free Port: the courts of its merchant
## houses, where every people trades. Round the stops with shops a bazaar (silk,
## spice, rugs), round the two for ships a wharf (bales, crates, the scale house),
## and between them quiet courts with water, palms and dyers. Which is where:
## the plan's "quarters", one a stop (tube_plans.py QUARTERS).

const Oruun := preload("res://src/stations/oruun.gd")
const Thessil := preload("res://src/stations/thessil.gd")

const LAID := {"spice": "tile", "silk": "mosaic", "rugs": "tile", "dyers": "tile", "tea": "mosaic", "pool": "lawn", "orchard": "lawn", "vines": "lawn", "grove": "lawn", "scales": "steel", "bales": "works", "crates": "works", "stall": "tile", "cart": "tile", "stack": "works"}
const TOPS := [
	["/_gilt", []], ["vx_sd_floor_brick", [["vx_rf_tarp", 0.5]]], ["vx_sd_floor_terrazzo", [["vx_rf_garden", 0.3], ["vx_decor_palm", 0.74]]],
	["vx_rf_tar", [["vx_rf_skylight", 0.34], ["vx_rf_dish", 0.8]]], ["/_clan", []], ["vx_sd_floor_stone", [["vx_rf_washing", 0.5]]],
	["vx_sd_floor_mosaic", [["vx_decor_table_round", 0.3], ["vx_fl_tub", 0.72]]], ["/", []], ["vx_rf_metal", [["vx_rf_tower", 0.3], ["vx_rf_solar", 0.74]]],
	["vx_sd_floor_brick", [["vx_ob_dryrack_0", 0.5]]], ["vx_rf_pave", [["vx_rf_coop", 0.28], ["vx_decor_tree_small", 0.72]]]]
const WAYS := {
	"bazaar": {"busy": true, "many": 7, "front": ["vx_fl_tub", "vx_ob_potrack_0", "vx_decor_flowers", "vx_city_bench", "vx_decor_palm", "vx_cd_sign_cup", "vx_cd_planter", "vx_ob_grain_1", "vx_cd_sign_bowl"],
		"string": "vx_cd_festoon", "lamp": "vx_ob_lamppost", "tree": ["vx_decor_palm", "vx_ob_datepalm_0", "vx_cd_tree"], "tub": ["vx_cd_planter", "vx_fl_tub", "vx_ob_potrack_1"]},
	"wharf": {"many": 12, "front": ["vx_ob_boxstack_1", "vx_cd_trolley", "vx_ob_barrels_1", "vx_ob_woolbale_1", "vx_cargo_pod_1", "vx_ob_barrow_1", "vx_ob_ropecoil_0"],
		"string": "vx_ob_lampstring", "lamp": "vx_ob_yardlight", "tree": ["vx_ob_boxstack_0", "vx_ob_barrels_0", "vx_ob_datepalm_1"], "tub": ["vx_ob_ropecoil_1", "vx_cargo_pod_2", "vx_ob_barrow_0"]},
	"court": {"many": 10, "front": ["vx_fl_tub", "vx_decor_palm", "vx_city_bench", "vx_ob_potrack_1", "vx_decor_bloom", "vx_cd_planter", "vx_decor_flowers"],
		"string": "vx_int_dp_festoon", "lamp": "vx_ob_lamppost", "tree": ["vx_ob_datepalm_0", "vx_ob_datepalm_1", "vx_fl_acacia"], "tub": ["vx_fl_pond", "vx_fl_tub", "vx_ob_potrack_0"]}}
## How many of those who pass are Oruun or Thessil, of a hundred each.
const ORUUN := 16
const THESSIL := 12

func _init(r):
	super(r)
	floors = LAID
	roofs = TOPS
	streets = WAYS

func look(x: float, y: float) -> String:
	for i in range(room.plan.areas.size()):
		var a: Array = room.plan.areas[i]
		if Rect2(a[0], a[1], a[2], a[3]).grow(MARKET).has_point(Vector2(x, y)):
			return room.plan.quarters[i]
	return "court"

## Dark stone with a gilt line, the merchant houses' own.
func ground(x: int, y: int) -> String:
	return "vx_sd_floor_terrazzo" + ("_v2" if posmod(x * 7 + y * 5, 3) == 0 else "")

func _tile(kind: String, x: int, y: int):
	if kind == "lawn":
		_lay("vx_sm_lawn" + ["", "", "_v2", "_v3"][Vary.cell_hash(x, y, 7) % 4], x, y)
	else:
		super(kind, x, y)

func _pave(kind: String, x: int, y: int):
	_tile({"bazaar": "brick", "wharf": "steel", "court": "tile"}[kind], x, y)

func _who(job: String, p: Vector2, face: float, act: String, seed_: int, legs := ""):
	super(job, p, face, act, seed_, legs)
	var k := posmod(hash([seed_, job, "folk"]), 100)
	if job != "town" or k >= ORUUN + THESSIL:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_, "from"])
	var they = Oruun if k < ORUUN else Thessil
	folk[-1]["who"] = they.passer(rng, range(room.ZONE_SLOT, room.ZONE_SLOT + 6))

func _person(v, n: Dictionary, p: Vector2, face: float, gone: float, going: bool, arms: String, turn: float):
	if n.who.has("tone") or n.who.has("role"):
		Oruun.put(v, n.who, Oruun.pose(gone, going, n.legs == "sit"), p, face, 0.0, p.y, Folk.DROP, arms, turn)
	else:
		super(v, n, p, face, gone, going, arms, turn)

## Something flat on the ground, under everybody's feet.
func _rug(nm: String, p: Vector2, slot := -1):
	room.add_prop(nm, p, room.HALL_SLOT if slot < 0 else slot, 0.0, Vector2.ZERO, 0.5, -9600.0 + p.y)

# ------------------------------------------------------------------ places

## Three stalls round their customers, and sacks of what they sell.
func _spice(p: Vector2, half: float, k: int):
	for i in range(3):
		var q := p + Vector2([-68, 0, 68][i], [-104, -132, -104][i])
		_put("vx_ob_stall_%d" % ((k + i * 2) % 5), q)
		_who("vendor", q + Vector2(8, -16), PI * 0.5, "serve", k + i)
		if (k + i) % 4:
			_who("town", q + Vector2(-8, 28), -PI * 0.5, ["browse", "queue", "talk"][i], k + i * 7 + 3)
	_put("vx_ob_grain_%d" % (k % 3), p + Vector2(-half + 24, -34))
	_put("vx_ob_grain_%d" % ((k + 1) % 3), p + Vector2(half - 26, -40))
	_put("vx_ob_lampstring", p + Vector2(0, -70))
	_who("town", p + Vector2(12, -30), PI, "talk", k + 41)
	_who("town", p + Vector2(-12, -29), 0.0, "talk", k + 43)

## Cloth by the bolt, on rails and hung over the court.
func _silk(p: Vector2, half: float, k: int):
	for i in range(3):
		_put("vx_ob_clothline_%d" % ((k + i) % 3), p + Vector2((i - 1) * 62, -142))
	_put("vx_sh_clothes_rail", p + Vector2(-50, -96), 0.0, room.ZONE_SLOT + k % 6)
	_put("vx_sh_clothes_rail", p + Vector2(2, -100), 0.0, room.ZONE_SLOT + (k + 3) % 6)
	_put("vx_sh_fold_table", p + Vector2(54, -84))
	_put("vx_ob_woolbale_0", p + Vector2(half - 28, -30))
	_rug("vx_dr_weave", p + Vector2(-20, -52), room.ZONE_SLOT + (k + 1) % 6)
	_who("clerk", p + Vector2(54, -104), PI * 0.5, "serve", k)
	_who("town", p + Vector2(50, -58), -PI * 0.5, "browse", k + 1)
	_who("town", p + Vector2(-46, -72), -PI * 0.5, "browse", k + 2)
	if k % 2:
		_who("town", p + Vector2(-16, -44), PI * 0.3, "talk", k + 3)

## A dealer's carpets laid out to look at.
func _rugs(p: Vector2, half: float, k: int):
	for i in range(4):
		_rug("vx_dr_weave" if (i + k) % 3 else "vx_decor_rug", p + Vector2([-46, 44, -40, 46][i], [-122, -112, -46, -40][i]), room.ZONE_SLOT + (k + i) % 6)
	_put("vx_ob_hankrack_%d" % (k % 2), p + Vector2(0, -150))
	_put("vx_decor_palm", p + Vector2(half - 10, -152))
	_who("vendor", p + Vector2(0, -84), PI * 0.5, "talk", k)
	_who("town", p + Vector2(-34, -78), 0.0, "browse", k + 5)
	if k % 3:
		_who("town", p + Vector2(34, -76), PI, "watch", k + 9)

## Vats of colour, and what came out of them hung to dry.
func _dyers(p: Vector2, half: float, k: int):
	_put("vx_ob_hankrack_0", p + Vector2(-54, -146))
	_put("vx_ob_hankrack_1", p + Vector2(50, -146))
	for i in range(4):
		_put("vx_ob_dyevat_%d" % ((k + i) % 6), p + Vector2([-72, -22, 28, 76][i], [-88, -96, -86, -94][i]))
	_put("vx_ob_clothline_%d" % (k % 3), p + Vector2(-30, -36))
	_put("vx_ob_woolbale_1", p + Vector2(half - 28, -28))
	_who("overalls", p + Vector2(2, -66), -PI * 0.5, "work", k)
	_who("dockhand", p + Vector2(52, -58), -PI * 0.6, "work", k + 1)

## Tables between the palms, and somebody at the kettle.
func _tea(p: Vector2, half: float, k: int):
	_put("vx_cd_stall", p + Vector2(-half + 44, -116))
	_who("barkeep", p + Vector2(-half + 88, -108), PI * 0.5, "serve", k)
	_put("vx_ob_datepalm_%d" % (k % 2), p + Vector2(half - 22, -136))
	_put("vx_ob_lampstring", p + Vector2(10, -84))
	for i in range(3):
		var q := p + Vector2([-62, 4, 66][i], [-34, -54, -30][i])
		_rug("vx_decor_rug", q + Vector2(0, 3), room.ZONE_SLOT + (k + i) % 6)
		_put("vx_decor_table_round", q)
		for s in [-1.0, 1.0]:
			_put("vx_decor_stool", q + Vector2(s * 16.0, 0))
			if (k + i * 2 + int(s)) % 4 != 0:
				_who("town", q + Vector2(s * 15.0, 0.5), 0.0 if s < 0.0 else PI, "eat", k + i * 5 + int(s) * 3, "sit")

## Fruit trees in rows, hedged from the street.
func _orchard(p: Vector2, half: float, k: int):
	for i in range(6):
		_put(["vx_decor_tree_small", "vx_ob_datepalm_0", "vx_decor_tree_small", "vx_fl_birch", "vx_decor_tree_big", "vx_decor_tree_small"][(i + k) % 6], p + Vector2((i % 3 - 1) * 70 + (i / 3) * 14, -128 + (i / 3) * 62))
	for s in [-1.0, 1.0]:
		_put("vx_fl_hedge", p + Vector2(s * (half - 30), -10))
	_put("vx_city_bench", p + Vector2(2, -30))
	_who("town", p + Vector2(-4, -29), PI * 0.5, "sit", k, "sit")
	_who("overalls", p + Vector2(44, -92), PI, "work", k + 1)
	if k % 2:
		_who("kid", p + Vector2(-46, -44), 0.0, "talk", k)

## Vines on their wires and whoever ties them up.
func _vines(p: Vector2, half: float, k: int):
	for i in range(4):
		_put("vx_ob_vinerow_%d" % ((k + i) % 3), p + Vector2(-half * 0.36, -138 + i * 36))
		_put("vx_decor_flowers" if i % 2 else "vx_ob_vinerow_%d" % ((k + i + 1) % 3), p + Vector2(half * 0.5, -138 + i * 36))
	_put("vx_ob_barrow_0", p + Vector2(half - 28, -14))
	_who("overalls", p + Vector2(10, -84), PI, "work", k)

## A bit of green with a seat in it.
func _grove(p: Vector2, half: float, k: int):
	_put(["vx_decor_tree_small", "vx_fl_birch", "vx_cd_tree"][k % 3], p + Vector2(-half + 24, -42))
	_put("vx_decor_flowers", p + Vector2(half - 28, -48))
	_put("vx_city_bench", p + Vector2(14, -20))
	if k % 3:
		_who("town", p + Vector2(8, -19), PI * 0.5, "sit", k, "sit")

## Water, and palms to sit under.
func _pool(p: Vector2, half: float, k: int):
	_put("vx_sm_pond", p + Vector2(0, -82))
	for i in range(3):
		_put("vx_ob_datepalm_%d" % ((k + i) % 2), p + Vector2([-half + 18, half - 20, -half + 26][i], [-130, -124, -40][i]))
	_put("vx_city_bench", p + Vector2(34, -20))
	_who("town", p + Vector2(28, -19), PI * 0.5, "sit", k, "sit")
	if k % 3:
		_who("town", p + Vector2(42, -19), PI * 0.5, "sit", k + 1, "sit")
	_who("town", p + Vector2(-34, -30), -PI * 0.4, "watch", k + 2)
	_who("kid", p + Vector2(74, -70), PI, "talk", k)

## Where every load is weighed before anybody argues about it.
func _scales(p: Vector2, half: float, k: int):
	_put("vx_ob_scalehouse", p + Vector2(-26, -112))
	_put("vx_ob_boxstack_%d" % (k % 4), p + Vector2(half - 34, -128))
	_put("vx_ob_barrow_%d" % (k % 2), p + Vector2(-half + 34, -34))
	_put("vx_ob_grain_%d" % (k % 3), p + Vector2(half - 30, -36))
	_who("clerk", p + Vector2(34, -66), PI, "queue", k)
	_who("dockhand", p + Vector2(4, -62), 0.0, "talk", k + 1)
	_who("town", p + Vector2(20, -34), -PI * 0.5, "watch", k + 2)

## Wool and grain in off the haulers.
func _bales(p: Vector2, half: float, k: int):
	_put("vx_ob_woolbale_0", p + Vector2(-half + 36, -128))
	_put("vx_ob_woolbale_1", p + Vector2(-half + 84, -134))
	_put("vx_ob_grain_%d" % (k % 3), p + Vector2(40, -126))
	_put("vx_ob_grain_%d" % ((k + 1) % 3), p + Vector2(half - 22, -104))
	_put("vx_cd_trolley", p + Vector2(-half + 34, -46))
	_put("vx_ob_barrels_%d" % (k % 2), p + Vector2(half - 34, -40))
	_who("dockhand", p + Vector2(-30, -84), -PI * 0.7, "work", k)
	_who("dockhand", p + Vector2(20, -70), PI, "talk", k + 1)
	if k % 2:
		_who("town", p + Vector2(-6, -66), 0.0, "browse", k + 2)

## The small ones, three tiles deep: somebody selling from a cart,
func _cart(p: Vector2, half: float, k: int):
	_put("vx_city_foodcart", p + Vector2(-10, -46), 0.0, room.ZONE_SLOT + k % 6)
	_put("vx_ob_potrack_%d" % (k % 2), p + Vector2(half - 20, -36))
	_who("vendor", p + Vector2(22, -40), PI * 0.5, "serve", k)
	_who("town", p + Vector2(-12, -16), -PI * 0.5, "queue", k + 1)

## and goods nobody has fetched yet.
func _stack(p: Vector2, half: float, k: int):
	_put("vx_ob_boxstack_%d" % (k % 4), p + Vector2(-half + 34, -38))
	_put(["vx_ob_barrels_0", "vx_ob_woolbale_0", "vx_ob_grain_1"][k % 3], p + Vector2(half - 30, -34))
	_who("dockhand", p + Vector2(4, -26), [0.0, PI][k % 2], "work" if k % 3 else "talk", k)

## Crates under a small crane.
func _crates(p: Vector2, half: float, k: int):
	_put("vx_ob_freightcrane_%d" % (2 + k % 2), p + Vector2(-half + 26, -120))
	_put("vx_ob_boxstack_%d" % (k % 4), p + Vector2(24, -134))
	_put("vx_ob_boxstack_%d" % ((k + 1) % 4), p + Vector2(half - 36, -96))
	for i in range(3):
		_put("vx_cargo_pod_%d" % (1 + (k + i) % 3), p + Vector2(-46 + i * 22, -52 - (i % 2) * 16))
	_put("vx_ob_ropecoil_%d" % (k % 2), p + Vector2(half - 26, -28))
	_who("engineer", p + Vector2(-34, -100), PI * 0.8, "work", k)
	_who("dockhand", p + Vector2(38, -60), -PI * 0.5, "talk", k + 1)
	_who("dockhand", p + Vector2(58, -44), PI, "talk", k + 2)
