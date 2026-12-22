extends RefCounted
## Field engineering, Beam Relay: the rules of a laser mirror chamber, with
## no scene in them, so tests and the chamber checks can play a chamber
## through (stations/site_beam.gd puts one on the deck you walk).
##
## A chamber is a grid of cells (beam_chambers.gd): walls, floor, glass
## (beams pass, you don't), fields (you and beams pass, a carried cube
## doesn't), emitters, receivers, fixed mirrors you turn where they stand,
## mirror cubes and splitter cubes you pick up, carry and set down, fixed
## splitters, colour filters, pressure plates and doors. White light through
## a filter comes out the filter's colour; coloured light only passes its own. A door opens while every source it lists is
## live: a receiver hit by exactly the colours it needs, or a plate with you
## or a cube on it; a two-tone receiver ("rb") needs red and blue at once. A
## field gives a cube no way through: you can't carry one in, or pick one up
## while you stand in it. Your suit stops a beam, so where you stand matters.
## The uplink console 'U' sits behind the last door: reach it and the job's
## done.
##
## Mirrors: o 0 is '/', 1 is '\' (y grows down the map). A cube is a mirror
## you carry (map 'c' and 'k'); o 2 and 3 are the same two ways round for a
## splitter cube (map 'p' and 'q'), which turns half the beam and lets the
## rest straight on.
##
## The state (new_state()) is plain data: {mir: {cell: o}, cubes: {cell: o},
## held: -1 or the carried cube's o, doors: {cell: open}}.

const DIRS := {"n": Vector2i(0, -1), "s": Vector2i(0, 1), "e": Vector2i(1, 0), "w": Vector2i(-1, 0)}
const STEPS := [Vector2i(0, -1), Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0)]
## Beam colours: white, red, blue; "br" is a two-tone receiver's glow.
const COLS := {"w": Color(1.0, 0.92, 0.75), "r": Color(1.0, 0.32, 0.26), "b": Color(0.35, 0.6, 1.0), "br": Color(0.82, 0.42, 1.0)}

## A chamber's map and parts read into cells. ch: {map: [rows], parts:
## {letter: {k, ...}}}.
static func parse(ch: Dictionary) -> Dictionary:
	var rows: Array = ch.map
	var parts: Dictionary = ch.get("parts", {})
	var c := {"w": str(rows[0]).length(), "h": rows.size(), "cell": {}, "emit": [], "recv": {}, "recv_at": {},
		"mir": {}, "cube": {}, "split": {}, "filt": {}, "door": {}, "plate": {}, "plate_at": {},
		"bounce": int(ch.get("bounce", 0)), "start": Vector2i.ZERO, "console": Vector2i.ZERO, "reset": Vector2i(-1, -1)}
	for y in range(rows.size()):
		var row := str(rows[y])
		for x in range(row.length()):
			var q := Vector2i(x, y)
			var ch1 := row[x]
			var base := "."
			match ch1:
				"#":
					base = "#"
				"g":
					base = "g"
				"f":
					base = "f"
				"S":
					c.start = q
				"U":
					c.console = q
					base = "u"
				"/":
					c.mir[q] = 0
				"\\":
					c.mir[q] = 1
				"c":
					c.cube[q] = 0
				"k":
					c.cube[q] = 1
				"p":
					c.cube[q] = 2
				"q":
					c.cube[q] = 3
				".":
					pass
				_:
					if parts.has(ch1):
						var p: Dictionary = parts[ch1]
						match str(p.k):
							"emit":
								c.emit.append({"q": q, "d": DIRS[str(p.dir)], "col": str(p.get("col", "w"))})
								base = "x"
							"recv":
								c.recv[ch1] = {"q": q, "need": str(p.get("need", "w"))}
								c.recv_at[q] = ch1
								base = "x"
							"door":
								c.door[q] = (p.by as Array).duplicate()
							"plate":
								c.plate[ch1] = q
								c.plate_at[q] = ch1
							"split":
								c.split[q] = int(p.get("o", 0))
								base = "x"
							"filt":
								c.filt[q] = str(p.col)
								base = "x"
							"mir":
								c.mir[q] = int(p.get("o", 0))
			c.cell[q] = base
	# the reset panel: first floor cell beside the start
	for d in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]:
		var r: Vector2i = c.start + d
		if str(c.cell.get(r, "#")) == "." and not c.mir.has(r) and not c.cube.has(r) and not c.door.has(r) and not c.plate_at.has(r):
			c.reset = r
			break
	return c

static func new_state(c: Dictionary) -> Dictionary:
	var doors := {}
	for q in c.door:
		doors[q] = false
	return {"mir": (c.mir as Dictionary).duplicate(), "cubes": (c.cube as Dictionary).duplicate(), "held": -1, "doors": doors}

static func reflect(d: Vector2i, o: int) -> Vector2i:
	return Vector2i(-d.y, -d.x) if o == 0 else Vector2i(d.y, d.x)

