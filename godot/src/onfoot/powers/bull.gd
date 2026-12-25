extends "res://src/onfoot/powers/power.gd"
## Minotaur: put your head down and run. Horns of light grow out in front of
## you; the first man they reach is carried on them until there is a wall
## behind him. Cover in the way goes flat. A little steering, no stopping but
## a roll, and your gun stays on your back until you have done.

const NAME := "Horn charge"
const DOES := "Charge through cover on horns of light and carry an enemy into the wall."
const COL := "#ff5a1c"
const COST := 60.0
const REGROW := 7.0
const FEED := 0.12
const WIND := 0.16               # s to put your head down
const RUN := {"t": 0.95, "v": 430.0, "turn": 1.7}
const FRONT := 0.3               # of a shot from the front that gets past the horns
const TOSS := {"dmg": 38.0, "push": 34.0, "down": 1.1}      # those the horns shove aside
const WALL := {"dmg": 135.0, "down": 2.2}
const THROW := {"dmg": 55.0, "far": 46.0, "down": 1.5}      # no wall came
const REACH := 26.0
const HEAD := 25.0               # how far ahead of you the carried one hangs
const PRINT_T := 1.4
const TAIL_T := 0.22             # s the horns take to go out

const HANDS := {"rh": Vector3(-9, 11, 14), "lh": Vector3(-9, -11, 14)}

var run := {}                    # {t, dir, hits, on: the one on the horns or null}
var tail := {}                   # the horns going out: {t, dir}
var prints: Array = []           # {p, a, t}
var step_n := 0.0
var bumps: Array = []            # where you hit a wall: {p, a, t}

func press():
	if not run.is_empty() or not m.spend(COST):
		return
	run = {"t": 0.0, "dir": s.aim, "hits": [], "on": null}
	tail = {}
	s.player.reload = 0.0
	s.player.burst_left = 0
	s.player.last_shot = s.t
	s.alert_near(s.player.p, s.hear_r() * 0.6)
	snd("gun_thump", -4.0)

func busy() -> bool:
	return not run.is_empty()

func held(aiming: bool) -> bool:
	return aiming and run.is_empty()

func away():
	if not run.is_empty():
		_end(false)

func pace() -> float:
	return 1.0 if run.is_empty() else 0.0

func guard(dmg: float, from: Vector2, air: bool) -> float:
	if run.is_empty() or air or absf(angle_difference((run.dir as Vector2).angle(), (from - s.player.p).angle())) > 1.2:
		return dmg
	s.sparks.append({"p": s.player.p + run.dir * 18.0, "t": 0.2, "col": m.col()})
	return dmg * FRONT

func pose() -> String:
	return "" if run.is_empty() else "act:pair:" + (Gait.pose(float(s.player.walk), true) if float(run.t) > WIND else "idle")

func step(dt: float):
	for l in [prints, bumps]:
		for q in l:
			q.t = float(q.t) + dt
	prints = prints.filter(func(q): return float(q.t) < PRINT_T)
	bumps = bumps.filter(func(q): return float(q.t) < 0.6)
	if not tail.is_empty():
		tail.t = float(tail.t) + dt
		if float(tail.t) > TAIL_T:
			tail = {}
	_ease(HANDS, dt, 16.0)
	if run.is_empty():
		return
	if float(s.player.roll) > 0.0:
		_end(false)
		return
	run.t = float(run.t) + dt
	run.dir = Vector2.from_angle(rotate_toward((run.dir as Vector2).angle(), s.aim.angle(), float(RUN.turn) * dt))
	s.player.face = (run.dir as Vector2).angle()
	if float(run.t) < WIND:
		return
	s.player.moving = true
	var left := float(RUN.v) * dt
	while left > 0.0 and not run.is_empty():           # never further than a wall is thick
		_go(minf(left, 6.0))
		left -= 6.0
	if not run.is_empty() and float(run.t) >= WIND + float(RUN.t):
		_end(false)

func _go(far: float):
	var dir: Vector2 = run.dir
	s.robots.smash(s.player.p + dir * 14.0, 12.0)
	var clear := go(dir * far)
	var e = run.on
	if e != null:
		if e.dead:
			run.on = null
		else:
			var at: Vector2 = s.player.p + dir * HEAD
			clear = clear and not s.blocked(at, 5.0) and s.los(s.player.p, at)
			if clear:
				e.p = at
				e.stagger = 0.3
				e.face = (-dir).angle()
	s.player.walk = float(s.player.walk) + far
	step_n += far
	if step_n > 24.0:
		step_n = 0.0
		var side := 5.0 if int(s.player.walk / 24.0) % 2 else -5.0
		prints.append({"p": s.player.p + dir.orthogonal() * side, "a": dir.angle(), "t": 0.0})
		s.acts.smoke(s.player.p - dir * 8.0, 1.0, 0.6, true)
		s.shake = maxf(s.shake, 0.18)
	_gore()
	if not clear and not run.is_empty():
		_end(true)

