extends RefCounted
## The ground beside a canyon (tools/content.py SITES, `plan` "canyon"): open
## country with a hole cut in it, tile for tile where canyon.py says its edge
## runs. surface_gen.gd calls plan(), levels() and content(); canyon.gd draws
## what is in the hole. Facts for the scene: m.canyon (which), m.rim (level).

const Gen := preload("res://src/planets/surface_gen.gd")
const Canyon := preload("res://src/planets/canyon.gd")
const RIM := 4
const PAD := Vector2i(102, 60)

static func hole(m: Dictionary, x: int, y: int) -> bool:
	return str(Canyon.read(m.canyon).hole[y])[x] == "#"

static func plan(m: Dictionary, site: Dictionary):
	m.nat_pre = PackedByteArray()
	m.nat_pre.resize(Gen.W * Gen.H)
	m.canyon = str(site.get("canyon", "kettle"))
	m.rim = RIM
	Gen._landing_patch(m, Rect2i(PAD, Vector2i(24, 22)), RIM)
	m.bare = [Rect2i(71, 33, 30, 30)]
	m.clear = []
	for y in range(Gen.H):                     # nothing stands in the hole, a row at a time
		var row: String = Canyon.read(m.canyon).hole[y]
		if row.contains("#"):
			var r := Rect2i(row.find("#") - 1, y, row.rfind("#") - row.find("#") + 3, 1)
			m.bare.append(r)
			m.clear.append(r)

static func levels(m: Dictionary, site: Dictionary):
	var nz := FastNoiseLite.new()
	nz.seed = int(site.get("seed", 1)) ^ 0x71c3
	nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	nz.frequency = 0.05
	for y in range(Gen.H):
		for x in range(Gen.W):
			m.lv[Gen.idx(x, y)] = 0 if hole(m, x, y) else (Gen.MAX_LV if y < 11.0 + nz.get_noise_1d(x + 900.0) * 6.0 else RIM)

static func content(m: Dictionary, _site: Dictionary, _rng: RandomNumberGenerator):
	Gen._path(m, Vector2i(PAD.x + 8, PAD.y + 1), Vector2i(86, 48), 3)
	m.boss_p = Vector2(86, 48) * 24.0
