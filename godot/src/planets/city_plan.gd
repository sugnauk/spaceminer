extends RefCounted
## A capital with streets of its own, built from its row in city_plans.gd:
## hillside terraces, islets, piers, domes, a star. Reached with
## CityForm.kit(form), which hands out one of these per city; Lowtown, whose
## file is written out by hand (city_lowtown.gd), answers to the same names.
##
## Two steps, as there: ground() works out every tile (level, stairs, surface,
## what can be walked), which is all the pictures from the air need (city_air.gd,
## ground_places.gd); generate() builds the city on it with the same shops,
## counters, houses and street dressing as every capital. The way along the
## mag-train is flat, 12 rows deep, right through the city.

const Gen := preload("res://src/planets/surface_gen.gd")
const Boxes := preload("res://src/planets/boxes.gd")
const Depth := preload("res://src/planets/city_depth.gd")
const Low := preload("res://src/planets/city_lowtown.gd")
const Plans := preload("res://src/planets/city_plans.gd")
const T := 24.0
const H := 176
const RIVER := 7
const WILD := 10
const DOCKS := Vector2.ZERO          # PADS are measured from here
const COUNTERS := Low.COUNTERS

const HIGH_DEEP := 15                # rows a terrace needs for a high street
const HIGH := [["vx_cd_stall", Vector2(66, 26)], ["vx_cd_stall_v2", Vector2(66, 26)], ["vx_cd_stall", Vector2(66, 26)], ["vx_city_foodcart", Vector2(44, 22)], ["vx_cd_steamer", Vector2(38, 26)], ["vx_city_stall", Vector2(40, 22)], ["vx_int_vending", Vector2(20, 12)]]      # what stands along one
const VERGE := [["vx_cd_stall", Vector2(66, 26)], ["vx_cd_tree", Vector2(26, 24)], ["vx_city_bench", Vector2(40, 10)], ["vx_cd_planter", Vector2(72, 26)], ["vx_city_foodcart", Vector2(44, 22)], ["vx_cd_booth", Vector2(28, 24)], ["vx_cd_stall_v2", Vector2(66, 26)], ["vx_cd_tree_v2", Vector2(26, 24)], ["vx_cd_seats", Vector2(80, 14)]]
const GROUPS := {"market": 11, "port": 6, "show": 5, "food": 8}      # groups of street furniture out on the paving
const GROUP := Vector2i(5, 3)                               # half of one, in tiles
var W := 608
var key: String
var row: Dictionary
var AREAS: Array = []
var PADS: Array
var LINE: float
var top_row: int                     # rows of the way along the train: from and to
var low_row: int
var problems: Array = []             # what doesn't fit, for the tests and plan_shot.gd

func _init(k: String):
	key = k
	row = Plans.PLANS[k]
	W = int(row.get("w", 608))
	for a in row.areas:
		AREAS.append({"d": a[0], "r": Rect2i(a[1], 0, a[2] - a[1], 166)})
	PADS = row.pads
	LINE = float(row.line)
	top_row = int(row.line) - 5
	low_row = int(row.line) + 7

func _form():
	return load("res://src/planets/city_form.gd")

func _city():
	return load("res://src/planets/city_gen.gd")

# ------------------------------------------------------------------ shapes

static func _way(w: float, pts: Array) -> Array:
	var out: Array = []
	for i in range(pts.size()):
		var b := Vector2(pts[i][0], pts[i][1])
		out.append(_oval(b, Vector2(w, w) * 0.5, 20))
		if i > 0:
			var a := Vector2(pts[i - 1][0], pts[i - 1][1])
			var n := (b - a).normalized().orthogonal() * w * 0.5
			out.append(PackedVector2Array([a + n, b + n, b - n, a - n]))
	return out

static func _oval(c: Vector2, r: Vector2, n := 64) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in range(n):
		p.append(c + Vector2.from_angle(TAU * i / n) * r)
	return p

## A shape of city_plans.gd as polygons.
static func _polys(s: Array) -> Array:
	match str(s[0]):
		"o":
			return [_oval(Vector2(s[1], s[2]), Vector2(s[3], s[4]))]
		"r":
			return [PackedVector2Array([Vector2(s[1], s[2]), Vector2(s[1] + s[3], s[2]), Vector2(s[1] + s[3], s[2] + s[4]), Vector2(s[1], s[2] + s[4])])]
		"w":
			return _way(float(s[1]), s[2])
	return [PackedVector2Array(s[1].map(func(q): return Vector2(q[0], q[1])))]

func _mask(shapes: Array) -> PackedByteArray:
	var all: Array = []
	for s in shapes:
		all.append_array(_polys(s))
	return _form().mask({"shape": "own", "outline": all}, W)

func outline() -> Array:
	var out: Array = []
	for s in row.ins:
		out.append_array(_polys(s))
	return out

# ================================================================= the ground

## {lv, ramp, surf, open (1: walked on), ins (1: inside the outline), stairs}.
func ground() -> Dictionary:
	problems = []
	var n := W * H
	var lvl := int(row.lvl)
	var lv := PackedByteArray()
	lv.resize(n)
	lv.fill(int(row.get("top", 5)))
	for st in row.steps:                     # the terraces, by their contours
		var pts: Array = st[1]
		var k := 0
		for x in range(W):
			while k < pts.size() - 2 and x + 0.5 >= float(pts[k + 1][0]):
				k += 1
			var a: Array = pts[k]
			var b: Array = pts[k + 1]
			var y := lerpf(a[1], b[1], clampf((x + 0.5 - a[0]) / maxf(0.01, float(b[0]) - float(a[0])), 0.0, 1.0))
			for yy in range(maxi(0, ceili(y - 0.5)), H):
				lv[yy * W + x] = mini(lv[yy * W + x], int(st[0]))
	var ins := _mask(row.ins)
	var open := _mask(row.open)
	var shut := _mask(row.get("shut", []))
	var ways := _mask(row.get("ways", []).map(func(w): return ["w", w[0], w[1]]))
	var wet := _mask(row.get("water", []))
	var surf := PackedByteArray()
	surf.resize(n)
	for y in range(H):
		var band := y >= top_row and y < low_row
		for i in range(y * W, y * W + W):
			lv[i] = maxi(lv[i], lvl) if y < top_row else mini(lv[i], lvl)
			if shut[i] == 1:
				open[i] = 0
			if ways[i] == 1:
				open[i] = 1
				if wet[i] == 1:                  # over the water on a bridge
					wet[i] = 0
					lv[i] = maxi(lv[i], 1)
				if not band:
					surf[i] = Gen.SURF_PATH
			if band and ins[i] == 1 and i % W >= 16 and i % W < W - 16:
				lv[i] = lvl
				wet[i] = 0
				open[i] = 1
				surf[i] = Gen.SURF_PLAZA if absf(y + 0.5 - LINE) > 1.6 else Gen.SURF_PATH
	for b in row.get("bridges", []):
		var over := _mask([b[1]])
		for i in range(n):
			if over[i] == 1:
				wet[i] = 0
				open[i] = 1
				lv[i] = int(b[0])
				surf[i] = Gen.SURF_PATH
	for i in range(n):
		if ins[i] == 0 or i < 12 * W or i >= (H - 4) * W:
			open[i] = 0
		if wet[i] == 1:
			open[i] = 0
			lv[i] = 0
			surf[i] = RIVER
	var ramp := PackedByteArray()
	ramp.resize(n)
	var G := {"lv": lv, "ramp": ramp, "surf": surf, "open": open, "ins": ins, "stairs": []}
	for f in row.get("flights", []):
		_flight(G, int(f[0]), int(f[1]), int(f[2]))
	return G

