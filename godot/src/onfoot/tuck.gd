extends RefCounted
## In cover (scene.tuck): a slide that ends against a crate or a wall, with
## hostiles about, leaves you tucked in behind it.
##  * Behind something low you crouch, and what is fired at you from its far
##    side hits it instead. Aim or shoot and you come up over the top, as easy
##    to hit as anyone behind cover (derelict.gd cover_mult()).
##  * Against a wall you have your back to it. By a corner, aiming takes you
##    half a step out round it and letting go brings you back.
##  * The stick along it moves you along it, away from it gets you up, and so
##    do a sprint, a slide or a vault over it (vault.gd).
## Blasts, flanks and anyone who walks round it still get you.

const Rig := preload("res://src/onfoot/rig.gd")
const Moves := preload("res://src/onfoot/moves.gd")

const EASE := 17.0               # how fast your joints follow, a second
const GRAB := 12.0               # this near something at the end of a slide and you are in
const OUT_T := 0.4               # s after a shot you stay up
const UP := 9.0                  # how fast you come up and go down, a second
const SHUFFLE := 0.5             # of a walk, along it
const AWAY := 0.55               # of the stick, away from it: you leave
const CORNER := 20.0             # how near its end you have to be to lean round
const PEEK := 13.0               # and how far out that takes you
const LEAN_V := 95.0             # world units a second
const FACE := 0.35               # a shot from this far round the front (cosine) is stopped
const SINK_T := 0.28             # s your weight takes to come to rest once you are in
const LEAVE_T := 0.12            # s the stick is held away before you go

var s                            # the scene
var on := false
var n := Vector2.RIGHT           # from you to it
var low := false                 # you can shoot over it
var out := 0.0                   # how far up, or out round the corner, 0..1
var home := Vector2.ZERO         # where you are tucked in
var side := 0.0                  # which way the corner is along it (0: none)
var walk := 0.0                  # s the stick has been away from it
var going := 0.0                 # which way along it you are moving
var sink := 0.0                  # 1 as you hit it, 0 once you are still
var saved := 0                   # shots it has stopped

func _init(scene):
	s = scene

## The side of a thing in cover: along it.
func along() -> Vector2:
	return n.orthogonal()

## A slide has run into something, or ended beside it. d: which way it went.
func catch(p: Vector2, d: Vector2) -> bool:
	if on or s.rolls.at_ease() and not (s.get("street") != null and s.street.sought()) or s.duel.live() or s.get("giant") != null:
		return false
	for ax in [Vector2(signf(d.x), 0), Vector2(0, signf(d.y))] if absf(d.x) > absf(d.y) else [Vector2(0, signf(d.y)), Vector2(signf(d.x), 0)]:
		if ax == Vector2.ZERO or absf(d.dot(ax)) < 0.5:
			continue
		if not s.blocked(p + ax * GRAB, 7.0):
			continue
		if s.get("doorways") != null and s.doorways.at(p + ax * GRAB, 9.0):
			return false
		if s.has_method("elev") and s.floor_at(p + ax * 16.0) and not _thing(p + ax * 16.0):
			return false                       # the foot of a terrace is not a wall
		n = ax
		for i in range(int(GRAB)):             # right up against it
			if s.blocked(p + n, 7.0):
				break
			p += n
		low = _low(p)
		on = true
		out = 0.0
		walk = 0.0
		shown = s.rolls.motion.now.duplicate() if s.rolls.motion.on() else Moves.slide(0.62)
		home = p
		s.player.p = p
		s.player.roll = 0.0
		s.player.roll_cd = 0.0
		s.player.out_till = float(s.t) + 6.0
		var h: Dictionary = s.rolls.motion.heft
		sink = 1.0
		s.feel.sound("foot_land", -2.0 + float(h.shake), 0.8 + float(h.lean) * 0.3)
		s.acts.smoke(p + n * 6.0, s.ground_lift(p) - 5.0, float(h.dust), true)
		if float(h.shake) > 0.0:
			s.rolls.motion.dip = 1.0
		if not s.feel.calm():
			s.feel.punch += n * 5.0
		return true
	return false

## What you are behind moves off, and you with it (stations/site_rides.gd).
func carry(by: Vector2):
	var q: Vector2 = s.move(s.player.p, by, 7.0)
	home += q - s.player.p
	s.player.walk = float(s.player.walk) + by.length()
	s.player.p = q

