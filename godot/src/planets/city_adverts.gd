extends RefCounted
## Adverts, campaign posters, news walls and graffiti in the capital cities and
## at outposts. Two steps:
##
##  * plan(): where they go, worked out once at the end of the map's making
##    (city_form.gd, surface_gen.gd) from a seed of its own, so nothing else in
##    the city moves. It fills m.ads with {kind (a frame of adverts.gd), what
##    (ad_picks.gd frame()), p, z, order} and adds the solids of what stands.
##  * put(): what they show, when the place is built round you (surface.gd):
##    the frames join its props. The old blank billboards become adverts here
##    too.
##
## Paper and paint go on bare stretches of terrace wall and on house fronts;
## hoardings on roofs with nothing to walk on behind them. What is for sale (and
## who wants your vote) hangs as boards (art/banners.gd: neon in a city, blocks at
## an outpost), kind "art" with the `room` it may fill; the voxel sheets are for prices, bills and notices. All of it is
## always up on something, never in your way: only news walls and a few easels
## with bills on them stand on the paving. Names are sprayed on the ground where it is widest.

const Gen := preload("res://src/planets/surface_gen.gd")
const Depth := preload("res://src/planets/city_depth.gd")
const Picks := preload("res://src/art/ad_picks.gd")
const Items := preload("res://src/stations/shop_items.gd")
const T := 24.0
const HALF := {"wall": 35.0, "banner": 19.0, "tag": 43.0, "poster": 15.0, "tv": 31.0}      # half their widths
const WallPaint := preload("res://src/art/wall_paint.gd")
const LONG := 64.0               # and of a long piece of graffiti
const STEP := 36.0               # one level of terrace wall
const LOW := 102.0               # height of a low row of housing (vx_cb_low_*)
const FLOOR := -6500.0           # paint on the ground sorts under everything
const SHOWCASE := "city_terra"   # the capital that has the giant pieces (_grand)
const Giants := preload("res://src/art/ad_giants.gd")
const LINE_Y := 8.0 * T          # just behind the mag-train
const ROOFS := 14                # one low roof in this many carries a hoarding, where one fits
## Few and far between, by Angus's wish: how much of what could hang does.
const FRONTS := 0.05             # house fronts with a board, off the high streets
const BILLS := 0.18              # and with paper
const ON_WALLS := {"art": 0.2, "poster": 0.35}      # places on the terrace walls that are not left bare
const ALONG := 90.0              # tiles from one board behind the train line to the next

# ------------------------------------------------------------------- where

static func city(m: Dictionary, form: Dictionary, ar: Array, street: PackedByteArray, W: int, site: Dictionary):
	var rng := RandomNumberGenerator.new()
	rng.seed = int(site.get("seed", 1)) ^ 0xad5
	if not m.has("ads"):                   # a city with a plan of its own has its news walls up already
		m.ads = []
	_thin(m)
	var keep: Array = load("res://src/planets/city_gen.gd").keep_clear(m)
	for d in m.stops:                      # room to get on and off the train
		keep.append(Rect2(m.stops[d] - Vector2(7, 5) * T, Vector2(14, 8) * T))
	if m.ads.is_empty():
		_news(m, ar, keep)
	_line(m, W)
	var flat := RandomNumberGenerator.new()          # what hangs on walls has dice of its own, so it never moves what stands in the way
	flat.seed = rng.seed + 11
	_walls(m, flat)
	if str(site.get("key", "")) == SHOWCASE:
		_grand(m, ar, keep)
	elif Giants.OF_FORM.has(str(m.form)):
		_giants(m, ar, str(Giants.OF_FORM[str(m.form)]))
	_houses(m, ar, street, W, flat)
	for a in ar:
		var r: Rect2i = a.r
		_standing(m, Rect2(Vector2(r.position) * T, Vector2(r.size) * T), 4, keep, rng)
		_ground(m, Rect2(Vector2(r.position) * T, Vector2(r.size) * T), 5, keep, rng)
	_standing(m, Rect2(0, 12 * T, W * T, 5 * T), 2, keep, rng)
	_standing(m, Rect2(0, 129 * T, W * T, 6 * T), 2, keep, rng)

