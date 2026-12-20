extends RefCounted
## v0.56 on-foot site maps (derelicts, corporate facilities, bunkers and
## outposts). Plans the floor as data; derelict.gd carves, walls, furnishes
## and populates it.
##
## The map is a grid of cells (CW x CH tiles each). Every cell holds a room,
## except a dropped corner now and then; two cells can merge into one big
## hall. Rooms join their grid neighbours along a random spanning tree plus a
## few loops, so the route isn't one snake every time and there's usually a
## second way round. The start is an outer room, the goal the room furthest
## from it along the corridors. Grid size grows with the tier: Easy sites are
## 3x3 cells, Hard 4x3, Veteran and Elite 4x4.
##
## Themes change the shapes: a derelict has wide spine corridors and caved-in
## corners, a facility has straight wide halls and partitioned rooms, a bunker
## has narrow dog-leg trenches and thick pillars. Each room gets a kind
## (hab, cargo, server, armory...) that derelict.gd furnishes to match.

const CW := 21
const CH := 15

const THEMES := {
	"derelict": {"halls": [1, 2], "drop": 0.5, "loops": [1, 3], "spine": 4, "side": 3, "dogleg": 0.15, "cut": 0.45, "split": 0.1, "cols": 0.35,
		"kinds": ["hab", "cargo", "mess", "med", "engine", "cargo", "hab"], "hall": "hub", "start": "airlock"},
	"facility": {"halls": [1, 1], "drop": 0.2, "loops": [1, 2], "spine": 4, "side": 3, "dogleg": 0.0, "cut": 0.0, "split": 0.4, "cols": 0.2,
		"kinds": ["office", "server", "lab", "security", "office", "server"], "hall": "atrium", "start": "lobby"},
	"bunker": {"halls": [1, 2], "drop": 0.35, "loops": [1, 2], "spine": 3, "side": 3, "dogleg": 0.7, "cut": 0.15, "split": 0.3, "cols": 0.5,
		"kinds": ["barracks", "armory", "store", "relay", "barracks", "store"], "hall": "command", "start": "entry"},
	"outpost": {"halls": [2, 2], "drop": 0.0, "loops": [2, 3], "spine": 5, "side": 4, "dogleg": 0.0, "cut": 0.0, "split": 0.0, "cols": 0.15,
		"kinds": ["yard", "store", "hab", "yard", "mess"], "hall": "yard", "start": "dock"},
	# Gravelock prison (stations/prison.gd): cut into rock, so dog-legged
	# tunnels and caved-in corners; prison.gd names the rooms itself
	"prison": {"halls": [1, 1], "drop": 0.2, "loops": [1, 2], "spine": 3, "side": 3, "dogleg": 0.5, "cut": 0.35, "split": 0.1, "cols": 0.3,
		"kinds": ["mine", "mine", "mess", "mine"], "hall": "mine", "start": "cellblock"},
}

## Which theme a contract type plays out in.
static func theme_of(type: String) -> String:
	match type:
		"core", "vault", "assassin":
			return "facility"
		"raid", "strike":
			return "bunker"
		"defend":
			return "outpost"
		"prison":
			return "prison"
	return "derelict"

## Grid size for a tier (cells across, cells down).
static func grid_of(tier: int, rng: RandomNumberGenerator) -> Vector2i:
	if tier <= 2:
		return Vector2i(3, 3)
	if tier == 3:
		return Vector2i(4, 3) if rng.randf() < 0.65 else Vector2i(3, 4)
	return Vector2i(4, 4)

