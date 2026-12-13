extends SceneTree
## Brand art: one HD planet (the game's planet_hd renderer) on a transparent
## background, for tools/brand.py to composite into the loading screen.
##   godot --rendering-driver opengl3 --path . -s tools/brand_planet.gd -- \
##       out.png size type seed tilt light_x,light_y,light_z [ring_in ring_out lights body]
## Pass --resolution SIZExSIZE too so the window is square.
## Needs a display (xvfb-run on a server); headless has no renderer.

const PlanetHD = preload("res://src/galaxy/planet_hd.gd")

var hd
var out := "planet.png"
var done := false
var waited := 0.0

func _initialize():
	var a := OS.get_cmdline_user_args()
	out = a[0]
	var S := int(a[1])
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.transparent_bg = true
	root.size = Vector2i(S, S)
	hd = PlanetHD.new()
	root.add_child(hd)
	var rect := ColorRect.new()
	rect.material = hd.material
	rect.size = Vector2(S, S)
	root.add_child(rect)
	var m: ShaderMaterial = hd.material
	m.set_shader_parameter("body", float(a[9]) if a.size() > 9 else 0.8)
	m.set_shader_parameter("tilt", float(a[4]))
	m.set_shader_parameter("spin", 0.0)
	m.set_shader_parameter("quality", 2)
	var l := a[5].split(",")
	m.set_shader_parameter("light_dir", Vector3(float(l[0]), float(l[1]), float(l[2])).normalized())
	m.set_shader_parameter("ring_in", float(a[6]) if a.size() > 6 else 50.0)
	m.set_shader_parameter("ring_out", float(a[7]) if a.size() > 7 else 51.0)
	m.set_shader_parameter("lights", float(a[8]) if a.size() > 8 else 0.6)
	hd.baked.connect(func(): done = true)
	hd.show_planet(PlanetHD.describe({"type": a[2], "seed": int(a[3]), "color": "#ffffff"}))

func _process(dt: float) -> bool:
	waited += dt
	if (done or waited > 40.0) and waited > 0.5:
		done = false
		waited = -1000.0
		_save.call_deferred()
	return false

func _save():
	for i in 4:
		await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out)
	print("brand planet: ", out)
	quit()
