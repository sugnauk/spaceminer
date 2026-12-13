extends RefCounted
## Capital planets and their ground cities (v0.47). Reached as g.sites.capitals.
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

## Hand-named capitals of the home cluster, by capital planet.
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
var cache := {}                 # galaxy key -> Array of city sites
var by_key := {}

func _init(game):
	g = game

static func planet_key(name: String) -> String:
	return name.to_lower().replace(" ", "_")

func capital_planet(si: int) -> int:
	return g.db.capital_planet(si)

func is_capital_planet(wi: int) -> bool:
	return wi >= 0 and wi < g.db.planets.size() and capital_planet(g.db.system_of(wi)) == wi

static func ground(ptype: String) -> Dictionary:
	return GROUND.get(ptype, GROUND.temperate)

## The maker whose home showroom is in this system's capital.
func maker(si: int) -> String:
	var pk := planet_key(str(g.db.planets[capital_planet(si)].name))
	if HOME_CITIES.has(pk):
		return str(HOME_CITIES[pk].maker)
	return MAKERS[(si * 7 + 3) % MAKERS.size()]

## Does a hull come from this maker (collaborations count for both)?
func maker_builds(mk: String, hull_i: int) -> bool:
	var brand := str(g.db.hull(hull_i).get("brand", ""))
	return brand.begins_with(mk) or brand.contains("x " + mk)

func city_name(si: int) -> String:
	var p: Dictionary = g.db.planets[capital_planet(si)]
	var pk := planet_key(str(p.name))
	if HOME_CITIES.has(pk):
		return str(HOME_CITIES[pk].name)
	var base := str(p.name).split(" ")[0]
	return CITY_FORMS[(si * 3 + int(p.get("seed", 0))) % CITY_FORMS.size()] % base

## One city site per system, built from the galaxy (cached per seed / size).
func sites() -> Array:
	var key := "%d:%d" % [int(g.db.galaxy_seed), g.db.systems.size()]
	if cache.has(key):
		return cache[key]
	var out: Array = []
	by_key = {}
	for si in range(g.db.systems.size()):
		var s := _city(si)
		out.append(s)
		by_key[str(s.key)] = s
	cache = {key: out}
	return out

func city_site(si: int) -> Dictionary:
	for s in sites():
		if int(s.si) == si:
			return s
	return {}

func _city(si: int) -> Dictionary:
	var wi := capital_planet(si)
	var p: Dictionary = g.db.planets[wi]
	var pk := planet_key(str(p.name))
	var gr := ground(str(p.type))
	var desc := ""
	if HOME_CITIES.has(pk):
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