## Stairs w tiles wide round column cx, down the first wall south of row
## `from`: it is made straight for them.
func _flight(G: Dictionary, cx: int, w: int, from: int):
	var y := from
	while y < H - 6 and y < from + 31 and not (int(G.lv[y * W + cx]) < int(G.lv[(y - 1) * W + cx]) and int(G.surf[y * W + cx]) != RIVER):
		y += 1
	if y >= H - 6 or y >= from + 31:
		problems.append("no wall for the stairs at %d, %d" % [cx, from])
		return
	var hi := int(G.lv[(y - 1) * W + cx])
	var low := int(G.lv[y * W + cx])
	var x0 := cx - w / 2
	for yy in range(y - 4, y + hi - low + 4):
		if yy >= top_row and yy < low_row:
			continue
		for x in range(x0 - 1, x0 + w + 1):
			var i := yy * W + x
			if int(G.surf[i]) == RIVER:
				continue
			G.lv[i] = hi if yy < y else low
			if x >= x0 and x < x0 + w:
				G.open[i] = 1
	for k in range(hi - low):
		for x in range(x0, x0 + w):
			G.lv[(y + k) * W + x] = hi - 1 - k
			G.ramp[(y + k) * W + x] = 1
	G.stairs.append(Rect2i(x0, y, w, hi - low))

## Is r all open ground at one height, clear of the train and of what is there?
func _level(G: Dictionary, used: Array, r: Rect2i, line := true) -> bool:
	if r.position.x < 0 or r.position.y < 1 or r.end.x > W or r.end.y >= H or (line and r.end.y > top_row - 1 and r.position.y < low_row + 1):
		return false
	var l := int(G.lv[r.position.y * W + r.position.x])
	for y in range(r.position.y, r.end.y):
		for i in range(y * W + r.position.x, y * W + r.end.x):
			if G.open[i] == 0 or int(G.lv[i]) != l or G.ramp[i] != 0:
				return false
	return not used.any(func(u): return (u as Rect2i).intersects(r))

## Where every shop, pad and ship stands: {shops, sellers, pads, counters, hulls}.
func places(G: Dictionary) -> Dictionary:
	var used: Array = G.stairs.map(func(r): return (r as Rect2i).grow_individual(1, 1, 1, 2))
	var out := {"shops": [], "sellers": [], "pads": [], "counters": [], "hulls": []}
	for kind in ["shops", "sellers"]:
		for s in row[kind]:
			var at := -1
			for y in range(int(s[3]) if s.size() > 3 else 13, H - 12):
				if int(G.lv[y * W + int(s[1])]) == int(s[2]) and _level(G, used, Rect2i(s[1], y, 8, 7)):
					at = y
					break
			if at < 0:
				problems.append("no room for %s" % s[0])
				continue
			used.append(Rect2i(s[1], at, 8, 7))
			out[kind].append([s[0], Vector2i(s[1], at)])
	for i in range(PADS.size()):
		var size: int = Gen.PAD if i < 12 else Gen.PAD_L
		_take(G, used, "pad %d" % (i + 1), Rect2i(int(PADS[i][0]) - size / 2, int(PADS[i][1]) - size / 2, size, size).grow(1))
		out.pads.append(used[-1].grow(-1))
	for i in range(row.counters.size()):
		_take(G, used, str(COUNTERS[i][1]), Rect2i(row.counters[i][0], row.counters[i][1], 8, 6))
		out.counters.append(used[-1].position)
	for i in range(row.hulls.size() + 1):
		var c: Array = row.hero if i == 0 else row.hulls[i - 1]
		var e: Array = Depth.SHOW_HERO if i == 0 else Depth.SHOW_ISLE
		_take(G, used, "ship %d" % i, Rect2i(int(c[0]) - e[0], int(c[1]) - e[1], e[0] * 2, e[1] + e[2]))
		out.hulls.append(Vector2(c[0], c[1]))
	out["used"] = used
	return out

func _take(G: Dictionary, used: Array, what: String, r: Rect2i):
	if not _level(G, used, r):
		problems.append("%s doesn't fit at %d, %d" % [what, r.position.x, r.position.y])
	used.append(r)

# =================================================================== the city

