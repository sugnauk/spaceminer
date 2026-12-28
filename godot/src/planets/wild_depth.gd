extends "res://src/planets/claim_depth.gd"
## Depth for open planet ground: every site outside the cities. Two halves:
##
##   * static, called by surface_gen.gd while the map is built: land() cuts
##     shelves, gullies and rock outcrops into the terraces (m.nat, NAT_*;
##     drawn by terrain_gen.gdshader nat_at(), walked by Gen.nat_rise());
##     stand() puts up what stands tall on it in the ground's own style
##     (spires, arches, fallen giants, bones, fumaroles); and each kind of
##     wild site has its set pieces: camp(), bunker(), cave(), crash(), ore();
##   * one instance per scene (surface.gd `depth`): what claim_depth.gd does,
##     plus the shadows of all this, glints on the water, smoke and embers.
##
## Models: art/voxel/pipeline/wild_depth.py (vx_wd_*). Everything here has its
## own random numbers, so sites keep their old layout and spawns.

const Flora := preload("res://src/planets/flora.gd")
const ROCK_OF := {"meadow": "stone", "sand": "sand", "ash": "ash", "snow": "snow", "regolith": "moon", "glass": "glass"}
## Per ground style: what runs in the gullies and what crusts over it (palette
## rows), the bare rock on top of an outcrop (one of the strata rows, so its
## sides show them), and how much of the bed lies open.
const BED := {"meadow": [43, 44, 126, 0.11], "sand": [125, 140, 125, 0.09], "ash": [49, 137, 135, 0.028], "snow": [83, 37, 132, 0.03],
	"regolith": [135, 134, 135, 0.08], "glass": [96, 135, 135, 0.03]}
## Light on the gullies' beds: what glides along them.
const GLINT := {"meadow": Color(0.75, 0.95, 1.0, 0.3), "ash": Color(1.0, 0.45, 0.12, 0.42), "snow": Color(0.8, 0.95, 1.0, 0.22), "glass": Color(0.7, 0.4, 1.0, 0.34)}
## Sites whose own ground may be cut up; elsewhere it stays outside the stamps.
const WILD := ["camp", "bunker", "cave", "crash", "ore"]
const PAD_CLEAR := 4             # tiles round a landing patch left level
const GULLIES := 4
const OUTCROPS := 26
const SHELVES := 12

# ==================================================== the lie of the land

