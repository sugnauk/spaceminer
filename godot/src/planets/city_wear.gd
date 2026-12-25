extends RefCounted
## Wear and mess in the capital cities, by how well off a street is. wealth()
## says that for any tile, from the district, how high up its terraces, and the
## kind of city. What follows from it:
##
##  * poor (under POOR): litter in spills, bags, skips and dead machines at the
##    walls, split pipes that drip into puddles, washing over the alleys, meat
##    on an oil drum, rats and stray dogs;
##  * in between: a few cups and papers, a wok on the flame, a cat or two;
##  * rich (over RICH): a flyer and some blossom, lit bins, a coffee bar, and
##    little machines that sweep up after everybody.
##
## city() works out where, last in the map's making (city_form.gd) and from a
## seed of its own, so nothing else in the city moves. It only takes what is
## left over: a wall where nothing hangs. The fronts of the houses belong to
## the adverts and murals (city_adverts.gd). draw() is what moves and isn't a
## prop: the sweepers. The strays are wildlife.gd's (m.strays), the steam
## city_depth.gd's (m.steam). Models: art/voxel/pipeline/wear.py (vx_we_*).

const Gen := preload("res://src/planets/surface_gen.gd")
const Adverts := preload("res://src/planets/city_adverts.gd")
const Folk := preload("res://src/onfoot/folk.gd")
const Wonders := preload("res://src/art/wonders.gd")
const T := 24.0
const POOR := 0.36
const RICH := 0.68
const SURF_RIVER := 7
const FLOOR := -6400.0           # over paint on the ground, under everything else
const LINE := 102.0              # width of a line of washing as modelled (vx_we_wash_*)
## How a kind of housing (city_form.gd FORMS look) changes what a street is worth.
const LOOK := {"rust": -0.12, "hive": -0.1, "sand": -0.05, "glass": 0.12}
## Terraces of the market canyon, riverside up.
const CANYON := [0.22, 0.32, 0.46, 0.55, 0.62, 0.74]

var sc
var sweepers: Array = []         # {a, b, p, to, turn}
var was := 0.0

# ------------------------------------------------------------------- where

## How well off the street is at a tile of a whole city, 0 to 1.
static func wealth(m: Dictionary, t: Vector2i) -> float:
	if m.has("plan"):                    # a city with streets of its own says so itself
		return clampf(load("res://src/planets/city_form.gd").kit(str(m.plan)).wealth(m, t) + float(m.get("worth", 0.0)), 0.0, 1.0)
	var w := 0.12                    # between the districts: alleys, ring roads, the south street
	if t.y < 17:
		w = 0.6                      # the boulevard along the train
	else:
		for a in m.areas:
			var r: Rect2i = a.r
			if not r.has_point(t):
				continue
			match str(a.d):
				"show":
					w = 0.92 if t.y < 84 else 0.4
				"port":
					w = 0.6 if t.y < 46 else 0.25
				"market":
					w = CANYON[clampi(int(m.lv[t.y * int(m.w) + t.x]), 0, 5)]
	return clampf(w + float(m.get("worth", 0.0)), 0.0, 1.0)

## For the ground itself (terrain.gd): how much cleaner than most each corner
## of a chunk of tiles is. The market's upper terraces are laid clean already.
static func tidy(m: Dictionary, r: Rect2i) -> Vector4:
	var out := Vector4()
	for i in range(4):
		var w := wealth(m, Vector2i(clampi(r.position.x + r.size.x * (i % 2), 0, int(m.w) - 1), clampi(r.position.y + r.size.y * (i / 2), 0, int(m.h) - 1)))
		out[i] = (w - 0.5) * (0.6 if w > 0.5 else 0.16)
	return out

static func city(m: Dictionary, form: Dictionary, street: PackedByteArray, W: int, site: Dictionary):
	var rng := RandomNumberGenerator.new()
	rng.seed = int(site.get("seed", 1)) ^ 0x3ea2
	m.worth = float(LOOK.get(str(form.look), 0.0))
	m.steam = m.get("steam", [])       # the hot springs' (city_wonders.gd)
	m.strays = []
	m.sweepers = []
	var full := _taken(m, W)
	_washing(m, street, W, rng)
	_walls(m, full, W, rng)
	_food(m, full, W, rng)
	_corners(m, full, street, W, rng)
	_kept(m, full, W, rng)
	_litter(m, full, W, rng)
	_sweep(m, full, W, rng)

