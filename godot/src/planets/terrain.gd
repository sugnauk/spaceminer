extends Node2D
## Planet surface terrain renderer (v0.29, issue #110). Draws a generated
## site (src/planets/surface_gen.gd) in the same HD voxel look as the
## stations: every tile is 16 x 16 voxel columns with real height, rock
## strata down every cliff, bevelled tops, baked occlusion and the sun's cast
## shadows, all from the shared voxel shader.
##
## Web budget (proposal section 9): the site is cut into 16 x 16-tile chunks.
## A chunk's column map is written on the GPU by terrain_gen.gdshader into a
## small SubViewport (no per-texel GDScript, and the web build has no
## threads), then ray-marched once into a baked image (Voxel.Baked) at the
## screen's scale. At most one chunk is generated and one baked per frame,
## and at most MAX_CHUNKS stay baked (least recently seen goes first), so
## GPU memory stays about 40 MB whatever the site's size.
##
## Chunks are drawn north to south. A chunk image only keeps the ground of
## its own 16 x 16 tiles (the shader's hit_clip), plus everything that
## stands up out of it, so the cliffs of the chunk in front correctly cover
## the one behind and nothing is drawn twice.

const Voxel := preload("res://src/art/voxel.gd")
const Gen := preload("res://src/planets/surface_gen.gd")
const GEN_SHADER := preload("res://shaders/terrain_gen.gdshader")

const Daylight := preload("res://src/planets/daylight.gd")
const Liquid := preload("res://src/art/liquid.gd")

const CHUNK := 16                       # tiles per chunk side
## v0.55 HD ground: voxel columns at twice the resolution of the station
## decks (0.75 wu each), so the meadow, rock and regolith read as fine HD
## voxel relief rather than chunky pixel-sized blocks.
const RES := 2
## The looks (city_form.gd FORMS) as FRONT_WALLS in voxel.gdshader lists them.
const FRONTS := ["neon", "hive", "rust", "ice", "sand", "glass"]
const VV := 1.5 / RES                   # world units per terrain voxel
const TX := 16 * RES                    # voxel columns per tile (24 wu / 0.75)
const APRON_NW := 12 * RES                    # extra texels round each chunk (cast shadows, bevels)
const APRON_SE := 12 * RES
const MAX_CHUNKS := 12
const OVERLAP := 2 * RES                      # texels each chunk draws past its east and south edges
var ZMAX := 64.0 * RES                  # height bound of the terrain (voxels; v0.94 taller for a city's levels)

var map: Dictionary
var live                                # a Voxel holding the terrain look (sun, bands, strata)
var tiles_tex: ImageTexture
var soft_tex: ImageTexture              # levels, paths, ore fields and square-edged ground, read smoothly (shader field_at)
var lie_tex: ImageTexture               # shelves, gullies, outcrops and crags the same way
var tops := {}                          # Vector2i -> height bound of that chunk's ground
var chunks := {}                        # Vector2i -> {gen, baked, state, frame, seen}
var frame := 0
var stamp := 0
var lamps: Array = []                   # baked into the ground light: [pos, height, radius, col, k]
var cols := 0
var rows := 0
var baked_n := 0                        # dev stats
var gen_n := 0
var mats := {}
var liquid: ShaderMaterial              # what draws the water in the baked ground (art/liquid.gd)
var plants                              # the scene's Voxel: the look of the ground cover baked in (flora.gd)
var noon := {}                          # the look the ground is lit with; the hour goes over it (daylight.gd)
var cover := {}                         # Vector2i -> [[model, p, angle, scale]] of map.cover