static func _rng(site: Dictionary, salt: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = int(site.get("seed", 1)) ^ salt
	return r

## Points people, loot and jobs need clear.
static func _points(m: Dictionary) -> Array:
	var out: Array = [m.boss_p]
	if m.has("spawn"):
		out.append(m.spawn)
	for l in [m.foes, m.crates, m.salvage, m.kiosks, m.ore]:
		for e in l:
			out.append(e.p)
	out.append_array(m.survivors)
	out.append_array(m.npcs)
	return out

static func _mark(b: PackedByteArray, r: Rect2i) -> void:
	for y in range(maxi(0, r.position.y), mini(Gen.H, r.end.y)):
		for x in range(maxi(0, r.position.x), mini(Gen.W, r.end.x)):
			b[y * Gen.W + x] = 1

static func _tiles(r: Rect2) -> Rect2i:
	var a := Gen.tile_of(r.position)
	return Rect2i(a, Gen.tile_of(r.end) - a + Vector2i.ONE)

static func land(m: Dictionary, site: Dictionary):
	var W: int = Gen.W
	var H: int = Gen.H
	var rng := _rng(site, 0x51de)
	var nat := PackedByteArray()
	nat.resize(W * H)
	var busy := PackedByteArray()
	busy.resize(W * H)
	if m.has("nat_pre"):             # some of it is laid out already (field_gen.gd)
		nat = (m.nat_pre as PackedByteArray).duplicate()
		for i in range(nat.size()):
			if nat[i] != 0:
				_mark(busy, Rect2i(i % W - 1, i / W - 1, 3, 3))
	for y in range(H):
		for x in range(W):
			var i := y * W + x
			if x < Gen.EDGE + 1 or x >= W - Gen.EDGE - 1 or y < Gen.RIDGE + 3 or y >= H - Gen.EDGE - 1:
				busy[i] = 1
				continue
			if m.ramp[i] != 0:
				_mark(busy, Rect2i(x - 2, y - 2, 5, 5))
			elif m.surf[i] != Gen.SURF_GROUND and m.surf[i] != Gen.SURF_FIELD:
				_mark(busy, Rect2i(x - 1, y - 1, 3, 3))
			elif m.lv[i] != m.lv[i + 1] or m.lv[i] != m.lv[i + W]:
				_mark(busy, Rect2i(x - 1, y - 1, 4, 4))
	var wild: bool = str(m.kind) in WILD
	for st in m.stamps:
		if not wild:
			_mark(busy, (st.r as Rect2i).grow(1))
	for pd in m.pads:
		_mark(busy, (pd.r as Rect2i).grow(PAD_CLEAR))
	for pr in m.props:
		_mark(busy, _tiles(Rect2(pr[1] - (pr[5] as Vector2) * 0.5, pr[5])).grow(1))
	for r in m.solids + m.covers:
		_mark(busy, _tiles(r).grow(1))
	for p in _points(m):
		_mark(busy, Rect2i(Gen.tile_of(p), Vector2i.ONE).grow(1))
	for r in m.get("keep_off", []):  # room to run up to a low wall and land behind it
		_mark(busy, _tiles(r))
	for r in m.get("bare", []):
		_mark(busy, r)               # no pools or crags in a village or on a road
	m.gullies = [m.gorge.water] if m.has("gorge") else []
	if not m.has("place"):           # an outpost's own plan says where its water runs
		_gullies(m, rng, nat, busy)
	# outcrops, most of them out in the wild, a few as cover on the site
	var n := 0
	for k in range(900):
		if n >= OUTCROPS:
			break
		var c := Vector2(rng.randf_range(5, W - 5), rng.randf_range(Gen.RIDGE + 4, H - 5))
		var r := Vector2(1, 0.72) * rng.randf_range(1.5, 5.4)
		if wild and _in_site(m, c):
			r = r.limit_length(2.6)
		var foot := 1.5 if rng.randf() < 0.6 else 0.0
		if not _open(busy, c, r + Vector2(foot + 1.0, foot + 1.0)):
			continue
		n += 1
		_blob(nat, c, r + Vector2(foot, foot), Gen.NAT_SHELF)
		_blob(nat, c, r, Gen.NAT_ROCK)
		if r.x > 2.4:
			_blob(nat, c + Vector2(rng.randf_range(-0.6, 0.6), -0.4), r * 0.58, Gen.NAT_CRAG)
			m.crags = m.get("crags", []) + [c]
		_mark(busy, Rect2i(Vector2i(c - r) - Vector2i(3, 3), Vector2i(r * 2.0) + Vector2i(7, 7)))
	n = 0
	for k in range(300):
		if n >= SHELVES:
			break
		var c := Vector2(rng.randf_range(6, W - 6), rng.randf_range(Gen.RIDGE + 5, H - 6))
		var r := Vector2(rng.randf_range(2.5, 6.5), rng.randf_range(1.6, 3.2))
		if _open(busy, c, r + Vector2.ONE):
			n += 1
			_blob(nat, c, r, Gen.NAT_SHELF)
			_mark(busy, Rect2i(Vector2i(c - r) - Vector2i(2, 2), Vector2i(r * 2.0) + Vector2i(5, 5)))
	for i in range(nat.size()):
		if nat[i] >= Gen.NAT_ROCK:
			m.block[i] = 1
	m.nat = nat

static func _in_site(m: Dictionary, c: Vector2) -> bool:
	for r: Rect2i in m.rooms:
		if r.has_point(Vector2i(c)):
			return true
	return false

static func _in_blob(c: Vector2, r: Vector2, x: int, y: int) -> bool:
	return ((Vector2(x + 0.5, y + 0.5) - c) / r).length_squared() <= 1.0

static func _open(busy: PackedByteArray, c: Vector2, r: Vector2) -> bool:
	for y in range(floori(c.y - r.y), ceili(c.y + r.y) + 1):
		for x in range(floori(c.x - r.x), ceili(c.x + r.x) + 1):
			if _in_blob(c, r, x, y) and (x < 0 or y < 0 or x >= Gen.W or y >= Gen.H or busy[y * Gen.W + x] != 0):
				return false
	return true

static func _blob(nat: PackedByteArray, c: Vector2, r: Vector2, k: int):
	for y in range(floori(c.y - r.y), ceili(c.y + r.y) + 1):
		for x in range(floori(c.x - r.x), ceili(c.x + r.x) + 1):
			if _in_blob(c, r, x, y):
				nat[y * Gen.W + x] = k

## Streams, washes and cracks winding along the terraces, three tiles wide.
## They stop short of whatever is in the way, so a track is a ford.
static func _gullies(m: Dictionary, rng: RandomNumberGenerator, nat: PackedByteArray, busy: PackedByteArray):
	var nz := FastNoiseLite.new()
	nz.seed = rng.randi()
	nz.frequency = 0.035
	var rows: Array = []
	for k in range(24):
		if rows.size() >= GULLIES:
			break
		var y0 := rng.randf_range(Gen.RIDGE + 6, Gen.H - 8)
		if rows.any(func(q): return absf(q - y0) < 11.0):
			continue
		var run: Array = []
		var runs: Array = []
		for x in range(Gen.W):
			var y := int(y0 + nz.get_noise_2d(x, y0 * 9.0) * 12.0)
			var ok := y > 1 and y < Gen.H - 2
			for d in [-1, 0, 1]:
				ok = ok and busy[(y + d) * Gen.W + x] == 0
			if ok:
				run.append(Vector2i(x, y))
			if not ok or x == Gen.W - 1:
				if run.size() >= 8:
					runs.append(run)
				run = []
		var total := 0
		for r in runs:
			total += r.size()
		if total < 22:
			continue
		rows.append(y0)
		for r in runs:
			for q: Vector2i in r:
				for d in [-1, 0, 1]:
					if absi(d) == 0 or (q.x > r[0].x and q.x < r[-1].x):      # tapered ends
						nat[(q.y + d) * Gen.W + q.x] = Gen.NAT_GULLY
			m.gullies.append(r)
		for r in runs:
			for q: Vector2i in r:
				_mark(busy, Rect2i(q.x - 2, q.y - 3, 5, 7))

# ===================================================== what stands on it

static func stand(m: Dictionary, site: Dictionary):
	var rng := _rng(site, 0x7a11)
	var style := str(m.get("style", "meadow"))
	var rock: String = ROCK_OF.get(style, "stone")
	# weathered stacks crown the tallest outcrops
	for c in m.get("crags", []):
		if rng.randf() < 0.5:
			_prop(m, "vx_wd_spire_%s_v2" % rock, (c as Vector2) * T, Vector2.ZERO, rng.randf_range(0.6, 0.8))
	_strew(m, rng, "vx_wd_spire_" + rock, Vector2(34, 24), 7, 0.8, 1.15)
	_strew(m, rng, "vx_wd_spire_%s_v2" % rock, Vector2(34, 24), 7, 0.7, 1.1)
	for i in range(2):
		var p := _find(m, rng, 72.0)
		if p != Vector2.INF:
			_span(m, "vx_wd_arch_" + rock, p, 48.0, Vector2(28, 24))
	match style:
		"meadow":
			_strew(m, rng, "vx_wd_log", Vector2(92, 18), 6, 0.8, 1.05)
		"ash":
			_strew(m, rng, "vx_wd_fumarole", Vector2(34, 26), 9, 0.8, 1.2)
		"sand", "snow":
			var q := _find(m, rng, 56.0)
			if q != Vector2.INF:
				_prop(m, "vx_wd_ribs", q, Vector2(76, 14))

static func _find(m: Dictionary, rng: RandomNumberGenerator, r: float) -> Vector2:
	for k in range(160):
		var p := Vector2(rng.randf_range(6, Gen.W - 6), rng.randf_range(Gen.RIDGE + 4, Gen.H - 6)) * T
		var ok := Gen._free(m, p, r)
		for d in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -0.5), Vector2(0, 0.5)]:
			ok = ok and Gen._free(m, p + (d as Vector2) * r, 8.0)
		if ok and not _points(m).any(func(q): return (q as Vector2).distance_to(p) < r + 40.0):
			return p
	return Vector2.INF