func generate(site: Dictionary, form: Dictionary, fk: String) -> Dictionary:
	Gen.W = W
	Gen.H = H
	Gen.LEVEL_H = 24.0
	var rng := RandomNumberGenerator.new()
	rng.seed = int(site.get("seed", 1)) ^ 0x51f0
	var G := ground()
	var at := places(G)
	for p in problems:
		push_error("%s: %s" % [key, p])
	var m := {"w": W, "h": H, "district": "", "joined": true, "whole": true, "biome": Gen.biome_of(site), "style": str(form.get("style", Gen.style_of(site))), "shops": bool(site.get("shops", false)),
		"kind": "city", "beast": "", "form": fk, "own": int(site.get("seed", 1)), "liquid": int(form.liquid), "survivors": [], "boss_p": Vector2.ZERO,
		"areas": [], "stops": {}, "lanes": [], "walls": [], "train_y": LINE * T, "focus_city": true, "calm": true, "plan": str(form.own), "food_gap": 34.0}
	for k in ["pads", "npc_zones", "props", "solids", "covers", "kiosks", "ore", "salvage", "lamps", "rooms", "foes", "crates", "npcs", "stamps", "shop_lamps", "shop_stands", "keepers", "displays", "daises", "globes", "fans", "beds", "keep", "streets", "giant_spots"]:
		m[k] = []
	m.land = Gen.biomes().of(site)
	if form.has("land"):
		m.land = Gen.biomes().LANDS[str(form.land)]
	m.stairs = G.stairs
	_lay(m, G, site, form)
	m.keep.append(Rect2(0, (LINE - 1.8) * T, W * T, 3.6 * T))
	for w in row.get("ways", []):            # the lanes stay open down their middle
		for k in range(w[1].size() - 1):
			var a := Vector2(w[1][k][0], w[1][k][1])
			var b := Vector2(w[1][k + 1][0], w[1][k + 1][1])
			var n := int(a.distance_to(b) / 1.5) + 1
			for j in range(n + 1):
				m.keep.append(Rect2((a.lerp(b, float(j) / n) - Vector2(1.3, 1.3)) * T, Vector2(2.6, 2.6) * T))
	m.names = row.get("names", {})
	for i in range(AREAS.size()):
		Low._stop(m, str(AREAS[i].d), float(row.stops[i]), LINE, AREAS.map(func(a): return str(a.d)))
	_line(m)
	for s in at.shops + at.sellers:
		Low._shop(m, str(s[0]), s[1].x, s[1].y)
	_port(m, site, at)
	_show(m, site, at)
	var open: PackedByteArray = G.open
	var clear: Array = row.get("clear", []).map(func(r): return Rect2(r[0] * T, r[1] * T, r[2] * T, r[3] * T))
	m.keep += clear                   # for a wonder, until the streets are furnished
	_landmark(m, form, open)
	_sights(m)
	var p0: Dictionary = m.pads[0]
	m.train_p = m.stops.port
	m.landing = p0.c
	m.spawn = p0.c + Vector2(float(p0.size) * T * 0.5 + 10.0, 0)
	m.focus = m.train_p
	_form()._reach(m, open, W)
	_banks(m, open)
	Low._walls(m, open, rng)
	_market(m, at, rng)
	# street furniture, thick in the market, working gear on the apron
	_yard(m, open)
	_high_streets(m, at, open, rng)
	m.ads = []
	var hall: Rect2 = m.kiosks.filter(func(k): return k.kind == "sf_showroom")[0].room
	load("res://src/planets/city_adverts.gd")._news(m, AREAS, _city().keep_clear(m))
	var avoid: Array = _city().keep_clear(m) + [Rect2(Vector2(m.cargo.position) * T, Vector2(m.cargo.size) * T)]
	var where := _gathered(m, open, avoid, rng)
	for a in AREAS:
		m.district = {"show": "", "food": "market"}.get(a.d, str(a.d))
		var r := Rect2(a.r)
		for i in range({"market": 1500, "port": 900, "show": 600, "food": 1500}[a.d]):
			var p := r.position + Vector2(rng.randf(), rng.randf()) * r.size
			if where[int(p.y) * W + int(p.x)] == 1:
				_city()._fill_one(m, rng, avoid, p * T)
	m.district = ""
	m.showroom = Rect2i(hall.position / T, hall.size / T)
	Gen.flora().greens(m, site, _city().keep_clear(m))
	_form()._edge(m, form, G.ins, open, W, rng)
	_skyline(m, G, rng)
	_form()._housing(m, form, [], G.ins, open, W, rng, 12, AREAS)
	_people(m, open, rng)
	_form()._country(m, form, G.ins, W, rng)
	m.areas = AREAS.duplicate(true)
	m.back_ends = _back_ends(m)
	_runs(m)
	m.high += row.get("bright", []).map(func(r): return Rect2(r[0] * T, r[1] * T, r[2] * T, r[3] * T))
	if row.has("neon"):
		var n: Array = row.neon
		m.neon = Rect2(n[0] * T, n[1] * T, n[2] * T, n[3] * T)
	load("res://src/planets/city_adverts.gd").city(m, form, m.areas, open, W, site)
	m.keep = m.keep.filter(func(k): return not clear.has(k))
	for r in clear:                   # and what stood against the wall there goes
		m.props = m.props.filter(func(q): return not r.has_point(q[1]))
		m.solids = m.solids.filter(func(q): return not r.has_point(q.get_center()))
	load("res://src/planets/city_wonders.gd").city(m, m.areas, W, site)
	m.paving = load("res://src/planets/city_paving.gd").of(site)
	load("res://src/planets/city_wear.gd").city(m, form, open, W, site)
	return m

## The market's lively streets. Angus: "Need a variety of areas. Busy high
## streets with back alleys." So a city has one busy high street and a shorter
## one on another level, where the most shops stand; the rest is ordinary
## streets, and it is quiet behind the houses.
func _high_streets(m: Dictionary, at: Dictionary, open: PackedByteArray, rng: RandomNumberGenerator):
	m.alleys = row.get("alleys", []).map(func(r): return Rect2i(r[0], r[1], r[2], r[3]))      # tiles
	m.high = []                       # where they are (Rect2, world units), for the adverts
	_busy(m, at, open, rng, "market", [80, 44], row.high[0] if row.has("high") else [])      # the plan may say where the busy one runs
	if AREAS.any(func(a): return a.d == "food"):
		_busy(m, at, open, rng, "food", [80], [])

## The busy streets of one district, one for each length in `long`, the first at `hi` if that is said.
func _busy(m: Dictionary, at: Dictionary, open: PackedByteArray, rng: RandomNumberGenerator, d: String, long: Array, hi: Array):
	var used: Array = []
	var r: Rect2i = AREAS.filter(func(a): return a.d == d)[0].r
	var feet: Array = []              # level -> column -> the first row of that terrace, -1 if it is too shallow for a street
	var hi_lv := int(m.lv[(int(hi[1]) + 6) * W + int(hi[0]) + int(hi[2]) / 2]) if not hi.is_empty() else -1
	for l in range(6):
		var row_of := PackedInt32Array()
		row_of.resize(W)
		row_of.fill(-1)
		for x in range(r.position.x + 3, r.end.x - 3):
			var run := 0                  # rows of it so far
			for y in range(13 if l != hi_lv else int(hi[1]) - 6, H - 5):
				var i := y * W + x
				run = run + 1 if open[i] == 1 and int(m.lv[i]) == l and m.ramp[i] == 0 and absf(y - LINE) > 5.0 else 0
				if run == HIGH_DEEP:
					row_of[x] = y - HIGH_DEEP + 1
					break
		feet.append(row_of)
	for n: int in long:
		var best: Array = []
		if n == 80 and hi_lv >= 0:
			best = [INF, hi_lv, int(hi[0])]
		for l in range(6):
			if l in used or not best.is_empty() and best[0] == INF:
				continue
			for x0 in range(r.position.x + 3, r.end.x - n - 3, 4):
				var v := 0.0
				for x in range(x0, x0 + n):
					v += 1.0 if feet[l][x] >= 0 else 0.0
				for s in at.shops:
					var q: Vector2i = s[1]
					if q.x >= x0 and q.x + 8 <= x0 + n and int(m.lv[(q.y + 7) * W + q.x + 4]) == l and feet[l][q.x + 4] >= 0 and absi(q.y - feet[l][q.x + 4]) < 6:
						v += 14.0
				if best.is_empty() or v > best[0]:
					best = [v, l, x0]
		if not best.is_empty() and best[0] > n * 0.4:
			_high_street(m, feet[best[1]], best[2], n, at.shops.map(func(s): return s[1]), rng)
			used.append(best[1])
			var rows: Array = Array(feet[best[1]].slice(best[2], best[2] + n)).filter(func(y): return y >= 0)
			m.high.append(Rect2(best[2] * T, rows.min() * T, n * T, (rows.max() - rows.min() + HIGH_DEEP) * T))

