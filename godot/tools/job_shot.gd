extends SceneTree
## Dev tool: the 3D pictures of jobs (src/ui/job_model.gd).
##   xvfb-run -a godot --path godot -s res://tools/job_shot.gd -- out_dir what [what ...]
## what: "sheet" (every kind of job at once), "app[:<n>]" (the Contracts app
## with row n picked), "flat" (the same without models, for its frame time), "board[:<n>]" (a station's contract board), "back[:<n>]"
## (the Back Room's). Saves out_dir/<what>.png and prints the time a frame takes.

const JobModel := preload("res://src/ui/job_model.gd")
const Stage3D := preload("res://src/ui/stage3d.gd")
const Board := preload("res://src/stations/contract_board.gd")

var game: Node
var frame := 0
var out := "/tmp/job_shots"
var what: Array = []
var step := 0
var last := 0
var wait := 0
var open: Control

func _initialize():
	var a := OS.get_cmdline_user_args()
	out = a[0] if a.size() > 0 else out
	what = a.slice(1) if a.size() > 1 else ["sheet", "app", "board"]
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1600, 900)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _setup():
	var g = game
	if g.ui.get("front") != null and g.ui.front != null:
		g.ui.front.visible = false
	g.ui.menu = false
	g.S = g.new_state(true)
	g.rebuild_all()
	g.S.credits = 48200.0
	for key in g.runs.RUNS.keys().slice(0, 1):        # a contact with a run for you
		g.runs.st().runs[key] = {"state": "called", "step": 0, "res": [], "at": [{}, {}, {}], "job": {}, "home": 0}
	for t in [["bounty", "bandit"], ["hunt", ""], ["rescue", "rust"], ["clear", "machine"]]:
		var m: Dictionary = g.ground.surface_offer(-1, t[0]) if t[0] == "hunt" else g.ground.make_offer(false, t[0])
		if not m.is_empty():
			if t[1] != "":
				m.foe = t[1]
			g.ground.offers("legal").append(m)

func _process(_dt: float) -> bool:
	frame += 1
	if wait in [1, 2, 3]:
		print("  frame ", Time.get_ticks_msec() - last, " ms")
	last = Time.get_ticks_msec()
	RenderingServer.render_loop_enabled = wait > 0 and wait <= 4
	if frame == 40:
		_setup()
	if frame <= 40:
		return false
	if wait > 0:
		wait -= 1
		if wait == 0:
			var im := root.get_texture().get_image()
			im.save_png("%s/%s.png" % [out, str(what[step]).replace(":", "_")])
			print("saved ", what[step], " ", Time.get_ticks_msec())
			step += 1
			if step >= what.size():
				OS.kill(OS.get_process_id())
				return true
		return false
	if root.has_node("LoadingScreen"):
		root.get_node("LoadingScreen").free()
	if open != null and is_instance_valid(open):
		open.free()
	game.ui.close()
	var k := str(what[step]).get_slice(":", 0)
	var n := int(str(what[step]).get_slice(":", 1)) if ":" in str(what[step]) else 0
	var t0 := Time.get_ticks_msec()
	match k:
		"sheet":
			open = sheet(game)
			game.ui.root.add_child(open)
		"app", "flat":                    # flat: the app without its models, to time them
			var l: Array = game.contracts_app.filtered("c_all")
			game.contracts_app.sel = str(l[mini(n, l.size() - 1)].key)
			game.ui.open("c_all")
			game.contracts_app.stage.visible = k == "app"
		"board", "back":
			if k == "back":
				game.S.current = game.universe.outlaw_wi()
				game.ground.st().done = 5
			open = Board.Board.new(game, null, "legal" if k == "board" else "illegal")
			game.ui.root.add_child(open)
			var j: Array = open._sorted(open.jobs()).filter(func(e): return not Board.App.is_locked(e))
			open.sel = str(j[mini(n, j.size() - 1)].key) if not j.is_empty() else ""
			open.rebuild()
	print(what[step], " built in ", Time.get_ticks_msec() - t0, " ms")
	wait = 12
	return false

static func sheet(g) -> Control:
	var grid := GridContainer.new()
	grid.columns = 12
	grid.custom_minimum_size = Vector2(1570, 860)
	var st := Stage3D.new(g)
	st.begin()
	var i := 0
	for e in JobModel.every(g):
		var p := Panel.new()
		p.custom_minimum_size = Vector2(126, 100)
		var l: Label = g.ui.lbl(str(e[0]), 8, Color.WHITE)
		p.add_child(l)
		grid.add_child(p)
		JobModel.show(g, st, "s%d" % i, p, e[1], Color("#57b8ff"))
		i += 1
	st.finish()
	return Stage3D.under(st, grid, true)
