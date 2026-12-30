extends RefCounted
## What people carry on them, and where it goes so nothing runs through
## anything: the backpack, long guns not in hand, the holstered pistol.
##
##   long guns   slung flat across the back, muzzle down, on a strap round the
##               chest: over the cape, the armour's back or the pack, moved
##               back only as far as it takes to rest on it.
##   a pack      takes the place of what stands out of the armour's back
##               (vx_packed_*).
##   pistol      on the right thigh, against the leg or the hip plate on it,
##               under the arm that hangs there, and it goes with the leg.
##
## How far is measured from the models: assets/voxel/carry.json, written by
## art/voxel/pipeline/carry.py. Rerun that when a torso, pack or gun changes
## shape.

const Cloth := preload("res://src/onfoot/cloth.gd")
const GunFeel := preload("res://src/onfoot/gun_feel.gd")
const GunMods := preload("res://src/onfoot/gun_mods.gd")
const GunFx := preload("res://src/onfoot/gun_fx.gd")
const FINE := 0.75                # world units a voxel of these models
const HELD := {"low": "vx_chr_gunlow_", "lowp": "vx_chr_gunlow_", "load": "vx_chr_gunload_", "loadp": "vx_chr_gunload_"}   # by the arms holding it
const STRIDE := {"walk0": -1.0, "walk0h": -0.5, "walk1": 1.0, "walk1h": 0.5}   # where the right thigh is

static var table := {}

static func at(who: String) -> Dictionary:
	if table.is_empty():
		var d = JSON.parse_string(FileAccess.get_file_as_string("res://assets/voxel/carry.json"))
		table = d if d is Dictionary else {"": {}}
	return table.get(who, {})

static func long_gun(v, key: String) -> bool:
	return v.has_sprite("vx_chr_gunback_" + key)

## Which guns are on the back: 1 the first, 2 the second, 3 both.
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
static func put_pack(v, pack: String, who: String, p: Vector2, face: float, tint: Color, lift: float, order: float, sc := 1.0, own := {}):
	var q := p - Vector2.from_angle(face) * float(at(who).get("pack", 0.0)) * FINE * sc
	# facing the camera the pack is behind you: draw it under the body
	Cloth.topped(v, own, "vx_chr_pack_" + pack, "pack_" + pack, q, face, tint, lift, order + (0.0015 if sin(face) <= 0.15 else -0.0003), sc)

## One gun in a right hand hanging at your side, for rig.gd to take wherever
## that hand goes. The low models' grips (guns.py HOLDS) are brought to it.
const GRIP := {true: Vector3(-6.5, 2.5, -6.0), false: Vector3(-8.5, 7.5, -4.0)}      # a long gun or not: ahead, right, up
static func put_one(v, gun: Dictionary, p: Vector2, face: float, lift: float, order: float):
	var key := str(gun.get("key", "pistol"))
	var by: Vector3 = GRIP[long_gun(v, key)] * FINE
	v.put(HELD.low + key + GunMods.tag(gun), p + Vector2(by.x, by.y).rotated(face), face, 1.0, Color(0, 0, 0, 1), lift + by.z, order + 0.0036)

## Every gun on someone. guns: [{key}], drawn: index in their hands (-1: weapon
## down), who: what they wear (a torso, or "foe_<look>"), legs and arms: the pose, kick: the shot just
## fired: 0..1 (gun_feel.gd), or for you gun_fx.gd pose(). backs: gets the places
## in the drawing queue of the long guns on the back, hands that of the drawn one,
## thigh that of a pistol in its holster.
static func put_guns(v, p: Vector2, face: float, lift: float, order: float, guns: Array, drawn: int, who := "", pack := "", legs := "idle", arms := "", sc := 1.0, tint := Color(0, 0, 0, 1), kick = 0.0, backs := [], hands := [], thigh := []):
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
		var shown := key + GunMods.tag(guns[i])          # with what is fitted to it
		if big:
			nb += 1
		if i == drawn:
			if v.has_sprite("vx_chr_gun_" + key):
				# the model leaves out what the wearer's body, arms and head hide
				# (guns.py), so it goes on top; only a pack and a cape can still
				# be in the way, and they are when you face away
				var at: Array = GunFx.placed(kick, key, p, face, sc) if kick is Dictionary else [p + GunFeel.kick_of(kick, face), face, GunFeel.KICK_UP * kick]
				hands.append(v.queue.size())
				v.put(str(HELD.get(arms, "vx_chr_gun_")) + shown, at[0], at[1], sc, tint, lift + float(at[2]), order + (0.0036 if toward > -0.3 else 0.00145))
		elif big:
			# flat on the back, over the cape and the pack
			var n := "2" if nb > 1 else ""
			var out := float(a.get("sling" + n, 0.0))
			if pack != "":
				out = maxf(out, float(a.get("pack", 0.0)) + float(pk.get("sling" + n, 0.0)))
			var strap := "vx_strap%s_%s" % [n, who if who != "" else "suit"]
			if v.has_sprite(strap):
				v.put(strap, p, face, sc, tint, lift, order + (0.00105 if n == "" else 0.00106))
			backs.append(v.queue.size())
			v.put("vx_chr_gunback%s_" % n + shown, p - fwd * out * u, face, sc, tint, lift, order + (0.0032 if toward <= 0.15 else -0.00035) + (0.00001 if (n != "") == (toward <= 0.15) else 0.0))
		elif v.has_sprite("vx_chr_gunhip_" + key):
			# when that side faces the camera: over the body, legs and torso, under the arm
			var q := p + right * float(a.get("hip", 0.0)) * u + fwd * float(STRIDE.get(legs, 0.0)) * u
			thigh.append(v.queue.size())
			v.put("vx_chr_gunhip_" + shown, q, face, sc, tint, lift, order + (0.0011 if fwd.x > -0.2 else -0.0004))
