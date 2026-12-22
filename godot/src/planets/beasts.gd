extends RefCounted
## How the dangerous animals hunt, each in its own way (hunting.gd owns them,
## picks who they go for and hands a turn over here; stalkers and ravagers
## have theirs there).
##  * burrower (desert, badlands): comes at you under the ground, where
##    nothing touches it. The ground heaves, then it breaks out: keep moving.
##    Out of its hole it is slow and open to fire until it dives again.
##  * rimeclaw (snow, tundra): roars, stalks in, rears up and rakes wide, or
##    brings both fists down in a ring.
##  * mirejaw (marsh, mire, jungle): a drifting log until something comes
##    close. A lunge in front, its tail behind.
##  * razorwing (savanna, ash, ironwood): its shadow circles, out of reach;
##    then it hangs a moment and dives. Shoot it on the way down. A miss
##    leaves it winded on the ground.
##
## State on the animal: st (hunting.gd's calm, hunt, wind, leap, flee, leave
## and here roar, up, dive, tail, slam, climb, down), t (time left in it), fr (the frame
## drawn, wildlife.gd frame()), deep (under the ground), z (height).
## Models: art/voxel/pipeline/predators.py.

const KINDS := ["burrower", "rimeclaw", "mirejaw", "razorwing"]
const WARN := {"burrower": "The ground is moving. Don't stand where it heaves", "rimeclaw": "A rimeclaw has your scent. Get clear when it rears up",
	"mirejaw": "That's no log. Keep away from its jaws and its tail", "razorwing": "A shadow is circling you. Shoot it on the way down"}
const HEAVE := 0.95              # s the ground heaves before it comes up
const ERUPT_R := 30.0
const OPEN := 2.6                # s it stays out of the ground
const REAR := 0.62
const RAKE_R := 60.0
const SLAM_R := 54.0
const LURK := 92.0               # a mirejaw lies still until something is this close
const LOSE := 330.0              # ... and lets it go this far off
const SNAP := 0.42
const TAIL_R := 52.0
const HIGH := 105.0
const REACHABLE := 46.0          # a flyer above this is out of your line of fire
const CIRCLE := 135.0
const HANG := 0.75
const DIVE := 0.72

var h                            # hunting.gd
var sc
var rng: RandomNumberGenerator
var asked := {}                  # frames sent for

func _init(hunt):
	h = hunt
	sc = h.sc
	rng = h.rng

## Out of reach of rounds and claws right now?
static func safe(a: Dictionary) -> bool:
	return a.get("deep", false) or (a.kind == "razorwing" and float(a.z) > REACHABLE and str(a.get("st", "")) != "dive")

## Have its frames loaded before it needs them.
func _want(a: Dictionary):
	if asked.has(a.nm) or sc.g.smoke or sc.g.get("loader") == null:
		return
	asked[a.nm] = true
	for n in sc.g.loader.names_with([a.nm + "_"]):
		if not "_v2" in str(n).trim_prefix(a.nm):
			sc.acts.want(n)

func _to(a: Dictionary, st: String, secs: float):
	a.st = st
	a.t = secs
	a.hitn = 0

func _sound(n: String, db := -4.0):
	sc.g.audio.play(n, Vector2.ZERO, db)

## It has noticed something.
func roused(a: Dictionary):
	_want(a)
	match a.kind:
		"rimeclaw":
			_to(a, "roar", 0.8)
			_sound("beast_roar", -2.0)
		"mirejaw":
			_to(a, "wind", SNAP)
		"razorwing":
			a.cd = maxf(a.cd, 1.4)
			_sound("beast_growl")

## Nothing is after anyone: true if it keeps still its own way.
func rest(a: Dictionary, dt: float) -> bool:
	match a.kind:
		"mirejaw":
			a.fr = "_l"
			a.going = false
			return true
		"razorwing":
			_circle(a, a.home, 90.0, 0.55, dt)
			return true
		"burrower":
			a.deep = a.going
	a.erase("fr")
	return false

func step(a: Dictionary, tg: Dictionary, dt: float):
	a.t = float(a.get("t", 0.0)) - dt
	a.head = false
	a.going = false
	a.erase("fr")
	var d: Vector2 = (tg.p if not tg.is_empty() else a.p + Vector2.from_angle(a.face) * 60.0) - a.p
	match a.kind:
		"burrower":
			_burrower(a, tg, d, dt)
		"rimeclaw":
			_rimeclaw(a, tg, d, dt)
		"mirejaw":
			_mirejaw(a, tg, d, dt)
		"razorwing":
			_razorwing(a, tg, d, dt)

