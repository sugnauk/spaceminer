extends SceneTree
## Dev tool: the Cruiser as you build her, at every step (fine_cruiser.py)
## through the game's voxel shader, read straight from the model files (no
## import needed). Run under xvfb-run.
##   godot --path godot -s res://tools/first_ship_sheet.gd -- out.png [zoom] [turn in degrees]

const Voxel = preload("res://src/art/voxel.gd")
const STAGES := ["vx_ship_cruiser_0", "vx_ship_cruiser_1", "vx_ship_cruiser_2", "vx_ship_cruiser_3", "vx_ship_cruiser_4", "vx_ship_cruiser"]

var layer
var args: PackedStringArray
var world: Node2D
var n := 0

func _initialize():
	args = OS.get_cmdline_user_args()
	RenderingServer.set_default_clear_color(Color(0.02, 0.03, 0.06))
	root.size = Vector2i(1500, 1200)
	world = Node2D.new()
	root.add_child(world)
	layer = Voxel.new(null)
	layer.view_tan = tan(acos(0.8))
	layer.show_behind_parent = false
	layer.draw_fn = _sheet
	world.add_child(layer)
	layer.on_miss = Callable()
	for s in STAGES:
		layer.adopt(s, _tex("res://assets/voxel/%s.png" % s))
	layer.material.set_shader_parameter("palette", _tex("res://assets/voxel/palette.png"))

func _tex(p: String) -> ImageTexture:
	return ImageTexture.create_from_image(Image.load_from_file(ProjectSettings.globalize_path(p)))

func _sheet(v):
	var turn := deg_to_rad(float(args[2]) if args.size() > 2 else -90.0)
	for k in range(STAGES.size()):
		v.put(STAGES[k], Vector2((k % 3 - 1) * 170.0, (k / 3 - 0.5) * 190.0), turn, 1.0, Color(0, 0, 0, 1), 0.0)

func _process(_dt: float) -> bool:
	n += 1
	var k := root.get_visible_rect().size / Vector2(root.size)
	var z := float(args[1]) if args.size() > 1 else 3.9
	world.scale = Vector2(z, z * 0.8) * k
	world.position = root.get_visible_rect().size * 0.5
	if n == 6:
		root.get_texture().get_image().save_png(args[0])
		quit()
	return false
