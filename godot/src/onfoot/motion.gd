extends RefCounted
## Which of your moves is playing, and the way from one into the next: the run,
## the slide, the assault walk (glide.gd), pulling up short at a wall. Each is a pose for every moment
## (moves.gd) that rig.gd puts your joints in. Looks only: how fast and how far
## you go is rolls.gd's and skid.gd's, who say what you are doing with play()
## every frame. With nothing to play you walk and stand as ever (pose()
## is {} and personal.gd draw() goes by its models).
##
## A new move: a function in moves.gd and a row in KINDS.

const Moves := preload("res://src/onfoot/moves.gd")
const Rig := preload("res://src/onfoot/rig.gd")
const Hits := preload("res://src/onfoot/hit_moves.gd")
const Heft := preload("res://src/onfoot/heft.gd")
const DIP_T := 0.16

## How long the way into each takes, s. "" is back to your ordinary walk.
const KINDS := {"": 0.14, "run": 0.13, "glide": 0.12, "slide": 0.05, "kick": 0.045, "wall": 0.04}
const WALL_T := 0.34
const BANK := 0.055              # how far you lean into a turn, for every radian a second
const TWIST := 1.25              # as far as your chest turns from your hips; past it they come round

var kind := ""
var u := 0.0                     # how far through it, 0..1 (the run: cycles)
var gun := false                 # one is in your hands
var flip := false                # your right leg leads this slide, not the left
var walk := 0.0                  # how far you have walked, for the way out of a run and back
var moving := false
var k := 1.0                     # how far into it from what was before
var from := {}
var now := {}
var twist := 0.0                 # your chest is turned this far from the way you go
var bank := 0.0
var tread := {}                  # the assault walk: glide.gd's pose this frame, from your aim
var way := 0.0                   # the way you go
var t := -9.0
var wall_t := 0.0
var hit_t := 9.0                 # since your slide met somebody, s
var hit_k := 1.0
var heft: Dictionary = Heft.MEDIUM   # how heavy you are (heft.gd): whoever plays you sets it
var steps := 0                   # of the run, so far
var dip := 0.0                   # how far a heavy step has the view down, 1 to 0

func _start(to: String, dir: float):
	from = now if not now.is_empty() else Moves.walk(walk, moving)
	if (kind == "glide") != (to == "glide"):       # its feet go by your aim, the others by the way you go
		from = Moves.turned(from, angle_difference(dir, way))
	kind = to
	k = 0.0

## Every frame: what you are doing now, dt after the last. how: "", "run" or
## "slide", or "glide" with its pose in tread; at: how far through it, 0..1, or for a run how far you ran, world
## units; dir: which way you go; aim: which way your chest faces (INF: the same).
func play(how: String, at: float, dir: float, dt: float, aim := INF):
	hit_t += dt
	if wall_t > 0.0:
		wall_t -= dt
		if how == "" and not (moving and wall_t < WALL_T * 0.6):      # any step cuts it short
			how = "wall"
			at = 1.0 - wall_t / WALL_T
		else:
			wall_t = 0.0
	if how != kind or how in ["slide", "kick"] and at < u - 0.3:
		_start(how, dir)
		if how == "slide":                 # whichever foot is ahead goes out in front
			flip = (from.get("fr", Vector3.ZERO) as Vector3).x > (from.get("fl", Vector3.ZERO) as Vector3).x
	u = at / float(heft.stride) if how == "run" else at
	k = minf(1.0, k + dt / (float(KINDS[how]) * (float(heft.settle) if how == "" else 1.0)))
	dip = maxf(0.0, dip - dt / DIP_T)
	if dt > 0.0:
		bank = lerpf(bank, clampf(angle_difference(way, dir) / dt * BANK, -0.32, 0.32) if how in ["run", "slide"] else 0.0, minf(1.0, dt * 9.0))
	way = dir
	twist = angle_difference(dir, aim) if aim != INF else 0.0
	if how == "" and k >= 1.0:
		now = {}
		return
	var q := {}
	match how:
		"run":
			q = Moves.run(u, gun, heft)
		"glide":
			q = tread
		"slide":
			q = Moves.slide(u, heft)
			if flip:
				q = Moves.mirror(q)
		"kick":
			q = Hits.kick(u, heft)
		"wall":
			q = Moves.wall(u)
		_:
			q = Moves.walk(walk, moving)
	if k < 1.0:
		var by := smoothstep(0.0, 1.0, k)
		if how == "":                # coming to rest: a little past it, and back
			by += float(heft.over) * sin(PI * k) * k
		q = Rig.mix(from, q, by)
	now = q

## In a kick: has the boot come down, this frame?
func stamped(before: float) -> bool:
	if kind != "kick" or before >= Hits.KICK_STEP or u < Hits.KICK_STEP:
		return false
	dip = 1.0 if float(heft.shake) > 0.0 else 0.0
	return true

## In a run: has a foot landed since you last asked?
func landed() -> bool:
	var n := int(floorf(u * 2.0))
	if kind != "run" or n == steps:
		steps = n
		return false
	steps = n
	dip = 0.58 if float(heft.shake) > 0.0 else 0.0
	return true

## How far down the view is for it. g: for the settings (screen shake, less motion).
func jolt(g) -> Vector2:
	if dip <= 0.0 or g.settings.get("motion", false):
		return Vector2.ZERO
	return Vector2(0.0, float(heft.shake) * dip * dip * clampf(float(g.settings.get("shake", 1.0)), 0.0, 1.0))

## You ran into something in the middle of it.
func hit():
	wall_t = WALL_T

## Your slide took somebody's legs away (tackle.gd): how hard, 1 or more.
func struck(hard: float):
	hit_t = 0.0
	hit_k = hard

func stop():
	kind = ""
	now = {}
	k = 1.0
	wall_t = 0.0

## Your arms over it, in personal.gd draw()'s words. arms: rolls.gd's, "" for
## empty hands.
static func arms(how: String) -> String:
	return "idle" if how == "" else ("low" if how.begins_with("low") else "aim")

func on() -> bool:
	return not now.is_empty()

## What rig.gd draws, for somebody whose chest faces the aim given to play().
func pose() -> Dictionary:
	if now.is_empty():
		return {}
	var q := Hits.jolt(now, hit_t, hit_k, heft) if hit_t < Hits.jolt_t(heft) else now.duplicate()
	q["ctip"] = float(q.get("ctip", 0.0)) + bank
	q["tip"] = float(q.get("tip", 0.0)) + bank * 0.7
	return Moves.turned(q, -clampf(twist, -TWIST, TWIST)) if absf(twist) > 0.01 else q
