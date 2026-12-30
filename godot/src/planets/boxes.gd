extends RefCounted
## "Does this rect touch any rect of that list?", asked thousands of times while
## a city is laid out (what stands where, what is kept clear). Each list gets a
## grid of CELL wide squares, so an answer looks at the few rects near by, not
## at all of them.
##
## Between start() and stop() (city_form.gd, round a city with streets of its
## own) a list may only grow at its end or be replaced by another Array: a rect
## changed or taken out in place isn't noticed. At any other time hit() just
## goes through the list.

const CELL := 96.0

static var _on := false
static var _known: Array = []        # [the list, how many of it are in the grid, cell -> its rects], the last used first

static func start():
	_on = true
	_known = []

static func stop():
	_on = false
	_known = []

static func hit(list: Array, r: Rect2) -> bool:
	if not _on:
		for s: Rect2 in list:
			if s.intersects(r):
				return true
		return false
	var k: Array = _of(list)
	var grid: Dictionary = k[2]
	for y in range(floori(r.position.y / CELL), floori(r.end.y / CELL) + 1):
		for x in range(floori(r.position.x / CELL), floori(r.end.x / CELL) + 1):
			var near = grid.get(y * 65536 + x)
			if near != null:
				for s: Rect2 in near:
					if s.intersects(r):
						return true
	return false

static func _of(list: Array) -> Array:
	var k: Array = []
	for i in range(_known.size()):
		if is_same(_known[i][0], list):
			k = _known[i]
			if i > 0:
				_known.remove_at(i)
				_known.push_front(k)
			break
	if k.is_empty():
		k = [list, 0, {}]
		_known.push_front(k)
	var n := list.size()
	if k[1] == n:
		return k
	if k[1] > n:                         # some were taken out: start again
		k[1] = 0
		k[2] = {}
	var grid: Dictionary = k[2]
	for i in range(k[1], n):
		var s: Rect2 = list[i]
		for y in range(floori(s.position.y / CELL), floori(s.end.y / CELL) + 1):
			for x in range(floori(s.position.x / CELL), floori(s.end.x / CELL) + 1):
				var c := y * 65536 + x
				if grid.has(c):
					grid[c].append(s)
				else:
					grid[c] = [s]
	k[1] = n
	return k
