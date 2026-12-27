extends RefCounted
## The assault walk: how your feet and hips go while your gun is up. Your
## chest, head and gun stay dead level and on your aim; only what is worked out
## here moves. Nothing is drawn here.
##
## A foot on the floor stays where it landed until it lifts, whatever you do,
## so it never skates: the walk is a string of steps, each aimed at where you
## will be when it lands. Forwards you roll from heel to toe, backwards from toe
## to heel, sideways the feet stay flat and never cross. The hips turn towards
## the way you go, as far as a waist twists; past that you walk backwards.
## Standing, you step round only once your aim has left your feet behind.
##
##   var walk := Glide.new()
##   walk.step(p, face, dt)            # every frame, with where you really are
##   walk.feet[0]                      # left, then right: at, z, pitch, turn
##   walk.hips                         # which way the hips face, radians

const PX := 0.75                  # a fine voxel in world units
const TWIST := 0.87               # the most the hips turn from your aim, radians (50 degrees)
const BACK := 0.17                # this far past square on before you walk backwards (or forwards again)
const APART := 3.5 * PX           # a foot from the middle line, walking
const WIDE := 4.5 * PX            # and standing
const LEAD := 2.5 * PX            # standing, the left foot is this far ahead, the right as far behind
const NARROW := 2.5 * PX          # feet come no nearer the middle line than this
const HIGH := 2.2 * PX            # how high a foot is lifted: low, feeling for the floor
const REACH := 11.5               # the most ground a foot covers while it is down
const SLOW := 4.0                 # under this many units a second you are standing
const LATE := 0.7                 # standing: your feet are this far off your aim before you step round
const OFF := 2.6                  # or this far from where they should be
const SHUFFLE := 0.13             # seconds such a step takes
const HEEL := 0.38                # toe up as the heel lands, radians
const TOE := 0.55                 # heel up as the toe leaves
const JUMP := 40.0                # further than this in a frame and you were put there, not walked
const SINK := 2.0 * PX            # how much lower the hips sit, knees bent

class Foot extends RefCounted:
	var side := 1.0               # 1 left, -1 right
	var at := Vector2.ZERO        # where it is, in the world
	var z := 0.0                  # the sole above the floor
	var pitch := 0.0              # over 0: toe up
	var turn := 0.0               # which way it points
	var down := true
	var from := Vector2.ZERO
	var from_turn := 0.0
	var u := 0.0                  # how far through its step

var feet: Array[Foot] = []
var hips := 0.0
var sink := 0.0                   # eases to SINK
var phase := 0.0                  # of a whole stride: the left foot lands at 0, the right at 0.5
var going := false
var back := false                 # walking backwards
var was := Vector2.INF
var v := Vector2.ZERO             # how fast you really go, smoothed

func _init():
	for side in [1.0, -1.0]:
		var f := Foot.new()
		f.side = side
		feet.append(f)

## Feet under you at once: you have just raised your gun, or been put somewhere.
func reset(p: Vector2, face: float):
	was = p
	v = Vector2.ZERO
	hips = face
	going = false
	back = false
	for f in feet:
		f.at = _home(f, p, face, true)
		f.turn = face
		f.z = 0.0
		f.pitch = 0.0
		f.down = true

## heavy: 0 light armour, 1 heavy: shorter, flatter steps and a slower settle.
func step(p: Vector2, face: float, dt: float, heavy := 0.0):
	if dt <= 0.0:
		return
	if was == Vector2.INF or p.distance_to(was) > JUMP:
		reset(p, face)
	var gone := p - was
	was = p
	v = v.lerp(gone / dt, minf(1.0, dt * 24.0))
	sink = move_toward(sink, SINK, dt * SINK / lerpf(0.12, 0.2, heavy))
	var speed := v.length()
	var rel := angle_difference(face, v.angle()) if speed > SLOW else 0.0
	if speed > SLOW:
		back = absf(rel) > PI * 0.5 + (-BACK if back else BACK)
	var way := face
	if speed > SLOW:
		way = face + clampf(wrapf(rel + (PI if back else 0.0), -PI, PI), -TWIST, TWIST)
	if speed > SLOW:
		_walk(p, face, way, gone.length(), speed, heavy)
	else:
		_stand(p, face, dt)
		way = face + clampf(angle_difference(face, lerp_angle(feet[0].turn, feet[1].turn, 0.5)), -TWIST, TWIST)
	hips = lerp_angle(hips, way, 1.0 - exp(-dt * lerpf(16.0, 12.0, heavy)))
	hips = face + clampf(angle_difference(face, hips), -TWIST, TWIST)

## The part of a stride each foot is down for: slow, both feet are down
## between steps; fast, you spring from one to the other.
static func duty(speed: float) -> float:
	return clampf(remap(speed, 40.0, 115.0, 0.6, 0.38), 0.38, 0.6)

