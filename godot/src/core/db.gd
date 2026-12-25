extends RefCounted
## Data access: content tables, the generated galaxy and derived statistics.

var data: Dictionary
var planets: Array = []      # flat list across every system (global planet index)
var systems: Array = []      # SYSTEMS with "first" and "count" planet indices
var slots: Array = ["weapon", "engine", "cargo", "reactor", "scanner", "tractor", "bay", "cooling", "aux"]
var res_count := 0
var struct_by_key: Dictionary = {}
var starter := 0            # the free starter hull (the Cruiser, built up a part at a time: first_ship.gd; the Skiff and the Prospector before her)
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

## The galaxy is the fixed 25-system Galactic Atlas (galaxy/atlas.gd, data in
## content.json ATLAS). The seeded spiral generator is kept for dev and
## benchmarks only: --galaxy-size N (N != 25) or any other seed builds one.
const GALAXY_SYSTEMS := 25
const ATLAS_SEED := 0
const DEFAULT_GALAXY_SEED := ATLAS_SEED
const GalaxyGen = preload("res://src/galaxy/galaxy_gen.gd")
const Atlas = preload("res://src/galaxy/atlas.gd")
const Gear = preload("res://src/art/landing_gear.gd")
var home_systems := 0
var home_planets := 0
var galaxy_seed := -1
var galaxy_total := 0
var lanes: Array = []        # [[a, b], ...] system index pairs (established routes)
var routes: Array = []       # atlas route records, hidden passages too (empty for a seeded galaxy)
var by_key: Dictionary = {}  # system key -> index

func _init():
	data = JSON.parse_string(FileAccess.get_file_as_string("res://content.json"))
	res_count = data.RES.size()
	for hi in range(data.HULLS.size()):
		if bool(data.HULLS[hi].get("starter", false)):
			starter = hi
	Gear.learn(data.HULLS)
	for si in range(data.SYSTEMS.size()):
		_add_system(data.SYSTEMS[si])
	home_systems = systems.size()
	home_planets = planets.size()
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

## v0.48 capital planets: the planet a system's main station orbits and its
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

## Build the galaxy: the atlas for ATLAS_SEED at 25 systems (every real
## game), the seeded spiral otherwise (dev, benchmarks). The hand-built
## systems 0-4 and planets 0-29 never change, so their indices stay valid.
## Cheap: either builds in a few ms.
func build_galaxy(seed_v: int, total: int):
	total = GalaxyGen.size_ok(total)
	if seed_v == galaxy_seed and total == galaxy_total:
		return
	systems.resize(home_systems)
	planets.resize(home_planets)
	for h in range(home_systems):
		# drop the previous layout's fields so nothing leaks between builds
		var keep := {}
		for k in ["key", "name", "star", "nebula", "desc", "index", "first", "count", "capital_planet"]:
			if systems[h].has(k):
				keep[k] = systems[h][k]
		systems[h] = keep
	var atlas := seed_v == ATLAS_SEED and total == GALAXY_SYSTEMS
	var gen: Dictionary = Atlas.build(self) if atlas else GalaxyGen.generate(self, seed_v, total)
	for h in range(home_systems):
		systems[h].merge(gen.home[h], true)
	for s in gen.systems:
		_add_system(s)
	lanes = gen.lanes
	routes = gen.get("routes", [])
	by_key.clear()
	for si in range(systems.size()):
		by_key[str(systems[si].get("key", "g%d" % si))] = si
	galaxy_seed = seed_v
	galaxy_total = total

func is_atlas() -> bool:
	return galaxy_seed == ATLAS_SEED and galaxy_total == GALAXY_SYSTEMS

## System index by its stable key ("kepler", "narrows"...), -1 if none.
func system_by_key(key: String) -> int:
	return int(by_key.get(key, -1))

## The starting region (Kepler Reach and its Concord neighbours on the atlas;
## the whole hand-built cluster in a seeded dev galaxy): open from the start
## and never owned by a faction.
func is_home(si: int) -> bool:
	return si >= 0 and si < systems.size() and bool(systems[si].get("home", false))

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

## Only a mining ship can mine: one with a mining mount ("Sm" and the like in
## its guns). A salvager's mount is for wrecks.
func mines(i: int) -> bool:
	var h := hull(i)
	return not h.has("salvage") and (h.get("guns", []) as Array).any(func(sz): return str(sz).ends_with("m"))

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
