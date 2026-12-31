extends "res://src/stations/tube_yards.gd"
## The ground by the tube of the Vharr Hive: heaps of cells, and between them
## what its broods tend: eggs, sap, shed shells, beds of fungus, warm pools.
## Nobody from outside lives here. The Vharr keep no hours, so it goes on day
## and night. Which is where: the plan's "quarters" (tube_plans.py QUARTERS).

const LAID := {"brood": "flesh", "swap": "hide", "sap": "flesh", "husks": "hide", "caps": "flesh", "fronds": "flesh", "seep": "flesh", "feeder": "hide", "eggs": "flesh", "sprout": "flesh"}
const WAYS := {
	"trade": {"busy": true, "many": 8, "front": ["vx_hh_feeder", "vx_hh_pantry", "vx_hh_frond", "vx_hh_bench", "vx_hh_pillar", "vx_hh_trough"],
		"string": "vx_hh_festoon", "lamp": "vx_fl_lumen", "tree": ["vx_hh_growth", "vx_hh_growth_v2", "vx_fl_spore"], "tub": ["vx_hh_frond", "vx_fl_shroom", "vx_hh_pantry"]},
	"nursery": {"many": 11, "front": ["vx_vh_pod", "vx_hh_frond", "vx_hh_trough", "vx_fl_shroom_v2", "vx_hh_feeder", "vx_fl_tubes"],
		"string": "vx_hh_festoon", "lamp": "vx_fl_lumen", "tree": ["vx_fl_spore", "vx_hh_growth", "vx_fl_shroom"], "tub": ["vx_vh_pod", "vx_fl_tubes", "vx_hh_frond"]},
	"burrow": {"many": 14, "front": ["vx_hh_frond", "vx_fl_shroom", "vx_hh_pillar", "vx_fl_tubes_v2", "vx_hh_bench", "vx_vh_pod"],
		"string": "vx_hh_festoon", "lamp": "vx_fl_lumen", "tree": ["vx_hh_growth_v2", "vx_fl_spore", "vx_hh_growth"], "tub": ["vx_fl_shroom", "vx_hh_frond", "vx_fl_tubes"]}}
const RED := Color(1.0, 0.25, 0.3)
const SAP := Color(1.0, 0.62, 0.25)
const GREEN := Color(0.4, 1.0, 0.6)
const STEP := 11.0               # of theirs, world units (brood_yard.gd)

func _init(r):
	super(r)
	floors = LAID
	streets = WAYS
	between = "burrow"
	posts = [["vx_hh_growth", GREEN], ["vx_fl_lumen", SAP], ["vx_hh_pillar", RED], ["vx_fl_spore", Color(0.5, 0.9, 1.0)]]

## Only what the Swarm grows: the houses with doors and window frames are for
## cities where others live too.
func homes():
	var all := func(low): return Houses.models("hive", low, true).map(func(n): return [n, Houses.reach(n)])
	return Houses.Deal.new(all.call(false), all.call(true), int(room.plan.seed))

## The hive's floors run on in fours (hive_look.gd).
func _skin(kind: String, x: int, y: int) -> String:
	return "vx_hh_%s_%d%d" % [kind, posmod(x, 4), posmod(-y, 4)]

func ground(x: int, y: int) -> String:
	return _skin("hide", x, y)

func _tile(kind: String, x: int, y: int):
	_lay(_skin("street" if kind == "flesh" else "deck", x, y), x, y)

func _pave(_kind: String, x: int, y: int):
	_lay(_skin("street", x, y), x, y)

## job: a worker, a tender, a trader; the streets' own "town" are workers, one
## in two with a load.
func _who(job: String, p: Vector2, face: float, act: String, seed_: int, _legs := ""):
	var k: String = job if job in ["worker", "tender", "trader"] else ("tender" if seed_ % 5 == 0 else "worker")
	folk.append({"who": {"job": k, "seed": posmod(hash([seed_, k]), 100000)}, "p": p, "face": face, "act": act, "legs": ""})

func _person(v, n: Dictionary, p: Vector2, face: float, gone: float, going: bool, _arms: String, turn: float):
	var m: String = "vx_vh_" + str(n.who.job)
	var load_: bool = str(n.who.job) == "worker" and int(n.who.seed) % 2 == 0
	if going:
		m += ("_cw%d" if load_ else "_w%d") % posmod(int(gone / STEP), 4)
	elif load_ and n.has("to"):
		m += "_c"
	v.put(m, p, face + turn * 0.5, 1.0, Color(0, 0, 0, 1), maxf(0.0, 0.5 * sin(room.t * 1.6 + float(n.who.seed % 97))), p.y)

func _warm(p: Vector2, c: Color, r := 100.0):
	room.lamp(p)
	room.glow(p, r, Color(c, 0.3))

# ------------------------------------------------------------------ places

func _brood(p: Vector2, half: float, k: int):
	for i in range(3):
		_put("vx_sm_eggs" + ("_v2" if (i + k) % 2 else ""), p + Vector2((i - 1) * 70, -124 + (i % 2) * 18))
		_warm(p + Vector2((i - 1) * 70, -90), RED, 80.0)
	_put("vx_vh_pod", p + Vector2(-half + 26, -36))
	_put("vx_hh_trough", p + Vector2(half - 50, -36))
	_who("tender", p + Vector2(-34, -66), -PI * 0.5, "work", k)
	_who("tender", p + Vector2(38, -62), -PI * 0.5, "work", k + 1)
	if k % 2:
		_who("worker", p + Vector2(0, -30), PI, "", k + 2)

