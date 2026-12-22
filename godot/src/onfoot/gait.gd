class_name Gait
const Folk := preload("res://src/onfoot/folk.gd")
## v0.57 smoother on-foot walking, shared by the player and every walking
## NPC. The walk cycle runs 8 frames a stride instead of flipping between
## two: contact, half stride, passing (legs together), half stride, the
## other contact, and back. The in-between models are the `_walk0h` and
## `_walk1h` sprites (art/voxel/pipeline characters.py, suits.py). The body
## rises softly through the passing pose and settles on each contact, and
## in the social spaces your steps ease in and out instead of snapping
## from standing to full speed.

## Distance walked for one full cycle (left step and right step).
const STRIDE := 18.0
## The cycle, one entry per eighth of a stride, each centred on its moment.
const CYCLE := ["walk0", "walk0h", "idle", "walk1h", "walk1", "walk1h", "idle", "walk0h"]
## How high the body rises at the passing pose, in world units.
const BOB := 0.9
## Input easing: how fast your walk speed ramps (full speed / stop in 1/ACCEL s).
const ACCEL := 9.0
## Turn rate for lerp_angle (a smooth ease towards where you are heading).
const TURN := 12.0

## The pose for a distance walked: walk0, walk0h, idle, walk1h, walk1.
static func pose(dist: float, moving: bool) -> String:
	if not moving:
		return "idle"
	return CYCLE[posmod(int(floor(dist / STRIDE * 8.0 + 0.5)), 8)]

## A sprite name for a base model: base + "_" + pose. When the base has no
## in-between frames (or the voxel layer v isn't given) the half strides
## fall back to the nearer contact pose.
static func frame(base: String, dist: float, moving: bool, v = null) -> String:
	var ps := pose(dist, moving)
	if ps.ends_with("h") and v != null and not v.has_sprite(base + "_" + ps):
		ps = ps.left(5)
	return base + "_" + ps

## Body lift for a distance walked: 0 on each contact, BOB at the passing
## pose, with no hard bounce at the bottom.
static func bounce(dist: float, moving: bool, amp := BOB) -> float:
	if not moving:
		return 0.0
	return amp * 0.5 * (1.0 - cos(dist / STRIDE * TAU * 2.0))

## Eased move input: the stick or keys feed a smoothed vector kept on the
## body ("ease_v"), so starting and stopping take a beat instead of a frame.
static func ease_move(body: Dictionary, dir: Vector2, dt: float) -> Vector2:
	var mv: Vector2 = body.get("ease_v", Vector2.ZERO)
	# not walked last frame (a menu, a seat, a lift): start from standing
	var fr := Engine.get_process_frames()
	if fr - int(body.get("ease_f", -9)) > 2:
		mv = Vector2.ZERO
	body.ease_f = fr
	mv = mv.move_toward(dir.limit_length(1.0), dt * ACCEL)
	body.ease_v = mv
	return mv

## Ease a facing angle towards a target.
static func turn(face: float, to: float, dt: float, rate := TURN) -> float:
	return lerp_angle(face, to, minf(1.0, dt * rate))

## Someone at work who isn't in a crowd: walking, standing, or doing something
## (act: an acts.gd pose name). who: how they look (folk.gd); left out, a
## dockhand. tint.b is a highlight. lift: the height the feet stand at; the
## walk bob is added in folk.gd.
static func crew(v, p: Vector2, face: float, tint: Color, lift: float, order: float, dist: float, moving: bool, act := "", who := {}, turn := 0.0):
	if who.is_empty():
		if plain.is_empty():
			plain = Folk.make("dockhand", 0)
		who = plain
	if act == "":
		Folk.draw(v, who, p, face, lift, order, dist, moving, "", "", turn, tint.b)
		return
	var acts: GDScript = load("res://src/onfoot/acts.gd")
	var a: Dictionary = acts.parse(act)
	Folk.draw(v, who, p, face, lift, order, dist, moving, str(a.arms), str(a.legs) if a.low else "", turn, tint.b)
	acts.put_tool(v, a, p, face, lift, order)

static var plain := {}

# ------------------------------------------------------------ down stairs
# A flight (vx_int_stairs) is 12 treads over two tiles. You come down it two
# treads a step, and the steps are tied to where you are on it, so each foot
# lands on a tread: your weight stays on the back foot while the other swings
# past and reaches, then you drop on to it.

const FLIGHT := 48.0            # length of a flight, world units
const RISE := 36.0              # and its height
const FALL := 8.0               # along the flight from one footfall to the next
const LAND := 2.25              # the first footfall, this far from the top
const DOWN_SPEED := 0.6         # of your walking speed (0.75 going up)

## Coming down: true, and stays so if you stop there. Sideways changes nothing.
static func heading(body: Dictionary, dir: Vector2, dt: float):
	if absf(dir.y) > 0.05:
		body["down"] = dir.y > 0.0
	body["down_k"] = move_toward(float(body.get("down_k", 0.0)), 1.0 if body.get("down", false) else 0.0, dt * 8.0)

## Where you are in the walk down, k the way up the flight (1 the top):
## [step, how far through it].
static func _down(k: float) -> Array:
	var q := ((1.0 - k) * FLIGHT - LAND) / FALL
	return [int(floor(q)), q - floor(q)]

static func down_pose(k: float) -> String:
	var d := _down(k)
	var f := float(d[1])
	var foot := posmod(int(d[0]) + (0 if f < 0.22 else 1), 2)
	return "down%d%s" % [foot, "" if f < 0.22 or f >= 0.85 else ("p" if f < 0.58 else "r")]

## Height to add to the even slope of the flight, so you stand on its treads.
static func down_lift(k: float) -> float:
	var d := _down(k)
	var on := RISE - RISE / 12.0 * (2.0 * int(d[0]) + 1.0)       # the tread you landed on last
	return clampf(on - RISE / 6.0 * smoothstep(0.35, 1.0, float(d[1])), 0.0, RISE) - RISE * k

## The same place in the ordinary walk cycle, for people with no poses of
## their own for stairs.
static func down_dist(k: float) -> float:
	var d := _down(k)
	return (int(d[0]) + float(d[1])) * STRIDE * 0.5

## The arms that go with a pose: coming down stairs they swing as in the walk.
static func arms_of(pose: String) -> String:
	if not pose.begins_with("down"):
		return pose
	return "idle" if pose.ends_with("p") else "walk" + pose.substr(4).replace("r", "h")