## The hoardings that came with the streets: the second (put() makes it a news
## wall) and one in KEEP of the rest stay.
const KEEP := 4
static func _thin(m: Dictionary):
	var all: Array = m.props.filter(func(pr): return str(pr[0]) == "vx_city_billboard")
	for i in range(all.size()):
		if i == 1 or i % KEEP == 0:
			continue
		m.props.erase(all[i])
		m.solids = m.solids.filter(func(r): return not (r as Rect2).has_point(all[i][1]))

static func outpost(m: Dictionary, site: Dictionary):
	var rng := RandomNumberGenerator.new()
	rng.seed = int(site.get("seed", 1)) ^ 0xad5
	m.ads = []
	var keep: Array = load("res://src/planets/city_gen.gd").keep_clear(m)
	for k in m.kiosks:
		if k.has("room"):                     # the stores, and room to walk in
			keep.append(Rect2(k.room).grow(2.0 * T))
	var c: Vector2 = m.focus
	var r := Rect2(c - Vector2(20, 14) * T, Vector2(40, 28) * T)
	_near(m, "news", "news", c, r, Vector2(112, 30), keep)
	_near(m, "board", "any", c + Vector2(240, 0), r, Vector2(112, 26), keep)
	_standing(m, r, 5, keep, rng)

static func _put(m: Dictionary, kind: String, what: String, p: Vector2, z := 0.0, order = null):
	m.ads.append({"kind": kind, "what": what, "p": p, "z": z, "order": order if order != null else p.y})

## Paint on a wall, in the `room` (wide, high) above z.
## host: the middle of the house whose front it is, if it is one.
static func _tag(m: Dictionary, p: Vector2, z: float, room: Vector2, host = null):
	m.ads.append({"kind": "tag", "what": "tag", "p": p, "z": z, "order": p.y, "room": room, "host": host})

## A board somewhere in the `room` (wide, high) above z.
static func _art(m: Dictionary, what: String, p: Vector2, z: float, room: Vector2):
	m.ads.append({"kind": "art", "what": what, "p": p, "z": z, "order": p.y, "room": room})

## A news wall in the middle of the market and of the show floor (the port
## hall's stands where a billboard did: put()).
static func _news(m: Dictionary, ar: Array, keep: Array):
	for a in ar:
		if str(a.d) == "port":
			continue
		var r := Rect2(Vector2((a.r as Rect2i).position) * T, Vector2((a.r as Rect2i).size) * T)
		_near(m, "news", "news", r.position + r.size * Vector2(0.5, 0.62), r, Vector2(112, 30), keep)

## The free spot nearest to c for something that size.
static func _near(m: Dictionary, kind: String, what: String, c: Vector2, r: Rect2, size: Vector2, keep: Array) -> bool:
	for ring in range(0, 22):
		for i in range(maxi(1, ring * 6)):
			var p := c + Vector2.from_angle(TAU * i / maxf(1.0, ring * 6.0) + 0.4) * ring * 1.5 * T
			if r.has_point(p) and _fits(m, p, size, keep):
				_stand(m, kind, what, p, size)
				return true
	return false

static func _stand(m: Dictionary, kind: String, what: String, p: Vector2, size: Vector2):
	_put(m, kind, what, p)
	m.solids.append(Rect2(p - size * 0.5, size))
	m.lamps.append(p + Vector2(0, 16))

## Level, dry, walkable ground with nothing on it, and room to walk round.
static func _fits(m: Dictionary, p: Vector2, size: Vector2, keep: Array, room := 22.0) -> bool:
	var box := Rect2(p - size * 0.5, size).grow(room)
	for a in keep:
		if (a as Rect2).intersects(box):
			return false
	for s in m.solids:
		if (s as Rect2).intersects(box):
			return false
	var a := Gen.tile_of(box.position)
	var b := Gen.tile_of(box.end) + Vector2i(0, 1)
	if a.x < 1 or a.y < 2 or b.x >= Gen.W - 1 or b.y >= Gen.H - 1:
		return false
	var l := int(m.lv[Gen.idx(a.x, a.y)])
	var drawn: bool = (m.get("place", {}) as Dictionary).has("key")        # an outpost with a plan: never on its roads
	for y in range(a.y - 1, b.y + 1):
		for x in range(a.x, b.x + 1):
			var i := Gen.idx(x, y)
			if drawn and int(m.surf[i]) == Gen.SURF_PLAZA:
				return false
			if int(m.lv[i]) != l or int(m.ramp[i]) != 0 or m.block[i] != 0 or (m.has("nat") and int(m.nat[i]) != 0):
				return false
	return true

