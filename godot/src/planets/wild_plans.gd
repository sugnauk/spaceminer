extends RefCounted
## Plans of the wild sites (planets/wilds.gd): camps, crashes, ore fields, caves
## and bunkers, each drawn by hand. PLANS lists them per kind.
##   wildsites/kit.gd      drawing tools, on top of the outposts' (towns/kit.gd)
##   wildsites/story.gd    the hand-placed sites, a plan each (OWN)
##   wildsites/<kind>.gd   the plans: <name>_land() shapes the ground, <name>_town()
##                         puts the place on it
## give() deals the plans out, so that no two sites of a kind on the same kind of
## land (biomes.gd) are laid out alike. Half of them are mirrored, by their seed.

const Biomes := preload("res://src/planets/biomes.gd")
const DIR := "res://src/planets/wildsites/"
const FILES := {"camp": "camps", "crash": "wrecks", "ore": "diggings", "cave": "caves", "bunker": "bunkers"}
## Wide and long, in tiles: no ship that lands at a wild site is bigger.
const BIGGEST := Vector2(31.4, 48.2)

const PLANS := {
	"camp": ["ford", "knoll", "ribs", "isle", "haulers", "gulch", "stilts"],
	"crash": ["ledge", "lake", "scar", "gorge", "crater", "stacks", "spill"],
	"ore": ["pit", "bars", "spine", "cut", "rim", "shafts", "horseshoe"],
	"cave": ["sink", "slot", "falls", "warren", "tube", "mount", "grotto"],
	"bunker": ["redoubt", "lines", "depot", "silos", "pass", "battery", "crest"],
}
## The sites that were placed by hand have a plan nobody else gets: wildsites/story.gd,
## functions named after the site.
const OWN := ["redcut", "hollow_fall", "glassfield", "choir_fall", "jackdaw_landing", "quittance", "cold_shaft", "stormbreak", "high_den", "stillwater",
	"peg_nine", "barrow_hill", "singing_relay", "cold_frame", "first_garden"]
## (A site marked `apart` has one there too, but is on no map: planets/prison_run.gd.)
## What their stories leave behind there: story flags that change the plan (m.after).
const LEFT := {"barrow_hill": ["hill_walks"], "singing_relay": ["worm_led", "worm_slain"]}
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

static func own(site: Dictionary) -> bool:
	return (str(site.get("key", "")) in OWN or bool(site.get("apart", false))) and PLANS.has(str(site.get("kind", "")))

## The site as its story left it.
static func as_left(site: Dictionary, story) -> Dictionary:
	for f in LEFT.get(str(site.get("key", "")), []):
		if story != null and story.flag(f):
			var out := site.duplicate()
			out.after = f
			return out
	return site

static func plan_of(site: Dictionary) -> String:
	if own(site):
		return str(site.key)
	if not bool(site.get("wild", false)) or not PLANS.has(str(site.get("kind", ""))):
		return ""
	var l: Array = PLANS[str(site.kind)]
	return str(site.get("plan", l[hash(str(site.key)) % l.size()]))

static func _file(site: Dictionary):
	return load(DIR + ("story" if own(site) else str(FILES[str(site.kind)])) + ".gd")

static func begin(m: Dictionary, site: Dictionary):
	m.place = {"key": str(site.key), "name": plan_of(site), "focus": Vector2.ZERO}
	m.wild_plan = plan_of(site)
	m.after = str(site.get("after", ""))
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
	pl.flip = int(site.get("seed", 1)) / 131 % 2 == 1 and not own(site)

static func land(m: Dictionary, site: Dictionary):
	var pl = _file(site)
	pl.call(str(m.wild_plan) + "_land", m)
	pl.finish(m)

static func town(m: Dictionary, site: Dictionary):
	var pl = _file(site)
	pl.call(str(m.wild_plan) + "_town", m, site)
	pl.slopes(m)

