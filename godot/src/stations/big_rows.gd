extends RefCounted
## The big places on foot laid out for vaulting, cover and doors to kick in
## (rooftops, break-ins, prison ship, refinery, nest, drug labs and vaults, the
## casino's staff floor, war bases, motherships): the same low cover along the
## ways as a planned site has (site_furnish.gd along()), in each place's own make.
##
## A scene asks for it with
##   low_kit()    {"look": a pair of low_cover.py's (site_furnish.gd ROW_ALSO),
##                "per": tiles of floor for each piece, "door": site_doors.gd
##                LOOK, or none, "named": no doors into what has no name of
##                its own (a prison ship's cells)}
##   low_keep()   rects of its own that stay clear (may be left out)
## People, what you use, the ways out and doorways are kept clear here. It has
## dice of its own, and comes after everything else is placed, so a place's
## guards, loot and furniture fall as they always did.

const SiteFurnish := preload("res://src/stations/site_furnish.gd")
const NECK := 3                  # tiles from where two places meet to the neck a door hangs in
const PIT := 48                  # tiles: a gap in the floor up to this size is a hole, not wall
const LANE := 19.0               # either side of a way that is kept open (deep_site.gd lanes)

static func kit(s) -> Dictionary:
	return s.low_kit() if s.has_method("low_kit") else {}

static func lay(s):
	var k := kit(s)
	if k.is_empty():
		return
	var stops: Array = []
	for q in s.goals:
		stops.append(_floor(s, q.p))
	var order: Array = range(s.rooms.size())
	order.erase(s.start_room)
	order.erase(s.goal_room)
	order.push_front(s.goal_room)
	for i in order:
		stops.append(_floor(s, (Vector2(s.rooms[i].position) + Vector2(s.rooms[i].size) * 0.5) * s.T))
	# then the far sides of each room, as most ways only cross its middle
	for i in order:
		var q: Rect2i = s.rooms[i]
		for c: Vector2 in [Vector2(0.2, 0.25), Vector2(0.8, 0.75), Vector2(0.8, 0.25), Vector2(0.2, 0.75)]:
			stops.append(_floor(s, (Vector2(q.position) + Vector2(q.size) * c) * s.T))
	for w in s.get("way_out") if s.get("way_out") != null else []:
		stops.append(_floor(s, w.p))
	var dice := RandomNumberGenerator.new()
	dice.seed = hash([int(s.mission.get("seed", 0)), "big rows"])
	SiteFurnish.along(s, str(k.look), stops, _keep(s), dice, int(s.tiles.size() / float(k.per)))

## The middle of a room may be a hole: the nearest floor to it.
static func _floor(s, p: Vector2) -> Vector2:
	var c := Vector2i((p / s.T).floor())
	var best := c
	var bd := INF
	for y in range(-7, 8):
		for x in range(-7, 8):
			var d := Vector2(x, y).length()
			if d < bd and s.tiles.has(c + Vector2i(x, y)):
				bd = d
				best = c + Vector2i(x, y)
	return (Vector2(best) + Vector2(0.5, 0.5)) * s.T

static func _keep(s) -> Array:
	var out: Array = s.low_keep() if s.has_method("low_keep") else []
	var spot := func(p: Vector2, r: float): out.append(Rect2(p, Vector2.ZERO).grow(r))
	spot.call(s.exit_p, 60.0)
	spot.call(s.player.p, 40.0)
	for e in s.enemies + s.hostages:
		spot.call(e.p, 12.0)
	for q in s.goals:
		spot.call(q.p, 34.0)
	for q in s.plan.get("doors", []):
		spot.call((Vector2(q) + Vector2(0.5, 0.5)) * s.T, 48.0)
	for r in door_runs(s):
		for q in r:
			spot.call((Vector2(q) + Vector2(0.5, 0.5)) * s.T, 48.0)
	for k in [["way_out", 48.0], ["uses", 28.0], ["staff", 26.0]]:
		if s.get(k[0]) != null:
			for q in s.get(k[0]):
				spot.call(q.p, k[1])
	if s.get("lanes") != null:
		for l in s.lanes:
			var n := ceili((l[0] as Vector2).distance_to(l[1]) / 12.0)
			for i in range(n + 1):
				spot.call((l[0] as Vector2).lerp(l[1], float(i) / maxi(n, 1)), LANE)
	return out

# ------------------------------------------------------------------- doorways

## One straight neck, two to four tiles across, for each way from one named place
## into the next, on one level and with a wall at both ends: rows of tiles for
## site_doors.gd. The border itself is often ragged or wide, so the neck may be
## up to NECK tiles from it.
static func door_runs(s) -> Array:
	var k0 := kit(s)
	if str(k0.get("door", "")) == "":
		return []
	var out: Array = []
	var done := {}
	for q: Vector2i in s.tiles:
		for over: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
			if not s.tiles.has(q + over):
				continue
			var a := str(s.gr.place(q.x, q.y))
			var b := str(s.gr.place(q.x + over.x, q.y + over.y))
			if a == b or bool(k0.get("named", false)) and (a == "" or b == ""):
				continue
			for k in range(NECK * 2 + 1):
				@warning_ignore("integer_division")
				var c := q + over * ((k + 1) / 2 * (1 if k % 2 == 1 else -1))
				if done.has([c, over]):
					break
				var run := _neck(s, c, over)
				if run.is_empty():
					continue
				for e: Vector2i in run:
					for j in range(-NECK * 2, NECK * 2 + 1):
						done[[e + over * j, over]] = true
				out.append(run)
				break
	return out

## The tiles straight across the way at q, if it is narrow and level there.
static func _neck(s, q: Vector2i, over: Vector2i) -> Array:
	var u := Vector2i(over.y, over.x)
	var a := q
	while s.tiles.has(a - u) and q - a != u * 4:
		a -= u
	var run: Array = []
	while s.tiles.has(a) and run.size() < 5:
		run.append(a)
		a += u
	if run.size() < 2 or run.size() > 4 or _pit(s, run[0] - u) or _pit(s, a):
		return []
	var z: float = s.floor_rise((Vector2(q) + Vector2(0.5, 0.5)) * s.T)
	for e: Vector2i in run:
		for o: Vector2i in [over, -over]:
			if not s.tiles.has(e + o) or absf(s.floor_rise((Vector2(e + o) + Vector2(0.5, 0.5)) * s.T) - z) > 0.5:
				return []
	return run

## A hole in a floor, and no wall: what isn't floor here is small and shut in.
static func _pit(s, q: Vector2i) -> bool:
	var seen := {q: true}
	var todo: Array = [q]
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		for d: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			if not s.tiles.has(c + d) and not seen.has(c + d):
				seen[c + d] = true
				todo.append(c + d)
		if seen.size() > PIT:
			return false
	return true
