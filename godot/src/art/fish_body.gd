extends RefCounted
## Draws the space fish (flight/space_life.gd) on any voxel layer. A fish comes in
## three lengths joined at round hinges (art/voxel/pipeline/space_fish.py), so
## it bends as it swims and as it turns; jellies, squid and crabs are whole
## models in three poses.
##
##   FishBody.put(v, "pike", at, angle, {"beat": t, "bend": 0.3})
##
## at is its middle in world units, angle the way it points. More of opts:
##   sway   how hard it swims (1 is cruising, 2 fleeing)
##   scale, tint, lift, order   as in voxel.gd put()
##   gild   {length (0 its head .. 2 its tail): how strongly it glows gold}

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
	var gild: Dictionary = opts.get("gild", {})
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
		v.put(PRE + "%s_%d" % [key, k], hinge + (mid - Vector2(h, 0.0)).rotated(a), a, sc, v.gold(float(gild[k])) if gild.has(k) else tint, lift, order - 0.02 * k)

static var last_a := 0.0

static var sizes := {}

## Length and width of the body, nose to the root of its tail, fins left out,
## in world units. Read from the models' own notes, so it needs no picture.
static func solid(key: String) -> Vector2:
	if not sizes.has(key):
		var m: Dictionary = _about(PRE + key + "_0")
		var f := float(m.get("fine", 0.4)) * VOXEL
		var long := float(m.get("long", float(m.get("w", 60)) * 0.8)) * f
		sizes[key] = Vector2(long, long * (0.7 if key in ["jelly", "crab"] else float(WIDE.get(key, 0.24))))
	return sizes[key]

const WIDE := {"eel": 0.10, "gar": 0.10, "marlin": 0.16, "pike": 0.16, "lamper": 0.45, "master": 0.42, "furnace": 0.32}

static func _about(name: String) -> Dictionary:
	var j = JSON.parse_string(FileAccess.get_file_as_string("res://assets/voxel/" + name + ".json"))
	return j if j is Dictionary else {}