## The plan: {w, h, theme, rooms: [{r, kind, cells, big}], tiles: {Vector2i: 1},
## doors: [Vector2i], start, goal, dist: [corridor hops from the start]}.
static func plan(theme: String, tier: int, rng: RandomNumberGenerator) -> Dictionary:
	var th: Dictionary = THEMES.get(theme, THEMES.derelict)
	var gs := grid_of(tier, rng)
	var w := gs.x * CW
	var h := gs.y * CH
	# cells -> room index (-1 dropped)
	var owner := {}
	for cy in range(gs.y):
		for cx in range(gs.x):
			owner[Vector2i(cx, cy)] = -2
	# a dropped corner for a less boxy outline (never on the small grid's
	# middle row, so it stays connected)
	if gs.x * gs.y > 9 and rng.randf() < float(th.drop):
		var corners := [Vector2i(0, 0), Vector2i(gs.x - 1, 0), Vector2i(0, gs.y - 1), Vector2i(gs.x - 1, gs.y - 1)]
		owner.erase(corners[rng.randi() % corners.size()])
	# halls: two neighbouring cells merged into one big room
	var rooms: Array = []
	var n_halls := rng.randi_range(int(th.halls[0]), int(th.halls[1])) + (1 if gs.x * gs.y >= 16 else 0)
	for k in range(n_halls):
		for attempt in range(12):
			var c := Vector2i(rng.randi_range(0, gs.x - 1), rng.randi_range(0, gs.y - 1))
			var d: Vector2i = [Vector2i(1, 0), Vector2i(0, 1)][rng.randi() % 2]
			if int(owner.get(c, -1)) != -2 or int(owner.get(c + d, -1)) != -2:
				continue
			owner[c] = rooms.size()
			owner[c + d] = rooms.size()
			rooms.append({"cells": [c, c + d], "kind": str(th.hall) if k == 0 else "", "big": true})
			break
	for cy in range(gs.y):
		for cx in range(gs.x):
			var c := Vector2i(cx, cy)
			if int(owner.get(c, -1)) == -2:
				owner[c] = rooms.size()
				rooms.append({"cells": [c], "kind": "", "big": false})
	# a rect for each room inside its cells, a little random in size and place
	for rm in rooms:
		var lo: Vector2i = rm.cells[0]
		var hi: Vector2i = rm.cells[0]
		for c in rm.cells:
			lo = Vector2i(mini(lo.x, c.x), mini(lo.y, c.y))
			hi = Vector2i(maxi(hi.x, c.x), maxi(hi.y, c.y))
		var ax := (hi.x - lo.x + 1) * CW
		var ay := (hi.y - lo.y + 1) * CH
		var rw := clampi(ax - rng.randi_range(4, 9), 9, ax - 3)
		var rh := clampi(ay - rng.randi_range(3, 6), 7, ay - 3)
		if not rm.big and rng.randf() < 0.3:
			# a small side room now and then
			rw = maxi(9, rw - rng.randi_range(3, 6))
			rh = maxi(7, rh - rng.randi_range(1, 3))
		var x := lo.x * CW + rng.randi_range(2, ax - rw - 1)
		var y := lo.y * CH + rng.randi_range(2, ay - rh - 1)
		rm.r = Rect2i(x, y, rw, rh)
	# room graph through neighbouring cells
	var adj: Array = []
	for i in range(rooms.size()):
		adj.append({})
	for c in owner:
		for d in [Vector2i(1, 0), Vector2i(0, 1)]:
			if owner.has(c + d):
				var a: int = owner[c]
				var b: int = owner[c + d]
				if a != b:
					adj[a][b] = true
					adj[b][a] = true
	# start: an outer room along the bottom or a side
	var outer: Array = []
	for i in range(rooms.size()):
		for c in rooms[i].cells:
			if c.y == gs.y - 1 or c.x == 0 or c.x == gs.x - 1:
				if not rooms[i].big:
					outer.append(i)
				break
	var start: int = outer[rng.randi() % outer.size()] if not outer.is_empty() else 0
	# spanning tree (random depth-first) plus loops
	var links := {}
	var seen := {start: true}
	var stack: Array = [start]
	while not stack.is_empty():
		var cur: int = stack.back()
		var open: Array = []
		for n in adj[cur]:
			if not seen.has(n):
				open.append(n)
		if open.is_empty():
			stack.pop_back()
			continue
		var nx: int = open[rng.randi() % open.size()]
		seen[nx] = true
		links[_key(cur, nx)] = [cur, nx]
		stack.append(nx)
	var spare: Array = []
	for a in range(rooms.size()):
		for b in adj[a]:
			if a < b and not links.has(_key(a, b)):
				spare.append([a, b])
	var n_loops := rng.randi_range(int(th.loops[0]), int(th.loops[1])) + (1 if gs.x * gs.y >= 16 else 0)
	for k in range(mini(n_loops, spare.size())):
		var e: Array = spare.pop_at(rng.randi() % spare.size())
		links[_key(e[0], e[1])] = e
	# hops from the start; the goal is the furthest room
	var dist := _hops(rooms.size(), links, start)
	var goal := start
	for i in range(rooms.size()):
		if i == start:
			continue
		if goal == start or int(dist[i]) > int(dist[goal]) or (int(dist[i]) == int(dist[goal]) and _c(rooms[i].r).distance_to(_c(rooms[start].r)) > _c(rooms[goal].r).distance_to(_c(rooms[start].r))):
			goal = i
	# the main route (start -> goal) gets the wide spine corridors
	var spine := {}
	var cur2 := goal
	while cur2 != start:
		for e in links.values():
			var o: int = int(e[1]) if int(e[0]) == cur2 else (int(e[0]) if int(e[1]) == cur2 else -1)
			if o >= 0 and int(dist[o]) == int(dist[cur2]) - 1:
				spine[_key(cur2, o)] = true
				cur2 = o
				break
		if spine.size() > rooms.size():
			break
	# kinds
	var kinds: Array = (th.kinds as Array).duplicate()
	var ki := rng.randi() % kinds.size()
	for i in range(rooms.size()):
		if i == start:
			rooms[i].kind = str(th.start)
		elif rooms[i].kind == "":
			rooms[i].kind = str(kinds[ki % kinds.size()])
			ki += 1
	# carve: rooms, their inner shapes, then corridors (which reopen anything
	# a shape closed off in front of a door)
	var tiles := {}
	for rm in rooms:
		_carve(tiles, rm.r)
	for i in range(rooms.size()):
		if i != start and i != goal:
			_shape(tiles, rooms[i], th, rng)
	var doors: Array = []
	for e in links.values():
		var wide: int = int(th.spine) if spine.has(_key(e[0], e[1])) else int(th.side)
		_link(tiles, rooms[e[0]].r, rooms[e[1]].r, wide, rng.randf() < float(th.dogleg), rng, doors)
	# anything a shape cut off from the start is filled back in
	_prune(tiles, _c(rooms[start].r))
	return {"w": w, "h": h, "theme": theme, "rooms": rooms, "tiles": tiles, "doors": doors,
		"start": start, "goal": goal, "dist": dist, "links": links.values(), "grid": gs}

