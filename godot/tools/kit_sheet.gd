extends SceneTree
## Model review sheet: any voxel models side by side through the game's
## voxel shader, big enough to judge the detail (guns, packs, food, props).
## Run under xvfb-run.
##   godot --path godot -s res://tools/kit_sheet.gd -- out.png model1,model2 [zoom] [columns] [cell w x h] [turn]
## cell: a cell's size in world units, e.g. 40x20; turn: the way every
## model faces, in radians.

const Voxel = preload("res://src/art/voxel.gd")

var names: Array = []
var out := "/tmp/kit_sheet.png"
var zoom := 8.0
var cols := 4
var cell := Vector2(40, 24)
var turn := 0.0
var layer
var wnode: Node2D
var vp: SubViewport

func _initialize():
	var a := OS.get_cmdline_user_args()
	if a.size() < 2:
		print("usage: kit_sheet.gd -- out.png model1,model2 [zoom] [columns] [cell w x h] [turn]")
		quit(1)
		return
	out = a[0]
	names = Array(a[1].split(","))
	if a.size() >= 3:
		zoom = float(a[2])
	if a.size() >= 4:
		cols = maxi(1, int(a[3]))
	if a.size() >= 5:
		cell = Vector2(float(a[4].get_slice("x", 0)), float(a[4].get_slice("x", 1)))
	if a.size() >= 6:
		turn = float(a[5])
	var rows := int(ceil(names.size() / float(cols)))
	vp = SubViewport.new()
	vp.size = Vector2i(Vector2(cell.x * cols, cell.y * rows) * zoom)
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var bg := ColorRect.new()
	bg.color = Color(0.13, 0.15, 0.19)
	bg.size = Vector2(20000, 20000)
	bg.position = Vector2(-10000, -10000)
	wnode = Node2D.new()
	vp.add_child(wnode)
	wnode.add_child(bg)
	layer = Voxel.new(null)
	layer.view_tan = tan(deg_to_rad(42.0))
	layer.show_behind_parent = false
	layer.draw_fn = _draw_sheet
	wnode.add_child(layer)
	# straight from the files, so a model just exported needs no import first
	for n in names:
		var f := ProjectSettings.globalize_path("res://assets/voxel/" + str(n))
		if FileAccess.file_exists(f + ".png"):
			layer.adopt(str(n), ImageTexture.create_from_image(Image.load_from_file(f + ".png")))
	for slot in [57, 60, 61]:
		layer.set_tint(slot, Color("#e0631c"))
	_run.call_deferred()

func _draw_sheet(v):
	var sy := cos(deg_to_rad(42.0))
	for i in range(names.size()):
		var c := Vector2(i % cols + 0.5, (i / cols + 0.62)) * cell / Vector2(1.0, sy)
		if v.has_sprite(str(names[i])):
			v.put(str(names[i]), c, turn, 1.0, Color(61.0 / 255.0, 0, 0, 1), 0.0, c.y)
		else:
			print("no model: ", names[i])
		v.add_light(c + Vector2(4, 22), 14.0, cell.x * 1.8, Color(1.0, 0.96, 0.9), 1.0)

func _run():
	wnode.scale = Vector2(zoom, zoom * cos(deg_to_rad(42.0)))
	layer.queue_redraw()
	for i in range(3):
		await process_frame
	await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png(out)
	print("sheet: ", out)
	quit()
