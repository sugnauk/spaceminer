extends RefCounted
## Ground for the settlement and convoy contracts (field_jobs.gd). Two kinds
## of landing site that only exist while such a contract is on: surface.gd
## setup() swaps the wild site's kind for one of these, so the site itself is
## there unchanged afterwards. surface_gen.gd calls plan(), levels() and
## content() where it would do its own.
##
##   "settlement"  a walled village, lopsided, on a road that runs east to west,
##                 with a third road south and a hole in the wall to the north
##                 east. Facts in m.town:
##                   c, rx, ry   middle and half sizes (world units)
##                   gates       {w, e, s, n: where the wall is open}
##                   roads       {w, e, s: [points], from the far end to the gate}
##                   hall, door  the village hall and the way in
##                   homes, cart, tower, drop (where dropships set down)
##                   shuttles    three places to load, by your ship
##   "gorge"       a road along the foot of a cliff, rocks on its other side.
##                 Facts in m.gorge:
##                   road        [points] from west to east
##                   ridge       the ledge over the road, and what is on it
##                   narrows     {road, rocks (up on the ledge), at}
##                   ford        {road, at}: where water crosses it

const Gen := preload("res://src/planets/surface_gen.gd")
const T := 24.0
const KINDS := ["settlement", "gorge"]
const Big := preload("res://src/planets/big_gen.gd")      # "fortress", "fallen"
const SEG := 48.0                # length of a wall piece
const GATE := 58.0               # half the width of a gate
const BREACH := 66.0
const SOUTH := 999.0

static func _noise(m: Dictionary, f: float) -> FastNoiseLite:
	var nz := FastNoiseLite.new()
	nz.seed = int(m.seed_) ^ 0x3a1d
	nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	nz.frequency = f
	return nz

static func plan(m: Dictionary, site: Dictionary, rng: RandomNumberGenerator):
	m.seed_ = int(site.get("seed", 1))
	m.nat_pre = PackedByteArray()
	m.nat_pre.resize(Gen.W * Gen.H)
	if str(m.kind) in Big.KINDS:
		Big.plan(m, site, rng)
		return
	var cx := Gen.W / 2
	if str(m.kind) == "settlement":
		var c := Vector2(cx - 5 + rng.randi_range(-2, 2), 40.0) * T
		m.town = {"c": c, "rx": 25.0 * T, "ry": 14.0 * T}
		Gen._landing_patch(m, Rect2i(cx + 18, 63, 24, 22), 2)
	else:
		_plan_gorge(m, site, rng)

## How a road, a cliff foot and a ledge run from west to east, in tiles.
static func _plan_gorge(m: Dictionary, site: Dictionary, _rng: RandomNumberGenerator):
	var nz := _noise(m, 0.016)
	var y := PackedFloat32Array()
	y.resize(Gen.W)
	for x in range(Gen.W):
		y[x] = 41.0 + clampf(nz.get_noise_1d(float(x)) * 13.0, -6.5, 6.5)
	for _k in range(3):
		for x in range(1, Gen.W):
			y[x] = clampf(y[x], y[x - 1] - 0.45, y[x - 1] + 0.45)
	var at := {"ridge": 0.31, "narrows": 0.53, "ford": 0.75}
	m.gorge = {"y": y, "at": {}}
	for k in at:
		m.gorge.at[k] = int(float(at[k]) * Gen.W)
	# the escort's ship comes down at the end they set out from
	var x0: int = 12 if site.get("ride", false) else Gen.W / 2 - 14
	Gen._landing_patch(m, Rect2i(x0, 68, 24, 21), 1)

# ---------------------------------------------------------------- terraces