## One of them: stalls down both sides, lanterns over them, and a walk between
## that nothing stands in.
func _high_street(m: Dictionary, foot: PackedInt32Array, x0: int, n: int, shops: Array, rng: RandomNumberGenerator):
	for x in range(x0, x0 + n, 2):
		if foot[x] >= 0:
			m.keep.append(Rect2(x * T, (foot[x] + 6.0) * T, 2.0 * T, 4.5 * T))
	var even := func(a: int, b: int) -> bool:       # one stretch of street, not two with water or a stair between
		return range(a, b).all(func(x): return foot[x] >= 0 and absi(foot[x] - foot[a]) < 5)
	var span := int(Depth.SPAN)
	for x in range(x0, x0 + n - span, span + 2):      # string by string, so that they climb with the street
		for y in [5.4, 11.2]:
			if shops.any(func(q): return q.x < x + span + 2 and q.x + 9 > x and foot[x] + y > q.y - 1 and foot[x] + y < q.y + 9.5):
				continue                 # never before a shop front
			if even.call(x, x + span + 1):
				Depth.lights(m, x, x + span + 0.2, foot[x] + y, x / (span + 2))
	for side in 2:
		var k := 0
		var x := float(x0) + 1.0 + side
		while x < x0 + n - 1:
			var f: int = foot[int(x)]
			k += 1
			if f >= 0 and k % 5 != 0:        # a gap to walk through after every fourth
				var p := Vector2(x, f + (3.4 if side == 0 else 13.0))
				var e: Array = HIGH[rng.randi() % HIGH.size()]
				if _clear(m, p, e[1]):
					_prop(m, e[0], p, e[1])
					m.lamps.append((p + Vector2(0, 1)) * T)
			x += 3.5
	for x in range(x0 + 1, x0 + n - 5, 5):
		if even.call(x, x + 5):
			_city()._crowd(m, Rect2(x * T, (foot[x + 2] + 6.6) * T, 4.5 * T, 3.2 * T), 5, rng)

## Where street furniture may stand (1), so there is always a clear way through
## and squares stay open. Angus: "Some of the cities feel too crowded". It
## gathers at the foot of some stretches of wall and house, and in a few
## small groups out on the paving.
func _gathered(m: Dictionary, open: PackedByteArray, avoid: Array, rng: RandomNumberGenerator) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(W * H)
	for y in range(13, H - 5):
		for x in range(3, W - 3):
			var i := y * W + x
			if open[i] == 1 and (m.block[i - W] == 1 or m.block[i - 2 * W] == 1 or m.block[i - 3 * W] == 1) and hash(Vector2i(x / 16, y / 12)) % 5 < 2:
				out[i] = 1
	for a in AREAS:
		var r: Rect2i = a.r
		var spots: Array = []
		for k in range(600):
			if spots.size() == GROUPS[a.d]:
				break
			var c := Vector2i(r.position.x + 8 + rng.randi() % (r.size.x - 16), 20 + rng.randi() % (H - 34))
			var box := Rect2(Vector2(c - GROUP) * T, Vector2(GROUP * 2) * T)
			if spots.any(func(q): return (Vector2(q - c) * Vector2(1.0, 1.4)).length() < 38.0) or Boxes.hit(avoid, box) or not _level_ground(m, open, Rect2i(c - GROUP, GROUP * 2)):
				continue
			spots.append(c)
			for y in range(c.y - GROUP.y, c.y + GROUP.y):
				for x in range(c.x - GROUP.x, c.x + GROUP.x):
					out[y * W + x] = 1
	return out

## Where freight is loaded (city_day.gd): level, empty ground as near your ship as there is.
func _yard(m: Dictionary, open: PackedByteArray):
	var r: Rect2i = AREAS.filter(func(a): return a.d == "port")[0].r
	var c: Vector2 = m.pads[0].c / T
	m.cargo = Rect2i()
	var run := PackedInt32Array()         # from each tile, how many free ones of one height lie in a row to the east
	run.resize(W * H)
	var lv: PackedByteArray = m.lv
	var block: PackedByteArray = m.block
	var ramp: PackedByteArray = m.ramp
	for y in range(H):
		var n := 0
		for i in range(y * W + W - 1, y * W - 1, -1):
			if open[i] == 0 or block[i] != 0 or ramp[i] != 0:
				n = 0
			else:
				n = n + 1 if n > 0 and lv[i + 1] == lv[i] else 1
			run[i] = n
	var level := func(b: Rect2i) -> bool:
		var at := b.position.y * W + b.position.x
		for i in range(at, at + b.size.y * W, W):
			if run[i] < b.size.x or lv[i] != lv[at]:
				return false
		return true
	for size in [Vector2i(36, 10), Vector2i(28, 9), Vector2i(22, 14)]:
		var bd := INF
		for y in range(12, H - 6 - size.y, 2):
			for x in range(r.position.x + 2, r.end.x - size.x - 2, 2):
				var b := Rect2i(Vector2i(x, y), size)
				var d := Vector2(b.get_center()).distance_to(c)
				if d < bd and level.call(b) and _bare(m, b) and not m.pads.any(func(p): return (p.r as Rect2i).grow(1).intersects(b)):
					bd = d
					m.cargo = b
		if m.cargo.size.x > 0:
			return

