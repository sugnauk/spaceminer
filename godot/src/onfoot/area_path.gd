extends RefCounted
## The way on foot across one floor of an area map: round the counters and
## houses, along the streets. Built from the plan's own raster (area_map.gd
## Raster leaves its codes on the image), once a floor. Open ground with
## terraces has a finer one, area_ground.gd.

const Ground := preload("res://src/onfoot/area_ground.gd")
const REACH := 9                # a goal inside a wall counts from this many cells away
const AWAY := 3.0               # how much dearer a step beside a wall is

static func _grid(f: Dictionary) -> AStarGrid2D:
	var img: Image = f.img
	if img.has_meta("grid"):
		return img.get_meta("grid")
	var w := img.get_width()
	var h := img.get_height()
	var codes: PackedByteArray = img.get_meta("codes", PackedByteArray())
	var a := AStarGrid2D.new()
	a.region = Rect2i(0, 0, w, h)
	a.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	a.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	a.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	a.update()
	if codes.size() == w * h:
		for i in range(codes.size()):
			var c := codes[i]
			if c == 0 or c == 3 or c >= 7:
				a.set_point_solid(Vector2i(i % w, i / w))
			elif (i % w > 0 and codes[i - 1] in [0, 3]) or (i % w < w - 1 and codes[i + 1] in [0, 3]) or (i >= w and codes[i - w] in [0, 3]) or (i + w < codes.size() and codes[i + w] in [0, 3]):
				a.set_point_weight_scale(Vector2i(i % w, i / w), AWAY)
	img.set_meta("grid", a)
	return a

static func _free(a: AStarGrid2D, q: Vector2i) -> Vector2i:
	for r in range(REACH + 1):
		var best := Vector2i(-1, -1)
		var bd := INF
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				if maxi(absi(x), absi(y)) != r:
					continue
				var p := q + Vector2i(x, y)
				var d := Vector2(x, y).length()
				if a.region.has_point(p) and not a.is_point_solid(p) and d < bd:
					bd = d
					best = p
		if best.x >= 0:
			return best
	return Vector2i(-1, -1)

## The last piece of open ground laid out: {m, win, a}. Only one is kept.
static var _ground := {}

static func forget():
	_ground = {}

static func _open_ground(f: Dictionary, p: Vector2, q: Vector2) -> PackedVector2Array:
	var need := Ground.window(p, q, 6)
	if not is_same(_ground.get("m"), f.ground) or not (_ground.win as Rect2i).encloses(need):
		_ground = {}
		var win := Ground.window(p, q)
		_ground = {"m": f.ground, "win": win, "a": Ground.grid(f.ground, f.solids, win)}
	return _find(_ground.a, p, q, Ground.ORIGIN, Ground.CELL)

## World points from p to q, or just the two when there is no way known.
static func way(f: Dictionary, p: Vector2, q: Vector2) -> PackedVector2Array:
	if f.has("ground"):
		return _open_ground(f, p, q)
	if not (f.img as Image).has_meta("codes"):
		return PackedVector2Array([p, q])
	return _find(_grid(f), p, q, (f.rect as Rect2).position, f.cell)

static func _find(a: AStarGrid2D, p: Vector2, q: Vector2, o: Vector2, cell: float) -> PackedVector2Array:
	var straight := PackedVector2Array([p, q])
	var s := _free(a, Vector2i(((p - o) / cell).floor()))
	var e := _free(a, Vector2i(((q - o) / cell).floor()))
	if s.x < 0 or e.x < 0:
		return straight
	var ids := a.get_id_path(s, e, true)      # a counter in the way: as near as you can walk
	if ids.size() < 2:
		return straight
	var raw := PackedVector2Array([p])
	for i in range(1, ids.size() - 1):
		raw.append(o + (Vector2(ids[i]) + Vector2(0.5, 0.5)) * cell)
	raw.append(q)
	return _taut(a, raw, o, cell)

## Pulls the string tight: leaves out every point you can walk straight past.
static func _taut(a: AStarGrid2D, pts: PackedVector2Array, o: Vector2, cell: float) -> PackedVector2Array:
	var out := PackedVector2Array([pts[0]])
	var i := 0
	while i < pts.size() - 1:
		var j := i + 1
		var hop := 32
		while hop > 0:
			while j + hop < pts.size() and _clear(a, (pts[i] - o) / cell, (pts[j + hop] - o) / cell):
				j += hop
			hop /= 2
		out.append(pts[j])
		i = j
	return out

static func _clear(a: AStarGrid2D, p: Vector2, q: Vector2) -> bool:
	var n := ceili(p.distance_to(q) * 1.5)
	for k in range(1, n):
		var c := Vector2i(p.lerp(q, float(k) / n).floor())
		if not a.region.has_point(c) or a.is_point_solid(c) or a.get_point_weight_scale(c) > 1.6:
			return false
	return true

static func length(pts: PackedVector2Array) -> float:
	var d := 0.0
	for i in range(pts.size() - 1):
		d += pts[i].distance_to(pts[i + 1])
	return d

## The flights of stairs (area_map.gd f.stairs) a walk goes over.
static func stairs(f: Dictionary, pts: PackedVector2Array) -> Array:
	var out: Array = []
	for st in f.get("stairs", []):
		var r: Rect2 = st.r
		for i in range(pts.size() - 1):
			var n := ceili(pts[i].distance_to(pts[i + 1]) / 8.0)
			if not r.grow(1.0).intersects(Rect2(pts[i], Vector2.ZERO).expand(pts[i + 1]).grow(0.5)):
				continue
			if range(n + 1).any(func(k): return r.has_point(pts[i].lerp(pts[i + 1], float(k) / maxi(n, 1)))):
				out.append(st)
				break
	return out