## Graffiti over the front of the house that stands at c.
static func _paint_house(sc, picks, c: Vector2):
	for i in range(sc.props.size()):
		var pr: Array = sc.props[i]
		if (str(pr[0]).begins_with("vx_cb_") or str(pr[0]).begins_with("vx_ho_")) and (pr[1] as Vector2).distance_to(c) < 1.0:
			var pic: String = picks.spare if picks.spare != "" else picks.graf_cells(WallPaint.FRONT)
			var b := WallPaint.house(str(pr[0]), pic)
			picks.spare = pic if b.is_empty() else ""      # too low a front: the next house gets it
			if not b.is_empty():
				pr = pr.duplicate()
				pr[0] = b.name
				sc.props[i] = pr
				var order: float = pr[6] if pr.size() > 6 and pr[6] != null else pr[1].y
				for q in b.over:
					sc.props.append([q.name, pr[1] + q.off, 0.0, 1.0, 0, Vector2.ZERO, order + 0.2, q.lift + (float(pr[7]) if pr.size() > 7 else 0.0)])
			return

static func _standing(m: Dictionary, r: Rect2, n: int, keep: Array, rng: RandomNumberGenerator):
	var done: Array = []
	for i in range(n * 14):
		if done.size() >= n:
			return
		var p := r.position + Vector2(rng.randf() * r.size.x, rng.randf() * r.size.y)
		var size := Vector2(34, 12)
		if done.any(func(q): return (q as Vector2).distance_to(p) < 8.0 * T) or not _fits(m, p, size, keep, 20.0):
			continue
		done.append(p)
		_stand(m, "easel", ["wanted", "notice"][done.size() % 2], p, size)

static func _ground(m: Dictionary, r: Rect2, n: int, keep: Array, rng: RandomNumberGenerator):
	for i in range(n * 12):
		var p := r.position + Vector2(rng.randf() * r.size.x, rng.randf() * r.size.y)
		if n > 0 and _fits(m, p, Vector2(110, 60), keep, 6.0):
			if _fits(m, p, Vector2(118, 92), keep, 0.0):       # all of it on the level
				_put(m, "ground", "tag", p, 0.0, FLOOR + p.y)
			n -= 1

## Bare stretches along every terrace wall.
static func _walls(m: Dictionary, rng: RandomNumberGenerator):
	for r in wall_runs(m):
		_run(m, rng, r.x0, r.x1, r.y, r.drop, r.used)

## Every stretch of terrace wall: {x0, x1 (world units), y (the row at its
## foot), drop (levels), used (what hangs or stands there: [from x, to x])}.
static func wall_runs(m: Dictionary) -> Array:
	var out: Array = []
	var rows := {}                   # what already hangs or stands there: row -> [from x, to x]
	for pr in m.props:
		if (str(pr[0]) as String).contains("rail"):
			continue
		var q: Vector2 = pr[1]
		var y := int(floorf((q.y + 6.0) / T))
		for k in ([y, y - 1] if fposmod(q.y + 6.0, T) < 14.0 else [y]):
			if not rows.has(k):
				rows[k] = []
			var w: float = 64.0 if str(pr[0]).contains("cb_") else (12.0 if str(pr[0]).contains("drape") else 26.0)
			rows[k].append(Vector2(q.x - w, q.x + w))
	for y in range(Gen.RIDGE + 5, Gen.H - 3):
		var x := 3
		while x < Gen.W - 6:
			var x1 := x
			var drop := Depth._lv(m, x, y - 1) - Depth._lv(m, x, y)
			while x1 < Gen.W - 4 and drop > 0 and Depth._lv(m, x1, y - 1) - Depth._lv(m, x1, y) == drop and Depth._flat(m, x1, y) and Depth._flat(m, x1, y - 1) and m.block[Gen.idx(x1, y)] == 0:
				x1 += 1
			if x1 - x < 2:
				x = maxi(x1, x + 1)
				continue
			out.append({"x0": x * T + 4.0, "x1": x1 * T - 4.0, "y": y, "drop": drop, "used": rows.get(y, [])})
			x = x1
	return out