static func _strew(m: Dictionary, rng: RandomNumberGenerator, model: String, solid: Vector2, n: int, k0: float, k1: float):
	for i in range(n):
		var p := _find(m, rng, solid.x * 0.6)
		if p != Vector2.INF:
			var k := rng.randf_range(k0, k1)
			_prop(m, model, p, solid * k, k)

## Something walked under: solid only at its two feet.
static func _span(m: Dictionary, model: String, p: Vector2, half: float, foot: Vector2):
	_prop(m, model, p)
	for s in [-half, half]:
		m.solids.append(Rect2(p + Vector2(s, 0) - foot * 0.5, foot))

## _try(), but clear of people and loot too.
static func _place(m: Dictionary, model: String, p: Vector2, solid: Vector2) -> bool:
	var box := Rect2(p - solid * 0.5, solid).grow(20.0)
	for q in _points(m):
		if box.has_point(q):
			return false
	for c in m.covers:
		if (c as Rect2).intersects(box.grow(-16.0)):
			return false
	return _try(m, model, p, solid)

static func camp(m: Dictionary, rng: RandomNumberGenerator):
	var r: Rect2i = m.camp
	var c := Vector2(r.get_center()) * T
	m.fires = []
	for s in [-1.0, 1.0]:
		if _place(m, "vx_wd_tower", c + Vector2(s * 15.0, -8.0 if s < 0.0 else 7.0) * T, Vector2(40, 34)):
			m.lamps.append(c + Vector2(s * 15.0, -6.5 if s < 0.0 else 8.5) * T)
	var n := 0
	for q in [Vector2(-8.5, -4.5), Vector2(8.0, -5.0), Vector2(-7.0, 3.5), Vector2(8.5, 1.5), Vector2(12.5, -1.5), Vector2(-13.0, -0.5)]:
		if _place(m, "vx_wd_tent" if n % 2 == 0 else "vx_wd_tent_v2", c + (q + Vector2(rng.randf_range(-0.5, 0.5), 0)) * T, Vector2(56, 34)):
			n += 1
	for q in [Vector2(-3.5, 4.5), Vector2(4.8, -1.0), Vector2(-11.0, 3.0)]:
		if _place(m, "vx_wd_fire", c + q * T, Vector2(26, 22)):
			m.fires.append(c + q * T)
			m.lamps.append(c + q * T)
	_span(m, "vx_wd_scrapgate", Vector2(r.get_center().x + 1.0, r.end.y - 1.0) * T, 54.0, Vector2(18, 14))
	_berms(m, rng, r.position.x + 2.0, r.end.x - 2.0, r.position.y + 0.8)

