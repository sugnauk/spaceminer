extends RefCounted
## On-foot camera zoom, shared by every walkable scene (exchange, hangar and
## ship pads, sales hall, home base, derelicts). The scene keeps its own base
## zoom and multiplies it by `level`, so each one stays framed the way it was
## built and the player only nudges it in or out. The angle never changes:
## VIEW_DEG below is the one on-foot camera angle every scene reads.
##
## Input: the flight zoom actions (mouse wheel, or the stick clicks on a pad),
## a trackpad or Android pinch (magnify gesture), and on touch a two-finger
## pinch or the + / - buttons (src/ui/touch.gd calls step()). The level lasts
## for the session, across scenes.

## On-foot camera angle, degrees from straight down (65 in v0.23, 55 in
## v0.27.1, 42 in v0.37: steeper so you can see what's going on around you).
const VIEW_DEG := 42.0

const MIN := 0.65               # zoomed out: about half again as much floor
const MAX := 1.6                # zoomed in: close on your character
const STEP := 1.12              # one wheel notch or stick click
const EASE := 8.0

static var level := 1.0         # where the player asked for
static var shown := 1.0         # eased towards level each frame

static func step(f: float):
	level = clampf(level * f, MIN, MAX)

static func reset():
	level = 1.0
	shown = 1.0

## Wheel, pad and pinch-gesture input. True when the event was a zoom (the
## scene then marks it handled). The zoom actions belong to the flight
## context, so they are read straight from the event here rather than through
## controls.hit(), which would hold a pad's stick clicks while on foot. With
## wheel false (derelicts, where the wheel changes weapon) only the pad and
## pinch zoom.
static func handle(e: InputEvent, wheel := true) -> bool:
	if e is InputEventMagnifyGesture:
		step(e.factor)
		return true
	if e is InputEventMouseButton and not wheel:
		return false
	if e.is_echo():
		return false
	if InputMap.has_action("zoom_in") and e.is_action_pressed("zoom_in"):
		step(STEP)
		return true
	if InputMap.has_action("zoom_out") and e.is_action_pressed("zoom_out"):
		step(1.0 / STEP)
		return true
	return false

## The multiplier to draw with this frame.
static func tick(dt: float) -> float:
	shown = lerpf(shown, level, minf(1.0, dt * EASE)) if dt > 0.0 else level
	if absf(shown - level) < 0.002:
		shown = level
	return shown

static func settled() -> bool:
	return shown == level

## Static floors (Voxel.Baked) re-bake when the zoom has moved on by a good
## step or come to rest, not every frame of the ease; in between the old bake
## is drawn scaled. `rest`: the scene's zoom has stopped moving.
static func needs_bake(baked: Vector2, now: Vector2, rest: bool) -> bool:
	if baked == now:
		return false
	if baked.x <= 0.0:
		return true
	return rest or absf(now.x - baked.x) > baked.x * 0.12