func _run(a: Dictionary) -> float:
	return float(h.fauna.SPEC[a.kind][1])

func _face(a: Dictionary, d: Vector2, dt: float, rate := 5.0):
	a.face = rotate_toward(a.face, d.angle(), dt * rate)

## A blow landing now: whoever stands within r of p (and in front, for arc
## under PI). Everything it hunts is fair game, not only what it was after.
func _hit(a: Dictionary, p: Vector2, r: float, k: float, arc := PI, facing := 0.0) -> bool:
	return h.maul(a, p, r, k, arc, facing)

# ---------------------------------------------------------------- burrower

func _burrower(a: Dictionary, tg: Dictionary, d: Vector2, dt: float):
	match a.st:
		"hunt":
			a.deep = true
			if d.length() < 34.0 and a.cd <= 0.0:
				_to(a, "wind", HEAVE)
				_sound("burrow", 0.0)
				return
			var to := d.normalized()
			if a.cd > 0.0 and d.length() < 130.0:
				to = to.rotated(a.turn * 1.5)
			h._go(a, to, _run(a) * (1.0 if a.cd <= 0.0 else 0.6), dt)
		"wind":
			a.deep = true
			a.fr = "_e"
			if a.t > HEAVE * 0.5:                  # it still follows you a little
				a.p = sc._move(a.p, d.limit_length(1.0) * 62.0 * dt, 8.0)
			elif d.length() > 20.0:
				_face(a, d, dt, 6.0)
			if sc.player.p.distance_to(a.p) < 160.0:
				sc.shake = maxf(float(sc.shake), 0.22)
			if a.t <= 0.0:
				a.deep = false
				_to(a, "leap", 0.32)
				_sound("beast_roar", -3.0)
				_sound("slam", -3.0)
				for i in range(9):
					sc.acts.bit("", a.p, 6.0, Vector2.from_angle(i * 0.7) * rng.randf_range(30.0, 85.0), rng.randf_range(70.0, 150.0), 0.9, rng.randf_range(0.6, 1.2), "vx_act_dust_%d" % (i % 4))
				sc.acts.smoke(a.p, 4.0, 1.4, true)
				_hit(a, a.p, ERUPT_R, 1.0)
		"leap":
			a.fr = "_b0" if a.t > 0.16 else "_a"
			if a.t <= 0.0:
				_to(a, "up", OPEN)
		"up":
			# sways after you, bites out twice, then goes back down
			var u: float = OPEN - a.t
			var bite: float = fposmod(u, 1.15)
			a.fr = "_b1" if bite > 0.62 and bite < 0.86 and u < 2.1 else "_a"
			if bite <= 0.55:
				_face(a, d, dt, 3.2)
			if bite > 0.62 and int(a.hitn) <= int(u / 1.15) and u < 2.1:
				a.hitn = int(u / 1.15) + 1
				_sound("beast_bite")
				_hit(a, a.p + Vector2.from_angle(a.face) * 26.0, 24.0, 0.8)
			if a.t < 0.35:
				a.fr = "_b2"
			if a.t <= 0.0:
				a.deep = true
				a.st = "hunt"
				a.cd = rng.randf_range(1.5, 2.4)
				a.turn = -a.turn
				sc.acts.smoke(a.p, 4.0, 1.1, true)
		_:
			_flee(a, d, dt)

# ---------------------------------------------------------------- rimeclaw

