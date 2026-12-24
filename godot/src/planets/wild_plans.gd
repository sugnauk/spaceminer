extends RefCounted
## Plans of the wild sites (planets/wilds.gd): camps, crashes, ore fields, caves
## and bunkers, each drawn by hand. PLANS lists them per kind.
##   wildsites/kit.gd      drawing tools, on top of the outposts' (towns/kit.gd)
##   wildsites/<kind>.gd   the plans: <name>_land() shapes the ground, <name>_town()
##                         puts the place on it
## A site keeps its plan for good: it follows from its key.

const DIR := "res://src/planets/wildsites/"
const FILES := {"camp": "camps", "crash": "wrecks", "ore": "diggings", "cave": "caves", "bunker": "bunkers"}
const PLANS := {"camp": ["ford", "knoll"], "crash": ["ledge", "lake"], "ore": ["pit", "bars"], "cave": ["sink", "slot"], "bunker": ["redoubt", "lines"]}
## What a fort's yard is laid with (as towns.gd PAVES).
const PAVES := {"redoubt": [2, 36, 33, 129, 138], "lines": [1, 133, 129, 36, 135]}

static func plan_of(site: Dictionary) -> String:
	if not bool(site.get("wild", false)) or not PLANS.has(str(site.get("kind", ""))):
		return ""
	var l: Array = PLANS[str(site.kind)]
	return str(site.get("plan", l[hash(str(site.key)) % l.size()]))

static func _file(site: Dictionary):
	return load(DIR + str(FILES[str(site.kind)]) + ".gd")

static func begin(m: Dictionary, site: Dictionary):
	m.place = {"key": str(site.key), "name": plan_of(site), "focus": Vector2.ZERO}
	m.wild_plan = plan_of(site)
	m.nat_pre = PackedByteArray()
	m.nat_pre.resize(int(m.w) * int(m.h))
	m.bare = []
	m.marks = []
	m.span = {}
	m.bridges = []
	m.vents = []
	m.field = Rect2i()
	if PAVES.has(str(m.wild_plan)):
		m.stone = PAVES[str(m.wild_plan)]
	var pl = _file(site)
	pl.seeded(int(site.get("seed", 1)))
	pl.flip = int(site.get("seed", 1)) / 131 % 2 == 1

static func land(m: Dictionary, site: Dictionary):
	var pl = _file(site)
	pl.call(str(m.wild_plan) + "_land", m)
	pl.finish(m)

static func town(m: Dictionary, site: Dictionary):
	var pl = _file(site)
	pl.call(str(m.wild_plan) + "_town", m, site)
	pl.slopes(m)
