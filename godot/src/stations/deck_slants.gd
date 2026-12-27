extends RefCounted
## Slanted walls: where the edge of a round deck goes in steps of a tile or two, a
## wall runs straight from corner to corner instead. The corner it takes in
## becomes floor, cut along the wall. The pieces are leaning copies of the
## station's own walls (art/slant.gd), so every kit has them.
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
const CORNER := 6               # a step longer than this both ways is a real corner: it stays

## Finds the steps of a grid and fills them in. ok(x, y): this tile's wall may
## be moved.
static func cut(gr, ok: Callable) -> Array:
	var out: Array = []
	var was: PackedByteArray = gr.kind.duplicate()
	for back in [true, false]:
		var up := -1 if back else 1
		for y in range(gr.h):
			var x := 0
			while x < gr.w:
				if not _edge(gr, was, x, y, up):
					x += 1
					continue
				var n := 1
				while _edge(gr, was, x + n, y, up):
					n += 1
				var i: int = y * gr.w + x
				for way in [1, -1]:              # the deck goes on beyond its east or its west end
					var by: int = x + n if way > 0 else x - 1
					var r := 0
					while r < 40 and _floor(gr, was, by, y + up * (r + 1)) and absf(gr.za[(y + up * (r + 1)) * gr.w + by] - gr.za[i]) < 1.0:
						r += 1
					if r == 0 or (r > 1 and n > 1 and r + n > CORNER):
						continue
					var wide := 2 if r == 1 and (n == 2 or n > 3) else 1
					var deep := 2 if r in [2, 4] and n == 1 else 1
					var x0: int = by - wide if way > 0 else by + 1
					var y0: int = y - deep if back else y + 1
					if not _free(gr, was, x0, y0, wide, deep, by, y, up, ok):
						continue
					var slope: float = float(deep) / wide * up * way
					var s := {"x": x0, "y": y0, "n": wide, "d": deep, "back": back, "slope": slope, "y0": float(y0 + (deep if slope < 0.0 else 0)), "z": float(gr.za[i]), "props": []}
					for c in range(wide):
						for q in range(deep):
							gr.put(x0 + c, y0 + q, s.z, gr.model(x0 + c, y), gr.place(x0 + c, y))
							gr.slant[Vector2i(x0 + c, y0 + q)] = s
					out.append(s)
				x += n
	return out

static func _was(gr, was: PackedByteArray, x: int, y: int) -> int:
	return Grid.VOID if x < 0 or y < 0 or x >= gr.w or y >= gr.h else int(was[y * gr.w + x])

static func _floor(gr, was: PackedByteArray, x: int, y: int) -> bool:
	return _was(gr, was, x, y) == Grid.FLOOR

static func _edge(gr, was: PackedByteArray, x: int, y: int, up: int) -> bool:
	return _was(gr, was, x, y) != Grid.VOID and _was(gr, was, x, y + up) == Grid.VOID

## Nothing but void in the corner, beyond it and beside it, and plain floor before it.
static func _free(gr, was: PackedByteArray, x0: int, y0: int, wide: int, deep: int, by: int, y: int, up: int, ok: Callable) -> bool:
	if x0 < 1 or y0 < 1 or x0 + wide >= gr.w or y0 + deep >= gr.h:
		return false
	var z: float = gr.za[y * gr.w + x0]
	for c in range(-1, wide + 1):
		var x := x0 + c
		if x == by:
			continue
		for q in range(1, deep + 2):
			if _was(gr, was, x, y + up * q) != Grid.VOID or gr.slant.has(Vector2i(x, y + up * q)):
				return false
		if c >= 0 and c < wide and (not _floor(gr, was, x, y) or absf(gr.za[y * gr.w + x] - z) >= 1.0 or gr.model(x, y).begins_with("channel") or not ok.call(x, y)):
			return false
	return range(deep).all(func(q): return ok.call(by, y + up * (q + 1)))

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
			put(room, f, s, room.wall_model("back" if s.back else "front", x, y), p, 1)

## A piece of wall n tiles wide, leaning, at p. People before it are drawn over
## a back wall and behind a front one, so it counts from that end.
static func put(room, f: int, s: Dictionary, nm: String, p: Vector2, n: int):
	if nm == "":
		return
	var end := absf(float(s.slope)) * n * T * 0.5
	var pr := [Slant.lean(room.sk(nm, p), s.slope), p, 0.0, room.HALL_SLOT, s.z, p.y + (-end if s.back else end)]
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
