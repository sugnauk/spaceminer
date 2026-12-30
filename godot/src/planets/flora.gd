extends RefCounted
## Plants. Two halves:
##
##   * static, called by surface_gen.gd last of all: grow() plants open ground
##     with the biome's trees (in groves), undergrowth and ground cover
##     (m.flora, m.cover); greens() puts tubs of the planet's own trees,
##     hedges, hanging baskets and lily ponds into the capitals
##     wherever there is room, whatever the city's layout. Both have their own
##     random numbers, so sites keep their layout, foes and loot;
##   * one instance per scene (surface.gd `flora`): draws what stands, bucketed
##     by map chunk, nudges people round the trunks, and parts the grass (SOFT)
##     round whoever walks through it, you, people and animals. Where they went
##     it stays down for a while, as it does after a shot, a blast, a giant or a
##     vehicle (lay(), gust(), struck(); pressed.gd remembers it).
##
## What is lower than your knees costs nothing per frame: it is baked into the
## ground with its shade (terrain.gd `cover`).

const Gen := preload("res://src/planets/surface_gen.gd")
const Boxes := preload("res://src/planets/boxes.gd")
const Biomes := preload("res://src/planets/biomes.gd")
const Lively := preload("res://src/art/lively.gd")
const Packed := preload("res://src/art/packed_tex.gd")
const Meadow := preload("res://src/planets/meadow.gd")
const Pressed := preload("res://src/planets/pressed.gd")
const T := 24.0
const CHUNK := 16
## Undergrowth low enough to bake into the ground with the cover.
const LOW := ["fern", "heath", "heath_v2", "lichen", "lichen_v2", "agave", "shards"]
## Shade under each kind: trunk radius, then the crown's radius, the height of
## its underside and its thickness, in world-grid voxels (the trunk radius also
## stops walkers, as world units). No crown: a plain post.
const TREES := {
	"vx_ter_tree_0": [6.0, 17.0, 26.0, 18.0], "vx_ter_tree_1": [5.0, 14.0, 10.0, 40.0], "vx_fl_birch": [4.0, 12.0, 24.0, 20.0], "vx_fl_acacia": [5.0, 24.0, 28.0, 8.0], "vx_fl_dead": [5.0, 7.0, 20.0, 18.0],
	"vx_fl_willow": [6.0, 18.0, 16.0, 24.0], "vx_fl_palm": [4.0, 17.0, 34.0, 8.0], "vx_fl_jungle": [8.0, 21.0, 36.0, 20.0], "vx_fl_bamboo": [8.0, 9.0, 14.0, 34.0],
	"vx_fl_cactus": [6.0, 0.0, 0.0, 34.0], "vx_fl_cactus_v2": [9.0, 0.0, 0.0, 9.0], "vx_fl_yucca": [4.0, 11.0, 20.0, 12.0], "vx_fl_ironwood": [5.0, 13.0, 14.0, 34.0],
	"vx_fl_ember": [5.0, 7.0, 20.0, 18.0], "vx_fl_shroom": [5.0, 16.0, 32.0, 10.0], "vx_fl_spore": [6.0, 7.0, 20.0, 18.0], "vx_fl_snowpine": [5.0, 15.0, 8.0, 44.0],
	"vx_fl_crystal": [9.0, 0.0, 0.0, 38.0], "vx_fl_crystal_v2": [8.0, 0.0, 0.0, 20.0], "vx_fl_lumen": [5.0, 15.0, 36.0, 10.0]}
const HARD := {"log": 9.0, "vx_ter_bush": 4.0}      # undergrowth you walk round
const TUB_Z := 10.5
## Soft enough to part round whoever walks through it: how far it gives.
const SOFT := {"vx_fl_tallgrass": 1.0, "vx_fl_reeds": 0.85, "vx_fl_bloom": 0.8, "vx_fl_fern": 0.8, "vx_fl_broad": 0.6, "vx_ter_grass": 0.9, "vx_ter_bush": 0.3, "vx_fl_tubes": 0.35, "vx_fl_heath": 0.4}
const REACH := 21.0              # how near a walker's feet push it over
const BEND := 0.95               # how far its top goes over for its height
const PRESS := 0.42              # how much of its height goes, right under a foot
const RISE := 1.5                # how fast it stands up again (most of it in a second and a half)
## What stays behind whoever passes: [how wide, how flat it is laid (and so for how long)].
const WALKED := [15.0, 0.42]
const RAN := [19.0, 0.72]
const SLID := [25.0, 0.95]
const DROVE := [30.0, 0.95]
const SHOT := [14.0, 0.55]
const FAST := 135.0              # wu a second: this is running
const STEP := 9.0                # wu between two looks at where somebody went
const LEAF := ["vx_fl_snip", "vx_fl_snip_v2"]

# =================================================================== the map

## The entry of `table` for a model, whatever its variant.
static func kind_of(table: Dictionary, nm: String) -> Variant:
	if table.has(nm):
		return table[nm]
	for cut in ["_v2", "_v3"]:
		if nm.ends_with(cut):
			return table.get(nm.trim_suffix(cut))
	return null