static func _run(m: Dictionary, rng: RandomNumberGenerator, x0: float, x1: float, y: int, drop: int, used: Array):
	var at := x0 + rng.randf() * 30.0
	while at < x1 - 30.0:
		var k := rng.randf()
		var kind := "tag" if k < 0.42 else ("poster" if k < 0.7 else "art")
		var n := 1 if kind != "poster" else 1 + rng.randi() % 3
		var half: float = (HALF.tag if rng.randf() < 0.4 else LONG) if kind == "tag" else HALF[kind] if kind != "art" else ((40.0 if rng.randf() < 0.5 else 62.0) if drop >= 3 else 32.0)
		var w: float = half * 2.0 * n
		if at + w > x1:
			at += 40.0
			continue
		if used.any(func(u): return u.x < at + w and u.y > at):
			at += 24.0
			continue
		if rng.randf() > float(ON_WALLS.get(kind, 1.0)):
			at += w + rng.randf_range(14.0, 70.0)
			continue
		var foot := Vector2(at, float(y) * T + 2.0)
		for i in range(n):
			var p := foot + Vector2((i * 2 + 1) * half, 0)
			match kind:
				"tag": _tag(m, p, 1.0, Vector2(half * 2.0 - 2.0, drop * STEP - 1.0))
				"poster": _put(m, "poster", "paper", p, 1.0 + rng.randf() * 1.0, p.y)
				_: _art(m, "vote" if rng.randf() < 0.25 else "any", p + Vector2(0, 2), 1.5, Vector2(half * 2.0 - 4.0, drop * STEP - 3.0))
		if kind == "poster" and rng.randf() < 0.3:          # and somebody has been at it with a can
			_tag(m, foot + Vector2(w * 0.5, 2.5), 0.5, Vector2(minf(w, 74.0), 34.0))
		at += w + rng.randf_range(14.0, 70.0)

## A board behind the mag-train now and then, and a hologram at each platform.
## The cars themselves wear none.
static func _line(m: Dictionary, W: int):
	var x := 16.0 * T if not m.has("train_y") else INF      # not where the line lies in the paving
	while x < (W - 16) * T:
		if not m.props.any(func(pr): return absf((pr[1] as Vector2).x - x) < 70.0 and (pr[1] as Vector2).y > 7.6 * T and (pr[1] as Vector2).y < 9.4 * T):
			_put(m, "board", "goods", Vector2(x, LINE_Y), 26.0)
		x += ALONG * T
	for d in m.stops:
		m.ads.append({"kind": "show", "what": "goods", "p": m.stops[d] + Vector2(13.5, -1.0) * T, "z": 0.0, "order": m.stops[d].y - T, "size": 96.0, "up": 104.0})

## The giant pieces: an advert the height of each district's great tower, a
## ship turning in the air over the market, and one street with more neon than the rest.
static func _grand(m: Dictionary, ar: Array, keep: Array):
	for pr in m.props.duplicate():
		if str(pr[0]) == "vx_city_arcology":
			var p: Vector2 = pr[1]
			m.ads.append({"kind": "art", "what": "goods", "p": p + Vector2(0, 46), "z": 34.0, "order": p.y + 47.0, "room": Vector2(168, 230)})
			m.ads = m.ads.filter(func(q): return q.kind != "board" or q.z != 26.0 or absf((q.p as Vector2).x - p.x) > 200.0)      # not half behind it
	for a in ar:
		if str(a.d) != "market":
			continue
		var r := Rect2(Vector2((a.r as Rect2i).position) * T, Vector2((a.r as Rect2i).size) * T)
		if _near(m, "show", "ship", r.position + r.size * Vector2(0.5, 0.36), r, Vector2(56, 40), keep):
			m.ads[-1].merge({"size": 330.0, "up": 210.0})
		if not m.has("run_spots"):             # a city with a plan of its own names its street there (city_plans.gd)
			m.neon = Rect2(r.position.x + 8 * T, 127.0 * T, 78 * T, 5 * T)      # the south street under the market

