extends SceneTree
## Dev tool: one battlefield giant (art/voxel/pipeline/titans.py), its pieces
## put together, through the game's voxel shader.
##   godot --path godot -s res://tools/titan_sheet.gd -- out.png vx_titan_concord [angle] [zoom]

const Voxel = preload("res://src/art/voxel.gd")

var layer
var args: PackedStringArray
var n := 0

func _initialize():
	args = OS.get_cmdline_user_args()
	root.size = Vector2i(1600, 900)
	RenderingServer.set_default_clear_color(Color(0.02, 0.03, 0.06))
	var world := Node2D.new()
	root.add_child(world)
	var z := float(args[3]) if args.size() > 3 else 0.95
	world.position = Vector2(800, 480)
	world.scale = Vector2(z, z * 0.8)
	layer = Voxel.new(null)
	layer.view_tan = tan(acos(0.8))
	layer.show_behind_parent = false
	layer.draw_fn = _sheet
	world.add_child(layer)

func _sheet(v):
	var nm := args[1]
	var a := float(args[2]) if args.size() > 2 else 0.0
	var k := 0
	while v.has_sprite("%s_%d" % [nm, k]):
		var s: Dictionary = v.sprite("%s_%d" % [nm, k])
		var off := (k - (float(s.pieces) - 1.0) / 2.0) * (float(s.w) - 2.0) * 1.5 * float(s.fine)
		v.put("%s_%d" % [nm, k], Vector2.from_angle(a) * off, a)
		k += 1

func _process(_dt: float) -> bool:
	n += 1
	if n == 6:
		root.get_texture().get_image().save_png(args[0])
		quit()
	return false
