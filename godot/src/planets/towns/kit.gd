extends RefCounted
## Tools the outpost plans are drawn with (planets/towns.gd). Everything is in
## tiles. An outline is a hand's: noise pushes every edge about a little.
## A bridge is one call too: bridge() in bridges.gd.
## Order: <name>_land() sets levels (m.lv), water and rock (m.nat_pre), the
## stores and the pad; <name>_town() draws roads and decks, then houses.

const Gen := preload("res://src/planets/surface_gen.gd")
const T := 24.0
const G := 0                     # Gen.SURF_*
const PATH := 1
const PLAZA := 3
const FIELD := 6
const WET := 2                   # Gen.NAT_*
const ROCK := 3
const HOME := 1.32               # houses stand a little larger than they are drawn

static var nz: FastNoiseLite

static func seeded(n: int):
	nz = FastNoiseLite.new()
	nz.seed = n
	nz.frequency = 0.07

# -------------------------------------------------------------------- shapes

static func warp(x: int, y: int, k: float) -> Vector2:
	return Vector2(x + 0.5, y + 0.5) + Vector2(nz.get_noise_2d(x, y), nz.get_noise_2d(x + 400.0, y)) * k * 2.0

static func P(a: Array) -> Array:
	var out := []
	for i in range(0, a.size(), 2):
		out.append(Vector2(a[i], a[i + 1]))
	return out

## Every tile inside an outline (wobbled by k tiles) goes through f(i).
static func area(pts: Array, k: float, f: Callable):
	var p := PackedVector2Array(pts)
	for y in range(Gen.H):
		for x in range(Gen.W):
			if Geometry2D.is_point_in_polygon(warp(x, y, k), p):
				f.call(y * Gen.W + x)

static func oval(c: Vector2, r: Vector2, k: float, f: Callable):
	for y in range(maxi(0, floori(c.y - r.y - k * 2.0)), mini(Gen.H, ceili(c.y + r.y + k * 2.0) + 1)):
		for x in range(maxi(0, floori(c.x - r.x - k * 2.0)), mini(Gen.W, ceili(c.x + r.x + k * 2.0) + 1)):
			if ((warp(x, y, k) - c) / r).length_squared() <= 1.0:
				f.call(y * Gen.W + x)