static func levels(m: Dictionary, _rng: RandomNumberGenerator):
	if str(m.kind) in Big.KINDS:
		Big.levels(m)
		return
	var nz := _noise(m, 0.03)
	var rows: Array = []
	for k in range(Gen.MAX_LV):
		var row := PackedFloat32Array()
		row.resize(Gen.W)
		for x in range(Gen.W):
			row[x] = _edge(m, k, x, nz.get_noise_2d(float(x), 40.0 * k))
		rows.append(row)
	for row in rows:
		for x in range(1, Gen.W):
			row[x] = clampf(row[x], row[x - 1] - 2.0, row[x - 1] + 2.0)
		for x in range(Gen.W - 2, -1, -1):
			row[x] = clampf(row[x], row[x + 1] - 2.0, row[x + 1] + 2.0)
	for k in range(1, Gen.MAX_LV):
		for x in range(Gen.W):
			rows[k][x] = maxf(rows[k][x], rows[k - 1][x] + 3.0)
	for y in range(Gen.H):
		for x in range(Gen.W):
			var l := 0
			for row in rows:
				if y + 0.5 < row[x]:
					l += 1
			m.lv[y * Gen.W + x] = l
	for st in m.stamps:
		var r: Rect2i = st.r
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				m.lv[Gen.idx(x, y)] = int(st.lv)

## Row where the ground steps down from level 5 - k to 4 - k.
static func _edge(m: Dictionary, k: int, x: int, n: float) -> float:
	if str(m.kind) == "settlement":
		match k:
			0:
				return 8.0
			1:
				return 12.5 + n * 2.5
			2:
				return 17.5 + n * 3.5
			3:                       # the low ground in the south west
				return 72.0 + n * 9.0 + maxf(0.0, x - (Gen.W / 2 - 34)) * 2.0
		return 86.0 + n * 8.0 + maxf(0.0, x - (Gen.W / 2 - 40)) * 2.0
	var c: float = m.gorge.y[x]
	var pinch := pinch_at(m, x)
	match k:
		0:
			return minf(8.0, c - 24.0)
		1:
			return c - 18.0 + n * 2.0      # the back of the ledge over the road
		2:                           # the ledge itself, two steps up from the road
			return c - 7.2 + pinch * 1.4 + n * 0.7
		3:
			return c - 4.2 + pinch * 1.4 + n * 0.7
	return Gen.H + 10.0

## 1 where the walls close in on the road, 0 everywhere else.
static func pinch_at(m: Dictionary, x: int) -> float:
	return clampf(1.0 - absf(x - int(m.gorge.at.narrows)) / 8.0, 0.0, 1.0)

# ---------------------------------------------------------------- what is on it

static func content(m: Dictionary, site: Dictionary, rng: RandomNumberGenerator):
	if str(m.kind) in Big.KINDS:
		Big.content(m, site, rng)
	elif str(m.kind) == "settlement":
		_town(m, site, rng)
	else:
		_gorge(m, site, rng)

static func _road(m: Dictionary, pts: Array, half := 1.6, s := 1):
	for i in range(pts.size() - 1):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		for k in range(ceili(a.distance_to(b) / 10.0) + 1):
			_disc(m, a.lerp(b, k * 10.0 / maxf(10.0, a.distance_to(b))) / T, half, s)

static func _disc(m: Dictionary, c: Vector2, r: float, s: int):
	for y in range(floori(c.y - r), ceili(c.y + r) + 1):
		for x in range(floori(c.x - r), ceili(c.x + r) + 1):
			if x >= 0 and y >= 0 and x < Gen.W and y < Gen.H and Vector2(x + 0.5, y + 0.5).distance_to(c) <= r:
				if m.surf[y * Gen.W + x] == Gen.SURF_GROUND:
					m.surf[y * Gen.W + x] = s

static func _rough(m: Dictionary, c: Vector2, r: Vector2, k: int):
	for y in range(floori(c.y - r.y), ceili(c.y + r.y) + 1):
		for x in range(floori(c.x - r.x), ceili(c.x + r.x) + 1):
			if x > 0 and y > Gen.RIDGE + 2 and x < Gen.W and y < Gen.H and ((Vector2(x + 0.5, y + 0.5) - c) / r).length_squared() <= 1.0:
				m.nat_pre[y * Gen.W + x] = k

