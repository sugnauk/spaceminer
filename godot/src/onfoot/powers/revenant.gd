extends "res://src/onfoot/powers/power.gd"
## Revenant: a grapnel of light on a chain. The melee key throws it along your
## aim; the first one it reaches is dragged to your feet, shield or not. What
## is too heavy to drag (bosses, turrets) drags you instead. And once in a job,
## when you should go down, you get up again.

const NAME := "Chain hook"
const DOES := "Hook an enemy and drag them to you. Once in each job you get up again when you should have died."
const COL := "#5cffc4"
const COST := 40.0
const REGROW := 6.5
const FEED := 0.12
const FAR := 250.0
const FAST := 680.0
const BACK := 900.0
const WIDE := 7.0                # besides how big they are
const HIT := 35.0
const PULL := 560.0
const STOP := 27.0               # how near you they end up
const STUN := 1.5
const PULL_T := 0.9              # s at most
## Getting up again: of your health, s nothing hurts you, how far it throws them.
const RISE := {"hp": 0.45, "safe": 1.6, "r": 115.0, "down": 1.8, "push": 30.0}
const RISE_T := 1.5
const USED := "second_life"      # on the contract's own record

var hook := {}                   # {p, dir, far, mode: out/drag/ride/back, on, t}
var up_t := 9.0                  # s since you got up again
var up_at := Vector2.ZERO

func press():
	if not hook.is_empty() or not m.spend(COST):
		return
	hook = {"p": s.player.p + s.aim * 10.0, "dir": s.aim, "far": 10.0, "mode": "out", "on": null, "t": 0.0}
	s.player.last_shot = s.t
	snd("foot_whizz", -1.0)
	snd("gun_clang", -10.0)

func away():
	hook = {}

func pace() -> float:
	return 1.0 if hook.is_empty() else 0.0 if str(hook.mode) == "ride" else 0.5 if str(hook.mode) == "drag" else 0.8

func step(dt: float):
	up_t += dt
	if hook.is_empty():
		return
	hook.t = float(hook.t) + dt
	match str(hook.mode):
		"out":
			_out(dt)
		"drag":
			_drag(dt)
		"ride":
			_ride(dt)
		"back":
			var d: Vector2 = s.player.p - hook.p
			hook.p += d.normalized() * minf(d.length(), BACK * dt)
			if d.length() < 12.0:
				hook = {}

func _to(mode: String):
	hook.mode = mode
	hook.t = 0.0

func _out(dt: float):
	var left := FAST * dt
	while left > 0.0:
		var by := minf(left, 5.0)
		left -= by
		var q: Vector2 = hook.p + hook.dir * by
		if not s.los(hook.p, q):
			snd("gun_clang", -6.0)
			s.sparks.append({"p": hook.p, "t": 0.25, "col": m.col()})
			_to("back")
			return
		hook.p = q
		hook.far = float(hook.far) + by
		for e in s.enemies:
			if foe(e) and e.p.distance_to(q) < WIDE + float(e.get("r", 10.0)):
				_catch(e)
				return
		if float(hook.far) >= FAR:
			_to("back")
			return

func _catch(e: Dictionary):
	hook.on = e
	hook.p = e.p
	snd("gun_clang", 0.0)
	s.shake = maxf(s.shake, 0.25)
	load_gun(1)
	if loose(e):
		e.stagger = maxf(float(e.get("stagger", 0.0)), STUN)
		e.shield_down = maxf(float(e.get("shield_down", 0.0)), s.SHIELD_DOWN)
	hurt(e, HIT, s.player.p)
	_to("back" if e.dead else "drag" if loose(e) else "ride")

func _drag(dt: float):
	var e: Dictionary = hook.on
	var d: Vector2 = s.player.p - e.p
	hook.p = e.p
	if not foe(e) or d.length() <= STOP or float(hook.t) > PULL_T:
		_to("back")
		return
	var was: Vector2 = e.p
	e.stagger = maxf(float(e.stagger), STUN * 0.8)            # they are yours for a moment after
	push(e, d.normalized() * minf(PULL * dt, d.length() - STOP + 0.5))
	if e.p.distance_to(was) < PULL * dt * 0.1 and float(hook.t) > 0.1:
		_to("back")                                            # something is in the way
	elif int(float(hook.t) / 0.07) != int((float(hook.t) - dt) / 0.07):
		s.acts.smoke(e.p, 1.0, 0.6, true)

