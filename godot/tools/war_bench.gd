extends SceneTree
## Dev tool: how many warships can one space battle hold? Spawns a Concord
## line (with your wing) against a Vharr fleet round your ship, lets each size
## fight for a few seconds with your trigger held, and prints the frame times.
##   godot --path godot -s res://tools/war_bench.gd -- [sizes] [secs]
## sizes: comma list of total warships (default 10,20,40,60,80,120,160,200).
## Run under xvfb-run to include drawing, or --headless for the simulation.

var game: Node
var frame := 0
var sizes: Array = [10, 20, 40, 60, 80, 120, 160, 200]
var secs := 6.0
var idx := -1
var phase_start := 0
var last_us := 0
var samples: Array = []
var proc: Array = []
var results: Array = []
const WARM := 60
# a line-of-battle mix, small ships most common
const MIX := ["fighter", "fighter", "fighter", "interceptor", "gunship", "corvette", "fighter",
	"frigate", "destroyer", "fighter", "interceptor", "cruiser", "gunship", "battleship", "carrier", "dreadnought"]

func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size() >= 1 and args[0] != "":
		sizes = []
		for v in args[0].split(","):
			sizes.append(int(v))
	if args.size() >= 2: secs = float(args[1])
	root.size = Vector2i(1600, 900)
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _setup(n: int):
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
	for i in range(n):
		var side := "vharr" if i % 2 == 0 else ("you" if i % 6 == 1 else "concord")
		var k: String = MIX[(i / 2) % MIX.size()]
		var off := Vector2(-500.0 if side != "vharr" else 500.0, 0.0)
		var p: Vector2 = g.S.player + off + Vector2(randf_range(-450, 450), randf_range(-450, 450))
		var s: Dictionary = g.combat.spawn(wi, side, k, p)
		if side == "vharr":
			s.aggro = true
	g.zoom = 0.6

func _process(_dt: float) -> bool:
	frame += 1
	var g = game
	var now := Time.get_ticks_usec()
	if frame == 40:
		idx = 0
		_setup(int(sizes[0]))
		phase_start = frame
	if idx >= 0:
		g.bot_fire = true
		if g.get("devmode") != null and g.devmode.has_method("set_god"):
			g.devmode.set_god(true)
		g.S.flag_hp = g.combat.flag_max()
		g.S.fuel = 1e6
		# keep every ship alive so each size is measured at full strength
		for w in g.S.worlds[int(g.S.current)].warships:
			w.hp = g.combat.hp_cap(w)
		var df = g.get("dogfight")
		var t: Dictionary = g.combat.find(g.S.worlds[int(g.S.current)], int(df.target_id)) if df != null else {}
		if not t.is_empty():
			g.S.facing = (df.pip(t) - g.S.player).angle()
		if frame - phase_start > WARM:
			samples.append((now - last_us) / 1000.0)
			proc.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
		if frame - phase_start > WARM and samples.size() >= int(secs * 60.0):
			_report(int(sizes[idx]))
			idx += 1
			if idx >= sizes.size():
				print("RESULTS ", JSON.stringify(results))
				quit()
				return true
			_setup(int(sizes[idx]))
			phase_start = frame
			samples = []
			proc = []
	last_us = now
	return false

func _report(n: int):
	var s := samples.duplicate()
	s.sort()
	var p := proc.duplicate()
	p.sort()
	var avg := 0.0
	for v in s:
		avg += v
	avg /= s.size()
	var alive := 0
	for w in game.S.worlds[int(game.S.current)].warships:
		if float(w.hp) > 0.0:
			alive += 1
	var r := {"ships": n, "alive": alive, "avg_ms": snappedf(avg, 0.01), "median_ms": snappedf(s[s.size() / 2], 0.01), "p95_ms": snappedf(s[int(s.size() * 0.95)], 0.01),
		"process_ms": snappedf(p[p.size() / 2], 0.01), "process_p95": snappedf(p[int(p.size() * 0.95)], 0.01), "fps": snappedf(1000.0 / avg, 0.1)}
	results.append(r)
	print("BENCH ", JSON.stringify(r))
