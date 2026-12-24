extends RefCounted
## Plans of the wild sites (planets/wilds.gd): camps, crashes, ore fields, caves
## and bunkers, each drawn by hand. PLANS lists them per kind.
##   wildsites/kit.gd      drawing tools, on top of the outposts' (towns/kit.gd)
##   wildsites/<kind>.gd   the plans: <name>_land() shapes the ground, <name>_town()
##                         puts the place on it
## give() deals the plans out, so that no two sites of a kind on the same kind of
## land (biomes.gd) are laid out alike. Half of them are mirrored, by their seed.

const Biomes := preload("res://src/planets/biomes.gd")
const DIR := "res://src/planets/wildsites/"
const FILES := {"camp": "camps", "crash": "wrecks", "ore": "diggings", "cave": "caves", "bunker": "bunkers"}
const PLANS := {
	"camp": ["ford", "knoll", "ribs", "isle", "haulers", "gulch", "stilts"],
	"crash": ["ledge", "lake", "scar", "gorge", "crater", "stacks", "spill"],
	"ore": ["pit", "bars", "spine", "cut", "rim", "shafts", "horseshoe"],
	"cave": ["sink", "slot", "falls", "warren", "tube", "mount", "grotto"],
	"bunker": ["redoubt", "lines", "depot", "silos", "pass", "battery", "crest"],
}
## What a fort's yard is laid with (as towns.gd PAVES).
const PAVES := {
	"redoubt": [2, 36, 33, 129, 138], "lines": [1, 133, 129, 36, 135], "depot": [3, 140, 140, 60, 124], "silos": [1, 36, 34, 129, 135],
	"pass": [5, 135, 34, 6, 137], "battery": [2, 129, 133, 60, 126], "crest": [4, 34, 33, 36, 126],
}

## These want something running in the streams; they come last on dry land.
const WET := ["falls", "stilts", "grotto", "isle"]
const RUNS := {0: "water", 2: "water", 3: "acid", 4: "lit", 5: "lava", 6: "ice", 7: "violet"}   # art/liquid.gd kinds

## What runs in this land's streams ("" when they are dry).
static func runs(land: Dictionary, style: String) -> String:
	return str(RUNS.get(load("res://src/art/liquid.gd").stream_kind({"nat": [], "style": style, "land": land}), ""))

## Every wild site gets its plan (capitals.gd sites()). It hangs on the site's key
## and on which others there are, so it stays put from game to game.
static func give(all: Array):
	var by := {}
	for s in all:
		if bool(s.get("wild", false)) and PLANS.has(str(s.kind)):
			var k := [str(s.kind), Biomes.key_of(s)]
			by[k] = by.get(k, []) + [s]
	var groups: Array = by.keys()            # the crowded lands first: they have the least choice
	groups.sort_custom(func(a, b): return [-by[a].size(), a[0], a[1]] < [-by[b].size(), b[0], b[1]])
	var used := {}
	for k in groups:
		var land: Dictionary = Biomes.LANDS[k[1]]
		var flow := runs(land, str(land.get("style", (by[k] as Array)[0].ground)))
		var odd: Array = WET if flow == "" else (["stilts"] if flow == "lava" else [])      # no wooden huts over lava
		var here := {}
		(by[k] as Array).sort_custom(func(a, b): return str(a.key) < str(b.key))
		for s in by[k]:
			var l: Array = (PLANS[k[0]] as Array).duplicate()
			var rank := func(p): return [int(here.get(p, 0)), int(p in odd), int(used.get(p, 0)), hash(str(s.key) + p)]
			l.sort_custom(func(a, b): return rank.call(a) < rank.call(b))
			s.plan = l[0]
			here[l[0]] = int(here.get(l[0], 0)) + 1
			used[l[0]] = int(used.get(l[0], 0)) + 1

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

## For the tests and tools/wild_sheet.gd: who and what on this map can't be walked to.
static func lost(m: Dictionary) -> Array:
	var Gen = load("res://src/planets/surface_gen.gd")
	var seen: PackedByteArray = Gen.reach(m, Gen.tile_of(m.spawn))
	var on := func(p: Vector2) -> bool:
		var t: Vector2i = Gen.tile_of(p)
		return seen[Gen.idx(t.x, t.y)] == 1
	var out: Array = []
	for e in [["foe", m.foes.map(func(q): return q.p) + [m.boss_p]], ["survivor", m.survivors]]:
		for p in e[1]:
			if not on.call(p):
				out.append("%s %s" % [e[0], str((p / Gen.T).round())])
	for e in [["crate", m.crates], ["ore", m.ore], ["salvage", m.salvage]]:
		for q in e[1]:
			if not [Vector2(0, 26), Vector2(0, -26), Vector2(30, 0), Vector2(-30, 0)].any(func(d): return on.call(q.p + d)):
				out.append("%s %s" % [e[0], str((q.p / Gen.T).round())])
	return out

## People, loot and parts that stand inside something solid.
static func adrift(m: Dictionary) -> Array:
	var out: Array = []
	for e in [["foe", m.foes.map(func(q): return q.p) + [m.boss_p]], ["survivor", m.survivors], ["crate", m.crates.map(func(q): return q.p)], ["salvage", m.salvage.map(func(q): return q.p)]]:
		for p in e[1]:
			for r in m.solids:
				if (r as Rect2).has_point(p) and not (r as Rect2).get_center().is_equal_approx(p):
					out.append("%s %s" % [e[0], str((p / 24.0).round())])
	return out