func _level_ground(m: Dictionary, open: PackedByteArray, b: Rect2i) -> bool:
	var l: int = m.lv[b.position.y * W + b.position.x]
	for y in range(b.position.y, b.end.y):
		for x in range(b.position.x, b.end.x):
			var i := y * W + x
			if open[i] == 0 or m.block[i] != 0 or m.ramp[i] != 0 or m.lv[i] != l:
				return false
	return _bare(m, b)

## Does nothing stand on these tiles, and need they not be kept clear?
func _bare(m: Dictionary, b: Rect2i) -> bool:
	var box := Rect2(Vector2(b.position) * T, Vector2(b.size) * T)
	return not Boxes.hit(m.solids, box) and not Boxes.hit(m.keep, box)

## How well off a street is (city_wear.gd): better the higher it lies, best
## among the ships on sale, worst on the apron and in the back lanes.
func wealth(m: Dictionary, t: Vector2i) -> float:
	if t.y >= top_row and t.y < low_row:
		return 0.55
	for q in row.get("rough", []):
		if t.x >= q[0] and t.x < q[1]:
			return q[2]
	var i := t.y * W + t.x
	var l: int = m.lv[i]
	var d := "market"
	for a in AREAS:
		if t.x >= a.r.position.x:
			d = str(a.d)
	match d:
		"port":
			return 0.6 if m.kiosks.any(func(k): return (k.p / T).distance_to(Vector2(t)) < 12.0) else 0.25
		"show":
			return 0.92 if l >= int(row.lvl) else 0.6
	if m.surf[i] == Gen.SURF_PATH or row.get("alleys", []).any(func(r): return Rect2i(r[0], r[1], r[2], r[3]).has_point(t)):
		return 0.16
	return [0.22, 0.34, 0.46, 0.55, 0.62, 0.74][clampi(l, 0, 5)]

## The tiles as the scene wants them, and the country or sea round the city.
func _lay(m: Dictionary, G: Dictionary, site: Dictionary, form: Dictionary):
	var nz := FastNoiseLite.new()
	nz.seed = int(site.get("seed", 5)) + 11
	nz.frequency = 0.035
	var block := PackedByteArray()
	block.resize(W * H)
	var lv: PackedByteArray = G.lv
	var surf: PackedByteArray = G.surf
	var open: PackedByteArray = G.open
	var ins: PackedByteArray = G.ins
	var sea := bool(form.get("sea", false))
	for y in range(H):
		for x in range(W):
			var i := y * W + x
			block[i] = int(open[i] == 0 or x < Gen.EDGE or x >= W - Gen.EDGE or y >= H - Gen.EDGE)
			if ins[i] == 1 or open[i] == 1 or surf[i] == RIVER:
				continue
			if sea:
				lv[i] = 0
				surf[i] = RIVER
			else:
				lv[i] = clampi(5 - int((float(y) + nz.get_noise_2d(float(x), float(y)) * 16.0 - 4.0) / 26.0), 0, 5) if y > 8 else 5
				surf[i] = WILD
	if int(form.get("moat", 0)) > 0:
		_form()._moat(lv, surf, G.ins, int(form.moat), W)
	m.lv = lv
	m.ramp = G.ramp
	m.surf = surf
	m.block = block

func _prop(m: Dictionary, nm: String, p: Vector2, solid := Vector2.ZERO, sc := 1.0):
	Low._prop(m, nm, p, solid, sc)

func _lamp(m: Dictionary, p: Vector2):
	m.lamps.append(p * T)

## The nearest place to p with room for something this big, on open ground of
## one level, or (-1, -1) when there is none within `far` tiles.
func _room(m: Dictionary, p: Vector2, solid: Vector2, far := 16.0) -> Vector2:
	var r := 0.0
	while r <= far:
		var n := maxi(1, int(r * 4.0))
		for k in range(n):
			var q := p + Vector2.from_angle(TAU * k / n - PI * 0.5) * r
			if absf(q.y - LINE) < 3.0 + solid.y / T * 0.5 or q.x < 4.0 or q.x > W - 4.0 or q.y < 13.0 or q.y > H - 6.0:
				continue
			if _clear(m, q, solid):
				return q
		r += 1.0
	return Vector2(-1, -1)

func _clear(m: Dictionary, p: Vector2, solid: Vector2) -> bool:
	var a := Vector2i((p - solid / T * 0.5).floor()) - Vector2i.ONE
	var b := Vector2i((p + solid / T * 0.5).ceil()) + Vector2i.ONE
	var l := int(m.lv[a.y * W + a.x])
	for y in range(a.y, b.y):
		for x in range(a.x, b.x):
			var i := y * W + x
			if m.block[i] != 0 or int(m.lv[i]) != l or m.ramp[i] != 0 or int(m.surf[i]) in [Gen.SURF_PAD, Gen.SURF_DAIS]:
				return false
	var box := Rect2(p * T - solid * 0.5, solid).grow(8.0)
	if m.stairs.any(func(s): return Rect2(s).grow(1.6).intersects(Rect2(box.position / T, box.size / T))):
		return false
	return Depth._free(m, box)

# --------------------------------------------------------------- the mag-train

## Its track lies in the paving, so you can walk over it.
func _line(m: Dictionary):
	var x := 18.0
	while x < W - 17.0:
		if m.block[int(LINE) * W + int(x)] == 0:
			_prop(m, "vx_lt_track", Vector2(x, LINE))
			m.props[-1].append(-6400.0 + LINE)
		x += 4.0
	var ends: Array = range(16, W - 16).filter(func(q): return m.block[int(LINE) * W + q] == 0)
	for e in [[ends[0] + 1.0, PI], [ends[-1] - 0.0, 0.0]]:
		Low._prop(m, "vx_lt_buffer", Vector2(e[0], LINE), Vector2(20, 50), 1.0, e[1])
		_lamp(m, Vector2(e[0], LINE + 2.0))
	x = 26.0
	while x < W - 24.0:
		for r in [top_row + 0.6, low_row - 0.6]:
			if row.stops.all(func(s): return absf(s - x) > 18.0) and m.block[int(r) * W + int(x)] == 0:
				_city()._post(m, Vector2(x, r) * T)
		x += 9.0

# --------------------------------------------------------------- by district