## What an old scatter prop is in this country: its own tree for a tree.
static func native(land: Dictionary, nm: String, p: Vector2) -> String:
	if str(land.name) == "Meadow" or not nm in ["vx_ter_tree_0", "vx_ter_tree_1", "vx_ter_bush", "vx_ter_grass"]:
		return nm
	var u := fposmod(p.x * 0.137 + p.y * 0.291, 1.0)
	if nm == "vx_ter_grass":
		return Biomes.model(str(land.cover[int(u * land.cover.size())]))
	return Biomes.model(str(Biomes.pick(land.trees if nm != "vx_ter_bush" else land.under, u)[0]))

## Where plants may go: 0 anything, 1 low cover only, 2 nothing, 3 only the flowers of a meadow.
static func _ground(m: Dictionary) -> PackedByteArray:
	var W: int = Gen.W
	var H: int = Gen.H
	var b := PackedByteArray()
	b.resize(W * H)
	var lv: PackedByteArray = m.lv
	var surf: PackedByteArray = m.surf
	var ramp: PackedByteArray = m.ramp
	var nat: PackedByteArray = m.nat
	for y in range(H):
		for x in range(W):
			var i := y * W + x
			if y < Gen.RIDGE + 2 or y > H - 2 or x < 1 or x > W - 2 or m.block[i] != 0 or ramp[i] != 0 or surf[i] != Gen.SURF_GROUND or nat[i] > Gen.NAT_SHELF:
				b[i] = 2
			elif lv[i] != lv[i + 1] or lv[i] != lv[i - 1] or lv[i] != lv[i + W] or lv[i] != lv[i - W]:
				b[i] = 2
			elif nat[i] != nat[i + 1] or nat[i] != nat[i - 1] or nat[i] != nat[i + W] or nat[i] != nat[i - W] or ramp[i + 1] + ramp[i - 1] + ramp[i + W] + ramp[i - W] > 0:
				b[i] = 1
	var mark := func(r: Rect2i, k: int):
		for y in range(maxi(0, r.position.y), mini(H, r.end.y)):
			for x in range(maxi(0, r.position.x), mini(W, r.end.x)):
				b[y * W + x] = maxi(b[y * W + x], k)
	var tiles := func(r: Rect2) -> Rect2i:
		var a := Gen.tile_of(r.position)
		return Rect2i(a, Gen.tile_of(r.end) - a + Vector2i.ONE)
	for pd in m.pads:
		mark.call((pd.r as Rect2i).grow(4), 2)
	if str(m.kind) == "den":
		mark.call(m.field, 1 if str(m.get("beast", "")) in ["hill", "stilt"] else 3 if Meadow.fits(m) else 2)        # bare: the beast keeps it so, or there are flowers (3)
	if m.has("arena"):
		mark.call(m.arena, 2)         # a boss fights here: nothing over the marks on the floor
	for r in m.get("bare", []):
		mark.call(r, 1)               # a village: nothing tall inside its wall
	for r in m.get("keep_off", []):
		mark.call(tiles.call(r), 1)   # nobody vaults into a tree (ground_rows.gd)
	for r in m.get("clear", []):
		mark.call(r, 2)               # trodden down to the grass
	for q in m.get("road", []):
		mark.call(Rect2i(q, Vector2i.ONE).grow(1), 2)          # nothing hangs over it either
	if m.has("plot"):
		mark.call((m.plot as Rect2i).grow(1), 2)
	for r in m.solids + m.covers:
		mark.call(tiles.call((r as Rect2)), 2)
		mark.call(tiles.call((r as Rect2).grow(16.0)), 1)
	for pr in m.props:
		mark.call(Rect2i(Gen.tile_of(pr[1]), Vector2i.ONE), 1)
	for p in Gen.wild_depth()._points(m):
		mark.call(Rect2i(Gen.tile_of(p), Vector2i.ONE).grow(1), 1)
	if m.has("spawn"):
		mark.call(Rect2i(Gen.tile_of(m.spawn), Vector2i.ONE).grow(3), 1)
	return b