func _rimeclaw(a: Dictionary, tg: Dictionary, d: Vector2, dt: float):
	match a.st:
		"roar":
			a.fr = "_r"
			_face(a, d, dt)
			if a.t <= 0.0:
				a.st = "hunt"
		"hunt":
			var l := d.length()
			if l < 58.0 and a.cd <= 0.0:
				a.blow = int(a.get("blow", 0)) + 1
				_to(a, "wind", REAR if a.blow % 3 != 0 else REAR * 1.35)
				_sound("beast_growl", -2.0)
				return
			if a.cd > 0.0 and l < 120.0:
				h._go(a, d.normalized().rotated(a.turn * 1.5), _run(a) * 0.5, dt)
				if a.going:
					return
			h._go(a, d.normalized(), _run(a), dt)
		"wind":
			var slam: bool = a.blow % 3 == 0
			a.fr = "_e" if a.t > (REAR - 0.2) else ("_r" if slam else "_a")
			_face(a, d, dt, 4.0)
			if a.t <= 0.0:
				if slam:
					_to(a, "slam", 0.5)
					_sound("slam", 0.0)
					sc.shake = maxf(float(sc.shake), 0.5)
					var at: Vector2 = a.p + Vector2.from_angle(a.face) * 20.0
					sc.acts.smoke(at, 4.0, 1.4, true)
					_hit(a, at, SLAM_R, 1.15)
				else:
					_to(a, "leap", 0.34)
					_sound("claw_swipe", 0.0)
		"leap":
			a.fr = "_s1"
			if a.t > 0.18:
				a.p = sc._move(a.p, Vector2.from_angle(a.face) * 150.0 * dt, 12.0)
			if int(a.hitn) == 0 and a.t < 0.26:
				a.hitn = 1
				if _hit(a, a.p, RAKE_R, 1.0, 1.35, a.face):
					_sound("beast_bite")
			if a.t <= 0.0:
				_after(a, 0.9, 1.6)
		"slam":
			a.fr = "_s2"
			if a.t <= 0.0:
				_after(a, 1.2, 1.9)
		_:
			_flee(a, d, dt)

func _after(a: Dictionary, lo: float, hi: float):
	a.st = "hunt"
	a.cd = rng.randf_range(lo, hi)
	a.turn = -a.turn

# ----------------------------------------------------------------- mirejaw

func _mirejaw(a: Dictionary, tg: Dictionary, d: Vector2, dt: float):
	match a.st:
		"hunt":
			var l := d.length()
			if l > LOSE:
				h._calm(a)                 # settles where it is: another log
				return
			var off := absf(angle_difference(a.face, d.angle()))
			if l < TAIL_R and off > 1.9 and a.cd <= 0.6:
				_to(a, "tail", 0.62)
				_sound("beast_growl")
				return
			if l < 70.0 and off < 0.6 and a.cd <= 0.0 and sc.los(a.p, a.p + d):
				_to(a, "wind", SNAP)
				return
			if a.cd > 0.0 and l < 60.0:
				_face(a, d, dt, 1.6)         # it turns slowly: get round it
				return
			h._go(a, d.normalized(), _run(a) * (1.0 if a.cd <= 0.0 else 0.45), dt)
		"wind":
			a.fr = "_e" if a.t > 0.16 else "_a"
			_face(a, d, dt, 6.0 if a.t > 0.12 else 0.0)
			if a.t <= 0.0:
				_to(a, "leap", 0.5)
				_sound("beast_roar", -5.0)
		"leap":
			a.fr = "_a" if a.t > 0.24 else "_s1"
			if a.t > 0.22:
				h._go(a, Vector2.from_angle(a.face), 235.0, dt)
			if int(a.hitn) == 0 and _hit(a, a.p + Vector2.from_angle(a.face) * 22.0, 20.0, 1.0):
				a.hitn = 1
				a.t = minf(a.t, 0.24)
				_sound("beast_bite", 0.0)
			if a.t <= 0.0:
				_after(a, 1.1, 1.8)
		"tail":
			a.fr = "_t0" if a.t > 0.24 else "_t1"
			if int(a.hitn) == 0 and a.t < 0.26:
				a.hitn = 1
				_sound("claw_swipe", 0.0)
				_hit(a, a.p, TAIL_R + 4.0, 0.6, 1.5, a.face + PI)
			if a.t <= 0.0:
				_after(a, 0.5, 1.0)
		_:
			_flee(a, d, dt)

# --------------------------------------------------------------- razorwing

