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

## Your gun goes from low, muzzle down, to your hip, to your shoulder, by hold().

const PX := 0.75                  # a fine voxel in world units
const TWIST := 0.87               # the most the hips turn from your aim, radians (50 degrees)
const BACK := 0.17                # this far past square on before you walk backwards (or forwards again)
const APART := 4.6 * PX           # a foot from the middle line, walking
const WIDE := 6.2 * PX            # and standing
const LEAD := 4.0 * PX            # standing, the left foot is this far ahead, the right as far behind
const NARROW := 2.5 * PX          # feet come no nearer the middle line than this
const HIGH := 2.2 * PX            # how high a foot is lifted: low, feeling for the floor
const REACH := 14.0               # the most ground a foot covers while it is down
const SLOW := 4.0                 # under this many units a second you are standing
const LATE := 0.7                 # standing: your feet are this far off your aim before you step round
const OFF := 2.6                  # or this far from where they should be
const SHUFFLE := 0.13             # seconds such a step takes
const HEEL := 0.38                # toe up as the heel lands, radians
const TOE := 0.55                 # heel up as the toe leaves
const JUMP := 40.0                # further than this in a frame and you were put there, not walked
const SINK := 3.8 * PX            # how much lower the hips sit, knees bent

## Where a gun is held, long or not: its grip (ahead, right, up, fine voxels, as
## rig.gd) and how far the muzzle points down, to the right and is tipped over.
## "eye" is as the models have it (guns.py HOLDS), and "left" is the other hand.
const HOLDS := {
	true: {"low": [Vector3(7.5, 5.0, 17.0), 0.55, -0.38, 0.0], "hip": [Vector3(4.0, 8.0, 13.4), -0.05, -0.06, 0.22], "eye": [Vector3(9.5, 5.0, 20.5), 0.0, 0.0, 0.0], "left": Vector3(7.0, -0.6, 0.6)},
	false: {"low": [Vector3(9.5, 0.0, 15.5), 0.66, 0.0, 0.0], "hip": [Vector3(7.5, 5.0, 14.0), -0.02, -0.05, 0.12], "eye": [Vector3(12.5, 0.0, 21.5), 0.0, 0.0, 0.0], "left": Vector3(-0.4, -1.6, -1.0)}}
const UP_T := 0.16                # s from low to your hip, and back

## The gun across you to be loaded, your eyes still over it: muzzle up, tipped so
## the magazine faces your left hand. "well": where that goes in, "bolt": what is
## pulled after (both from the grip, along the gun). BELT is where the next one is.
const LOAD := {
	true: {"at": [Vector3(7.0, 3.5, 18.5), -0.62, -0.42, 0.62], "well": Vector3(5.0, -0.4, -3.6), "bolt": Vector3(3.0, -1.4, 2.0)},
	false: {"at": [Vector3(9.5, 1.5, 19.5), -0.6, -0.4, 0.5], "well": Vector3(-0.4, -0.3, -3.8), "bolt": Vector3(1.0, -1.2, 2.2)}}
const BELT := Vector3(2.5, -8.0, 13.0)
const HOME := 0.47                # of a reload: the new one slams in, as the quick reload opens (quick_load.gd)
const BOLT := 0.78                # and the bolt goes home, into your shoulder
const ROUND_FROM := 0.1           # one at a time: the first starts here, the last is in by ROUND_TO
const ROUND_TO := 0.82
const ROUND := 0.24
const EASE := 45.0                # how quickly your hands get to where a reload has them, a second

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
var up := 0.0                     # the gun: 0 low, 1 at your hip
var eye := 0.0                    # and from there to your shoulder, 1 your eye on the sights
var rise := 0.0                   # over 0 it is on its way up to them, under 0 coming down
var set_t := 9.0                  # s since it got there
var worn := 0.0                   # it goes with your chest: you run
var kit := {}                    # a reload, as refill() has it, eased: {} when your hands are done with it
var heft := {}                    # how heavy you are, a row of heft.gd: feet and hips only, never your chest or gun
var fell := 0                     # feet set down so far, walking: for dust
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

## How you stand now, as the joints of rig.gd: p and face where you are drawn.
## Your chest, head and gun are square on your aim and stay level.
func pose(p: Vector2, face: float) -> Dictionary:
	var turn := angle_difference(face, hips)
	var roll := 0.0                    # your hips tip as each foot takes you; the chest over them does not
	if going:
		roll = 0.035 * float(heft.get("roll", 1.0)) * sin(TAU * (phase + 0.05))
	var out := {"hip": Vector3(0.0, 0.0, 14.0 - sink / PX), "turn": turn, "lean": 0.16, "tip": -roll}
	for f in feet:
		var k := "l" if f.side > 0.0 else "r"
		var at := (f.at - p).rotated(-face) / PX
		out["f" + k] = Vector3(at.x, at.y, f.z / PX)
		out["p" + k] = -f.pitch
		out["t" + k] = angle_difference(face, f.turn) - turn * 0.6      # rig.gd gives it the rest
		out["k" + k] = 0.45 + 0.5 * float(heft.get("knees", 0.0))
	return out

