extends SceneTree
## Compiles game.gd and every script in src/ in one go (CI, ~15 s):
##   godot --headless --path godot -s res://tools/compile_all.gd
## Exits with 1 and names the files that don't compile.

func _init():
	var todo := ["res://game.gd"]
	var dirs := ["res://src"]
	while not dirs.is_empty():
		var d: String = dirs.pop_back()
		for x in DirAccess.get_directories_at(d):
			dirs.append(d + "/" + x)
		for x in DirAccess.get_files_at(d):
			if x.ends_with(".gd"):
				todo.append(d + "/" + x)
	var bad: Array = []
	for p in todo:
		var s = load(p)
		if s == null or not s.can_instantiate():
			bad.append(p)
	for p in bad:
		printerr("DOES NOT COMPILE: " + p)
	print("%d scripts, %d don't compile" % [todo.size(), bad.size()])
	quit(1 if bad.size() > 0 or todo.size() < 2 else 0)
