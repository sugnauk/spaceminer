extends RefCounted
## The slide, looks only: you drop off your feet, lean back with one leg out
## along the floor and the other knee up, and come up again over your boots.
## How far and how long you slide is rolls.gd's in a fight and skid.gd's
## everywhere else.
##
## The legs are drawn bent for it (figure.py "slide"), all of you upright; then
## over() leans the whole stack of models that makes a person (personal.gd
## draw()) back about the hips, the way the giants' joints are turned
## (art/limbs.gd), so every suit, pack and helmet slides. Somebody knocked flat
## (rolls.gd lay()) is turned over the same way.

const Packed := preload("res://src/art/packed_tex.gd")
const Limbs := preload("res://src/art/limbs.gd")
const Cloth := preload("res://src/onfoot/cloth.gd")
const Suits := preload("res://src/onfoot/suits.gd")
const PX := 0.75                  # a fine voxel in world units
const HIPS := Vector3(-1, 0, 8)   # what you lean back about: voxels ahead of and above your feet
const MID := Vector3(2, 0, 15)    # what somebody knocked over turns about
const LONG := 15.0                # from there to the crown of your head or your boots
const DEEP := 9.0                 # and to your back or your shins
const DOWN := 0.1                 # this much of the slide goes on getting down
const UP := 0.88                  # and from here you are getting up
const LEAN := 0.62                # how far back you lean, radians
const SINK := 2.6                 # and how much lower that sets you, world units

## Your pose, u of the way through (acts.gd's words). arms: your gun in your
## hands ("rifle", "aim", "low", "lowp"), or "" with nothing in them: one hand
## out ahead, the other trailing on the floor. on: straight out of another slide.
static func pose(u: float, arms := "", on := false) -> String:
	var legs := "slide" if u < UP and (on or u > DOWN) else "kneel"
	return "act:%s:%s%s" % ["swing1" if arms == "" else arms, legs, "" if arms == "" else ":gun"]

## How far down you are: 0 on your feet, 1 in the slide.
static func low(u: float, on := false) -> float:
	return (1.0 if on else smoothstep(0.0, DOWN * 1.8, u)) * (1.0 - smoothstep(UP - 0.1, 1.0, u))

## How far over you are, radians: under 0 is back. Never quite upright, so
## that over() has you for the whole of it.
static func angle(u: float, on := false) -> float:
	return -LEAN * low(u, on) - 0.001

static func lift(u: float, on := false) -> float:
	return -SINK * low(u, on)

## The height somebody stands at, a radians over, so that what is lowest
## touches the floor.
static func rest(a: float) -> float:
	return (Vector2(LONG * cos(a), DEEP * sin(a)).length() - MID.z) * PX

## The chest with its cape or coat as it was modelled: cloth.gd's own swings
## from upright shoulders.
static func torso(v, key: String, p: Vector2, face: float, tint: Color, z: float, order: float, pack: bool, bare := false):
	var cut := "vx_packed_chr_torso_" + key
	if pack and v.has_sprite(cut):
		v.put(cut, p, face, 1.0, tint, z, order + 0.001)
	else:
		v.put(Cloth.bare(v, "vx_chr_torso_" + key, key) if bare else "vx_chr_torso_" + key, p, face, 1.0, tint, z, order + 0.001)
	if bare:
		return                             # what hangs from it swings by itself
	for part in Suits.HANGING.get(key, []):
		v.put("vx_chr_%s_%s" % [part, key], p, face, 1.0, tint, z, order + 0.0011)

## The guns on your straps: all but the one in your hands.
static func slung(guns: Array, held: int) -> Array:
	return guns.slice(0, held) + guns.slice(held + 1) if held >= 0 else guns

## Turn everything put since `from` over by a. Guns on your back (guns_at up
## to guns_to in the queue) go in front of you when your back is to the
## camera; the rest sort themselves out (art/layers.gd).
static func over(v, from: int, guns_at: int, guns_to: int, p: Vector2, face: float, z: float, order: float, a: float, about := MID):
	if Engine.get_process_frames() == Limbs.frame and Limbs.n + v.queue.size() - from > Limbs.ROWS:
		return                             # no room beside a giant: low, but upright
	var f := Vector3(cos(face), sin(face), 0.0)
	var up := Vector3(0, 0, 1)
	var stood := Basis(f, up.cross(f), up)
	var way := Basis(up.cross(f), a) * stood
	var floor_z: float = z + v.up + (float(v.rise.call(p)) if v.rise.is_valid() else 0.0)
	var mid := Vector3(p.x, p.y, floor_z) + stood * about * PX
	var back: bool = v.near(-way.x) > 0.0
	for i in range(from, v.queue.size()):
		var q: Array = v.queue[i]
		var u: float = v.VOXEL * float(q[4])
		var foot := Vector3(q[2].x, q[2].y + float(q[9]) * v.view_tan, q[9])
		var size := Vector3(q[7], Packed.height(q[1]), q[6])
		var row := Limbs.keep(size, way, stood.inverse() * (mid - foot) / u)
		if row.is_empty():
			continue
		var box: Rect2 = row[1]
		box.position += Vector2(size.x, size.y) * 0.5
		var tint: Color = q[5]
		var o: float = q[0]
		if i >= guns_at and i < guns_to:
			o = order + (0.0032 if back else -0.0004)
		v.queue[i] = [o, q[1], Vector2(mid.x, mid.y - (mid.z - float(row[2]) * u) * v.view_tan), 0.0, q[4], Color(tint.r, v.LIMB_G, tint.b, 1), float(row[3]), size.x, null, row[0], box]
