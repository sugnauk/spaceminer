extends SceneTree
## Dev tool: several screenshots of one station in one run, much quicker
## than station_shot.gd once each.
##   xvfb-run godot --path godot -s res://tools/station_tour.gd -- out_dir SYSTEM_KEY floor:x:y[:zoom] ...
## x and y are tiles on that floor (a station has one, 0); zoom 0.25 takes in
## most of a station. Add "bench" to print frame times too.

var game: Node
var frame := 0
var out := "/tmp"
var sys_key := "clan_hold"
var stops: Array = []
var at := -1
var since := 0
var t0 := 0
var bench := false

func _initialize():
	var args := OS.get_cmdline_user_args()
	out = args[0]
	sys_key = args[1]
	for a in args.slice(2):
		if a == "bench":
			bench = true
		else:
			var q := a.split(":")
			stops.append([int(q[0]), float(q[1]), float(q[2]), float(q[3]) if q.size() > 3 else 1.0])
	root.size = Vector2i(320, 180)      # small until the first stop: docking is slow to draw
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _process(_dt: float) -> bool:
	frame += 1
	if OS.has_environment("TOUR_LOG"):
		print("f%d at%d %d" % [frame, at, Time.get_ticks_msec()])
	var g = game
	if frame == 3:
		g.visible = false                   # space is slow to draw and not wanted
	if frame == 20:
		if g.ui.get("front") != null:
			g.ui.front.visible = false
		g.ui.menu = false
		g.ui.visible = false
		g.S = g.new_state(true)
		g.rebuild_all()
		var wi: int = g.db.capital_planet(g.db.system_by_key(sys_key))
		g.S.current = wi
		for q in g.exchange.ports(wi):
			if str(q.kind) == "exchange":
				g.S.player = q.entry
				var o := {"wi": wi, "label": g.exchange.label(wi).to_upper(), "region": g.exchange.FStyle.station_key(g, g.galaxy.system_of(wi))}
				g.exchange._swap(g.exchange.SCENE, o)      # straight in: the hangar is slow to draw
				break
	if frame < 40 or g.exchange.busy():
		return false
	var room = g.exchange.node
	if room == null:
		return false
	if not room.has_method("open_modal"):
		g.exchange.to_concourse()
		return false
	since += 1
	if at >= 0 and since == 6:
		t0 = Time.get_ticks_usec()
	if at >= 0 and since < (26 if bench else 8):
		return false
	if at >= 0:
		var s: Array = stops[at]
		if bench:
			print("%s %d:%d:%d  %.1f ms a frame, %d quads" % [sys_key, s[0], int(s[1]), int(s[2]), (Time.get_ticks_usec() - t0) / 20000.0, room.vox.drawn])
		root.get_texture().get_image().save_png("%s/%s_%d_%d_%d.png" % [out, sys_key, s[0], int(s[1]), int(s[2])])
	if at < 0:
		root.size = Vector2i(1600, 900)
	at += 1
	since = 0
	if at >= stops.size():
		OS.kill(OS.get_process_id())
		return true
	var n: Array = stops[at]
	if n[0] != room.fl:
		room.enter_floor(n[0])
	room.player.p = room.at(n[0], n[1], n[2])
	room.cam = room.player.p
	room.ZOOM = 4.2 * float(n[3])
	return false
