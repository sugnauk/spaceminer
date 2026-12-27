extends RefCounted
## The camera leans in while you look at something in a station shop
## (exchange.gd). It starts once you have stood still at a display for a
## moment, stays while you step from one display to the next, and eases back
## out when you walk on, so passing by moves nothing. The player's own zoom
## (onfoot/foot_zoom.gd) still counts: someone already close gets less of it.
## Off with reduced motion.

const FootZoom := preload("res://src/onfoot/foot_zoom.gd")

const WAIT := 0.35              # standing still at a display this long, seconds
const LINGER := 0.8             # and this long away from any before it lets go
const CLOSE := 1.5              # how much nearer
const MOST := 1.75              # together with the player's own zoom
const EASE := 3.6
## Where on the screen the thing then stands, beside its card (shop_panel.gd),
## as parts of the view: on touch the card is wider and leaves the buttons free.
const PLACE := Vector2(0.38, 0.5)
const PLACE_TOUCH := Vector2(0.19, 0.46)

var k := 0.0                    # 0 out, 1 leaning in
var on := false
var still_t := 0.0
var off_t := 0.0
var at := Vector2.ZERO          # what you look at, as drawn

## One frame. d: the display you are at, or {}; seen: where it is drawn;
## moving: you are walking; held: a window is open, so nothing moves.
func step(dt: float, d: Dictionary, seen: Vector2, moving: bool, allowed: bool, held: bool):
	if held:
		return
	if d.is_empty() or not allowed:
		still_t = 0.0
		off_t += dt
		if off_t > LINGER or not allowed:
			on = false
	else:
		off_t = 0.0
		still_t = 0.0 if moving else still_t + dt
		if still_t >= WAIT and not on:
			on = true
			if k <= 0.0:
				at = seen
		if on:
			at = at.lerp(seen, minf(1.0, dt * EASE * 1.5))
	var want := 1.0 if on else 0.0
	k = lerpf(k, want, minf(1.0, dt * EASE))
	if absf(k - want) < 0.004:
		k = want

func reset():
	k = 0.0
	on = false
	still_t = 0.0

func settled() -> bool:
	return k == 0.0 or k == 1.0

## What the scene's zoom is multiplied by.
func factor() -> float:
	return lerpf(1.0, clampf(MOST / FootZoom.shown, 1.0, CLOSE), k)

## Where the camera looks: from the player's own view to the thing.
## half: half the view, in the room's units.
func focus(you: Vector2, half: Vector2, touch: bool) -> Vector2:
	if k <= 0.0:
		return you
	var place := PLACE_TOUCH if touch else PLACE
	return you.lerp(at + (Vector2(0.5, 0.5) - place) * 2.0 * half, k)