func _port(m: Dictionary, site: Dictionary, at: Dictionary):
	for i in range(at.pads.size()):
		var r: Rect2i = at.pads[i]
		Low._surf(m, r, Gen.SURF_PAD)
		m.pads.append({"r": r, "c": Vector2(r.get_center()) * T, "size": r.size.x, "n": i + 1, "big": i >= 12})
		for c in [r.position, Vector2i(r.end.x - 1, r.position.y), Vector2i(r.position.x, r.end.y - 1), r.end - Vector2i.ONE]:
			m.lamps.append(Gen.centre(c))
	var stop: Vector2 = m.stops.port / T
	m.concourse = Rect2i(int(stop.x) - 16, int(LINE) + 2, 32, 5)
	m.plaza = m.concourse
	for i in range(at.counters.size()):
		var k: Array = COUNTERS[i]
		var r := Rect2(Vector2(at.counters[i]), Vector2(8, 5))
		Low._booth(m, r)
		Gen._kiosk(m, str(k[0]), (r.position + Vector2(4.0, 2.2)) * T, str(k[1]), str(k[2]), k[3])
	var tw := _room(m, Vector2(row.tower[0], row.tower[1]), Vector2(110, 130), 24.0)      # the tower, its desk before it
	m.tower = tw * T
	_prop(m, "vx_city_ctower", tw - Vector2(0, 1.4), Vector2(50, 50))
	Gen._kiosk(m, "sf_tower", (tw + Vector2(0, 1.6)) * T, str(site.get("name", "City")) + " Tower desk", "vx_int_terminal")
	_prop(m, "vx_int_counter", tw + Vector2(0, 1.1), Vector2.ZERO, 1.4)
	var fu := _room(m, Vector2(row.fuel[0], row.fuel[1]), Vector2(26, 60), 30.0)
	Gen._kiosk(m, "sf_fuel", fu * T, "Fuel & repair", "vx_int_fuel_cart", Vector2(26, 16))
	for e in [["vx_ter_tanks", Vector2(72, 36), 1.2, Vector2(6, 0)], ["vx_city_fueltruck", Vector2(50, 22), 1.0, Vector2(-5, 1)], ["vx_city_departures", Vector2(110, 10), 1.0, Vector2.INF]]:
		var q := _room(m, stop + Vector2(0, -9) if e[3] == Vector2.INF else fu + e[3], e[1])
		if q.x > 0.0:
			_prop(m, e[0], q, e[1], e[2])
			_lamp(m, q + Vector2(0, 1))
	for s in [-1.0, 1.0]:
		var q := _room(m, tw + Vector2(s * 12.0, 3.0), Vector2(66, 58))
		if q.x > 0.0:
			Depth.globe(m, q * T)
		for e in [["vx_city_billboard", Vector2(14, 10), 9.0], ["vx_int_vending", Vector2(20, 12), 6.0], ["vx_decor_table_round", Vector2(20, 16), 14.0]]:
			q = _room(m, tw + Vector2(s * e[2], 7.0), Vector2(76, 30) if e[2] == 9.0 else e[1])      # a board is wider than its post
			if q.x > 0.0:
				_prop(m, e[0], q, e[1])
				_lamp(m, q)
	# floodlights at the corners of the pads, freight on whatever is left beside them
	for pd in m.pads:
		var r := Rect2(pd.r).grow(2.0)
		for c in [Vector2(r.position.x, r.end.y), r.position]:
			if Low._try_level(m, "vx_cd_mast", c, Vector2(28, 28)):
				break
		for k in range(3):
			var q := r.get_center() + Vector2.from_angle(PI * (0.25 + 0.5 * ((k + pd.n) % 4))) * r.size.x * 0.82
			Low._try_level(m, ["vx_cd_stack", "vx_cd_stack_v2", "vx_cd_stack_v3"][(k + pd.n) % 3], q, Vector2(84, 38))

func _show(m: Dictionary, site: Dictionary, at: Dictionary):
	var room := Rect2(at.hulls[0], Vector2.ZERO)
	for i in range(at.hulls.size()):
		var c: Vector2 = at.hulls[i]
		room = room.expand(c)
		var hero := i == 0
		var e: Array = Depth.SHOW_HERO if hero else Depth.SHOW_ISLE
		Low._surf(m, Rect2i(int(c.x) - e[0], int(c.y) - e[1], e[0] * 2, e[1] + e[2]), Gen.SURF_DAIS)
		_prop(m, "vx_int_platform_hero", c, Vector2(150, 110) if hero else Vector2(110, 64), 1.7 if hero else 0.85)
		m.displays.append({"p": c * T, "i": i, "hero": true} if hero else {"p": c * T, "i": i})
		_lamp(m, c + Vector2(0, 3.7 if hero else 2.1))
	var floor_ := Rect2i(room.grow(10.0))
	var desk := _room(m, Vector2(row.desk[0], row.desk[1]), Vector2(330, 70), 24.0)
	m.kiosks.append({"kind": "sf_showroom", "zone": "yard", "p": desk * T, "label": str(site.get("maker", "Ship")) + " showroom · every hull for sale", "model": "vx_int_kiosk_brand",
		"room": Rect2(Vector2(floor_.position) * T, Vector2(floor_.size) * T)})
	_prop(m, "vx_int_counter", desk, Vector2(54, 12), 1.6)
	_prop(m, "vx_int_holo_globe", desk + Vector2(-4, 0), Vector2(20, 14))
	m.kiosks.append({"kind": "sf_hall", "p": (desk + Vector2(6, 0)) * T, "label": "Ship Sales Hall · walk in among every hull", "model": "vx_int_kiosk_brand"})
	_prop(m, "vx_int_kiosk_brand", desk + Vector2(6, 0), Vector2(16, 10), 1.4)
	_lamp(m, desk + Vector2(0, 0.6))
	for c in at.hulls:                        # nothing stands in the way of a look at a ship
		m.keep.append(Rect2(c * T, Vector2.ZERO).grow(300.0 if c == at.hulls[0] else 150.0))
	for i in range(at.hulls.size()):          # a lit truss over the hero and every third, a sheet of figures by each
		var c: Vector2 = at.hulls[i]
		var hero := i == 0
		var k := 1.75 if hero else 1.0
		var q := c * T + Vector2(0, -104.0 if hero else -52.0)
		if (hero or i % 3 == 1) and [-81.0, 81.0].all(func(s): return Depth._free(m, Rect2(q + Vector2(s * k - 8.0, -8.0), Vector2(16, 16)))):
			Gen._prop(m, "vx_cd_truss", q, 0.0, k)
			for s in [-81.0, 81.0]:
				m.solids.append(Rect2(q + Vector2(s * k - 8.0, -8.0), Vector2(16, 16)))
		Depth._try(m, "vx_cd_spec", c * T + Vector2(150.0 if hero else 84.0, 84.0 if hero else 34.0), Vector2(18, 14))

