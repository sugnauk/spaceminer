extends RefCounted
## Slanted back walls: where the edge of a round deck goes up in steps of one or
## two tiles, a wall runs straight from corner to corner instead. The corner it
## takes in becomes floor (what of it lies behind the wall is hidden by it).
## Models: art/voxel/pipeline/site_walls.py slanted().

const Grid := preload("res://src/stations/deck_grid.gd")
const Vary := preload("res://src/art/vx_vary.gd")
const T := 24.0
const V := 5

## Finds the steps of a grid and fills them in. [{x, y (the row taken in), n
## (tiles), way (1: back to the east), z}, ...]
static func cut(gr) -> Array:
	var out: Array = []
	for y in range(2, gr.h):
		var x := 0
		while x < gr.w:
			if not _edge(gr, x, y):
				x += 1
				continue
			var n := 1
			while _edge(gr, x + n, y):
				n += 1
			var z: float = gr.za[y * gr.w + x]
			var east: bool = _level(gr, x + n, y - 1, z) and gr.at(x - 1, y) == Grid.VOID
			var west: bool = _level(gr, x - 1, y - 1, z) and gr.at(x + n, y) == Grid.VOID
			if n <= 2 and east != west and range(n).all(func(i): return gr.at(x + i, y - 2) == Grid.VOID and gr.at(x + i, y) == Grid.FLOOR):
				out.append({"x": x, "y": y - 1, "n": n, "way": 1 if east else -1, "z": z})
			x += n
	for s in out:
		for i in range(s.n):
			gr.put(s.x + i, s.y, s.z, gr.model(s.x + i, s.y + 1), gr.place(s.x + i, s.y + 1))
			gr.slant[Vector2i(s.x + i, s.y)] = s
	return out

static func _edge(gr, x: int, y: int) -> bool:
	return gr.at(x, y) != Grid.VOID and gr.at(x, y - 1) == Grid.VOID

static func _level(gr, x: int, y: int, z: float) -> bool:
	return gr.at(x, y) == Grid.FLOOR and absf(gr.za[y * gr.w + x] - z) < 1.0

static func raise(room, f: int, list: Array):
	var last := -1
	for s in list:
		var k: int = Vary.cell_hash(s.x, s.y, 89) % V
		if k == last:
			k = (k + 1) % V
		last = k
		var plain: bool = Vary.cell_hash(s.x, s.y, 87) % 100 < 30
		var p: Vector2 = room.at(f, s.x + s.n * 0.5, s.y + 0.5) + Vector2(0, -4.5)
		room.add_prop("vx_sw_hall_%s%s_%s" % ["nook" if s.n == 1 else "pair", "_plain" if plain else ("" if k == 0 else "_v%d" % (k + 1)), "e" if s.way > 0 else "w"],
			p, room.HALL_SLOT, 0.0, Vector2.ZERO, s.z, p.y - T * 0.5)
