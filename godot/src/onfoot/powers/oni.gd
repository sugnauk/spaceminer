extends "res://src/onfoot/powers/power.gd"
## Oni: anger. Your gun's hits and above all the enemies you put down fill the
## meter; full, the melee key lets it out. For some seconds you have burning
## claws in place of the gun, move faster and take less, and everyone you put
## down keeps it going.
##   fire or strike   right, left, both; whoever is hit burns
##   reload           leap at them

const NAME := "Rage"
const DOES := "Kills fill your rage. Let it out for burning claws, more speed and less hurt, and every kill makes it last longer."
const COL := "#ff3040"
const COST := 100.0
const REGROW := 3.5
const FEED := 0.12
const KILL := 22.0               # of the meter
const RAGE := {"t": 8.0, "kill": 1.6, "pace": 1.22, "hurt": 0.7}
const BURN := 14.0               # a second, for gun_tricks.gd BURN_T
## [dmg, s, reach, half arc, push, breaks guards]
const HITS := [[44.0, 0.27, 36.0, 1.1, 6.0, false], [44.0, 0.27, 36.0, 1.1, 6.0, false], [72.0, 0.40, 42.0, 1.4, 22.0, true]]
const LEAP := {"t": 0.24, "far": 125.0, "cost": 0.8, "high": 14.0}
const SWIPE_T := 0.22

const REST := {"rh": Vector3(7, 13, 13), "lh": Vector3(7, -13, 13)}
const BACK := {"rh": Vector3(1, 15, 27), "lh": Vector3(1, -15, 27)}

var rage := 0.0                  # s left
var wake := 0.0
var cut := {}                    # {n, t, dur, hit}
var next := 0
var next_t := 0.0
var leap := {}                   # {t, dir}
var swipes: Array = []           # {t, side, a}
var roar := 9.0                  # s since it was let out

func press():
	if rage > 0.0:
		attack()
		return
	if not m.spend(COST):
		return
	rage = float(RAGE.t)
	wake = 0.0
	roar = 0.0
	s.player.reload = 0.0
	s.player.burst_left = 0
	s.tricks.swapped()
	s.shake = maxf(s.shake, 0.6)
	s.alert_near(s.player.p, s.hear_r() * 0.6)
	snd("explode", -8.0)
	snd("pulse", -2.0)
	for e in s.enemies:                     # those beside you catch it at once
		if foe(e) and e.p.distance_to(s.player.p) < 60.0 and s.los(s.player.p, e.p):
			s.tricks.light(e, BURN)

## You put someone down.
func kill(_e: Dictionary):
	if rage > 0.0:
		rage = minf(float(RAGE.t), rage + float(RAGE.kill))
	else:
		m.charge = minf(m.FULL, m.charge + KILL)

func busy() -> bool:
	return rage > 0.0

func off():
	rage = 0.0
	cut = {}
	leap = {}

func held(aiming: bool) -> bool:
	return aiming and rage <= 0.0

func attack() -> bool:
	if s.dead or float(s.player.roll) > 0.0 or not cut.is_empty() or not leap.is_empty():
		return false
	cut = {"n": next, "t": 0.0, "dur": float(HITS[next][1]), "hit": false}
	s.player.last_shot = s.t
	snd("foot_whizz", -3.0)
	return true

func special():
	if not leap.is_empty() or float(s.player.roll) > 0.0 or rage < float(LEAP.cost):
		return
	rage -= float(LEAP.cost)
	cut = {}
	leap = {"t": 0.0, "dir": s.aim}
	s.player.last_shot = s.t
	snd("gun_thump", -8.0)

func guard(dmg: float, _from: Vector2, _air: bool) -> float:
	return dmg if rage <= 0.0 else dmg * float(RAGE.hurt)

func pace() -> float:
	return 1.0 if rage <= 0.0 else 0.0 if not leap.is_empty() else float(RAGE.pace)

func pose() -> String:
	return "" if rage <= 0.0 else "act:pair:" + (Gait.pose(float(s.player.walk), true) if s.player.moving and leap.is_empty() else "idle")

func lift() -> float:
	return 0.0 if leap.is_empty() else sin(PI * minf(1.0, float(leap.t) / float(LEAP.t))) * float(LEAP.high)