static func _key(a: int, b: int) -> int:
	return mini(a, b) * 1000 + maxi(a, b)

static func _c(r: Rect2i) -> Vector2:
	return Vector2(r.position) + Vector2(r.size) * 0.5

static func _hops(n: int, links: Dictionary, from: int) -> Array:
	var d: Array = []
	d.resize(n)
	d.fill(999)
	d[from] = 0
	var q: Array = [from]
	while not q.is_empty():
		var a: int = q.pop_front()
		for e in links.values():
			var o: int = int(e[1]) if int(e[0]) == a else (int(e[0]) if int(e[1]) == a else -1)
			if o >= 0 and int(d[o]) > int(d[a]) + 1:
				d[o] = int(d[a]) + 1
				q.append(o)
	return d

static func _carve(tiles: Dictionary, r: Rect2i):
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			tiles[Vector2i(x, y)] = 1

static func _fill(tiles: Dictionary, r: Rect2i):
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			tiles.erase(Vector2i(x, y))

## A room's inner shape: a caved-in corner (an L-shaped room), a partition
## wall with gaps, or thick columns. The middle 5x3 always stays open (the
## objective, the lamp and the guards' patrol point sit there).
static func _shape(tiles: Dictionary, rm: Dictionary, th: Dictionary, rng: RandomNumberGenerator):
	var r: Rect2i = rm.r
	var mid := Rect2i(r.position + r.size / 2 - Vector2i(2, 1), Vector2i(5, 3))
	var shapes: Array = []
	rm.shape = "open"
	if r.size.x >= 12 and r.size.y >= 9 and rng.randf() < float(th.cut):
		var cw := rng.randi_range(3, maxi(3, r.size.x / 3))
		var chh := rng.randi_range(2, maxi(2, r.size.y / 3))
		var cx := r.position.x if rng.randf() < 0.5 else r.end.x - cw
		var cy := r.position.y if rng.randf() < 0.5 else r.end.y - chh
		var cut := Rect2i(cx, cy, cw, chh)
		if not cut.intersects(mid):
			_fill(tiles, cut)
			rm.shape = "cut"
			rm.cut = cut
			return
	if r.size.x >= 15 and rng.randf() < float(th.split):
		# a partition across the room, a third of the way in, with two gaps
		var px := r.position.x + (r.size.x / 3 if rng.randf() < 0.5 else r.size.x * 2 / 3)
		if px < mid.position.x - 1 or px > mid.end.x:
			_fill(tiles, Rect2i(px, r.position.y + 1, 1, r.size.y - 2))
			var g1 := r.position.y + 1 + rng.randi_range(0, 1)
			var g2 := r.end.y - 4 - rng.randi_range(0, 1)
			_carve(tiles, Rect2i(px, g1, 1, 3))
			_carve(tiles, Rect2i(px, g2, 1, 3))
			rm.shape = "split"
			return
	if r.size.x >= 13 and r.size.y >= 9 and (rm.big or rng.randf() < float(th.cols)):
		# thick columns in two rows, clear of the walls and the middle
		var cols: Array = []
		var xs: Array = [r.position.x + 3, r.end.x - 5]
		if r.size.x >= 22:
			xs = [r.position.x + 3, r.position.x + r.size.x / 2 - 1, r.end.x - 5]
		for x in xs:
			for y in [r.position.y + 2, r.end.y - 4]:
				var col := Rect2i(x, y, 2, 2)
				if not col.grow(1).intersects(mid):
					cols.append(col)
		for col in cols:
			_fill(tiles, col)
		rm.shape = "columns"
		rm.cols = cols