static func grow(m: Dictionary, site: Dictionary):
	var land := Biomes.of(site)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(site.get("seed", 1)) ^ 0x6f1a
	var W: int = Gen.W
	var b := _ground(m)
	m.flora = []
	m.cover = []
	for pr in m.props:              # what the old scatter put up is this country's own
		pr[0] = native(land, pr[0], pr[1])
	var nz := FastNoiseLite.new()
	nz.seed = rng.randi()
	nz.frequency = 0.055
	nz.fractal_octaves = 2
	# a site's own yard is kept clearer than the country round it
	var yard := PackedByteArray()
	yard.resize(b.size())
	for st in m.stamps:
		var r: Rect2i = st.r
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				yard[y * W + x] = 1
	var tree := float(land.tree)
	var bush := float(land.bush)
	var low := float(land.low)
	var gullies := {}
	for r in m.get("gullies", []):
		for q in r:
			gullies[q] = true
	var wet: bool = land.get("fish", false)
	for y in range(Gen.RIDGE + 2, Gen.H - 1):
		for x in range(1, W - 1):
			var i := y * W + x
			var k := b[i]
			if k >= 2:
				if wet and gullies.has(Vector2i(x, y)) and rng.randf() < 0.13:
					m.cover.append(["vx_fl_c_pads" if rng.randf() < 0.5 else "vx_fl_c_pads_v2", _in(rng, x, y), rng.randf() * TAU, rng.randf_range(0.8, 1.2)])
				continue
			var n := nz.get_noise_2d(x, y)
			var open: float = 0.4 if yard[i] == 1 else 1.0
			var grove := clampf(0.5 + n * 2.6, 0.08, 1.7) * open
			if k == 0 and rng.randf() < tree * grove:
				var e: Array = Biomes.pick(land.trees, rng.randf())
				var nm := str(e[0])
				_plant(m, rng, nm, _in(rng, x, y))
				for dy in range(-1, 2):             # room for its crown
					for dx in range(-1, 2):
						b[i + dy * W + dx] = maxi(b[i + dy * W + dx], 1)
				continue
			# undergrowth likes the edges of the groves, wild ground its thickets
			if k == 0 and rng.randf() < bush * clampf(1.0 - absf(n) * 2.2 + maxf(0.0, n) * 2.0, 0.2, 1.4) * open:
				var u := str(Biomes.pick(land.under, rng.randf())[0])
				var at := _in(rng, x, y)
				var sc := rng.randf_range(0.85, 1.3)
				if u in LOW:
					m.cover.append([Biomes.model(u), at, rng.randf() * TAU, sc])
				else:
					_plant(m, rng, Biomes.model(u), at)
			if rng.randf() < low * (0.55 + 0.45 * grove):
				m.cover.append([Biomes.model(str(land.cover[rng.randi() % land.cover.size()])), _in(rng, x, y), rng.randf() * TAU, rng.randf_range(0.8, 1.35)])

	if str(m.kind) == "den" and str(m.get("beast", "")) == "hill":
		_long_grass(m, land, rng, nz, b)
	if Meadow.fits(m):
		Meadow.grow(m, b, int(site.get("seed", 1)))

## Long grass in drifts over a Hillback's plain. It goes flat where it runs.
static func _long_grass(m: Dictionary, land: Dictionary, rng: RandomNumberGenerator, nz: FastNoiseLite, b: PackedByteArray):
	var f := Rect2(m.field)
	for i in range(1500):
		var p := f.position + f.size * Vector2(rng.randf(), rng.randf())
		if m.has("road") and b[int(p.y) * Gen.W + int(p.x)] >= 2:      # its home: not on the road, nor in a tent
			continue
		if nz.get_noise_2d(p.x * 1.6 + 300.0, p.y * 2.2) > 0.02 - (0.12 if p.y < f.position.y + 7.0 or p.y > f.end.y - 7.0 else 0.0):
			_plant(m, rng, Biomes.model("tallgrass" if rng.randf() < 0.6 else "tallgrass_v2"), p * T)

static func _plant(m: Dictionary, rng: RandomNumberGenerator, nm: String, p: Vector2):
	var c := rng.randi() % CUTS
	m.flora.append([nm, p, cut_of(nm, c)[0], c])

static func _in(rng: RandomNumberGenerator, x: int, y: int) -> Vector2:
	return Vector2(x + rng.randf_range(0.2, 0.8), y + rng.randf_range(0.2, 0.8)) * T

# ---------------------------------------------------------------- the cities

## Planting for a capital: tried all over the open deck, set only where there
## is room to walk round it. `avoid`: rects that must stay clear.
static func greens(m: Dictionary, site: Dictionary, avoid: Array):
	var land := Biomes.of(site)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(site.get("seed", 1)) ^ 0x2b7d
	m.beds = []
	var port := str(m.get("district", "")) == "port"
	var y1: float = 45.0 if port else Gen.H - 14.0            # nothing grows on the apron
	var trees: Array = land.trees if not (land.trees as Array).is_empty() else Biomes.LANDS.woodland.trees
	for pass_i in range(4):
		var left: int = [4, 44, 34, 30][pass_i]
		for i in range(700):
			if left <= 0:
				break
			var was: int = m.beds.size()
			var p := Vector2(rng.randf_range(6.0, Gen.W - 6.0), rng.randf_range(Gen.RIDGE + 6.0, y1)) * T
			var v2 := "_v2" if rng.randf() < 0.5 else ""
			match pass_i:
				0:
					if _room(m, avoid, p, Vector2(92, 58)):
						_bed(m, "vx_fl_pond", p, Vector2(90, 56))
						m.lamps.append(p)
				1:
					if _room(m, avoid, p, Vector2(32, 28)):
						_bed(m, "vx_fl_tub", p, Vector2(30, 27))
						var e: Array = Biomes.pick(trees, rng.randf())
						Gen._prop(m, str(e[0]), p, rng.randf_range(-0.3, 0.3), rng.randf_range(0.6, 0.78))
						m.props[-1].append(p.y + 0.3)
						m.props[-1].append(TUB_Z)
				2:
					if _room(m, avoid, p, Vector2(76, 22)):
						_bed(m, "vx_fl_hedge" + v2, p, Vector2(74, 20))
				3:
					if _room(m, avoid, p, Vector2(12, 12)):
						_bed(m, "vx_fl_basket", p, Vector2(8, 8))
						if left % 3 == 0:
							m.lamps.append(p + Vector2(0, 8))
			left -= m.beds.size() - was