## The ground a foot covers while it is down. across: how far you go sideways
## to your hips, 0..1: those steps are short, or the feet would cross.
static func reach(speed: float, heavy := 0.0, across := 0.0) -> float:
	return minf(REACH, 7.0 + speed * 0.07) * lerpf(1.0, 0.88, heavy) * (1.0 - 0.45 * across)

func _home(f: Foot, p: Vector2, a: float, still: bool) -> Vector2:
	var fwd := Vector2.from_angle(a)
	var left := Vector2(fwd.y, -fwd.x)          # y runs down the screen
	return p + left * f.side * (WIDE if still else APART) + fwd * (LEAD * f.side if still else 0.0)

func _walk(p: Vector2, face: float, way: float, gone: float, speed: float, heavy: float):
	var dir := v / speed
	var on := duty(speed)
	var ahead := cos(angle_difference(way, v.angle()))     # 1 forwards, 0 sideways, -1 backwards
	var across := sqrt(1.0 - ahead * ahead)
	var cover := reach(speed, heavy, across)
	var long := cover / on                             # the ground of a whole stride, left and right
	if not going:
		going = true
		# the foot left furthest behind goes first; sideways the one on that side, or it would cross
		var first := 0 if ((feet[0].at - feet[1].at).dot(dir) < 0.0) != (across > 0.5) else 1
		phase = on + 0.5 * first
	phase = fposmod(phase + gone / long, 1.0)
	for f in feet:
		var k := fposmod(phase + (0.0 if f.side > 0.0 else 0.5), 1.0)
		if k < on:                                         # on the floor, your weight rolling over it
			if not f.down:
				_land(f, f.at)
			f.z = 0.0
			var q := k / on
			f.pitch = _roll(q, ahead)
			continue
		if f.down:
			f.down = false
			f.from = f.at
			f.from_turn = f.turn
			f.u = 0.0
		f.u = maxf(f.u, (k - on) / (1.0 - on))
		# where you will be when it lands, and half its time on the floor beyond
		var to := _home(f, p, way, false) + dir * long * ((1.0 - k) + on * 0.5)
		to = _clear(f, to, p + dir * long * (1.0 - k), way, across * cover * 0.25)
		_swing(f, to, way)
		f.z *= lerpf(1.0, 0.75, heavy)
		f.pitch = lerpf(_roll(1.0, ahead), _roll(0.0, ahead), smoothstep(0.1, 0.9, f.u))

## Toe up as you land on the heel, flat under you, heel up as you leave the toe;
## backwards the other way about, sideways flat.
static func _roll(q: float, ahead: float) -> float:
	var on_heel := HEEL * (1.0 - smoothstep(0.0, 0.25, q))
	var on_toe := TOE * smoothstep(0.65, 1.0, q)
	return (on_heel - on_toe) * maxf(ahead, 0.0) + (on_toe * 0.6 - on_heel) * maxf(-ahead, 0.0)

## Keep a foot on its own side of the middle line, and set it down wider by
## `room` when you go sideways: the ground under you closes the gap again.
func _clear(f: Foot, to: Vector2, mid: Vector2, way: float, room: float) -> Vector2:
	var fwd := Vector2.from_angle(way)
	var out := Vector2(fwd.y, -fwd.x) * f.side
	var y := (to - mid).dot(out)
	return to + out * maxf(room, NARROW - y)

func _swing(f: Foot, to: Vector2, way: float):
	var e := smoothstep(0.0, 1.0, f.u)
	f.at = f.from.lerp(to, e)
	f.turn = lerp_angle(f.from_turn, way, e)
	f.z = HIGH * sin(PI * f.u)

func _land(f: Foot, at: Vector2):
	f.at = at
	f.z = 0.0
	f.down = true

## Not going anywhere: finish the step you are in, then bring one foot at a
## time to where it belongs.
func _stand(p: Vector2, face: float, dt: float):
	if going:
		going = false
		back = false
		for f in feet:
			if not f.down:                                 # set it down square, from where it is now
				f.from = f.at
				f.from_turn = f.turn
				f.u = minf(f.u, 0.4)
	for f in feet:
		f.pitch = move_toward(f.pitch, 0.0, dt * 6.0)
		if f.down:
			continue
		f.u = minf(1.0, f.u + dt / SHUFFLE)
		_swing(f, _home(f, p, face, true), face)
		if f.u >= 1.0:
			_land(f, f.at)
	if not (feet[0].down and feet[1].down):
		return
	var worst: Foot = null
	var most := 1.0
	for f in feet:
		var bad := maxf(absf(angle_difference(f.turn, face)) / LATE, f.at.distance_to(_home(f, p, face, true)) / OFF)
		if bad > most:
			most = bad
			worst = f
	if worst != null:
		worst.down = false
		worst.from = worst.at
		worst.from_turn = worst.turn
		worst.u = 0.0
