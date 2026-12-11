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

func _init():
	data = JSON.parse_string(FileAccess.get_file_as_string("res://content.json"))
	res_count = data.RES.size()
	var idx := 0
	for si in range(data.SYSTEMS.size()):
		var s: Dictionary = data.SYSTEMS[si]
		var sys := s.duplicate()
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
			p["seed"] = 5181 + idx * 491
			p["env"] = data.ENV.get(p.type, {})
			planets.append(p)
			idx += 1
	for t in data.TECH:
		tech_by_key[t.key] = t
	for b in data.STRUCTURES:
		struct_by_key[b.key] = b
	for m in data.MEGA:
		mega_by_key[m.key] = m

func res(i: int) -> Dictionary:
	return data.RES[i]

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