func _init(m: Dictionary, look: Dictionary):
	map = m
	# the bound is in texels (heights times RES; put_tex caps it at 255); the
	# voxel shader marches up to 320 cells, enough for a city's lowest level
	ZMAX = minf(255.0, maxf(64.0, Gen.BASE_H + Gen.MAX_LV * Gen.LEVEL_H + (43.0 if m.has("nat") else 8.0)) * RES)
	cols = ceili(float(Gen.W) / CHUNK)
	rows = ceili(float(Gen.H) / CHUNK)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	live = Voxel.new(null)
	live.show_behind_parent = false
	_look(look)
	noon = look
	var img := Image.create(Gen.W, Gen.H, false, Image.FORMAT_RGBA8)
	for y in range(Gen.H):
		for x in range(Gen.W):
			var i := y * Gen.W + x
			img.set_pixel(x, y, Color8(int(m.lv[i]), int(m.ramp[i]), int(m.surf[i]), 255 - int(m.nat[i]) if m.has("nat") else 255))
	tiles_tex = ImageTexture.create_from_image(img)
	_fields()
	# a plant that hangs over the edge of its chunk is in both pictures
	var s := CHUNK * Gen.T
	for e in map.get("cover", []):
		var at: Vector2 = e[1]
		for y in range(floori((at.y - 2.0) / s), floori((at.y + 20.0) / s) + 1):
			for x in range(floori((at.x - 24.0) / s), floori((at.x + 24.0) / s) + 1):
				cover.get_or_add(Vector2i(x, y), []).append(e)

## The map as fields the shader can bend an outline along, so terraces, paths
## and gullies don't show the square tiles they are laid out on.
func _fields():
	var soft := Image.create(Gen.W, Gen.H, false, Image.FORMAT_RGBA8)
	var lie := Image.create(Gen.W, Gen.H, false, Image.FORMAT_RGBA8)
	lie.fill(Color(0, 0, 0, 0))
	var deck := str(map.get("kind", "")) == "city"
	var firm := PackedByteArray()             # laid stone bends too, but not under a store
	firm.resize(Gen.W * Gen.H)
	for st in map.get("stamps", []) if map.has("stone") else []:
		for y in range(maxi(0, st.r.position.y), mini(Gen.H, st.r.end.y)):
			for x in range(maxi(0, st.r.position.x), mini(Gen.W, st.r.end.x)):
				firm[Gen.idx(x, y)] = 1
	for y in range(Gen.H):
		for x in range(Gen.W):
			var i := y * Gen.W + x
			var s := int(map.surf[i])
			var hard: bool = s == 2 or s == 3 or s == 8 or s == 9 or (deck and s < 10)
			var path := s == 1
			if s == 3 and map.has("stone"):
				path = true
				hard = firm[i] == 1
			if hard and not deck:             # a path runs right up to a pad or plaza
				for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					path = path or int(map.surf[Gen.idx(x + d.x, y + d.y)]) == 1
			soft.set_pixel(x, y, Color8(int(map.lv[i]) * 50, 255 if path else 0, 255 if hard or int(map.ramp[i]) > 0 else 0, 255 if s == 6 else 0))
			if map.has("nat") and int(map.nat[i]) > 0:
				var c := Color(0, 0, 0, 0)
				c[int(map.nat[i]) - 1] = 1.0
				lie.set_pixel(x, y, c)
	soft_tex = ImageTexture.create_from_image(soft)
	lie_tex = ImageTexture.create_from_image(lie)

## Material ids are the palette rows of voxlib.MATERIALS (art/voxel/pipeline).
const MAT := {"g1": 120, "g2": 121, "g3": 122, "tip": 123, "dirt": 124, "dirt2": 125, "gravel": 126, "soil": 127,
	"conc": 128, "conc2": 129, "paint": 130, "path": 131, "r1": 132, "r2": 133, "r3": 134, "basalt": 135, "dust": 136,
	"scorch": 137, "moss": 138, "flower": 139, "sand": 140}
const STRATA := Vector2i(120, 140)

