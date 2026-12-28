extends RefCounted
## Finding the way through a whole city on foot: over its terraces, up and
## down its stairs, round its stalls and into its alleys. Built once for a
## street job (street_jobs.gd) from the city's own walking rules
## (surface_gen.gd _walk_step), so a route found here is one a body can walk.
##
##   route(a, b, quiet)   the way as a few straight stretches ([] for none);
##                        quiet keeps clear of the crowds and the shops
##   length(a, b)         how far that is, in world units (INF for none)
##   ledges(path, ...)    places where a drop off a terrace cuts a route short
##   near(p), spot(...)   open tiles
##
## Tiles are ids y * W + x. Only tiles you can reach from the landing pad and
## stand on are in the graph.

const Gen := preload("res://src/planets/surface_gen.gd")
const T := 24.0
const CROWD := 5.0                 # how much longer a crowded tile counts on a quiet route
const LOOK := 26                   # tiles looked ahead for a straight stretch
const NEAR := 8                   # tiles off the route a drop may be
const BODY := Vector2(7.6, 4.8)    # half a body (surface.gd blocked), with a little room

var m: Dictionary                  # the map
var W := 0
var H := 0
var open := PackedByteArray()      # you can stand here
var shut := PackedByteArray()      # 1: no way east from here, 2: none south, 4: something stands in it
var things := {}                   # tile: [what stands in it, a body's width added]
var busy := PackedByteArray()      # crowds and shop fronts
var star := AStar2D.new()
var calm := AStar2D.new()          # the same with crowded tiles weighted
var put := {}                      # Rect2 put down since -> [tiles it shut, steps it cut]

func _init(map: Dictionary, solids: Array, zones: Array):
	m = map
	W = int(Gen.W)
	H = int(Gen.H)
	open = (m.reached as PackedByteArray).duplicate()
	for i in range(open.size()):
		if m.block[i]:
			open[i] = 0
	shut.resize(W * H)
	for s: Rect2 in solids:
		_solid(Rect2(s.position - BODY, s.size + BODY * 2.0))
	busy.resize(W * H)
	for z: Rect2 in zones:
		_mark(busy, z.grow(T), 1)
	_link()

## Every tile whose middle is in the rectangle.
func _mark(to: PackedByteArray, r: Rect2, v: int):
	var x0 := maxi(0, ceili(r.position.x / T - 0.5))
	var x1 := mini(W - 1, floori(r.end.x / T - 0.5))
	for y in range(maxi(0, ceili(r.position.y / T - 0.5)), mini(H - 1, floori(r.end.y / T - 0.5)) + 1):
		for x in range(x0, x1 + 1):
			to[y * W + x] = v

## A thing in the way: the tiles whose middle it covers, and the steps
## between tiles it lies across (a rail or a bench thinner than a tile).
func _solid(r: Rect2):
	_mark(open, r, 0)
	var a := r.position / T - Vector2(0.5, 0.5)
	var b := r.end / T - Vector2(0.5, 0.5)
	for y in range(maxi(0, floori(a.y)), mini(H - 1, floori(b.y)) + 1):
		for x in range(maxi(0, floori(a.x)), mini(W - 1, floori(b.x)) + 1):
			if y >= a.y:
				shut[y * W + x] |= 1
			if x >= a.x:
				shut[y * W + x] |= 2
	for y in range(maxi(0, floori(r.position.y / T)), mini(H - 1, floori(r.end.y / T)) + 1):
		for x in range(maxi(0, floori(r.position.x / T)), mini(W - 1, floori(r.end.x / T)) + 1):
			var i := y * W + x
			shut[i] |= 4
			if not things.has(i):
				things[i] = []
			things[i].append(r)

