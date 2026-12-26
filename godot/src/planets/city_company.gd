extends RefCounted
## People in the streets of a city or an outpost who stop to talk (surface.gd
## mingle; the circles they stand in are stations/circle.gd). Only the crowd
## that strolls about: nobody with a routine (city_day.gd), no guards. Not while
## there is a job in the streets (street_jobs.gd).

const Circle := preload("res://src/stations/circle.gd")
const Folk := preload("res://src/onfoot/folk.gd")
const Neighbours := preload("res://src/stations/neighbours.gd")
const Gait := preload("res://src/onfoot/gait.gd")
const CHAT := 0.3               # how often someone looks for company instead of strolling on
const FAR := 170.0              # and how far they go for it
const ALREADY := 0.42           # this many are in company when you arrive
const LATE := 14.0              # seconds to get there before they give up
const SECS := Vector2(18.0, 45.0)
const SPEED := 34.0

var s
var rng := RandomNumberGenerator.new()

func _init(scene):
	s = scene
	rng.seed = int(s.site.get("seed", 1)) ^ 0x2c19
	for n in s.npcs:                # somebody the map put against a wall stays out of it
		if s.blocked(n.p, 4.0):
			n["hemmed"] = true
	var free: Array = s.npcs.filter(_can)
	for n in free:
		if n.get("ring") != null or rng.randf() > ALREADY * 0.5:
			continue
		var near: Array = free.filter(func(m): return not is_same(m, n) and m.get("ring") == null and _same_street(m, n) and (m.p as Vector2).distance_to(n.p) < FAR * 1.5)
		near.sort_custom(func(a, b): return _worth(a, n) < _worth(b, n))
		var many := 1 + rng.randi() % 3
		for m in near.slice(0, many):
			var to := _place_by(n, m)
			if to != Vector2.INF:
				m.p = to
				m.to = to
				n["there"] = true
				m["there"] = true
				var secs := rng.randf_range(4.0, SECS.y)
				n["chat_t"] = secs
				m["chat_t"] = secs * rng.randf_range(0.7, 1.3)
				m.face = Circle.look_at(m)
				n.face = Circle.look_at(n)

func _can(n: Dictionary) -> bool:
	return str(n.model) == "folk" and not n.has("rt") and str(n.folk.job) != "officer" and not n.has("says") and not n.has("hemmed")

func _same_street(a: Dictionary, b: Dictionary) -> bool:
	return a.get("zone", Rect2()) == b.get("zone", Rect2()) and absf(s.ground_lift(a.p) - s.ground_lift(b.p)) < 1.0

## Nearest first; somebody of another people counts as nearer.
func _worth(m: Dictionary, n: Dictionary) -> float:
	return (m.p as Vector2).distance_to(n.p) * (1.0 if Neighbours.people(m.folk) == Neighbours.people(n.folk) else 0.4)

func _open(p: Vector2, from: Vector2) -> bool:
	return not s.blocked(p, 6.0) and not (s.fun != null and s.fun.taken(p)) and absf(s.ground_lift(p) - s.ground_lift(from)) < 0.5

## A place in m's company for n (n becomes one of them), or INF.
func _place_by(m: Dictionary, n: Dictionary) -> Vector2:
	if m.get("ring") != null:
		var i := Circle.gap(m.ring, func(p): return _open(p, m.p))
		if i < 0:
			return Vector2.INF
		var at := Circle.spot(m.ring, i)
		Circle.join(m.ring, n, i)
		return at
	var side := 1.0 if (n.p as Vector2).x >= (m.p as Vector2).x else -1.0
	for a in [0.0, 0.5, -0.5, PI]:
		var q: Vector2 = m.p + Vector2.from_angle(a) * Vector2(side, 1.0) * Circle.GAP
		if _open(q, m.p):
			Circle.open(m, n, q)
			return q
	return Vector2.INF

func _clear(a: Vector2, b: Vector2) -> bool:
	for i in range(1, int(a.distance_to(b) / 12.0) + 1):
		if s.blocked(a.move_toward(b, i * 12.0), 6.0):
			return false
	return true

## One step of n; true when they are with company, or on the way to it.
func step(n: Dictionary, dt: float) -> bool:
	n["hi"] = maxf(0.0, float(n.get("hi", 0.0)) - dt)
	if n.get("ring") == null:
		n["there"] = false
		if float(n.wait) > dt or not _can(n) or rng.randf() > CHAT or not _seek(n):
			return false
	n.chat_t = float(n.chat_t) - dt
	if float(n.chat_t) <= 0.0:
		Circle.leave(n)
		n.wait = rng.randf_range(0.2, 1.5)
		n.to = n.p
		return true
	if bool(n.there):
		n.face = Gait.turn(float(n.face), Circle.look_at(n), dt, 6.0)
		return true
	var d: Vector2 = n.to - (n.p as Vector2)
	if d.length() <= maxf(2.0, SPEED * dt):
		n.p = n.to
		Circle.arrive(n, rng.randf_range(SECS.x, SECS.y))
		return true
	var np: Vector2 = s.move(n.p, d.normalized() * SPEED * dt, 6.0)
	n.moving = np.distance_to(n.p) > 0.01
	n.walk = float(n.walk) + np.distance_to(n.p)
	n.face = Gait.turn(float(n.face), d.angle(), dt, 10.0)
	n.p = np
	return true

func _seek(n: Dictionary) -> bool:
	var best = null
	var bd := FAR
	for m in s.npcs:
		if absf((m.p as Vector2).x - (n.p as Vector2).x) > FAR or is_same(m, n) or not _can(m) or bool(m.moving):
			continue
		if m.get("ring") != null and (not bool(m.get("there", false)) or m.ring.who.size() >= Circle.MOST):
			continue
		var d := _worth(m, n)
		if d < bd and _same_street(m, n) and _clear(n.p, m.p):
			bd = d
			best = m
	if best == null:
		return false
	var alone: bool = best.get("ring") == null
	var to := _place_by(best, n)
	if to == Vector2.INF:
		return false
	if alone:                       # they wait for n
		best["there"] = true
		best["chat_t"] = LATE + 1.0
		best.to = best.p
	n.to = to
	n["there"] = false
	n["chat_t"] = LATE
	return true

## Their hands and head, for surface.gd to draw.
func arms(n: Dictionary) -> String:
	return Circle.arms(n, n.folk, s.t) if n.get("ring") != null and bool(n.there) else "-"

func turn(n: Dictionary) -> float:
	return Circle.turn(n, s.t)
