extends RefCounted
## Capital planets and their ground cities (v0.48). Reached as g.sites.capitals.
##
## Every star system has one capital planet (db.capital_planet: marked in
## content for the home cluster, the most livable world in a generated
## system). The system's main station orbits it (universe.station_planet),
## and on the ground below stands the capital city: the system's big landing
## zone, generated as a "city" site (src/planets/surface_gen.gd) in three
## districts:
##   * the spaceport: five numbered pads (the last one large) under the
##     tower, fuel and repair, the med bay and the contract board;
##   * the market quarter: a long street of specialist shops (food, clothes,
##     helmets, armour, guns, medicine, bots, decor, the security office);
##   * the ship showroom and upgrade yard: hulls on display plinths, the
##     maker's sales desk with the full range of ships, outfitters for
##     flight and mining upgrades, systems, ordnance and drone fleets.
## Shops sell from the same stock and purchase code as the station's shops
## (src/stations/shop_items.gd), so prices and rules never disagree.
##
## What makes each capital worth the trip: it is one ship maker's home
## (MAKER_HQ), with that maker's hulls HQ_DISCOUNT cheaper in its showroom,
## and it serves its culture's food and gear (galaxy.culture extras).
##
## City sites are built here from the galaxy (they are not in content.json)
## and served by g.sites.all() next to the hand-placed sites, so the landing
## module, the site map and contracts see them like any other site.

const HQ_DISCOUNT := 0.15
const Wilds := preload("res://src/planets/wilds.gd")

## Hand-named capitals of the home cluster, by capital planet. A system's
## showcase city (content_showcase.py, tasks 5.2-5.6) comes first.
const HOME_CITIES := {
	"terra": {"name": "Meridian", "maker": "Optimus", "desc": "Terra's capital: a spaceport under the tower, a market street and Optimus's home showroom."},
	"forgeheart": {"name": "Anvilgate", "maker": "WarTech", "desc": "A furnace-world city of foundries and arms halls; WarTech builds its warships here."},
	"boreal": {"name": "Hearthmoor", "maker": "Corvane", "desc": "A Concord city in the northern forests: spotless streets and Corvane's luxury showroom."},
	"lumen": {"name": "Prism Reach", "maker": "Helix", "desc": "Glass towers on a crystal plain. Helix Dynamics shows off its fast ships here."},
	"terminus": {"name": "Last Light", "maker": "Umbra", "desc": "The last city before the fold. Umbra Works sells its stealth hulls under a violet sky."},
}
## Hull brands by short name (HULLS brand strings start with these).
const MAKERS := ["Optimus", "Atlas", "Corvane", "WarTech", "Helix", "Umbra"]
const CITY_FORMS := ["%s City", "Port %s", "New %s", "%s Landing", "%s Heights"]

## Ground look by planet type: biome 0 (open ground, sky with air) or 1
## (regolith, black sky), and which terrain materials stand in for grass
## (terrain.gd MAT keys) so a desert or ice world doesn't grow meadows.
const GROUND := {
	"temperate": {"biome": 0, "style": "meadow"},
	"ocean": {"biome": 0, "style": "meadow"},
	"desert": {"biome": 0, "style": "sand"},
	"volcanic": {"biome": 0, "style": "ash"},
	"toxic": {"biome": 0, "style": "ash"},
	"metallic": {"biome": 0, "style": "sand"},
	"frozen": {"biome": 0, "style": "snow"},
	"crystalline": {"biome": 1, "style": "glass"},
	"magnetic": {"biome": 1, "style": "regolith"},
	"rogue": {"biome": 1, "style": "regolith"},
	"anomalous": {"biome": 1, "style": "glass"},
}
## Material stand-ins per ground style (terrain.gd MAT keys -> MAT keys).
const STYLE_MATS := {
	"meadow": {},
	"sand": {"g1": "sand", "g2": "sand", "g3": "dirt", "tip": "gravel", "flower": "dirt", "moss": "dirt", "dirt": "dirt2"},
	"ash": {"g1": "basalt", "g2": "scorch", "g3": "gravel", "tip": "dust", "flower": "dust", "moss": "soil"},
	"snow": {"g1": "dust", "g2": "r1", "g3": "r2", "tip": "dust", "flower": "r3", "moss": "r2", "dirt": "gravel"},
	"glass": {},
	"regolith": {},
}