## Counters of the market, posts and stalls along its walks.
func _market(m: Dictionary, at: Dictionary, rng: RandomNumberGenerator):
	var stop: Vector2 = m.stops.market / T
	for e in [["sf_contracts", "Contract board", "vx_int_mission_board", Vector2(60, 40), -19.0], ["sf_fab", "Fabricator", "vx_int_craft_bench", Vector2(40, 40), 19.0]]:
		var q := _room(m, Vector2(stop.x + e[4], low_row - 1.8), e[3], 40.0)
		Gen._kiosk(m, e[0], q * T, e[1], e[2], Vector2(e[3].x, 12))
	var r: Rect2i = AREAS.filter(func(a): return a.d == "market")[0].r
	for y in range(13, H - 6):                # a lit post along every brink and bank
		for x in range(r.position.x, r.end.x):
			var i := y * W + x
			if (x * 7 + y * 3) % 17 != 0 or m.block[i] != 0 or m.ramp[i] != 0 or absf(y - LINE) < 8.0:
				continue
			var below := i + W
			if (int(m.lv[below]) < int(m.lv[i]) or int(m.surf[below]) == RIVER) and m.ramp[below] == 0 and not Depth.near_stair(m, x, y, 1):
				if Depth._free(m, Rect2((Vector2(x, y) + Vector2(0.2, 0.3)) * T, Vector2(14, 10))):
					_city()._post(m, (Vector2(x, y) + Vector2(0.5, 0.5)) * T)
	var stalls: Array = []
	for i in range(at.shops.size()):          # strings of lights over the walk before every other shop
		var q: Vector2i = at.shops[i][1]
		if i % 2 == 0 and _clear(m, Vector2(q) + Vector2(4.0, 9.0), Vector2(20, 14)) and m.block[(q.y + 9) * W + q.x - 5] == 0 and m.block[(q.y + 9) * W + q.x + 13] == 0:
			Depth.lights(m, q.x - 5.5, q.x + 13.5, q.y + 9.3, i)     # low enough to leave the shop's name in view
	for s in at.shops:
		for dx in [-3.5, 11.5]:
			stalls.append([s[1].x + dx, s[1].y + 6.5])
	for s in stalls.filter(func(q): return _clear(m, Vector2(q[0], q[1]), Vector2(66, 26))):
		if rng.randf() < 0.4:
			Depth.stalls(m, rng, [s])

## What stands in the built-up quarters for you to pass (`sights`, `fountain`),
## and the ground kept free of houses so that you see it (`bare`).
func _sights(m: Dictionary):
	m.haul = row.get("yards", []).map(func(r): return Rect2i(r[0], r[1], r[2], r[3]))
	for r in row.get("yards", []):
		for y in range(r[1], r[1] + r[3]):
			for x in range(r[0], r[0] + r[2]):
				if m.block[y * W + x] == 0:
					m.surf[y * W + x] = Gen.SURF_FIELD
	for s in row.get("sights", []):
		var p := Vector2(s[3], s[4])
		_prop(m, s[0], p, Vector2(s[1], s[2]) * float(s[5]), s[5])
		m.lamps.append((p + Vector2(0, 2)) * T)
	if row.has("fountain"):
		var c := Vector2(row.fountain[0], row.fountain[1])          # no m.fountain: that brings the holo fish
		_prop(m, "vx_city_fountain", c, Vector2(130, 96))
		m.lamps.append((c + Vector2(0, 3)) * T)
	m.steam = row.get("steam", []).map(func(q): return [Vector2(q[0], q[1]) * T, 10.0, 1.1, Color(0.86, 0.93, 1.0)])
	var set_: Array = row.get("set", ["vx_city_bench", "vx_decor_table_round", "vx_cd_tree"])
	var by: Array = row.get("step", [5, 5])
	for r in row.get("tables", []):
		for y in range(r[1] + 2, r[1] + r[3], by[1]):
			for x in range(r[0] + 2, r[0] + r[2] - 1, by[0]):
				var p := Vector2(x, y)
				if (x / int(by[0]) + y / int(by[1])) % 4 == 3:
					if _clear(m, p, Vector2(26, 24)):
						_prop(m, set_[2], p, Vector2(26, 24))
				elif _clear(m, p, Vector2(44, 62)):
					_prop(m, set_[0], p - Vector2(0, 1.0), Vector2(40, 10))
					_prop(m, set_[1], p + Vector2(0, 0.2), Vector2(20, 16))
					_lamp(m, p)
	var stand: Array = row.stand.map(func(e): return [e[0], Vector2(e[1], e[2])]) if row.has("stand") else VERGE
	for v in row.get("verge", []):
		for k in 2:
			var i := k * 3
			for x in range(v[0] + 2 + k * 2, v[1] - 1, 5):
				var e: Array = stand[i % stand.size()]
				var p := Vector2(x, top_row + 2.0 if k == 0 else low_row - 2.0)
				if (x / 5) % 6 != 5 and _clear(m, p, e[1]):          # a gap now and then to cross by
					_prop(m, e[0], p, e[1])
					_lamp(m, p + Vector2(0, 1))
				i += 1
	for b in row.get("bare", []):
		m.built.append(Rect2i(b[0], b[1], b[2], b[3]))

## The city's landmark, where its row says; housing keeps clear of it.
func _landmark(m: Dictionary, form: Dictionary, open: PackedByteArray):
	m.built = []
	if not form.has("mark") or not row.has("mark"):
		return
	var Form = _form()
	var solid: Vector2 = (form.mark[1] as Vector2) * Form.BIG
	var c := Vector2(row.mark[0], row.mark[1])
	var s := Vector2i((solid / T).ceil()) + Vector2i(2, 2)
	_prop(m, form.mark[0], c, solid, Form.BIG)
	m.built.append(Rect2i(Vector2i(c) - s / 2, s))
	m.landmark = c * T
	for dx in [-0.6, 0.0, 0.6]:
		m.lamps.append(c * T + Vector2(dx * solid.x, solid.y * 0.6))

# ------------------------------------------------------------- round about it

