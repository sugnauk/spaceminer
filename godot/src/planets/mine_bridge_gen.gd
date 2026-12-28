extends RefCounted
## The ground of the Kettle Bridge on Steadfast (tools/content.py SITES, `plan`
## "span"): a canyon from the north edge of the map to the south, and one stone
## bridge over it from east to west. You land in the east, where the miners wait;
## the gate and the mine are in the west. surface_gen.gd calls plan(), levels()
## and content(); what stands on it and who lives there is mine_bridge.gd.
## Facts for the scene:
##   m.deck    Rect2i, the roadway over the canyon
##   m.camp    Rect2i, the miners' ground at its east end
##   m.yard    Rect2i, the mine's ground at its west end

const Gen := preload("res://src/planets/surface_gen.gd")
const T := 24.0
const LEVEL := 4                 # both banks
const DECK := Rect2i(44, 46, 40, 9)
const CAMP := Rect2i(85, 40, 24, 18)
const YARD := Rect2i(12, 40, 31, 20)
const PAD := Vector2i(93, 64)
const BANK := 5                  # rows either side of the deck where the canyon's edge runs straight

static func plan(m: Dictionary, _site: Dictionary):
	m.nat_pre = PackedByteArray()
	m.nat_pre.resize(Gen.W * Gen.H)
	m.deck = DECK
	m.camp = CAMP
	m.yard = YARD
	Gen._landing_patch(m, Rect2i(PAD, Vector2i(24, 22)), LEVEL)
	m.bare = [CAMP.grow(1), YARD.grow(1), DECK.grow(3)]

## Where the canyon's west and east edge run at row y.
static func banks(nz: FastNoiseLite, y: int) -> Vector2:
	var off := maxf(0.0, maxf(DECK.position.y - BANK - y, y - DECK.end.y - BANK + 1))
	var k := smoothstep(0.0, 12.0, off)
	return Vector2(DECK.position.x - k * (nz.get_noise_1d(y * 1.0) * 9.0 + 1.5), DECK.end.x + k * (nz.get_noise_1d(y + 400.0) * 7.0 + 0.5))

static func levels(m: Dictionary, site: Dictionary):
	var nz := FastNoiseLite.new()
	nz.seed = int(site.get("seed", 1)) ^ 0x71c3
	nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	nz.frequency = 0.05
	for y in range(Gen.H):
		var b := banks(nz, y)
		var back := 13.0 + nz.get_noise_1d(y * 0.5 + 90.0) * 2.0
		for x in range(Gen.W):
			var l := LEVEL
			if y > back and x >= roundi(b.x) and x < roundi(b.y):
				l = 0
			elif y < 10.0 + nz.get_noise_1d(x + 900.0) * 3.0:
				l = Gen.MAX_LV
			m.lv[Gen.idx(x, y)] = l

static func content(m: Dictionary, _site: Dictionary, _rng: RandomNumberGenerator):
	m.span = {}
	for y in range(DECK.position.y, DECK.end.y):
		for x in range(DECK.position.x - 1, DECK.end.x + 1):
			m.span[Gen.idx(x, y)] = float(LEVEL)
	var mid := DECK.position.y + DECK.size.y / 2
	for q in [[Vector2i(DECK.end.x + 1, mid - 1), Vector2i(PAD.x + 9, mid - 1)], [Vector2i(PAD.x + 9, PAD.y + 1), Vector2i(PAD.x + 9, mid)], [Vector2i(YARD.position.x + 6, mid - 1), Vector2i(DECK.position.x - 2, mid - 1)]]:
		Gen._path(m, q[0], q[1], 3)
	m.boss_p = Vector2(DECK.position.x + 9, mid) * T
