extends SceneTree
## Dev tool: every planet type with the HD planet renderer on one sheet.
##   godot --path . -s tools/planet_sheet.gd -- out.png [tilt] [types] [face] [close] [seed]
## types: comma list; face: atlas texels (default 512, the game uses 1024);
## close: 1 fills the picture with one planet as the play camera sees it.
## Each planet bakes its own atlases, then the sheet is saved and it quits.

const PlanetHD = preload("res://src/galaxy/planet_hd.gd")
const ALL := ["temperate", "ocean", "desert", "volcanic", "frozen", "gas", "toxic", "crystalline", "metallic", "anomalous", "rogue", "magnetic"]

var TYPES: Array = []
var left := 0
var out := "planet_sheet.png"

func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	var tilt := float(args[1]) if args.size() > 1 else 0.5
	TYPES = ALL if args.size() < 3 or args[2] == "" else Array(args[2].split(","))
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1600, 900)
	var vsz := Vector2(1440, 810)
	var fc := int(args[3]) if args.size() > 3 else 512
	var close := args.size() > 4 and args[4] == "1"
	var sd := int(args[5]) if args.size() > 5 else 1000
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.025, 0.05)
	bg.size = vsz
	root.add_child(bg)
	var cols := 4 if TYPES.size() > 2 else TYPES.size()
	var cell := Vector2(vsz.x / cols, vsz.y / ceilf(TYPES.size() / float(cols)))
	for i in range(TYPES.size()):
		var hd := PlanetHD.new(fc)
		root.add_child(hd)
		var rect := ColorRect.new()
		rect.material = hd.material
		var half := minf(cell.x, cell.y) * 0.5
		rect.size = Vector2(half, half) * 2.0
		rect.position = Vector2(i % cols, i / cols) * cell + cell * 0.5 - Vector2(half, half)
		if close:
			rect.size = Vector2(4600, 4600)
			rect.position = Vector2(-1700, -900)
		root.add_child(rect)
		var m: ShaderMaterial = hd.material
		m.set_shader_parameter("body", 0.86)
		m.set_shader_parameter("tilt", tilt)
		m.set_shader_parameter("face_k", 0.8 if close else 1.0)     # planet_view.gd FACE_K
		m.set_shader_parameter("lights", 0.8)
		m.set_shader_parameter("ring_in", 50.0)
		m.set_shader_parameter("ring_out", 51.0)
		var lab := Label.new()
		lab.text = TYPES[i]
		lab.position = rect.position + Vector2(6, 4)
		root.add_child(lab)
		left += 1
		hd.baked.connect(func(): left -= 1)
		hd.show_planet(PlanetHD.describe({"type": TYPES[i], "seed": sd + i * 37, "color": "#ffffff"}))

var waited := 0.0
var saving := false

func _process(dt: float) -> bool:
	waited += dt
	if (left <= 0 or waited > 30.0) and not saving:
		saving = true
		_save.call_deferred()
	return false

func _save():
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out)
	print("planet sheet: ", out, " (", left, " not baked)")
	quit()