static func _bed(m: Dictionary, nm: String, p: Vector2, solid: Vector2):
	Gen._prop(m, nm, p, 0.0, 1.0, solid)
	m.beds.append(p)

const GAP := 18.0                # left clear all round, enough to walk through

static func _room(m: Dictionary, avoid: Array, p: Vector2, size: Vector2) -> bool:
	var box := Rect2(p - size * 0.5, size).grow(GAP)
	# level deck all the way under it and round it
	var a := Gen.tile_of(box.position)
	var z := Gen.tile_of(box.end)
	var lv: int = m.lv[Gen.idx(a.x, a.y)]
	for y in range(a.y, z.y + 1):
		for x in range(a.x, z.x + 1):
			var i := Gen.idx(x, y)
			if m.lv[i] != lv or m.ramp[i] != 0 or m.block[i] != 0 or not int(m.surf[i]) in [Gen.SURF_GROUND, Gen.SURF_PLAZA]:
				return false
	return not (Boxes.hit(avoid, box) or Boxes.hit(m.solids, box) or Boxes.hit(m.covers, box))

# ================================================================= the scene

var sc                           # the surface scene
var land: Dictionary
var by := {}                     # chunk -> [[model, p, cut, scale, lift, how soft, its lean, how flat, its square, fore]]
var trunks := {}                 # tile -> [[p, radius]]
var kinds := {}                  # the models among them
var trees := {}                  # ... that are trees
var feet := {}                   # tile -> [[p, how wide]] of who is walking about this frame
var was_t := 0.0
var laid: Pressed = null         # what lies flat; none in a city, or where nothing bends
var turf := PackedByteArray()    # per tile: 1 = low grass that is part of the ground's picture (liquid.gdshader combs it flat)
var sent := -1.0                 # when that shader last got the picture, and until when it needs one
var until := -1.0
var soft_at := {}                # tile -> true: something soft grows there or right beside it
var awake := {}                  # chunk -> until when anything lies flat in it; the others aren't asked
var winds := PackedVector4Array()
var mine := {}                   # your own last step, and the mech's
var suit := {}
var hiding := false              # one stands between the camera and the player

func _init(scene):
	sc = scene
	land = Biomes.of(sc.site)

func build():
	Lively.setup()
	for e in sc.map.get("flora", []):
		var p: Vector2 = e[1]
		var c := Vector2i(floori(p.x / (CHUNK * T)), floori(p.y / (CHUNK * T)))
		var soft: Variant = kind_of(SOFT, e[0])
		if not by.has(c):
			by[c] = []
		if soft != null and laid == null and str(sc.map.kind) != "city":
			laid = Pressed.new(Rect2(0, 0, Gen.W * T, Gen.H * T))
		var own := Vector2i.ZERO         # its square of what lies flat: a little beside it, or the squares show
		if soft != null and laid != null:
			own = laid.square(p + 6.0 * Vector2(sin(p.x * 3.7), cos(p.y * 5.3)))
			var at := Gen.tile_of(p)
			for y in range(at.y - 1, at.y + 2):
				for x in range(at.x - 1, at.x + 2):
					soft_at[Vector2i(x, y)] = true
		by[c].append([e[0], p, e[3], e[2], sc.ground_lift(p), float(soft) if soft != null else 0.0, 0.0, 0.0, own, 0.0])
		kinds[e[0]] = true
		var t: Variant = kind_of(TREES, e[0])
		if t != null:
			trees[e[0]] = leafy(e[0])
		var r: float = t[0] * e[2] if t != null else float(HARD.get(str(e[0]).trim_prefix("vx_fl_").trim_suffix("_v2"), 0.0))
		if r > 0.0:
			var q := Gen.tile_of(p)
			trunks[q] = trunks.get(q, []) + [[p, r]]
	for c in by:
		by[c].sort_custom(func(a, b): return a[1].y < b[1].y)
	if str(sc.map.kind) != "city" and str(sc.map.get("style", "meadow")) == "meadow" and not sc.map.has("meadow"):
		_sow()

