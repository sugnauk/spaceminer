extends SceneTree
## Dev tool: a mothership or a war base (motherships.py, warbases.py) through the
## game's voxel shader.
##   godot --path godot -s res://tools/mother_sheet.gd -- out.png mother_concord|mother_vharr|mother_rust|warbase_... [zoom] [x] [y] [ships|scale]
## x, y: where to look, in world units from its middle. ships: park a few of
## the player's hulls in its harbour. scale: its fleet's titan alongside too. Run under xvfb-run.

const Voxel = preload("res://src/art/voxel.gd")

var layer
var args: PackedStringArray
var world: Node2D
var n := 0

func arg(i: int, d: String) -> String:
	return args[i] if args.size() > i else d

func _initialize():
	args = OS.get_cmdline_user_args()
	RenderingServer.set_default_clear_color(Color(0.02, 0.03, 0.06))
	world = Node2D.new()
	root.add_child(world)
	layer = Voxel.new(null)
	layer.view_tan = tan(acos(0.8))
	layer.show_behind_parent = false
	layer.draw_fn = _sheet
	world.add_child(layer)

func _sheet(v):
	var f := arg(1, "mother_concord")
	var m: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/voxel/vx_%s.json" % f))
	for k in range(int(m.pieces)):
		v.put("vx_%s_%d" % [f, k], Vector2((k - (float(m.pieces) - 1.0) / 2.0) * float(m.piece), 0), 0.0, 1.0, Color(0, 0, 0, 1), 0.0, -1e6)
	if arg(5, "") == "":
		return
	if arg(5, "") == "scale":
		var t: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/voxel/vx_titan_%s.json" % f.get_slice("_", 1)))
		for k in range(int(t.pieces)):
			v.put("vx_titan_%s_%d" % [f.get_slice("_", 1), k], Vector2((k - (float(t.pieces) - 1.0) / 2.0) * float(t.piece) - 500.0, 980), 0.0, 1.0, Color(0, 0, 0, 1), 0.0, -1e6)
		v.put("vx_ship_leviathan", Vector2(620, 980), 0.0)
		v.put("vx_ship_prospector", Vector2(1050, 980), 0.0)
	var h: Dictionary = m.harbour
	var a := Vector2(h.mouth[0], h.mouth[1])
	var b := Vector2(h.berth[0], h.berth[1])
	v.put("vx_ship_prospector", a.lerp(b, 0.25), PI, 1.0, Color(0, 0, 0, 1), float(h.deck) + 4.0)
	v.put("vx_ship_kestrel", b, PI, 1.0, Color(0, 0, 0, 1), float(h.deck) + 4.0)
	v.put("vx_ship_mule", a + (a - b) * 1.2, PI, 1.0, Color(0, 0, 0, 1), 60.0)

func _process(_dt: float) -> bool:
	n += 1
	# z is in pixels of the picture, whatever the project's stretch does
	var k := root.get_visible_rect().size / Vector2(root.size)
	var z := float(arg(2, "0.55"))
	world.scale = Vector2(z, z * 0.8) * k
	world.position = root.get_visible_rect().size * 0.5 - Vector2(float(arg(3, "0")), float(arg(4, "-60"))) * world.scale
	if n == 6:
		root.get_texture().get_image().save_png(args[0])
		quit()
	return false