## Can it stand here, clear of the roads and of what is up already?
static func _room(m: Dictionary, p: Vector2, size: Vector2, gap: float) -> bool:
	var box := Rect2(p - size * 0.5, size).grow(gap)
	for r in m.solids + m.covers:
		if (r as Rect2).intersects(box):
			return false
	for y in range(floori(box.position.y / T), floori(box.end.y / T) + 1):
		for x in range(floori(box.position.x / T), floori(box.end.x / T) + 1):
			if m.surf[Gen.idx(x, y)] == Gen.SURF_PATH or m.block[Gen.idx(x, y)] != 0:
				return false
	return true

# ---- the settlement

## The wall's line at an angle: an oval nobody measured.
static func rim(m: Dictionary, a: float, k := 1.0) -> Vector2:
	var tn: Dictionary = m.town
	var s := float(int(m.seed_) % 628) / 100.0
	var r := 1.0 + 0.075 * sin(2.0 * a + s) + 0.06 * sin(3.0 * a + s * 1.7) + 0.03 * sin(5.0 * a + s * 2.3)
	return tn.c + Vector2(cos(a) * float(tn.rx), sin(a) * float(tn.ry)) * r * k

static func _town(m: Dictionary, site: Dictionary, rng: RandomNumberGenerator):
	# the raiders got here first: nothing left but the people
	var burnt := "_burnt" if site.get("lost", false) else ""
	var tn: Dictionary = m.town
	var c: Vector2 = tn.c
	var ways := {"w": PI + rng.randf_range(-0.2, 0.15), "e": rng.randf_range(-0.15, 0.2), "s": PI * 0.5 + rng.randf_range(0.12, 0.42), "n": -PI * 0.5 + rng.randf_range(0.75, 1.0)}
	tn.gates = {}
	for k in ways:
		tn.gates[k] = rim(m, ways[k])
	tn.hall = c + Vector2(rng.randf_range(-40.0, 40.0), -2.6 * T)
	tn.door = tn.hall + Vector2(0, 66.0)
	var nz := _noise(m, 0.004)
	tn.roads = {}
	for k in ["w", "e", "s"]:
		var gate: Vector2 = tn.gates[k]
		var pts: Array = []
		if k == "s":
			var y := (Gen.H - 4.5) * T
			while y > gate.y + 40.0:
				pts.append(Vector2(gate.x + nz.get_noise_1d(y) * 150.0 * minf(1.0, (y - gate.y) / 300.0), y))
				y -= 60.0
		else:
			var x := 4.5 * T if k == "w" else (Gen.W - 4.5) * T
			while absf(x - gate.x) > 40.0:
				pts.append(Vector2(x, gate.y + nz.get_noise_1d(x + 900.0) * 210.0 * minf(1.0, absf(x - gate.x) / 360.0)))
				x = move_toward(x, gate.x, 60.0)
		pts.append(gate)
		tn.roads[k] = pts
		_road(m, pts)
		_road(m, [gate, gate.lerp(tn.door, 0.55) + Vector2(0, 26.0), tn.door + Vector2(0, 14.0)], 1.4)
	# the square before the hall, trodden bare
	for q in [Vector2(-60, 20), Vector2(30, 34), Vector2(90, 8)]:
		_disc(m, (tn.door + q) / T, rng.randf_range(2.6, 3.6), Gen.SURF_PATH)
	# from your ship to the south road
	var pad: Vector2 = m.pads[0].c
	var south: Vector2 = tn.gates.s
	_road(m, [pad + Vector2(-190.0, -40.0), Vector2(lerpf(pad.x, south.x, 0.6), pad.y - 150.0), south + Vector2(20.0, 90.0)], 1.1)
	Gen._prop(m, "vx_st_hall_c" + burnt, tn.hall, 0.0, 1.0, Vector2(196, 78))
	for e in [["w", -73.5], ["e", 73.5]]:                  # its wings: a sheet can only be so wide
		m.props.append(["vx_st_hall_%s%s" % [e[0], burnt], tn.hall + Vector2(float(e[1]), 0), 0.0, 1.0, 0, Vector2.ZERO])
	m.lamps.append(tn.door)
	_walls(m, ways, rng)
	_homes(m, rng, burnt)
	var by: Vector2 = tn.door + Vector2(-96.0, 40.0) if burnt == "" else pad + Vector2(-440.0, 70.0)
	tn.cart = _find(m, rng, by, Vector2(96, 30), 10.0, 170.0)
	m.solids.append(Rect2(tn.cart - Vector2(34, 36), Vector2(68, 22)))
	m.props.append(["vx_st_cart", tn.cart + Vector2(0, -25), 0.0, 1.0, 0, Vector2(68, 22)])
	_yard(m, rng)
	# a clear place north east of the wall, and three by your ship
	tn.drop = rim(m, ways.n, 1.0) + Vector2(110.0, -46.0)
	tn.shuttles = []
	for i in range(3):
		tn.shuttles.append(Vector2(pad.x - 330.0 - 128.0 * i, pad.y - 74.0 + 34.0 * (i % 2)))
	for i in range(3):
		m.lamps.append(tn.shuttles[i] + Vector2(0, 70.0))
	# rocks and wrecks by the roads, for whoever wants something to hide behind
	for k in tn.roads:
		var pts: Array = tn.roads[k]
		for i in range(1, pts.size() - 2, 2):
			var side := 1.0 if i % 4 == 1 else -1.0
			var off := Vector2(0, side * rng.randf_range(62.0, 104.0)) if k != "s" else Vector2(side * rng.randf_range(62.0, 110.0), 0)
			var p: Vector2 = pts[i] + off
			if (p.distance_to(tn.gates[k]) > 150.0) and _room(m, p, Vector2(40, 22), 8.0):
				Gen._prop(m, "vx_st_rock_%d" % (i % 3), p, rng.randf_range(-0.5, 0.5), 1.0, Vector2(38, 20), 0, true)
	m.rooms.append(Rect2i(Gen.tile_of(c) - Vector2i(20, 10), Vector2i(40, 20)))
	m.boss_p = tn.door
	m.bare = [Rect2i(Gen.tile_of(c - Vector2(tn.rx, tn.ry)) - Vector2i(3, 3), Vector2i(56, 36))]
	for q in tn.shuttles:
		m.bare.append(Rect2i(Gen.tile_of(q) - Vector2i(5, 5), Vector2i(11, 14)))