## Every beam from every emitter: {lit: {receiver letter: {col: true}},
## segs: [[from cell, to cell, col, end]]} where end is "wall", "recv",
## "you" or "edge" (left the map). pq is the cell you stand in.
static func trace(c: Dictionary, st: Dictionary, pq: Vector2i) -> Dictionary:
	var lit := {}
	var segs: Array = []
	var seen := {}
	var queue: Array = []
	for e in c.emit:
		queue.append([e.q, e.d, e.col, 0])
	var guard := 0
	while not queue.is_empty() and guard < 400:
		guard += 1
		var ray: Array = queue.pop_front()
		var q: Vector2i = ray[0]
		var d: Vector2i = ray[1]
		var col: String = ray[2]
		var b: int = ray[3]
		var key := "%d,%d,%d,%d,%s" % [q.x, q.y, d.x, d.y, col]
		if seen.has(key):
			continue
		seen[key] = true
		var a := q
		var end := "wall"
		for _i in range(200):
			q += d
			var base := str(c.cell.get(q, "#"))
			if q == pq:
				end = "you"
				break
			if c.recv_at.has(q):
				var rk: String = c.recv_at[q]
				if not lit.has(rk):
					lit[rk] = {}
				lit[rk][col] = true
				end = "recv"
				break
			if base == "#" or base == "u":
				break
			if st.doors.has(q) and not bool(st.doors[q]):
				break
			if c.filt.has(q):
				var fc := str(c.filt[q])
				if col == "w":
					# white comes out the filter's colour: a new segment from here
					segs.append([a, q, col, "turn"])
					a = q
					col = fc
				elif fc != col:
					end = "filter"
					break
				continue
			if c.split.has(q):
				# a half mirror: straight on, and a share turned
				if int(c.bounce) == 0 or b + 1 <= int(c.bounce):
					queue.append([q, reflect(d, int(c.split[q])), col, b + 1])
				continue
			if base == "x":
				break                       # an emitter's housing
			var o := -1
			if st.mir.has(q):
				o = int(st.mir[q])
			elif st.cubes.has(q):
				o = int(st.cubes[q])
			if o >= 2:
				# a splitter cube: the same half mirror, standing where you put it
				if int(c.bounce) == 0 or b + 1 <= int(c.bounce):
					queue.append([q, reflect(d, o - 2), col, b + 1])
				continue
			if o >= 0:
				d = reflect(d, o)
				b += 1
				if int(c.bounce) > 0 and b > int(c.bounce):
					end = "faded"
					break
				# a turn: the segment so far ends here, the next starts here
				segs.append([a, q, col, "turn"])
				a = q
		segs.append([a, q, col, end])
	return {"lit": lit, "segs": segs}

## Receivers and plates that are live now ({letter: true}).
static func live(c: Dictionary, st: Dictionary, lit: Dictionary, pq: Vector2i) -> Dictionary:
	var out := {}
	for k in c.recv:
		var got: Array = (lit.get(k, {}) as Dictionary).keys()
		got.sort()
		var need: Array = Array(str(c.recv[k].need).split(""))
		need.sort()
		if got == need:
			out[k] = true
	for k in c.plate:
		var q: Vector2i = c.plate[k]
		if q == pq or st.cubes.has(q):
			out[k] = true
	return out

## Settle the doors for where things stand: beams open doors, an open door
## lets beams through, so go round until nothing changes. A door never
## shuts on you or on a cube. Returns trace() plus live.
static func settle(c: Dictionary, st: Dictionary, pq: Vector2i) -> Dictionary:
	var tr := {}
	var lv := {}
	for _i in range(8):
		tr = trace(c, st, pq)
		lv = live(c, st, tr.lit, pq)
		var changed := false
		for q in c.door:
			var open := true
			for by in c.door[q]:
				if not lv.has(str(by)):
					open = false
					break
			if not open and bool(st.doors[q]) and (q == pq or st.cubes.has(q)):
				open = true
			if open != bool(st.doors[q]):
				st.doors[q] = open
				changed = true
		if not changed:
			break
	tr["live"] = lv
	return tr

## Can you stand in cell q?
static func walkable(c: Dictionary, st: Dictionary, q: Vector2i, holding: bool) -> bool:
	var base := str(c.cell.get(q, "#"))
	if base == "#" or base == "x" or base == "g":
		return false
	if st.mir.has(q) or st.cubes.has(q):
		return false
	if st.doors.has(q) and not bool(st.doors[q]):
		return false
	if base == "f" and holding:
		return false
	return true

## Can a cube be set down in cell q?
static func can_place(c: Dictionary, st: Dictionary, q: Vector2i) -> bool:
	var base := str(c.cell.get(q, "#"))
	if base != "." or st.mir.has(q) or st.cubes.has(q) or st.doors.has(q) or q == c.start or q == c.reset:
		return false
	return true

