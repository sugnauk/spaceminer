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
	oval(at(x, 88), Vector2(23, 6.5), 1.4, flat(m, l))       # round the foot of the longest ships' ramps
	m.bare.append(Rect2i(Vector2i(at(x, 88)) - Vector2i(10, 4), Vector2i(21, 9)))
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
		m.bare.append(Rect2i(Gen.tile_of(m.foes[-1].p) - Vector2i.ONE, Vector2i(3, 3)))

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

# ------------------------------------------------------------ the big models

## Models cut into storeys, one sheet each (wild_wrecks.py export): how many, and
## how many voxels high.
const STOREYS := {
	"vx_wm_crawler_0": [2, 24.0], "vx_wm_crawler_1": [2, 24.0], "vx_wm_stack_0": [2, 40.0], "vx_wm_stack_1": [2, 28.0],
	"vx_wm_dish": [2, 42.0], "vx_wm_wheel": [5, 18.0], "vx_wm_battery": [2, 20.0], "vx_wm_headframe": [3, 33.0],
	"vx_ww_fast_tail": [2, 20.0], "vx_ww_war_mid": [2, 24.0], "vx_ww_war_stern": [2, 24.0], "vx_ww_haul_bow": [2, 19.0],
	"vx_ww_haul_stern": [2, 19.0], "vx_ww_post": [2, 48.0], "vx_ww_old": [4, 14.0],
	"vx_wy_hunter": [2, 19.0], "vx_wy_choir_0": [2, 21.0], "vx_wy_choir_1": [2, 24.0],
}
## Where you can't walk: boxes x, y, wide, deep round the middle (world units, unturned).
const BODY := {
	"vx_ww_war_bow": [[-30, 0, 70, 44], [32, 0, 60, 84]], "vx_ww_war_mid": [[0, 0, 126, 112]], "vx_ww_war_stern": [[0, 0, 156, 114]],
	"vx_ww_haul_bow": [[0, 0, 146, 80]], "vx_ww_haul_mid": [[0, 0, 128, 84]], "vx_ww_haul_stern": [[0, 0, 140, 82]],
	"vx_ww_fast_nose": [[0, 0, 120, 44]], "vx_ww_fast_tail": [[0, 0, 150, 46], [8, 44, 46, 44], [8, -44, 46, 44]],
	"vx_ww_barge_head": [[-20, 0, 90, 44], [38, 0, 40, 100]], "vx_ww_barge_rack": [[0, 0, 126, 96]], "vx_ww_barge_tug": [[-20, 0, 70, 96], [34, 0, 54, 78]],
	"vx_ww_post": [[-8, 0, 62, 54]], "vx_ww_box_0": [[0, 0, 52, 28]], "vx_ww_box_1": [[0, 0, 52, 28]], "vx_ww_box_2": [[0, 0, 52, 28]],
	"vx_ww_pod": [[-14, 0, 44, 30]], "vx_ww_bell": [[0, 0, 80, 42]],
	"vx_wy_hunter": [[4, 0, 176, 84]], "vx_wy_choir_0": [[-50, 0, 60, 40], [4, 0, 60, 74], [52, 0, 50, 100]], "vx_wy_choir_1": [[0, 0, 170, 112]],
	"vx_wm_crawler_0": [[0, 0, 126, 60]], "vx_wm_crawler_1": [[0, 0, 126, 60]], "vx_wm_stilt_0": [[0, 0, 84, 50]], "vx_wm_stilt_1": [[0, 0, 84, 50]],
	"vx_wm_wheel": [[44, 0, 116, 72], [-110, 0, 64, 20]], "vx_wm_headframe": [[-5, 0, 60, 52], [52, 0, 32, 42], [-48, 0, 26, 30]],
	"vx_wm_stack_0": [[0, 0, 74, 54]], "vx_wm_stack_1": [[0, 0, 100, 52]], "vx_wm_stack_2": [[0, 0, 58, 48]],
	"vx_wm_dish": [[0, 0, 60, 50]], "vx_wm_silo": [[0, 0, 120, 100]], "vx_wm_battery": [[24, 0, 112, 104]],
}

