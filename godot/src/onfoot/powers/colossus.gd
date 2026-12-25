extends "res://src/onfoot/powers/power.gd"
## Colossus: two fists of light as big as your chest. The melee key puts them
## on and takes them off.
##   fire     right, left, then both together
##   aim      hold them up in front of you: shots cost the meter, not you
##   reload   leap and slam the ground: everyone round you goes down

const NAME := "Giant fists"
const DOES := "Punch with fists of light, block behind them, or slam the ground and knock everyone round you flat."
const COL := "#ffa51f"
const COST := 50.0               # a slam
const REGROW := 5.0
const FEED := 0.10
const BLOCK := 0.8               # charge a point of damage takes off
const ARC := 1.1
## [dmg, s, reach, half arc, push, breaks guards]
const HITS := [[40.0, 0.40, 34.0, 0.9, 16.0, false], [40.0, 0.40, 34.0, 0.9, 16.0, false], [84.0, 0.70, 40.0, 1.2, 40.0, true]]
const LEAP := {"t": 0.42, "far": 70.0, "high": 26.0}
const SLAM := {"dmg": 72.0, "r": 96.0, "down": 1.9, "push": 26.0}
const RING_T := 0.5
const CRACK_T := 5.0

const REST := {"rh": Vector3(9, 11, 16), "lh": Vector3(9, -11, 16)}
const UP := {"rh": Vector3(12, 5, 21), "lh": Vector3(12, -5, 21)}
const RAISED := {"rh": Vector3(2, 9, 36), "lh": Vector3(2, -9, 36)}
const DOWN := {"rh": Vector3(12, 8, 7), "lh": Vector3(12, -8, 7)}

var out := false
var wake := 0.0
var block := false
var hit := 0.0
var cut := {}                    # {n, t, dur, hit}
var next := 0
var next_t := 0.0
var leap := {}                   # {t, dir, far}
var land_t := 9.0                # s since you came down
var slams: Array = []            # {p, t, a}

func press():
	if not leap.is_empty():
		return
	if out:
		away()
		s.player.cool = 0.2
	else:
		out = true
		wake = 0.0
		s.player.reload = 0.0
		s.player.burst_left = 0
		s.tricks.swapped()
	snd("equip", -6.0)

func busy() -> bool:
	return out

func away():
	out = false
	block = false
	cut = {}
	leap = {}

func held(aiming: bool) -> bool:
	if not out:
		return aiming
	block = aiming and cut.is_empty() and leap.is_empty() and m.charge > 1.0 and float(s.player.roll) <= 0.0
	return false

func attack() -> bool:
	if s.dead or float(s.player.roll) > 0.0 or not cut.is_empty() or not leap.is_empty():
		return false
	block = false
	cut = {"n": next, "t": 0.0, "dur": float(HITS[next][1]), "hit": false}
	s.player.last_shot = s.t
	snd("foot_whizz", -3.0)
	return true

func special():
	if not cut.is_empty() or not leap.is_empty() or float(s.player.roll) > 0.0 or not m.spend(COST):
		return
	block = false
	leap = {"t": 0.0, "dir": s.aim}
	s.player.last_shot = s.t
	snd("gun_thump", -6.0)

func guard(dmg: float, from: Vector2, air: bool) -> float:
	if not leap.is_empty():
		return dmg * 0.4
	if not block or absf(angle_difference(s.aim.angle(), (from - s.player.p).angle())) > ARC:
		return dmg
	hit = 1.0
	var stop := minf(dmg * (0.5 if air else 1.0), m.charge / BLOCK)
	m.charge -= stop * BLOCK
	s.sparks.append({"p": s.player.p + (from - s.player.p).normalized() * 16.0, "t": 0.2, "col": m.col()})
	snd("clamp", -7.0)
	return dmg - stop

func pace() -> float:
	if not leap.is_empty():
		return 0.0
	return 1.0 if not out else 0.55 if block else 0.7 if not cut.is_empty() else 1.0

func pose() -> String:
	return "" if not out else "act:pair:" + (Gait.pose(float(s.player.walk), true) if s.player.moving and leap.is_empty() else "idle")

func lift() -> float:
	return 0.0 if leap.is_empty() else sin(PI * minf(1.0, float(leap.t) / float(LEAP.t))) * float(LEAP.high)

func step(dt: float):
	hit = maxf(0.0, hit - dt * 5.0)
	wake = minf(1.0, wake + dt * 6.0) if out else 0.0
	land_t += dt
	for q in slams:
		q.t = float(q.t) + dt
	slams = slams.filter(func(q): return float(q.t) < CRACK_T)
	if float(s.player.roll) > 0.0:
		cut = {}
		block = false
	_step_cut(dt)
	if not leap.is_empty():
		leap.t = float(leap.t) + dt
		go(leap.dir * float(LEAP.far) / float(LEAP.t) * dt)
		if float(leap.t) >= float(LEAP.t):
			leap = {}
			_slam()
	var want := REST
	if not leap.is_empty():
		want = RAISED
	elif land_t < 0.25:
		want = DOWN
	elif not cut.is_empty():
		var u := float(cut.t) / float(cut.dur)
		var far := 25.0 if u > 0.22 and u < 0.65 else 0.0
		if int(cut.n) == 2:
			want = {"rh": Vector3(far, 6, 20), "lh": Vector3(far, -6, 20)}
		elif int(cut.n) == 0:
			want = {"rh": Vector3(far, 3, 20), "lh": Vector3(6, -10, 19)}
		else:
			want = {"rh": Vector3(6, 10, 19), "lh": Vector3(far, -3, 20)}
	elif block:
		want = UP
	_ease(want, dt, 34.0 if not cut.is_empty() or land_t < 0.25 else 18.0)

