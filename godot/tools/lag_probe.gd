extends SceneTree
## Dev tool: how long a frame's scripts take in any place developer mode can
## jump to (src/core/dev_jump.gd), one place after another.
##   godot --headless --path godot -s res://tools/lag_probe.gd -- --fresh ground:city_terra boss:tinman place:exchange
##   (cat:key; `cat:*` prints the keys of a category; --frames N, 240 by default)
## With `yes c | godot -d ...` and --funcs it also prints every function's time
## (tools/lag_top.py sorts that by place). Numbers are this machine's CPU only,
## nothing is drawn: compare before and after, not with a real frame rate.
## It never writes a save.
var game: Node
var jobs: Array = []
var at := -1
var since := 0
var last := 0
var ms := PackedFloat32Array()
var frames := 240
var funcs := false
var frame := 0
const SETTLE := 60

func _initialize():
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)
	OS.low_processor_usage_mode_sleep_usec = 0

func _process(_dt: float) -> bool:
	frame += 1
	if frame < 10:
		return false
	var g = game
	if frame == 10:
		g.no_save = true
		var a := OS.get_cmdline_user_args()
		funcs = "--funcs" in a
		for i in range(a.size()):
			if a[i] == "--frames":
				frames = int(a[i + 1])
			elif a[i].contains(":"):
				var p := a[i].split(":", true, 1)
				if p[1] == "*":
					print("KEYS ", p[0], " ", g.devmode.jump.list(p[0]).map(func(e): return e[0]))
				else:
					jobs.append(p)
		return next()
	since += 1
	if since < 12 or g.scenes.busy() or g.loader.busy() and since < 900:
		since = mini(since, 12) if g.scenes.busy() else since
		return false
	if last == 0:
		last = -1
		since = 100000
	if since < 100000 + SETTLE:
		return false
	var now := Time.get_ticks_usec()
	if last == -1:
		last = now
		ms.clear()
		if funcs:
			print("FUNCS ", jobs[at][0], ":", jobs[at][1])
			EngineDebugger.profiler_enable("scripts", true, [400])
		return false
	ms.append((now - last) / 1000.0)
	last = now
	if ms.size() < frames:
		return false
	if funcs:
		EngineDebugger.profiler_enable("scripts", false)
	var s := ms.duplicate()
	s.sort()
	var sum := 0.0
	for v in s:
		sum += v
	print("LAG %s:%s avg %.2f p50 %.2f p95 %.2f max %.1f ms" % [jobs[at][0], jobs[at][1], sum / s.size(), s[s.size() / 2], s[int(s.size() * 0.95)], s[-1]])
	return next()

func next() -> bool:
	at += 1
	since = 0
	last = 0
	if at >= jobs.size():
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
	if jobs[at][0] != "space" and not g.devmode.jump.go({"cat": jobs[at][0], "key": jobs[at][1], "tier": 0, "kit": "auto"}):
		print("REFUSED ", jobs[at])
	return false