## Pieces end to end along the line, cut where a road goes through. The wall
## keeps people out (blocked tiles) and rounds are stopped by it only for
## somebody close behind it: cover, like a barricade.
static func _walls(m: Dictionary, ways: Dictionary, rng: RandomNumberGenerator):
	var tn: Dictionary = m.town
	var n := 720
	var a := float(ways.w) + 0.02
	var p := rim(m, a)
	var i := 0
	while i < n:
		# the next point a piece away along the line
		var b := a
		var q := p
		while q.distance_to(p) < SEG and i < n:
			i += 1
			b = a + 0.0
			a += TAU / n
			q = rim(m, a)
		if i >= n:
			break
		var mid := (p + q) * 0.5
		var open := false
		for k in tn.gates:
			open = open or (tn.gates[k] as Vector2).distance_to(mid) < (BREACH if k == "n" else GATE) + SEG * 0.4
		if not open:
			var ang := (q - p).angle()
			if absf(ang) > PI * 0.5:
				ang += PI
			var k := rng.randi() % 4
			m.props.append(["vx_st_wall_%d" % k, mid, ang, 1.0, 0, Vector2.ZERO])
			if i % 2 == 0:
				m.covers.append(Rect2(mid - Vector2(11, 7), Vector2(22, 14)))
			for s in range(13):
				var t := Gen.tile_of(p.lerp(q, s / 12.0))
				m.block[Gen.idx(t.x, t.y)] = 1
		p = q
	# posts either side of the openings, a light on each
	for k in tn.gates:
		var g: Vector2 = tn.gates[k]
		var w := BREACH if k == "n" else GATE
		var dir := Vector2.DOWN if k in ["w", "e"] else (Vector2.RIGHT if k == "s" else Vector2(0.8, 0.6))
		for s in [-1.0, 1.0]:
			var q2: Vector2 = g + dir * s * w
			if k == "n":
				Gen._prop(m, "vx_st_rubble", q2, rng.randf_range(-0.6, 0.6), 1.0, Vector2(34, 18), 0, true)
			else:
				Gen._prop(m, "vx_st_post", q2, 0.0, 1.0, Vector2(14, 12))
				m.lamps.append(q2)

