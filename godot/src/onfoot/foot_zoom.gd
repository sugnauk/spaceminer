extends RefCounted
## On-foot camera zoom, shared by every walkable scene (exchange, hangar and
## ship pads, sales hall, home base, derelicts). The scene keeps its own base
## zoom and multiplies it by `level`, so each one stays framed the way it was
## built and the player only nudges it in or out. VIEW_DEG below is the one
## on-foot camera angle every scene reads. Inside a ship (v0.55) the camera
## used to swing near top-down so no wall stood in the way; since v0.170 it
## keeps an angled view (SHIP_DEG). Nothing aboard a ship fades any more;
## outdoors and in halls, what would hide you still does (xray(),
## shaders/voxel.gdshader xray_*).
## ship_angle: hangars, walking your ship in space, base hangars.
##
## Input: the flight zoom actions (mouse wheel, or the stick clicks on a pad),
## a trackpad or Android pinch (magnify gesture), and on touch a two-finger
## pinch or the + / - buttons (src/ui/touch.gd calls step()). The level lasts
## for the session, across scenes.

## On-foot camera angle, degrees from straight down (65 in v0.23, 55 in
## v0.27.1, 42 in v0.37: steeper so you can see what's going on around you).
const VIEW_DEG := 42.0
## Inside a ship's cutaway (its deck in a hangar, or walking it in space):
## 12 (near top-down) until v0.170; now the on-foot angle, pulled back a
## little so more of the deck fits.
const SHIP_DEG := 42.0
const SHIP_ZOOM := 0.85
const ANGLE_EASE := 6.0

## Ease the camera angle toward the ship view (inside true) or the normal
## on-foot view. dt 0 snaps (a scene's first frame).
static func ship_angle(cur: float, inside: bool, dt: float) -> float:
	var want := SHIP_DEG if inside else VIEW_DEG
	if dt <= 0.0:
		return want
	var nxt := lerpf(cur, want, minf(1.0, dt * ANGLE_EASE))
	return want if absf(nxt - want) < 0.05 else nxt

## Ease the see-through walls in (inside a ship) or out. dt 0 snaps.
const XRAY_EASE := 5.0
static func xray(cur: float, inside: bool, dt: float) -> float:
	var want := 1.0 if inside else 0.0
	if dt <= 0.0:
		return want
	return move_toward(cur, want, dt * XRAY_EASE)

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
	return rest or absf(now.x - baked.x) > baked.x * 0.12 or absf(now.y / now.x - baked.y / baked.x) > 0.035     # nearer or lower