func _look(look: Dictionary):
	var mt: ShaderMaterial = live.material
	mt.set_shader_parameter("sun_dir", look.get("sun_dir", Vector3(-0.45, -0.55, 0.7)))
	mt.set_shader_parameter("sun_col", look.get("sun_col", Color(1.0, 0.95, 0.86)))
	mt.set_shader_parameter("sun_power", float(look.get("sun_power", 1.15)))
	mt.set_shader_parameter("amb_col", look.get("amb_col", Color(0.33, 0.4, 0.5)))
	mt.set_shader_parameter("fill_col", look.get("fill_col", Color(0.4, 0.44, 0.5)))
	mt.set_shader_parameter("rim_col", look.get("rim_col", Color(1.0, 0.7, 0.45)))
	mt.set_shader_parameter("rock_tint", look.get("rock_tint", Color(1, 1, 1)))
	mt.set_shader_parameter("fill_dir", Vector3(0.25, 0.75, 0.6))
	mt.set_shader_parameter("bands", 48.0)          # smooth light: HD, not pixel-art banding
	mt.set_shader_parameter("grain", 0.035)
	mt.set_shader_parameter("strata_lo", STRATA.x)
	mt.set_shader_parameter("strata_hi", STRATA.y)
	mt.set_shader_parameter("strata_lip", 1.6 * RES)
	mt.set_shader_parameter("voxel_world", VV)
	mt.set_shader_parameter("grid_k", 0.0)
	mt.set_shader_parameter("step_min", 1.5 * RES)

## How high the ground of a chunk stands (voxels). Rays start and pictures end
## at this height, so open country isn't drawn as if a crag stood everywhere.
func top_of(c: Vector2i) -> float:
	if not map.has("nat"):
		return ZMAX
	if not tops.has(c):
		var hi := 0.0
		for y in range(maxi(0, c.y * CHUNK - 2), mini(Gen.H, (c.y + 1) * CHUNK + 2)):
			for x in range(maxi(0, c.x * CHUNK - 2), mini(Gen.W, (c.x + 1) * CHUNK + 2)):
				var i := y * Gen.W + x
				hi = maxf(hi, float(map.lv[i]) * Gen.LEVEL_H + float(Gen.NAT_H[map.nat[i]]))
		tops[c] = minf(ZMAX, (Gen.BASE_H + hi + 8.0) * RES)
	return tops[c]

## Any shelf, gully or outcrop in or next to this chunk?
func _natural(c: Vector2i) -> bool:
	if not map.has("nat"):
		return false
	for y in range(maxi(0, c.y * CHUNK - 3), mini(Gen.H, (c.y + 1) * CHUNK + 3)):
		for x in range(maxi(0, c.x * CHUNK - 3), mini(Gen.W, (c.x + 1) * CHUNK + 3)):
			if map.nat[y * Gen.W + x] != 0:
				return true
	return false

## World rect a chunk's ground covers (wu).
func core_rect(c: Vector2i) -> Rect2:
	var s := CHUNK * Gen.T
	return Rect2(Vector2(c) * s, Vector2(s, s))

## Keep the chunks the camera can see baked; call every frame.
## view: visible world rect; scale: world.scale; vt: tan(view angle).
func update(view: Rect2, world_scale: Vector2, vt: float):
	frame += 1
	var reach := ZMAX * VV * vt
	# a chunk shows in the view if its ground or anything standing on it does
	var want: Array = []
	var x0 := clampi(floori(view.position.x / (CHUNK * Gen.T)), 0, cols - 1)
	var x1 := clampi(floori(view.end.x / (CHUNK * Gen.T)), 0, cols - 1)
	var y0 := clampi(floori(view.position.y / (CHUNK * Gen.T)), 0, rows - 1)
	var y1 := clampi(floori((view.end.y + reach) / (CHUNK * Gen.T)), 0, rows - 1)
	for cy in range(y0, y1 + 1):
		for cx in range(x0, x1 + 1):
			var c := Vector2i(cx, cy)
			if core_rect(c).position.y - top_of(c) * VV * vt < view.end.y:
				want.append(c)
	# nearest first
	var mid := view.get_center()
	want.sort_custom(func(a, b): return core_rect(a).get_center().distance_to(mid) < core_rect(b).get_center().distance_to(mid))
	var gens := 0
	var bakes := 0
	var worst := 0.0
	var stale := {}
	for c in want:
		var ch: Dictionary = chunks.get(c, {})
		if ch.is_empty():
			if gens >= 1:
				continue
			ch = _make(c)
			chunks[c] = ch
			gens += 1
		ch.seen = frame
		match int(ch.state):
			0:
				if frame - int(ch.frame) >= 2 and bakes < 1:
					_bake(ch, world_scale, vt)
					bakes += 1
			1:
				# while the camera is on the move they take turns: the one
				# furthest from what it should be first
				var off: float = (ch.baked.baked_scale as Vector2).distance_squared_to(world_scale)
				if off > worst:
					worst = off
					stale = ch
	if bakes < 1 and not stale.is_empty():
		_bake(stale, world_scale, vt)
	_evict()