var g
var makes                       # LocalMakes: outpost workshops (v0.55)
var cache := {}                 # galaxy key -> Array of city sites
var by_key := {}

func _init(game):
	g = game
	makes = LocalMakes.new(game)

static func planet_key(name: String) -> String:
	return name.to_lower().replace(" ", "_")

func capital_planet(si: int) -> int:
	return g.db.capital_planet(si)

func is_capital_planet(wi: int) -> bool:
	return wi >= 0 and wi < g.db.planets.size() and capital_planet(g.db.system_of(wi)) == wi

static func ground(ptype: String) -> Dictionary:
	return GROUND.get(ptype, GROUND.temperate)

## A showcased system's city: [name, maker, line] (content_showcase.py), or [].
func _show_city(si: int) -> Array:
	if g.get("galaxy") == null:
		return []
	return g.galaxy.showcase(si).get("city", [])

## The maker whose home showroom is in this system's capital.
func maker(si: int) -> String:
	var sc := _show_city(si)
	if sc.size() == 3:
		return str(sc[1])
	var pk := planet_key(str(g.db.planets[capital_planet(si)].name))
	if HOME_CITIES.has(pk):
		return str(HOME_CITIES[pk].maker)
	return MAKERS[(si * 7 + 3) % MAKERS.size()]

## Does a hull come from this maker (collaborations count for both)?
func maker_builds(mk: String, hull_i: int) -> bool:
	var brand := str(g.db.hull(hull_i).get("brand", ""))
	return brand.begins_with(mk) or brand.contains("x " + mk)

func city_name(si: int) -> String:
	var sc := _show_city(si)
	if sc.size() == 3:
		return str(sc[0])
	var p: Dictionary = g.db.planets[capital_planet(si)]
	var pk := planet_key(str(p.name))
	if HOME_CITIES.has(pk):
		return str(HOME_CITIES[pk].name)
	var base := str(p.name).split(" ")[0]
	return CITY_FORMS[(si * 3 + int(p.get("seed", 0))) % CITY_FORMS.size()] % base

## v0.55 outposts: every other planet that isn't a gas giant has a small
## outpost (surface_gen.gd "outpost" with shops: true): one pad for S and M
## hulls, fuel, a terminal, an ore buyer, two walk-in flagship stores (a gun
## hall and a ship maker's yard, flagship.gd) and two small counters (food,
## armour) with short shelves (OUTPOST_SHELF).
## The gun hall has a local workshop whose range of personal guns and ship weapons
## is sold nowhere else (local_makes.gd), so the right outpost is worth a
## detour.
const OUTPOST_FORMS := ["%s Outpost", "%s Depot", "Fort %s", "%s Waypoint", "%s Rest", "Camp %s"]
const OUTPOST_SHOPS := ["noodles", "armour"]                 # still small counters
const OUTPOST_SHELF := {"noodles": 3, "armour": 3}
const OUTPOST_FLAGSHIPS := ["guns", "outfit", "yard"]      # walk-in stores with their whole range (flagship.gd)
const LocalMakes := preload("res://src/planets/local_makes.gd")