func _ride(dt: float):
	var e: Dictionary = hook.on
	var d: Vector2 = e.p - s.player.p
	hook.p = e.p
	if not foe(e) or d.length() <= STOP + float(e.get("r", 10.0)) or float(hook.t) > PULL_T or float(s.player.roll) > 0.0 or not go(d.normalized() * PULL * dt):
		_to("back")

# ------------------------------------------------------------- second life

func spent() -> bool:
	return bool(s.mission.get(USED, false))

func fall() -> bool:
	if spent() or float(s.player.hp) > 0.0:          # (a ship that blows up takes you with it)
		return false
	s.mission[USED] = true
	s.player.hp = g.personal.max_hp() * float(RISE.hp)
	m.charge = m.FULL
	up_t = 0.0
	up_at = s.player.p
	hook = {}
	s.shake = 1.0
	snd("pulse", 0.0)
	snd("explode", -8.0)
	g.notify("Not yet. The Revenant gets up once in a job", m.col())
	for e in s.enemies:
		var d: Vector2 = e.p - up_at
		if foe(e) and d.length() < float(RISE.r) and s.los(up_at, e.p):
			push(e, d.normalized() * float(RISE.push))
			floor_(e, float(RISE.down) * (0.5 if e.boss else 1.0), up_at)
	return true

func guard(dmg: float, _from: Vector2, _air: bool) -> float:
	return dmg if up_t > float(RISE.safe) else 0.0

# ------------------------------------------------------------------- looks

func draw(v):
	if up_t < RISE_T:
		_draw_rise(v)
	if hook.is_empty():
		return
	var a := feet() + way() * (Vector3(11, -7, 19) * PX)      # off your left hand
	var tip: Vector2 = hook.p
	var b := Vector3(tip.x, tip.y, s.ground_lift(tip) + 15.0)
	var d := b - a
	if d.length() < 4.0:
		return
	var x := d.normalized()
	var mode := str(hook.mode)
	var slack := 0.0 if mode in ["drag", "ride"] else 5.0
	var long := 4.4
	var n := int((d.length() - 6.0) / long)
	var sd := x.cross(Vector3(0, 0, 1)).normalized()
	for i in range(n):
		var u := (i + 0.5) / maxf(1.0, n)
		var wave := sin(PI * u) * slack
		var c := a + x * ((i + 0.5) * long) + Vector3(0, 0, -wave * 0.7) + sd * wave * 0.5 * sin(u * 9.0 - s.t * 30.0)
		light(v, "revenant_link", c, Basis(x, PI * 0.5 * (i % 2) + 0.4) * Basis(x, sd, x.cross(sd)), c.y + 4.0, 0.5, 0.0, 0.1 + (0.35 if slack == 0.0 and (i + int(s.t * 40.0)) % 5 == 0 else 0.0))
	light(v, "revenant_hook", b - x * 4.0, Basis(x, s.t * (14.0 if mode == "out" else 0.0)) * Basis(x, sd, x.cross(sd)), b.y + 6.0, 0.6, 0.0, 0.15)
	v.add_light(tip, b.z, 60.0, m.col(), 1.0)
	v.add_light((Vector2(a.x, a.y) + tip) * 0.5, b.z, 50.0, m.col(), 0.5)

func _draw_rise(v):
	var u := up_t / RISE_T
	var fade := clampf((u - 0.55) / 0.45, 0.0, 0.97)
	var here: Vector2 = s.player.p
	var z: float = s.ground_lift(here)
	var grow := 1.0 - pow(1.0 - minf(1.0, u * 2.5), 3.0)
	light(v, "revenant_skull", Vector3(here.x, here.y, z + 24.0 + 46.0 * grow), looks(), here.y + 60.0, 0.4 + 0.9 * grow, fade, 0.12)
	for i in range(2):
		var k := clampf(u * 2.4 - i * 0.4, 0.0, 1.0)
		if k > 0.0 and k < 1.0:
			ring(v, up_at, lerpf(0.1, 1.0, sqrt(k)) * float(RISE.r), clampf(0.35 + k * 0.6, 0.0, 0.95), 0.1)
	v.add_light(here, z + 40.0, 190.0, m.col(), 2.6 * (1.0 - u))

func tiles() -> Array:
	return [tile("Hook", "melee", not hook.is_empty()),
		{"icon": "heal", "name": "Second life", "col": m.col(), "key": "", "hot": up_t < RISE_T, "dim": spent(), "count": "0" if spent() else "1"}]
