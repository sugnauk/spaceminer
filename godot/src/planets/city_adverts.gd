extends RefCounted
## Adverts, campaign posters, news walls and graffiti in the capital cities and
## at outposts. Two steps:
##
##  * plan(): where they go, worked out once at the end of the map's making
##    (city_form.gd, surface_gen.gd) from a seed of its own, so nothing else in
##    the city moves. It fills m.ads with {kind (a frame of adverts.gd), what
##    (ad_picks.gd frame()), p, z, order} and adds the solids of what stands.
##  * put(): what they show, when the place is built round you (surface.gd):
##    the frames join its props. The old blank billboards and half the plain
##    neon signs become adverts here too.
##
## Paper and paint go on bare stretches of terrace wall and on house fronts;
## hoardings on roofs with nothing to walk on behind them. What is for sale (and
## who wants your vote) hangs as painted banners, kind "art" with the `room` it
## may fill; the voxel sheets are for prices, bills and notices. All of it is
## always up on something, never in your way: only news walls and a few easels
## with bills on them stand on the paving. Names are sprayed on the ground where it is widest.

const Gen := preload("res://src/planets/surface_gen.gd")
const Depth := preload("res://src/planets/city_depth.gd")
const Picks := preload("res://src/art/ad_picks.gd")
const Items := preload("res://src/stations/shop_items.gd")
const T := 24.0
const HALF := {"wall": 35.0, "banner": 19.0, "tag": 38.0, "poster": 15.0, "tv": 31.0}      # half their widths
const STEP := 36.0               # one level of terrace wall
const LOW := 102.0               # height of a low row of housing (vx_cb_low_*)
const FLOOR := -6500.0           # paint on the ground sorts under everything
const ROOFS := 2                 # one low roof in this many carries a hoarding, where one fits

# ------------------------------------------------------------------- where

static func city(m: Dictionary, form: Dictionary, ar: Array, street: PackedByteArray, W: int, site: Dictionary):
	var rng := RandomNumberGenerator.new()
	rng.seed = int(site.get("seed", 1)) ^ 0xad5
	m.ads = []
	var keep: Array = load("res://src/planets/city_gen.gd").keep_clear(m)
	_news(m, ar, keep)
	_walls(m, rng)
	_houses(m, ar, street, W, rng)
	for a in ar:
		var r: Rect2i = a.r
		_standing(m, Rect2(Vector2(r.position) * T, Vector2(r.size) * T), 8, keep, rng)
		_ground(m, Rect2(Vector2(r.position) * T, Vector2(r.size) * T), 5, keep, rng)
	_standing(m, Rect2(0, 12 * T, W * T, 5 * T), 4, keep, rng)
	_standing(m, Rect2(0, 129 * T, W * T, 6 * T), 4, keep, rng)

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
	_ground(m, r, 2, keep, rng)

static func _put(m: Dictionary, kind: String, what: String, p: Vector2, z := 0.0, order = null):
	m.ads.append({"kind": kind, "what": what, "p": p, "z": z, "order": order if order != null else p.y})

## Paint on a wall, in the `room` (wide, high) above z.
static func _tag(m: Dictionary, p: Vector2, z: float, room: Vector2):
	m.ads.append({"kind": "tag", "what": "tag", "p": p, "z": z, "order": p.y, "room": room})

## A painted banner somewhere in the `room` (wide, high) above z.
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
	for y in range(a.y - 1, b.y + 1):
		for x in range(a.x, b.x + 1):
			var i := Gen.idx(x, y)
			if int(m.lv[i]) != l or int(m.ramp[i]) != 0 or m.block[i] != 0:
				return false
	return true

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
		_stand(m, "easel", ["wanted", "vote", "notice"][done.size() % 3], p, size)

static func _ground(m: Dictionary, r: Rect2, n: int, keep: Array, rng: RandomNumberGenerator):
	for i in range(n * 12):
		var p := r.position + Vector2(rng.randf() * r.size.x, rng.randf() * r.size.y)
		if n > 0 and _fits(m, p, Vector2(110, 60), keep, 6.0):
			_put(m, "ground", "tag", p, 0.0, FLOOR + p.y)
			n -= 1

## Bare stretches along every terrace wall.
static func _walls(m: Dictionary, rng: RandomNumberGenerator):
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
			_run(m, rng, x * T + 4.0, x1 * T - 4.0, y, drop, rows.get(y, []))
			x = x1

static func _run(m: Dictionary, rng: RandomNumberGenerator, x0: float, x1: float, y: int, drop: int, used: Array):
	var at := x0 + rng.randf() * 30.0
	while at < x1 - 30.0:
		var k := rng.randf()
		var kind := "tag" if k < 0.42 else ("poster" if k < 0.7 else "art")
		var n := 1 if kind != "poster" else 1 + rng.randi() % 3
		var half: float = HALF[kind] if kind != "art" else ((30.0 if rng.randf() < 0.5 else 54.0) if drop >= 2 else 32.0)
		var w: float = half * 2.0 * n
		if at + w > x1:
			at += 40.0
			continue
		if used.any(func(u): return u.x < at + w and u.y > at):
			at += 24.0
			continue
		var foot := Vector2(at, float(y) * T + 2.0)
		for i in range(n):
			var p := foot + Vector2((i * 2 + 1) * half, 0)
			match kind:
				"tag": _tag(m, p, 1.0, Vector2(74, drop * STEP - 2.0))
				"poster": _put(m, "poster", "paper", p, 1.0 + rng.randf() * 1.0, p.y)
				_: _art(m, "vote" if rng.randf() < 0.25 else "any", p + Vector2(0, 2), 1.5, Vector2(half * 2.0 - 4.0, drop * STEP - 3.0))
		if kind == "poster" and rng.randf() < 0.3:          # and somebody has been at it with a can
			_tag(m, foot + Vector2(w * 0.5, 2.5), 0.5, Vector2(minf(w, 74.0), 34.0))
		at += w + rng.randf_range(14.0, 70.0)

