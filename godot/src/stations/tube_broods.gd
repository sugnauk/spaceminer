extends "res://src/stations/tube_burrows.gd"
## The ground by the tube of the Vharr's working stations (the Hive's own is
## tube_burrows.gd): Keth draws resin, Silith grows glass, Vharr Gate looks at
## what comes in. Which is where: tube_plans.py QUARTERS; what is each one's own
## goes by the plan's "own".

const LAIDS := {
	"keth": {"taps": "hide", "husks": "hide", "sap": "flesh", "feeder": "hide", "brood": "flesh", "eggs": "flesh", "caps": "flesh", "fronds": "flesh", "seep": "flesh", "sprout": "flesh"},
	"silith": {"shards": "flesh", "swap": "hide", "feeder": "hide", "husks": "hide", "brood": "flesh", "sap": "flesh", "eggs": "flesh", "caps": "flesh", "fronds": "flesh", "seep": "flesh", "sprout": "flesh"},
	"vharr_gate": {"inspect": "hide", "swap": "hide", "feeder": "hide", "sap": "flesh", "eggs": "flesh", "brood": "flesh", "husks": "hide", "caps": "flesh", "fronds": "flesh", "seep": "flesh", "sprout": "flesh"}}
const NAMES := {"keth": ["tapping", "broodward"], "silith": ["glasswalk", "horns"], "vharr_gate": ["customs", "sapclaw"]}
## What only this one puts out in its busy streets and beside the rails.
const OWN := {"keth": ["vx_ss_resinbrick", "vx_hh_feeder", "vx_hh_pantry"], "silith": ["vx_ss_glass_v3", "vx_fl_tubes", "vx_hh_frond"], "vharr_gate": ["vx_hh_md_banner", "vx_ob_boxstack_1", "vx_hh_cart"]}
const LIGHT := {"keth": SAP, "silith": Color(0.75, 0.45, 1.0), "vharr_gate": RED}

var own := ""

func _init(r):
	super(r)
	own = r.plan.own
	floors = LAIDS[own]
	between = "warren"
	var mine: Array = OWN[own]
	var busy: Dictionary = WAYS.trade.duplicate()
	busy.front = mine + ["vx_hh_bench", "vx_hh_pillar", "vx_hh_trough"]
	busy.tub = [mine[0], "vx_fl_shroom", mine[1]]
	var calm: Dictionary = WAYS.nursery.duplicate()
	calm.front = ["vx_vh_pod", mine[0], "vx_hh_frond", "vx_fl_shroom_v2", "vx_hh_trough", "vx_fl_tubes"]
	streets = {NAMES[own][0]: busy, NAMES[own][1]: calm, "warren": WAYS.burrow}
	posts = [[mine[0], LIGHT[own]], ["vx_fl_lumen", SAP], ["vx_hh_growth", GREEN], ["vx_hh_pillar", LIGHT[own]]]

func ground(x: int, y: int) -> String:
	return _skin("hide" if own == "keth" else "deck", x, y)

## A sac of their own, tapped for the whole row of cells.
func _taps(p: Vector2, half: float, k: int):
	_put("vx_ss_resin", p + Vector2(-half + 66, -96))
	_put("vx_ss_resinbrick", p + Vector2(half - 40, -118))
	_put("vx_ss_resinbrick", p + Vector2(half - 52, -46))
	_who("worker", p + Vector2(-half + 88, -36), -PI * 0.6, "work", k)
	_who("tender", p + Vector2(half - 46, -78), -PI * 0.5, "work", k + 1)
	if k % 2:
		_who("worker", p + Vector2(0, -20), 0.0, "talk", k + 2)
	_warm(p + Vector2(-half + 66, -60), SAP, 140.0)

## A bed of young glass, and somebody who listens to it.
func _shards(p: Vector2, half: float, k: int):
	for i in range(3):
		var q := p + Vector2((i - 1) * half * 0.66, -118 + (i % 2) * 34)
		_put("vx_ss_glass" + ["_v2", "_v3", "_v3"][(i + k) % 3], q)
		_warm(q + Vector2(0, 20), [LIGHT.silith, Color(1.0, 0.5, 0.75), Color(0.4, 0.9, 1.0)][(i + k) % 3], 90.0)
	_put("vx_hh_bench", p + Vector2(-30, -26))
	_who("tender", p + Vector2(8, -58), -PI * 0.5, "watch", k)
	_who("worker", p + Vector2(half - 40, -40), PI, "work", k + 1)

## What the strangers brought, opened, smelt and closed again.
func _inspect(p: Vector2, half: float, k: int):
	_put("vx_ob_boxstack_%d" % (k % 4), p + Vector2(-half + 40, -118))
	_put("vx_hh_md_table", p + Vector2(10, -84))
	_put("vx_ob_barrels_1", p + Vector2(half - 36, -124))
	_put("vx_cd_trolley", p + Vector2(half - 40, -40))
	_put("vx_hh_eye_screen", p + Vector2(20, -140))
	_who("trader", p + Vector2(-18, -52), -PI * 0.4, "work", k)
	_who("worker", p + Vector2(40, -54), -PI * 0.6, "browse", k + 1)
	_who("worker", p + Vector2(-half + 60, -64), PI, "work", k + 2)
	_warm(p + Vector2(10, -70), RED, 110.0)