## Where the broods swap what they carry.
func _swap(p: Vector2, half: float, k: int):
	for i in range(2):
		var q := p + Vector2([-56, 52][i], -122)
		_put("vx_hh_md_stall_%d" % ((k + i) % 3), q, 0.0, room.ZONE_SLOT + (k + i) % 6)
		_who("trader", q + Vector2(0, -20), PI * 0.5, "serve", k + i)
		_who("worker", q + Vector2(-10, 42), -PI * 0.5, "browse", k + i + 4)
		_warm(q + Vector2(0, 36), SAP)
	_put("vx_hh_pantry", p + Vector2(-half + 34, -30))
	_put("vx_hh_table", p + Vector2(36, -34))
	_who("worker", p + Vector2(4, -34), 0.0, "talk", k + 9)

func _sap(p: Vector2, half: float, k: int):
	_put("vx_vh_pool_%d" % (k % 3), p + Vector2(0, -98))
	for s in [-1.0, 1.0]:
		_put("vx_hh_pillar", p + Vector2(s * (half - 20), -132))
	_put("vx_hh_feeder", p + Vector2(half - 28, -44))
	_put("vx_hh_pantry", p + Vector2(-half + 32, -34))
	_who("worker", p + Vector2(-10, -40), -PI * 0.5, "work", k)
	_warm(p + Vector2(0, -80), SAP, 130.0)

## Shed shells, stacked for whoever needs plate.
func _husks(p: Vector2, half: float, k: int):
	for i in range(3):
		_put("vx_hh_md_shells", p + Vector2((i - 1) * 54, -128 + (i % 2) * 16))
	_put("vx_hh_cart", p + Vector2(half - 40, -42), 0.0, room.ZONE_SLOT + k % 6)
	_put("vx_vh_pod_o", p + Vector2(-half + 28, -36))
	_who("worker", p + Vector2(-16, -78), -PI * 0.5, "work", k)
	_who("worker", p + Vector2(20, -60), PI * 0.8, "talk", k + 1)
	room.lamp(p + Vector2(0, -80))

## Beds of fungus.
func _caps(p: Vector2, half: float, k: int):
	for i in range(8):
		_put(["vx_fl_shroom", "vx_fl_shroom_v2", "vx_fl_spore", "vx_fl_tubes"][(i + k) % 4], p + Vector2((i % 4 - 1.5) * half * 0.48 + (i / 4) * 12, -130 + (i / 4) * 56))
	_warm(p + Vector2(0, -90), GREEN, 130.0)
	_who("tender", p + Vector2(8, -36), -PI * 0.5, "work", k)

func _fronds(p: Vector2, half: float, k: int):
	_put("vx_hh_md_garden", p + Vector2(0, -114))
	for s in [-1.0, 1.0]:
		_put("vx_hh_growth" + ("_v2" if k % 2 else ""), p + Vector2(s * (half - 24), -60))
		_put("vx_hh_frond", p + Vector2(s * 34, -28))
	_who("tender", p + Vector2(0, -60), -PI * 0.5, "work", k)
	_warm(p + Vector2(0, -84), GREEN)

## A warm pool among the growths.
func _seep(p: Vector2, half: float, k: int):
	_put("vx_vh_pool_%d" % ((k + 1) % 3), p + Vector2(-6, -86))
	_put("vx_hh_growth", p + Vector2(-half + 24, -128))
	_put("vx_fl_spore", p + Vector2(half - 26, -122))
	_put("vx_fl_shroom", p + Vector2(half - 34, -34))
	_put("vx_hh_bench", p + Vector2(-40, -20))
	_who("worker", p + Vector2(22, -28), -PI * 0.6, "watch", k)
	_warm(p + Vector2(0, -80), RED, 130.0)

## The small ones, three tiles deep.
func _feeder(p: Vector2, half: float, k: int):
	_put("vx_hh_feeder", p + Vector2(-half + 26, -40))
	_put("vx_hh_trough", p + Vector2(18, -44))
	_who("worker", p + Vector2(4, -20), -PI * 0.5, "eat", k)

func _eggs(p: Vector2, half: float, k: int):
	_put("vx_sm_eggs" + ("_v2" if k % 2 else ""), p + Vector2(-half + 42, -40))
	_put("vx_vh_pod_b" if k % 3 else "vx_vh_pod", p + Vector2(half - 24, -40))
	_warm(p + Vector2(-20, -26), RED, 80.0)
	if k % 2:
		_who("tender", p + Vector2(20, -22), PI, "work", k)

func _sprout(p: Vector2, half: float, k: int):
	_put(["vx_hh_growth", "vx_fl_spore", "vx_hh_growth_v2"][k % 3], p + Vector2(-half + 26, -42))
	_put("vx_fl_shroom", p + Vector2(8, -36))
	_put("vx_hh_frond", p + Vector2(half - 22, -30))
	_warm(p + Vector2(0, -36), GREEN, 80.0)