func _link():
	var n := 0
	for i in range(open.size()):
		n += open[i]
	star.reserve_space(n)
	calm.reserve_space(n)
	for i in range(open.size()):
		if open[i]:
			var p := Vector2(i % W, i / W)
			star.add_point(i, p)
			calm.add_point(i, p, CROWD if busy[i] else 1.0)
	var lv: PackedByteArray = m.lv
	var ramp: PackedByteArray = m.ramp
	for i in range(open.size()):
		if not open[i]:
			continue
		var x := i % W
		var y := i / W
		var flat: bool = ramp[i] == 0
		var e := false
		var s := false
		if x + 1 < W and open[i + 1] and not shut[i] & 1:
			e = lv[i] == lv[i + 1] and flat and ramp[i + 1] == 0 or Gen._walk_step(m, Vector2i(x, y), Vector2i(x + 1, y))
			if e:
				_join(i, i + 1)
		if y + 1 < H and open[i + W] and not shut[i] & 2:
			s = lv[i] == lv[i + W] and flat and ramp[i + W] == 0 or Gen._walk_step(m, Vector2i(x, y), Vector2i(x, y + 1))
			if s:
				_join(i, i + W)
		# corners only on level, open ground
		if e and s and flat and open[i + W + 1] and lv[i + W + 1] == lv[i] and lv[i + 1] == lv[i] and lv[i + W] == lv[i] \
				and ramp[i + 1] == 0 and ramp[i + W] == 0 and ramp[i + W + 1] == 0 and not shut[i + W] & 1 and not shut[i + 1] & 2:
			_join(i, i + W + 1)
			_join(i + 1, i + W)

func _join(a: int, b: int):
	star.connect_points(a, b)
	calm.connect_points(a, b)

## Something put down once the net is made (street_rows.gd, a stall pulled down
## behind a runner). check: not if it would shut the way past it, which it says
## by returning false. remove() takes it up again.
func add(r: Rect2, check := false) -> bool:
	var box := Rect2(r.position - BODY, r.size + BODY * 2.0)
	var x0 := maxi(1, floori(box.position.x / T) - 1)
	var x1 := mini(W - 2, floori(box.end.x / T) + 1)
	var y0 := maxi(1, floori(box.position.y / T) - 1)
	var y1 := mini(H - 2, floori(box.end.y / T) + 1)
	var off: Array = []
	var cut: Array = []
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var i := y * W + x
			if open[i] and box.has_point(at(i)):
				off.append(i)
				star.set_point_disabled(i)
				calm.set_point_disabled(i)
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var i := y * W + x
			if not open[i]:
				continue
			for j in [i + 1, i + W, i + W + 1, i + W - 1]:
				if open[j] and star.are_points_connected(i, j) and _between(box, at(i), at(j)):
					cut.append([i, j])
					star.disconnect_points(i, j)
					calm.disconnect_points(i, j)
	put[r] = [off, cut]
	for i in off:
		open[i] = 0
	for y in range(floori(box.position.y / T), floori(box.end.y / T) + 1):
		for x in range(floori(box.position.x / T), floori(box.end.x / T) + 1):
			var i := y * W + x
			if i < 0 or i >= shut.size():
				continue
			shut[i] |= 4
			if not things.has(i):
				things[i] = []
			things[i].append(box)
	if check:
		var c := r.get_center()
		var far := (r.size * 0.5 + Vector2(40, 40))
		var round := [near(c - Vector2(0, far.y), 1), near(c + Vector2(far.x, 0), 1), near(c + Vector2(0, far.y), 1), near(c - Vector2(far.x, 0), 1)].filter(func(q): return q >= 0)
		for k in range(1, round.size()):
			var n := star.get_id_path(round[0], round[k]).size()
			if n == 0 or n > 26:
				remove(r)
				return false
	return true

func remove(r: Rect2):
	if not put.has(r):
		return
	for i in put[r][0]:
		open[i] = 1
		star.set_point_disabled(i, false)
		calm.set_point_disabled(i, false)
	for q in put[r][1]:
		_join(q[0], q[1])
	put.erase(r)
	var box := Rect2(r.position - BODY, r.size + BODY * 2.0)
	for y in range(floori(box.position.y / T), floori(box.end.y / T) + 1):
		for x in range(floori(box.position.x / T), floori(box.end.x / T) + 1):
			if things.has(y * W + x):
				(things[y * W + x] as Array).erase(box)