static func bunker(m: Dictionary, rng: RandomNumberGenerator):
	var r: Rect2i = m.bunker
	var c := Vector2(r.get_center()) * T
	# poured walls for the old scrap ones, and most of the gaps closed up
	var y1 := float(r.end.y - 1) * T
	var x0 := float(r.position.x + 1) * T
	var x1 := float(r.end.x - 1) * T
	for pr in m.props:
		if pr[0] == "vx_ter_scrapwall":
			pr[0] = "vx_wd_wall"
	var old: Array = m.props.filter(func(pr): return pr[0] == "vx_wd_wall")
	for pr in old:
		var side: bool = float(pr[2]) != 0.0
		for d in [-1.0, 1.0]:
			var p: Vector2 = pr[1] + (Vector2(0, d * 36.0) if side else Vector2(d * 34.0, 0))
			if p.x < x0 - 1.0 or p.x > x1 + 1.0 or (absf(p.x - c.x) < 100.0 and p.y > c.y) or p.y > y1 + 1.0 or rng.randf() < 0.12:
				continue
			Gen._prop(m, "vx_wd_wall", p, pr[2], 1.0, Vector2(12, 34) if side else Vector2(34, 12), 0, true)
	_span(m, "vx_wd_bgate", Vector2(c.x, y1), 63.0, Vector2(24, 22))
	m.lamps.append(Vector2(c.x, y1 + 20.0))
	for s in [-1.0, 1.0]:
		if _place(m, "vx_wd_guard", c + Vector2(s * 13.0, -6.0) * T, Vector2(46, 38)):
			m.lamps.append(c + Vector2(s * 13.0, -4.4) * T)
	# the blockhouse on its footing, cable trenches across the yard
	var t := Gen.tile_of(c + Vector2(0, -3.0 * T))
	footing(m, Rect2i(t.x - 4, t.y - 2, 9, 5))
	footing(m, Rect2i(r.position.x + 5, r.end.y - 8, 7, 4))
	footing(m, Rect2i(r.end.x - 12, r.end.y - 8, 7, 4))
	trench(m, r.position.x + 3, r.end.x - 3, r.position.y + 13)
	for i in range(8):
		_place(m, "vx_wd_bags", c + Vector2(rng.randf_range(-17, 17), rng.randf_range(-1, 8)) * T, Vector2(48, 16))
	_place(m, "vx_bd_tanks", c + Vector2(-18.0, -2.0) * T, Vector2(58, 30))
	_place(m, "vx_bd_mast", c + Vector2(18.0, 0.0) * T, Vector2(22, 22))

