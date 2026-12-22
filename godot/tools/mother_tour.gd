extends SceneTree
## Dev tool: screenshots aboard a mothership or a war base.
##   xvfb-run godot --path godot -s res://tools/mother_tour.gd -- out_dir ship:concord floor:x:y[:zoom] ...
## x and y are tiles. zoom 0.3 takes in most of a deck. A stop called
## panel:war_table (or admiral, harbour) opens that counter where you stand.

var game: Node
var frame := 0
var out := "/tmp"
var id := "ship:concord"
var stops: Array = []
var at := -1
var since := 0

func _initialize():
	var args := OS.get_cmdline_user_args()
	out = args[0]
	id = args[1]
	stops = args.slice(2)
	root.size = Vector2i(320, 180)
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
		var m: Dictionary = g.mothers.by_id(id)
		g.S.current = int(m.wi)
		var o: Dictionary = g.mothers.dock_opts(id)      # straight aboard: the hangar is slow to draw
		o["wi"] = int(m.wi)
		g.exchange._swap(g.exchange.MOTHER, o)
	if frame < 40 or g.exchange.busy():
		return false
	var room = g.exchange.node
	if room == null:
		return false
	since += 1
	if at >= 0 and since < 9:
		return false
	if at >= 0:
		root.get_texture().get_image().save_png("%s/%s_%s.png" % [out, id.replace(":", "_"), str(stops[at]).replace(":", "_")])
	if at < 0:
		root.size = Vector2i(1600, 900)
	at += 1
	since = 0
	if at >= stops.size():
		OS.kill(OS.get_process_id())
		return true
	var s := str(stops[at]).split(":")
	if room.modal != null:
		room.modal.close()
	if s[0] == "panel":
		room.near = {"item": {"kind": s[1], "key": ""}, "info": {}, "p": room.player.p, "zone": 0}
		room.interact()
		return false
	if int(s[0]) != room.fl:
		room.enter_floor(int(s[0]))
	room.player.p = room.at(int(s[0]), float(s[1]), float(s[2]))
	room.cam = room.player.p
	room.ZOOM = 4.2 * (float(s[3]) if s.size() > 3 else 1.0)
	return false