## For the tests and tools/wild_sheet.gd: who and what on this map can't be walked
## to, round everything that stands there. ship: how wide and long (tiles) the ship
## is you came in, as surface.gd _place_ship() sets it down.
static func lost(m: Dictionary, ship := Vector2(14, 22)) -> Array:
	const C := 8.0                             # a fine grid, three cells a tile
	var Gen = load("res://src/planets/surface_gen.gd")
	var w: int = Gen.W * 3
	var h: int = Gen.H * 3
	var shut := PackedByteArray()
	shut.resize(w * h)
	var c := ship_at(m.pads[0], ship.y * Gen.T)
	var ramp := c + Vector2(18, ship.y * 0.5 * Gen.T + 26.0)
	for r: Rect2 in m.solids + m.covers + [ship_box(c, ship)]:
		var q := r.grow_individual(7.0, 4.2, 7.0, 4.2)
		for y in range(maxi(0, ceili(q.position.y / C - 0.5)), mini(h, ceili(q.end.y / C - 0.5))):
			for x in range(maxi(0, ceili(q.position.x / C - 0.5)), mini(w, ceili(q.end.x / C - 0.5))):
				shut[y * w + x] = 1
	var from := Vector2i(ramp / C)
	var seen := PackedByteArray()
	seen.resize(w * h)
	if Gen.blocked_tile(m, from / 3):
		return ["the ramp itself %s" % str((ramp / Gen.T).round())]
	var line: Array = [from]
	seen[from.y * w + from.x] = 1
	var head := 0
	while head < line.size():
		var a: Vector2i = line[head]
		head += 1
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var b: Vector2i = a + d
			if b.x < 0 or b.y < 0 or b.x >= w or b.y >= h or seen[b.y * w + b.x] == 1 or shut[b.y * w + b.x] == 1:
				continue
			if a / 3 == b / 3 or Gen._walk_step(m, a / 3, b / 3):
				seen[b.y * w + b.x] = 1
				line.append(b)
	var near := func(p: Vector2, far: int) -> bool:
		var q := Vector2i(p / C)
		for y in range(maxi(0, q.y - far), mini(h, q.y + far + 1)):
			for x in range(maxi(0, q.x - far), mini(w, q.x + far + 1)):
				if seen[y * w + x] == 1:
					return true
		return false
	var out: Array = []
	for e in [["foe", m.foes.map(func(q): return q.p) + [m.boss_p], 1], ["survivor", m.survivors, 2], ["crate", m.crates.map(func(q): return q.p), 3], ["ore", m.ore.map(func(q): return q.p), 4], ["salvage", m.salvage.map(func(q): return q.p), 4]]:
		for p in e[1]:
			if not near.call(p, e[2]):
				out.append("%s %s" % [e[0], str((p / Gen.T).round())])
	return out

## Ramps between the terraces, so that every spot can be walked to from the foot
## of the biggest ship's ramp: none under its hull or behind what stands there.
static func ramps(m: Dictionary, rng: RandomNumberGenerator):
	var Gen = load("res://src/planets/surface_gen.gd")
	var c := ship_at(m.pads[0], BIGGEST.y * Gen.T)
	var was: PackedByteArray = m.block.duplicate()
	for r: Rect2 in m.solids + m.covers + [ship_box(c, BIGGEST).grow(10.0)]:
		var a := Vector2i((r.position / Gen.T - Vector2(0.4, 0.4)).round())      # tiles whose middle it covers
		var b := Vector2i((r.end / Gen.T + Vector2(0.4, 0.4)).round())
		for y in range(maxi(0, a.y), mini(Gen.H, b.y)):
			for x in range(maxi(0, a.x), mini(Gen.W, b.x)):
				m.block[y * Gen.W + x] = 1
	Gen._ramps(m, rng, c + Vector2(18, BIGGEST.y * 0.5 * Gen.T + 26.0))
	m.block = was

## The solid part of a ship of `size` (tiles) that stands at c.
static func ship_box(c: Vector2, size: Vector2) -> Rect2:
	var Gen = load("res://src/planets/surface_gen.gd")
	return Rect2(c - Vector2(size.x * 0.38, size.y * 0.44) * Gen.T, Vector2(size.x * 0.76, size.y * 0.86) * Gen.T)

## Where a ship `long` (world units) stands on a bare landing patch: far enough
## up for its ramp to come down on the map.
static func ship_at(pad: Dictionary, long: float) -> Vector2:
	var Gen = load("res://src/planets/surface_gen.gd")
	var c: Vector2 = pad.c
	if bool(pad.get("bare", false)):
		c.y = minf(c.y, (Gen.H - Gen.EDGE - 2) * Gen.T - long * 0.5 - 28.0)
	return c

## People, loot and parts that stand inside something solid.
static func adrift(m: Dictionary) -> Array:
	var out: Array = []
	for e in [["foe", m.foes.map(func(q): return q.p) + [m.boss_p]], ["survivor", m.survivors], ["crate", m.crates.map(func(q): return q.p)], ["salvage", m.salvage.map(func(q): return q.p)]]:
		for p in e[1]:
			for r in m.solids:
				if (r as Rect2).has_point(p) and not (r as Rect2).get_center().is_equal_approx(p):
					out.append("%s %s" % [e[0], str((p / 24.0).round())])
	return out
