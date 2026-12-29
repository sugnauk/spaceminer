extends RefCounted
## A drone race: the rules, with no picture. Where the course goes is
## race_courses.gd, what the race looks like race_table.gd, your drone race_kit.gd.
##
## You say which way to go (a direction, as on foot), and hold boost or brake.
## Height takes care of itself. What there is to be good at:
##   gates    each stands off to one side of the lane. Missing one costs you speed; through the
##            middle of one gives some boost
##   drift    brake while you turn: it swings round tighter and gives boost
##   tow      close behind another drone you go faster and gain boost
##   rings    small, off the best line, with a lot of boost
##   traffic  things that cross the lane; hitting anything costs speed
## Everybody flies by the same rules; the others only steer by drive().

const STEP := 12.0               # world units between two points of a lane
const TOP := 300.0               # world units a second, a plain drone
const PULL := 1.9                # how fast it gets there, a second
const TURN := 3.1                # radians a second
const GRIP := 4.2                # how fast it goes where it points
const WIDE := 11.0               # half a drone
const OPEN := 33.0               # half a gate's opening
const POST := 13.0               # and what stands beside that
const CLEAN := 13.0              # this near a gate's middle is clean
const RING := 17.0
const BURN := 0.42               # boost used a second
const KICK := 1.38               # what boost does to the top speed
const TOW := 120.0               # this far behind another one it pulls you along
const GIVE := {"gate": 0.1, "ring": 0.34, "drift": 0.34, "tow": 0.16}
const COUNT := 3.0
const LAUNCH := 0.3              # boost pressed within this of the start: a flying one
const LATE := 40.0               # s after the first the rest are counted in

var course: Dictionary           # race_courses.gd: {way, dir, half, gates, rings, things, laps}
var racers: Array = []
var t := -COUNT
var heard: Array = []            # [what, racer] since it was last looked at
var rng := RandomNumberGenerator.new()
var over := false

## fly: a drone's numbers (race_kit.gd numbers()); who: anything of yours to know it by.
func add(who: Dictionary, fly: Dictionary, skill := -1.0):
	var i := racers.size()
	var n: int = course.way.size()
	var at := posmod(-4 - 3 * (i / 2), n)
	var side := (-1.0 if i % 2 == 0 else 1.0) * minf(24.0, course.half * 0.4)
	racers.append({"who": who, "fly": fly, "skill": skill, "i": at, "lap": 0, "from": -1, "gate": 0, "p": place(at, side), "a": (course.dir[at] as Vector2).angle(), "v": Vector2.ZERO,
		"tank": 0.35, "boost": false, "drift": 0.0, "slide": 0.0, "slow": 0.0, "push": 0.0, "tow": false, "hit": 0.0, "lap_t": 0.0, "laps": [], "done": -1.0, "rank": i + 1, "got": {}, "bend": 0.0,
		"side": side, "wave": rng.randf() * TAU, "missed": 0, "clean": 0, "bumps": 0})
	racers[-1].from = 0

func place(i: int, side: float) -> Vector2:
	var n: int = course.way.size()
	var d: Vector2 = course.dir[posmod(i, n)]
	return course.way[posmod(i, n)] + Vector2(-d.y, d.x) * side

## How far round somebody is, in points of the lane, all laps together.
func along(r: Dictionary) -> int:
	var n: int = course.way.size()
	return int(r.lap) * n + int(r.i) - (n if not r.has("off") else 0)

## How far beside the middle of the lane p is, at its point i.
func beside(i: int, p: Vector2) -> float:
	var d: Vector2 = course.dir[i]
	return (p - (course.way[i] as Vector2)).dot(Vector2(-d.y, d.x))

## The things that cross the lane, where they are at a moment: [{p, r, v, model}]
func things(at: float) -> Array:
	return course.things.map(func(q):
		var u := sin(at * TAU / float(q.every) + float(q.off))
		return {"p": place(int(q.i), u * float(q.reach)), "r": float(q.r), "model": str(q.model), "way": signf(cos(at * TAU / float(q.every) + float(q.off))), "i": int(q.i)})

## want: which way the first racer (you) goes, up to 1 long.
func step(dt: float, want: Vector2, boost: bool, brake: bool):
	if over:
		return
	var was := t
	t += dt
	if t < 0.0:
		if ceilf(-was) != ceilf(-t):
			heard.append(["count", 0])
		return
	if was < 0.0:
		heard.append(["go", 0])
	var cross := things(t)
	for k in range(racers.size()):
		var r: Dictionary = racers[k]
		if r.skill >= 0.0 or r.done >= 0.0:
			var m := drive(r, cross)
			_fly(k, dt, m[0], m[1], m[2], cross)
		else:
			_fly(k, dt, want, boost, brake, cross)
	for a in range(racers.size()):
		for b in range(a + 1, racers.size()):
			_shove(racers[a], racers[b], a, b)
	var l: Array = racers.duplicate()
	l.sort_custom(func(a, b): return a.done < b.done if a.done >= 0.0 and b.done >= 0.0 else (a.done >= 0.0 if (a.done >= 0.0) != (b.done >= 0.0) else along(a) > along(b)))
	for k in range(l.size()):
		l[k].rank = k + 1
	if l[-1].done >= 0.0 or l[0].done >= 0.0 and t > l[0].done + LATE:
		over = true