## What a city keeps clear (city_gen.gd), but the show floor, whose hulls are
## solid and have room between them, and the lanes only where the port is.
static func keep_clear(m: Dictionary) -> Array:
	var part := m.duplicate()
	part.erase("showroom")
	part.erase("lanes")
	var out: Array = load("res://src/planets/city_gen.gd").keep_clear(part)
	for a in m.areas:
		if str(a.d) == "port":
			for y in m.get("lanes", []):
				out.append(Rect2(a.r.position.x * T, float(y) - 40.0, a.r.size.x * T, 80.0))
	return out

## 1 for every tile that isn't free, level paving.
static func _taken(m: Dictionary, W: int) -> PackedByteArray:
	var H: int = m.h
	var out: PackedByteArray = (m.block as PackedByteArray).duplicate()
	var ramp: PackedByteArray = m.ramp
	var surf: PackedByteArray = m.surf
	for i in range(out.size()):
		if ramp[i] != 0 or surf[i] == Gen.SURF_CHANNEL:
			out[i] = 1
	for r in m.solids + keep_clear(m) + (m.stops as Dictionary).values().map(func(p): return Rect2(p - Vector2(7, 5) * T, Vector2(14, 8) * T)):
		_take(out, W, H, r)
	for k in m.kiosks:
		if k.has("room") and str(k.kind) != "sf_showroom":
			_take(out, W, H, (k.room as Rect2).grow(T * 0.5))
	for a in m.get("wonders", []):         # room round a great piece, not only what of it is solid
		var room: Vector2 = Wonders.KINDS[a.kind].room
		_take(out, W, H, Rect2(a.p - room * 0.5, room))
	for a in m.ads:
		if a.kind == "ground":
			_take(out, W, H, Rect2(a.p - Vector2(50, 26), Vector2(100, 52)))
		elif a.kind == "easel":              # room to read it, or to stand at a shrine
			_take(out, W, H, Rect2(a.p - Vector2(30, 10), Vector2(60, 56)))
	return out

static func _take(out: PackedByteArray, W: int, H: int, r: Rect2):
	for y in range(maxi(0, floori(r.position.y / T)), mini(H, ceili(r.end.y / T))):
		for x in range(maxi(0, floori(r.position.x / T)), mini(W, ceili(r.end.x / T))):
			out[y * W + x] = 1

## Are all the tiles of r free and at one height?
static func _free(m: Dictionary, full: PackedByteArray, W: int, r: Rect2i) -> bool:
	if r.position.x < 2 or r.position.y < 2 or r.end.x > W - 2 or r.end.y > int(m.h) - 2:
		return false
	var l: int = m.lv[r.position.y * W + r.position.x]
	for y in range(r.position.y, r.end.y):
		for i in range(y * W + r.position.x, y * W + r.end.x):
			if full[i] != 0 or int(m.lv[i]) != l:
				return false
	return true

static func _prop(m: Dictionary, nm: String, p: Vector2, solid := Vector2.ZERO, order = null, z := 0.0, sc := 1.0):
	Gen._prop(m, nm, p, 0.0, sc, solid)
	if order != null or z != 0.0:
		m.props[-1].append(order if order != null else p.y)
		m.props[-1].append(z)

static func _stand(m: Dictionary, full: PackedByteArray, W: int, nm: String, p: Vector2, solid: Vector2):
	_prop(m, nm, p, solid)
	_take(full, W, m.h, Rect2(p - solid * 0.5, solid))

static func _any(l: Array, rng: RandomNumberGenerator):
	return l[rng.randi() % l.size()]

## Washing from house to house, wherever two stand an alley apart.
static func _washing(m: Dictionary, street: PackedByteArray, W: int, rng: RandomNumberGenerator):
	var rows := {}                   # row -> the houses' sides there: [left, right]
	for r: Rect2i in m.houses:
		for y in range(r.position.y, r.end.y):
			rows.get_or_add(y, []).append(Vector2i(r.position.x, r.end.x))
	var last := {}
	for y in range(20, int(m.h) - 6):
		var l: Array = rows.get(y, [])
		l.sort()
		for i in range(l.size() - 1):
			var x0: int = l[i].y
			var x1: int = l[i + 1].x
			if x1 - x0 < 4 or x1 - x0 > 6 or street[y * W + (x0 + x1) / 2] == 0 or int(m.ramp[y * W + (x0 + x1) / 2]) != 0:
				continue
			var key := x0 / 4
			if y - int(last.get(key, -99)) < 5 or wealth(m, Vector2i(x0 + 2, y)) > POOR or rng.randf() < 0.35:
				continue
			last[key] = y
			var p := Vector2(float(x0 + x1) * 0.5, float(y) + 0.5) * T
			_prop(m, _any(["vx_we_wash_a", "vx_we_wash_b"], rng), p, Vector2.ZERO, p.y + 30.0, 40.0 + rng.randf() * 6.0, (x1 - x0 + 0.5) * T / LINE)