## Your gun this frame. out: up at all; sights: how far your eye is down them,
## 0..1, the same number the spread of your shots goes by; run: you sprint.
func carry(dt: float, out: bool, sights: float, run := false):
	up = move_toward(up, 1.0 if out else 0.0, dt / UP_T)
	worn = move_toward(worn, 1.0 if run else 0.0, dt / UP_T)
	set_t = 0.0 if sights >= 1.0 and eye < 1.0 else set_t + dt
	rise = lerpf(rise, signf(sights - eye), 1.0 - exp(-dt * 40.0))
	eye = sights

## Where a reload has your gun and left hand, u of the way through: how far the
## gun has come "over" to be loaded, your hand on the "well" or the "bolt", "pull"ed
## down off it, gone to your "belt", and the knocks as the magazine goes home
## ("slam") and as the bolt does ("jolt"). slap: s since a quick one, or under 0.
## rounds: one after another.
static func refill(u: float, slap := -1.0, rounds := false) -> Dictionary:
	var o := {"over": smoothstep(0.0, 0.1, u) * (1.0 - smoothstep(BOLT + 0.02, 0.97, u)), "well": smoothstep(0.0, 0.08, u) * (1.0 - smoothstep(0.62, 0.7, u)),
		"bolt": smoothstep(0.62, 0.7, u) * (1.0 - smoothstep(0.86, 0.96, u)), "pull": 0.0, "belt": 0.0, "slam": 0.0, "jolt": _knock((u - BOLT) / 0.12), "rack": smoothstep(0.7, 0.755, u) * (1.0 - smoothstep(0.76, BOLT, u))}
	if rounds:
		o.well = smoothstep(0.0, 0.08, u) * (1.0 - smoothstep(ROUND_TO, 0.9, u))
		o.bolt = 0.0
		o.rack = 0.0
		if u > ROUND_FROM and u < ROUND_TO:
			var c := fmod((u - ROUND_FROM) / ROUND, 1.0)
			o.belt = smoothstep(0.05, 0.35, c) * (1.0 - pow(clampf((c - 0.42) / 0.38, 0.0, 1.0), 2.0))
			o.slam = 0.5 * _knock((c - 0.8) / 0.2)
	else:
		o.pull = smoothstep(0.1, 0.15, u) * (1.0 - smoothstep(0.16, 0.24, u))
		o.belt = smoothstep(0.15, 0.25, u) * (1.0 - pow(clampf((u - 0.33) / (HOME - 0.33), 0.0, 1.0), 2.0))
		o.slam = _knock((u - HOME) / 0.13)
	if slap >= 0.0:
		o.jolt = maxf(float(o.jolt), 1.5 * _knock(slap / 0.2))
	return o

## Up at once, then away.
static func _knock(k: float) -> float:
	return minf(1.0, k * 8.0) * pow(1.0 - k, 2.0) if k > 0.0 and k < 1.0 else 0.0

## Is there a magazine in your hand, u of the way through? The old one as it
## comes out, then the new one from your belt.
static func holding(u: float, rounds := false) -> bool:
	if rounds:
		return u > ROUND_FROM and u < ROUND_TO and absf(fmod((u - ROUND_FROM) / ROUND, 1.0) - 0.57) < 0.25
	return u > 0.1 and u < 0.17 or u > 0.27 and u < HOME + 0.02

## Every frame, whatever you do: to, from refill(), or {} when you aren't at it.
func work(dt: float, to: Dictionary):
	var k := 1.0 - exp(-dt * EASE)
	var most := 0.0
	for n in (to if not to.is_empty() else kit):
		kit[n] = lerpf(float(kit.get(n, 0.0)), float(to.get(n, 0.0)), k)
		most = maxf(most, absf(float(kit[n])))
	if to.is_empty() and most < 0.01:
		kit = {}