static func curve(pts: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(pts.size() - 1):
		var a: Vector2 = pts[maxi(0, i - 1)]
		var b: Vector2 = pts[i]
		var c: Vector2 = pts[i + 1]
		var d: Vector2 = pts[mini(pts.size() - 1, i + 2)]
		var n := ceili(b.distance_to(c) * 2.0)
		for j in range(n):
			out.append(b.cubic_interpolate(c, a, d, float(j) / n))
	out.append(pts[-1])
	return out

## A band along a curve, `half` tiles to each side, its width wobbling by `wob`.
static func line(pts: Array, half: float, f: Callable, wob := 0.0):
	var done := {}
	for q in curve(pts):
		var h := half + nz.get_noise_2d(q.x * 2.0, q.y * 2.0) * wob
		for y in range(maxi(0, floori(q.y - h) - 1), mini(Gen.H, ceili(q.y + h) + 1)):
			for x in range(maxi(0, floori(q.x - h) - 1), mini(Gen.W, ceili(q.x + h) + 1)):
				if not done.has(y * Gen.W + x) and Vector2(x + 0.5, y + 0.5).distance_to(q) <= h:
					done[y * Gen.W + x] = true
					f.call(y * Gen.W + x)

# ------------------------------------------------------- what a shape becomes

static func lv(m: Dictionary, l: int) -> Callable:
	return func(i): m.lv[i] = l

static func nat(m: Dictionary, k: int) -> Callable:
	return func(i): m.nat_pre[i] = k

## Water (lava, ice) on level l.
static func wet(m: Dictionary, l: int) -> Callable:
	return func(i):
		m.lv[i] = l
		m.nat_pre[i] = WET

## Bare ground on level l, whatever was there.
static func flat(m: Dictionary, l: int) -> Callable:
	return func(i):
		m.lv[i] = l
		m.nat_pre[i] = 0

static func surf(m: Dictionary, s: int) -> Callable:
	return func(i):
		if m.surf[i] == G and m.nat_pre[i] < 2:
			m.surf[i] = s

## Dry, level and paved: a causeway, a boardwalk, a bridge.
static func deck(m: Dictionary, l: int, s := PLAZA) -> Callable:
	return func(i):
		if not int(m.surf[i]) in [Gen.SURF_PAD, PLAZA, Gen.SURF_DAIS]:
			m.nat_pre[i] = 0
			m.lv[i] = l
			m.surf[i] = s

static func ground(m: Dictionary, l: int) -> void:
	for i in range(Gen.W * Gen.H):
		m.lv[i] = l

## The ridge behind the site comes down in broken steps, not a straight wall.
static func ridge(m: Dictionary):
	for y in range(Gen.RIDGE + 6):
		for x in range(Gen.W):
			var n := nz.get_noise_2d(x * 0.6, 900.0) * 5.0
			for l in range(5, 0, -1):
				var i := y * Gen.W + x
				if y < Gen.RIDGE + 1.5 + n + (5 - l) * 1.3 and m.lv[i] < l:
					m.lv[i] = l
					m.nat_pre[i] = 0

# ------------------------------------------------------------ stores and pads

## One of the four big stores with its top left corner at o, on level l; `room`
## is how much level ground lies round it (less where something runs close by).
static func store(m: Dictionary, kind: String, o: Vector2i, l: int, room := 0.68):
	Gen.flagship().plan(m, kind, o)
	var sz := Vector2(Gen.flagship().size(kind))
	m.stamps[-1].lv = l
	m.stamps[-2].lv = l
	oval(Vector2(o) + sz * 0.5 + Vector2(0, 0.5), sz * room + Vector2(1, 2.5), 1.6, func(i):
		m.lv[i] = l
		m.nat_pre[i] = 0)

static func pad(m: Dictionary, o: Vector2i, l: int):
	var r := Rect2i(o, Vector2i(Gen.PAD, Gen.PAD))
	oval(Vector2(o) + Vector2(7.5, 7.5), Vector2(13, 12.5), 1.4, func(i):
		m.lv[i] = l
		m.nat_pre[i] = 0)
	Gen._stamp(m, r, l, Gen.SURF_PAD)
	m.pads.append({"r": r, "c": Vector2(r.get_center()) * T + Vector2(12, 12), "size": Gen.PAD, "n": 1, "big": false})

## After the land is drawn: stores and pads keep their own level whatever ran over them.
static func finish(m: Dictionary):
	for st in m.stamps:
		var r: Rect2i = st.r
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				m.lv[Gen.idx(x, y)] = int(st.lv)
				m.nat_pre[Gen.idx(x, y)] = 0
		m.bare.append(r)

# --------------------------------------------------------------- roads, houses

## A road, with a lamp by it now and then.
static func road(m: Dictionary, a: Array, half := 1.6, l := -1, s := PATH, lamps := true):
	var pts := P(a)
	line(pts, half, surf(m, s) if l < 0 else deck(m, l, s))
	if lamps:
		var c := curve(pts)
		for i in range(12, c.size() - 6, 22):
			var side := (c[i + 1] - c[i - 1]).orthogonal().normalized() * (half + 0.9) * (1.0 if i % 44 == 12 else -1.0)
			m.place["lamps"] = m.place.get("lamps", []) + [c[i] + side]

## Laid steps up a terrace that faces south, from level l at row y, x0 to x1 (tiles). The cliff
## is squared off behind them, so draw the road straight over; before road().
static func flight(m: Dictionary, x0: int, x1: int, y: int, l: int):
	for x in range(x0, x1 + 1):
		for k in range(-2, 3):
			var i := Gen.idx(x, y + k)
			if k <= 0 or m.nat_pre[i] < WET:       # water or clay at the foot stays
				m.nat_pre[i] = 0
				m.lv[i] = l + (1 if k < 0 else 0)
		m.ramp[Gen.idx(x, y)] = 1
		m.surf[Gen.idx(x, y)] = PLAZA

## The same with a staircase built on it, five tiles wide from x0, so it reads as steps from
## afar whatever the road is laid with. kind: 0 stone, 1 timber, 2 Vharr (outpost_fifth.py stair()).
static func stair(m: Dictionary, kind: int, x0: int, y: int, l: int):
	flight(m, x0, x0 + 4, y, l)
	var p := Vector2(x0 + 2.5, y + 0.5) * T
	m.marks.append({"model": "vx_ob_stair_%d" % kind, "p": p, "sc": 1.0, "up": l, "order": -62.0})
	m.bare.append(Rect2i(x0 - 2, y - 2, 9, 5))
	for s in [-1.0, 1.0]:                             # its walls, and the lamps on them
		m.solids.append(Rect2(p + Vector2(s * 62.6 - 3.0, -13.0), Vector2(6, 26)))
		m.marks.append({"p": p + Vector2(s * 62.6, -15.0), "light": "#ff8a4a" if kind == 2 else "#ffcf8a", "r": 90.0, "high": 40.0, "e": 0.8, "up": l})

## Where a road meets the next terrace it goes up it: a slope three to five
## tiles wide, so that nobody walks round to find one.
static func slopes(m: Dictionary):
	var on := func(x: int, y: int) -> bool:
		var i := Gen.idx(x, y)
		return int(m.surf[i]) in [PATH, PLAZA] and m.ramp[i] == 0 and not m.span.has(i)
	var ok := func(x: int, y: int, d: Vector2i) -> bool:
		var i := Gen.idx(x, y)
		var l := int(m.lv[i])
		var up := Gen.idx(x + d.x, y + d.y)
		var foot := Gen.idx(x - d.x, y - d.y)
		for j in [i, up, foot]:
			if m.nat_pre[j] >= WET or m.ramp[j] != 0 or m.span.has(j) or int(m.surf[j]) in [Gen.SURF_PAD, Gen.SURF_DAIS]:
				return false
		var p := (Vector2(x, y) + Vector2(0.5, 0.5)) * T
		return int(m.lv[up]) == l + 1 and int(m.lv[foot]) == l and not (m.solids as Array).any(func(r): return (r as Rect2).grow(14.0).has_point(p))
	var found: Array = []
	for y in range(8, Gen.H - 4):
		for x in range(4, Gen.W - 4):
			if not on.call(x, y):
				continue
			for d in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1)]:
				var side := Vector2i(absi(d.y), absi(d.x))
				if ok.call(x, y, d) and ok.call(x + side.x, y + side.y, d) and ok.call(x - side.x, y - side.y, d) and on.call(x + d.x * 2, y + d.y * 2):
					var n := 0             # the middle of the road first
					for k in range(-2, 3):
						n += 1 if on.call(x + side.x * k, y + side.y * k) else 0
					found.append([n, Vector2i(x, y), d, side])
	found.sort_custom(func(a, b): return a[0] > b[0])
	var made: Array = []
	for f in found:
		var c: Vector2i = f[1]
		var l := int(m.lv[Gen.idx(c.x, c.y)])
		if made.any(func(q): return q[1] == l and Vector2(q[0] - c).length() < 7.0) or not (ok.call(c.x, c.y, f[2]) and ok.call(c.x + f[3].x, c.y + f[3].y, f[2]) and ok.call(c.x - f[3].x, c.y - f[3].y, f[2])):
			continue
		made.append([c, l])
		var row: Array = [c]
		for s in [1, -1]:
			for k in range(1, 3):
				var q: Vector2i = c + f[3] * k * s
				if not ok.call(q.x, q.y, f[2]) or (k > 1 and not on.call(q.x, q.y)):
					break
				row.append(q)
		for q in row:
			var i := Gen.idx(q.x, q.y)
			m.ramp[i] = {Vector2i(0, -1): 1, Vector2i(1, 0): 2, Vector2i(-1, 0): 3}.get(f[2], 4)
			m.surf[i] = PATH

