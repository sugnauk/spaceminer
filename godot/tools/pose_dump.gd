extends SceneTree
## Dev tool: where every part of a duel boss's body (src/onfoot/duels/) is in
## one of its poses, for tools/murals.py to build the same body in Blender.
##   godot --headless --path godot -s res://tools/pose_dump.gd -- out.json boss pose [heat 0-2]
## Writes [[model, [x, y, z], [the way's three axes], [pivot]], ...], the boss
## at 0, 0 facing +x, in the game's own space (y towards the camera).

## Stands in for the voxel layer and only takes notes.
class Notes:
	var rows: Array = []
	var view_tan := 1.43
	func near(p: Vector3) -> float:
		return p.y + p.z / view_tan
	func put_limb(m: String, at: Vector3, way: Basis, pivot := Vector3.ZERO, _s := 1.0, _f := 0.0, _o = null, _g := 0.0, _u := 0.0, _l := 0.0, _b := []):
		rows.append([m, v3(at), [v3(way.x), v3(way.y), v3(way.z)], v3(pivot)])
	func put(_a = null, _b = null, _c = null, _d = null, _e = null, _f = null, _g = null, _h = null, _i = null):
		pass
	func add_light(_a = null, _b = null, _c = null, _d = null, _e = null, _f = null):
		pass
	func energy(_a = null, _b = null, _c = null, _d = null, _e = null, _f = null, _g = null, _h = null):
		pass
	static func v3(v: Vector3) -> Array:
		return [snappedf(v.x, 0.0001), snappedf(v.y, 0.0001), snappedf(v.z, 0.0001)]

func _initialize():
	var a := OS.get_cmdline_user_args()
	var heat := int(a[3]) if a.size() > 3 else 0
	var v := Notes.new()
	var script = load("res://src/onfoot/duels/%s.gd" % a[1])
	if a[1] == "tinman":
		var Body = load("res://src/onfoot/duels/tinman_body.gd")
		var q: Dictionary = Body.mix(Body.REST, script.POSES[a[2]], 1.0)
		var o: Dictionary = Body.rig(Vector3.ZERO, 0.0, q, Body.home(Vector2.ZERO, 0.0, q, 0.0))
		o.merge({"heat": heat, "order": 0.0, "toes": [-0.2, 0.2]})
		Body.draw(v, o)
	else:
		var m = script.new(load("res://tools/duel_sheet.gd").Stub.new())
		m.shown = a[2]
		m.d.at = Vector2.ZERO
		m.d.yaw = 0.0
		m.d.phase = heat
		for k in range(120):              # until the cloth hangs still
			m._pose(0.033)
		m.draw(v)
	var f := FileAccess.open(a[0], FileAccess.WRITE)
	f.store_string(JSON.stringify(v.rows))
	f.close()
	print("%d parts" % v.rows.size())
	quit()
