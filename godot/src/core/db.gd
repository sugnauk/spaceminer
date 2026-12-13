extends RefCounted
## Data access: content tables, the generated galaxy and derived statistics.

var data: Dictionary
var planets: Array = []      # flat list across every system (global planet index)
var systems: Array = []      # SYSTEMS with "first" and "count" planet indices
var slots: Array = ["weapon", "engine", "cargo", "reactor", "scanner", "tractor", "bay", "cooling", "aux"]
var res_count := 0
var tech_by_key: Dictionary = {}
var struct_by_key: Dictionary = {}
var mega_by_key: Dictionary = {}

# Default palettes for generated planets that do not specify colours.
const TYPE_COLORS := {
	"temperate": ["#3f92a7", "#244b6a", "#61977c"], "volcanic": ["#c26b42", "#643849", "#f3a34d"],
	"frozen": ["#84d3df", "#3b6597", "#d4e4f3"], "crystalline": ["#9860bd", "#4b346f", "#d791d0"],
	"gas": ["#d4af70", "#76545a", "#ead9a6"], "rogue": ["#717f9f", "#303753", "#a2b2c4"],
	"metallic": ["#c7a55f", "#766042", "#f3dba3"], "anomalous": ["#704a96", "#28213d", "#e875a9"],
	"desert": ["#d08a4a", "#7a4a2a", "#f0c080"], "ocean": ["#2a6bb0", "#173a63", "#6e9e5a"],
	"toxic": ["#9aae3a", "#4c5a20", "#d0e060"], "magnetic": ["#4f62b0", "#262e60", "#9fa8ff"],
}

# Permit required to open each system after the first (industrial gate).
const PERMITS := [
	{},
	{"credits": 60000, "mats": {"33": 20, "34": 40}},                 # Steel, Copper wire
	{"credits": 250000, "mats": {"37": 20, "39": 30, "45": 30}},      # Electronics, Fuel cells, Coolant
	{"credits": 900000, "mats": {"40": 12, "43": 30, "38": 20}},      # Superconductor, Hull plating, Machinery
	{"credits": 3000000, "mats": {"42": 4, "41": 12, "46": 4}},       # Quantum core, Advanced components, Exotic alloy
]

## Galaxy size for new games: total star systems including the 5-system home
## cluster. The single setting that scales the galaxy (300+ works unchanged);
## a save keeps the size and seed it was started with. Dev: --galaxy-size N.
const GALAXY_SYSTEMS := 25
const DEFAULT_GALAXY_SEED := 20261211
const GalaxyGen = preload("res://src/galaxy/galaxy_gen.gd")
var home_systems := 0
var home_planets := 0
var galaxy_seed := -1
var galaxy_total := 0
var lanes: Array = []        # [[a, b], ...] system index pairs

func _init():
	data = JSON.parse_string(FileAccess.get_file_as_string("res://content.json"))
	res_count = data.RES.size()
	for si in range(data.SYSTEMS.size()):
		_add_system(data.SYSTEMS[si])
	home_systems = systems.size()
	home_planets = planets.size()
	for t in data.TECH:
		tech_by_key[t.key] = t
	for b in data.STRUCTURES:
		struct_by_key[b.key] = b
	for m in data.MEGA:
		mega_by_key[m.key] = m

func _add_system(s: Dictionary):
	var si := systems.size()
	var idx := planets.size()
	var sys := s.duplicate()
	sys.erase("planets")
	sys["index"] = si
	sys["first"] = idx
	sys["count"] = s.planets.size()
	systems.append(sys)
	for pi in range(s.planets.size()):
		var p: Dictionary = s.planets[pi].duplicate()
		var cols: Array = TYPE_COLORS.get(p.type, TYPE_COLORS["temperate"])
		if not p.has("color"):
			p["color"] = cols[0]
			p["shade"] = cols[1]
			p["land"] = cols[2]
		p["system"] = si
		p["index"] = idx
		if not p.has("seed"):
			p["seed"] = 5181 + idx * 491
		if not p.has("rank"):
			p["rank"] = float(idx)
		p["env"] = data.ENV.get(p.type, {})
		planets.append(p)
		idx += 1
	sys["capital_planet"] = _pick_capital(sys)