## The pipes already on the terrace walls go bad, and what is left of the
## walls gets a broken downpipe or washing on a pole. Never over an advert.
static func _walls(m: Dictionary, full: PackedByteArray, W: int, rng: RandomNumberGenerator):
	for pr in m.props.duplicate():
		if str(pr[0]) != "vx_city_pipes_wall":
			continue
		var w := wealth(m, Gen.tile_of(pr[1]))
		if w < RICH and rng.randf() > w:
			if rng.randf() < 0.65:
				pr[0] = "vx_we_leak"
				_drips(m, full, W, pr[1], rng)
			else:
				pr[0] = "vx_we_vent"
				m.steam.append([pr[1] + Vector2(6, 3), 30.0, 0.9])
	var hung := {}
	for a in m.ads:
		if a.kind in ["art", "tag", "poster"]:
			var half: float = a.room.x * 0.5 if a.has("room") else 15.0
			for y in [int(a.p.y / T), int(a.p.y / T) - 1]:
				hung.get_or_add(y, []).append(Vector2(a.p.x - half, a.p.x + half))
	for run in Adverts.wall_runs(m):
		var used: Array = run.used + hung.get(run.y, [])
		var x: float = run.x0
		while x + 20.0 < run.x1:
			var w := wealth(m, Vector2i(int(x / T), run.y))
			var free := func(wide: float) -> bool: return x + wide < run.x1 and not used.any(func(u): return u.x < x + wide and u.y > x)
			if w > RICH or not free.call(20.0) or rng.randf() < w:
				x += 12.0
				continue
			if run.drop >= 2 and free.call(62.0):
				var p := Vector2(x + 31.0, float(run.y) * T + 9.0)
				_prop(m, _any(["vx_we_rail_a", "vx_we_rail_b"], rng), p, Vector2.ZERO, p.y + 4.0, 36.0 * run.drop - 34.0)
				x += 62.0
			else:
				var p := Vector2(x + 10.0, float(run.y) * T + 3.0)
				_prop(m, "vx_we_spout", p)
				_drips(m, full, W, p, rng)
				x += 20.0
			x += rng.randf_range(150.0, 420.0)

## The drops from a split pipe, what they have made on the ground, and
## perhaps somebody's bucket.
static func _drips(m: Dictionary, full: PackedByteArray, W: int, p: Vector2, rng: RandomNumberGenerator):
	_prop(m, "vx_we_drip", p + Vector2(0, 5), Vector2.ZERO, p.y + 6.0)
	_prop(m, "vx_we_puddle" if int(p.x) % 3 > 0 else "vx_we_puddle_v2", p + Vector2(0, 17), Vector2.ZERO, FLOOR)
	var foot := Gen.tile_of(p)
	if rng.randf() < 0.35 and full[foot.y * W + foot.x] == 0:
		_prop(m, "vx_we_pail", p + Vector2(0, 12))

## Something cooking in every kind of street, and somebody behind it.
static func _food(m: Dictionary, full: PackedByteArray, W: int, rng: RandomNumberGenerator):
	var done: Array = []
	var gap := float(m.get("food_gap", 20.0))
	for k in range(2600):
		var t := Vector2i(rng.randi_range(6, W - 10), rng.randi_range(13, int(m.h) - 8))
		if full[t.y * W + t.x] != 0 or done.any(func(q): return Vector2(q - t).length() < gap) or not _free(m, full, W, Rect2i(t - Vector2i(1, 1), Vector2i(5, 4))):
			continue
		done.append(t)
		var p := (Vector2(t) + Vector2(1.5, 1.0)) * T
		var w := wealth(m, t)
		if w < POOR:
			_stand(m, full, W, "vx_we_drum", p, Vector2(66, 26))
			m.steam.append([p + Vector2(-9, -2), 24.0, 1.5, Color(0.6, 0.57, 0.58)])
			m.strays.append(["dog", _any(["", "_v2"], rng), p + Vector2(20, 40)])
		elif w < RICH:
			_stand(m, full, W, "vx_we_wok", p, Vector2(64, 22))
			m.steam.append([p + Vector2(-18, 0), 28.0, 1.3])
			m.steam.append([p + Vector2(10, -1), 40.0, 0.9])
		else:
			_stand(m, full, W, "vx_we_bar", p, Vector2(68, 20))
			m.steam.append([p + Vector2(-18, 0), 30.0, 0.5])
			for q in [Vector2(-84, 20), Vector2(84, 24), Vector2(-34, 66), Vector2(40, 70)]:
				if _free(m, full, W, Rect2i(Gen.tile_of(p + q - Vector2(24, 6)), Vector2i(3, 3))):
					_stand(m, full, W, "vx_we_table", p + q, Vector2(44, 16))
		m.lamps.append(p + Vector2(0, 14))
		m.keepers.append({"p": p + Vector2(-6, -21), "folk": Folk.make("chef" if w < RICH else "barkeep", int(p.x + p.y))})

