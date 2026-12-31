extends RefCounted
## Asteroids and wrecks as cover in a fight. Reached as g.cover. Nothing saved.
##
##  * They stop shots and missiles, yours and theirs: stop(), asked by
##    dogfight.step_bolts() and pilot.step_missiles().
##  * They hide you. An enemy with a rock between you and it can't fire, and
##    LOST_T later it no longer knows where you are: it flies to where it last
##    saw you (aim_at()) and looks from there.
##  * Enemies steer round them: way() and keep_out().
##
## The solids near you are stamped into a coarse grid a few times a second, so
## a shot looks up one or two cells. A battle among asteroids has its own rocks
## (galaxy/battlefields.gd) and is passed on to it. Deep space has none.

const CELL := 90.0
const EVERY := 0.2               # s between looks at what is near
const REACH := 900.0
const LEAST := 11.0              # smaller stones stop nothing
const LOOK := 0.2                # s between an enemy's looks for you
const LOST_T := 1.2              # out of sight this long, it has lost you
const FOUND := 90.0              # this near where it last saw you, it finds you again
const FORGET := 7.0              # and at the latest after this
const BERTH := 16.0
const WRECK_R := {"small": 0.0, "light": 13.0, "medium": 20.0, "heavy": 30.0, "capital": 46.0}

var g
var grid := {}                   # cell -> [[place, radius], ...]
var n := 0
var next := 0.0
var eyes := {}                   # warship id -> {look, sees, lost, at}
var told := false                # you know you are out of sight
var stats := {"stopped": 0, "lost": 0}

func _init(game):
	g = game

func clear():
	grid.clear()
	n = 0
	next = 0.0
	eyes.clear()
	told = false

func off() -> bool:
	return g.deep.inside() or not g.battle.cur.is_empty()

# ------------------------------------------------------------------ solids

func step(dt: float):
	next -= dt
	if next <= 0.0:
		next = EVERY
		_stamp()
	if eyes.is_empty():
		told = false
		return
	var w: Dictionary = g.S.worlds[int(g.S.current)]
	var any := false
	var seen := false
	for id in eyes.keys():
		var s: Dictionary = g.combat.find(w, id)
		if s.is_empty() or s.get("disabled", false) or str(s.get("state", "")) != "engage":
			eyes.erase(id)
			continue
		any = true
		seen = seen or not lost(s)
	if any and not seen and not told and not g.smoke:
		g.float_text(g.S.player + Vector2(0, -44), "OUT OF SIGHT", Color("#bfe6ff"))
	told = any and not seen

func _stamp():
	grid.clear()
	n = 0
	if off() or not g.dogfight.in_fight():
		return
	var wi := int(g.S.current)
	var me: Vector2 = g.S.player
	var w: Dictionary = g.S.worlds[wi]
	# something built on a rock can be shot, and shoots
	var fixed: Array = []
	for s in w.get("warships", []):
		if g.combat.cls(str(s.cls)).get("static", false) or float(g.combat.cls(str(s.cls)).spd) <= 0.0:
			fixed.append(s.p)
	for r in g.rocks.query(wi, me, REACH):
		if float(r.size) < LEAST:
			continue
		var rr := float(r.size) * float(g.ship.ROCK_SOLID)
		if not fixed.any(func(p): return (p as Vector2).distance_to(r.p) < rr + 12.0):
			_put(r.p, rr)
	for x in w.get("wrecks", []):
		var rr := float(WRECK_R.get(str(g.combat.SIZE.get(str(x.cls), "small")), 0.0))
		if rr > 0.0 and me.distance_to(x.p) < REACH and not g.blasts.hulk_at(x.p):
			_put(x.p, rr)

func _put(p: Vector2, r: float):
	n += 1
	var o := [p, r]
	for x in range(floori((p.x - r) / CELL), floori((p.x + r) / CELL) + 1):
		for y in range(floori((p.y - r) / CELL), floori((p.y + r) / CELL) + 1):
			var k := Vector2i(x, y)
			if grid.has(k):
				grid[k].append(o)
			else:
				grid[k] = [o]

