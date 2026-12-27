extends RefCounted
## The slide where nobody is fighting (scene.skid): stations, shops, hangars,
## ship halls, your base and aboard your ship. The roll key, as often as you
## like: it costs nothing, throws you along at twice your walk, can be leaned
## round corners, and goes straight on into the next one or back into a walk.
## Sprinting is here too, free as well: faster going in, and out at a run.
## In a fight it is rolls.gd; the look of both is tumble.gd.
##
## A scene has `var skid = Skid.new(self)`, passes its eased walk through
## lead() (so its own walls, stairs and doors still count), sends its input to
## key(), and draws you with draw().

const Personal := preload("res://src/onfoot/personal.gd")
const Tumble := preload("res://src/onfoot/tumble.gd")

const T := 0.5                   # s a slide lasts
const FAST := 2.35               # times your walk, setting off
const SLOW := 1.05               # and at the end of it
const KEEP := 0.22               # one asked for this much too early still comes
const NEXT := 0.36               # s in, the next one may start
const STEER := 3.4               # radians a second
const STUCK := 0.08              # s against a wall and you get up
const RUN := Personal.SPRINT_MULT  # times your walk, sprinting
const RUN_IN := 1.15             # a slide out of a run sets off this much faster
const BREATH := 7.0              # up to a run and down from it in 1/BREATH s
const PUFF := 0.06               # s between puffs of dust
const PUFF_T := 0.45

var s                            # the scene
var u := -1.0                    # how far through one, 0..1 (under 0: on your feet)
var dir := Vector2.RIGHT
var on := false                  # it came straight out of another
var keep := 0.0
var puffs: Array = []            # {p, z, t}
var puff := 0.0
var last := Vector2.INF
var stuck := 0.0
var count := 0
var run := 0.0                   # 0 walking, 1 sprinting

func _init(scene):
	s = scene

func going() -> bool:
	return u >= 0.0

## Your key, from the scene's _unhandled_input (which has checked that you are
## up and about). True if it was ours.
func key(e: InputEvent) -> bool:
	if not s.g.controls.by_id.has("roll") or not s.g.controls.hit(e, "roll"):
		return false
	press()
	return true

func press():
	if going() and u * T < NEXT:
		keep = KEEP
	elif not _stairs():
		_begin()

func stop():
	u = -1.0
	keep = 0.0

func _stairs() -> bool:
	return s.has_method("on_stairs") and s.on_stairs(s.player.p)

func _begin():
	var to: Vector2 = s.g.controls.move_vector()
	on = going()
	dir = to.normalized() if to.length() > 0.1 else Vector2.from_angle(float(s.player.face))
	u = 0.0
	keep = 0.0
	puff = 0.0
	stuck = 0.0
	last = Vector2.INF
	count += 1
	s.g.audio.play("foot_slide", Vector2.ZERO, -6.0)

## Sprint held (or the stick pushed right over), with nothing in the way of it:
## stairs, no air left to breathe, or a gun up at your range.
func _runs() -> bool:
	if _stairs() or (s.has_method("in_range") and s.in_range()):
		return false
	if s.get("repair") != null and s.repair.pace() < 1.0:
		return false
	return s.g.controls.sprinting(s.g.controls.move_vector())

## The scene's walk(): mv is where you would walk, 1 long at full speed; the
## answer is where you go.
func lead(mv: Vector2, dt: float) -> Vector2:
	for q in puffs:
		q.t += dt
	puffs = puffs.filter(func(q): return q.t < PUFF_T)
	run = move_toward(run, 1.0 if _runs() else 0.0, dt * BREATH)
	var pace := lerpf(1.0, RUN, run)
	if not going():
		return mv * pace
	u += dt / T
	keep -= dt
	if keep > 0.0 and u * T >= NEXT:
		_begin()
	var p: Vector2 = s.player.p
	stuck = stuck + dt if last != Vector2.INF and p.distance_to(last) < 20.0 * dt else 0.0
	last = p
	if u >= 1.0 or stuck > STUCK or _stairs():
		stop()
		return mv * pace
	if mv.length() > 0.3:
		dir = dir.rotated(clampf(dir.angle_to(mv), -STEER * dt, STEER * dt))
	puff -= dt
	if puff <= 0.0 and u < Tumble.UP:
		puff = PUFF
		puffs.append({"p": p + dir * 8.0 + dir.orthogonal() * (3.0 if puffs.size() % 2 else -3.0), "z": s.floor_z(p), "t": 0.0, "a": float(count) + u * 9.0})
	return dir * lerpf(FAST * lerpf(1.0, RUN_IN, run), maxf(SLOW, pace), 1.0 - (1.0 - u) * (1.0 - u))

## You, in the pose the scene would have you in or in the slide. z: the floor
## and whatever the walk adds to it.
func draw(v, z: float, order: float, pose: String):
	var pl: Dictionary = s.player
	for q in puffs:
		var k := clampi(int(float(q.t) / PUFF_T * 5.0), 0, 4)
		v.put("vx_act_dust_%d" % k, q.p, float(q.a), 0.34, Color(0, 0, 0, 1), float(q.z) - 5.0, (q.p as Vector2).y + 0.05)
	if not going():
		s.g.personal.draw(v, pl.p, pl.face, z, order, pose)
		return
	s.g.personal.draw(v, pl.p, dir.angle(), s.floor_z(pl.p) + Tumble.lift(u, on), order, Tumble.pose(u, "", on), {}, 0.0, Tumble.angle(u, on))