## Rubbish at the foot of a wall, a house or a street's edge; bins where the
## street is kept.
static func _corners(m: Dictionary, full: PackedByteArray, street: PackedByteArray, W: int, rng: RandomNumberGenerator):
	var last := {}
	for y in range(13, int(m.h) - 5):
		for x in range(4, W - 6):
			var i := y * W + x
			if full[i] != 0:
				continue
			var side := 0                # an alley's side: 1 a house to the west, -1 to the east
			if m.block[i - W] == 0 and int(m.lv[i - W]) == int(m.lv[i]):
				side = 1 if m.block[i - 1] == 1 else (-1 if m.block[i + 3] == 1 else 0)
				if side == 0 or street[i] == 0:
					continue             # not at the foot of anything
			var w := wealth(m, Vector2i(x, y))
			var gap: int = (7 if w < POOR else (16 if w < RICH else 20)) * (2 if m.has("calm") and w > 0.2 else 1)      # not in the back alleys
			var key := Vector2i(x / gap, y / 4)
			# and room to walk past it, or two of them would shut an alley
			var past := Rect2i(x, y, 3, 4) if side == 0 else Rect2i(x if side == 1 else x - 2, y, 5, 2)
			if last.has(key) or rng.randf() > 0.3 or not _free(m, full, W, past):
				continue
			last[key] = true
			var p := Vector2((float(x) + 1.5) * T - side * 10.0, float(y) * T + 15.0)
			if w >= RICH:
				_stand(m, full, W, "vx_we_bin", p, Vector2(33, 10))
			elif w >= POOR:
				_stand(m, full, W, "vx_we_bags_v2" if rng.randf() < 0.4 else "vx_we_bin", p, Vector2(44, 16))
			else:
				var k := rng.randf()
				if k < 0.13:
					_stand(m, full, W, "vx_we_skip", p + Vector2(0, 5), Vector2(64, 28))
				elif k < 0.32:
					_stand(m, full, W, "vx_we_scrap", p, Vector2(50, 18))
				elif k < 0.48 and street[i] == 1:
					_stand(m, full, W, "vx_we_rack", p + Vector2(0, 2), Vector2(44, 16))
				else:
					_stand(m, full, W, _any(["vx_we_bags", "vx_we_bags_v2"], rng), p, Vector2(46, 18))
				if rng.randf() < 0.5:
					m.strays.append(["rat", "", p + Vector2(0, 24)])
			if w < RICH and rng.randf() < 0.12:
				m.strays.append(["cat", _any(["", "_v2"], rng), p + Vector2(0, 30)])

## Out on the open paving of a rich district: trees in tubs, two and two, and
## bins.
static func _kept(m: Dictionary, full: PackedByteArray, W: int, rng: RandomNumberGenerator):
	var done: Array = []
	for k in range(4000):
		var t := Vector2i(rng.randi_range(4, W - 14), rng.randi_range(13, int(m.h) - 8))
		if full[t.y * W + t.x] != 0 or wealth(m, t) <= RICH or done.any(func(q): return absi(q.x - t.x) < (30 if m.has("calm") else 13) and absi(q.y - t.y) < (14 if m.has("calm") else 8)):
			continue
		if not _free(m, full, W, Rect2i(t, Vector2i(6, 3))):
			continue
		done.append(t)
		var p := (Vector2(t) + Vector2(1, 1.5)) * T
		_stand(m, full, W, "vx_we_tub", p, Vector2(22, 20))
		_stand(m, full, W, "vx_we_tub", p + Vector2(4, 0) * T, Vector2(22, 20))
		if done.size() % 2 == 0:
			_stand(m, full, W, "vx_we_bin", p + Vector2(2, -0.1) * T, Vector2(33, 10))

