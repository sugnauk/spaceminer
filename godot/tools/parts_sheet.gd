extends SceneTree
## Dev tool: ships with their moving parts (art/ship_parts.gd), at rest and at
## work: two pictures a ship.
##   xvfb-run -a godot --path godot -s res://tools/parts_sheet.gd -- out.png hull,hull,... [columns] [drive=value,...] [aim] [missiles] [head] [heading] [jets]
## jets: left, right, slide, slide-, brake: the steering jets of the second picture
## drives "wings": three pictures a ship, wings spread, swept back and folded.
## Without drives the second picture has every drive full on.

const Voxel := preload("res://src/art/voxel.gd")
const Parts := preload("res://src/art/ship_parts.gd")
const Thrusters := preload("res://src/art/thrusters.gd")
const JETS := {"right": [Vector2.ZERO, 1.0], "left": [Vector2.ZERO, -1.0], "slide": [Vector2(0, 1), 0.0], "slide-": [Vector2(0, -1), 0.0], "brake": [Vector2(-1, 0), 0.0]}
const ALL := ["idle", "thrust", "boost", "steer", "fire", "charge", "missile", "mine", "salvage", "tractor", "scan", "heat", "launch"]
const SQUASH := 0.743
const VIEW := Vector2(1440, 810)

var out := ""
var frame := 0

func _initialize():
	var a := OS.get_cmdline_user_args()
	out = a[0]
	var names := a[1].split(",")
	var cols := int(a[2]) if a.size() > 2 else 4
	var want := {}
	var wings := a.size() > 3 and a[3] == "wings"
	var each := 3 if wings else 2
	if a.size() > 3 and a[3] != "all" and not wings:
		for kv in a[3].split(","):
			want[kv.get_slice("=", 0)] = float(kv.get_slice("=", 1))
	else:
		for k in ALL:
			want[k] = 1.0
	var aim := float(a[4]) if a.size() > 4 else 0.5
	var left := int(a[5]) if a.size() > 5 else 2
	var head := a[6] if a.size() > 6 else "coil"
	root.size = Vector2i(VIEW)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_factor = 1.0
	var bg := ColorRect.new()
	bg.color = Color(0.3, 0.3, 0.31)
	bg.size = VIEW
	root.add_child(bg)
	var n := names.size() * each
	var cell := Vector2(VIEW.x / cols, VIEW.y / ceilf(float(n) / cols))
	var zoom := minf(cell.x / 190.0, cell.y / 190.0)
	var world := Node2D.new()
	world.scale = Vector2(zoom, zoom * SQUASH)
	root.add_child(world)
	var layer := Voxel.new(null)
	layer.view_tan = tan(acos(SQUASH))
	layer.show_behind_parent = false
	layer.material.set_shader_parameter("amb_col", Color(0.4, 0.39, 0.4))
	var YAW := float(a[7]) if a.size() > 7 else -PI * 0.5
	var push: Array = JETS.get(a[8] if a.size() > 8 else "", [])
	layer.draw_fn = func(v):
		for i in range(n):
			var c := Vector2(cell.x * (i % cols + 0.5), cell.y * (i / cols + 0.55)) / world.scale
			var m: String = names[i / each] if names[i / each].begins_with("vx_") else "vx_ship_" + names[i / each]
			var sc: float = 165.0 / v.size_of(m).x
			var st := Parts.state()
			st.head = head
			if wings:
				st.want = {"boost": 1.0 if i % 3 == 1 else 0.0, "thrust": 1.0 if i % 3 == 1 else 0.0, "fold": 1.0 if i % 3 == 2 else 0.0}
				for t in range(80):
					Parts.run(v, m, st, 0.05)
			elif i % 2 == 1:
				st.want = want
				st.aim = YAW + aim
				st.yaw = YAW
				st.missiles = left
				st.out = 2.0
				for t in range(31):
					Parts.run(v, m, st, 0.05)
			Parts.put_hull(v, m, c, YAW, sc, Color(0, 0, 0, 1), 6.0, c.y, st)
			if not wings and i % 2 == 1 and not push.is_empty():
				var all := Thrusters.nozzles(v, m)
				var on := Thrusters.firing(all, push[0], push[1]).map(func(k): return -k if k > 0.2 else 9.0)
				Thrusters.fire(v, {"on": on}, all, m, c, YAW, sc, 6.0, c.y, 0.1 * i)
	world.add_child(layer)
	for i in range(n):
		var l := Label.new()
		l.text = names[i / each].to_upper() + (["", " boosting", " parked"][i % 3] if wings else " at work" if i % 2 else "")
		l.position = Vector2(cell.x * (i % cols) + 10.0, cell.y * (i / cols) + 6.0)
		root.add_child(l)

func _process(_dt: float) -> bool:
	frame += 1
	if frame < 6:
		return false
	root.get_texture().get_image().save_png(out)
	return true