## Is every chunk the view needs baked (the scene waits behind the veil)?
func ready_for(view: Rect2, vt: float) -> bool:
	for cy in range(rows):
		for cx in range(cols):
			var c := Vector2i(cx, cy)
			var reach := top_of(c) * VV * vt
			var r := core_rect(c)
			r.position.y -= reach
			r.size.y += reach
			if r.intersects(view) and int(chunks.get(c, {}).get("state", -1)) != 1:
				return false
	return true

## Is this chunk part of the market canyon, whose levels each have their own look?
func _tiers(c: Vector2i) -> int:
	if not map.has("areas"):
		return 1 if str(map.get("district", "")) == "market" else 0
	for a in map.areas:
		if str(a.d) == "market" and (a.r as Rect2i).has_point(c * CHUNK):
			return 1
	return 0

## The terrain shader with one city's paving compiled in (0: none).
static var _paved := {}
static func _gen_shader(paving: int) -> Shader:
	if paving == 0:
		return GEN_SHADER
	if not _paved.has(paving):
		var sh := Shader.new()
		sh.code = GEN_SHADER.code.replace("#define PAVING 0", "#define PAVING %d" % paving)
		_paved[paving] = sh
	return _paved[paving]

func _make(c: Vector2i) -> Dictionary:
	var tx_n := CHUNK * TX + APRON_NW + APRON_SE
	var origin := c * CHUNK * TX - Vector2i(APRON_NW, APRON_NW)
	var vp := SubViewport.new()
	vp.size = Vector2i(tx_n, tx_n)
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var rect := ColorRect.new()
	rect.size = Vector2(tx_n, tx_n)
	var mt := ShaderMaterial.new()
	mt.shader = _gen_shader(int(map.get("paving", 0)))
	mt.set_shader_parameter("tiles", tiles_tex)
	mt.set_shader_parameter("soft", soft_tex)
	mt.set_shader_parameter("lie", lie_tex)
	mt.set_shader_parameter("origin", origin)
	mt.set_shader_parameter("map_tiles", Vector2i(Gen.W, Gen.H))
	mt.set_shader_parameter("seed", float(int(map.get("seed", 1)) % 9973))
	mt.set_shader_parameter("biome", int(map.biome))
	mt.set_shader_parameter("base_h", Gen.BASE_H)
	mt.set_shader_parameter("level_h", Gen.LEVEL_H)
	mt.set_shader_parameter("tile_tx", 16)
	if str(map.get("kind", "")) == "den" and not str(map.get("beast", "")) in ["hill", "kraken", "ray", "stilt", "crab", "stag"]:      # swept sand
		var f := Rect2(map.field)
		mt.set_shader_parameter("dune", Vector4(f.get_center().x, f.get_center().y, f.size.x * 0.5 + 1.0, f.size.y * 0.5 + 1.0) * 16.0)
	mt.set_shader_parameter("pits", 0.0 if str(map.get("kind", "")) == "den" else 1.0)      # a giant's blows leave the only marks there
	mt.set_shader_parameter("res", float(RES))
	var pr := PackedVector4Array()
	for pd in map.pads:
		var r: Rect2i = pd.r
		pr.append(Vector4(r.position.x, r.position.y, r.end.x, r.end.y) if not pd.get("bare", false) else Vector4.ZERO)
	while pr.size() < 16:
		pr.append(Vector4.ZERO)
	mt.set_shader_parameter("pads", pr)
	mt.set_shader_parameter("pad_n", mini(16, (map.pads as Array).size()))
	if map.has("stone"):                  # an outpost's own paving (towns.gd PAVES)
		mt.set_shader_parameter("yard", int(map.stone[0]))
		mt.set_shader_parameter("yard_m", Vector4i(map.stone[1], map.stone[2], map.stone[3], map.stone[4]))
	mt.set_shader_parameter("natural", 1 if _natural(c) else 0)
	if map.has("nat"):
		var nh: Array = Gen.NAT_H
		var bed: Array = Gen.wild_depth().BED.get(str(map.style), [9, 9, 126, 0.1]) if not map.land.has("bed") else map.land.bed
		mt.set_shader_parameter("nat_h", Vector4(nh[1], nh[2], nh[3], nh[4]))
		var run := Liquid.stream_kind(map)
		mt.set_shader_parameter("m_bed", int(bed[0]) if run < 0 else Liquid.ROW0 + run)
		mt.set_shader_parameter("m_bed2", int(bed[1]) if run < 0 else Liquid.ROW0 + run)
		mt.set_shader_parameter("m_out", int(bed[2]))
		mt.set_shader_parameter("bed_k", float(bed[3]))
	# v0.94 cyberpunk capitals: metal deck, dark pads with glowing marks
	var deck := str(map.get("kind", "")) == "city"
	mt.set_shader_parameter("deck", 1 if deck else 0)
	mt.set_shader_parameter("tiers", _tiers(c))
	mt.set_shader_parameter("river_liq", int(map.get("liquid", 1)))
	if deck and bool(map.get("whole", false)):
		mt.set_shader_parameter("tidy", load("res://src/planets/city_wear.gd").tidy(map, Rect2i(c * CHUNK, Vector2i(CHUNK, CHUNK))))
		mt.set_shader_parameter("chunk", Vector2(c))
	# v0.48: a ground style swaps the meadow materials for sand, ash or snow
	mt.set_shader_parameter("crag", int(str(map.get("style", "")) == "crags"))
	var swap: Dictionary = map.get("mat_swap", {})
	for k in MAT:
		mt.set_shader_parameter("m_" + str(k), int(MAT[str(swap.get(k, k))]))
	if deck:
		mt.set_shader_parameter("m_conc", 116)       # floor3
		mt.set_shader_parameter("m_conc2", 6)        # gunmetal2
		mt.set_shader_parameter("m_paint", 52)       # cyan
		mt.set_shader_parameter("m_lamp", 52)
	rect.material = mt
	vp.add_child(rect)
	add_child(vp)
	gen_n += 1
	var tex_size := Vector2(tx_n, tx_n) * VV
	var tex_pos := Vector2(origin) * VV
	var ch := {"c": c, "gen": vp, "baked": null, "state": 0, "frame": frame, "seen": frame,
		"centre": tex_pos + tex_size * 0.5}
	return ch