## Whoever the horns have reached.
func _gore():
	var dir: Vector2 = run.dir
	var n := 0
	for i in range(s.enemies.size()):
		var e: Dictionary = s.enemies[i]
		var d: Vector2 = e.p - s.player.p
		if not foe(e) or run.hits.has(i) or is_same(e, run.on) or d.length() > REACH + HitShape.girth(e, s.player.p) - HitShape.BODY or (d.length() > 10.0 and absf(angle_difference(dir.angle(), d.angle())) > 1.1) or not s.los(s.player.p, e.p):
			continue
		run.hits.append(i)
		n += 1
		s.shake = maxf(s.shake, 0.35)
		snd("break", -5.0)
		if not loose(e):
			hurt(e, WALL.dmg * 0.6, s.player.p)          # too heavy to carry: you stop dead
			load_gun(n)
			_end(false)
			return
		hurt(e, float(TOSS.dmg), s.player.p)
		if run.on == null and not e.dead and not s.flies(e) and not e.boss:
			run.on = e
			e.stagger = 0.3
			e.shield_down = s.SHIELD_DOWN
			continue
		var side := 1.0 if dir.cross(d) >= 0.0 else -1.0
		push(e, dir.orthogonal() * side * float(TOSS.push))
		floor_(e, float(TOSS.down), s.player.p)
	if not run.hits.has(-1) and s.wild_melee(REACH, 1.1, float(TOSS.dmg) * 2.0 * g.personal.dmg_mult()):
		run.hits.append(-1)
		n += 1
	load_gun(n)

func _end(wall: bool):
	var dir: Vector2 = run.dir
	var e = run.on
	run = {}
	tail = {"t": 0.0, "dir": dir}
	s.player.moving = false
	s.player.last_shot = s.t
	if wall:
		var at: Vector2 = s.player.p + dir * (HEAD if e != null else 10.0)
		bumps.append({"p": at, "a": dir.angle(), "t": 0.0})
		s.shake = maxf(s.shake, 0.85 if e != null else 0.4)
		snd("explode" if e != null else "break", -6.0)
		s.acts.chips(at, -dir, 16 if e != null else 7, 16.0, "vx_act_chip")
		for i in range(3):
			s.acts.smoke(at + dir.orthogonal() * (i - 1) * 12.0, 6.0, 1.0, true)
	if e == null or e.dead:
		return
	if not wall:
		push(e, dir * float(THROW.far))
	var k: Dictionary = WALL if wall else THROW
	floor_(e, float(k.down), e.p + dir * 20.0 if wall else s.player.p)      # off a wall they drop towards you
	hurt(e, float(k.dmg), s.player.p)
	load_gun(2 if wall else 1)

func draw(v):
	for q in prints:
		flat(v, "bull_print", q.p, float(q.a), 1.0, clampf(float(q.t) / PRINT_T, 0.0, 0.95), 0.3 * maxf(0.0, 1.0 - float(q.t) * 3.0))
	for q in bumps:
		var u := float(q.t) / 0.6
		var at := Vector3(q.p.x, q.p.y, s.ground_lift(q.p) + 16.0)
		light(v, "ring", at, Basis(Vector3(0, 0, 1), float(q.a)) * Basis(Vector3(0, 1, 0), PI * 0.5), q.p.y + 6.0, 0.25 + 0.75 * sqrt(u), clampf(u, 0.0, 0.95), 0.3)
		v.add_light(q.p, at.z, 110.0, m.col(), 2.0 * (1.0 - u))
	if run.is_empty() and tail.is_empty():
		return
	var dir: Vector2 = run.dir if not run.is_empty() else tail.dir
	var grow := clampf(float(run.t) / WIND, 0.0, 1.0) if not run.is_empty() else 1.0
	var melt := (1.0 - grow) * 0.8 if not run.is_empty() else clampf(float(tail.t) / TAIL_T, 0.0, 0.95)
	var p: Vector2 = s.player.p
	var w := Basis(Vector3(0, 0, 1), dir.angle())
	var z: float = s.ground_lift(p)
	var dip := 0.0 if run.is_empty() else 0.16 * sin(s.t * 22.0) * grow
	var c := Vector3(p.x, p.y, z + 20.0) + w * Vector3(10.0, 0, 0)
	light(v, "bull_head", c, w * Basis(Vector3(0, 1, 0), 0.12 + dip), order_at(v, c) + 0.01, lerpf(0.5, 1.0, grow), melt, 0.15)
	v.add_light(p + dir * 26.0, z + 20.0, 80.0, m.col(), 1.2 * (1.0 - melt))
	if run.is_empty() or s.acts.pose() != "":
		return
	if float(run.t) > WIND:                       # what the speed leaves behind you
		for i in range(1, 3):
			ghost(v, p - dir * 15.0 * i, dir.angle(), Gait.pose(float(s.player.walk) - 15.0 * i, true), 0.45 + 0.2 * i)
	arms(v)

func hints() -> Array:
	return [[g.controls.label("roll"), "Stop"]]

func ammo_text() -> String:
	return "CHARGING"

func tiles() -> Array:
	return [tile("Charge", "melee", busy())]