## Capital cities and outposts, built from the galaxy (cached per seed / size).
func sites() -> Array:
	var key := "%d:%d" % [int(g.db.galaxy_seed), g.db.systems.size()]
	if cache.has(key):
		return cache[key]
	var out: Array = []
	by_key = {}
	var taken := {}
	var wild := {}
	for s0 in g.db.data.get("SITES", []):
		if str(s0.kind) in ["lz", "outpost", "city"]:
			taken[str(s0.body)] = true
		elif not s0.get("story", false):
			wild[str(s0.body)] = true
	for si in range(g.db.systems.size()):
		var s := _city(si)
		out.append(s)
		by_key[str(s.key)] = s
	for si in range(g.db.systems.size()):
		var sy: Dictionary = g.db.systems[si]
		for wi in range(int(sy.first), int(sy.first) + int(sy.count)):
			var p: Dictionary = g.db.planets[wi]
			if wi == capital_planet(si) or str(p.type) == "gas" or taken.has(planet_key(str(p.name))):
				continue
			var o := _outpost(si, wi)
			out.append(o)
			by_key[str(o.key)] = o
	# v0.57: wild landing and mission sites on every world but the gas giants
	for si in range(g.db.systems.size()):
		var sy2: Dictionary = g.db.systems[si]
		for wi in range(int(sy2.first), int(sy2.first) + int(sy2.count)):
			var p2: Dictionary = g.db.planets[wi]
			if str(p2.type) == "gas" or wild.has(planet_key(str(p2.name))):
				continue
			for w in Wilds.for_planet(g, si, wi, ground(str(p2.type))):
				out.append(w)
				by_key[str(w.key)] = w
	cache = {key: out}
	return out

func outposts_in(si: int) -> Array:
	return sites().filter(func(s): return str(s.kind) == "outpost" and int(s.si) == si)

func _outpost(si: int, wi: int) -> Dictionary:
	var p: Dictionary = g.db.planets[wi]
	var pk := planet_key(str(p.name))
	var gr := ground(str(p.type))
	var sd := 70001 + wi * 6151
	var base := str(p.name).split(" ")[0]
	var nm: String = OUTPOST_FORMS[(wi * 5 + 3) % OUTPOST_FORMS.size()] % base
	var res: Array = p.get("resources", [0])
	return {"key": "outpost_" + pk, "name": nm, "body": pk, "planet": pk, "kind": "outpost", "shops": true,
		"seed": sd, "pads": 1, "max_cls": "M", "law": "system", "biome": "lunar" if int(gr.biome) == 1 else "temperate",
		"ground": str(gr.style), "ptype": str(p.type), "ore": int(res[0]) if not res.is_empty() else 0, "foe": "",
		"faction": str(g.db.systems[si].get("faction", "")), "si": si, "maker": maker(si), "workshop": LocalMakes.SHOP_FORMS[LocalMakes._h("outpost_" + pk, 3) % LocalMakes.SHOP_FORMS.size()] % base,
		"desc": "A small outpost on %s: one pad, fuel, local jobs, an ore buyer, a gun hall with a local workshop, a ship yard, and counters for food and armour." % str(p.name)}


func city_site(si: int) -> Dictionary:
	for s in sites():
		if int(s.si) == si and str(s.kind) == "city":
			return s
	return {}

func _city(si: int) -> Dictionary:
	var wi := capital_planet(si)
	var p: Dictionary = g.db.planets[wi]
	var pk := planet_key(str(p.name))
	var gr := ground(str(p.type))
	var desc := ""
	var sc := _show_city(si)
	if sc.size() == 3:
		desc = str(sc[2])
	elif HOME_CITIES.has(pk):
		desc = str(HOME_CITIES[pk].desc)
	else:
		desc = "%s's capital: a spaceport, a market street and the %s showroom." % [str(p.name), maker(si)]
	return {"key": "city_" + pk, "name": city_name(si), "body": pk, "planet": pk, "kind": "city",
		"seed": 90001 + wi * 7919, "pads": 5, "max_cls": "L", "law": "nofire", "biome": "lunar" if int(gr.biome) == 1 else "temperate",
		"ground": str(gr.style), "ptype": str(p.type), "ore": 0, "foe": "", "faction": str(g.db.systems[si].get("faction", "")),
		"si": si, "capital": true, "maker": maker(si), "desc": desc}

## Capital showroom price for a hull here (the maker's home discount).
func hull_discount(hull_i: int, si := -1) -> float:
	if si < 0:
		si = g.db.system_of(int(g.S.current))
	return HQ_DISCOUNT if maker_builds(maker(si), hull_i) else 0.0