func step(dt: float):
	roar += dt
	for q in swipes:
		q.t = float(q.t) + dt
	swipes = swipes.filter(func(q): return float(q.t) < SWIPE_T)
	if rage <= 0.0:
		return
	rage = maxf(0.0, rage - dt)
	m.charge = 100.0 * rage / float(RAGE.t)
	wake = minf(1.0, wake + dt * 5.0)
	if rage <= 0.0:
		off()
		snd("equip", -8.0)
		return
	if float(s.player.roll) > 0.0:
		cut = {}
		leap = {}
	if not leap.is_empty():
		leap.t = float(leap.t) + dt
		var clear := go(leap.dir * float(LEAP.far) / float(LEAP.t) * dt)
		var near: bool = s.enemies.any(func(e): return foe(e) and e.p.distance_to(s.player.p + leap.dir * 10.0) < 20.0)
		if float(leap.t) >= float(LEAP.t) or not clear or near:
			leap = {}
			next = 2
			attack()
	_step_cut(dt)
	var want := REST
	if not leap.is_empty():
		want = BACK
	elif not cut.is_empty():
		var u := float(cut.t) / float(cut.dur)
		var a: Dictionary = BACK if u < 0.25 else {"rh": Vector3(22, -4, 15), "lh": Vector3(22, 4, 15)}
		want = {"rh": a.rh if int(cut.n) != 1 else REST.rh, "lh": a.lh if int(cut.n) != 0 else REST.lh}
	_ease(want, dt, 32.0 if not cut.is_empty() else 16.0)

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
		for sd in ([1.0] if int(cut.n) == 0 else [-1.0] if int(cut.n) == 1 else [1.0, -1.0]):
			swipes.append({"t": 0.0, "side": sd, "a": s.aim.angle()})
		var got: Array = []
		load_gun(strike(float(c[0]), float(c[2]), float(c[3]), float(c[4]), bool(c[5]), got))
		for i in got:
			if int(i) >= 0 and not s.enemies[i].dead:
				s.tricks.light(s.enemies[i], BURN)
	if u >= 1.0:
		next = (int(cut.n) + 1) % 3
		next_t = 0.5
		cut = {}

func draw(v):
	var o := feet()
	for q in swipes:
		var u := float(q.t) / SWIPE_T
		var sd := float(q.side)
		var w := Basis(Vector3(0, 0, 1), float(q.a) + sd * (0.5 - u * 0.9))
		w = Basis(Vector3(cos(float(q.a)), sin(float(q.a)), 0), sd * 0.35) * Basis(w.x, w.y * sd, w.z)
		light(v, "oni_slash", o + Vector3(0, 0, 15), w, o.y + 12.0, 1.0 + 0.15 * u, clampf(u * 1.1 - 0.1, 0.0, 0.95), 0.2)
	if rage <= 0.0:
		return
	var here: Vector2 = s.player.p
	var last := 0.35 * float(int(rage * 10.0) % 2) if rage < 1.5 else 0.0     # it flickers before it goes
	# the face over you: it fills the room for a moment, then hangs there faintly
	var big := lerpf(1.3, 0.5, clampf((roar - 0.25) / 0.5, 0.0, 1.0)) * minf(1.0, roar * 7.0)
	light(v, "oni_mask", o + Vector3(0, 0, 40.0 + 24.0 * big + 1.5 * sin(s.t * 2.4)), looks(), here.y + 40.0, big, 0.1 + 0.25 * clampf(roar - 0.6, 0.0, 1.0) + last, 0.1)
	v.add_light(here, o.z + 30.0, 110.0, m.col(), 1.0 + 1.8 * maxf(0.0, 1.0 - roar * 2.0))
	if roar < 0.4:
		ring(v, here, 60.0 * sqrt(roar / 0.4), roar / 0.4 * 0.95, 0.3)
	if pose() == "" or s.acts.pose() != "":
		return
	var hands := arms(v)
	for i in range(2):
		var sd := 1.0 if i == 0 else -1.0
		var ha: Vector3 = hands[i][0]
		var d: Vector3 = (hands[i][1] as Vector3).lerp(way() * Vector3(1, -sd * 0.15, -0.15), 0.65).normalized()
		var b := axes(d, way() * Vector3(0, sd * 0.5, 1))
		b = Basis(b.x, b.y * sd, b.z)
		var c := ha + d * 5.5
		light(v, "oni_claw", c, b, order_at(v, c) + 0.004, 0.62, maxf(1.0 - wake, last), 0.2)
		var tip := ha + d * 15.0
		Blasts.flame(v, Vector2(tip.x, tip.y), s.t + i * 0.37, 0.3 * wake, 0.0, tip.z - 3.0, tip.y + 2.0)
		v.add_light(Vector2(tip.x, tip.y), tip.z, 50.0, m.col(), 0.9 * wake)

func ammo_text() -> String:
	return "RAGE %.0f s" % ceilf(rage)

func hints() -> Array:
	return [[g.controls.label("reload"), "Leap"]]

func tiles() -> Array:
	return [tile(NAME, "melee", rage > 0.0)]