## q with the gun in both hands, long or not. weight: 0..1, a heavy one swings
## wider on its way and lands harder.
func hold(q: Dictionary, long: bool, weight := 0.5) -> Dictionary:
	var h: Dictionary = HOLDS[long]
	var a := smoothstep(0.0, 1.0, up)
	var b := smoothstep(0.0, 1.0, eye)
	var is_at := func(i: int): return lerp(lerp(h.low[i], h.hip[i], a), h.eye[i], b)
	var swing := sin(PI * eye) * rise                                  # the muzzle leads the way up, and drops first
	var bump := sin(set_t * 26.0) * exp(-set_t * 16.0) * eye           # it lands in your shoulder
	var k := lerpf(0.6, 1.4, weight)
	var out := q.duplicate()
	out.gun = {"at": (is_at.call(0) as Vector3) + Vector3(1.6 * sin(PI * eye) - 1.1 * bump * k, 0.0, 0.0), "pitch": float(is_at.call(1)) - 0.2 * swing * k + 0.05 * bump * k,
		"yaw": is_at.call(2), "roll": is_at.call(3), "from": h.eye[0], "left": h.left, "grab": worn}
	# your shoulders come round behind it and your cheek goes down on the stock, last
	var cheek := eye * eye
	var free := 1.0 - worn
	for m in [["cturn", (lerpf(0.12 * a, 0.3, b) if long else 0.0) * free], ["clean", lerpf(-0.03 * a, 0.12, b) * free - 0.05 * bump * k], ["nod", 0.13 * cheek], ["ctip", 0.05 * cheek if long else 0.0]]:
		out[m[0]] = float(out.get(m[0], 0.0)) + float(m[1])
	var hip: Vector3 = out.get("hip", Vector3(0, 0, 14))
	out.hip = hip - Vector3(0, 0, 0.8 * b * free)
	return _loading(out, long, k) if not kit.is_empty() else out

func _loading(out: Dictionary, long: bool, k: float) -> Dictionary:
	var l: Dictionary = LOAD[long]
	var u: Dictionary = out.gun
	var over: float = kit.over
	var slam: float = kit.slam
	var jolt: float = kit.jolt
	u.at = (u.at as Vector3).lerp(l.at[0], over) + Vector3(-1.8 * jolt * k, 0.0, 1.6 * slam - 1.0 * float(kit.pull))
	u.pitch = lerpf(u.pitch, l.at[1], over) - 0.16 * slam + 0.08 * float(kit.pull) - 0.1 * jolt
	u.yaw = lerpf(u.yaw, l.at[2], over)
	u.roll = lerpf(u.roll, l.at[3], over) + 0.18 * float(kit.pull) - 0.2 * slam
	var hand: Vector3 = (u.left as Vector3).lerp(l.well, kit.well).lerp(l.bolt, kit.bolt)
	u.left = hand + Vector3(-3.0 * float(kit.rack), -0.6 * float(kit.pull), -4.5 * float(kit.pull))
	u.belt = BELT
	u.reach = clampf(kit.belt, 0.0, 1.0)
	for m in [["cturn", 0.1 * over + 0.22 * jolt * k], ["clean", 0.1 * over + 0.08 * float(kit.pull) - 0.14 * slam - 0.2 * jolt * k], ["ctip", 0.1 * over - 0.1 * slam], ["nod", 0.12 * over], ["look", -0.1 * over - 0.12 * jolt]]:
		out[m[0]] = float(out.get(m[0], 0.0)) + float(m[1])
	return out

## How far that is from where the gun's own model has it, world units: ahead,
## right, up. For what comes out of the muzzle.
func shift(long: bool) -> Vector3:
	var h: Dictionary = HOLDS[long]
	return ((h.hip[0] as Vector3) - (h.eye[0] as Vector3)) * (1.0 - smoothstep(0.0, 1.0, eye)) * PX

## heavy: 0 light armour, 1 heavy: shorter, flatter steps and a slower settle.
func step(p: Vector2, face: float, dt: float, heavy := 0.0):
	if dt <= 0.0:
		return
	if was == Vector2.INF or p.distance_to(was) > JUMP:
		reset(p, face)
	var gone := p - was
	was = p
	v = v.lerp(gone / dt, minf(1.0, dt * 24.0))
	sink = move_toward(sink, SINK - 0.6 * PX * float(heft.get("high", 0.0)), dt * SINK / lerpf(0.12, 0.2, heavy))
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
	return minf(REACH, 8.0 + speed * 0.09) * lerpf(1.0, 0.88, heavy) * (1.0 - 0.45 * across)

func _home(f: Foot, p: Vector2, a: float, still: bool) -> Vector2:
	var fwd := Vector2.from_angle(a)
	var left := Vector2(fwd.y, -fwd.x)          # y runs down the screen
	return p + left * f.side * ((WIDE if still else APART) + 0.4 * PX * float(heft.get("wide", 0.0))) + fwd * (LEAD * f.side if still else 0.0)

func _walk(p: Vector2, face: float, way: float, gone: float, speed: float, heavy: float):
	var dir := v / speed
	var on := duty(speed)
	var ahead := cos(angle_difference(way, v.angle()))     # 1 forwards, 0 sideways, -1 backwards
	var across := sqrt(1.0 - ahead * ahead)
	var cover := reach(speed, heavy, across) * float(heft.get("reach", 1.0))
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
				fell += 1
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
		f.z *= lerpf(1.0, 0.75, heavy) if heft.is_empty() else float(heft.lift)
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