## A great model, turned by `ang` (a mirrored site turns it the other way).
static func big(m: Dictionary, model: String, x: float, y: float, ang := 0.0, sc := 1.0, more := {}):
	var p := at(x, y) * T
	var a := wrapf(PI - ang if flip and (ang != 0.0 or more.has("turn")) else ang, -PI, PI)
	var st: Array = STOREYS.get(model, [1, 0.0])
	for i in range(int(st[0])):
		var k := {"model": model + ("_p%d" % i if int(st[0]) > 1 else ""), "p": p, "a": a, "sc": sc, "z": i * float(st[1]) * 1.5 * sc, "order": i * 0.5}
		k.merge(more)
		m.marks.append(k)
	for b in BODY.get(model, []):
		var c := Vector2(b[0], b[1]) * sc
		var sz := Vector2(b[2], b[3]) * sc
		if absf(sin(a)) < 0.1:
			m.solids.append(Rect2(p + c.rotated(a) - sz * 0.5, sz))
		else:                                  # a row of squares along its longer side
			var long := sz.x >= sz.y
			var side := minf(sz.x, sz.y)
			var n := maxi(1, roundi(maxf(sz.x, sz.y) / side))
			for i in range(n):
				var along := ((i + 0.5) / n - 0.5) * maxf(sz.x, sz.y)
				m.solids.append(Rect2(p + (c + (Vector2(along, 0) if long else Vector2(0, along))).rotated(a), Vector2.ZERO).grow(side * 0.46))
		m.bare.append(Rect2i(Gen.tile_of(p + c.rotated(a)) - Vector2i.ONE * 3, Vector2i(7, 7)))

## Several of a kind in turn: x, y, turn.
static func bigs(m: Dictionary, models: Array, a: Array, sc := 1.0):
	for i in range(a.size() / 3):
		big(m, str(models[i % models.size()]), a[i * 3], a[i * 3 + 1], a[i * 3 + 2], sc)

## Rock in this land's own kind: "arch" (walk under it) or "spire".
static func stone(m: Dictionary, what: String) -> String:
	var st := str(m.get("style", "stone")).replace("regolith", "moon")
	return "vx_wd_%s_%s" % [what, st if st in ["ash", "glass", "moon", "sand", "snow"] else "stone"]

static func arches(m: Dictionary, a: Array, sc := 1.3):
	for i in range(a.size() / 2):
		under(m, stone(m, "arch"), a[i * 2], a[i * 2 + 1], 48.0, sc)

static func spires(m: Dictionary, a: Array, sc := 1.2):
	some(m, [stone(m, "spire"), stone(m, "spire") + "_v2"], a, Vector2(34, 24), sc, true)

## Things to take cover behind.
static func stuff(m: Dictionary, a: Array, models := ["vx_ter_scrap_crate", "vx_int_crates", "vx_int_clut_barrels"]):
	some(m, models, a, CRATE, 1.0, true)

static func tents(m: Dictionary, a: Array):
	some(m, ["vx_wd_tent", "vx_wd_tent_v2"], a, Vector2(56, 34))

static func towers(m: Dictionary, a: Array, model := "vx_wd_tower"):
	some(m, [model], a, Vector2(40, 34))

static func mites(m: Dictionary, a: Array):
	some(m, ["vx_wd_mite", "vx_wd_mite_v2"], a, Vector2(26, 18), 1.15)
	for i in range(0, a.size() / 2, 3):
		m.glows = m.get("glows", []) + [at(a[i * 2], a[i * 2 + 1]) * T]

static func least(m: Dictionary, l: int, h := 5):
	for i in range(Gen.W * Gen.H):
		m.lv[i] = clampi(m.lv[i], l, h)
