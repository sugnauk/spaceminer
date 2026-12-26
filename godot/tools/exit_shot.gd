extends SceneTree
## Dev tool: screenshot the flown hangar launch or docking (stations/bay_fly.gd,
## in the hangar itself) at a stage, frozen there.
##   godot --path godot -s res://tools/exit_shot.gd -- out.png [stage] [t] [hull_key]
## Launch stages: lift, line, veil, out. Docking: dock:approach, dock:veil,
## dock:pad, dock:settle. hangar: dock, launch and shoot t seconds later (the
## real hand-over). outside: in space just after launch, with ships that left
## the hangar up to t seconds before you (flight/departures.gd). Run under xvfb-run for a real renderer.

var game: Node
var frame := 0
var out := "/tmp/exit.png"
var stg := "line"
var at := 2.0
var hull := ""
var launched := -1

func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size() >= 1: out = args[0]
	if args.size() >= 2: stg = args[1]
	if args.size() >= 3: at = float(args[2])
	if args.size() >= 4: hull = args[3]
	root.size = Vector2i(1600, 900)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _process(_dt: float) -> bool:
	frame += 1
	var g = game
	if frame == 40:
		if g.ui.get("front") != null and g.ui.front != null:
			g.ui.front.visible = false
		g.ui.menu = false
		g.ui.visible = false
		g.S = g.new_state(true)
		g.rebuild_all()
		if hull != "":
			for i in range(g.db.data.HULLS.size()):
				if str(g.db.hull(i).key) == hull:
					g.S.hull_owned.append(i)
					g.S.hull_id = i
		if stg == "hangar":
			g.exchange.dock()
			return false
		if stg == "outside":
			outside(g)
			return false
		var docking := stg.begins_with("dock:")
		var o := {"wi": int(g.S.current), "bay": 1, "label": "DEV HANGAR"}
		if docking:
			o["arrive"] = true
			o["flown"] = true
		g.exchange._swap(g.exchange.HANGAR, o)
		var n = g.exchange.node
		if not docking:
			n.start_launch()
			n.launch = n.EXIT_K
			n.doors[n.bay].set_open(true)
			n.start_fly("out")
		n.fly.dev_stage(stg.trim_prefix("dock:"), at, true)
	if stg == "hangar" and not g.exchange.appr.is_empty() and not (g.exchange.appr.path as Array).is_empty():
		g.S.player = g.exchange.appr.path.back()    # skip the space-side lane flight
	if stg == "hangar" and launched < 0 and frame > 40:
		var n = g.exchange.node
		if n != null and n.get("fly") != null:
			n.fly.auto = true        # bay control brings her in
			n.fly.idle_t = 99.0
		if n != null and n.has_method("start_launch") and float(n.arrive) < 0.0 and g.exchange.tr.is_empty():
			n.start_launch()
			launched = frame
	if stg == "hangar" and launched > 0:
		var n = g.exchange.node
		if n != null and n.get("fly") != null:
			n.fly.auto = true
	if frame == (120 if stg != "hangar" else (launched + int(at * 60.0) if launched > 0 else -1)) or frame > 3000:
		root.get_texture().get_image().save_png(out)
		quit()
	return false

func outside(g):
	var wi: int = g.universe.station_planet(g.db.system_of(int(g.S.current)))
	g.S.current = wi
	g.rebuild_all()
	var pt: Dictionary = g.exchange.dock_for(g.exchange.spots(wi)[0], g.exchange.my_class(), wi)
	g.exchange.last_port = pt
	var dep = g.traffic.departures
	for i in range(3):
		dep.gone({"model": ["vx_ship_mule", "vx_ship_kestrel", "vx_ship_swift"][i]}, ["Mule", "Kestrel", "Swift"][i])
		dep.left[-1].at -= at * (1.0 - i * 0.4)
	dep.emerge(null, pt)
	dep.follow({"model": "vx_ship_sparrow", "name": "Sparrow"}, pt, 3, 0.1)
	g.exchange._park()
	g.zoom = 0.75
	g.zoom_target = 0.75