static func cave(m: Dictionary, rng: RandomNumberGenerator):
	var r: Rect2i = m.cave
	var top := float(r.position.y) * T
	var c := Vector2(r.get_center()) * T
	# the cliff's own mouth takes the place of the boulders in the middle
	var hit := func(p: Vector2) -> bool: return absf(p.x - c.x) < 128.0 and p.y < top + 2.2 * T
	m.props = m.props.filter(func(pr): return not (str(pr[0]).begins_with("vx_ter_") and hit.call(pr[1])))
	m.covers = m.covers.filter(func(q): return not hit.call((q as Rect2).get_center()))
	var p := Vector2(c.x, top + 0.8 * T)
	_prop(m, "vx_wd_mouth", p)
	for s in [-80.0, 80.0]:
		m.solids.append(Rect2(p + Vector2(s - 30.0, -24.0), Vector2(60, 44)))
	m.solids.append(Rect2(p + Vector2(-60.0, -24.0), Vector2(120, 14)))
	m.lamps.append(p + Vector2(-22, 26))
	m.lamps.append(p + Vector2(22, 26))
	for i in range(16):
		var side := -1.0 if i % 2 == 0 else 1.0
		var q := Vector2(c.x + side * rng.randf_range(6.0, 24.0) * T, top + rng.randf_range(2.5, float(r.size.y) - 3.0) * T)
		if _place(m, "vx_wd_mite" if i % 3 else "vx_wd_mite_v2", q, Vector2(26, 18)) and i % 3 == 0:
			m.glows = m.get("glows", []) + [q]

