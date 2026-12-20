extends SceneTree
## Dev tool: screenshots the galaxy dev tools panels (src/core/devtools.gd)
## after skipping the galaxy ahead, under xvfb-run.
##   godot --path godot -s res://tools/devtools_shot.gd -- /tmp/devtools [hours]
## Writes <prefix>_graph.png, <prefix>_economy.png, <prefix>_factions.png.

var game: Node
var frame := 0
var out := "/tmp/devtools"
var hours := 2.0

func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size() >= 1: out = args[0]
	if args.size() >= 2: hours = float(args[1])
	root.size = Vector2i(1600, 900)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _process(_dt: float) -> bool:
	frame += 1
	var g = game
	if frame == 40:
		if g.ui.get("front") != null and g.ui.front != null:
			g.ui.front.visible = false
		g.S = g.new_state(true)
		g.rebuild_all()
		if g.devtools == null:
			g.devtools = preload("res://src/core/devtools.gd").new(g)
			g.add_child(g.devtools)
		print("skip %.1f h: %d ms" % [hours, g.devtools.skip(hours * 3600.0)])
		g.devtools.panel = "graph"
	for p in [["graph", 80], ["economy", 100], ["factions", 120]]:
		if frame == p[1]:
			root.get_texture().get_image().save_png("%s_%s.png" % [out, p[0]])
			if p[0] == "graph":
				g.devtools.panel = "economy"
			elif p[0] == "economy":
				g.devtools.panel = "factions"
	if frame == 121:
		quit()
	return false
