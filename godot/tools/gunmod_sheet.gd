extends SceneTree
## Dev tool: guns with attachments on them, side by side in the menus' 3D
## view, to judge sizes and places.
##   xvfb-run -a godot --path godot -s res://tools/gunmod_sheet.gd -- out.png sight,muzzle,under [gun ...]
## The first names three attachments ("farglass,hush,bipod"); no guns: every
## gun that takes one.

const GunMods := preload("res://src/onfoot/gun_mods.gd")
const Stage3D := preload("res://src/ui/stage3d.gd")
var game: Node
var stage
var frame := 0

func _initialize():
	root.size = Vector2i(1600, 1000)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _process(_dt: float) -> bool:
	frame += 1
	RenderingServer.render_loop_enabled = frame > 45
	var args := OS.get_cmdline_user_args()
	if frame == 40:
		if root.has_node("LoadingScreen"):
			root.get_node("LoadingScreen").free()
		var layer := CanvasLayer.new()
		layer.layer = 120
		root.add_child(layer)
		var bg := ColorRect.new()
		bg.color = Color(0.03, 0.06, 0.09)
		bg.size = root.get_visible_rect().size
		layer.add_child(bg)
		stage = Stage3D.new(game)
		bg.add_child(stage)
		stage.size = bg.size
		var keys: Array = Array(args.slice(2)) if args.size() > 2 else GunMods.data().guns.keys().filter(func(k): return not GunMods.places(k).is_empty())
		var cols := ceili(sqrt(keys.size() * 1.1))
		var rows := ceili(float(keys.size()) / cols)
		stage.begin()
		for i in range(keys.size()):
			var gd := {"key": keys[i]}
			for m in args[1].split(","):
				GunMods.put_on(gd, m)
			var c := Control.new()
			c.size = bg.size / Vector2(cols, rows)
			c.position = c.size * Vector2(i % cols, i / cols)
			c.mouse_filter = Control.MOUSE_FILTER_IGNORE
			bg.add_child(c)
			var l := Label.new()
			l.text = keys[i]
			l.add_theme_font_size_override("font_size", 13)
			c.add_child(l)
			stage.show_item(keys[i], c, "vx_gun_" + keys[i] + GunMods.tag(gd), {"yaw": -0.3, "pitch": 0.15, "life": false})
		stage.finish()
	if frame == 50:
		root.get_texture().get_image().save_png(args[0])
		OS.kill(OS.get_process_id())
	return false
