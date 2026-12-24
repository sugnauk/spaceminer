extends SceneTree
## People for your crew (onfoot/crew_gen.gd) side by side: at the table with a
## drink, on their feet, and in their armour. Needs an import first.
##   xvfb-run -a godot --path godot --rendering-driver opengl3 -s res://tools/crew_sheet.gd -- out.png [special|<seed>] [count] [zoom] [columns]

const Voxel = preload("res://src/art/voxel.gd")
const Gen = preload("res://src/onfoot/crew_gen.gd")
const Look = preload("res://src/onfoot/crew_look.gd")
const TILT := 42.0
const CW := 84.0
const CH := 48.0

var list: Array = []
var cols := 4

func _initialize():
	var a := OS.get_cmdline_user_args()
	var what := a[1] if a.size() > 1 else "special"
	if what == "special":
		list = Gen.SPECIAL.keys().map(func(k): return Gen.special(k))
	else:
		for i in range(int(a[2]) if a.size() > 2 else 16):
			list.append(Gen.roll("%s:%d" % [what, i], i % 4))
	var zoom := float(a[3]) if a.size() > 3 else 5.0
	cols = int(a[4]) if a.size() > 4 else 4
	var vp := SubViewport.new()
	vp.size = Vector2i(Vector2(CW * cols, CH * ceili(float(list.size()) / cols)) * zoom)
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var bg := ColorRect.new()
	bg.color = Color(0.13, 0.15, 0.19)
	bg.size = Vector2(vp.size)
	vp.add_child(bg)
	var l = Voxel.new(null)
	l.view_tan = tan(deg_to_rad(TILT))
	l.draw_fn = _sheet
	l.show_behind_parent = false
	l.scale = Vector2(zoom, zoom * cos(deg_to_rad(TILT)))
	vp.add_child(l)
	_run.call_deferred(vp, a[0])

func _sheet(v):
	var sy := cos(deg_to_rad(TILT))
	for i in range(list.size()):
		var c: Dictionary = list[i]
		for k in range(3):
			var p := Vector2((i % cols + (k + 0.5) / 3.0) * CW, ((i / cols + 0.88) * CH) / sy)
			v.add_light(p + Vector2(8, 46), 44.0, 110.0, Color(1.0, 0.95, 0.88), 1.0)
			Look.draw(v, c, p, 1.2, 0.0, float(i) + 0.3 * k, {"sit": k == 0, "arms": "drink0" if k == 0 else "", "gear": k == 2})

func _run(vp, out: String):
	for i in range(3):
		await process_frame
	await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png(out)
	quit()