## The giants of the other capitals (art/ad_giants.gd): two in the market's
## river, either side of the jetty, and one before the great tower of the
## spaceport and of the showroom, where you get off the train.
static func _giants(m: Dictionary, ar: Array, kind: String):
	m.giants = []
	if m.has("giant_spots"):               # a city with streets of its own says where
		for p in m.giant_spots:
			m.giants.append({"kind": kind, "p": p})
		return
	for a in ar:
		var r: Rect2i = a.r
		if str(a.d) == "market":
			for x in [35.0, 92.0]:
				m.giants.append({"kind": kind, "p": Vector2(r.position.x + x, 109.6) * T})
	for pr in m.props:
		if str(pr[0]) == "vx_city_arcology" and str(load("res://src/planets/city_form.gd").area_at(m, pr[1]).d) != "market":
			var p := Vector2((pr[1] as Vector2).x, LINE_Y + 4.0)
			m.giants.append({"kind": kind, "p": p})
			m.ads = m.ads.filter(func(q): return q.kind != "board" or q.z != 26.0 or absf((q.p as Vector2).x - p.x) > Giants.REACH.x + 56.0)

## Is this front on a high street? Those are m.neon and, where a city's plan
## names more of them, m.high (rects, world units). Alleys are nearly bare.
static func _high(m: Dictionary, p: Vector2) -> bool:
	return (m.get("high", []) + ([m.neon] if m.has("neon") else [])).any(func(r): return (r as Rect2).has_point(p))

## One front of a high street: a board on one in two, and a hologram or two
## over the paving.
static func _packed(m: Dictionary, front: Vector2, wide: float, i: int):
	if i % 4 == 0:                        # one across the whole front
		_art(m, "goods", front + Vector2(0, 5), 108.0, Vector2(wide - 6.0, 108.0))
	elif i % 4 == 2:
		_art(m, "shop", Vector2(front.x + (wide * 0.2 if i % 8 == 2 else -wide * 0.2), front.y + 4), 16.0, Vector2(minf(wide * 0.5, 76.0), 164.0))
	if i % 16 == 1:
		m.ads.append({"kind": "show", "what": "goods", "p": front + Vector2(0, 54), "z": 0.0, "order": front.y + 56.0, "size": 116.0, "up": 128.0})
		m.solids.append(Rect2(front + Vector2(-22, 40), Vector2(44, 28)))
	m.lamps.append(front + Vector2(0, 40))

## House fronts on a street, and hoardings on roofs. The tall ones are noted
## for murals (after()).
static func _houses(m: Dictionary, ar: Array, street: PackedByteArray, W: int, rng: RandomNumberGenerator):
	var Form = load("res://src/planets/city_form.gd")
	var keep: Array = ar + (m.built as Array).map(func(b): return {"d": "mark", "r": b})
	var last := Vector2(-9999, -9999)
	m.fronts = []
	for r: Rect2i in m.houses:
		if m.get("shows", {}).has(r.position):      # a feature building is its own advert
			continue
		var c := (Vector2(r.position) + Vector2(r.size) * 0.5) * T
		var front := c + Vector2(0, 47.0 if r.size.y == 4 else 34.0)
		var open := true
		for x in range(r.position.x, r.end.x):
			open = open and r.end.y < Gen.H - 1 and range(r.end.y, r.end.y + 2).any(func(y): return street[y * W + x] == 1 or m.block[y * W + x] == 0)
		var foot := Gen.tile_of(front + Vector2(0, 8))
		if open and r.size.y == 4 and int(m.lv[Gen.idx(foot.x, foot.y)]) == int(m.lv[Gen.idx(foot.x, r.end.y - 1)]) and not _high(m, front):
			m.fronts.append(front)
		if open and _high(m, front):
			_packed(m, front, r.size.x * T, int(c.x / T))
		elif open:
			var k := rng.randf()
			if k < FRONTS:
				_art(m, "vote" if k < FRONTS * 0.15 else ("shop" if k < FRONTS * 0.45 else "any"), front + Vector2(rng.randf_range(-16, 16), 4), 10.0, Vector2(minf(r.size.x * T - 24.0, 122.0), 134.0 if r.size.y == 4 else LOW - 6.0))
			if k >= 0.7 and k < 0.88:
				_tag(m, front + Vector2(rng.randf_range(-8, 8), 2), 1.0, Vector2(minf(r.size.x * T - 16.0, 160.0), LOW - 8.0), c)
			elif k >= 1.0 - BILLS * 0.5:
				for i in range(2):
					_put(m, "poster", "paper", front + Vector2(-40.0 + 30.0 * i, 2), 2.0, front.y + 2.0)
		if r.size.y == 3 and Form._clear(keep, street, W, r.position.x, r.position.y) >= 6 and rng.randi() % ROOFS == 0 and c.distance_to(last) > 12.0 * T:
			last = c
			_put(m, "board", "any", c + Vector2(0, 8), LOW, c.y + 8.0)

