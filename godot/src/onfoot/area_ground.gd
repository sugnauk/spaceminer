extends RefCounted
## The way on foot over open ground (planet sites and cities) for the maps:
## up and down the stairs, never over the side of a terrace, round houses and
## stalls. It asks the ground's own walking rule (surface_gen.gd _walk_step).
##
## The grid has two cells a tile each way: one for the tile's middle and one
## for the border to the next, which is shut where you can't step across. Only
## a window round both ends is laid, because a whole city would take 30 MB and
## the long way across one goes by train. area_path.gd keeps the last window.

const Gen := preload("res://src/planets/surface_gen.gd")
const T := 24.0
const CELL := 12.0
const ORIGIN := Vector2(6, 6)      # cell (0, 0) is round the middle of tile (0, 0)
const ROOM := 44                   # tiles of ground laid round the two ends
const BODY := Vector2(7.6, 4.8)    # half a body, as street_nav.gd
const AWAY := 1.5                  # how much dearer it is beside a wall or an edge

## The grid for the tiles in win: an AStarGrid2D on half tiles.
static func grid(m: Dictionary, solids: Array, win: Rect2i) -> AStarGrid2D:
	var W := int(Gen.W)
	var a := AStarGrid2D.new()
	a.region = Rect2i(win.position * 2, win.size * 2)
	a.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	a.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	a.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	a.update()
	a.fill_solid_region(a.region)
	var block: PackedByteArray = m.block
	var lv: PackedByteArray = m.lv
	var ramp: PackedByteArray = m.ramp
	var spans: Dictionary = m.get("span", {})
	var w := win.size.x
	var h := win.size.y
	# which borders are open: 1 to the east, 2 to the south
	var go := PackedByteArray()
	go.resize(w * h)
	for y in range(h):
		for x in range(w):
			var i := (y + win.position.y) * W + x + win.position.x
			if block[i] != 0:
				continue
			var v := 4
			var plain: bool = ramp[i] == 0 and spans.is_empty()
			if x + 1 < w and block[i + 1] == 0 and (plain and ramp[i + 1] == 0 and lv[i] == lv[i + 1] or Gen._walk_step(m, Vector2i(i % W, i / W), Vector2i(i % W + 1, i / W))):
				v |= 1
			if y + 1 < h and block[i + W] == 0 and (plain and ramp[i + W] == 0 and lv[i] == lv[i + W] or Gen._walk_step(m, Vector2i(i % W, i / W), Vector2i(i % W, i / W + 1))):
				v |= 2
			go[y * w + x] = v
	for y in range(h):
		for x in range(w):
			var j := y * w + x
			var v := go[j]
			if v == 0:
				continue
			var c := (win.position + Vector2i(x, y)) * 2
			a.set_point_solid(c, false)
			if v & 1:
				a.set_point_solid(c + Vector2i(1, 0), false)
			if v & 2:
				a.set_point_solid(c + Vector2i(0, 1), false)
			if v & 3 == 3 and go[j + 1] & 2 and go[j + w] & 1:
				a.set_point_solid(c + Vector2i(1, 1), false)
			if v & 3 != 3 or x == 0 or y == 0 or not go[j - 1] & 1 or not go[j - w] & 2:
				a.set_point_weight_scale(c, AWAY)
	var see := Rect2(Vector2(win.position) * T, Vector2(win.size) * T)
	for s: Rect2 in solids:
		if s.intersects(see):
			var r := Rect2(s.position - BODY, s.size + BODY * 2.0)
			var p := ((r.position - ORIGIN) / CELL - Vector2(0.5, 0.5)).ceil()
			var q := ((r.end - ORIGIN) / CELL - Vector2(0.5, 0.5)).floor()
			a.fill_solid_region(Rect2i(Vector2i(p), Vector2i(q - p) + Vector2i.ONE).intersection(a.region))
	return a

## The tiles to lay for a walk from p to q.
static func window(p: Vector2, q: Vector2, room := ROOM) -> Rect2i:
	var r := Rect2i(Gen.tile_of(p), Vector2i.ONE).merge(Rect2i(Gen.tile_of(q), Vector2i.ONE)).grow(room)
	return r.intersection(Rect2i(0, 0, int(Gen.W), int(Gen.H)))

## Every flight of stairs: [{r, up}], world units and the way it climbs.
static func stairs(m: Dictionary) -> Array:
	var W := int(Gen.W)
	var ramp: PackedByteArray = m.ramp
	var block: PackedByteArray = m.block
	var reached: PackedByteArray = m.get("reached", PackedByteArray())
	var done := {}
	var out: Array = []
	for i in range(ramp.size()):
		if ramp[i] == 0 or block[i] != 0 or done.has(i) or not reached.is_empty() and reached[i] == 0:
			continue
		var up: Vector2i = Gen._ramp_dir(ramp[i])
		var step := 1 if up.x == 0 else W          # along the flight's width
		var n := 0
		var j := i
		while j < ramp.size() and ramp[j] == ramp[i] and m.lv[j] == m.lv[i] and block[j] == 0 and (step == W or j / W == i / W):
			done[j] = true
			n += 1
			j += step
		out.append({"r": Rect2(Vector2(i % W, i / W) * T, (Vector2(n, 1) if step == 1 else Vector2(1, n)) * T), "up": Vector2(up)})
	return out
