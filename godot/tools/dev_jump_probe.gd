extends SceneTree
## Dev tool: makes every jump of developer mode (src/core/dev_jump.gd) in the
## headless game, one after another, and prints where each one ended up.
##   godot --headless --path godot -s res://tools/dev_jump_probe.gd -- --fresh cat [every nth [offset]]
## It never writes a save.
var game: Node
var frame := 0
var rows: Array = []
var at := -1
var since := 0
var cat := "boss"
var bad := 0

func _initialize():
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _process(_dt: float) -> bool:
	frame += 1
	if frame < 10:
		return false
	var g = game
	if frame == 10:
		g.no_save = true
		var a := OS.get_cmdline_user_args()
		cat = a[1] if a.size() > 1 else cat
		var nth := int(a[2]) if a.size() > 2 else 1
		var off := int(a[3]) if a.size() > 3 else 0
		var all: Array = g.devmode.jump.list(cat)
		rows = range(all.size()).filter(func(i): return i % nth == off).map(func(i): return all[i])
		next()
		return false
	since += 1
	if since < 12 or g.scenes.busy():
		return false
	var ex: String = "" if g.exchange.node == null else str(g.exchange.node.get_script().resource_path).get_file()
	print("JUMP %s | %s | mode=%s inside=%s at=%s" % [rows[at][0], rows[at][1], g.scenes.mode, ex, g.db.planets[int(g.S.current)].name])
	return next()

func next() -> bool:
	at += 1
	since = 0
	if at >= rows.size():
		print("dev jumps: %d %s, %d refused" % [rows.size(), cat, bad])
		OS.kill(OS.get_process_id())
		return true
	var g = game
	if g.scenes.in_mode():
		g.scenes._unmount()
	if g.exchange.node != null:
		g.exchange.step_out()
	g.visible = true
	g.S = g.new_state(true)
	g.rebuild_all()
	g.settings["dev_mode"] = true
	g.settings["dev_god"] = true
	g.settings["dev_test"] = true
	if not g.devmode.jump.go({"cat": cat, "key": rows[at][0], "tier": 0, "kit": "auto"}):
		bad += 1
		print("REFUSED ", rows[at])
	return false
