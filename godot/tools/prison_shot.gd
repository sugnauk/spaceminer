extends SceneTree
## Dev tool: jails you in Gravelock and saves a screenshot of the on-foot
## prison (stations/prison.gd). Run under xvfb-run:
##   godot --path godot -s res://tools/prison_shot.gd -- out.png [cells|vein|commissary|hatch|alarm|map]
## map: the whole prison zoomed out (layout review).

var game: Node
var frame := 0
var out := "/tmp/prison.png"
var spot := "cells"

func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size() >= 1:
		out = args[0]
	if args.size() >= 2:
		spot = args[1]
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
		g.S = g.new_state(true)
		g.rebuild_all()
		g.travel(0)
		g.law.set_wanted(0, 3)
		g.law.imprison()
	if frame == 60:
		g.law.enter_cells()
	if frame == 200:
		var cell = g.scenes.mode_node
		if cell == null or not cell.has_method("drill"):
			print("not in the cells: ", g.scenes.mode)
			OS.kill(OS.get_process_id())
			return true
		match spot:
			"vein":
				cell.player.p = cell.veins[0].p + Vector2(0, 24)
				cell.work = {"ref": cell.veins[0], "acc": 0.0}
			"commissary":
				cell.player.p = cell.counter_p + Vector2(0, 30)
			"hatch", "alarm":
				cell.player.p = cell.objective.p + Vector2(0, 30)
				if spot == "alarm":
					g.law.st().prison.kit = true
					cell.update_near()
					cell.interact()
			"map":
				cell.overview = 0.32
		print(preload("res://src/stations/site_layout.gd").ascii(cell.plan))
	if frame == 290:
		root.get_texture().get_image().save_png(out)
		print("saved ", out)
		OS.kill(OS.get_process_id())
		return true
	return false