## The roads slopes() left hanging: paving that carries on over a cliff, most often one it meets on
## the slant, with no way up near by. The cliff is squared off there and gets steps: a staircase
## (`kind` as in stair()) where it faces south and there is room, a plain slope otherwise.
static func climbs(m: Dictionary, kind: int):
	var tried := {}
	for y in range(10, Gen.H - 6):
		for x in range(6, Gen.W - 6):
			for d in [Vector2i(0, 1), Vector2i(1, 0)]:
				var a := Vector2i(x, y)
				if tried.has(a) or not _hangs(m, a, a + d):
					continue
				var best: Array = _climb(m, a, mini(int(m.lv[Gen.idx(a.x, a.y)]), int(m.lv[Gen.idx(a.x + d.x, a.y + d.y)])))
				if best.is_empty():
					tried[a] = true
					if not _trim(m, a):
						_trim(m, a + d)
					continue
				_lay(m, best[1], best[2], best[3], best[4], kind)

const ROUND := 14                # steps along the ground: further than this is not "near by"

## Paving that only spilled over an edge from the road beside it, and leads nowhere, goes.
static func _trim(m: Dictionary, a: Vector2i) -> bool:
	var l := int(m.lv[Gen.idx(a.x, a.y)])
	var bit: Array = [a]
	var k := 0
	while k < bit.size():
		var t: Vector2i = bit[k]
		k += 1
		for d in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]:
			var n: Vector2i = t + d
			var i := Gen.idx(n.x, n.y)
			if int(m.surf[i]) in [Gen.SURF_PAD, Gen.SURF_DAIS] or m.ramp[i] != 0 or m.span.has(i):
				return false
			if int(m.lv[i]) == l and _paved(m, n) and not bit.has(n):
				bit.append(n)
		if bit.size() > 40:
			return false
	for t in bit:
		m.surf[Gen.idx(t.x, t.y)] = G
	return true

