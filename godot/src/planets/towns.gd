extends RefCounted
## Planet outposts with a plan of their own: which there are, how big, which of
## the big stores (flagship.gd) each has. An outpost that isn't listed yet
## still has the shared plan (surface_gen.gd _outpost) and all four stores.
##   towns/kit.gd                 drawing tools: areas, roads, decks, houses, pads
##   towns/<region>.gd            the plans: <name>_land() shapes the ground,
##                                <name>_town() puts the place on it
## Models: outpost_homes.py (two houses a town), outpost_marks.py (landmarks).
## `about` is the first sentence of the outpost's description.

const DIR := "res://src/planets/towns/"
const TOWNS := {
	"outpost_vulcan": {"in": "frontier", "size": Vector2i(112, 116), "stores": ["arms"],
		"about": "Ledges on the side of a live volcano, and a river of lava that turns the smithy's wheel."},
	"outpost_amethyst": {"in": "frontier", "size": Vector2i(116, 104), "stores": ["suits"],
		"about": "A town inside a split geode, built round the crystals at its heart."},
	"outpost_nyx": {"in": "frontier", "size": Vector2i(136, 104), "stores": ["yard"],
		"about": "A ship yard on the floor of a crater, with a great dish listening from its rim."},
	"outpost_helios": {"in": "frontier", "size": Vector2i(150, 112), "stores": ["yard", "arms"],
		"about": "A town on the lip of an open mine. The digger at the bottom never stops."},
	"outpost_oblivion": {"in": "frontier", "size": Vector2i(140, 104), "stores": ["food", "arms"],
		"about": "Clearings in a glowing forest, with paved paths between them. The oldest tree has houses round its trunk."},
	"outpost_hoarfrost": {"in": "concord", "size": Vector2i(132, 100), "stores": ["food", "suits"],
		"about": "Two halves of a town on either side of a crack in the ice, where a saw cuts blue blocks all day."},
	"outpost_ashfall": {"in": "rust", "size": Vector2i(128, 100), "stores": ["food"],
		"about": "Mud houses and awnings round the only water for days."},
	"outpost_oathstone": {"in": "rust", "size": Vector2i(164, 84), "stores": ["arms", "suits"],
		"about": "A clan town along a canyon road, by the chained stone where crews swear their oaths."},
	"outpost_tradewind": {"in": "traders", "size": Vector2i(144, 104), "stores": ["food", "yard"],
		"about": "Houses on stilts across a string of islands, with causeways between them and a lighthouse at the end."},
}
const ALL := ["arms", "yard", "suits", "food"]
const NAMES := {"arms": "a gun hall", "yard": "a ship yard", "suits": "an armour hall", "food": "a food hall"}
const LEVEL := 18.0              # voxels a terrace: these lands are steeper than the shared plan's

## This site's row, or nothing: the starting ones and the wild ones never have one.
static func of(site: Dictionary) -> Dictionary:
	return TOWNS.get(str(site.get("key", "")), {}) if str(site.get("kind", "")) == "outpost" and bool(site.get("shops", false)) else {}

static func stores(key: String) -> Array:
	return TOWNS[key].stores if TOWNS.has(key) else ALL

## What the map says about an outpost.
static func about(key: String, planet: String) -> String:
	var a: Array = stores(key).map(func(k): return NAMES[k])
	var last: String = a.pop_back()
	return "%s One pad, fuel, local jobs, an ore buyer, a local workshop%s." % [str(TOWNS[key].about) if TOWNS.has(key) else "A small outpost on %s." % planet,
		" and " + last if a.is_empty() else ", " + ", ".join(a) + " and " + last]

static func _plan(site: Dictionary):
	return load(DIR + str(of(site).in) + ".gd")

static func _name(site: Dictionary) -> String:
	return str(site.key).trim_prefix("outpost_")

static func begin(m: Dictionary, site: Dictionary):
	m.place = {"key": str(site.key), "name": _name(site)}
	m.nat_pre = PackedByteArray()
	m.nat_pre.resize(int(m.w) * int(m.h))
	m.land = (m.land as Dictionary).duplicate(true)
	m.bare = []
	m.marks = []
	m.vents = []
	m.field = Rect2i()
	_plan(site).seeded(int(site.get("seed", 1)))

static func land(m: Dictionary, site: Dictionary):
	var pl = _plan(site)
	pl.call(_name(site) + "_land", m)
	pl.finish(m)

static func town(m: Dictionary, site: Dictionary):
	var pl = _plan(site)
	pl.call(_name(site) + "_town", m)
	pl.settle(m, site)

## In the scene: the landmarks that turn, and their light.
static func draw(s, v):
	for k in s.map.get("marks", []):
		var p: Vector2 = k.p
		if not s.visible_at(p, 190.0):
			continue
		var z: float = s.ground_lift(p) + float(k.get("z", 0.0))
		if k.has("model"):
			var n := int(k.get("n", 1))
			v.put(str(k.model) + ("_%d" % (int(s.t * float(k.fps)) % n) if n > 1 else ""), p, 0.0, float(k.sc), Color(0, 0, 0, 1), z, p.y + float(k.get("order", 0.0)))
		if k.has("light"):
			var q := p
			if k.has("sweep"):               # a lamp that goes round
				q += Vector2.from_angle(s.t * 0.7) * float(k.sweep)
			v.add_light(q, z + float(k.get("high", 40.0)), float(k.get("r", 160.0)), Color(str(k.light)), float(k.get("e", 1.0)) * (0.92 + 0.08 * sin(s.t * 7.0)))