func _fly(k: int, dt: float, want: Vector2, boost: bool, brake: bool, cross: Array):
	var r: Dictionary = racers[k]
	var fly: Dictionary = r.fly
	var w := want.limit_length(1.0)
	var turn := 0.0
	if w.length() > 0.15:
		turn = wrapf(w.angle() - float(r.a), -PI, PI)
	var speed: float = r.v.length()
	var sliding: bool = brake and speed > TOP * 0.35 and absf(turn) > 0.22
	var rate: float = TURN * fly.turn * (1.75 if sliding else 1.0)
	var go := clampf(turn, -rate * dt, rate * dt)
	r.a = wrapf(r.a + go, -PI, PI)
	r.bend = lerpf(r.bend, clampf(go / maxf(dt, 0.001) / TURN, -1.5, 1.5), minf(1.0, dt * 9.0))
	# boost: at the very start it throws you off the line
	if boost and not r.boost:
		if t < LAUNCH and not r.got.has("launch"):
			r.got.launch = true
			r.push = 0.7
			heard.append(["launch", k])
		elif r.tank > 0.08:
			heard.append(["boost", k])
	r.boost = boost and r.tank > (0.0 if r.boost else 0.08)
	if r.boost:
		r.tank = maxf(0.0, r.tank - BURN / fly.tank * dt)
	# the pull of whoever is just ahead
	r.tow = false
	for o in racers:
		if not is_same(o, r) and speed > TOP * 0.5:
			var q: Vector2 = o.p - r.p
			if q.length() < TOW and q.length() > WIDE * 2.0 and absf(q.angle_to(r.v)) < 0.3 and o.v.dot(r.v) > 0.0:
				r.tow = true
	if r.tow:
		r.tank = minf(1.0, r.tank + GIVE.tow * dt)
	if sliding:
		r.slide += dt
		r.drift = minf(1.0, r.drift + dt)
		r.tank = minf(1.0, r.tank + GIVE.drift * dt * minf(1.0, absf(turn)))
	else:
		if r.slide > 0.45:           # out of a long one with a push
			r.push = maxf(r.push, 0.35)
			heard.append(["drift", k])
		r.slide = 0.0
		r.drift = maxf(0.0, r.drift - dt * 4.0)
	var top: float = TOP * fly.top * w.length()
	if r.boost or r.push > 0.0:
		top = TOP * fly.top * KICK
	if r.tow:
		top *= 1.07
	if r.slow > 0.0:
		top *= 0.55
	if brake:
		top *= 0.8 if sliding else 0.4
	if r.skill >= 0.0:
		top *= lerpf(0.86, 1.0, r.skill)
	r.push = maxf(0.0, r.push - dt)
	r.slow = maxf(0.0, r.slow - dt)
	r.hit = maxf(0.0, r.hit - dt)
	var ahead := Vector2.from_angle(r.a)
	var pull: float = PULL * fly.pull * (1.9 if r.boost or r.push > 0.0 else 1.0) * (1.5 if speed > top else 1.0)
	var on: float = r.v.dot(ahead)
	var off: Vector2 = r.v - ahead * on
	on = lerpf(on, top, 1.0 - exp(-pull * dt))
	off *= exp(-GRIP * fly.grip * (0.42 if sliding else 1.0) * dt)
	r.v = ahead * on + off
	var before: Vector2 = r.p
	r.p += r.v * dt
	_keep(k, before)
	for q in cross:
		if r.hit <= 0.0 and r.p.distance_to(q.p) < q.r + WIDE:
			var away: Vector2 = (r.p - q.p).normalized()
			r.v = r.v * 0.35 + away * 120.0
			_bump(k)

func _bump(k: int):
	var r: Dictionary = racers[k]
	r.hit = 0.6
	r.boost = false
	r.bumps += 1
	heard.append(["bump", k])

## Stay in the lane, know where you are in it, and go through what stands there.
func _keep(k: int, _before: Vector2):
	var r: Dictionary = racers[k]
	var n: int = course.way.size()
	var i: int = r.i
	for s in range(8):               # the point nearest to it, a few on or back
		if (course.way[(i + 1) % n] as Vector2).distance_squared_to(r.p) < (course.way[i] as Vector2).distance_squared_to(r.p):
			i = (i + 1) % n
		else:
			break
	if i == r.i:
		for s in range(8):
			if (course.way[posmod(i - 1, n)] as Vector2).distance_squared_to(r.p) < (course.way[i] as Vector2).distance_squared_to(r.p):
				i = posmod(i - 1, n)
			else:
				break
	var side := beside(i, r.p)
	var d: Vector2 = course.dir[i]
	var wide: float = course.half - WIDE
	if absf(side) > wide:
		var out := Vector2(-d.y, d.x) * signf(side)
		r.p -= out * (absf(side) - wide)
		var into: float = r.v.dot(out)
		if into > 0.0:
			r.v -= out * into * 1.25
			if into > 70.0 and r.hit <= 0.0:
				r.v *= 0.72
				_bump(k)
		side = clampf(side, -wide, wide)
	r.side = side
	var on := posmod(i - int(r.i) + n / 2, n) - n / 2
	if on < 0:                       # back over the line and you have the lap to do again
		if int(r.i) + on < 0 and r.has("off"):
			r.lap -= 1
			if r.lap < 0:
				r.lap = 0
				r.erase("off")
		r.i = i
		return
	for s in range(1, on + 1):
		var at := (int(r.i) + s) % n
		if at == 0:
			_line(k)
		_pass(k, at, side)
	r.i = i

