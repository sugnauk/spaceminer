extends SceneTree
## Cats and dogs side by side in the coats and collars they wear in the game
## (art/pet_coats.gd), from the repo root:
##   xvfb-run -a godot --path godot --rendering-driver opengl3 -s res://tools/pet_sheet.gd -- out.png NAMES [zoom] [columns] [W] [H]
## NAMES: vx_own_ names without their front, each with a heading in degrees:
##   short_s@ginger.bell.navy:60,shep@saddle:35    a + lays the next one on it: bed_nest_a@rust:0+short_z@silver:0:0.62:2.2
## (scale and lift after the heading; the game's own scale if left out)

const Voxel := preload("res://src/art/voxel.gd")
const SQ := 0.743
const SCALE := {"terr": 0.72, "shep": 0.78, "retr": 0.78, "husk": 0.78, "hound": 0.78, "mast": 0.78, "bed": 1.0}

var frame := 0
var out := ""
var vp: SubViewport

func _initialize():
	var a := OS.get_cmdline_user_args()
	out = a[0]
	var names := a[1].split(",")
	var n := a.size()
	var zoom := float(a[2]) if n > 2 else 8.0
	var cols := int(a[3]) if n > 3 else 5
	var size := Vector2i(int(a[4]) if n > 4 else 1800, int(a[5]) if n > 5 else 900)
	vp = SubViewport.new()
	vp.size = size
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var bg := ColorRect.new()
	bg.color = Color(0.30, 0.27, 0.25)
	bg.size = size
	vp.add_child(bg)
	var world := Node2D.new()
	world.scale = Vector2(zoom, zoom * SQ)
	vp.add_child(world)
	var l := Voxel.new(null)
	l.view_tan = tan(acos(SQ))
	l.material.set_shader_parameter("amb_col", Color(0.42, 0.40, 0.41))
	var cell := Vector2(size) / Vector2(cols, ceilf(float(names.size()) / cols))
	l.draw_fn = func(v):
		for i in range(names.size()):
			var c := Vector2(cell.x * (i % cols + 0.5), cell.y * (i / cols + 0.68)) / world.scale
			var k := 0
			for part in names[i].split("+"):
				var q := part.split(":")
				var kind := q[0].get_slice("@", 0).get_slice("_", 0)
				v.put("vx_own_" + q[0], c, deg_to_rad(float(q[1])) if q.size() > 1 else 0.6, float(q[2]) if q.size() > 2 else SCALE.get(kind, 0.62), Color(0, 0, 0, 1), float(q[3]) if q.size() > 3 else 0.0, c.y + k * 8.0)
				k += 1
	world.add_child(l)

func _process(_d) -> bool:
	frame += 1
	if frame < 6:
		return false
	vp.get_texture().get_image().save_png(out)
	return true
