extends "res://src/planets/city_depth.gd"
## Depth for the working sites on planets: your land claims, frontier
## outposts and landing zones. Buildings stand on raised concrete footings,
## service trenches run between them under grates, pipe racks cross over the
## trenches, floodlight masts and container stacks stand tall round the edge,
## and everything casts a shadow (the city streets' mesh, city_depth.gd).
## The static half is called by surface_gen.gd while the map is built; one
## instance per scene (surface.gd `depth`) draws the shadows, the drones
## that fly the silo's ore out to the pad, and steam.
## Models: art/voxel/pipeline/base_depth.py (vx_bd_*).

const KINDS := ["claim", "outpost", "lz"]
const HOPS := 2                 # freight drones on the run
const HOP_Z := 74.0

# =================================================================== the map

static func _surf(m: Dictionary, x: int, y: int, s: int):
	if x < 1 or y < 1 or x >= Gen.W - 1 or y >= Gen.H - 1:
		return
	var i := Gen.idx(x, y)
	if m.ramp[i] == 0 and not int(m.surf[i]) in [Gen.SURF_PAD, Gen.SURF_DAIS]:
		m.surf[i] = s

## A raised footing.
static func footing(m: Dictionary, r: Rect2i):
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			_surf(m, x, y, Gen.SURF_DAIS)

## A grated trench along row y; it stops at pads and footings.
static func trench(m: Dictionary, x0: int, x1: int, y: int):
	for x in range(x0, x1):
		_surf(m, x, y, Gen.SURF_CHANNEL)
	m.chans = m.get("chans", []) + [Rect2(x0 * T, y * T, (x1 - x0) * T, T)]

static func _rack(m: Dictionary, p: Vector2, n: int):
	for s in [-28.0, 30.0]:
		if not _free(m, Rect2(p + Vector2(s - 6.0, -10.0), Vector2(12, 20))):
			return
	_prop(m, "vx_bd_rack" if n % 2 == 0 else "vx_bd_rack_v2", p)
	for s in [-28.0, 30.0]:         # you walk under it, between its legs
		m.solids.append(Rect2(p + Vector2(s - 3.0, -9.0), Vector2(6, 18)))

static func _mast(m: Dictionary, p: Vector2):
	if _try(m, "vx_bd_mast", p, Vector2(22, 22)):
		m.lamps.append(p + Vector2(0, 26))

## Spoil heaped along a line, with gaps to walk through.
static func _berms(m: Dictionary, rng: RandomNumberGenerator, x0: float, x1: float, y: float):
	var x := x0
	var n := 0
	while x < x1:
		if n % 3 != 2:
			_try(m, "vx_bd_berm" if rng.randf() < 0.5 else "vx_bd_berm_v2", Vector2(x, y + rng.randf_range(-0.5, 0.5)) * T, Vector2(62, 20))
		x += rng.randf_range(3.4, 4.6)
		n += 1

## Your claim: a footing under every module, a trench along each row of
## them, racks where two cells meet, masts at the corners.
static func claim(m: Dictionary, site: Dictionary, sizes: Dictionary):
	var plot: Rect2i = m.plot
	var rows := {}
	for md in site.get("modules", []):
		var key := str(md.key)
		if not sizes.has(key):
			continue
		var r: Rect2i = Gen.claim_cell_rect(int(md.x), int(md.y), Gen._claim_size(key))
		var w := mini(r.size.x, 2 * ceili((float((sizes[key][2] as Vector2).x) + 16.0) / T * 0.5))
		footing(m, Rect2i(r.position.x + (r.size.x - w) / 2, r.position.y, w, r.size.y - 1))
		var row: Array = rows.get(int(md.y), [r.position.x, r.end.x])
		rows[int(md.y)] = [mini(row[0], r.position.x), maxi(row[1], r.end.x)]
		if key in ["silo", "refinery", "terminal"] and not m.has("hop"):
			m.hop = [Vector2(r.get_center()) * T, m.pads[0].c]
		if key in ["refinery", "lab", "geo", "drill"] and bool(md.get("on", true)):
			m.vents = m.get("vents", []) + [Vector2(r.get_center()) * T + Vector2(-30, -8)]
	for cy in rows:
		if int(rows[cy][1]) - int(rows[cy][0]) <= Gen.CLAIM_CELL:
			continue                    # one module on its own needs no trench
		var y := plot.position.y + (int(cy) + 1) * Gen.CLAIM_CELL - 1
		trench(m, int(rows[cy][0]), int(rows[cy][1]), y)
		var n := 0
		for x in range(int(rows[cy][0]) + Gen.CLAIM_CELL, int(rows[cy][1]), Gen.CLAIM_CELL):
			if m.surf[Gen.idx(x, y)] == Gen.SURF_CHANNEL and m.surf[Gen.idx(x - 1, y)] == Gen.SURF_CHANNEL:
				_rack(m, Vector2(x, y + 0.5) * T, n)
			n += 1