static func _between(box: Rect2, a: Vector2, b: Vector2) -> bool:
	for k in [0.25, 0.5, 0.75]:
		if box.has_point(a.lerp(b, k)):
			return true
	return false

## Floor you can stand on, level, whatever has been put on it since.
func is_floor(p: Vector2) -> bool:
	var x := floori(p.x / T)
	var y := floori(p.y / T)
	return x >= 0 and y >= 0 and x < W and y < H and m.reached[y * W + x] == 1 and not m.block[y * W + x] and m.ramp[y * W + x] == 0

func is_open(p: Vector2) -> bool:
	var x := floori(p.x / T)
	var y := floori(p.y / T)
	return x >= 0 and y >= 0 and x < W and y < H and open[y * W + x] == 1

func level(p: Vector2) -> int:
	return int(m.lv[clampi(floori(p.y / T), 0, H - 1) * W + clampi(floori(p.x / T), 0, W - 1)])

func at(i: int) -> Vector2:
	return Vector2(i % W + 0.5, i / W + 0.5) * T

## The open tile next to a point, on its own level when there is one (-1).
func near(p: Vector2, r := 4) -> int:
	var q := p / T - Vector2(0.5, 0.5)
	var c := Vector2i(floori(p.x / T), floori(p.y / T))
	var l := level(p)
	var best := -1
	var bd := INF
	for y in range(maxi(0, c.y - r), mini(H, c.y + r + 1)):
		for x in range(maxi(0, c.x - r), mini(W, c.x + r + 1)):
			var i := y * W + x
			if not open[i]:
				continue
			var d := Vector2(x, y).distance_to(q) + (0.0 if int(m.lv[i]) == l else 6.0)
			if d < bd:
				bd = d
				best = i
	return best

func tiles(a: Vector2, b: Vector2, quiet := false) -> PackedInt64Array:
	var i := near(a)
	var j := near(b)
	if i < 0 or j < 0:
		return PackedInt64Array()
	return (calm if quiet else star).get_id_path(i, j)

## A chain with every there-and-back cut out of it.
static func unloop(ids: PackedInt64Array) -> PackedInt64Array:
	var out := PackedInt64Array()
	var seen := {}
	for i in ids:
		if seen.has(i):
			var keep: int = seen[i]
			for k in range(keep + 1, out.size()):
				seen.erase(out[k])
			out.resize(keep + 1)
			continue
		seen[i] = out.size()
		out.append(i)
	return out

func route(a: Vector2, b: Vector2, quiet := false) -> Array:
	return pull(tiles(a, b, quiet), a, b)

## A second way there that keeps away from the first where it can.
func other(a: Vector2, b: Vector2, way: Array) -> Array:
	var was := {}
	var here := a
	for p: Vector2 in way:
		for k in range(ceili(here.distance_to(p) / (4.0 * T)) + 1):
			var c := here.move_toward(p, k * 4.0 * T)
			if minf(c.distance_to(a), c.distance_to(b)) < 14.0 * T:
				continue                 # both ways share their two ends
			for y in range(-8, 9):
				for x in range(-8, 9):
					var i := (floori(c.y / T) + y) * W + floori(c.x / T) + x
					if not was.has(i) and calm.has_point(i):
						was[i] = calm.get_point_weight_scale(i)
						calm.set_point_weight_scale(i, was[i] + 1.5)
		here = p
	var out := route(a, b, true)
	for i in was:
		calm.set_point_weight_scale(i, was[i])
	return out

## A chain of tiles as straight stretches.
func pull(ids: PackedInt64Array, a: Vector2, b: Vector2) -> Array:
	var out: Array = []
	if ids.is_empty():
		return out
	var here := a
	var k := 0
	while k < ids.size():
		var n := k
		while n + 1 < ids.size() and n - k < LOOK and straight(here, at(ids[n + 1])):
			n += 1
		here = at(ids[n])
		out.append(here)
		k = n + 1
	if is_open(b) and straight(here, b):
		out[-1] = b if out.size() > 1 and straight(out[-2], b) or out.size() == 1 and straight(a, b) else out[-1]
		if out[-1] != b:
			out.append(b)
	return out