static func _litter(m: Dictionary, full: PackedByteArray, W: int, rng: RandomNumberGenerator):
	for y in range(13, int(m.h) - 5, 3):
		for x in range(4, W - 6, 4):
			var t := Vector2i(x, y) + Vector2i(rng.randi() % 3, rng.randi() % 2)
			var k := rng.randf()
			if full[t.y * W + t.x] != 0:
				continue
			var w := wealth(m, t)
			if m.has("calm") and w > 0.2:          # a city with a plan of its own is kept clearer (city_plan.gd)
				k *= 2.5
			if k > (0.62 - w * 0.7 if w < POOR else (0.16 if w < RICH else 0.07)) or not _flat(m, W, t):
				continue
			var nm: String = "vx_we_lit_rich" + _any(["", "_v2", "_v2"], rng)
			if w < POOR:
				nm = "vx_we_lit_poor" + _any(["", "_v2", "_v3", "_v4"], rng)
				if _dock(m, t):
					if k > 0.2:
						continue
					nm = "vx_we_lit_dock" + _any(["", "_v2"], rng)
			elif w < RICH:
				nm = "vx_we_lit_mid" + _any(["", "_v2"], rng)
			_prop(m, nm, (Vector2(t) + Vector2(1, 1)) * T, Vector2.ZERO, FLOOR + t.y)

## May something flat lie round this corner of four tiles?
static func _flat(m: Dictionary, W: int, t: Vector2i) -> bool:
	var l: int = m.lv[t.y * W + t.x]
	for q in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(0, 1), Vector2i.ONE]:
		var i: int = (t.y + q.y) * W + t.x + q.x
		if m.block[i] != 0 or int(m.surf[i]) == SURF_RIVER or m.ramp[i] != 0 or int(m.lv[i]) != l:
			return false
	return true

static func _dock(m: Dictionary, t: Vector2i) -> bool:
	return m.areas.any(func(a): return str(a.d) == "port" and (a.r as Rect2i).has_point(t) and t.y > 46)

## Beats for the sweepers: the longest clear stretches where the money is.
static func _sweep(m: Dictionary, full: PackedByteArray, W: int, rng: RandomNumberGenerator):
	var done: Array = []
	for y in range(14, int(m.h) - 6, 2):
		var x := 4
		while x < W - 4:
			var x1 := x
			while x1 < W - 4 and x1 - x < 26 and full[y * W + x1] == 0 and wealth(m, Vector2i(x1, y)) > RICH:
				x1 += 1
			if x1 - x >= 8 and not done.any(func(q): return absi(q.x - x) < 26 and absi(q.y - y) < 12):
				done.append(Vector2i(x, y))
				m.sweepers.append([(Vector2(x, y) + Vector2(1, 0.5)) * T, (Vector2(x1, y) + Vector2(-1, 0.5)) * T, rng.randf()])
				x1 += 24
			x = x1 + 1

# --------------------------------------------------------------- what moves

func _init(scene):
	sc = scene
	for s in sc.map.get("sweepers", []):
		sweepers.append({"a": s[0], "b": s[1], "p": (s[0] as Vector2).lerp(s[1], s[2]), "to": s[1], "turn": 0.0})

## It waits for whoever is in its way.
func draw(v):
	var dt := clampf(sc.t - was, 0.0, 0.1)
	was = sc.t
	for s in sweepers:
		if not sc.visible_at(s.p, 40.0):
			continue
		var d: Vector2 = s.to - s.p
		var ahead: Vector2 = s.p + d.normalized() * 22.0
		var held: bool = ahead.distance_to(sc.player.p) < 24.0 or sc.npcs.any(func(n): return ahead.distance_squared_to(n.p) < 400.0)
		if d.length() < 2.0:
			s.to = s.a if s.to == s.b else s.b
		elif not held:
			s.p += d.normalized() * 15.0 * dt
		s.turn = rotate_toward(s.turn, d.angle(), dt * 2.0)
		v.put("vx_we_sweeper_f1" if int(sc.t * 9.0) % 2 and not held else "vx_we_sweeper", s.p, s.turn, 0.9, Color(0, 0, 0, 1), sc.ground_lift(s.p), s.p.y)