static func _paved(m: Dictionary, t: Vector2i) -> bool:
	return int(m.surf[Gen.idx(t.x, t.y)]) in [PATH, PLAZA]

static func _hangs(m: Dictionary, a: Vector2i, b: Vector2i, reach := ROUND) -> bool:
	if not (_paved(m, a) and _paved(m, b)) or m.lv[Gen.idx(a.x, a.y)] == m.lv[Gen.idx(b.x, b.y)] or m.span.has(Gen.idx(a.x, a.y)) or m.span.has(Gen.idx(b.x, b.y)):
		return false
	var far := {a: 0}
	var queue: Array = [a]
	while not queue.is_empty():
		var t: Vector2i = queue.pop_front()
		for d in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]:
			var n: Vector2i = t + d
			if far.has(n) or n.x < 2 or n.y < 2 or n.x > Gen.W - 3 or n.y > Gen.H - 3 or not Gen._walk_step(m, t, n):
				continue
			if n == b:
				return false
			far[n] = far[t] + 1
			if far[n] < reach:
				queue.append(n)
	return true

## The best place for steps near tile a, up from level l: [cost, middle, way up, half its width, l].
static func _climb(m: Dictionary, a: Vector2i, l: int) -> Array:
	var best: Array = []
	for d in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1)]:
		var side := Vector2i(absi(d.y), absi(d.x))
		var far := 6 if d.y < 0 else 4
		for half in [2, 1]:
			for y in range(maxi(12, a.y - far), mini(Gen.H - 8, a.y + far + 1)):
				for x in range(maxi(8, a.x - far), mini(Gen.W - 8, a.x + far + 1)):
					var c := Vector2i(x, y)
					var cost: float = Vector2(c - a).length() * 0.5 + (0.0 if d.y < 0 else 7.0) + (0.0 if half == 2 else 5.0)
					if not best.is_empty() and cost >= best[0]:
						continue
					# a road at the top and at the foot, each on its own level
					var top: Vector2i = c + d * 3
					var foot: Vector2i = c - d * 3
					if not (_paved(m, c) and _paved(m, top) and _paved(m, foot)) or int(m.lv[Gen.idx(top.x, top.y)]) != l + 1 or int(m.lv[Gen.idx(foot.x, foot.y)]) != l:
						continue
					var free := true
					var cut := 0             # tiles that would have to rise or sink
					for k in range(-2, 3):
						for q in range(-half, half + 1):
							var t: Vector2i = c + d * k + side * q
							var i := Gen.idx(t.x, t.y)
							free = free and m.nat_pre[i] < WET and m.ramp[i] == 0 and not m.span.has(i) and int(m.lv[i]) in [l, l + 1] and int(m.surf[i]) in [G, PATH, PLAZA]
							cut += int(int(m.lv[i]) != l + int(k > 0))
							cost += 0.0 if _paved(m, t) else 0.5
						if not free:
							break
					cost += cut * 0.4
					if not free or (d.y >= 0 and cut > 4 * half + 2) or (not best.is_empty() and cost >= best[0]):
						continue
					var room := Rect2(Vector2(c) * T, Vector2(T, T)).grow_individual(T * half * side.x + T * 2 * side.y, T * half * side.y + T * 2 * side.x, T * half * side.x + T * 2 * side.y, T * half * side.y + T * 2 * side.x).grow(-2.0)
					if (m.solids as Array).any(func(r): return (r as Rect2).intersects(room)) or (m.stores as Array).any(func(st): return Rect2(Vector2(st.o) * T, Vector2(Gen.flagship().size(str(st.kind))) * T).grow(T * 2.0).intersects(room)):
						continue
					best = [cost, c, d, half, l]
	return best

