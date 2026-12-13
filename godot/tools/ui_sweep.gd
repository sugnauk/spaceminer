extends SceneTree
## Dev tool: opens every command window, every settings page and the away
## report once, so a script error in any window builder shows up in the log.
##   godot --headless --path godot -s res://tools/ui_sweep.gd
## Prints "ui sweep: N windows opened" and quits.

var game: Node
var frame := 0
var step := 0
var tabs: Array = []
const PAGES := ["audio", "display", "access", "controls"]

func _initialize():
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _process(_dt: float) -> bool:
	frame += 1
	if frame < 30 or game == null or game.get("ui") == null:
		return false
	var ui = game.ui
	if tabs.is_empty():
		for t in ui.TABS:
			tabs.append(t[0])
	if step < tabs.size():
		ui.open(tabs[step])
		ui.refresh_hud()
	elif step < tabs.size() + PAGES.size():
		ui.settings_page = PAGES[step - tabs.size()]
		ui.build_settings()
	elif step == tabs.size() + PAGES.size():
		ui.build_achievements()
		ui.show_offline(game.saver.offline(3600.0))
	else:
		print("ui sweep: %d windows opened" % (tabs.size() + PAGES.size() + 2))
		# the game's background loader can keep the process alive after quit()
		OS.kill(OS.get_process_id())
		return true
	step += 1
	return false
