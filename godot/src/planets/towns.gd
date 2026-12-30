extends RefCounted
## Planet outposts with a plan of their own: which there are, how big, which of
## the big stores (flagship.gd) each has. An outpost that isn't listed yet
## still has the shared plan (surface_gen.gd _outpost) and all four stores.
##   towns/kit.gd                 drawing tools: areas, roads, decks, houses, pads
##   towns/<region>.gd            (outlands: more of the frontier's) the plans: <name>_land() shapes the ground,
##                                <name>_town() puts the place on it
## Models: outpost_homes.py (two houses a town), outpost_marks.py (landmarks), outpost_bridges.py;
## outpost_second.py, _third and _fourth have the houses and landmarks of later ones.
## outpost_fifth.py has those of towns/works.gd, with what each trade leaves about.
##   towns/bridges.gd             bridges you walk over, with what they cross in view below
## `about` is the first sentence of the outpost's description.

const Gen := preload("res://src/planets/surface_gen.gd")
const DIR := "res://src/planets/towns/"
const TOWNS := {
	"outpost_vulcan": {"in": "frontier", "size": Vector2i(112, 98), "stores": ["arms"],
		"about": "Ledges on the side of a live volcano, and a river of lava that turns the smithy's wheel."},
	"outpost_amethyst": {"in": "frontier", "size": Vector2i(116, 98), "stores": ["suits"],
		"about": "A town inside a split geode, built round the crystals at its heart."},
	"outpost_nyx": {"in": "frontier", "size": Vector2i(136, 104), "stores": ["yard"],
		"about": "A ship yard on the floor of a crater, with a great dish listening from its rim."},
	"outpost_helios": {"in": "frontier", "size": Vector2i(150, 112), "stores": ["yard", "arms"],
		"about": "A town on the lip of an open mine. The digger at the bottom never stops."},
	"outpost_oblivion": {"in": "frontier", "size": Vector2i(140, 104), "stores": ["food", "arms"],
		"about": "Clearings in a glowing forest, with paved paths between them. The oldest tree has houses round its trunk."},
	"outpost_hoarfrost": {"in": "concord", "size": Vector2i(112, 96), "stores": ["food", "suits"],
		"about": "Two halves of a town on either side of a crack in the ice, where a saw cuts blue blocks all day."},
	"outpost_ashfall": {"in": "rust", "size": Vector2i(116, 100), "stores": ["food"],
		"about": "Mud houses and awnings round the only water for days."},
	"outpost_oathstone": {"in": "rust", "size": Vector2i(136, 84), "stores": ["arms", "suits"],
		"about": "A clan town along a canyon road, by the chained stone where crews swear their oaths."},
	"outpost_tradewind": {"in": "traders", "size": Vector2i(144, 104), "stores": ["food", "yard"],
		"about": "Houses on stilts across a string of islands, with causeways between them and a lighthouse at the end."},
	"outpost_cryos": {"in": "frontier", "size": Vector2i(124, 98), "stores": ["food", "suits"],
		"about": "A railway town. The snow plough stands at the platform with steam up, waiting for the next fall."},
	"outpost_rime": {"in": "concord", "size": Vector2i(132, 100), "stores": ["yard", "arms"],
		"about": "A timber town in the bend of a frozen river. Logs slide down from the hills to a sawmill that never stops."},
	"outpost_glasswater": {"in": "concord", "size": Vector2i(120, 100), "stores": ["food", "arms"],
		"about": "Water gardens on three steps, with a glasshouse in the middle that is lit all night."},
	"outpost_tribune": {"in": "concord", "size": Vector2i(120, 104), "stores": ["arms", "suits"],
		"about": "A jungle town under a dam, on both banks of the river it lets through."},
	"outpost_shale": {"in": "rust", "size": Vector2i(136, 114), "stores": ["arms", "suits"],
		"about": "A five-sided fort, with a dry ditch round it and a siege gun nobody has fired in forty years."},
	"outpost_wakefall": {"in": "rust", "size": Vector2i(128, 94), "stores": ["yard"],
		"about": "A ship came down here and dug a furrow. The town lives in it, and off what is left of her."},
	"outpost_pyre": {"in": "rust", "size": Vector2i(124, 108), "stores": ["food", "yard"],
		"about": "A hill with a fire on top that ships steer by, and a road that winds up to it between the houses."},
	"outpost_slagheap": {"in": "rust", "size": Vector2i(124, 100), "stores": ["arms", "suits"],
		"about": "A works town between hills of slag. Conveyors add to them day and night."},
	"outpost_cradle": {"in": "vharr", "size": Vector2i(120, 100), "stores": ["arms"],
		"about": "A Vharr town wound like a shell round a cradle of ribs, where one great egg sleeps."},
	"outpost_halo": {"in": "frontier", "size": Vector2i(132, 108), "stores": ["food", "suits"],
		"about": "Rings of mirrors round a tower that is never dark. The whole town runs on what they catch."},
	"outpost_vesper": {"in": "frontier", "size": Vector2i(132, 104), "stores": ["yard", "suits"],
		"about": "Four long shelves going down to a lake, all facing the evening. The bells ring when the light goes."},
	"outpost_lyceum": {"in": "concord", "size": Vector2i(128, 106), "stores": ["food", "yard"],
		"about": "A college town laid out with a ruler, two long pools and an avenue up to the observatory."},
	"outpost_coffer": {"in": "concord", "size": Vector2i(132, 104), "stores": ["yard", "suits"],
		"about": "A bank vault on an island in a moat, with three bridges and somebody watching each of them."},
	"outpost_redmarch": {"in": "rust", "size": Vector2i(136, 106), "stores": ["food", "yard"],
		"about": "Strips of red grain on every side, and a windmill on the hill that grinds it."},
	"outpost_bellows": {"in": "rust", "size": Vector2i(124, 102), "stores": ["arms", "food"],
		"about": "Two great bellows pump gas out of the mire, and pipes carry it to flares that never go out."},
	"outpost_coldwake": {"in": "rust", "size": Vector2i(124, 104), "stores": ["food"],
		"about": "A fishing harbour that froze shut, with the last trawler still beside the pier."},
	"outpost_lamplight": {"in": "traders", "size": Vector2i(136, 104), "stores": ["arms", "suits"],
		"about": "One long road over open water, lit from end to end so that nobody steps off it."},
	"outpost_carapace": {"in": "vharr", "size": Vector2i(128, 110), "stores": ["arms", "food"],
		"about": "A Vharr town between the plates of a shell so old that nobody knows what wore it."},
	"outpost_brimstone": {"in": "rust", "size": Vector2i(122, 104), "stores": ["arms"],
		"about": "Hot springs run down a hillside from pool to pool, with an old bath house over the first of them."},
	"outpost_rivet": {"in": "rust", "size": Vector2i(134, 110), "stores": ["yard", "suits"],
		"about": "Round steel decks on the open sand, joined by bridges, and the press that riveted every one of them."},
	"outpost_tempest": {"in": "outlands", "size": Vector2i(128, 106), "stores": ["arms", "yard"],
		"about": "The streets follow a lightning strike that melted the ground to glass. The coil at the top is waiting for the next."},
	"outpost_paradox": {"in": "outlands", "size": Vector2i(132, 110), "stores": ["arms", "yard"],
		"about": "Two halves curled round each other, each house with its double across the stream, and a ring with only one side."},
	"outpost_pithead": {"in": "outlands", "size": Vector2i(126, 104), "stores": ["food"],
		"about": "Three deep wells in the desert, rows of pitmen's houses, and two wheels that never stop winding."},
	"outpost_severance": {"in": "outlands", "size": Vector2i(134, 104), "stores": ["arms"],
		"about": "A company wall with one gate in it. Neat blocks on one side, and on the other everybody who was let go."},
	"outpost_driftbone": {"in": "outlands", "size": Vector2i(134, 112), "stores": ["arms", "food"],
		"about": "A pottery town on a world with no sun. The kilns burn day and night, and half the plates in the region came out of them."},
	"outpost_chorus": {"in": "vharr", "size": Vector2i(126, 106), "stores": ["arms", "suits"],
		"about": "A Vharr fishing camp round a black lagoon, with lift nets, reed beds and a smokehouse. It is named for what croaks there at dusk."},
	"outpost_lattice": {"in": "vharr", "size": Vector2i(132, 108), "stores": ["arms", "yard"],
		"about": "A Vharr town laid out like comb, every street the wall of a cell, round a tower of lit wax."},
	"outpost_clinker": {"in": "works", "size": Vector2i(130, 104), "stores": ["arms", "yard"],
		"about": "A cement town. The kiln is as long as a street, it has not stopped turning in years, and everything is a little grey."},
	"outpost_coldlamp": {"in": "works", "size": Vector2i(134, 104), "stores": ["yard"],
		"about": "A bush pilots' airfield in the snow, with lamps down both sides of the runway and coffee on in the tower."},
	"outpost_scaffold": {"in": "works", "size": Vector2i(124, 102), "stores": ["food"],
		"about": "Peat cutters' houses on legs. They cut the bog in long straight rows and press it into fuel for half the system."},
	"outpost_hollowsong": {"in": "works", "size": Vector2i(130, 106), "stores": ["food", "yard"],
		"about": "Vharr dyers live here, among stone vats of every colour and long cloths hung out to dry."},
	"outpost_null": {"in": "works", "size": Vector2i(130, 104), "stores": ["suits", "food"],
		"about": "Nothing grows on this world but what is under glass here: tunnel after tunnel of greens, lit all night."},
	"outpost_payday": {"in": "works", "size": Vector2i(126, 104), "stores": ["suits", "food"],
		"about": "A date plantation, every row with its own water, and a packing house in the shade of its arches."},
	"outpost_tongs": {"in": "works", "size": Vector2i(132, 104), "stores": ["food", "yard"],
		"about": "A wool station. The woolbacks come in off the badlands to be shorn, and the bales go out on the next ship."},
	"outpost_scoria": {"in": "makers", "size": Vector2i(130, 106), "stores": ["suits", "yard"],
		"about": "A quarry town. Half the hill has been cut into blocks and sent away, and the saw starts at six."},
	"outpost_emberlode": {"in": "makers", "size": Vector2i(130, 106), "stores": ["suits", "food"],
		"about": "Hot ground, seven deep wells and two turbines. What heat is left over goes to the glasshouses."},
	"outpost_soot": {"in": "makers", "size": Vector2i(128, 106), "stores": ["suits"],
		"about": "Charcoal burners. Somebody sits up with the clamps every night, because one that flares is a month's work gone."},
	"outpost_weld": {"in": "makers", "size": Vector2i(130, 106), "stores": ["arms", "food"],
		"about": "Chain and anchors for every hull too poor to have better. The hammer can be heard from orbit, they say."},
	"outpost_hullmark": {"in": "makers", "size": Vector2i(130, 106), "stores": ["suits", "food"],
		"about": "A freight yard in the snow. The crane never stops, and neither do the arguments at the weighbridge."},
	"outpost_echo": {"in": "makers", "size": Vector2i(130, 106), "stores": ["suits", "yard"],
		"about": "Three red and white towers and a hall of humming racks. Every call for three systems goes through here."},
	"outpost_shard": {"in": "makers", "size": Vector2i(130, 110), "stores": ["arms", "food"],
		"about": "A vineyard on long shelves that face the light. The press house bell means lunch, and nothing else."},
	"outpost_tailings": {"in": "lasts", "size": Vector2i(130, 106), "stores": ["arms", "suits"],
		"about": "A washing camp that lives off what the old mine threw away. The waste goes over the riffles again, and pays better than the first time."},
	"outpost_cutpurse": {"in": "lasts", "size": Vector2i(130, 110), "stores": ["arms", "yard"],
		"about": "A night market with a town round it. The hall never shuts, and nobody asks where the stock came from."},
	"outpost_whitewake": {"in": "lasts", "size": Vector2i(130, 108), "stores": ["suits", "yard"],
		"about": "Hauliers who run tracked trains over the ice. The bays are heated, because a cold engine stays where it is."},
	"outpost_mandible": {"in": "lasts", "size": Vector2i(130, 112), "stores": ["suits", "yard"],
		"about": "Vharr rope makers. The walk is as long as the longest rope they sell, and ships ask for longer ones every year."},
	"outpost_shardveil": {"in": "lasts", "size": Vector2i(130, 108), "stores": ["suits", "food"],
		"about": "Vharr tappers in a wood they planted themselves. The resin seals hulls, and everybody here smells of it."},
	"outpost_tidecaul": {"in": "lasts", "size": Vector2i(128, 106), "stores": ["suits"],
		"about": "Vharr mushroom growers. Three kinds, on logs under dark cloth, picked before breakfast."},
}
## What roads and yards are laid with (shaders/yard_stone.gdshaderinc): kind (1 raked gravel with
## edging stones, 2 cobbles, 3 bricks laid zigzag, 4 boards, 5 basalt columns, 6 hull plates,
## 7 bricks in rows, 8 scales of shell, 9 pebbles in waves, 10 ends of logs,
## 11 sand melted to glass, 12 comb, 13 tread plate), three
## tones and what lies in the joints (rows of voxlib.MATERIALS). Not here: plain slabs.
const PAVES := {
	"vulcan": [2, 135, 35, 6, 137],
	"hoarfrost": [1, 37, 128, 36, 126],
	"tradewind": [4, 152, 153, 141, 142],
	"nyx": [5, 133, 129, 7, 135],
	"helios": [6, 69, 45, 8, 124],
	"amethyst": [1, 133, 129, 172, 126],
	"ashfall": [3, 152, 153, 152, 124],
	"oblivion": [4, 153, 34, 153, 35],
	"oathstone": [2, 69, 153, 152, 124],
	"cryos": [4, 34, 33, 36, 126],
	"rime": [4, 141, 153, 142, 142],
	"glasswater": [1, 128, 60, 129, 126],
	"tribune": [2, 36, 33, 129, 138],
	"shale": [3, 140, 140, 60, 124],
	"wakefall": [6, 7, 8, 69, 135],
	"pyre": [5, 135, 34, 6, 137],
	"slagheap": [7, 45, 69, 152, 35],
	"cradle": [8, 6, 35, 34, 9],
	"halo": [9, 128, 60, 68, 135],
	"vesper": [10, 152, 153, 142, 35],
	"lyceum": [3, 180, 36, 178, 126],
	"coffer": [9, 60, 149, 68, 124],
	"redmarch": [2, 45, 69, 153, 124],
	"bellows": [4, 153, 69, 153, 35],
	"coldwake": [4, 149, 152, 36, 126],
	"lamplight": [7, 45, 69, 150, 35],
	"carapace": [8, 45, 69, 60, 56],
	"brimstone": [1, 68, 103, 67, 125],
	"rivet": [13, 69, 45, 8, 7],
	"tempest": [11, 192, 201, 163, 194],
	"paradox": [3, 180, 173, 172, 171],
	"pithead": [1, 135, 35, 135, 152],
	"severance": [3, 36, 33, 129, 138],
	"driftbone": [3, 45, 69, 153, 35],
	"chorus": [4, 153, 141, 152, 142],
	"lattice": [12, 171, 170, 60, 67],
	"clinker": [7, 129, 119, 126, 117],
	"coldlamp": [13, 6, 117, 5, 126],
	"scaffold": [4, 153, 141, 153, 142],
	"hollowsong": [9, 210, 60, 36, 178],
	"null": [13, 117, 118, 119, 135],
	"payday": [3, 148, 149, 140, 124],
	"tongs": [1, 152, 69, 153, 125],
	"scoria": [2, 128, 36, 106, 135],
	"emberlode": [7, 45, 69, 56, 135],
	"soot": [10, 141, 153, 142, 95],
	"weld": [3, 5, 77, 76, 135],
	"hullmark": [13, 129, 119, 128, 117],
	"echo": [9, 168, 195, 60, 201],
	"shard": [2, 148, 149, 60, 127],
	"tailings": [4, 149, 148, 152, 141],
	"cutpurse": [2, 119, 118, 76, 9],
	"whitewake": [1, 119, 129, 117, 135],
	"mandible": [9, 60, 149, 210, 125],
	"shardveil": [10, 141, 153, 211, 142],
	"tidecaul": [8, 210, 149, 60, 211],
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
	m.span = {}              # tile -> level of the bridge over it (towns/bridges.gd)
	m.bridges = []
	m.vents = []
	m.field = Rect2i()
	if PAVES.has(_name(site)):
		m.stone = PAVES[_name(site)]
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
		var z: float = ((Gen.BASE_H + float(k.up) * Gen.LEVEL_H) * Gen.VOX if k.has("up") else s.ground_lift(p)) + float(k.get("z", 0.0))
		if k.has("model"):
			var n := int(k.get("n", 1))
			var nm := str(k.model) + ("_%d" % posmod(int(s.t * float(k.fps)) + int(k.get("ph", 0)), n) if n > 1 else "")
			var ord := p.y + float(k.get("order", 0.0))
			s.moves.put_whole(v, nm, p, float(k.get("a", 0.0)), float(k.sc), Color(0, 0, 0, 1), z, ord)
		if k.has("light"):
			var q := p
			if k.has("sweep"):               # a lamp that goes round
				q += Vector2.from_angle(s.t * 0.7) * float(k.sweep)
			v.add_light(q, z + float(k.get("high", 40.0)), float(k.get("r", 160.0)), Color(str(k.light)), float(k.get("e", 1.0)) * (0.92 + 0.08 * sin(s.t * 7.0)))

## What the bridges throw on the water, ice or lava below them.
static func shade(s, ci: CanvasItem):
	for b in s.map.get("bridges", []):
		var l: PackedVector2Array = b.l
		var r: PackedVector2Array = b.r
		for i in range(l.size() - 1):
			if s.visible_at(l[i], 120.0):
				var down := Vector2(12, 22 - (Gen.BASE_H + float(b.under) * Gen.LEVEL_H) * Gen.VOX * s.vox.view_tan)
				ci.draw_primitive(PackedVector2Array([l[i] + down, l[i + 1] + down, r[i + 1] + down, r[i] + down]), [Color(0, 0, 0, 0.38)], [])      # (a polygon fails where a step is folded)

# ------------------------------------------------------ how far things are

## Tiles walked from the ship to every tile (diagonals count 1.41). Slow: for
## the tests and tools/town_sheet.gd, which keep a town's walks short.
static func steps(m: Dictionary) -> PackedFloat32Array:
	var far := PackedFloat32Array()
	far.resize(Gen.W * Gen.H)
	far.fill(INF)
	var from := Gen.tile_of(m.spawn)
	far[Gen.idx(from.x, from.y)] = 0.0
	var edge: Array = [from]
	while not edge.is_empty():
		var next: Array = []
		for t in edge:
			var d := far[Gen.idx(t.x, t.y)]
			for s in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]:
				var n: Vector2i = t + s
				if n.x < 1 or n.y < 1 or n.x >= Gen.W - 1 or n.y >= Gen.H - 1:
					continue
				var c := d + (1.0 if s.x == 0 or s.y == 0 else 1.414)
				if c >= far[Gen.idx(n.x, n.y)] - 0.01:
					continue
				if s.x != 0 and s.y != 0:
					if not (Gen._walk_step(m, t, t + Vector2i(s.x, 0)) and Gen._walk_step(m, t + Vector2i(s.x, 0), n)):
						continue
				elif not Gen._walk_step(m, t, n):
					continue
				far[Gen.idx(n.x, n.y)] = c
				next.append(n)
		edge = next
	return far

static func away(far: PackedFloat32Array, p: Vector2) -> float:
	var best := INF
	for d in [Vector2(0, 24), Vector2(0, -24), Vector2(30, 0), Vector2(-30, 0)]:
		var t := Gen.tile_of(p + d)
		best = minf(best, far[Gen.idx(t.x, t.y)])
	return best