static func crash(m: Dictionary, rng: RandomNumberGenerator):
	var c: Vector2 = m.wreck.p
	var a: float = m.wreck.a
	m.smoke = [c + Vector2(-60, -14).rotated(a), c + Vector2(70, 6).rotated(a), c + Vector2(-170, 20).rotated(a)]
	var spots := [["vx_wd_frame", Vector2(-250, -10)], ["vx_wd_frame_v2", Vector2(-360, 26)], ["vx_wd_fin", Vector2(-460, -34)], ["vx_wd_frame_v2", Vector2(200, -36)]]
	for s in spots:
		var p: Vector2 = c + (s[1] as Vector2).rotated(a)
		if s[0] == "vx_wd_fin":
			_place(m, s[0], p, Vector2(50, 20))
		elif _free(m, Rect2(p - Vector2(42, 14), Vector2(84, 28))):
			_span(m, s[0], p, 32.0, Vector2(16, 20))
	# earth thrown up either side of the furrow
	for i in range(13):
		for s in [-1.0, 1.0]:
			if rng.randf() < 0.75:
				_place(m, "vx_bd_berm" if rng.randf() < 0.5 else "vx_bd_berm_v2", c + Vector2(-60.0 - 62.0 * i, s * rng.randf_range(74.0, 92.0)).rotated(a), Vector2(56, 20))

static func ore(m: Dictionary, rng: RandomNumberGenerator):
	var f: Rect2i = m.field
	for i in range(3):
		var k := 0
		while k < 14:
			k += 1
			var p := Vector2(float(f.position.x) + f.size.x * (0.2 + 0.3 * i) + rng.randf_range(-7, 7), rng.randf_range(f.position.y + 4, f.end.y - 5)) * T
			if _place(m, "vx_wd_rig", p, Vector2(56, 46)):
				m.lamps.append(p + Vector2(0, 40))
				if _place(m, "vx_wd_belt", p + Vector2(104, 8), Vector2(110, 18)):
					_place(m, "vx_wd_heap", p + Vector2(184, 14), Vector2(52, 34))
				_place(m, "vx_bd_tanks", p + Vector2(-78, 4), Vector2(58, 30))
				break
	for i in range(4):
		_mast(m, Vector2(f.position.x + f.size.x * (0.1 + 0.27 * i), f.position.y + (3 if i % 2 == 0 else f.size.y - 3)) * T)
	_berms(m, rng, f.position.x + 3.0, f.end.x - 3.0, f.position.y + 0.8)

# ============================================================== the scene

const WCAST := {
	"vx_wd_arch": [[Vector2(-47, 0), Vector2(26, 22), 0.0, 40.0], [Vector2(47, 0), Vector2(26, 22), 0.0, 40.0], [Vector2.ZERO, Vector2(90, 20), 46.0, 16.0]],
	"vx_wd_scrapgate": [[Vector2(-54, 0), Vector2(14, 12), 0.0, 60.0], [Vector2(54, 0), Vector2(14, 12), 0.0, 60.0], [Vector2.ZERO, Vector2(120, 10), 56.0, 10.0]],
	"vx_wd_bgate": [[Vector2(-63, 0), Vector2(24, 22), 0.0, 60.0], [Vector2(63, 0), Vector2(24, 22), 0.0, 60.0], [Vector2.ZERO, Vector2(148, 18), 52.0, 12.0]],
	"vx_wd_frame": [[Vector2(-32, 0), Vector2(12, 20), 0.0, 40.0], [Vector2(32, 0), Vector2(12, 20), 0.0, 30.0], [Vector2.ZERO, Vector2(50, 18), 46.0, 6.0]],
	"vx_wd_ribs": [[Vector2.ZERO, Vector2(80, 6), 40.0, 8.0]],
	"vx_wd_tower": [[Vector2.ZERO, Vector2(34, 30), 0.0, 4.0], [Vector2.ZERO, Vector2(38, 34), 44.0, 16.0]],
	"vx_wd_rig": [[Vector2.ZERO, Vector2(54, 44), 0.0, 8.0], [Vector2.ZERO, Vector2(18, 16), 0.0, 60.0]],
	"vx_wd_mouth": [[Vector2(-80, 0), Vector2(62, 40), 0.0, 50.0], [Vector2(80, 0), Vector2(62, 40), 0.0, 50.0], [Vector2(0, -2), Vector2(120, 34), 40.0, 20.0]]}

func _init(scene):
	super(scene)
	# the ground's own shadows fall away from this sun; keep a little of them
	# to the south, where the camera sees them
	var sd: Vector3 = sc.look.get("sun_dir", Vector3(-0.6, 0.3, 0.7))
	sun = Vector2(clampf(-sd.x / sd.z * 0.6, -0.55, 0.55), 0.2)

