extends RefCounted
## Environmental regions (galaxy redesign 3.1): one module answers "what
## environment is here". Reached as g.regions.
##
## Shapes come from content.json ATLAS.regions (tools/content_atlas.py
## REGIONS: soft blobs [x, y, r] in percent of the 16:10 atlas frame, the
## same blobs the map tints). Which systems sit in a region comes from each
## atlas system's `region` key; a system's planets share it. The modifier set
## per region is MODS below (like routes.gd CLASS, balance lives in code
## until task 3.2 tunes it in play).
##
## Lookups:
##   of_system(si)    modifier set for a system, O(1) (cached array)
##   of_planet(wi)    the same through db.system_of
##   here()           the planet you are at (S.current)
##   at_atlas(p)      any point on the atlas map (percent coordinates), O(1)
##                    through a coarse grid built once from the blobs
##
## A modifier set is a Dictionary with every key in NEUTRAL: multipliers are
## 1.0 and additive keys 0.0 outside a region. flight/region_fx.gd (g.rfx,
## task 3.2) applies them to flight, scanning, combat and fuel, with the HUD
## warning first (every effect is visible before it hurts and has a counter,
## GALAXY_DESIGN.md 3.4).

## Keys every modifier set carries.
##   scan     scanner range multiplier (explore ping, contacts)
##   detect   how far others detect you (customs scans, pirates, police)
##   fuel     drive and thruster fuel multiplier
##   speed    top speed multiplier
##   wear     hull wear per minute in flight, as a fraction of max hull,
##            scaled by hull size in 3.2 (big hulls grind, small ones hide)
##   hazard   0..1 general danger for warnings, sim risk and pay
##   rocks    rock density multiplier for belts
##   rescue   false where no rescue tug comes (Eastern Gulf)
##   shear    gravity shear: sideways drift in flight, 0..1 (The Maelstrom)
const NEUTRAL := {"scan": 1.0, "detect": 1.0, "fuel": 1.0, "speed": 1.0, "wear": 0.0, "hazard": 0.0, "rocks": 1.0, "rescue": true, "shear": 0.0}

## Per region: the keys that differ from NEUTRAL, a HUD warning and the
## counter the player can use (GALAXY_DESIGN.md 3.4).
const MODS := {
	"crucible": {"mods": {"speed": 0.85, "wear": 0.004, "hazard": 0.4, "rocks": 1.8},
		"warn": "Dense rock field: big hulls slow and grind", "counter": "Fly a small hull or fit hull shielding"},
	"veil": {"mods": {"scan": 0.5, "detect": 0.5, "hazard": 0.5},
		"warn": "Sensor fog: scanners and customs half blind", "counter": "Fit a sensor booster; the fog hides you too"},
	"gulf": {"mods": {"fuel": 1.5, "hazard": 0.6, "rescue": false},
		"warn": "Deep void: no fuel and no rescue", "counter": "Carry spare drive fuel and a long-range drive"},
	"narrows": {"mods": {"detect": 1.4, "hazard": 0.2},
		"warn": "Patrolled chokepoint: customs and tolls", "counter": "Fly clean or in a low-signature hull, or take the Graveyard bypass"},
	"north_bank": {"mods": {"scan": 0.7, "speed": 0.8, "wear": 0.002, "hazard": 0.3},
		"warn": "Dust bank: slow going, short scans", "counter": "Fit hull shielding and keep to charted routes"},
	"south_bank": {"mods": {"scan": 0.7, "speed": 0.8, "wear": 0.003, "hazard": 0.35},
		"warn": "Dust bank: abrasive dust wears the hull", "counter": "Fit hull shielding and keep to charted routes"},
	"graveyard": {"mods": {"scan": 0.8, "wear": 0.001, "hazard": 0.45},
		"warn": "Wreck field: debris and live ordnance", "counter": "Slow down; salvagers fit sensor boosters"},
	"maelstrom": {"mods": {"speed": 0.9, "fuel": 1.25, "wear": 0.003, "hazard": 0.7, "shear": 1.0},
		"warn": "Gravity shear: drives drift and hulls strain", "counter": "Fit a gravity stabiliser"},
}