static func _lay(m: Dictionary, c: Vector2i, d: Vector2i, half: int, l: int, kind: int):
	if d.y < 0 and half == 2:
		stair(m, kind, c.x - 2, c.y, l)
		return
	var side := Vector2i(absi(d.y), absi(d.x))
	for q in range(-half, half + 1):
		for k in range(-2, 3):
			var t: Vector2i = c + d * k + side * q
			m.nat_pre[Gen.idx(t.x, t.y)] = 0
			m.lv[Gen.idx(t.x, t.y)] = l + int(k > 0)
		var i := Gen.idx(c.x + side.x * q, c.y + side.y * q)
		m.ramp[i] = {Vector2i(0, -1): 1, Vector2i(1, 0): 2, Vector2i(-1, 0): 3}.get(d, 4)
		m.surf[i] = PATH

## The edge of a shape round c (tiles) as it looks from its south side: from angle a0 to
## a1, out to where inside(i) stops, the tiles smoothed out of it.
static func outline(c: Vector2, inside: Callable, a0 := -0.25, a1 := PI + 0.25) -> PackedVector2Array:
	const N := 120
	var rim: Array = []
	for i in range(N + 1):
		var d := Vector2.from_angle(lerpf(a0, a1, i / float(N)))
		var r := 0.0
		while r < 90.0:
			var q := c + d * r
			if q.x < 3.0 or q.y < 3.0 or q.x > Gen.W - 3 or q.y > Gen.H - 3 or not inside.call(Gen.idx(int(q.x), int(q.y))):
				break
			r += 0.2
		rim.append(r)
	var run: PackedVector2Array = []
	for i in range(N + 1):
		var sum := 0.0
		var k := 0
		for j in range(maxi(0, i - 3), mini(N, i + 3) + 1):
			sum += rim[j]
			k += 1
		run.append(c + Vector2.from_angle(lerpf(a0, a1, i / float(N))) * (sum / k + 0.15))
	return run

