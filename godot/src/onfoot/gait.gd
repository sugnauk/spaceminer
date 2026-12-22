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