func _step_cut(dt: float):
	if cut.is_empty():
		next_t -= dt
		if next_t <= 0.0:
			next = 0
		return
	cut.t = float(cut.t) + dt
	var u := float(cut.t) / float(cut.dur)
	if not cut.hit and u >= 0.35:
		cut.hit = true
		var c: Array = HITS[int(cut.n)]
		load_gun(strike(float(c[0]), float(c[2]), float(c[3]), float(c[4]), bool(c[5]), []))
	if u >= 1.0:
		next = (int(cut.n) + 1) % 3
		next_t = 0.6
		cut = {}

func _slam():
	var p: Vector2 = s.player.p + s.aim * 10.0
	land_t = 0.0
	slams.append({"p": p, "t": 0.0, "a": s.rng.randf() * TAU})
	var n := 0
	for e in s.enemies:
		var d: Vector2 = e.p - p
		if not foe(e) or d.length() > float(SLAM.r) + HitShape.girth(e, p) - HitShape.BODY or not s.los(p, e.p):
			continue
		n += 1
		push(e, d.normalized() * float(SLAM.push))
		floor_(e, float(SLAM.down) * (0.5 if e.boss else 1.0), p)
		hurt(e, float(SLAM.dmg) * (1.0 - 0.4 * d.length() / float(SLAM.r)), p)
	s.wild_blast(p, float(SLAM.r), float(SLAM.dmg))
	load_gun(n)
	s.alert_near(p, s.hear_r())
	s.shake = maxf(s.shake, 0.8)
	snd("explode", -5.0)
	for i in range(8):
		s.acts.smoke(p + Vector2.from_angle(TAU * i / 8.0) * 26.0, 2.0, 1.0, true)
	s.acts.chips(p, Vector2.RIGHT, 8, 4.0, "vx_act_stone")
	s.acts.chips(p, Vector2.LEFT, 8, 4.0, "vx_act_stone")

func draw(v):
	for q in slams:
		var t := float(q.t)
		var fade := clampf((t - CRACK_T + 1.5) / 1.5, 0.0, 1.0)
		flat(v, "colossus_crack", q.p, float(q.a), 1.7, maxf(fade, clampf(1.0 - t * 12.0, 0.0, 1.0)), 0.4 * maxf(0.0, 1.0 - t))
		v.add_light(q.p, s.ground_lift(q.p) + 8.0, 120.0, m.col(), 2.4 * maxf(0.0, 1.0 - t * 2.0) + 0.35 * (1.0 - fade))
		if t < RING_T:
			var u := t / RING_T
			ring(v, q.p, lerpf(0.25, 1.0, 1.0 - (1.0 - u) * (1.0 - u)) * float(SLAM.r), clampf((u - 0.45) / 0.55, 0.0, 0.95), 0.2)
	if pose() == "" or s.acts.pose() != "":
		return
	var hands := arms(v)
	for i in range(2):
		var sd := 1.0 if i == 0 else -1.0
		var ha: Vector3 = hands[i][0]
		var d: Vector3 = hands[i][1]
		var w := way()
		var up := Vector3(0, 0, 1)
		if block:
			d = (w * Vector3(0.35, -sd * 0.25, 0.9)).normalized()       # held up, backs to the enemy
			up = w * Vector3(1, 0, -0.3)
		elif not cut.is_empty() or leap.is_empty():
			d = d.lerp(w * Vector3(1, 0, 0), 0.6).normalized()
		var b := axes(d, up)
		if sd < 0.0:
			b = Basis(b.x, -b.y, b.z)
		var c := ha + d * 5.0
		light(v, "colossus_fist", c, b, order_at(v, c) + 0.004, 1.0 + 0.12 * hit * float(block), 1.0 - wake, 0.18 + 0.25 * hit)
		v.add_light(Vector2(c.x, c.y), c.z, 46.0, m.col(), 0.5 * wake + 0.5 * hit)

func ammo_text() -> String:
	return "FISTS %d%%" % int(m.charge)

func hints() -> Array:
	return [[g.controls.label("ads"), "Block"], [g.controls.label("reload"), "Slam"]]

func tiles() -> Array:
	var a := tile("Fists", "melee", out)
	a.dim = false
	a.erase("cd")
	var b := tile("Slam", "melee")
	b.key = g.controls.label("reload") if out else ""
	return [a, b]
