extends RefCounted
## What people carry on them, and where it goes so nothing runs through
## anything: the backpack, long guns not in hand, the holstered pistol.
##
##   long guns   upright and edge-on, one behind each shoulder, the first on
##               the left, with or without a pack: the cape, the armour's back
##               or the pack shows between them. Moved out past whichever of
##               those is widest.
##   a pack      takes the place of what stands out of the armour's back
##               (vx_packed_*).
##   pistol      on the right thigh, moved out past skirts and hip plates, and
##               it goes with the leg.
##
## How far is measured from the models: assets/voxel/carry.json, written by
## art/voxel/pipeline/carry.py. Rerun that when a torso, pack or gun changes
## shape.

const FINE := 0.75                # world units a voxel of these models
const SIDE_OUT := 11.0            # a long gun: this far out, and this far back
const SIDE_BACK := 10.0
const STRIDE := {"walk0": -1.0, "walk0h": -0.5, "walk1": 1.0, "walk1h": 0.5}   # where the right thigh is

static var table := {}

static func at(who: String) -> Dictionary:
	if table.is_empty():
		var d = JSON.parse_string(FileAccess.get_file_as_string("res://assets/voxel/carry.json"))
		table = d if d is Dictionary else {"": {}}
	return table.get(who, {})

static func long_gun(v, key: String) -> bool:
	return v.has_sprite("vx_chr_gunback_" + key)

## Which shoulders have a gun behind them: 1 the left, 2 the right, 3 both.
static func slung(v, guns: Array, drawn: int) -> int:
	var sides := 0
	var nb := 0                        # a long gun keeps its side while the other is in hand
	for i in range(guns.size()):
		if long_gun(v, str(guns[i].get("key", ""))):
			nb += 1
			if i != drawn:
				sides |= 1 if nb == 1 else 2
	return sides

## The backpack, on what is under it.
static func put_pack(v, pack: String, who: String, p: Vector2, face: float, tint: Color, lift: float, order: float, sc := 1.0):
	var q := p - Vector2.from_angle(face) * float(at(who).get("pack", 0.0)) * FINE * sc
	# facing the camera the pack is behind you: draw it under the body
	v.put("vx_chr_pack_" + pack, q, face, sc, tint, lift, order + (0.0015 if sin(face) <= 0.15 else -0.0003))

## Every gun on someone. guns: [{key}], drawn: index in their hands (-1: weapon
## down), who: what they wear (a torso, or "foe_<look>"), legs: the leg pose.
static func put_guns(v, p: Vector2, face: float, lift: float, order: float, guns: Array, drawn: int, who := "", pack := "", legs := "idle", sc := 1.0, tint := Color(0, 0, 0, 1)):
	var fwd := Vector2.from_angle(face)
	var right := Vector2(-fwd.y, fwd.x)
	var toward := fwd.y                # > 0: facing the camera (down the screen)
	var u := FINE * sc
	var a := at(who)
	var pk := at("pack_" + pack)
	var nb := 0
	for i in range(guns.size()):
		var key := str(guns[i].get("key", "pistol"))
		var big := long_gun(v, key)
		if big:
			nb += 1
		if i == drawn:
			if v.has_sprite("vx_chr_gun_" + key):
				v.put("vx_chr_gun_" + key, p, face, sc, tint, lift, order + (0.0036 if toward > -0.3 else -0.0005))
		elif big:
			var second := nb > 1
			var side := "right" if second else "left"
			var out := maxf(float(a.get(side, 0.0)), float(pk.get(side, -9.0)))
			var q := p + (right if second else -right) * out * u - fwd * float(a.get("behind", 0.0)) * u
			v.put(("vx_chr_gunback2_" if second else "vx_chr_gunback_") + key, q, face, sc, tint, lift, order + side_order(face, second))
		elif v.has_sprite("vx_chr_gunhip_" + key):
			# drawn over the body when that side faces the camera
			var q := p + right * float(a.get("hip", 0.0)) * u + fwd * float(STRIDE.get(legs, 0.0)) * u
			v.put("vx_chr_gunhip_" + key, q, face, sc, tint, lift, order + (0.0034 if fwd.x > -0.2 else -0.0004))

## Painter's order of a gun behind a shoulder: it can be nearer the camera than
## the pack or cape but not the body, or the other way round.
static func side_order(face: float, second: bool) -> float:
	var near := cos(face) * (1.0 if second else -1.0)         # that side of the back faces the camera
	var down := SIDE_OUT * near - SIDE_BACK * sin(face)       # how far in front of the wearer it is
	if down <= 0.0:
		return -0.00025 if near > 0.0 else -0.0004
	if near <= 0.0:
		return 0.00149                                        # behind the pack and cape, over the back
	return 0.0035 if down > 8.0 or sin(face) <= 0.15 else 0.00115     # between the torso and the arm