## Where low grass covers the ground, and how high that is, for the ground's shader.
func _sow():
	if laid == null:
		laid = Pressed.new(Rect2(0, 0, Gen.W * T, Gen.H * T))
	turf.resize(Gen.W * Gen.H)
	var k := int(T / Pressed.CELL)
	var m: Dictionary = sc.map
	var nat: PackedByteArray = m.get("nat", PackedByteArray())
	var beside := [-Gen.W, -1, 1]
	for i in range(turf.size()):
		var x := i % Gen.W
		var y := i / Gen.W
		if int(m.surf[i]) != Gen.SURF_GROUND or m.block[i] != 0 or m.ramp[i] != 0 or not nat.is_empty() and nat[i] > Gen.NAT_SHELF:
			continue
		if x < 1 or y < 1 or x >= Gen.W - 1 or y >= Gen.H - 1 or beside.any(func(o): return m.lv[i + o] > m.lv[i] or not nat.is_empty() and nat[i + o] > Gen.NAT_SHELF):
			continue                     # under a cliff, whose rock would be combed too
		turf[i] = 1
		var q := Vector2i(x, y)
		laid.img.fill_rect(Rect2i(q * k, Vector2i(k, k)), Color(0, 0, sc.site_lift((Vector2(q) + Vector2(0.5, 0.5)) * T), 0))

## Does anything grow there that gives way?
func grows(p: Vector2) -> bool:
	var q := Gen.tile_of(p)
	return soft_at.has(q) or not turf.is_empty() and q.x >= 0 and q.y >= 0 and q.x < Gen.W and q.y < Gen.H and turf[q.y * Gen.W + q.x] == 1

## What the ground's shader needs of it, ten times a second, while anything lies flat.
func _comb(tan_: float):
	if turf.is_empty() or sc.get("water") == null:
		return
	var mat: ShaderMaterial = sc.water.mat
	if float(sc.t) > until:
		if sent >= 0.0:
			sent = -1.0
			mat.set_shader_parameter("laid_k", 0.0)
		return
	if sent < 0.0 or absf(float(sc.t) - sent) > 0.1:
		sent = sc.t
		laid.give(sc.t, [mat])
		mat.set_shader_parameter("laid_k", 1.0)
		mat.set_shader_parameter("laid_tan", tan_)

## Shadows, into the scene's shadow mesh (city_depth.gd build()).
func cast(depth, into: Dictionary):
	for e in sc.map.get("flora", []):
		shade_of(depth, into, e[0], e[1], e[2])

static func shade_of(depth, into: Dictionary, nm: String, p: Vector2, k: float, z := 0.0) -> bool:
	var t: Variant = kind_of(TREES, nm)
	if t == null:
		return false
	k *= 1.45                    # voxels to world units, a little short of the outermost leaves
	if t[1] <= 0.0:
		depth._cast(into, p, Vector2(2.0, 1.7) * t[0] * k, z, t[3] * k, true)
		return true
	depth._cast(into, p, Vector2(1.5, 1.3) * t[0] * k, z, (t[2] + 2.0) * k, true)
	depth._cast(into, p, Vector2(2.0, 1.8) * t[1] * k, z + t[2] * k, t[3] * k, true)
	return true

# Plants are many and mostly leaves, the dearest thing there is to ray-march
# every frame. Each kind is drawn once into a sheet (three cuts of size and
# turn, in every wind pose) with this place's light on it, and the sheet's
# pictures stand in the scene in their stead.

const CUTS := 3
const SHEET := 4096              # WebGL 2 guarantees this much
const PAD := 2.0

var sheet: SubViewport
var still: Texture2D             # a phone keeps just the finished sheet (Voxel.Baked.thin)
var turn := 0
var painter                      # the Voxel that fills the sheet
var cells := {}                  # model -> [[place in the sheet (px), offset, size (wu)] a cut]
var drawn_at := Vector2.ZERO     # world.scale the sheet was drawn at
var want := Vector2.ZERO
var tried := 0

func _poses(nm: String) -> Array:
	return [nm, nm + "_w0", nm + "_w1"] if Lively.plants.has(nm) else [nm]

## [scale, turn] of a cut of a model.
static func cut_of(nm: String, c: int) -> Array:
	var lo := 0.85
	var hi := 1.25
	if nm.begins_with("vx_ter") or kind_of(TREES, nm) != null:
		lo = 0.88
	return [lerpf(lo, hi, c / float(CUTS - 1)), 0.0 if nm.begins_with("vx_ter_tree") else (c - 1) * 0.35]

