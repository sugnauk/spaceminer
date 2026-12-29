extends SceneTree
## Dev tool: the racing drones (vx_rd_*) side by side beside a person for size,
## each in three paints, with a gate.
##   xvfb-run -a godot --path godot -s res://tools/race_sheet.gd -- out.png

const Voxel := preload("res://src/art/voxel.gd")
const Folk := preload("res://src/onfoot/folk.gd")
const Spot := preload("res://src/arcade/race_spot.gd")
const PAINT := [Color("#e0631c"), Color("#1fa7a0"), Color("#d8c13a")]

var frame := 0
var layer

func _initialize():
	root.size = Vector2i(1600, 900)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	layer = Voxel.new(null)
	layer.view_tan = 0.9
	layer.material.set_shader_parameter("amb_col", Color(0.3, 0.3, 0.34))
	layer.scale = Vector2(7.7, 7.7 * cos(atan(0.9)))
	for i in range(3):
		layer.set_tint(50 + i, PAINT[i])
	var who := Folk.make("racer", 12)
	layer.draw_fn = func(v):
		v.material.set_shader_parameter("sun_dir", Vector3(-0.35, 0.5, 0.8))
		for x in range(9):
			for y in range(8):
				v.put("vx_hg_dark_plate", Vector2(x + 0.5, y + 0.5) * 24.0, 0.0, 1.0, Color(0, 0, 0, 1), 0.0, -1000.0)
		var row := 0
		for f in ["needle", "ray", "wasp"]:
			for i in range(4):
				var p := Vector2(24 + row * 72 + (i % 2) * 34, 26 + (i / 2) * 32)
				Spot.drone(v, {"body": f, "rotor": ["three", "broad", "twin", "five"][i], "pack": ["plain", "long", "quick", "twin"][i], "light": ["cyan", "pink", "green", "ember"][i]}, p, [-0.5, -PI * 0.5, 0.4, PI * 0.75][i], 6.0, p.y, 50 + (i + row) % 3, 1.0, i % 2)
			row += 1
		Folk.draw(v, who, Vector2(20, 104), PI * 0.5, 0.0, 104.0)
		for q in [["desk", 62, 104], ["pad", 104, 104], ["buoy", 128, 104], ["mark", 146, 104], ["ring", 166, 104], ["spark", 186, 104]]:
			v.put("vx_rd_" + q[0], Vector2(q[1], q[2]), 0.0, 1.0, Color(50.0 / 255.0, 0, 0, 1), 0.0, q[2])
		for i in range(2):
			for h in ["n", "s"]:
				v.put("vx_rd_gate_%s%s" % [h, "_on" if i == 1 else ""], Vector2(50 + 90 * i, 150), [0.0, -PI * 0.5][i], 0.6, Color(50.0 / 255.0, 0, 0, 1), 0.0, 152.0)
	root.add_child(layer)

func _process(_dt: float) -> bool:
	frame += 1
	layer.queue_redraw()
	if frame < 10:
		return false
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	OS.kill(OS.get_process_id())
	return true
