extends SceneTree
## Dev tool: several screenshots of the ship Sales Hall in one run.
##   xvfb-run godot --path godot -s res://tools/hall_tour.gd -- out_dir x:y [x:y ...]
## x and y are tiles (the hall is 150 x 118). Add "bench" to print frame times.

const SalesHall := preload("res://src/stations/sales_hall.gd")

var game: Node
var frame := 0
var out := "/tmp"
var stops: Array = []
var at := -1
var since := 0
var t0 := 0
var bench := false

func _initialize():
	var args := OS.get_cmdline_user_args()
	out = args[0]
	for a in args.slice(1):
		if a == "bench":
			bench = true
		else:
			stops.append(Vector2(float(a.get_slice(":", 0)), float(a.get_slice(":", 1))))
	root.size = Vector2i(320, 180)      # small until the first stop
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _process(_dt: float) -> bool:
	frame += 1
	var g = game
	if frame == 20:
		if g.ui.get("front") != null:
			g.ui.front.visible = false
		g.ui.menu = false
		g.ui.visible = false
		g.S = g.new_state(true)
		g.rebuild_all()
		SalesHall.enter(g)
	if frame < 30 or g.scenes.busy() or g.scenes.mode_node == null:
		return false
	var hall = g.scenes.mode_node
	since += 1
	if at >= 0:
		if since == 6:
			t0 = Time.get_ticks_usec()
		if since < (26 if bench else 8):
			return false
		if bench:
			print("%s  %.1f ms a frame, %d quads" % [stops[at], (Time.get_ticks_usec() - t0) / 20000.0, hall.vox.drawn])
		root.get_texture().get_image().save_png("%s/hall_%d_%d.png" % [out, int(stops[at].x), int(stops[at].y)])
	else:
		root.size = Vector2i(1600, 900)
	at += 1
	since = 0
	if at >= stops.size():
		OS.kill(OS.get_process_id())
		return true
	hall.player.p = stops[at] * hall.T
	hall.cam = hall.focus()
	return false