## After the fence and paths, so nothing stands in their way.
static func claim_edge(m: Dictionary, rng: RandomNumberGenerator):
	var plot := Rect2(Vector2((m.plot as Rect2i).position) * T, Vector2((m.plot as Rect2i).size) * T)
	for c in [Vector2(-1.4, 1.5), Vector2(1.4, 1.5), Vector2(-1.4, -1.5), Vector2(1.4, -1.5)]:
		_mast(m, Vector2(plot.position.x if c.x < 0.0 else plot.end.x, plot.position.y if c.y > 0.0 else plot.end.y) + (c as Vector2) * T)
	_berms(m, rng, plot.position.x / T + 2.0, plot.end.x / T - 1.0, plot.position.y / T - 2.6)
	var pd: Rect2i = m.pads[0].r
	_yard(m, Vector2(pd.end.x + 4.5, pd.position.y + 7.0) * T)

## Freight waiting beside a pad: two container stacks and the fuel tanks.
static func _yard(m: Dictionary, p: Vector2):
	_try(m, "vx_cd_stack", p, Vector2(84, 38))
	_try(m, "vx_cd_stack_v3", p + Vector2(10, 74), Vector2(84, 38))
	_try(m, "vx_bd_tanks", p + Vector2(0, 142), Vector2(58, 30))
	m.lamps.append(p + Vector2(0, 36))

static func outpost(m: Dictionary, rng: RandomNumberGenerator):
	var y: Rect2i = m.yard
	var cx := y.get_center().x
	footing(m, Rect2i(cx - 12, y.position.y, 6, 3))
	footing(m, Rect2i(cx + 5, y.position.y, 6, 3))
	footing(m, Rect2i(cx + 15, y.position.y + 3, 4, 4))
	footing(m, Rect2i(cx - 18, y.position.y + 8, 4, 4))
	trench(m, y.position.x + 1, y.end.x - 1, y.position.y + 5)
	for i in range(4):
		_rack(m, Vector2(cx + [-14.5, -3.5, 2.5, 13.0][i], y.position.y + 5.5) * T, i)
	for sx in [y.position.x + 1.0, y.end.x - 1.0]:
		_mast(m, Vector2(sx, y.end.y - 1.5) * T)
	_berms(m, rng, y.position.x + 1.0, y.end.x - 1.0, y.position.y - 1.4)
	var pd: Rect2i = m.pads[0].r
	_yard(m, Vector2(pd.end.x + 4.5, pd.position.y + 4.0) * T)
	m.hop = [Vector2(cx + 17, y.position.y + 5) * T, m.pads[0].c]
	m.vents = [Vector2(cx + 16.0, y.position.y + 4.4) * T]
	if m.has("post"):
		var p: Rect2i = m.post
		footing(m, Rect2i(p.position.x, p.position.y - 1, p.size.x, 3))