## Pieces <model>_0.._2 along a line (tiles), standing on level `up`, open where a road climbs.
static func edging(m: Dictionary, model: String, run: PackedVector2Array, up: float, sc := 1.0, step := 48.0, n := 0) -> int:
	var at: PackedVector2Array = load("res://src/planets/towns/bridges.gd")._cut(run, step * sc)
	for i in range(at.size() - 1):
		var p := (at[i] + at[i + 1]) * 0.5
		var t := Gen.tile_of(p)
		var open := false
		for y in range(-2, 3):
			for x in range(-2, 3):
				var j := Gen.idx(clampi(t.x + x, 0, Gen.W - 1), clampi(t.y + y, 0, Gen.H - 1))
				open = open or m.ramp[j] != 0 or m.surf[j] == Gen.SURF_PAD
		if open or (m.stores as Array).any(func(st): return Rect2(Vector2(st.o) * T, Vector2(Gen.flagship().size(str(st.kind))) * T).grow(16.0).has_point(p)):
			continue
		m.marks.append({"model": "%s_%d" % [model, n % 3], "p": p, "a": wrapf((at[i + 1] - at[i]).angle(), -PI * 0.5, PI * 0.5), "sc": 1.03 * sc, "up": up})
		m.bare.append(Rect2i(t - Vector2i(1, 1), Vector2i(3, 3)))
		n += 1
	return n

## The steps of a hill round c (tiles), levels `from` to `to`, held up by walls of
## field stone where they face you, open where a road climbs. After slopes().
static func terrace(m: Dictionary, model: String, c: Vector2, from: int, to: int):
	var n := 0
	for l in range(from, to + 1):
		n = edging(m, model, outline(c, func(i): return m.lv[i] >= l), float(l - 1), 1.0, 48.0, n)

## Paving that spreads out before a store's front, with a loose edge.
static func apron(m: Dictionary):
	for st in m.stores:
		var sz := Vector2(Gen.flagship().size(str(st.kind)))
		oval(Vector2(st.o) + Vector2(sz.x * 0.5, sz.y + 1.0), Vector2(sz.x * 0.46, 3.4), 1.5, func(i):
			if m.lv[i] == m.lv[Gen.idx(st.o.x + 4, st.o.y + 4)]:
				surf(m, PATH).call(i))

static func put(m: Dictionary, model: String, x: float, y: float, solid := Vector2.ZERO, sc := 1.0):
	Gen._prop(m, model, Vector2(x, y) * T, 0.0, sc, solid * sc)

## The landmark. `more` as towns.gd draw() reads it: n frames at fps (`ph` frames ahead), light, r, high, sweep.
## top: a big one is drawn in two parts, cut this many voxels up (outpost_third.py CUT).
static func mark(m: Dictionary, model: String, x: float, y: float, solid: Vector2, sc := 1.0, more := {}):
	var k := {"model": model, "p": Vector2(x, y) * T, "sc": sc}
	k.merge(more)
	m.marks.append(k)
	if more.has("top"):
		var up := {"model": model + "_top", "p": k.p, "sc": sc, "z": float(more.top) * Gen.VOX * sc, "order": 0.5}
		up.merge({"n": more.n, "fps": more.fps} if more.has("n") else {})
		m.marks.append(up)
	if solid != Vector2.ZERO:
		var r := Rect2(k.p - solid * sc * 0.5, solid * sc)
		m.solids.append(r)
		m.bare.append(Rect2i(Gen.tile_of(r.position), Gen.tile_of(r.end) - Gen.tile_of(r.position) + Vector2i.ONE).grow(1))

static func glow(m: Dictionary, x: float, y: float, col: String, r := 150.0, high := 30.0, e := 1.0):
	m.marks.append({"p": Vector2(x, y) * T, "light": col, "r": r, "high": high, "e": e})

