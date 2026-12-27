extends "res://src/onfoot/powers/power.gd"
## Falconer (key `kestrel`): a hawk of light that hunts with you. It circles over your head and
## marks up to three enemies it can see near you (your gun does more to those,
## gun_tricks.gd MARK_K). The melee key sends it down on the one nearest your
## aim; your hands stay on the gun all the while.

const NAME := "Hawk"
const DOES := "A hawk of light circles above you and marks enemies for your gun. Send it diving to strike one down."
const COL := "#62b0ff"
const COST := 50.0
const REGROW := 6.0
const FEED := 0.12
const SEES := 250.0
const MARKS := 3                 # at once
const LOOK_T := 0.8              # s between two marks
const MARK_T := 5.0
const REACH := 290.0             # how far it will go for one
const HIT := {"dmg": 125.0, "down": 1.8, "r": 42.0, "side": 40.0, "stun": 0.7}
const DIVE_T := 0.46
const RISE_T := 0.7
const ROUND := 30.0              # its circle over you
const HIGH := 58.0
const BURST_T := 0.35
const SIZE := 0.62

var at := Vector3.ZERO           # where it is, z above the floor
var fly_to := Vector3.RIGHT      # which way it goes
var turn := 0.0                  # round its circle
var bank := 0.0
var flap := 0.0                  # through a beat
var tuck := 0.0                  # wings folded, 0 to 1
var dive := {}                   # {t, on, from}
var rise := 9.0                  # s since it hit
var left_at := Vector3.ZERO      # where it was when it hit
var look_t := 0.4
var bursts: Array = []           # {p, t}
var born := 0.0

func press():
	if not dive.is_empty() or rise < RISE_T:
		return
	var e = target()
	if e == null:
		snd("clamp", -14.0)
		return
	if not m.spend(COST):
		return
	dive = {"t": 0.0, "on": e, "from": at}
	snd("foot_whizz", 1.0)

## Who it would go for: near your line of aim first, then near you.
func target():
	var best = null
	var bd := INF
	for e in s.enemies:
		var d: Vector2 = e.p - s.player.p
		if not foe(e) or d.length() > REACH or not s.los(s.player.p, e.p):
			continue
		var off := absf(angle_difference(s.aim.angle(), d.angle()))
		var c := d.length() * 0.35 + off * 160.0
		if c < bd:
			bd = c
			best = e
	return best

func _marked() -> int:
	return s.enemies.filter(func(e): return foe(e) and float(e.get("marked", 0.0)) > 0.0).size()

func _look():
	if _marked() >= MARKS:
		return
	var best = null
	var bd := SEES
	for e in s.enemies:
		var d: float = e.p.distance_to(s.player.p)
		if foe(e) and d < bd and float(e.get("marked", 0.0)) <= 0.0 and s.los(s.player.p, e.p):
			bd = d
			best = e
	if best != null:
		best.marked = MARK_T
		snd("gun_catch", -16.0)

func step(dt: float):
	if born == 0.0:
		at = Vector3(s.player.p.x, s.player.p.y, 20.0)
	born = minf(1.0, born + dt * 2.0)
	for q in bursts:
		q.t = float(q.t) + dt
	bursts = bursts.filter(func(q): return float(q.t) < BURST_T)
	rise += dt
	turn = fposmod(turn + dt * 1.9, TAU)
	var was := at
	if not dive.is_empty():
		_dive(dt)
	else:
		look_t -= dt
		if look_t <= 0.0:
			look_t = LOOK_T
			_look()
		var c: Vector2 = s.player.p + Vector2.from_angle(turn) * ROUND
		var to := Vector3(c.x, c.y, HIGH + 4.0 * sin(s.t * 1.7))
		if rise < RISE_T:
			var u := rise / RISE_T
			at = left_at.lerp(to, u * u * (3.0 - 2.0 * u)) + Vector3(0, 0, 18.0 * sin(PI * u))
		else:
			at = at.lerp(to, 1.0 - exp(-dt * 7.0))
	var v := at - was
	if v.length() > 0.05:
		fly_to = fly_to.lerp(v.normalized(), 1.0 - exp(-dt * 14.0))
	var diving := not dive.is_empty() and float(dive.t) > DIVE_T * 0.3
	tuck = move_toward(tuck, 1.0 if diving else 0.0, dt * 8.0)
	bank = move_toward(bank, 0.45 if dive.is_empty() and rise > RISE_T else 0.0, dt * 2.5)
	# beats on the way up, and now and then as it circles
	var beat := 15.0 if rise < RISE_T or not dive.is_empty() else 9.0 if sin(s.t * 1.3) > 0.1 else 0.0
	flap = flap + beat * dt if beat > 0.0 else lerp_angle(flap, 0.5, dt * 4.0)