## Round and round over c.
func _circle(a: Dictionary, c: Vector2, r: float, rate: float, dt: float):
	a.beat = float(a.get("beat", rng.randf() * 9.0)) + dt * 7.0
	a.fr = "_w%d" % (int(a.beat) % 4)
	a.z = move_toward(a.z, HIGH, dt * 90.0)
	var o: Vector2 = a.p - c
	var ang: float = o.angle() + rate * a.turn * dt * 1.6
	var want: Vector2 = c + Vector2.from_angle(ang) * r
	var go: Vector2 = (want - a.p).limit_length(_run(a) * dt)
	if o.length() < r * 1.6 and o.length() > 5.0:
		go = go.lerp(Vector2.from_angle(ang + a.turn * PI * 0.5) * _run(a) * 0.8 * dt, 0.75)
	a.p += go
	if go.length() > 0.01:
		_face(a, go, dt, 6.0)

func _razorwing(a: Dictionary, tg: Dictionary, d: Vector2, dt: float):
	match a.st:
		"hunt":
			_circle(a, a.p + d, CIRCLE, 0.9, dt)
			if a.cd <= 0.0 and d.length() < CIRCLE * 1.5 and a.z > HIGH * 0.8:
				_to(a, "wind", HANG)
				_sound("beast_growl", 0.0)
		"wind":
			a.beat = float(a.get("beat", 0.0)) + dt * 10.0
			a.fr = "_e" if int(a.beat) % 2 == 0 else "_w1"
			_face(a, d, dt, 8.0)
			a.mark = a.p + d
			if a.t <= 0.0:
				_to(a, "dive", DIVE)
				a.from = a.p
				_sound("beast_roar", -2.0)
				_sound("wing", 0.0)
		"dive":
			a.fr = "_a"
			var u := clampf(1.0 - a.t / DIVE, 0.0, 1.0)
			a.p = (a.from as Vector2).lerp(a.mark, u)
			a.z = lerpf(HIGH, 7.0, pow(u, 1.4))
			_face(a, (a.mark as Vector2) - a.from, dt, 12.0)
			if a.t <= 0.0:
				if _hit(a, a.p, 24.0, 1.0):
					_sound("beast_bite", 0.0)
					_to(a, "climb", 0.9)
				else:
					_to(a, "down", 1.5)
					_sound("slam", -6.0)
					sc.acts.smoke(a.p, 4.0, 1.0, true)
		"climb":
			a.fr = "_s1" if a.t > 0.5 else "_w%d" % (int(a.t * 9.0) % 4)
			a.z = minf(HIGH, a.z + 120.0 * dt)
			a.p += Vector2.from_angle(a.face) * 130.0 * dt
			if a.t <= 0.0:
				_after(a, 1.4, 2.6)
		"down":
			a.fr = "_u"
			a.z = 0.0
			if a.t <= 0.0:
				_to(a, "climb", 0.9)
				_sound("wing", 0.0)
		_:
			_flee(a, d, dt)

# ------------------------------------------------------------------- away

func _flee(a: Dictionary, d: Vector2, dt: float):
	a.deep = a.kind == "burrower"
	if a.kind == "razorwing":
		_circle(a, a.p - d, 260.0, 0.4, dt)
	else:
		h._go(a, -d.normalized(), _run(a), dt)
	if a.t <= 0.0:
		h._calm(a)

# ------------------------------------------------------------------ drawing

## The rings that say where not to be.
func fx(ci: CanvasItem, vt: float):
	for a in h.fauna.beasts:
		if not a.kind in KINDS or not a.has("st") or not sc.visible_at(a.p, 80.0):
			continue
		var p := Vector2.INF
		var r := 0.0
		var k := 0.0
		if a.kind == "burrower" and a.st == "wind":
			p = a.p
			r = ERUPT_R
			k = 1.0 - a.t / HEAVE
		elif a.kind == "rimeclaw" and a.st == "wind" and a.blow % 3 == 0:
			p = a.p + Vector2.from_angle(a.face) * 20.0
			r = SLAM_R
			k = 1.0 - a.t / (REAR * 1.35)
		elif a.kind == "razorwing" and a.st in ["wind", "dive"]:
			p = a.mark if a.has("mark") else a.p
			r = 24.0
			k = 1.0 - a.t / HANG if a.st == "wind" else 1.0
		if p == Vector2.INF:
			continue
		p.y -= sc.ground_lift(p) * vt
		k = clampf(k, 0.0, 1.0)
		ci.draw_arc(p, r, 0.0, TAU, 40, Color(1.0, 0.45, 0.2, 0.2 + 0.5 * k), 1.3)
		ci.draw_circle(p, r * k, Color(1.0, 0.4, 0.15, 0.1))