## Lay the sheet out and draw it, at the size the world is shown.
func _paint(scale: Vector2, vt: float):
	drawn_at = scale
	var mult: float = maxf(0.25, sc.get_viewport().get_final_transform().get_scale().x)
	var todo: Array = []
	for nm in kinds:
		for pose in _poses(nm):
			var s = sc.vox.sprite(pose)
			if s == null:
				continue
			for c in range(CUTS):
				var q := cut_of(nm, c)
				var k: float = q[0] * float(s.get("fine", 1.0)) * sc.vox.VOXEL
				var ts := Vector2(s.w, s.h)
				var r: Rect2 = sc.vox.region(ts, minf(s.get("depth", 32), 255.0) * vt, q[1])
				# the turned quad's box round the foot of the plant
				var box := Rect2((r.position - ts * 0.5) * k, Vector2.ZERO)
				var first := true
				for corner in [r.position, r.end, Vector2(r.position.x, r.end.y), Vector2(r.end.x, r.position.y)]:
					var at: Vector2 = ((corner - ts * 0.5) * k).rotated(q[1])
					box = Rect2(at, Vector2.ZERO) if first else box.expand(at)
					first = false
				box.position.y -= float(s.get("base", 0)) * k * vt
				todo.append([pose, c, q, box])
	todo.sort_custom(func(a, b): return a[3].size.y > b[3].size.y)
	var px := scale * mult
	var high := 0.0
	for shrink in range(6):              # a huge screen gets a coarser sheet, never a bigger one
		cells = {}
		var at := Vector2(PAD, PAD)
		var row := 0.0
		for e in todo:
			var size := ((e[3] as Rect2).size * px).ceil()
			if at.x + size.x + PAD > SHEET:
				at = Vector2(PAD, at.y + row + PAD)
				row = 0.0
			cells.get_or_add(e[0], []).resize(CUTS)
			cells[e[0]][e[1]] = [Rect2(at, size), e[3].position, size / px]
			at.x += size.x + PAD
			row = maxf(row, size.y)
		high = at.y + row + PAD
		if high <= SHEET:
			break
		px *= 0.8
	if sheet == null:
		sheet = SubViewport.new()
		sheet.transparent_bg = true
		sheet.disable_3d = true
		sc.terrain.add_child(sheet)
		painter = sc.vox.get_script().new(null)
		painter.show_behind_parent = false
		painter.sprites = sc.vox.sprites
		sheet.add_child(painter)
	painter.material = sc.vox.material.duplicate()
	painter.material.set_shader_parameter("room_lights", false)
	load("res://src/planets/daylight.gd").full(painter.material, sc.look)       # lit for the day: the hour goes over it
	painter.material.set_shader_parameter("picture_tone", Vector3.ONE)
	if sc.map.has("meadow") and str(sc.map.get("den_of", "")) == "":      # petals, not blocks
		for k in [["grid_k", 0.05], ["grain", 0.05], ["shade_min", 0.45]]:
			painter.material.set_shader_parameter(k[0], k[1])
	painter.view_tan = vt
	painter.scale = px
	painter.draw_fn = func(v):
		for e in todo:
			var cell: Array = cells[e[0]][e[1]]
			v.put(e[0], cell[0].position / px - cell[1], e[2][1], e[2][0])
	sheet.size = Vector2i(SHEET, maxi(8, ceili(high)))
	painter.queue_redraw()
	sheet.render_target_update_mode = SubViewport.UPDATE_ONCE
	still = null
	turn += 1
	if Packed.lean() and DisplayServer.get_name() != "headless":
		RenderingServer.frame_post_draw.connect(_thin_down.bind(turn), CONNECT_ONE_SHOT)

func _thin_down(mine: int):
	if mine != turn or not is_instance_valid(sheet):
		return
	var img := sheet.get_texture().get_image()
	if img != null and not img.is_empty():
		still = ImageTexture.create_from_image(img)
		sheet.size = Vector2i(2, 2)

func draw(v):
	_comb(v.view_tan)
	if by.is_empty() and kinds.is_empty():
		return
	# once the picture's size has settled (the camera pulls in on landing)
	var scale: Vector2 = sc.world.scale
	tried = tried + 1 if want == scale else 0
	want = scale
	if cells.is_empty() or (drawn_at != scale and tried > 3):
		_paint(scale, v.view_tan)
	var tex: Texture2D = still if still != null else sheet.get_texture()
	var vr: Rect2 = sc.view_rect.grow(70.0)
	vr.size.y += 130.0
	var s := CHUNK * T
	var still: bool = sc.g.settings.get("motion", false)
	var feet: float = sc.player.p.y + 4.0
	var body: Vector2 = sc.player.p - Vector2(0, (sc.ground_lift(sc.player.p) + 16.0) * v.view_tan)
	hiding = false
	_feet()
	var dt := clampf(float(sc.t) - was_t, 0.0, 0.1)
	was_t = sc.t
	winds = laid.waves(sc.t) if laid != null and not still else PackedVector4Array()
	for cy in range(floori(vr.position.y / s), floori(vr.end.y / s) + 1):
		for cx in range(floori(vr.position.x / s), floori(vr.end.x / s) + 1):
			var lies: bool = float(awake.get(Vector2i(cx, cy), 0.0)) > float(sc.t)
			for e in by.get(Vector2i(cx, cy), []):
				if not vr.has_point(e[1]):
					continue
				var nm: String = e[0]
				if not still:
					nm = Lively.lean(nm, e[1], sc.t)
				var cell: Array = cells[nm][e[2]]
				var at := Rect2(e[1] + cell[1] - Vector2(0, e[4] * v.view_tan), cell[2])
				var front: bool = e[1].y > feet
				if e[5] > 0.0 and _parts(e, dt, lies):
					v.put_picture(tex, at, cell[0], e[1].y, front, 0.0, Vector3(e[6], 1.0 - PRESS * e[7] - e[9], -cell[1].y))
				elif not winds.is_empty() and trees.get(e[0], false):          # its crown shudders
					v.put_picture(tex, at, cell[0], e[1].y, front, 0.0, Vector3(0.09 * Pressed.wave(winds, e[1]).x, 1.0, -cell[1].y))
				else:
					v.put_picture(tex, at, cell[0], e[1].y, front)
				if front and not hiding and at.grow(-6.0).has_point(body) and trees.has(e[0]):
					hiding = true