func _bake(ch: Dictionary, world_scale: Vector2, vt: float):
	var top := top_of(ch.c)
	var reach := top * VV * vt
	var core := core_rect(ch.c)
	# a couple of texels' overlap east and south so chunk edges never show a seam
	if cover.has(ch.c):
		reach += 24.0 * vt
	var r := Rect2(core.position - Vector2(0, reach), core.size + Vector2(OVERLAP * VV, reach + OVERLAP * VV))
	if ch.baked == null:
		var tex: Texture2D = ch.gen.get_texture()
		var centre: Vector2 = ch.centre
		var own_lamps: Array = []
		for l in lamps:
			if r.grow(float(l[2])).has_point(l[0]):
				own_lamps.append(l)
		var draw := func(v):
			v.put_tex(tex, centre, 0.0, 1.0 / RES, Color(0, 0, 0, 1), top)
			for l in own_lamps:
				v.add_light(l[0], l[1], l[2], l[3], l[4])
		var b = Voxel.Baked.new(live, r, draw)
		b.liquid = 1
		b.thin = true
		b.material = liquid
		ch.baked = b
		add_child(b)
		_order()
		if cover.has(ch.c) and plants != null:
			_plant(ch, own_lamps)
	if ch.has("low"):
		ch.low.material = plants.material.duplicate()
		ch.low.material.set_shader_parameter("xray_k", 0.0)
		Daylight.full(ch.low.material, noon)
		ch.low.view_tan = vt
		ch.low.queue_redraw()
	ch.baked.bake(world_scale, vt)
	_dress(ch.baked.vox.material, ch.c)
	ch.state = 1
	baked_n += 1

