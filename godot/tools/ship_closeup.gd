extends SceneTree
## Ship close-up review: renders hulls through the game's voxel shader with the
## hangar's 55-degree on-foot camera, from the rear, rear three-quarter and side,
## once with engines running and once idling as they do when parked.
##   godot --path godot -s res://tools/ship_closeup.gd -- out.png name1,name2 [zoom] [deg1,deg2] [run|idle|both]
## Angles in degrees (0 = nose right, -90 = rear toward the camera).

const Voxel = preload("res://src/art/voxel.gd")
const VIEW_DEG := 55.0

var names: PackedStringArray
var out := "/tmp/ship_closeup.png"
var zoom := 3.0
var rots := [-90.0, -130.0, 0.0]
var states := [0, 1]
var layer
var cam: Camera2D
var world: Node2D

func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size() >= 1:
		out = args[0]
	if args.size() >= 2:
		names = args[1].split(",")
	if args.size() >= 3:
		zoom = float(args[2])
	if args.size() >= 4:
		rots = []
		for d in args[3].split(","):
			rots.append(float(d))
	if args.size() >= 5:
		states = [0] if args[4] == "run" else ([1] if args[4] == "idle" else [0, 1])
	root.size = Vector2i(1600, 900)
	world = Node2D.new()
	root.add_child(world)
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.06, 0.08)
	bg.size = Vector2(40000, 40000)
	bg.position = Vector2(-20000, -20000)
	world.add_child(bg)
	world.scale = Vector2(1.0, cos(deg_to_rad(VIEW_DEG)))
	layer = Voxel.new(null)
	layer.view_tan = tan(deg_to_rad(VIEW_DEG))
	layer.show_behind_parent = false
	layer.draw_fn = _draw_sheet
	world.add_child(layer)
	cam = Camera2D.new()
	world.add_child(cam)
	_run.call_deferred()

func _draw_sheet(v):
	var x := 0.0
	var y := 0.0
	for n in names:
		var sz: Vector2 = v.size_of(n)
		var span := maxf(sz.x, sz.y) + 6.0
		y = 0.0
		for k in range(rots.size()):
			for si in range(states.size()):
				var idle: int = states[si]
				var p := Vector2(x + span * 0.5 + si * span, y + span * 0.5)
				var t := Color(0, 0, 0, 1)
				if idle == 1:
					t = Voxel.engines(t, Voxel.ENGINES_IDLE)
				v.put(n, p, deg_to_rad(float(rots[k])), 1.0, t)
			y += span
		x += span * states.size()
	cam.position = Vector2(x * 0.5, y * 0.5 + 10.0)

func _run():
	cam.make_current()
	cam.zoom = Vector2(zoom, zoom)
	for i in range(30):
		layer.queue_redraw()
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out)
	print("closeup: ", out)
	quit()