const HOMES := ["vx_st_home_0", "vx_st_home_1", "vx_st_home_2"]
static func _homes(m: Dictionary, rng: RandomNumberGenerator, burnt: String):
	var tn: Dictionary = m.town
	tn.homes = []
	for i in range(8):
		var a := TAU * i / 8.0 + 0.35
		for k in range(60):
			var p := rim(m, a + rng.randf_range(-0.34, 0.34), rng.randf_range(0.5, 0.8))
			if _room(m, p, Vector2(104, 62), 15.0) and p.distance_to(tn.door) > 130.0:
				Gen._prop(m, HOMES[i % 3] + burnt, p, 0.0, 1.0, Vector2(98, 48))
				tn.homes.append(p)
				m.lamps.append(p + Vector2(0, 34))
				break

static func _find(m: Dictionary, rng: RandomNumberGenerator, near: Vector2, size: Vector2, gap: float, far: float) -> Vector2:
	for k in range(200):
		var p := near + Vector2.from_angle(rng.randf() * TAU) * far * sqrt(k / 200.0)
		var box := Rect2(p - size * 0.5, size).grow(gap)
		if not (m.solids + m.covers).any(func(r): return (r as Rect2).intersects(box)):
			return p
	return near

## What people leave about where they live.
static func _yard(m: Dictionary, rng: RandomNumberGenerator):
	var put := [["vx_st_turbine_0", Vector2(26, 22), 1], ["vx_st_tank", Vector2(56, 34), 1], ["vx_st_well", Vector2(34, 26), 1], ["vx_st_beds", Vector2(74, 40), 4], ["vx_st_line", Vector2(66, 10), 2],
		["vx_st_logs", Vector2(44, 18), 3], ["vx_int_clut_barrels", Vector2(22, 14), 3], ["vx_int_crates", Vector2(24, 16), 3], ["vx_int_clut_sacks", Vector2(22, 14), 2]]
	for e in put:
		for i in range(int(e[2])):
			for k in range(60):
				var p := rim(m, rng.randf() * TAU, rng.randf_range(0.3, 0.86))
				if _room(m, p, e[1], 13.0):
					if e[0] == "vx_st_turbine_0":     # it turns: settlement.gd draws it
						m.town.turbine = p
						m.solids.append(Rect2(p - Vector2(13, 11), e[1]))
						break
					Gen._prop(m, str(e[0]), p, 0.0, 1.0, e[1], 0, (e[1] as Vector2).y < 30.0)
					break

# ---- the gorge

static func at_x(m: Dictionary, x: float) -> Vector2:
	var y: PackedFloat32Array = m.gorge.y
	var i := clampi(floori(x / T - 0.5), 0, Gen.W - 2)
	return Vector2(x, (lerpf(y[i], y[i + 1], clampf(x / T - 0.5 - i, 0.0, 1.0)) + 0.5) * T)

