extends RefCounted
## v0.62 hangar space door, shared by station hangars and your home hangar
## (hangar.gd). One per bay. Asked to open, it runs a staged sequence:
##   warn     klaxon and spinning amber beacons on both pillars, the sill
##            lamps chase, the seal lamps on the bottom slat go red (WARN_T);
##   opening  the clamps let go with a clunk, then four heavy slats lift
##            into the header one after another, top slat first, while the
##            atmosphere shield fades up across the opening (OPEN_T);
##   open     the shield shimmers (a ripple runs across it when a hull
##            passes) and the beacons idle on a slow amber pulse;
##   closing  klaxon again, the slats come down bottom-last and seal (CLOSE_T).
## Ships only move through once the door reports open().
##
## Drawing: the open door model (space behind it) at the back, the slats in
## front of it, then the frame alone (vx_int_bay_door_frame) over both, so
## the slats slide up behind the header; the room's OutsideMask hides them
## once they're above the door. The shield and beacon glows are drawn over
## the voxel layer by draw_fx (room space, after the voxels).

const V := 1.5
const WARN_T := 1.1
const OPEN_T := 2.6
const CLOSE_T := 2.2
const SLATS := 4
const SLAT_H := 21.0             # voxels per slat
const SILL := 2.0                # voxels from the deck to the bottom slat
const OPENING := Vector2(80.0, 85.0)   # half width, top of the opening (voxels)
const AMBER := Color(1.0, 0.7, 0.25)
const SHIELD := Color(0.35, 0.8, 1.0)

var k := 0.0                     # 0 shut .. 1 open
var want := false
var warn := 0.0                  # time spent warning before the slats move
var ripple := -1.0               # 0..1 while a hull crosses the shield
var t := 0.0
var events: Array = []           # sounds for the host to play: "klaxon", "door", "seal"

## Ask for the door to open (true) or close (false). Asking again is free.
func request(open: bool):
	if open == want:
		return
	want = open
	warn = 0.0
	events.append("klaxon")

## Snap to a state with no sequence (a scene that starts mid-landing).
func set_open(open: bool):
	want = open
	k = 1.0 if open else 0.0
	warn = WARN_T if open else 0.0

func open() -> bool:
	return want and k >= 1.0

func shut() -> bool:
	return not want and k <= 0.0

## Moving or about to: the beacons spin and the klaxon sounds.
func alarm() -> bool:
	return (want and k < 1.0) or (not want and k > 0.0)

func step(dt: float):
	t += dt
	if ripple >= 0.0:
		ripple += dt / 1.2
		if ripple >= 1.0:
			ripple = -1.0
	if want and k < 1.0:
		if warn < WARN_T:
			warn += dt
			if warn >= WARN_T:
				events.append("door")
			return
		k = minf(1.0, k + dt / OPEN_T)
		if k >= 1.0:
			events.append("seal")
	elif not want and k > 0.0:
		if k >= 1.0:
			events.append("door")
		k = maxf(0.0, k - dt / CLOSE_T)
		if k <= 0.0:
			events.append("seal")

## A hull is passing through: ripple the shield.
func pulse():
	if ripple < 0.0:
		ripple = 0.0

## Height (voxels) slat i (0 = bottom) has risen by. Opening, the top slat
## goes first and each one below follows; a small judder as the clamps let
## go. Closing runs the same curve backwards.
func slat_rise(i: int) -> float:
	var a := float(SLATS - 1 - i) * 0.13
	var s := smoothstep(a, a + 0.6, k)
	var judder := 0.0
	if alarm() and k > 0.0 and k < 0.08:
		judder = sin(t * 60.0) * 0.4
	return s * (OPENING.y + 6.0 - SILL) + judder

## How strongly the atmosphere shield shows (0..1).
func shield() -> float:
	return smoothstep(0.15, 0.6, k)

# --------------------------------------------------------------- draw

## Queue the door's voxels: at (x, door_y), scale ds, tint the room's slot.
## see_through: no painted backdrop in the opening, so what is really out
## there (stars, a hull flying in: hangar.gd, bay_fly.gd) shows through it.
func draw(v, x: float, door_y: float, ds: float, tint: Color, see_through := false):
	var p := Vector2(x, door_y)
	if k > 0.0 and not see_through:
		v.put("vx_int_bay_door_tall", p, 0.0, ds, tint, 0.0, door_y - 0.3)
	for i in range(SLATS):
		var z := (SILL + SLAT_H * i + slat_rise(i)) * V * ds
		if z < (OPENING.y + 4.0) * V * ds:
			v.put("vx_int_bay_door_slat_low" if i == 0 else "vx_int_bay_door_slat", p, 0.0, ds, tint, z, door_y - 0.2 + i * 0.01)
	v.put("vx_int_bay_door_frame", p, 0.0, ds, tint, 0.0, door_y)