## Join two neighbouring rooms with a corridor `wide` tiles across: straight
## where they overlap, an L or a dog-leg where they don't.
static func _link(tiles: Dictionary, a: Rect2i, b: Rect2i, wide: int, dog: bool, rng: RandomNumberGenerator, doors: Array):
	var ca := _c(a)
	var cb := _c(b)
	var gx := maxi(b.position.x - a.end.x, a.position.x - b.end.x)
	var gy := maxi(b.position.y - a.end.y, a.position.y - b.end.y)
	var horiz := gx > gy
	if horiz:
		var l := a if ca.x < cb.x else b
		var r := b if ca.x < cb.x else a
		var lo := maxi(l.position.y + 1, r.position.y + 1)
		var hi := mini(l.end.y - 1, r.end.y - 1) - wide
		var x0 := l.end.x
		var x1 := r.position.x
		if hi >= lo and not dog:
			var y := rng.randi_range(lo, hi)
			_carve(tiles, Rect2i(x0, y, x1 - x0, wide))
			_dig(tiles, Vector2i(x0 - 1, y), Vector2i(-1, 0), Vector2i(0, 1), wide, l)
			_dig(tiles, Vector2i(x1, y), Vector2i(1, 0), Vector2i(0, 1), wide, r)
			doors.append(Vector2i(x0, y + wide / 2))
			doors.append(Vector2i(x1 - 1, y + wide / 2))
			return
		# a dog-leg: out of one room, a jog in the middle, into the other
		var ya := rng.randi_range(l.position.y + 1, maxi(l.position.y + 1, l.end.y - 1 - wide))
		var yb := rng.randi_range(r.position.y + 1, maxi(r.position.y + 1, r.end.y - 1 - wide))
		var xm := rng.randi_range(x0 + 1, maxi(x0 + 1, x1 - wide - 1))
		_carve(tiles, Rect2i(x0, ya, xm - x0 + wide, wide))
		_carve(tiles, Rect2i(xm, mini(ya, yb), wide, absi(yb - ya) + wide))
		_carve(tiles, Rect2i(xm, yb, x1 - xm, wide))
		_dig(tiles, Vector2i(x0 - 1, ya), Vector2i(-1, 0), Vector2i(0, 1), wide, l)
		_dig(tiles, Vector2i(x1, yb), Vector2i(1, 0), Vector2i(0, 1), wide, r)
		doors.append(Vector2i(x0, ya + wide / 2))
		doors.append(Vector2i(x1 - 1, yb + wide / 2))
	else:
		var t := a if ca.y < cb.y else b
		var u := b if ca.y < cb.y else a
		var lo := maxi(t.position.x + 1, u.position.x + 1)
		var hi := mini(t.end.x - 1, u.end.x - 1) - wide
		var y0 := t.end.y
		var y1 := u.position.y
		if hi >= lo and not dog:
			var x := rng.randi_range(lo, hi)
			_carve(tiles, Rect2i(x, y0, wide, y1 - y0))
			_dig(tiles, Vector2i(x, y0 - 1), Vector2i(0, -1), Vector2i(1, 0), wide, t)
			_dig(tiles, Vector2i(x, y1), Vector2i(0, 1), Vector2i(1, 0), wide, u)
			doors.append(Vector2i(x + wide / 2, y0))
			doors.append(Vector2i(x + wide / 2, y1 - 1))
			return
		var xa := rng.randi_range(t.position.x + 1, maxi(t.position.x + 1, t.end.x - 1 - wide))
		var xb := rng.randi_range(u.position.x + 1, maxi(u.position.x + 1, u.end.x - 1 - wide))
		var ym := rng.randi_range(y0 + 1, maxi(y0 + 1, y1 - wide - 1))
		_carve(tiles, Rect2i(xa, y0, wide, ym - y0 + wide))
		_carve(tiles, Rect2i(mini(xa, xb), ym, absi(xb - xa) + wide, wide))
		_carve(tiles, Rect2i(xb, ym, wide, y1 - ym))
		_dig(tiles, Vector2i(xa, y0 - 1), Vector2i(0, -1), Vector2i(1, 0), wide, t)
		_dig(tiles, Vector2i(xb, y1), Vector2i(0, 1), Vector2i(1, 0), wide, u)
		doors.append(Vector2i(xa + wide / 2, y0))
		doors.append(Vector2i(xb + wide / 2, y1 - 1))

