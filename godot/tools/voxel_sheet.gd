extends SceneTree
## Voxel review sheet: renders voxel sprites through the game's voxel shader
## at several rotations and zoom levels, with a local light, and saves PNGs.
##   godot --path godot -s res://tools/voxel_sheet.gd -- out.png name1,name2 [zooms]
## Writes out_z<zoom>.png for each zoom (default 1,2.5).

const Voxel = preload("res://src/art/voxel.gd")

var names: PackedStringArray
var out := "/tmp/voxel_sheet.png"
var zooms := [1.0, 2.5]
var layer
var cam: Camera2D
var t := 0.0

func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size() >= 1:
		out = args[0]
	if args.size() >= 2:
		names = args[1].split(",")
	if args.size() >= 3:
		zooms = []
		for z in args[2].split(","):
			zooms.append(float(z))
	root.size = Vector2i(1600, 900)
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.035, 0.07)
	bg.size = Vector2(20000, 20000)
	bg.position = Vector2(-10000, -10000)
	var world := Node2D.new()
	root.add_child(world)
	world.add_child(bg)
	# the game's angled camera: 40 degrees from straight down
	world.scale = Vector2(1.0, 0.766)
	layer = Voxel.new(null)
	layer.view_tan = tan(acos(0.766))
	layer.show_behind_parent = false
	layer.draw_fn = _draw_sheet
	world.add_child(layer)
	cam = Camera2D.new()
	world.add_child(cam)
	cam.make_current()
	_run.call_deferred()

func _draw_sheet(v):
	var x := 0.0
	var rots := [0.0, 0.55, 2.4]
	for n in names:
		var sz: Vector2 = v.size_of(n)
		var span := maxf(sz.x, sz.y) + 16.0
		for k in range(rots.size()):
			var p := Vector2(x + span * 0.5, (k - 1) * span)
			v.put(n, p, rots[k], 1.0, Color(4.0 / 255.0, 9.0 / 255.0, 0, 1))
			# manifest parts at rest (first frame), so a body reviews with its rolls, belts and arms
			var s = v.sprite(n)
			for key in s.get("parts", {}):
				var pt: Dictionary = s.parts[key]
				var pn := str(pt.sprite) % 0 if pt.has("frames") else str(pt.sprite)
				var at: Vector2 = p + Vector2(pt.pos[0], pt.pos[1]).rotated(rots[k])
				v.put(pn, at, rots[k] + deg_to_rad(float(pt.get("angle_deg", 0.0))), 1.0, Color(0, 0, 0, 1),
					float(pt.get("z", 0)) * 1.5, p.y + 0.1)
		v.add_light(Vector2(x + span * 0.5 + sz.x * 0.25, span * 1.2), 18.0, span * 0.9, Color(1.0, 0.55, 0.2), 1.2)
		x += span
	cam.position = Vector2(x * 0.5, 0)

func _run():
	for z in zooms:
		cam.zoom = Vector2(z, z)
		layer.queue_redraw()
		for i in range(3):
			await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		var p := out.get_basename() + "_z" + str(z) + ".png"
		img.save_png(p)
		print("sheet: ", p)
	quit()
