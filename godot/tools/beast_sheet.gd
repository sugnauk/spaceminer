extends SceneTree
## Creature review sheet: each model standing, then attacking (its "_a"
## pose), with you beside it for scale, on lit ground. Models are read
## straight from the files, so a new one needs no import first.
## A name with poses after it (vx_vh_gunner:_w0:_w1:_down) shows those, one a
## cell, instead.
## Run under xvfb-run:
##   godot --path godot -s res://tools/beast_sheet.gd -- out.png model[@armour][,model...] [zoom] [cell w x h] [columns] [ground colour]

const Voxel = preload("res://src/art/voxel.gd")
const Personal = preload("res://src/onfoot/personal.gd")
const TILT := 42.0
## How each turns while it attacks, where the usual angle hides something.
const TURN := {"vx_vh_brute": 1.15, "vx_vh_officer": 1.0, "vx_vh_gunner": 0.6, "vx_an_rimeclaw": 0.75, "vx_an_burrower": 0.7}
const FLY := {"vx_an_razorwing": 14.0}           # height off the ground

var out := "/tmp/beast_sheet.png"
var names: Array = []
var poses: Array[String] = []         # "*": standing and attacking
var zoom := 7.0
var cell := Vector2(120, 62)
var cols := 1
var ground := Color("#4a4540")
var layer
var vp: SubViewport

func _initialize():
	var a := OS.get_cmdline_user_args()
	if a.size() < 2:
		print("usage: beast_sheet.gd -- out.png model,model [zoom] [cell w x h] [columns] [ground colour]")
		quit(1)
		return
	out = a[0]
	for n in a[1].split(","):
		var parts: PackedStringArray = n.split(":")
		if parts.size() > 1:
			for p in parts.slice(1):
				poses.append(p)
				names.append(parts[0])
		else:
			poses.append("*")
			names.append(n)
	if a.size() > 2:
		zoom = float(a[2])
	if a.size() > 3:
		cell = Vector2(float(a[3].get_slice("x", 0)), float(a[3].get_slice("x", 1)))
	if a.size() > 4:
		cols = maxi(1, int(a[4]))
	if a.size() > 5:
		ground = Color(a[5])
	vp = SubViewport.new()
	vp.size = Vector2i(Vector2(cell.x * cols, cell.y * ceilf(names.size() / float(cols))) * zoom)
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var bg := ColorRect.new()
	bg.color = ground
	bg.size = Vector2(20000, 20000)
	bg.position = Vector2(-10000, -10000)
	var w := Node2D.new()
	w.scale = Vector2(zoom, zoom * cos(deg_to_rad(TILT)))
	vp.add_child(w)
	w.add_child(bg)
	var sh := Node2D.new()
	sh.draw.connect(_shadows.bind(sh))
	w.add_child(sh)
	layer = Voxel.new(null)
	layer.view_tan = tan(deg_to_rad(TILT))
	layer.show_behind_parent = false
	layer.draw_fn = _sheet
	w.add_child(layer)
	for i in range(names.size()):
		for pose in (["", "_a"] if poses[i] == "*" else ["", poses[i]]) as Array[String]:
			var nm: String = str(names[i]).get_slice("@", 0) + pose
			var f := ProjectSettings.globalize_path("res://assets/voxel/" + nm)
			if FileAccess.file_exists(f + ".png"):
				layer.adopt(nm, ImageTexture.create_from_image(Image.load_from_file(f + ".png")))
	layer.set_tint(57, Color("#3b4049"))
	layer.set_tint(58, Color("#e0b48e"), Personal.skin_shade(Color("#e0b48e")))
	layer.set_tint(60, Color("#e0631c"))
	layer.set_tint(61, Color("#e0631c"))
	_run.call_deferred()

func _tint(slot: int) -> Color:
	return Color(float(slot) / 255.0, 0, 0, 1)

func _you(v, key: String, p: Vector2, face: float):
	v.put("vx_chr_body_rifle", p, face, 1.0, _tint(57), 0.0, p.y)
	v.put("vx_chr_legs_%s_idle" % key, p, face, 1.0, _tint(61), 0.0, p.y + 0.0005)
	v.put("vx_chr_torso_" + key, p, face, 1.0, _tint(61), 0.0, p.y + 0.001)
	Personal.put_arms(v, key, "rifle", p, face, _tint(61), 0.0, p.y + 0.0012)
	v.put("vx_chr_helmet_" + key, p, face, 1.0, _tint(60), 0.0, p.y + 0.003)
	Personal.Carry.put_guns(v, p, face, 0.0, p.y, [{"key": "rifle"}], 0, key)

func _spots(i: int) -> Array[Vector2]:
	var c := cell / Vector2(1, cos(deg_to_rad(TILT)))
	var o := Vector2(i % cols, i / cols) * c
	return [o + c * Vector2(0.35, 0.68), o + c * Vector2(0.75, 0.68), o + c * Vector2(0.07, 0.76)]

## A soft dark patch under each, so they stand on something.
func _shadows(n: Node2D):
	for i in range(names.size()):
		if poses[i] != "*":
			continue
		var at := _spots(i)
		var w: float = layer.size_of(str(names[i]).get_slice("@", 0)).y * 0.36
		for k in range(8):
			for j in range(3):
				var r: float = (w if j < 2 else 8.0) * (1.0 - k * 0.09)
				n.draw_circle(at[j] + Vector2(2, 3), r, Color(0, 0, 0, 0.06))

func _sheet(v):
	var sy := cos(deg_to_rad(TILT))
	for i in range(names.size()):
		var n := str(names[i]).get_slice("@", 0)
		var o := Vector2(i % cols, i / cols) * cell / Vector2(1, sy)
		var c := cell / Vector2(1, sy)
		var at := _spots(i)
		v.add_light(o + c * Vector2(0.5, 1.0), 45.0, c.x * 0.9, Color(1.0, 0.92, 0.82), 1.1)
		if poses[i] != "*":
			v.put(n + poses[i], o + c * Vector2(0.5, 0.68), 0.75, 1.0, Color(0, 0, 0, 1), 0.0, at[0].y)
			continue
		v.put(n, at[0], PI * 0.5 - 0.62, 1.0, Color(0, 0, 0, 1), float(FLY.get(n, 0.0)), at[0].y)
		v.put(n + "_a", at[1], float(TURN.get(n, 0.42)), 1.0, Color(0, 0, 0, 1), float(FLY.get(n, 0.0)), at[1].y)
		if "@" in str(names[i]):
			_you(v, str(names[i]).get_slice("@", 1), at[2], 0.5)

func _run():
	layer.queue_redraw()
	for i in range(3):
		await process_frame
	await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png(out)
	print("sheet: ", out)
	quit()
