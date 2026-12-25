extends RefCounted
## Draws the space fish (careers/fishing.gd) on any voxel layer. A fish comes in
## three lengths joined at round hinges (art/voxel/pipeline/space_fish.py), so
## it bends as it swims and as it turns; jellies, squid and crabs are whole
## models in three poses.
##
##   FishBody.put(v, "pike", at, angle, {"beat": t, "bend": 0.3})
##
## at is its middle in world units, angle the way it points. More of opts:
##   sway   how hard it swims (1 is cruising, 2 fleeing)
##   scale, tint, lift, order   as in voxel.gd put()

const PRE := "vx_fish_"
const VOXEL := 1.5
const POSED := ["squid", "jelly", "crab"]
const POSES := [0, 1, 2, 1]
const AMP := [0.07, 0.19, 0.36]           # how far each length swings
const LAG := 1.15                         # and how far behind the one in front

static func put(v, key: String, at: Vector2, angle: float, opts := {}):
	var sc := float(opts.get("scale", 1.0))
	var beat := float(opts.get("beat", 0.0))
	var tint: Color = opts.get("tint", Color(0, 0, 0, 1))
	var lift := float(opts.get("lift", 0.0))
	var order: float = opts.get("order", at.y)
	if key in POSED:
		v.put(PRE + "%s_%d" % [key, POSES[posmod(int(beat * 0.7), 4)]], at, angle, sc, tint, lift, order)
		return
	var sway := float(opts.get("sway", 1.0))
	var bend := float(opts.get("bend", 0.0))
	var turn := angle - bend * 0.45
	var hinge := Vector2.ZERO
	var was := 0.0
	for k in range(3):
		var s = v.sprite(PRE + "%s_%d" % [key, k])
		if s == null:
			return
		var f := float(s.fine) * VOXEL * sc
		var a: float = turn + bend * 0.75 * k + float(AMP[k]) * sway * sin(beat - LAG * k)
		var mid := Vector2(float(s.at[0]), float(s.at[1])) * f
		var h := float(s.hinge) * f
		if k == 0:
			hinge = at
			was = 0.0
		else:
			hinge += Vector2(h - was, 0.0).rotated(turn if k == 1 else last_a)
			was = h
		last_a = a
		v.put(PRE + "%s_%d" % [key, k], hinge + (mid - Vector2(h, 0.0)).rotated(a), a, sc, tint, lift, order - 0.02 * k)

static var last_a := 0.0

## How long one is, nose to the root of its tail, in world units.
static func length(v, key: String) -> float:
	var s = v.sprite(PRE + key + "_0")
	if s == null:
		return 40.0
	return float(s.get("long", s.w)) * float(s.fine) * VOXEL

## All of it, tail and fins too: length and width in world units.
static func span(v, key: String) -> Vector2:
	var b := _box(v, key)
	return b.size

## Where the middle of that is from the point put() draws it at.
static func middle(v, key: String) -> Vector2:
	return _box(v, key).get_center()

static func _box(v, key: String) -> Rect2:
	var out := Rect2()
	var root := 0.0
	for k in range(1 if key in POSED else 3):
		var s = v.sprite(PRE + "%s_%d" % [key, k])
		if s == null:
			return Rect2(-20, -10, 40, 20)
		var f := float(s.fine) * VOXEL
		var half := Vector2(float(s.w), float(s.h)) * f * 0.5
		var mid := Vector2.ZERO
		if not key in POSED:
			if k == 0:
				root = float(s.hinge)
			mid = Vector2(float(s.at[0]) - root, float(s.at[1])) * f
		var r := Rect2(mid - half, half * 2.0)
		out = r if k == 0 else out.merge(r)
	return out
