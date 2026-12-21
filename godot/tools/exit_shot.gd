extends SceneTree
## Dev tool: screenshot the flown hangar launch (stations/bay_exit.gd) at a
## stage, frozen there.
##   godot --path godot -s res://tools/exit_shot.gd -- out.png [stage] [t] [hull_key]
## stage: roll, line, veil, out; or hangar: dock, launch and shoot t
## seconds later (the real hand-over from the hangar). The flown docking
## (stations/bay_dock.gd): dock:approach, dock:line, dock:veil, dock:pad,
## dock:settle. Run under xvfb-run for a real renderer.

var game: Node
var frame := 0
var out := "/tmp/exit.png"
var stg := "line"
var at := 2.0
var hull := ""
var run
var launched := -1

func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size() >= 1: out = args[0]
	if args.size() >= 2: stg = args[1]
	if args.size() >= 3: at = float(args[2])
	if args.size() >= 4: hull = args[3]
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
		g.ui.menu = false
		g.ui.visible = false
		g.S = g.new_state(true)
		g.rebuild_all()
		if stg == "hangar":
			# the real hand-over: dock, launch, and let the hangar start the run
			g.exchange.dock()
			return false
		var key: String = hull if hull != "" else str(g.db.hull(int(g.S.hull_id)).key)
		var layer := CanvasLayer.new()
		layer.layer = 70
		root.add_child(layer)
		var docking := stg.begins_with("dock:")
		run = load("res://src/stations/bay_dock.gd" if docking else "res://src/stations/bay_exit.gd").new()
		layer.add_child(run)
		run.setup(g, {"model": "vx_ship_" + key, "cls": str(g.db.hull(int(g.S.hull_id)).get("cls", "S")) if hull == "" else "M", "bay": 1, "where": "Dev Exchange",
			"dev_stage": stg.trim_prefix("dock:"), "dev_t": at, "dev_hold": true})
	if stg == "hangar" and launched < 0 and frame > 40:
		var n = g.exchange.node
		if n != null and n.has_method("start_launch") and float(n.arrive) < 0.0 and g.exchange.tr.is_empty():
			n.start_launch()
			launched = frame
	if frame == (120 if stg != "hangar" else (launched + int(at * 60.0) if launched > 0 else -1)) or frame > 3000:
		root.get_texture().get_image().save_png(out)
		quit()
	return false
