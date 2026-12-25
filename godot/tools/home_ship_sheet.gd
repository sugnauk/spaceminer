extends SceneTree
## Dev tool: the Fermata (home_ship.py) through the game's voxel shader, read
## straight from the model files (no import needed). Run under xvfb-run.
##   godot --path godot -s res://tools/home_ship_sheet.gd -- out.png [zoom] [x] [y] [dark|lamp|pink|gold ...]
## x, y: where to look, in world units from her middle.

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
	root.size = Vector2i(1600, 900)
	world = Node2D.new()
	root.add_child(world)
	layer = Voxel.new(null)
	layer.view_tan = tan(acos(0.8))
	layer.show_behind_parent = false
	layer.draw_fn = _sheet
	world.add_child(layer)
	layer.on_miss = Callable()
	for f in Array(DirAccess.get_files_at("res://assets/voxel")):
		if (f.begins_with("vx_fermata_") or f in ["vx_ship_prospector.png", "vx_ship_mule.png"]) and f.ends_with(".png"):
			layer.adopt(f.trim_suffix(".png"), _tex("res://assets/voxel/" + f))
	layer.material.set_shader_parameter("palette", _tex("res://assets/voxel/palette.png"))

func _tex(p: String) -> ImageTexture:
	return ImageTexture.create_from_image(Image.load_from_file(ProjectSettings.globalize_path(p)))

func _sheet(v):
	var m: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/voxel/vx_fermata.json"))
	var on := Array(args.slice(4))
	var all: Array = m.low + m.hull
	if on.has("pink"):
		all += m.bloom
	if on.has("gold"):
		all += m.bloom_gold
	all += m.high + [m["lamp" if on.has("lamp") else "lamp_off"]]
	for k in range(all.size()):
		v.put(str(all[k][0]), Vector2(all[k][1], all[k][2]), 0.0, 1.0, Color(0, 0, 0, 1), 0.0, -1e6 + k)
	var b := Vector2(m.harbour.berth[0], m.harbour.berth[1])
	v.put("vx_ship_prospector", b, PI, 1.0, Color(0, 0, 0, 1), 4.0)
	v.put("vx_ship_mule", b + Vector2(700, 0), PI, 1.0, Color(0, 0, 0, 1), 0.0)

func _process(_dt: float) -> bool:
	n += 1
	# z is in pixels of the picture, whatever the project's stretch does
	var k := root.get_visible_rect().size / Vector2(root.size)
	var z := float(arg(1, "0.5"))
	world.scale = Vector2(z, z * 0.8) * k
	world.position = root.get_visible_rect().size * 0.5 - Vector2(float(arg(2, "0")), float(arg(3, "-60"))) * world.scale
	if n == 6:
		root.get_texture().get_image().save_png(args[0])
		quit()
	return false