## Rails wherever you walk beside water or open country.
func _banks(m: Dictionary, open: PackedByteArray):
	var ramp: PackedByteArray = m.ramp
	var block: PackedByteArray = m.block
	var surf: PackedByteArray = m.surf
	for y in range(12, H - 1):
		for x in range(1, W - 1):
			var i := y * W + x
			if open[i] == 0 or ramp[i] != 0 or block[i - 1] == 0 and block[i + 1] == 0 and block[i + W] == 0 and block[i - W] == 0:
				continue
			for d in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var j: int = i + d.y * W + d.x
				if block[j] == 0 or surf[j] != RIVER and surf[j] != WILD:
					continue
				if d.x != 0:
					_prop(m, "vx_city_rail_y_side", Vector2(float(x) + 0.5 + 0.5 * d.x, float(y) + 0.5), Vector2.ZERO, 1.5)
				else:
					Gen._prop(m, "vx_city_rail_y", Vector2((float(x) + 0.5) * T, (float(y) + (1.0 if d.y > 0 else 0.0)) * T - 2.0), 0.0, 1.5)

## The great towers behind each district, on ground nobody walks.
func _skyline(m: Dictionary, G: Dictionary, rng: RandomNumberGenerator):
	var Form = _form()
	for a in AREAS:
		var r: Rect2i = a.r
		var mid := float(r.get_center().x)
		if G.ins[11 * W + int(mid)] == 1:
			_prop(m, "vx_city_arcology", Vector2(mid, 7.6), Vector2(220, 60), 2.0)
		m.giant_spots.append(Vector2(mid - 26.0, _back_row(G, mid - 26.0) + 1.5) * T)
		for s in [-1.0, 1.0]:
			for k in range(5):
				var x: float = mid + s * (9.0 + 7.0 * k)
				var y := _back_row(G, x)
				var b := Rect2i(int(x) - 3, int(y) - 1, 7, 4)
				if range(b.position.x, b.end.x).any(func(q): return G.open[(b.end.y - 1) * W + q] == 1 or G.open[b.end.y * W + q] == 1) or m.built.any(func(o): return o.intersects(b)):
					continue
				_prop(m, _city().next_tower(m, rng), Vector2(x, y + rng.randf_range(0.6, 2.0)), Vector2(128, 40), rng.randf_range(1.7, 2.2))
				m.built.append(b)

	for q in row.get("towers", []):       # neon towers right behind the way along the train
		var c := Vector2(q[0], q[1])
		_prop(m, _city().next_tower(m, rng), c, Vector2(128, 40), rng.randf_range(1.7, 2.0))
		m.built.append(Rect2i(int(c.x) - 3, int(c.y) - 1, 7, 3))

## The first row of the city in a column.
func _back_row(G: Dictionary, x: float) -> float:
	var y := 6.0
	while y < 60.0 and G.ins[int(y) * W + int(x)] == 0:
		y += 1.0
	return y

## People wherever there is room for a few, thickest in the market.
func _people(m: Dictionary, open: PackedByteArray, rng: RandomNumberGenerator):
	for s in row.stops:
		for dx in [-42.0, 18.0]:
			var x: float = s + dx
			if m.block[(low_row - 3) * W + clampi(int(x), 0, W - 1)] == 0 and m.block[(low_row - 3) * W + clampi(int(x) + 24, 0, W - 1)] == 0:
				_city()._crowd(m, Rect2(x * T, (low_row - 5) * T, 24.0 * T, 4.0 * T), 5, rng)
	for r in row.get("yards", []) + row.get("tables", []):
		_city()._crowd(m, Rect2(Vector2(r[0] + 1, r[1] + 1) * T, Vector2(r[2] - 2, r[3] - 2) * T), clampi(r[2] * r[3] / 60, 3, 8), rng)
	for a in AREAS:
		var left: int = {"market": 18, "port": 16, "show": 13, "food": 22}[a.d] * maxi(1, roundi(a.r.size.x / 210.0))
		var r: Rect2i = a.r
		for k in range(5000):
			if left == 0:
				break
			var t := r.position + Vector2i(rng.randi() % (r.size.x - 6), 13 + rng.randi() % 148)
			var ok := true
			for y in range(t.y, t.y + 3):
				for i in range(y * W + t.x, y * W + t.x + 6):
					ok = ok and open[i] == 1 and int(m.lv[i]) == int(m.lv[t.y * W + t.x]) and m.ramp[i] == 0 and int(m.surf[i]) != Gen.SURF_PAD
			if ok:
				_city()._crowd(m, Rect2(Vector2(t) * T, Vector2(6, 3) * T), 3 if a.d in ["market", "food"] else 2, rng)
				left -= 1

## The way a courier runs (street_chase.gd): one spot a level, top to bottom,
## down either side of the market, each as far from any stairs as it can be,
## and where the ride waits at the end.
func _runs(m: Dictionary):
	var r: Rect2i = AREAS.filter(func(a): return a.d == "market")[0].r
	var mid := r.get_center().x
	var best := {}
	for y in range(14, H - 8, 2):
		for x in range(r.position.x + 6, r.end.x - 6, 2):
			var i := y * W + x
			if m.reached[i] == 0 or m.ramp[i] != 0:
				continue
			var d := 60.0
			for s: Rect2i in m.stairs:
				d = minf(d, (Vector2(s.get_center()) - Vector2(x, y)).length())
			var at := [int(m.lv[i]), x > mid]
			if d > float(best.get(at, [0.0])[0]) and Depth._free(m, Rect2((Vector2(x, y) - Vector2(0.3, 0.3)) * T, Vector2(1.6, 1.6) * T)):      # the slow check last
				best[at] = [d, (Vector2(x, y) + Vector2(0.5, 0.5)) * T]
	m.run_spots = [[], []]
	for l in range(5, -1, -1):
		for side in 2:
			if best.has([l, side == 1]):
				m.run_spots[side].append(best[[l, side == 1]][1])
	var ends: Array = [m.run_spots[0][-1], m.run_spots[1][-1]]
	ends.sort_custom(func(a, b): return a.distance_to(m.stops.market) > b.distance_to(m.stops.market))
	m.run_end = ends[0]

## Where somebody might lie low, for the street jobs: the far corners of the
## market and of what lies next to it.
func _back_ends(m: Dictionary) -> Array:
	var stop: Vector2 = m.stops.market / T
	var out: Array = []
	var far: Array = []
	for y in range(14, H - 8, 4):
		for x in range(8, W - 8, 4):
			var i := y * W + x
			var d := stop.distance_to(Vector2(x, y))
			if m.reached[i] == 1 and m.block[i] == 0 and d > 45.0 and d < 210.0:
				far.append([d, Vector2(x + 0.5, y + 0.5)])
	far.sort_custom(func(a, b): return a[0] > b[0])
	for e in far:
		if out.all(func(q): return q.distance_to(e[1]) > 40.0):
			out.append(e[1])
		if out.size() == 12:
			break
	return out.map(func(q): return q * T)
