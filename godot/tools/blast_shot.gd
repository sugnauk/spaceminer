extends SceneTree
## Dev tool: ships of every size blowing up side by side, frame by frame, or
## what many at once cost.
##   godot --path godot -s res://tools/blast_shot.gd -- out_dir [classes] [times] [fac] [zoom]
## classes: comma list, left to right (default one of each size); times: game
## seconds after the kill to save as <out_dir>/t_<time>.png.
##   godot --path godot -s res://tools/blast_shot.gd -- bench [ships] [kills]
## prints frame times of a fleet with nothing dying, then with `kills` ships
## of it blown up at once. Run under xvfb-run.

const FLEET := ["fighter", "fighter", "fighter", "interceptor", "gunship", "corvette", "frigate", "destroyer", "cruiser", "battleship"]

var game: Node
var frame := 0
var out := "/tmp/blasts"
var classes: Array = ["fighter", "corvette", "destroyer", "battleship", "dreadnought"]
var times: Array = [0.08, 0.3, 0.7, 1.1, 1.7, 2.4, 3.4, 5.0]
var fac := "vharr"
var zoom := 0.9
var bench := false
var ships := 60
var kills := 30
var t0 := -1.0
var mine: Array = []
var last_us := 0
var ms: Array = []
var cpu: Array = []
var quads := 0

func _initialize():
	var a := OS.get_cmdline_user_args()
	bench = a.size() > 0 and a[0] == "bench"
	if bench:
		if a.size() > 1: ships = int(a[1])
		if a.size() > 2: kills = int(a[2])
	else:
		if a.size() > 0: out = a[0]
		if a.size() > 1 and a[1] != "": classes = Array(a[1].split(","))
		if a.size() > 2 and a[2] != "": times = Array(a[2].split(",")).map(func(x): return float(x))
		if a.size() > 3 and a[3] != "": fac = a[3]
		if a.size() > 4: zoom = float(a[4])
		DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1600, 900)
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _process(_dt: float) -> bool:
	frame += 1
	var g = game
	if frame == 40:
		_setup()
	if frame <= 40:
		return false
	g.S.flag_hp = g.combat.flag_max()
	g.zoom = 0.6 if bench else zoom
	g.ui.visible = bench
	if g.get("rewards") != null and g.rewards.card != null and g.rewards.card.visible:
		g.rewards.close_card()
	var now := Time.get_ticks_usec()
	if bench:
		if frame > 80:
			ms.append((now - last_us) / 1000.0)
			cpu.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
			quads = maxi(quads, g.vworld.layer.drawn)
		last_us = now
		if t0 < 0.0 and frame == 140:
			_report("quiet")
			t0 = g.time
			for i in range(mini(kills, mine.size())):
				g.combat.destroy(int(g.S.current), mine[i])
		elif t0 >= 0.0 and float(g.time) - t0 > 2.5:
			_report("%d dying" % kills)
			quit()
			return true
		return false
	if t0 < 0.0:
		if frame == 80:
			t0 = g.time
			for s in mine:
				g.combat.destroy(int(g.S.current), s)
		return false
	if float(g.time) - t0 >= float(times[0]):
		root.get_texture().get_image().save_png("%s/t_%.2f.png" % [out, float(times[0])])
		times.pop_front()
		if times.is_empty():
			quit()
			return true
	return false

func _setup():
	seed(4242)
	var g = game
	if g.ui.get("front") != null and g.ui.front != null:
		g.ui.front.visible = false
	g.ui.menu = false
	g.S = g.new_state(true)
	g.rebuild_all()
	var wi := int(g.S.current)
	g.S.player = Vector2(-2600, 2200)
	g.S.velocity = Vector2.ZERO
	g.S.fuel = 1e6
	g.S.worlds[wi].warships = []
	var x := 0.0
	var n: int = ships if bench else classes.size()
	for i in range(n):
		var c: String = FLEET[i % FLEET.size()] if bench else str(classes[i])
		var ln: float = g.vworld.layer.size_of(g.blasts.FStyle.ship(fac, c)).x
		var s: Dictionary = g.combat.spawn(wi, fac, c, Vector2.ZERO)
		if bench:
			s.p = g.S.player + Vector2(randf_range(-1100, 1100), randf_range(-650, 650))
		else:
			x += ln * 0.9 + 30.0
			s.p = Vector2(x, 0)
			x += ln * 0.9 + 30.0
		s.a = -0.5
		s.disabled = true
		mine.append(s)
	if not bench:
		for s in mine:
			s.p = g.S.player + Vector2(float(s.p.x) - x * 0.5, -120.0)

func _report(what: String):
	ms.sort()
	cpu.sort()
	print("BENCH %s: %d frames, frame median %.1f ms p95 %.1f max %.1f; process median %.1f p95 %.1f; voxel quads up to %d" % [what, ms.size(), ms[ms.size() / 2],
		ms[int(ms.size() * 0.95)], ms[-1], cpu[cpu.size() / 2], cpu[int(cpu.size() * 0.95)], quads])
	ms = []
	cpu = []
	quads = 0