# ----------------------------------------------------------- what they show

## A hoarding that stands at p: an advert on its own legs, or paintings on the
## old iron frame.
static func _hoard(sc, picks, p: Vector2, order: float, z: float, what := "goods"):
	if what == "any" and not picks.after.murals.is_empty() and sc.map.get("fronts", []).is_empty():     # an outpost has no tall front: two murals side by side
		var two: Array = picks.after.murals.slice(0, 2)
		sc.props.append(["vx_ad_board", p, 0.0, 1.0, 0, Vector2.ZERO, order, z])
		for i in range(two.size()):
			var q := p + Vector2((i * 2 - 1) * 29.0 if two.size() > 1 else 0.0, 10)
			var m: Dictionary = picks.fit(two[i], q, Vector2(58, 68))
			sc.props.append([m.name, q, 0.0, 1.0, 0, Vector2.ZERO, order + 0.3, z + 16.0])
		return
	var b: Dictionary = picks.art(p, what, Vector2(122, 110), true)
	if b.is_empty():
		return
	if not b.board:
		sc.props.append(["vx_ad_board", p, 0.0, 1.0, 0, Vector2.ZERO, order, z])
		b = picks.fit(b.n, p, Vector2(116, 70))
	sc.props.append([b.name, p + Vector2(0, 0 if b.board else 10), 0.0, 1.0, 0, Vector2.ZERO, order + 0.3, z + (0.0 if b.board else 15.0 + (70.0 - float(b.tall)) * 0.5)])

const MURALS := 4                # at most, in one city
const MURAL := Vector2(116, 134)

## What your deeds put up here (art/aftermath.gd), where people come through:
## murals on the nearest tall fronts to the train, new posters in the nearest
## frames, a shrine in place of an easel. Returns the ads that make way.
static func _after(sc, m: Dictionary, picks) -> Dictionary:
	var gone := {}
	var from: Array = (m.stops as Dictionary).values() if m.has("stops") and not m.stops.is_empty() else [m.focus]
	var far := func(p: Vector2) -> float: return from.map(func(q): return p.distance_to(q)).min()
	var spots := func(l: Array, n: int, apart: float) -> Array:      # the nearest n of a list of [where, what]
		l.sort_custom(func(a, b): return far.call(a[0]) < far.call(b[0]))
		var got: Array = []
		for s in l:
			if got.size() < n and got.all(func(q): return (q[0] as Vector2).distance_to(s[0]) > apart):
				got.append(s)
		return got
	var walls: Array = spots.call((m.get("fronts", []) as Array).map(func(p): return [p, null]), mini(MURALS, picks.after.murals.size()), 14.0 * T)
	for i in range(walls.size()):
		var p: Vector2 = walls[i][0]
		var b: Dictionary = picks.fit(picks.after.murals[i], p, MURAL)
		sc.props.append([b.name, p + Vector2(0, 4), 0.0, 1.0, 0, Vector2.ZERO, p.y + 4.0, 9.0])
		for k in range(m.ads.size()):
			var q: Vector2 = m.ads[k].p
			if absf(q.x - p.x) < 70.0 and absf(q.y - p.y) < 12.0:
				gone[k] = true
	var free := func(kind: String) -> Array: return range(m.ads.size()).filter(func(k): return not gone.has(k) and m.ads[k].kind == kind).map(func(k): return [m.ads[k].p, k])
	var frames: Array = spots.call((free.call("art") as Array).filter(func(s): return m.ads[s[1]].room.y > 60.0 and m.ads[s[1]].room.y < 120.0), picks.after.posters.size() * 3, 12.0 * T)
	for i in range(frames.size()):
		var a: Dictionary = m.ads[frames[i][1]]
		var b: Dictionary = picks.fit(picks.after.posters[i % picks.after.posters.size()], a.p, a.room)
		sc.props.append([b.name, a.p, 0.0, 1.0, 0, Vector2.ZERO, a.order, float(a.z)])
		gone[frames[i][1]] = true
	var seen := func(s) -> bool:            # nothing tall just before it
		return not sc.props.any(func(pr): return absf(pr[1].x - s[0].x) < 46.0 and pr[1].y > s[0].y + 2.0 and pr[1].y < s[0].y + 80.0)
	var stands: Array = free.call("easel")
	var clear: Array = stands.filter(seen)
	var easels: Array = spots.call(clear if clear.size() >= picks.after.dead.size() else stands, picks.after.dead.size(), 10.0 * T)
	for i in range(easels.size()):
		var p: Vector2 = easels[i][0]
		sc.props.append([picks.shrine(picks.after.dead[i]), p, 0.0, 1.0, 0, Vector2.ZERO, p.y, 0.0])
		sc.solids.append(Rect2(p - Vector2(25, 10), Vector2(50, 20)))
		gone[easels[i][1]] = true
	return gone

