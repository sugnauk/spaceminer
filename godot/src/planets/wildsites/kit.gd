extends "res://src/planets/towns/kit.gd"
## Drawing tools for the wild sites' plans (planets/wild_plans.gd), on top of the
## outposts' (towns/kit.gd). Coordinates are tiles on a 128 x 96 map; a plan is
## drawn once and F() turns its points round when the site is mirrored.

const Bridges := preload("res://src/planets/towns/bridges.gd")
const CRATE := Vector2(24, 16)

static var flip := false

static func fx(x: float) -> float:
	return Gen.W - x if flip else x

## A plan's flat list x, y, x, y ... as this site has it.
static func F(a: Array) -> Array:
	var out := a.duplicate()
	for i in range(0, out.size(), 2):
		out[i] = fx(out[i])
	return out

static func at(x: float, y: float) -> Vector2:
	return Vector2(fx(x), y)

static func disc(x: float, y: float, rx: float, ry: float, wob: float, f: Callable):
	oval(at(x, y), Vector2(rx, ry), wob, f)

static func band(a: Array, half: float, f: Callable, wob := 0.0):
	line(P(F(a)), half, f, wob)

static func way(m: Dictionary, a: Array, half := 1.4, lamps := false):
	line(P(F(a)), half, func(i):             # over raked ground too
		if int(m.surf[i]) == FIELD and m.nat_pre[i] < WET:
			m.surf[i] = PATH)
	road(m, F(a), half, -1, PATH, lamps)

static func span(m: Dictionary, kind: String, a: Array, l: int):
	var was: PackedByteArray = m.surf.duplicate()
	Bridges.bridge(m, kind, F(a), l, 1.3)
	for i in range(was.size()):              # a track runs up to it, not a paved street
		if int(m.surf[i]) == PLAZA and was[i] != PLAZA:
			m.surf[i] = PATH

## Ground worn bare by boots, in patches (x, y, and how wide).
static func worn(m: Dictionary, a: Array):
	for i in range(0, a.size(), 3):
		oval(at(a[i], a[i + 1]), Vector2(a[i + 2], a[i + 2] * 0.62), 2.6, surf(m, PATH))

## Country that steps down towards you: rows where level 5 ends, then 4 and so on.
static func country(m: Dictionary, rows: Array, wob := 8.0, lean := 0.08):
	for y in range(Gen.H):
		for x in range(Gen.W):
			var l := 0
			for k in range(rows.size()):
				if y + 0.5 < rows[k] + (fx(x) - Gen.W * 0.5) * lean * (1.0 if k % 2 else -1.0) + nz.get_noise_2d(x * 0.5, k * 90.0) * wob:
					l += 1
			m.lv[y * Gen.W + x] = l + 5 - rows.size() if rows.size() < 5 else l

## Bare level ground to set a ship down on, its middle at x, y.
static func down(m: Dictionary, x: float, y: float, l: int):
	var c := at(x, y)
	oval(c, Vector2(12, 11), 1.4, flat(m, l))
	var r := Rect2i(Vector2i(c) - Vector2i(7, 7), Vector2i(Gen.PAD, Gen.PAD))
	Gen._stamp(m, r, l, Gen.SURF_GROUND)
	m.pads.append({"r": r, "c": Vector2(r.get_center()) * T, "size": Gen.PAD, "n": 1, "big": false, "bare": true})

static func room(m: Dictionary, x: float, y: float, w: int, h: int) -> Rect2i:
	var r := Rect2i(Vector2i(at(x, y)) - Vector2i(w / 2, h / 2), Vector2i(w, h))
	m.rooms.append(r)
	return r

static func set_at(m: Dictionary, model: String, x: float, y: float, solid := Vector2.ZERO, sc := 1.0, ang := 0.0, cover := false):
	Gen._prop(m, model, at(x, y) * T, PI - ang if flip and ang != 0.0 else ang, sc, solid * sc, 0, cover)
	m.bare.append(Rect2i(Vector2i(at(x, y)) - Vector2i(2, 2), Vector2i(5, 4)))

## x, y pairs of the same few things in turn.
static func some(m: Dictionary, models: Array, a: Array, solid: Vector2, sc := 1.0, cover := false):
	for i in range(a.size() / 2):
		set_at(m, str(models[i % models.size()]), a[i * 2], a[i * 2 + 1], solid, sc, 0.0, cover)

