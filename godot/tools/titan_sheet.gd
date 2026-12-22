extends SceneTree
## Dev tool: the battlefield giants (art/voxel/pipeline/titans.py) through the
## game's voxel shader.
##   godot --path godot -s res://tools/titan_sheet.gd -- out.png concord|vharr|rust [whole|dead|torn|parts] [zoom] [x] [y]
##   ... -- out.png vx_warhulk hulk [zoom]
## whole: with its parts on; dead: every part burnt out, the reactor bare;
## torn: coming apart; parts: each part close up. x, y: where to look, in world
## units from its middle. Run under xvfb-run.

const Voxel = preload("res://src/art/voxel.gd")

var layer
var args: PackedStringArray
var n := 0

func arg(i: int, d: String) -> String:
	return args[i] if args.size() > i else d

func _initialize():
	args = OS.get_cmdline_user_args()
	root.size = Vector2i(1600, 900)
	RenderingServer.set_default_clear_color(Color(0.02, 0.03, 0.06))
	var world := Node2D.new()
	root.add_child(world)
	var z := float(arg(3, "0.9"))
	var mid := root.get_visible_rect().size * 0.5
	world.scale = Vector2(z, z * 0.8)
	world.position = mid - Vector2(float(arg(4, "0")), float(arg(5, "0"))) * world.scale
	layer = Voxel.new(null)
	layer.view_tan = tan(acos(0.8))
	layer.show_behind_parent = false
	layer.draw_fn = _sheet
	world.add_child(layer)

func _sheet(v):
	var f := arg(1, "concord")
	var how := arg(2, "whole")
	if how == "parts":
		var x := -480.0
		for p in ["gun", "gun_x", "bay", "bay_x", "core", "core_x", "arch"]:
			v.put("vx_tpart_%s_%s" % [f, p], Vector2(x, 0), 0.0)
			x += 160.0
		v.put("vx_tpart_shell_" + f, Vector2(-100, 120), 0.0)
		v.put("vx_tpart_bomb", Vector2(100, 120), 0.0)
		return
	var nm := f if how == "hulk" else "vx_titan_" + f + ("_brk" if how == "torn" else "")
	var k := 0
	while v.has_sprite("%s_%d" % [nm, k]):
		var s: Dictionary = v.sprite("%s_%d" % [nm, k])
		var off := (k - (float(s.pieces) - 1.0) / 2.0) * ((float(s.w) - 2.0) * 1.5 * float(s.fine) + (60.0 if how == "torn" else 0.0))
		v.put("%s_%d" % [nm, k], Vector2(off, 0), 0.0, 1.0, Color(0, 0, 0, 1), 0.0, -1e6)
		k += 1
	if how == "hulk" or how == "torn":
		return
	var m: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/voxel/vx_titan_%s.json" % f))
	var x := "_x" if how == "dead" else ""
	for p in m.guns:
		v.put("vx_tpart_%s_gun%s" % [f, x], Vector2(p[0], p[1]), 0.5 * signf(p[1]), 1.0, Color(0, 0, 0, 1), p[2])
	for p in m.bays:
		v.put("vx_tpart_%s_bay%s" % [f, x], Vector2(p[0], p[1]), PI if p[1] < 0.0 else 0.0, 1.0, Color(0, 0, 0, 1), p[2])
	for a in m.arches:
		v.put("vx_tpart_%s_arch" % f, Vector2(a, 0), 0.0, 1.0, Color(0, 0, 0, 1), m.deck)
	v.put("vx_tpart_%s_core%s" % [f, x], Vector2(m.core[0], 0), 0.0, 1.0, Color(0, 0, 0, 1), m.deck)

func _process(_dt: float) -> bool:
	n += 1
	if n == 6:
		root.get_texture().get_image().save_png(args[0])
		quit()
	return false
