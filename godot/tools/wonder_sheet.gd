extends SceneTree
## Dev tool: wonders (art/wonders.gd) one by one on a plain floor, lit like a
## city street, with a person's height marked beside each. Seconds, where
## sign_shot.gd wo_KIND shows one in its real place in minutes.
##   xvfb-run -a godot --path godot -s res://tools/wonder_sheet.gd -- out_dir KIND[,KIND...] [seconds in]

const Voxel := preload("res://src/art/voxel.gd")
const Wonders := preload("res://src/art/wonders.gd")
const SIZE := Vector2i(1280, 900)

var kinds: PackedStringArray
var out := "/tmp"
var t := 3.0
var at := 0
var frame := 0
var layer
var cur := {}

func _initialize():
	var a := OS.get_cmdline_user_args()
	out = a[0]
	kinds = a[1].split(",")
	if a.size() > 2:
		t = float(a[2])
	root.size = SIZE
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var bg := ColorRect.new()
	bg.color = Color(0.16, 0.18, 0.25)
	bg.size = SIZE
	root.add_child(bg)
	layer = Voxel.new(null)
	layer.view_tan = 0.9
	layer.material.set_shader_parameter("amb_col", Color(0.36, 0.34, 0.42))
	layer.draw_fn = func(v):
		v.material.set_shader_parameter("sun_dir", Vector3(-0.45, 0.6, 0.65))
		if v.has_sprite("vx_wo_ground_" + str(cur.kind)):
			v.put("vx_wo_ground_" + str(cur.kind), cur.p, 0.0, 1.0, Wonders.NONE, -1.5, -8800.0)
		Wonders.draw(v, cur, 0.0, t)
		v.put("vx_int_dp_kerb", cur.p + Vector2(Wonders.KINDS[cur.kind].reach.x * 0.8, 40), 0.0)
	root.add_child(layer)
	show_()

func show_():
	var k := kinds[at]
	var r: Vector3 = Wonders.KINDS[k].reach
	var sq := cos(atan(0.9))
	var z := minf(SIZE.x / (maxf(r.x, 190.0) * 2.1), SIZE.y / ((r.y + maxf(r.z, 130.0)) * sq * 1.05))
	if k == "boats":
		z = 2.4
	layer.scale = Vector2(z, z * sq)
	cur = {"kind": k, "p": Vector2(SIZE.x / z * 0.5, (r.y + (SIZE.y / (z * sq) - r.y - r.z) * 0.5))}
	if k == "boats":
		cur.to = cur.p + Vector2(500, 0)
	layer.queue_redraw()

func _process(_dt: float) -> bool:
	frame += 1
	layer.queue_redraw()
	if frame < 8:
		return false
	root.get_texture().get_image().save_png("%s/sheet_%s.png" % [out, kinds[at]])
	at += 1
	frame = 0
	if at >= kinds.size():
		OS.kill(OS.get_process_id())
		return true
	show_()
	return false
