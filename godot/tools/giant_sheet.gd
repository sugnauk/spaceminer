extends SceneTree
## Giant beasts posed on plain lit ground, straight from the model files (no
## import needed), with you beside them for scale. Run under xvfb-run:
##   godot --path godot -s res://tools/giant_sheet.gd -- out.png worm [pose,pose...] [zoom] [cell w x h] [columns]
## worm poses: rear, mouth, shut, arch, stun, broken, parts

const Voxel = preload("res://src/art/voxel.gd")
const Worm = preload("res://src/planets/giants/worm_body.gd")
const Personal = preload("res://src/onfoot/personal.gd")
const TILT := 42.0
var out := "/tmp/giant.png"
var poses: PackedStringArray = ["rear"]
var zoom := 2.2
var cell := Vector2(440, 440)
var cols := 1
var layer
var vp: SubViewport

func _initialize():
	var a := OS.get_cmdline_user_args()
	out = a[0]
	if a.size() > 2:
		poses = a[2].split(",")
	if a.size() > 3:
		zoom = float(a[3])
	if a.size() > 4:
		cell = Vector2(float(a[4].get_slice("x", 0)), float(a[4].get_slice("x", 1)))
	if a.size() > 5:
		cols = int(a[5])
	vp = SubViewport.new()
	vp.size = Vector2i(Vector2(cell.x * cols, cell.y * ceilf(poses.size() / float(cols))) * zoom)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var bg := ColorRect.new()
	bg.color = Color("#b79b69")
	bg.size = Vector2(20000, 20000)
	bg.position = Vector2(-10000, -10000)
	var w := Node2D.new()
	w.scale = Vector2(zoom, zoom * cos(deg_to_rad(TILT)))
	vp.add_child(w)
	w.add_child(bg)
	layer = Voxel.new(null)
	layer.view_tan = tan(deg_to_rad(TILT))
	layer.show_behind_parent = false
	layer.draw_fn = _sheet
	w.add_child(layer)
	var dir := ProjectSettings.globalize_path("res://assets/voxel/")
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".png") and (f.begins_with("vx_gb_") or f in ["vx_chr_legs_marine_idle.png", "vx_chr_torso_marine.png", "vx_chr_helmet_marine.png"]):
			layer.adopt(f.get_basename(), ImageTexture.create_from_image(Image.load_from_file(dir + f)))
	layer.material.set_shader_parameter("palette", ImageTexture.create_from_image(Image.load_from_file(dir + "palette.png")))
	layer.set_tint(57, Color("#3b4049"))
	layer.set_tint(58, Color("#e0b48e"), Personal.skin_shade(Color("#e0b48e")))
	layer.set_tint(60, Color("#e0631c"))
	layer.set_tint(61, Color("#e0631c"))
	_run.call_deferred()

func _you(v, p: Vector2, face: float):
	for q in [["vx_chr_legs_marine_idle", 61], ["vx_chr_torso_marine", 61], ["vx_chr_helmet_marine", 60]]:
		v.put(q[0], p, face, 1.0, Color(q[1] / 255.0, 0, 0, 1), 0.0, p.y + q[1] * 0.0001)

func _worm(v, o: Vector2, pose: String):
	var at := func(x, y, z): return Vector3(o.x + x, o.y + y, z)
	var flat := func(_p): return 0.0
	var opt := {"ground": flat, "head": Vector2(0.45, 0.9).normalized(), "n": 40, "open": 0.0}
	var pts: Array = []
	match pose:
		"mouth", "rear", "shut", "broken":
			pts = [at.call(40, 70, 190), at.call(14, 30, 205), at.call(-10, -20, 170), at.call(-20, -40, 90), at.call(-14, -34, 0), at.call(0, -20, -70)]
			opt.look = Vector3(0.4, 0.85, -0.25).normalized() if pose != "mouth" else Vector3(0.12, 0.95, 0.25).normalized()
			opt.open = 0.0 if pose == "shut" else 1.0 if pose == "mouth" else 0.75
			if pose == "broken":
				opt.broken = {1: true, 2: true, 6: true, 7: true}
				opt.jaws = [true, false, true, false]
		"arch":
			pts = [at.call(170, 60, -40), at.call(120, 40, 40), at.call(40, 10, 95), at.call(-50, -20, 80), at.call(-120, -40, 0), at.call(-150, -50, -60)]
			opt.head = Vector2(1, 0.3).normalized()
			opt.mouth = false
		"stun":
			pts = [at.call(90, 80, 40), at.call(50, 60, 44), at.call(-30, 40, 42), at.call(-90, -10, 40), at.call(-120, -70, 30), at.call(-130, -110, -40)]
			opt.head = Vector2(1, 0.4).normalized()
			opt.look = Vector3(0.9, 0.42, -0.12).normalized()
			opt.stretch = 1.55
			opt.open = 0.35
	Worm.draw(v, Worm.curve(pts), opt)

func _parts(v, o: Vector2):
	var i := 0
	for n in ["ring_a", "ring_b", "ring_x", "head", "jaw", "jaw_x", "tail", "shard_0"]:
		var p := o + Vector2(-150 + (i % 4) * 100, -90 + (i / 4) * 170)
		v.put_limb("vx_gb_worm_" + n, Vector3(p.x, p.y, 60), Basis(Vector3(0, 0, 1), 0.7), Vector3(0, 0, 25))
		i += 1

func _sheet(v):
	var sy := cos(deg_to_rad(TILT))
	for i in range(poses.size()):
		var c := cell / Vector2(1, sy)
		var o := Vector2(i % cols, i / cols) * c + c * Vector2(0.5, 0.62)
		if poses[i] == "parts":
			_parts(v, o)
		else:
			_worm(v, o, poses[i])
		_you(v, o + Vector2(120, 150), -2.0)

func _run():
	layer.queue_redraw()
	for i in range(3):
		await process_frame
	await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png(out)
	quit()