## Can you pick a cube up from where you stand? Not in a field.
static func can_pick(c: Dictionary, pq: Vector2i) -> bool:
	return str(c.cell.get(pq, "#")) != "f"

static func pick(st: Dictionary, q: Vector2i) -> bool:
	if int(st.held) >= 0 or not st.cubes.has(q):
		return false
	st.held = int(st.cubes[q])
	st.cubes.erase(q)
	return true

static func place(c: Dictionary, st: Dictionary, q: Vector2i, o := -1) -> bool:
	if int(st.held) < 0 or not can_place(c, st, q):
		return false
	st.cubes[q] = int(st.held) if o < 0 else o
	st.held = -1
	return true

## Turn a fixed mirror or a standing cube (or, at q = null, the one you hold).
static func turn(st: Dictionary, q) -> bool:
	if q == null:
		if int(st.held) < 0:
			return false
		st.held = int(st.held) ^ 1
		return true
	if st.mir.has(q):
		st.mir[q] = 1 - int(st.mir[q])
		return true
	if st.cubes.has(q):
		st.cubes[q] = int(st.cubes[q]) ^ 1
		return true
	return false

## Cells you can walk to from `from` as things stand ({cell: true}).
static func reach(c: Dictionary, st: Dictionary, from: Vector2i) -> Dictionary:
	var seen := {from: true}
	var todo: Array = [from]
	var holding := int(st.held) >= 0
	while not todo.is_empty():
		var q: Vector2i = todo.pop_back()
		for d in STEPS:
			var n: Vector2i = q + d
			if not seen.has(n) and walkable(c, st, n, holding):
				seen[n] = true
				todo.append(n)
	return seen

## Settle the doors from shut, as if you had just walked up to pq (no
## door held open by standing in it before).
static func settle_fresh(c: Dictionary, st: Dictionary, pq: Vector2i) -> Dictionary:
	for q in c.door:
		st.doors[q] = false
	return settle(c, st, pq)

## Cells you can walk to from `from` one step at a time, your body cutting
## beams as you go: each step needs the next cell open with you standing
## where you are. The solver grades chambers this way. ({cell: true})
static func walk_reach(c: Dictionary, st: Dictionary, from: Vector2i) -> Dictionary:
	var seen := {from: true}
	var todo: Array = [from]
	var holding := int(st.held) >= 0
	var keep: Dictionary = (st.doors as Dictionary).duplicate()
	while not todo.is_empty():
		var q: Vector2i = todo.pop_back()
		settle_fresh(c, st, q)
		for d in STEPS:
			var n: Vector2i = q + d
			if not seen.has(n) and walkable(c, st, n, holding):
				seen[n] = true
				todo.append(n)
	st.doors = keep
	return seen

## Play a recorded solution through, checking each step can be reached on
## foot: [["pick", cell, stand], ["place", cell, o, stand], ["turn", cell,
## stand], ["stand", cell]]. Cells are [x, y]. Returns "" when it ends with
## the console reachable, else what went wrong.
static func play(ch: Dictionary, steps: Array) -> String:
	var c := parse(ch)
	var st := new_state(c)
	var pq: Vector2i = c.start
	settle_fresh(c, st, pq)
	for s in steps:
		var kind := str(s[0])
		var q := Vector2i(int(s[1][0]), int(s[1][1]))
		var stand: Vector2i = q
		if kind == "place":
			stand = Vector2i(int(s[3][0]), int(s[3][1]))
		elif kind != "stand":
			stand = Vector2i(int(s[2][0]), int(s[2][1]))
		var rc := walk_reach(c, st, pq)
		if not rc.has(stand):
			return "%s %s: can't walk to %s" % [kind, str(q), str(stand)]
		pq = stand
		settle_fresh(c, st, pq)
		if kind != "stand" and (absi(stand.x - q.x) + absi(stand.y - q.y)) != 1:
			return "%s %s: not beside it from %s" % [kind, str(q), str(stand)]
		var okk := true
		match kind:
			"pick":
				okk = can_pick(c, pq) and pick(st, q)
			"place":
				okk = place(c, st, q, int(s[2]))
			"turn":
				okk = turn(st, q)
		if not okk:
			return "%s %s failed" % [kind, str(q)]
		settle_fresh(c, st, pq)
	var rc2 := walk_reach(c, st, pq)
	for d in STEPS:
		if rc2.has(c.console + d) or rc2.has(c.console):
			return ""
	return "the console is still out of reach"

## Is the console reachable from the start with nothing touched? (A
## chamber must not be.)
static func open_at_start(ch: Dictionary) -> bool:
	var c := parse(ch)
	var st := new_state(c)
	settle_fresh(c, st, c.start)
	var rc := walk_reach(c, st, c.start)
	for d in STEPS:
		if rc.has(c.console + d):
			return true
	return false
