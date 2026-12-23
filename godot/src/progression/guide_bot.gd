extends RefCounted
## Glim, the lantern bot who shows a new pilot round (guided_start.gd, reached
## as g.guided.bot). It floats ahead of you to wherever the tutorial wants you
## next, waits when you hang back, and leaves a trail of lights on the floor.
## The rooms that can be toured draw it beside your own companion: home_base,
## hangar and exchange call g.guided.draw_bot(v, self).
##
## It finds the way with blocked(p, r), so it needs nothing from a room that
## a companion bot doesn't. The search is spread over frames (PER_FRAME).

const Machines := preload("res://src/art/machines.gd")

const MODEL := "vx_bot_glim"
const SPEED := 165.0             # faster than you walk, so it can lead
const LEAD := 74.0               # it stops this far ahead of you
const LOST := 230.0              # farther than this from you, it comes back
const PER_FRAME := 420           # cells looked at in a frame
const CELLS := 26000             # and in all before it settles for the closest it got
const STRAY := 90.0              # you are this far off the trail: a new one
const DOTS := 14
const COL := Color(0.45, 0.95, 1.0)
const DIRS := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(-1, -1)]

var g
var room = null
var goal := Vector2.INF
var path: PackedVector2Array = []
var p := Vector2.ZERO
var face := 0.0
var k := 0.0
var moving := false
var cheer := 0.0
var find := {}                   # the search under way
var again := 0.0
var short := false               # the way was shut (a lift door still closed): look again

func _init(game):
	g = game

func off():
	room = null
	path = []
	find = {}
	goal = Vector2.INF

## Lead the way to `to` in this room.
func lead(r, to: Vector2, dt: float):
	if r == null or to == Vector2.INF:
		off()
		return
	if not is_same(r, room):
		off()
		room = r
		beside()
	if to.distance_to(goal) > 6.0:
		goal = to
		_seek()
	step(dt)

func beside():
	var me: Vector2 = room.player.p
	for i in range(8):
		var q := me + Vector2.from_angle(float(room.player.face) + 0.8 + i * PI / 4.0) * 24.0
		if not room.blocked(q, 4.0):
			p = q
			return
	p = me

func step(dt: float):
	k += dt
	cheer = maxf(0.0, cheer - dt)
	again = maxf(0.0, again - dt)
	if not find.is_empty():
		_search(PER_FRAME if not g.smoke else CELLS)
	var me: Vector2 = room.player.p
	if int(room.get("riding") if room.get("riding") != null else -1) >= 0:      # aboard with you
		p = me + Vector2(18, 4)
		path = []
		find = {}
		short = true
		moving = false
		return
	if p.distance_to(me) > LOST:
		beside()
		_seek()
	elif short and find.is_empty() and again <= 0.0:
		_seek()
	elif not path.is_empty() and find.is_empty() and again <= 0.0 and _off(me) > STRAY:
		_seek()
	moving = false
	if not path.is_empty() and (p.distance_to(me) < LEAD or _behind(me)):
		var left := SPEED * dt
		while left > 0.0 and not path.is_empty():
			var d := path[0] - p
			if d.length() <= left:
				left -= d.length()
				p = path[0]
				path.remove_at(0)
			else:
				p += d.normalized() * left
				face = lerp_angle(face, d.angle(), minf(1.0, dt * 9.0))
				left = 0.0
		moving = true
	else:
		face = lerp_angle(face, (me - p).angle(), minf(1.0, dt * 5.0))

## You walked on past it: it catches up.
func _behind(me: Vector2) -> bool:
	return me.distance_to(goal) < p.distance_to(goal)

func _off(me: Vector2) -> float:
	var best := me.distance_to(p)
	for i in range(0, mini(path.size(), 40)):
		best = minf(best, me.distance_to(path[i]))
	return best

# --------------------------------------------------------------- the way

func _seek():
	again = 1.5
	var st := 12.0 if goal.distance_to(room.player.p) < 700.0 else 20.0
	find = {"from": room.player.p, "step": st, "prev": {Vector2i.ZERO: Vector2i.ZERO}, "cost": {Vector2i.ZERO: 0}, "done": {}, "open": {},
		"end": Vector2i(((goal - (room.player.p as Vector2)) / st).round()), "queue": {}, "f": 0, "top": 0, "best": Vector2i.ZERO, "near": 1 << 30}
	var f := _left(Vector2i.ZERO, find.end)
	find.queue[f] = [Vector2i.ZERO]
	find.f = f
	find.top = f