static func _gorge(m: Dictionary, _site: Dictionary, rng: RandomNumberGenerator):
	var gg: Dictionary = m.gorge
	gg.road = []
	var x := 4.0 * T
	while x <= (Gen.W - 4.0) * T:
		gg.road.append(at_x(m, x))
		x += 36.0
	_road(m, gg.road, 2.3)
	var nx: float = (float(gg.at.narrows) + 0.5) * T
	var fx: float = (float(gg.at.ford) + 0.5) * T
	var rx: float = (float(gg.at.ridge) + 0.5) * T
	gg.narrows = {"road": at_x(m, nx), "rocks": at_x(m, nx) + Vector2(0, -5.6 * T)}
	gg.ford = {"road": at_x(m, fx)}
	gg.ridge = {"road": at_x(m, rx), "spot": at_x(m, rx) + Vector2(0, -6.6 * T)}
	# the water: down from the cliff's foot, over the road and away south
	var run: Array = []
	var nz := _noise(m, 0.05)
	for y in range(int(gg.y[gg.at.ford]) - 3, Gen.H - 2):
		var sx: int = int(gg.at.ford) + int(nz.get_noise_1d(float(y)) * 7.0 * clampf(absf(y - gg.y[gg.at.ford]) / 9.0, 0.0, 1.0))
		run.append(Vector2i(sx, y))
	for q: Vector2i in run:
		var wide := nz.get_noise_1d(q.y + 300.0) * 2.4          # its banks draw in and open out
		for d in range(-2 - int(wide > 0.45), 3 + int(wide < -0.35)):
			if m.lv[Gen.idx(q.x + d, q.y)] == 1 and m.lv[Gen.idx(q.x + d, q.y - 1)] == 1 and not _padded(m, Vector2i(q.x + d, q.y)):
				m.nat_pre[Gen.idx(q.x + d, q.y)] = Gen.NAT_GULLY
				if m.surf[Gen.idx(q.x + d, q.y)] == Gen.SURF_PATH:
					m.surf[Gen.idx(q.x + d, q.y)] = Gen.SURF_GROUND
	gg.water = run
	# the other wall: outcrops along the south side, with gaps to come through
	x = 6.0
	while x < Gen.W - 6:
		var c: float = gg.y[int(x)]
		var pinch := pinch_at(m, int(x))
		var gap := absf(x - gg.at.ford) < 5.0 or rng.randf() < 0.24 and pinch < 0.3
		if not gap:
			var r := Vector2(rng.randf_range(2.6, 4.6), rng.randf_range(1.7, 2.6))
			var off := 8.4 - pinch * 3.0 + rng.randf_range(0.0, 2.2) * (1.0 - pinch)
			var q := Vector2(x, c + off + r.y * 0.4)
			if not _padded(m, Vector2i(q), 5):
				_rough(m, q, r + Vector2(1.2, 1.0), Gen.NAT_SHELF)
				_rough(m, q, r, Gen.NAT_ROCK)
				if r.x > 3.2:
					_rough(m, q, r * 0.55, Gen.NAT_CRAG)
		x += rng.randf_range(5.0, 8.5)
	# boulders by the road: theirs or yours
	for i in range(16):
		var p := at_x(m, rng.randf_range(8.0, Gen.W - 8.0) * T) + Vector2(0, rng.randf_range(78.0, 128.0) if i % 3 else -78.0)
		if absf(p.x - fx) > 90.0 and m.nat_pre[Gen.idx(int(p.x / T), int(p.y / T))] == 0 and _room(m, p, Vector2(38, 20), 12.0):
			Gen._prop(m, "vx_st_rock_%d" % (i % 3), p, rng.randf_range(-0.5, 0.5), 1.0, Vector2(38, 20), 0, true)
	# a low wall of rocks along the edge of the ledge: a place to shoot from
	for i in range(9):
		var lx: float = rx + (i - 4) * 62.0 + rng.randf_range(-12.0, 12.0)
		var p := at_x(m, lx) + Vector2(0, -5.2 * T)
		if m.lv[Gen.idx(int(p.x / T), int(p.y / T))] >= 2:
			Gen._prop(m, "vx_st_rock_%d" % (i % 3), p, rng.randf_range(-0.3, 0.3), 1.0, Vector2(38, 20), 0, true)
	for s in [-1.0, 1.0]:
		m.lamps.append(gg.narrows.road + Vector2(s * 120.0, 60.0))
	m.rooms.append(Rect2i(Gen.tile_of(gg.narrows.road) - Vector2i(12, 4), Vector2i(24, 8)))
	m.boss_p = gg.narrows.road
	# nothing tall between the ledge and the road, or on the road's near side
	m.bare = []
	for i in range(0, gg.road.size(), 3):
		var at := Gen.tile_of(gg.road[i])
		m.bare.append(Rect2i(at.x - 3, at.y - 9, 6, 14))

static func _padded(m: Dictionary, t: Vector2i, by := 3) -> bool:
	for st in m.stamps:
		if (st.r as Rect2i).grow(by).has_point(t):
			return true
	return false