## Voxel lights: the beacons while it moves, the shield's glow on the deck.
func lights(v, x: float, door_y: float, ds: float):
	var hw := (OPENING.x + 4.0) * V * ds
	var top := 80.0 * V * ds
	if alarm():
		var spin := t * 7.0
		for s: float in [-1.0, 1.0]:
			var f := 0.5 + 0.5 * sin(spin + (0.0 if s < 0.0 else PI))
			v.add_light(Vector2(x + s * hw, door_y + 10.0), top, 150.0 * ds, AMBER, 0.4 + 1.1 * f)
	elif want:
		v.add_light(Vector2(x, door_y + 8.0), 20.0 * ds, 170.0 * ds, SHIELD, 0.5 + 0.4 * shield() + 0.15 * sin(t * 2.0))

## Shield and beacon glows over the voxels. ci draws in room space; vt is
## the view tangent (heights lift a point up the screen by h * vt).
func draw_fx(ci: CanvasItem, x: float, door_y: float, ds: float, vt: float):
	var hw := OPENING.x * V * ds
	var y0 := door_y - SILL * V * ds * vt
	var y1 := door_y - OPENING.y * V * ds * vt
	var sh := shield()
	if sh > 0.0:
		var a := 0.16 * sh
		ci.draw_rect(Rect2(x - hw, y1, hw * 2.0, y0 - y1), Color(SHIELD, a))
		# scan bands drifting down the field
		var n := 7
		for i in range(n):
			var f := fmod(float(i) / n + t * 0.12, 1.0)
			var yy := lerpf(y1, y0, f)
			ci.draw_line(Vector2(x - hw, yy), Vector2(x + hw, yy), Color(SHIELD, 0.22 * sh * sin(f * PI)), 1.5)
		ci.draw_line(Vector2(x - hw, y0), Vector2(x + hw, y0), Color(SHIELD, 0.55 * sh), 1.5)
		ci.draw_line(Vector2(x - hw, y1), Vector2(x + hw, y1), Color(SHIELD, 0.35 * sh), 1.0)
		if ripple >= 0.0:
			# a hull crossing: a bright ring spreading from the middle
			var r := ripple * hw * 1.3
			var c := Vector2(x, lerpf(y1, y0, 0.55))
			var pts := PackedVector2Array()
			for j in range(33):
				var ang := TAU * j / 32.0
				var q := c + Vector2(cos(ang) * r, sin(ang) * r * 0.5)
				q.x = clampf(q.x, x - hw, x + hw)
				q.y = clampf(q.y, y1, y0)
				pts.append(q)
			ci.draw_polyline(pts, Color(0.75, 0.95, 1.0, 0.5 * (1.0 - ripple) * sh), 2.0)
	if alarm():
		var spin := t * 7.0
		var bh := door_y - 80.0 * V * ds * vt
		for s: float in [-1.0, 1.0]:
			var bx := x + s * (OPENING.x + 4.0) * V * ds
			var f := 0.5 + 0.5 * sin(spin + (0.0 if s < 0.0 else PI))
			ci.draw_circle(Vector2(bx, bh), 7.0 * ds, Color(AMBER, 0.15 + 0.35 * f))
			ci.draw_circle(Vector2(bx, bh), 3.0 * ds, Color(1.0, 0.9, 0.6, 0.4 + 0.6 * f))
			# the rotating beam sweeping the deck below
			var dir := Vector2(cos(spin + (0.0 if s < 0.0 else PI)), 0.5 + 0.5 * absf(sin(spin)))
			var tip := Vector2(bx, bh) + dir * 60.0 * ds
			ci.draw_colored_polygon(PackedVector2Array([Vector2(bx, bh), tip + Vector2(0, -8.0 * ds), tip + Vector2(0, 8.0 * ds)]), Color(AMBER, 0.08 + 0.1 * f))
		# sill chase lamps along the threshold
		var m := 12
		var lit := int(t * 10.0) % m
		for i in range(m):
			var q := Vector2(x - hw + (i + 0.5) * hw * 2.0 / m, door_y + 5.0)
			var on: bool = i == lit or i == (lit + m / 2) % m
			ci.draw_circle(q, 2.4 * ds, Color(1.0, 0.45 if not want else 0.75, 0.2, 0.9 if on else 0.25))