## Over the start: the first time it only begins.
func _line(k: int):
	var r: Dictionary = racers[k]
	if not r.has("off"):
		r.off = true
		return
	r.lap += 1
	if r.lap <= r.laps.size() or r.done >= 0.0:
		return
	r.laps.append(t - r.lap_t)
	r.lap_t = t
	if r.lap >= int(course.laps):
		r.done = t
		heard.append(["done", k])
	else:
		heard.append(["lap", k])

func _pass(k: int, at: int, side: float):
	var r: Dictionary = racers[k]
	var key: int = r.lap * 100000 + at
	for q in course.gates:
		if int(q.i) != at or r.got.has(key) or not r.has("off"):
			continue
		r.got[key] = true
		var off := absf(side - float(q.side))
		if off < CLEAN:
			r.tank = minf(1.0, r.tank + GIVE.gate)
			r.clean += 1
			heard.append(["clean", k])
		elif off < OPEN - WIDE * 0.5:
			heard.append(["gate", k])
		elif off < OPEN + POST:          # the frame
			r.v *= 0.45
			_bump(k)
		else:
			r.slow = 1.1
			r.missed += 1
			heard.append(["miss", k])
	for q in course.rings:
		if int(q.i) == at and not r.got.has(key) and absf(side - float(q.side)) < RING:
			r.got[key] = true
			r.tank = minf(1.0, r.tank + GIVE.ring)
			heard.append(["ring", k])

func _shove(a: Dictionary, b: Dictionary, ka: int, kb: int):
	var q: Vector2 = b.p - a.p
	var d := q.length()
	if d >= WIDE * 2.0 or d < 0.01:
		return
	var way := q / d
	a.p -= way * (WIDE * 2.0 - d) * 0.5
	b.p += way * (WIDE * 2.0 - d) * 0.5
	var into: float = (a.v - b.v).dot(way)
	if into > 0.0:
		a.v -= way * into * 0.8
		b.v += way * into * 0.8
		if into > 60.0 and (ka == 0 or kb == 0):
			heard.append(["knock", 0])

## The next gate somebody has to go through (its row), n of them on.
func next_gate(r: Dictionary, on := 0) -> Dictionary:
	var l: Array = course.gates
	for j in range(l.size()):
		if int(l[j].i) > int(r.i) and r.has("off"):
			return l[(j + on) % l.size()]
	return l[on % l.size()]

## How the others fly (and you, once you are home): [which way, boost, brake].
func drive(r: Dictionary, cross: Array) -> Array:
	var n: int = course.way.size()
	var skill: float = 0.5 if r.skill < 0.0 else r.skill
	var ahead := clampi(int(r.v.length() * 0.36 / STEP), 4, 12)
	var q := next_gate(r)
	var gap := posmod(int(q.i) - int(r.i), n)
	var sway := sin(t * 0.9 + r.wave) * lerpf(17.0, 4.0, skill)
	var side: float = float(q.side) + sway if gap < 34 else sway * 1.5
	if gap > ahead and gap < 34:
		side = lerpf(r.side, side, clampf(float(ahead) / maxf(1.0, gap) * 1.7, 0.0, 1.0))
	var to := place(int(r.i) + ahead, clampf(side, -course.half + 18.0, course.half - 18.0))
	if gap <= ahead:                 # hold the line until it is through
		to = place(int(q.i) + 3, float(q.side) + sway)
	for c in cross:
		var away := posmod(int(c.i) - int(r.i), n)
		if away > 0 and away < 16 and to.distance_to(c.p) < c.r + 34.0 and gap > away:
			to += (to - c.p).normalized() * 46.0 * skill
	var want: Vector2 = (to - r.p).normalized()
	var turn := absf(wrapf(want.angle() - r.a, -PI, PI))
	var bend := absf((course.dir[int(r.i)] as Vector2).angle_to(course.dir[(int(r.i) + 18) % n]))
	return [want, r.done < 0.0 and turn < 0.3 and bend < 0.55 and r.tank > lerpf(0.75, 0.3, skill) or r.boost and turn < 0.5 and r.done < 0.0, turn > 0.95 and r.v.length() > TOP * 0.6]