## One chunk (from _make) painted for the area map (ui/map_photo.gd), apart
## from the ones on screen: no moving water, no plants.
func picture(ch: Dictionary, into: Node, world_scale: Vector2, vt: float):
	var top := top_of(ch.c)
	var reach := top * VV * vt
	var core := core_rect(ch.c)
	var tex: Texture2D = ch.gen.get_texture()
	var centre: Vector2 = ch.centre
	var b = Voxel.Baked.new(live, Rect2(core.position - Vector2(0, reach), core.size + Vector2(OVERLAP * VV, reach + OVERLAP * VV)),
		func(v): v.put_tex(tex, centre, 0.0, 1.0 / RES, Color(0, 0, 0, 1), top))
	into.add_child(b)
	b.bake(world_scale, vt)
	_dress(b.vox.material, ch.c)
	return b

func _dress(bm: ShaderMaterial, c: Vector2i):
	bm.set_shader_parameter("clip_on", true)
	bm.set_shader_parameter("tex_origin", c * CHUNK * TX - Vector2i(APRON_NW, APRON_NW))
	bm.set_shader_parameter("facade", 1 + maxi(0, FRONTS.find(load("res://src/planets/city_form.gd").look(map))) if str(map.get("kind", "")) == "city" else 0)
	bm.set_shader_parameter("crust", str(map.get("kind", "")) == "city")
	bm.set_shader_parameter("tier_h", Gen.LEVEL_H * RES)
	bm.set_shader_parameter("hit_clip", Vector4(APRON_NW, APRON_NW, APRON_NW + CHUNK * TX + OVERLAP, APRON_NW + CHUNK * TX + OVERLAP))

## The low plants of a chunk stand in its picture, so they cost nothing after.
func _plant(ch: Dictionary, own_lamps: Array):
	var low = Voxel.new(null)
	low.show_behind_parent = false
	low.sprites = plants.sprites          # each model is loaded once
	var list: Array = cover[ch.c]
	low.draw_fn = func(v):
		for e in list:
			v.put(e[0], e[1], e[2], e[3], Color(0, 0, 0, 1), Gen.lift_at(map, e[1]))
		for l in own_lamps:
			v.add_light(l[0], l[1], l[2], l[3], l[4])
	ch.baked.holder.add_child(low)
	ch.low = low

## Chunks draw north to south (later rows cover earlier ones).
func _order():
	var bs: Array = []
	for c in chunks:
		if chunks[c].baked != null:
			bs.append(chunks[c])
	bs.sort_custom(func(a, b): return a.c.y < b.c.y or (a.c.y == b.c.y and a.c.x < b.c.x))
	var i := 0
	for ch in bs:
		move_child(ch.baked, get_child_count() - 1)
		i += 1

func _evict():
	if chunks.size() <= MAX_CHUNKS:
		return
	var keys: Array = chunks.keys()
	keys.sort_custom(func(a, b): return int(chunks[a].seen) < int(chunks[b].seen))
	while chunks.size() > MAX_CHUNKS and not keys.is_empty():
		var k = keys.pop_front()
		if int(chunks[k].seen) == frame:
			break
		var ch: Dictionary = chunks[k]
		if ch.baked != null:
			ch.baked.queue_free()
		ch.gen.queue_free()
		chunks.erase(k)

func live_chunks() -> int:
	return chunks.size()