func _dive(dt: float):
	var e: Dictionary = dive.on
	dive.t = float(dive.t) + dt
	var u := minf(1.0, float(dive.t) / DIVE_T)
	var to := Vector3(e.p.x, e.p.y, 14.0)
	var a: Vector3 = dive.from
	var over := a.lerp(to, 0.35) + Vector3(0, 0, 34.0)       # up first, then straight down on them
	var k := u * u
	at = a.lerp(over, k).lerp(over.lerp(to, k), k)
	if u < 1.0:
		return
	dive = {}
	rise = 0.0
	left_at = at
	bursts.append({"p": e.p, "t": 0.0})
	snd("break", -2.0)
	s.shake = maxf(s.shake, 0.35)
	var n := 0
	for o in s.enemies:
		if not foe(o):
			continue
		if is_same(o, e):
			n += 2
			floor_(o, float(HIT.down) * (0.5 if o.boss else 1.0), s.player.p)
			hurt(o, float(HIT.dmg), s.player.p)
		elif o.p.distance_to(e.p) < float(HIT.r) and s.los(e.p, o.p):
			n += 1
			if loose(o):
				o.stagger = maxf(float(o.get("stagger", 0.0)), float(HIT.stun))
			hurt(o, float(HIT.side), e.p)
	load_gun(n)

func draw(v):
	for e in s.enemies:
		if foe(e) and float(e.get("marked", 0.0)) > 0.0:
			var u := clampf(float(e.marked), 0.0, 1.0)
			flat(v, "kestrel_mark", e.p, s.t * 1.4, 0.9 + 0.9 * maxf(0.0, float(e.marked) - MARK_T + 0.3) / 0.3, 0.7 * (1.0 - u), 0.15)
	for q in bursts:
		var u := float(q.t) / BURST_T
		ring(v, q.p, lerpf(0.2, 1.0, sqrt(u)) * float(HIT.r), clampf(u, 0.0, 0.95), 0.4)
		v.add_light(q.p, s.ground_lift(q.p) + 14.0, 110.0, m.col(), 2.6 * (1.0 - u))
	hawk(v)

func hawk(v):
	var here := Vector2(at.x, at.y)
	var c := Vector3(at.x, at.y, s.ground_lift(here) + at.z)
	var x := fly_to.normalized()
	var sd := Vector3(0, 0, 1).cross(x)
	sd = sd.normalized() if sd.length() > 0.05 else Vector3(0, 1, 0)
	sd = sd.rotated(x, -bank)
	var up := x.cross(sd)
	var melt := 1.0 - born
	var o := at.y + 60.0                    # over everyone
	var w := Basis(x, sd, up)
	light(v, "kestrel_body", c, w, o, SIZE, melt, 0.12)
	var sp = v.sprite("vx_pw_kestrel_wing")
	if sp == null or melt >= 1.0:
		return
	var up_a := (0.18 + 0.6 * sin(flap)) * (1.0 - tuck)
	for q in [1.0, -1.0]:
		var out: Vector3 = (sd * q).rotated(x, -up_a * q)
		out = out.rotated(up, -1.05 * tuck * q)               # folded back for the dive
		var fore: Vector3 = x.rotated(up, -0.75 * tuck * q)
		fore = (fore - out * fore.dot(out)).normalized()
		var b := Basis(fore, out, fore.cross(out) * q)
		v.put_limb("vx_pw_kestrel_wing", c + (sd * q * 3.2 + up * 2.2 + x * 1.5) * PX * SIZE, b, Vector3(0, -25.0, float(sp.depth) * float(sp.get("fine", 1.0)) * 0.5), 0.5 * SIZE, maxf(0.0, melt), o + 0.01, -INF, INF, v.energy(m.col(), 0.12).r)
	v.add_light(here, c.z, 60.0, m.col(), 0.7 * born)

func tiles() -> Array:
	return [tile(NAME, "melee", not dive.is_empty())]