func _thing(q: Vector2) -> bool:
	for l: Array in [s.covers, s.solids]:
		for r: Rect2 in l:
			if r.grow(5.0).has_point(q):
				return true
	return false

## Is what you are against here something you can shoot over?
func _low(p: Vector2) -> bool:
	return s.los(p, p + n * 34.0) and not s.move(p, n * 3.0, 7.0).is_equal_approx(p + n * 3.0)

func leave():
	on = false
	out = 0.0
	walk = 0.0

## Up over it or out round it to aim or shoot.
func want() -> bool:
	return s.player.aim or float(s.t) - float(s.player.get("last_shot", -99.0)) < OUT_T

## step_player(), while on: where you are after dt of it.
func move(p: Vector2, raw: Vector2, dt: float) -> Vector2:
	if p.distance_to(home) > PEEK + 8.0 or not s.blocked(home + n * 3.0, 7.0) or s.pair.out or s.might.busy():
		leave()                                # shoved off, or it is gone
		return p
	walk = walk + dt if raw.dot(-n) > AWAY else 0.0
	if walk > LEAVE_T or raw.length() > 0.5 and raw.dot(n) < 0.3 and s.want_sprint(raw) and s.g.controls.device != "pad" and not s.g.touch:
		leave()
		return p
	var ahead: bool = s.aim.dot(n) > 0.15
	var up := want() and (ahead or low)
	s.player.stance = up
	s.player.sprint = false
	s.player.moving = false
	var way := along()
	if not low:
		side = _corner(home) if up and ahead or out <= 0.0 else side
		up = up and side != 0.0
	out = move_toward(out, 1.0 if up else 0.0, UP * dt)
	var go := raw.dot(way)
	if absf(go) > 0.3 and not up and out <= 0.0:
		var step: Vector2 = way * go * s.SPEED * s.g.personal.speed_mult() * SHUFFLE * dt
		var q: Vector2 = s.move(p, step, 7.0)
		if s.blocked(q + n * 3.0, 7.0) and _low(q) == low:      # its end: stay behind it
			s.player.walk = float(s.player.walk) + p.distance_to(q)
			s.player.moving = p.distance_to(q) > 0.01
			going = signf(go)
			p = q
			home = q
	elif not low:
		var at := home + way * side * PEEK if up else home
		p = s.move(p, (at - p).limit_length(LEAN_V * dt), 7.0)
	s.player.face = Gait.turn(float(s.player.face), facing(), dt, 20.0)
	settle(dt)
	return p

## Which way along the wall it ends within reach: 1, -1 or 0. The way you aim first.
func _corner(p: Vector2) -> float:
	var way := along()
	var first := signf(s.aim.dot(way))
	for sg in [first, -first] if first != 0.0 else [1.0, -1.0]:
		for k in range(4, int(CORNER) + 1, 4):
			var q: Vector2 = p + way * sg * k
			if s.blocked(q, 7.0):
				break
			if s.los(p + way * sg * minf(PEEK, k + 4.0), p + way * sg * minf(PEEK, k + 4.0) + n * 40.0):
				return sg
	return 0.0

func facing() -> float:
	if out > 0.0 or want():
		return s.aim.angle()
	if low:
		return n.angle()
	return (-n).angle()                        # your back to the wall

## Down behind something low: can't be seen from there?
func hides(from: Vector2) -> bool:
	return on and low and out <= 0.35 and (from - (s.player.p as Vector2)).normalized().dot(n) > FACE

## step_bullets(): does what you are behind stop this one?
func stops(b: Dictionary, to: Vector2) -> bool:
	if not on or not low or out > 0.35 or b.get("air", false):
		return false
	var p: Vector2 = s.player.p
	var v: Vector2 = (b.v as Vector2).normalized()
	if v.dot(-n) < FACE or Geometry2D.get_closest_point_to_segment(p, b.p, to).distance_to(p) > 13.0:
		return false
	saved += 1
	var at := p + n * 9.0
	s.sparks.append({"p": at, "t": 0.2, "col": b.col})
	s.feel.wall(at, b.v, 9.0, str(b.get("shot", "tracer")))
	return true

# ----------------------------------------------------------------- how it looks

