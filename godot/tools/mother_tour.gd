extends SceneTree
## Dev tool: screenshots aboard a mothership, a war base or a criminal base.
##   xvfb-run godot --path godot -s res://tools/mother_tour.gd -- out_dir ship:concord floor:x:y[:zoom] ...
## x and y are tiles. zoom 0.3 takes in most of a deck. A stop called
## panel:war_table (or admiral, harbour) opens that counter where you stand.
## den:kitchens is a criminal base; there panel:work (or vats, you) opens the
## boss's table.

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
		var den := id.begins_with("den:")
		if den:
			g.dens.find(id.substr(4))
		var yard := id.begins_with("line:")          # a station of the old freight line
		var m: Dictionary = g.dens.one(id.substr(4)) if den else (g.yards.one(id.substr(5)) if yard else g.mothers.by_id(id))
		if yard:
			g.S.credits = 2.0e6
			g.story.st().flags[g.line.STATIONS[id.substr(5)].flags[0]] = true
		var wi := int(m.wi)
		g.S.current = wi
		var o: Dictionary = (g.dens if den else g.mothers).dock_opts(id.substr(4) if den else id) if not yard else g.yards.dock_opts(id.substr(5))      # straight aboard: the hangar is slow to draw
		o["wi"] = wi
		g.exchange._swap(g.exchange.LAIR if den else (g.exchange.LINE if yard else g.exchange.MOTHER), o)
	if frame < 40 or g.exchange.busy():
		return false
	var room = g.exchange.node
	if room == null:
		return false
	since += 1
	if at >= 0 and since < 6:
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
	if s[0] == "panel" and id.begins_with("den:"):
		var tb = (room.Desk.Pit if s[1] == "pit" else room.Desk.Table).new(game, room)
		if s[1] != "pit":
			tb.tab = s[1]
		room.open_modal(tb)
		tb.rebuild()
		return false
	if s[0] == "panel" and id.begins_with("line:"):
		var dk = room.Desk.new(game, room)
		dk.tab = s[1]
		room.open_modal(dk)
		dk.rebuild()
		return false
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