## What you find in each region (galaxy redesign 3.3), so a region is
## recognisable by its finds. Everything reuses existing kinds:
##   finds    one line for the map's system panel
##   pois     discoveries.gd point-of-interest kinds and weights; the
##            region-only kinds (warwreck, deposit, hideout, rift) appear
##            nowhere else
##   signals  extra explore.gd scanner signal kinds mixed into the draw
##   extra    extra scanner signals per planet
##   grade    plots.gd grade shift towards A (Crucible rich plots)
##   cindrite plots.gd added cindrite chance
##   sig_mult scanner data multiplier for signals resolved in the region
##   box      salvage.gd black-box chance multiplier for stripped hulks
const CONTENT := {
	"graveyard": {"finds": "War wrecks, deep-space derelicts and black boxes",
		"pois": {"warwreck": 3, "derelict": 2}, "signals": ["derelict", "derelict", "probe"], "extra": 2, "box": 1.75},
	"crucible": {"finds": "Rich ore deposits, grade A plots and cindrite",
		"pois": {"deposit": 3, "vein": 2}, "signals": ["field", "field"], "extra": 1, "grade": 3, "cindrite": 0.15},
	"veil": {"finds": "Smuggler hideouts and hidden caches",
		"pois": {"hideout": 3, "cache": 2}, "signals": ["probe", "derelict"], "extra": 1},
	"gulf": {"finds": "Void anomalies worth rich scanner data",
		"pois": {"rift": 2, "derelict": 1}, "signals": ["anomaly", "anomaly", "anomaly"], "extra": 2, "sig_mult": 1.5},
	"maelstrom": {"finds": "Storm anomalies and wrecks the shear tore apart",
		"pois": {"rift": 1, "derelict": 1}, "signals": ["anomaly", "anomaly", "derelict"], "extra": 1, "sig_mult": 1.25},
	"north_bank": {"finds": "Ore veins under the dust", "pois": {"vein": 1}},
	"south_bank": {"finds": "Ore veins under the dust", "pois": {"vein": 1}},
	"narrows": {"finds": "Patrol traffic, little else"},
}

## Coarse grid over the atlas frame (percent coordinates).
const GRID_W := 40
const GRID_H := 25

var g
var _src = null
var _sys: Array = []        # system index -> region key ("" outside)
var _grid := PackedInt32Array()  # cell -> index into _keys, -1 outside
var _keys: Array = []
var _names := {}
var _sets := {}             # region key -> full modifier set ("" = NEUTRAL)

func _init(game):
	g = game

# ----------------------------------------------------------------- index

func _atlas_regions() -> Array:
	if g.db.data.has("ATLAS") and g.db.is_atlas():
		return g.db.data.ATLAS.get("regions", [])
	return []

func _index():
	if is_same(_src, g.db.systems) and _sys.size() == g.db.systems.size():
		return
	_src = g.db.systems
	_keys = []
	_names = {}
	_sets = {"": NEUTRAL.duplicate()}
	var regs := _atlas_regions()
	for r in regs:
		var k := str(r.key)
		_keys.append(k)
		_names[k] = str(r.name)
		var s: Dictionary = NEUTRAL.duplicate()
		s.merge(MODS.get(k, {}).get("mods", {}), true)
		_sets[k] = s
	_sys = []
	for sy in g.db.systems:
		var k := str(sy.get("region", ""))
		_sys.append(k if _sets.has(k) else "")
	_build_grid(regs)

## Each cell takes the region whose blob covers its centre most deeply
## (distance / radius smallest), so overlapping blobs split cleanly.
func _build_grid(regs: Array):
	_grid = PackedInt32Array()
	_grid.resize(GRID_W * GRID_H)
	_grid.fill(-1)
	var aspect := float(g.db.data.ATLAS.get("aspect", 1.6)) if g.db.data.has("ATLAS") else 1.6
	for cy in range(GRID_H):
		for cx in range(GRID_W):
			var p := Vector2((cx + 0.5) * 100.0 / GRID_W, (cy + 0.5) * 100.0 / GRID_H)
			var best := 1.0
			var pick := -1
			for ri in range(regs.size()):
				for b in regs[ri].blobs:
					var d := _frame_dist(p, Vector2(float(b[0]), float(b[1])), aspect) / maxf(0.001, float(b[2]))
					if d <= best:
						best = d
						pick = ri
			_grid[cy * GRID_W + cx] = pick

