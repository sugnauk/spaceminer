extends "res://tools/giant_sheet.gd"
## Dev tool: where every part of a duel boss's body (src/onfoot/duels/), or of a
## giant beast (worm, hill, krak, ray, stilt, crab, levi: the poses of giant_sheet.gd), is in one
## pose, for art/voxel/pipeline/mural_boards.py to build the same body.
##   godot --headless --path godot -s res://tools/pose_dump.gd -- out.json boss pose [heat 0-2]
## Writes [[model, [x, y, z], [the way's three axes], [pivot], scale], ...], the boss
## at 0, 0 facing +x, in the game's own space (y towards the camera). A model that
## is bent (art/bent.gd) also has {mid, from, step, knots}, all in its own cells:
## [how far across the model, height, height per cell forward, swept] every step across.

const Bent := preload("res://src/art/bent.gd")

## Stands in for the voxel layer and only takes notes.
class Notes:
	var rows: Array = []
	var gild := 0.0
	var view_tan := 1.43
	var real = load("res://src/art/voxel.gd").new(null)
	func sprite(m: String):
		return real.sprite(m)
	func near(p: Vector3) -> float:
		return p.y + p.z / view_tan
	func put_limb(m: String, at: Vector3, way: Basis, pivot := Vector3.ZERO, k := 1.0, _f := 0.0, _o = null, _g := 0.0, _u := 0.0, _l := 0.0, b := [], _on := [], _gold := 0.0):
		var row := [m, v3(at), [v3(way.x), v3(way.y), v3(way.z)], v3(pivot), k]
		if not b.is_empty():
			var e: int = int(b[0]) * Bent.WIDE * 4
			var half: float = float(sprite(m).h) * 0.5
			var knots: Array = []
			for i in range(Bent.KNOTS):
				var o: int = e + (Bent.HEAD + i) * 4
				knots.append([Bent.data[o] - half, Bent.data[o + 1], Bent.data[o + 2], Bent.data[o + 3]])
			row.append({"mid": Bent.data[e + 13], "from": Bent.data[e] - half, "step": 1.0 / Bent.data[e + 1], "knots": knots})
		rows.append(row)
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
	if a[1] in ["worm", "hill", "krak", "ray", "stilt", "crab", "levi"]:
		match a[1]:
			"worm": _worm(v, Vector2.ZERO, a[2])
			"hill": _hill(v, Vector2.ZERO, a[2], 0.0)
			"krak": _krak(v, Vector2.ZERO, a[2], 0.0)
			"ray": _ray(v, Vector2.ZERO, a[2], 0.0)
			"stilt": _stilt(v, Vector2.ZERO, a[2], 0.0)
			"crab": _crab(v, Vector2.ZERO, a[2], 0.0)
			"levi": _levi(v, Vector2.ZERO, a[2], 0.0)
		_save(a[0], v.rows)
		return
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
	_save(a[0], v.rows)

func _save(path: String, rows: Array):
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(rows))
	f.close()
	print("%d parts" % rows.size())
	quit()