func _at(p: Vector2) -> Array:
	return grid.get(Vector2i(floori(p.x / CELL), floori(p.y / CELL)), [])

## Where something solid stops a line from a to b, or INF. What a is already
## inside of doesn't count.
func stop(a: Vector2, b: Vector2) -> Vector2:
	if g.bfields.rocky():
		return g.bfields.stop(a, b)
	if n == 0:
		return Vector2.INF
	var d := a.distance_to(b)
	var way_ := (b - a) / maxf(0.001, d)
	var best := INF
	var steps := maxi(1, ceili(d / (CELL * 0.5)))
	for i in range(steps + 1):
		for o in _at(a.lerp(b, float(i) / steps)):
			var c: Vector2 = o[0]
			var rr: float = o[1]
			if a.distance_squared_to(c) < rr * rr:
				continue
			var q := Geometry2D.get_closest_point_to_segment(c, a, b)
			var miss := q.distance_squared_to(c)
			if miss < rr * rr:
				# how far along the line it goes in
				var l := (c - a).dot(way_) - sqrt(maxf(0.0, rr * rr - pow((c - a).dot(way_.orthogonal()), 2.0)))
				best = minf(best, clampf(l, 0.0, d))
		if best < INF:
			return a + way_ * best
	return Vector2.INF

# ------------------------------------------------------------------ hiding

## Nothing solid between p and you.
func open(p: Vector2) -> bool:
	return n == 0 or stop(p, g.S.player) == Vector2.INF

func _eye(s: Dictionary) -> Dictionary:
	var id := int(s.id)
	if not eyes.has(id):
		eyes[id] = {"look": -1.0, "sees": true, "since": 0.0, "lost": false, "at": g.S.player}
	var e: Dictionary = eyes[id]
	var now := float(g.time)
	if now >= float(e.look) or now < float(e.look) - 1.0:
		e.look = now + LOOK * (0.8 + 0.4 * fposmod(id * 0.618, 1.0))
		e.sees = off() or open(s.p)
		if e.sees:
			e.since = now
			e.at = g.S.player
			e.lost = false
		elif not e.lost and now - float(e.since) > LOST_T:
			e.lost = true
			stats.lost = int(stats.lost) + 1
		elif e.lost and (s.p.distance_to(e.at) < FOUND or now - float(e.since) > FORGET):
			e.lost = false       # it comes round the rock with a good idea where you went
			e.since = now
			e.at = g.S.player
	return e

func sees(s: Dictionary) -> bool:
	return n == 0 or bool(_eye(s).sees)

func lost(s: Dictionary) -> bool:
	return n > 0 and bool(_eye(s).lost)

## Where ship s thinks you are.
func aim_at(s: Dictionary) -> Vector2:
	return (_eye(s).at as Vector2) if lost(s) else g.S.player

# ---------------------------------------------------------------- steering

## Where to steer for `to` with a hull of radius r, round what is in the way.
func way(p: Vector2, to: Vector2, r: float) -> Vector2:
	if n == 0:
		return to
	var d := to - p
	var far := minf(d.length(), 200.0 + r)
	if far < 1.0:
		return to
	d = d.normalized()
	for i in range(4):
		for o in _at(p + d * far * i / 3.0):
			var c: Vector2 = (o[0] as Vector2) - p
			var rr: float = float(o[1]) + r + BERTH
			var on := c.dot(d)
			var aside := c.dot(d.orthogonal())
			if on < 0.0 or on > far + rr or absf(aside) > rr:
				continue
			return (o[0] as Vector2) + d.orthogonal() * (-1.0 if aside > 0.0 else 1.0) * (rr + 24.0)
	return to

func keep_out(p: Vector2, r: float) -> Vector2:
	if n == 0:
		return p
	for o in _at(p):
		var d: Vector2 = p - (o[0] as Vector2)
		var rr: float = float(o[1]) + r
		if d.length_squared() < rr * rr:
			p = (o[0] as Vector2) + (d.normalized() if d != Vector2.ZERO else Vector2.UP) * rr
	return p