## The arms (derelict.gd player_pose()): your gun up when you are, else low.
func pose() -> String:
	if s.slide_arms() == "":
		return "idle"
	return "aim" if low or out > 0.45 else "low"      # bowed over it, a gun held level points down as it is

const DOWN := {"hip": Vector3(-3.0, 0, 5.2), "lean": 0.34, "clean": 0.62, "nod": -0.46, "cturn": 0.75, "look": -0.6, "fl": Vector3(6, -4, 0), "fr": Vector3(-6, 3.6, 0.6), "pr": 1.15, "kl": 0.25, "kr": 0.35}
const OVER := {"hip": Vector3(-0.5, 0, 12.2), "lean": 0.08, "clean": 0.16, "nod": -0.04, "fl": Vector3(5, -4, 0), "fr": Vector3(-4.5, 4.2, 0), "pr": 0.25, "kl": 0.2, "kr": 0.3}
const BACK := {"hip": Vector3(-1.6, 0, 12.3), "lean": -0.08, "clean": -0.14, "nod": 0.02, "fl": Vector3(3.5, -4.4, 0), "fr": Vector3(1.8, 4.6, 0), "kl": 0.3, "kr": 0.35}
const STEP := 13.0                             # world units a pair of steps along it covers

var shown := {}                                # as you were drawn last: every change eases from there

func joints() -> Dictionary:
	return shown

## Hips first, the gun last: the whole of you eases to where it should be.
func settle(dt: float):
	var q: Dictionary
	if low:
		q = Rig.mix(DOWN, OVER, smoothstep(0.0, 1.0, out))
	else:
		q = Rig.mix(BACK, OVER, smoothstep(0.0, 1.0, out))
		var to: float = clampf(angle_difference(float(s.player.face), s.aim.angle()), -1.1, 1.1)
		q.look = to * (1.0 - out)              # your eyes on where you would come out
		var right := signf((along() * side).dot(Vector2(-s.aim.y, s.aim.x)))
		q.tip = -0.12 * right * out             # and out from the hips, chest after
		q.ctip = -0.24 * right * out
	if s.player.moving:                        # one foot, then the other up to it, still low
		var w: float = float(s.player.walk) / STEP * TAU
		var d: Vector2 = (along() * going).rotated(-float(s.player.face))
		q.hip = Vector3(q.hip.x, q.hip.y, 8.6 if low else 11.6)
		q.pr = 0.0
		q.fl = Vector3(d.x * 3.0 * cos(w), -4.0 + d.y * 3.0 * cos(w), 2.0 * maxf(0.0, -sin(w)))
		q.fr = Vector3(-d.x * 3.0 * cos(w), 4.0 - d.y * 3.0 * cos(w), 2.0 * maxf(0.0, sin(w)))
	sink = maxf(0.0, sink - dt / (SINK_T * float(s.rolls.motion.heft.settle)))
	q = heavy(q, s.rolls.motion.heft, low, out, sink)
	shown = q if shown.is_empty() else Rig.mix(shown, q, 1.0 - exp(-EASE * dt))

## What the weight of your armour (heft.gd) makes of it. Light, you are folded
## small on the balls of your feet and come up tall; heavy, you squat behind it
## on feet set wide, back straight, and sink on to them as you hit it. Nothing
## in here is about how fast you get there.
static func heavy(q: Dictionary, h: Dictionary, low_: bool, out_: float, sink_: float) -> Dictionary:
	var wide := maxf(float(h.wide), 0.0)
	var by := float(h.lean)
	var bowed := (1.0 - out_) if low_ else 0.0
	q["hip"] = (q.hip as Vector3) + Vector3(0.0, 0.0, float(h.high) * (0.9 * out_ + 0.4 * (1.0 - out_)) - float(h.over) * 7.0 * sin(PI * sink_))
	q["clean"] = float(q.get("clean", 0.0)) + by * (0.7 * bowed + 0.35 * out_ if low_ else -0.35)
	q["fl"] = (q.fl as Vector3) + Vector3(0.0, -wide * 0.8, 0.0)
	q["fr"] = (q.fr as Vector3) + Vector3(0.0, wide * 0.8, 0.0)
	for n_ in ["kl", "kr"]:
		q[n_] = float(q.get(n_, 0.0)) + float(h.knees)
	if by > 0.0 and low_:
		q["pl"] = float(q.get("pl", 0.0)) + by * 2.2 * bowed      # up on your toes
	return q