## v0.47 capital planets: the planet a system's main station orbits and its
## capital city stands on. Content marks it (capital=True on a planet); a
## generated system takes its most livable world (never a gas giant), the
## first such on a tie.
const LIVABLE := ["temperate", "ocean", "desert", "frozen", "metallic", "crystalline", "magnetic", "toxic", "volcanic", "rogue", "anomalous"]

func _pick_capital(sys: Dictionary) -> int:
	var first := int(sys.first)
	var best := first
	var best_k := 999
	for pi in range(first, first + int(sys.count)):
		var p: Dictionary = planets[pi]
		if bool(p.get("capital", false)):
			return pi
		var k := LIVABLE.find(str(p.type))
		if k >= 0 and k < best_k:
			best_k = k
			best = pi
	return best

## The capital planet of a system (global planet index).
func capital_planet(si: int) -> int:
	return int(systems[si].get("capital_planet", systems[si].first))

## Rebuild the generated part of the galaxy for a save's seed and size. The
## home cluster (systems 0-4, planets 0-29) never changes, so every existing
## planet index stays valid. Cheap: a 25-system galaxy builds in a few ms.
func build_galaxy(seed_v: int, total: int):
	total = GalaxyGen.size_ok(total)
	if seed_v == galaxy_seed and total == galaxy_total:
		return
	systems.resize(home_systems)
	planets.resize(home_planets)
	var gen: Dictionary = GalaxyGen.generate(self, seed_v, total)
	for h in range(home_systems):
		systems[h].merge(gen.home[h], true)
	for s in gen.systems:
		_add_system(s)
	lanes = gen.lanes
	galaxy_seed = seed_v
	galaxy_total = total

func is_home(si: int) -> bool:
	return si < home_systems

## Difficulty rank of a planet on the home cluster's scale (planet index
## there; generated planets get a rank from their distance to home). Prices,
## rewards and royalties use it instead of the raw planet index.
func rank(pi: int) -> float:
	return float(planets[pi].get("rank", pi))

func res(i: int) -> Dictionary:
	return data.RES[i]

## Money ores always sell for credits; everything else is a crafting material.
func is_money(i: int) -> bool:
	return str(data.RES[i].get("use", "craft")) == "money"

## Crafting tier 1..5 (Iron, Titanium, Cobalt, Iridium, Exotic); 0 for money ores.
func tier(i: int) -> int:
	return int(data.RES[i].get("tier", 0))

func tier_name(t: int) -> String:
	return str(data.TIER_NAMES[clampi(t, 0, data.TIER_NAMES.size() - 1)])

func rarity_name(i: int) -> String:
	return data.RARITY[int(data.RES[i].rarity)]

func rarity(i: int) -> int:
	return int(data.RES[i].rarity)

const RARITY_COLORS := ["#c9d3dc", "#7be07b", "#5fb4ff", "#c77dff", "#ffb340", "#ff5fd2"]

func rarity_color(r: int) -> Color:
	return Color(RARITY_COLORS[clampi(r, 0, 5)])

func eq(slot: String, i: int) -> Dictionary:
	var list: Array = data.EQUIPMENT[slot]
	return list[clampi(i, 0, list.size() - 1)]

func hull(i: int) -> Dictionary:
	return data.HULLS[clampi(i, 0, data.HULLS.size() - 1)]

func unit(i: int) -> Dictionary:
	return data.UNITS[clampi(i, 0, data.UNITS.size() - 1)]

func system_of(planet: int) -> int:
	return int(planets[planet].system)

func env(planet: int, key: String, default = 0.0):
	return planets[planet].env.get(key, default)

func mats_text(m: Dictionary) -> String:
	var parts: Array = []
	for k in m:
		parts.append(str(int(m[k])) + " " + data.RES[int(k)].name)
	return ", ".join(parts)
