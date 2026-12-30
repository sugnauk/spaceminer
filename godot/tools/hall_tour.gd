extends SceneTree
## Dev tool: several screenshots of the ship Sales Hall in one run.
##   xvfb-run godot --path godot -s res://tools/hall_tour.gd -- out_dir x:y[:zoom] [ship[:zoom]] ...
## x and y are tiles (the hall is 150 x 118); a ship's key stands you at its
## sales terminal, or "in-<key>" in its pilot's seat (the grand hall only).
## "at=Clan_Hold" visits that station's hall (the grand one: ship_hall.gd).
## Add "bench" to print frame times.

const SalesHall := preload("res://src/stations/sales_hall.gd")

var game: Node
var frame := 0
var out := "/tmp"
var stops: Array = []
var at := -1
var since := 0
var t0 := 0
var bench := false
var station := ""

func _initialize():
	var args := OS.get_cmdline_user_args()
	out = args[0]
	for a in args.slice(1):
		if a == "bench":
			bench = true
		elif a.begins_with("at="):
			station = a.substr(3).replace("_", " ")
		else:
			stops.append(a.split(":"))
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
		for wi in range(g.db.planets.size() if station != "" else 0):
			if str(g.db.systems[g.db.system_of(wi)].name) == station:
				g.S.current = wi
				break
		SalesHall.enter(g)
	if frame < 30 or g.scenes.busy() or g.scenes.mode_node == null:
		return false
	var hall = g.scenes.mode_node
	since += 1
	if at >= 0:
		if since == (36 if bench else 6):
			t0 = Time.get_ticks_usec()
		if since < (56 if bench else 50 if stops[at][0].begins_with("in-") else 8):      # (a ship takes a moment to open)
			return false
		if bench:
			print("%s  %.1f ms a frame, %d quads" % [":".join(stops[at]), (Time.get_ticks_usec() - t0) / 20000.0, hall.vox.drawn])
		root.get_texture().get_image().save_png("%s/hall_%s.png" % [out, "_".join(stops[at])])
	else:
		root.size = Vector2i(1600, 900)
	at += 1
	since = 0
	if at >= stops.size():
		OS.kill(OS.get_process_id())
		return true
	var st: PackedStringArray = stops[at]
	var z := ""
	if st[0].is_valid_float():
		hall.player.p = Vector2(float(st[0]), float(st[1])) * hall.T
		z = st[2] if st.size() > 2 else ""
	else:
		for d in hall.displays:
			if str(g.db.hull(int(d.hull)).key) == st[0].trim_prefix("in-"):
				hall.player.p = hall.stand_spot(d)
				if st[0].begins_with("in-"):
					hall.player.p = d.ship.tile(d.ship.cc, d.ship.deck * 0.6)
					hall.player.face = -PI * 0.5
		z = st[1] if st.size() > 1 else ""
	if z != "":
		hall.zoom_min = minf(hall.zoom_min, float(z))
		hall.zoom_to = float(z)
		hall.zoom = float(z)
	hall.cam = hall.focus()
	return false