## Can you walk straight there? Level ground all the way, a body wide.
func straight(a: Vector2, b: Vector2) -> bool:
	var d := b - a
	var n := ceili(d.length() / 10.0)
	if n == 0:
		return true
	var side := d.normalized().orthogonal() * 7.0
	var l := -1
	for k in range(n + 1):
		var c := a + d * (float(k) / n)
		var at_ := floori(c.y / T) * W + floori(c.x / T)
		if at_ >= 0 and at_ < shut.size() and shut[at_] & 4:
			for r: Rect2 in things[at_]:
				if r.has_point(c):
					return false
		for q in [c, c + side, c - side]:
			var x := floori(q.x / T)
			var y := floori(q.y / T)
			if x < 0 or y < 0 or x >= W or y >= H:
				return false
			var i := y * W + x
			if not open[i] or m.ramp[i] != 0:
				return false
			if l < 0:
				l = int(m.lv[i])
			elif int(m.lv[i]) != l:
				return false
	return true

static func measure(path: Array, from: Vector2) -> float:
	var d := 0.0
	for p: Vector2 in path:
		d += from.distance_to(p)
		from = p
	return d

func length(a: Vector2, b: Vector2) -> float:
	var r := route(a, b)
	return INF if r.is_empty() else measure(r, a)

## A random open tile in a rectangle (world units), away from `avoid`.
## Tiles in the crowd's way only when `crowd` (Vector2.INF for none).
func spot(r: Rect2, rng: RandomNumberGenerator, crowd := true, avoid := Vector2.INF, gap := 0.0) -> Vector2:
	for _k in range(300):
		var p := r.position + Vector2(rng.randf() * r.size.x, rng.randf() * r.size.y)
		if not is_open(p):
			continue
		var i := floori(p.y / T) * W + floori(p.x / T)
		if m.ramp[i] != 0 or (busy[i] == 1) != crowd and _k < 200:
			continue
		if avoid != Vector2.INF and p.distance_to(avoid) < gap:
			continue
		return at(i)
	return Vector2.INF

## Drops that cut a chain of tiles short: from a tile next to a terrace's
## edge down to one the route only comes to `save` world units later. Each is
## {p (on the edge), q (where you land), save, i}. South edges only: they
## face you, so you can see what you are jumping onto.
func ledges(ids: PackedInt64Array, save := 260.0, most := 3) -> Array:
	# how soon the route lets you be on each tile beside it, and how late you
	# can still leave that tile and be on the route in time
	var first := {}
	var last := {}
	for k in range(ids.size()):
		var c: int = ids[k]
		if m.ramp[c] != 0:
			continue
		for dy in range(-NEAR, NEAR + 1):
			for dx in range(-NEAR, NEAR + 1):
				var i := c + dy * W + dx
				if i >= 0 and i < open.size() and open[i] and m.ramp[i] == 0 and m.lv[i] == m.lv[c]:
					var off := maxi(absi(dx), absi(dy))
					last[i] = maxi(int(last.get(i, -999)), k - off)
					first[i] = mini(int(first.get(i, 99999)), k + off)
	var all: Array = []
	for i: int in first:
		var l := int(m.lv[i])
		var rail := 0
		for dy in range(1, 5):
			var j := i + W * dy
			if j >= open.size() or int(m.lv[j]) > l:
				break
			if int(m.lv[j]) == l:
				rail += 1
				if open[j] or rail > 1:
					break                  # not the edge yet
				continue
			if not open[j] or m.ramp[j] != 0:
				continue
			if last.has(j):
				var gain := (int(last[j]) - int(first[i]) - dy) * T
				if gain >= save:
					all.append({"p": at(i), "q": at(j), "save": gain, "i": int(first[i])})
			break
	all.sort_custom(func(a, b): return float(a.save) > float(b.save))
	var out: Array = []
	for c in all:
		if out.size() >= most:
			break
		if out.all(func(o): return absi(int(o.i) - int(c.i)) * T > 200.0 and (o.p as Vector2).distance_to(c.p) > 160.0):
			out.append(c)
	out.sort_custom(func(a, b): return int(a.i) < int(b.i))
	return out
