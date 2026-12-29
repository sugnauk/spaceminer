extends RefCounted
## The ground beside a canyon (tools/content.py SITES, `canyon`): open
## country with a hole cut in it, tile for tile where canyon.py says its edge
## runs. surface_gen.gd calls plan(), levels() and content(); canyon.gd draws
## what is in the hole. Facts for the scene: m.canyon (which), m.rim (level).
## Theron Doukas (onfoot/duels/doukas.gd) fights in two places here:
##   m.arena     Rect2i, the cliff top. m.holes: the tiles of its way in
##   m.platform  {box: Rect2, c, r, gate: [Vector2i]}: a round floor out over the
##               drop, and the tiles that shut the walkway to it

const Gen := preload("res://src/planets/surface_gen.gd")
const Canyon := preload("res://src/planets/canyon.gd")
const RIM := 4
const T := 24.0
const PAD := Vector2i(102, 60)
const ARENA := Rect2i(69, 41, 26, 16)
const IN := [50, 51, 52, 53]                # rows of its way in, on the east side
const OUT := [47, 48, 49]                   # ... and of the walkway, on the west side
const FLOOR := Vector2(53.5, 48.5)          # the middle of the platform, in tiles
const ROUND := 10.0
const CAMP := Rect2i(100, 43, 18, 13)       # where the miners wait

static func hole(m: Dictionary, x: int, y: int) -> bool:
	return str(Canyon.read(m.canyon).hole[y])[x] == "#"

static func plan(m: Dictionary, site: Dictionary):
	m.nat_pre = PackedByteArray()
	m.nat_pre.resize(Gen.W * Gen.H)
	m.canyon = str(site.get("canyon", "kettle"))
	m.rim = RIM
	Gen._landing_patch(m, Rect2i(PAD, Vector2i(24, 22)), RIM)
	m.arena = ARENA
	m.camp = CAMP
	m.bare = [Rect2i(64, 38, 56, 22)]
	m.keep_off = [Rect2(64 * T, 38 * T, 56 * T, 22 * T)]
	m.clear = []
	for y in range(Gen.H):                     # nothing stands in the hole, a row at a time
		var row: String = Canyon.read(m.canyon).hole[y]
		if row.contains("#"):
			var r := Rect2i(row.find("#") - 1, y, row.rfind("#") - row.find("#") + 3, 1)
			m.bare.append(r)
			m.clear.append(r)
			m.keep_off.append(Rect2(Vector2(r.position) * T, Vector2(r.size) * T))

static func levels(m: Dictionary, site: Dictionary):
	var nz := FastNoiseLite.new()
	nz.seed = int(site.get("seed", 1)) ^ 0x71c3
	nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	nz.frequency = 0.05
	for y in range(Gen.H):
		for x in range(Gen.W):
			m.lv[Gen.idx(x, y)] = 0 if hole(m, x, y) else (Gen.MAX_LV if y < 11.0 + nz.get_noise_1d(x + 900.0) * 6.0 else RIM)

static func content(m: Dictionary, site: Dictionary, rng: RandomNumberGenerator):
	m.span = {}
	for y in range(int(FLOOR.y - ROUND) - 1, int(FLOOR.y + ROUND) + 2):
		for x in range(int(FLOOR.x - ROUND) - 1, ARENA.position.x):
			if on_floor(x, y):
				m.span[Gen.idx(x, y)] = float(RIM)
	m.holes = IN.map(func(y): return Vector2i(ARENA.end.x, y))
	m.platform = {"box": Rect2((FLOOR - Vector2.ONE * ROUND) * T, Vector2.ONE * ROUND * 2.0 * T), "c": FLOOR * T, "r": ROUND * T,
		"gate": OUT.map(func(y): return Vector2i(ARENA.position.x - 1, y))}
	if not site.get("after", false):
		_fence(m, rng)
	m.rooms.append(CAMP)
	m.boss_p = Vector2(ARENA.get_center()) * T
	Gen._path(m, Vector2i(PAD.x + 8, PAD.y + 1), Vector2i(PAD.x + 8, 51), 3)
	Gen._path(m, Vector2i(ARENA.position.x - 4, 48), Vector2i(PAD.x + 8, 51), 3)

## Is this tile the platform's, or the walkway's?
static func on_floor(x: int, y: int) -> bool:
	return Vector2(x + 0.5, y + 0.5).distance_to(FLOOR) < ROUND + 0.2 or x > int(FLOOR.x) and OUT.has(y)

## What closes the cliff top off: his own spears, set in the ground.
static func _fence(m: Dictionary, rng: RandomNumberGenerator):
	var a := Rect2(Vector2(ARENA.position) * T, Vector2(ARENA.size) * T)
	m.solids.append(Rect2(a.position - Vector2(T, T), Vector2(a.size.x + T * 2.0, T)))
	m.solids.append(Rect2(Vector2(a.position.x - T, a.end.y), Vector2(a.size.x + T * 2.0, T)))
	for q in [[a.end.x, IN], [a.position.x - T, OUT]]:
		var y0 := float(q[1][0]) * T
		var y1 := float(q[1][-1] + 1) * T
		m.solids.append(Rect2(q[0], a.position.y, T, y0 - a.position.y))
		m.solids.append(Rect2(q[0], y1, T, a.end.y - y1))
		for y in range(ARENA.position.y, ARENA.end.y, 2):
			var p := Vector2(float(q[0]) + T * 0.5, (y + 1.0) * T)
			if (p.y + T * 0.7 < y0 or p.y - T * 0.7 > y1) and not (q[0] < a.position.x and absf(p.y - (y0 + y1) * 0.5) < T * 3.0):    # a pillar of the old gate stands there
				Gen._prop(m, "vx_dk_fence_%d" % (rng.randi() % 2), p, PI * 0.5)
	for x in range(ARENA.position.x, ARENA.end.x, 2):
		for y in [a.position.y - T * 0.5, a.end.y + T * 0.5]:
			Gen._prop(m, "vx_dk_fence_%d" % (rng.randi() % 2), Vector2((x + 1.0) * T, y), 0.0)