## Carry a corridor's end on into its room until it meets open floor, so a
## caved-in corner or column standing in front of the door can't seal the
## corridor off (the prune would then drop every room behind it). A door
## onto open floor carves nothing.
static func _dig(tiles: Dictionary, p: Vector2i, step: Vector2i, across: Vector2i, wide: int, room: Rect2i):
	while room.has_point(p):
		var open := true
		for i in range(wide):
			if not tiles.has(p + across * i):
				open = false
		if open:
			return
		for i in range(wide):
			if room.has_point(p + across * i):
				tiles[p + across * i] = 1
		p += step

## Drop floor that can't be walked to from p (tile coordinates).
static func _prune(tiles: Dictionary, p: Vector2):
	var s := Vector2i(p)
	if not tiles.has(s):
		return
	var seen := {s: true}
	var q: Array = [s]
	while not q.is_empty():
		var c: Vector2i = q.pop_back()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if tiles.has(n) and not seen.has(n):
				seen[n] = true
				q.append(n)
	for k in tiles.keys():
		if not seen.has(k):
			tiles.erase(k)

## Dev: the plan as text, one character a tile.
static func ascii(p: Dictionary) -> String:
	var s := ""
	for y in range(int(p.h)):
		var line := ""
		for x in range(int(p.w)):
			var c := Vector2i(x, y)
			line += "." if p.tiles.has(c) else " "
		s += line + "\n"
	for i in range(p.rooms.size()):
		var rm: Dictionary = p.rooms[i]
		s += "%d %s %s %s hops %d%s\n" % [i, rm.kind, str(rm.r), rm.get("shape", "-"), int(p.dist[i]), " START" if i == int(p.start) else (" GOAL" if i == int(p.goal) else "")]
	return s