## Who is on their feet near the view, filed by tile.
func _feet():
	feet.clear()
	var near := func(p: Vector2, r: float):
		var q := Gen.tile_of(p)
		for y in range(q.y - 1, q.y + 2):
			for x in range(q.x - 1, q.x + 2):
				feet.get_or_add(Vector2i(x, y), []).append([p, r])
	if sc.driving():
		near.call(sc.mech.p, 1.6)
		tread(suit, sc.mech.p, 1.0, true)
	elif not sc.dead and sc.pfly == null:
		near.call(sc.player.p, 1.0)
		mine["roll"] = sc.player.roll
		tread(mine, sc.player.p)
	for l in [sc.npcs, sc.enemies, sc.allies]:
		for n in l:
			if not n.get("dead", false) and sc.visible_at(n.p, 30.0):
				near.call(n.p, 1.0)
				tread(n, n.p)
	if sc.fauna != null:
		for a in sc.fauna.beasts:
			if a.kind != "bird" and not a.get("deep", false) and float(a.z) < 6.0 and sc.visible_at(a.p, 30.0):
				var wide := clampf(float(sc.fauna.SPEC[a.kind][6]) / 8.0, 0.5, 1.4)
				near.call(a.p, wide)
				tread(a, a.p, wide)
	if sc.pets != null:
		for a in sc.pets.list:
			if sc.visible_at(a.p, 20.0):
				near.call(a.p, 1.2 if a.kind == "ox" else 0.6)
				tread(a, a.p, 1.2 if a.kind == "ox" else 0.6)

## Push one plant over, or let it up again. False: it stands as it grew.
## lies: something in its chunk has been laid flat.
func _parts(e: Array, dt: float, lies := false) -> bool:
	var here: Variant = feet.get(Gen.tile_of(e[1]))
	if here == null and not lies and winds.is_empty() and e[7] <= 0.02 and absf(e[6]) <= 0.02 and absf(e[9]) <= 0.02:
		return false
	var lean := 0.0
	var down := 0.0
	var fore := 0.0              # over towards you, or away from you
	if lies:
		var way: Vector2 = laid.lie(sc.t, e[8]) * e[5]
		down = way.length() * 1.45
		lean = way.x
		fore = way.y * 0.5
	if not winds.is_empty():
		var way: Vector2 = Pressed.wave(winds, e[1]) * e[5] * (1.0 - minf(1.0, down))
		lean += way.x
		fore += way.y * 0.4
		down = maxf(down, way.length() * 0.5)
	for f in here if here != null else []:
		var d: Vector2 = e[1] - f[0]
		var k: float = 1.0 - d.length() / (REACH * f[1])
		if k > 0.0:
			k = minf(1.0, k * 1.5) * e[5]
			if k > absf(lean):
				lean = k * (d.x / maxf(d.length(), 1.0) if absf(d.x) > 2.0 else (0.3 if int(e[1].x) % 2 else -0.3))
			down = maxf(down, k)
	var fast: bool = down > float(e[7])
	var u := 1.0 - exp(-dt * (14.0 if fast else RISE))
	e[6] = lerpf(e[6], lean * BEND, u if down > 0.0 or fast else 1.0 - exp(-dt * RISE))
	e[7] = lerpf(e[7], down, u)
	e[9] = lerpf(e[9], fore, u)
	return e[7] > 0.02 or absf(e[6]) > 0.02 or absf(e[9]) > 0.02

## Lays flat what grows along a line (one place: a twice); it slowly stands up again.
func lay(a: Vector2, b: Vector2, r: float, hard: float, way := Vector2.ZERO):
	if laid == null or r <= T and not grows(b) and not grows(a):
		return
	laid.press(sc.t, a, b, r, hard, way)
	var box := Rect2(a, Vector2.ZERO).expand(b).grow(r + 8.0)
	var s := CHUNK * T
	var up: float = float(sc.t) + Pressed.lasts(hard) + 0.7
	until = maxf(until, up)
	for y in range(floori(box.position.y / s), floori(box.end.y / s) + 1):
		for x in range(floori(box.position.x / s), floori(box.end.x / s) + 1):
			awake[Vector2i(x, y)] = maxf(up, awake.get(Vector2i(x, y), 0.0))

## A wave of wind out from p, through grass and crowns.
func gust(p: Vector2, r: float, hard: float):
	if laid != null:
		laid.gust(sc.t, p, r, hard)