## House fronts on a street, and hoardings on roofs.
static func _houses(m: Dictionary, ar: Array, street: PackedByteArray, W: int, rng: RandomNumberGenerator):
	var Form = load("res://src/planets/city_form.gd")
	var keep: Array = ar + (m.built as Array).map(func(b): return {"d": "mark", "r": b})
	var last := Vector2(-9999, -9999)
	for r: Rect2i in m.houses:
		var c := (Vector2(r.position) + Vector2(r.size) * 0.5) * T
		var front := c + Vector2(0, 47.0 if r.size.y == 4 else 34.0)
		var open := true
		for x in range(r.position.x, r.end.x):
			open = open and r.end.y < Gen.H and (street[r.end.y * W + x] == 1 or m.block[r.end.y * W + x] == 0)
		if open:
			var k := rng.randf()
			if k < 0.7:
				_art(m, "vote" if k < 0.1 else ("shop" if k < 0.3 else "any"), front + Vector2(rng.randf_range(-16, 16), 4), 10.0, Vector2(minf(r.size.x * T - 34.0, 118.0), LOW - 16.0))
			if k >= 0.7 and k < 0.88:
				_tag(m, front + Vector2(rng.randf_range(-16, 16), 2), 1.0, Vector2(104, 72))
			elif k >= 0.88:
				for i in range(2):
					_put(m, "poster", "paper", front + Vector2(-40.0 + 30.0 * i, 2), 2.0, front.y + 2.0)
		if r.size.y == 3 and Form._clear(keep, street, W, r.position.x, r.position.y) >= 6 and rng.randi() % ROOFS == 0 and c.distance_to(last) > 12.0 * T:
			last = c
			_put(m, "board", "any", c + Vector2(0, 8), LOW, c.y + 8.0)

# ----------------------------------------------------------- what they show

## The banner stretched over the face of a hoarding that stands at p.
static func _hoard(sc, picks, p: Vector2, order: float, z: float):
	var b: Dictionary = picks.art(p, "goods", Vector2(116, 70))
	if not b.is_empty():
		sc.props.append([b.name, p + Vector2(0, 10), 0.0, 1.0, 0, Vector2.ZERO, order + 0.3, z + 15.0 + (70.0 - float(b.tall)) * 0.5])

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
	var boards := 0
	for i in range(sc.props.size()):
		var pr: Array = sc.props[i]
		var to := ""
		var nm := str(pr[0])
		var p: Vector2 = pr[1]
		if nm == "vx_city_billboard":
			boards += 1
			if boards != 2:
				_hoard(sc, picks, p, float(pr[6]) if pr.size() > 6 and pr[6] != null else p.y, float(pr[7]) if pr.size() > 7 else 0.0)
			to = picks.frame("news", p, "news") if boards == 2 else "vx_ad_board"
		elif nm.begins_with("vx_cd_sign_") and pr.size() > 7 and (int(p.x) + int(p.y)) % 5 < 2:
			to = picks.frame("wall" if float(pr[7]) < 20.0 or int(p.x) % 2 == 0 else "banner", p)
		if to != "":
			pr = pr.duplicate()
			pr[0] = to
			sc.props[i] = pr
	for a in m.ads:
		if a.kind == "board":
			_hoard(sc, picks, a.p, a.order, a.z)
			sc.props.append(["vx_ad_board", a.p, 0.0, 1.0, 0, Vector2.ZERO, a.order, a.z])
			continue
		if a.kind in ["tag", "ground"]:
			var b: Dictionary = picks.graf(a.get("room", Vector2(110, 90)), "art" if a.kind == "tag" else "floor")
			if not b.is_empty():
				sc.props.append([b.name, a.p, 0.0, 1.0, 0, Vector2.ZERO, a.order, float(a.z) + (float(a.room.y) - float(b.tall)) * 0.35 if a.kind == "tag" else 0.0])
			continue
		if a.kind == "art":
			var b: Dictionary = picks.art(a.p, a.what, a.room)
			if not b.is_empty():
				var z: float = float(a.z) + (float(a.room.y) - float(b.tall)) * 0.5 + float(b.low)
				sc.props.append([b.name, a.p, 0.0, 1.0, 0, Vector2.ZERO, a.order, z])
				if b.has("plate"):
					sc.props.append([b.plate, a.p, 0.0, 1.0, 0, Vector2.ZERO, a.order, z - float(b.low)])
			continue
		sc.props.append([picks.frame(a.kind, a.p, a.what), a.p, 0.0, 1.0, 0, Vector2.ZERO, a.order, a.z])