## How much ground a model covers.
static func size_of(md: String) -> Vector2:
	return {"vx_oh_": Vector2(116, 54), "vx_ter": Vector2(84, 34), "vx_cd_": Vector2(64, 40), "vx_wd_": Vector2(62, 40), "vx_hs_": Vector2(70, 46), "vx_ob_": Vector2(62, 24)}.get(md.left(6), Vector2(44, 24))

static func fits(m: Dictionary, p: Vector2, sz: Vector2, on := G) -> bool:
	var box := Rect2(p - sz * 0.5, sz).grow(9.0)
	for r in m.solids + m.place.get("over", []):
		if (r as Rect2).intersects(box):
			return false
	var a := Gen.tile_of(box.position)
	var b := Gen.tile_of(box.end)
	if a.x < 4 or a.y < 9 or b.x > Gen.W - 5 or b.y > Gen.H - 5:
		return false
	for y in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			var i := Gen.idx(x, y)
			if m.surf[i] != on or m.span.has(i) or m.nat_pre[i] != 0 or m.lv[i] != m.lv[Gen.idx(a.x, a.y)]:
				return false
	return true

## Stand a model on level ground as near to c as there is room.
static func near(m: Dictionary, md: String, c: Vector2, far: float, turn := 0) -> bool:
	var sz := size_of(md)
	for k in range(90):
		var p := (c + Vector2.from_angle(k * 2.4 + turn) * far * sqrt(k / 90.0) * Vector2(1.3, 0.8)) * T
		if fits(m, p, sz):
			Gen._prop(m, md, p, 0.0, HOME if md.begins_with("vx_oh_") else 1.0, sz)
			if md.begins_with("vx_oh_"):
				m.lamps.append(p + Vector2(0, sz.y * 0.5 + 12.0))
				m.place["doors"] = m.place.get("doors", []) + [p + Vector2(0, sz.y * 0.5 + 26.0)]
			return true
	return false

## Homes round each spot: the town's two houses in turn, and the things that
## lie about beside them. `n` houses a spot.
static func homes(m: Dictionary, a: Array, bits: Array, n := 3):
	for i in range(a.size() / 2):
		var c := Vector2(a[i * 2], a[i * 2 + 1])
		var sg := -1.0 if i % 2 else 1.0
		for j in range(n):
			near(m, "vx_oh_%s_%d" % [m.place.name, (i + j) % 2], c + [Vector2.ZERO, Vector2(-5.5 * sg, 1.5 if i % 3 else -2.0), Vector2(5.5 * sg, -1.5)][j], 8.0 + minf(j, 1.0), i + j)
		near(m, str(bits[i % bits.size()]), c + Vector2(0, 2.5), 5.0, i)
		near(m, str(bits[(i * 3 + 2) % bits.size()]), c + Vector2(3, 1), 6.0, i + 5)

## The outpost's own counters: jobs, ore, fuel (x, y each).
static func counters(m: Dictionary, a: Array):
	var k := [["sf_contracts", "Outpost terminal", "vx_int_terminal", Vector2(14, 12)], ["sf_trade", "Ore buyer", "vx_int_terminal", Vector2(14, 12)], ["sf_fuel", "Fuel pump", "vx_int_fuel_cart", Vector2(26, 16)]]
	for i in range(3):
		Gen._kiosk(m, k[i][0], Vector2(a[i * 2], a[i * 2 + 1]) * T, k[i][1], k[i][2], k[i][3])
	m.place["focus"] = Vector2(a[0], a[1]) * T

## The local workshop's own hut, where there is no gun hall for it to be in.
static func smith(m: Dictionary, x: float, y: float):
	for k in range(120):
		var p := (Vector2(x, y) + Vector2.from_angle(k * 2.4) * 0.9 * sqrt(k)) * T
		if fits(m, p + Vector2(0, 8), Vector2(126, 92)):
			m.place["smith"] = p
			return
	push_error("no level ground for the smith at %s" % str(m.place.key))

