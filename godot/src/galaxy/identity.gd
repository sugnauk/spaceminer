extends RefCounted
## System identities (galaxy redesign 5.1): each atlas system's government,
## economy, imports, exports, population, landmark, flavour, traffic mix and
## music mood, as data. Reached as g.identity.
##
## The data is content.json IDENTITY (tools/content_identity.py), keyed by the
## atlas system key. A seeded dev galaxy (--galaxy-size N) has no identities:
## of_system() returns {} there and every caller keeps its old behaviour.
##
## Used by:
##   careers/merchant.gd  profile(): a station produces its exports and buys
##                        its imports; cargo runs carry an export to a system
##                        that imports it
##   flight/traffic.gd    roles_for(): the station fleet's role mix
##   ui/win_galaxy.gd     system panel: government, economy, population,
##                        landmark, imports and exports once surveyed
## Still to use it: 5.2-5.6 batches (shops, signature contracts, capitals),
## core/audio.gd (mood, ambience), 6.1 authorities (authority).

## Economy labels for the map panel.
const ECONOMY := {"mixed": "Settled worlds, mixed trade", "finance": "Finance and government", "trade": "Free trade",
	"industry": "Industry and smelting", "shipyards": "Shipyards", "mining": "Mining", "ice": "Ice and gas harvesting",
	"agri": "Farming", "research": "Research", "military": "Military", "transit": "Transit and tolls",
	"salvage": "Salvage", "hive": "Swarm hive", "relic": "Relic hunting", "none": "None"}

var g
var cache := {}    # si -> identity Dictionary ({} when the system has none)
var built_for = null   # the g.db.systems array the cache was built for

func _init(game):
	g = game

## The identity of system si, or {} (dev galaxies, bad index).
func of_system(si: int) -> Dictionary:
	if not is_same(built_for, g.db.systems):
		cache.clear()
		built_for = g.db.systems
	if cache.has(si):
		return cache[si]
	var out := {}
	var table: Dictionary = g.db.data.get("IDENTITY", {})
	if si >= 0 and si < g.db.systems.size():
		out = table.get(str(g.db.systems[si].get("key", "")), {})
	cache[si] = out
	return out

func has(si: int) -> bool:
	return not of_system(si).is_empty()

func exports(si: int) -> Array:
	return of_system(si).get("exports", [])

func imports(si: int) -> Array:
	return of_system(si).get("imports", [])

## Systems (other than si) that import good k.
func importers(k: String, except_si := -1) -> Array:
	var out: Array = []
	for s2 in range(g.db.systems.size()):
		if s2 != except_si and imports(s2).has(k):
			out.append(s2)
	return out

func economy_label(si: int) -> String:
	return str(ECONOMY.get(str(of_system(si).get("economy", "")), ""))

## "38 million", "400,000", "1,200" or "Nobody".
static func pop_text(n: int) -> String:
	if n <= 0:
		return "Nobody"
	if n >= 1000000000:
		return "%s billion" % _trim(n / 1.0e9)
	if n >= 1000000:
		return "%s million" % _trim(n / 1.0e6)
	var s := str(n)
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return s + out

static func _trim(x: float) -> String:
	return str(int(round(x))) if x >= 10.0 or is_equal_approx(x, round(x)) else "%.1f" % x

## "Imports X, Y, Z; exports A, B, C" with the merchant's goods names.
func trade_text(si: int) -> String:
	var d := of_system(si)
	if d.is_empty():
		return ""
	var names := func(list: Array) -> String:
		return ", ".join(list.map(func(k): return g.merchant.goods_name(str(k)).to_lower() if g.get("merchant") != null else str(k)))
	return "Exports %s; imports %s" % [names.call(d.exports), names.call(d.imports)]

func landmark_text(si: int) -> String:
	var lm: Array = of_system(si).get("landmark", [])
	return "" if lm.size() < 2 else "%s: %s" % [str(lm[0]), str(lm[1])]
