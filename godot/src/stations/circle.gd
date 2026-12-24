extends RefCounted
## People who have stopped to talk: two to four of them round one spot. Shared by
## the stations' crowds (station_crowd.gd) and the streets of cities and
## outposts (planets/city_company.gd), which walk people there and time them.
##
## A person in one has n.ring, the circle: {who: [people], mid, dir}, n.seat,
## their place in it, and n.talk, the next one round (crowd_talk.gd lets that
## one answer). They come and go one at a time; the last one left is free.

const Folk := preload("res://src/onfoot/folk.gd")
const MOST := 4
const GAP := 20.0               # between the first two
## Each place: how far round from the first one, and how far from the middle.
const SEATS := [[0.0, 10.0], [PI, 10.0], [PI * 0.5, 11.5], [-PI * 0.5, 11.5]]
const TURN := 3.6               # seconds one of them speaks
const HI := 1.3                 # a wave to those already there

## Two people: m stays where they are, n will stand at `to`.
static func open(m: Dictionary, n: Dictionary, to: Vector2) -> Dictionary:
	var mid := ((m.p as Vector2) + to) * 0.5
	var c := {"who": [], "mid": mid, "dir": ((m.p as Vector2) - mid).angle()}
	_add(c, m, 0)
	_add(c, n, 1)
	return c

static func spot(c: Dictionary, i: int) -> Vector2:
	return (c.mid as Vector2) + Vector2.from_angle(float(c.dir) + float(SEATS[i][0])) * float(SEATS[i][1])

## A place nobody has where `clear` (a point) says yes, or -1.
static func gap(c: Dictionary, clear: Callable) -> int:
	if c.who.size() >= MOST:
		return -1
	for i in range(MOST):
		if not c.who.any(func(m): return int(m.seat) == i) and clear.call(spot(c, i)):
			return i
	return -1

static func join(c: Dictionary, n: Dictionary, i: int):
	_add(c, n, i)

static func _add(c: Dictionary, n: Dictionary, i: int):
	n["ring"] = c
	n["seat"] = i
	c.who.append(n)
	_link(c)

## Everyone's neighbour, going round.
static func _link(c: Dictionary):
	for i in range(c.who.size()):
		c.who[i]["talk"] = c.who[(i + 1) % c.who.size()] if c.who.size() > 1 else null

static func leave(n: Dictionary):
	var c = n.get("ring")
	n["ring"] = null
	n["talk"] = null
	if c == null:
		return
	for i in range(c.who.size()):
		if is_same(c.who[i], n):
			c.who.remove_at(i)
			break
	_link(c)
	if c.who.size() == 1:
		c.who[0]["chat_t"] = 0.0
		leave(c.who[0])

## Is anybody standing there with n yet?
static func met(n: Dictionary) -> bool:
	return n.ring.who.any(func(m): return not is_same(m, n) and bool(m.get("there", false)))

## n has got there: a wave, and whoever stood waiting stays for the talk.
static func arrive(n: Dictionary, secs: float):
	n["there"] = true
	n["hi"] = HI
	for m in n.ring.who:
		if not is_same(m, n) and bool(m.get("there", false)):
			m["hi"] = HI * 0.7
			m["chat_t"] = clampf(float(m.chat_t), secs * 0.5, secs * 1.3)
	n["chat_t"] = secs

## Who has the floor at time t: one of those who are there.
static func speaker(c: Dictionary, t: float) -> Dictionary:
	var l: Array = c.who.filter(func(m): return bool(m.get("there", false)))
	if l.is_empty():
		return {}
	return l[posmod(hash([int(t / TURN), int((c.mid as Vector2).x)]), l.size())]

static func look_at(n: Dictionary) -> float:
	var c: Dictionary = n.ring
	var to: Vector2 = c.mid if met(n) else (n.talk.p if n.get("talk") != null else c.mid)
	return (to - (n.p as Vector2)).angle()

## Their hands: the one who speaks uses them, the others listen.
static func arms(n: Dictionary, who: Dictionary, t: float) -> String:
	if float(n.get("hi", 0.0)) > 0.0:
		return "wave%d" % (int(float(n.hi) * 5.0) % 2)
	if not met(n):
		return Folk.doing(who, "idle", t)
	if is_same(speaker(n.ring, t), n):
		return "talk%d" % (int(Folk.dice(who, int(t * 1.7) + 900) * 2.0))
	return Folk.doing(who, "watch", t)

## Their head: towards whoever is speaking; the speaker looks round the others.
static func turn(n: Dictionary, t: float) -> float:
	var s := speaker(n.ring, t)
	if is_same(s, n):
		s = n.talk if n.get("talk") != null else {}
	return 0.0 if s.is_empty() else Folk.toward(n.p, float(n.face), s.p) * 0.8
