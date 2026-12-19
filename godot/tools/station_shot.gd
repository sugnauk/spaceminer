extends SceneTree
## Dev tool (task 5.7): docks at a system's exchange, rides up to the
## concourse and saves a screenshot, to compare station regional styles.
##   xvfb-run godot --path godot -s res://tools/station_shot.gd -- out.png SYSTEM_KEY [floor] [tile_x tile_y]
## SYSTEM_KEY is an atlas key (concord_prime, clan_hold, vharr_hive,
## free_port, haven, narrows ...). Also prints every system's station style.

var game: Node
var frame := 0
var out := "/tmp/station.png"
var sys_key := "clan_hold"
var fl := 0
var xy := Vector2(-1, -1)
var done := false

func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size() >= 1:
		out = args[0]
	if args.size() >= 2:
		sys_key = args[1]
	if args.size() >= 3:
		fl = int(args[2])
	if args.size() >= 5:
		xy = Vector2(float(args[3]), float(args[4]))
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
		var FS = load("res://src/factions/faction_style.gd")
		for si in range(g.db.systems.size()):
			print("style ", g.db.systems[si].get("key", si), " ", FS.station_key(g, si), " lawful=", g.universe.lawful(si))
		var si2: int = g.db.system_by_key(sys_key)
		var wi: int = g.db.capital_planet(si2)
		g.S.current = wi
		for q in g.exchange.ports(wi):
			if str(q.kind) == "exchange":
				g.S.player = q.entry
				print("dock ", g.exchange.dock(q))
				break
	if frame >= 80 and frame < 2000 and not done and not g.exchange.busy():
		if g.exchange.node == null or not g.exchange.node.has_method("open_modal"):
			print("concourse ", g.exchange.to_concourse(), " at ", frame)
			return false
		done = true
		var room = g.exchange.node
		if fl != room.fl:
			room.enter_floor(fl)
			room.player.p = room.lift_front(room.lift_on(fl))
		if xy.x >= 0.0:
			room.player.p = xy * room.T + Vector2(0, room.oy(fl))
		frame = 2000
	if frame == 2090:
		root.get_texture().get_image().save_png(out)
		print("saved ", out)
		OS.kill(OS.get_process_id())
		return true
	return false
