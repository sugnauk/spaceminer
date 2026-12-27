extends RefCounted
## Slanted walls: the edge of a great station's deck runs in long straight sides,
## some of them at 45 degrees (station_outline.gd), not in steps. The pieces are
## leaning copies of the station's own walls, and the floor is cut along them
## (art/slant.gd), so every kit has them.
##
## deck_room.gd: cut() before anything is built, then raise(); wall_bays.gd
## changes the plain ones for pieces with something on them, hall_adverts.gd
## hangs things along them.
##
## A slant: {x, y (its cells' north-west tile), n, d (tiles wide and deep), back
## (or a front wall), slope (tiles south for each tile east), y0 (tiles: the wall's
## west end), z, props (its walls)}

const Grid := preload("res://src/stations/deck_grid.gd")
const Slant := preload("res://src/art/slant.gd")
const T := 24.0

## Fills a grid out to an outline: its corners in tiles, clockwise, each side
## level, upright or at 45 degrees (station_outline.gd). The slants, a tile each.
static func cut(gr, corners: Array) -> Array:
	var out: Array = []
	var line_ := PackedVector2Array(corners.map(func(c): return Vector2(c[0], c[1])))
	for i in range(corners.size()):
		var a := Vector2i(corners[i][0], corners[i][1])
		var way := Vector2i(corners[(i + 1) % corners.size()][0], corners[(i + 1) % corners.size()][1]) - a
		if way.x == 0 or way.y == 0:
			continue
		var by := way.sign()
		for k in range(absi(way.x)):
			var p := a + by * k
			var q := p + by
			var s := {"x": mini(p.x, q.x), "y": mini(p.y, q.y), "n": 1, "d": 1, "back": by.x > 0, "slope": float(by.x * by.y), "y0": float(p.y if p.x < q.x else q.y), "z": 0.0, "props": []}
			gr.slant[Vector2i(s.x, s.y)] = s
			out.append(s)
	# the new floor carries on from the nearest there is
	var next: Array = []
	for y in range(gr.h):
		for x in range(gr.w):
			if gr.at(x, y) == Grid.FLOOR and not gr.model(x, y).begins_with("channel"):
				next.append(Vector2i(x, y))
	while not next.is_empty():
		var now := next
		next = []
		for c: Vector2i in now:
			for d: Vector2i in Grid.DIRS:
				var n := c + d
				if gr.at(n.x, n.y) != Grid.VOID or n.x < 0 or n.y < 0 or n.x >= gr.w or n.y >= gr.h:
					continue
				if gr.slant.has(n) or Geometry2D.is_point_in_polygon(Vector2(n) + Vector2(0.5, 0.5), line_):
					gr.put(n.x, n.y, gr.za[c.y * gr.w + c.x], gr.model(c.x, c.y), gr.place(c.x, c.y))
					next.append(n)
	for s in out:
		s.z = gr.za[s.y * gr.w + s.x]
	return out

## Where the wall's line runs at x (both in tiles).
static func line(s: Dictionary, x: float) -> float:
	return float(s.y0) + float(s.slope) * (clampf(x, s.x, s.x + s.n) - s.x)

## The floor of a cell a slant runs across: the tile it would have, cut.
static func tile(gr, x: int, y: int, nm: String) -> String:
	var s = gr.slant.get(Vector2i(x, y))
	return nm if s == null else Slant.cut(nm, line(s, x) - y, line(s, x + 1.0) - y, 1 if s.back else -1)

## Is one of the cells round this one slanted? The hull's square rim stops there.
static func beside(gr, x: int, y: int) -> bool:
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if gr.slant.has(Vector2i(x + dx, y + dy)):
				return true
	return false

## Is a box (tiles) in the wall, or beyond it?
static func hits(s: Dictionary, box: Rect2) -> bool:
	if box.end.x <= s.x or box.position.x >= s.x + s.n:
		return false
	var a := line(s, box.position.x)
	var b := line(s, box.end.x)
	return box.position.y < maxf(a, b) if s.back else box.end.y > minf(a, b)

static func raise(room, f: int, list: Array):
	for s in list:
		for i in range(s.n):
			var x: int = s.x + i
			var y: int = s.y + s.d if s.back else s.y - 1          # the tile whose wall it was
			var m := Vector2(x + 0.5, line(s, x + 0.5))
			var p: Vector2 = room.at(f, m.x, m.y) + Vector2(0, -4.5 if s.back else 3.0)
			put(room, f, s, room.wall_model("back" if s.back else "front", x, y), p)

## A piece of wall, leaning, at p: all of it, or tile `part` of a wide one.
## People before it are drawn over a back wall and behind a front one, so it
## counts from that end.
static func put(room, f: int, s: Dictionary, nm: String, p: Vector2, part := -1):
	if nm == "":
		return
	var end := T * 0.5
	var cells := roundi(T / 0.75)                # wide pieces are finer.py's: half voxels
	nm = room.sk(nm, p)
	var pr := [Slant.lean(nm, s.slope) if part < 0 else Slant.lean(nm, s.slope, 1 + part * cells, cells), p, 0.0, room.HALL_SLOT, s.z, p.y + (-end if s.back else end)]
	s.props.append(pr)
	room.props[f].append(pr)

## Back walls that run on in one line, west to east: [[slant, ...], ...].
static func runs(list: Array) -> Array:
	var l: Array = list.filter(func(s): return s.back and absf(float(s.slope)) <= 1.0)
	l.sort_custom(func(a, b): return a.x < b.x)
	var out: Array = []
	for s in l:
		var on := false
		for r in out:
			var q: Dictionary = r.back()
			if q.x + q.n == s.x and q.slope == s.slope and q.z == s.z and is_equal_approx(line(q, s.x), s.y0):
				r.append(s)
				on = true
				break
		if not on:
			out.append([s])
	return out

## The shadow of the wall on the floor before it.
static func shade(ci: CanvasItem, room, f: int, list: Array, near: Rect2):
	for s in list:
		var a: Vector2 = room.at(f, s.x, s.y0)
		if not s.back or not near.has_point(a):
			continue
		a.y -= float(s.z) * room.vox.view_tan
		var b := a + Vector2(s.n, float(s.slope) * s.n) * T
		for k in range(3):
			var o := Vector2(0, 5.0 + k * 6.0)
			ci.draw_colored_polygon(PackedVector2Array([a, b, b + o, a + o]), Color(0, 0, 0, 0.09))
