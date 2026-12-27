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

## How long the way into each takes, s. "" is back to your ordinary walk.
const KINDS := {"": 0.14, "run": 0.13, "glide": 0.12, "slide": 0.05, "kick": 0.045, "wall": 0.04}
const WALL_T := 0.34
const BANK := 0.055              # how far you lean into a turn, for every radian a second
const TWIST := 1.25              # as far as your chest turns from your hips; past it they come round

var kind := ""
var u := 0.0                     # how far through it, 0..1 (the run: cycles)
var gun := false                 # one is in your hands
var flip := false                # the other leg leads this slide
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
		if how == "slide":
			flip = not flip
	u = at / Moves.RUN_STRIDE if how == "run" else at
	k = minf(1.0, k + dt / float(KINDS[how]))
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
			q = Moves.run(u, gun)
		"glide":
			q = tread
		"slide":
			q = Moves.slide(u)
			if flip:
				q = Moves.mirror(q)
		"kick":
			q = Hits.kick(u)
		"wall":
			q = Moves.wall(u)
		_:
			q = Moves.walk(walk, moving)
	q = Rig.mix(from, q, smoothstep(0.0, 1.0, k)) if k < 1.0 else q
	now = q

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
	var q := Hits.jolt(now, hit_t, hit_k) if hit_t < Hits.JOLT_T else now.duplicate()
	q["ctip"] = float(q.get("ctip", 0.0)) + bank
	q["tip"] = float(q.get("tip", 0.0)) + bank * 0.7
	return Moves.turned(q, -clampf(twist, -TWIST, TWIST)) if absf(twist) > 0.01 else q
