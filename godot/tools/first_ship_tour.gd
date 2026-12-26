extends SceneTree
## Dev tool: stills of the opening (guided_start.gd), one per step named, from
## one start of the game.
##   xvfb-run -a godot --fixed-fps 30 --path godot -s res://tools/first_ship_tour.gd -- --fresh out_dir fit:repair next:mine job:find ...
## `cards` opens the panel with the five jobs. --size=1688x780 for a phone's shape.

const WAIT := 70                 # frames between a jump and its picture

var game: Node
var out := "/tmp"
var list: Array = []
var frame := 0
var at := -1
var t := 0

func _initialize():
	var args: Array = Array(OS.get_cmdline_user_args()).filter(func(a): return not a.begins_with("--"))
	out = args[0]
	list = args.slice(1)
	root.size = Vector2i(1280, 720)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--size="):
			var wh: PackedStringArray = a.trim_prefix("--size=").split("x")
			root.size = Vector2i(int(wh[0]), int(wh[1]))
	RenderingServer.render_loop_enabled = false
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _process(_dt: float) -> bool:
	frame += 1
	if frame < 20:
		return false
	var g = game
	if frame == 20:
		if g.ui.get("front") != null:
			g.ui.front.visible = false
		g.ui.menu = false
	if at < 0 or t > WAIT + 3:
		if at >= 0:
			root.get_texture().get_image().save_png("%s/%s.png" % [out, str(list[at]).replace(":", "_")])
			RenderingServer.render_loop_enabled = false
		at += 1
		t = 0
		if at >= list.size():
			OS.kill(OS.get_process_id())
			return true
		if g.guided.fitted != null:
			g.guided.fitted.close()
		if g.guided.picker != null:
			g.guided.picker.close()
		g.guided.set_step("base")
		g.guided.dev_jump("pick" if str(list[at]) == "cards" else str(list[at]))
	t += 1
	if t == 40 and str(list[at]) == "cards":
		g.guided.open_picker()
	if t == WAIT:
		RenderingServer.render_loop_enabled = true
	return false