static func fires(m: Dictionary, a: Array):
	for i in range(a.size() / 2):
		set_at(m, "vx_wd_fire", a[i * 2], a[i * 2 + 1], Vector2(26, 22))
		m.fires = m.get("fires", []) + [at(a[i * 2], a[i * 2 + 1]) * T]
		m.lamps.append(at(a[i * 2], a[i * 2 + 1]) * T)

static func lamps(m: Dictionary, a: Array):
	for i in range(a.size() / 2):
		m.lamps.append(at(a[i * 2], a[i * 2 + 1]) * T)

static func people(m: Dictionary, boss: Array, a: Array):
	m.boss_p = at(boss[0], boss[1]) * T
	for i in range(a.size() / 2):
		m.foes.append({"p": at(a[i * 2], a[i * 2 + 1]) * T, "room": 0})

## The first of them is the good one.
static func loot(m: Dictionary, a: Array):
	for i in range(a.size() / 2):
		m.crates.append({"p": at(a[i * 2], a[i * 2 + 1]) * T, "rare": i == 0})

static func seams(m: Dictionary, site: Dictionary, a: Array):
	for i in range(a.size() / 2):
		var p := at(a[i * 2], a[i * 2 + 1]) * T
		var big := i % 3 == 0
		var sz := Vector2(34, 22) if big else Vector2(24, 16)
		m.ore.append({"p": p, "res": int(site.get("ore", 5)), "n": 40 if big else 24, "max": 40 if big else 24, "big": big, "v": i % 2})
		m.solids.append(Rect2(p - sz * 0.5, sz))
		m.bare.append(Rect2i(Gen.tile_of(p) - Vector2i(1, 1), Vector2i(3, 3)))

## A standing wall along a curve; it leaves out what a road or a slope needs, and
## a piece now and then (`gaps`).
static func rampart(m: Dictionary, model: String, a: Array, step := 34.0, gaps := 0.0, sc := 1.0):
	var cut := Bridges._cut(curve(P(F(a))), step * sc)
	for i in range(cut.size() - 1):
		var p := (cut[i] + cut[i + 1]) * 0.5
		var t := Gen.tile_of(p)
		if absf(nz.get_noise_2d(p.x * 0.9, p.y * 0.9)) * 2.0 < gaps:
			continue
		var open := false
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				var j := Gen.idx(t.x + dx, t.y + dy)
				open = open or int(m.surf[j]) in [PATH, PLAZA] or m.span.has(j) or m.ramp[j] != 0
		if open:
			continue
		m.props.append([model, p, wrapf((cut[i + 1] - cut[i]).angle(), -PI * 0.5, PI * 0.5), sc, 0, Vector2.ZERO])
		for q in range(2):
			m.covers.append(Rect2(cut[i].lerp(cut[i + 1], (q + 0.5) / 2.0), Vector2.ZERO).grow(9.0 * sc))
		m.bare.append(Rect2i(t - Vector2i(1, 1), Vector2i(3, 3)))

static func ring(x: float, y: float, rx: float, ry: float, from := 0.0, to := TAU, n := 28) -> Array:
	var out := []
	for i in range(n + 1):
		var q := Vector2.from_angle(lerpf(from, to, i / float(n)))
		out.append_array([x + q.x * rx, y + q.y * ry])
	return out

## A model you walk under, solid at its feet.
static func under(m: Dictionary, model: String, x: float, y: float, half: float, sc := 1.0):
	set_at(m, model, x, y, Vector2.ZERO, sc)
	for s in [-half, half]:
		m.solids.append(Rect2(at(x, y) * T + Vector2(s, 0) * sc - Vector2(13, 11) * sc, Vector2(26, 22) * sc))

## The dark way into the rock, standing against the foot of a cliff.
static func mouth(m: Dictionary, x: float, y: float, sc := 1.0):
	set_at(m, "vx_wd_mouth", x, y, Vector2.ZERO, sc)
	var p := at(x, y) * T
	for s in [-80.0, 80.0]:
		m.solids.append(Rect2(p + Vector2(s - 30.0, -24.0) * sc, Vector2(60, 44) * sc))
	m.solids.append(Rect2(p + Vector2(-60.0, -24.0) * sc, Vector2(120, 14) * sc))
	m.lamps.append(p + Vector2(0, 26))
