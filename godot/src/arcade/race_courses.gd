extends RefCounted
## Where drones race (race.gd): the lanes, as corner points, and what stands and
## crosses in them. Meridian's goes up the river round the spaceport; the one at Kepler
## Reach winds between the ships in the hangar, and fits whichever hangar yours is in.
##
## make(): {way: points STEP apart, dir: which way at each, half: half the lane's width, gates: [{i, side}],
## rings: [{i, side}], things: [{i, reach, every, off, r, model}] what crosses, laps, key}

const Race := preload("res://src/arcade/race.gd")
const T := 24.0

const WHERE := {"city_terra": "river", "hangar:kepler": "hangar"}      # a place's key (spots.gd) -> its course
const COURSES := {
	"river": {"name": "The River Loop", "place": "Meridian", "half": 84.0, "laps": 2, "see": 400.0, "fly": 36.0,
		"at": Vector2(190, 137),       # near this, on the quay, they stand (tiles)
		"way": [[204, 124], [207, 112], [218, 90], [240, 69], [272, 55], [311, 50], [350, 55], [382, 69], [404, 90], [415, 112], [424, 136], [420, 158], [390, 165], [311, 166], [230, 165], [200, 158], [197, 140]],
		"gates": 26, "swing": 38.0, "rings": 7, "things": [["vx_cd_drone", 0.17, 15.0], ["vx_cd_drone", 0.36, 15.0], ["vx_cd_drone", 0.47, 15.0], ["vx_cd_drone", 0.66, 15.0], ["vx_cd_drone", 0.84, 15.0]]},
	"hangar": {"name": "The Bay Run", "place": "Kepler Reach", "half": 50.0, "laps": 3, "see": 330.0, "fly": 26.0,
		"gates": 13, "swing": 13.0, "rings": 3, "things": [["vx_drone_collector", 0.3, 12.0], ["vx_drone_collector", 0.72, 12.0]]}}

static func river(seed_ := 5) -> Dictionary:
	var c: Dictionary = COURSES.river
	return make("river", c.way.map(func(q): return Vector2(q[0], q[1]) * T), seed_)

## Between the ships of a hangar: along the walkway, up the far side, then in and out
## between the bays under their noses. bays: [{x0, w}] in tiles from the west, bay_d their depth.
static func hangar(W: int, bays: Array, bay_d: int, seed_ := 5) -> Dictionary:
	var south := bay_d + 6.5
	var north := 4.5
	var last: Dictionary = bays[-1]
	var l: Array = [Vector2(12, south), Vector2(W * 0.5, south), Vector2(W - 9.0, south), Vector2(W - 4.5, south - 5.0), Vector2(W - 4.5, bay_d * 0.5), Vector2(W - 6.0, north + 2.0)]
	var up := true                   # you are at the doors, not at the walkway
	for b in range(bays.size() - 1, -1, -1):
		var x: float = float(bays[b].x0) if b > 0 else 3.5
		var mid: float = float(bays[b].x0) + float(bays[b].w) * 0.5
		l.append(Vector2(mid, north if up else bay_d - 0.5))
		if b == 0 and not up:
			l.append(Vector2(6.0, bay_d + 1.0))
			break
		l.append(Vector2(x, north + 3.0 if up else bay_d - 4.0))
		l.append(Vector2(x, bay_d - 5.0 if up else north + 4.0))
		if b == 0:
			l.append(Vector2(5.0, bay_d + 2.0))
		up = not up
	var c := make("hangar", l.map(func(q): return q * T), seed_)
	if lap_time(c) > 26.0:           # a hangar for capital ships
		c.laps = 2
	return c

static func make(key: String, corners: Array, seed_: int) -> Dictionary:
	var c: Dictionary = COURSES[key]
	var fine: Array = []
	var n := corners.size()
	for i in range(n):
		for s in range(24):
			fine.append((corners[i] as Vector2).cubic_interpolate(corners[(i + 1) % n], corners[posmod(i - 1, n)], corners[(i + 2) % n], s / 24.0))
	# the same distance between any two points
	var way := PackedVector2Array()
	var left := 0.0
	for i in range(fine.size()):
		var a: Vector2 = fine[i]
		var b: Vector2 = fine[(i + 1) % fine.size()]
		var d := a.distance_to(b)
		while left < d:
			way.append(a.lerp(b, left / maxf(d, 0.001)))
			left += Race.STEP
		left -= d
	for pass_ in range(6):           # and no kinks
		var o := way.duplicate()
		for i in range(way.size()):
			way[i] = (o[posmod(i - 1, o.size())] + o[i] * 2.0 + o[(i + 1) % o.size()]) * 0.25
	var dir := PackedVector2Array()
	for i in range(way.size()):
		dir.append((way[(i + 2) % way.size()] - way[posmod(i - 2, way.size())]).normalized())
	var out := {"key": key, "way": way, "dir": dir, "half": float(c.half), "laps": int(c.laps), "gates": [], "rings": [], "things": []}
	var r := RandomNumberGenerator.new()
	r.seed = hash([key, seed_])
	var gap := float(way.size()) / int(c.gates)
	var was := 1.0
	for i in range(int(c.gates)):    # the first is the start itself, in the middle
		var side := 0.0
		if i > 0:
			was = -was if r.randf() < 0.75 else was
			side = was * r.randf_range(0.35, 1.0) * float(c.swing)
		out.gates.append({"i": roundi(i * gap), "side": side})
	for i in range(int(c.rings)):
		var j := 2 + int((i + 0.5) * (int(c.gates) - 3) / int(c.rings))
		var q: Dictionary = out.gates[j]
		out.rings.append({"i": (int(q.i) + int(gap * 0.5)) % way.size(), "side": -signf(float(q.side) + 0.01) * (float(c.half) - 24.0)})
	for q in c.things:
		out.things.append({"i": int(float(q[1]) * way.size()), "reach": float(c.half) - 20.0, "every": r.randf_range(4.5, 6.5), "off": r.randf() * TAU, "r": float(q[2]), "model": str(q[0])})
	# nothing crosses right in a gate
	for q in out.things:
		for e in out.gates:
			if absi(int(e.i) - int(q.i)) < 7:
				q.i = (int(e.i) + 8) % way.size()
	return out

## Seconds a plain drone needs for a lap at full speed, more or less.
static func lap_time(c: Dictionary) -> float:
	return c.way.size() * Race.STEP / Race.TOP
