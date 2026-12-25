extends RefCounted
## The dodge roll as a real tumble: you drop to a knee, go over your shoulder
## tucked up in a ball, and come up on a knee again. Looks only: how far and
## how long you roll is rolls.gd's.
##
## Nothing is drawn frame by frame. The whole stack of models that makes a
## person (personal.gd draw()) is put as if they were upright, then over()
## turns each one about the same point, the way the giants' joints are
## (art/limbs.gd), so every suit, pack and helmet tumbles.

const Packed := preload("res://src/art/packed_tex.gd")
const Limbs := preload("res://src/art/limbs.gd")
const Suits := preload("res://src/onfoot/suits.gd")
const PX := 0.75                  # a fine voxel in world units
const MID := Vector3(2, 0, 15)    # what you turn about, tucked: voxels ahead of and above your feet
const LONG := 15.0                # from there to the crown of your head or your boots
const DEEP := 9.0                 # and to your back or your shins
const KNEE := 0.13                # this much of the roll at each end is on one knee
const HOP := 3.0                  # world units you leave the ground by

## Your pose, u of the way through (acts.gd's words).
static func pose(u: float) -> String:
	return "act:sit:tuck" if u > KNEE and u < 1.0 - KNEE else "act:work1:kneel"

## How far over you are: slow off the knee, quickest upside down.
static func angle(u: float) -> float:
	return TAU * lerpf(u, smoothstep(0.0, 1.0, u), 0.6)

## The height you stand at, so that what is lowest just touches the floor.
static func lift(u: float) -> float:
	return rest(angle(u)) + HOP * sin(PI * u)

## The same for somebody a radians over, tumbling or knocked flat.
static func rest(a: float) -> float:
	return (Vector2(LONG * cos(a), DEEP * sin(a)).length() - MID.z) * PX

## The chest with its cape or coat as it was modelled: cloth.gd's own swings
## from upright shoulders.
static func torso(v, key: String, p: Vector2, face: float, tint: Color, z: float, order: float, pack: bool):
	var cut := "vx_packed_chr_torso_" + key
	if pack and v.has_sprite(cut):
		v.put(cut, p, face, 1.0, tint, z, order + 0.001)
	else:
		v.put("vx_chr_torso_" + key, p, face, 1.0, tint, z, order + 0.001)
	for part in Suits.HANGING.get(key, []):
		v.put("vx_chr_%s_%s" % [part, key], p, face, 1.0, tint, z, order + 0.0011)

## The guns that show: the one in your hands is hugged in between your chest
## and your knees.
static func slung(guns: Array, held: int) -> Array:
	return guns.slice(0, held) + guns.slice(held + 1) if held >= 0 else guns

## Turn everything put since `from` over by a. Guns on your back (guns_at up
## to guns_to in the queue) go in front of you when your back is to the
## camera; the rest sort themselves out (art/layers.gd).
static func over(v, from: int, guns_at: int, guns_to: int, p: Vector2, face: float, z: float, order: float, a: float):
	if Engine.get_process_frames() == Limbs.frame and Limbs.n + v.queue.size() - from > Limbs.ROWS:
		return                             # no room beside a giant: tucked up, but upright
	var f := Vector3(cos(face), sin(face), 0.0)
	var up := Vector3(0, 0, 1)
	var stood := Basis(f, up.cross(f), up)
	var way := Basis(up.cross(f), a) * stood
	var floor_z: float = z + v.up + (float(v.rise.call(p)) if v.rise.is_valid() else 0.0)
	var mid := Vector3(p.x, p.y, floor_z) + stood * MID * PX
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