## Distance in percent of the frame's width (y percent is shorter by aspect).
static func _frame_dist(a: Vector2, b: Vector2, aspect: float) -> float:
	return Vector2(a.x - b.x, (a.y - b.y) / aspect).length()

# ----------------------------------------------------------------- lookups

## Region key of a system ("" outside every region).
func key_of_system(si: int) -> String:
	_index()
	return _sys[si] if si >= 0 and si < _sys.size() else ""

func key_of_planet(wi: int) -> String:
	if wi < 0 or wi >= g.db.planets.size():
		return ""
	return key_of_system(g.db.system_of(wi))

## Region key at a point on the atlas map, in percent of the frame.
func key_at_atlas(p: Vector2) -> String:
	_index()
	var cx := int(floor(p.x / 100.0 * GRID_W))
	var cy := int(floor(p.y / 100.0 * GRID_H))
	if cx < 0 or cy < 0 or cx >= GRID_W or cy >= GRID_H:
		return ""
	var i := _grid[cy * GRID_W + cx]
	return _keys[i] if i >= 0 else ""

## Full modifier set for a region key (NEUTRAL for "" or an unknown key).
## Shared: don't modify the returned Dictionary.
func mods(key: String) -> Dictionary:
	_index()
	return _sets.get(key, _sets[""])

func of_system(si: int) -> Dictionary:
	return mods(key_of_system(si))

func of_planet(wi: int) -> Dictionary:
	return mods(key_of_planet(wi))

func at_atlas(p: Vector2) -> Dictionary:
	return mods(key_at_atlas(p))

## Region key and modifier set where the player is now.
func here_key() -> String:
	return key_of_planet(int(g.S.get("current", -1)))

func here() -> Dictionary:
	return mods(here_key())

# ----------------------------------------------------------------- text

func name_of(key: String) -> String:
	_index()
	return str(_names.get(key, ""))

func warning(key: String) -> String:
	return str(MODS.get(key, {}).get("warn", ""))

func counter(key: String) -> String:
	return str(MODS.get(key, {}).get("counter", ""))

## What a region holds (CONTENT entry, {} outside every region).
func content(key: String) -> Dictionary:
	return CONTENT.get(key, {})

func content_of_planet(wi: int) -> Dictionary:
	return content(key_of_planet(wi))

func finds(key: String) -> String:
	return str(content(key).get("finds", ""))

## Every region key in atlas order.
func keys() -> Array:
	_index()
	return _keys.duplicate()

## Systems in a region, by index.
func systems_in(key: String) -> Array:
	_index()
	var out: Array = []
	for i in range(_sys.size()):
		if _sys[i] == key and key != "":
			out.append(i)
	return out

## Short effect lines for a modifier set, for warnings and the system panel
## (2.5): only what differs from NEUTRAL.
static func effect_lines(m: Dictionary) -> Array:
	var out: Array = []
	var pct := func(v: float) -> String: return "%+d%%" % roundi((v - 1.0) * 100.0)
	if float(m.scan) != 1.0:
		out.append("Scanner range %s" % pct.call(float(m.scan)))
	if float(m.detect) != 1.0:
		out.append("Detection %s" % pct.call(float(m.detect)))
	if float(m.fuel) != 1.0:
		out.append("Fuel use %s" % pct.call(float(m.fuel)))
	if float(m.speed) != 1.0:
		out.append("Top speed %s" % pct.call(float(m.speed)))
	if float(m.rocks) != 1.0:
		out.append("Rock density %s" % pct.call(float(m.rocks)))
	if float(m.wear) > 0.0:
		out.append("Hull wear")
	if float(m.shear) > 0.0:
		out.append("Gravity shear")
	if not bool(m.rescue):
		out.append("No rescue")
	return out
