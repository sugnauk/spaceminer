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
## Drawing (models: art/voxel/pipeline/docking.py, vx_bd_*): the slats lock
## tooth in slot and carry one big chevron; lock pins hold them to the
## pillars until the klaxon stops; a cog on each pillar turns while they
## move, beacons spin on the deck beside them and lamps chase along the
## sill. The frame is drawn over the slats, so they slide up behind the
## header; the room's OutsideMask hides them once they're above the door.
## The shield is a skin of hexagons (Field, shaders/field.gdshader).

const V := 1.5
const WARN_T := 1.1
const OPEN_T := 2.6
const CLOSE_T := 2.2
const SLATS := 4
const LOCK_T := 0.45             # the lock pins' stroke
const LOCKS := [32.0, 53.0]      # their heights (voxels)
const SLAT_H := 21.0             # voxels per slat
const SILL := 2.0                # voxels from the deck to the bottom slat
const OPENING := Vector2(80.0, 85.0)   # half width, top of the opening (voxels)
const AMBER := Color(1.0, 0.7, 0.25)
const SHIELD := Color(0.35, 0.8, 1.0)

var kit := "vx_bd_"              # whose frame and slats (hangar_kit.gd styles)
var k := 0.0                     # 0 shut .. 1 open
var want := false
var warn := 0.0                  # time spent warning before the slats move
var lock := 1.0                  # 1 the pins are home, 0 drawn back
var ripple := -1.0               # 0..1 while a hull crosses the shield
var ripple_at := 0.5             # where along the door it crossed (0..1)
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
	lock = 0.0 if open else 1.0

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
	var home := 0.0 if k > 0.0 or (want and warn >= WARN_T - LOCK_T) else 1.0
	lock = move_toward(lock, home, dt / LOCK_T)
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

## A hull is passing through, at this share of the door's width: ripple the
## shield.
func pulse(at := 0.5):
	if ripple < 0.0:
		ripple = 0.0
		ripple_at = clampf(at, 0.0, 1.0)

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
	var u := V * ds
	if k > 0.0 and not see_through:
		v.put("vx_int_bay_door_tall", p, 0.0, ds, tint, 0.0, door_y - 0.3)
	for i in range(SLATS):
		var z := (SILL + SLAT_H * i + slat_rise(i)) * u
		if z < (OPENING.y + 4.0) * u:
			v.put(kit + "slat_%d" % i, p, 0.0, ds, tint, z, door_y - 0.2 + i * 0.01)
	v.put(kit + "frame", p, 0.0, ds, tint, 0.0, door_y)
	var turn := posmod(int(slat_rise(SLATS - 1) * 0.55), 4)
	for s: float in [-1.0, 1.0]:
		if lock > 0.02:
			for z: float in LOCKS:
				v.put("vx_bd_bolt", p + Vector2(s * (OPENING.x + 3.5 - 7.5 * lock) * u, 4.0 * u), 0.0 if s < 0.0 else PI, ds, tint, (z - 3.5) * u, door_y - 0.05)
		v.put("vx_bd_gear_%d" % (turn if s < 0.0 else 3 - turn), p + Vector2(s * (OPENING.x + 4.0) * u, 6.0 * u), 0.0, ds * 0.75, tint, 72.0 * u, door_y + 0.1)
		v.put("vx_bd_beacon_%d" % (posmod(int(t * 9.0), 8) if alarm() else 8), beacon_p(s, x, door_y, ds), 0.0 if s < 0.0 else PI, ds, tint, 0.0)
	if alarm():
		# lamps chasing in to the middle as it opens, out as it shuts
		var m := 6
		var lit := int(t * 9.0) % m
		if not want:
			lit = m - 1 - lit
		for s: float in [-1.0, 1.0]:
			v.put("vx_bd_lamp", p + Vector2(s * (OPENING.x - 7.0 - lit * 13.0) * u, 7.0 * u), 0.0, ds, tint, 0.0)

## Where a side's beacon stands: on the deck by the pillar's foot.
func beacon_p(s: float, x: float, door_y: float, ds: float) -> Vector2:
	return Vector2(x + s * (OPENING.x - 1.0) * V * ds, door_y + 13.0 * V * ds)

## Voxel lights: the beacons while it moves, the shield's glow on the deck.
func lights(v, x: float, door_y: float, ds: float):
	if alarm():
		for s: float in [-1.0, 1.0]:
			# each beam sweeps round the deck
			var way := Vector2.from_angle(t * 7.07 + (0.0 if s < 0.0 else PI))
			v.add_light(beacon_p(s, x, door_y, ds) + Vector2(way.x, absf(way.y)) * 46.0 * ds, 14.0 * ds, 105.0 * ds, AMBER, 1.7)
	elif want:
		v.add_light(Vector2(x, door_y + 8.0), 20.0 * ds, 170.0 * ds, SHIELD, 0.5 + 0.4 * shield() + 0.15 * sin(t * 2.0) + (1.4 * (1.0 - ripple) if ripple >= 0.0 else 0.0))

## The shields of a room's doors, over its voxels: one node for them all.
## The room has doors (BayDoor per bay), BAYS, bay_centre(), door_scale(),
## DOOR_Y and vox.
class Field extends Node2D:
	const SHADER := preload("res://shaders/field.gdshader")
	var room

	func _init(r):
		room = r
		var n := FastNoiseLite.new()
		n.seed = 11
		n.frequency = 0.03
		n.fractal_octaves = 3
		material = ShaderMaterial.new()
		material.shader = SHADER
		material.set_shader_parameter("noise", ImageTexture.create_from_image(n.get_seamless_image(128, 128)))

	func _process(_dt):
		queue_redraw()

	func _draw():
		if room.external or room.aboard:
			return
		var vt: float = room.vox.view_tan
		for b in range(room.BAYS):
			var d = room.doors[b]
			var up: float = d.shield()
			if up <= 0.0:
				continue
			var ds: float = room.door_scale(b) * V
			var hw := OPENING.x * ds
			var y1: float = room.DOOR_Y - OPENING.y * ds * vt
			var x: float = room.bay_centre(b).x
			draw_texture_rect(white(), Rect2(x - hw, y1, hw * 2.0, room.DOOR_Y - SILL * ds * vt - y1), false,
				Color(maxf(0.0, d.ripple), d.ripple_at, float(b) * 0.17, up))

	static var _white: Texture2D = null
	static func white() -> Texture2D:
		if _white == null:
			var im := Image.create(2, 2, false, Image.FORMAT_RGBA8)
			im.fill(Color.WHITE)
			_white = ImageTexture.create_from_image(im)
		return _white
