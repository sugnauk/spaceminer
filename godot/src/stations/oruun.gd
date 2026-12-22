extends RefCounted
## The Oruun: tall purple neighbours with a swept crest and four gold eyes,
## who live among humans and share what they know with people they trust
## (docs/SYSTEMS.md "The Oruun"). This file draws them and says how many
## turn up where; their quarter at Crossroads is oruun_quarter.gd.
## Models: art/voxel/pipeline/oruun_people.py.

const Gait := preload("res://src/onfoot/gait.gd")

const ROLES := ["singer", "kin", "tuner", "warden"]
const POSES := ["idle", "walk0", "walk0h", "walk1", "walk1h", "sit", "aim"]
## The heads each role may have (crest shape and skin).
const HEADS := {"singer": ["elder", "orchid", "pale"], "kin": ["dusk", "orchid", "pale", "elder"], "tuner": ["tuner"], "warden": ["warden"]}
## Shops an Oruun may keep in a human station, one a station.
const SHOPS := ["cafe", "decor", "pharmacy", "food2", "helmets"]
const SHOP_SHARE := 0.05        # stations with fewer Oruun than this in the crowd have none behind a counter

## Someone of this role, with a face of their own.
static func make(role: String, rng: RandomNumberGenerator) -> Dictionary:
	var hs: Array = HEADS[role]
	return {"role": role, "head": hs[rng.randi() % hs.size()]}

## A passer-by: mostly kin in their robes, some tuners, singers and wardens.
static func passer(rng: RandomNumberGenerator) -> Dictionary:
	var r := rng.randf()
	return make("kin" if r < 0.45 else ("tuner" if r < 0.7 else ("singer" if r < 0.88 else "warden")), rng)

## Which shop an Oruun keeps at station wi, or "" (share: their part of its crowd).
static func shop(wi: int, share: float) -> String:
	return str(SHOPS[posmod(wi * 7 + 3, SHOPS.size())]) if share >= SHOP_SHARE else ""

static func put(v, who: Dictionary, pose: String, p: Vector2, face: float, z: float, order: float, sit_drop := 0.0):
	v.put("vx_chr_oruun_%s_%s" % [who.role, pose], p, face, 1.0, Color(0, 0, 0, 1), z, order)
	v.put("vx_chr_oruun_head_" + str(who.head), p, face, 1.0, Color(0, 0, 0, 1), z - (sit_drop if pose == "sit" else 0.0), order + 0.002)

## The pose for someone walking (or not) or sitting.
static func pose(walk: float, moving: bool, sitting: bool) -> String:
	if sitting:
		return "sit"
	return Gait.pose(walk, true) if moving else "idle"