## Somebody is at p now, on foot or in the mech: a faint trail walking, a clear one running or
## sliding. who keeps "trod": [where they were, when].
func tread(who: Dictionary, p: Vector2, k := 1.0, drives := false):
	if laid == null:
		return
	var was: Array = who.get("trod", [])
	if was.is_empty():
		who["trod"] = [p, sc.t]
		return
	var on := p.distance_to(was[0])
	if on < STEP:
		return
	who["trod"] = [p, sc.t]
	if on > 80.0 or not grows(p):         # put there, not walked; or nothing to tread on
		return
	var slides: bool = float(who.get("roll", 0.0)) > 0.0
	var how: Array = DROVE if drives else SLID if slides else RAN if on / maxf(0.001, float(sc.t) - float(was[1])) > FAST else WALKED
	lay(was[0], p, maxf(9.0, how[0] * k), how[1] * minf(1.0, 0.4 + 0.6 * k), p - (was[0] as Vector2) if slides or drives else Vector2.ZERO)
	if slides:
		leaves(p, 1, 0.5, (p - (was[0] as Vector2)).normalized() * 50.0)

## A shot clips what it goes through: a thin line, and a leaf now and then.
func shots():
	if laid == null or sc.meadow != null:               # the meadow has its own (meadow.gd)
		return
	for b in sc.bullets:
		var to: Vector2 = b.p
		var from: Vector2 = b.get("mown", b.get("o", to))
		if to.distance_to(from) < T:
			continue
		b.mown = to
		if not sc.visible_at(to, 60.0):
			continue
		from = to - (to - from).limit_length(160.0)
		var n := ceili(to.distance_to(from) / T)
		for i in range(n):                             # only the squares something grows in
			var q := from.lerp(to, (i + 1.0) / n)
			if soft_at.has(Gen.tile_of(q)):
				lay(from.lerp(to, float(i) / n), q, SHOT[0], SHOT[1], to - from)
				if randf() < 0.12:
					leaves(q, 1, 0.45, (to - from).normalized() * 60.0)

## Something went off: a circle laid flat, wind out from it, leaves off what stood there and out of
## the trees round it.
func struck(p: Vector2, r: float):
	if laid == null:
		return
	lay(p, p, r * 1.1, 0.95)
	gust(p, r * 2.2, 0.75)
	for i in range(12):
		var q := p + Vector2.from_angle(randf() * TAU) * r * sqrt(randf())
		if grows(q):
			leaves(q, 1, 1.1, (q - p) * 0.6)
	var c := Vector2i((p / (CHUNK * T)).floor())
	for e in by.get(c, []):
		if (e[1] as Vector2).distance_to(p) < r * 1.3 and trees.get(e[0], false):
			leaves(e[1], 3, 0.4, Vector2.ZERO, 50.0)

## Has it a crown of leaves to shake?
static func leafy(nm: String) -> bool:
	var t: Variant = kind_of(TREES, nm)
	return t != null and t[1] > 10.0 and not nm.begins_with("vx_fl_shroom") and not nm.begins_with("vx_fl_lumen")

func leaves(p: Vector2, n: int, force := 1.0, push := Vector2.ZERO, z := 0.0):
	for i in range(n):
		var v := Vector2.from_angle(randf() * TAU) * randf_range(20.0, 110.0) * force + push * randf_range(0.3, 1.0)
		sc.acts.bit("", p + v * 0.1, sc.ground_lift(p) + z + randf_range(6.0, 22.0), v, randf_range(80.0, 190.0) * force, randf_range(0.8, 1.5), randf_range(0.8, 1.2), LEAF[randi() % 2])

## A giant's foot, or its whole weight: what bends is laid flat, and what doesn't is gone.
func trample(p: Vector2, r: float, crush := true):
	lay(p, p, r * 1.15, 0.95)
	if crush:
		flatten(p, r, true)

## Grass and scrub gone, for as long as you stay. stiff: only what can't be laid flat.
func flatten(p: Vector2, r: float, stiff := false):
	var s := CHUNK * T
	for cy in range(floori((p.y - r) / s), floori((p.y + r) / s) + 1):
		for cx in range(floori((p.x - r) / s), floori((p.x + r) / s) + 1):
			var c := Vector2i(cx, cy)
			if by.has(c):
				by[c] = by[c].filter(func(e): return trees.has(e[0]) or stiff and e[5] > 0.0 or (e[1] as Vector2).distance_squared_to(p) > r * r)

## Trunks are round and give way: whoever walks into one slides past it.
func nudge(p: Vector2, r: float) -> Vector2:
	var t := Gen.tile_of(p)
	for y in range(t.y - 1, t.y + 2):
		for x in range(t.x - 1, t.x + 2):
			for q in trunks.get(Vector2i(x, y), []):
				var d: Vector2 = p - q[0]
				var need: float = q[1] + r * 0.6
				if d.length_squared() < need * need:
					var out := d.normalized() if d.length_squared() > 0.01 else Vector2.RIGHT
					p = q[0] + out.rotated(0.12) * need
	return p