static func landing_zone(m: Dictionary, _rng: RandomNumberGenerator):
	var pz: Rect2i = m.plaza
	footing(m, Rect2i(pz.position.x, pz.position.y - 2, pz.size.x, 4))
	trench(m, pz.position.x, pz.end.x, pz.position.y + 4)
	for i in range(m.pads.size()):
		var r: Rect2i = m.pads[i].r
		_mast(m, Vector2(r.end.x + 1.5, r.position.y - 1.6) * T)
	var last: Rect2i = m.pads[-1].r
	_yard(m, Vector2(last.end.x + 5.0, last.position.y + 5.0) * T)
	m.hop = [Vector2(last.end.x + 5.0, last.position.y + 5.0) * T, m.pads[0].c]

# ================================================================= the scene

func build():
	super.build()
	chans = sc.map.get("chans", [])
	for p in sc.map.get("vents", []):
		steam.append([p, 40.0, 0.7])

## Only the footings' edges: the ground's own steps are ragged rock.
func _cast_walls(by: Dictionary):
	var m: Dictionary = sc.map
	var vt: float = sc.vox.view_tan
	for y in range(2, Gen.H - 1):
		for x in range(2, Gen.W - 1):
			var i := Gen.idx(x, y)
			if m.surf[i] == Gen.SURF_DAIS or m.ramp[i] != 0:
				continue
			var o := Vector2(x, y) * T - Vector2(0, sc.ground_lift((Vector2(x, y) + Vector2(0.5, 0.5)) * T) * vt)
			if m.surf[i - Gen.W] == Gen.SURF_DAIS:
				_quad(by, [o, o + Vector2(T, 0), o + Vector2(T, 10), o + Vector2(0, 10)], [0.45, 0.45, 0.0, 0.0])
			if m.surf[i - 1] == Gen.SURF_DAIS:
				_quad(by, [o, o + Vector2(7, 0), o + Vector2(7, T), o + Vector2(0, T)], [0.4, 0.0, 0.0, 0.4])

## A freight drone's round trip: [point, height, heading, loaded].
func hop_at(i: int) -> Array:
	var a: Vector2 = sc.map.hop[0]
	var b: Vector2 = sc.map.hop[1]
	var u := fposmod(sc.t / 26.0 + float(i) / HOPS, 1.0)
	var out := u < 0.5
	var k := smoothstep(0.08, 0.92, u * 2.0 if out else 2.0 - u * 2.0)
	var side := (b - a).orthogonal().normalized() * sin(k * PI) * (40.0 if out else -40.0)
	var dip := 1.0 - smoothstep(0.0, 0.16, minf(k, 1.0 - k))
	return [a.lerp(b, k) + side, HOP_Z - 30.0 * dip + sin(sc.t * 1.8 + i * 2.0) * 2.0, (b - a).angle() + (0.0 if out else PI), out]

func draw(v):
	if not sc.map.has("hop"):
		return
	for i in range(HOPS):
		var d := hop_at(i)
		var z: float = sc.ground_lift(sc.map.hop[0]) + float(d[1])
		if sc.visible_at(d[0] - Vector2(0, z * v.view_tan), 60.0):
			v.put("vx_cd_drone", d[0], d[2], 1.3, Color(0, 0, 0, 1), z, d[0].y + 60.0)
			if d[3]:
				v.put("vx_int_cargo_box_small", d[0], d[2], 1.0, Color(0, 0, 0, 1), z - 15.0, d[0].y + 59.9)

func shade(ci: CanvasItem):
	if sc.map.has("hop"):
		for i in range(HOPS):
			_drop(ci, sc.blob(), hop_at(i)[0] + SUN * 40.0, Vector2(24, 16), 0.85)
	for i in range(chans.size()):
		var r: Rect2 = chans[i]
		var u := fposmod(sc.t * 30.0 / r.size.x + i * 0.4, 1.0)
		var p := Vector2(r.position.x + r.size.x * u, r.get_center().y)
		if sc.visible_at(p, 70.0):
			p.y -= sc.ground_lift(p) * sc.vox.view_tan
			ci.draw_texture_rect(_glow(), Rect2(p - Vector2(46, 11), Vector2(92, 22)), false, Color(1.0, 0.7, 0.3, 0.28 * sin(u * PI)))