static func _left(a: Vector2i, b: Vector2i) -> int:
	var d := (b - a).abs()
	return 10 * maxi(d.x, d.y) + 4 * mini(d.x, d.y)

func _clear(c: Vector2i) -> bool:
	if not find.open.has(c):
		find.open[c] = not room.blocked((find.from as Vector2) + Vector2(c) * float(find.step), 6.0)
	return find.open[c]

## A* with its queue in buckets by length, `n` cells at a time.
func _search(n: int):
	var queue: Dictionary = find.queue
	var done: Dictionary = find.done
	var cost: Dictionary = find.cost
	var end: Vector2i = find.end
	while n > 0:
		if int(find.f) > int(find.top) or done.size() >= CELLS:
			_found(find.best)
			return
		if not queue.has(find.f) or (queue[find.f] as Array).is_empty():
			find.f += 1
			continue
		var c: Vector2i = queue[find.f].pop_back()
		if done.has(c):
			continue
		done[c] = true
		n -= 1
		var h := _left(c, end)
		if h < int(find.near):
			find.near = h
			find.best = c
			if h == 0:
				_found(c)
				return
		for d: Vector2i in DIRS:
			var q := c + d
			var to: int = int(cost[c]) + (10 if d.x == 0 or d.y == 0 else 14)
			if done.has(q) or to >= int(cost.get(q, 1 << 30)) or not _clear(q):
				continue
			if d.x != 0 and d.y != 0 and not (_clear(c + Vector2i(d.x, 0)) and _clear(c + Vector2i(0, d.y))):
				continue
			cost[q] = to
			find.prev[q] = c
			var nf := maxi(int(find.f), to + _left(q, end))
			if not queue.has(nf):
				queue[nf] = []
			queue[nf].append(q)
			find.top = maxi(int(find.top), nf)

func _found(c: Vector2i):
	var out: PackedVector2Array = []
	while c != Vector2i.ZERO:
		out.append((find.from as Vector2) + Vector2(c) * float(find.step))
		c = find.prev[c]
	out.reverse()
	# it is ahead of you already: it goes on from where it is
	var skip := 0
	for i in range(mini(out.size(), 30)):
		if out[i].distance_to(p) < 20.0:
			skip = i
	path = out.slice(skip)
	short = int(find.near) * float(find.step) / 10.0 > 90.0
	find = {}

# ---------------------------------------------------------------- looks

func hidden() -> bool:
	if room == null:
		return true
	var arr = room.get("arrive")
	var lau = room.get("launch")
	return (arr != null and float(arr) >= 0.0) or (lau != null and float(lau) >= 0.0)

func draw(v):
	if hidden() or not room.visible_at(p, 30.0, room.floor_z(p)):
		return
	var fz: float = room.floor_z(p)
	var order: float = room.char_order(p) if room.has_method("char_order") else p.y + 0.1
	var z := fz + 9.0 + sin(k * 2.4) * 1.6 + (absf(sin(cheer * PI * 2.0)) * 5.0 if cheer > 0.0 else 0.0)
	var pose := "cheer" if cheer > 0.0 else ("walk" if moving else ("look" if fposmod(k, 6.0) < 1.6 else ""))
	v.put(Machines.bot_pose(MODEL, pose, k), p, face, g.companions.DRAW_SCALE * 1.15, Color(0, 0, 0, 1), z, order)
	v.add_light(p, fz + 6.0, 62.0, Color(1.0, 0.86, 0.55), 0.95 + 0.15 * sin(k * 3.0))

## The trail: lights on the floor from Glim on towards the goal, running
## that way. ci is the tutorial's overlay (guided_start.gd Marker).
func draw_trail(ci: CanvasItem):
	if hidden() or path.is_empty():
		return
	var gap := 26.0
	var at := fposmod(k * 30.0, gap)
	var gone := 0.0
	var a := p
	var n := 0
	for q in path:
		var d := a.distance_to(q)
		while at <= gone + d and n < DOTS:
			var w := a.lerp(q, (at - gone) / maxf(d, 0.01))
			var s: Vector2 = room.to_screen(w, room.floor_z(w))
			var fade := 1.0 - float(n) / DOTS
			ci.draw_circle(s, 5.0, Color(COL, 0.16 * fade))
			ci.draw_circle(s, 2.4, Color(COL, 0.8 * fade))
			at += gap
			n += 1
		gone += d
		a = q