func build():
	super.build()
	for pr in sc.props:
		if pr[0] == "vx_wd_fumarole":
			steam.append([pr[1], 22.0, 1.0])

func _cast_prop(by: Dictionary, pr: Array):
	var nm: String = pr[0]
	if Flora.shade_of(self, by, nm, pr[1], pr[3]):
		return
	for k in WCAST:
		if nm.begins_with(k):
			for c in WCAST[k]:
				_cast(by, pr[1] + (c[0] as Vector2) * pr[3], (c[1] as Vector2) * pr[3], float(c[2]) * pr[3], float(c[3]) * pr[3])
			return
	super(by, pr)

func draw(v):
	super.draw(v)
	for p in sc.map.get("fires", []):
		if sc.visible_at(p, 90.0):
			v.add_light(p, sc.ground_lift(p) + 14.0, 130.0, Color(1.0, 0.55, 0.2), 1.0 + 0.25 * sin(sc.t * 9.0 + p.x) * sin(sc.t * 5.3))
	for p in sc.map.get("glows", []):
		if sc.visible_at(p, 60.0):
			v.add_light(p, sc.ground_lift(p) + 34.0, 80.0, Color(0.3, 1.0, 0.85), 0.8)

func shade(ci: CanvasItem):
	super.shade(ci)
	var col: Color = sc.map.land.get("glint", GLINT.get(str(sc.map.get("style", "")), Color(0, 0, 0, 0)))
	if col.a <= 0.0 or not (sc.water.kind in sc.water.GLOWS or sc.water.kind < 0):
		return          # only what glows lights its banks
	var runs: Array = sc.map.gullies
	for i in range(runs.size()):
		var r: Array = runs[i]
		var n := maxi(1, r.size() / 9)
		for k in range(n):
			var u := fposmod(sc.t * 1.1 / r.size() + float(k) / n + i * 0.3, 1.0) * (r.size() - 1)
			var p := Vector2(r[int(u)]).lerp(Vector2(r[mini(int(u) + 1, r.size() - 1)]), fposmod(u, 1.0))
			p = (p + Vector2(0.5, 0.5)) * T
			if sc.visible_at(p, 70.0):
				p.y -= sc.ground_lift(p) * sc.vox.view_tan
				ci.draw_texture_rect(_glow(), Rect2(p - Vector2(40, 9), Vector2(80, 18)), false, Color(col, col.a * sin(PI * u / r.size())))

## Smoke off the wreck and the fires, embers in it.
func fx(ci: CanvasItem, vt: float):
	super.fx(ci, vt)
	for l in [[sc.map.get("smoke", []), 1.0], [sc.map.get("fires", []), 0.45]]:
		for p: Vector2 in l[0]:
			var k0: float = l[1]
			if not sc.visible_at(p, 140.0):
				continue
			for k in range(9):
				var u := fposmod(sc.t * 0.11 + k / 9.0 + p.x * 0.013, 1.0)
				var r := (9.0 + 34.0 * u) * (0.5 + 0.5 * k0)
				var q := p + Vector2(sin(u * 3.0 + k * 1.7) * 8.0 + u * u * 60.0, -(sc.ground_lift(p) + 14.0 + u * 150.0 * k0) * vt)
				ci.draw_texture_rect(_glow(), Rect2(q - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(0.09, 0.08, 0.09, 0.4 * k0 * sin(sqrt(u) * PI)))
			for k in range(6):
				var u := fposmod(sc.t * 0.35 + k * 0.167 + p.y * 0.01, 1.0)
				var q := p + Vector2(sin(u * 7.0 + k * 2.1) * 9.0 + u * 14.0, -(sc.ground_lift(p) + 10.0 + u * 70.0) * vt)
				ci.draw_rect(Rect2(q, Vector2(1.6, 1.6)), Color(1.0, 0.6, 0.2, 0.9 * (1.0 - u)))
