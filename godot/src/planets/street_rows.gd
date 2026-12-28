extends RefCounted
## What a city street gives you to move over in a contract (street_jobs.gd):
## things to vault, to slide in behind and to shoot over (onfoot/vault.gd,
## tuck.gd).
##
##   lower(s)          street furniture that was always there and is no higher
##                     than your chest (benches, barriers, crates) no longer
##                     stops a shot. Before the way finding is built.
##   lay(hub, ways)    planters, benches and market crates beside the ways a
##                     job is played along, a slide apart, left and right by
##                     turns. Never across a way: whoever walks it still can.
##
## Both are only here while the contract is, on dice of their own.

const T := 24.0
const GAP := 118.0               # from one to the next: a slide
const ROOM := 34.0               # clear before and behind each: a run up, a landing
const BY := 32.0                 # and past one end of it
const ENDS := 130.0              # none this near either end of a way
const MOST := 46                 # a job
const BODY := 11.0               # what a walker needs beside it
const SHOP := 74.0               # of a counter
## [model, footprint broadside to whoever goes north or south]
const PIECES := [["vx_int_low_street_0", Vector2(36, 15)], ["vx_int_low_street_0", Vector2(36, 15)], ["vx_int_low_street_1", Vector2(26, 19)], ["vx_int_low_street_1", Vector2(26, 19)], ["vx_city_bench", Vector2(38, 15)]]

static func height(s, pr: Array) -> float:
	var m = s.vox.sprite(pr[0])
	if m == null or not m.has("depth"):
		return 0.0
	return float(m.depth) * float(m.get("fine", 1.0)) * s.vox.VOXEL * float(pr[3])

static func lower(s) -> int:
	var low := {}
	for pr in s.props:
		if pr.size() < 6 or not pr[5] is Vector2 or pr[5] == Vector2.ZERO:
			continue
		var sz: Vector2 = pr[5]
		if minf(sz.x, sz.y) > s.vaults.DEEP - 14.0 or s.kiosks.any(func(k): return (k.p as Vector2).distance_to(pr[1]) < SHOP):
			continue
		var h := height(s, pr)
		if h >= s.vaults.FLAT and h <= s.vaults.HIGH:
			low[Rect2((pr[1] as Vector2) - sz * 0.5, sz)] = true
	var stay: Array = []
	var n := 0
	for r: Rect2 in s.solids:
		if low.has(r):
			s.covers.append(r)
			n += 1
		else:
			stay.append(r)
	s.solids = stay
	return n

## Returns how many it put down. unseen: none where you would see it appear.
static func lay(hub, ways: Array, most := MOST, unseen := false) -> int:
	var s = hub.s
	var dice := RandomNumberGenerator.new()
	dice.seed = hash([int(hub.m.seed), "street rows", s.covers.size()])
	var keep: Array = []             # [p, how near]
	for a in hub.people:
		keep.append([a.p, 30.0])
	for l in (hub.job.ledges if "ledges" in hub.job else []):
		keep.append([l.p, 60.0])
		keep.append([l.q, 60.0])
	if "ways" in hub.job:
		for w in hub.job.ways:
			for l in w.ledges:
				keep.append([l.p, 60.0])
				keep.append([l.q, 60.0])
	for k in s.kiosks:
		keep.append([k.p, SHOP])
	for k in s.map.stops:
		keep.append([s.map.stops[k], 90.0])
	keep.append([s.player.p, 60.0])
	keep.append([s.ramp_p, 90.0])
	var n := 0
	var laid: Array = []
	for w: Array in ways:
		var long := 0.0
		for i in range(1, w.size()):
			long += (w[i - 1] as Vector2).distance_to(w[i])
		var gone := 0.0
		var due := ENDS
		var sg := 1.0 if dice.randf() < 0.5 else -1.0
		for i in range(1, w.size()):
			var a: Vector2 = w[i - 1]
			var d: Vector2 = (w[i] as Vector2) - a
			var u := d.normalized()
			while due < gone + d.length() and due < long - ENDS and n < most:
				var at := a + u * (due - gone)
				due += GAP * 0.25              # tried again a little further on, until one fits
				if laid.any(func(q): return at.distance_to(q) < GAP) or unseen and s.visible_at(at, 90.0):
					continue
				var side := Vector2(1, 0) if absf(u.y) >= absf(u.x) else Vector2(0, 1)
				for off in [sg * 32.0, -sg * 32.0, sg * 46.0, -sg * 46.0, sg * 64.0]:
					if _put(hub, at + side * off, side.x > 0.0, ways, keep, dice):
						laid.append(at)
						n += 1
						sg = -signf(off)
						if dice.randf() < 0.45 and _put(hub, at + side * -signf(off) * dice.randf_range(90, 140), side.x > 0.0, ways, keep, dice):
							n += 1
						break
			gone += d.length()
	if n > 0:
		s.sort_low()
	return n

static func _put(hub, p: Vector2, tall: bool, ways: Array, keep: Array, dice: RandomNumberGenerator) -> bool:
	var s = hub.s
	var pc: Array = PIECES[dice.randi() % PIECES.size()]
	var sz: Vector2 = pc[1] if tall else Vector2(pc[1].y, pc[1].x)
	var box := Rect2(p - sz * 0.5, sz)
	if keep.any(func(q): return (q[0] as Vector2).distance_to(p) < float(q[1])) or not _fits(s, hub.nav, p, sz, Vector2(0, 1) if tall else Vector2(1, 0)):
		return false
	var wide := box.grow(BODY)
	for w: Array in ways:
		for i in range(1, w.size()):
			if crosses(wide, w[i - 1], w[i]):
				return false
	if not hub.nav.add(box, true):
		return false
	s.covers.append(box)
	s.props.append([pc[0], p, 0.0 if tall else PI * 0.5, 1.0, 0, sz])
	for q in s.npcs:
		if box.grow(8.0).has_point(q.p):
			q.p = s.clear_spot(q.p)
			q.to = q.p
	return true

static func crosses(r: Rect2, a: Vector2, b: Vector2) -> bool:
	if r.has_point(a) or r.has_point(b):
		return true
	var c := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	for i in range(4):
		if Geometry2D.segment_intersects_segment(a, b, c[i], c[(i + 1) % 4]) != null:
			return true
	return false

## Level, open floor under it, before it, behind it and past one end.
static func _fits(s, nav, p: Vector2, sz: Vector2, u: Vector2) -> bool:
	var side := Vector2(u.y, u.x)
	var half := sz * 0.5
	var l: int = nav.level(p)
	var a := sz.dot(side) * 0.5
	var run := sz.dot(u) * 0.5 + ROOM
	var near := Rect2(p - half, sz).grow(13.0).expand(p + u * run).expand(p - u * run)
	for q: Rect2 in s.low_near(p):
		if q.intersects(near):
			return false
	var free := func(q: Vector2) -> bool:
		return nav.is_floor(q) and nav.level(q) == l and not s.blocked(q, 7.0)
	for k in [-run, -run * 0.5, run * 0.5, run]:
		for j in [-0.8, 0.0, 0.8]:
			if not free.call(p + u * float(k) + side * a * float(j)):
				return false
	for q in [p, p + side * a, p - side * a]:
		if not nav.is_floor(q) or nav.level(q) != l:
			return false
	for sg in [-1.0, 1.0]:
		if free.call(p + side * sg * (a + BY * 0.5)) and free.call(p + side * sg * (a + BY)):
			return true
	return false