static func put(sc):
	var m: Dictionary = sc.map
	var g = sc.g
	if not m.has("ads") or g == null or g.get("S") == null or g.get("authority") == null:
		return
	var town: bool = m.has("keepers")
	var shops: Array = []
	for k in m.kiosks:
		if k.has("zone") and k.has("room") and str(k.get("kind", "")) == "sf_shop":
			var r: Rect2 = k.room
			var zi: int = Items.zone_index(str(k.zone))
			if zi >= 0:
				shops.append({"zone": str(k.zone), "name": str(Items.ZONES[zi].name), "p": Vector2(r.get_center().x, r.end.y)})
	var picks := Picks.new(g, int(sc.site.get("seed", 1)) ^ int(g.S.current), {"city": true, "outpost": not town, "shops": shops})
	for s in shops:
		if s.zone == "guns":
			s.name = str(picks.items.GunData.HOUSES[picks.items.house()].name)
	WallPaint.fronts = {}
	sc.giants = []
	for a in m.get("giants", []):
		sc.giants.append(picks.giant(a))
	var boards := 0
	for i in range(sc.props.size()):
		var pr: Array = sc.props[i]
		var nm := str(pr[0])
		var p: Vector2 = pr[1]
		if nm == "vx_city_billboard":
			boards += 1
			if boards != 2:
				_hoard(sc, picks, p, float(pr[6]) if pr.size() > 6 and pr[6] != null else p.y, float(pr[7]) if pr.size() > 7 else 0.0)
				continue
			pr = pr.duplicate()
			pr[0] = picks.frame("news", p, "news")
			sc.props[i] = pr
	sc.props = sc.props.filter(func(pr): return str(pr[0]) != "vx_city_billboard")
	var gone := _after(sc, m, picks)
	for i in range(m.ads.size()):
		var a: Dictionary = m.ads[i]
		if gone.has(i):
			continue
		if a.kind == "show":
			var h: String = picks.hologram(a.size, a.up, a.what == "ship")
			if h != "":
				sc.props.append([h, a.p, 0.0, 1.0, 0, Vector2.ZERO, a.order, a.z])
			continue
		if a.kind == "board":
			_hoard(sc, picks, a.p, a.order, a.z, a.what)
			continue
		if a.kind in ["tag", "ground"]:
			if a.get("host") != null:
				_paint_house(sc, picks, a.host)
				continue
			if a.kind == "ground":
				sc.props.append([WallPaint.floor_paint(picks.graf_cells(WallPaint.FRONT)), a.p, 0.0, 1.0, 0, Vector2.ZERO, a.order, 0.0])
				continue
			var b: Dictionary = picks.graf_wall(a.room)
			for q in WallPaint.wall(b.pic) if not b.is_empty() else []:
				sc.props.append([q.name, a.p + q.off, 0.0, 1.0, 0, Vector2.ZERO, a.order + q.over, float(a.z) + q.lift + (float(a.room.y) - float(b.tall)) * 0.35])
			continue
		if a.kind == "art":
			var b: Dictionary = picks.art(a.p, a.what, a.room)
			if not b.is_empty():
				var z: float = float(a.z) + (float(a.room.y) - float(b.tall)) * 0.5
				sc.props.append([b.name, a.p, 0.0, 1.0, 0, Vector2.ZERO, a.order, z])
			continue
		sc.props.append([picks.frame(a.kind, a.p, a.what), a.p, 0.0, 1.0, 0, Vector2.ZERO, a.order, a.z])