## Ore in the open near (x, y).
static func ore(m: Dictionary, x: float, y: float, r := Vector2(8, 6)):
	oval(Vector2(x, y), r, 1.2, surf(m, FIELD))
	m.field = Rect2i(Vector2i(Vector2(x, y) - r), Vector2i(r * 2.0))

## What every town gets last.
static func settle(m: Dictionary, site: Dictionary):
	apron(m)
	slopes(m)
	climbs(m, 2 if str(Gen.towns().of(site).get("in", "")) == "vharr" else 0)
	if m.place.has("terrace"):
		terrace.callv([m] + m.place.terrace)
	for e in m.place.get("edges", []):         # [model, middle, inside(tile), level it stands on, size, step]
		edging(m, e[0], outline(e[1], e[2]), e[3], e[4], e[5])
	if m.place.has("smith"):
		var p: Vector2 = m.place.smith
		Gen._prop(m, "vx_oh_smith", p, 0.0, HOME)
		m.solids.append(Rect2(p + Vector2(-61, -34), Vector2(122, 37)))
		m.solids.append(Rect2(p + Vector2(-5, 0), Vector2(23, 12)))         # the anvil
		var tp := p + Vector2(42, 16)
		m.kiosks.append({"kind": "sf_workshop", "zone": "guns", "p": tp, "label": str(site.get("workshop", "Local workshop")) + " · local makes, sold only here", "model": "vx_int_kiosk_brand", "store": true,
			"room": Rect2(p + Vector2(-62, -36), Vector2(124, 96))})
		Gen._prop(m, "vx_int_kiosk_brand", tp, 0.0, 1.0, Vector2(16, 10))
		m.staff = m.get("staff", []) + [{"p": p + Vector2(-10, 20), "zone": "guns", "smith": true, "face": 0.4}]
		m.marks.append({"p": p + Vector2(-30, 8), "light": "#ff7a2c", "r": 130.0, "high": 22.0, "e": 1.3})
	for q in m.place.get("lamps", []):
		var lp: Vector2 = q * T
		var t := Gen.tile_of(lp)
		if t.x > 4 and t.y > 9 and t.x < Gen.W - 5 and t.y < Gen.H - 5 and m.nat_pre[Gen.idx(t.x, t.y)] == 0 and m.surf[Gen.idx(t.x, t.y)] == G and not (m.solids as Array).any(func(r): return (r as Rect2).grow(14.0).has_point(lp)):
			Gen._prop(m, "vx_ter_lamp", lp, 0.0, 1.0, Vector2(6, 6))
			m.lamps.append(lp)
	Gen.flagship().build(m, site)
	# ore between the rocks of its field, each piece with room round it
	var f := Vector2(m.field.get_center())
	var n := 0
	for k in range(200):
		var p := (f + Vector2.from_angle(k * 2.4) * Vector2(m.field.size) * 0.5 * sqrt(k / 200.0)) * T
		if n < 6 and fits(m, p, Vector2(40, 40), FIELD):
			var big := n % 3 == 0
			var sz := Vector2(34, 22) if big else Vector2(24, 16)
			m.ore.append({"p": p, "res": int(site.get("ore", 5)), "n": 40 if big else 24, "max": 40 if big else 24, "big": big, "v": n % 2})
			m.solids.append(Rect2(p - sz * 0.5, sz))
			n += 1
	m.rooms.append(m.field)
	# people at their doors, by the landing pad and at the terminal
	var doors: Array = m.place.get("doors", [])
	for i in range(0, doors.size(), 3):
		m.npcs.append(doors[i])
	m.npcs.append(m.pads[0].c + Vector2(0, 260))
	m.npcs.append(m.place.focus + Vector2(30, 34))
	m.yard = Rect2i(Gen.tile_of(m.place.focus) - Vector2i(4, 3), Vector2i(9, 7))
	m.hop = [m.place.focus + Vector2(60, -30), m.pads[0].c]
