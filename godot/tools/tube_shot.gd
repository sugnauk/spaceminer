extends SceneTree
## Dev tool: what a station with a tube shows you besides itself: the stop
## picker, the ore market's counter, the area map, and the Ship Sales Hall
## behind the gate and back out of it. Run under xvfb-run.
##   godot --path godot -s res://tools/tube_shot.gd -- out_dir [system]

var out := ""
var sys_key := "concord_prime"
var g
var frame := 0
var at := -1
var since := 0
const VIEWS := ["stops", "market", "map", "hall", "back"]

func _initialize():
	var args := OS.get_cmdline_user_args()
	out = args[0]
	if args.size() > 1:
		sys_key = args[1]
	root.size = Vector2i(320, 180)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	g = main if main.get("S") != null else main.get_child(0)

func _process(_dt: float) -> bool:
	frame += 1
	if frame == 3:
		g.visible = false
	if frame == 20:
		if g.ui.get("front") != null:
			g.ui.front.visible = false
		g.ui.menu = false
		g.S = g.new_state(true)
		g.rebuild_all()
		var wi: int = g.db.capital_planet(g.db.system_by_key(sys_key))
		g.S.current = wi
		var o := {"wi": wi, "label": g.exchange.label(wi).to_upper(), "region": g.exchange.FStyle.station_key(g, g.galaxy.system_of(wi))}
		g.exchange._swap(g.exchange.hall_scene(o), o)
	if frame < 40 or g.exchange.busy():
		return false
	since += 1
	if at >= 0 and since < 30:
		return false
	if at >= 0:
		root.get_texture().get_image().save_png("%s/%s.png" % [out, VIEWS[at]])
		print("saved ", VIEWS[at], " in ", g.exchange.node, " at ", g.exchange.node.player.p if g.exchange.node != null else null)
	else:
		root.size = Vector2i(1600, 900)
	at += 1
	since = 0
	if at >= VIEWS.size():
		OS.kill(OS.get_process_id())
		return true
	var room = g.exchange.node
	match VIEWS[at]:
		"stops":
			room.open_transit()
		"market":
			room.modal.closed.emit()
			room.get_child(-1).queue_free()
			room.player.p = room.rooms.desk + Vector2(0, 40)
			room.rooms.open_market()
		"map":
			room.modal.closed.emit()
			room.get_child(-1).queue_free()
			g.ui.open("area")
		"hall":
			g.ui.close()
			room.player.p = room.gate_point()
			room.update_near()
			print("near the gate: ", room.near)
			room.interact()
		"back":
			print("ships of any size sold here: ", g.purchases.hull_sold_here(8))
			room.leave()
	return false
